class_name Kart
extends Node3D
## Draws one RacerState as a wobbly toy car with a driver in it.
## The car and the driver are separate models. It never changes the race.

const DUCK_HEIGHT := 0.9 ## Ducking cars get this low and this narrow, so they fit under a pipe.
const DUCK_WIDTH := 2.05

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
var _tuck := 0.0        # 0..1, how deep it sits in somebody's slipstream.
var _shadow: MeshInstance3D
var _tag: Label3D
var _ghost: ShaderMaterial
var _faded := 0.0      # 1 = see-through, because it's in front of your view.

var _lane_tween: Tween
var _lane_target := 0
var _lean := 0.0
var _squash := 1.0
var _squash_speed := 0.0
var _tall := 2.0        # Metres, driver included.
var _wide := 2.0
var _low := 0.0         # 1 = ducking: flat, but no wider than normal.
var _last_lane := 0.0
var _roll := 0.0
var _wobble := 0.0      # 1 right after somebody landed on this one, then fades.
var _cheer := 0.0       # 1 right after hitting somebody: the driver jumps and spins.
var _clock := 0.0


func _ready() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	_build_effects()

	_stars = Node3D.new()
	_stars.position.y = 2.5
	_rig.add_child(_stars)
	for i in 5:
		var s := LowPoly.new().star(0.3, 0.09, Palette.YELLOW if i % 2 == 0 else Palette.WHITE).node(Palette.bright())
		s.position = Vector3(cos(TAU * i / 5.0), 0, sin(TAU * i / 5.0)) * 0.95
		_stars.add_child(s)
	_stars.visible = false

	_shadow = LowPoly.new().tube(Vector3.ZERO, 0.95, 0.95, 0.01, 12, Palette.INK).node(Palette.shadow())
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
	_tall = 1.0
	_wide = 1.0
	for mi: MeshInstance3D in _car.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh:
			var box := _to_car(mi) * mi.mesh.get_aabb()
			_tall = maxf(_tall, box.end.y)
			_wide = maxf(_wide, box.end.x * 2.0)
	_wheels.clear()
	_faded = 0.01 # Makes the next fade() start clean with the new meshes.
	for part: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		_wheels.append(_car.get_node(part))


