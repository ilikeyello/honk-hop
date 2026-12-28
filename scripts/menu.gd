class_name Menu
extends CanvasLayer
## Start page, garage and toolbox shop. stage.gd draws the 3D part behind it.

signal play_pressed
signal debug_pressed
signal look_changed(look: Dictionary) ## Trying something on, or wearing it.
signal page_changed(page: Page)
signal sound(what: StringName, pitch: float)

enum Page { HOME, GARAGE, SHOP }

const TABS := { "body": "Body", "wheels": "Wheels", "paint": "Paint", "driver": "Driver", "style": "Style" }

var page := Page.HOME
var open_toolbox: Callable ## stage.open_toolbox, set by game.gd.

var _root: MarginContainer
var _title: Control
var _pages := {}
var _wallet: Label
var _level: LevelBar
var _badge: Label
var _back: Button
var _clock := 0.0

# Garage
var _tab := "body"
var _tab_buttons := {}
var _grid: GridContainer
var _info: PanelContainer
var _shown := {} # The item on the info card.

# Shop
var _open: Button
var _price: Label
var _price_coin: Control
var _reveal: VBoxContainer
var _found := {}
var _busy := false


func _ready() -> void:
	_root = MarginContainer.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: Array in [["left", 26], ["right", 26], ["top", 46], ["bottom", 36]]:
		_root.add_theme_constant_override("margin_" + side[0], side[1])
	add_child(_root)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_root.add_child(col)
	_build_top(col)

	_title = VBoxContainer.new()
	_title.add_theme_constant_override("separation", -26)
	col.add_child(_title)
	_word("HONK HOP", 74, Palette.YELLOW)
	_word("RACERS", 66, Palette.PINK)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)

	for build: Array in [[Page.HOME, _build_home], [Page.GARAGE, _build_garage], [Page.SHOP, _build_shop]]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 12)
		col.add_child(box)
		_pages[build[0]] = box
		build[1].call(box)
	go_to(Page.HOME)


func go_to(where: Page) -> void:
	page = where
	for p: Page in _pages:
		_pages[p].visible = p == page
	_title.visible = page == Page.HOME
	_level.visible = page == Page.HOME
	_back.visible = page != Page.HOME
	_shown = {}
	_show_reveal({})
	refresh()
	page_changed.emit(page)


func refresh() -> void:
	_wallet.text = "Free!" if Tuning.on("free_coins") else str(SaveData.coins)
	_level.fill(SaveData.xp, SaveData.xp)
	_badge.text = str(SaveData.boxes)
	_badge.get_parent().visible = SaveData.boxes > 0
	_refresh_garage()
	_refresh_shop()


# --- Garage -----------------------------------------------------------------------

func _refresh_garage() -> void:
	for kind: String in _tab_buttons:
		UiTheme.tint(_tab_buttons[kind], Palette.ORANGE if kind == _tab else Palette.PURPLE, 6)
	for card in _grid.get_children():
		_grid.remove_child(card)
		card.queue_free()
	var items: Array = Catalog.ITEMS[_tab]
	if _tab == "style":
		items = Catalog.styles_of(SaveData.using.driver)
		_grid.add_child(_plain_card())
	for item: Dictionary in items:
		_grid.add_child(_card(Catalog.find(item.id)))
	if _shown.is_empty() or _shown.kind != _tab:
		_shown = {}
		for item: Dictionary in items:
			if SaveData.is_using(Catalog.find(item.id)):
				_shown = Catalog.find(item.id)
	_fill_info(_info, _shown)


## One thing in the garage. Things you don't have yet are dark shapes.
func _card(item: Dictionary) -> Button:
	var mine := SaveData.owned.has(item.id)
	var card := _empty_card(Catalog.RARITY_COLORS[item.rarity] if mine else Palette.INK.lightened(0.1), SaveData.is_using(item))
	var picture := _picture("res://art/icons/%s.png" % item.id)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	card.add_child(picture)
	if not mine:
		picture.modulate = Color(0, 0, 0, 0.6)
		var mark := Label.new()
		mark.text = "?"
		mark.add_theme_font_size_override("font_size", 52)
		mark.add_theme_color_override("font_color", Catalog.RARITY_COLORS[item.rarity].lightened(0.2))
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.set_anchors_preset(Control.PRESET_FULL_RECT)
		card.add_child(mark)
	card.pressed.connect(func() -> void:
		_shown = item
		if mine:
			SaveData.use(item)
			sound.emit(&"pickup", 1.0)
			look_changed.emit(SaveData.my_look())
		else:
			sound.emit(&"tick", 0.7)
		_refresh_garage())
	return card


