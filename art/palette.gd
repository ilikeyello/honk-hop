class_name Palette
## The ONE place colours and materials live. Every mesh in the game is painted
## with these colours and drawn with one of these shared materials.

const SKY_TOP := Color("4aa8ee")
const SKY_LOW := Color("ffe9d6")
const SUN := Color("fff1d0")


const ROAD := Color("5b5e70")
const ROAD_ALT := Color("565969")
const SIDEWALK := Color("cfcbc8")
const SIDEWALK_ALT := Color("c3bfbd")
const CURB := Color("e9e6e1")
const LOT := Color("8f9a8a")
const LOT_ALT := Color("86927f")
const SKYLINE := Color("9fb0dc")
const CREAM := Color("fff6e0")
const YELLOW := Color("ffd23f")
const PINK := Color("ff4f8b")
const ORANGE := Color("ff8a2b")
const RED := Color("ff4d4d")
const TEAL := Color("1fd1c1")
const BLUE := Color("3f8cff")
const PURPLE := Color("a45bff")
const LIME := Color("a6ec3b")
const INK := Color("33284f")
const WHITE := Color("ffffff")
const GLOW := Color("3dfff0")

static var _flat: StandardMaterial3D
static var _bright: StandardMaterial3D
static var _pad: StandardMaterial3D
static var _shadow: StandardMaterial3D


## Lit, matte, flat-shaded (normals come from Blocks). Used by nearly everything.
static func flat() -> StandardMaterial3D:
	if _flat == null:
		_flat = _vertex_painted()
		_flat.roughness = 0.85
		_flat.metallic_specular = 0.1
	return _flat


## See-through version, for rivals that block your view. One per car.
static func ghost() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/see_through.gdshader")
	return m


## Unlit version for stars, flames and sparkles.
static func bright() -> StandardMaterial3D:
	if _bright == null:
		_bright = _vertex_painted()
		_bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _bright


## Unlit version for boost pads. Its brightness pulses (see track.gd).
static func pad() -> StandardMaterial3D:
	if _pad == null:
		_pad = _vertex_painted()
		_pad.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _pad


static func shadow() -> StandardMaterial3D:
	if _shadow == null:
		_shadow = StandardMaterial3D.new()
		_shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow.albedo_color = Color(INK, 0.45)
	return _shadow


static func _vertex_painted() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


## Colours of the Blender models, by material name. This is the only list:
## tools/blender/voxels.py reads these same lines.
const BLENDER := {
	# Repainted per car / driver:
	"Paint": Color("ee3d3a"),
	"PaintDark": Color("b82c2b"), ## Always follows Paint (see Models).
	"Trim": Color("fff3e2"),
	"Suit": Color("3d6fd6"),
	"SuitTrim": Color("ffc83d"),
	# Cars and road:
	"Tyre": Color("33343c"),
	"Rim": Color("d5d8e0"),
	"Dark": Color("2a2b33"),
	"Glass": Color("3b3a55"),
	"Lamp": Color("ffe27a"),
	"TailLamp": Color("ff3b3b"),
	"Metal": Color("9aa0ae"),
	"Concrete": Color("c9c7c4"),
	"ConcreteDark": Color("a5a3a6"),
	# Road work:
	"Orange": Color("ff7a1f"),
	"White": Color("f7f5f0"),
	"Red": Color("e23434"),
	"Yellow": Color("ffc91f"),
	"Blue": Color("2467d8"),
	"Green": Color("2f8f63"),
	"Oil": Color("23202e"),
	"OilShine": Color("6a56a8"),
	"Wood": Color("cf9a62"),
	"WoodDark": Color("a87245"),
	# People:
	"Skin": Color("f6c29c"),
	"SkinDeep": Color("a86b45"),
	"SkinTan": Color("dba070"),
	"Nose": Color("e8967a"),
	"Hair": Color("6b4027"),
	"Beard": Color("d9682f"),
	"Frog": Color("6cc24a"),
	"FrogLight": Color("b8e986"),
	"Mint": Color("8fd8c4"),
	"Eye": Color("26222b"),
	# Goodies:
	"Glow": Color("3dfff0"),
	"Purple": Color("8a4fe0"),
	"Gold": Color("ffc933"),
	"GoldDark": Color("e8902a"),
	# City:
	"Wall": Color("e8876a"),
	"WallTrim": Color("fbeedd"),
	"Window": Color("4a6d9c"),
	"WindowLit": Color("ffe3a0"),
	"Awning": Color("e2504a"),
	"Roof": Color("6d5f73"),
	"Pink": Color("ff7fb5"),
	"Teal": Color("35c9bd"),
	"Dough": Color("dda15a"),
	"Night": Color("343850"),
	"Leaf": Color("5fbf5a"),
	"LeafLight": Color("86d66a"),
}

static var _solids := {}
static var _bubble: StandardMaterial3D
static var _wind: StandardMaterial3D


## One shared material per colour, for the Blender models.
static func solid(color: Color, glowing := false) -> StandardMaterial3D:
	var key := [color, glowing]
	if not _solids.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.85
		m.metallic_specular = 0.1
		if glowing:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_solids[key] = m
	return _solids[key]


static func bubble() -> StandardMaterial3D:
	if _bubble == null:
		_bubble = StandardMaterial3D.new()
		_bubble.albedo_color = Color(GLOW, 0.3)
		_bubble.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bubble.emission_enabled = true
		_bubble.emission = BLUE
		_bubble.emission_energy_multiplier = 0.35
	return _bubble


## See-through streaks. Each streak has its own colour and strength.
static func wind() -> StandardMaterial3D:
	if _wind == null:
		_wind = StandardMaterial3D.new()
		_wind.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_wind.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_wind.cull_mode = BaseMaterial3D.CULL_DISABLED
		_wind.vertex_color_use_as_albedo = true
		_wind.vertex_color_is_srgb = true
	return _wind
