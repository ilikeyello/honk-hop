class_name Party
extends Node
## A party of real players, joined with a code. The host picks the rules and
## starts the race. Everybody only talks to the host, who passes things on.
##
## Messages are lists, sent as text. The first item says what it is:
##   guest to host:  hello, look, back, set
##   host to guest:  no, room, race, count
##   both ways:      ping, pong, and s / e / t for the race (see online_race.gd)
## Never trust what comes in: it's checked before it's used.

signal changed
signal failed(why: String) ## See WHY.
signal race_wanted(info: Dictionary) ## Get ready for this race, then call set_up().
signal go ## Everybody is ready: start counting down.
signal news(from: int, message: Array) ## A race message from this seat.
signal gone(seat: int) ## Somebody left. 0 = the host, so the party is over.

enum Mode { OFF, OPENING, HOST, JOINING, GUEST }

const VERSION := 1 ## Raise it when phones with an older game can't play along anymore.
const CODE_LENGTH := 5
const MOST := 5 ## Guests.
const SILENCE := 9.0 ## Seconds without a word: they're gone.
const WAIT_FOR_SET := 10.0
const NICKNAMES: Array[String] = ["Waffles", "Noodle", "Pickles", "Turnip", "Biscuit", "Bubbles", "Nugget", "Moose", "Taco", "Waddles",
	"Burrito", "Pogo", "Sprout", "Dumpling", "Beans", "Muffin", "Gizmo", "Rocket", "Pretzel", "Banjo", "Tofu", "Zigzag", "Peanut", "Churro"]
const WHY := {
	"nobody": "There's no party with that code. Is it still open on your friend's phone?",
	"full": "That party is full.",
	"version": "You two have different versions of the game. Close it on both phones and open it again.",
	"blocked": "Found the party, but these two networks won't connect. Try both phones on Wi-Fi, or on the same Wi-Fi.",
	"server": "Can't reach the internet right now. Try again in a moment.",
	"browser": "This browser can't play online. Try Safari or Chrome.",
	"ended": "The party is over. The host left, or the connection broke.",
}


## Somebody else in the party.
class Member extends Friends.Friend:
	var id := ""       ## Their name on the wire (host only).
	var seat_no := 0   ## 0 = host.
	var parts: Array = [] ## Their look, as ids.
	var busy := false  ## Still in a race.
	var is_set := false ## Has the next race ready.
	var heard := 0.0   ## Seconds since we heard from them.
	var trip := 0.06   ## Seconds a message takes to get there and back.


var mode := Mode.OFF
var code := ""
var seat := 0 ## Mine.
var others: Array[Member] = []
var chosen := {} ## The host's choices on the match page.
var wire: Wire

var _in_race := false
var _waiting := -1.0 ## Host: seconds until the race starts anyway.
var _go_in := -1.0
var _tick := 0.0
var _clock := 0.0
var _sent_look: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if wire == null:
		wire = WebWire.make()


## Only the browser version can play online for now.
func can_play() -> bool:
	return wire != null


func is_on() -> bool:
	return mode == Mode.HOST or mode == Mode.GUEST


func host_member() -> Member:
	return others[0] if mode == Mode.GUEST and not others.is_empty() else null


## Anybody who hasn't seen the end of the last race yet?
func waits_for() -> Member:
	for m in others:
		if m.busy:
			return m
	return null


static func my_parts() -> Array:
	var u := SaveData.using
	return [u.body, u.wheels, u.paint, u.driver, SaveData.styles.get(u.driver, "")]


# --- Opening and joining ------------------------------------------------------------

func open() -> void:
	leave()
	if not can_play():
		return
	mode = Mode.OPENING
	code = str(randi_range(0, 99999)).pad_zeros(CODE_LENGTH)
	wire.host(code)
	changed.emit()


func join(with_code: String) -> void:
	leave()
	if not can_play():
		return
	mode = Mode.JOINING
	code = with_code
	wire.join(code)
	changed.emit()


func leave() -> void:
	if mode == Mode.OFF:
		return
	mode = Mode.OFF
	wire.close()
	others.clear()
	seat = 0
	_in_race = false
	_waiting = -1.0
	_go_in = -1.0
	changed.emit()


func _fail(why: String) -> void:
	var was := mode
	leave()
	if was == Mode.GUEST:
		gone.emit(0)
	failed.emit(why)


