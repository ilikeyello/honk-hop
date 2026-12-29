class_name Tuning
## Every number and switch you can change from the Debug screen, in one place.
## Add a line to SLIDERS or SWITCHES and it shows up in the Debug screen by itself.

const FILE := "user://debug_settings_v5.cfg"
const OLD_FILE := "user://debug_settings_v4.cfg"

## key: [label, default, smallest, biggest, step]
const SLIDERS := {
	"racers": ["Racers (1 to 6) *", 6, 1, 6, 1],
	"game_speed": ["Game speed", 1.0, 0.2, 2.0, 0.05],
	"race_length": ["Race length (m) *", 4500, 500, 10000, 250],
	"kart_speed": ["Kart speed", 22.0, 10.0, 45.0, 1.0],
	"boost_speed": ["Boost speed", 32.0, 20.0, 60.0, 1.0],
	"jump_power": ["Jump power", 9.6, 5.0, 18.0, 0.2],
	"gravity": ["Gravity", 26.0, 10.0, 50.0, 1.0],
	"dodge_bonus": ["Extra speed for not crashing", 0.18, 0.0, 0.6, 0.02],
	"last_chance": ["Last chance to save yourself (s)", 0.05, 0.0, 0.2, 0.01],
	"late_jump": ["Jump after leaving an edge (s)", 0.18, 0.0, 0.4, 0.02],
	"speed_up": ["Extra speed by the end", 0.05, 0.0, 0.6, 0.05],
	"rubber_band": ["Rubber band", 0.4, 0.0, 1.0, 0.05],
	"bot_skill": ["Bot skill", 0.5, 0.0, 1.0, 0.05],
	"obstacles": ["Obstacle amount *", 1.0, 0.0, 2.0, 0.1],
	"traffic_speed": ["Traffic speed", 8.0, 2.0, 16.0, 0.5],
	"dodge_window": ["Time to dodge an attack", 0.4, 0.15, 1.0, 0.05],
	"camera_height": ["Camera height", 5.4, 2.0, 12.0, 0.2],
	"camera_back": ["Camera distance", 7.9, 4.0, 16.0, 0.2],
	"camera_fov": ["Camera zoom out", 54.0, 35.0, 85.0, 1.0],
	"run_start": ["ESCAPE: start speed", 1.0, 0.6, 2.0, 0.05],
	"run_top": ["ESCAPE: top speed", 1.7, 1.0, 3.0, 0.05],
	"run_time": ["ESCAPE: seconds to get fast", 110, 20, 400, 10],
	"run_chase": ["ESCAPE: seconds the cops stay close", 10, 3, 60, 1],
	"run_ramp": ["ESCAPE: metres to get hard", 2500, 500, 10000, 250],
	"run_price": ["ESCAPE: wrenches to keep going", 50, 0, 500, 10],
	"escape_up": ["ESCAPE: camera height", 6.0, 1.5, 12.0, 0.1],
	"escape_back": ["ESCAPE: camera distance", 6.4, 3.0, 14.0, 0.1],
	"run_fov": ["ESCAPE: camera zoom out", 58.0, 35.0, 85.0, 1.0],
	"run_side": ["ESCAPE: camera follows lane", 0.8, 0.0, 1.0, 0.05],
}

## key: [label, default]
const SWITCHES := {
	"no_crash": ["I can't crash", false],
	"autopilot": ["Autopilot drives me", false],
	"traffic_moves": ["Traffic moves *", true],
	"items_on": ["Power-ups *", true],
	"bot_items": ["Bots use power-ups", true],
	"same_track": ["Same track every race *", false],
	"demo_friends": ["Practice friends", false],
	"free_coins": ["Unlimited coins", false],
	"show_stats": ["Show numbers on screen", false],
}

## -1 means "all / random".
const PICKS := { "only_obstacle": -1, "only_item": -1 }

## These are only about you. Everything else has to be the same for a whole party.
const PERSONAL: Array[String] = ["no_crash", "autopilot", "demo_friends", "free_coins", "show_stats", "game_speed", "camera_height", "camera_back", "camera_fov",
	"run_start", "run_top", "run_time", "run_chase", "run_ramp", "run_price", "escape_up", "escape_back", "run_fov", "run_side"]

## Rules of a private game. They win from the values below while it lasts.
static var rules := {}

static var _values := {}


static func num(key: String) -> float:
	return rules.get(key, _all()[key])


static func on(key: String) -> bool:
	return rules.get(key, _all()[key])


static func pick(key: String) -> int:
	return rules.get(key, _all()[key])


## Every setting a party has to share.
static func shared() -> Dictionary:
	var out := {}
	for key: String in _all():
		if key not in PERSONAL:
			out[key] = _values[key]
	return out


static func put(key: String, value: Variant) -> void:
	_all()[key] = value


static func reset() -> void:
	_values = {}
	for key: String in SLIDERS:
		_values[key] = SLIDERS[key][1]
	for key: String in SWITCHES:
		_values[key] = SWITCHES[key][1]
	_values.merge(PICKS)


static func save() -> void:
	var file := ConfigFile.new()
	var now := _all().duplicate()
	reset()
	var normal := _values
	_values = now
	for key: String in now: # Only what you changed, so new versions can bring better numbers.
		if now[key] != normal[key]:
			file.set_value("debug", key, now[key])
	file.save(FILE)


static func load_saved() -> void:
	reset()
	var file := ConfigFile.new()
	var from_old := file.load(FILE) != OK
	if from_old and file.load(OLD_FILE) != OK:
		return
	for key: String in _values:
		if from_old and key in ["race_length", "obstacles"]:
			continue # These two mean something new now.
		_values[key] = file.get_value("debug", key, _values[key])


static func _all() -> Dictionary:
	if _values.is_empty():
		reset()
	return _values
