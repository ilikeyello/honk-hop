class_name PagePowers
extends VBoxContainer
## Power-up shop: unlock new ones, or make yours last longer.

signal bought
signal sound(what: StringName, pitch: float)

var _list: VBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = UiKit.scroll_into(self)


func refresh() -> void:
	UiKit.clear(_list)
	for kind: int in Powers.all():
		_list.add_child(_line(kind))


func _line(kind: int) -> PanelContainer:
	var mine := Powers.has(kind)
	var card := UiKit.card(UiKit.NAVY if mine else Palette.INK.lightened(0.14), 10)
	var row := UiKit.row(10)
	card.add_child(row)
	var spot := UiKit.card(Palette.CREAM if mine else Palette.INK.lightened(0.32), 4)
	spot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spot.add_child(UiKit.picture(Items.MODELS[kind], 74))
	row.add_child(spot)
	var words := UiKit.column(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	words.add_child(UiKit.text(Powers.INFO[kind][0], 25))
	words.add_child(UiKit.text(Powers.INFO[kind][1], 19, Palette.CREAM, true))
	if mine and Powers.can_upgrade(kind):
		var steps := UiKit.row(8)
		words.add_child(steps)
		steps.add_child(UiKit.Steps.new(Powers.level(kind), Powers.UPGRADES.size(), Items.COLORS.get(kind, Palette.PURPLE)))
		steps.add_child(UiKit.text("%.1fs" % Powers.seconds(kind), 19, Palette.YELLOW))
	var cost := Powers.price(kind)
	if cost > 0:
		var prices := UiKit.column(6) # Coins or wrenches, whatever you have.
		prices.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(prices)
		for in_wrenches: bool in [false, true]:
			var much := cost * (Powers.WRENCHES if in_wrenches else 1)
			var b := UiKit.price_button(much, SaveData.can_pay(much, in_wrenches), Callable(), "wrench" if in_wrenches else "coin")
			b.custom_minimum_size.y = 56
			b.pressed.connect(_press.bind(kind, b, in_wrenches))
			prices.add_child(b)
	else:
		var done := UiKit.text("MAX" if Powers.can_upgrade(kind) else "YOURS", 25, Palette.LIME)
		done.custom_minimum_size.x = 138
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(done)
	return card


func _press(kind: int, b: Button, in_wrenches: bool) -> void:
	var fresh := not Powers.has(kind)
	if Powers.buy(kind, in_wrenches):
		sound.emit(&"perfect" if fresh else &"pickup", 1.0)
		bought.emit()
	else:
		sound.emit(&"bonk", 1.3)
		UiKit.shake(b)
