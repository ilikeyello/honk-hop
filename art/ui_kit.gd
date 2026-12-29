class_name UiKit
## Little builders shared by all menu pages.

const GREEN := Color("4cc23a")
const SKY := Color("48b4f5")
const NAVY := Color("2557c7")


static func text(words: String, font_size: int, color := Palette.WHITE, long := false) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_constant_override("outline_size", clampi(roundi(font_size * 0.34), 7, 22))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font_size <= 22: # Small words use the slimmer font.
		l.add_theme_font_override("font", UiTheme.small_font())
	if long:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(words: String, font_size: int, color: Color, action: Callable, rim := 0.0) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_constant_override("outline_size", clampi(roundi(font_size * 0.34), 7, 22))
	UiTheme.tint(b, color, 10, rim)
	if action.is_valid():
		b.pressed.connect(action)
	return b


## Drawn cartoon icons live in art/ui. Things you collect (cars, drivers...) are
## photos of the real thing, in art/icons.
static func icon_of(name: String) -> Texture2D:
	for folder: String in ["ui", "icons"]:
		var path := "res://art/%s/%s.png" % [folder, name]
		if ResourceLoader.exists(path):
			return load(path)
	return null


static func make_round(b: Button) -> void:
	for box: String in ["normal", "hover", "pressed"]:
		(b.get_theme_stylebox(box) as CandyBox).circle = true


## Puts a picture in the middle of a button's face.
static func put_picture(b: Button, icon: String, margin: int) -> TextureRect:
	var p := picture(icon)
	b.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, margin)
	p.offset_top -= 3 # The button's bottom edge is thicker.
	p.offset_bottom -= 3
	return p


## The biggest size, up to `font_size`, at which words (outline too) fit in `width`.
static func fit(words: String, font_size: int, width: float) -> int:
	while font_size > 12 and wide(words, font_size) > width:
		font_size -= 1
	return font_size


static func wide(words: String, font_size: int) -> float:
	var l := text(words, font_size)
	var font: Font = l.get_theme_font("font") if font_size <= 22 else UiTheme.big_font()
	var out := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + l.get_theme_constant("outline_size")
	l.free()
	return out


static func picture(icon: String, big := 0.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icon_of(icon)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.custom_minimum_size = Vector2(big, big)
	return t


static func row(gap := 10) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r


static func column(gap := 10) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	return c


## A coloured card. Put one thing in it.
static func card(color: Color, padding := 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.blob(color, 22, padding))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Scrolls up and down. Returns the column to fill.
## Fingers can scroll from anywhere in it, also from on top of a button.
static func scroll_into(parent: Control, gap := 10) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	parent.add_child(s)
	var c := column(gap)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	finger_scroll(s, c)
	s.add_child(c)
	return c


## Makes a list scroll when the finger starts on top of a button in it.
static func finger_scroll(s: ScrollContainer, inside: Control) -> void:
	s.scroll_deadzone = 14 # Smaller than this is a tap.
	inside.child_entered_tree.connect(_let_scroll)


## Buttons and cards keep touches for themselves, unless told to pass them on.
static func _let_scroll(node: Node) -> void:
	if node is Control:
		if node.mouse_filter == Control.MOUSE_FILTER_STOP:
			node.mouse_filter = Control.MOUSE_FILTER_PASS
		if not node.child_entered_tree.is_connected(_let_scroll):
			node.child_entered_tree.connect(_let_scroll)
	for child in node.get_children():
		_let_scroll(child)


## A button that is a price with a coin.
static func price_button(coins: int, can_pay: bool, action: Callable, money := "coin") -> Button:
	var b := button("", 26, GREEN if can_pay else Palette.BLENDER["Metal"], action)
	b.custom_minimum_size = Vector2(146, 64)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var r := row(5)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.offset_left = 12
	r.offset_right = -14
	r.offset_bottom = -6
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(r)
	r.add_child(picture(money, 34))
	r.add_child(text(commas(coins), fit(commas(coins), 26, 86)))
	return b


## Buttons in a row where one is chosen. `pick` gets its number.
static func tabs(names: Array, pick: Callable, font_size := 24) -> HBoxContainer:
	var r := row(8)
	for i in names.size():
		var b := button(names[i], font_size, Palette.PURPLE, func() -> void:
			choose_tab(r, i)
			pick.call(i))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 58
		r.add_child(b)
	choose_tab(r, 0)
	return r


static func choose_tab(r: HBoxContainer, chosen: int) -> void:
	for i in r.get_child_count():
		UiTheme.tint(r.get_child(i), Palette.ORANGE if i == chosen else Palette.PURPLE, 6)


static func commas(number: int) -> String:
	var s := str(number)
	for at in range(s.length() - 3, 0, -3):
		s = s.insert(at, ",")
	return s


static func clear(box: Node) -> void:
	for old in box.get_children():
		box.remove_child(old)
		old.queue_free()


## Fits in a small space: 12345 -> 12.3K
static func short(number: int) -> String:
	return commas(number) if number < 10000 else "%.1fK" % (floorf(number / 100.0) / 10.0) if number < 1000000 else "%.1fM" % (floorf(number / 100000.0) / 10.0)


## A red dot in the top right corner of a button: look here!
static func red_dot(words: String) -> Control:
	var dot := card(Palette.RED, 3)
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -40
	dot.offset_right = -4
	dot.offset_top = 2
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var many := text(words, 20)
	many.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dot.add_child(many)
	return dot


## Head shake: "no, you can't".
static func shake(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	var t := c.create_tween()
	for turn: float in [0.05, -0.05, 0.03, 0.0]:
		t.tween_property(c, "rotation", turn, 0.05)


static func pop(c: Control, from := 0.6) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * from
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Space for the notch (x) and the home bar (y), in screen units.
static func safe_space(c: CanvasItem) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var screen := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var units := c.get_viewport_rect().size.y / screen.y
	return Vector2(safe.position.y, maxf(0.0, screen.y - safe.end.y)) * units


## Slowly turning sun rays behind the full-screen pages.
class Backdrop extends Control:
	var _turn := 0.0

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			_turn += dt * 0.05
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), SKY)
		var c := Vector2(size.x * 0.5, size.y * 0.3)
		for i in 14:
			var a := _turn + TAU * i / 14.0
			draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * 1400.0, c + Vector2.from_angle(a + TAU / 28.0) * 1400.0]), SKY.lightened(0.1))


