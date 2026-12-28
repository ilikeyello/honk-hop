class_name LowPoly
extends RefCounted
## Tiny mesh painter. Add chunky shapes with a colour, then call build().
## Every triangle gets its own flat normal, so the whole game shares one look.

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


## One triangle. `outward` is any vector pointing to the visible side.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	if n.dot(outward) < 0.0:
		n = -n
		var swap := b
		b = c
		c = swap
	# Godot treats clockwise triangles as front faces.
	_verts.append_array([a, c, b])
	_normals.append_array([n, n, n])
	_colors.append_array([color, color, color])


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, outward: Vector3) -> void:
	tri(a, b, c, color, outward)
	tri(a, c, d, color, outward)


## Box centred on `at`. `taper` shrinks the top face (1 = straight sides).
func box(at: Vector3, size: Vector3, color: Color, taper := Vector2.ONE, turn := Basis.IDENTITY) -> LowPoly:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for y: float in [-1.0, 1.0]:
		var k := taper if y > 0.0 else Vector2.ONE
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(at + turn * Vector3(s.x * h.x * k.x, y * h.y, s.y * h.z * k.y))
	for f: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		var mid: Vector3 = (p[f[0]] + p[f[1]] + p[f[2]] + p[f[3]]) * 0.25
		quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], color, mid - at)
	return self


## Cylinder / cone along local Y, centred on `at`.
func tube(at: Vector3, r_bottom: float, r_top: float, height: float, sides: int, color: Color, turn := Basis.IDENTITY) -> LowPoly:
	var up := turn * Vector3(0, height * 0.5, 0)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var da := turn * Vector3(cos(a), 0, sin(a))
		var db := turn * Vector3(cos(b), 0, sin(b))
		quad(at - up + da * r_bottom, at - up + db * r_bottom, at + up + db * r_top, at + up + da * r_top, color, da + db + up.normalized() * 0.001)
		tri(at - up, at - up + da * r_bottom, at - up + db * r_bottom, color, -up)
		tri(at + up, at + up + da * r_top, at + up + db * r_top, color, up)
	return self


## Faceted ball. Give `color_b` to make beach-ball stripes.
func ball(at: Vector3, radius: Vector3, color: Color, sides := 8, rings := 5, color_b := Color.TRANSPARENT) -> LowPoly:
	for i in sides:
		var col := color_b if (color_b.a > 0.0 and i % 2 == 1) else color
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		for j in rings:
			var t0 := PI * j / rings
			var t1 := PI * (j + 1) / rings
			var p0 := at + radius * Vector3(sin(t0) * cos(a), cos(t0), sin(t0) * sin(a))
			var p1 := at + radius * Vector3(sin(t0) * cos(b), cos(t0), sin(t0) * sin(b))
			var p2 := at + radius * Vector3(sin(t1) * cos(b), cos(t1), sin(t1) * sin(b))
			var p3 := at + radius * Vector3(sin(t1) * cos(a), cos(t1), sin(t1) * sin(a))
			var out := (p0 + p1 + p2 + p3) * 0.25 - at
			tri(p0, p1, p2, col, out)
			tri(p0, p2, p3, col, out)
	return self


## Chunky five-point star facing +Z / -Z.
func star(radius: float, depth: float, color: Color) -> LowPoly:
	for i in 10:
		var ra := radius if i % 2 == 0 else radius * 0.5
		var rb := radius if i % 2 == 1 else radius * 0.5
		var a := Vector3(sin(TAU * i / 10.0), cos(TAU * i / 10.0), 0) * ra
		var b := Vector3(sin(TAU * (i + 1) / 10.0), cos(TAU * (i + 1) / 10.0), 0) * rb
		tri(Vector3(0, 0, depth), a, b, color, Vector3.BACK)
		tri(Vector3(0, 0, -depth), a, b, color, Vector3.FORWARD)
	return self


func build(material: Material = null) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material if material else Palette.flat())
	return mesh


## Shortcut: build and wrap in a MeshInstance3D.
func node(material: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = build(material)
	return mi
