class_name PagePrivate
extends VBoxContainer
## Private match: who's in, the rules, and Start. Bots fill the empty seats.
## In a friend's match they pick the rules, and you tap Ready.

signal start(rules: Dictionary, looks: Array[Dictionary]) ## Tuning values for this match, and what your friends look like.
signal invite_pressed
signal left
signal shared(code: String)

## Name -> [Tuning key, [[words, value], ...], which one to start with]
const RULES := {
	"Racers": ["racers", [["2", 2], ["3", 3], ["4", 4], ["5", 5], ["6", 6]], 4],
	"Length": ["race_length", [["Short", 1500], ["Medium", 3000], ["Long", 4500], ["Huge", 7500]], 1],
	"Obstacles": ["obstacles", [["None", 0.0], ["Few", 0.5], ["Normal", 1.0], ["Crazy", 1.7]], 2],
	"Traffic": ["traffic_moves", [["Parked", false], ["Moving", true]], 1],
	"Power-ups": ["items_on", [["Off", false], ["On", true]], 1],
}

var friends: Friends

var _chosen := {}
var _values := {}
var _arrows: Array[Button] = []
var _count: Label
var _seats: HBoxContainer
var _go: Button
var _note: Label
var _code_card: PanelContainer


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := UiKit.scroll_into(self, 10)

	_code_card = UiKit.card(Palette.ORANGE, 12)
	list.add_child(_code_card)

	var who := UiKit.card(Palette.PURPLE, 12)
	list.add_child(who)
	var col := UiKit.column(8)
	who.add_child(col)
	_count = UiKit.text("", 26, Palette.YELLOW)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_count)
	_seats = UiKit.row(4)
	_seats.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_seats)

	var card := UiKit.card(UiKit.NAVY, 14)
	list.add_child(card)
	var lines := UiKit.column(8)
	card.add_child(lines)
	for rule: String in RULES:
		_chosen[rule] = RULES[rule][2]
		lines.add_child(_rule(rule))

	var row := UiKit.row(10)
	add_child(row)
	var leave := UiKit.button("Leave", 28, Palette.RED, func() -> void: left.emit())
	leave.custom_minimum_size = Vector2(130, 92)
	row.add_child(leave)
	_go = UiKit.button("START", 42, UiKit.GREEN, _press_go)
	_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_go)
	_note = UiKit.text("", 19, Palette.WHITE, true)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_note)
	move_child(_note, 1)


func refresh() -> void:
	var members := friends.members()
	var guest := friends.host != null
	var party := friends.party
	_show_code(party)
	if party.mode == Party.Mode.GUEST:
		for rule: String in RULES: # The host's choices.
			_chosen[rule] = clampi(int(party.chosen.get(rule, _chosen[rule])), 0, RULES[rule][1].size() - 1)
	_chosen["Racers"] = maxi(_chosen["Racers"], members.size() - 1) # Room for everyone.
	party.choose(_chosen)
	for rule: String in RULES:
		_values[rule].text = RULES[rule][1][_chosen[rule]][0]
	for b in _arrows:
		b.modulate.a = 0.0 if guest else 1.0
		b.disabled = guest
	var racers: int = RULES["Racers"][1][_chosen["Racers"]][1]
	_count.text = "In the match: %d of %d" % [friends.joined().size() + 1, racers]
	UiKit.clear(_seats)
	var seats: Array[Control] = []
	seats.append(_seat(SaveData.my_look(), "You", Palette.LIME))
	for f in members:
		var in_it := f.seat == Friends.Seat.JOINED
		var seat := _seat(f.look, f.name.get_slice(" ", 0) if in_it else "Asked...", Palette.YELLOW if f == friends.host else Palette.LIME if in_it else Palette.CREAM)
		seat.get_child(0).modulate.a = 1.0 if in_it else 0.45
		seats.append(seat)
	if guest: # The host sits first.
		var me: Control = seats.pop_front()
		seats.insert(1, me)
	for seat in seats:
		_seats.add_child(seat)
	for i in racers - seats.size():
		_seats.add_child(_seat({}, "Bot", Palette.CREAM) if guest else _free_seat())
	var racing := party.waits_for()
	UiTheme.tint(_go, Palette.BLENDER["Metal"] if racing or party.mode == Party.Mode.GUEST else UiKit.GREEN, 10)
	if party.mode == Party.Mode.GUEST:
		_go.text = "Waiting..."
		_note.text = "%s picks the rules and starts the race. Get ready!" % friends.host.name
	elif racing:
		_go.text = "Wait..."
		_note.text = "%s is still racing." % racing.name
	elif guest:
		_go.text = "Waiting..." if friends.waiting_for_host() else "READY!"
		_note.text = "It's %s's match, so %s picks the rules." % [friends.host.name, friends.host.name]
	else:
		_go.text = "START"
		_note.text = "Just for fun: no coins, XP or rankings."