## Somebody's face in a circle. With a colour, a dot shows if they're online.
## An empty look is a bot.
class Portrait extends Control:
	var _face: Texture2D
	var _dot: Color
	var _back := NAVY.lightened(0.25)

	func _init(look: Dictionary, big: float, dot: Color) -> void:
		custom_minimum_size = Vector2(big, big)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dot = dot
		if look.is_empty():
			_face = UiKit.icon_of("robo_rust")
			_back = Palette.BLENDER["Metal"]
		else:
			_face = UiKit.icon_of(look.style if look.style != "" else look.driver)
			_back = (look.Paint as Color).lightened(0.35)

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5
		draw_circle(c, r, Palette.INK, true, -1.0, true)
		draw_circle(c, r - 4.0, Palette.CREAM, true, -1.0, true)
		draw_circle(c, r - 8.0, _back, true, -1.0, true)
		# Just the head and shoulders, cut to a circle.
		var ring := PackedVector2Array()
		var spots := PackedVector2Array()
		for i in 40:
			var way := Vector2.from_angle(TAU * i / 40.0)
			ring.append(c + way * (r - 8.0))
			spots.append(Vector2(0.5, 0.43) + way * 0.34)
		draw_colored_polygon(ring, Color.WHITE, spots, _face)
		if _dot.a > 0.0:
			var at := c + Vector2(r, r) * 0.68
			draw_circle(at, 13.0, Palette.INK, true, -1.0, true)
			draw_circle(at, 8.5, _dot, true, -1.0, true)


## A bar with "3 / 5" on it.
class Meter extends Control:
	var _have := 0
	var _goal := 1
	var _color: Color

	func _init(have: int, goal: int, color: Color) -> void:
		_have = mini(have, goal)
		_goal = goal
		_color = color
		custom_minimum_size = Vector2(120, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := size.y * 0.5
		var a := Vector2(y, y)
		var b := Vector2(size.x - y, y)
		for layer: Array in [[30.0, Palette.INK, 1.0], [20.0, Palette.INK.lightened(0.22), 1.0], [20.0, _color, float(_have) / _goal]]:
			if layer[2] <= 0.0:
				continue
			var end := a.lerp(b, layer[2])
			draw_line(a, end, layer[1], layer[0])
			draw_circle(a, layer[0] * 0.5, layer[1], true, -1.0, true)
			draw_circle(end, layer[0] * 0.5, layer[1], true, -1.0, true)
		var words := "%s / %s" % [UiKit.commas(_have), UiKit.commas(_goal)]
		var font := UiTheme.small_font()
		var at := Vector2((size.x - font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x) * 0.5, y + 7)
		draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 7, Palette.INK)
		draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.WHITE)


## Little blocks that show how many upgrades you have.
class Steps extends Control:
	var _count := 0
	var _total := 5
	var _color: Color

	func _init(count: int, total: int, color: Color) -> void:
		_count = count
		_total = total
		_color = color
		custom_minimum_size = Vector2(total * 20 - 2, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in _total:
			var box := Rect2(i * 20 + 1, 3, 16, 18)
			draw_rect(box.grow(2.5), Palette.INK)
			draw_rect(box, _color if i < _count else Palette.INK.lightened(0.25))
