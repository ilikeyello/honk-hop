class_name Menu
extends CanvasLayer
## Everything outside the race. The top bar and the tabs at the bottom are always
## there; the page in between changes. stage.gd draws the 3D part behind Home,
## Garage and Toolbox. The other pages live in page_*.gd.

signal play_pressed
signal run_pressed ## Escape.
signal private_pressed(rules: Dictionary, looks: Array[Dictionary]) ## A private match: Tuning values, and your friends.
signal debug_pressed
signal settings_changed
signal look_changed(look: Dictionary) ## Trying something on, or wearing it.
signal page_changed(page: Page)
signal box_picked(box: int) ## Looking at another Mystery Toolbox.
signal sound(what: StringName, pitch: float)

enum Page { HOME, GARAGE, SHOP, POWERS, COINS, FRIENDS, PRIVATE, RANKS, CHALLENGES, SETTINGS }

const TABS := { "body": "Body", "wheels": "Wheels", "paint": "Paint", "driver": "Driver", "style": "Style" }
## The tabs at the bottom: page, words, picture.
const NAV: Array = [[Page.SHOP, "Toolbox", "toolbox"], [Page.GARAGE, "Garage", "garage"], [Page.HOME, "Home", "home"], [Page.POWERS, "Power-ups", "powerups"], [Page.COINS, "Coins", "coins"]]
const TITLES := { Page.GARAGE: "Garage", Page.SHOP: "Mystery Toolbox", Page.POWERS: "Power-ups", Page.COINS: "Coin Store", Page.FRIENDS: "Friends", Page.PRIVATE: "Party", Page.CHALLENGES: "Challenges", Page.RANKS: "Leaderboard", Page.SETTINGS: "Settings" }
const NAV_HEIGHT := 122.0

var page := Page.HOME
var open_toolbox: Callable: ## stage.open_toolbox, set by game.gd.
	set(what): _shop.open_toolbox = what
var friends := Friends.new()
var party := Party.new()

var _all: Control # Everything, full screen.
var _root: MarginContainer
var _backdrop: UiKit.Backdrop
var _header: Label
var _gap: Control
var _title: Control
var _pages := {}
var _wallet: Label
var _wrenches: Label
var _shop: PageShop
var _challenges: PageChallenges
var _shown_xp := 0
var _level: LevelBar
var _nav: Control
var _nav_buttons := {}
var _badge: Control
var _friends_badge: Control # Somebody invited you.
var _challenge_badge: Control # XP to collect.
var _gift: Button
var _gift_time: Label
var _popup: Control
var _oops := ""
var _clock := 0.0

# Garage
var _tab := "body"
var _tab_buttons := {}
var _grid: GridContainer
var _info: PanelContainer
var _shown := {} # The item on the info card.



func _ready() -> void:
	add_child(party)
	friends.party = party
	add_child(friends)
	_all = Control.new()
	_all.theme = UiTheme.get_theme()
	_all.set_anchors_preset(Control.PRESET_FULL_RECT)
	_all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_all)
	_backdrop = UiKit.Backdrop.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_all.add_child(_backdrop)
	_root = MarginContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_all.add_child(_root)
	var col := UiKit.column(12)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(col)
	_build_top(col)
	_header = UiKit.text("", 44, Palette.YELLOW)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_header)
	_gap = UiKit.spacer()
	col.add_child(_gap)
	for build: Array in [[Page.GARAGE, _build_garage]]:
		var box := UiKit.column(10)
		col.add_child(box)
		_pages[build[0]] = box
		build[1].call(box)
	_build_pages(col)
	_build_home()
	_build_nav()
	_fit()
	get_viewport().size_changed.connect(_fit)
	friends.changed.connect(_friends_changed)
	party.changed.connect(_party_changed)
	party.failed.connect(_party_failed)
	friends.host_started.connect(_pages[Page.PRIVATE].launch)
	go_to(Page.HOME)
	_open_invitation()


