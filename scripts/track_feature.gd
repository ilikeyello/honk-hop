class_name TrackFeature
extends RefCounted
## One thing on the road. It always stays in its own lane.
## track.gd draws it, race_sim.gd decides what happens when a racer meets it.

enum Kind {
	CONES, BARRICADE, BARREL, BOOM, BOXES, OIL, # Jump.
	PIPE,                                       # Jump or duck.
	SIGN,                                       # Duck only.
	CLOSED, DUMPSTER, BOLLARDS,                 # Go around.
	CAR, BUS,                                   # Go around, or drive on the roof!
	PAD, RAMP, ITEM, SPILL,
}
enum Solve { NONE, JUMP, EITHER, DUCK, AROUND }

const LANE_WIDTH := 2.8

## A plain ramp: drive up, fall off the end.
const RAMP_LENGTH := 8.0
const RAMP_HEIGHT := 1.6
## Swipe up inside this last part (the glowing arrows) for a perfect launch.
const RAMP_ZONE := 4.0

## Traffic you can drive on top of. A normal jump reaches a car roof.
## A bus roof needs a perfect ramp launch.
const ROOFS := { Kind.CAR: 1.45, Kind.BUS: 2.9 }

## Coming down on top of something is never a crash. How far below the top
## (in metres) still counts as "on top" while you're falling.
const TOP_GRACE := 0.7
const ROOF_GRACE := 0.6
const ROOF_GRACE_FALLING := 0.85

## Good enough! This much (of the height, and in metres) can be missing.
const CLOSE_ENOUGH := 0.35
const CLOSE_ENOUGH_MAX := 0.35

## Moving traffic pulls away when the first racer gets this close, drives on for
## a while and then parks. That way nobody meets a car in the wrong place.
const START_AHEAD := 45.0
const DRIVE_DISTANCE := 62.0

const HALF_LENGTHS := {
	Kind.CONES: 0.4, Kind.BARRICADE: 0.25, Kind.BARREL: 0.6, Kind.BOOM: 0.2, Kind.BOXES: 0.45, Kind.OIL: 0.9,
	Kind.PIPE: 0.2, Kind.SIGN: 0.2, Kind.CLOSED: 0.3, Kind.DUMPSTER: 0.7, Kind.BOLLARDS: 0.3,
	Kind.CAR: 2.15, Kind.BUS: 6.0,
	Kind.PAD: 1.6, Kind.RAMP: RAMP_LENGTH / 2.0, Kind.ITEM: 0.5, Kind.SPILL: 0.8,
}
## You clear it when your wheels are at least this high.
const CLEAR_HEIGHTS := {
	Kind.CONES: 0.8, Kind.BARRICADE: 0.85, Kind.BARREL: 1.05, Kind.BOOM: 0.75, Kind.BOXES: 0.9, Kind.OIL: 0.15,
	Kind.PIPE: 1.25, Kind.SIGN: 3.4, Kind.CLOSED: 2.3, Kind.DUMPSTER: 2.0, Kind.BOLLARDS: 2.0,
	Kind.CAR: 1.45, Kind.BUS: 2.9, Kind.SPILL: 0.15,
}
const SOLVES := {
	Kind.CONES: Solve.JUMP, Kind.BARRICADE: Solve.JUMP, Kind.BARREL: Solve.JUMP, Kind.BOOM: Solve.JUMP,
	Kind.BOXES: Solve.JUMP, Kind.OIL: Solve.JUMP, Kind.SPILL: Solve.JUMP, Kind.CAR: Solve.JUMP,
	Kind.PIPE: Solve.EITHER, Kind.SIGN: Solve.DUCK,
	Kind.CLOSED: Solve.AROUND, Kind.DUMPSTER: Solve.AROUND, Kind.BOLLARDS: Solve.AROUND, Kind.BUS: Solve.AROUND,
}
## Surprises wake up when a racer gets this many seconds away.
const WAKE_SECONDS := { Kind.BOLLARDS: 0.9, Kind.BOOM: 0.95, Kind.BARREL: 1.1 }
const WAKE_SPEED := { Kind.BOLLARDS: 4.5, Kind.BOOM: 3.0, Kind.BARREL: 0.8 }
const ROLL_DISTANCE := 9.0

