class_name PageCoins
extends VBoxContainer
## Coin store: real money. See coin_store.gd for what's still missing.

signal soon(words: String)

var _list: VBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = UiKit.scroll_into(self, 12)


func refresh() -> void:
	UiKit.clear(_list)
	for id: String in CoinStore.EXTRAS:
		var info: Array = CoinStore.EXTRAS[id]
		var card := UiKit.card(Palette.PURPLE, 12)
		_list.add_child(card)
		var row := UiKit.row(12)
		card.add_child(row)
		row.add_child(UiKit.picture(info[3], 88))
		var words := UiKit.column(2)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(words)
		words.add_child(UiKit.text(info[0], 27))
		words.add_child(UiKit.text(info[1], 20, Palette.CREAM, true))
		if SaveData.bought.has(id):
			row.add_child(UiKit.text("YOURS", 25, Palette.LIME))
		else:
			row.add_child(_price(info[2]))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_list.add_child(grid)
	for id: String in CoinStore.PACKS:
		var info: Array = CoinStore.PACKS[id]
		var card := UiKit.card(UiKit.NAVY, 12)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var col := UiKit.column(4)
		card.add_child(col)
		col.add_child(UiKit.picture(info[2], 118))
		var many := UiKit.text(UiKit.commas(info[0]), 32, Palette.YELLOW)
		many.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(many)
		col.add_child(_price(info[1]))


func _price(words: String) -> Button:
	var b := UiKit.button(words, 26, UiKit.GREEN, func() -> void: soon.emit("The coin store opens when the game is in the App Store."))
	b.custom_minimum_size = Vector2(120, 62)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b
