class_name RaceSim
extends RefCounted
## The whole race as plain numbers: no nodes, no physics bodies, fixed ticks.
## Humans and bots all go through command().
##
## Online, every phone runs this whole race, but only drives its own racer (the
## host also drives the bots). So your own moves are always instant. The rest are
## `remote`: they follow the news from their owner, see _follow(). Whoever does
## something decides if it worked (landing on a head, a shove), except attacks:
## there the target decides, because dodging is up to them.

signal happened(event: StringName, racer: int, other: int)
## Online only: something the other phones have to do too. See hear().
signal tell(what: StringName, data: Array)

enum Command { LEFT, RIGHT, UP, DOWN, USE }

## Speeds, laps, jump and rubber band live in tuning.gd (Debug screen).
const DRAFT_SPEED := 1.3 ## Times normal speed.
const ACCEL := 15.0
const BRAKE := 11.0

# Two ways to lose speed:
const CRASH_TIME := 1.15    ## CRASH: hit an obstacle, or got squashed. Big slow-down.
const CRASH_SPEED := 6.0
const CRASH_BRAKE := 50.0
const SPIN_TIME := 0.8      ## SPIN: oil, or rammed by a boosting rival. Small one.
const SPIN_SPEED := 0.7     ## Times normal speed.
const SPIN_BRAKE := 25.0

const KNOCKED_TIME := 2.0   ## How long a crashed-into obstacle is gone.

const GRID_GAP := 3.2       ## Staggered start: metres between grid spots.
const RAMP_BOOST := 1.0
const RAMP_BOOST_SPEED := 1.3 ## Times normal speed.
const RAMP_LATE := 0.13     ## Still counts this long after leaving the ramp.

const RAMP_LAUNCH := 12.0
const SLAM_SPEED := 38.0    ## Swiping down in the air: straight down, landing in a duck.
const DUCK_TIME := 0.6
const JUMP_SNAP := 1.35     ## A plain jump is this much heavier: same height, less floating.
const REMEMBER := 0.3       ## Seconds a swipe is remembered, so it can fire on landing.

# Hits are kind: you should feel like you just made it.
const NOSE := 1.2           ## Metres before the middle of your car that touch an obstacle...
const STOMP_REACH := 0.8    ## Falling on top of it: bounce.
const NOSE_VEHICLE := 1.3   ## ...or a car or bus.
const TAIL := 0.3           ## Behind you hardly counts.
const SIDE := 0.45          ## Sideways into a bus: only if it's really next to you.
const JUST_JUMPED := 0.15   ## You're on your way up: good enough for anything you can jump.
const DUCK_LATE := 0.12     ## Popping up from a duck a blink too early is fine.
const ALMOST_PAST := 0.14   ## A bus that's gone this soon isn't a wall: your swipe just waits for it.

const KART_LENGTH := 2.8
const SHOVE_REACH := 2.6
const DRAFT_NEAR := 2.4
const DRAFT_FAR := 10.0
const DRAFT_FILL_TIME := 1.0

# Rubber band: only helps whoever is behind. A good leader is never slowed down.
const RUBBER_FAR := 2.0      ## Extra pull for whoever is way behind.
const RUBBER_MAX := 0.18     ## Extra speed at rubber band = 1.0.
const RUBBER_GAP := 45.0     ## Metres behind the leader for the full effect.

# Skill rewards.
const START_WINDOW := 0.2    ## Seconds around the green light for a start boost.
const FULL_SPEED_AFTER := 45.0 ## Seconds without a crash for the full speed bonus.

# Attacks: the target gets a warning, and has to change lanes at the right moment.
# (How long that moment lasts is "dodge_window" in tuning.gd.)
const WAIT_FOR_ROOM := 8.0   ## An attack hangs back this long if there's no free lane.
# The closer the thrower, the less time you get.
const ATTACK_BASE_TIME := 0.5
const ATTACK_METRES_PER_SECOND := 27.0
const ATTACK_LONGEST := 3.4

const STOMP_BOUNCE := 6.5    ## Landing on top of an obstacle.
const HEAD_BOUNCE := 6.5     ## Landing on a rival's head. Only a slam (swipe down) squashes them.
const CLOSE_CALL := 0.3      ## Dodging this late (seconds) is a close call.

const COUNT_STEP := 0.85

var racers: Array[RacerState] = []
var features: Array[TrackFeature] = []
var length := 1.0        ## Start line to finish line, in metres.

# Escape: racer 0 is alone, with the police behind.
var one_life := false    ## Head-on crash = out. Bump into something sideways and you only spin...
var chase := 0.0         ## ...but then the police is right behind you, for this many seconds.
var caught := false      ## Bumped again while they were there.
const REVIVE_SAFE := 2.5  ## After buying another chance: nothing hurts you for this long...
const REVIVE_ROOM := 70.0 ## ...and this much road is empty.
const SIDE_HIT := 0.15   ## Hitting something this soon after a lane change is a side bump.
var hurry := 1.0         ## How much faster than normal the whole game runs. Keeps the kindness the same.
var countdown := 0.0
var time := 0.0
var running := false
var finished_count := 0
var attacks: Array[Attack] = []
var last_attack: Attack     ## Look at this when an "attack_..." event arrives.

var _rng := RandomNumberGenerator.new()
var _next_id := 1000
var _row_ends: Array[float] = []
var _row_counts: Array[bool] = [] # Item rows are free, so they give no speed.
var _near: Array[TrackFeature] = [] # Only the bit of course around the racers.
var _movers: Array[TrackFeature] = []
var _tick := 0


## Something on its way to a racer. The only way out is to change lanes while
## it's `open` (or a shield, or a rocket).
class Attack:
	var id := 0
	var kind := 0
	var owner := 0
	var target := 0
	var total := 1.0      ## Seconds from launch to impact.
	var time_left := 1.0
	var from := 0.0       ## Where it was launched, in metres.
	var window := 0.4     ## How long the dodge moment lasts.
	var open := false     ## The dodge moment is on: change lanes now!
	var opened_at := 0.0
	var waited := 0.0
	var dodged := false   ## It's going to miss, and flies on in lane `aim`.
	var aim := 0

	func progress() -> float:
		return clampf(1.0 - time_left / total, 0.0, 1.0)


