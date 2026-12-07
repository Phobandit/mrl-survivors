extends RefCounted
## The quest system's rules (feedback 100): which quests are active, counting progress, claiming
## rewards. The state is one dictionary, Meta.quests (saved with the user):
##   day, week      the real day / week the lists below were rolled for (see day_number / week_number)
##   daily, weekly  [{id, progress, claimed, (weekly) token, amount}]
##   points         activity points this week (GameData.QUEST_ACTIVITY_MAX opens the chest)
##   chest          true once this week's Activity chest was claimed
##   challenges     {id: {progress, claimed}} (never reset)
## Quest definitions are GameData.QUESTS. Days follow the real clock (a player can change it: that is fine).

## Tests move the clock with this many seconds.
static var clock_offset := 0.0


static func now() -> float:
	return Time.get_unix_time_from_system() + Time.get_time_zone_from_system()["bias"] * 60.0 + clock_offset


## Whole days since 1970-01-01 (the player's local time).
static func day_number() -> int:
	return int(floor(now() / 86400.0))


## Weeks start on Monday (1970-01-01 was a Thursday, so day 4 is the first Monday).
static func week_number(day: int = -1) -> int:
	return int(floor((float(day_number() if day < 0 else day) - 4.0) / 7.0))


## Seconds until the next day starts.
static func seconds_to_next_day() -> float:
	return 86400.0 - fmod(now(), 86400.0)


## Seconds until the next Monday.
static func seconds_to_next_week() -> float:
	var d := day_number()
	var next_monday := (week_number(d) + 1) * 7 + 4
	return (float(next_monday) * 86400.0) - now()


static func _blank() -> Dictionary:
	return {"day": -999999, "week": -999999, "daily": [], "weekly": [], "points": 0, "chest": false, "challenges": {}}


## Cleans a loaded save value into a quests dictionary.
static func clean(raw) -> Dictionary:
	var q := _blank()
	if raw is Dictionary:
		q["day"] = int(raw.get("day", q["day"]))
		q["week"] = int(raw.get("week", q["week"]))
		q["points"] = clampi(int(raw.get("points", 0)), 0, 100000)
		q["chest"] = bool(raw.get("chest", false))
		for cad in ["daily", "weekly"]:
			var list = raw.get(cad, [])
			if list is Array:
				for r in list:
					if r is Dictionary and GameData.QUESTS.has(String(r.get("id", ""))) and GameData.QUESTS[r["id"]]["cadence"] == cad:
						var e := {"id": String(r["id"]), "progress": maxi(0, int(r.get("progress", 0))), "claimed": bool(r.get("claimed", false))}
						if cad == "weekly":
							e["token"] = String(r.get("token", GameData.QUEST_WEEKLY_TOKENS[0]))
							if not e["token"] in GameData.QUEST_WEEKLY_TOKENS:
								e["token"] = GameData.QUEST_WEEKLY_TOKENS[0]
							e["amount"] = clampi(int(r.get("amount", 1)), 1, 2)
						q[cad].append(e)
		var ch = raw.get("challenges", {})
		if ch is Dictionary:
			for id in ch:
				if GameData.QUESTS.has(id) and GameData.QUESTS[id]["cadence"] == "challenge" and ch[id] is Dictionary:
					q["challenges"][id] = {"id": String(id), "progress": maxi(0, int(ch[id].get("progress", 0))), "claimed": bool(ch[id].get("claimed", false))}
	return q


## Rolls a new day's (and week's) quests when the date changed. Call before reading or counting.
static func refresh() -> void:
	var q: Dictionary = Meta.quests
	var d := day_number()
	var w := week_number(d)
	if int(q["day"]) != d or q["daily"].size() != GameData.QUEST_DAILY_COUNT:
		q["day"] = d
		q["daily"] = _roll("daily", GameData.QUEST_DAILY_COUNT, d * 7919 + 13)
	if int(q["week"]) != w or q["weekly"].size() != GameData.QUEST_WEEKLY_COUNT:
		q["week"] = w
		q["weekly"] = _roll("weekly", GameData.QUEST_WEEKLY_COUNT, w * 104729 + 7)
		q["points"] = 0
		q["chest"] = false
	for id in GameData.QUESTS:  # challenges exist from the start
		if GameData.QUESTS[id]["cadence"] == "challenge" and not q["challenges"].has(id):
			q["challenges"][id] = {"id": id, "progress": 0, "claimed": false}


static func _roll(cadence: String, count: int, seed_value: int) -> Array:
	var pool: Array = []
	for id in GameData.QUESTS:
		var def: Dictionary = GameData.QUESTS[id]
		if def["cadence"] == cadence and (not def.get("needs_consumables", false) or Meta.consumables_open()):
			pool.append(id)
	pool.sort()  # (a stable order, so the seeded shuffle gives the same set every time)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(pool.size() - 1, 0, -1):  # Fisher-Yates
		var j := rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var out: Array = []
	for id in pool.slice(0, mini(count, pool.size())):
		var e := {"id": id, "progress": 0, "claimed": false}
		if cadence == "weekly":
			e["token"] = GameData.QUEST_WEEKLY_TOKENS[rng.randi_range(0, GameData.QUEST_WEEKLY_TOKENS.size() - 1)]
			e["amount"] = rng.randi_range(1, 2)
		out.append(e)
	return out


