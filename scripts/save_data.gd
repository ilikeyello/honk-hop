class_name SaveData
## Your coins, XP, what you unlocked and what you're using. Stays on this phone only.

const FILE := "user://save.cfg"
const BOX_PRICE := 150
const PLACE_COINS: Array[int] = [50, 35, 25, 15, 10, 5] ## Prize for 1st, 2nd...

static var coins := 0
static var xp := 0
static var boxes := 0 ## Free toolboxes, one for every level.
static var owned: Array = Catalog.START.values()
static var using := Catalog.START.duplicate()
static var styles := {} ## Driver id -> the style they're wearing.
static var powers := {} ## Power-up -> how many upgrades it has. See Powers.
static var wins := 0
static var gift_at := 0.0 ## When the next free gift is ready (seconds since 1970).
static var bought: Array = [] ## Things paid for with real money. See CoinStore.
static var settings := { "sound": true, "buzz": true }

const GIFT_EVERY := 3.0 * 3600.0


static func load_saved() -> void:
	start_over(false)
	var file := ConfigFile.new()
	if file.load(FILE) != OK:
		return
	coins = file.get_value("save", "coins", 0)
	xp = file.get_value("save", "xp", 0)
	boxes = file.get_value("save", "boxes", 0)
	styles = file.get_value("save", "styles", {})
	powers.merge(file.get_value("save", "powers", {}), true)
	wins = file.get_value("save", "wins", 0)
	gift_at = file.get_value("save", "gift_at", 0.0)
	bought = file.get_value("save", "bought", [])
	settings.merge(file.get_value("save", "settings", {}), true)
	for id: String in file.get_value("save", "owned", []):
		if not owned.has(id) and not Catalog.find(id).is_empty():
			owned.append(id)
	var was: Dictionary = file.get_value("save", "using", {})
	was.merge({ "body": was.get("car", Catalog.START.body) }) # Older saves said "car".
	for kind: String in using:
		if owned.has(was.get(kind, "")):
			using[kind] = was[kind]


static func save() -> void:
	var file := ConfigFile.new()
	for key: String in ["coins", "xp", "boxes", "owned", "using", "styles", "powers", "wins", "gift_at", "bought", "settings"]:
		file.set_value("save", key, { "coins": coins, "xp": xp, "boxes": boxes, "owned": owned, "using": using, "styles": styles, "powers": powers, "wins": wins, "gift_at": gift_at, "bought": bought, "settings": settings }[key])
	file.save(FILE)


## Debug: back to an empty garage and three power-ups. Coins and XP stay.
static func start_over(and_save := true) -> void:
	owned = Catalog.START.values()
	using = Catalog.START.duplicate()
	styles = {}
	powers = {}
	for kind in Powers.START:
		powers[Items.MODELS[kind]] = 0
	if and_save:
		save()


## Debug: everything in the catalog is yours.
static func unlock_all() -> void:
	owned = Catalog.all_ids()
	for kind: int in Powers.all():
		powers[Items.MODELS[kind]] = Powers.level(kind)
	save()


# --- Coins ------------------------------------------------------------------------

static func can_pay(price: int) -> bool:
	return coins >= price or Tuning.on("free_coins")


static func pay(price: int) -> bool:
	if not can_pay(price):
		return false
	if not Tuning.on("free_coins"):
		coins -= price
	return true


## Coins from racing. Counts twice if you bought Double Coins.
static func earn(amount: int) -> int:
	amount *= 2 if bought.has("double_coins") else 1
	coins += amount
	return amount


# --- Free gift --------------------------------------------------------------------

## Seconds until the next gift. 0 = open it now!
static func gift_wait() -> float:
	return clampf(gift_at - Time.get_unix_time_from_system(), 0.0, GIFT_EVERY)


## Opens it: { "coins": 80 } or { "boxes": 1 }.
static func open_gift() -> Dictionary:
	if gift_wait() > 0.0:
		return {}
	gift_at = Time.get_unix_time_from_system() + GIFT_EVERY
	var gift := { "boxes": 1 } if randf() < 0.25 else { "coins": randi_range(5, 15) * 10 }
	coins += gift.get("coins", 0)
	boxes += gift.get("boxes", 0)
	save()
	return gift


# --- Looks ------------------------------------------------------------------------

static func my_look() -> Dictionary:
	return Catalog.look(using.body, using.wheels, using.paint, using.driver, styles.get(using.driver, ""))


