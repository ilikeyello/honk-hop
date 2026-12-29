class_name Person
extends Node3D
## A driver out of the car: standing, celebrating or crying. Faces -Z.

enum Mood { IDLE, CHEER, SAD, JAIL }

var mood := Mood.IDLE
var energy := 1.0 ## How wildly they celebrate.

var _look := {}
var _body: Node3D
var _parts := {} # "Head", "ArmL"... -> Node3D
var _tears: Array[MeshInstance3D] = []
var _clock := randf() * 10.0


## See Catalog.look() for what `look` holds.
func dress(look: Dictionary, new_mood: Mood) -> void:
	if look.driver != _look.get("driver") or look.style != _look.get("style"):
		_look = look
		_build()
	change_mood(new_mood)


func change_mood(new_mood: Mood) -> void:
	mood = new_mood
	var sad := mood == Mood.SAD or mood == Mood.JAIL
	_parts.Happy.visible = not sad
	_parts.Sad.visible = sad
	for tear in _tears:
		tear.visible = mood == Mood.SAD


func _build() -> void:
	if _body:
		_body.free()
	_tears.clear()
	_body = Models.driver(_look, true)
	add_child(_body)
	for part: String in ["Torso", "Head", "ArmL", "ArmR", "LegL", "LegR", "Happy", "Sad"]:
		_parts[part] = _body.get_node(part)
	# Arms and head hang on the torso, faces on the head.
	for part: String in ["ArmL", "ArmR", "Happy", "Sad", "Head"]:
		_hang(_parts[part], _parts.Head if part in ["Happy", "Sad"] else _parts.Torso)
	for side: float in [-1.0, 1.0]:
		var tear := LowPoly.new().ball(Vector3.ZERO, Vector3(0.05, 0.075, 0.04), Color("5cc4ff"), 6, 4).node(Palette.bright())
		tear.position.x = side * 0.2
		_parts.Head.add_child(tear)
		_tears.append(tear)


func _hang(part: Node3D, on: Node3D) -> void:
	var offset := part.position - on.position
	part.reparent(on, false)
	part.position = offset
	part.set_meta("rest", offset)


func _process(dt: float) -> void:
	if _body == null or not is_visible_in_tree():
		return
	_clock += dt
	for part: Node3D in _parts.values():
		part.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	_body.scale = Vector3.ONE
	_parts.Torso.scale = Vector3.ONE
	_parts.Torso.position.y = 0.4
	match mood:
		Mood.IDLE:
			_idle()
		Mood.CHEER:
			_cheer()
		Mood.SAD:
			_cry()
		Mood.JAIL:
			_hold_bars()


## Hand on the hip, looking around, a wave now and then.
func _idle() -> void:
	var breath := sin(_clock * 2.4)
	_parts.Torso.scale = Vector3(1.0 - 0.012 * breath, 1.0 + 0.025 * breath, 1.0)
	_parts.Torso.rotation.z = sin(_clock * 1.2) * 0.03
	_parts.Head.rotation = Vector3(0.04 * breath, sin(_clock * 0.7) * 0.35, sin(_clock * 1.2) * 0.06)
	_parts.ArmL.rotation = Vector3(0.0, 0.0, -0.32 - 0.03 * breath)
	var hello := smoothstep(0.1, 0.35, sin(_clock * 0.9))
	_parts.ArmR.rotation.z = lerpf(0.3, 2.55 + sin(_clock * 11.0) * 0.32, hello)


## Jumping for joy.
func _cheer() -> void:
	var beat := fmod(_clock * 1.55, 1.0)
	var up := sin(clampf(beat / 0.62, 0.0, 1.0) * PI) # In the air, then a short rest.
	var squash := sin(clampf((beat - 0.62) / 0.38, 0.0, 1.0) * PI)
	_body.position.y = up * 0.42 * energy
	_body.scale = Vector3(1.0 + 0.1 * squash, 1.0 - 0.14 * squash + 0.05 * up, 1.0 + 0.1 * squash)
	_parts.ArmL.rotation.z = -2.6 + sin(_clock * 15.0) * 0.22 + 0.5 * (1.0 - energy)
	_parts.ArmR.rotation.z = 2.6 - sin(_clock * 15.0 + 0.8) * 0.22 - 0.5 * (1.0 - energy)
	_parts.LegL.rotation = Vector3(0.5 * up, 0.0, -0.3 * up)
	_parts.LegR.rotation = Vector3(-0.3 * up, 0.0, 0.3 * up)
	_parts.Head.rotation = Vector3(0.12 * up, 0.0, sin(_clock * 5.0) * 0.12)


## 0..1: how hard you're shaking the bars right now.
func rattle() -> float:
	return smoothstep(0.55, 0.75, sin(_clock * 1.3))


## Hands on the bars, looking left and right for a way out.
func _hold_bars() -> void:
	var hard := rattle()
	var shake := sin(_clock * 55.0) * hard
	_parts.Torso.rotation = Vector3(-0.08 + 0.05 * shake, 0.0, 0.0)
	_parts.Torso.position.y = 0.4 + 0.015 * sin(_clock * 2.0)
	_parts.Head.rotation = Vector3(-0.08 + 0.1 * hard, sin(_clock * 0.9) * 0.5 * (1.0 - hard), 0.05 * shake)
	_parts.ArmL.rotation = Vector3(1.75 + 0.06 * shake, 0.0, -0.12)
	_parts.ArmR.rotation = Vector3(1.75 + 0.06 * shake, 0.0, 0.12)


## Head down, arms dangling, sobbing.
func _cry() -> void:
	var sob := maxf(0.0, sin(_clock * 9.0)) * smoothstep(-0.2, 0.5, sin(_clock * 1.7))
	_parts.Torso.rotation = Vector3(-0.2 - 0.05 * sob, 0.0, 0.0)
	_parts.Torso.position.y = _parts.LegL.position.y - 0.02 + 0.03 * sob
	_parts.Head.rotation = Vector3(-0.16 - 0.05 * sob, sin(_clock * 1.1) * 0.28, 0.05 * sin(_clock * 0.8))
	_parts.ArmL.rotation = Vector3(0.34 + 0.1 * sin(_clock * 1.6), 0.0, -0.04)
	_parts.ArmR.rotation = Vector3(0.34 - 0.1 * sin(_clock * 1.6), 0.0, 0.04)
	for i in _tears.size():
		var fall := fmod(_clock * 1.15 + i * 0.5, 1.0)
		_tears[i].position = Vector3(_tears[i].position.x, 0.36 - 0.55 * fall * fall, -0.42 - 0.06 * fall)
		_tears[i].scale = Vector3.ONE * minf(fall * 5.0, 1.0) * (1.0 if fall < 0.92 else 0.01)
