class_name CourseLayout
## Builds a sprint course from hand-made pieces: easy at the start, hard at the
## end. The same seed always gives the same course (share the seed online).

const K := TrackFeature.Kind
const FIRST_ROW := 60.0
const LAST_ROW := 45.0       ## Free road before the finish line.
const ROOF := 2.9            ## On top of a bus.
const GO := 1                ## Drives along with you.
const COME := -1             ## Drives towards you!

## Easy pieces until this part of the race, then medium ones, then hard ones.
const STAGES: Array[float] = [0.15, 0.42]
## Metres between pieces: lots of room at the start, hardly any at the end.
const GAP_START := 42.0
const GAP_END := 19.0 ## A jump lands about 13 m after the obstacle. Leave time for the next move.
## Extra jumps and ducks in the open lanes next to traffic. None at the start.
const FILL_FROM := 0.08
const FILL_SPACE := 19.0 ## Never closer than this to something in the same lane.
const FILLERS: Array = [K.CONES, K.BARRICADE, K.PIPE, K.SIGN, K.BOXES, K.BOOM]

## A piece is a list of [lane, kind, metres from its start, height it stands on,
## GO or COME]. The last three can be left out. Pieces get mirrored at random.
## Always leave a way through on the ground!
const EASY: Array = [
	[[0, K.CONES]],
	[[0, K.BARRICADE]],
	[[-1, K.CONES], [1, K.CONES]],
	[[0, K.CLOSED]],
	[[0, K.PIPE], [1, K.CONES]],
	[[-1, K.OIL], [0, K.BARRICADE]],
	[[-1, K.SIGN], [0, K.SIGN]],
	[[0, K.CAR, 2.2]],
	[[0, K.BOXES], [1, K.OIL]],
	[[-1, K.BARRICADE], [0, K.BARRICADE], [1, K.BARRICADE]],
	[[-1, K.CAR, 2.2], [1, K.DUMPSTER]],
]
const MEDIUM: Array = [
	[[-1, K.SIGN], [0, K.SIGN], [1, K.SIGN]],
	[[-1, K.BARRICADE], [0, K.CONES], [1, K.BARRICADE]],
	[[-1, K.CLOSED], [0, K.CLOSED]],
	[[-1, K.DUMPSTER], [0, K.PIPE], [1, K.DUMPSTER]],
	[[-1, K.PIPE], [0, K.PIPE], [1, K.PIPE]],
	[[-1, K.CAR, 2.2], [0, K.SIGN, 2.2], [1, K.CAR, 2.2]],
	[[0, K.BOLLARDS], [1, K.CONES]],
	[[-1, K.BARREL], [0, K.CLOSED]],
	[[-1, K.BOOM], [0, K.BOOM], [1, K.CLOSED]],
	[[-1, K.BOXES], [0, K.BOXES], [1, K.BOXES]],
	[[-1, K.BUS, 6.0], [0, K.BARRICADE, 6.0], [1, K.CAR, 2.2]],
	[[-1, K.CLOSED], [0, K.PAD], [1, K.DUMPSTER]],
	[[-1, K.CAR, 2.2], [0, K.CAR, 2.2], [1, K.CAR, 2.2]],
]
const HARD: Array = [
	[[-1, K.CLOSED], [0, K.SIGN], [1, K.CLOSED]],
	[[-1, K.SIGN], [0, K.BARRICADE], [1, K.DUMPSTER]],
	[[-1, K.BOLLARDS], [0, K.BOLLARDS], [1, K.BARRICADE]],
	[[-1, K.BARREL], [0, K.BARREL], [1, K.BARREL]],
	[[-1, K.BOOM], [0, K.BOOM], [1, K.BOOM]],
	[[-1, K.BUS, 6.0], [0, K.PIPE, 6.0], [1, K.BUS, 6.0]],
	[[-1, K.SIGN], [0, K.SIGN], [1, K.SIGN]],
	[[-1, K.BARRICADE], [0, K.SIGN], [1, K.BARRICADE]],
	[[-1, K.DUMPSTER], [0, K.BARREL], [1, K.CLOSED]],
	[[-1, K.BOLLARDS], [0, K.SIGN], [1, K.CLOSED]],
	[[-1, K.CLOSED], [0, K.PAD], [1, K.BOLLARDS]],
	[[-1, K.PIPE], [0, K.DUMPSTER], [1, K.BOOM]],
	[[-1, K.CAR, 2.2], [0, K.CAR, 2.2], [1, K.BUS, 6.0]],
]
## Moving traffic. One lane always stays open, with things to jump or duck.
## GO lanes need free road ahead, COME lanes need free road before them.
const EASY_TRAFFIC: Array = [
	[[0, K.CAR, 16.0, 0.0, GO], [-1, K.CONES, 30.0], [1, K.BARRICADE, 56.0]],
	[[-1, K.BUS, 20.0, 0.0, GO], [0, K.CONES, 36.0], [1, K.PIPE, 66.0]],
	[[1, K.CAR, 72.0, 0.0, COME], [0, K.CLOSED, 34.0], [-1, K.BOXES, 62.0]],
	[[-1, K.BUS, 20.0, 0.0, GO], [1, K.BUS, 40.0], [0, K.BARRICADE, 40.0], [0, K.CONES, 72.0]],
]
const TRAFFIC: Array = [
	[[-1, K.BUS, 20.0, 0.0, GO], [-1, K.BUS, 35.0, 0.0, GO], [0, K.PIPE, 28.0], [0, K.BARRICADE, 60.0], [1, K.CLOSED, 30.0], [1, K.CAR, 64.0]],
	[[1, K.BUS, 78.0, 0.0, COME], [0, K.CAR, 18.0, 0.0, GO], [-1, K.SIGN, 30.0], [-1, K.CONES, 60.0]],
	[[0, K.BUS, 20.0, 0.0, GO], [0, K.CAR, 32.0, 0.0, GO], [0, K.BUS, 44.0, 0.0, GO], [-1, K.BARRICADE, 30.0], [-1, K.SIGN, 62.0], [1, K.PIPE, 44.0], [1, K.BOXES, 76.0]],
	[[1, K.RAMP, 4.0], [1, K.BUS, 28.0], [0, K.BUS, 32.0, 0.0, GO], [0, K.BUS, 47.0, 0.0, GO], [-1, K.CONES, 24.0], [-1, K.PIPE, 54.0], [-1, K.BARRICADE, 84.0]],
	[[-1, K.BUS, 78.0, 0.0, COME], [1, K.BUS, 22.0, 0.0, GO], [0, K.CONES, 26.0], [0, K.SIGN, 58.0]],
]
const HARD_TRAFFIC: Array = [
	[[-1, K.BUS, 20.0, 0.0, GO], [1, K.CAR, 74.0, 0.0, COME], [1, K.CAR, 84.0, 0.0, COME], [0, K.SIGN, 26.0], [0, K.BARRICADE, 54.0], [0, K.PIPE, 82.0]],
	[[0, K.BUS, 80.0, 0.0, COME], [-1, K.BUS, 22.0, 0.0, GO], [-1, K.BUS, 37.0, 0.0, GO], [1, K.CONES, 26.0], [1, K.SIGN, 54.0], [1, K.BOOM, 82.0]],
	[[-1, K.CAR, 20.0, 0.0, GO], [0, K.BUS, 30.0, 0.0, GO], [1, K.CAR, 40.0], [1, K.PIPE, 70.0]],
	[[-1, K.BUS, 78.0, 0.0, COME], [-1, K.BUS, 93.0, 0.0, COME], [1, K.BUS, 20.0, 0.0, GO], [0, K.BARREL, 34.0], [0, K.SIGN, 62.0], [0, K.CONES, 90.0]],
	[[-1, K.RAMP, 4.0], [-1, K.BUS, 28.0], [0, K.BUS, 34.0, 0.0, GO], [0, K.BUS, 49.0, 0.0, GO], [1, K.SIGN, 28.0], [1, K.BARRICADE, 56.0], [1, K.PIPE, 84.0]],
]
## Ramps. Time it right and you fly onto the roofs, away from the traffic.
const ROUTES: Array = [
	# Over two parked cars.
	[[0, K.RAMP, 4.0], [0, K.CAR, 24.0], [0, K.CAR, 30.0], [-1, K.CONES, 26.0]],
	# Two buses, hop across to one more, then back.
	[[-1, K.RAMP, 4.0], [-1, K.BUS, 28.0], [-1, K.BUS, 43.0], [0, K.BUS, 53.0], [-1, K.BUS, 64.0],
		[0, K.ITEM, 56.0, ROOF], [1, K.BARRICADE, 34.0], [1, K.PIPE, 60.0]],
	# A long bus train down the middle, traffic on both sides.
	[[0, K.RAMP, 4.0], [0, K.BUS, 28.0], [0, K.BUS, 43.0], [0, K.BUS, 58.0],
		[0, K.PAD, 58.0, ROOF], [-1, K.CAR, 36.0], [1, K.CAR, 50.0], [-1, K.SIGN, 60.0]],
]
const HARD_ROUTES: Array = [
	# A gap between the buses: jump it!
	[[-1, K.RAMP, 4.0], [-1, K.BUS, 28.0], [-1, K.BUS, 49.0], [0, K.BUS, 64.0],
		[-1, K.ITEM, 51.0, ROOF], [0, K.CLOSED, 40.0], [1, K.BARRICADE, 30.0], [1, K.SIGN, 50.0], [1, K.PIPE, 70.0]],
]


