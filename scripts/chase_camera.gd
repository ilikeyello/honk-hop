class_name ChaseCamera
extends Camera3D
## Portrait chase camera. It rides the track behind the player, so all three
## lanes stay in view through bends and over hills.

const LOOK_AHEAD := 11.0

var _x := 0.0
var _h := 0.0
var _stretch := 0.0
var _shake := 0.0
var _punch := 0.0
var _drop := 0.0


func _ready() -> void:
	keep_aspect = Camera3D.KEEP_WIDTH
	fov = Tuning.num("camera_fov") ## Left-to-right angle, so the lanes fit any phone.
	near = 0.2
	far = 600.0
	current = true


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func punch(amount: float) -> void:
	_punch = maxf(_punch, amount)


## `intro` goes 0 -> 1: starts in front of the karts, swings round behind.
## `outro` is seconds since the player finished (0 = still racing).
func follow(track: Track, distance: float, lane: float, height: float, boosting: bool, intro: float, outro: float, dt: float) -> void:
	_x = lerpf(_x, lane * Track.LANE_WIDTH * 0.55, 1.0 - exp(-9.0 * dt))
	_h = lerpf(_h, height * lerpf(0.4, 0.85, smoothstep(1.7, 2.9, height)), 1.0 - exp(-7.0 * dt))
	_stretch = lerpf(_stretch, 1.0 if boosting else 0.0, 1.0 - exp(-6.0 * dt))
	_punch = move_toward(_punch, 0.0, 22.0 * dt)
	_shake = move_toward(_shake, 0.0, 1.6 * dt)

	var up := Tuning.num("camera_height")
	var back := Tuning.num("camera_back") + _stretch * 0.9
	var eye := track.sample(distance - back, _x, up + _h).origin
	var target := track.sample(distance + LOOK_AHEAD, _x * 0.7, 0.9 + _h).origin

	var kart_frame := track.sample(distance, lane * Track.LANE_WIDTH, height)
	if intro < 1.0:
		var k := smoothstep(0.0, 1.0, intro)
		var pack := track.sample(distance + 4.0)
		var angle := lerpf(-0.45, -PI, k)
		var orbit := pack * Vector3(sin(angle) * 9.0, lerpf(2.4, up + 1.0, k), -cos(angle) * 9.5)
		var blend := smoothstep(0.65, 1.0, intro)
		eye = orbit.lerp(eye, blend)
		target = (pack * Vector3(0, 1.0, 0)).lerp(target, blend)
	elif outro > 0.0:
		var k := smoothstep(0.0, 1.6, outro)
		var angle := lerpf(PI, 0.0, k) + maxf(0.0, outro - 1.6) * 0.35
		var orbit := kart_frame * Vector3(sin(angle) * 6.0, 2.6, -cos(angle) * 6.0)
		var look := kart_frame * Vector3(0, -2.4, 0)
		eye = eye.lerp(orbit, smoothstep(0.0, 0.7, outro))
		target = target.lerp(look, smoothstep(0.0, 0.7, outro))

	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.35
	look_at_from_position(eye + jitter, target + jitter * 0.5, Vector3.UP)
	fov = Tuning.num("camera_fov") + _stretch * 6.0 + _punch


## Slow beauty shot of one kart from the front, used behind the start page.
## `drop` aims lower, which moves the kart up the screen (for the shop).
func show_off(track: Track, distance: float, lane: float, height: float, drop: float, clock: float) -> void:
	_drop = lerpf(_drop, drop, 0.08)
	var kart := track.sample(distance, lane * Track.LANE_WIDTH, height)
	var angle := sin(clock * 0.4) * 0.55 + 0.25
	var reach := 5.4 + _drop * 3.0
	var eye := kart * Vector3(sin(angle) * reach - lane * 1.5, 2.3 + _drop * 1.2, -cos(angle) * reach)
	look_at_from_position(eye, kart * Vector3(0, 0.75 - _drop * 3.4, 0), Vector3.UP)
	fov = 46.0