func _to_car(part: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	while part != _car:
		out = part.transform * out
		part = part.get_parent()
	return out


## A friend's name over their car. "" = no name.
func name_tag(words: String) -> void:
	if _tag == null:
		_tag = Label3D.new()
		_tag.font = UiTheme.big_font()
		_tag.font_size = 64
		_tag.outline_size = 22
		_tag.outline_modulate = Palette.INK
		_tag.modulate = Palette.YELLOW
		_tag.pixel_size = 0.014
		_tag.position.y = 3.7
		_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tag.no_depth_test = true
		add_child(_tag)
	_tag.text = words
	_tag.visible = words != ""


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
	_cheer = 0.0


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
	_shadow.scale = Vector3(1.1, 1.0, 1.75) * clampf(1.0 - h * 0.12, 0.5, 1.0) # Always there: it glues the car to the road.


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


# --- Reactions, called by game.gd ------------------------------------------------

## A quick punch to the squash spring. Positive stretches, negative squishes.
func kick(amount: float) -> void:
	_squash_speed += amount


## Somebody used this one as a trampoline.
func wobble() -> void:
	_wobble = 1.0
	kick(-6.0)


## Hit somebody! The driver jumps out of the seat and spins around.
func cheer() -> void:
	if _cheer < 0.4: # Several hits at once are one party.
		_cheer = 1.0
		kick(7.0)


## Lean into something and come straight back (curb or a failed shove).
func nudge(dir: float) -> void:
	_start_lane_tween()
	_lane_tween.tween_property(self, "lane_visual", _lane_target + dir * 0.32, 0.07)
	_lane_tween.tween_property(self, "lane_visual", float(_lane_target), 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _hop_to(lane: int) -> void:
	_lane_target = lane
	_start_lane_tween()
	_lane_tween.tween_property(self, "lane_visual", float(lane), 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
		rest = minf(0.42, DUCK_HEIGHT / _tall)
	elif s.state == RacerState.State.SLAM:
		rest = 1.3
	# Small sub-steps keep the spring calm at any frame rate.
	var left := minf(dt, 0.1)
	while left > 0.0:
		var h := minf(left, 0.008)
		_squash_speed += ((rest - _squash) * 420.0 - _squash_speed * 17.0) * h
		_squash = clampf(_squash + _squash_speed * h, 0.18, 1.7)
		left -= h
	_low = lerpf(_low, 1.0 if s.state == RacerState.State.DUCK else 0.0, 1.0 - exp(-(30.0 if s.state == RacerState.State.DUCK else 9.0) * dt))
	var wide := lerpf(1.0 / sqrt(_squash), minf(1.0, DUCK_WIDTH / _wide), _low)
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
	if _wobble > 0.0:
		_wobble = maxf(0.0, _wobble - dt * 1.5)
		_rig.rotation.z += sin(_wobble * 24.0) * 0.3 * _wobble
		_rig.rotation.x += cos(_wobble * 19.0) * 0.1 * _wobble
	if s.effects & RacerState.Effect.SPRINGS:
		_rig.position.y += 0.34
	if s.effects & 1: # Barrel roll as the rocket starts and stops.
		_rig.rotation.z += sin(_clock * 6.0) * 0.15


func _animate_bits(s: RacerState, dt: float) -> void:
	_roll -= s.speed * dt / 0.5
	for i in _wheels.size():
		_wheels[i].basis = Basis(Vector3.BACK, sin(_clock * 13.0 + i * 1.9) * 0.1) * Basis(Vector3.RIGHT, _roll)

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
	_driver.position = seat + Vector3.UP * (absf(sin(_crash_progress(s) * PI * 2.0)) * 0.5 if crashed else 0.0)
	_animate_cheer(crashed or spinning, dt)
	_stars.visible = crashed
	_stars.scale = Vector3.ONE / _rig.scale
	_stars.rotation.y = _clock * 6.0
	_rocket.visible = s.effects & RacerState.Effect.ROCKET
	_bubble.visible = s.effects & RacerState.Effect.SHIELD
	_springs.visible = s.effects & RacerState.Effect.SPRINGS
	_springs.scale.y = 1.0 if s.grounded else 1.0 + clampf(s.vertical_speed * 0.05, 0.0, 0.7)
	_magnet.visible = s.effects & RacerState.Effect.MAGNET
	_magnet.position.y = 1.75 + sin(_clock * 5.0) * 0.08
	_magnet.rotation.y = sin(_clock * 3.0) * 0.5
	_paint.visible = s.effects & RacerState.Effect.PAINT
	_bubble.scale = Vector3.ONE * (1.0 + 0.04 * sin(_clock * 8.0))
	_flames.visible = _rush > 0.06
	_flames.scale = Vector3(1.0 + 0.35 * _rush, 1.0 + 0.35 * _rush, _rush * (1.5 + 0.8 * absf(sin(_clock * 40.0))))


const CHEER_TIME := 1.0
const CHEER_JUMP := 1.7

func _animate_cheer(stunned: bool, dt: float) -> void:
	if _cheer <= 0.0:
		return
	_cheer = 0.0 if stunned else maxf(0.0, _cheer - dt / CHEER_TIME)
	if _cheer == 0.0:
		_driver.rotation.y = 0.0
		_driver.scale = Vector3.ONE
		kick(-5.0) # Plop, back in the seat.
		return
	var k := 1.0 - _cheer
	_driver.position.y += sin(k * PI) * CHEER_JUMP
	_driver.rotation.y = TAU * 2.0 * smoothstep(0.05, 0.92, k)
	var tall := 1.0 + 0.22 * cos(k * TAU) # Long going up and down, round at the top.
	_driver.scale = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))
	_head.rotation.y = 0.0


# --- Building -----------------------------------------------------------------------

func _build_effects() -> void:
	_flames = Node3D.new()
	_flames.position = Vector3(0, 0.5, 1.2)
	var f := LowPoly.new()
	var back := Basis(Vector3.RIGHT, PI * 0.5)
	for s: float in [-0.22, 0.22]:
		f.tube(Vector3(s, 0, 0.5), 0.17, 0.0, 1.0, 6, Palette.ORANGE, back)
		f.tube(Vector3(s, 0.05, 0.36), 0.13, 0.0, 0.75, 6, Palette.YELLOW, back)
	_flames.add_child(f.node(Palette.bright()))
	_rig.add_child(_flames)

	_rocket = Models.make("rocket")
	_rocket.position = Vector3(0, 0.1, 0)
	_rocket.scale = Vector3.ONE * 1.25
	_rig.add_child(_rocket)

	_bubble = LowPoly.new().ball(Vector3(0, 0.85, 0), Vector3(1.45, 1.35, 1.9), Palette.GLOW, 12, 8).node(Palette.bubble())
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(_bubble)

	_springs = Node3D.new()
	_rig.add_child(_springs)
	for at: Vector3 in [Vector3(-0.8, -0.18, -0.9), Vector3(0.8, -0.18, -0.9), Vector3(-0.8, -0.18, 0.9), Vector3(0.8, -0.18, 0.9)]:
		var coil := MeshInstance3D.new()
		coil.mesh = Models.mesh("spring")
		coil.position = at
		coil.scale = Vector3(0.62, 0.42, 0.62)
		_springs.add_child(coil)

	_magnet = Models.make("magnet") # Behind the driver, so it never hides the road.
	_magnet.position.z = 1.35
	_magnet.scale = Vector3.ONE * 0.75
	_rig.add_child(_magnet)

	_paint = Node3D.new()
	_rig.add_child(_paint)
	var blobs := LowPoly.new()
	blobs.ball(Vector3(0.12, 1.75, 0.0), Vector3(0.5, 0.2, 0.5), Palette.PURPLE, 8, 5)
	blobs.ball(Vector3(-0.3, 1.45, 0.25), Vector3(0.22, 0.32, 0.2), Palette.LIME, 7, 5)
	blobs.ball(Vector3(0.3, 0.95, 0.75), Vector3(0.34, 0.14, 0.3), Palette.PINK, 7, 5)
	_paint.add_child(blobs.node())

	_wind = SpeedFx.new()
	add_child(_wind)
