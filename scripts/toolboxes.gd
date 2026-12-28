class_name Toolboxes
## The Mystery Toolboxes: what they cost and what can be inside.
## Every toolbox holds one thing: something for the garage, or coins.

## `odds` = percent for Common, Rare, Epic, Legendary.
## `coins` = [how many, percent], small to big.
## Everything in one toolbox adds up to 100.
const ALL: Array[Dictionary] = [
	{ "name": "Basic", "price": 250, "icon": "toolbox", "color": Color("ff4b4b"), "mark": Color("ffd23f"),
		"odds": [40.0, 12.5, 2.4, 0.1], "coins": [[50, 25.0], [120, 15.0], [300, 5.0]] },
	{ "name": "Rare", "price": 1000, "icon": "toolbox_rare", "color": Color("3f8cff"), "mark": Color("ffffff"),
		"odds": [30.0, 26.0, 6.6, 0.4], "coins": [[250, 20.0], [500, 12.0], [1200, 5.0]] },
	{ "name": "Epic", "price": 3000, "icon": "toolbox_epic", "color": Color("a45bff"), "mark": Color("ffd23f"),
		"odds": [10.0, 40.0, 17.0, 1.0], "coins": [[800, 18.0], [1500, 10.0], [3500, 4.0]] },
	{ "name": "Golden", "price": 8000, "icon": "toolbox_gold", "color": Color("ffc021"), "mark": Color("ffffff"),
		"odds": [0.0, 42.0, 29.5, 2.5], "coins": [[2000, 15.0], [4000, 8.0], [10000, 3.0]] },
]


## Coins you get when you already have the item: Common, Rare, Epic, Legendary.
const AGAIN: Array[int] = [30, 100, 400, 1500]


## Everything a toolbox can hold: no starter gear, and styles only for drivers you have.
static func pool(rarity: int) -> Array:
	return Catalog.all_ids().map(func(id: String) -> Dictionary: return Catalog.find(id)).filter(func(item: Dictionary) -> bool:
		return item.rarity == rarity and item.id not in Catalog.START.values() and (item.kind != "style" or SaveData.owned.has(item.driver)))


static func have_all() -> bool:
	return SaveData.owned.size() >= Catalog.all_ids().size()


## The chances: [[what, percent], ...]. `what` is a rarity (0 to 3) or
## { "coins": how many, "size": 0 to 2 }. The info pop-up shows exactly this.
static func chances(box: int) -> Array:
	var info := ALL[box]
	var out := []
	for rarity in 4:
		if info.odds[rarity] > 0.0:
			out.append([rarity, info.odds[rarity]])
	for i in info.coins.size():
		out.append([{ "coins": info.coins[i][0], "size": i }, info.coins[i][1]])
	return out


## Free ones (from levels and gifts) are always Basic.
static func is_free(box: int) -> bool:
	return box == 0 and SaveData.boxes > 0


static func can_open(box: int) -> bool:
	return is_free(box) or (SaveData.can_pay(ALL[box].price) and not have_all())


## Pays for it and returns what was inside: an item from the Catalog, or
## { "coins": 120, "size": 1 }. {} if you can't open it.
## An item you already had also has `again`: the coins you got instead.
static func open(box: int) -> Dictionary:
	if not can_open(box):
		return {}
	if is_free(box):
		SaveData.boxes -= 1
	else:
		SaveData.pay(ALL[box].price)
	var list := chances(box)
	var pick := randf() * 100.0
	var what: Variant = list[-1][0]
	for entry: Array in list:
		pick -= entry[1]
		if pick < 0.0:
			what = entry[0]
			break
	var found: Dictionary
	if what is Dictionary:
		found = what
		SaveData.coins += found.coins
	else:
		found = pool(what).pick_random()
		if SaveData.owned.has(found.id):
			found = found.duplicate()
			found.again = AGAIN[what]
			SaveData.coins += found.again
		else:
			SaveData.owned.append(found.id)
	SaveData.save()
	return found
