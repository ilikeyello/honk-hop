class_name Blocks
extends RefCounted
## Tiny mesh painter for things that aren't Blender models: road, effects, sky.
## Everything is a box or a cube on a grid, like the rest of the game.
## Add shapes with a colour, then call build().

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


## One flat face. `outward` is any vector pointing to the visible side.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, outward: Vector3) -> void:
	_tri(a, b, c, color, outward)
	_tri(a, c, d, color, outward)


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3) -> void:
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


## Box centred on `at`.
func box(at: Vector3, size: Vector3, color: Color) -> Blocks:
	var h := size * 0.5
	for axis in 3:
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		var w := Vector3.ZERO
		w[axis] = h[axis]
		u[(axis + 1) % 3] = h[(axis + 1) % 3]
		v[(axis + 2) % 3] = h[(axis + 2) % 3]
		for s: float in [-1.0, 1.0]:
			var o := at + w * s
			quad(o - u - v, o + u - v, o + u + v, o - u + v, color, w * s)
	return self


## Cubes on a grid. `cells` is { Vector3i: Color }. Hidden sides are left out.
func cubes(cells: Dictionary, step := Models.VOXEL, at := Vector3.ZERO) -> Blocks:
	for cell: Vector3i in cells:
		for axis in 3:
			for s: int in [-1, 1]:
				var next := cell
				next[axis] += s
				if cells.has(next):
					continue
				var w := Vector3.ZERO
				var u := Vector3.ZERO
				var v := Vector3.ZERO
				w[axis] = 0.5 * s
				u[(axis + 1) % 3] = 0.5
				v[(axis + 2) % 3] = 0.5
				var o := Vector3(cell) + w
				quad(at + (o - u - v) * step, at + (o + u - v) * step, at + (o + u + v) * step, at + (o - u + v) * step, cells[cell], w)
	return self


## A ball made of cubes. `size` = how many cubes wide, high and long.
static func blob(size: Vector3i, color: Color) -> Dictionary:
	var cells := {}
	var r := Vector3(size) * 0.5
	var half := size - Vector3i((Vector3(size) * 0.5).ceil())
	for x in size.x:
		for y in size.y:
			for z in size.z:
				if ((Vector3(x, y, z) + Vector3.ONE * 0.5 - r) / r).length() <= 1.02:
					cells[Vector3i(x, y, z) - half] = color
	return cells


## A flat ring of squares, 1 m in radius, two colours taking turns.
## Lies on the ground, or stands up facing the camera.
func ring(color_a: Color, color_b: Color, standing: bool) -> Blocks:
	const N := 9
	for x in range(-N, N + 1):
		for y in range(-N, N + 1):
			var r := Vector2(x, y).length()
			if r > N + 0.3 or r < N - 1.2:
				continue
			var a := Vector3(x - 0.5, 0, y - 0.5) / N
			var u := Vector3(1.0 / N, 0, 0)
			var v := Vector3(0, 0, 1.0 / N)
			var out := Vector3.UP
			if standing:
				a = Vector3(a.x, a.z, 0)
				v = Vector3(0, 1.0 / N, 0)
				out = Vector3.BACK
			quad(a, a + u, a + u + v, a + v, color_a if int((absi(x) + absi(y)) / 3.0) % 2 == 0 else color_b, out)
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