## `spots` = place on the starting grid for each racer. Leave it out to start last.
func setup(names: Array[String], track_features: Array[TrackFeature], race_length: float, race_seed := 1, spots: Array = []) -> void:
	features.clear()
	one_life = false
	chase = 0.0
	caught = false
	hurry = 1.0
	attacks.clear()
	_movers.clear()
	_rng.seed = race_seed
	length = race_length
	countdown = COUNT_STEP * 3.6
	_tick = 0
	_row_ends.clear()
	_row_counts.clear()
	add_features(track_features)
	time = 0.0
	running = false
	finished_count = 0
	racers.clear()
	for i in names.size():
		var r := RacerState.new()
		r.id = i
		r.racer_name = names[i]
		# Staggered grid, like a real race: every spot a bit further back, one
		# lane over. You (racer 0) start last, so there's someone to chase.
		var spot: int = spots[i] if i < spots.size() else names.size() - 1 if i == 0 else i - 1
		r.lane_index = [-1, 1, 0][spot % 3]
		r.track_distance = -4.0 - spot * GRID_GAP
		r.prev_distance = r.track_distance
		racers.append(r)
	_rank()


## More road! An Escape run gets its course bit by bit.
func add_features(more: Array[TrackFeature]) -> void:
	features.append_array(more)
	for f in more:
		if f.drive != 0:
			_movers.append(f)
		if f.row >= _row_ends.size():
			_row_ends.resize(f.row + 1)
			_row_counts.resize(f.row + 1)
		if f.row >= 0:
			_row_ends[f.row] = maxf(_row_ends[f.row], f.distance + f.half_length + 1.5)
			_row_counts[f.row] = _row_counts[f.row] or f.is_hazard()


## Drops everything before this point. Returns the ids.
func forget_before(distance: float) -> Array[int]:
	var gone: Array[int] = []
	for f: TrackFeature in features.duplicate():
		if f.position_now() + f.half_length < distance:
			gone.append(f.id)
			features.erase(f)
			_movers.erase(f)
			_near.erase(f)
	return gone


## Escape: one more chance. Back on the road, which is empty for a bit and
## nothing can hurt you. Returns the ids of everything that had to go.
func revive() -> Array[int]:
	var r := racers[0]
	r.finish_time = -1.0
	r.height = 0.0
	r.prev_height = 0.0
	r.vertical_speed = 0.0
	r.grounded = true
	r.on_ramp = false
	r.stun_total = 1.0
	r.speed = Tuning.num("kart_speed") * 0.7
	r.safe_time = REVIVE_SAFE
	r.swipes.clear()
	r.doom = null
	r.set_state(RacerState.State.DRIVE)
	chase = 0.0
	caught = false
	var gone: Array[int] = []
	for f: TrackFeature in features.duplicate():
		var gap := gap_to(f, r)
		if (f.is_hazard() or f.has_roof()) and gap > -25.0 and gap < REVIVE_ROOM + f.half_length:
			gone.append(f.id)
			features.erase(f)
			_movers.erase(f)
			_near.erase(f)
	return gone


func go() -> void:
	running = true
	for r in racers:
		if r.perks.start_shield:
			r.shield_time = Items.SHIELD_TIME
		r.set_state(RacerState.State.DRIVE)
		r.speed = 10.0
		if r.start_pressed >= 0.0:
			if r.start_pressed <= START_WINDOW:
				_start_boost(r)
			else:
				happened.emit(&"too_soon", r.id, -1)


func _start_boost(r: RacerState) -> void:
	r.start_pressed = -2.0
	r.speed = 20.0
	_boost(r, 1.2, Tuning.num("boost_speed"))
	happened.emit(&"start_boost", r.id, -1)


## The only way to control a kart. In multiplayer, call this from an RPC on the host.
func command(id: int, cmd: Command) -> void:
	var r := racers[id]
	if not running:
		# Only the first swipe counts, so no cheating by swiping like crazy.
		if cmd == Command.UP and r.start_pressed < 0.0:
			r.start_pressed = countdown
		return
	if r.finish_time >= 0.0:
		return
	if cmd == Command.UP and time < START_WINDOW and r.start_pressed == -1.0:
		_start_boost(r)
		return
	# Up and down replace each other. Lane changes never wipe out a waiting jump.
	var upright := cmd == Command.UP or cmd == Command.DOWN
	r.swipes = r.swipes.filter(func(s: Array) -> bool:
		return s[0] != cmd and not (upright and (s[0] == Command.UP or s[0] == Command.DOWN)))
	r.swipes.append([cmd, time + REMEMBER * hurry])
	_run_swipes(r) # Right now, not at the next tick.


## 0 at the start line, 1 at the finish.
func progress(r: RacerState) -> float:
	return clampf(r.track_distance / length, 0.0, 1.0)


func step(dt: float) -> void:
	for r in racers:
		r.prev_distance = r.track_distance
		r.prev_height = r.height
	if not running:
		countdown -= dt
		if countdown > 0.0:
			return
		go()
	time += dt
	if _tick % 10 == 0:
		_find_near_features()
	_tick += 1
	_update_rubber_band()
	_drive_traffic(dt)
	_wake_surprises(dt)
	for r in racers:
		if r.remote:
			_follow(r, dt)
			continue
		_tick_timers(r, dt)
		_run_swipes(r)
		_drive(r, dt)
		_fly(r, dt)
		_touch_features(r)
		_count_clean_rows(r)
	for a in racers:
		for b in racers:
			if a != b and not (a.remote and b.remote):
				_meet(a, b)
	_update_drafts(dt)
	_run_attacks(dt)
	for r in racers:
		if r.remote:
			continue
		r.effects = _effects_of(r)
		if r.finish_time < 0.0 and r.track_distance >= length:
			r.finish_time = time
			finished_count += 1
			r.place = finished_count
			happened.emit(&"finish", r.id, -1)
	if one_life and racers[0].finish_time < 0.0:
		var r := racers[0]
		chase = maxf(0.0, chase - dt * (3.0 if r.boost_time > 0.0 or r.rocket_time > 0.0 else 1.0)) # A turbo shakes them off.
		if caught or r.state == RacerState.State.FLAT:
			r.finish_time = time
			if not caught:
				r.speed = 0.0
				r.stun_total = 5.0 # Nobody's in a hurry anymore.
			happened.emit(&"over", 0, int(caught))
	_rank()


func _effects_of(r: RacerState) -> int:
	var on := 0
	if r.rocket_time > 0.0: on |= RacerState.Effect.ROCKET
	if r.shield_time > 0.0: on |= RacerState.Effect.SHIELD
	if r.spring_time > 0.0: on |= RacerState.Effect.SPRINGS
	if r.magnet_time > 0.0: on |= RacerState.Effect.MAGNET
	if r.paint_time > 0.0: on |= RacerState.Effect.PAINT
	if r.boost_time > 0.0: on |= RacerState.Effect.BOOST
	return on


# --- Online -----------------------------------------------------------------

