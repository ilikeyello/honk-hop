class_name StartLights
extends Control
## The countdown as race lights: red, red, red ... all GREEN = go!

var lit := 0
var go := false

var _pop := 1.0
var _fade := 0.0


func light(count: int) -> void:
	lit = count
	go = false
	_fade = 1.0
	_pop = 1.12


func turn_green() -> void:
	lit = 3
	go = true
	_fade = 1.8 # Stays a moment, then fades.
	_pop = 1.3


func clear() -> void:
	lit = 0
	go = false
	_fade = 0.0


func _process(dt: float) -> void:
	_pop = lerpf(_pop, 1.0, 1.0 - exp(-12.0 * dt))
	if go:
		_fade = maxf(0.0, _fade - dt * 2.2)
	queue_redraw()


func _draw() -> void:
	var fade := minf(_fade, 1.0)
	if fade <= 0.0:
		return
	var at := Vector2(size.x * 0.5, size.y * 0.3)
	var gap := 118.0 * _pop
	var r := 44.0 * _pop
	for pass_no in 2:
		var w := (r + (22.0 if pass_no == 0 else 14.0)) * 2.0
		var c := Color(Palette.INK if pass_no == 0 else Palette.INK.lightened(0.16), fade)
		draw_line(at - Vector2(gap, 0), at + Vector2(gap, 0), c, w)
		draw_circle(at - Vector2(gap, 0), w * 0.5, c)
		draw_circle(at + Vector2(gap, 0), w * 0.5, c)
	for i in 3:
		var p := at + Vector2(gap * (i - 1), 0)
		var on := i < lit
		var c := Palette.LIME if go else Palette.RED
		if on:
			draw_circle(p, r * 1.22, Color(c, 0.35 * fade))
		draw_circle(p, r, Color(c if on else Palette.INK.lightened(0.05), fade))
		if on:
			draw_circle(p + Vector2(-0.3, -0.32) * r, r * 0.24, Color(1, 1, 1, 0.8 * fade))
