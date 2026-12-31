class_name Game
extends Node3D
## Runs the start page, the race and the podium: ticks the simulation, then
## shows what happened with karts, camera, sounds and HUD.

const NAMES: Array[String] = ["You", "Noodle", "Sir Honks", "Big Beans", "Pickles", "Waffles"]
const MAX_RACERS := 6
const KART := preload("res://scenes/kart.tscn")
const CHEER_TIME := 2.2  ## Seconds of cheering after you cross the line. Then you watch the others.
const WATCH_BOTS := 12.0 ## Longest wait when only bots are still driving.

var sim := RaceSim.new()

var in_menu := true
var on_podium := false

var _karts: Array[Kart] = []
var _bots: Array[BotBrain] = []
var _autopilot: BotBrain
var _camera: ChaseCamera
var _sfx: Sfx
var _fx: Fx
var _menu: Menu
var _debug: DebugPanel
var _flying := {} # Attack id -> model.
var _trail: TireTrail
var _passed := {} # Traffic that already honked at us.
var _locked := -1
var _beep_in := 0.0
var _clock := 0.0
var _coins: Coins
var _cops: CopCar # Escape: right behind you.
var _colors: Array[Color] = []
var _looks: Array[Dictionary] = []
var _stage: Stage
var _iris: Iris
var _party_in := 0.0
var _count_shown := 4
var _since_finish := 0.0
var _watching := -1 # You finished: the racer you're looking at now.
var _watched := 0.0 # Seconds since everybody who matters was in.
var _stay := 0.0 # Keep looking at them for this long.
var _endless := false # Escape: alone, until you crash.
var _maker: CourseLayout.Maker # Makes the road ahead in an Escape run.
var _record := false # Already further than ever before.
var _run_shown := false # The pop-up or the end card is up.
var _in_jail := false
var _revived := 0 # Times you kept going in this run.
var _ad_used := false # One ad per run.
var _blink := 0.0 # Seconds that nothing can hurt you, after keeping going.
var _online: OnlineRace # Racing with real players.
var _next_online: OnlineRace
var _held := -1.0 # Seconds we've been waiting for everybody. -1 = not waiting.
var _guests: Array[Dictionary] = [] # What the friends in a private match look like.
var _earned := 0     # Coins from this race.
var _crashed := false # Did you crash in this race?
var _traps := {} # Oil spill id -> who dropped it.
var _clean_rows := 0 # Rows you dodged in this race. Good for XP.

@onready var _track: Track = $Track
@onready var _hud: Hud = $Hud


func _ready() -> void:
	Tuning.load_saved()
	SaveData.load_saved()
	_camera = ChaseCamera.new()
	add_child(_camera)
	_sfx = Sfx.new()
	add_child(_sfx)
	_fx = Fx.new()
	add_child(_fx)
	_trail = TireTrail.new()
	add_child(_trail)
	_coins = Coins.new()
	add_child(_coins)
	_coins.collected.connect(_on_coin)
	_cops = CopCar.new(_sfx)
	_cops.struck.connect(_on_cops_struck)
	add_child(_cops)
	var input := PlayerInput.new()
	add_child(input)
	input.commanded.connect(_on_player_command)
	_stage = Stage.new()
	_stage.position = Vector3(0, 0, 2500)
	add_child(_stage)
	_iris = Iris.new()
	add_child(_iris)
	_hud.play_again.connect(func() -> void: _iris.wipe(open_menu.bind(Menu.Page.PRIVATE) if _menu.party.is_on() else start_race))
	_hud.menu_pressed.connect(func() -> void: _iris.wipe(open_menu.bind(Menu.Page.PRIVATE if is_private() and not _menu.party.is_on() else Menu.Page.HOME)))
	_hud.powers_pressed.connect(func() -> void: _iris.wipe(open_menu.bind(Menu.Page.POWERS)))
	_hud.challenges_pressed.connect(func() -> void: _iris.wipe(open_menu.bind(Menu.Page.CHALLENGES)))
	_hud.pause_pressed.connect(func() -> void:
		if _online:
			_hud.ask_leave()
		else:
			_debug.open(true))
	_hud.standings.skip_pressed.connect(func() -> void: _iris.wipe_soon(func() -> void:
		if not in_menu and not on_podium:
			show_podium()))
	_hud.leave_pressed.connect(func() -> void:
		_menu.friends.leave()
		_iris.wipe(open_menu))
	_hud.continue_card.paid.connect(func() -> void:
		SaveData.pay(_continue_price(), true)
		SaveData.save()
		_sfx.play(&"pickup")
		_keep_escaping())
	_hud.continue_card.ad_wanted.connect(func() -> void:
		_ad_used = true
		Ads.watch(self, _keep_escaping))
	_hud.continue_card.gave_up.connect(func() -> void: _iris.wipe_soon(_go_to_jail))
	_menu = Menu.new()
	add_child(_menu)
	_menu.play_pressed.connect(func() -> void: _iris.wipe(func() -> void:
		_stop_online()
		Tuning.rules = {}
		_endless = false
		start_race()))
	_menu.run_pressed.connect(func() -> void: _iris.wipe(func() -> void:
		_stop_online()
		Tuning.rules = {}
		_endless = true
		start_race()))
	_menu.private_pressed.connect(func(rules: Dictionary, looks: Array[Dictionary]) -> void:
		if not _menu.party.others.is_empty(): # Real people!
			var all := Tuning.shared()
			all.merge(rules, true)
			_menu.party.begin(all, rules.racers)
			return
		_stop_online()
		Tuning.rules = rules
		_guests = looks
		_endless = false
		_iris.wipe(start_race))
	_menu.party.race_wanted.connect(_party_race)
	_menu.party.go.connect(func() -> void: _held = -1.0)
	_menu.settings_changed.connect(_use_settings)
	_menu.debug_pressed.connect(func() -> void: _debug.open(false))
	_menu.look_changed.connect(_stage.show_home)
	_menu.page_changed.connect(_show_menu_page)
	_menu.sound.connect(func(what: StringName, pitch: float) -> void: _sfx.play(what, 0.8, pitch))
	_menu.open_toolbox = _stage.open_toolbox
	_menu.box_picked.connect(_stage.show_shop)
	_debug = DebugPanel.new()
	add_child(_debug)
	_debug.give_item.connect(func(kind: int) -> void: sim.give_item(0, kind))
	_debug.restart.connect(start_race)
	_debug.go_menu.connect(open_menu)
	_debug.skip_to_end.connect(_skip_to_end)
	_debug.attack_me.connect(_attack_me)
	_debug.unlock_all.connect(SaveData.unlock_all)
	_debug.lock_all.connect(SaveData.start_over)
	_debug.closed.connect(func() -> void:
		if in_menu:
			if Tuning.on("demo_friends") == _menu.friends.list.is_empty():
				_menu.friends.load_list()
			_menu.refresh())
	sim.happened.connect(_on_happened)
	for i in MAX_RACERS:
		var kart: Kart = KART.instantiate()
		$Karts.add_child(kart)
		_karts.append(kart)
		_colors.append(Palette.WHITE)
		_looks.append(SaveData.my_look())
	_use_settings()
	open_menu()


