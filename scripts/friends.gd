class_name Friends
extends Node
## Your friends, and the private match you're in.
##
## Real people join with a code for now, see party.gd. THERE IS NO FRIENDS LIST ON
## A SERVER YET. The friends in `list` are pretend ones, to try the screens out
## (Debug > "Practice friends"). When there is one, fill `list` from it and send
## invite / accept to it.

signal changed
signal host_started ## You're a guest, and the host pressed Start.

enum State { ONLINE, RACING, OFFLINE }
enum Seat { NONE, ASKED, JOINED } ## Where they are in your match.

const MOST := 5 ## Friends in one match, next to you.


class Friend:
	var name := ""
	var state := State.ONLINE
	var level := 1
	var wins := 0
	var look := {}
	var asks_me := false ## They sent you an invitation.
	var seat := Seat.NONE
	var _answers_in := 0.0


var list: Array[Friend] = []
var party: Party
var in_match := false
var host: Friend: ## Whose match it is. null = yours.
	get: return party.host_member() if party and party.mode == Party.Mode.GUEST else _pretend_host
var _pretend_host: Friend
var _host_starts_in := 0.0


func _ready() -> void:
	load_list()


func load_list() -> void:
	leave()
	list.clear()
	if Tuning.on("demo_friends"):
		for f: Array in [
			["Mateo", State.ONLINE, 14, 87, ["car_muscle", "wheel_flame", "orange", "driver_viking", ""], true],
			["Lulu", State.ONLINE, 9, 41, ["car_ducky", "wheel_donut", "yellow", "driver_froggy", "froggy_axolotl"], false],
			["Big Tony", State.ONLINE, 22, 163, ["car_monster", "wheel_offroad", "green", "driver_chef", ""], false],
			["Zoey", State.RACING, 17, 102, ["car_stealth", "wheel_neon", "purple", "driver_robo", "robo_neon"], false],
			["Cousin Rick", State.OFFLINE, 5, 12, ["car_icecream", "wheel_bouncy", "pink", "driver_astro", ""], false],
			["Nana", State.OFFLINE, 31, 240, ["car_exotic", "wheel_slick", "teal", "driver_rookie", "rookie_champ"], false]]:
			var friend := Friend.new()
			friend.name = f[0]
			friend.state = f[1]
			friend.level = f[2]
			friend.wins = f[3]
			friend.look = Catalog.look(f[4][0], f[4][1], f[4][2], f[4][3], f[4][4])
			friend.asks_me = f[5]
			list.append(friend)
	changed.emit()


func invitations() -> int:
	return list.filter(func(f: Friend) -> bool: return f.asks_me).size()


## Everybody in the match besides you: [asked or joined]. The host comes first.
func members() -> Array[Friend]:
	var out: Array[Friend] = []
	if party and not party.others.is_empty(): # Real people! No pretend ones then.
		out.assign(party.others)
		return out
	for f in list:
		if f.seat != Seat.NONE:
			if f == host:
				out.push_front(f)
			else:
				out.append(f)
	return out


func joined() -> Array[Friend]:
	return members().filter(func(f: Friend) -> bool: return f.seat == Seat.JOINED)


func open_match() -> void:
	in_match = true
	if party.mode == Party.Mode.OFF:
		party.open()


## Asks a friend to join. Opens a match if you don't have one.
func invite(f: Friend) -> void:
	if host or f.state != State.ONLINE or f.seat != Seat.NONE or members().size() >= MOST:
		return
	in_match = true
	f.asks_me = false
	f.seat = Seat.ASKED
	f._answers_in = randf_range(1.2, 3.0) # Pretend friends always say yes.
	changed.emit()


## Joins a friend's match.
func accept(f: Friend) -> void:
	leave()
	in_match = true
	_pretend_host = f
	f.asks_me = false
	f.seat = Seat.JOINED
	for other in list: # Somebody else is already there.
		if other != f and other.state == State.ONLINE:
			other.seat = Seat.ASKED
			other._answers_in = 1.5
			break
	changed.emit()


func decline(f: Friend) -> void:
	f.asks_me = false
	changed.emit()


func leave() -> void:
	in_match = false
	_pretend_host = null
	if party:
		party.leave()
	_host_starts_in = 0.0
	for f in list:
		f.seat = Seat.NONE
	changed.emit()


## You're a guest and tapped Ready.
func ready_up() -> void:
	if host and _host_starts_in <= 0.0:
		_host_starts_in = 2.0
		changed.emit()


func waiting_for_host() -> bool:
	return _host_starts_in > 0.0


func _process(dt: float) -> void:
	for f in list:
		if f.seat == Seat.ASKED:
			f._answers_in -= dt
			if f._answers_in <= 0.0:
				f.seat = Seat.JOINED
				changed.emit()
	if _host_starts_in > 0.0:
		_host_starts_in -= dt
		if _host_starts_in <= 0.0:
			host_started.emit()
