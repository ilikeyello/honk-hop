class_name CopGlow
extends Control
## Red and blue light on the sides of the screen: one more bump and they've got you.

var strength := 0.0

var _clock := 0.0


func _process(dt: float) -> void:
	if strength <= 0.01 and not visible:
		return
	visible = strength > 0.01
	_clock += dt / maxf(Engine.time_scale, 0.1)
	queue_redraw()


func _draw() -> void:
	var beat := 0.5 + 0.5 * sin(_clock * 13.0)
	_side(0.0, size.x * 0.2, Palette.RED, beat)
	_side(size.x, size.x * 0.8, Palette.BLUE, 1.0 - beat)


func _side(edge: float, inside: float, color: Color, beat: float) -> void:
	var full := Color(color, strength * lerpf(0.12, 0.62, beat))
	var none := Color(color, 0.0)
	draw_polygon(PackedVector2Array([Vector2(edge, 0), Vector2(inside, size.y * 0.1), Vector2(inside, size.y * 0.9), Vector2(edge, size.y)]),
			PackedColorArray([full, none, none, full]))
