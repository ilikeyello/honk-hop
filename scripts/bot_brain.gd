class_name BotBrain
extends RefCounted
## A silly driver. It reads the road like a person would: pick a lane,
## then jump or duck in time. Lower skill = more mistakes and worse timing.
## It only ever talks to the race through RaceSim.command().

const LOOK_SECONDS := 1.15

var id := 0
var skill := 0.85       ## Chance to handle a row properly.
var mischief := 0.3     ## How often it goes looking for trouble.
var base_pace := 1.0

var _rng := RandomNumberGenerator.new()
var _think_in := 0.0
var _hold_item := 2.0
var _wait := 0.0        ## Short pause between moves, like a thumb.
var _judged := -2       ## Obstacle it has already judged.
var _asleep := false    ## Missed this one. Oops!
var _late := 0.0        ## Timing error for this row, in seconds.
var _ramp_id := -1
var _wants_launch := false ## Going for the timed jump on this ramp.
var _start_at := -1.0
var _blinded := false   ## Paint on the visor.
var _jumping := -1      ## The obstacle it is jumping over right now.
var _stomp := false     ## Jumped to squash somebody.
var _dodge_id := -1     ## Attack it has already thought about.
var _dodge_at := 0.0    ## Seconds before the hit when it moves. 0 = won't notice.


func _init(racer_id: int, new_skill: float, new_mischief: float, pace: float, seed_value: int) -> void:
	id = racer_id
	skill = new_skill
	mischief = new_mischief
	base_pace = pace
	_rng.seed = seed_value


func _real_skill() -> float:
	var s := clampf(skill + (Tuning.num("bot_skill") - 0.5) * 0.3, 0.0, 1.0) if id != 0 else skill
	return s * 0.75 if _blinded else s


func think(sim: RaceSim, dt: float) -> void:
	var me := sim.racers[id]
	if not sim.running:
		_plan_start(sim)
		return
	if me.finish_time >= 0.0:
		return
	if id != 0:
		me.pace = base_pace + (Tuning.num("bot_skill") - 0.5) * 0.12
		# Bots wait a little if you fall far behind. They never slow down for a close race.
		me.pace -= 0.06 * clampf((me.track_distance - sim.racers[0].track_distance - 25.0) / 40.0, 0.0, 1.0)
	if me.is_stunned():
		return
	_blinded = me.paint_time > 0.0
	_think_about_item(sim, me, dt)
	_dodge_attack(sim, me)
	_wait -= dt
	if _wait > 0.0:
		return
	if not me.grounded and _finish_jump(sim, me):
		return
	_time_ramp(sim, me)
	if _run_on_roofs(sim, me) or _dodge(sim, me):
		return
	_think_in -= dt
	if _think_in <= 0.0:
		_think_in = _rng.randf_range(0.25, 0.7)
		_look_for_fun(sim, me)


## In the air: swipe down onto a rival, or to be ready for the next obstacle.
func _finish_jump(sim: RaceSim, me: RacerState) -> bool:
	if me.state != RacerState.State.AIR or me.height < 0.5 or me.rocket_time > 0.0:
		return false
	if _stomp and me.vertical_speed < 2.0:
		for o in sim.racers:
			var gap := o.track_distance - me.track_distance
			if o != me and o.lane_index == me.lane_index and gap > -1.0 and gap < 3.4:
				_stomp = false
				_send(sim, RaceSim.Command.DOWN)
				return true
	if me.height > 2.2 or _rng.randf() > _real_skill():
		return false
	var next: TrackFeature = _threats(sim, me).get(me.lane_index)
	if next == null or next.has_roof() or next.id == _jumping:
		return false
	var front := sim.front_gap(next, me)
	var g := Tuning.num("gravity") * me.weight
	var landing := (me.vertical_speed + sqrt(me.vertical_speed * me.vertical_speed + 2.0 * g * me.height)) / g
	var there := maxf(front, 0.0) / maxf(me.speed - next.speed, 5.0)
	var height := me.height + me.vertical_speed * there - 0.5 * g * there * there
	if height > TrackFeature.CLEAR_HEIGHTS[next.kind] + 0.1:
		return false # Already flying over it.
	var enough := 1.0 if next.solve() == TrackFeature.Solve.DUCK or next.solve() == TrackFeature.Solve.EITHER else me.speed * 0.24
	if front > enough and there < landing + 0.3:
		_send(sim, RaceSim.Command.DOWN)
		return true
	return false


