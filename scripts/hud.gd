class_name Hud
extends CanvasLayer
## Chunky portrait HUD: place, coins, progress bar, power-up, crosshairs,
## attack warning, start lights and finish card. Pictures and numbers only:
## nobody needs to be able to read to play.

signal play_again
signal menu_pressed
signal powers_pressed
signal challenges_pressed
signal leave_pressed ## Leaving in the middle of an online race.
signal pause_pressed

var standings: Standings ## You finished, the others are still racing.
var continue_card: ContinueCard ## Escape: pay to keep going.

var _root: Control
var _place: Label
var _coins: Label
var _coins_icon: TextureRect
var _progress: RaceProgress
var lock_on: LockOn
var warning: IncomingWarning
var paint: PaintSplat
var police: CopGlow
var _lights: StartLights
var _timers: PowerTimers
var _hint: SwipeHint
var _lines: SpeedLines
var _card: Control
var _card_top: Control
var _card_goals: Button
var _card_home: Control # Goes back to the match page after a private game.
var _card_again: Button
var _leave_card: Control
var _card_cup: Glyph
var _card_place: Label
var _card_time: Label
var _card_coins: Label
var _card_money: TextureRect
var _card_level: LevelBar
var _bar: Control
var _over := false
var _item_box: PanelContainer
var _item_icon: TextureRect
var _shown_item := -1
var _stats: Label
var _last_place := 0
var _run_best := -1 # Escape: metres to beat. -1 = a normal race.
var _best: Label
var _best_row: Control
var _card_best: Label
var _card_clock: Control
var _card_medal: Control


func _ready() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_lines = SpeedLines.new()
	_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lines)

	police = CopGlow.new()
	lock_on = LockOn.new()
	paint = PaintSplat.new()
	warning = IncomingWarning.new()
	for layer_part: Control in [police, lock_on, paint, warning]:
		layer_part.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer_part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(layer_part)
	_build_top_bar()
	_build_item_box()
	_build_best()
	_build_progress()
	_timers = PowerTimers.new()
	_timers.set_anchors_preset(Control.PRESET_FULL_RECT)
	_timers.offset_bottom = -30
	_timers.offset_left = 14
	_timers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_timers)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 20)
	_stats.add_theme_constant_override("outline_size", 8)
	_stats.position = Vector2(20, 112)
	_root.add_child(_stats)
	_lights = StartLights.new()
	_lights.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lights)
	_hint = SwipeHint.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -190
	_hint.offset_bottom = -50
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hint)
	_build_card()
	standings = Standings.new()
	standings.set_anchors_preset(Control.PRESET_FULL_RECT)
	standings.leave_pressed.connect(leave_pressed.emit)
	_root.add_child(standings)
	continue_card = ContinueCard.new()
	continue_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(continue_card)
	_fit_safe_area()
	get_viewport().size_changed.connect(_fit_safe_area)


## `run_best` = metres to beat in an Escape run. Leave it out for a race.
func reset(just_fun := false, run_best := -1) -> void:
	_run_best = run_best
	police.strength = 0.0
	continue_card.close()
	standings.close()
	_coins_icon.texture = UiKit.icon_of("wrench" if run_best >= 0 else "coin")
	_card_money.texture = _coins_icon.texture
	_best_row.visible = run_best > 0
	_best.text = "%s m" % UiKit.commas(maxi(run_best, 0))
	_best.add_theme_color_override("font_color", Palette.WHITE)
	_place.get_parent().custom_minimum_size.x = 150 if run_best >= 0 else 0
	_coins.get_parent().get_parent().visible = not just_fun
	_over = false
	_bar.visible = true
	_card.visible = false
	lock_on.clear()
	warning.clear()
	paint.clear()
	_progress.visible = run_best < 0
	_hint.visible = true
	_item_box.get_parent().visible = true
	_hint.modulate.a = 1.0
	_lights.clear()
	_timers.clear()
	_last_place = 0


