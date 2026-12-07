extends Node
## Quest system test: daily / weekly rolls and rollover, progress, claiming, the Activity chest,
## and the consumables lock behind the "Pick 100 level-up cards" challenge. Sandboxed save.
## Run: godot --headless --path . res://tests/quest_test.tscn

const QuestBook = preload("res://scripts/quests/quest_book.gd")
var failures: PackedStringArray = []


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures.append(what)


func _ready() -> void:
	Meta.begin_test_sandbox()
	Meta.reset()
	Meta.tutorials_off = false
	Meta.no_tutorial = false
	Meta.consumables_unlocked = false
	_run()
	print("QUEST TEST RESULT: " + ("PASS" if failures.is_empty() else "FAIL (%d)" % failures.size()))
	get_tree().quit(0 if failures.is_empty() else 1)


func _run() -> void:
	QuestBook.clock_offset = 0.0
	QuestBook.refresh()
	var q: Dictionary = Meta.quests
	_check(q["daily"].size() == 3 and q["weekly"].size() == 3, "3 dailies and 3 weeklies")
	for e in q["daily"]:
		_check(not GameData.QUESTS[e["id"]].get("needs_consumables", false), "locked consumables: no consumable quest (%s)" % e["id"])
	var ids := []
	for e in q["daily"]:
		ids.append(e["id"])
	QuestBook.refresh()
	var again := []
	for e in Meta.quests["daily"]:
		again.append(e["id"])
	_check(ids == again, "the same day keeps the same dailies")

	# Progress, claim, activity
	var crystals := Meta.crystals
	var e0: Dictionary = q["daily"][0]
	QuestBook.add(GameData.QUESTS[e0["id"]]["stat"], 100000)
	QuestBook.best(GameData.QUESTS[e0["id"]]["stat"], 100000)
	_check(QuestBook.is_done(e0), "a quest completes (%s)" % e0["id"])
	_check(QuestBook.claim("daily", 0) and Meta.crystals == crystals + GameData.QUEST_DAILY_CRYSTALS and int(q["points"]) == GameData.QUEST_DAILY_POINTS, "claiming gives crystals and activity")
	_check(not QuestBook.claim("daily", 0), "no double claim")

	# Rollover
	QuestBook.clock_offset = 86400.0 * 2
	QuestBook.refresh()
	_check(Meta.quests["daily"].size() == 3 and not Meta.quests["daily"][0]["claimed"] and int(Meta.quests["daily"][0]["progress"]) == 0, "the next day rolls fresh dailies")
	QuestBook.clock_offset = 86400.0 * 14
	QuestBook.refresh()
	_check(int(Meta.quests["points"]) == 0 and not Meta.quests["chest"], "a new week resets activity and the chest")

	# Chest
	Meta.quests["points"] = GameData.QUEST_ACTIVITY_MAX
	var gold: int = Meta.currency_count("gold_sigil") if Meta.has_method("currency_count") else 0
	_check(QuestBook.chest_ready() and QuestBook.claim_chest() and not QuestBook.claim_chest(), "the chest opens once")

	# Weekly token reward
	var w: Dictionary = Meta.quests["weekly"][0]
	w["progress"] = QuestBook.target_of(w)
	var before := Meta.crystals
	_check(QuestBook.claim("weekly", 0) and Meta.crystals == before + GameData.QUEST_WEEKLY_CRYSTALS, "weekly claim pays crystals")

	# Consumables lock
	_check(not Meta.consumables_open(), "consumables start locked")
	Meta.stock["reroll"] = 3
	_check(Meta.consumable_brought("reroll") == 0, "locked: none brought into a run")
	for i in 99:
		Meta.quest_add("levelups")
	_check(not Meta.consumables_unlocked, "99 level-ups: still locked")
	Meta.quest_add("levelups")
	_check(Meta.consumables_unlocked and Meta.consumables_open(), "the 100th level-up unlocks consumables")
	_check(QuestBook.claim_challenge("c_levelups") and not QuestBook.claim_challenge("c_levelups"), "the challenge pays once")
