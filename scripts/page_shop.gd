class_name PageShop
extends VBoxContainer
## Mystery Toolboxes: pick one, open it, see what you got.
## The small "i" on each toolbox shows what can be inside and how likely.

signal changed ## Coins or toolboxes went up or down.
signal wear(item: Dictionary)
signal box_picked(box: int)
signal sound(what: StringName, pitch: float)

var open_toolbox: Callable ## stage.open_toolbox
var ask: Callable ## Menu.ask

var box := 0
var busy := false ## The toolbox is shaking.

var _found := {}
var _reveal: VBoxContainer
var _shelf: HBoxContainer
var _open: Button
var _words: Label
var _coin: Control
var _icon: TextureRect


func _init() -> void:
	add_theme_constant_override("separation", 10)
	_reveal = UiKit.column(8)
	add_child(_reveal)
	_shelf = UiKit.row(8)
	add_child(_shelf)
	_open = UiKit.button("", 40, UiKit.GREEN, press_open)
	_open.custom_minimum_size.y = 116
	add_child(_open)
	var row := UiKit.row(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_bottom = -6
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_open.add_child(row)
	_icon = UiKit.picture("toolbox", 86)
	row.add_child(_icon)
	_words = UiKit.text("OPEN", 40)
	row.add_child(_words)
	_coin = UiKit.row(6)
	row.add_child(_coin)
	_coin.add_child(UiKit.picture("coin", 46))
	_coin.add_child(UiKit.text("", 36, Palette.YELLOW))


func refresh() -> void:
	UiKit.clear(_shelf)
	for i in Toolboxes.ALL.size():
		_shelf.add_child(_card(i))
	var free := Toolboxes.is_free(box)
	_icon.texture = UiKit.icon_of(Toolboxes.ALL[box].icon)
	_words.text = "FREE x%d" % SaveData.boxes if free else "OPEN"
	_coin.visible = not free
	_coin.get_child(1).text = UiKit.commas(Toolboxes.ALL[box].price)
	if not free and Toolboxes.have_all():
		_words.text = "You have it all!"
		_coin.visible = false
	UiTheme.tint(_open, UiKit.GREEN if Toolboxes.can_open(box) else Palette.BLENDER["Metal"], 12, 6.0)


## Back to choosing.
func close_reveal() -> void:
	busy = false
	_show_reveal({})


func press_open() -> void:
	if busy:
		return
	if not Toolboxes.can_open(box):
		sound.emit(&"bonk", 1.3)
		UiKit.shake(_open)
		return
	busy = true
	_found = Toolboxes.open(box)
	_show_reveal({})
	changed.emit()
	visible = false
	open_toolbox.call(_found, func(what: StringName, pitch: float) -> void: sound.emit(what, pitch), func() -> void:
		if busy: # Still on this page.
			busy = false
			visible = true
			_show_reveal(_found))


## One toolbox on the shelf.
func _card(i: int) -> Button:
	var info := Toolboxes.ALL[i]
	var card := UiKit.button("", 20, (info.color as Color).darkened(0.32), func() -> void:
		sound.emit(&"tick", 0.9 + 0.12 * i)
		box = i
		refresh()
		box_picked.emit(i))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 158
	if i == box:
		for state: String in ["normal", "hover", "pressed"]:
			(card.get_theme_stylebox(state) as CandyBox).rim = 5.0
	var col := UiKit.column(0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	col.offset_bottom -= 5
	card.add_child(col)
	col.add_child(UiKit.picture(info.icon, 74))
	var title := UiKit.text(info.name, 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var price := UiKit.row(3)
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(price)
	if Toolboxes.is_free(i):
		price.add_child(UiKit.text("FREE", 20, Palette.LIME))
	else:
		price.add_child(UiKit.picture("coin", 24))
		price.add_child(UiKit.text(UiKit.commas(info.price), 20, Palette.YELLOW))
	# The "i" is small to look at, but its touch area is thumb sized.
	var more := Button.new()
	more.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		more.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	more.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	more.offset_left = -50
	more.offset_right = 4
	more.offset_top = -10
	more.offset_bottom = 44
	more.pressed.connect(show_info.bind(i))
	card.add_child(more)
	var picture := UiKit.picture("info")
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 9)
	more.add_child(picture)
	card.set_meta("info", more)
	return card


## What can be inside, and how likely that is right now.
func show_info(i: int) -> void:
	sound.emit(&"tick", 1.3)
	var info := Toolboxes.ALL[i]
	var top := UiKit.column(7)
	top.add_child(UiKit.picture(info.icon, 104))
	var title := UiKit.text("%s Toolbox" % info.name, 34, Palette.YELLOW)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)
	for entry: Array in Toolboxes.chances(i):
		var coins := entry[0] is Dictionary
		var line := UiKit.card(UiKit.NAVY if coins else (Catalog.RARITY_COLORS[entry[0]] as Color).darkened(0.12), 5)
		line.get_theme_stylebox("panel").content_margin_left = 16
		line.get_theme_stylebox("panel").content_margin_right = 16
		top.add_child(line)
		var row := UiKit.row(8)
		line.add_child(row)
		if coins:
			row.add_child(UiKit.picture("coin", 30))
		var what := UiKit.text("%s coins" % UiKit.commas(entry[0].coins) if coins else "%s item" % Catalog.RARITY_NAMES[entry[0]], 22)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(what)
		row.add_child(UiKit.text(String.num(entry[1], 1).trim_suffix(".0") + "%", 24, Palette.YELLOW))
	ask.call(top, "", "Already have the item? You get coins instead: %s to %s." % [UiKit.commas(Toolboxes.AGAIN[Toolboxes.chances(i)[0][0]]), UiKit.commas(Toolboxes.AGAIN[3])], [["OK", UiKit.GREEN, Callable()]])


func _show_reveal(found: Dictionary) -> void:
	UiKit.clear(_reveal)
	_reveal.visible = not found.is_empty()
	_shelf.visible = found.is_empty() # Makes room for the prize.
	if found.is_empty():
		return
	var buttons := UiKit.row(10)
	if found.has("coins"):
		var card := UiKit.card(Palette.PURPLE, 14)
		_reveal.add_child(card)
		var row := UiKit.row(12)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(row)
		row.add_child(UiKit.picture(["coin", "coins", "bag"][found.size], 74))
		row.add_child(UiKit.text("+%s coins!" % UiKit.commas(found.coins), 38, Palette.YELLOW))
	else:
		var again: int = found.get("again", 0) # Coins, because you already had it.
		var kind := UiKit.text("You already have this one!" if again > 0 else "Style for %s" % Catalog.find(found.driver).name if found.kind == "style" else Catalog.KIND_NAMES[found.kind], 24)
		kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_reveal.add_child(kind)
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UiTheme.blob((Catalog.RARITY_COLORS[found.rarity] as Color).darkened(0.35), 24, 16))
		_reveal.add_child(panel)
		Menu.fill_info(panel, found)
		if again > 0:
			var card := UiKit.card(Palette.PURPLE, 10)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			buttons.add_child(card)
			var row := UiKit.row(10)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			card.add_child(row)
			row.add_child(UiKit.picture("coins", 50))
			row.add_child(UiKit.text("+%s coins" % UiKit.commas(again), 30, Palette.YELLOW))
		else:
			var use := UiKit.button("Use it now", 30, Palette.TEAL, func() -> void:
				SaveData.use(found)
				sound.emit(&"pickup", 1.0)
				wear.emit(found))
			use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			buttons.add_child(use)
	var fine := UiKit.button("OK", 30, Palette.PURPLE, func() -> void:
		sound.emit(&"tick", 1.0)
		close_reveal()
		box_picked.emit(box))
	fine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fine.size_flags_stretch_ratio = 0.5
	fine.custom_minimum_size.y = 80
	buttons.add_child(fine)
	_reveal.add_child(buttons)
	UiKit.pop.call_deferred(_reveal, 0.5)
