class_name Menu
extends CanvasLayer
## Start page and shop. stage.gd draws your driver and car behind it.

signal play_pressed
signal debug_pressed
signal look_changed

var _title: Control
var _home: VBoxContainer
var _shop: VBoxContainer
var _wallet: Label
var _grid: GridContainer
var _tabs := {}
var _tab := "driver"
var _clock := 0.0


func _ready() -> void:
	var root := MarginContainer.new()
	root.theme = UiTheme.get_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", 40)
	root.add_theme_constant_override("margin_right", 40)
	root.add_theme_constant_override("margin_top", 60)
	root.add_theme_constant_override("margin_bottom", 50)
	add_child(root)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	root.add_child(col)

	var wallet := UiTheme.coin_counter()
	wallet.size_flags_horizontal = Control.SIZE_SHRINK_END
	_wallet = wallet.get_meta("label")
	col.add_child(wallet)

	_title = VBoxContainer.new()
	_title.add_theme_constant_override("separation", -26)
	col.add_child(_title)
	_word("HONK HOP", 74, Palette.YELLOW)
	_word("RACERS", 66, Palette.PINK)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)

	_home = VBoxContainer.new()
	_home.add_theme_constant_override("separation", 14)
	col.add_child(_home)
	var play := _button("PLAY", 56, Palette.PINK, play_pressed.emit)
	play.custom_minimum_size.y = 120
	_home.add_child(play)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_home.add_child(row)
	row.add_child(_button("Shop", 30, Palette.ORANGE, _show_shop.bind(true)))
	row.add_child(_button("Debug", 30, Palette.BLUE, debug_pressed.emit))
	for b: Button in row.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_shop = VBoxContainer.new()
	_shop.add_theme_constant_override("separation", 12)
	col.add_child(_shop)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_shop.add_child(tabs)
	for kind: String in SaveData.SHOP:
		var tab := _button(kind.capitalize(), 26, Palette.PURPLE, func() -> void:
			_tab = kind
			refresh())
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tab)
		_tabs[kind] = tab
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.custom_minimum_size.y = 390
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_shop.add_child(_grid)
	_shop.add_child(_button("Back", 30, Palette.BLUE, _show_shop.bind(false)))
	_show_shop(false)


func refresh() -> void:
	_wallet.text = str(SaveData.coins)
	for kind: String in _tabs:
		UiTheme.tint(_tabs[kind], Palette.ORANGE if kind == _tab else Palette.PURPLE, 10)
	for card in _grid.get_children():
		_grid.remove_child(card)
		card.queue_free()
	for item: Dictionary in SaveData.SHOP[_tab]:
		_grid.add_child(_card(_tab, item))


func _card(kind: String, item: Dictionary) -> Button:
	var note := "%d coins" % item.price
	var owned := SaveData.owned.has(item.id)
	var using: bool = SaveData.using[kind] == item.id
	if using:
		note = "Using"
	elif owned:
		note = "Owned"
	var card := _button("%s\n%s" % [item.name, note], 20, item.get("Paint", Palette.TEAL if using else Palette.BLUE), func() -> void:
		if SaveData.buy_or_use(kind, item):
			look_changed.emit()
		refresh())
	var picture := "res://art/icons/%s.png" % item.id
	if ResourceLoader.exists(picture):
		card.icon = load(picture)
		card.expand_icon = true
		card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 190 if card.icon else 100
	card.modulate.a = 1.0 if owned or SaveData.coins >= item.price else 0.55
	return card


func in_shop() -> bool:
	return _shop.visible


func _show_shop(on: bool) -> void:
	_shop.visible = on
	_home.visible = not on
	_title.visible = not on
	refresh()


func _button(text: String, font_size: int, color: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	UiTheme.tint(b, color, 12)
	b.pressed.connect(action)
	return b


func _word(text: String, font_size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_constant_override("outline_size", 26)
	l.add_theme_color_override("font_color", color)
	_title.add_child(l)


func _process(dt: float) -> void:
	_clock += dt
	_title.pivot_offset = _title.size * 0.5
	_title.rotation = sin(_clock * 2.0) * 0.03
	_title.scale = Vector2.ONE * (1.0 + 0.02 * sin(_clock * 5.0))