## Counts `amount` toward every active "sum" quest of this stat (and the challenges).
static func add(stat: String, amount: int = 1) -> void:
	if amount <= 0:
		return
	refresh()
	_each(stat, func(e, def):
		if def["mode"] == "sum":
			e["progress"] = mini(int(def["target"]), int(e["progress"]) + amount))


## Keeps the best single value for the "max" quests of this stat.
static func best(stat: String, value: int) -> void:
	refresh()
	_each(stat, func(e, def):
		if def["mode"] == "max":
			e["progress"] = mini(int(def["target"]), maxi(int(e["progress"]), value)))


static func _each(stat: String, fn: Callable) -> void:
	var q: Dictionary = Meta.quests
	for cad in ["daily", "weekly"]:
		for e in q[cad]:
			var def: Dictionary = GameData.QUESTS[e["id"]]
			if def["stat"] == stat and not e["claimed"]:
				fn.call(e, def)
	for id in q["challenges"]:
		var def: Dictionary = GameData.QUESTS[id]
		if def["stat"] == stat:
			fn.call(q["challenges"][id], def)
			if def.get("unlocks", "") == "consumables" and int(q["challenges"][id]["progress"]) >= int(def["target"]):
				Meta.unlock_consumables()


static func target_of(e: Dictionary) -> int:
	return int(GameData.QUESTS[e["id"]]["target"])


static func is_done(e: Dictionary) -> bool:
	return int(e["progress"]) >= target_of(e)


## "Defeat 500 enemies": the quest's title with its target filled in.
static func title_of(id: String) -> String:
	var def: Dictionary = GameData.QUESTS[id]
	var t := Loc.t(String(def["title"]))
	return t % int(def["target"]) if "%d" in t else t


## Claims a finished daily or weekly quest: its crystals (and silver currency), and its activity points.
static func claim(cadence: String, index: int) -> bool:
	refresh()
	var list: Array = Meta.quests[cadence]
	if index < 0 or index >= list.size():
		return false
	var e: Dictionary = list[index]
	if e["claimed"] or not is_done(e):
		return false
	e["claimed"] = true
	if cadence == "daily":
		Meta.crystals += GameData.QUEST_DAILY_CRYSTALS
		Meta.quests["points"] = int(Meta.quests["points"]) + GameData.QUEST_DAILY_POINTS
	else:
		Meta.crystals += GameData.QUEST_WEEKLY_CRYSTALS
		Meta.add_currency(String(e["token"]), int(e["amount"]))
		Meta.quests["points"] = int(Meta.quests["points"]) + GameData.QUEST_WEEKLY_POINTS
	Meta.save_game()
	Meta.changed.emit()
	return true


static func chest_ready() -> bool:
	return int(Meta.quests["points"]) >= GameData.QUEST_ACTIVITY_MAX and not Meta.quests["chest"]


## Opens the Activity chest: one of each SSR banner currency.
static func claim_chest() -> bool:
	refresh()
	if not chest_ready():
		return false
	Meta.quests["chest"] = true
	for id in GameData.QUEST_CHEST:
		Meta.add_currency(id, int(GameData.QUEST_CHEST[id]))
	Meta.save_game()
	Meta.changed.emit()
	return true


## Claims a finished challenge's reward (a challenge's items go to the consumable stock).
static func claim_challenge(id: String) -> bool:
	refresh()
	var e: Dictionary = Meta.quests["challenges"].get(id, {})
	var def: Dictionary = GameData.QUESTS[id]
	if e.is_empty() or e["claimed"] or int(e["progress"]) < int(def["target"]):
		return false
	e["claimed"] = true
	var items: Dictionary = def.get("items", {})
	for cid in items:
		Meta.stock[cid] = mini(GameData.CONSUMABLE_MAX_STOCK, Meta.consumable_count(cid) + int(items[cid]))
	Meta.save_game()
	Meta.changed.emit()
	return true


## How many finished quests still wait to be claimed (a badge could show it).
static func claimable() -> int:
	refresh()
	var n := 0
	for cad in ["daily", "weekly"]:
		for e in Meta.quests[cad]:
			if not e["claimed"] and is_done(e):
				n += 1
	for id in Meta.quests["challenges"]:
		var e: Dictionary = Meta.quests["challenges"][id]
		if not e["claimed"] and int(e["progress"]) >= int(GameData.QUESTS[id]["target"]):
			n += 1
	return n + (1 if chest_ready() else 0)
