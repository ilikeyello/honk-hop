class_name PageRanks
extends VBoxContainer
## Leaderboards: wins and Infinite Run, for the world and for friends.
## Only you are on them until online play is ready.

var _friends := false
var _run := false
var _box: VBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(UiKit.tabs(["World", "Friends"], func(i: int) -> void:
		_friends = i == 1
		refresh(), 28))
	add_child(UiKit.tabs(["Wins", "Infinite Run"], func(i: int) -> void:
		_run = i == 1
		refresh(), 22))
	_box = UiKit.scroll_into(self)


func refresh() -> void:
	UiKit.clear(_box)
	var card := UiKit.card(Palette.ORANGE, 12)
	_box.add_child(card)
	var row := UiKit.row(12)
	card.add_child(row)
	row.add_child(UiKit.picture(SaveData.styles.get(SaveData.using.driver, SaveData.using.driver), 76))
	var me := UiKit.text("You", 32)
	me.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(me)
	row.add_child(UiKit.text("-" if _run else str(SaveData.wins), 38, Palette.YELLOW))
	row.add_child(UiKit.picture("ui_trophy", 60))
	var empty := UiKit.card(UiKit.NAVY, 24)
	_box.add_child(empty)
	var col := UiKit.column(8)
	empty.add_child(col)
	col.add_child(UiKit.picture("ui_friends" if _friends else "ui_trophy", 170))
	var words := "Infinite Run is coming soon!" if _run else ("Your friends show up here when online play is ready." if _friends else "Racers from all over the world show up here when online play is ready.")
	var note := UiKit.text(words, 24, Palette.WHITE, true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)