## Somebody else drives this one: carry on the way they were going, and slide to
## where they really are.
func _follow(r: RacerState, dt: float) -> void:
	r.state_time += dt
	r.safe_time = maxf(0.0, r.safe_time - dt)
	r.hold = maxf(0.0, r.hold - dt)
	r.bump_cooldown = maxf(0.0, r.bump_cooldown - dt)
	r.rocket_time = 1.0 if r.effects & RacerState.Effect.ROCKET else 0.0
	r.shield_time = 1.0 if r.effects & RacerState.Effect.SHIELD else 0.0
	r.boost_time = 1.0 if r.effects & RacerState.Effect.BOOST else 0.0
	var slide := r.off * (1.0 - exp(-10.0 * dt))
	r.off -= slide
	r.track_distance += r.speed * dt + slide
	if r.grounded or r.rocket_time > 0.0:
		r.height = lerpf(r.height, r.seen_height, 1.0 - exp(-25.0 * dt))
		return
	r.vertical_speed -= Tuning.num("gravity") * r.weight * dt
	r.seen_height = maxf(0.0, r.seen_height + r.vertical_speed * dt)
	r.height = lerpf(r.height, r.seen_height, 1.0 - exp(-25.0 * dt))


## Something another phone told us with tell(). Racer numbers are already ours.
func hear(what: StringName, data: Array) -> void:
	match what:
		&"stun": # They hit us: [who, how, seconds]
			var r := racers[data[0]]
			if not r.remote:
				_try_stun(r, RacerState.State.FLAT if data[1] == RacerState.State.FLAT else RacerState.State.SPIN, clampf(data[2], 0.1, 2.0))
		&"push": # They shoved us: [who, lane, times our speed]
			var r := racers[data[0]]
			var lane := clampi(int(data[1]), -1, 1)
			if not r.remote and r.finish_time < 0.0 and absi(lane - r.lane_index) <= 1 and vehicle_beside(r, lane) == null:
				r.lane_index = lane
				r.speed *= clampf(data[2], 0.5, 1.0)
		&"attack": # [id, kind, owner, target, from, total, window]
			var a := Attack.new()
			a.id = int(data[0])
			a.kind = clampi(int(data[1]), 0, Items.MODELS.size() - 1)
			a.owner = data[2]
			a.target = data[3]
			a.from = data[4]
			a.total = clampf(data[5], 0.2, 10.0)
			a.window = clampf(data[6], 0.05, 5.0)
			a.time_left = a.total
			attacks.append(a)
			last_attack = a
			happened.emit(&"attack_start", a.target, a.id)
		&"attack_end": # The target says how it ended: [id, hit?, dodged?, lane it went for]
			for a: Attack in attacks.duplicate():
				if a.id != int(data[0]):
					continue
				last_attack = a
				a.dodged = data[2]
				a.aim = int(data[3])
				if not a.dodged:
					attacks.erase(a)
				if data[1] and a.kind == Items.Kind.HOOK:
					_reel_in(a)
		&"trap": # [id, lane, distance, height]
			_lay_trap(int(data[0]), clampi(int(data[1]), -1, 1), data[2], data[3])
		&"trap_gone":
			for f: TrackFeature in features.duplicate():
				if f.id == int(data[0]) and f.kind == TrackFeature.Kind.SPILL:
					features.erase(f)
					_near.erase(f)
		&"knocked": # Something on the road got crashed into: [id, seconds]
			for f in features:
				if f.id == int(data[0]):
					f.gone_until = time + clampf(data[1], 0.0, 5.0)


## Moves somebody over. Their own phone has to do it too.
func _push(r: RacerState, lane: int, slower := 1.0) -> void:
	r.lane_index = lane
	r.speed *= slower
	if r.remote:
		r.hold = 0.35
		tell.emit(&"push", [r.id, lane, slower])


func _gone_for(f: TrackFeature, seconds: float) -> void:
	f.gone_until = time + seconds
	tell.emit(&"knocked", [f.id, seconds])


func _lay_trap(id: int, lane: int, distance: float, base: float) -> void:
	var trap := TrackFeature.new(id, TrackFeature.Kind.SPILL, lane, distance, -1, base)
	features.append(trap)
	_near.append(trap)


# --- Movement ---------------------------------------------------------------

func _tick_timers(r: RacerState, dt: float) -> void:
	r.state_time += dt
	if not r.is_stunned():
		r.rolling += dt
	r.boost_time = maxf(0.0, r.boost_time - dt)
	r.turbo_time = maxf(0.0, r.turbo_time - dt)
	r.safe_time = maxf(0.0, r.safe_time - dt)
	r.bump_cooldown = maxf(0.0, r.bump_cooldown - dt)
	r.ram_time = maxf(0.0, r.ram_time - dt)
	r.rocket_time = maxf(0.0, r.rocket_time - dt)
	r.shield_time = maxf(0.0, r.shield_time - dt)
	r.spring_time = maxf(0.0, r.spring_time - dt)
	r.magnet_time = maxf(0.0, r.magnet_time - dt)
	r.paint_time = maxf(0.0, r.paint_time - dt)
	if r.close_call >= 0.0 and time - r.close_call > 0.45:
		r.close_call = -1.0
		if not r.is_stunned():
			happened.emit(&"close", r.id, -1)
	var done := (r.is_stunned() and r.state_time >= r.stun_total) \
			or (r.state == RacerState.State.DUCK and r.state_time >= DUCK_TIME)
	if done:
		if r.state == RacerState.State.DUCK:
			r.ducked = time
		if r.is_stunned():
			r.safe_time = 1.0
		r.set_state(RacerState.State.DRIVE if r.grounded else RacerState.State.AIR)


## Does what was swiped, as soon as it's possible.
func _run_swipes(r: RacerState) -> void:
	for swipe: Array in r.swipes.duplicate():
		if time > swipe[1]:
			r.swipes.erase(swipe)
		elif one_life and swipe[0] == Command.USE and r.saved >= 0 and (chase > 0.0 or r.item < 0):
			# The police first. Even while you spin: that's when you need it.
			_use_on_police(r)
			r.swipes.erase(swipe)
		elif not r.is_stunned() and _do_swipe(r, swipe[0]):
			r.swipes.erase(swipe)


