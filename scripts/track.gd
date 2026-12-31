class_name Track
extends Path3D
## Builds the street race, start to finish: road, sidewalks, city and obstacles.
## An Escape run uses one lap of road that joins up with itself. Once a lap
## everything quietly jumps back (keep_up), so it never ends and never loads.

## Small things that should fill their lane a bit more.
const BIGGER := { _K.CONES: Vector3.ONE * 1.2, _K.BOXES: Vector3.ONE * 1.22, _K.BARREL: Vector3.ONE * 1.4, _K.BOLLARDS: Vector3(1.12, 1.0, 1.12),
	_K.CAR: Vector3(1.17, 1.0, 1.05) }
const LANE_WIDTH := TrackFeature.LANE_WIDTH
const ROAD_HALF := LANE_WIDTH * 1.5
const CURB_WIDTH := 0.4
const CURB_HEIGHT := 0.22
const GRASS_WIDTH := 2.3 ## From the road, curb included.
const SIDEWALK_EDGE := 9.2
const BUILDING_LINE := 8.8 ## Sideways distance from the middle of the road to the house fronts.
const RUN_IN := 80.0    ## Road behind the start line.
const RUN_OUT := 260.0  ## Road after the finish line.
const LAP := 3000.0     ## About how long the endless road is before it repeats.
const LAP_AHEAD := 640.0 ## How much of the next lap is there already.
const CHUNK := 120.0    ## Scenery is built in pieces, so far ones can be skipped.

const _K := TrackFeature.Kind
## Obstacles that are Blender models (art/models/<name>.glb).
const MODEL_NAMES := {
	_K.CONES: "cones", _K.BARRICADE: "barricade", _K.BARREL: "barrel", _K.BOOM: "boom", _K.BOXES: "boxes", _K.OIL: "oil",
	_K.PIPE: "pipe", _K.SIGN: "sign", _K.CLOSED: "closed", _K.DUMPSTER: "dumpster", _K.BOLLARDS: "bollards",
	_K.BUS: "bus", _K.RAMP: "ramp", _K.SPILL: "puddle", _K.ITEM: "item_box",
}
const TOWN_CARS: Array[String] = ["car_sedan", "car_taxi", "car_pickup", "car_van"]
const CAR_PAINTS: Array[Color] = [Color("2f73e0"), Color("ffc62e"), Color("ff7d26"), Color("3f9a4e"), Color("8f72be"), Color("f6f3ee")]
const BUS_PAINTS: Array[Color] = [Color("ff9a2e"), Color("ffc531"), Color("3fa7a0"), Color("e0574f")]
const WALLS: Array[Color] = [Color("1fc7bf"), Color("ff9440"), Color("9358e8"), Color("ff6b78"), Color("3f9cff"), Color("ffc93d"), Color("ff86c0")]
const AWNINGS: Array[Color] = [Color("e2504a"), Color("2f8f63"), Color("2f74e8"), Color("8a4fe0")]
var length := 0.0
var lap := 0.0 ## Exact metres in a lap of the endless road. 0 = a normal road.

var _shift := 0.0 # Metres of laps done.
var _before := RUN_IN # Metres of road before the start line.
var _kept := {} # Roads we already built: [is it endless?] -> everything about it.
var _gate: Node3D # Start line of the endless road: only for the first lap.
var _world: Node3D # Everything that belongs to the current road.
var _features := {} # id -> TrackFeature
var _glow: QuadMesh
var _hidden := {} # Ids of things that would be in front of the camera.
var _ghost: ShaderMaterial
var _basic_meshes := {}
var _pos := PackedVector3Array()
var _fwd := PackedVector3Array()
var _side := PackedVector3Array()
var _seg := 1.0
var _bump := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_bump.frequency = 0.035
	_ghost = Palette.ghost()
	_ghost.set_shader_parameter(&"keep", 0.25)
	_basic_meshes = { _K.PAD: _pad_mesh() }


## Builds the whole road for a race of this many metres (skips if unchanged).
func build(race_length: float) -> void:
	if lap == 0.0 and is_equal_approx(race_length, length):
		return
	_put_away()
	if _kept.has(false) and is_equal_approx(_kept[false].length, race_length):
		_take_out(_kept[false])
		return
	if _kept.has(false):
		_kept[false].world.queue_free()
		_kept.erase(false)
	_start_road(race_length)
	_make_curve()
	_bake_frames()
	var at := -RUN_IN
	while at < length + RUN_OUT - 1.0:
		var end := minf(at + CHUNK, length + RUN_OUT)
		_build_road(at, end)
		_build_ground(at, end)
		at = end
	_build_props(-RUN_IN + 6.0, length + RUN_OUT - 20.0)


