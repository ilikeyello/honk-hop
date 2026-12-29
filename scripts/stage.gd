class_name Stage
extends Node3D
## A little town square, far away from the road. The start page shows your
## driver next to the car here, the Mystery Toolbox opens here, and every race
## ends here on the podium.
## The front (where the camera is) is +Z.

const PODIUM_TOPS: Array[Vector3] = [Vector3(0, 1.27, 0), Vector3(-1.32, 0.89, 0), Vector3(1.32, 0.59, 0)]
const LOSERS: Array[Vector3] = [Vector3(2.2, 0, 1.75), Vector3(-2.2, 0, 1.85), Vector3(3.15, 0, 1.2)]
const GARAGE := Vector3(0, 0, -4.0) ## Where your car is parked on the start page.

var _home := Node3D.new()
var _ending := Node3D.new()
var _shop := Node3D.new()
var _jail := Jail.new()
var _toolbox: Node3D
var _box := 0 # Which toolbox is on show.
var _prize: Node3D
var _rays: Node3D
var _opening: Tween
var _wearing := {}
var _my_car: Node3D
var _me: Person
var _people: Array[Person] = []
var _cars: Array[Node3D] = []
var _arrow: Node3D
var _cloud: Node3D
var _rain: Array[Node3D] = []
var _spotlight := Vector3.ZERO # Where you stand in the podium scene.
var _arrow_height := 2.45
var _time := 0.0
var _low := 0.0


func _ready() -> void:
	_build_square()
	add_child(_home)
	_me = _person(_home)
	add_child(_ending)
	_build_podium()
	add_child(_shop)
	_build_shop()
	_jail.position = Vector3(0, 0, 700) # Away from the square.
	add_child(_jail)


## Start page: you, standing next to your car.
func show_home(look: Dictionary) -> void:
	_show_only(_home)
	if look == _wearing:
		return
	_wearing = look
	if _my_car:
		_my_car.queue_free()
	_my_car = _park(look, _home, GARAGE + Vector3(-0.5, 0, -0.1), 0.62)
	_me.dress(look, Person.Mood.IDLE)
	_me.position = GARAGE + Vector3(1.05, 0, 1.25)
	_me.rotation.y = PI + 0.12


func _show_only(part: Node3D) -> void:
	visible = true
	for scene: Node3D in [_home, _shop, _ending, _jail]:
		scene.visible = scene == part


# --- Mystery Toolbox --------------------------------------------------------------