func _use_settings() -> void:
	_sfx.muted = not SaveData.settings.sound


func _buzz(milliseconds: int) -> void:
	if SaveData.settings.buzz:
		Input.vibrate_handheld(milliseconds)


## A private game with its own rules: just for fun, so no coins, XP or wins.
func is_private() -> bool:
	return not Tuning.rules.is_empty()


## Start page: your driver next to the car.
func open_menu(page := Menu.Page.HOME) -> void:
	if _online and not _online.needs_me():
		_stop_online()
	if _online == null: # Or else the race still goes on for somebody.
		Tuning.rules = {}
	_menu.party.back()
	in_menu = true
	on_podium = false
	_in_jail = false
	_endless = false
	_track.build(Tuning.num("race_length")) # Ready before you press Play.
	_menu.visible = true
	_hud.visible = false
	_show_road(false)
	_menu.go_to(page)
	_menu.show_oops()


# --- Racing with real players -------------------------------------------------------

## The host started a race. Build it, then wait for everybody.
func _party_race(info: Dictionary) -> void:
	info = JSON.parse_string(JSON.stringify(info)) # The same numbers for host and guests.
	var race := OnlineRace.make(info, sim, _menu.party)
	if race == null:
		_menu.friends.leave()
		return
	if _debug.visible:
		_debug.close()
	_menu.close_popup()
	_iris.wipe_soon(func() -> void:
		if not _menu.party.is_on(): # Over already.
			return
		_stop_online()
		Tuning.rules = OnlineRace.check_rules(info.get("rules"))
		_next_online = race
		start_race()
		_menu.party.set_up())


func _stop_online() -> void:
	if _online:
		_online.end()
		_online = null
	_held = -1.0


## We're done, but somebody else is still racing against our bots.
func _keep_going(dt: float) -> void:
	if not _online.needs_me():
		_stop_online()
		if in_menu:
			Tuning.rules = {}
		return
	for bot in _bots:
		bot.think(sim, dt)
	sim.step(dt)
	_online.tick()


## Somebody left the race: a bot takes the wheel.
func _bot_for(id: int) -> void:
	_bots.append(BotBrain.new(id, 0.85, 0.3, 1.0, id))
	_karts[id].name_tag("")


func _show_menu_page(page: Menu.Page) -> void:
	if page == Menu.Page.SHOP:
		_stage.show_shop()
	else:
		_stage.show_home(SaveData.my_look())


func start_race() -> void:
	_online = _next_online
	_next_online = null
	if _online:
		_endless = false
	in_menu = false
	on_podium = false
	_in_jail = false
	_menu.visible = false
	_hud.visible = true
	_stage.visible = false
	_show_road(true)
	_new_race()


## Everyone in finishing order. Who's still driving is placed by distance.
func show_podium() -> void:
	on_podium = true
	var looks: Array[Dictionary] = []
	var mine := 0
	for r in sim.ranking():
		if r.id == 0:
			mine = looks.size()
		looks.append(_looks[r.id])
	_show_road(false)
	_stage.show_podium(looks, mine)
	var old_xp := SaveData.xp
	if is_private():
		_hud.show_finish(mine + 1, sim.racers[0].finish_time, 0, old_xp, true, _menu.party.is_on())
		_menu.party.back()
	else:
		_earned += SaveData.earn(SaveData.PLACE_COINS[mini(mine, 5)] if looks.size() > 1 else 5)
		SaveData.add_race_xp(looks.size() - 1 - mine, _clean_rows)
		if mine == 0 and looks.size() > 1:
			SaveData.wins += 1
			_count("wins")
		_count("races")
		if mine < 3 and looks.size() > 3:
			_count("podiums")
		if not _crashed:
			_count("clean")
		SaveData.save()
		_hud.show_finish(mine + 1, sim.racers[0].finish_time, _earned, old_xp)
	_sfx.play(&"fanfare" if mine < 3 else &"womp")
	_party_in = 0.0


## For the challenges. Private games don't count.
func _count(what: String, amount := 1) -> void:
	if not is_private():
		Challenges.count(what, amount)