## Opened with a link from a friend? Join their party.
func _open_invitation() -> void:
	var code := (party.wire as WebWire).invited() if party.wire is WebWire else ""
	if code.length() == Party.CODE_LENGTH:
		await get_tree().create_timer(0.5).timeout
		join_party(code)


func go_to(where: Page) -> void:
	page = where
	for p: Page in _pages:
		_pages[p].visible = p == page
	_header.visible = page != Page.HOME
	_header.text = TITLES.get(page, "")
	var with_stage := page in [Page.HOME, Page.GARAGE, Page.SHOP]
	_backdrop.visible = not with_stage
	_gap.visible = with_stage
	_shown = {}
	_shop.close_reveal()
	if page == Page.CHALLENGES:
		_challenges.enter()
	refresh()
	page_changed.emit(page)


func refresh() -> void:
	_wallet.text = "Free!" if Tuning.on("free_coins") else UiKit.short(SaveData.coins)
	_wrenches.text = "Free!" if Tuning.on("free_coins") else UiKit.short(SaveData.wrenches)
	for money: Label in [_wallet, _wrenches]:
		money.add_theme_font_size_override("font_size", UiKit.fit(money.text, 25, 66))
	_level.fill(SaveData.xp, SaveData.xp)
	_shown_xp = SaveData.xp
	_badge.get_child(0).text = str(SaveData.boxes)
	_badge.visible = SaveData.boxes > 0
	_friends_badge.visible = friends.invitations() > 0
	var ready_now := Challenges.ready_count()
	_challenge_badge.visible = ready_now > 0
	_challenge_badge.get_child(0).text = str(ready_now)
	for p: Page in _nav_buttons:
		_nav_buttons[p].set_on(p == page)
	_refresh_garage()
	if _pages[page].has_method("refresh"):
		_pages[page].refresh()


## Tells you something, with an OK button.
func say(title: String, words: String, picture: String, ok := "OK") -> void:
	ask(UiKit.picture(picture, 170), title, words, [[ok, UiKit.GREEN, Callable()]])


