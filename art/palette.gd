class_name Palette
## The ONE place colours and materials live. Every mesh in the game is painted
## with these colours and drawn with one of these shared materials.

const SKY_TOP := Color("1f7df0")
const SKY_LOW := Color("c9efff")
const HAZE := Color("b9dcff") ## Far away things melt into this.
const SUN := Color("fff1d0")


const ROAD := Color("5d6494")
const ROAD_ALT := Color("575e8c")
const ROAD_DARK := Color("424770") ## Patches and skid marks.
const SIDEWALK := Color("ffd096")
const SIDEWALK_ALT := Color("f7c081")
const GRASS := Color("7fd64a")
const GRASS_ALT := Color("70c93f")
const CURB := Color("fffaf0")
const LOT := Color("8ccf63")
const LOT_ALT := Color("7fc257")
const SKYLINE := Color("8fb4f5")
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

## How shiny each material of the Blender models is. The rest is matt.
const SHINE := { "Paint": 0.32, "Trim": 0.2, "Suit": 0.12, "Glass": 0.9, "Window": 0.8, "Rim": 0.5, "Metal": 0.5, "Lamp": 0.6, "TailLamp": 0.6,
	"Gold": 0.6, "Yellow": 0.35, "Purple": 0.45, "Blue": 0.4, "Red": 0.35, "Oil": 0.5, "OilShine": 0.6, "Dark": 0.2, "Tyre": 0.08, "Band": 0.2, "Navy": 0.2 }

static var _flat: ShaderMaterial
static var _bright: StandardMaterial3D
static var _pad: StandardMaterial3D
static var _shadow: StandardMaterial3D


## Lit and flat-shaded (normals come from LowPoly). Used by nearly everything.
## See toon.gdshader.
static func flat() -> ShaderMaterial:
	if _flat == null:
		_flat = ShaderMaterial.new()
		_flat.shader = preload("res://art/toon.gdshader")
	return _flat


## See-through version, for rivals that block your view. One per car.
static func ghost() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/see_through.gdshader")
	return m


## A colour that shines: 0 = matt, 1 = glass.
static func shiny(color: Color, shine: float) -> Color:
	return Color(color, 1.0 - shine)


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
## tools/blender/build_assets.py reads these same lines.
const BLENDER := {
	# Repainted per car / driver:
	"Paint": Color("e5383b"),
	"Trim": Color("fbf4e6"),
	"Suit": Color("2f73e0"),
	"SuitTrim": Color("ffc62e"),
	"Band": Color("f6f3ee"),
	"Navy": Color("34406b"),
	# Cars and road:
	"Tyre": Color("2b2c34"),
	"Rim": Color("e9edf4"),
	"Dark": Color("3a3d49"),
	"Glass": Color("6fc9d6"),
	"Lamp": Color("fff2c2"),
	"TailLamp": Color("ff5a4d"),
	"Metal": Color("a9b1c0"),
	"Concrete": Color("cfcbc8"),
	"ConcreteDark": Color("a5a3a6"),
	# Road work:
	"Orange": Color("ff7d26"),
	"White": Color("f6f3ee"),
	"Red": Color("e5383b"),
	"Yellow": Color("ffc62e"),
	"Blue": Color("2f73e0"),
	"Green": Color("3f9a4e"),
	"Oil": Color("23202e"),
	"OilShine": Color("6a56a8"),
	"Wood": Color("c98a4b"),
	"WoodDark": Color("94602f"),
	# People:
	"Skin": Color("f6cda4"),
	"SkinDeep": Color("9a6242"),
	"SkinTan": Color("d99c6c"),
	"Nose": Color("e8967a"),
	"Hair": Color("7a4526"),
	"Beard": Color("d9682f"),
	"Frog": Color("5fbf4a"),
	"FrogLight": Color("bdea86"),
	"Mint": Color("8fd8c4"),
	"Eye": Color("3b2a33"),
	# Goodies:
	"Glow": Color("4ff3e6"),
	"Purple": Color("8a4fe0"),
	"Gold": Color("ffc62e"),
	"GoldDark": Color("e8902a"),
	# City:
	"Wall": Color("24b3ad"),
	"WallDark": Color("1b8580"), ## These two always follow Wall (see Models).
	"WallLight": Color("62d3cd"),
	"WallTrim": Color("fbeedd"),
	"Window": Color("8fdcec"),
	"WindowLit": Color("ffe3a0"),
	"Awning": Color("e2504a"),
	"Roof": Color("6d5f73"),
	"Pink": Color("ff7fb5"),
	"Teal": Color("35c9bd"),
	"Dough": Color("dda15a"),
	"Night": Color("343850"),
	"Leaf": Color("35ab52"),
	"LeafLight": Color("5fd05a"),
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
		m.metallic_specular = 0.2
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
