class_name PaintSplat
extends Control
## A paint balloon burst all over your screen. It drips off after a while.

var _left := 0.0
var _blobs: Array = [] # [place 0..1, radius, colour, drip speed, seed]


func splash(seconds: float) -> void:
	_left = seconds
	_blobs.clear()
	for i in 9:
		_blobs.append([Vector2(randf_range(0.08, 0.92), randf_range(0.2, 0.68)), randf_range(38.0, 96.0),
			[Palette.PURPLE, Palette.LIME, Palette.PINK][i % 3], randf_range(20.0, 60.0), randf() * 9.0])


func clear() -> void:
	_left = 0.0


func _process(dt: float) -> void:
	_left = maxf(0.0, _left - dt)
	queue_redraw()


func _draw() -> void:
	if _left <= 0.0:
		return
	var fade := clampf(_left / 0.8, 0.0, 1.0)
	var gone := Items.PAINT_TIME - _left
	for b: Array in _blobs:
		var at: Vector2 = b[0] * size + Vector2(0, b[3] * gone)
		var r: float = b[1] * clampf(gone * 9.0, 0.0, 1.0) * lerpf(0.5, 1.0, fade)
		var color := Color(b[2] as Color, 0.93 * fade)
		var shape := PackedVector2Array()
		for i in 18:
			var a := TAU * i / 18.0
			shape.append(at + Vector2.from_angle(a) * r * (0.82 + 0.2 * sin(a * 5.0 + b[4])))
		draw_colored_polygon(shape, color)
		draw_line(at, at + Vector2(0, r + b[3] * gone * 1.6), color, r * 0.32)
		draw_circle(at + Vector2(0, r + b[3] * gone * 1.6), r * 0.2, color)
		draw_circle(at + Vector2(r * 0.95, -r * 0.7), r * 0.17, color)
