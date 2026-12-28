class_name WebWire
extends Wire
## The browser version of Wire. The real work is in tools/web/party.js.

var _js: JavaScriptObject


## null when this isn't the browser version.
static func make() -> WebWire:
	if not OS.has_feature("web"):
		return null
	var wire := WebWire.new()
	wire._js = JavaScriptBridge.get_interface("honkParty")
	return wire if wire._js else null


func host(code: String) -> void:
	_js.host(code)


func join(code: String) -> void:
	_js.join(code)


func send(to: String, text: String) -> void:
	_js.send(to, text)


func drop(who: String) -> void:
	_js.drop(who)


func close() -> void:
	_js.close()


func take() -> Array:
	var text: Variant = _js.take()
	if not text is String or text == "":
		return []
	var news: Variant = JSON.parse_string(text)
	return news if news is Array else []


## The code in the link this page was opened with, or "".
func invited() -> String:
	return str(_js.invited())


## Opens the phone's share menu ("shared"), or copies a link ("copied").
func share(code: String) -> String:
	return str(_js.share(code))
