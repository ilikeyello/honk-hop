class_name Sfx
extends Node
## Plays the little .wav files. A few players take turns so sounds can overlap.

const SOUNDS := {
	&"whoosh": preload("res://audio/whoosh.wav"),
	&"boing": preload("res://audio/boing.wav"),
	&"bonk": preload("res://audio/bonk.wav"),
	&"boost": preload("res://audio/boost.wav"),
	&"splat": preload("res://audio/splat.wav"),
	&"slam": preload("res://audio/slam.wav"),
	&"beep": preload("res://audio/beep.wav"),
	&"honk": preload("res://audio/honk.wav"),
	&"fanfare": preload("res://audio/fanfare.wav"),
	&"pickup": preload("res://audio/pickup.wav"),
	&"launch": preload("res://audio/launch.wav"),
	&"rocket": preload("res://audio/rocket.wav"),
	&"megahonk": preload("res://audio/megahonk.wav"),
	&"ting": preload("res://audio/ting.wav"),
	&"coin": preload("res://audio/coin.wav"),
	&"perfect": preload("res://audio/perfect.wav"),
	&"warn": preload("res://audio/warn.wav"),
	&"horn_pass": preload("res://audio/horn_pass.wav"),
	&"tick": preload("res://audio/tick.wav"),
	&"lock": preload("res://audio/lock.wav"),
	&"wind": preload("res://audio/wind.wav"),
	&"womp": preload("res://audio/womp.wav"),
	&"smash": preload("res://audio/smash.wav"),
	&"clang": preload("res://audio/clang.wav"),
	&"siren": preload("res://audio/siren.wav"),
	&"screech": preload("res://audio/screech.wav"),
}

var muted := false

var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(sound: StringName, volume := 1.0, pitch := 1.0) -> void:
	if muted or volume < 0.05:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = SOUNDS[sound]
	p.volume_db = linear_to_db(volume)
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()