func _show_road(on: bool) -> void:
	if not on:
		_cops.stop()
	_track.visible = on
	_coins.visible = on
	_trail.visible = on
	$Karts.visible = on


func _wear_my_look() -> void:
	_wear(0, SaveData.my_look())


func _wear(id: int, look: Dictionary) -> void:
	_karts[id].dress(look)
	_colors[id] = look.Paint
	_looks[id] = look


func _new_race() -> void:
	var s := _online.race_seed if _online else 7 if Tuning.on("same_track") else randi()
	var course: Array[TrackFeature] = []
	_record = false
	_run_shown = false
	_revived = 0
	_ad_used = false
	_blink = 0.0
	_camera.close = _endless
	_camera.police = 0.0
	_camera.outro_side = 1.0
	_cops.stop()
	if _endless:
		_cops.reset()
		_track.build_endless()
		_maker = CourseLayout.Maker.new(s)
		while _maker.at < RUN_AHEAD:
			course.append_array(_maker.next(_heat()))
	else:
		_track.build(Tuning.num("race_length"))
		course = CourseLayout.make(_track.length, s)
	_track.show_course(course)
	_coins.place(_track, [] as Array[TrackFeature] if is_private() else course, _endless)
	var count := 1 if _endless else _online.looks.size() if _online else clampi(int(Tuning.num("racers")), 1, MAX_RACERS)
	sim.setup(NAMES.slice(0, count), course, _track.length, s, _online.spots if _online else [])
	if _endless:
		sim.length = INF
		sim.one_life = true
		sim.countdown = 0.7 # No long wait: one more try!
		sim.number_from(1000)
	if _online:
		_online.begin()
		_online.took_over.connect(_bot_for)
		_held = 0.0
	for model: Node3D in _flying.values():
		model.queue_free()
	_flying.clear()
	_passed.clear()
	_traps.clear()
	_trail.clear()
	_locked = -1
	_autopilot = BotBrain.new(0, 0.95, 0.3, 1.0, s)
	_bots.clear()
	const BOT_STYLES: Array = [[0.80, 0.45, 0.985], [0.90, 0.20, 1.0], [0.85, 0.35, 0.99], [0.76, 0.5, 0.98], [0.88, 0.3, 0.995]]
	for i in range(1, count):
		if _online and not _online.is_mine(i):
			continue
		var style: Array = BOT_STYLES[i - 1]
		_bots.append(BotBrain.new(i, style[0], style[1], style[2], s + i))
	_wear_my_look()
	var looks := SaveData.bot_looks(MAX_RACERS - 1)
	for i in MAX_RACERS:
		_karts[i].visible = i < count
		_karts[i].name_tag(_online.names[i] if _online and i > 0 and i < count else "")
		if _online:
			if i < count:
				_wear(i, _online.looks[i])
				_karts[i].reset(sim.racers[i])
				sim.racers[i].perks = Perks.of(_looks[i]) # No upgrades: the same for everybody.
			continue
		if i > 0:
			_wear(i, _guests[i - 1] if is_private() and i <= _guests.size() else looks[i - 1])
		if i < count:
			_karts[i].reset(sim.racers[i])
			sim.racers[i].perks = Perks.of(_looks[i])
			# Rivals use the same power-ups as you, so it stays fair.
			sim.racers[i].perks.pool = [] if is_private() else Powers.for_escape() if _endless else Powers.owned()
			if i == 0:
				sim.racers[i].perks.longer = Powers.bonuses()
	_count_shown = 4
	_clean_rows = 0
	_crashed = false
	_earned = 0
	_since_finish = 0.0
	_watching = -1
	_watched = 0.0
	_hud.reset(is_private(), SaveData.best_run if _endless else -1)


# --- Escape ------------------------------------------------------------------------

const RUN_AHEAD := 340.0 ## Metres of road that always have obstacles. The fog hides the rest.
const CARD_AFTER := 1.1  ## Seconds between the crash and the end card.

## How hard the next bit of road is: 0.13 at the start (a race starts at 0, but
## here you want something to do right away), slowly up to 1.
func _heat() -> float:
	return lerpf(1.0, 0.13, exp(-maxf(_maker.at, 0.0) / Tuning.num("run_ramp")))


## The whole game speeds up, jumps too. So everything stays possible, you just
## have to be quicker. Only time counts, so you never feel a sudden step.
func _run_speed() -> float:
	return lerpf(Tuning.num("run_start"), maxf(Tuning.num("run_top"), Tuning.num("run_start")), _run_warm())


## 0 at the start, slowly up to 1.
func _run_warm() -> float:
	return 1.0 - exp(-sim.time / Tuning.num("run_time"))


## New road in front, old road away, and once a lap everything jumps back.
func _keep_road_coming() -> void:
	var me := sim.racers[0]
	if _maker.at < me.track_distance + RUN_AHEAD:
		var more := _maker.next(_heat())
		sim.add_features(more)
		_coins.add(more)
		for f in more:
			_track.add_feature(f)
	for id in sim.forget_before(me.track_distance - 30.0):
		_track.remove_feature(id)
	if _track.keep_up(me.track_distance):
		_trail.clear()
	if not _record and SaveData.best_run > 0 and me.track_distance > SaveData.best_run:
		_record = true
		_hud.beat_best()
		_sfx.play(&"perfect")
		_fx.confetti(_karts[0].global_position + Vector3.UP * 2.0)


## Every time costs twice as much.
func _continue_price() -> int:
	return int(Tuning.num("run_price")) << mini(_revived, 10)