## A pop-up. `answers` = [[words, colour, what it does], ...]
func ask(top: Control, title: String, words: String, answers: Array) -> void:
	close_popup()
	_popup = ColorRect.new()
	_popup.color = Color(Palette.INK, 0.72)
	_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_all.add_child(_popup)
	var card := UiKit.card(Palette.PURPLE, 24)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size.x = 430
	_popup.add_child(card)
	var col := UiKit.column(14)
	card.add_child(col)
	col.add_child(top)
	for line: Array in [[title, 40, Palette.YELLOW], [words, 24, Palette.WHITE]]:
		if line[0] != "":
			var l := UiKit.text(line[0], line[1], line[2], true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(l)
	for answer: Array in answers:
		var b := UiKit.button(answer[0], 32, answer[1], func() -> void:
			sound.emit(&"tick", 1.2)
			close_popup()
			if (answer[2] as Callable).is_valid():
				answer[2].call())
		b.custom_minimum_size.y = 80
		col.add_child(b)
	UiKit.pop.call_deferred(card)


func close_popup() -> void:
	if _popup:
		_popup.queue_free()
		_popup = null


func _soon(words: String) -> void:
	sound.emit(&"tick", 0.7)
	say("Coming soon!", words, "drone")


# --- Friends ------------------------------------------------------------------------

func _friends_changed() -> void:
	_friends_badge.visible = friends.invitations() > 0
	if page in [Page.FRIENDS, Page.PRIVATE]:
		_pages[page].refresh()


# Party with a code.

func _type_code() -> void:
	sound.emit(&"tick", 1.0)
	if not party.can_play():
		say("Browser only", "Racing with friends works in the browser version for now.", "friends")
		return
	var pad := CodePad.new()
	pad.typed.connect(join_party)
	ask(pad, "", "", [["Cancel", Palette.BLENDER["Metal"], Callable()]])


func join_party(code: String) -> void:
	party.join(code)
	ask(UiKit.picture("friends", 150), "Joining...", "Party %s" % code, [["Cancel", Palette.RED, party.leave]])


func _party_changed() -> void:
	if party.is_on() != friends.in_match and party.mode != Party.Mode.OPENING and party.mode != Party.Mode.JOINING:
		friends.in_match = party.is_on()
		if party.mode == Party.Mode.GUEST: # We're in!
			close_popup()
			sound.emit(&"fanfare", 1.0)
			go_to(Page.PRIVATE)
			return
	_friends_changed()


func _party_failed(why: String) -> void:
	_oops = Party.WHY[why]
	if visible:
		show_oops()


## Something went wrong with the party, maybe while you were racing.
func show_oops() -> void:
	if _oops != "":
		sound.emit(&"womp", 1.0)
		say("Oops!", _oops, "friends")
		_oops = ""


func _share(code: String) -> void:
	sound.emit(&"tick", 1.2)
	var how: String = (party.wire as WebWire).share(code) if party.wire is WebWire else ""
	if how != "shared":
		say("Party %s" % code, "The link is copied! Send it to your friend. Or tell them the code." if how == "copied" else "Tell your friend this code.", "friends")


## Tapped somebody in the list: what do you want to do?
func _show_friend(f: Friends.Friend) -> void:
	sound.emit(&"tick", 1.0)
	var no := ["Not now", Palette.BLENDER["Metal"], Callable()]
	var answers := [no]
	var words := "Level %d  -  %d wins" % [f.level, f.wins]
	if f.asks_me:
		words += "\n%s wants to race you!" % f.name
		answers = [["Accept", UiKit.GREEN, func() -> void:
			friends.accept(f)
			go_to(Page.PRIVATE)], ["No thanks", Palette.RED, friends.decline.bind(f)]]
	elif f.seat != Friends.Seat.NONE:
		words += "\nAlready in your match." if f.seat == Friends.Seat.JOINED else "\nInvited! Waiting for an answer."
		answers = [["To the match", UiKit.GREEN, go_to.bind(Page.PRIVATE)], no]
	elif friends.host:
		words += "\nLeave %s's match first to invite somebody." % friends.host.name
	elif f.state == Friends.State.ONLINE:
		answers = [["Invite to match", UiKit.GREEN, func() -> void:
			friends.invite(f)
			go_to(Page.PRIVATE)], no]
	else:
		words += "\n%s right now, so no invites." % PageFriends.STATE_WORDS[f.state]
	ask(UiKit.Portrait.new(f.look, 150, PageFriends.STATE_COLORS[f.state]), f.name, words, answers)


# --- Free gift ----------------------------------------------------------------------

func _press_gift() -> void:
	if SaveData.gift_wait() > 0.0:
		sound.emit(&"tick", 0.7)
		UiKit.shake(_gift)
		return
	var gift := SaveData.open_gift()
	refresh()
	sound.emit(&"fanfare", 1.0)
	if gift.has("boxes"):
		say("Free toolbox!", "Open it in the Toolbox tab.", "toolbox", "Yay!")
	else:
		say("+%d coins!" % gift.coins, "Come back in 3 hours for more.", "coins", "Yay!")


func _show_gift() -> void:
	var left := ceili(SaveData.gift_wait())
	if left > 0:
		_gift_time.text = "%d:%02d:%02d" % [int(left / 3600.0), int(left / 60.0) % 60, left % 60]
		_gift.rotation = 0.0
	else:
		_gift_time.text = "OPEN!"
		_gift.pivot_offset = _gift.size * 0.5
		_gift.rotation = sin(_clock * 16.0) * 0.09 * maxf(0.0, sin(_clock * 2.2))
	_gift_time.add_theme_color_override("font_color", Palette.WHITE if left > 0 else Palette.YELLOW)


# --- Garage -----------------------------------------------------------------------

func _refresh_garage() -> void:
	for kind: String in _tab_buttons:
		UiTheme.tint(_tab_buttons[kind], Palette.ORANGE if kind == _tab else Palette.PURPLE, 6)
	for card in _grid.get_children():
		_grid.remove_child(card)
		card.queue_free()
	var items: Array = Catalog.ITEMS[_tab]
	if _tab == "style":
		items = Catalog.styles_of(SaveData.using.driver)
		_grid.add_child(_plain_card())
	for item: Dictionary in items:
		_grid.add_child(_card(Catalog.find(item.id)))
	if _shown.is_empty() or _shown.kind != _tab:
		_shown = {}
		for item: Dictionary in items:
			if SaveData.is_using(Catalog.find(item.id)):
				_shown = Catalog.find(item.id)
	fill_info(_info, _shown)


## One thing in the garage. Things you don't have yet are dark shapes.
func _card(item: Dictionary) -> Button:
	var mine := SaveData.owned.has(item.id)
	var card := _empty_card(Catalog.RARITY_COLORS[item.rarity] if mine else Palette.INK.lightened(0.1), SaveData.is_using(item))
	var picture := UiKit.picture(item.id)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	card.add_child(picture)
	if not mine:
		picture.modulate = Color(0, 0, 0, 0.6)
		var mark := Label.new()
		mark.text = "?"
		mark.add_theme_font_size_override("font_size", 52)
		mark.add_theme_color_override("font_color", Catalog.RARITY_COLORS[item.rarity].lightened(0.2))
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.set_anchors_preset(Control.PRESET_FULL_RECT)
		card.add_child(mark)
	card.pressed.connect(func() -> void:
		_shown = item
		if mine:
			SaveData.use(item)
			sound.emit(&"pickup", 1.0)
			look_changed.emit(SaveData.my_look())
		else:
			sound.emit(&"tick", 0.7)
		_refresh_garage())
	return card


## "No style": the driver's own clothes.
func _plain_card() -> Button:
	var card := _empty_card(Catalog.RARITY_COLORS[0], SaveData.styles.get(SaveData.using.driver, "") == "")
	var picture := UiKit.picture(SaveData.using.driver)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	card.add_child(picture)
	card.pressed.connect(func() -> void:
		SaveData.take_style_off()
		_shown = {}
		sound.emit(&"pickup", 0.9)
		look_changed.emit(SaveData.my_look())
		_refresh_garage())
	return card


func _empty_card(color: Color, using: bool) -> Button:
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 106
	UiTheme.tint(card, color, 6)
	if using:
		for state: String in ["normal", "hover", "pressed"]:
			(card.get_theme_stylebox(state) as CandyBox).rim = 6.0
	return card


## Name, rarity, and what it does.
static func fill_info(panel: PanelContainer, item: Dictionary) -> void:
	for old in panel.get_children():
		panel.remove_child(old)
		old.queue_free()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	if item.is_empty():
		var plain := Catalog.find(SaveData.using.driver)
		col.add_child(UiKit.text(plain.name, 28, Palette.WHITE))
		col.add_child(UiKit.text("Normal clothes. Find styles in toolboxes: they look cooler and give more XP.", 19, Palette.CREAM, true))
		return
	var color: Color = Catalog.RARITY_COLORS[item.rarity]
	var top := HBoxContainer.new()
	col.add_child(top)
	var title := UiKit.text(item.name, 28, Palette.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var chip := PanelContainer.new()
	var skin := UiTheme.blob(color, 14, 4)
	skin.content_margin_left = 12
	skin.content_margin_right = 12
	skin.set_border_width_all(3)
	chip.add_theme_stylebox_override("panel", skin)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_child(UiKit.text(Catalog.RARITY_NAMES[item.rarity], 19, Palette.WHITE))
	top.add_child(chip)
	var words: String = item.get("text", "")
	if item.kind == "style":
		words = "+%d%% XP after every race." % roundi(item.xp * 100.0)
	elif item.kind == "paint":
		words = "A new color for any car."
	col.add_child(UiKit.text(words, 19, Palette.CREAM, true))
	if not SaveData.owned.has(item.id):
		col.add_child(UiKit.text("Hiding in a toolbox!", 19, Palette.YELLOW))
	elif item.has("pips"):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		col.add_child(row)
		for i in 2:
			row.add_child(UiKit.text(["Top speed", "Launch"][i], 18, Palette.CREAM))
			row.add_child(UiKit.Steps.new(item.pips[i], 5, [Palette.ORANGE, Palette.LIME][i]))


# --- Building -----------------------------------------------------------------------

func _fit() -> void:
	var safe := UiKit.safe_space(_all)
	for side: Array in [["left", 18], ["right", 18], ["top", 20 + safe.x], ["bottom", NAV_HEIGHT + safe.y + 14]]:
		_root.add_theme_constant_override("margin_" + side[0], int(side[1]))
	_nav.offset_top = -NAV_HEIGHT - safe.y


## Level, coins and settings.
func _build_top(col: Control) -> void:
	var top := UiKit.row(10)
	top.custom_minimum_size.y = 66
	col.add_child(top)
	_level = LevelBar.new()
	_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_level)
	_wallet = _money(top, "coin", Page.COINS)
	_wrenches = _money(top, "wrench", Page.POWERS) # Only from Escape, so no store.
	var gear := UiKit.button("", 20, UiKit.GREEN, go_to.bind(Page.SETTINGS))
	gear.custom_minimum_size = Vector2(66, 64)
	gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiKit.put_picture(gear, "gear", 9)
	top.add_child(gear)


func _money(top: Control, icon: String, leads_to: Page) -> Label:
	var wallet := UiKit.button("", 28, Palette.PURPLE, go_to.bind(leads_to))
	wallet.custom_minimum_size = Vector2(128, 64)
	wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(wallet)
	var row := UiKit.row(4)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 9
	row.offset_right = -11
	row.offset_bottom = -6
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet.add_child(row)
	row.add_child(UiKit.picture(icon, 38))
	var words := UiKit.text("0", 25)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(words)
	return words


func _build_home() -> void:
	var home := Control.new()
	home.set_anchors_preset(Control.PRESET_FULL_RECT)
	home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_all.add_child(home)
	_pages[Page.HOME] = home

	_title = Control.new()
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.offset_top = 104
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home.add_child(_title)
	_title.add_child(Logo.new())

	var play := UiKit.button("RACE", 84, UiKit.GREEN, play_pressed.emit, 9.0)
	play.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	play.offset_left = -190
	play.offset_right = 190
	play.offset_top = -NAV_HEIGHT - 252
	play.offset_bottom = -NAV_HEIGHT - 122
	home.add_child(play)
	var run := UiKit.button("ESCAPE", 54, Palette.ORANGE, run_pressed.emit, 6.0)
	run.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	run.offset_left = -190
	run.offset_right = 190
	run.offset_top = -NAV_HEIGHT - 116
	run.offset_bottom = -NAV_HEIGHT - 32
	home.add_child(run)

	_gift = _side_button(home, "gift", "", Palette.PINK, false, 0, _press_gift)
	_gift_time = _gift.get_meta("words")
	var goals := _side_button(home, "challenges", "Challenges", Palette.PURPLE, false, 1, go_to.bind(Page.CHALLENGES))
	_challenge_badge = UiKit.red_dot("1")
	goals.add_child(_challenge_badge)
	var friends_button := _side_button(home, "friends", "Friends", Palette.TEAL, true, 0, go_to.bind(Page.FRIENDS))
	_friends_badge = UiKit.red_dot("!")
	friends_button.add_child(_friends_badge)
	_side_button(home, "trophy", "Ranks", Palette.ORANGE, true, 1, go_to.bind(Page.RANKS))


## Round button at the side of the screen, with a word under it.
func _side_button(parent: Control, picture: String, words: String, color: Color, right: bool, spot: int, action: Callable) -> Button:
	var b := UiKit.button("", 20, color, action, 5.0)
	UiKit.make_round(b)
	b.set_anchors_preset(Control.PRESET_CENTER_RIGHT if right else Control.PRESET_CENTER_LEFT)
	b.offset_left = -112 if right else 14
	b.offset_right = -14 if right else 112
	b.offset_top = -180 + spot * 142
	b.offset_bottom = b.offset_top + 98
	UiKit.put_picture(b, picture, 17)
	parent.add_child(b)
	var tag := UiKit.card(color.darkened(0.18), 3)
	tag.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tag.offset_top = -14
	tag.offset_bottom = 24
	tag.custom_minimum_size.x = 100
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(tag)
	var label := UiKit.text(words, UiKit.fit(words, 19, 88))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_child(label)
	b.set_meta("words", label)
	return b


func _build_pages(col: Control) -> void:
	var powers := PagePowers.new()
	powers.bought.connect(refresh)
	powers.sound.connect(sound.emit)
	_shop = PageShop.new()
	_shop.ask = ask
	_shop.changed.connect(refresh)
	_shop.sound.connect(sound.emit)
	_shop.box_picked.connect(box_picked.emit)
	_shop.wear.connect(func(item: Dictionary) -> void:
		_tab = item.kind
		go_to(Page.GARAGE))
	_challenges = PageChallenges.new()
	_challenges.sound.connect(sound.emit)
	_challenges.collected.connect(func() -> void:
		var before := _shown_xp
		refresh()
		_level.fill(before, SaveData.xp))
	var coins := PageCoins.new()
	coins.soon.connect(_soon)
	var people := PageFriends.new()
	people.friends = friends
	people.code_pressed.connect(_type_code)
	people.picked.connect(_show_friend)
	people.match_pressed.connect(func() -> void:
		friends.open_match()
		go_to(Page.PRIVATE))
	var private := PagePrivate.new()
	private.friends = friends
	private.start.connect(private_pressed.emit)
	private.invite_pressed.connect(func() -> void:
		if party.is_on():
			_share(party.code)
		else:
			go_to(Page.FRIENDS))
	private.shared.connect(_share)
	private.left.connect(func() -> void:
		friends.leave()
		go_to(Page.FRIENDS))
	var settings := PageSettings.new()
	settings.changed.connect(settings_changed.emit)
	settings.debug_pressed.connect(debug_pressed.emit)
	for pair: Array in [[Page.SHOP, _shop], [Page.CHALLENGES, _challenges], [Page.POWERS, powers], [Page.COINS, coins], [Page.FRIENDS, people], [Page.PRIVATE, private], [Page.RANKS, PageRanks.new()], [Page.SETTINGS, settings]]:
		_pages[pair[0]] = pair[1]
		col.add_child(pair[1])


func _build_nav() -> void:
	_nav = PanelContainer.new()
	var skin := UiTheme.blob(UiKit.NAVY, 0, 0)
	skin.set_border_width_all(0)
	skin.border_width_top = 6
	_nav.add_theme_stylebox_override("panel", skin)
	_nav.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_nav.offset_top = -NAV_HEIGHT
	_all.add_child(_nav)
	var row := UiKit.row(0)
	_nav.add_child(row)
	for info: Array in NAV:
		var b := NavButton.new(info[1], info[2])
		b.pressed.connect(func() -> void:
			if _shop.busy:
				return
			sound.emit(&"tick", 1.0)
			go_to(info[0]))
		row.add_child(b)
		_nav_buttons[info[0]] = b
	# A red dot with the number of free toolboxes.
	_badge = UiKit.red_dot("1")
	_nav_buttons[Page.SHOP].add_child(_badge)


func _build_garage(box: Control) -> void:
	_info = PanelContainer.new()
	_info.custom_minimum_size.y = 118
	box.add_child(_info)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	box.add_child(tabs)
	for kind: String in TABS:
		var tab := UiKit.button(TABS[kind], 19, Palette.PURPLE, func() -> void:
			_tab = kind
			_shown = {}
			sound.emit(&"tick", 1.0)
			_refresh_garage())
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 52
		tabs.add_child(tab)
		_tab_buttons[kind] = tab
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 226
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	UiKit.finger_scroll(scroll, _grid)
	scroll.add_child(_grid)


func _process(dt: float) -> void:
	if not visible:
		return
	_clock += dt
	_show_gift()
	_title.rotation = sin(_clock * 2.0) * 0.025


## The name of the game, every letter dancing on its own.
class Logo extends Control:
	const WORDS: Array = [["HONK HOP", 78, 0.0], ["RACERS", 80, 84.0]]
	var _time := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			_time += dt
			queue_redraw()

	func _draw() -> void:
		var font := get_theme_default_font()
		for layer in 3: # Soft drop, outline, letters.
			for line in WORDS.size():
				var words: String = WORDS[line][0]
				var big: int = WORDS[line][1]
				var x := -font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x * 0.5
				for i in words.length():
					var wide := font.get_string_size(words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
					var hop := absf(sin(_time * 2.6 - i * 0.55 - line * 0.8)) * 7.0
					var at := Vector2(x + wide * 0.5, WORDS[line][2] + 70.0 - hop)
					draw_set_transform(at, (0.09 if (i + line) % 2 == 0 else -0.09) + sin(_time * 2.0 + i) * 0.03)
					var from := Vector2(-wide * 0.5, 0)
					match layer:
						0: draw_string_outline(font, from + Vector2(0, 9), words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, big, 26, Palette.INK)
						1: draw_string_outline(font, from, words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, big, 26, Palette.INK)
						2: draw_string(font, from, words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, big, Palette.YELLOW if line == 0 else Palette.PINK)
					x += wide
		draw_set_transform(Vector2.ZERO)


## One tab at the bottom. The one you're on is bigger and brighter.
class NavButton extends Button:
	var _icon: TextureRect
	var _words: Label
	var _on := false

	func _init(words: String, picture: String) -> void:
		focus_mode = Control.FOCUS_NONE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = Menu.NAV_HEIGHT - 6
		for state: String in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_icon = UiKit.picture(picture)
		add_child(_icon)
		_words = UiKit.text(words, 18)
		_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(_words)
		resized.connect(_place)

	func set_on(on: bool) -> void:
		var fresh := on and not _on
		_on = on
		size_flags_stretch_ratio = 1.25 if on else 1.0
		_place()
		queue_redraw()
		if fresh and is_inside_tree():
			UiKit.pop(_icon, 0.7)

	func _place() -> void:
		var big := 92.0 if _on else 66.0
		_icon.size = Vector2(big, big)
		_icon.position = Vector2(size.x * 0.5 - big * 0.5, -16.0 if _on else 10.0)
		_words.size = Vector2(size.x, 30)
		_words.position = Vector2(0, 76)
		_words.add_theme_color_override("font_color", Palette.YELLOW if _on else Palette.WHITE)

	func _draw() -> void:
		if _on:
			var box := StyleBoxFlat.new()
			box.bg_color = UiKit.SKY.darkened(0.12)
			box.border_color = Palette.INK
			box.set_border_width_all(6)
			box.border_width_bottom = 0
			box.corner_radius_top_left = 22
			box.corner_radius_top_right = 22
			draw_style_box(box, Rect2(Vector2(0, -22), Vector2(size.x, 400)))
