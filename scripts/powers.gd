class_name Powers
## Which power-ups you own and how far you've upgraded them.
## You start with three. The rest cost coins, and so does making them last longer.
## Wrenches from Escape work too, but you need a lot more of them.

const START: Array[int] = [Items.Kind.TURBO, Items.Kind.SHIELD, Items.Kind.MAGNET]
## What unlocking costs. The shop shows them in this order.
const PRICES := {
	Items.Kind.SPILL: 750, Items.Kind.SPRINGS: 1500, Items.Kind.GLOVE: 2500, Items.Kind.PAINT: 4000,
	Items.Kind.HOOK: 6000, Items.Kind.HORN: 9000, Items.Kind.DRONE: 13000, Items.Kind.ROCKET: 20000,
}
const UPGRADES: Array[int] = [500, 1500, 5000, 15000, 40000]
const WRENCHES := 3 ## Everything costs this many times more in wrenches.
const LONGER := 0.1 ## Every upgrade: 10% more time.

const INFO := {
	Items.Kind.TURBO: ["Turbo", "Zoom! A big burst of speed."],
	Items.Kind.SHIELD: ["Shield", "Blocks one hit or crash."],
	Items.Kind.MAGNET: ["Coin Magnet", "Coins fly right to you."],
	Items.Kind.SPILL: ["Oil Spill", "Drop it. Watch them slip."],
	Items.Kind.SPRINGS: ["Springs", "Jump up to a bus roof."],
	Items.Kind.GLOVE: ["Boxing Glove", "Punches the racer ahead."],
	Items.Kind.PAINT: ["Paint Balloon", "Splat! They can't see a thing."],
	Items.Kind.HOOK: ["Grapple", "Pulls you up to the racer ahead."],
	Items.Kind.HORN: ["Mega Honk", "Blasts everybody close to you."],
	Items.Kind.DRONE: ["Drone", "Hunts down whoever is first."],
	Items.Kind.ROCKET: ["Rocket", "Ride it over everybody."],
}


static func all() -> Array:
	return START + PRICES.keys()


static func has(kind: int) -> bool:
	return SaveData.powers.has(Items.MODELS[kind])


static func level(kind: int) -> int:
	return SaveData.powers.get(Items.MODELS[kind], 0)


## Only power-ups that run for a while can last longer.
static func can_upgrade(kind: int) -> bool:
	return Items.TIMES.has(kind) or kind == Items.Kind.PAINT


## What the next step costs. 0 = nothing left to buy.
static func price(kind: int) -> int:
	if not has(kind):
		return PRICES[kind]
	return UPGRADES[level(kind)] if can_upgrade(kind) and level(kind) < UPGRADES.size() else 0


## Unlocks it, or makes it last longer. False if you can't pay.
static func buy(kind: int, in_wrenches := false) -> bool:
	if price(kind) == 0 or not SaveData.pay(price(kind) * (WRENCHES if in_wrenches else 1), in_wrenches):
		return false
	SaveData.powers[Items.MODELS[kind]] = level(kind) + 1 if has(kind) else 0
	SaveData.save()
	return true


## Seconds it lasts for you.
static func seconds(kind: int) -> float:
	return Items.TIMES.get(kind, Items.PAINT_TIME) * (1.0 + LONGER * level(kind))


## Everything you own, for the boxes on the road.
static func owned() -> Array:
	return all().filter(has)


## The same for Escape. Oil is always in there: you need something for the police.
static func for_escape() -> Array:
	return owned() if has(Items.Kind.SPILL) else owned() + [Items.Kind.SPILL]


## Do you own anything that goes after other racers?
static func can_attack() -> bool:
	return owned().any(Items.is_attack)


## How much longer yours last: { Kind: times normal }.
static func bonuses() -> Dictionary:
	var out := {}
	for kind: int in owned():
		if level(kind) > 0:
			out[kind] = 1.0 + LONGER * level(kind)
	return out