## The closed toolbox, waiting. `box` = which one, see Toolboxes.ALL.
func show_shop(box := _box) -> void:
	_show_only(_shop)
	if box != _box or _toolbox == null:
		_box = box
		if _toolbox:
			_toolbox.queue_free()
		_toolbox = Models.make("toolbox", { "Red": Toolboxes.ALL[box].color, "Yellow": Toolboxes.ALL[box].mark })
		_shop.add_child(_toolbox)
	if _opening:
		_opening.kill()
	if _prize:
		_prize.queue_free()
		_prize = null
	_rays.visible = false
	_toolbox.position = GARAGE
	_toolbox.rotation = Vector3(0, PI + 0.35, 0)
	_toolbox.scale = Vector3.ONE
	_toolbox.get_node("Lid").rotation = Vector3.ZERO
	var hop := create_tween().bind_node(_toolbox)
	hop.tween_property(_toolbox, "scale", Vector3.ONE, 0.4).from(Vector3(1.2, 0.7, 1.2)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Shake, shake, shake... pop! `sound` gets the name of each sound, `done` runs
## when the prize is up.
func open_toolbox(item: Dictionary, sound: Callable, done: Callable) -> void:
	show_shop()
	var rank: int = item.size if item.has("coins") else item.rarity
	var color: Color = Palette.YELLOW if item.has("coins") else Catalog.RARITY_COLORS[rank]
	_prize = _make_prize(item)
	_prize.visible = false
	_shop.add_child(_prize)
	for ray: MeshInstance3D in _rays.get_children():
		(ray.material_override as StandardMaterial3D).albedo_color = Color(color.lightened(0.25), 0.5)
	var lid: Node3D = _toolbox.get_node("Lid")
	_opening = create_tween()
	for i in 3 + rank: # Rarer = it struggles longer.
		var wild: float = 0.05 + 0.03 * i
		_opening.tween_callback(sound.bind(&"tick", 0.8 + 0.12 * i))
		for turn: float in [wild, -wild, 0.0]:
			_opening.tween_property(_toolbox, "rotation:z", turn, 0.055)
		_opening.parallel().tween_property(_toolbox, "position:y", 0.05 + 0.04 * i, 0.055)
		_opening.tween_property(_toolbox, "position:y", 0.0, 0.07)
		_opening.tween_interval(0.13)
	_opening.tween_property(_toolbox, "scale", Vector3(1.15, 0.72, 1.15), 0.16).set_ease(Tween.EASE_OUT)
	_opening.tween_callback(func() -> void:
		sound.call(&"boing", 1.0)
		sound.call([&"pickup", &"perfect", &"perfect", &"fanfare"][rank], 1.0)
		_prize.visible = true
		_prize.position = GARAGE + Vector3(0, 0.6, 0)
		_prize.scale = Vector3.ONE * 0.15
		_rays.visible = true
		_rays.scale = Vector3.ONE * 0.1)
	_opening.tween_property(_toolbox, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_opening.parallel().tween_property(lid, "rotation:x", 1.95, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_opening.parallel().tween_property(_prize, "position", GARAGE + Vector3(0, 1.55, 0.2), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_opening.parallel().tween_property(_prize, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_opening.parallel().tween_property(_rays, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_opening.tween_callback(done)


## What floats out of the box, turning around slowly.
func _make_prize(item: Dictionary) -> Node3D:
	var holder := Node3D.new()
	if item.has("coins"): # A heap of coins. More coins = bigger heap.
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for layer in 2 + item.size:
			var around: int = [1, 5, 9, 12][1 + item.size - layer]
			for i in around:
				var coin := MeshInstance3D.new()
				coin.mesh = Models.mesh("coin")
				var out: float = [0.0, 0.42, 0.75, 1.05][1 + item.size - layer]
				coin.position = Vector3(cos(TAU * i / around) * out, 0.2 + layer * 0.3, sin(TAU * i / around) * out)
				coin.rotation = Vector3(rng.randf_range(-1.2, -0.5), TAU * rng.randf(), 0)
				coin.scale = Vector3.ONE * 1.15
				holder.add_child(coin)
		return holder
	var look := SaveData.look_with(item)
	match item.kind:
		"body", "paint":
			var car := Models.car(look)
			car.scale = Vector3.ONE * 0.62
			holder.add_child(car)
		"wheels":
			var tyre := MeshInstance3D.new()
			tyre.mesh = Models.mesh(item.id)
			tyre.scale = Vector3.ONE * 1.7
			tyre.position.y = 0.7
			tyre.rotation.y = PI * 0.5
			holder.add_child(tyre)
		_:
			var somebody := _person(holder)
			somebody.dress(look, Person.Mood.CHEER)
			somebody.energy = 0.3
	return holder


## The ending. `looks` = everyone in finishing order, `mine` = your spot in it.
func show_podium(looks: Array[Dictionary], mine: int) -> void:
	_show_only(_ending)
	_time = 0.0
	for car in _cars:
		car.queue_free()
	_cars.clear()
	for i in _people.size():
		_people[i].visible = i < looks.size()
		if i >= looks.size():
			continue
		var winner := i < 3
		_people[i].dress(looks[i], Person.Mood.CHEER if winner else Person.Mood.SAD)
		_people[i].energy = [1.0, 0.7, 0.5][i] if winner else 1.0
		_people[i].position = PODIUM_TOPS[i] if winner else LOSERS[i - 3]
		_people[i].rotation.y = PI + (0.0 if winner else [-0.25, 0.3, -0.35][i - 3])
		# Winners' cars on the platform, the others parked in the row behind.
		var spot := Vector3([0.0, -2.75, 2.75][i], 1.15, -4.3) if winner else Vector3([2.75, 0.0, -2.75][i - 3], 2.7, -8.2)
		_cars.append(_park(looks[i], _ending, spot, [0.0, 0.4, -0.4][i] if winner else [-0.3, 0.0, 0.3][i - 3]))
	_spotlight = _people[mine].position
	_arrow_height = 3.2 if mine > 2 and mine == looks.size() - 1 else 2.45 # Over the rain cloud.
	_arrow.position = _spotlight
	_cloud.visible = looks.size() > 3
	if _cloud.visible: # Bad luck follows whoever came last.
		_cloud.position = _people[looks.size() - 1].position + Vector3(0, 2.5, 0)


## Points the camera. `garage` = leave more room for the buttons at the bottom.
func film_home(camera: ChaseCamera, garage: bool, clock: float, dt: float) -> void:
	_low = lerpf(_low, 1.0 if garage else 0.0, 1.0 - exp(-7.0 * dt))
	var turn := sin(clock * 0.35) * 0.16
	var middle := GARAGE + Vector3(lerpf(0.0, 0.05, _low), lerpf(0.6, -1.95, _low), 0.3)
	var away := lerpf(9.1, 9.4, _low)
	camera.film(global_transform * (GARAGE + Vector3(sin(turn) * away, lerpf(2.0, 2.1, _low), cos(turn) * away)), global_transform * middle, 40.0)


func film_shop(camera: ChaseCamera, clock: float) -> void:
	var turn := sin(clock * 0.4) * 0.1
	camera.film(global_transform * (GARAGE + Vector3(sin(turn) * 7.6, 2.3, cos(turn) * 7.6)), global_transform * (GARAGE + Vector3(0, 0.35, 0)), 40.0)


## Starts close on you, then pulls back to show everybody.
func film_podium(camera: ChaseCamera, dt: float) -> void:
	_time += dt
	var k := smoothstep(1.3, 2.7, _time)
	var turn := sin(_time * 0.4) * 0.12 * k
	var near_eye := _spotlight + Vector3(0.35, 1.25, 3.5)
	var near_look := _spotlight + Vector3(0, 0.95, 0)
	var far_look := Vector3(0.35, 1.35, 0)
	var far_eye := far_look + Vector3(sin(turn) * 11.0, 4.0, cos(turn) * 11.0)
	camera.film(global_transform * near_eye.lerp(far_eye, k), global_transform * near_look.lerp(far_look, k), lerpf(38.0, 40.0, k))


## The end of an Escape run.
func show_jail(look: Dictionary, sound: Callable) -> void:
	_show_only(_jail)
	_jail.lock_up(look, sound)


func film_jail(camera: ChaseCamera) -> void:
	_jail.film(camera)


func party_spot() -> Vector3:
	return global_transform * Vector3(randf_range(-1.8, 1.8), 2.6, 0.4)


func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	if visible and _shop.visible and _prize:
		_prize.rotation.y = PI + 0.5 + sin(t * 1.1) * 0.7
		_rays.rotation.z = t * 0.5
	if not visible or not _ending.visible:
		return
	_arrow.position = _spotlight + Vector3(0, _arrow_height + absf(sin(t * 4.0)) * 0.22, 0)
	_arrow.rotation.y = t * 2.0
	_cloud.get_child(0).position.x = sin(t * 1.3) * 0.08
	for i in _rain.size():
		var fall := fmod(t * 1.6 + i * 0.37, 1.0)
		_rain[i].position.y = -0.25 - fall * 1.0


# --- Building ---------------------------------------------------------------------

func _person(parent: Node3D) -> Person:
	var p := Person.new()
	parent.add_child(p)
	return p


func _park(look: Dictionary, parent: Node3D, at: Vector3, turn: float) -> Node3D:
	var car := Models.car(look)
	car.position = at
	car.rotation.y = PI + turn
	parent.add_child(car)
	return car


func _build_square() -> void:
	var m := LowPoly.new()
	const TILE := 2.0
	for x in range(-20, 20):
		for z in range(-7, 12):
			var a := Vector3(x * TILE, 0, z * TILE)
			m.quad(a, a + Vector3(0, 0, TILE), a + Vector3(TILE, 0, TILE), a + Vector3(TILE, 0, 0), Palette.SIDEWALK if (x + z) % 2 == 0 else Palette.SIDEWALK_ALT, Vector3.UP)
	m.quad(Vector3(-300, -0.1, -300), Vector3(-300, -0.1, 300), Vector3(300, -0.1, 300), Vector3(300, -0.1, -300), Palette.LOT, Vector3.UP)
	add_child(m.node())
	# Houses all around the back, garage in the middle.
	var houses: Array = [["bld_office", -22.5, 2, 1], ["bld_shop", -12.0, 1, 0], ["bld_garage", 0.0, 2, 0], ["bld_brownstone", 10.8, 3, 2], ["bld_shop", 20.6, 5, 3]]
	for h: Array in houses:
		var house := Models.make(h[0], { "Wall": Track.WALLS[h[2]], "Awning": Track.AWNINGS[h[3]] })
		house.position = Vector3(h[1], 0, -13.5)
		add_child(house)
	for at: Vector3 in [Vector3(-6.4, 0, -9.0), Vector3(6.4, 0, -9.5), Vector3(-10.5, 0, -5.0), Vector3(10.5, 0, -4.0)]:
		var tree := Models.make("tree")
		tree.position = at
		add_child(tree)
	for i in 3:
		var tower := LowPoly.new().box(Vector3(0, 0.5, 0), Vector3.ONE, Palette.SKYLINE).node()
		tower.position = Vector3(-46.0 + i * 44.0, 0, -80.0 - (i % 2) * 14.0)
		tower.scale = Vector3(22, 36 + i * 9, 18)
		add_child(tower)


func _build_shop() -> void:
	_rays = Node3D.new()
	_rays.position = GARAGE + Vector3(0, 2.1, -1.6)
	_shop.add_child(_rays)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam := LowPoly.new()
	for i in 12:
		var a := Vector3(cos(TAU * i / 12.0 - 0.13), sin(TAU * i / 12.0 - 0.13), 0) * 3.6
		var b := Vector3(cos(TAU * i / 12.0 + 0.13), sin(TAU * i / 12.0 + 0.13), 0) * 3.6
		beam.tri(Vector3.ZERO, a, b, Palette.WHITE, Vector3.BACK)
	var node := beam.node()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rays.add_child(node)


func _build_podium() -> void:
	var podium := Models.make("podium")
	podium.rotation.y = PI
	_ending.add_child(podium)
	for i in 6:
		_people.append(_person(_ending))
	# Two wide steps for the cars, and a chequered banner over them.
	var m := LowPoly.new()
	m.box(Vector3(0, 0.575, -4.3), Vector3(9.4, 1.15, 3.9), Palette.PURPLE)
	m.box(Vector3(0, 1.11, -2.4), Vector3(9.5, 0.14, 0.16), Palette.YELLOW)
	m.box(Vector3(0, 1.35, -8.2), Vector3(9.4, 2.7, 3.9), Palette.PURPLE.darkened(0.15))
	m.box(Vector3(0, 2.66, -6.3), Vector3(9.5, 0.14, 0.16), Palette.YELLOW)
	for s: float in [-1.0, 1.0]:
		for i in 7:
			m.box(Vector3(s * 5.2, 0.6 + i * 1.2, -8.6), Vector3(0.5, 1.2, 0.5), Palette.RED if i % 2 == 0 else Palette.CREAM)
	for row in 2:
		for c in 16:
			m.box(Vector3(-5.2 + 0.65 * (c + 0.5), 7.4 + row * 0.65, -8.6), Vector3(0.65, 0.65, 0.3), Palette.WHITE if (row + c) % 2 == 0 else Palette.INK)
	_ending.add_child(m.node())

	_arrow = LowPoly.new().tube(Vector3.ZERO, 0.0, 0.36, 0.55, 4, Palette.YELLOW).node(Palette.bright())
	_ending.add_child(_arrow)

	_cloud = Node3D.new()
	_ending.add_child(_cloud)
	var puffs := LowPoly.new()
	var gray := Color("7d8296")
	puffs.ball(Vector3.ZERO, Vector3(0.42, 0.27, 0.34), gray, 8, 5)
	puffs.ball(Vector3(0.36, -0.05, 0), Vector3(0.28, 0.19, 0.26), gray, 7, 5)
	puffs.ball(Vector3(-0.36, -0.04, 0), Vector3(0.3, 0.2, 0.26), gray, 7, 5)
	_cloud.add_child(puffs.node())
	var drop := LowPoly.new().ball(Vector3.ZERO, Vector3(0.025, 0.09, 0.025), Color("5cc4ff"), 5, 3).build(Palette.bright())
	for i in 9:
		var mi := MeshInstance3D.new()
		mi.mesh = drop
		mi.position = Vector3(-0.44 + 0.11 * i, 0, 0.18 * sin(i * 2.3))
		_cloud.add_child(mi)
		_rain.append(mi)
