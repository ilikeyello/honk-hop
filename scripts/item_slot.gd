class_name ItemSlot
extends PanelContainer
## Shows a power-up you're holding. Double tapping anywhere uses it.

var _icon := TextureRect.new()
var _shown := -1


func _init(color := Palette.CREAM, border := Palette.INK, radius := 30) -> void:
	var box := UiTheme.blob(color, radius, 8)
	box.border_color = border
	add_theme_stylebox_override("panel", box)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)


## `ready_now` = a double tap would use this one. Two quick beats show it.
func show_item(item: int, ready_now: bool) -> void:
	if item != _shown:
		_shown = item
		if item >= 0:
			_icon.texture = UiKit.icon_of(Items.MODELS[item])
			pivot_offset = size * 0.5
			scale = Vector2.ONE * 1.5
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	visible = item >= 0
	var now := fmod(Time.get_ticks_msec() * 0.001, 1.3)
	var press := maxf(_beat(now), _beat(now - 0.2)) if ready_now else 0.0
	_icon.pivot_offset = _icon.size * 0.5
	_icon.scale = Vector2.ONE * (1.0 - 0.2 * press)
	modulate.a = 1.0 if ready_now else 0.75


## "Not now."
func refuse() -> void:
	pivot_offset = size * 0.5
	var shake := create_tween()
	for turn: float in [0.2, -0.2, 0.14, -0.14, 0.0]:
		shake.tween_property(self, "rotation", turn, 0.06)


func _beat(t: float) -> float:
	return sin(clampf(t / 0.15, 0.0, 1.0) * PI)
