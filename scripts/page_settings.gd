class_name PageSettings
extends VBoxContainer
## Sound, buzzing, and the door to the Debug screen.

signal changed
signal debug_pressed

var _list: VBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 12)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = UiKit.scroll_into(self, 12)


func refresh() -> void:
	UiKit.clear(_list)
	for key: String in ["sound", "buzz"]:
		var card := UiKit.card(UiKit.NAVY, 14)
		_list.add_child(card)
		var row := UiKit.row()
		card.add_child(row)
		var words := UiKit.text({ "sound": "Sound", "buzz": "Vibration" }[key], 32)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		var on: bool = SaveData.settings[key]
		var b := UiKit.button("ON" if on else "OFF", 30, UiKit.GREEN if on else Palette.BLENDER["Metal"], func() -> void:
			SaveData.settings[key] = not SaveData.settings[key]
			SaveData.save()
			changed.emit()
			refresh())
		b.custom_minimum_size = Vector2(130, 72)
		row.add_child(b)
	var debug := UiKit.button("Debug", 30, Palette.PURPLE, debug_pressed.emit)
	debug.custom_minimum_size.y = 80
	_list.add_child(debug)