## It's over... or do you want to keep going?
func _offer_more() -> void:
	_run_shown = true
	SaveData.save()
	if _ad_used and not SaveData.can_pay(_continue_price(), true):
		_iris.wipe_soon(_go_to_jail)
	else:
		_hud.continue_card.open(_continue_price(), not _ad_used)
		_sfx.play(&"warn", 0.8, 0.8)


func _keep_escaping() -> void:
	_iris.wipe_soon(func() -> void:
		if in_menu or on_podium or not _endless:
			return
		_revived += 1
		_run_shown = false
		_since_finish = 0.0
		_blink = RaceSim.REVIVE_SAFE
		for id in sim.revive():
			_track.remove_feature(id)
		_karts[0].reset(sim.racers[0])
		_trail.clear()
		_cops.shake_off()
		_camera.police = 0.0
		_hud.keep_going()
		_sfx.play(&"honk"))


## The police got you: off to jail. The end card hangs over it.
func _go_to_jail() -> void:
	if in_menu or not _endless:
		return
	on_podium = true
	_in_jail = true
	_show_road(false)
	_hud.police.strength = 0.0
	_stage.show_jail(SaveData.my_look(), func(what: StringName, pitch: float) -> void: _sfx.play(what, 1.0, pitch))
	_end_run()


func _end_run() -> void:
	_run_shown = true
	var metres := maxi(0, int(sim.racers[0].track_distance))
	var best := SaveData.best_run
	var old_xp := SaveData.xp
	SaveData.best_run = maxi(best, metres)
	SaveData.add_run_xp(_clean_rows)
	SaveData.save()
	_hud.show_run(metres, best, _earned, old_xp)
	_sfx.play(&"fanfare" if metres > best else &"womp")


## Debug: puts everyone 150 m before the end, in the same order.
func _skip_to_end() -> void:
	if not sim.running or sim.finished_count > 0 or _endless:
		return
	var jump := sim.length - 150.0 - sim.ranking()[0].track_distance
	if jump > 0.0:
		for r in sim.racers:
			r.track_distance += jump
			r.prev_distance += jump


## Debug: a random attack from a random rival. In Escape: the police.
func _attack_me() -> void:
	if _endless:
		sim.chase = Tuning.num("run_chase")
		return
	if sim.running and sim.racers.size() > 1 and sim.racers[0].finish_time < 0.0:
		sim.attack(randi_range(1, sim.racers.size() - 1), 0, [Items.Kind.GLOVE, Items.Kind.PAINT, Items.Kind.DRONE, Items.Kind.HOOK, Items.Kind.HORN].pick_random())


func _physics_process(dt: float) -> void:
	Engine.time_scale = 1.0 if in_menu or on_podium else Tuning.num("game_speed")
	if _endless and sim.racers[0].finish_time < 0.0:
		Engine.time_scale *= _run_speed()
		sim.hurry = _run_speed()
	if in_menu or on_podium:
		if _online:
			_keep_going(dt)
		return
	if _held >= 0.0:
		_held += dt
		if _held > 25.0: # Something went wrong.
			_menu.friends.leave()
			_held = -1.0
			_iris.wipe(open_menu)
		return
	for bot in _bots:
		bot.think(sim, dt)
	if Tuning.on("autopilot"):
		_autopilot.think(sim, dt)
	var was_running := sim.running
	sim.step(dt)
	if _endless:
		_keep_road_coming()
	if _online:
		_online.tick()
	_crashed = _crashed or sim.racers[0].state == RacerState.State.FLAT
	_show_countdown(was_running)


func _show_countdown(was_running: bool) -> void:
	if was_running:
		return
	if sim.running:
		_hud.go()
		_sfx.play(&"honk")
		for kart in _karts:
			kart.kick(-6.0)
			_fx.puffs(kart.global_position)
		return
	var n := ceili(sim.countdown / RaceSim.COUNT_STEP)
	if n != _count_shown and n <= 3:
		_hud.count(n)
		_sfx.play(&"beep")
		for kart in _karts:
			kart.kick(5.0)
	_count_shown = n


