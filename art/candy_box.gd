class_name CandyBox
extends StyleBox
## The look of every button: dark outline, thick bottom edge and a shiny top.
## `rim` adds a cream ring around it, for the really important ones.

var color := Color.WHITE
var radius := 22
var rim := 0.0
var down := false ## Pressed in.
var circle := false ## Always a true circle in the middle, whatever shape the button gets.


static func make(new_color: Color, padding: float, new_rim := 0.0, pressed := false, round_by := 22) -> CandyBox:
	var box := CandyBox.new()
	box.color = new_color
	box.rim = new_rim
	box.down = pressed
	box.radius = round_by
	box.set_content_margin_all(padding + new_rim)
	# The face sits above the thick bottom edge, so the words do too.
	box.content_margin_top += 1.0 if pressed else -2.0
	box.content_margin_bottom += 1.0 if pressed else 4.0
	return box


func _draw(canvas: RID, rect: Rect2) -> void:
	if circle:
		var wide := minf(rect.size.x, rect.size.y)
		rect = Rect2(rect.get_center() - Vector2.ONE * wide * 0.5, Vector2.ONE * wide)
	var r := 999.0 if circle else float(radius) + rim
	_slab(canvas, rect, Palette.INK, r)
	rect = rect.grow(-4.0)
	r -= 4.0
	if rim > 0.0:
		_slab(canvas, rect, Palette.CREAM.darkened(0.16), r)
		_slab(canvas, rect.grow_individual(0, 0, 0, -3), Palette.CREAM, r)
		rect = rect.grow(-rim)
		r -= rim
		_slab(canvas, rect, Palette.INK, r)
		rect = rect.grow(-3.0)
		r -= 3.0
	var edge := 2.0 if down else minf(7.0, rect.size.y * 0.12)
	_slab(canvas, rect, color.darkened(0.32), r)
	var face := Rect2(rect.position + Vector2(0, 3.0 if down else 0.0), rect.size - Vector2(0, edge + (3.0 if down else 0.0)))
	_slab(canvas, face, color, r)
	if circle: # A small glint that stays well inside the circle.
		var glint := Vector2(face.size.x * 0.56, face.size.y * 0.24)
		_slab(canvas, Rect2(face.position + Vector2((face.size.x - glint.x) * 0.5, face.size.y * 0.07), glint), color.lightened(0.25), 999.0)
		return
	var shine := Rect2(face.position + Vector2(5, 4), Vector2(face.size.x - 10, face.size.y * 0.42))
	_slab(canvas, shine, color.lightened(0.2), maxf(r - 5.0, 4.0))


func _slab(canvas: RID, rect: Rect2, fill: Color, r: float) -> void:
	var flat := StyleBoxFlat.new()
	flat.bg_color = fill
	flat.set_corner_radius_all(int(clampf(r, 2.0, minf(rect.size.x, rect.size.y) * 0.5)))
	flat.draw(canvas, rect)
