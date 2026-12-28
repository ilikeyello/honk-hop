class_name PageFriends
extends VBoxContainer
## Private games with your own rules. Friends can join when online play is
## ready; until then the other racers are bots.

signal start(rules: Dictionary) ## Tuning keys and values, only for this game.
signal soon(words: String)

## Name -> [Tuning key, [[words, value], ...], which one to start with]
const RULES := {
	"Racers": ["racers", [["2", 2], ["3", 3], ["4", 4], ["5", 5], ["6", 6]], 4],
	"Length": ["race_length", [["Short", 1500], ["Medium", 3000], ["Long", 4500], ["Huge", 7500]], 1],
	"Obstacles": ["obstacles", [["None", 0.0], ["Few", 0.5], ["Normal", 1.0], ["Crazy", 1.7]], 2],
	"Traffic": ["traffic_moves", [["Parked", false], ["Moving", true]], 1],
	"Power-ups": ["items_on", [["Off", false], ["On", true]], 1],
}

var _chosen := {}


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := UiKit.scroll_into(self, 12)
	var both := UiKit.row(12)
	list.add_child(both)
	for words: Array in [["Invite", Palette.TEAL, "Inviting friends comes with online play."], ["Join", Palette.ORANGE, "Joining with a code comes with online play."]]:
		var b := UiKit.button(words[0], 30, words[1], func() -> void: soon.emit(words[2]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 84
		both.add_child(b)
	var card := UiKit.card(UiKit.NAVY, 16)
	list.add_child(card)
	var col := UiKit.column(10)
	card.add_child(col)
	var title := UiKit.text("Private game", 32, Palette.YELLOW)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	for rule: String in RULES:
		_chosen[rule] = RULES[rule][2]
		col.add_child(_rule(rule))
	var go := UiKit.button("START", 40, UiKit.GREEN, _go)
	go.custom_minimum_size.y = 92
	col.add_child(go)
	var note := UiKit.text("Just for fun: no coins, XP or rankings. Bots drive until friends can join.", 20, Palette.CREAM, true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)


func refresh() -> void:
	pass


func _rule(rule: String) -> HBoxContainer:
	var row := UiKit.row(8)
	var words := UiKit.text(rule, 24)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var value := UiKit.text("", 24, Palette.YELLOW)
	value.custom_minimum_size.x = 122
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var options: Array = RULES[rule][1]
	var turn := func(by: int) -> void:
		_chosen[rule] = posmod(_chosen[rule] + by, options.size())
		value.text = options[_chosen[rule]][0]
	for side: Array in [["<", -1], [">", 1]]:
		var b := UiKit.button(side[0], 26, Palette.PINK, turn.bind(side[1]))
		b.custom_minimum_size = Vector2(56, 56)
		row.add_child(b)
		if side[1] < 0:
			row.add_child(value)
	turn.call(0)
	return row


func _go() -> void:
	var rules := {}
	for rule: String in RULES:
		rules[RULES[rule][0]] = RULES[rule][1][_chosen[rule]][1]
	start.emit(rules)
