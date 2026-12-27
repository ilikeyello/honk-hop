class_name Glyph
extends Control
## Small drawn symbols, so buttons and cards don't need words.

enum Kind { REPLAY, HOME, CLOCK, CUP }

var kind := Kind.REPLAY
var color := Palette.WHITE


static func make(what: Kind, big: float, tint := Palette.WHITE) -> Glyph:
	var g := Glyph.new()
	g.kind = what
	g.color = tint
	g.custom_minimum_size = Vector2(big, big)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


func _draw() -> void:
	_shape(Palette.INK, 0.13) # Dark outline first.
	_shape(color, 0.0)


func _shape(c: Color, fat: float) -> void:
	var s := minf(size.x, size.y)
	var m := size * 0.5
	match kind:
		Kind.REPLAY:
			draw_arc(m, s * 0.3, -0.35, TAU * 0.78, 32, c, s * (0.13 + fat), true)
			var tip := m + Vector2.from_angle(-0.35) * s * 0.3
			var f := 1.0 + fat * 2.2
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-0.24, 0.02) * s * f, tip + Vector2(0.19, 0.06) * s * f, tip + Vector2(0.03, -0.27) * s * f]), c)
		Kind.HOME:
			var f := fat * s * 0.5
			draw_colored_polygon(PackedVector2Array([m + Vector2(0, -s * 0.42 - f * 1.4), m + Vector2(s * 0.44 + f * 1.8, f), m + Vector2(-s * 0.44 - f * 1.8, f)]), c)
			draw_rect(Rect2(m + Vector2(-s * 0.29 - f, -f), Vector2(s * 0.58 + f * 2.0, s * 0.38 + f * 2.0)), c)
			if fat == 0.0:
				draw_rect(Rect2(m + Vector2(-s * 0.09, s * 0.12), Vector2(s * 0.18, s * 0.26)), Palette.INK)
		Kind.CLOCK:
			var f := fat * s * 0.5
			draw_rect(Rect2(m + Vector2(-s * 0.08 - f, -s * 0.46 - f), Vector2(s * 0.16 + f * 2.0, s * 0.2)), c)
			draw_circle(m + Vector2(0, s * 0.06), s * 0.35 + f, c)
			if fat == 0.0:
				draw_line(m + Vector2(0, s * 0.08), m + Vector2(0, -s * 0.14), Palette.INK, s * 0.08)
				draw_line(m + Vector2(0, s * 0.06), m + Vector2(s * 0.15, s * 0.14), Palette.INK, s * 0.08)
		Kind.CUP:
			var f := fat * s * 0.5
			for side: float in [-1.0, 1.0]: # Handles.
				draw_arc(m + Vector2(side * s * 0.29, -s * 0.24), s * 0.12, 0, TAU, 24, c, s * 0.07 + f * 2.0, true)
			var bowl := PackedVector2Array([m + Vector2(-s * 0.27 - f, -s * 0.42 - f), m + Vector2(s * 0.27 + f, -s * 0.42 - f)])
			for i in 9:
				bowl.append(m + Vector2(0, -s * 0.14) + Vector2.from_angle(PI * i / 8.0) * (s * 0.27 + f))
			draw_colored_polygon(bowl, c)
			draw_rect(Rect2(m + Vector2(-s * 0.06 - f, 0), Vector2(s * 0.12 + f * 2.0, s * 0.32)), c)
			draw_rect(Rect2(m + Vector2(-s * 0.21 - f, s * 0.28 - f), Vector2(s * 0.42 + f * 2.0, s * 0.13 + f * 2.0)), c)