## Returns false if it has to wait (a jump in mid-air fires on landing).
func _do_swipe(r: RacerState, cmd: Command) -> bool:
	if r.rocket_time > 0.0 and (cmd == Command.UP or cmd == Command.DOWN):
		return true
	if cmd != Command.USE and r.close_call < 0.0 and _about_to_hit(r):
		r.close_call = time
	if cmd == Command.UP and not r.grounded and time - r.rolled_off <= Tuning.num("late_jump") * hurry and not _in_ramp_zone(r):
		r.height = maxf(r.height, r.rolled_from) # Phantom jump: as if you were still on the edge.
	match cmd:
		Command.USE:
			_use_item(r)
		Command.LEFT:
			return _change_lane(r, -1)
		Command.RIGHT:
			return _change_lane(r, 1)
		Command.UP:
			if _in_ramp_zone(r):
				r.left_ramp = -10.0
				r.height = maxf(r.height, TrackFeature.RAMP_HEIGHT * 0.9)
				_launch(r, RAMP_LAUNCH)
				_boost(r, RAMP_BOOST * r.perks.ramp_time, Tuning.num("kart_speed") * RAMP_BOOST_SPEED, true)
				happened.emit(&"ramp", r.id, -1)
			elif not r.grounded and time - r.rolled_off > Tuning.num("late_jump") * hurry:
				return false
			elif r.spring_time > 0.0:
				_launch(r, Tuning.num("jump_power") * Items.SPRING_JUMP * sqrt(r.perks.jump))
				r.high_jump = true
				happened.emit(&"jump", r.id, 1)
			else:
				_launch(r, Tuning.num("jump_power") * sqrt(JUMP_SNAP * r.perks.jump), JUMP_SNAP)
				happened.emit(&"jump", r.id, -1)
		Command.DOWN:
			if r.grounded:
				r.set_state(RacerState.State.DUCK)
				happened.emit(&"duck", r.id, -1)
			elif r.state != RacerState.State.SLAM:
				r.set_state(RacerState.State.SLAM)
				r.vertical_speed = -SLAM_SPEED
	return true


## Would the racer hit something in the next blink if they did nothing?
func _about_to_hit(r: RacerState) -> bool:
	for f in _near:
		if f.lane != r.lane_index or not f.is_hazard() or f.is_gone(time) or r.height > 0.3:
			continue
		var gap := front_gap(f, r)
		if gap > 0.0 and gap < (r.speed - f.speed) * CLOSE_CALL:
			return true
	return false


func _launch(r: RacerState, up_speed: float, weight := 1.0) -> void:
	r.grounded = false
	r.on_ramp = false
	r.weight = weight
	r.rolled_off = -10.0
	r.vertical_speed = up_speed
	if not r.is_stunned():
		r.set_state(RacerState.State.AIR)


## Returns false if it has to wait for a blink.
func _change_lane(r: RacerState, dir: int) -> bool:
	var target := r.lane_index + dir
	if absi(target) > 1:
		happened.emit(&"curb", r.id, dir)
		return true
	var wall := vehicle_beside(r, target)
	if wall:
		var to_go := gap_to(wall, r) + wall.half_length + SIDE
		if to_go < maxf(r.speed - wall.speed, 1.0) * ALMOST_PAST * hurry:
			return false
		happened.emit(&"curb", r.id, dir) # Bumped the side of a bus. No harm done...
		if one_life and _try_stun(r, RacerState.State.SPIN, SPIN_TIME): # ...unless the police is after you.
			happened.emit(&"scrape", r.id, wall.id)
		return true
	var rival := _racer_beside(r, target)
	if rival:
		var beyond := target + dir
		if r.ram_time > 0.0 and _try_stun(rival, RacerState.State.SPIN, SPIN_TIME):
			happened.emit(&"rammed", rival.id, r.id)
		if absi(beyond) <= 1 and _racer_beside(rival, beyond) == null and vehicle_beside(rival, beyond) == null:
			_push(rival, beyond, 0.86)
			happened.emit(&"shove", r.id, rival.id)
		else:
			r.speed *= 0.95
			happened.emit(&"bounce", r.id, rival.id)
			return true
	r.lane_index = target
	r.last_swap = time
	happened.emit(&"lane", r.id, dir)
	return true


func _racer_beside(r: RacerState, lane: int) -> RacerState:
	for o in racers:
		if o != r and o.lane_index == lane \
				and absf(o.track_distance - r.track_distance) < SHOVE_REACH \
				and absf(o.height - r.height) < 1.1:
			return o
	return null


func _drive(r: RacerState, dt: float) -> void:
	if r.finish_time >= 0.0:
		r.speed = move_toward(r.speed, 0.0, (30.0 if one_life else 9.0) * dt)
		r.track_distance += r.speed * dt
		return
	# Everything gets faster towards the finish.
	var late_push := 1.0 + Tuning.num("speed_up") * progress(r)
	var target := Tuning.num("kart_speed") * r.pace * late_push * speed_bonus(r) * r.perks.top_speed
	var rate := ACCEL * r.perks.accel
	if r.state == RacerState.State.FLAT:
		target = CRASH_SPEED
	elif r.state == RacerState.State.SPIN:
		target *= SPIN_SPEED
	elif r.rocket_time > 0.0:
		target = maxf(Items.ROCKET_SPEED, Tuning.num("boost_speed") + 5.0)
		rate = ACCEL * 4.0
	elif r.boost_time > 0.0:
		target = r.boost_speed * late_push
		rate = ACCEL * 3.0
	if not r.is_stunned():
		target *= 1.0 + r.rubber
	if r.speed > target:
		match r.state:
			RacerState.State.FLAT: rate = CRASH_BRAKE
			RacerState.State.SPIN: rate = SPIN_BRAKE
			_: rate = BRAKE
	r.speed = move_toward(r.speed, target, rate * dt)
	r.track_distance += r.speed * dt


## Not crashing makes you faster, so slowly that you hardly notice. A crash
## takes it all away. (An Escape run speeds up in its own way, see game.gd.)
func speed_bonus(r: RacerState) -> float:
	return 1.0 if one_life else 1.0 + Tuning.num("dodge_bonus") * minf(r.rolling / FULL_SPEED_AFTER, 1.0)


func _update_rubber_band() -> void:
	var leader := -INF
	for r in racers:
		leader = maxf(leader, r.track_distance)
	for r in racers:
		var gap := (leader - r.track_distance - 6.0) / RUBBER_GAP
		# A gentle pull first. It keeps growing if somebody gets really far away,
		# so long races stay close too.
		var behind := clampf(gap, 0.0, 1.0) + RUBBER_FAR * clampf((gap - 1.0) * 0.5, 0.0, 1.0)
		r.rubber = behind * RUBBER_MAX * Tuning.num("rubber_band")


func _fly(r: RacerState, dt: float) -> void:
	if r.rocket_time > 0.0:
		r.grounded = false
		r.vertical_speed = 0.0
		r.height = move_toward(r.height, 3.8, 12.0 * dt) # Above all the traffic.
		return
	var ground := _ground_height(r)
	if r.grounded:
		if ground < r.height - 0.35:
			if r.on_ramp and _ramp_under(r) == null:
				r.left_ramp = time # Only a real ramp. A car roof is about as high!
			_launch(r, 0.0) # Rolled off a ramp or a roof: just drop.
			r.rolled_off = time
			r.rolled_from = r.height
			r.on_ramp = false
		else:
			r.height = ground
			r.on_ramp = _ramp_under(r) != null
			return
	r.vertical_speed -= Tuning.num("gravity") * r.weight * dt
	r.height += r.vertical_speed * dt
	if r.height > ground or r.vertical_speed > 0.0:
		return
	r.height = ground
	r.grounded = true
	r.vertical_speed = 0.0
	r.high_jump = false
	var roof := _roof_under(r)
	if r.state == RacerState.State.SLAM:
		# Straight into a duck. The next jump can come right away.
		r.set_state(RacerState.State.DUCK)
		happened.emit(&"slam", r.id, roof.id if roof else -1)
		return
	if not r.is_stunned():
		r.set_state(RacerState.State.DRIVE)
	happened.emit(&"land", r.id, roof.id if roof else -1)