## The endless road, back at its start.
func build_endless() -> void:
	if lap == 0.0:
		_put_away()
		if _kept.has(true):
			_take_out(_kept[true])
		else:
			_start_road(LAP)
			_make_lap()
			var at := 0.0
			var pieces := roundi(lap / CHUNK)
			for i in pieces:
				_build_road(at, lap * (i + 1) / pieces)
				_build_ground(at, lap * (i + 1) / pieces)
				at = lap * (i + 1) / pieces
			_build_props(0.0, lap)
			_copy_ends()
			_gate = Node3D.new()
			_world.add_child(_gate)
			_build_gate(0.0, _gate)
			_build_line(0.0, _gate)
	_shift = 0.0
	_gate.visible = true


## Call with where the player is. True when everything just jumped back a lap.
## (It all looks exactly the same there, so nobody can tell.)
func keep_up(distance: float) -> bool:
	if lap == 0.0 or distance - _shift < lap + 30.0:
		return false
	_shift += lap
	_gate.visible = false
	for f: TrackFeature in _features.values():
		f.node.transform = sample(f.position_now(), f.lane * LANE_WIDTH, f.base)
	return true


func _start_road(metres: float) -> void:
	length = metres
	lap = 0.0
	_before = RUN_IN
	_world = Node3D.new()
	add_child(_world)
	_rng.seed = 11
	_pos = PackedVector3Array()
	_fwd = PackedVector3Array()
	_side = PackedVector3Array()


## Building a road takes a moment, so we keep one of each kind.
func _put_away() -> void:
	show_course([])
	if _world:
		_world.visible = false
		_kept[lap > 0.0] = { "world": _world, "length": length, "lap": lap, "before": _before, "seg": _seg, "pos": _pos, "fwd": _fwd, "side": _side }
	_shift = 0.0


func _take_out(road: Dictionary) -> void:
	_world = road.world
	_world.visible = true
	length = road.length
	lap = road.lap
	_before = road.before
	_seg = road.seg
	_pos = road.pos
	_fwd = road.fwd
	_side = road.side


# --- Reading the track ----------------------------------------------------------

## Where something `distance` metres along, `sideways` metres right of centre and
## `height` metres up should be. Karts, camera and props all use this.
func sample(distance: float, sideways := 0.0, height := 0.0) -> Transform3D:
	var f := clampf((distance - _shift + _before) / _seg, 0.0, _pos.size() - 1.001)
	var i := int(f)
	var j := i + 1
	var t := f - floorf(f)
	var fwd := _fwd[i].lerp(_fwd[j], t).normalized()
	var side := _side[i].lerp(_side[j], t)
	side = (side - fwd * side.dot(fwd)).normalized()
	var up := side.cross(fwd)
	var at := _pos[i].lerp(_pos[j], t) + side * sideways + up * height
	return Transform3D(Basis(side, up, -fwd), at)


## Moves every moving thing. Uses the same maths as the race rules.
func animate(time: float) -> void:
	for f: TrackFeature in _features.values():
		match f.kind:
			_K.CAR, _K.BUS:
				if f.drive == 0:
					continue
				# Rolls along with a gentle bounce. Oncoming traffic faces you.
				f.node.transform = sample(f.position_now(), f.lane * LANE_WIDTH, f.base)
				if f.drive < 0:
					f.node.rotate_object_local(Vector3.UP, PI)
				var rolling := clampf(absf(f.speed) / 6.0, 0.0, 1.0)
				var model: Node3D = f.node.get_child(0)
				model.rotation = Vector3(sin(time * 9.0 + f.id) * 0.006, 0, sin(time * 7.0 + f.id * 2.0) * 0.012) * rolling
			_K.BARREL:
				f.node.transform = sample(f.position_now(), f.lane * LANE_WIDTH, 0.7)
				f.node.rotate_object_local(Vector3.RIGHT, f.awake * TrackFeature.ROLL_DISTANCE / 0.62)
			_K.BOOM:
				# Shivers while it waits, then swings down across its lane.
				var shake := sin(time * 40.0) * 0.04 if f.awake < 0.02 else 0.0
				f.moving_part.rotation.z = -PI * 0.5 * (1.0 - ease(f.awake, 2.0)) + shake
			_K.BOLLARDS:
				# The tips peek out of the road, so sharp drivers can spot them.
				f.moving_part.position.y = -1.86 + 1.86 * f.awake + 0.04 * sin(time * 12.0)
			_K.ITEM:
				f.node.visible = not f.is_gone(time)
				f.node.transform = sample(f.distance, f.lane * LANE_WIDTH, f.base + 1.3 + sin(time * 3.0 + f.lane) * 0.16)
				f.node.rotate_object_local(Vector3.UP, time * 1.6 + f.lane)
				f.node.rotate_object_local(Vector3.BACK, sin(time * 2.2 + f.lane) * 0.12)
			_K.BOXES:
				f.node.visible = not f.is_gone(time)
	var glow := 0.85 + 0.35 * sin(time * 9.0)
	Palette.pad().albedo_color = Color(glow, glow, glow)


