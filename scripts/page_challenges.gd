class_name PageChallenges
extends VBoxContainer
## Daily, weekly and main challenges. Collect the XP when one is finished.

signal collected ## XP went up.
signal sound(what: StringName, pitch: float)

const TAB_NAMES: Array[String] = ["Daily", "Weekly", "Main"]

var tab := Challenges.Tab.DAILY

var _tabs: HBoxContainer
var _clock: Label
var _list: VBoxContainer
var _tick := 0.0


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs = UiKit.tabs(TAB_NAMES, func(i: int) -> void:
		tab = i as Challenges.Tab
		sound.emit(&"tick", 1.0)
		refresh(), 25)
	add_child(_tabs)
	for b in _tabs.get_children():
		b.add_child(UiKit.red_dot("1"))
	_clock = UiKit.text("", 21)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_clock)
	_list = UiKit.scroll_into(self)


## Opens on a tab where something is waiting for you.
func enter() -> void:
	for t: int in Challenges.Tab.values():
		if Challenges.ready_count(t) > 0:
			tab = t as Challenges.Tab
			break
	UiKit.choose_tab(_tabs, tab)


func refresh() -> void:
	for i in TAB_NAMES.size():
		var ready_now := Challenges.ready_count(i)
		var dot := _tabs.get_child(i).get_child(0)
		dot.visible = ready_now > 0
		dot.get_child(0).text = str(ready_now)
	_show_clock()
	UiKit.clear(_list)
	for c in Challenges.list(tab):
		_list.add_child(_card(c))


func _process(dt: float) -> void:
	_tick += dt
	if _tick > 1.0 and is_visible_in_tree():
		_tick = 0.0
		if Challenges.fresh():
			refresh()
		_show_clock()


func _show_clock() -> void:
	if tab == Challenges.Tab.MAIN:
		_clock.text = "These never run out of time."
		return
	var minutes := ceili(Challenges.time_left(tab) / 60.0)
	var hours := floori(minutes / 60.0)
	_clock.text = "New ones in %dd %dh" % [floori(hours / 24.0), hours % 24] if hours >= 24 else "New ones in %dh %02dm" % [hours, minutes % 60]


func _card(c: Challenges.Challenge) -> PanelContainer:
	var card := UiKit.card(Palette.PURPLE if c.is_ready() else Palette.INK.lightened(0.14) if c.paid else UiKit.NAVY, 12)
	var row := UiKit.row(12)
	card.add_child(row)
	var spot := UiKit.card(Palette.CREAM, 4)
	spot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spot.add_child(UiKit.picture(c.icon, 62))
	row.add_child(spot)
	var words := UiKit.column(6)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	words.add_child(UiKit.text(c.words, 22, Palette.WHITE, true))
	words.add_child(UiKit.Meter.new(c.have, c.goal, Palette.LIME if c.have >= c.goal else Palette.YELLOW))
	if c.step >= 0: # How far you are in this main challenge.
		words.add_child(UiKit.Steps.new(c.step, Challenges.MAIN_XP.size(), Palette.ORANGE))
	if c.paid:
		var done := UiKit.picture("check", 64)
		done.custom_minimum_size.x = 112
		row.add_child(done)
	elif c.is_ready():
		var take := UiKit.button("", 22, UiKit.GREEN, Callable())
		take.pressed.connect(_collect.bind(c))
		take.custom_minimum_size = Vector2(112, 92)
		take.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var inside := _prize(c.xp)
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inside.offset_bottom = -6
		take.add_child(inside)
		row.add_child(take)
		UiKit.pop.call_deferred(take, 0.8)
	else:
		row.add_child(_prize(c.xp))
	return card


## A star with "+60 XP" under it.
func _prize(xp: int) -> VBoxContainer:
	var col := UiKit.column(0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.custom_minimum_size.x = 112
	col.add_child(UiKit.picture("xp", 46))
	var words := "+%s XP" % UiKit.commas(xp)
	var many := UiKit.text(words, UiKit.fit(words, 22, 96), Palette.YELLOW)
	many.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(many)
	return col


func _collect(c: Challenges.Challenge) -> void:
	var level: int = SaveData.level_at(SaveData.xp)[0]
	if Challenges.collect(c):
		sound.emit(&"fanfare" if SaveData.level_at(SaveData.xp)[0] > level else &"perfect", 1.0)
		collected.emit()
