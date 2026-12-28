class_name TireTrail
extends MultiMeshInstance3D
## Little flames left on the road behind boosting cars. They burn out in a blink.

const COUNT := 120
const LIFE := 0.6
const SPACING := 0.9

var _spots: Array[Transform3D] = []
var _ages := PackedFloat32Array()
var _next := 0
var _last := {} # Racer id -> distance of its last flame.


func _ready() -> void:
	var flame := Blocks.new().box(Vector3(0, 0.1, 0), Vector3(0.4, 0.2, 0.4), Palette.ORANGE).box(Vector3(0, 0.3, 0), Vector3(0.2, 0.2, 0.2), Palette.YELLOW)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = flame.build(Palette.bright())
	multimesh.instance_count = COUNT
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	_spots.resize(COUNT)
	_ages.resize(COUNT)
	clear()


func clear() -> void:
	_ages.fill(LIFE)
	_last.clear()


func burn(racer: int, distance: float, kart: Transform3D) -> void:
	if absf(distance - _last.get(racer, -99.0)) < SPACING:
		return
	_last[racer] = distance
	for side: float in [-0.6, 0.6]:
		_spots[_next] = kart * Transform3D(Basis.IDENTITY, Vector3(side, 0.02, 1.2))
		_ages[_next] = 0.0
		_next = (_next + 1) % COUNT


func _process(dt: float) -> void:
	for i in COUNT:
		_ages[i] = minf(_ages[i] + dt, LIFE)
		var k := 1.0 - _ages[i] / LIFE
		var size := Vector3(k, k * (0.8 + 0.4 * sin(_ages[i] * 50.0 + i)), k) if k > 0.0 else Vector3.ONE * 0.0001
		multimesh.set_instance_transform(i, _spots[i].scaled_local(size))
