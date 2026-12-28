class_name Perks
extends RefCounted
## What a racer's body, wheels and driver do. Plain numbers for race_sim.gd.
## 1.0 = normal.

var top_speed := 1.0
var accel := 1.0
var crash_time := 1.0
var turbo_time := 1.0
var ramp_time := 1.0
var pad_time := 1.0
var shield_time := 1.0
var timed := 1.0          ## Springs and Coin Magnet.
var draft := 1.0          ## How fast the slipstream charges.
var jump := 1.0           ## Jump height.
var reaction := 1.0       ## Time to dodge attacks.
var paint_proof := false
var oil_proof := false
var hidden := false       ## Drones can't lock on.
var start_shield := false
var head_boost := false   ## Landing on a head gives a little push.
var squash_boost := false ## So does squashing somebody.
var coins := false        ## Every 4th coin counts double.


## How much longer power-ups last: { Items.Kind: times normal }.
var longer := {}
## Which power-ups the boxes can give. Empty = all of them.
var pool: Array = []


static func of(look: Dictionary) -> Perks:
	var out := Perks.new()
	for id: String in [look.car, look.wheels, look.driver]:
		var perks: Dictionary = Catalog.find(id).get("perks", {})
		for key: String in perks:
			out.set(key, perks[key])
	return out