## "No style": the driver's own clothes.
func _plain_card() -> Button:
	var card := _empty_card(Catalog.RARITY_COLORS[0], SaveData.styles.get(SaveData.using.driver, "") == "")
	var picture := _picture("res://art/icons/%s.png" % SaveData.using.driver)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	card.add_child(picture)
	card.pressed.connect(func() -> void:
		SaveData.take_style_off()
		_shown = {}
		sound.emit(&"pickup", 0.9)
		look_changed.emit(SaveData.my_look())
		_refresh_garage())
	return card


func _empty_card(color: Color, using: bool) -> Button:
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 112
	UiTheme.tint(card, color, 6)
	if using:
		for state: String in ["normal", "hover", "pressed"]:
			var box: StyleBoxFlat = card.get_theme_stylebox(state)
			box.border_color = Palette.WHITE
			box.set_border_width_all(8)
	return card


## Name, rarity, and what it does.
func _fill_info(panel: PanelContainer, item: Dictionary) -> void:
	for old in panel.get_children():
		panel.remove_child(old)
		old.queue_free()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	if item.is_empty():
		var plain := Catalog.find(SaveData.using.driver)
		col.add_child(_text(plain.name, 28, Palette.WHITE))
		col.add_child(_text("Normal clothes. Find styles in toolboxes: they look cooler and give more XP.", 19, Palette.CREAM, true))
		return
	var color: Color = Catalog.RARITY_COLORS[item.rarity]
	var top := HBoxContainer.new()
	col.add_child(top)
	var title := _text(item.name, 28, Palette.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var chip := PanelContainer.new()
	var skin := UiTheme.blob(color, 14, 4)
	skin.content_margin_left = 12
	skin.content_margin_right = 12
	skin.set_border_width_all(3)
	chip.add_theme_stylebox_override("panel", skin)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_child(_text(Catalog.RARITY_NAMES[item.rarity], 19, Palette.WHITE))
	top.add_child(chip)
	var words: String = item.get("text", "")
	if item.kind == "style":
		words = "+%d%% XP after every race." % roundi(item.xp * 100.0)
	elif item.kind == "paint":
		words = "A new color for any car."
	col.add_child(_text(words, 19, Palette.CREAM, true))
	if not SaveData.owned.has(item.id):
		col.add_child(_text("Hiding in a toolbox!", 19, Palette.YELLOW))
	elif item.has("pips"):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		col.add_child(row)
		for i in 2:
			row.add_child(_text(["Top speed", "Launch"][i], 18, Palette.CREAM))
			row.add_child(Pips.new(item.pips[i], [Palette.ORANGE, Palette.LIME][i]))


# --- Toolbox shop -------------------------------------------------------------------

func _refresh_shop() -> void:
	var free := SaveData.boxes > 0
	_price_coin.visible = not free
	_price.text = "FREE  x%d" % SaveData.boxes if free else str(SaveData.BOX_PRICE)
	if SaveData.left_to_find().is_empty():
		_price.text = "You have it all!"
		_price_coin.visible = false
	UiTheme.tint(_open, Palette.PINK if SaveData.can_open() else Palette.BLENDER["Metal"], 12)


func _press_open() -> void:
	if _busy:
		return
	if not SaveData.can_open():
		sound.emit(&"bonk", 1.3)
		_open.pivot_offset = _open.size * 0.5
		var shake := create_tween()
		for turn: float in [0.03, -0.03, 0.02, 0.0]:
			shake.tween_property(_open, "rotation", turn, 0.05)
		return
	_busy = true
	_found = SaveData.open_box()
	_show_reveal({})
	refresh()
	_pages[Page.SHOP].visible = false
	_back.visible = false
	open_toolbox.call(_found, func(what: StringName, pitch: float) -> void: sound.emit(what, pitch), func() -> void:
		_busy = false
		_pages[Page.SHOP].visible = page == Page.SHOP
		_back.visible = page != Page.HOME
		_show_reveal(_found))


func _show_reveal(item: Dictionary) -> void:
	for old in _reveal.get_children():
		_reveal.remove_child(old)
		old.queue_free()
	_reveal.visible = not item.is_empty()
	if item.is_empty():
		return
	var kind := _text(Catalog.KIND_NAMES[item.kind], 24, Palette.WHITE)
	if item.kind == "style":
		kind.text = "Style for %s" % Catalog.find(item.driver).name
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reveal.add_child(kind)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.blob(Catalog.RARITY_COLORS[item.rarity].darkened(0.35), 24, 16))
	_reveal.add_child(panel)
	_fill_info(panel, item)
	var use := _button("Use it now", 32, Palette.TEAL, func() -> void:
		SaveData.use(item)
		sound.emit(&"pickup", 1.0)
		_tab = item.kind
		go_to(Page.GARAGE))
	use.custom_minimum_size.y = 84
	_reveal.add_child(use)
	_reveal.pivot_offset = Vector2(244, 100)
	_reveal.scale = Vector2.ONE * 0.5
	create_tween().tween_property(_reveal, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Building -----------------------------------------------------------------------

func _build_top(col: Control) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	top.custom_minimum_size.y = 66
	col.add_child(top)
	_back = Button.new()
	_back.focus_mode = Control.FOCUS_NONE
	_back.custom_minimum_size = Vector2(78, 66)
	UiTheme.tint(_back, Palette.BLUE, 8)
	var home := Glyph.make(Glyph.Kind.HOME, 0)
	home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	_back.add_child(home)
	_back.pressed.connect(func() -> void: go_to(Page.HOME))
	top.add_child(_back)
	_level = LevelBar.new()
	_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_level)
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.size_flags_stretch_ratio = 0.25
	top.add_child(gap)
	var wallet := UiTheme.coin_counter()
	_wallet = wallet.get_meta("label")
	top.add_child(wallet)


