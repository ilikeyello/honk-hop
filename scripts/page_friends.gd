class_name PageFriends
extends VBoxContainer
## The list of your friends. Tapping one asks the menu for a pop-up.

signal picked(friend: Friends.Friend)
signal match_pressed
signal code_pressed

const STATE_WORDS := { Friends.State.ONLINE: "Online", Friends.State.RACING: "In a race", Friends.State.OFFLINE: "Offline" }
const STATE_COLORS := { Friends.State.ONLINE: Color("6fe04a"), Friends.State.RACING: Color("ffd23f"), Friends.State.OFFLINE: Color("9a96ad") }

var friends: Friends

var _list: VBoxContainer
var _match: Button


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = UiKit.scroll_into(self, 10)
	var row := UiKit.row(10)
	add_child(row)
	var join := UiKit.button("Join party", 30, Palette.TEAL, code_pressed.emit)
	join.custom_minimum_size.y = 88
	join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(join)
	_match = UiKit.button("", 30, UiKit.GREEN, match_pressed.emit)
	_match.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_match)


func refresh() -> void:
	_match.text = "Back to party" if friends.in_match else "Create party"
	UiKit.clear(_list)
	if friends.list.is_empty():
		var empty := UiKit.card(UiKit.NAVY, 24)
		_list.add_child(empty)
		var col := UiKit.column(8)
		empty.add_child(col)
		col.add_child(UiKit.picture("friends", 170))
		var none := UiKit.text("Race with a friend! Create a party and send them the code. Or tap Join party and type in theirs.", 25, Palette.WHITE, true)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(none)
		return
	var sorted := friends.list.duplicate()
	sorted.sort_custom(func(a: Friends.Friend, b: Friends.Friend) -> bool:
		return a.asks_me and not b.asks_me if a.asks_me != b.asks_me else a.state < b.state)
	for f: Friends.Friend in sorted:
		_list.add_child(_line(f))
	if Tuning.on("demo_friends"):
		var note := UiKit.text("Practice friends, just to try the screens. For real friends, use a party code.", 19, Palette.WHITE, true)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(note)


func _line(f: Friends.Friend) -> Button:
	var b := UiKit.button("", 20, Palette.PINK if f.asks_me else UiKit.NAVY if f.state != Friends.State.OFFLINE else Palette.INK.lightened(0.14), picked.emit.bind(f))
	b.custom_minimum_size.y = 104
	var row := UiKit.row(14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	row.offset_bottom -= 5
	row.add_child(UiKit.Portrait.new(f.look, 76, STATE_COLORS[f.state]))
	var words := UiKit.column(0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	words.add_child(UiKit.text(f.name, 29))
	words.add_child(UiKit.text("Invited you to a match!" if f.asks_me else STATE_WORDS[f.state], 21, Palette.WHITE if f.asks_me else STATE_COLORS[f.state]))
	if f.seat == Friends.Seat.JOINED:
		row.add_child(UiKit.text("IN", 28, Palette.LIME))
	elif f.seat == Friends.Seat.ASKED:
		row.add_child(UiKit.text("...", 30, Palette.YELLOW))
	elif f.asks_me:
		row.add_child(UiKit.picture("private", 60))
	else:
		row.add_child(UiKit.picture("trophy", 40))
		row.add_child(UiKit.text(str(f.wins), 25, Palette.YELLOW))
		row.offset_right -= 8
	return b