func update_race(me: RacerState, spots: Array[float], colors: Array[Color], coins: int) -> void:
	if _run_best >= 0:
		_show_metres(maxi(0, int(me.track_distance)))
	elif me.place != _last_place:
		_last_place = me.place
		_place.text = "%d/%d" % [me.place, spots.size()]
		_bounce(_place.get_parent(), 1.18)
	if _coins.text != str(coins):
		_coins.text = str(coins)
		_bounce(_coins.get_parent().get_parent(), 1.15)
	_progress.spots = spots
	_progress.colors = colors
	var boosting := me.boost_time > 0.0
	_show_item(me.item)
	if not _over:
		_timers.show_times(Items.running(me), get_process_delta_time())
	_lines.strength = move_toward(_lines.strength, 1.0 if boosting or me.rocket_time > 0.0 else 0.0, 0.08)


func _show_metres(metres: int) -> void:
	_place.text = "%s m" % UiKit.commas(metres)
	if floori(metres / 500.0) != _last_place: # Every 500 m.
		_last_place = floori(metres / 500.0)
		if metres >= 500:
			_bounce(_place.get_parent(), 1.35)


## You're further than ever before!
func beat_best() -> void:
	_best.add_theme_color_override("font_color", Palette.YELLOW)
	_best.text = "NEW BEST!"
	_best_row.visible = true
	_bounce(_best_row, 1.6)


## 3, 2, 1: one more red light each time.
func count(left: int) -> void:
	_lights.light(4 - left)


func go() -> void:
	_lights.turn_green()
	create_tween().tween_property(_hint, "modulate:a", 0.0, 0.4)


## Used an attack with nobody to aim at: the box shakes its head.
func refuse_item() -> void:
	_item_box.pivot_offset = _item_box.size * 0.5
	var shake := create_tween()
	for turn: float in [0.2, -0.2, 0.14, -0.14, 0.0]:
		shake.tween_property(_item_box, "rotation", turn, 0.06)


func show_stats(text: String) -> void:
	_stats.text = text


func _show_item(item: int) -> void:
	if item != _shown_item:
		_shown_item = item
		if item >= 0:
			_item_icon.texture = UiKit.icon_of(Items.MODELS[item])
			_bounce(_item_box, 1.5)
	_item_box.visible = item >= 0 and not _over
	# Two quick beats, over and over: "tap me twice". In Escape only when the police is there.
	var beat := fmod(Time.get_ticks_msec() * 0.001, 1.3)
	var press := maxf(_beat(beat), _beat(beat - 0.2)) if _run_best < 0 or police.strength > 0.2 else 0.0
	_item_icon.pivot_offset = _item_icon.size * 0.5
	_item_icon.scale = Vector2.ONE * (1.0 - 0.2 * press)


func _beat(t: float) -> float:
	return sin(t / 0.16 * PI) if t > 0.0 and t < 0.16 else 0.0


## You crossed the line: clear the screen for the show.
func end_race() -> void:
	_over = true
	_timers.clear()
	lock_on.clear()
	warning.clear()
	paint.clear()
	_item_box.visible = false
	_progress.visible = false
	_bar.visible = false


## Escape: you bought another chance.
func keep_going() -> void:
	_over = false
	_bar.visible = true
	police.strength = 0.0


## The end screen. A private game (`just_fun`) gives no coins and no XP.
func show_finish(place: int, seconds: float, coins: int, old_xp: int, just_fun := false, party := false) -> void:
	var medal: Color = [Palette.YELLOW, Color("d5dbe6"), Color("e0935a")][place - 1] if place <= 3 else Palette.PURPLE.lightened(0.35)
	_card_medal.visible = true
	_card_clock.visible = true
	_card_best.visible = false
	_card_time.add_theme_font_size_override("font_size", 36)
	_card_cup.color = medal
	_card_cup.queue_redraw()
	_card_place.text = str(place)
	_card_time.text = "%.1f" % seconds
	_card_coins.text = "+%d" % coins
	standings.close()
	_card.visible = true
	_card_coins.get_parent().visible = not just_fun
	_card_level.visible = not just_fun
	var done := 0 if just_fun else Challenges.ready_count()
	_card_goals.visible = done > 0
	_card_goals.text = "Challenge done!" if done == 1 else "%d challenges done!" % done
	_card_home.get_child(1).text = "Match" if just_fun and not party else "Home"
	(_card_home.get_child(0).get_child(0) as TextureRect).texture = UiKit.icon_of("private" if just_fun and not party else "home")
	_card_again.text = "BACK TO\nPARTY" if party else "RACE\nAGAIN"
	_card_again.add_theme_font_size_override("font_size", 40 if party else 50)
	hide_leave()
	_card_level.fill(old_xp, SaveData.xp, 1.6)
	end_race()
	_lines.strength = 0.0
	_bounce(_card_top, 0.4)