func _plan_start(sim: RaceSim) -> void:
	if _start_at < 0.0:
		_start_at = 0.1 if _rng.randf() < _real_skill() * 0.7 else 5.0
	if sim.countdown < _start_at and _start_at < 1.0:
		sim.command(id, RaceSim.Command.UP)
		_start_at = 5.0


func _send(sim: RaceSim, cmd: RaceSim.Command) -> void:
	sim.command(id, cmd)
	_wait = 0.13


# --- Obstacles ----------------------------------------------------------------

## The first thing in each lane that this racer would run into.
func _threats(sim: RaceSim, me: RacerState) -> Dictionary:
	var out := {}
	for f in sim.near_features():
		var look := (me.speed - f.speed) * LOOK_SECONDS
		if not f.is_hazard() or f.is_gone(sim.time) or f.can_drive_on(me.height):
			continue
		if f.speed > me.speed:
			continue # Pulling away from us.
		var front := sim.front_gap(f, me)
		if front > look or (sim.gap_to(f, me) < -1.0 if not f.has_roof() else front < -f.half_length * 2.0 - 1.6):
			continue
		if _wants_launch and f.has_roof() and f.lane == me.lane_index:
			continue # We'll fly over that one!
		if not out.has(f.lane) or sim.front_gap(out[f.lane], me) > front:
			out[f.lane] = f
	return out


## Returns true while it's busy with an obstacle.
func _dodge(sim: RaceSim, me: RacerState) -> bool:
	var threats := _threats(sim, me)
	if not threats.has(me.lane_index):
		return false
	var mine: TrackFeature = threats[me.lane_index]
	if mine.id != _judged:
		_judged = mine.id
		_asleep = _rng.randf() > _real_skill()
		_late = _rng.randf_range(-1.0, 1.0) * (1.0 - _real_skill()) * 0.3 + _rng.randf_range(0.0, 0.1)
	if _asleep:
		return true

	var best := me.lane_index
	var best_cost := _cost(sim, me, threats, best)
	for dir: int in [-1, 1]:
		var lane := me.lane_index + dir
		while absi(lane) <= 1 and sim.vehicle_beside(me, lane) == null:
			var cost := _cost(sim, me, threats, lane)
			if cost < best_cost:
				best_cost = cost
				best = lane
			lane += dir
	if best != me.lane_index:
		_send(sim, RaceSim.Command.LEFT if best < me.lane_index else RaceSim.Command.RIGHT)
		return true
	var ducked := me.state == RacerState.State.DUCK and mine.solve() != TrackFeature.Solve.JUMP # You can jump right out of a duck.
	if not me.grounded or ducked or me.height > 1.0:
		return true
	var closing: float = me.speed - mine.speed
	if mine.kind == TrackFeature.Kind.BARREL:
		closing += TrackFeature.ROLL_DISTANCE * TrackFeature.WAKE_SPEED[mine.kind]
	if sim.front_gap(mine, me) / maxf(closing, 5.0) < 0.27 + _late:
		match mine.solve():
			TrackFeature.Solve.JUMP:
				_jumping = mine.id
				_send(sim, RaceSim.Command.UP)
			TrackFeature.Solve.DUCK, TrackFeature.Solve.EITHER:
				_send(sim, RaceSim.Command.DOWN)
	return true


## On top of a bus: near the end, hop to the roof next door or jump the gap.
func _run_on_roofs(sim: RaceSim, me: RacerState) -> bool:
	if me.height < 1.8:
		return false
	if not me.grounded:
		return true # Wait for the landing.
	var left := INF # Metres of roof left.
	for f in sim.near_features():
		if f.has_roof() and f.lane == me.lane_index and absf(sim.gap_to(f, me)) <= f.half_length:
			left = sim.gap_to(f, me) + f.half_length
	if left > me.speed * 0.3:
		return true
	if _judged != -int(me.track_distance / 40.0) - 10: # One try per roof end.
		_judged = -int(me.track_distance / 40.0) - 10
		_asleep = _rng.randf() > _real_skill()
	if _asleep:
		return true
	for f in sim.near_features():
		if f.kind != TrackFeature.Kind.BUS:
			continue
		var start := sim.gap_to(f, me) - f.half_length
		if absi(f.lane - me.lane_index) == 1 and start < 0.0 and start > -f.half_length:
			_hop_towards(sim, me, f.lane)
			return true
		if f.lane == me.lane_index and start - left > 3.5 and start - left < 14.0:
			if left < me.speed * 0.12:
				_send(sim, RaceSim.Command.UP)
			return true
	return true


