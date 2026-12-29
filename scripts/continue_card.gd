class_name ContinueCard
extends Control
## Escape: "keep going?" Pay wrenches or watch an ad, before the clock runs out.

signal paid
signal ad_wanted
signal gave_up

const SECONDS := 7.0

var _left := 0.0
var _busy := false # An answer was given.
var _card: PanelContainer
var _clock: Control
var _price: Label
var _have: Label
var _pay: Button
var _ad: Button
var _can_pay := false


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dark := ColorRect.new()
	dark.color = Color(Palette.INK, 0.5)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	_card = UiKit.card(Palette.PURPLE, 22)
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card.custom_minimum_size.x = 430
	add_child(_card)
	var col := UiKit.column(14)
	_card.add_child(col)
	var title := UiKit.text("KEEP GOING?", 46, Palette.YELLOW)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_clock = Control.new()
	_clock.custom_minimum_size = Vector2(0, 150)
	_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock.draw.connect(_draw_clock)
	col.add_child(_clock)
	_pay = _big_button(UiKit.GREEN, "wrench", _press_pay)
	_price = _pay.get_meta("words")
	col.add_child(_pay)
	_ad = _big_button(Palette.BLUE, "ad", _press_ad)
	(_ad.get_meta("words") as Label).text = "FREE"
	col.add_child(_ad)
	var bottom := UiKit.row(6)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bottom)
	bottom.add_child(UiKit.text("You have", 22, Palette.CREAM))
	bottom.add_child(UiKit.picture("wrench", 32))
	_have = UiKit.text("", 22, Palette.CREAM)
	bottom.add_child(_have)
	var no := UiKit.button("No thanks", 24, Palette.BLENDER["Metal"], _give_up)
	no.custom_minimum_size.y = 58
	col.add_child(no)


func open(price: int, with_ad: bool) -> void:
	_left = SECONDS
	_busy = false
	_can_pay = SaveData.can_pay(price, true)
	_price.text = UiKit.commas(price)
	_have.text = UiKit.commas(SaveData.wrenches)
	UiTheme.tint(_pay, UiKit.GREEN if _can_pay else Palette.BLENDER["Metal"], 10, 6.0)
	_ad.visible = with_ad
	visible = true
	UiKit.pop.call_deferred(_card)


func close() -> void:
	visible = false


func _process(dt: float) -> void:
	if not visible or _busy:
		return
	_left -= dt
	_clock.queue_redraw()
	if _left <= 0.0:
		_give_up()


func _answer(which: Signal) -> void:
	if _busy:
		return
	_busy = true
	close()
	which.emit()


func _press_pay() -> void:
	if _can_pay:
		_answer(paid)
	else:
		UiKit.shake(_pay)


func _press_ad() -> void:
	_answer(ad_wanted)


func _give_up() -> void:
	_answer(gave_up)


## A picture and a number in the middle.
func _big_button(color: Color, icon: String, action: Callable) -> Button:
	var b := UiKit.button("", 40, color, action, 6.0)
	b.custom_minimum_size.y = 96
	var row := UiKit.row(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_bottom = -8
	b.add_child(row)
	row.add_child(UiKit.picture(icon, 64))
	var words := UiKit.text("", 42)
	row.add_child(words)
	b.set_meta("words", words)
	return b


## A pie that gets eaten, with the seconds in the middle.
func _draw_clock() -> void:
	var m := _clock.size * 0.5
	var part := clampf(_left / SECONDS, 0.0, 1.0)
	var beat := 1.0 + 0.07 * maxf(0.0, cos(_left * TAU)) # Pops every second.
	var r := 66.0 * beat
	_clock.draw_circle(m, r + 7.0, Palette.INK)
	_clock.draw_circle(m, r, Palette.INK.lightened(0.22))
	var pie := PackedVector2Array([m])
	for i in 41:
		pie.append(m + Vector2.from_angle(-PI * 0.5 - TAU * part * i / 40.0) * r)
	if part > 0.01:
		_clock.draw_colored_polygon(pie, Palette.RED if _left < 3.0 else Palette.YELLOW)
	_clock.draw_circle(m, r * 0.68, Palette.INK)
	var font := get_theme_default_font()
	var words := str(ceili(maxf(_left, 0.0)))
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	_clock.draw_string(font, m + Vector2(-wide * 0.5, 23), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Palette.WHITE)
