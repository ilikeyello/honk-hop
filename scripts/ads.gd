class_name Ads
extends CanvasLayer
## A stand-in for a real video ad: a test screen you have to sit through.
## NO REAL ADS YET: that needs an ad company's plugin in the App Store version.
## Then `watch` should show their video, and call `done` only if it was watched
## to the end.

const SECONDS := 5.0

var _left := SECONDS
var _done: Callable
var _count: Label
var _close: Button


## Shows an ad on top of everything. `done` runs when it's been watched.
static func watch(host: Node, done: Callable) -> void:
	if SaveData.bought.has("no_ads"): # Paid for no ads? Then it's free.
		done.call()
		return
	var ad := Ads.new()
	ad._done = done
	host.add_child(ad)


func _ready() -> void:
	layer = 30
	var back := ColorRect.new()
	back.color = Palette.INK
	back.theme = UiTheme.get_theme()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var col := UiKit.column(18)
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	back.add_child(col)
	col.add_child(UiKit.picture("ad", 220))
	for line: Array in [["TEST AD", 54, Palette.YELLOW], ["A real video ad goes here\nwhen the game is in the App Store.", 24, Palette.WHITE]]:
		var words := UiKit.text(line[0], line[1], line[2])
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(words)
	_count = UiKit.text("", 60)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_count)
	_close = UiKit.button("Keep going!", 36, UiKit.GREEN, func() -> void:
		_done.call()
		queue_free(), 6.0)
	_close.custom_minimum_size = Vector2(330, 92)
	_close.modulate.a = 0.0
	_close.disabled = true
	col.add_child(_close)


func _process(dt: float) -> void:
	_left -= dt
	_count.text = str(ceili(maxf(_left, 0.0))) if _left > 0.0 else ""
	if _left <= 0.0 and _close.disabled:
		_close.disabled = false
		_close.modulate.a = 1.0
