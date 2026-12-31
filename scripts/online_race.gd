class_name OnlineRace
extends RefCounted
## One race with real players. Sits between RaceSim and Party: sends what our
## racers do, and lets the others do what we hear.
##
## Everybody calls themselves racer 0 on their own phone. In messages every racer
## has the same number for everybody ("world" number): world() and local() swap.
##
##   ["s", seat, race time, [[racer, ...packet], ...]]   20 times a second
##   ["e", event, racer, other]                          RaceSim.happened
##   ["t", what, data]                                   RaceSim.tell

signal took_over(id: int) ## This racer's owner left: it needs a bot now.

const EVERY := 3 ## Physics ticks between updates.
const MOST_LATE := 0.35
const SILENT := 600 ## Ticks (10 seconds) without news: we stop waiting for them.
## Events where `other` is a racer too.
const BOTH_RACERS: Array[StringName] = [&"attack_hit", &"attack_missed", &"dodged", &"shove", &"bounce", &"bump", &"head_hop", &"head_bonk", &"rammed", &"punched", &"hop"]
## The rest that others get to see and hear.
const SHARED: Array[StringName] = [&"lane", &"jump", &"ramp", &"start_boost", &"stomp", &"land", &"duck", &"slam", &"curb", &"pad", &"draft",
	&"bonk", &"slip", &"smash", &"immune", &"blocked", &"trap", &"trap_gone", &"use", &"finish"]
## tell() messages: which numbers in the data are racers.
const TOLD := { &"stun": [0], &"push": [0], &"attack": [2, 3], &"attack_end": [], &"trap": [], &"trap_gone": [], &"knocked": [] }
const TOLD_SIZES := { &"stun": 3, &"push": 3, &"attack": 7, &"attack_end": 4, &"trap": 4, &"trap_gone": 1, &"knocked": 2 }

var counting := false ## Everybody is ready.
var names: Array[String] = [] ## By local number. "" = a bot.
var looks: Array[Dictionary] = []
var spots: Array = []
var race_seed := 1

var _sim: RaceSim
var _party: Party
var _me := 0 ## My world number.
var _owners: Array[int] = [] ## World number -> seat.
var _hearing := false
var _tick := 0
var _heard := {} ## Seat -> tick of the last news.
var _skew := {} ## Seat -> smallest clock difference seen.


## null if the host sent something that makes no sense.
static func make(info: Dictionary, sim: RaceSim, party: Party) -> OnlineRace:
	var racers: Variant = info.get("racers")
	var grid: Variant = info.get("spots")
	if not racers is Array or not grid is Array or racers.size() < 2 or racers.size() > 6 or grid.size() != racers.size():
		return null
	var o := OnlineRace.new()
	o._sim = sim
	o._party = party
	o._me = -1
	for i in racers.size():
		if not racers[i] is Array or racers[i].size() < 3:
			return null
		var from := int(racers[i][0])
		o._owners.append(maxi(from, 0))
		if from == party.seat:
			o._me = i
	if o._me < 0:
		return null
	for l in racers.size():
		var line: Array = racers[o.world(l)]
		o.names.append("" if int(line[0]) < 0 else str(line[1]).left(14))
		var p := Party.check_parts(line[2])
		o.looks.append(Catalog.look(p[0], p[1], p[2], p[3], p[4]))
		o.spots.append(clampi(int(grid[o.world(l)]), 0, 5))
	o.race_seed = int(info.get("seed", 1))
	return o


## Only settings that exist, with the right kind of value.
static func check_rules(rules: Variant) -> Dictionary:
	var out := {}
	if rules is Dictionary:
		for key: String in rules:
			if Tuning.SLIDERS.has(key) and rules[key] is float:
				out[key] = clampf(rules[key], Tuning.SLIDERS[key][2], Tuning.SLIDERS[key][3])
			elif Tuning.SWITCHES.has(key) and rules[key] is bool:
				out[key] = rules[key]
			elif Tuning.PICKS.has(key) and rules[key] is float:
				out[key] = int(rules[key])
	return out


func world(id: int) -> int:
	return _me if id == 0 else id - 1 if id - 1 < _me else id


func local(number: int) -> int:
	return 0 if number == _me else number + 1 if number < _me else number


## Call after RaceSim.setup().
func begin() -> void:
	_sim.number_from(_party.seat)
	for r in _sim.racers:
		r.remote = not is_mine(r.id)
	_sim.happened.connect(_on_happened)
	_sim.tell.connect(_on_tell)
	_party.news.connect(_on_news)
	_party.gone.connect(_on_gone)