## The light around a mystery box. See aura.gdshader.
func _aura() -> MeshInstance3D:
	if _glow == null:
		_glow = QuadMesh.new()
		_glow.size = Vector2.ONE * 4.0
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/aura.gdshader")
		_glow.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = _glow
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Bright lights, so you can tell from far away which way it drives:
## yellow headlights = coming at you, red = driving along with you.
func _traffic_lights(f: TrackFeature) -> Node3D:
	var bus := f.kind == _K.BUS
	var wide := 0.88 if bus else 0.68
	var up := 0.82 if bus else 0.66
	var front := -(f.half_length + 0.06)
	var m := LowPoly.new()
	for s: float in [-wide, wide]:
		m.tube(Vector3(s, up, front), 0.24, 0.2, 0.1, 10, Color("fff3a8"), Basis(Vector3.RIGHT, PI * 0.5))
		m.box(Vector3(s, up, -front), Vector3(0.36, 0.22, 0.08), Color("ff3030"))
	return m.node(Palette.bright())


## Landed on: squash down and spring back.
func bounce(feature_id: int, depth := 0.45) -> void:
	if not _features.has(feature_id):
		return
	var model: Node3D = _features[feature_id].node.get_child(0) if _features[feature_id].node.get_child_count() > 0 else _features[feature_id].node
	var tween := model.create_tween()
	tween.tween_property(model, "scale", Vector3(1.0 + depth * 0.4, 1.0 - depth, 1.0 + depth * 0.4), 0.06)
	tween.tween_property(model, "scale", Vector3.ONE, 0.65).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Something got crashed into. Cars wobble, everything else goes flying.
