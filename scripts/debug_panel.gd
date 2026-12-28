class_name DebugPanel
extends CanvasLayer
## Pauses the game and lets you change anything in tuning.gd.
## Sliders and switches build themselves from the lists over there.

signal closed
signal give_item(kind: int)
signal skip_to_end
signal attack_me
signal restart
signal go_menu
signal unlock_all
signal lock_all

var _list: VBoxContainer
var _race_tools: VBoxContainer
var _refreshers: Array[Callable] = []


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var root := Control.new()
	root.theme = UiTheme.get_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(Palette.INK, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_theme_constant_override("margin_top", 60)
	root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)

	var top := HBoxContainer.new()
	col.add_child(top)
	var title := _text("DEBUG", 44, Palette.YELLOW)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(_button("Done", Palette.PINK, close))
	col.add_child(_text("* starts working in the next race", 20, Palette.CREAM))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_list)

	_build_race_tools()
	_list.add_child(_text("Shop and garage", 26, Palette.YELLOW))
	_add_switch("free_coins")
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	_list.add_child(tools)
	for tool: Array in [["Unlock everything", Palette.TEAL, unlock_all], ["Lock it all again", Palette.ORANGE, lock_all]]:
		var sig: Signal = tool[2]
		var b := _button(tool[0], tool[1], func() -> void:
			sig.emit()
			close())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tools.add_child(b)
	_list.add_child(_text("Race", 26, Palette.YELLOW))
	_build_picks()
	for key: String in Tuning.SWITCHES:
		if key != "free_coins":
			_add_switch(key)
	for key: String in Tuning.SLIDERS:
		_add_slider(key)
	_list.add_child(_button("Reset everything", Palette.ORANGE, func() -> void:
		Tuning.reset()
		_refresh()))


func open(in_race: bool) -> void:
	_race_tools.visible = in_race
	_refresh()
	visible = true
	get_tree().paused = true


func close() -> void:
	Tuning.save()
	visible = false
	get_tree().paused = false
	closed.emit()


func _refresh() -> void:
	for f in _refreshers:
		f.call()


# --- Building ---------------------------------------------------------------------

func _build_race_tools() -> void:
	_race_tools = VBoxContainer.new()
	_race_tools.add_theme_constant_override("separation", 12)
	_list.add_child(_race_tools)
	_race_tools.add_child(_text("Give me a power-up", 26, Palette.WHITE))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	_race_tools.add_child(grid)
	for i in Items.MODELS.size():
		var b := _button("", Palette.CREAM, func() -> void:
			give_item.emit(i)
			close())
		b.icon = load("res://art/icons/%s.png" % Items.MODELS[i])
		b.expand_icon = true
		b.custom_minimum_size = Vector2(74, 78)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.tint(b, Palette.CREAM, 6)
		grid.add_child(b)
	_race_tools.add_child(_button("Attack me! (practice dodging)", Palette.RED, func() -> void:
		close()
		attack_me.emit()))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_race_tools.add_child(row)
	for tool: Array in [["Restart", Palette.TEAL, restart], ["Near finish", Palette.TEAL, skip_to_end], ["Menu", Palette.BLUE, go_menu]]:
		var sig: Signal = tool[2]
		var b := _button(tool[0], tool[1], func() -> void:
			close()
			sig.emit())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)


func _build_picks() -> void:
	_add_pick("only_obstacle", "Obstacles *", "All mixed", TrackFeature.HAZARDS.keys(), TrackFeature.HAZARDS.values())
	_add_pick("only_item", "Power-up boxes give", "Random", range(Items.NAMES.size()), Items.NAMES)


func _add_pick(key: String, label: String, any: String, ids: Array, names: Array) -> void:
	var box := OptionButton.new()
	box.add_theme_font_size_override("font_size", 24)
	UiTheme.tint(box, Palette.PURPLE, 10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_item(any, 0)
	for i in ids.size():
		box.add_item(names[i], int(ids[i]) + 1)
	box.item_selected.connect(func(index: int) -> void: Tuning.put(key, box.get_item_id(index) - 1))
	_refreshers.append(func() -> void: box.select(box.get_item_index(Tuning.pick(key) + 1)))
	var row := HBoxContainer.new()
	var l := _text(label, 24, Palette.WHITE)
	l.custom_minimum_size.x = 215
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	row.add_child(box)
	_list.add_child(row)


func _add_switch(key: String) -> void:
	var row := HBoxContainer.new()
	var l := _text(Tuning.SWITCHES[key][0], 26, Palette.WHITE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := _button("OFF", Palette.INK, Callable())
	b.custom_minimum_size.x = 100
	var show_it := func() -> void:
		b.text = "ON" if Tuning.on(key) else "OFF"
		UiTheme.tint(b, Palette.TEAL if Tuning.on(key) else Palette.BLENDER["Metal"], 8)
	b.pressed.connect(func() -> void:
		Tuning.put(key, not Tuning.on(key))
		show_it.call())
	_refreshers.append(show_it)
	row.add_child(b)
	_list.add_child(row)


func _add_slider(key: String) -> void:
	var info: Array = Tuning.SLIDERS[key]
	var row := HBoxContainer.new()
	var name_label := _text(info[0], 26, Palette.WHITE)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value := _text("", 26, Palette.GLOW)
	row.add_child(value)
	_list.add_child(row)
	var slider := HSlider.new()
	slider.min_value = info[2]
	slider.max_value = info[3]
	slider.step = info[4]
	slider.custom_minimum_size.y = 46
	slider.scrollable = false
	slider.value_changed.connect(func(v: float) -> void:
		Tuning.put(key, v)
		value.text = str(snappedf(v, 0.01)))
	_refreshers.append(func() -> void:
		slider.set_value_no_signal(Tuning.num(key))
		value.text = str(snappedf(Tuning.num(key), 0.01)))
	_list.add_child(slider)


func _text(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, color: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24)
	UiTheme.tint(b, color, 10)
	if action.is_valid():
		b.pressed.connect(action)
	return b
