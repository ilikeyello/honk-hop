extends SceneTree
## Takes the little pictures for the garage: art/icons/<id>.png
##   godot --path . --rendering-method gl_compatibility --script tools/make_icons.gd

func _initialize() -> void:
	var photo := SubViewport.new()
	photo.size = Vector2i(176, 176)
	photo.own_world_3d = true
	photo.transparent_bg = true
	photo.msaa_3d = Viewport.MSAA_8X
	photo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(photo)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("f1ecff")
	world.environment.ambient_light_energy = 0.8
	photo.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 150, 0)
	sun.light_energy = 0.3
	photo.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 24
	photo.add_child(camera)
	await process_frame
	var only := OS.get_cmdline_user_args()
	var goodies := Items.MODELS.duplicate()
	goodies.append("coin")
	for id: String in Catalog.all_ids() + ["toolbox"] + Array(goodies):
		if not only.is_empty() and not only.has(id):
			continue
		var item := Catalog.find(id)
		var look := Catalog.look("car_formula", "wheel_classic", "red", "driver_rookie")
		var thing: Node3D
		var eye := Vector3(-4.6, 4.4, -7.3) # Things face -Z.
		var at := Vector3(0, 0.5, 0)
		match item.get("kind", ""):
			"body":
				look.car = id
				thing = Models.car(look)
				if id in ["car_icecream", "car_monster"]:
					at.y = 1.1
					eye *= 1.12
			"paint":
				look.Paint = item.Paint
				look.Trim = item.Trim
				thing = Models.car(look)
			"wheels":
				thing = Node3D.new()
				var tyre: MeshInstance3D
				tyre = MeshInstance3D.new()
				tyre.mesh = Models.mesh(id + "_big") # More voxels to look at.
				tyre.rotation.y = PI * 0.5
				thing.add_child(tyre)
				at = Vector3.ZERO
				eye = Vector3(-1.8, 1.2, -3.0)
			"driver", "style":
				look.driver = item.get("driver", id)
				look.style = id if item.kind == "style" else ""
				thing = Models.driver(look, true)
				for part: String in ["Happy", "Sad"]:
					thing.get_node(part).visible = part == "Happy"
				at = Vector3(0, 2.45, 0)
				eye = Vector3(-2.4, 3.6, -7.9)
			_ when id == "toolbox":
				thing = Models.make("toolbox")
				at = Vector3(0, 1.1, 0)
				eye = Vector3(-4.5, 4.6, -8.6)
			_:
				thing = Node3D.new()
				var goody := Models.make(id)
				thing.add_child(goody)
				goody.rotation.y = 0.0 if id in ["glove", "hook"] else PI # Seen from the front.
				if id == "rocket":
					goody.rotation = Vector3(0, -PI * 0.5, 0)
				at = _middle(goody)
				eye = at + Vector3(-1.5, 1.7, -4.0).normalized() * _size(goody) * 2.6
		photo.add_child(thing)
		camera.look_at_from_position(eye, at, Vector3.UP)
		for i in 3:
			await process_frame
		photo.get_texture().get_image().save_png("res://art/icons/%s.png" % id)
		thing.queue_free()
		await process_frame
	quit()


func _bounds(thing: Node3D) -> AABB:
	var all := AABB()
	for mi: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		var box := thing.transform * (mi.transform * mi.mesh.get_aabb())
		all = box if all.size == Vector3.ZERO else all.merge(box)
	return all


func _middle(thing: Node3D) -> Vector3:
	return _bounds(thing).get_center()


func _size(thing: Node3D) -> float:
	return _bounds(thing).size.length()