func _ground_height(r: RacerState) -> float:
	var ground := 0.0
	for f in _near:
		if f.lane != r.lane_index:
			continue
		var gap := gap_to(f, r)
		if absf(gap) > f.half_length:
			continue
		if f.kind == TrackFeature.Kind.RAMP:
			ground = maxf(ground, (f.half_length - gap) / TrackFeature.RAMP_LENGTH * TrackFeature.RAMP_HEIGHT)
		elif _is_above(f, r):
			ground = maxf(ground, TrackFeature.ROOFS[f.kind])
	return ground


## High enough to drive on it? Coming down from above is judged kindly.
func _is_above(f: TrackFeature, r: RacerState) -> bool:
	return f.can_drive_on(r.height, not r.grounded and r.vertical_speed <= 0.0)


func _roof_under(r: RacerState) -> TrackFeature:
	for f in _near:
		if f.has_roof() and f.lane == r.lane_index and absf(gap_to(f, r)) <= f.half_length and f.can_drive_on(r.height):
			return f
	return null


func _ramp_under(r: RacerState) -> TrackFeature:
	for f in _near:
		if f.kind == TrackFeature.Kind.RAMP and f.lane == r.lane_index and absf(gap_to(f, r)) <= f.half_length:
			return f
	return null


## The glowing part at the top of the ramp (plus a blink after it).
func _in_ramp_zone(r: RacerState) -> bool:
	if not r.grounded:
		return time - r.left_ramp < RAMP_LATE * hurry
	var ramp := _ramp_under(r)
	return ramp != null and gap_to(ramp, r) + ramp.half_length < TrackFeature.RAMP_ZONE


## Traffic right next to the racer in that lane, too tall to hop onto.
func vehicle_beside(r: RacerState, lane: int) -> TrackFeature:
	for f in _near:
		if f.lane == lane and f.has_roof() and absf(gap_to(f, r)) < f.half_length + SIDE and not _is_above(f, r):
			return f
	return null


# --- Things on the track ------------------------------------------------------

func _find_near_features() -> void:
	var first := INF
	var last := -INF
	for r in racers:
		first = minf(first, r.track_distance)
		last = maxf(last, r.track_distance)
	_near.clear()
	for f in features:
		var at := f.position_now()
		if at > first - 30.0 and at < last + 90.0:
			_near.append(f)


func near_features() -> Array[TrackFeature]:
	return _near


## Metres from the racer to the feature (positive = still ahead).
func gap_to(f: TrackFeature, r: RacerState) -> float:
	return f.position_now() - r.track_distance


## Metres until the racer touches the front of it.
func front_gap(f: TrackFeature, r: RacerState) -> float:
	return gap_to(f, r) - f.half_length - 0.8


## Traffic pulls away when the first racer comes near.
func _drive_traffic(dt: float) -> void:
	var first := racers[0].track_distance
	for r in racers:
		first = maxf(first, r.track_distance)
	var v := Tuning.num("traffic_speed")
	for f in _movers:
		if f.started < 0.0 and first > f.starts_at:
			f.started = time
		f.drive_along(time, v, dt)


## Posts pop up, barriers fall and barrels roll when somebody gets close.
func _wake_surprises(dt: float) -> void:
	for f in _near:
		if not TrackFeature.WAKE_SECONDS.has(f.kind):
			continue
		var wake := false
		for r in racers:
			var gap := f.distance - r.track_distance
			if gap > -4.0 and gap < maxf(r.speed, 15.0) * TrackFeature.WAKE_SECONDS[f.kind]:
				wake = true
		f.awake = move_toward(f.awake, 1.0 if wake else 0.0, TrackFeature.WAKE_SPEED[f.kind] * dt)


func _touch_features(r: RacerState) -> void:
	_judge(r)
	for f: TrackFeature in _near.duplicate():
		if f.lane != r.lane_index or f == r.doom or f.is_gone(time) or not f.is_active():
			continue
		var gap := gap_to(f, r)
		if absf(gap) > f.half_length + NOSE_VEHICLE or time - r.touched.get(f.id, -10.0) < 1.5:
			continue
		if r.height < f.base - 0.5: # It's up on a roof, we're below.
			continue
		if not f.is_hazard():
			if absf(gap) <= f.half_length + 0.8:
				_touch_goodie(r, f)
		elif f.has_roof():
			if _is_above(f, r) or gap < -f.half_length - TAIL:
				continue
			if gap <= 0.0 or ((r.is_stunned() or r.safe_time > 0.0) and gap < f.half_length + 0.8):
				_hit_vehicle(r, f) # Next to it, or nothing can hurt you now: it just pushes you aside.
			else:
				_doom(r, f)
		elif gap > 0.0 and gap < f.half_length + NOSE and r.height < TrackFeature.CLEAR_HEIGHTS[f.kind]:
			# (Only from the front: swapping lanes right after a row is safe.)
			var ducks := r.state == RacerState.State.SLAM and _is_safe_from(f, r)
			if not r.grounded and r.vertical_speed <= 0.0 and f.lands_on_top(r.height) and not ducks:
				if gap < f.half_length + STOMP_REACH:
					_stomp(r, f)
			elif not _is_safe_from(f, r):
				_doom(r, f)


## You're touching it. It only becomes a crash if you don't do anything about it
## in the next blink. See _judge().
func _doom(r: RacerState, f: TrackFeature) -> void:
	if r.doom or r.is_stunned() or r.safe_time > 0.0:
		return
	r.doom = f
	r.doom_at = time
	r.doom_side = time - r.last_swap < SIDE_HIT


func _judge(r: RacerState) -> void:
	var f := r.doom
	if f == null:
		return
	var away := f.lane != r.lane_index
	if away or f.is_gone(time) or (_is_above(f, r) if f.has_roof() else _is_safe_from(f, r)):
		r.doom = null
		if not away and not f.has_roof():
			r.touched[f.id] = time
			if r.state == RacerState.State.AIR: # A little lift, so you don't jump right through it.
				r.height = maxf(r.height, TrackFeature.CLEAR_HEIGHTS[f.kind] * 0.5)
		happened.emit(&"saved", r.id, f.id) # Phew!
	elif time - r.doom_at >= Tuning.num("last_chance") * sqrt(hurry):
		r.doom = null
		if f.has_roof():
			_hit_vehicle(r, f)
		else:
			_touch_hazard(r, f)