func _process(dt: float) -> void:
	_clock += dt
	if in_menu:
		if _menu.page == Menu.Page.SHOP:
			_stage.film_shop(_camera, _clock)
		else:
			_stage.film_home(_camera, _menu.page == Menu.Page.GARAGE, _clock, dt)
		return
	if _in_jail:
		_stage.film_jail(_camera)
		return
	if on_podium:
		_stage.film_podium(_camera, dt)
		_party_in -= dt
		if _party_in < 0.0:
			_party_in = randf_range(0.7, 1.3)
			_fx.confetti(_stage.party_spot())
		return
	var t := Engine.get_physics_interpolation_fraction()
	for i in sim.racers.size():
		var r := sim.racers[i]
		var pace := _run_warm() if _endless else (sim.speed_bonus(r) - 1.0) / maxf(Tuning.num("dodge_bonus"), 0.01)
		_karts[i].draw_state(r, _track, t, _rival_ahead(r), pace, dt)
		var behind := sim.racers[0].track_distance - r.track_distance
		_karts[i].fade(i > 0 and behind > 1.0 and behind < 10.0 and sim.racers[0].finish_time < 0.0 \
				and absf(_karts[i].lane_visual - _karts[0].lane_visual) < 0.8, dt)
		if r.grounded and r.effects & RacerState.Effect.BOOST:
			_trail.burn(i, r.track_distance, _karts[i].global_transform)
	if _blink > 0.0: # Just bought another chance: you flicker while nothing can hurt you.
		_blink -= dt
		_karts[0].visible = _blink <= 0.0 or fmod(_blink, 0.24) < 0.15
	_track.animate(sim.time)
	if sim.racers[0].finish_time < 0.0:
		_track.clear_view(sim.racers[0].track_distance, _camera.sideways(), Tuning.num("cam_back") + _camera.police * 4.6)

	if _endless:
		var me_at := lerpf(sim.racers[0].prev_distance, sim.racers[0].track_distance, t)
		_cops.chase(sim, _track, me_at, dt)
		_camera.police = _cops.near
		var danger := clampf(sim.chase * 0.7, 0.0, 1.0) if sim.racers[0].finish_time < 0.0 else 1.0 if sim.caught else 0.0
		_hud.police.strength = move_toward(_hud.police.strength, danger, 3.0 * dt)

	_draw_attacks(t)

	var me := sim.racers[0]
	if me.finish_time >= 0.0:
		_since_finish += dt
		if _endless:
			_track.clear_shot(_camera.global_position, _karts[0].global_position + Vector3.UP)
			if _since_finish > CARD_AFTER and not _run_shown:
				_offer_more()
		elif _since_finish > CHEER_TIME and _watch_the_rest(dt):
			_iris.wipe(show_podium)
	var intro := 1.0 if sim.running else 1.0 - clampf((sim.countdown - 0.3) / (RaceSim.COUNT_STEP * 3.0), 0.0, 1.0)
	var star := me if _watching < 0 else sim.racers[_watching]
	_camera.follow(_track, lerpf(star.prev_distance, star.track_distance, t), _karts[star.id].lane_visual,
			lerpf(star.prev_height, star.height, t), star.boost_time > 0.0 or star.rocket_time > 0.0, intro, _since_finish if _watching < 0 else 0.0, dt)
	_coins.update(me, _clock, dt)
	_aim(me)
	_warn(dt)
	_listen_to_traffic(me)
	var spots: Array[float] = []
	for r in sim.racers:
		spots.append(sim.progress(r))
	_hud.update_race(me, spots, _colors, _earned)
	_hud.show_stats(_stats_text(me) if Tuning.on("show_stats") else "")


## You're in, but the race isn't over. Shows who's still driving, with the live
## order on top. Returns true when the places are final: all friends are in, and
## so is the whole podium.
func _watch_the_rest(dt: float) -> bool:
	var friends: Array[String] = []
	var in_already := 0
	var next: RacerState = null
	for r in sim.ranking():
		var friend := _online != null and _online.is_driving(r.id)
		if friend:
			friends.append(_online.names[r.id])
		if r.finish_time >= 0.0:
			in_already += 1
		elif next == null or friend and friends.size() == 1: # Rather a friend than a bot.
			next = r
	if friends.is_empty():
		_watched += dt
	var over := next == null or friends.is_empty() and (in_already >= mini(3, sim.racers.size()) or _watched > WATCH_BOTS)
	if over and _watching < 0:
		return true # Nothing to see.
	if _watching < 0:
		var names: Array[String] = []
		var icons: Array[Texture2D] = []
		for r in sim.racers:
			var who: String = _online.names[r.id] if _online else ""
			names.append("You" if r.id == 0 else who if who != "" else Catalog.find(_looks[r.id].driver).name)
			icons.append(UiKit.icon_of(_looks[r.id].driver))
		_hud.standings.open(names, icons, not friends.is_empty())
	# Look at the next one until they're in, and a moment longer.
	var star: RacerState = sim.racers[_watching] if _watching >= 0 else null
	if star and star.finish_time >= 0.0:
		_stay -= dt
	if over and (star == null or star.finish_time < 0.0 or _stay <= 0.0):
		return true
	if next and (star == null or star.finish_time >= 0.0 and _stay <= 0.0):
		_watching = next.id
		_stay = 0.9
		_camera.cut_to(_karts[next.id].lane_visual, next.height)
	_hud.standings.update(sim.ranking(), sim.length, friends, dt)
	return false


func _stats_text(me: RacerState) -> String:
	var order := sim.ranking()
	if _endless:
		return "FPS %d\nSpeed %.1f (x%.2f)\nHard %d%%\nThings on the road %d" % [Engine.get_frames_per_second(), me.speed * _run_speed(), _run_speed(), _heat() * 100.0, sim.features.size()]
	return "FPS %d\nSpeed %.1f\nTo leader %.0f m\nPack spread %.0f m\nRubber band %+.1f%%\n%s" % [
		Engine.get_frames_per_second(), me.speed,
		order[0].track_distance - me.track_distance,
		order[0].track_distance - order[-1].track_distance,
		me.rubber * 100.0, RacerState.State.keys()[me.state]]


## Metres to the car whose slipstream this racer is in.
func _rival_ahead(r: RacerState) -> float:
	var best := RaceSim.DRAFT_FAR
	for o in sim.racers:
		var gap := o.track_distance - r.track_distance
		if o != r and o.lane_index == r.lane_index and gap > 0.0 and gap < best:
			best = gap
	return best


# --- Attacks ----------------------------------------------------------------------

