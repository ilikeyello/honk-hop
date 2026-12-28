class_name LevelBar
extends Control
## Your level in a star, XP so far, and the toolbox you get for the next level.

var _xp := 0.0
var _pop := 0.0
var _level := 1


func _init() -> void:
	custom_minimum_size = Vector2(0, 58)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Fills up from `before` to `after`.
func fill(before: float, after: float, delay := 0.0) -> void:
	_xp = before
	_level = SaveData.level_at(before)[0]
	queue_redraw()
	if after > before:
		var t := create_tween()
		t.tween_interval(delay)
		t.tween_method(_set_xp, before, after, 1.3).set_trans(Tween.TRANS_SINE)


func _set_xp(value: float) -> void:
	_xp = value
	var level: int = SaveData.level_at(value)[0]
	if level > _level:
		_level = level
		_pop = 1.0
	queue_redraw()


func _process(dt: float) -> void:
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - dt * 1.4)
		queue_redraw()


func _draw() -> void:
	var info := SaveData.level_at(_xp)
	var y := size.y * 0.5
	var a := Vector2(48, y)
	var b := Vector2(size.x - 52, y)
	for layer: Array in [[36.0, Palette.INK, 1.0], [22.0, Palette.INK.lightened(0.22), 1.0], [22.0, Palette.YELLOW, info[1] / info[2]]]:
		var end := a.lerp(b, layer[2])
		draw_line(a, end, layer[1], layer[0])
		draw_circle(a, layer[0] * 0.5, layer[1])
		draw_circle(end, layer[0] * 0.5, layer[1])
	for pass_no in 2:
		var star := PackedVector2Array()
		for i in 10:
			var r := (32.0 if pass_no == 0 else 25.0) * (1.0 if i % 2 == 0 else 0.62) * (1.0 + 0.4 * _pop)
			star.append(Vector2(30, y) + Vector2.from_angle(TAU * i / 10.0 - PI * 0.5) * r)
		draw_colored_polygon(star, Palette.INK if pass_no == 0 else Palette.ORANGE)
	var font := get_theme_default_font()
	var text := str(info[0])
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var at := Vector2(30 - wide * 0.5, y + 9)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 9, Palette.INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.WHITE)
	var big := 58.0 * (1.0 + 0.7 * sin(_pop * PI))
	draw_texture_rect(load("res://art/icons/toolbox.png"), Rect2(Vector2(size.x - 28, y) - Vector2(big, big) * 0.5, Vector2(big, big)), false)
