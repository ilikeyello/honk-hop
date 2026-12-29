class_name Coins
extends Node3D
## Coins (or wrenches, in Escape) for THIS player only. They are not part of RaceSim, so in an online
## race everyone sees and collects their own, and nobody can steal yours.

signal collected(at: Vector3, worth: int)

const REACH := 1.0
const SHOW_AHEAD := 110.0
const SIZE := 1.4

var picked := 0

var _streak := 0
var _tilt := Basis.IDENTITY

var _track: Track
var _coins: Array[Vector3] = [] # x = distance, y = lane, z = height. Sorted by distance.
var _taken: Array[bool] = []
var _shown_from := 0 # Every coin before this one is behind us.
var _mm := MultiMesh.new()


func _ready() -> void:
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = Models.mesh("coin")
	_mm.instance_count = 80
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mm
	node.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Lays coins where a good driver would go: over jumps, under gates, off ramps.
func place(track: Track, features: Array[TrackFeature], wrenches := false) -> void:
	_mm.mesh = Models.mesh("wrench" if wrenches else "coin")
	_tilt = (Basis(Vector3.BACK, 0.5) if wrenches else Basis.IDENTITY).scaled(Vector3.ONE * (SIZE * 1.2 if wrenches else SIZE))
	_track = track
	_shown_from = 0
	picked = 0
	_streak = 0
	_coins.clear()
	_taken.clear()
	add(features)


## Coins for the next bit of road.
func add(features: Array[TrackFeature]) -> void:
	if _shown_from > 0: # Forget the ones behind us.
		_coins = _coins.slice(_shown_from)
		_taken = _taken.slice(_shown_from)
		_shown_from = 0
	var had := _coins.size()
	var rows := {}
	var pieces := {}
	for f in features:
		if not pieces.has(f.piece):
			pieces[f.piece] = []
		pieces[f.piece].append(f)
		if f.row < 0:
			continue # Moving traffic.
		if not rows.has(f.row):
			rows[f.row] = []
		rows[f.row].append(f)
	for row: Array in rows.values():
		var ramp: TrackFeature = null
		var easy: Array[TrackFeature] = []
		for f: TrackFeature in row:
			if f.kind == TrackFeature.Kind.RAMP:
				ramp = f
			elif f.has_roof():
				continue
			elif f.solve() == TrackFeature.Solve.JUMP or f.solve() == TrackFeature.Solve.DUCK or f.solve() == TrackFeature.Solve.EITHER:
				easy.append(f)
		if ramp:
			_place_route(ramp, pieces[ramp.piece])
		elif randf() < 0.6:
			if easy.is_empty():
				var lane := randi_range(-1, 1)
				for i in 4:
					_coins.append(Vector3(row[0].distance + 9.0 + i * 2.2, lane, 0.7))
			else:
				var f: TrackFeature = easy.pick_random()
				if f.solve() == TrackFeature.Solve.DUCK:
					for i in 5:
						_coins.append(Vector3(f.distance - 4.4 + i * 2.2, f.lane, 0.5))
				else:
					for i in 5:
						_coins.append(Vector3(f.distance - 5.0 + i * 2.5, f.lane, 2.4 - absf(i - 2.0) * 0.55))
	var fresh := _coins.slice(had)
	fresh.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	_coins = _coins.slice(0, had) + fresh
	_taken.resize(_coins.size())


## Along the perfect flight, then over the roofs: only for good launches.
func _place_route(ramp: TrackFeature, row: Array) -> void:
	var top := ramp.distance + TrackFeature.RAMP_LENGTH * 0.5
	for i in 6:
		var t := 0.1 + i * 0.12
		_coins.append(Vector3(top + t * 30.0, ramp.lane, 0.7 + TrackFeature.RAMP_HEIGHT + 12.0 * t - 13.0 * t * t))
	for f: TrackFeature in row:
		if f.kind == TrackFeature.Kind.BUS and f.drive == 0 and f.distance > top + 28.0:
			for i in 4:
				_coins.append(Vector3(f.distance - 4.0 + i * 2.6, f.lane, TrackFeature.ROOFS[f.kind] + 0.7))


func update(me: RacerState, clock: float, dt: float) -> void:
	var shown := 0
	var spin := Basis(Vector3.UP, clock * 4.0) * _tilt
	# High up on springs or a rocket, the coins in your lane jump up to you.
	var lifts := me.finish_time < 0.0 and (me.high_jump or me.spring_time > 0.0 or me.rocket_time > 0.0) and me.height > 0.4
	var pulls := me.magnet_time > 0.0 and me.finish_time < 0.0
	for i in range(_shown_from, _coins.size()):
		var c := _coins[i]
		var gap := c.x - me.track_distance
		if gap < -6.0 or _taken[i]:
			if i == _shown_from:
				_shown_from += 1
			continue
		if gap > SHOW_AHEAD or shown >= _mm.instance_count:
			break
		if pulls and gap < 20.0:
			# The magnet drags coins over, from any lane and any height.
			var pull := 1.0 - exp(-9.0 * dt)
			c = c.lerp(Vector3(me.track_distance + 0.5, me.lane_index, me.height + 0.7), pull)
			_coins[i] = c
			gap = c.x - me.track_distance
		elif lifts and gap < 9.0 and absf(c.y - me.lane_index) < 0.4 and c.z < me.height + 0.7:
			c.z = lerpf(c.z, me.height + 0.7, 1.0 - exp(-14.0 * dt))
			_coins[i] = c
		var where := _track.sample(c.x, c.y * Track.LANE_WIDTH, c.z)
		var near := absf(gap) < 1.6 and absf(c.y - me.lane_index) < 0.4
		if near and (lifts or absf(c.z - 0.7 - me.height) < REACH) and me.finish_time < 0.0:
			_taken[i] = true
			_streak += 1
			var worth := 2 if me.perks.coins and _streak % 4 == 0 else 1
			picked += worth
			collected.emit(where.origin, worth)
			continue
		where.basis = where.basis * spin
		_mm.set_instance_transform(shown, where)
		shown += 1
	_mm.visible_instance_count = shown
