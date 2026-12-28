class_name PlayerInput
extends Node
## Turns swipes, double taps and keys into RaceSim commands. The mouse works as a finger too
## (Project Settings > Input Devices > Emulate Touch From Mouse).

signal commanded(command: RaceSim.Command)

const SWIPE_PIXELS := 24.0 ## In 540-wide units, so it feels the same on every phone.
const NEXT_PIXELS := 34.0  ## For another swipe without lifting the finger.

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


func _ready() -> void:
	Input.use_accumulated_input = false # Every tiny finger move, right away.


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_starts[event.index] = event.position
			_last.erase(event.index)
		elif _starts.erase(event.index) and not _last.has(event.index):
			# Lifted without swiping = a tap. Two quick taps use the power-up.
			var now := Time.get_ticks_msec() / 1000.0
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
		var had: Vector2 = _last.get(event.index, Vector2.ZERO)
		if had != Vector2.ZERO and _direction(event.relative) == had:
			_starts[event.index] = event.position # Still the same swipe.
			return
		var move: Vector2 = event.position - _starts[event.index]
		if move.length() < (SWIPE_PIXELS if had == Vector2.ZERO else NEXT_PIXELS):
			return
		var dir := _direction(move)
		_starts[event.index] = event.position
		if dir == had:
			return
		_last[event.index] = dir
		commanded.emit(MOVES[dir])
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if KEYS.has(key):
			commanded.emit(KEYS[key])


func _direction(move: Vector2) -> Vector2:
	if absf(move.x) > absf(move.y):
		return Vector2.RIGHT if move.x > 0.0 else Vector2.LEFT
	return Vector2.DOWN if move.y > 0.0 else Vector2.UP
