class_name PlayerInput
extends Node
## Turns swipes, double taps and keys into RaceSim commands. The mouse works as a finger too
## (Project Settings > Input Devices > Emulate Touch From Mouse).

signal commanded(command: RaceSim.Command)

const SWIPE_PIXELS := 34.0 ## In 540-wide units, so it feels the same on every phone.

const DOUBLE_TAP_SECONDS := 0.35

const KEYS := {
	KEY_A: RaceSim.Command.LEFT, KEY_LEFT: RaceSim.Command.LEFT,
	KEY_D: RaceSim.Command.RIGHT, KEY_RIGHT: RaceSim.Command.RIGHT,
	KEY_W: RaceSim.Command.UP, KEY_UP: RaceSim.Command.UP, KEY_SPACE: RaceSim.Command.UP,
	KEY_S: RaceSim.Command.DOWN, KEY_DOWN: RaceSim.Command.DOWN,
	KEY_E: RaceSim.Command.USE, KEY_SHIFT: RaceSim.Command.USE, KEY_ENTER: RaceSim.Command.USE,
}

var _last_tap := -10.0
var _starts := {} # Finger index -> where its swipe began.


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_starts[event.index] = event.position
		elif _starts.erase(event.index):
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
		var move: Vector2 = event.position - _starts[event.index]
		if move.length() < SWIPE_PIXELS:
			return
		# Fires mid-swipe (no waiting for the finger to lift), once per swipe.
		_starts.erase(event.index)
		if absf(move.x) > absf(move.y):
			commanded.emit(RaceSim.Command.RIGHT if move.x > 0.0 else RaceSim.Command.LEFT)
		else:
			commanded.emit(RaceSim.Command.DOWN if move.y > 0.0 else RaceSim.Command.UP)
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if KEYS.has(key):
			commanded.emit(KEYS[key])