## Draws whatever is flying: from the thrower to the target, always on time.
func _draw_attacks(t: float) -> void:
	var alive := {}
	for a in sim.attacks:
		alive[a.id] = true
		if not _flying.has(a.id):
			var fresh := Models.make(Items.MODELS[a.kind]) if a.kind != Items.Kind.HORN else Node3D.new()
			add_child(fresh)
			_flying[a.id] = fresh
		var target := sim.racers[a.target]
		var k := a.progress()
		var there := lerpf(target.prev_distance, target.track_distance, t)
		var x := (float(a.aim) if a.dodged else _karts[a.target].lane_visual) * Track.LANE_WIDTH # Dodged = flies on in the old lane.
		var from_x := _karts[a.owner].lane_visual * Track.LANE_WIDTH
		var height := target.height + 0.9
		var size := 1.5
		var model: Node3D = _flying[a.id]
		match a.kind:
			Items.Kind.DRONE: # Flies in high, then hangs over its victim.
				height += lerpf(7.0, 2.2, smoothstep(0.0, 0.8, k)) + sin(_clock * 6.0) * 0.12
				size = 1.7
			Items.Kind.PAINT: # A big lob.
				height += sin(k * PI) * 6.0
		model.transform = _track.sample(lerpf(a.from, there, k), lerpf(from_x, x, smoothstep(0.0, 0.6, k)), height).scaled_local(Vector3.ONE * size)
		match a.kind:
			Items.Kind.GLOVE, Items.Kind.HOOK:
				model.rotate_object_local(Vector3.BACK, _clock * 9.0)
			Items.Kind.PAINT:
				model.rotate_object_local(Vector3.RIGHT, _clock * 5.0)
	for id: int in _flying.keys():
		if not alive.has(id):
			_flying[id].queue_free()
			_flying.erase(id)


## Crosshairs on everyone your power-up would go after.
func _aim(me: RacerState) -> void:
	_hud.lock_on.marks.clear()
	if me.item < 0 or me.finish_time >= 0.0 or not sim.running:
		_locked = -1
		return
	var targets := sim.targets_of(0, me.item)
	for id in targets:
		var at := _karts[id].global_position + Vector3.UP * 0.9
		if _camera.is_position_behind(at):
			continue
		var mark := LockOn.Mark.new()
		var screen := _hud.lock_on.size
		mark.at = _camera.unproject_position(at).clamp(Vector2(60, 190), screen - Vector2(90, 220))
		var metres := sim.racers[id].track_distance - me.track_distance
		mark.size = clampf(620.0 / maxf(metres + 8.0, 1.0), 32.0, 64.0)
		mark.id = id
		_hud.lock_on.marks.append(mark)
	var first := targets[0] if not targets.is_empty() else -1
	if first != _locked:
		_locked = first
		if first >= 0:
			_sfx.play(&"lock", 0.7)


## The warning sign for the most urgent attack on you.
func _warn(dt: float) -> void:
	var worst: RaceSim.Attack = null
	for a in sim.attacks:
		if a.target == 0 and not a.dodged and (worst == null or a.time_left < worst.time_left):
			worst = a
	if worst == null or sim.racers[0].finish_time >= 0.0:
		_hud.warning.calm()
		return
	_hud.warning.show_attack(worst.progress(), worst.open)
	_beep_in -= dt
	if _beep_in <= 0.0:
		_beep_in = lerpf(0.34, 0.08, worst.progress())
		_sfx.play(&"warn", 0.7, 1.35 if worst.open else 1.0)


## Cars honk and whoosh when you squeeze past them.
func _listen_to_traffic(me: RacerState) -> void:
	for f in sim.near_features():
		if f.drive == 0 or _passed.has(f.id) or absf(sim.gap_to(f, me)) > f.half_length:
			continue
		if absi(f.lane - me.lane_index) == 1:
			_passed[f.id] = true
			_sfx.play(&"wind", 0.8, 1.2 if f.drive < 0 else 0.9)
			if f.drive < 0 or randf() < 0.4:
				_sfx.play(&"horn_pass", 0.55, 0.8 if f.kind == TrackFeature.Kind.BUS else 1.15)
			_camera.shake(0.22 if f.drive < 0 else 0.1)


func _on_coin(at: Vector3, worth: int) -> void:
	if _endless:
		SaveData.wrenches += worth
		_earned += worth
	else:
		_earned += SaveData.earn(worth)
		_count("coins", worth)
	if worth > 1:
		_fx.stars(at)
	_sfx.play(&"coin", 0.7, 1.0 + minf(_coins.picked % 8, 7) * 0.05)
	_fx.sparkle(at)


func _on_player_command(cmd: RaceSim.Command) -> void:
	if not in_menu and _held < 0.0 and not Tuning.on("autopilot"):
		sim.command(0, cmd)


# --- Showing what happened --------------------------------------------------------

## How loud something is, based on how far that racer is from the player.
func _loudness(id: int) -> float:
	if id == 0:
		return 1.0
	var gap := absf(sim.racers[id].track_distance - sim.racers[0].track_distance)
	return 0.5 * clampf(1.0 - gap / 30.0, 0.0, 1.0)