func knock(feature_id: int, sideways: float) -> void:
	if not _features.has(feature_id):
		return
	var f: TrackFeature = _features[feature_id]
	var tween := f.node.create_tween()
	if f.has_roof():
		tween.tween_property(f.node, "scale", Vector3(1.06, 0.86, 0.96), 0.07)
		tween.tween_property(f.node, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		return
	var model: Node3D = f.node.get_child(0)
	tween.tween_method(func(t: float) -> void:
		model.position = Vector3(sideways * 7.0 * t, 5.0 * t - 5.5 * t * t, -9.0 * t)
		model.rotation = Vector3(-7.0 * t, 0.0, -sideways * 5.0 * t)
		model.scale = Vector3.ONE * clampf(3.0 - 3.0 * t, 0.01, 1.0), 0.0, 1.0, 0.8)
	tween.tween_interval(RaceSim.KNOCKED_TIME - 0.9)
	tween.tween_callback(func() -> void:
		model.position = Vector3.ZERO
		model.rotation = Vector3.ZERO)
	tween.tween_property(model, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Curve ------------------------------------------------------------------------

func _make_curve() -> void:
	curve = Curve3D.new()
	curve.bake_interval = 1.0
	# Walk forwards, turning gently left and right, up and down.
	const STEP := 20.0
	var pts: Array[Vector3] = []
	var at := Vector3.ZERO
	var walked := 0.0
	while walked < length + RUN_IN + RUN_OUT + STEP * 4.0:
		at.y = 10.0 + 4.4 * sin(walked / 80.0) + 1.8 * sin(walked / 37.0 + 2.0)
		pts.append(at)
		var turn := 0.62 * sin(walked / 96.0 + 0.4) + 0.24 * sin(walked / 46.0)
		at += Vector3(sin(turn), 0, -cos(turn)) * STEP
		walked += STEP
	for i in range(1, pts.size() - 1):
		var handle := (pts[i + 1] - pts[i - 1]) / 6.0
		curve.add_point(pts[i], -handle, handle)


func _bake_frames() -> void:
	var total := length + RUN_IN + RUN_OUT
	var n := int(total) + 1
	_seg = total / (n - 1)
	for i in n:
		_pos.append(curve.sample_baked(i * _seg, true))
	for i in n:
		var fwd := (_pos[mini(i + 1, n - 1)] - _pos[maxi(i - 1, 0)]).normalized()
		_fwd.append(fwd)
		_side.append(fwd.cross(Vector3.UP).normalized())


## One lap where the end fits onto the beginning: same direction, same height.
func _make_lap() -> void:
	const STEP := 20.0
	const EXTRA := 5 # A few steps before and after, so the joint is smooth.
	var steps := roundi(LAP / STEP)
	var pts: Array[Vector3] = []
	var at := Vector3.ZERO
	for i in range(-EXTRA, steps + EXTRA + 1):
		var k := TAU * i / steps
		at.y = 10.0 + 4.4 * sin(k * 6.0) + 1.8 * sin(k * 13.0 + 2.0)
		pts.append(at)
		var turn := 0.62 * sin(k * 5.0 + 0.4) + 0.24 * sin(k * 10.0)
		at += Vector3(sin(turn), 0, -cos(turn)) * STEP
	curve = Curve3D.new()
	curve.bake_interval = 1.0
	for i in range(1, pts.size() - 1):
		var handle := (pts[i + 1] - pts[i - 1]) / 6.0
		curve.add_point(pts[i], -handle, handle)
	var starts := curve.get_closest_offset(pts[EXTRA])
	lap = curve.get_closest_offset(pts[EXTRA + steps]) - starts
	var hop := pts[EXTRA + steps] - pts[EXTRA]
	var n := roundi(lap)
	_seg = lap / n
	var once := PackedVector3Array()
	for i in n:
		once.append(curve.sample_baked(starts + i * _seg, true))
	var early := ceili(RUN_IN / _seg) + 2
	_before = early * _seg
	for i in range(-early, n + int(LAP_AHEAD / _seg)):
		_pos.append(once[posmod(i, n)] + hop * floorf(float(i) / n))
	var last := _pos.size() - 1
	for i in _pos.size():
		var fwd := (_pos[mini(i + 1, last)] - _pos[maxi(i - 1, 0)]).normalized()
		_fwd.append(fwd)
		_side.append(fwd.cross(Vector3.UP).normalized())


## Puts the start of the lap after its end, and the end before its start.
func _copy_ends() -> void:
	var hop := sample(lap).origin - sample(0.0).origin
	var early := sample(LAP_AHEAD - 40.0).origin.z # (Driving goes towards -z.)
	var late := sample(lap - RUN_IN - 40.0).origin.z
	for node: GeometryInstance3D in _world.get_children():
		var box := node.get_aabb()
		if box.end.z > early:
			_copy(node, hop)
		if box.position.z < late:
			_copy(node, -hop)


func _copy(node: GeometryInstance3D, hop: Vector3) -> void:
	var copy: GeometryInstance3D = node.duplicate()
	copy.position += hop
	_world.add_child(copy)


# --- Road and ground ----------------------------------------------------------------

func _build_road(from: float, to: float) -> void:
	var m := LowPoly.new()
	const STEP := 2.0
	for i in ceili((to - from) / STEP):
		var a := sample(from + i * STEP)
		var b := sample(minf(from + (i + 1) * STEP, to))
		var up := a.basis.y
		for lane in 3:
			var x0 := -ROAD_HALF + lane * LANE_WIDTH
			var col := Palette.ROAD if (int(i / 4.0) + lane) % 2 == 0 else Palette.ROAD_ALT
			_strip(m, a, b, x0, x0 + LANE_WIDTH, 0.0, col, up)
		if i % 4 < 2:
			for x: float in [-LANE_WIDTH * 0.5, LANE_WIDTH * 0.5]:
				_strip(m, a, b, x - 0.1, x + 0.1, 0.03, Palette.WHITE, up)
		for s: float in [-1.0, 1.0]:
			_strip(m, a, b, s * (ROAD_HALF - 0.36), s * (ROAD_HALF - 0.18), 0.03, Palette.YELLOW, up)
			# Red and white, like a real race track.
			var curb := Palette.CURB if i % 2 == 0 else Palette.PINK
			var inner := s * ROAD_HALF
			var outer := s * (ROAD_HALF + CURB_WIDTH)
			var green := s * (ROAD_HALF + GRASS_WIDTH)
			_strip(m, a, b, inner, outer, CURB_HEIGHT, curb, up)
			m.quad(a * Vector3(inner, 0, 0), b * Vector3(inner, 0, 0), b * Vector3(inner, CURB_HEIGHT, 0), a * Vector3(inner, CURB_HEIGHT, 0), curb.darkened(0.12), a.basis.x * -s)
			# Grass with trees and lamps, then the sidewalk.
			_strip(m, a, b, outer, green, CURB_HEIGHT - 0.02, Palette.GRASS if i % 6 < 3 else Palette.GRASS_ALT, up)
			_strip(m, a, b, green, green + s * 0.14, CURB_HEIGHT, Palette.CURB, up)
			_strip(m, a, b, green, s * SIDEWALK_EDGE, CURB_HEIGHT - 0.02, Palette.SIDEWALK if i % 4 < 2 else Palette.SIDEWALK_ALT, up)
	_build_road_marks(m, from, to)
	_world.add_child(m.node())


## Arrows, manholes and skid marks, so the road isn't one big empty floor.
func _build_road_marks(m: LowPoly, from: float, to: float) -> void:
	var d := from + 12.0
	while d < to - 12.0:
		var h := hash(int(d * 7.0))
		var x := (h % 3 - 1) * LANE_WIDTH
		var a := sample(d)
		match (h >> 4) % 4:
			0: # An arrow: straight on!
				for s: float in [-1.0, 1.0]:
					m.quad(a * Vector3(x, 0.03, -1.7), a * Vector3(x + s * 0.62, 0.03, -0.6), a * Vector3(x + s * 0.2, 0.03, -0.6), a * Vector3(x, 0.03, -0.6), Palette.WHITE, a.basis.y)
				_strip(m, sample(d - 1.6), sample(d + 0.65), x - 0.16, x + 0.16, 0.03, Palette.WHITE, a.basis.y)
			1: # A manhole.
				for r: Array in [[0.55, 0.025, Palette.ROAD_DARK], [0.4, 0.035, Palette.ROAD_ALT]]:
					for k in 8:
						var p: Vector2 = Vector2.from_angle(TAU * k / 8.0) * r[0]
						var q: Vector2 = Vector2.from_angle(TAU * (k + 1) / 8.0) * r[0]
						m.tri(a * Vector3(x, r[1], 0), a * Vector3(x + p.x, r[1], p.y), a * Vector3(x + q.x, r[1], q.y), r[2], a.basis.y)
			_: # Somebody braked here.
				for k in 3:
					for s: float in [-0.72, 0.6]:
						_strip(m, sample(d + k * 1.6), sample(d + (k + 1) * 1.6), x + s, x + s + 0.13, 0.02, Palette.ROAD_DARK, a.basis.y)
		d += 9.0 + (h >> 8) % 9


func _build_line(at: float, parent := _world) -> void:
	var m := LowPoly.new()
	for row in 3:
		for c in 12:
			var x := -ROAD_HALF + c * 0.7
			var a := sample(at + row * 0.7 - 1.05)
			var b := sample(at + row * 0.7 - 0.35)
			_strip(m, a, b, x, x + 0.7, 0.05, Palette.WHITE if (row + c) % 2 == 0 else Palette.INK, a.basis.y)
	parent.add_child(m.node())


func _strip(m: LowPoly, a: Transform3D, b: Transform3D, x0: float, x1: float, y: float, col: Color, up: Vector3) -> void:
	m.quad(a * Vector3(x0, y, 0), b * Vector3(x0, y, 0), b * Vector3(x1, y, 0), a * Vector3(x1, y, 0), col, up)


func _build_crosswalk(at: float) -> void:
	var m := LowPoly.new()
	for i in 9:
		var x := -ROAD_HALF + 0.55 + i * 0.9
		var a := sample(at)
		_strip(m, a, sample(at + 3.0), x, x + 0.5, 0.035, Palette.CREAM, a.basis.y)
	_world.add_child(m.node())


## Ground under the houses follows the road, then melts into low land.
func _ground_point(i: int, sideways: float) -> Vector3:
	var p := _pos[i] + _side[i] * sideways
	var blend := smoothstep(17.0, 40.0, absf(sideways))
	p.y = lerpf(p.y - 0.12, 2.0, blend)
	return p


func _build_ground(from: float, to: float) -> void:
	var m := LowPoly.new()
	var lots: Array[Color] = [Palette.LOT, Palette.LOT, Palette.LOT_ALT]
	var slices := ceili((to - from) / 8.0)
	var last_row: Array[Vector3] = []
	for s in slices + 1:
		var i := clampi(int((lerpf(from, to, float(s) / slices) + _before) / _seg), 0, _pos.size() - 1)
		var row: Array[Vector3] = []
		for x: float in [-300.0, -130.0, -55.0]: # Far hills on the left...
			row.append(_far_point(i, x))
		for x: float in [-24.0, -17.0, -12.0, -8.0, -4.8, 4.8, 8.0, 12.0, 17.0, 24.0]:
			row.append(_ground_point(i, x))
		for x: float in [55.0, 130.0, 300.0]: # ...and on the right.
			row.append(_far_point(i, x))
		if s > 0:
			for r in row.size() - 1:
				var h := hash(Vector2i(i, r))
				var col := lots[h % lots.size()]
				# The strip under the road sits a little lower so it never pokes through.
				var drop := Vector3.ZERO if r != 7 else Vector3.DOWN * 0.6
				m.tri(last_row[r] + drop, row[r] + drop, row[r + 1] + drop, col, Vector3.UP)
				m.tri(last_row[r] + drop, row[r + 1] + drop, last_row[r + 1] + drop, col, Vector3.UP)
		last_row = row
	_world.add_child(m.node())


func _far_point(i: int, x: float) -> Vector3:
	var edge := _ground_point(i, signf(x) * 24.0)
	var p := Vector3(edge.x + x - signf(x) * 24.0, 0, edge.z)
	p.y = 2.0 + maxf(0.0, _bump.get_noise_2d(p.x * 0.4, p.z * 0.4)) * absf(x) * 0.22 * (_flat_ends(i * _seg - _before) if lap > 0.0 else 1.0)
	return p


## The hills sink away where the lap begins and ends, so both sides fit.
func _flat_ends(distance: float) -> float:
	return smoothstep(0.0, 160.0, distance) * smoothstep(0.0, 160.0, lap - distance)


# --- Obstacles, pads, ramps -----------------------------------------------------------

## Clears the road and puts down a new course.
func show_course(features: Array[TrackFeature]) -> void:
	for f: TrackFeature in _features.values():
		f.node.queue_free()
	_features.clear()
	_hidden.clear()
	for f in features:
		add_feature(f)


func add_feature(f: TrackFeature) -> void:
	var root: Node3D
	if _basic_meshes.has(f.kind):
		var mi := MeshInstance3D.new()
		mi.mesh = _basic_meshes[f.kind]
		root = mi
	else:
		root = Node3D.new()
		var model: Node3D
		if f.kind == _K.CAR:
			model = Models.make(TOWN_CARS[f.id % 4], { "Paint": CAR_PAINTS[f.id % 4 if f.id % 4 == 1 else (f.id * 7) % CAR_PAINTS.size()] })
		elif f.kind == _K.BUS:
			model = Models.make("bus", { "Paint": BUS_PAINTS[f.id % BUS_PAINTS.size()], "Trim": Palette.CREAM })
		else:
			model = Models.make(MODEL_NAMES[f.kind])
		model.scale = BIGGER.get(f.kind, Vector3.ONE)
		root.add_child(model)
		for part: String in ["Arm", "Jack"]:
			if model.has_node(part):
				f.moving_part = model.get_node(part)
		if f.drive != 0:
			model.add_child(_traffic_lights(f))
		if f.kind == _K.ITEM:
			model.add_child(_aura())
	root.transform = sample(f.distance, f.lane * LANE_WIDTH, f.base)
	add_child(root)
	f.node = root
	_features[f.id] = f


## Nothing may stand between the low camera and your car. Things you just passed
## vanish, cars and buses turn see-through. `sideways` = where the camera is.
func clear_view(distance: float, sideways: float, reach: float) -> void:
	for f: TrackFeature in _features.values():
		var behind := distance - f.position_now()
		var blocks := behind > f.half_length + 0.3 and behind < f.half_length + reach + 2.0 and absf(f.lane * LANE_WIDTH - sideways) < 2.4
		if blocks == _hidden.has(f.id) or f.kind == _K.ITEM or f.kind == _K.PAD or f.kind == _K.RAMP:
			continue
		if blocks:
			_hidden[f.id] = true
		else:
			_hidden.erase(f.id)
		if f.has_roof():
			for mi: MeshInstance3D in f.node.find_children("*", "MeshInstance3D", true, false):
				mi.material_override = _ghost if blocks else null
		elif f.kind != _K.BOXES: # (Those come and go by themselves.)
			f.node.visible = not blocks


## The end of a run: cars and buses between `eye` and `target` turn see-through.
func clear_shot(eye: Vector3, target: Vector3) -> void:
	for f: TrackFeature in _features.values():
		if not f.has_roof():
			continue
		var box := AABB(Vector3(-1.5, 0, -f.half_length - 0.3), Vector3(3.0, TrackFeature.ROOFS[f.kind] + 0.4, f.half_length * 2.0 + 0.6))
		var to_box := f.node.global_transform.affine_inverse()
		var blocks := box.has_point(to_box * eye) or box.intersects_segment(to_box * eye, to_box * target) != null
		if blocks != _hidden.has(f.id):
			if blocks:
				_hidden[f.id] = true
			else:
				_hidden.erase(f.id)
			for mi: MeshInstance3D in f.node.find_children("*", "MeshInstance3D", true, false):
				mi.material_override = _ghost if blocks else null


func remove_feature(feature_id: int) -> void:
	_hidden.erase(feature_id)
	if _features.has(feature_id):
		_features[feature_id].node.queue_free()
		_features.erase(feature_id)


func _pad_mesh() -> ArrayMesh:
	var m := LowPoly.new()
	m.box(Vector3(0, 0.03, 0), Vector3(2.3, 0.06, 3.4), Palette.BLUE)
	for i in 3:
		var z := 1.1 - i * 1.05
		for s: float in [-1.0, 1.0]:
			m.quad(Vector3(0, 0.08, z - 0.75), Vector3(s * 0.95, 0.08, z), Vector3(s * 0.95, 0.08, z + 0.45), Vector3(0, 0.08, z - 0.3), Palette.GLOW, Vector3.UP)
	return m.build(Palette.pad())


# --- Scenery ------------------------------------------------------------------------

func _build_props(from: float, to: float) -> void:
	for side: float in [-1.0, 1.0]:
		_build_houses(from, to, side)
		_build_street_things(from, to, side)
	_build_skyline(from, to)

	# Crossings with traffic lights, between the obstacles' busiest spots.
	var d := 130.0
	var lights: Array[Transform3D] = []
	while d < (lap if lap > 0.0 else length) - 60.0:
		_build_crosswalk(d)
		lights.append(_beside(d + 5.0, -1.0, ROAD_HALF + 1.0))
		d += 260.0
	_scatter(Models.mesh("traffic_light"), lights)

	var clouds: Array[Transform3D] = []
	d = from
	while d < to + (200.0 if lap == 0.0 else 0.0):
		var middle := sample(d).origin
		var at := Vector3(middle.x + _rng.randf_range(-130, 130), _rng.randf_range(58, 84), middle.z - maxf(0.0, d - to))
		clouds.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.3, 2.6)), at))
		d += 45.0
	_scatter(_cloud_mesh(), clouds, false)
	for at: float in [0.0, length] if lap == 0.0 else []:
		_build_gate(at)
		_build_line(at)