## High enough, low enough, or at least doing the right thing just in time.
func _is_safe_from(f: TrackFeature, r: RacerState) -> bool:
	if f.is_cleared_at(r.height):
		return true
	var solve := f.solve()
	if solve == TrackFeature.Solve.DUCK or solve == TrackFeature.Solve.EITHER:
		if r.state == RacerState.State.DUCK or r.state == RacerState.State.SLAM or time - r.ducked < DUCK_LATE:
			return true
	if solve == TrackFeature.Solve.JUMP or solve == TrackFeature.Solve.EITHER:
		return r.state == RacerState.State.AIR and r.vertical_speed > 0.0 and r.state_time < JUST_JUMPED
	return false


## Came down on top of it: a bouncy landing, never a crash.
func _stomp(r: RacerState, f: TrackFeature) -> void:
	r.touched[f.id] = time
	if f.kind == TrackFeature.Kind.BOXES:
		_gone_for(f, 4.0)
		happened.emit(&"smash", r.id, f.id)
	_launch(r, STOMP_BOUNCE)
	happened.emit(&"stomp", r.id, f.id)


## Dodging rows makes you faster. Rows you crashed in don't count.
func _count_clean_rows(r: RacerState) -> void:
	if r.next_row < _row_ends.size() and r.track_distance > _row_ends[r.next_row]:
		if _row_counts[r.next_row] and r.spoiled_row != r.next_row:
			r.streak += 1
			happened.emit(&"clean", r.id, r.streak)
		r.next_row += 1


func _touch_goodie(r: RacerState, f: TrackFeature) -> void:
	var above := r.height - f.base
	if f.kind == TrackFeature.Kind.PAD and above < 0.5 and not r.is_stunned():
		r.touched[f.id] = time
		_boost(r, 1.2 * r.perks.pad_time, Tuning.num("boost_speed"), true)
		happened.emit(&"pad", r.id, f.id)
	elif f.kind == TrackFeature.Kind.ITEM and above < 2.0:
		r.touched[f.id] = time
		f.gone_until = time + 1.0
		if r.item < 0 or one_life:
			give_item(r.id)


func _touch_hazard(r: RacerState, f: TrackFeature) -> void:
	if r.is_stunned() or r.safe_time > 0.0:
		return
	r.touched[f.id] = time
	if r.perks.oil_proof and (f.kind == TrackFeature.Kind.OIL or f.kind == TrackFeature.Kind.SPILL):
		happened.emit(&"immune", r.id, f.id)
		return
	match f.kind:
		TrackFeature.Kind.OIL:
			if _try_stun(r, RacerState.State.SPIN, SPIN_TIME):
				happened.emit(&"slip", r.id, f.id)
		TrackFeature.Kind.SPILL:
			if _try_stun(r, RacerState.State.SPIN, SPIN_TIME):
				happened.emit(&"slip", r.id, f.id)
			features.erase(f)
			_near.erase(f)
			tell.emit(&"trap_gone", [f.id])
			happened.emit(&"trap_gone", r.id, f.id)
		TrackFeature.Kind.BOXES:
			_gone_for(f, 4.0)
			happened.emit(&"smash", r.id, f.id)
			if r.boost_time <= 0.0: # With a boost you smash right through!
				_try_stun(r, RacerState.State.SPIN if _from_the_side(r) else RacerState.State.FLAT, SPIN_TIME if _from_the_side(r) else CRASH_TIME)
		_ when _from_the_side(r):
			if _try_stun(r, RacerState.State.SPIN, SPIN_TIME):
				_gone_for(f, KNOCKED_TIME)
				happened.emit(&"scrape", r.id, f.id)
		_:
			if _try_stun(r, RacerState.State.FLAT, CRASH_TIME):
				_gone_for(f, KNOCKED_TIME) # Sent flying. The lane is free for a moment.
				happened.emit(&"bonk", r.id, f.id)


## Cars and buses are solid, so a crash bounces you into the lane next to them.
func _hit_vehicle(r: RacerState, f: TrackFeature) -> void:
	# Only driving into it head-on is a crash. If it catches you from behind,
	# it just nudges you aside.
	if gap_to(f, r) > 0.0:
		if _from_the_side(r):
			if _try_stun(r, RacerState.State.SPIN, SPIN_TIME):
				happened.emit(&"scrape", r.id, f.id)
		elif _try_stun(r, RacerState.State.FLAT, CRASH_TIME):
			happened.emit(&"bonk", r.id, f.id)
	for lane: int in ([1, -1] if r.lane_index == 0 else [0]):
		if vehicle_beside(r, lane) == null:
			r.lane_index = lane
			return
	# Boxed in: pop up onto the roof instead of getting stuck.
	r.height = TrackFeature.ROOFS[f.kind]
	_launch(r, 5.0)


## Escape: did you slide into it sideways, instead of driving into it?
func _from_the_side(r: RacerState) -> bool:
	return one_life and r.doom_side


func _boost(r: RacerState, seconds: float, top_speed: float, can_ram := false) -> void:
	if can_ram:
		r.ram_time = maxf(r.ram_time, seconds)
	if seconds > r.boost_time:
		r.boost_time = seconds
		r.boost_total = seconds
		r.boost_speed = top_speed


func _is_protected(r: RacerState) -> bool:
	return r.rocket_time > 0.0 or r.finish_time >= 0.0 or (r.id == 0 and Tuning.on("no_crash"))


## Every bonk goes through here, so rockets and shields always count.
## Returns true if the racer really got stunned.
func _try_stun(r: RacerState, how: RacerState.State, seconds: float) -> bool:
	if _is_protected(r) or r.is_stunned() or r.safe_time > 0.0:
		return false
	if r.remote: # Their phone has the last word. This is our best guess.
		tell.emit(&"stun", [r.id, int(how), seconds])
		if r.shield_time > 0.0:
			r.safe_time = 0.8
			return false
		r.hold = 0.35
		r.stun_total = seconds
		r.set_state(how)
		return true
	if r.shield_time > 0.0:
		r.shield_time = 0.0
		r.safe_time = 0.8
		happened.emit(&"blocked", r.id, -1)
		return false
	r.boost_time = 0.0
	r.draft = 0.0
	r.ram_time = 0.0
	if how == RacerState.State.FLAT: # Only a real crash resets your speed.
		r.streak = 0
		r.rolling = 0.0
		r.spoiled_row = r.next_row
	r.stun_total = seconds * (r.perks.crash_time if how == RacerState.State.FLAT else 1.0)
	r.set_state(how)
	if one_life and how == RacerState.State.SPIN: # That gives the police time to catch up.
		if chase > 0.0:
			caught = true
		else:
			chase = Tuning.num("run_chase")
			happened.emit(&"chased", r.id, -1)
	return true


# --- Power-ups --------------------------------------------------------------------

