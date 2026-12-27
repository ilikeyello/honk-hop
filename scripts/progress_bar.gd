class_name RaceProgress
extends Control
## The bar on the right: everybody climbs from the start to the flag.

var spots: Array[float] = []   ## 0..1 for each racer. 0 is you.
var colors: Array[Color] = []


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	var x := size.x * 0.5
	var top := 34.0
	var bottom := size.y - 16.0
	draw_line(Vector2(x, top - 6.0), Vector2(x, bottom + 6.0), Palette.INK, 22.0)
	draw_line(Vector2(x, top), Vector2(x, bottom), Palette.CREAM, 10.0)
	if spots.is_empty():
		return
	draw_line(Vector2(x, lerpf(bottom, top, spots[0])), Vector2(x, bottom), Palette.GLOW, 10.0)
	for i in 8: # Little checkered finish flag.
		draw_rect(Rect2(x - 20.0 + (i % 4) * 10.0, 4.0 + int(i / 4.0) * 10.0, 10.0, 10.0), Palette.WHITE if (i + int(i / 4.0)) % 2 == 0 else Palette.INK)
	for i in range(spots.size() - 1, -1, -1): # You are drawn last, on top.
		var at := Vector2(x, lerpf(bottom, top, spots[i]))
		var r := 17.0 if i == 0 else 11.0
		draw_circle(at, r + 4.0, Palette.WHITE if i == 0 else Palette.INK)
		draw_circle(at, r, colors[i])
