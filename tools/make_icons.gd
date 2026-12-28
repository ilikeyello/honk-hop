extends SceneTree
## Takes the little pictures for the garage: art/icons/<id>.png
##   godot --path . --rendering-method gl_compatibility --script tools/make_icons.gd

func _initialize() -> void:
	var photo := SubViewport.new()
	photo.size = Vector2i(224, 224)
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
	for id: String in Catalog.all_ids() + ["toolbox", "coin", "ui_gift", "ui_trophy", "ui_house", "ui_gear", "ui_friends", "ui_coins", "ui_bag", "ui_chest", "ui_noads"] + Array(Items.MODELS):
		if not only.is_empty() and not only.has(id):
			continue
		var item := Catalog.find(id)
		var look := Catalog.look("car_formula", "wheel_classic", "red", "driver_rookie")
		var thing: Node3D
		var eye := Vector3(-3.7, 3.0, -7.4) # Things face -Z.
		var at := Vector3(0, 0.66, 0)
		match item.get("kind", ""):
			"body":
				look.car = id
				thing = Models.car(look)
				at.y = 0.82
				eye *= 1.02
			"paint":
				look.Paint = item.Paint
				look.Trim = item.Trim
				thing = Models.car(look)
			"wheels":
				thing = Node3D.new()
				var tyre: MeshInstance3D
				if id == "wheel_classic":
					tyre = Models.make("car_formula").get_node("WheelRL").duplicate()
					tyre.position = Vector3.ZERO
				else:
					tyre = MeshInstance3D.new()
					tyre.mesh = Models.mesh(id)
				tyre.rotation.y = PI * 0.5
				thing.add_child(tyre)
				at = Vector3.ZERO
				eye = Vector3(-1.2, 0.75, -2.6)
			"driver", "style":
				look.driver = item.get("driver", id)
				look.style = id if item.kind == "style" else ""
				thing = Models.driver(look, true)
				for part: String in ["Happy", "Sad"]:
					thing.get_node(part).visible = part == "Happy"
				at = Vector3(0, 1.22, 0)
				eye = Vector3(-1.3, 1.8, -5.0)
			_ when id != "toolbox": # Power-ups and the coin.
				thing = Node3D.new()
				var goody := Models.make(id)
				thing.add_child(goody)
				goody.rotation.y = -PI * 0.5 if id == "rocket" else 0.0 if id in ["glove", "hook", "ui_friends"] else PI
				var box := AABB()
				for mi: MeshInstance3D in goody.find_children("*", "MeshInstance3D", true, false):
					box = goody.transform * mi.transform * mi.mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(goody.transform * mi.transform * mi.mesh.get_aabb())
				at = box.get_center()
				eye = at + Vector3(-1.4, 1.3, -4.0).normalized() * box.size.length() * 2.5
			_:
				thing = Models.make("toolbox")
				at = Vector3(0, 0.62, 0)
				eye = Vector3(-2.8, 2.7, -5.8)
		photo.add_child(thing)
		camera.look_at_from_position(eye, at, Vector3.UP)
		for i in 3:
			await process_frame
		photo.get_texture().get_image().save_png("res://art/icons/%s.png" % id)
		thing.queue_free()
		await process_frame
	quit()