static func make(length: float, course_seed: int) -> Array[TrackFeature]:
	var maker := Maker.new(course_seed)
	var features: Array[TrackFeature] = []
	while maker.at < length - LAST_ROW:
		features.append_array(maker.next(maker.at / length, length - maker.at))
	return features


## Makes a course one piece at a time. A race makes them all at once, an
## infinite run asks for the next one whenever the road ahead gets empty.
class Maker:
	var at := FIRST_ROW ## Where the next piece starts.
	var _rng := RandomNumberGenerator.new()
	var _amount := Tuning.num("obstacles")
	var _only := Tuning.pick("only_obstacle")
	var _moving := Tuning.on("traffic_moves")
	var _decks: Array = [[], [], [], [], [], [], [], []]
	var _sources: Array = [EASY, MEDIUM, HARD, ROUTES, ROUTES + HARD_ROUTES, EASY_TRAFFIC, TRAFFIC, TRAFFIC + HARD_TRAFFIC]
	var _piece_id := 0
	var _row_id := 0
	var _next_id := 0

	func _init(course_seed: int) -> void:
		_rng.seed = course_seed

	## `heat` = how hard: 0 is the start, 1 the end of a race. `left` = metres of
	## road left: long pieces need room.
	func next(heat: float, left := INF) -> Array[TrackFeature]:
		var features: Array[TrackFeature] = []
		var stage := 0
		while stage < 2 and heat > STAGES[stage]:
			stage += 1
		var step := CourseLayout.gap_at(heat, _amount)
		var piece: Array = []
		if _piece_id % 7 == 2 or (_piece_id % 7 == 6 and heat < 0.3):
			if Tuning.on("items_on"):
				piece = [[-1, K.ITEM], [0, K.ITEM], [1, K.ITEM]]
				step = maxf(step * 0.75, 18.0)
		elif _piece_id % 7 == 5 and left > 160.0 and _only < 0:
			piece = CourseLayout._draw(_decks, 3 if stage < 2 else 4, _sources, _rng)
			step += 12.0 # A little room to land.
		elif (_piece_id % 7 == 1 or _piece_id % 7 == 4) and left > 170.0 and _only < 0 and _amount > 0.0:
			piece = CourseLayout._draw(_decks, 5 + stage, _sources, _rng)
		elif _rng.randf() < _amount:
			piece = CourseLayout._single_kind_piece(_only as TrackFeature.Kind, _rng) if _only >= 0 else CourseLayout._draw(_decks, stage, _sources, _rng)
		if at > FIRST_ROW and piece.any(func(item: Array) -> bool: return item[1] == K.BARREL and CourseLayout._along(item) < 1.0):
			at += TrackFeature.ROLL_DISTANCE * 0.8 # Barrels roll towards you.
		var flip := -1 if _rng.randf() < 0.5 else 1
		var ends := 0.0
		piece = piece.duplicate()
		if _moving:
			CourseLayout._add_convoys(piece, heat * _amount, _rng)
		CourseLayout._fill(piece, heat, _amount, _moving, _rng)
		piece.sort_custom(func(a: Array, b: Array) -> bool: return CourseLayout._along(a) < CourseLayout._along(b))
		var row_start := -INF
		for item: Array in piece:
			var along := CourseLayout._along(item)
			var f := TrackFeature.new(_next_id, item[1], item[0] * flip, at + along, -1, item[3] if item.size() > 3 else 0.0)
			_next_id += 1
			f.piece = _piece_id
			if item.size() > 4 and _moving:
				f.drive = item[4]
				f.starts_at = at - TrackFeature.START_AHEAD
			else:
				# Things close together count as one row to dodge.
				if along > row_start + 9.0:
					row_start = along
					_row_id += 1
				f.row = _row_id
			features.append(f)
			if along > 0.0:
				ends = maxf(ends, along + f.half_length + (TrackFeature.DRIVE_DISTANCE if f.drive > 0 else 0.0))
		at += ends + step
		_piece_id += 1
		return features


