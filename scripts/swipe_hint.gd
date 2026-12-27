class_name SwipeHint
extends Control
## How to play, without words: a finger shows every move before the race.

const EACH := 118.0

var _clock := 0.0


func _process(dt: float) -> void:
	_clock += dt
	if visible and modulate.a > 0.0:
		queue_redraw()


func _draw() -> void:
	var t := fmod(_clock, 1.4) / 1.4
	var slide := ease(clampf(t / 0.55, 0.0, 1.0), -2.2)
	var show_finger := 1.0 - smoothstep(0.7, 0.95, t)
	var turn := -1.0 if fmod(_clock, 2.8) < 1.4 else 1.0
	for i in 4:
		var at := Vector2(size.x * 0.5 + (i - 1.5) * EACH, size.y * 0.5)
		draw_circle(at, 53.0, Palette.INK)
		draw_circle(at, 47.0, [Palette.BLUE, Palette.PINK, Palette.PURPLE, Palette.ORANGE][i])
		if i == 3: # Tap, tap.
			for start: float in [0.0, 0.28]:
				var k := clampf((t - start) / 0.32, 0.0, 1.0)
				if k > 0.0 and k < 1.0:
					draw_arc(at, lerpf(12.0, 40.0, k), 0.0, TAU, 32, Color(1, 1, 1, 1.0 - k), 6.0, true)
			var down := (t < 0.12) or (t > 0.28 and t < 0.4)
			_finger(at, 13.0 if down else 17.0, 1.0)
			continue
		var dir: Vector2 = [Vector2.RIGHT, Vector2.UP, Vector2.DOWN][i]
		if i == 0: # Both ways.
			_arrow(at, Vector2.LEFT)
			dir *= turn
		_arrow(at, dir.abs() if i == 0 else dir)
		_finger(at + dir * lerpf(-18.0 if i > 0 else 0.0, 24.0, slide), 14.0, show_finger)


func _arrow(at: Vector2, dir: Vector2) -> void:
	var side := dir.orthogonal()
	draw_line(at - dir * 24.0 * (0.0 if dir.x != 0.0 else 1.0), at + dir * 24.0, Color(1, 1, 1, 0.75), 9.0)
	draw_colored_polygon(PackedVector2Array([at + dir * 41.0, at + dir * 20.0 + side * 17.0, at + dir * 20.0 - side * 17.0]), Color(1, 1, 1, 0.75))


func _finger(at: Vector2, r: float, alpha: float) -> void:
	draw_circle(at, r + 4.0, Color(Palette.INK, alpha))
	draw_circle(at, r, Color(Palette.CREAM, alpha))
