class_name RacerState
extends RefCounted
## Everything the game needs to know about one racer. Players and bots both use
## this. The first seven fields are the "network packet": send those and any
## other machine can draw the kart.

enum Effect { ROCKET = 1, SHIELD = 2, SPRINGS = 4, MAGNET = 8, PAINT = 16, BOOST = 32 }
enum State { GRID, DRIVE, AIR, SLAM, DUCK, SPIN, FLAT }

# --- Synced ---------------------------------------------------------------
var track_distance := 0.0        ## Metres since the start line.
var lane_index := 0              ## -1 left, 0 middle, +1 right.
var height := 0.0                ## Metres above the road.
var speed := 0.0                 ## Metres per second.
var state: State = State.GRID
var item := -1                   ## Items.Kind being held, -1 = nothing.
var effects := 0                 ## What to draw on the car, see Effect.

# --- Local helpers (only the machine running the simulation needs these) ----
var id := 0
var racer_name := ""
var perks := Perks.new()         ## What their car, wheels and driver do.
var turbo_time := 0.0
var pace := 1.0                  ## Bots use this to stay near the player.
var prev_distance := 0.0         ## Last tick, for smooth drawing between ticks.
var prev_height := 0.0
var vertical_speed := 0.0
var grounded := true
var state_time := 0.0
var boost_time := 0.0
var boost_total := 1.0
var boost_speed := 0.0
var draft := 0.0                 ## 0..1 slipstream meter.
var stun_total := 1.0
var rocket_time := 0.0
var shield_time := 0.0
var rubber := 0.0                ## Current catch-up bonus, e.g. 0.05 = 5% faster.
var streak := 0                  ## Obstacle rows dodged since the last crash.
var rolling := 0.0               ## Seconds since the last crash. Slowly makes you faster.
var next_row := 0                ## Next course row to pass.
var spoiled_row := -1            ## Row you crashed in: it doesn't count as dodged.
var ram_time := 0.0              ## While above zero, bumping a rival spins them.
var saved := -1                  ## Escape: a second slot, for the police.
var on_ramp := false             ## Standing on a ramp right now (not on a car!).
var left_ramp := -10.0           ## Race time when you rolled off a ramp.
var start_pressed := -1.0        ## Countdown seconds left when UP was swiped.
var spring_time := 0.0
var magnet_time := 0.0
var paint_time := 0.0            ## Can't see much while above zero.
var last_swap := -10.0           ## Race time of the last lane change (that dodges attacks).
var close_call := -1.0           ## Set when you dodge something at the very last moment.
var safe_time := 0.0             ## Can't be bonked again while above zero.
var bump_cooldown := 0.0
var swipes: Array = []           ## Waiting moves: [command, race time it's forgotten].
var weight := 1.0                ## Heavier = falls faster (plain jumps).
var rolled_off := -10.0          ## Race time when you rolled off a roof.
var rolled_from := 0.0           ## How high that was.
var ducked := -10.0              ## Race time when your last duck ended.
var doom: TrackFeature           ## You're hitting this, but there's still a blink to save yourself.
var doom_at := 0.0
var doom_side := false           ## You slid into it sideways.
var high_jump := false           ## In the air from a spring jump.
var touched := {}                ## Feature id -> race time, stops double hits.
var finish_time := -1.0
var place := 1

# --- Online: somebody else's phone (or the host's bots) drives this one ------
var remote := false
var hold := 0.0                  ## We just did something to them. Wait for their answer.
var off := 0.0                   ## Metres still to slide, to be exactly where they are.
var seen_height := 0.0


func set_state(new_state: State) -> void:
	state = new_state
	state_time = 0.0


func is_stunned() -> bool:
	return state == State.SPIN or state == State.FLAT


func to_packet() -> Array:
	return [snappedf(track_distance, 0.01), lane_index, snappedf(height, 0.01), snappedf(speed, 0.01), int(state), item, effects,
		snappedf(vertical_speed, 0.01), int(grounded), snappedf(weight, 0.01), snappedf(state_time, 0.01), snappedf(stun_total, 0.01), snappedf(finish_time, 0.001)]


## News about a remote racer. `late` = how old it is, in seconds.
func apply_packet(p: Array, late := 0.0) -> void:
	speed = clampf(p[3], 0.0, 80.0)
	off = p[0] + speed * late - track_distance
	if absf(off) > 12.0: # Way off: no point in sliding.
		track_distance += off
		off = 0.0
	item = int(p[5])
	effects = int(p[6])
	finish_time = p[12]
	var now := clampi(int(p[4]), 0, State.size() - 1) as State
	if hold > 0.0 and now != State.SPIN and now != State.FLAT:
		return # They don't know yet what we did to them.
	hold = 0.0
	lane_index = clampi(int(p[1]), -1, 1)
	grounded = p[8] > 0
	weight = p[9]
	vertical_speed = p[7]
	seen_height = maxf(0.0, p[2])
	if is_stunned() and now != State.SPIN and now != State.FLAT:
		safe_time = 1.0
	state = now
	state_time = p[10] + late
	stun_total = maxf(0.1, p[11])