## Gives a power-up. Leave `kind` out to roll one based on race position.
func give_item(id: int, kind := -1) -> void:
	var r := racers[id]
	if kind < 0:
		kind = Tuning.pick("only_item")
	if kind < 0:
		var pool := r.perks.pool
		if one_life: # Only what still fits: one for you, one for the police.
			pool = pool.filter(func(k: int) -> bool: return (r.item if Items.is_timed(k) else r.saved) < 0)
			if pool.is_empty():
				return
		kind = Items.roll(r.place, racers.size(), ranking()[0].track_distance - r.track_distance, _rng, pool)
	happened.emit(&"item", id, kind)
	if one_life and not Items.is_timed(kind):
		r.saved = kind
	else:
		r.item = kind


func _use_item(r: RacerState) -> void:
	if r.item < 0 or r.rocket_time > 0.0:
		return
	var kind := r.item
	var targets := targets_of(r.id, kind)
	if Items.is_attack(kind) and targets.is_empty():
		happened.emit(&"no_target", r.id, kind) # Keep it for later.
		return
	r.item = -1
	happened.emit(&"use", r.id, kind)
	_start_item(r, kind)
	if not Items.is_timed(kind) and kind != Items.Kind.SPILL:
		for target in targets:
			attack(r.id, target, kind)


## Escape: what you saved hits the police car, and it drops back.
func _use_on_police(r: RacerState) -> void:
	if chase <= 0.0:
		happened.emit(&"no_target", r.id, r.saved) # Nobody there. Keep it!
		return
	var kind := r.saved
	r.saved = -1
	chase = 0.0
	happened.emit(&"use", r.id, kind)
	happened.emit(&"cops_hit", r.id, kind)


func _start_item(r: RacerState, kind: int) -> void:
	match kind:
		Items.Kind.TURBO:
			r.turbo_time = Items.TURBO_TIME * r.perks.turbo_time * r.perks.longer.get(Items.Kind.TURBO, 1.0)
			_boost(r, r.turbo_time, Tuning.num("boost_speed") + 1.0, true)
		Items.Kind.ROCKET:
			r.rocket_time = Items.ROCKET_TIME * r.perks.longer.get(Items.Kind.ROCKET, 1.0)
			r.set_state(RacerState.State.AIR)
		Items.Kind.SHIELD:
			r.shield_time = Items.SHIELD_TIME * r.perks.shield_time * r.perks.longer.get(Items.Kind.SHIELD, 1.0)
		Items.Kind.SPRINGS:
			r.spring_time = Items.SPRING_TIME * r.perks.timed * r.perks.longer.get(Items.Kind.SPRINGS, 1.0)
		Items.Kind.MAGNET:
			r.magnet_time = Items.MAGNET_TIME * r.perks.timed * r.perks.longer.get(Items.Kind.MAGNET, 1.0) # Coins are local, see coins.gd.
		Items.Kind.SPILL:
			var trap := _new_id()
			_lay_trap(trap, r.lane_index, r.track_distance - 3.6, _ground_height(r))
			tell.emit(&"trap", [trap, r.lane_index, r.track_distance - 3.6, _ground_height(r)])
			happened.emit(&"trap", r.id, trap)


## Who would this power-up go after right now? The crosshair shows these.
func targets_of(id: int, kind: int) -> Array[int]:
	var out: Array[int] = []
	if not Items.is_attack(kind):
		return out
	var me := racers[id]
	var reach: float = Items.ATTACK_REACH[kind]
	for o in ranking(): # From first to last.
		var gap := o.track_distance - me.track_distance
		if o == me or o.finish_time >= 0.0 or gap <= 0.0 or gap > reach:
			continue
		match kind:
			Items.Kind.HORN:
				out.append(o.id)
			Items.Kind.DRONE:
				if out.is_empty() and not o.perks.hidden: # Next one if the leader is hidden.
					out.append(o.id)
			_:
				out = [o.id] # Keeps the last one: the closest ahead.
	return out


func attack(owner: int, target: int, kind: int) -> void:
	var a := Attack.new()
	a.id = _new_id()
	a.kind = kind
	a.owner = owner
	a.target = target
	a.from = racers[owner].track_distance
	var gap := absf(racers[target].track_distance - a.from)
	a.total = minf(ATTACK_BASE_TIME + gap / ATTACK_METRES_PER_SECOND, ATTACK_LONGEST)
	a.window = minf(Tuning.num("dodge_window") * lerpf(0.75, 1.25, clampf(gap / 60.0, 0.0, 1.0)), a.total * 0.6)
	var quick := racers[target].perks.reaction # Sees it coming sooner, dodges it longer.
	a.window *= quick
	a.total += 0.6 * (quick - 1.0) + a.window * (1.0 - 1.0 / quick)
	a.time_left = a.total
	attacks.append(a)
	last_attack = a
	tell.emit(&"attack", [a.id, kind, owner, target, a.from, a.total, a.window])
	happened.emit(&"attack_start", target, a.id)


func _run_attacks(dt: float) -> void:
	for a: Attack in attacks.duplicate():
		var t := racers[a.target]
		a.time_left -= dt
		if a.dodged:
			if a.time_left <= 0.0:
				attacks.erase(a)
			continue
		if t.remote: # They decide. Until we hear from them it hangs right behind.
			a.aim = t.lane_index
			a.waited += dt
			a.time_left = maxf(a.time_left, 0.03)
			if a.waited > a.total + WAIT_FOR_ROOM + 2.0:
				attacks.erase(a) # Never heard back.
			continue
		if not a.open and a.time_left <= a.window:
			# Never unfair: it hangs back until you have a free lane to go to.
			if a.waited < WAIT_FOR_ROOM and t.rocket_time <= 0.0 and not has_room(t):
				a.waited += dt
				a.time_left += dt
				continue
			a.open = true
			a.opened_at = time
		if a.open and t.last_swap >= a.opened_at:
			a.dodged = true # Keeps flying down the old lane.
			last_attack = a
			tell.emit(&"attack_end", [a.id, false, true, a.aim])
			happened.emit(&"dodged", t.id, a.owner)
			continue
		a.aim = t.lane_index
		if a.time_left > 0.0:
			continue
		attacks.erase(a)
		last_attack = a
		# A shield can still stop it.
		var hit := t.finish_time < 0.0 and t.rocket_time <= 0.0 and _land_attack(a, t)
		tell.emit(&"attack_end", [a.id, hit, false, a.aim])
		happened.emit(&"attack_hit" if hit else &"attack_missed", t.id, a.owner)


## Is there a lane next door this racer could safely swap to right now?
func has_room(r: RacerState) -> bool:
	return can_swap(r, -1) or can_swap(r, 1)