## Metres between pieces at this part of the race.
static func gap_at(heat: float, amount: float) -> float:
	return maxf(lerpf(GAP_START, GAP_END, pow(heat, 0.5)) / maxf(amount, 1.0), 17.0)


## Later in the race, cars and buses drive in groups instead of alone.
static func _add_convoys(piece: Array, chance: float, rng: RandomNumberGenerator) -> void:
	for item: Array in piece.duplicate():
		if item.size() < 5 or rng.randf() > chance:
			continue
		var kind: TrackFeature.Kind = K.BUS if rng.randf() < 0.55 else K.CAR
		var at: float = item[2] + TrackFeature.HALF_LENGTHS[item[1]] + TrackFeature.HALF_LENGTHS[kind] + 4.0
		var free := true
		for other: Array in piece:
			if other[0] == item[0] and other != item and absf(_along(other) - at) < 16.0:
				free = false
		if free:
			piece.append([item[0], kind, at, 0.0, item[4]])


## Puts more to jump and duck in the lanes that have no traffic or ramp.
## You can always get past these in your own lane, so there's always a way.
static func _fill(piece: Array, heat: float, amount: float, moving: bool, rng: RandomNumberGenerator) -> void:
	if heat < FILL_FROM or amount <= 0.0:
		return
	if piece.is_empty():
		return
	var ends := 0.0
	var open: Array[int] = [-1, 0, 1]
	for item: Array in piece:
		var goes := moving and item.size() > 4
		if goes or item[1] == K.RAMP or item[1] == K.PAD:
			open.erase(item[0])
		ends = maxf(ends, _along(item) + (TrackFeature.DRIVE_DISTANCE if goes and item[4] == GO else 0.0))
	if ends < 30.0: # Just one row. Later on the lanes it left open fill up too.
		if ends < 1.0 and heat > 0.3 and piece.size() < 3 and piece[0][1] != K.ITEM:
			for lane: int in [-1, 0, 1]:
				if not piece.any(func(item: Array) -> bool: return item[0] == lane) and rng.randf() < heat:
					piece.append([lane, FILLERS[rng.randi() % FILLERS.size()], 0.0])
		return
	var space := maxf(FILL_SPACE, gap_at(heat, amount))
	for lane in open:
		var at := 14.0
		while at < ends:
			var free := true
			for item: Array in piece:
				var room := space
				if item.size() > 3 and item[3] > 0.0:
					continue # On a roof.
				if TrackFeature.ROOFS.has(item[1]):
					room += TrackFeature.HALF_LENGTHS[item[1]]
				if item[0] == lane and absf(_along(item) - at) < room:
					free = false
					break
			if free and rng.randf() < minf(0.35 + heat * 1.6, 1.0) * minf(amount, 1.0):
				piece.append([lane, FILLERS[rng.randi() % FILLERS.size()], at])
				at += space
			else:
				at += 3.0


static func _along(item: Array) -> float:
	return item[2] if item.size() > 2 else 0.0


static func _draw(decks: Array, which: int, sources: Array, rng: RandomNumberGenerator) -> Array:
	if decks[which].is_empty():
		decks[which] = _shuffled(sources[which], rng)
	return decks[which].pop_back()


static func _single_kind_piece(kind: TrackFeature.Kind, rng: RandomNumberGenerator) -> Array:
	var lanes := [-1, 0, 1]
	if TrackFeature.SOLVES[kind] == TrackFeature.Solve.AROUND or rng.randf() < 0.5:
		lanes.remove_at(rng.randi_range(0, 2))
	var along: float = TrackFeature.HALF_LENGTHS[kind] if TrackFeature.ROOFS.has(kind) else 0.0
	return lanes.map(func(lane: int) -> Array: return [lane, kind, along])


static func _shuffled(source: Array, rng: RandomNumberGenerator) -> Array:
	var out := source.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var hold: Array = out[i]
		out[i] = out[j]
		out[j] = hold
	return out
