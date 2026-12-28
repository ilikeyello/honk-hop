class_name Kart
extends Node3D
## Draws one RacerState as a wobbly toy car with a driver in it.
## The car and the driver are separate models. It never changes the race.

var lane_visual := 0.0 ## Smooth sideways position, in lanes.

var _rig: Node3D        # Everything that leans, squashes and spins.
var _head: Node3D
var _wheels: Array[Node3D] = []
var _stars: Node3D
var _flames: Node3D
var _car: Node3D
var _driver: Node3D
var _look := {}
var _rocket: Node3D
var _bubble: Node3D
var _springs: Node3D
var _magnet: Node3D
var _paint: Node3D
var _wind: SpeedFx
var _rush := 0.0        # 0..1, how hard the car is boosting.
var _tucked := 0.0
var _tuck := 0.0        # 0..1, how deep it sits in somebody's slipstream.
var _shadow: MeshInstance3D
var _ghost: ShaderMaterial
var _faded := 0.0      # 1 = see-through, because it's in front of your view.

var _lane_tween: Tween
var _lane_target := 0
var _lean := 0.0
var _squash := 1.0
var _squash_speed := 0.0
var _last_lane := 0.0
var _roll := 0.0
var _wobble := 0.0      # 1 right after somebody landed on this one, then fades.
var _clock := 0.0


func _ready() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	_build_effects()

	_stars = Node3D.new()
	_stars.position.y = 3.6
	_rig.add_child(_stars)
	for i in 4:
		var s := Fx.star_mesh(Palette.YELLOW if i % 2 == 0 else Palette.WHITE).node(Palette.bright())
		s.position = Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0)) * 1.3
		_stars.add_child(s)
	_stars.visible = false

	_shadow = Blocks.new().box(Vector3.ZERO, Vector3(2.8, 0.01, 4.8), Palette.INK).node(Palette.shadow())
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)


## Puts a driver in a car. See Catalog.look() for what `look` holds.
func dress(look: Dictionary) -> void:
	if look == _look:
		return
	_look = look
	if _car:
		_car.free()
	_car = Models.car(look)
	_rig.add_child(_car)
	_driver = Models.driver(look)
	_driver.position = _car.get_node("Seat").position
	_car.add_child(_driver)
	_head = _driver.get_node("Head")
	_wheels.clear()
	_faded = 0.01 # Makes the next fade() start clean with the new meshes.
	for part: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		_wheels.append(_car.get_node(part))


## Snap everything back for a new race.
func reset(state: RacerState) -> void:
	if _lane_tween:
		_lane_tween.kill()
	_lane_target = state.lane_index
	lane_visual = state.lane_index
	_last_lane = lane_visual
	_lean = 0.0
	_squash = 1.0
	_squash_speed = 0.0


## `rival` = metres to the car whose slipstream we're in, `pace` = 0..1 speed
## built up by dodging.
func draw_state(s: RacerState, track: Track, tick_fraction: float, rival: float, pace: float, dt: float) -> void:
	_clock += dt
	if s.lane_index != _lane_target:
		_hop_to(s.lane_index)
	var d := lerpf(s.prev_distance, s.track_distance, tick_fraction)
	var h := lerpf(s.prev_height, s.height, tick_fraction)
	transform = track.sample(d, lane_visual * Track.LANE_WIDTH, h)

	var boosting := s.effects & (RacerState.Effect.BOOST | RacerState.Effect.ROCKET) != 0
	_rush = lerpf(_rush, 1.0 if boosting else 0.0, 1.0 - exp(-9.0 * dt))
	_tuck = lerpf(_tuck, s.draft, 1.0 - exp(-9.0 * dt))
	_wind.draw_wind(s.draft, boosting, pace, rival, dt)
	_animate_squash(s, dt)
	_animate_rig(s, dt)
	_animate_bits(s, dt)

	_shadow.position.y = 0.05 - h
	_shadow.scale = Vector3.ONE * clampf(1.0 - h * 0.12, 0.5, 1.0)
	_shadow.visible = h > 0.25


## A rival between you and the camera turns see-through, so you can always see
## your own car.
func fade(in_the_way: bool, dt: float) -> void:
	var before := _faded
	_faded = move_toward(_faded, 1.0 if in_the_way else 0.0, dt * 6.0)
	if is_equal_approx(before, _faded):
		return
	if _ghost == null:
		_ghost = Palette.ghost()
	_ghost.set_shader_parameter(&"keep", lerpf(1.0, 0.2, _faded))
	var cover: Material = _ghost if _faded > 0.0 else null
	for mi: MeshInstance3D in _rig.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = cover
	_wind.transparency_scale = 1.0 - _faded