## Your look with one thing swapped, to try it on.
static func look_with(item: Dictionary) -> Dictionary:
	var look := my_look()
	match item.kind:
		"body": look.car = item.id
		"wheels": look.wheels = item.id
		"paint":
			look.Paint = item.Paint
			look.Trim = item.Trim
		"driver":
			look.driver = item.id
			look.style = styles.get(item.id, "")
		"style":
			look.driver = item.driver
			look.style = item.id
	return look


static func is_using(item: Dictionary) -> bool:
	if item.kind == "style":
		return using.driver == item.driver and styles.get(item.driver, "") == item.id
	return using[item.kind] == item.id


## Puts it on. Wearing a style also picks its driver.
static func use(item: Dictionary) -> void:
	if not owned.has(item.id):
		return
	if item.kind == "style":
		styles[item.driver] = item.id
		using.driver = item.driver
	else:
		using[item.kind] = item.id
	save()


static func take_style_off() -> void:
	styles.erase(using.driver)
	save()


## Random looks for the bots. Rare things stay special. Never your driver or paint.
static func bot_looks(count: int) -> Array[Dictionary]:
	var drivers := _mixed("driver", using.driver)
	var paints := _mixed("paint", using.paint)
	var out: Array[Dictionary] = []
	for i in count:
		var driver: String = drivers[i % drivers.size()]
		var style := ""
		if randf() < 0.3:
			style = _pick(Catalog.styles_of(driver)).id
		out.append(Catalog.look(_pick(Catalog.ITEMS.body).id, _pick(Catalog.ITEMS.wheels).id, paints[i % paints.size()], driver, style))
	return out


static func _mixed(kind: String, without: String) -> Array:
	var ids: Array = Catalog.ITEMS[kind].map(func(i: Dictionary) -> String: return i.id)
	ids.erase(without)
	ids.shuffle()
	return ids


static func _pick(items: Array) -> Dictionary:
	const WEIGHTS: Array[float] = [1.0, 0.6, 0.3, 0.1]
	var total := 0.0
	for item: Dictionary in items:
		total += WEIGHTS[item.rarity]
	var pick := randf() * total
	for item: Dictionary in items:
		pick -= WEIGHTS[item.rarity]
		if pick <= 0.0:
			return item
	return items[-1]


# --- Mystery Toolbox ----------------------------------------------------------------

## Everything you can still find. Styles only show up for drivers you have.
static func left_to_find() -> Array:
	return Catalog.all_ids().map(func(id: String) -> Dictionary: return Catalog.find(id)).filter(func(item: Dictionary) -> bool:
		return not owned.has(item.id) and (item.kind != "style" or owned.has(item.driver)))


static func can_open() -> bool:
	return not left_to_find().is_empty() and (boxes > 0 or coins >= BOX_PRICE or Tuning.on("free_coins"))


## Pays for a toolbox and returns what was in it ({} if you can't).
static func open_box() -> Dictionary:
	if not can_open():
		return {}
	if boxes > 0:
		boxes -= 1
	elif not Tuning.on("free_coins"):
		coins -= BOX_PRICE
	# First how rare, then which one.
	var pools: Array = [[], [], [], []]
	for item: Dictionary in left_to_find():
		pools[item.rarity].append(item)
	var total := 0
	for r in 4:
		total += Catalog.ODDS[r] if not pools[r].is_empty() else 0
	var pick := randi() % total
	for r in 4:
		if pools[r].is_empty():
			continue
		pick -= Catalog.ODDS[r]
		if pick < 0:
			var found: Dictionary = pools[r].pick_random()
			owned.append(found.id)
			save()
			return found
	return {}


# --- Levels -------------------------------------------------------------------------

## [level, XP into this level, XP needed for the next one]
static func level_at(total: float) -> Array:
	var level := 1
	var need := 100.0
	while total >= need:
		total -= need
		level += 1
		need += 40.0
	return [level, total, need]


## XP after a race. Fancy driver styles give more. Every level = a free toolbox.
static func add_race_xp(beaten: int, clean_rows: int) -> void:
	var bonus: float = Catalog.find(styles.get(using.driver, "")).get("xp", 0.0)
	var before: int = level_at(xp)[0]
	xp += roundi((40.0 + 15.0 * beaten + 0.5 * clean_rows) * (1.0 + bonus))
	boxes += level_at(xp)[0] - before
