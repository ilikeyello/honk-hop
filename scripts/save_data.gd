class_name SaveData
## Your coins, what you bought and what you're using. Stays on this phone only.

const FILE := "user://save.cfg"

## The shop. The driver, the car and the paint are all separate, so every
## driver fits every car. Add a line and it shows up in the shop by itself.
const SHOP := {
	"driver": [
		{ "id": "driver_rookie", "name": "Rookie", "price": 0 },
		{ "id": "driver_chef", "name": "Chef", "price": 80 },
		{ "id": "driver_froggy", "name": "Froggy", "price": 120 },
		{ "id": "driver_viking", "name": "Viking", "price": 180 },
		{ "id": "driver_astro", "name": "Astro", "price": 250 },
		{ "id": "driver_robo", "name": "Robo", "price": 350 },
	],
	"car": [
		{ "id": "car_formula", "name": "Formula", "price": 0 },
		{ "id": "car_hotrod", "name": "Hot Rod", "price": 300 },
	],
	"paint": [
		{ "id": "red", "name": "Tomato", "price": 0, "Paint": Color("ee3d3a"), "Trim": Color("fff3e2") },
		{ "id": "blue", "name": "Blueberry", "price": 60, "Paint": Color("2f74e8"), "Trim": Color("ffd23f") },
		{ "id": "pink", "name": "Bubblegum", "price": 100, "Paint": Color("ff6fa8"), "Trim": Color("fff3e2") },
		{ "id": "orange", "name": "Pumpkin", "price": 150, "Paint": Color("ff8b2b"), "Trim": Color("33343c") },
		{ "id": "ink", "name": "Night", "price": 250, "Paint": Color("3a3c4a"), "Trim": Color("3dfff0") },
		{ "id": "gold", "name": "Gold", "price": 500, "Paint": Color("ffc933"), "Trim": Color("fff8dc") },
	],
}
const START := { "driver": "driver_rookie", "car": "car_formula", "paint": "red" }

static var coins := 0
static var owned: Array = START.values()
static var using := START.duplicate()


static func load_saved() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	coins = file.get_value("save", "coins", 0)
	using = START.duplicate()
	using.merge(file.get_value("save", "using", { "paint": file.get_value("save", "paint", "red") }), true)
	owned = START.values()
	for id: String in file.get_value("save", "owned", []):
		if not owned.has(id):
			owned.append(id)


static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("save", "coins", coins)
	file.set_value("save", "owned", owned)
	file.set_value("save", "using", using)
	file.save(FILE)


static func find(kind: String, id: String) -> Dictionary:
	for item: Dictionary in SHOP[kind]:
		if item.id == id:
			return item
	return SHOP[kind][0]


## Everything kart.gd needs to draw a racer.
static func look_of(choice: Dictionary) -> Dictionary:
	var paint := find("paint", choice.paint)
	return { "driver": choice.driver, "car": choice.car, "Paint": paint.Paint, "Trim": paint.Trim }


static func my_look() -> Dictionary:
	return look_of(using)


## Different looks for the bots, never the same driver and paint as you.
static func bot_looks(count: int) -> Array[Dictionary]:
	var drivers: Array = SHOP.driver.map(func(i: Dictionary) -> String: return i.id)
	var paints: Array = SHOP.paint.map(func(i: Dictionary) -> String: return i.id)
	drivers.erase(using.driver)
	paints.erase(using.paint)
	drivers.shuffle()
	paints.shuffle()
	var out: Array[Dictionary] = []
	for i in count:
		out.append(look_of({ "driver": drivers[i % drivers.size()], "car": SHOP.car.pick_random().id, "paint": paints[i % paints.size()] }))
	return out


## Buys it if needed, then uses it. Returns false if you can't afford it.
static func buy_or_use(kind: String, item: Dictionary) -> bool:
	if not owned.has(item.id):
		if coins < item.price:
			return false
		coins -= item.price
		owned.append(item.id)
	using[kind] = item.id
	save()
	return true
