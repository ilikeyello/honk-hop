class_name CoinStore
## Things for real money. NOTHING CAN BE BOUGHT YET: that needs the App Store.
## The prices are examples. When the App Store is connected, `buy` should ask it
## to charge the player and call `deliver` only after it says yes.

const EXTRAS := {
	"no_ads": ["No Ads", "No ads. Ever.", "$2.99", "ui_noads"],
	"double_coins": ["Double Coins", "Every coin counts twice, forever.", "$4.99", "coin"],
}
const PACKS := {
	"coins_500": [500, "$0.99", "coin"],
	"coins_1500": [1500, "$1.99", "ui_coins"],
	"coins_4000": [4000, "$4.99", "ui_bag"],
	"coins_10000": [10000, "$9.99", "ui_chest"],
}


static func is_open() -> bool:
	return false


## Hands over what was paid for.
static func deliver(id: String) -> void:
	if PACKS.has(id):
		SaveData.coins += PACKS[id][0]
	elif EXTRAS.has(id) and not SaveData.bought.has(id):
		SaveData.bought.append(id)
	SaveData.save()
