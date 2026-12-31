class_name WorldLook
extends Node3D
## Sky, sun and fog. The only lighting in the game, so everything matches.

func _ready() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Palette.SKY_TOP
	sky_mat.sky_horizon_color = Palette.SKY_LOW
	sky_mat.ground_horizon_color = Palette.SKY_LOW
	sky_mat.ground_bottom_color = Palette.LOT
	sky_mat.sun_angle_max = 16.0
	sky_mat.sky_curve = 0.22
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("efe6ee")
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Palette.HAZE
	env.fog_density = 0.7
	env.fog_depth_begin = 60.0
	env.fog_depth_end = 330.0
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_color = Palette.SUN
	sun.light_energy = 0.9 # Only for the few things without toon.gdshader.
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.9
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

	# The browser version draws light differently: these numbers match the look
	# of the real thing. It also draws the 3D a bit smaller, to stay smooth.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		env.ambient_light_energy = 0.75
		sun.light_energy = 0.18
	if OS.has_feature("web"):
		_fit_sharpness()
		get_viewport().size_changed.connect(_fit_sharpness)


func _fit_sharpness() -> void:
	get_viewport().scaling_3d_scale = clampf(1500.0 / maxf(DisplayServer.window_get_size().y, 1.0), 0.5, 1.0)