## An upright spot next to the road. Its +X points at the road, so lamps lean
## the right way. `out` is metres from the middle of the road.
func _beside(distance: float, side: float, out: float, lift := CURB_HEIGHT) -> Transform3D:
	var spot := sample(distance, side * out, lift)
	var across := Vector3(spot.basis.x.x, 0, spot.basis.x.z).normalized() * -side
	return Transform3D(Basis(across, Vector3.UP, across.cross(Vector3.UP)), spot.origin)


func _build_houses(from: float, to: float, side: float) -> void:
	const KINDS := { "bld_shop": 10.0, "bld_brownstone": 9.0, "bld_office": 11.0, "bld_garage": 12.0 }
	var spots := {}
	var d := from + _rng.randf_range(0.0, 6.0)
	var last := ""
	while d < to:
		var kind: String = KINDS.keys()[_rng.randi() % KINDS.size()]
		if kind == last or (kind == "bld_garage" and _rng.randf() < 0.5):
			continue
		last = kind
		var width: float = KINDS[kind]
		if lap > 0.0 and d + width > to:
			break
		var spot := _beside(d + width * 0.5, side, BUILDING_LINE, 0.0)
		# Houses face the road: their front (+Z) looks where +X points.
		spot.basis = Basis(spot.basis.y.cross(spot.basis.x), spot.basis.y, spot.basis.x)
		var key := [kind, _rng.randi() % WALLS.size(), _rng.randi() % AWNINGS.size()]
		if not spots.has(key):
			spots[key] = [] as Array[Transform3D]
		spots[key].append(spot)
		d += width + _rng.randf_range(0.2, 1.4)
	for key: Array in spots:
		_scatter(Models.mesh(key[0], { "Wall": WALLS[key[1]], "Awning": AWNINGS[key[2]] }), spots[key], false)


