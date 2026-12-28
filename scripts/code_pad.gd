class_name CodePad
extends VBoxContainer
## Big number buttons to type a party code. (Phone keyboards don't pop up in the
## browser version.) A real keyboard works too.

signal typed(code: String)

var _code := ""
var _boxes: Array[Label] = []


func _init() -> void:
	add_theme_constant_override("separation", 14)
	var row := UiKit.row(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	for i in Party.CODE_LENGTH:
		var box := UiKit.card(Palette.CREAM, 4)
		box.custom_minimum_size = Vector2(64, 78)
		var l := UiKit.text("", 44, Palette.YELLOW)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(l)
		row.add_child(box)
		_boxes.append(l)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	for key: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "<"]:
		if key == "":
			grid.add_child(Control.new())
			continue
		var b := UiKit.button(key, 38, Palette.ORANGE if key == "<" else UiKit.SKY, press.bind(key))
		b.custom_minimum_size = Vector2(110, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)


func press(key: String) -> void:
	if key == "<":
		_code = _code.left(-1)
	elif _code.length() < Party.CODE_LENGTH:
		_code += key
	for i in _boxes.size():
		_boxes[i].text = _code[i] if i < _code.length() else ""
	if _code.length() == Party.CODE_LENGTH and key != "<":
		typed.emit(_code)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and is_visible_in_tree():
		if event.keycode == KEY_BACKSPACE:
			press("<")
		elif event.unicode >= 48 and event.unicode <= 57:
			press(char(event.unicode))