func can_swap(r: RacerState, dir: int) -> bool:
	var lane := r.lane_index + dir
	if absi(lane) > 1 or r.is_stunned() or vehicle_beside(r, lane):
		return false
	var rival := _racer_beside(r, lane)
	if rival and (absi(lane + dir) > 1 or _racer_beside(rival, lane + dir) or vehicle_beside(rival, lane + dir)):
		return false # Can't shove them aside.
	var soon := Tuning.num("dodge_window") + 0.55
	for f in _near:
		if f.lane != lane or not f.is_hazard() or f.is_gone(time):
			continue
		var front := front_gap(f, r)
		if front > -1.5 and front < maxf(r.speed - f.speed, 5.0) * soon:
			return false
	return true


func _land_attack(a: Attack, t: RacerState) -> bool:
	match a.kind:
		Items.Kind.PAINT:
			if t.perks.paint_proof:
				happened.emit(&"immune", t.id, -1)
				return false
			if _is_protected(t) or t.shield_time > 0.0:
				return _try_stun(t, RacerState.State.SPIN, 0.1) # Uses up the shield.
			t.paint_time = Items.PAINT_TIME * racers[a.owner].perks.longer.get(Items.Kind.PAINT, 1.0)
			return true
		Items.Kind.HOOK:
			if not _try_stun(t, RacerState.State.SPIN, SPIN_TIME):
				return false
			_reel_in(a) # Yanked back, while the thrower gets pulled forward.
			return true
		Items.Kind.HORN:
			return _try_stun(t, RacerState.State.FLAT, 0.8)
	return _try_stun(t, RacerState.State.FLAT, CRASH_TIME)


func _reel_in(a: Attack) -> void:
	var me := racers[a.owner]
	var gap := racers[a.target].track_distance - me.track_distance
	if gap > 0.0 and not me.remote and not me.is_stunned():
		_boost(me, clampf(gap / 16.0, 0.7, 2.2), Tuning.num("boost_speed") + 7.0)


## Online, every phone counts from its own number, so there are no doubles.
func number_from(phone: int) -> void:
	_next_id = 1000 + phone * 100000


func _new_id() -> int:
	_next_id += 1
	return _next_id


# --- Kart against kart ----------------------------------------------------------

## `a` checks for `b` being just ahead in the same lane.
func _meet(a: RacerState, b: RacerState) -> void:
	if a.lane_index != b.lane_index:
		return
	var gap := b.track_distance - a.track_distance
	var drop := a.height - b.height
	if a.remote: # They do the hitting themselves. We only get pushed along.
		if gap >= 0.0 and gap < KART_LENGTH and absf(drop) <= 1.0 and not a.is_stunned() and not b.is_stunned() and a.rocket_time <= 0.0 and b.rocket_time <= 0.0:
			b.track_distance += (KART_LENGTH - gap) * 0.5
			b.speed = maxf(b.speed, minf(a.speed, b.speed + 1.0))
		return
	if a.rocket_time > 0.0 or b.rocket_time > 0.0:
		if a.rocket_time > 0.0 and absf(gap) < 2.4 and absf(drop) < 4.5 and _try_stun(b, RacerState.State.FLAT, CRASH_TIME):
			happened.emit(&"punched", b.id, a.id)
		return

	# Coming down on a rival. The window reaches forward to be generous.
	if not a.grounded and a.vertical_speed < 0.0 and not a.is_stunned() and gap > -1.6 and gap < 4.0:
		if a.state == RacerState.State.SLAM:
			if drop > -0.4 and drop < 1.8: # Swiped down on them: squashed!
				_launch(a, HEAD_BOUNCE)
				var squashed := _try_stun(b, RacerState.State.FLAT, CRASH_TIME)
				if squashed and a.perks.squash_boost:
					_boost(a, 0.8, Tuning.num("kart_speed") * 1.25)
				happened.emit(&"head_bonk" if squashed else &"head_hop", a.id, b.id)
			return
		if b.grounded and drop > 0.2 and drop < 1.6:
			_launch(a, HEAD_BOUNCE) # Just landed on their head: they only wobble.
			if a.perks.head_boost:
				_boost(a, 0.5, Tuning.num("kart_speed") * 1.18)
			happened.emit(&"head_hop", a.id, b.id)
			return

	if gap < 0.0 or gap >= KART_LENGTH or absf(drop) > 1.0 or a.is_stunned():
		return
	if b.is_stunned():
		# Never get stuck behind a dizzy kart: hop over it.
		if a.grounded:
			_launch(a, 7.5)
			happened.emit(&"hop", a.id, b.id)
		return
	# Boosting into someone's back: they spin out of your way.
	if a.ram_time > 0.0 and _try_stun(b, RacerState.State.SPIN, SPIN_TIME):
		happened.emit(&"rammed", b.id, a.id)
		for lane: int in ([1, -1] if b.lane_index == 0 else [0]):
			if _racer_beside(b, lane) == null and vehicle_beside(b, lane) == null:
				_push(b, lane)
				break
		return
	# Rubber bumper: the kart in front gets pushed, the one behind loses a little.
	var overlap := KART_LENGTH - gap
	a.track_distance -= overlap * 0.5
	if not b.remote:
		b.track_distance += overlap * 0.5
	if a.speed > b.speed:
		var was := a.speed
		a.speed = b.speed - 1.0
		if not b.remote:
			b.speed = was + 1.0
		if a.bump_cooldown <= 0.0:
			a.bump_cooldown = 0.5
			happened.emit(&"bump", a.id, b.id)


func _update_drafts(dt: float) -> void:
	for a in racers:
		if a.remote:
			continue
		var tucked := false
		if a.boost_time <= 0.0 and a.rocket_time <= 0.0 and not a.is_stunned():
			for b in racers:
				var gap := b.track_distance - a.track_distance
				if a != b and a.lane_index == b.lane_index and absf(a.height - b.height) < 1.0 and gap > DRAFT_NEAR and gap < DRAFT_FAR \
						and b.speed > 15.0:
					tucked = true
		if tucked:
			a.draft += dt / DRAFT_FILL_TIME * a.perks.draft
			if a.draft >= 1.0:
				a.draft = 0.0
				_boost(a, 1.0, Tuning.num("kart_speed") * DRAFT_SPEED)
				happened.emit(&"draft", a.id, -1)
		else:
			a.draft = maxf(0.0, a.draft - dt * 0.8)


func _rank() -> void:
	var order := ranking()
	for i in order.size():
		order[i].place = i + 1


func ranking() -> Array[RacerState]:
	var order := racers.duplicate()
	order.sort_custom(func(a: RacerState, b: RacerState) -> bool:
		var a_done := a.finish_time >= 0.0
		var b_done := b.finish_time >= 0.0
		if a_done and b_done:
			return a.finish_time < b.finish_time
		if a_done != b_done:
			return a_done
		return a.track_distance > b.track_distance)
	return order