func end() -> void:
	if _sim.happened.is_connected(_on_happened):
		_sim.happened.disconnect(_on_happened)
		_sim.tell.disconnect(_on_tell)
		_party.news.disconnect(_on_news)
		_party.gone.disconnect(_on_gone)
	for r in _sim.racers:
		r.remote = false


func is_mine(id: int) -> bool:
	return _owners[world(id)] == _party.seat


## Is a real player still driving? Then the host has to keep the bots going.
func needs_me() -> bool:
	return _party.mode == Party.Mode.HOST and _party.waits_for() != null


## A friend who's still driving. Not if we haven't heard from them for a while.
func is_driving(id: int) -> bool:
	return names[id] != "" and _sim.racers[id].finish_time < 0.0 and _tick - _heard.get(_owners[world(id)], 0) < SILENT


# --- Sending ------------------------------------------------------------------------

## After every step of the race.
func tick() -> void:
	_tick += 1
	if not _party.is_on() or _tick % EVERY != 0:
		return
	var list := []
	for r in _sim.racers:
		if not r.remote:
			list.append([world(r.id)] + r.to_packet())
	_party.say(["s", _party.seat, snappedf(_sim.time, 0.001), list])


func _on_happened(event: StringName, id: int, other: int) -> void:
	if _hearing or not _party.is_on():
		return
	if event in BOTH_RACERS:
		_party.say(["e", event, world(id), world(other)])
	elif event in SHARED:
		_party.say(["e", event, world(id), other])


func _on_tell(what: StringName, data: Array) -> void:
	if _hearing or not _party.is_on():
		return
	data = data.duplicate()
	for i: int in TOLD[what]:
		data[i] = world(data[i])
	_party.say(["t", what, data])


# --- Hearing ------------------------------------------------------------------------

func _on_news(_from: int, m: Array) -> void:
	_hearing = true
	match m[0]:
		"s":
			if m.size() == 4 and m[1] is float and m[2] is float and m[3] is Array and _sim.running:
				_hear_places(int(m[1]), m[2], m[3])
		"e":
			if m.size() == 4 and m[1] is String and _is_racer(m[2]) and m[3] is float:
				_hear_event(StringName(m[1]), int(m[2]), int(m[3]))
		"t":
			if m.size() == 3 and m[1] is String and TOLD.has(StringName(m[1])) and m[2] is Array:
				_hear_tell(StringName(m[1]), m[2])
	_hearing = false


func _is_racer(number: Variant) -> bool:
	return number is float and number >= 0.0 and number < _owners.size()


func _hear_places(from: int, then: float, list: Array) -> void:
	_heard[from] = _tick
	# How old is this? The quickest message we've had shows how our clocks differ.
	var gap := _sim.time - then
	_skew[from] = minf(_skew.get(from, gap) + 0.001, gap)
	var late := clampf(gap - _skew[from] + _party.delay_from(from), 0.0, MOST_LATE)
	for p: Variant in list:
		if p is Array and p.size() == 14 and p.all(func(v: Variant) -> bool: return v is float) and _is_racer(p[0]):
			var r := _sim.racers[local(int(p[0]))]
			if r.remote:
				r.apply_packet(p.slice(1), late)


func _hear_event(event: StringName, number: int, other: int) -> void:
	if event in BOTH_RACERS:
		if other < 0 or other >= _owners.size():
			return
		_sim.happened.emit(event, local(number), local(other))
	elif event in SHARED:
		_sim.happened.emit(event, local(number), other)


func _hear_tell(what: StringName, data: Array) -> void:
	if data.size() != TOLD_SIZES[what]:
		return
	data = data.duplicate()
	for i in data.size():
		if data[i] is bool:
			continue
		if not data[i] is float:
			return
		if i in TOLD[what]:
			if not _is_racer(data[i]):
				return
			data[i] = local(int(data[i]))
	_sim.hear(what, data)


# --- Somebody left ------------------------------------------------------------------

func _on_gone(from: int) -> void:
	if _party.mode == Party.Mode.HOST:
		for n in _owners.size():
			if _owners[n] == from:
				_owners[n] = 0
				_take(local(n))
	else: # The party is over. Finish the race on your own.
		for r in _sim.racers:
			if r.remote:
				_take(r.id)


func _take(id: int) -> void:
	_sim.racers[id].remote = false
	_sim.racers[id].next_row = 0
	names[id] = ""
	took_over.emit(id)