func _cost(sim: RaceSim, me: RacerState, threats: Dictionary, lane: int) -> float:
	var cost := absf(lane - me.lane_index) * 0.6
	if threats.has(lane):
		var f: TrackFeature = threats[lane]
		if lane != me.lane_index and sim.front_gap(f, me) < me.speed * 0.4:
			return cost + 95.0 # Too close to react after swapping. Wait a moment.
		if f.solve() == TrackFeature.Solve.AROUND:
			cost += 100.0 - sim.front_gap(f, me) / maxf(me.speed - f.speed, 5.0) * 20.0
		else:
			cost += 1.6 if f.has_roof() else 1.0
	return cost


func _time_ramp(sim: RaceSim, me: RacerState) -> void:
	var on_ramp_lane := false
	for f in sim.near_features():
		if f.kind != TrackFeature.Kind.RAMP or f.lane != me.lane_index:
			continue
		var to_top := sim.gap_to(f, me) + f.half_length
		if to_top < 0.0 or to_top > 34.0:
			continue
		on_ramp_lane = true
		if f.id != _ramp_id:
			_ramp_id = f.id
			_wants_launch = _rng.randf() < _real_skill() * 0.85
		if _wants_launch and to_top < 2.6 and me.grounded:
			_send(sim, RaceSim.Command.UP)
	if not on_ramp_lane:
		_wants_launch = false


## Sees an attack coming and tries to change lanes at the right moment.
func _dodge_attack(sim: RaceSim, me: RacerState) -> void:
	for a in sim.attacks:
		if a.target != id:
			continue
		if a.id != _dodge_id:
			_dodge_id = a.id
			_dodge_at = a.window * _rng.randf_range(0.3, 0.8) if _rng.randf() < _real_skill() * 0.45 else 0.0
		if a.open and not a.dodged and a.time_left < _dodge_at:
			for dir: int in [-1, 1]:
				if sim.can_swap(me, dir):
					_dodge_at = 0.0
					_send(sim, RaceSim.Command.LEFT if dir < 0 else RaceSim.Command.RIGHT)
					break


# --- Everything else -------------------------------------------------------------

func _think_about_item(sim: RaceSim, me: RacerState, dt: float) -> void:
	if me.item < 0 or (id != 0 and not Tuning.on("bot_items")):
		_hold_item = _rng.randf_range(0.8, 3.5)
		return
	_hold_item -= dt
	if _hold_item > 0.0:
		return
	if Items.is_attack(me.item) and sim.targets_of(id, me.item).is_empty():
		return # Nobody to aim at yet.
	sim.command(id, RaceSim.Command.USE)


func _hop_towards(sim: RaceSim, me: RacerState, lane: int) -> void:
	_send(sim, RaceSim.Command.LEFT if lane < me.lane_index else RaceSim.Command.RIGHT)


func _look_for_fun(sim: RaceSim, me: RacerState) -> void:
	for f in sim.near_features(): # A boost pad or ramp next door?
		if (f.kind == TrackFeature.Kind.PAD or f.kind == TrackFeature.Kind.RAMP) and absi(f.lane - me.lane_index) == 1:
			var gap := sim.gap_to(f, me) - f.half_length
			if absf(f.base - me.height) < 1.0 and sim.vehicle_beside(me, f.lane) == null and gap > 4.0 and gap < 26.0 and _rng.randf() < _real_skill():
				_hop_towards(sim, me, f.lane)
				return
	for o in sim.racers:
		if o == me:
			continue
		var gap := o.track_distance - me.track_distance
		var side := o.lane_index - me.lane_index
		if side == 0 and gap > 1.5 and gap < 5.0 and (me.boost_time > 0.0 or _rng.randf() < mischief):
			if _rng.randf() < mischief:
				_stomp = _rng.randf() < _real_skill() * 0.7 # Jump, then slam down on them.
				_send(sim, RaceSim.Command.UP)
			else:
				_hop_towards(sim, me, 0 if me.lane_index != 0 else (1 if _rng.randf() < 0.5 else -1))
			return
		if absi(side) == 1 and absf(gap) < 2.0 and _rng.randf() < mischief:
			_hop_towards(sim, me, o.lane_index)
			return
