class_name Iris
extends CanvasLayer
## Old cartoon trick: a circle closes, the scene changes, the circle opens.

const CLOSE_TIME := 0.32

var _open := 1.0: # 1 = nothing covered, 0 = all dark.
	set(value):
		_open = value
		_sheet.queue_redraw()
var _sheet := Control.new()


func _ready() -> void:
	layer = 20
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_circle)
	add_child(_sheet)


func busy() -> bool:
	return _sheet.mouse_filter == Control.MOUSE_FILTER_STOP


## Calls `change` while the screen is dark.
func wipe(change: Callable) -> void:
	if busy():
		return
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP # No double presses.
	var t := create_tween()
	t.tween_property(self, "_open", 0.0, CLOSE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(change)
	t.tween_interval(0.08)
	t.tween_property(self, "_open", 1.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void: _sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE)


## The same, but waits its turn. For things that really have to happen.
func wipe_soon(change: Callable) -> void:
	while busy():
		await get_tree().process_frame
	wipe(change)


func _draw_circle() -> void:
	if _open >= 1.0:
		return
	var reach := _sheet.size.length() * 0.62
	var hole := reach * _open
	_sheet.draw_arc(_sheet.size * Vector2(0.5, 0.42), hole + reach, 0.0, TAU, 72, Palette.INK, reach * 2.0)
