class_name Models
## Loads the Blender models and paints them with the shared palette.
## Materials are matched by NAME ("Paint", "Trim", "Tyre"...), so any new car or
## driver works with every colour scheme.
##
## Each part is baked into one mesh with painted corners plus a soft dark-to-light
## fade from the ground up. That keeps the look consistent and is cheap on phones.

const FOLDER := "res://art/models/%s.glb"

static var _baked := {}


## `colors` swaps colours, e.g. { "Paint": Color.RED }.
static func make(model: String, colors := {}) -> Node3D:
	var node: Node3D = load(FOLDER % model).instantiate()
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var key := [model, mi.name, _paint_key(colors)]
		if not _baked.has(key):
			_baked[key] = _bake([[mi.mesh, Transform3D.IDENTITY]], colors)
		mi.mesh = _baked[key]
	return node


## A racer's car: body, paint and wheels. `look` comes from Catalog.look().
static func car(look: Dictionary) -> Node3D:
	var node := make(look.car, look)
	if look.wheels == "wheel_classic":
		return node
	for part: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var old: MeshInstance3D = node.get_node(part)
		var size := old.mesh.get_aabb().size
		var tyre := MeshInstance3D.new()
		tyre.mesh = mesh(look.wheels)
		tyre.scale = Vector3(size.x / 0.5, size.y / 0.8, size.z / 0.8) # Same size as the normal ones.
		old.mesh = null
		old.add_child(tyre)
	return node


## Where a crown sits, measured from the chin.
const HEAD_TOPS := { "driver_rookie": 0.82, "driver_chef": 1.24, "driver_viking": 0.95, "driver_froggy": 0.86, "driver_robo": 0.72, "driver_astro": 0.86 }


## A driver in their style. `standing` = out of the car, with arms and legs.
static func driver(look: Dictionary, standing := false) -> Node3D:
	var style := Catalog.find(look.style)
	var node := make(look.driver.replace("driver_", "stand_") if standing else look.driver, style.get("colors", {}))
	for extra: String in style.get("extras", []):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh("extra_" + extra)
		node.get_node("Torso" if extra == "cape" else "Head").add_child(mi)
		if extra == "crown":
			mi.position.y = HEAD_TOPS[look.driver]
		elif extra == "cape" and standing:
			mi.position.y = 0.15
	return node


## The whole model as one mesh, for scenery that gets copied many times.
static func mesh(model: String, colors := {}) -> ArrayMesh:
	var key := [model, "", _paint_key(colors)]
	if not _baked.has(key):
		var node: Node3D = load(FOLDER % model).instantiate()
		var parts := []
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			parts.append([mi.mesh, mi.transform])
		_baked[key] = _bake(parts, colors)
		node.free()
	return _baked[key]


static func _paint_key(colors: Dictionary) -> String:
	var key := ""
	for slot: String in colors:
		if colors[slot] is Color:
			key += slot + (colors[slot] as Color).to_html()
	return key


static func _bake(parts: Array, colors: Dictionary) -> ArrayMesh:
	var low := INF
	var high := -INF
	for part: Array in parts:
		var box: AABB = part[1] * (part[0] as Mesh).get_aabb()
		low = minf(low, box.position.y)
		high = maxf(high, box.end.y)
	if low < -3.0: # Buildings reach underground.
		low = 0.0
	var fade := clampf(high - low, 0.3, 4.0)

	var out := ArrayMesh.new()
	for glowing: bool in [false, true]:
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var paint := PackedColorArray()
		for part: Array in parts:
			var source: Mesh = part[0]
			var where: Transform3D = part[1]
			for s in source.get_surface_count():
				var slot := source.surface_get_material(s).resource_name
				if (slot == "Glow") != glowing:
					continue
				var color: Color = colors.get(slot, Palette.BLENDER[slot])
				var arrays := source.surface_get_arrays(s)
				var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for i in index:
					var at := where * v[i]
					verts.append(at)
					normals.append(where.basis * n[i])
					paint.append(color if glowing else color.darkened(0.2 * (1.0 - clampf((at.y - low) / fade, 0.0, 1.0))))
		if verts.is_empty():
			continue
		var built := []
		built.resize(Mesh.ARRAY_MAX)
		built[Mesh.ARRAY_VERTEX] = verts
		built[Mesh.ARRAY_NORMAL] = normals
		built[Mesh.ARRAY_COLOR] = paint
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, built)
		out.surface_set_material(out.get_surface_count() - 1, Palette.bright() if glowing else Palette.flat())
	return out