func _build_street_things(from: float, to: float, side: float) -> void:
	var lamps: Array[Transform3D] = []
	var trees: Array[Transform3D] = []
	var hydrants: Array[Transform3D] = []
	var benches: Array[Transform3D] = []
	var bins: Array[Transform3D] = []
	var stacks: Array[Transform3D] = []
	var stops: Array[Transform3D] = []
	var d := from + (0.0 if side < 0.0 else 15.0)
	while d < to - (20.0 if lap > 0.0 else 0.0):
		lamps.append(_beside(d, side, ROAD_HALF + 0.9))
		trees.append(_beside(d + 10.0, side, ROAD_HALF + 1.6))
		if _rng.randf() < 0.6:
			trees.append(_beside(d + 20.0, side, ROAD_HALF + 1.6))
		else:
			var seat := _beside(d + 20.0, side, ROAD_HALF + 2.6)
			seat.basis = seat.basis.rotated(Vector3.UP, PI * 0.5)
			benches.append(seat)
		if _rng.randf() < 0.5:
			hydrants.append(_beside(d + 5.0, side, ROAD_HALF + 0.9))
		elif _rng.randf() < 0.4:
			stacks.append(_beside(d + 5.0, side, ROAD_HALF + 1.0))
		if _rng.randf() < 0.45:
			bins.append(_beside(d + 1.6, side, ROAD_HALF + 1.0))
		if _rng.randf() < 0.16:
			var stop := _beside(d + 14.6, side, ROAD_HALF + 2.2)
			stop.basis = stop.basis.rotated(Vector3.UP, PI * 0.5)
			stops.append(stop)
		d += 30.0
	var flowers: Array[Transform3D] = []
	for i in int((to - from) / 7.0):
		var bed := _beside(from + i * 7.0 + _rng.randf() * 5.0, side, ROAD_HALF + _rng.randf_range(0.7, 2.0))
		bed.basis = bed.basis.rotated(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.9, 1.5))
		flowers.append(bed)
	_scatter(_flower_mesh(), flowers, false)
	_scatter(Models.mesh("street_lamp"), lamps)
	_scatter(Models.mesh("tree"), trees)
	_scatter(Models.mesh("hydrant"), hydrants)
	_scatter(Models.mesh("bench"), benches)
	_scatter(Models.mesh("bin"), bins)
	_scatter(Models.mesh("tyres"), stacks)
	_scatter(Models.mesh("bus_stop"), stops)


