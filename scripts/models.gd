class_name Models
## Loads the Blender models and paints them with the shared palette.
## Materials are matched by NAME ("Paint", "Trim", "Tyre"...), so any new car or
## driver works with every colour scheme.
##
## Each part is baked into one mesh with flat colours, which is cheap on phones.

const FOLDER := "res://art/models/%s.glb"
## Size of one voxel in metres. It is the same for EVERYTHING in the game: cars,
## people, houses. (In Blender one voxel is one whole unit.)
const VOXEL := 0.2

static var _baked := {}


## `colors` swaps colours, e.g. { "Paint": Color.RED }.
static func make(model: String, colors := {}) -> Node3D:
	var node: Node3D = load(FOLDER % model).instantiate()
	for part: Node3D in node.find_children("*", "Node3D", true, false):
		part.position *= VOXEL
		part.owner = null
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var key := [model, mi.name, _paint_key(colors)]
		if not _baked.has(key):
			_baked[key] = _bake([[mi.mesh, Transform3D.IDENTITY]], colors)
		mi.mesh = _baked[key]
	return node


## A racer's car: body, paint and wheels. `look` comes from Catalog.look().
static func car(look: Dictionary) -> Node3D:
	var node := make(look.car, look)
	if look.wheels != "wheel_classic":
		for part: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
			(node.get_node(part) as MeshInstance3D).mesh = mesh(look.wheels + ("_big" if look.car == "car_monster" else ""))
	return node


## How many voxels above the chin a crown sits: [standing, in the car].
const HAT_TOPS := { "driver_rookie": [9, 2], "driver_chef": [11, 3], "driver_viking": [10, 2], "driver_froggy": [10, 3], "driver_robo": [8, 2], "driver_astro": [9, 2] }


## A driver in their style. `standing` = out of the car, with arms and legs.
## In the car you see a 2-voxel helmet, or the whole head with the debug switch.
static func driver(look: Dictionary, standing := false) -> Node3D:
	var style := Catalog.find(look.style)
	var whole := standing or Tuning.on("big_heads")
	var node := make(look.driver.replace("driver_", "stand_") if whole else look.driver, style.get("colors", {}))
	if whole and not standing:
		for part: String in ["ArmL", "ArmR", "LegL", "LegR", "Sad", "Torso"]:
			node.get_node(part).free()
		var head: Node3D = node.get_node("Head")
		var smile: Node3D = node.get_node("Happy")
		smile.reparent(head, false)
		smile.position = Vector3.ZERO
		head.position = Vector3.ZERO
		var body := Node3D.new()
		body.name = "Torso"
		node.add_child(body)
	for extra: String in style.get("extras", []):
		if extra == "cape" and whole and not standing:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh("extra_" + extra + ("" if whole else "_mini"))
		mi.scale = Vector3.ONE * 1.03 # Never exactly inside another block.
		node.get_node("Torso" if extra == "cape" else "Head").add_child(mi)
		if extra == "crown":
			mi.position.y = HAT_TOPS[look.driver][0 if whole else 1] * VOXEL
		elif extra == "cape" and standing and look.driver == "driver_astro":
			mi.position.z = 2.0 * VOXEL # Room for the backpack.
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
					verts.append(where * v[i] * VOXEL)
					normals.append(where.basis * n[i])
					paint.append(color)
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