## Obstacles you can choose in the Debug screen.
const HAZARDS := {
	Kind.CONES: "Cones", Kind.BARRICADE: "Barricade (jump)", Kind.BARREL: "Rolling barrel", Kind.BOOM: "Falling barrier",
	Kind.BOXES: "Boxes", Kind.OIL: "Oil", Kind.PIPE: "Pipe (jump or duck)", Kind.SIGN: "Sign (duck only)",
	Kind.CLOSED: "Road closed", Kind.DUMPSTER: "Dumpster", Kind.BOLLARDS: "Pop-up posts", Kind.CAR: "Cars", Kind.BUS: "Buses",
}

var id := 0
var kind: Kind
var lane := 0
var row := -1            ## Which row of the course it belongs to. Moving traffic has none.
var piece := -1          ## Which piece of the course it belongs to.
var drive := 0           ## 1 = drives along with you, -1 = comes at you, 0 = parked.
var driven := 0.0        ## Metres it has moved so far.
var speed := 0.0         ## Metres per second right now (negative = towards you).
var started := -1.0      ## Race time when it pulled away.
var starts_at := 0.0     ## The first racer to get here makes it go.
var distance := 0.0
var base := 0.0          ## Height of what it stands on (a bus roof, for example).
var half_length := 0.5
var awake := 0.0         ## Surprises: 0 = asleep, 1 = fully up / down / rolled.
var gone_until := -1.0   ## Race time when a taken box or smashed crate returns.
var node: Node3D
var moving_part: Node3D


func _init(new_id: int, new_kind: Kind, new_lane: int, at: float, new_row := -1, stands_on := 0.0) -> void:
	id = new_id
	kind = new_kind
	lane = new_lane
	distance = at
	row = new_row
	base = stands_on
	half_length = HALF_LENGTHS[kind]


func is_hazard() -> bool:
	return SOLVES.has(kind)


func solve() -> Solve:
	return SOLVES.get(kind, Solve.NONE)


func has_roof() -> bool:
	return ROOFS.has(kind)


## Is somebody at this height on top of it (or just about)?
func can_drive_on(height: float, falling := false) -> bool:
	return has_roof() and height >= ROOFS[kind] - (ROOF_GRACE_FALLING if falling else ROOF_GRACE)


func is_cleared_at(height: float) -> bool:
	var top: float = CLEAR_HEIGHTS[kind]
	if solve() == Solve.AROUND: # No jumping over these.
		return height >= top
	return height >= top - minf(top * CLOSE_ENOUGH, CLOSE_ENOUGH_MAX)


## Falling onto it from above? Then you bounce off instead of crashing.
func lands_on_top(height: float) -> bool:
	return not has_roof() and CLEAR_HEIGHTS[kind] > 0.5 and height >= CLEAR_HEIGHTS[kind] - TOP_GRACE


## Moves traffic along. Only depends on race time, like everything else here.
func drive_along(time: float, traffic_speed: float, dt: float) -> void:
	if started < 0.0:
		return
	var t := time - started
	var v := traffic_speed * (1.15 if drive < 0 else 1.0)
	var go := v * (0.5 * t * t if t < 1.0 else t - 0.5) # Pulls away gently...
	var brake_at := DRIVE_DISTANCE - 6.0
	if go > brake_at:
		go = brake_at + 6.0 * (1.0 - exp(-(go - brake_at) / 6.0)) # ...and parks gently.
	speed = (go - driven) / dt * drive
	driven = go


func is_gone(time: float) -> bool:
	return time < gone_until


## Barrels roll towards you, but never leave their lane.
func position_now() -> float:
	if drive != 0:
		return distance + driven * drive
	return distance - awake * ROLL_DISTANCE if kind == Kind.BARREL else distance


## Is it dangerous right now? Hidden posts and raised barriers aren't.
func is_active() -> bool:
	return awake > 0.5 if (kind == Kind.BOLLARDS or kind == Kind.BOOM) else true
