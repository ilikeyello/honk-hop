class_name PowerTimers
extends Control
## Bottom left: one bar per power-up that's running, draining as time runs out.

const BAR := Vector2(250, 26)
const GAP := 62.0

var _shown := {} # Items.Kind -> [seconds left, full time, pop]


## `left` = { Items.Kind: seconds left } for everything that's running now.
func show_times(left: Dictionary, dt: float) -> void:
	for kind: int in _shown.keys():
		if not left.has(kind):
			_shown.erase(kind)
	for kind: int in left:
		var full := maxf(Items.TIMES[kind], left[kind])
		if not _shown.has(kind) or left[kind] > _shown[kind][0] + 0.2:
			_shown[kind] = [left[kind], full, 1.0] # Just started: pop!
		_shown[kind][0] = left[kind]
		_shown[kind][2] = maxf(0.0, _shown[kind][2] - dt * 4.0)
	queue_redraw()


func clear() -> void:
	_shown.clear()
	queue_redraw()


func _draw() -> void:
	var row := 0
	for kind: int in _shown:
		var left: float = _shown[kind][0]
		var pop: float = _shown[kind][2]
		var part := clampf(left / _shown[kind][1], 0.0, 1.0)
		var ending := left < 2.0 and fmod(left, 0.32) < 0.14 # Blinks when it's nearly over.
		var at := Vector2(34, size.y - 34 - row * GAP)
		var from := at + Vector2(38, 0)
		var to := from + Vector2(BAR.x, 0)
		var color: Color = Items.COLORS[kind]
		_pill(from, to, BAR.y + 12.0, Palette.INK)
		_pill(from, to, BAR.y, Palette.INK.lightened(0.22))
		if part > 0.0:
			_pill(from, from.lerp(to, part), BAR.y, Palette.WHITE if ending else color)
		var big := 64.0 * (1.0 + 0.35 * pop)
		draw_circle(at, big * 0.5 + 5.0, Palette.INK)
		draw_circle(at, big * 0.5, Palette.CREAM)
		var icon := big * 0.86
		draw_texture_rect(load("res://art/icons/%s.png" % Items.MODELS[kind]), Rect2(at - Vector2(icon, icon) * 0.5, Vector2(icon, icon)), false)
		row += 1


func _pill(a: Vector2, b: Vector2, fat: float, color: Color) -> void:
	draw_line(a, b, color, fat)
	draw_circle(a, fat * 0.5, color)
	draw_circle(b, fat * 0.5, color)
