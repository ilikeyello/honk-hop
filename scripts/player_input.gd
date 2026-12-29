class_name PlayerInput
extends Node
## Turns swipes, double taps and keys into RaceSim commands. The mouse works as a finger too
## (Project Settings > Input Devices > Emulate Touch From Mouse).

signal commanded(command: RaceSim.Command)

# In 540-wide units, so it feels the same on every phone.
const SWIPE_PIXELS := 11.0 ## A clear, straight flick this long is enough...
const UNSURE_PIXELS := 22.0 ## ...a slanted one has to be this long, to be sure what you mean.
const NEXT_PIXELS := 22.0  ## For another swipe without lifting the finger.
const STRAIGHT := 1.6      ## "Clear" = this many times longer one way than the other.
const REST := 0.09         ## Seconds a finger has to rest before the same swipe counts again.
const SLOW := 0.16         ## A flick takes less than this. Slower is just a finger that drifts.

const DOUBLE_TAP_SECONDS := 0.35

const KEYS := {
	KEY_A: RaceSim.Command.LEFT, KEY_LEFT: RaceSim.Command.LEFT,
	KEY_D: RaceSim.Command.RIGHT, KEY_RIGHT: RaceSim.Command.RIGHT,
	KEY_W: RaceSim.Command.UP, KEY_UP: RaceSim.Command.UP, KEY_SPACE: RaceSim.Command.UP,
	KEY_S: RaceSim.Command.DOWN, KEY_DOWN: RaceSim.Command.DOWN,
	KEY_E: RaceSim.Command.USE, KEY_SHIFT: RaceSim.Command.USE, KEY_ENTER: RaceSim.Command.USE,
}

const MOVES := {
	Vector2.LEFT: RaceSim.Command.LEFT, Vector2.RIGHT: RaceSim.Command.RIGHT,
	Vector2.UP: RaceSim.Command.UP, Vector2.DOWN: RaceSim.Command.DOWN,
}

var _last_tap := -10.0
var _starts := {} # Finger index -> where its swipe began.
var _last := {}   # Finger index -> direction it already swiped.
var _began := {}  # Finger index -> when that swipe began, in seconds.
var _seen := {}   # Finger index -> when it last moved.
var _swiped := {} # Fingers that did something. Lifting them isn't a tap.


func _ready() -> void:
	Input.use_accumulated_input = false # Every tiny finger move, right away.


func _unhandled_input(event: InputEvent) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if event is InputEventScreenTouch:
		if event.pressed:
			_starts[event.index] = event.position
			_began[event.index] = now
			_seen[event.index] = now
			_last.erase(event.index)
			_swiped.erase(event.index)
		elif _starts.erase(event.index) and not _swiped.has(event.index):
			# Lifted without swiping = a tap. Two quick taps use the power-up.
			if now - _last_tap < DOUBLE_TAP_SECONDS:
				_last_tap = -10.0
				commanded.emit(RaceSim.Command.USE)
			else:
				_last_tap = now
	elif event is InputEventScreenDrag:
		if not _starts.has(event.index):
			return
		# Fires mid-swipe, no waiting for the finger to lift. Keep going in a new
		# direction (up, then straight down) and the next move fires too.
		if now - _seen[event.index] > REST: # It rested on the glass: a fresh start.
			_last.erase(event.index)
			_starts[event.index] = event.position - event.relative
			_began[event.index] = now
		_seen[event.index] = now
		var had: Vector2 = _last.get(event.index, Vector2.ZERO)
		if had != Vector2.ZERO and _direction(event.relative) == had:
			_starts[event.index] = event.position # Still the same swipe.
			_began[event.index] = now
			return
		var move: Vector2 = event.position - _starts[event.index]
		var wide := maxf(absf(move.x), absf(move.y))
		var clear := wide >= STRAIGHT * minf(absf(move.x), absf(move.y))
		if wide < (NEXT_PIXELS if had != Vector2.ZERO else SWIPE_PIXELS if clear else UNSURE_PIXELS):
			if now - _began[event.index] > SLOW:
				_starts[event.index] = event.position
				_began[event.index] = now
			return
		var dir := _direction(move)
		_starts[event.index] = event.position
		_began[event.index] = now
		if dir == had:
			return
		_last[event.index] = dir
		_swiped[event.index] = true
		commanded.emit(MOVES[dir])
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if KEYS.has(key):
			commanded.emit(KEYS[key])


func _direction(move: Vector2) -> Vector2:
	if absf(move.x) > absf(move.y):
		return Vector2.RIGHT if move.x > 0.0 else Vector2.LEFT
	return Vector2.DOWN if move.y > 0.0 else Vector2.UP
