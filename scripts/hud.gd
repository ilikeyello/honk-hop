class_name Hud
extends CanvasLayer
## Chunky portrait HUD: place, coins, progress bar, power-up, crosshairs,
## attack warning, start lights and finish card. Pictures and numbers only:
## nobody needs to be able to read to play.

signal play_again
signal menu_pressed
signal pause_pressed

var _root: Control
var _place: Label
var _coins: Label
var _progress: RaceProgress
var lock_on: LockOn
var warning: IncomingWarning
var paint: PaintSplat
var _lights: StartLights
var _hint: SwipeHint
var _lines: SpeedLines
var _card: PanelContainer
var _card_cup: Glyph
var _card_place: Label
var _card_time: Label
var _card_coins: Label
var _card_racers: GridContainer
var _looks: Array[Dictionary] = []
var _item_box: PanelContainer
var _item_icon: TextureRect
var _shown_item := -1
var _stats: Label
var _last_place := 0


func _ready() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_lines = SpeedLines.new()
	_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lines)

	lock_on = LockOn.new()
	paint = PaintSplat.new()
	warning = IncomingWarning.new()
	for layer_part: Control in [lock_on, paint, warning]:
		layer_part.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer_part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(layer_part)
	_build_top_bar()
	_build_item_box()
	_build_progress()
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 20)
	_stats.add_theme_constant_override("outline_size", 8)
	_stats.position = Vector2(20, 112)
	_root.add_child(_stats)
	_lights = StartLights.new()
	_lights.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lights)
	_hint = SwipeHint.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -190
	_hint.offset_bottom = -50
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hint)
	_build_card()
	_fit_safe_area()
	get_viewport().size_changed.connect(_fit_safe_area)


## `looks` = how every racer looks, for the pictures on the finish card.
func reset(looks: Array[Dictionary]) -> void:
	_looks = looks
	_card.visible = false
	lock_on.clear()
	warning.clear()
	paint.clear()
	_progress.visible = true
	_hint.visible = true
	_item_box.get_parent().visible = true
	_hint.modulate.a = 1.0
	_lights.clear()
	_last_place = 0


func update_race(me: RacerState, spots: Array[float], colors: Array[Color], coins: int) -> void:
	if me.place != _last_place:
		_last_place = me.place
		_place.text = "%d/%d" % [me.place, spots.size()]
		_bounce(_place.get_parent(), 1.18)
	if _coins.text != str(coins):
		_coins.text = str(coins)
		_bounce(_coins.get_parent().get_parent(), 1.15)
	_progress.spots = spots
	_progress.colors = colors
	var boosting := me.boost_time > 0.0
	_show_item(me.item)
	_lines.strength = move_toward(_lines.strength, 1.0 if boosting or me.rocket_time > 0.0 else 0.0, 0.08)


## 3, 2, 1: one more red light each time.
func count(left: int) -> void:
	_lights.light(4 - left)


func go() -> void:
	_lights.turn_green()
	create_tween().tween_property(_hint, "modulate:a", 0.0, 0.4)


## Used an attack with nobody to aim at: the box shakes its head.
func refuse_item() -> void:
	_item_box.pivot_offset = _item_box.size * 0.5
	var shake := create_tween()
	for turn: float in [0.2, -0.2, 0.14, -0.14, 0.0]:
		shake.tween_property(_item_box, "rotation", turn, 0.06)


func show_stats(text: String) -> void:
	_stats.text = text


func _show_item(item: int) -> void:
	if item != _shown_item:
		_shown_item = item
		if item >= 0:
			_item_icon.texture = load("res://art/icons/%s.png" % Items.MODELS[item])
			_bounce(_item_box, 1.5)
	_item_box.visible = item >= 0 and not _card.visible
	# Two quick beats, over and over: "tap me twice".
	var beat := fmod(Time.get_ticks_msec() * 0.001, 1.3)
	var press := maxf(_beat(beat), _beat(beat - 0.2))
	_item_icon.pivot_offset = _item_icon.size * 0.5
	_item_icon.scale = Vector2.ONE * (1.0 - 0.2 * press)


func _beat(t: float) -> float:
	return sin(t / 0.16 * PI) if t > 0.0 and t < 0.16 else 0.0


func show_finish(place: int, seconds: float, coins: int) -> void:
	var medal: Color = [Palette.YELLOW, Color("d5dbe6"), Color("e0935a")][place - 1] if place <= 3 else Palette.PURPLE.lightened(0.35)
	_card_cup.color = medal
	_card_cup.queue_redraw()
	_card_place.text = str(place)
	_card_time.text = "%.1f" % seconds
	_card_coins.text = "+%d" % coins
	_card.visible = true
	lock_on.clear()
	warning.clear()
	paint.clear()
	_item_box.visible = false
	_progress.visible = false
	_bounce(_card, 0.4)


## Everybody's face in finishing order. Who's still racing is see-through.
func update_results(order: Array[RacerState]) -> void:
	if not _card.visible:
		return
	while _card_racers.get_child_count() < order.size():
		_card_racers.add_child(_face())
	for i in _card_racers.get_child_count():
		var face: PanelContainer = _card_racers.get_child(i)
		face.visible = i < order.size()
		if not face.visible or face.get_meta("shows", []) == [order[i].id, order[i].finish_time >= 0.0]:
			continue
		face.set_meta("shows", [order[i].id, order[i].finish_time >= 0.0])
		var look := _looks[order[i].id]
		var box := UiTheme.blob(look.Paint, 16, 6)
		if order[i].id == 0: # That's you.
			box.border_color = Palette.WHITE
		face.add_theme_stylebox_override("panel", box)
		face.get_node("Row/Place").text = str(i + 1)
		face.get_node("Row/Driver").texture = load("res://art/icons/%s.png" % look.driver)
		face.modulate.a = 1.0 if order[i].finish_time >= 0.0 else 0.45


