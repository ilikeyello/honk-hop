class_name Challenges
## Daily, weekly and main challenges. Finishing one gives extra XP.
##
## The race calls count("wins") and so on. Everything is kept in SaveData.goals:
##   day, week        which day and week the lists below belong to
##   daily, weekly    [{ "id": "races", "have": 2, "paid": false }, ...]
##   total            { "races": 120, ... } since the very beginning
##   step             { "races": 2 }: which step of a main challenge you're on

enum Tab { DAILY, WEEKLY, MAIN }

## id: [words (%s = how many), icon, daily goal, weekly goal, main goals]
const LIST := {
	"races": ["Finish %s races", "private", 3, 20, [5, 25, 100, 300, 1000]],
	"podiums": ["Finish in the top 3, %s times", "trophy", 2, 10, []],
	"wins": ["Win %s races", "trophy", 1, 6, [1, 10, 50, 150, 500]],
	"coins": ["Grab %s coins on the road", "coin", 500, 4000, [1000, 7500, 40000, 150000, 500000]],
	"hits": ["Hit %s racers with power-ups", "glove", 4, 25, [5, 50, 250, 1000, 5000]],
	"dodges": ["Dodge %s attacks", "shield", 2, 12, []],
	"items": ["Use %s power-ups", "powerups", 15, 100, []],
	"rows": ["Get past %s rows of obstacles", "cones", 300, 2000, [250, 2000, 10000, 40000, 150000]],
	"ramps": ["Get %s ramp boosts", "rocket", 12, 80, [25, 200, 1000, 4000, 15000]],
	"squashes": ["Squash %s racers from above", "spring", 4, 25, [3, 25, 100, 400, 1500]],
	"clean": ["Finish %s races without a crash", "gear", 1, 5, [1, 10, 40, 120, 400]],
	"owned": ["Own %s things in the garage", "garage", 0, 0, [8, 15, 25, 38, 50]],
}
const DAILY_XP := 60
const WEEKLY_XP := 250
const MAIN_XP: Array[int] = [100, 250, 600, 1500, 4000]
const HOW_MANY := 3 ## In the daily and weekly lists.
## Nobody attacks until you own a power-up that does, so these have to wait.
const NEED_ATTACKS: Array[String] = ["hits", "dodges"]


## One line on the challenges page.
class Challenge:
	var id := ""
	var tab := Tab.DAILY
	var words := ""
	var icon := ""
	var have := 0
	var goal := 1
	var xp := 0
	var step := -1 ## Main challenges only: 0 to 4, 5 = all done.
	var paid := false

	func is_ready() -> bool:
		return have >= goal and not paid


## Adds to every challenge that is about this.
static func count(id: String, amount := 1) -> void:
	fresh()
	var g := SaveData.goals
	g.total[id] = g.total.get(id, 0) + amount
	for lines: Array in [g.daily, g.weekly]:
		for one: Dictionary in lines:
			if one.id == id:
				one.have += amount


static func list(tab: Tab) -> Array[Challenge]:
	fresh()
	var out: Array[Challenge] = []
	if tab == Tab.MAIN:
		for id: String in LIST:
			var goals: Array = LIST[id][4]
			if goals.is_empty():
				continue
			var step: int = SaveData.goals.step.get(id, 0)
			var c := _make(id, tab, goals[mini(step, goals.size() - 1)])
			c.step = step
			c.have = SaveData.owned.size() if id == "owned" else SaveData.goals.total.get(id, 0)
			c.paid = step >= goals.size()
			c.xp = MAIN_XP[mini(step, MAIN_XP.size() - 1)]
			out.append(c)
		return out
	for one: Dictionary in SaveData.goals.daily if tab == Tab.DAILY else SaveData.goals.weekly:
		var c := _make(one.id, tab, LIST[one.id][2 if tab == Tab.DAILY else 3])
		c.have = one.have
		c.paid = one.paid
		c.xp = DAILY_XP if tab == Tab.DAILY else WEEKLY_XP
		out.append(c)
	return out


static func _make(id: String, tab: Tab, goal: int) -> Challenge:
	var c := Challenge.new()
	c.id = id
	c.tab = tab
	c.goal = goal
	c.icon = LIST[id][1]
	c.words = LIST[id][0] % UiKit.commas(goal)
	if goal == 1:
		c.words = c.words.replace("1 races", "1 race")
	return c


## How many are waiting for you to collect the XP. Leave out `tab` for all of them.
static func ready_count(tab := -1) -> int:
	var many := 0
	for t: int in Tab.values():
		if tab < 0 or t == tab:
			many += list(t).filter(func(c: Challenge) -> bool: return c.is_ready()).size()
	return many


## Takes the XP. False if it isn't finished.
static func collect(c: Challenge) -> bool:
	if not c.is_ready():
		return false
	c.paid = true
	if c.tab == Tab.MAIN:
		SaveData.goals.step[c.id] = c.step + 1
	else:
		for one: Dictionary in SaveData.goals.daily if c.tab == Tab.DAILY else SaveData.goals.weekly:
			if one.id == c.id:
				one.paid = true
	SaveData.add_xp(c.xp)
	SaveData.save()
	return true


# --- New ones every day and every Monday ------------------------------------------

static func _local_time() -> float:
	return Time.get_unix_time_from_system() + Time.get_time_zone_from_system().bias * 60.0


## Seconds until this list is replaced.
static func time_left(tab: Tab) -> float:
	var now := _local_time()
	var day := floorf(now / 86400.0)
	if tab == Tab.DAILY:
		return (day + 1.0) * 86400.0 - now
	return (floorf((day + 3.0) / 7.0) * 7.0 + 4.0) * 86400.0 - now


## Makes sure today's lists are really today's. True if something is new.
static func fresh() -> bool:
	var g := SaveData.goals
	g.merge({ "day": -1, "week": -1, "daily": [], "weekly": [], "total": {}, "step": {} })
	var day := floori(_local_time() / 86400.0)
	var week := floori((day + 3) / 7.0) # 1970 started on a Thursday. Ours start on Monday.
	if g.day == day and g.week == week:
		return false
	if g.day != day:
		_replace("daily", 2, DAILY_XP)
		g.day = day
	if g.week != week:
		_replace("weekly", 3, WEEKLY_XP)
		g.week = week
	SaveData.save()
	return true


static func _replace(key: String, goal_at: int, xp: int) -> void:
	for one: Dictionary in SaveData.goals[key]: # Finished but forgot to collect? You still get it.
		if not one.paid and one.have >= LIST[one.id][goal_at]:
			SaveData.add_xp(xp)
	var ids: Array = LIST.keys().filter(func(id: String) -> bool:
		return LIST[id][goal_at] > 0 and (id not in NEED_ATTACKS or Powers.can_attack()))
	ids.shuffle()
	SaveData.goals[key] = ids.slice(0, HOW_MANY).map(func(id: String) -> Dictionary: return { "id": id, "have": 0, "paid": false })