## A little bunch of flowers in the grass.
func _flower_mesh() -> ArrayMesh:
	var m := LowPoly.new()
	for f: Array in [[Vector3(0, 0, 0), Palette.WHITE], [Vector3(0.32, 0, 0.14), Palette.PINK], [Vector3(-0.2, 0, 0.3), Palette.YELLOW], [Vector3(0.1, 0, -0.32), Palette.PINK]]:
		m.box(f[0] + Vector3.UP * 0.1, Vector3(0.05, 0.2, 0.05), Palette.BLENDER["Leaf"])
		m.box(f[0] + Vector3.UP * 0.24, Vector3(0.2, 0.1, 0.2), f[1], Vector2(0.7, 0.7))
	return m.build()


## Hazy towers far away, so the city never seems to end.
func _build_skyline(from: float, to: float) -> void:
	var tower := LowPoly.new().box(Vector3(0, 0.5, 0), Vector3.ONE, Palette.SKYLINE)
	for i in 5:
		tower.box(Vector3(0, 0.2 + i * 0.16, 0), Vector3(1.01, 0.05, 1.01), Palette.SKYLINE.lightened(0.22))
	var spots: Array[Transform3D] = []
	var d := from
	while d < to + (240.0 if lap == 0.0 else 0.0): # (The end of a race has towers across the road.)
		var middle := sample(minf(d, to)).origin
		var z := middle.z - maxf(0.0, d - to)
		for side: float in [-1.0, 1.0]:
			for ring in 2:
				var x := _rng.randf_range(42.0, 80.0) if ring == 0 else _rng.randf_range(90.0, 190.0)
				if d > to:
					x = _rng.randf_range(0.0, 150.0)
				var size := Vector3(_rng.randf_range(14, 26), _rng.randf_range(24, 46) * (1.0 + ring * 0.5), _rng.randf_range(14, 26))
				spots.append(Transform3D(Basis.IDENTITY.scaled(size), Vector3(middle.x + side * x, 0, z + _rng.randf_range(-10, 10))))
		d += 34.0
	_scatter(tower.build(), spots, false)


