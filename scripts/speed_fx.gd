class_name SpeedFx
extends MultiMeshInstance3D
## Wind you can see. This replaces the old boost bar:
##   Drafting   -> cyan wind gets sucked off the car ahead and swirls round you,
##                 stronger and faster until the slipstream kicks in.
##   Boosting   -> hot orange streaks blast past.
##   On a roll  -> faint white streaks by the wheels, more the faster you are.

const COUNT := 34

var _wind := 0.0
var _heat := 0.0
var _clock := 0.0


func _ready() -> void:
	var m := LowPoly.new()
	# A long thin leaf, crossed so it shows from every side. 1 m long.
	for across: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		m.quad(Vector3(0, 0, -0.5), across * 0.5, Vector3(0, 0, 0.5), across * -0.5, Color.WHITE, across.cross(Vector3.BACK))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = m.build(Palette.wind())
	multimesh.instance_count = COUNT
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-4, -2, -14), Vector3(8, 6, 26))


## draft 0..1, boosting, pace 0..1 (how much speed you've built up by dodging),
## rival = metres to the car whose wind you're in.
func draw_wind(draft: float, boosting: bool, pace: float, rival: float, dt: float) -> void:
	_wind = lerpf(_wind, draft, 1.0 - exp(-10.0 * dt))
	_heat = lerpf(_heat, 1.0 if boosting else 0.0, 1.0 - exp(-12.0 * dt))
	_clock += dt * (1.0 + _wind * 1.2 + _heat * 0.8)
	visible = _wind > 0.02 or _heat > 0.02 or pace > 0.1
	if not visible:
		return
	for i in COUNT:
		var h := fposmod(i * 0.618034, 1.0)
		var p := fposmod(_clock * (1.3 + 0.7 * fposmod(h * 7.0, 1.0)) + h * 3.0, 1.0)
		var around := TAU * i / COUNT
		var shape := sin(p * PI)
		var at := Vector3.ZERO
		var size := Vector3(0.05, 0.05, 1.0)
		var color := Color.TRANSPARENT
		if _heat > 0.05:
			at = Vector3(cos(around) * (1.15 + h * 0.7), 0.75 + sin(around) * (0.7 + h * 0.4), lerpf(-3.0, 6.0, p))
			size = Vector3(0.12, 0.12, 2.0 + h * 2.2)
			color = Color("ffd23f").lerp(Color("ff6a1f"), p)
			color.a = shape * _heat * 0.95
		elif _wind > 0.02 and h < 0.35 + _wind * 0.8:
			# Starts behind the rival, spirals in, wraps round us, whips off the back.
			var swirl := around + p * lerpf(2.0, 6.0, _wind)
			var wide := lerpf(0.5, 1.45, smoothstep(0.0, 0.7, p))
			at = Vector3(cos(swirl) * wide, 0.75 + sin(swirl) * wide * 0.62, lerpf(-rival, 3.0, p))
			size = Vector3(0.1 + 0.09 * _wind, 0.1 + 0.09 * _wind, 1.0 + 2.4 * _wind)
			color = Color.WHITE.lerp(Palette.GLOW, 0.35 + 0.65 * _wind)
			color.a = shape * (0.5 + 0.5 * _wind)
		elif i % 4 == 0 and pace > 0.1:
			var side := -1.0 if i % 8 == 0 else 1.0
			at = Vector3(side * (1.2 + h * 0.3), 0.25 + h * 0.6, lerpf(-0.5, 4.5, p))
			size = Vector3(0.05, 0.05, 0.8 + 1.6 * pace)
			color = Color(1, 1, 1, shape * 0.5 * pace)
		if at.y < 0.1:
			at.y = 0.1
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(size), at))
		multimesh.set_instance_color(i, color)
