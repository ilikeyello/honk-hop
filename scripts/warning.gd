class_name IncomingWarning
extends Control
## Somebody is attacking you! A warning sign that explains itself, no words:
## blinking yellow = it's coming, red = change lanes NOW, green = you dodged it.

const GREEN_TIME := 0.55

enum Look { OFF, YELLOW, RED, GREEN }

var look := Look.OFF

var _progress := 0.0
var _clock := 0.0
var _green_left := 0.0
var _pop := 1.0 # Little bump in size when the colour changes.


## progress 0..1 until it hits. `now` = this is the moment to change lanes.
func show_attack(progress: float, now: bool) -> void:
	if _green_left > 0.0 and not now:
		return # Let the green finish first.
	_green_left = 0.0
	_progress = progress
	_change(Look.RED if now else Look.YELLOW)


## Dodged it! Green for a moment, then it's gone.
func dodged() -> void:
	_green_left = GREEN_TIME
	_change(Look.GREEN)


## Nothing coming any more.
func calm() -> void:
	if _green_left <= 0.0:
		_change(Look.OFF)


func clear() -> void:
	_green_left = 0.0
	look = Look.OFF


func _change(to: Look) -> void:
	if to == look:
		return
	if to == Look.YELLOW:
		_clock = 0.0
	_pop = 1.35
	look = to


func _process(dt: float) -> void:
	_clock += dt * lerpf(1.0, 2.2, _progress) # Blinks faster as it gets closer.
	_pop = lerpf(_pop, 1.0, 1.0 - exp(-14.0 * dt))
	_green_left = maxf(0.0, _green_left - dt)
	queue_redraw()


func _draw() -> void:
	if look == Look.OFF:
		return
	var color := Palette.YELLOW
	var fade := 1.0
	match look:
		Look.YELLOW:
			fade = 1.0 if fmod(_clock, 0.36) < 0.22 else 0.22
		Look.RED:
			color = Palette.RED
		Look.GREEN:
			color = Palette.LIME
			fade = clampf(_green_left / 0.2, 0.0, 1.0)
	var at := Vector2(size.x * 0.5, size.y * 0.27)
	var big := lerpf(46.0, 104.0, _progress * _progress) * _pop
	if look != Look.YELLOW:
		big = 118.0 * _pop
	var tri := PackedVector2Array([Vector2(0, -1.1), Vector2(1.12, 0.84), Vector2(-1.12, 0.84)])
	_rounded(tri, at, big, big * 0.36, Color(Palette.INK, fade))
	_rounded(tri, at, big, big * 0.16, Color(color, fade))
	# The exclamation mark.
	var ink := Color(Palette.INK if look == Look.YELLOW else Palette.WHITE, fade)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-0.17, -0.5) * big, at + Vector2(0.17, -0.5) * big,
		at + Vector2(0.09, 0.27) * big, at + Vector2(-0.09, 0.27) * big]), ink)
	draw_circle(at + Vector2(0, -0.5) * big, 0.17 * big, ink)
	draw_circle(at + Vector2(0, 0.55) * big, 0.15 * big, ink)


## A triangle with soft corners.
func _rounded(shape: PackedVector2Array, at: Vector2, big: float, soft: float, color: Color) -> void:
	var points := PackedVector2Array()
	for p in shape:
		for i in 12:
			points.append(at + p * big * 0.86 + Vector2.from_angle(TAU * i / 12.0) * soft)
	draw_colored_polygon(Geometry2D.convex_hull(points).slice(1), color)
