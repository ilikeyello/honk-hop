class_name Standings
extends Control
## After you finish: who's in, who's still driving, and how far they have to go.
## The rows change places live. Places with a time never change anymore.

signal skip_pressed
signal leave_pressed

const ROW := 58.0

var _rows := {} # Racer id -> { "row", "place", "far", "at", "box" }
var _list := Control.new()
var _foot: Label
var _skip: Button
var _clock := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_list)
	var bottom := UiKit.column(12)
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -34
	add_child(bottom)
	_foot = UiKit.text("", 30)
	_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(_foot)
	_skip = UiKit.button("", 34, UiKit.GREEN, Callable(), 6.0)
	_skip.custom_minimum_size = Vector2(230, 84)
	_skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_skip.pressed.connect(func() -> void: (leave_pressed if _skip.text == "Leave" else skip_pressed).emit())
	bottom.add_child(_skip)


## `names` and `icons` by racer id. With friends there's no skipping, only leaving.
func open(names: Array[String], icons: Array[Texture2D], with_friends: bool) -> void:
	for old in _list.get_children():
		old.queue_free()
	_rows.clear()
	for id in names.size():
		_rows[id] = _make_row(names[id], icons[id], id == 0)
	_skip.text = "Leave" if with_friends else "Skip"
	UiTheme.tint(_skip, Palette.RED if with_friends else UiKit.GREEN, 10, 6.0)
	_clock = 0.0
	visible = true


func close() -> void:
	visible = false


## Call every frame. `waiting_for` = names of friends who are still driving.
func update(order: Array[RacerState], length: float, waiting_for: Array[String], dt: float) -> void:
	_clock += dt
	for i in order.size():
		var r := order[i]
		var row: Dictionary = _rows[r.id]
		var done := r.finish_time >= 0.0
		row.at = i * ROW if row.at < 0.0 else lerpf(row.at, i * ROW, 1.0 - exp(-10.0 * dt))
		row.row.position = Vector2(18.0, 18.0 + row.at)
		row.row.size.x = size.x - 36.0
		row.place.text = str(i + 1)
		row.far.text = "%.1f" % r.finish_time if done else "%d m" % ceili(maxf(length - r.track_distance, 1.0))
		if row.done != done:
			row.done = done
			var medal: Color = [Palette.YELLOW, Color("d5dbe6"), Color("e0935a")][i] if done and i < 3 else Palette.WHITE
			row.place.add_theme_color_override("font_color", medal)
			row.far.add_theme_color_override("font_color", Palette.WHITE if done else Palette.CREAM)
			row.box.bg_color = (UiKit.GREEN.darkened(0.15) if r.id == 0 else Palette.PURPLE) if done else Color(Palette.INK, 0.72)
	var dots := ".".repeat(1 + int(_clock * 2.5) % 3)
	_foot.text = ("Waiting for %s" % (waiting_for[0] if waiting_for.size() == 1 else "%d friends" % waiting_for.size()) if waiting_for else "Still racing") + dots


func _make_row(who: String, icon: Texture2D, me: bool) -> Dictionary:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Palette.INK, 0.72)
	box.set_corner_radius_all(16)
	box.set_border_width_all(3)
	box.border_color = Palette.YELLOW if me else Palette.INK
	box.content_margin_left = 14
	box.content_margin_right = 16
	panel.add_theme_stylebox_override("panel", box)
	panel.custom_minimum_size.y = ROW - 6.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(panel)
	var row := UiKit.row(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var place := UiKit.text("", 32)
	place.custom_minimum_size.x = 30
	row.add_child(place)
	var face := UiKit.picture("coin", 52)
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.texture = icon
	row.add_child(face)
	var words := UiKit.text(who, UiKit.fit(who, 26, 220.0))
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var far := UiKit.text("", 26)
	row.add_child(far)
	return { "row": panel, "place": place, "far": far, "at": -1.0, "box": box, "done": null }