# --- Talking ------------------------------------------------------------------------

## To everybody (guests: to the host, who passes race messages on).
func say(message: Array) -> void:
	var text := JSON.stringify(message)
	for m in others:
		if m.id != "":
			wire.send(m.id, text)


func _say_to(m: Member, message: Array) -> void:
	wire.send(m.id, JSON.stringify(message))


func _process(dt: float) -> void:
	if mode == Mode.OFF:
		return
	for n: Array in wire.take():
		_happened(n)
		if mode == Mode.OFF:
			return
	_clock += dt
	_tick -= dt
	if _tick <= 0.0:
		_tick = 1.0
		say(["ping", snappedf(_clock, 0.001)])
		if mode == Mode.GUEST and _sent_look != my_parts():
			_sent_look = my_parts()
			say(["look", _sent_look])
	for m: Member in others.duplicate():
		if m.id == "":
			continue
		m.heard += minf(dt, 0.1) # Our own hiccups don't count.
		if m.heard > SILENCE:
			wire.drop(m.id)
			_lost(m)
			if mode == Mode.OFF:
				return
	if _waiting >= 0.0:
		_waiting -= dt
		if _waiting < 0.0 or others.all(func(m: Member) -> bool: return m.is_set or not m.busy):
			_waiting = -1.0
			# Everybody hears it a moment later. Wait just as long ourselves.
			_go_in = others.reduce(func(most: float, m: Member) -> float: return maxf(most, m.trip * 0.5), 0.0)
			say(["count"])
	if _go_in >= 0.0:
		_go_in -= dt
		if _go_in < 0.0:
			go.emit()


func _happened(n: Array) -> void:
	match n[0]:
		"open":
			if mode == Mode.OPENING:
				mode = Mode.HOST
				changed.emit()
		"join":
			if mode == Mode.JOINING:
				var m := Member.new()
				m.id = n[1]
				others = [m]
				_sent_look = my_parts()
				say(["hello", VERSION, SaveData.nick(), _sent_look])
		"data":
			var m := _find(n[1])
			var message: Variant = JSON.parse_string(n[2]) if n[2].length() < 20000 else null
			if message is Array and not message.is_empty() and message[0] is String:
				if m:
					m.heard = 0.0
				if mode == Mode.HOST:
					_from_guest(n[1], m, message)
				elif m:
					_from_host(m, message)
		"left":
			var m := _find(n[1])
			if m:
				_lost(m)
		"error":
			if n[1] == "taken":
				open() # Somebody has that code. Try another one.
			elif mode != Mode.HOST:
				_fail(n[1])


func _find(id: String) -> Member:
	for m in others:
		if m.id == id:
			return m
	return null


func _lost(m: Member) -> void:
	if mode == Mode.JOINING:
		_fail("blocked")
	elif mode == Mode.GUEST:
		_fail("ended")
	else:
		others.erase(m)
		gone.emit(m.seat_no)
		_tell_room()


# --- Host ---------------------------------------------------------------------------

func _from_guest(id: String, m: Member, message: Array) -> void:
	if m == null:
		if message[0] != "hello" or message.size() < 4:
			return
		var why := "version" if message[1] != VERSION else "full" if others.size() >= MOST else ""
		if why != "":
			wire.send(id, JSON.stringify(["no", why]))
			wire.drop(id)
			return
		m = Member.new()
		m.id = id
		m.name = _free_name(str(message[2]).strip_edges().left(12))
		_dress(m, message[3])
		m.seat = Friends.Seat.JOINED
		m.seat_no = range(1, MOST + 1).filter(func(s: int) -> bool: return others.all(func(o: Member) -> bool: return o.seat_no != s))[0]
		others.append(m)
		_tell_room()
		return
	match message[0]:
		"look":
			if message.size() > 1:
				_dress(m, message[1])
				_tell_room()
		"back":
			m.busy = false
			_tell_room()
		"set":
			m.is_set = true
		"s", "e", "t":
			var text := JSON.stringify(message)
			for o in others:
				if o != m and o.busy:
					wire.send(o.id, text)
			news.emit(m.seat_no, message)
		_:
			_ping(m, message)


func _free_name(wanted: String) -> String:
	var taken: Array = others.map(func(o: Member) -> String: return o.name) + [SaveData.nick()]
	var out := wanted if wanted != "" else "Friend"
	var n := 2
	while out in taken:
		out = "%s %d" % [wanted, n]
		n += 1
	return out


