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
var streak := 0                  ## Obstacles rows dodged since the last crash. Makes you faster.
var next_row := 0                ## Next course row to pass.
var spoiled_row := -1            ## Row you crashed in: it doesn't count as dodged.
var ram_time := 0.0              ## While above zero, bumping a rival spins them.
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
var high_jump := false           ## In the air from a spring jump.
var touched := {}                ## Feature id -> race time, stops double hits.
var finish_time := -1.0
var place := 1


func set_state(new_state: State) -> void:
	state = new_state
	state_time = 0.0


func is_stunned() -> bool:
	return state == State.SPIN or state == State.FLAT


func to_packet() -> Array:
	return [track_distance, lane_index, height, speed, state, item, effects]


func apply_packet(p: Array) -> void:
	prev_distance = track_distance
	prev_height = height
	track_distance = p[0]
	lane_index = p[1]
	height = p[2]
	speed = p[3]
	if state != p[4]:
		set_state(p[4])
	item = p[5]
	effects = p[6]