# --- Building ---------------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 18)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bar)
	_place = _sticker(bar, Palette.PINK, 40)
	_place.text = "6/6"
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(gap)
	var pause := Button.new()
	pause.text = "II"
	pause.focus_mode = Control.FOCUS_NONE
	pause.custom_minimum_size = Vector2(74, 74)
	pause.add_theme_font_size_override("font_size", 26)
	UiTheme.tint(pause, Palette.BLUE, 8)
	pause.pressed.connect(pause_pressed.emit)
	bar.add_child(pause)
	var gap2 := gap.duplicate()
	bar.add_child(gap2)
	var wallet := UiTheme.coin_counter()
	_coins = wallet.get_meta("label")
	bar.add_child(wallet)


func _build_progress() -> void:
	_progress = RaceProgress.new()
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.anchor_left = 1.0
	_progress.anchor_right = 1.0
	_progress.anchor_bottom = 1.0
	_progress.offset_left = -62
	_progress.offset_right = -14
	_progress.offset_top = 130
	_progress.offset_bottom = -210
	_root.add_child(_progress)


func _sticker(parent: Control, color: Color, font_size: int) -> Label:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.blob(color, 18, 12))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	parent.add_child(panel)
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	panel.add_child(label)
	return label


## Shows the power-up you're holding. Double tapping anywhere uses it.
func _build_item_box() -> void:
	_item_box = PanelContainer.new()
	_item_box.add_theme_stylebox_override("panel", UiTheme.blob(Palette.CREAM, 30, 8))
	_item_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_item_box.offset_left = -164
	_item_box.offset_top = -174
	_item_box.offset_right = -24
	_item_box.offset_bottom = -34
	_item_box.visible = false
	_root.add_child(_item_box)
	_item_icon = TextureRect.new()
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_box.add_child(_item_icon)


func _build_card() -> void:
	_card = PanelContainer.new()
	# Sits low, so your kart can show off above it.
	_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_card.offset_top = -40
	_card.offset_bottom = -40
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.custom_minimum_size = Vector2(420, 0)
	_card.add_theme_stylebox_override("panel", UiTheme.blob(Palette.PURPLE, 30, 26))
	_card.visible = false
	_root.add_child(_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_card.add_child(box)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 26)
	box.add_child(top)
	_card_cup = Glyph.make(Glyph.Kind.CUP, 150)
	top.add_child(_card_cup)
	_card_place = Label.new()
	_card_place.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card_place.offset_bottom = -52
	_card_place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card_place.add_theme_font_size_override("font_size", 60)
	_card_cup.add_child(_card_place)
	var facts := GridContainer.new()
	facts.columns = 2
	facts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	facts.add_theme_constant_override("h_separation", 12)
	top.add_child(facts)
	facts.add_child(Glyph.make(Glyph.Kind.CLOCK, 48, Palette.CREAM))
	_card_time = Label.new()
	facts.add_child(_card_time)
	facts.add_child(_picture("coin", 48))
	_card_coins = Label.new()
	facts.add_child(_card_coins)
	_card_racers = GridContainer.new()
	_card_racers.columns = 3
	_card_racers.add_theme_constant_override("h_separation", 8)
	_card_racers.add_theme_constant_override("v_separation", 8)
	box.add_child(_card_racers)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	var home := _symbol_button(Glyph.Kind.HOME, Palette.BLUE, menu_pressed.emit)
	home.custom_minimum_size.x = 120
	buttons.add_child(home)
	var again := _symbol_button(Glyph.Kind.REPLAY, Palette.PINK, play_again.emit)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(again)


func _symbol_button(kind: Glyph.Kind, color: Color, action: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = 100
	b.focus_mode = Control.FOCUS_NONE
	UiTheme.tint(b, color, 10)
	b.pressed.connect(action)
	var g := Glyph.make(kind, 0)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	b.add_child(g)
	return b


func _picture(icon: String, big: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://art/icons/%s.png" % icon)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(big, big)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _face() -> PanelContainer:
	var face := PanelContainer.new()
	face.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.name = "Row"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(row)
	var number := Label.new()
	number.name = "Place"
	row.add_child(number)
	var driver := _picture("coin", 62)
	driver.name = "Driver"
	row.add_child(driver)
	return face


## Springy scale from `from` back to normal.
func _bounce(c: Control, from: float) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * from
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Keep clear of the iPhone notch and home bar.
func _fit_safe_area() -> void:
	if not OS.has_feature("mobile"):
		return
	var screen := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var units := _root.get_viewport_rect().size.y / screen.y
	_root.offset_top = safe.position.y * units
	_root.offset_bottom = -maxf(0.0, screen.y - safe.end.y) * units


## Cartoon streaks around the screen edge while boosting.
class SpeedLines extends Control:
	var strength := 0.0

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if strength < 0.05:
			return
		var c := size * Vector2(0.5, 0.42)
		var reach := size.length() * 0.6
		for i in 26:
			var a := TAU * i / 26.0 + randf() * 0.2
			var dir := Vector2.from_angle(a)
			var side := dir.orthogonal() * randf_range(3.0, 8.0)
			var near := c + dir * reach * randf_range(0.62, 0.8)
			var far := c + dir * reach * 1.2
			draw_colored_polygon(PackedVector2Array([near, far + side, far - side]), Color(1, 1, 1, 0.55 * strength))
