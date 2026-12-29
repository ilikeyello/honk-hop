class_name Jail
extends Node3D
## Where every Escape ends: you, behind bars. The front is +Z.

const WIDE := 2.9      ## Half the cell.
const BARS_AT := 1.1
const SLAM_AT := 0.55  ## Seconds until the door is shut.

var _me := Person.new()
var _door := Node3D.new()
var _poster := Sprite3D.new()
var _light := OmniLight3D.new()
var _time := 0.0
var _slammed := false
var _shake := 0.0
var _sound: Callable


func _ready() -> void:
	_build()
	add_child(_me)
	add_child(_door)
	add_child(_light)
	_light.position = Vector3(0, 3.4, 3.2)
	_light.omni_range = 11.0
	_light.light_energy = 1.6


## `sound` gets the name and pitch of each sound.
func lock_up(look: Dictionary, sound: Callable) -> void:
	_sound = sound
	_time = 0.0
	_slammed = false
	_shake = 0.0
	_me.dress(look, Person.Mood.IDLE)
	_me.rotation.y = PI
	_poster.texture = UiKit.icon_of(look.driver)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_time += dt
	_shake = move_toward(_shake, 0.0, dt * 2.2)
	# The door flies in from the side... clang!
	var shut := clampf(_time / SLAM_AT, 0.0, 1.0)
	_door.position.x = -WIDE * 2.1 * (1.0 - shut * shut)
	if shut >= 1.0 and not _slammed:
		_slammed = true
		_shake = 1.0
		_sound.call(&"clang", 1.0)
	# You jump, then walk up to the bars and hold on to them.
	var since := _time - SLAM_AT
	var hop := sin(clampf(since / 0.4, 0.0, 1.0) * PI) * 0.4 if since > 0.0 else 0.0
	var walk := smoothstep(0.6, 1.3, since)
	_me.position = Vector3(0, hop + absf(sin(walk * PI * 3.0)) * 0.08, lerpf(-0.9, BARS_AT - 0.62, walk))
	if walk >= 1.0 and _me.mood != Person.Mood.JAIL:
		_me.change_mood(Person.Mood.JAIL)
	# Now and then you rattle the bars. It doesn't help.
	var rattle := _me.rattle() if _me.mood == Person.Mood.JAIL else 0.0
	_door.position.z = sin(_time * 55.0) * 0.03 * rattle
	_door.position.x += sin(_time * 70.0) * 0.05 * _shake
	var red := fmod(_time, 1.0) < 0.5
	_light.light_color = (Palette.RED if red else Palette.BLUE).lightened(0.35)


func film(camera: ChaseCamera) -> void:
	var k := smoothstep(0.0, 2.2, _time)
	var wobble := Vector3(sin(_time * 60.0), cos(_time * 47.0), 0) * 0.07 * _shake
	var eye := Vector3(sin(_time * 0.4) * 0.35, 1.75, lerpf(8.6, 7.7, k))
	camera.film(global_transform * (eye + wobble), global_transform * (Vector3(0, 1.45, 0) + wobble), 38.0)


func _build() -> void:
	var m := LowPoly.new()
	var wall := Color("6f78a8")
	var bricks: Array[Color] = [wall, wall.lightened(0.07), wall.darkened(0.07)]
	const HIGH := 11.0
	m.box(Vector3(0, HIGH * 0.5 - 3.0, -2.3), Vector3(WIDE * 2.0, HIGH, 0.2), wall.darkened(0.25))
	for row in 18: # Bricks on the back wall, with the odd one missing.
		for i in 6:
			var x := -WIDE + (i + (0.5 if row % 2 == 0 else 0.0)) * 1.1 + 0.2
			var h := hash(Vector2i(row, i))
			if h % 9 == 0 or absf(x) > WIDE - 0.3:
				continue
			m.box(Vector3(x, 0.25 + row * 0.46, -2.18), Vector3(1.02, 0.4, 0.1), bricks[h % 3])
	for s: float in [-1.0, 1.0]:
		m.box(Vector3(s * (WIDE + 0.15), HIGH * 0.5 - 3.0, 2.0), Vector3(0.3, HIGH, 9.0), wall.darkened(0.12))
	for x in 6: # Floor tiles.
		for z in 9:
			m.box(Vector3(-WIDE + 0.5 + x * 0.97, -0.1, -1.9 + z), Vector3(0.95, 0.2, 0.98), Color("8f8aa3") if (x + z) % 2 == 0 else Color("7f7a95"))
	# Rails the door slides in, and the wall over it.
	var steel := Color("565c74")
	m.box(Vector3(0, 0.05, BARS_AT), Vector3(WIDE * 2.0, 0.14, 0.42), steel)
	m.box(Vector3(0, 7.2, BARS_AT), Vector3(WIDE * 2.0, 6.0, 0.6), wall.darkened(0.18))
	m.box(Vector3(0, 4.24, BARS_AT + 0.05), Vector3(WIDE * 2.0, 0.2, 0.75), steel)
	# Bench, bucket, and the days you've been in here.
	m.box(Vector3(-1.75, 0.62, -1.5), Vector3(1.9, 0.16, 0.9), Palette.BLENDER["Wood"])
	for x: float in [-2.5, -1.0]:
		m.box(Vector3(x, 0.28, -1.5), Vector3(0.16, 0.56, 0.8), Palette.BLENDER["WoodDark"])
	m.box(Vector3(-2.3, 0.82, -1.5), Vector3(0.6, 0.24, 0.7), Palette.CREAM)
	m.tube(Vector3(2.1, 0.31, -1.4), 0.3, 0.4, 0.62, 10, Palette.TEAL)
	for i in 4:
		m.box(Vector3(-2.15 + i * 0.17, 1.75, -2.1), Vector3(0.05, 0.5, 0.04), Palette.WHITE)
	m.box(Vector3(-1.9, 1.75, -2.08), Vector3(0.82, 0.05, 0.04), Palette.WHITE, Vector2.ONE, Basis(Vector3.BACK, 0.5))
	# Your picture on the wall.
	m.box(Vector3(1.75, 2.45, -2.08), Vector3(1.36, 1.7, 0.06), Palette.CREAM, Vector2.ONE, Basis(Vector3.BACK, -0.06))
	add_child(m.node())
	_poster.pixel_size = 0.0088
	_poster.position = Vector3(1.75, 2.45, -2.02)
	_poster.rotation.z = -0.06
	add_child(_poster)

	var bars := LowPoly.new()
	for i in 11:
		var x := -WIDE + 0.29 + i * (WIDE * 2.0 - 0.58) / 10.0
		bars.tube(Vector3(x, 2.15, BARS_AT), 0.085, 0.085, 4.1, 8, Color("aab3cc") if i % 2 == 0 else Color("9aa3be"))
	for y: float in [0.5, 3.5]:
		bars.box(Vector3(0, y, BARS_AT), Vector3(WIDE * 2.0 - 0.3, 0.2, 0.24), steel)
	bars.box(Vector3(WIDE - 1.35, 1.15, BARS_AT + 0.08), Vector3(0.6, 0.72, 0.34), Palette.YELLOW)
	bars.box(Vector3(WIDE - 1.35, 1.15, BARS_AT + 0.27), Vector3(0.12, 0.3, 0.04), Palette.INK)
	_door.add_child(bars.node())
