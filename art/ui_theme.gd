class_name UiTheme
## Shared chunky Theme for all HUD controls, using Palette colours.

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme:
		return _theme
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 1.1

	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 30
	t.set_color("font_color", "Label", Palette.WHITE)
	t.set_color("font_outline_color", "Label", Palette.INK)
	t.set_constant("outline_size", "Label", 12)

	t.set_stylebox("panel", "PanelContainer", blob(Palette.PURPLE, 18, 14))

	t.set_stylebox("normal", "Button", blob(Palette.PINK, 22, 18))
	t.set_stylebox("hover", "Button", blob(Palette.PINK.lightened(0.12), 22, 18))
	t.set_stylebox("pressed", "Button", blob(Palette.ORANGE, 22, 18))
	t.set_stylebox("hover_pressed", "Button", blob(Palette.ORANGE, 22, 18))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font_size("font_size", "Button", 38)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(state, "Button", Palette.WHITE)
	t.set_color("font_outline_color", "Button", Palette.INK)
	t.set_constant("outline_size", "Button", 12)

	t.set_stylebox("background", "ProgressBar", blob(Palette.INK, 16, 0))
	t.set_stylebox("fill", "ProgressBar", blob(Palette.GLOW, 16, 0))
	t.set_stylebox("slider", "HSlider", _track_bar(Palette.INK))
	t.set_stylebox("grabber_area", "HSlider", _track_bar(Palette.GLOW))
	t.set_stylebox("grabber_area_highlight", "HSlider", _track_bar(Palette.GLOW))
	t.set_icon("grabber", "HSlider", _knob(Palette.YELLOW))
	t.set_icon("grabber_highlight", "HSlider", _knob(Palette.YELLOW))
	t.set_font_size("font_size", "PopupMenu", 26)
	t.set_constant("v_separation", "PopupMenu", 16)
	_theme = t
	return t


static func _track_bar(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(8)
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


## Small sticker with a coin and a number. Its label is in get_meta("label").
static func coin_counter() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", blob(Palette.PURPLE, 18, 8))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var icon := TextureRect.new()
	icon.texture = load("res://art/icons/coin.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(42, 42)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.text = "0"
	row.add_child(label)
	panel.set_meta("label", label)
	return panel


## Makes a Button one of our chunky colours.
static func tint(button: Button, color: Color, padding := 18) -> void:
	button.add_theme_stylebox_override("normal", blob(color, 22, padding))
	button.add_theme_stylebox_override("hover", blob(color.lightened(0.1), 22, padding))
	button.add_theme_stylebox_override("pressed", blob(color.darkened(0.15), 22, padding))


## Rounded sticker shape with a thick dark outline.
static func blob(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = Palette.INK
	s.set_border_width_all(5)
	s.border_width_bottom = 9
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(padding)
	return s


## A big round slider handle that a thumb can grab.
static func _knob(color: Color) -> ImageTexture:
	const SIZE := 44
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(x + 0.5 - SIZE * 0.5, y + 0.5 - SIZE * 0.5).length()
			var c := Palette.INK if d > SIZE * 0.5 - 6.0 else color
			c.a = clampf(SIZE * 0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)