func _build_home(box: Control) -> void:
	var play := _button("PLAY", 56, Palette.PINK, play_pressed.emit)
	play.custom_minimum_size.y = 116
	box.add_child(play)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var garage := _button("Garage", 30, Palette.TEAL, go_to.bind(Page.GARAGE))
	var shop := _button("Toolbox", 30, Palette.ORANGE, go_to.bind(Page.SHOP))
	for b: Button in [garage, shop]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 84
		row.add_child(b)
	# A red dot with the number of free toolboxes.
	var dot := PanelContainer.new()
	dot.add_theme_stylebox_override("panel", UiTheme.blob(Palette.RED, 20, 5))
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.position += Vector2(-34, -18)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop.add_child(dot)
	_badge = _text("1", 22, Palette.WHITE)
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.custom_minimum_size.x = 26
	dot.add_child(_badge)
	box.add_child(_button("Debug", 22, Palette.BLUE, debug_pressed.emit))


func _build_garage(box: Control) -> void:
	_info = PanelContainer.new()
	_info.custom_minimum_size.y = 122
	box.add_child(_info)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	box.add_child(tabs)
	for kind: String in TABS:
		var tab := _button(TABS[kind], 21, Palette.PURPLE, func() -> void:
			_tab = kind
			_shown = {}
			sound.emit(&"tick", 1.0)
			_refresh_garage())
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 58
		tabs.add_child(tab)
		_tab_buttons[kind] = tab
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 318
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)


func _build_shop(box: Control) -> void:
	_reveal = VBoxContainer.new()
	_reveal.add_theme_constant_override("separation", 8)
	box.add_child(_reveal)
	# The chances, so everybody knows what to expect.
	var odds := HBoxContainer.new()
	odds.add_theme_constant_override("separation", 6)
	box.add_child(odds)
	for r in 4:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UiTheme.blob(Catalog.RARITY_COLORS[r], 16, 6))
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var label := _text("%s\n%d%%" % [Catalog.RARITY_NAMES[r], Catalog.ODDS[r]], 18, Palette.WHITE)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(label)
		odds.add_child(chip)
	_open = _button("", 40, Palette.PINK, _press_open)
	_open.custom_minimum_size.y = 116
	box.add_child(_open)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_open.add_child(row)
	var icon := _picture("res://art/icons/toolbox.png")
	icon.custom_minimum_size = Vector2(96, 96)
	row.add_child(icon)
	_price_coin = _picture("res://art/icons/coin.png")
	_price_coin.custom_minimum_size = Vector2(54, 54)
	row.add_child(_price_coin)
	_price = _text("", 42, Palette.WHITE)
	row.add_child(_price)


func _picture(path: String) -> TextureRect:
	var t := TextureRect.new()
	if ResourceLoader.exists(path):
		t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _text(text: String, font_size: int, color: Color, long := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_color", color)
	if long:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(text: String, font_size: int, color: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	UiTheme.tint(b, color, 10)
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


## Five little blocks, some of them filled in.
class Pips extends Control:
	var _count := 0
	var _color: Color

	func _init(count: int, color: Color) -> void:
		_count = count
		_color = color
		custom_minimum_size = Vector2(98, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 5:
			var box := Rect2(i * 20, 3, 16, 18)
			draw_rect(box.grow(2.5), Palette.INK)
			draw_rect(box, _color if i < _count else Palette.INK.lightened(0.25))