## Many copies of one mesh, grouped by area so far groups can be skipped.
func _scatter(mesh: ArrayMesh, spots: Array[Transform3D], shadows := true) -> void:
	var groups := {}
	for spot in spots:
		var key := int(spot.origin.z / 200.0)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(spot)
	for group: Array in groups.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = group.size()
		for i in group.size():
			mm.set_instance_transform(i, group[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		if not shadows:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world.add_child(node)


func _build_gate(at: float, parent := _world) -> void:
	var m := LowPoly.new()
	var w := ROAD_HALF + 1.3
	for s: float in [-1.0, 1.0]:
		for i in 6:
			m.box(Vector3(s * w, 0.55 + i * 1.1, 0), Vector3(0.8, 1.1, 0.8), Palette.RED if i % 2 == 0 else Palette.CREAM)
		m.ball(Vector3(s * w, 7.4, 0), Vector3.ONE * 0.85, Palette.YELLOW, 8, 5)
	for row in 2:
		for c in 14:
			var cell := w * 2.0 / 14.0
			m.box(Vector3(-w + cell * (c + 0.5), 5.7 + row * 0.85, 0), Vector3(cell, 0.85, 0.6), Palette.WHITE if (row + c) % 2 == 0 else Palette.INK)
	var gate := m.node()
	gate.transform = sample(at)
	parent.add_child(gate)


func _cloud_mesh() -> ArrayMesh:
	var m := LowPoly.new()
	m.ball(Vector3(0, 0, 0), Vector3(5, 2.6, 3.4), Palette.WHITE, 8, 5)
	m.ball(Vector3(4.2, -0.5, 0.4), Vector3(3.4, 1.8, 2.6), Color("eaf5ff"), 7, 5)
	m.ball(Vector3(-4.0, -0.4, -0.3), Vector3(3.2, 1.9, 2.4), Color("dceeff"), 7, 5)
	return m.build(Palette.bright()) # Clouds are never in the shade.