func _on_happened(event: StringName, id: int, other: int) -> void:
	if in_menu or on_podium: # The race goes on without us, for somebody else.
		return
	var kart := _karts[id]
	var at := kart.global_position + Vector3.UP * 0.6
	var loud := _loudness(id)
	var mine := id == 0
	match event:
		&"lane":
			_sfx.play(&"whoosh", loud)
		&"jump", &"hop":
			kart.kick(12.0 if other == 1 and event == &"jump" else 8.0)
			_sfx.play(&"boing", loud, 1.5 if other == 1 and event == &"jump" else 1.0)
			_fx.puffs(at, 4)
		&"ramp":
			kart.kick(9.0)
			_sfx.play(&"boing", loud, 0.8)
			if mine:
				_sfx.play(&"perfect")
				_sfx.play(&"boost")
				_camera.punch(9.0)
				_count("ramps")
			_fx.boost_ring(kart.global_transform, Palette.YELLOW)
		&"start_boost":
			_fx.boost_ring(kart.global_transform, Palette.YELLOW)
			kart.kick(9.0)
			_fx.stars(at)
			_sfx.play(&"boost", loud)
			if mine:
				_camera.punch(9.0)
		&"too_soon":
			if mine:
				_fx.smoke(at) # The engine chokes.
				_sfx.play(&"beep", 0.6, 0.5)
		&"attack_start":
			if mine:
				_buzz(40)
		&"attack_hit":
			_show_attack_hit(id, other)
		&"attack_missed", &"dodged":
			_fx.puffs(at, 5)
			if event == &"dodged":
				_fx.sparkle(at + Vector3.UP)
			if mine and event == &"dodged":
				_hud.warning.dodged()
				_count("dodges")
				_sfx.play(&"perfect")
				_camera.punch(5.0)
			elif other == 0:
				_mark_result(id, false)
		&"no_target":
			if mine:
				_hud.refuse_item()
				_sfx.play(&"beep", 0.5, 0.6)
		&"stomp": # Landed on an obstacle: boing, never a crash.
			kart.kick(11.0)
			_track.bounce(other)
			_fx.puffs(at, 7)
			_sfx.play(&"boing", loud, 1.25)
			_sfx.play(&"slam", loud * 0.45, 1.6)
			if mine:
				_camera.punch(4.0)
				_buzz(25)
		&"clean": # Dodged a row: a tick that climbs higher and higher.
			if mine:
				_count("rows")
				_clean_rows += 1
				_sfx.play(&"tick", 0.8, 0.8 + minf(other, 14) * 0.07)
		&"saved": # Made it at the very last moment.
			_fx.sparkle(at + Vector3.UP)
			if mine:
				_sfx.play(&"ting", 0.45, 1.5)
		&"close":
			if mine:
				_sfx.play(&"wind", 0.7, 1.3) # Just a sound: it must not feel like a boost.
		&"land":
			kart.kick(-7.0)
			_fx.puffs(at, 5)
			if other >= 0: # Onto a roof.
				_track.bounce(other, 0.12)
				_sfx.play(&"slam", loud * 0.7, 1.3)
				if mine:
					_camera.shake(0.25)
		&"duck":
			_sfx.play(&"whoosh", loud, 0.6)
		&"slam": # Swiped down: a short, light thump. It happens a lot.
			kart.kick(-9.0)
			_sfx.play(&"slam", loud * 0.45, 1.5)
			_fx.puffs(at, 5)
			if other >= 0:
				_track.bounce(other, 0.14)
			if mine:
				_camera.shake(0.14)
		&"curb":
			kart.nudge(other)
			_sfx.play(&"bonk", loud * 0.5, 1.4)
		&"shove", &"bounce":
			var dir := signf(sim.racers[other].lane_index - sim.racers[id].lane_index)
			if event == &"bounce":
				kart.nudge(dir)
			_karts[other].kick(-9.0)
			kart.kick(7.0)
			_fx.stars((at + _karts[other].global_position) * 0.5)
			_sfx.play(&"bonk", maxf(loud, _loudness(other)))
			if mine:
				_camera.shake(0.15)
			elif other == 0:
				_camera.shake(0.4)
		&"bump":
			_karts[other].kick(6.0)
			kart.kick(-6.0)
			_sfx.play(&"bonk", loud * 0.6, 1.3)
		&"head_hop": # Landed on a head: just a wobble.
			kart.kick(9.0)
			_karts[other].wobble()
			_sfx.play(&"boing", maxf(loud, _loudness(other)) * 0.8, 1.4)
		&"head_bonk": # Slammed down on somebody: squashed!
			kart.kick(10.0)
			var hit := sim.racers[other]
			_fx.shockwave(_track.sample(hit.track_distance, hit.lane_index * Track.LANE_WIDTH), 3.5)
			_sfx.play(&"slam", maxf(loud, _loudness(other)))
			if mine:
				_camera.shake(0.45)
				_mark_result(other, true)
				_count("squashes")
			_fx.stars(_karts[other].global_position + Vector3.UP)
			_sfx.play(&"boing", maxf(loud, _loudness(other)), 1.3)
			_sfx.play(&"bonk", maxf(loud, _loudness(other)))
			if other == 0:
				_camera.shake(0.6)
		&"pad", &"draft":
			kart.kick(5.0)
			_fx.boost_ring(kart.global_transform, Palette.GLOW)
			_sfx.play(&"boost", loud, 1.0 if event == &"pad" else 1.25)
			if mine:
				_camera.punch(8.0 if event == &"pad" else 5.0)
		&"bonk": # Crash: big one.
			kart.kick(-14.0)
			_track.knock(other, -1.0 if kart.lane_visual > 0.1 else 1.0)
			_sfx.play(&"bonk", loud)
			_sfx.play(&"smash", loud * 0.6, 0.8)
			_fx.stars(at)
			_fx.smoke(at)
			if mine:
				_camera.shake(1.0)
				_buzz(80)
		&"slip", &"rammed": # Spin: small one.
			_fx.smoke(at)
			_sfx.play(&"splat" if event == &"slip" else &"bonk", maxf(loud, _loudness(other) if event == &"rammed" else 0.0), 1.2)
			if mine:
				_camera.shake(0.35)
			if event == &"slip" and _traps.has(other) and _traps[other] != id:
				_celebrate(_traps[other], id)
			elif event == &"rammed" and sim.racers[other].turbo_time > 0.0:
				_celebrate(other, id)
		&"smash":
			_fx.splinters(at)
			_sfx.play(&"smash", loud)
			if mine:
				_camera.shake(0.4)
		&"immune": # Their gear shrugs it off.
			_sfx.play(&"ting", loud, 1.4)
			_fx.boost_ring(kart.global_transform, Palette.LIME)
		&"blocked":
			_fx.stars(at)
			_sfx.play(&"ting", loud)
			_fx.boost_ring(kart.global_transform, Palette.GLOW)
		&"trap":
			_traps[other] = id
			for f in sim.features:
				if f.id == other:
					_track.add_feature(f)
		&"trap_gone":
			_track.remove_feature(other)
		&"item":
			if mine:
				_sfx.play(&"pickup")
				_fx.stars(at + Vector3.UP)
		&"cops_hit": # Escape: your power-up is on its way to the police.
			_cops.hit(other)
		&"use":
			_show_item_use(id, other, loud, mine)
		&"punched":
			_squash_fx(id)
			_celebrate(other, id)
		&"scrape": # Escape: slid into the side of something.
			kart.kick(-6.0)
			_track.knock(other, -1.0 if kart.lane_visual > 0.1 else 1.0)
			_fx.stars(at)
			_fx.smoke(at)
			_sfx.play(&"bonk", loud, 1.1)
			_sfx.play(&"screech", loud)
			_camera.shake(0.5)
			_buzz(50)
		&"over": # The end of an Escape run. other = 1: the police got you.
			# The camera swings round over the emptiest side of the road.
			var lane := sim.racers[0].lane_index
			_camera.outro_side = -1.0 if lane == 1 or lane == 0 and _bus_beside(1) else 1.0
			_sfx.play(&"screech" if other == 1 else &"smash")
			_hud.end_race()
			_buzz(120)
		&"finish":
			_fx.confetti(_karts[id].global_position + Vector3.UP * 2.0)
			if mine:
				_sfx.play(&"perfect")
				_sfx.play(&"honk")
				_hud.end_race()
				SaveData.save()