## The party code and a button to send it.
func _show_code(party: Party) -> void:
	UiKit.clear(_code_card)
	var row := UiKit.row(10)
	_code_card.add_child(row)
	var col := UiKit.column(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	match party.mode:
		Party.Mode.HOST, Party.Mode.GUEST:
			col.add_child(UiKit.text("Party code", 22))
			col.add_child(UiKit.text(" ".join(party.code.split("")), 46, Palette.YELLOW))
			var send := UiKit.button("Share", 28, UiKit.GREEN, func() -> void: shared.emit(party.code))
			send.custom_minimum_size = Vector2(140, 80)
			send.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(send)
		Party.Mode.OPENING, Party.Mode.JOINING:
			col.add_child(UiKit.text("Getting a party code...", 26))
		_:
			if party.can_play():
				col.add_child(UiKit.text("No connection", 26))
				var again := UiKit.button("Try again", 24, UiKit.GREEN, party.open)
				again.custom_minimum_size = Vector2(150, 64)
				row.add_child(again)
			else:
				col.add_child(UiKit.text("To race with friends, play the browser version. Here you race against bots.", 21, Palette.WHITE, true))


func rules() -> Dictionary:
	var out := {}
	for rule: String in RULES:
		out[RULES[rule][0]] = RULES[rule][1][_chosen[rule]][1]
	return out


func launch() -> void:
	var looks: Array[Dictionary] = []
	for f in friends.joined():
		looks.append(f.look)
	start.emit(rules(), looks)


func _press_go() -> void:
	if friends.party.mode == Party.Mode.GUEST or friends.party.waits_for():
		UiKit.shake(_go)
	elif friends.host:
		friends.ready_up()
	else:
		launch()


## A racer in the match: their face, with a name under it.
func _seat(look: Dictionary, words: String, color: Color) -> Control:
	var col := UiKit.column(2)
	col.custom_minimum_size.x = 74
	col.add_child(UiKit.Portrait.new(look, 68, Color.TRANSPARENT))
	var name_tag := UiKit.text(words, 18, color)
	name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_tag.clip_text = true
	col.add_child(name_tag)
	return col


## An empty seat: tap the plus to invite somebody.
func _free_seat() -> Control:
	var col := UiKit.column(2)
	col.custom_minimum_size.x = 74
	var b := UiKit.button("+", 36, UiKit.SKY, func() -> void: invite_pressed.emit())
	UiKit.make_round(b)
	b.custom_minimum_size = Vector2(68, 68)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(b)
	var words := UiKit.text("Share", 18, Palette.CREAM)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(words)
	return col


func _rule(rule: String) -> HBoxContainer:
	var row := UiKit.row(8)
	var words := UiKit.text(rule, 24)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var value := UiKit.text("", 24, Palette.YELLOW)
	value.custom_minimum_size.x = 122
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_values[rule] = value
	for side: Array in [["<", -1], [">", 1]]:
		var b := UiKit.button(side[0], 26, Palette.PINK, func() -> void:
			_chosen[rule] = posmod(_chosen[rule] + side[1], RULES[rule][1].size())
			refresh())
		b.custom_minimum_size = Vector2(56, 54)
		_arrows.append(b)
		row.add_child(b)
		if side[1] < 0:
			row.add_child(value)
	return row