## The end of an Escape run.
func show_run(metres: int, best: int, coins: int, old_xp: int) -> void:
	show_finish(1, 0.0, coins, old_xp)
	var record := metres > best
	_card_medal.visible = record
	_card_place.text = ""
	_card_clock.visible = false
	_card_time.text = "%s m" % UiKit.commas(metres)
	_card_time.add_theme_font_size_override("font_size", 54)
	_card_best.visible = true
	_card_best.text = "NEW BEST!" if record else "Best: %s m" % UiKit.commas(best)
	_card_best.add_theme_color_override("font_color", Palette.YELLOW if record else Palette.WHITE)
	_card_again.text = "ESCAPE\nAGAIN"


## Online the race can't stop for you. So this only asks if you want to leave.
func ask_leave() -> void:
	if _leave_card:
		hide_leave()
		return
	_leave_card = UiKit.card(Palette.PURPLE, 16)
	_leave_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_leave_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_leave_card.offset_top = 110
	_root.add_child(_leave_card)
	var row := UiKit.row(10)
	_leave_card.add_child(row)
	for b: Array in [["Keep racing", UiKit.GREEN, hide_leave], ["Leave", Palette.RED, leave_pressed.emit]]:
		var button := UiKit.button(b[0], 26, b[1], b[2])
		button.custom_minimum_size.y = 74
		row.add_child(button)


func hide_leave() -> void:
	if _leave_card:
		_leave_card.queue_free()
		_leave_card = null


# --- Building ---------------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 18)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bar)
	_bar = bar
	_place = _sticker(bar, Palette.PINK, 40)
	_place.text = "6/6"
	_place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(gap)
	var pause := Button.new()
	pause.text = "II"
	pause.focus_mode = Control.FOCUS_NONE
	pause.custom_minimum_size = Vector2(74, 74)
	pause.add_theme_font_size_override("font_size", 26)
	UiTheme.tint(pause, Palette.BLUE, 8)
	pause.pressed.connect(pause_pressed.emit)
	bar.add_child(pause)
	var gap2 := gap.duplicate()
	bar.add_child(gap2)
	var wallet := UiTheme.coin_counter()
	_coins = wallet.get_meta("label")
	_coins_icon = wallet.get_meta("icon")
	bar.add_child(wallet)


## Escape: the best distance so far, under your own.
func _build_best() -> void:
	var row := UiKit.row(4)
	row.position = Vector2(26, 98)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(row)
	row.add_child(UiKit.picture("trophy", 34))
	_best = UiKit.text("", 24)
	row.add_child(_best)
	_best_row = row
	row.visible = false


func _build_progress() -> void:
	_progress = RaceProgress.new()
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.anchor_left = 1.0
	_progress.anchor_right = 1.0
	_progress.anchor_bottom = 1.0
	_progress.offset_left = -62
	_progress.offset_right = -14
	_progress.offset_top = 130
	_progress.offset_bottom = -210
	_root.add_child(_progress)


func _sticker(parent: Control, color: Color, font_size: int) -> Label:
	var panel := PanelContainer.new()
	var box := UiTheme.blob(color, 18, 12)
	box.content_margin_left = 18
	box.content_margin_right = 18
	panel.add_theme_stylebox_override("panel", box)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	parent.add_child(panel)
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	panel.add_child(label)
	return label


## Shows the power-up you're holding. Double tapping anywhere uses it.
func _build_item_box() -> void:
	_item_box = PanelContainer.new()
	_item_box.add_theme_stylebox_override("panel", UiTheme.blob(Palette.CREAM, 30, 8))
	_item_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_item_box.offset_left = -164
	_item_box.offset_top = -174
	_item_box.offset_right = -24
	_item_box.offset_bottom = -34
	_item_box.visible = false
	_root.add_child(_item_box)
	_item_icon = TextureRect.new()
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_box.add_child(_item_icon)


