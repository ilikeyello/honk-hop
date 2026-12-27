class_name LockOn
extends Control
## Crosshairs on whoever your power-up will go after.

class Mark:
	var at := Vector2.ZERO
	var size := 60.0
	var id := 0

var marks: Array[Mark] = []
var _results := [] # [where, hit?, age]: what became of your last shots.
var _zoom := {} # Racer -> 0..1, so each crosshair snaps on nicely.
var _clock := 0.0


func _process(dt: float) -> void:
	_clock += dt
	var still := {}
	for m in marks:
		still[m.id] = minf(_zoom.get(m.id, 0.0) + dt * 5.0, 1.0)
	_zoom = still
	for r: Array in _results:
		r[2] += dt * 2.0
	_results = _results.filter(func(r: Array) -> bool: return r[2] < 1.0)
	queue_redraw()


func _draw() -> void:
	for m in marks:
		var k := ease(_zoom.get(m.id, 0.0), 0.3)
		var r := m.size * lerpf(2.6, 1.0, k) * (1.0 + 0.05 * sin(_clock * 10.0))
		var turn := _clock * 1.6 + (1.0 - k) * 4.0
		for pass_no in 2: # Dark outline first, then the bright part.
			var color := Palette.INK if pass_no == 0 else Palette.RED
			var width := 11.0 if pass_no == 0 else 5.0
			for i in 4:
				var a := turn + TAU * i / 4.0
				draw_arc(m.at, r, a + 0.22, a + TAU / 4.0 - 0.22, 12, color, width, true)
				var dir := Vector2.from_angle(a)
				draw_line(m.at + dir * r * 0.72, m.at + dir * r * 1.28, color, width, true)
			draw_circle(m.at, 7.0 if pass_no == 0 else 4.0, color)
	for r: Array in _results:
		if r[1]:
			_star(r[0], r[2])
		else:
			_cross(r[0], r[2])


## Your attack landed (a star bursts) or they dodged it (a fading X).
func result(at: Vector2, hit: bool) -> void:
	_results.append([at, hit, 0.0])


func clear() -> void:
	marks.clear()
	_results.clear()


func _star(at: Vector2, age: float) -> void:
	var fade := 1.0 - age * age
	for pass_no in 2:
		var points := PackedVector2Array()
		for i in 16:
			var r := lerpf(18.0, 74.0, ease(age, 0.3)) * (1.0 if i % 2 == 0 else 0.52) + (7.0 if pass_no == 0 else 0.0)
			points.append(at + Vector2.from_angle(TAU * i / 16.0 + age * 0.7) * r)
		draw_colored_polygon(points, Color(Palette.INK if pass_no == 0 else Palette.YELLOW, fade))


func _cross(at: Vector2, age: float) -> void:
	for pass_no in 2:
		var c := Color(Palette.INK if pass_no == 0 else Palette.CREAM, 1.0 - age)
		for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
			draw_line(at - d * 24.0, at + d * 24.0, c, 18.0 if pass_no == 0 else 9.0)
