class_name Catalog
## Everything that can come out of a Mystery Toolbox, how rare it is and what
## it does. Add a line here and it shows up in the toolbox and the garage.
##
## Abilities are small on purpose: the starter car must stay a good choice.
## `perks` uses the names in perks.gd. `pips` = [speed, launch], 1 to 5, only for show.

enum Rarity { COMMON, RARE, EPIC, LEGENDARY }

const RARITY_NAMES: Array[String] = ["Common", "Rare", "Epic", "Legendary"]
const RARITY_COLORS: Array[Color] = [Color("8fa6bd"), Color("3f8cff"), Color("a94fff"), Color("ffb81f")]
## Chances in every toolbox, in percent. No doubles: if you own everything of
## one rarity, its chance goes to the others.
const ODDS: Array[int] = [55, 30, 12, 3]

const KINDS: Array[String] = ["body", "wheels", "paint", "driver", "style"]
const KIND_NAMES := { "body": "Car body", "wheels": "Wheels", "paint": "Paint", "driver": "Driver", "style": "Driver style" }

const ITEMS := {
	"body": [
		{ "id": "car_formula", "name": "Rookie Racer", "rarity": 0, "pips": [3, 3], "text": "Good at everything." },
		{ "id": "car_hotrod", "name": "Hot Rod", "rarity": 0, "pips": [3, 3], "text": "Turbo lasts longer.", "perks": { "turbo_time": 1.3 } },
		{ "id": "car_muscle", "name": "Muscle Car", "rarity": 1, "pips": [2, 5], "text": "Gets back to top speed fast. Top speed is a bit lower.", "perks": { "accel": 1.6, "top_speed": 0.998 } },
		{ "id": "car_icecream", "name": "Ice Cream Truck", "rarity": 1, "pips": [3, 3], "text": "Super wipers: paint balloons do nothing.", "perks": { "paint_proof": true } },
		{ "id": "car_monster", "name": "Monster Truck", "rarity": 1, "pips": [3, 2], "text": "Tough: back on its wheels sooner after a crash.", "perks": { "crash_time": 0.75, "accel": 0.9 } },
		{ "id": "car_exotic", "name": "Exotic", "rarity": 2, "pips": [5, 1], "text": "Higher top speed, but slow to get there.", "perks": { "top_speed": 1.014, "accel": 0.7 } },
		{ "id": "car_stealth", "name": "Stealth", "rarity": 2, "pips": [3, 3], "text": "Drones can't see it.", "perks": { "hidden": true } },
		{ "id": "car_ducky", "name": "Rubber Ducky", "rarity": 3, "pips": [3, 3], "text": "Starts every race with a shield.", "perks": { "start_shield": true } },
	],
	"wheels": [
		{ "id": "wheel_classic", "name": "Classic", "rarity": 0, "text": "Plain, round, reliable." },
		{ "id": "wheel_slick", "name": "Slicks", "rarity": 0, "text": "Slipstream charges faster.", "perks": { "draft": 1.35 } },
		{ "id": "wheel_offroad", "name": "Off-Road", "rarity": 1, "text": "Oil can't make you spin.", "perks": { "oil_proof": true } },
		{ "id": "wheel_bouncy", "name": "Bouncy Balls", "rarity": 1, "text": "Landing on a rival's head gives you a little push.", "perks": { "head_boost": true } },
		{ "id": "wheel_flame", "name": "Flames", "rarity": 2, "text": "Ramp boosts last longer.", "perks": { "ramp_time": 1.35 } },
		{ "id": "wheel_neon", "name": "Neon", "rarity": 2, "text": "Boost pads last longer.", "perks": { "pad_time": 1.35 } },
		{ "id": "wheel_donut", "name": "Donuts", "rarity": 3, "text": "Every 4th coin counts double.", "perks": { "coins": true } },
	],
	"paint": [
		{ "id": "red", "name": "Tomato", "rarity": 0, "Paint": Color("ee3d3a"), "Trim": Color("fff3e2") },
		{ "id": "blue", "name": "Blueberry", "rarity": 0, "Paint": Color("2f74e8"), "Trim": Color("ffd23f") },
		{ "id": "orange", "name": "Pumpkin", "rarity": 0, "Paint": Color("ff8b2b"), "Trim": Color("33343c") },
		{ "id": "green", "name": "Pickle", "rarity": 0, "Paint": Color("4fae4a"), "Trim": Color("fff3e2") },
		{ "id": "yellow", "name": "Lemon", "rarity": 0, "Paint": Color("ffd62e"), "Trim": Color("ffffff") },
		{ "id": "pink", "name": "Bubblegum", "rarity": 1, "Paint": Color("ff6fa8"), "Trim": Color("fff3e2") },
		{ "id": "teal", "name": "Lagoon", "rarity": 1, "Paint": Color("1fbfb4"), "Trim": Color("ff8b5c") },
		{ "id": "purple", "name": "Grape Soda", "rarity": 1, "Paint": Color("8a4fe0"), "Trim": Color("a6ec3b") },
		{ "id": "ink", "name": "Night", "rarity": 2, "Paint": Color("3a3c4a"), "Trim": Color("3dfff0") },
		{ "id": "candy", "name": "Cotton Candy", "rarity": 2, "Paint": Color("ff9ed2"), "Trim": Color("7fe7ff") },
		{ "id": "gold", "name": "Solid Gold", "rarity": 3, "Paint": Color("ffc933"), "Trim": Color("fff8dc") },
	],
	"driver": [
		{ "id": "driver_rookie", "name": "Rookie", "rarity": 0, "text": "Ready for anything." },
		{ "id": "driver_chef", "name": "Chef", "rarity": 0, "text": "Springs and Coin Magnet last longer.", "perks": { "timed": 1.3 } },
		{ "id": "driver_froggy", "name": "Froggy", "rarity": 1, "text": "Jumps a little higher.", "perks": { "jump": 1.12 } },
		{ "id": "driver_viking", "name": "Viking", "rarity": 1, "text": "Squashing a rival gives a short boost.", "perks": { "squash_boost": true } },
		{ "id": "driver_astro", "name": "Astro", "rarity": 2, "text": "Shields last longer.", "perks": { "shield_time": 1.4 } },
		{ "id": "driver_robo", "name": "Robo", "rarity": 2, "text": "Fast reactions: more time to dodge attacks.", "perks": { "reaction": 1.35 } },
	],
	## Looks for one driver. Rarer = fancier, and more XP after every race.
	"style": [
		{ "id": "rookie_retro", "driver": "driver_rookie", "name": "Retro", "rarity": 1, "xp": 0.1, "colors": { "Suit": Color("e2504a"), "SuitTrim": Color("fff3e2"), "Mint": Color("ffd23f") } },
		{ "id": "rookie_dj", "driver": "driver_rookie", "name": "DJ Rookie", "rarity": 2, "xp": 0.25, "extras": ["headphones"], "colors": { "Suit": Color("7a3fd0"), "SuitTrim": Color("3dfff0"), "Mint": Color("ff4f8b") } },
		{ "id": "rookie_champ", "driver": "driver_rookie", "name": "The Champ", "rarity": 3, "xp": 0.5, "extras": ["crown", "cape"], "colors": { "Suit": Color("ffc933"), "SuitTrim": Color("ffffff"), "Mint": Color("ff5a5a") } },
		{ "id": "chef_sushi", "driver": "driver_chef", "name": "Sushi Chef", "rarity": 1, "xp": 0.1, "colors": { "White": Color("34406b"), "Red": Color("ff6b57") } },
		{ "id": "chef_candy", "driver": "driver_chef", "name": "Candy Chef", "rarity": 2, "xp": 0.25, "extras": ["headphones"], "colors": { "White": Color("ff9ed2"), "Red": Color("35c9bd"), "Hair": Color("7a3fd0") } },
		{ "id": "chef_gold", "driver": "driver_chef", "name": "Five Star Chef", "rarity": 3, "xp": 0.5, "extras": ["crown", "cape"], "colors": { "White": Color("ffd24a"), "Red": Color("7a3fd0") } },
		{ "id": "froggy_poison", "driver": "driver_froggy", "name": "Poison Dart", "rarity": 1, "xp": 0.1, "colors": { "Frog": Color("2f7bf0"), "FrogLight": Color("ffd23f"), "Green": Color("26222b") } },
		{ "id": "froggy_axolotl", "driver": "driver_froggy", "name": "Pink Frog", "rarity": 2, "xp": 0.25, "extras": ["headphones"], "colors": { "Frog": Color("ff8fc0"), "FrogLight": Color("ffe0ee"), "Green": Color("c94f8a") } },
		{ "id": "froggy_prince", "driver": "driver_froggy", "name": "Frog Prince", "rarity": 3, "xp": 0.5, "extras": ["crown", "cape"], "colors": { "Frog": Color("2fae6a"), "FrogLight": Color("ffd84a"), "Green": Color("ffc933") } },
		{ "id": "viking_frost", "driver": "driver_viking", "name": "Frost Viking", "rarity": 1, "xp": 0.1, "colors": { "Beard": Color("e8f2fb"), "Gold": Color("5fb8f0"), "WoodDark": Color("4a6d9c") } },
		{ "id": "viking_rock", "driver": "driver_viking", "name": "Heavy Metal", "rarity": 2, "xp": 0.25, "extras": ["headphones"], "colors": { "Beard": Color("26222b"), "Gold": Color("ff4f8b"), "WoodDark": Color("33343c"), "Metal": Color("55586a") } },
		{ "id": "viking_king", "driver": "driver_viking", "name": "Viking King", "rarity": 3, "xp": 0.5, "extras": ["crown", "cape"], "colors": { "Beard": Color("ffd24a"), "Metal": Color("ffc933"), "WoodDark": Color("a83238") } },
		{ "id": "astro_mars", "driver": "driver_astro", "name": "Mars Mission", "rarity": 1, "xp": 0.1, "colors": { "White": Color("e8743b"), "Orange": Color("fff3e2") } },
		{ "id": "astro_neon", "driver": "driver_astro", "name": "Space Raver", "rarity": 2, "xp": 0.25, "extras": ["headphones"], "colors": { "White": Color("3a3c4a"), "Orange": Color("3dfff0"), "Metal": Color("ff4f8b") } },
		{ "id": "astro_star", "driver": "driver_astro", "name": "Star Captain", "rarity": 3, "xp": 0.5, "extras": ["crown", "cape"], "colors": { "White": Color("6a3fd6"), "Orange": Color("ffc933"), "Metal": Color("ffc933") } },
		{ "id": "robo_rust", "driver": "driver_robo", "name": "Rusty", "rarity": 1, "xp": 0.1, "colors": { "Mint": Color("d98a4e"), "Metal": Color("8a6a55") } },
		{ "id": "robo_neon", "driver": "driver_robo", "name": "Night Bot", "rarity": 2, "xp": 0.25, "extras": ["headphones"], "colors": { "Mint": Color("3a3c4a"), "Metal": Color("55586a"), "Glow": Color("ff4fd8") } },
		{ "id": "robo_gold", "driver": "driver_robo", "name": "24 Karat Bot", "rarity": 3, "xp": 0.5, "extras": ["crown", "cape"], "colors": { "Mint": Color("ffc933"), "Metal": Color("fff0c2"), "Glow": Color("ffffff") } },
	],
}
## What you own from the start.
const START := { "body": "car_formula", "wheels": "wheel_classic", "paint": "red", "driver": "driver_rookie" }

static var _by_id := {}


## An item by its id ({} if there's no such thing). It also knows its `kind`.
static func find(id: String) -> Dictionary:
	if _by_id.is_empty():
		for kind: String in ITEMS:
			for item: Dictionary in ITEMS[kind]:
				var copy := item.duplicate()
				copy.kind = kind
				_by_id[item.id] = copy
	return _by_id.get(id, {})


static func all_ids() -> Array:
	find("")
	return _by_id.keys()


static func styles_of(driver: String) -> Array:
	return ITEMS.style.filter(func(s: Dictionary) -> bool: return s.driver == driver)


## Everything needed to draw one racer. `style` can be "" (the driver's normal look).
static func look(body: String, wheels: String, paint: String, driver: String, style := "") -> Dictionary:
	var color := find(paint)
	return { "car": body, "wheels": wheels, "driver": driver, "style": style, "Paint": color.Paint, "Trim": color.Trim }
