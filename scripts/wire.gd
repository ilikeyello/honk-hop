class_name Wire
extends RefCounted
## Carries text between the phones of a party. The host is connected to every
## guest. This is only the outline: WebWire does it for real, in the browser.
## Anything else that can carry text (Game Center, a server...) can replace it.

func host(_code: String) -> void:
	pass


func join(_code: String) -> void:
	pass


## `to` = the name that came with "join".
func send(_to: String, _text: String) -> void:
	pass


func drop(_who: String) -> void:
	pass


func close() -> void:
	pass


## What happened since last time:
## ["open"], ["join", who], ["data", who, text], ["left", who], ["error", why]
func take() -> Array:
	return []
