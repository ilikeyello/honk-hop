class_name CopCar
extends Node3D
## The police in an Escape run. Only for show: RaceSim decides when they've got
## you. They're right behind you at the start, drop back when you drive well, and
## come back with lights and siren when you bump into something.

signal struck(kind: int, at: Vector3) ## Your power-up hit them.

const FAR := 26.0      ## Metres behind you when all is well (out of view).
const CLOSE := 5.2     ## Metres behind you when they've nearly got you.
const PARKED := 3.6    ## Metres behind you when it's over.
const START_SHOW := 2.6 ## Seconds you see them at the start.
const THROW_TIME := 0.32 ## Seconds until your power-up reaches them.
const SPIN_TIME := 1.1
const LENGTH := 2.4    ## Half a police car.

var near := 1.0        ## 0 = far away, 1 = right behind you. The camera uses it too.

var _model: Node3D
var _lane := 0.0
var _goal := 0
var _height := 0.0
var _fall := 0.0
var _clock := 0.0
var _shot: Node3D       # What you threw at them.
var _shot_kind := -1
var _shot_time := 0.0
var _spin := 0.0       # 1 = just got hit, then spins out until 0.
var _hit := {}         # Things they already drove through.
var _siren := AudioStreamPlayer.new()
var _sfx: Sfx


func _init(sfx: Sfx) -> void:
	_sfx = sfx


func _ready() -> void:
	_model = Models.make("car_police", { "Paint": Color("272b3d") })
	add_child(_model)
	_siren.stream = Sfx.SOUNDS[&"siren"]
	add_child(_siren)
	visible = false


func reset() -> void:
	near = 1.0
	_lane = 0.0
	_goal = 0
	_height = 0.0
	_fall = 0.0
	_hit.clear()
	_drop_shot()
	_spin = 0.0
	visible = true


## Gone, right now.
func shake_off() -> void:
	near = 0.0
	_drop_shot()
	_spin = 0.0


## You used a power-up on them. RaceSim already let you off the hook.
func hit(kind: int) -> void:
	_drop_shot()
	_shot_kind = kind
	_shot_time = 0.0
	_shot = Models.make("puddle" if kind == Items.Kind.SPILL else Items.MODELS[kind]) if kind != Items.Kind.HORN else Node3D.new()
	get_parent().add_child(_shot)


func _drop_shot() -> void:
	if _shot:
		_shot.queue_free()
		_shot = null


func stop() -> void:
	_drop_shot()
	visible = false
	near = 0.0
	_siren.stop()


## `at` = where you are, in metres.
func chase(sim: RaceSim, track: Track, at: float, dt: float) -> void:
	var me := sim.racers[0]
	var over := me.finish_time >= 0.0
	var wanted := 1.0 if over or _shot or _spin > 0.4 or sim.chase > 0.0 or sim.time < START_SHOW else 0.0
	near = lerpf(near, wanted, 1.0 - exp(-(4.5 if wanted > near else 1.1) * dt))
	_spin = maxf(0.0, _spin - dt / SPIN_TIME)
	visible = near > 0.02
	if visible:
		var spot := at - lerpf(FAR, PARKED if over else CLOSE, near)
		_steer(sim, me.lane_index, spot, over, dt)
		_climb(sim, spot, dt)
		_model.rotation.z = clampf((_lane - _goal) * 0.12, -0.12, 0.12)
		_model.rotation.y = clampf((_lane - _goal) * 0.5, -0.4, 0.4)
		if _spin > 0.0: # Round and round, and a little hop.
			_model.rotation.y = TAU * 3.0 * _spin * _spin
			_model.rotation.z = sin(_spin * PI) * 0.25
		_model.position.y = sin(clampf((1.0 - _spin) * 2.5, 0.0, 1.0) * PI) * 0.9 if _spin > 0.0 else 0.0
		transform = track.sample(spot, _lane * Track.LANE_WIDTH, _height)
		if _shot:
			_throw(track.sample(at, me.lane_index * Track.LANE_WIDTH, me.height), dt)
		for f in sim.features: # Cones and crates don't stop the police.
			if f.lane == roundi(_lane) and not f.has_roof() and f.is_hazard() and not _hit.has(f.id) and absf(f.position_now() - spot) < LENGTH and _height < 0.5:
				_hit[f.id] = true
				track.knock(f.id, 1.0 if randf() < 0.5 else -1.0)
	_flash(dt)


## From you to them. Oil stays on the road, everything else flies.
func _throw(from: Transform3D, dt: float) -> void:
	_shot_time += dt / THROW_TIME
	var k := minf(_shot_time, 1.0)
	var oil := _shot_kind == Items.Kind.SPILL
	var up := 0.04 if oil else 1.1 + sin(k * PI) * 1.4
	_shot.transform = Transform3D(from.basis, from.origin.lerp(transform.origin, k) + Vector3.UP * up)
	if not oil:
		_shot.rotate_object_local(Vector3.RIGHT, _shot_time * 9.0)
		_shot.scale_object_local(Vector3.ONE * 1.5)
	if _shot_time >= 1.0:
		_drop_shot()
		_spin = 1.0
		struck.emit(_shot_kind, global_position + Vector3.UP)


## Your lane, but a little later. If a bus is in the way: the lane next to it.
func _steer(sim: RaceSim, lane: int, spot: float, over: bool, dt: float) -> void:
	var best := 99.0
	for l: int in [-1, 0, 1]:
		var cost := absf(l - lane) + absf(l - _lane) * 0.3
		if _roof(sim, l, spot, 3.0 if over else 9.0) > 0.0:
			cost += 5.0
		if cost < best:
			best = cost
			_goal = l
	_lane = lerpf(_lane, _goal, 1.0 - exp(-7.0 * dt))


## How high the traffic in that lane is, from their back bumper to `ahead` metres in front.
func _roof(sim: RaceSim, lane: int, spot: float, ahead: float) -> float:
	var high := 0.0
	for f in sim.features:
		if f.lane == lane and f.has_roof():
			var gap := f.position_now() - spot
			if gap > -f.half_length - LENGTH and gap < f.half_length + ahead:
				high = maxf(high, TrackFeature.ROOFS[f.kind])
	return high


## No free lane? Then hop over it.
func _climb(sim: RaceSim, spot: float, dt: float) -> void:
	var ground := _roof(sim, roundi(_lane), spot, 3.5)
	if ground > _height:
		_height = lerpf(_height, ground + 0.1, 1.0 - exp(-14.0 * dt))
		_fall = 0.0
	else:
		_fall += Tuning.num("gravity") * dt
		_height = maxf(ground, _height - _fall * dt)
		if _height <= ground:
			_fall = 0.0


func _flash(dt: float) -> void:
	_clock += dt / maxf(Engine.time_scale, 0.1)
	var red := fmod(_clock, 0.36) < 0.18
	for part: Array in [["LampRed", red, Palette.RED.lightened(0.25)], ["LampBlue", not red, Palette.BLUE.lightened(0.35)]]:
		var lamp: MeshInstance3D = _model.get_node(part[0])
		lamp.material_override = Palette.solid(part[2] if part[1] else part[2].darkened(0.65), part[1])
	_siren.volume_db = linear_to_db(maxf(near * near * 0.4, 0.001))
	if near > 0.25 and not _siren.playing and not _sfx.muted:
		_siren.play()
	elif near < 0.05 or _sfx.muted:
		_siren.stop()
