class_name Fx
extends Node3D
## One-shot cartoon bursts that clean themselves up.

var _star: ArrayMesh
var _puff: ArrayMesh
var _smoke: ArrayMesh
var _splinter: ArrayMesh
var _confetti: Array[ArrayMesh] = []
var _paint: Array[ArrayMesh] = []


func _ready() -> void:
	_star = LowPoly.new().star(0.32, 0.1, Palette.YELLOW).build(Palette.bright())
	_puff = LowPoly.new().ball(Vector3.ZERO, Vector3.ONE * 0.3, Palette.CREAM, 6, 4).build()
	_smoke = LowPoly.new().ball(Vector3.ZERO, Vector3.ONE * 0.22, Color("8d8a94"), 5, 4).build()
	_splinter = LowPoly.new().box(Vector3.ZERO, Vector3(0.7, 0.12, 0.18), Palette.BLENDER["Wood"]).build()
	for c: Color in [Palette.PURPLE, Palette.LIME, Palette.PINK]:
		_paint.append(LowPoly.new().ball(Vector3.ZERO, Vector3.ONE * 0.24, c, 6, 4).build())
	for c: Color in [Palette.PINK, Palette.YELLOW, Palette.TEAL, Palette.PURPLE]:
		_confetti.append(LowPoly.new().box(Vector3.ZERO, Vector3(0.24, 0.05, 0.16), c).build(Palette.bright()))


func stars(at: Vector3) -> void:
	_burst(_star, at, 10, 7.0, 0.7, 70.0)


func puffs(at: Vector3, amount := 6) -> void:
	_burst(_puff, at, amount, 3.5, 0.45, 85.0)


func smoke(at: Vector3) -> void:
	_burst(_smoke, at, 9, 3.2, 0.5, 85.0)


func sparkle(at: Vector3) -> void:
	_burst(_star, at, 4, 5.0, 0.35, 80.0)


func splinters(at: Vector3) -> void:
	_burst(_splinter, at, 16, 10.0, 0.8, 65.0)


func confetti(at: Vector3) -> void:
	for mesh in _confetti:
		_burst(mesh, at, 16, 11.0, 1.6, 40.0)


## Flat ring that grows along the road when someone slams down.
func shockwave(where: Transform3D, size := 5.0) -> void:
	var m := LowPoly.new()
	for i in 20:
		var a := Vector3(cos(TAU * i / 20.0), 0, sin(TAU * i / 20.0))
		var b := Vector3(cos(TAU * (i + 1) / 20.0), 0, sin(TAU * (i + 1) / 20.0))
		m.quad(a * 0.78, b * 0.78, b, a, Palette.WHITE if i % 2 == 0 else Palette.GLOW, Vector3.UP)
	var ring := m.node(Palette.bright())
	add_child(ring)
	ring.global_transform = where.translated_local(Vector3(0, 0.12, 0))
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector3(size, 1, size), 0.3).from(Vector3(0.5, 1, 0.5)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(ring, "scale", Vector3(size, 1, 0.01), 0.08)
	tween.tween_callback(ring.queue_free)


## Upright ring that bursts open around a car when a boost kicks in.
func boost_ring(where: Transform3D, color: Color) -> void:
	var m := LowPoly.new()
	for i in 20:
		var a := Vector3(cos(TAU * i / 20.0), sin(TAU * i / 20.0), 0)
		var b := Vector3(cos(TAU * (i + 1) / 20.0), sin(TAU * (i + 1) / 20.0), 0)
		m.quad(a * 0.93, b * 0.93, b, a, color if i % 2 == 0 else Palette.WHITE, Vector3.BACK)
	var ring := m.node(Palette.bright())
	add_child(ring)
	ring.global_transform = where.translated_local(Vector3(0, 0.9, -0.6))
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector3(1.9, 1.9, 1), 0.24).from(Vector3(0.6, 0.6, 1)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(ring, "scale", Vector3(2.1, 2.1, 0.01), 0.06)
	tween.tween_callback(ring.queue_free)


func paint(at: Vector3) -> void:
	for blob in _paint:
		_burst(blob, at, 8, 7.0, 0.6, 75.0)


func _burst(mesh: Mesh, at: Vector3, amount: int, power: float, life: float, spread: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = power * 0.6
	p.initial_velocity_max = power
	p.gravity = Vector3(0, -14, 0)
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.6, 0.9))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
