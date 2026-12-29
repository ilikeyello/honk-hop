class_name Items
## The power-ups. The further back you are, the better the stuff you get.

enum Kind { TURBO, ROCKET, SHIELD, GLOVE, SPILL, HORN, SPRINGS, MAGNET, PAINT, DRONE, HOOK }

const NAMES: Array[String] = ["TURBO", "ROCKET", "SHIELD", "GLOVE", "OIL SPILL", "MEGA HONK",
	"SPRINGS", "COIN MAGNET", "PAINT BALLOON", "DRONE", "GRAPPLE"]
const MODELS: Array[String] = ["turbo", "rocket", "shield", "glove", "spill", "horn",
	"spring", "magnet", "paint", "drone", "hook"]

const TURBO_TIME := 1.7
const ROCKET_TIME := 2.8
const ROCKET_SPEED := 41.0
const SHIELD_TIME := 9.0
const SPRING_TIME := 9.0
const SPRING_JUMP := 1.42      ## Times normal jump: high enough for a bus roof.
const MAGNET_TIME := 9.0
const PAINT_TIME := 4.0

## Power-ups that run for a while: their time and the colour of their bar.
const TIMES := { Kind.TURBO: TURBO_TIME, Kind.ROCKET: ROCKET_TIME, Kind.SHIELD: SHIELD_TIME, Kind.SPRINGS: SPRING_TIME, Kind.MAGNET: MAGNET_TIME }
const COLORS := { Kind.TURBO: Color("ff8a2b"), Kind.ROCKET: Color("ff4d4d"), Kind.SHIELD: Color("3dfff0"), Kind.SPRINGS: Color("a6ec3b"), Kind.MAGNET: Color("ff4f8b") }

## Power-ups that go after somebody: how far they can lock on, in metres.
## GLOVE, PAINT and HOOK pick the next racer ahead. DRONE picks the leader.
## HORN picks everybody in reach.
const ATTACK_REACH := { Kind.GLOVE: 90.0, Kind.PAINT: 90.0, Kind.HOOK: 70.0, Kind.DRONE: 9999.0, Kind.HORN: 60.0 }

## Chances from first (1) to last (4), in the same order as Kind:
## turbo, rocket, shield, glove, spill, horn, springs, magnet, paint, drone, hook
const CHANCES := {
	1: [10, 0, 30, 0, 32, 0, 14, 14, 0, 0, 0],
	2: [18, 0, 14, 16, 12, 0, 12, 8, 12, 0, 8],
	3: [18, 6, 6, 16, 0, 10, 10, 4, 12, 8, 10],
	4: [18, 18, 0, 12, 0, 14, 10, 0, 8, 10, 10],
}
## All alone (Escape): things that help you, and things to throw at the police.
const SOLO: Array = [20, 10, 20, 8, 20, 7, 15, 18, 8, 6, 6]


## What's running on this racer right now: { Kind: seconds left }.
static func running(r: RacerState) -> Dictionary:
	var out := {}
	for pair: Array in [[Kind.TURBO, minf(r.turbo_time, r.boost_time)], [Kind.ROCKET, r.rocket_time], [Kind.SHIELD, r.shield_time], [Kind.SPRINGS, r.spring_time], [Kind.MAGNET, r.magnet_time]]:
		if pair[1] > 0.0:
			out[pair[0]] = pair[1]
	return out


## Runs for a while. In Escape these start by themselves; the others wait in
## your slot for the police.
static func is_timed(kind: int) -> bool:
	return TIMES.has(kind)


static func is_attack(kind: int) -> bool:
	return ATTACK_REACH.has(kind)


## `behind` = metres to the leader. A big gap makes a rocket much more likely.
static func roll(place: int, racer_count: int, behind: float, rng: RandomNumberGenerator, pool: Array = []) -> Kind:
	# Stretch the four rows of the table over any number of racers.
	var row := 1 if racer_count < 2 else 1 + roundi(3.0 * (place - 1) / (racer_count - 1))
	var chances: Array = SOLO.duplicate() if racer_count < 2 else CHANCES[row].duplicate()
	if row >= 3:
		chances[Kind.ROCKET] *= clampf(behind / 35.0, 0.2, 3.0)
	for i in chances.size():
		if not pool.is_empty() and not pool.has(i):
			chances[i] = 0 # Not unlocked yet.
	var total := 0.0
	for c: float in chances:
		total += c
	var pick := rng.randf() * total
	for i in chances.size():
		pick -= chances[i]
		if pick <= 0.0:
			return i as Kind
	return Kind.TURBO