## After the race: result on top, the podium in the middle, and big buttons below,
## just like the start page.
func _build_card() -> void:
	_card = Control.new()
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.visible = false
	_root.add_child(_card)
	var top := UiKit.card(Palette.PURPLE, 14)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 18)
	_card.add_child(top)
	_card_top = top
	var col := UiKit.column(6)
	top.add_child(col)
	var row := UiKit.row(20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	_card_cup = Glyph.make(Glyph.Kind.CUP, 122)
	row.add_child(_card_cup)
	_card_medal = _card_cup
	_card_place = UiKit.text("", 50)
	_card_place.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card_place.offset_bottom = -40
	_card_place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card_cup.add_child(_card_place)
	var facts := UiKit.column(4)
	facts.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(facts)
	var time := UiKit.row(10)
	facts.add_child(time)
	_card_clock = Glyph.make(Glyph.Kind.CLOCK, 50, Palette.CREAM)
	time.add_child(_card_clock)
	_card_time = UiKit.text("", 36)
	time.add_child(_card_time)
	_card_best = UiKit.text("", 26)
	facts.add_child(_card_best)
	var coins := UiKit.row(10)
	facts.add_child(coins)
	_card_money = UiKit.picture("coin", 50)
	coins.add_child(_card_money)
	_card_coins = UiKit.text("", 36, Palette.YELLOW)
	coins.add_child(_card_coins)
	_card_level = LevelBar.new()
	col.add_child(_card_level)
	# Only when you finished a challenge.
	_card_goals = UiKit.button("", 25, UiKit.GREEN, challenges_pressed.emit)
	_card_goals.custom_minimum_size.y = 64
	_card_goals.icon = UiKit.icon_of("challenges")
	_card_goals.add_theme_constant_override("icon_max_width", 44)
	col.add_child(_card_goals)

	# Home, race again, power-ups.
	var buttons := UiKit.row(10)
	buttons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	buttons.offset_left = 14
	buttons.offset_right = -14
	buttons.offset_top = -190
	buttons.offset_bottom = -34
	_card.add_child(buttons)
	_card_home = _round_button("home", "Home", Palette.TEAL, menu_pressed.emit)
	buttons.add_child(_card_home)
	var again := UiKit.button("RACE\nAGAIN", 50, UiKit.GREEN, play_again.emit, 9.0)
	again.add_theme_constant_override("line_spacing", -14)
	_card_again = again
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(again)
	buttons.add_child(_round_button("powerups", "Power-ups", Palette.ORANGE, powers_pressed.emit))


func _round_button(icon: String, words: String, color: Color, action: Callable) -> Control:
	var col := UiKit.column(0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size.x = 108 # Both sides the same, so Race Again is in the middle.
	var b := UiKit.button("", 20, color, action, 5.0)
	UiKit.make_round(b)
	b.custom_minimum_size = Vector2(104, 104)
	col.add_child(b)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiKit.put_picture(b, icon, 18)
	var label := UiKit.text(words, 19)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(label)
	return col


## Springy scale from `from` back to normal.
func _bounce(c: Control, from: float) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * from
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Keep clear of the iPhone notch and home bar.
func _fit_safe_area() -> void:
	var safe := UiKit.safe_space(_root)
	_root.offset_top = safe.x
	_root.offset_bottom = -safe.y


## Cartoon streaks around the screen edge while boosting.
class SpeedLines extends Control:
	var strength := 0.0

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if strength < 0.05:
			return
		var c := size * Vector2(0.5, 0.42)
		var reach := size.length() * 0.6
		for i in 26:
			var a := TAU * i / 26.0 + randf() * 0.2
			var dir := Vector2.from_angle(a)
			var side := dir.orthogonal() * randf_range(3.0, 8.0)
			var near := c + dir * reach * randf_range(0.62, 0.8)
			var far := c + dir * reach * 1.2
			draw_colored_polygon(PackedVector2Array([near, far + side, far - side]), Color(1, 1, 1, 0.55 * strength))