## Tells everybody who's in and what the rules are.
func _tell_room() -> void:
	if mode != Mode.HOST:
		return
	var list := [[0, SaveData.nick(), my_parts(), _in_race]]
	for m in others:
		list.append([m.seat_no, m.name, m.parts, m.busy])
	for m in others:
		_say_to(m, ["room", m.seat_no, list, chosen])
	changed.emit()


func choose(new_choices: Dictionary) -> void:
	if mode == Mode.HOST and chosen != new_choices:
		chosen = new_choices.duplicate()
		_tell_room()


## Starts a race for the whole party. Bots fill up to `racers`.
func begin(rules: Dictionary, racers: int) -> void:
	if mode != Mode.HOST or others.is_empty() or waits_for():
		return
	var list := [[0, SaveData.nick(), my_parts()]]
	for m in others:
		list.append([m.seat_no, m.name, m.parts])
		m.busy = true
		m.is_set = false
	for look: Dictionary in SaveData.bot_looks(maxi(0, racers - list.size())):
		list.append([-1, "", [look.car, look.wheels, look.paint, look.driver, look.style]])
	var spots := range(list.size())
	spots.shuffle()
	var info := { "seed": randi() % 1000000, "rules": rules, "racers": list, "spots": spots }
	_waiting = WAIT_FOR_SET
	_in_race = true
	say(["race", info])
	_tell_room()
	race_wanted.emit(info)


# --- Guest --------------------------------------------------------------------------

func _from_host(host: Member, message: Array) -> void:
	match message[0]:
		"no":
			_fail(message[1] if message.size() > 1 and WHY.has(message[1]) else "ended")
		"room":
			if message.size() < 4 or not message[2] is Array or not message[3] is Dictionary:
				return
			var list: Array[Member] = [host]
			for line: Variant in message[2]:
				if not line is Array or line.size() < 4 or int(line[0]) == int(message[1]):
					continue
				var m := host if int(line[0]) == 0 else Member.new()
				m.seat_no = int(line[0])
				m.name = str(line[1]).left(14)
				m.busy = line[3] == true
				m.seat = Friends.Seat.JOINED
				_dress(m, line[2])
				if m != host:
					list.append(m)
			others = list
			seat = int(message[1])
			chosen = message[3]
			mode = Mode.GUEST
			changed.emit()
		"race":
			if message.size() > 1 and message[1] is Dictionary and mode == Mode.GUEST:
				_in_race = true
				race_wanted.emit(message[1])
		"count":
			go.emit()
		"s", "e", "t":
			news.emit(-1, message)
		_:
			_ping(host, message)


func _ping(m: Member, message: Array) -> void:
	if message.size() < 2 or not message[1] is float:
		return
	if message[0] == "ping":
		_say_to(m, ["pong", message[1]])
	elif message[0] == "pong":
		m.trip = lerpf(m.trip, clampf(_clock - message[1], 0.0, 1.0), 0.4)


## My phone built the race.
func set_up() -> void:
	if mode == Mode.GUEST:
		say(["set"])


## I'm out of the race and ready for another one.
func back() -> void:
	if not _in_race:
		return
	_in_race = false
	if mode == Mode.GUEST:
		say(["back"])
	else:
		_tell_room()


## Seconds a message takes between me and that seat, one way.
func delay_from(from: int) -> float:
	var out := 0.0
	for m in others: # Guest to guest goes through the host.
		if m.id != "" and (m.seat_no == from or mode == Mode.GUEST):
			out = m.trip * 0.5
	return out if mode == Mode.HOST or from == 0 else out * 2.0


static func _dress(m: Member, parts: Variant) -> void:
	m.parts = check_parts(parts)
	m.look = Catalog.look(m.parts[0], m.parts[1], m.parts[2], m.parts[3], m.parts[4])


## A look that really exists, whatever they sent.
static func check_parts(parts: Variant) -> Array:
	var out := [Catalog.START.body, Catalog.START.wheels, Catalog.START.paint, Catalog.START.driver, ""]
	if parts is Array and parts.size() == 5:
		for i in 4:
			if Catalog.find(str(parts[i])).get("kind") == ["body", "wheels", "paint", "driver"][i]:
				out[i] = parts[i]
		if Catalog.find(str(parts[4])).get("driver") == out[3]:
			out[4] = parts[4]
	return out