func _bus_beside(lane: int) -> bool:
	for f in sim.near_features():
		if f.lane == lane and f.has_roof() and absf(sim.gap_to(f, sim.racers[0])) < f.half_length + 9.0:
			return true
	return false


## Shows on the target itself if your attack worked.
func _mark_result(id: int, hit: bool) -> void:
	var at := _karts[id].global_position + Vector3.UP * 0.9
	if not _camera.is_position_behind(at):
		_hud.lock_on.result(_camera.unproject_position(at), hit)


## Escape: it hit the police car. Bye bye!
func _on_cops_struck(kind: int, at: Vector3) -> void:
	_fx.stars(at)
	_fx.smoke(at)
	if kind == Items.Kind.PAINT:
		_fx.paint(at)
	_sfx.play(&"splat" if kind == Items.Kind.SPILL or kind == Items.Kind.PAINT else &"bonk")
	_sfx.play(&"screech", 0.9)
	_sfx.play(&"perfect", 0.9, 1.15)
	_camera.shake(0.3)
	_karts[0].cheer()


func _squash_fx(id: int) -> void:
	_karts[id].kick(-14.0)
	_fx.stars(_karts[id].global_position + Vector3.UP * 0.6)
	_sfx.play(&"bonk", maxf(_loudness(id), 0.3))
	if id == 0:
		_camera.shake(0.9)
		_buzz(80)


func _show_attack_hit(id: int, by: int) -> void:
	var kind := sim.last_attack.kind
	if kind == Items.Kind.PAINT:
		_fx.paint(_karts[id].global_position + Vector3.UP * 1.4)
		_sfx.play(&"splat", maxf(_loudness(id), 0.3), 0.8)
		if id == 0:
			_hud.paint.splash(Items.PAINT_TIME)
	elif kind == Items.Kind.HOOK:
		_sfx.play(&"launch", maxf(_loudness(id), _loudness(by)), 1.4)
		_fx.smoke(_karts[id].global_position)
		_fx.boost_ring(_karts[by].global_transform, Palette.LIME)
	else:
		_squash_fx(id)
	_celebrate(by, id)


## A power-up hit somebody: whoever used it jumps up and spins in their car.
func _celebrate(who: int, target: int) -> void:
	if who == target:
		return
	_karts[who].cheer()
	if who == 0:
		_mark_result(target, true)
		_count("hits")
		_fx.stars(_karts[0].global_position + Vector3.UP * 2.2)
		_sfx.play(&"perfect", 0.9, 1.15)


func _show_item_use(id: int, kind: int, loud: float, mine: bool) -> void:
	_karts[id].kick(8.0)
	match kind:
		Items.Kind.TURBO:
			_sfx.play(&"boost", loud, 0.8)
		Items.Kind.ROCKET:
			_sfx.play(&"rocket", loud)
		Items.Kind.SHIELD:
			_sfx.play(&"ting", loud, 0.7)
		Items.Kind.GLOVE, Items.Kind.HOOK, Items.Kind.PAINT, Items.Kind.DRONE:
			_sfx.play(&"launch", loud)
		Items.Kind.SPILL:
			_sfx.play(&"splat", loud, 0.8)
		Items.Kind.SPRINGS:
			_sfx.play(&"boing", loud, 0.6)
		Items.Kind.MAGNET:
			_sfx.play(&"lock", loud, 0.6)
		Items.Kind.HORN:
			_sfx.play(&"megahonk", maxf(loud, 0.4))
			var s := sim.racers[id]
			_fx.shockwave(_track.sample(s.track_distance, s.lane_index * Track.LANE_WIDTH), 16.0)
			_camera.shake(0.4)
	if mine:
		_count("items")
		if kind == Items.Kind.TURBO or kind == Items.Kind.ROCKET:
			_camera.punch(9.0)