# --- Reactions, called by game.gd ------------------------------------------------

## A quick punch to the squash spring. Positive stretches, negative squishes.
func kick(amount: float) -> void:
	_squash_speed += amount


## Somebody used this one as a trampoline.
func wobble() -> void:
	_wobble = 1.0
	kick(-6.0)


## Lean into something and come straight back (curb or a failed shove).
func nudge(dir: float) -> void:
	_start_lane_tween()
	_lane_tween.tween_property(self, "lane_visual", _lane_target + dir * 0.32, 0.07)
	_lane_tween.tween_property(self, "lane_visual", float(_lane_target), 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _hop_to(lane: int) -> void:
	_lane_target = lane
	_start_lane_tween()
	_lane_tween.tween_property(self, "lane_visual", float(lane), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	kick(4.5)


func _start_lane_tween() -> void:
	if _lane_tween:
		_lane_tween.kill()
	_lane_tween = create_tween()


# --- Animation --------------------------------------------------------------------

func _animate_squash(s: RacerState, dt: float) -> void:
	var rest := 1.0
	if s.state == RacerState.State.FLAT and _crash_progress(s) < 0.62:
		rest = 0.24 # Pancake! It springs back near the end.
	elif s.state == RacerState.State.DUCK:
		rest = 0.45
	elif s.state == RacerState.State.SLAM:
		rest = 1.3
	# Small sub-steps keep the spring calm at any frame rate.
	var left := minf(dt, 0.1)
	while left > 0.0:
		var h := minf(left, 0.008)
		_squash_speed += ((rest - _squash) * 420.0 - _squash_speed * 17.0) * h
		_squash = clampf(_squash + _squash_speed * h, 0.18, 1.7)
		left -= h
	var wide := 1.0 / sqrt(_squash)
	# In a crash the nose crumples first, like an accordion.
	var crumple := 1.0
	if s.state == RacerState.State.FLAT:
		crumple = lerpf(0.5, 1.0, smoothstep(0.0, 0.5, _crash_progress(s)))
	# Boosting stretches the car out, drafting makes it duck into the wind.
	var long := crumple * (1.0 + 0.16 * _rush + 0.05 * _tuck)
	_rig.scale = Vector3(wide * (1.0 - 0.06 * _rush), _squash * (1.0 - 0.1 * _tuck), wide * long)


func _crash_progress(s: RacerState) -> float:
	return clampf(s.state_time / s.stun_total, 0.0, 1.0)


func _animate_rig(s: RacerState, dt: float) -> void:
	var slide := (lane_visual - _last_lane) / maxf(dt, 0.001)
	_last_lane = lane_visual
	_lean = lerpf(_lean, clampf(slide * 0.06, -0.5, 0.5), 1.0 - exp(-24.0 * dt))
	var pitch := 0.0
	if not s.grounded and s.state != RacerState.State.SLAM:
		pitch = clampf(s.vertical_speed * 0.035, -0.35, 0.4)
	var yaw := -_lean * 0.7
	var roll := 0.0
	if s.state == RacerState.State.SPIN:
		# One quick, flat spin-out, sliding on its tyres.
		var k := _crash_progress(s)
		yaw = TAU * (1.0 - pow(1.0 - k, 1.8))
		roll = sin(k * PI) * 0.22
	elif s.state == RacerState.State.FLAT:
		# Tail kicks up as the nose hits, then slams down.
		pitch = -0.75 * (1.0 - smoothstep(0.0, 0.22, _crash_progress(s)))
	# Front wheels lift off in a boost. The deeper the slipstream, the more it rattles.
	if s.grounded and not s.is_stunned():
		pitch += 0.17 * _rush - 0.05 * _tuck
	var shiver := sin(_clock * 45.0) * (0.012 + 0.03 * _tuck + 0.015 * _rush)
	_rig.rotation = Vector3(pitch, yaw, -_lean + shiver + roll)
	_rig.position.y = absf(sin(_clock * 14.0)) * 0.04
	# Ducking: the driver slides down into the car.
	_tucked = lerpf(_tucked, 1.0 if s.state == RacerState.State.DUCK else 0.0, 1.0 - exp(-30.0 * dt))
	if _wobble > 0.0:
		_wobble = maxf(0.0, _wobble - dt * 1.5)
		_rig.rotation.z += sin(_wobble * 24.0) * 0.3 * _wobble
		_rig.rotation.x += cos(_wobble * 19.0) * 0.1 * _wobble
	if s.effects & RacerState.Effect.SPRINGS:
		_rig.position.y += 0.4
	if s.effects & 1: # Barrel roll as the rocket starts and stops.
		_rig.rotation.z += sin(_clock * 6.0) * 0.15


func _animate_bits(s: RacerState, dt: float) -> void:
	_roll -= s.speed * dt * 0.5
	for wheel in _wheels: # Block wheels turn in quarter steps, so they stay on the grid.
		wheel.basis = Basis(Vector3.RIGHT, floorf(_roll) * PI * 0.5)

	var crashed := s.state == RacerState.State.FLAT
	var spinning := s.state == RacerState.State.SPIN
	# The driver bobs along, peeks back now and then, and gets thrown about.
	var peek := smoothstep(0.86, 0.95, sin(_clock * 0.9 + s.id * 2.1)) * 2.6
	var turn := peek
	if crashed:
		turn = _clock * 14.0
	elif spinning:
		turn = -1.0
	_head.rotation = Vector3(sin(_clock * 11.0) * 0.05 + 0.3 * _rush - 0.3 * _tuck, turn, sin(_clock * 8.0) * 0.07 + _lean * 0.6)
	var seat: Vector3 = _car.get_node("Seat").position
	_driver.position = seat + Vector3.UP * (absf(sin(_crash_progress(s) * PI * 2.0)) * 0.5 if crashed else -0.8 * _tucked)
	_stars.visible = crashed
	_stars.scale = Vector3.ONE / _rig.scale
	_stars.rotation.y = _clock * 6.0
	_rocket.visible = s.effects & RacerState.Effect.ROCKET
	_bubble.visible = s.effects & RacerState.Effect.SHIELD
	_springs.visible = s.effects & RacerState.Effect.SPRINGS
	_springs.scale.y = 1.0 if s.grounded else 1.0 + clampf(s.vertical_speed * 0.05, 0.0, 0.7)
	_magnet.visible = s.effects & RacerState.Effect.MAGNET
	_magnet.position.y = 3.7 + sin(_clock * 5.0) * 0.1
	_magnet.rotation.y = sin(_clock * 3.0) * 0.5
	_paint.visible = s.effects & RacerState.Effect.PAINT
	_bubble.scale = Vector3.ONE * (1.0 + 0.04 * sin(_clock * 8.0))
	_flames.visible = _rush > 0.06
	_flames.scale = Vector3(1.0 + 0.35 * _rush, 1.0 + 0.35 * _rush, _rush * (1.5 + 0.8 * absf(sin(_clock * 40.0))))


# --- Building -----------------------------------------------------------------------

func _build_effects() -> void:
	_flames = Node3D.new()
	_flames.position = Vector3(0, 0.6, 2.6)
	var f := Blocks.new()
	for s: float in [-0.5, 0.5]:
		f.box(Vector3(s, 0, 0.2), Vector3(0.4, 0.4, 0.4), Palette.YELLOW)
		f.box(Vector3(s, 0, 0.6), Vector3(0.4, 0.4, 0.4), Palette.ORANGE)
		f.box(Vector3(s, 0, 0.9), Vector3(0.2, 0.2, 0.2), Palette.RED)
	_flames.add_child(f.node(Palette.bright()))
	_rig.add_child(_flames)

	_rocket = Models.make("rocket")
	_rocket.position.y = -0.3
	_rig.add_child(_rocket)

	_bubble = Blocks.new().cubes(Blocks.blob(Vector3i(20, 20, 32), Palette.GLOW), Models.VOXEL, Vector3(0.5, 7.5, 0.5)).node(Palette.bubble())
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(_bubble)

	_springs = Node3D.new()
	_rig.add_child(_springs)
	for x: float in [-1.1, 1.1]:
		for z: float in [-1.4, 1.4]:
			var coil := MeshInstance3D.new()
			coil.mesh = Models.mesh("spring_small")
			coil.position = Vector3(x, -0.4, z)
			_springs.add_child(coil)

	_magnet = Models.make("magnet_small")
	_rig.add_child(_magnet)

	_paint = Node3D.new()
	_rig.add_child(_paint)
	var blobs := Blocks.new()
	blobs.box(Vector3(0, 3.1, 0), Vector3(1.4, 0.2, 1.4), Palette.PURPLE)
	blobs.box(Vector3(0.8, 2.6, 0.2), Vector3(0.2, 1.0, 0.6), Palette.PURPLE)
	blobs.box(Vector3(-0.3, 2.4, 0.9), Vector3(0.8, 1.0, 0.2), Palette.LIME)
	blobs.box(Vector3(0.2, 1.7, 1.6), Vector3(1.4, 0.2, 0.8), Palette.PINK)
	_paint.add_child(blobs.node())

	_wind = SpeedFx.new()
	add_child(_wind)
