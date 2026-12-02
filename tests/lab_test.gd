extends Node
## Test Lab "weapon_rewards" test: weapons are rewards (level-ups offer traits only, Outposts give
## new weapons, Camps / Strongholds / events give weapon levels, max level 5, trait tiers carry the
## removed steps' stats). Standard mode must stay exactly as it was. Never touches the real save.
## Run: godot --headless --path . res://tests/lab_test.tscn

const MainScript = preload("res://scripts/main.gd")

var main
var failures: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Meta.begin_test_sandbox()
	Meta.reset()
	main = MainScript.new()
	add_child(main)
	Engine.max_physics_steps_per_frame = 16
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _start(mode: String, hero: String = "vixen", rng: int = 77):
	seed(rng)
	Meta.selected_hero = hero
	Meta.selected_stage = "meadow"
	if main.current != null and "running" in main.current:
		main.current.running = false
	main.game_mode = mode
	main.start_run()
	await get_tree().process_frame
	await get_tree().process_frame
	var w = main.current
	w.events.next_t = 1e9
	w.player.xp_next = 1e9
	w.spawn_acc = -1e9
	w.next_swarm = 1e9
	w.next_elite = 1e9
	return w


func _run() -> void:
	_data()
	await _modes()
	await _levelups()
	await _rewards()
	await _packages()
	await _debug()
	print("LAB TEST RESULT: ", "PASS" if failures.is_empty() else "FAIL (%d)" % failures.size())
	for f in failures:
		print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)


## The lab data: steps + packages equal the old 9 steps for every weapon; standard data untouched.
func _data() -> void:
	_check(GameData.WEAPON_MAX_LEVEL == 10 and GameData.weapon_max_level() == 10, "standard max level is 10")
	_check(GameData.weapon_max_level(true) == 5 and GameData.LAB_WEAPON_MAX_LEVEL == 5, "lab max level is 5")
	_check(GameData.weapon_rewards(GameData.GAME_MODES["test"]) and not GameData.weapon_rewards(GameData.GAME_MODES["standard"]), "only the Test Lab has weapon_rewards")
	for id in GameData.WEAPONS:
		_check(GameData.WEAPONS[id]["steps"].size() == 9, "%s: standard keeps 9 steps" % id)
		_check(GameData.LAB_WEAPONS[id]["steps"].size() == 4 and GameData.LAB_WEAPONS[id]["packages"].size() == GameData.trait_tiers(id), "%s: 4 lab steps and one package per trait tier" % id)
		var old: Dictionary = GameData.weapon_stats(id, 10)
		var now: Dictionary = GameData.weapon_stats(id, 5, true, GameData.trait_tiers(id))
		var same := true
		for k in old:
			if absf(float(old[k]) - float(now.get(k, 0.0))) > 0.0001:
				same = false
				print("     %s %s: old %s, lab %s" % [id, k, old[k], now.get(k)])
		for k in now:
			if not old.has(k):
				same = false
		_check(same, "%s: lab level 5 + every package = the old level 10" % id)
		var bare: Dictionary = GameData.weapon_stats(id, 5, true, 0)
		_check(float(bare.get("damage", 0)) < float(old["damage"]), "%s: a level-5 weapon without trait packages is weaker than the old level 10" % id)


func _modes() -> void:
	var w = await _start("standard")
	var wp = w.player.weapons.values()[0]
	_check(wp.max_level() == 10 and not wp.lab(), "standard run: weapons cap at 10")
	wp.level = 4
	wp.level_up()
	_check(wp.level == 5 and wp.stats == GameData.weapon_stats(wp.id, 5), "standard run: level steps are the old ones")
	w = await _start("test")
	wp = w.player.weapons.values()[0]
	_check(wp.max_level() == 5 and wp.lab(), "Test Lab run: weapons cap at 5")
	for i in 8:
		wp.level_up()
	_check(wp.level == 5, "Test Lab weapon level stops at 5")
	var before: Dictionary = wp.stats.duplicate()
	wp.add_trait(GameData.tier_choices(wp.id, 0)[0]["id"])
	var pk: Dictionary = GameData.tier_package(wp.id, 0)
	_check(not pk.is_empty() and (wp.stats != before), "a tier-1 trait also grants its stat package")


func _pickups(w, kind: String) -> Array:
	return w.pickups.filter(func(p): return is_instance_valid(p) and p.kind == kind)


## Drops a chest or cache on the hero and lets the pickup run.
func _collect(w, kind: String) -> void:
	w.spawn_pickup(kind, w.player.position + Vector2(4, 0), 1)
	await _frames(3)


## An Outpost / Camp next to the hero, awake, then every guard killed: returns the camp.
func _clear_camp(w, sid: String):
	var c = w.camps.spawn_camp(sid, w.player.position + Vector2(0, 16000))
	w.player.position = c.position + Vector2(0, c.layout["half"].y + 700.0)
	await _frames(3)
	for e in c.guards.duplicate():
		e.take_damage(e.hp + 10.0, Vector2.ZERO, false)
	await _frames(2)
	return c


func _quiet(w) -> void:
	for e in w.enemies:
		if e.camp == null:
			e.dead = true
			e.visible = false
	w.enemies_dirty = true


func _take(w, index: int = 0) -> void:
	w.hud.option_actions[index].call()
	await _frames(2)


## Test Lab level-ups: generic traits only, never a weapon card; standard still rolls weapons.
func _levelups() -> void:
	var w = await _start("test")
	var kinds := {}
	for i in 60:
		for o in w.player.get_upgrade_options(3):
			kinds[o["kind"]] = true
	_check(kinds.keys() == ["generic"], "Test Lab level-ups offer generic traits only (%s)" % str(kinds.keys()))
	_check(w.player.has_any_option(), "...and the pool is never empty")
	var four: Array = w.player.get_upgrade_options(4)
	_check(four.size() == 4 and four.all(func(o): return o["kind"] == "generic"), "the 4-card necklace gets four generic cards")
	w = await _start("standard")
	kinds = {}
	for i in 60:
		for o in w.player.get_upgrade_options(3):
			kinds[o["kind"]] = true
	_check(kinds.has("weapon") and kinds.has("generic"), "standard level-ups still offer weapon cards")
	w.running = false


## Weapon rewards: Outposts give new weapons (the first two), Camps / Strongholds / events give a
## weapon level behind their own pick; the fallback is two level-up chests; Reroll and Banish work.
func _rewards() -> void:
	Meta.stock = {"reroll": 5, "banish": 5, "echo": 2}
	var w = await _start("test", "vixen", 31)
	_quiet(w)
	w.time = 120.0
	_check(w.player.weapons.size() == 1, "a Test Lab run starts with the hero's weapon only")
	# Outpost 1 -> a new weapon
	var c = await _clear_camp(w, "small")
	var caches := _pickups(w, "cache")
	_check(c.state == "cleared" and caches.size() == 1, "a cleared Outpost leaves a Supply Cache")
	w.player.position = caches[0].position
	await _frames(3)
	_check(w.weapon_reward_open and w.hud.mode == "level" and w.hud.level_source == "weapon", "the Supply Cache opens a weapon reward")
	_check(w.pending_levelups == 0, "...instead of the free level-up")
	_check(w.offer.size() >= 1 and w.offer.size() <= 3 and w.offer.all(func(o): return o["kind"] == "weapon" and o["level"] == 1 and not w.player.weapons.has(o["id"])), "...with up to 3 new weapons (%d)" % w.offer.size())
	_check(get_tree().paused, "the game is paused for it")
	# Reroll and Banish on it
	var shown: Array = w.offer.map(func(o): return o["id"])
	_check(w.reroll_check()[0], "Reroll is offered")
	var banned: String = shown[0]
	_check(w.use_banish_check(w.offer[0])[0], "a new weapon can be banished")
	w.banish_card(0)
	_check(w.player.banished.has("weapon:" + banned) and not w.offer.any(func(o): return o["id"] == banned) and w.offer.size() == shown.size(), "Banish removes the weapon and refills the slot")
	_check(w.reroll_offer() and w.offer.size() >= 1 and w.weapon_reward_open, "Reroll deals a new set")
	_check(not w.use_echo_check(w.offer[0])[0], "Echo doesn't apply to a weapon reward")
	var pick: String = w.offer[0]["id"]
	await _take(w)
	_check(w.player.weapons.has(pick) and w.player.weapons.size() == 2 and w.weapon_rewards_taken == 1 and not w.weapon_reward_open, "the pick is added as a second weapon (%s)" % pick)
	_check(not get_tree().paused and w.hud.mode != "level", "the game resumes")
	# Outpost 2 -> another new weapon; Outpost 3 -> the ordinary cache
	await _clear_camp(w, "small")
	w.player.position = _pickups(w, "cache")[0].position
	await _frames(3)
	_check(w.weapon_reward_open and w.outposts_rewarded == 2, "the second Outpost offers a weapon too")
	await _take(w)
	_check(w.player.weapons.size() == 3, "three weapons carried")
	await _clear_camp(w, "small")
	w.player.position = _pickups(w, "cache")[0].position
	await _frames(3)
	_check(not w.weapon_reward_open and w.pending_levelups == 1 and w.hud.level_source == "" and w.outposts_rewarded == 2, "a third Outpost is an ordinary cache with its free level-up")
	await _take(w)
	# Medium camp: Trait Chest -> its trait pick, then a weapon level
	w.weapon_rewards_taken = 0
	var pre := {}
	for wid in w.player.weapons:
		pre[wid] = w.player.weapons[wid].level
	await _clear_camp(w, "medium")
	var tc := _pickups(w, "trait_chest")
	_check(tc.size() == 1, "a cleared Camp leaves one Trait Chest")
	w.player.position = tc[0].position
	await _frames(3)
	_check(w.hud.level_source == "chest" and w.weapon_reward_queue.size() == 1 and not w.weapon_reward_open, "the Trait Chest's own pick comes first, the weapon reward waits")
	var t: Dictionary = w.offer[0]
	w.choose_upgrade({"kind": "add_trait", "id": t["id"], "trait": GameData.tier_choices(t["id"], int(t["tier"]))[0]["id"]})
	await _frames(2)
	_check(w.weapon_reward_open and w.weapon_reward_text()[0] == Loc.t("WEAPON LEVEL!"), "then the weapon level pick opens")
	_check(w.offer.size() == 3 and w.offer.all(func(o): return o["kind"] == "weapon" and o["level"] == w.player.weapons[o["id"]].level + 1), "...one level card per held weapon")
	_check(not w.use_banish_check(w.offer[0])[0], "weapon levels can't be banished")
	var lvl_id: String = w.offer[0]["id"]
	await _take(w)
	_check(w.player.weapons[lvl_id].level == pre[lvl_id] + 1 and w.weapon_rewards_taken == 1 and w.weapon_reward_queue.is_empty(), "one weapon gains exactly one level")
	# Stronghold (Camp Chest) and Event Chest each add one level, once
	await _collect(w, "camp_chest")
	_check(w.hud.mode == "reward" and w.weapon_reward_queue.size() == 1, "a Camp Chest shows its camp trait, the weapon level waits")
	await _take(w)
	_check(w.weapon_reward_open, "...then the weapon level pick")
	await _take(w)
	_check(w.weapon_rewards_taken == 2 and w.weapon_reward_queue.is_empty(), "a Camp Chest gave one weapon level")
	await _collect(w, "event_chest")
	_check(w.hud.mode == "reward" and w.weapon_reward_queue.size() == 1, "an Event Chest shows its event trait, the weapon level waits")
	await _take(w)
	_check(w.weapon_reward_open, "...then the weapon level pick")
	await _take(w)
	_check(w.weapon_rewards_taken == 3 and w.weapon_reward_queue.is_empty(), "an Event Chest gave one weapon level")
	# Queued behind an open level-up
	w.request_level_up()
	_check(w.hud.mode == "level" and w.pending_levelups == 1, "a level-up is open")
	w.queue_weapon_reward("level", "Camp")
	_check(not w.weapon_reward_open and w.weapon_reward_queue.size() == 1, "a weapon reward queues behind an open level-up")
	await _take(w)
	_check(w.weapon_reward_open, "...and shows when the level-up closes")
	await _take(w)
	# Fallback: everything maxed -> exactly two level-up chests
	for wp in w.player.weapons.values():
		while wp.level < wp.max_level():
			wp.level_up()
		_check(wp.level == 5 and wp.max_level() == 5, "%s caps at level 5" % wp.id)
	_check(w.player.weapon_reward_options("level").is_empty(), "no weapon level card is left")
	var crystals: int = w.crystals_found
	var taken: int = w.weapon_rewards_taken
	w.queue_weapon_reward("level", "Camp")
	await _frames(2)
	_check(w.weapon_reward_queue.is_empty() and not w.weapon_reward_open and w.weapon_rewards_taken == taken, "with every weapon maxed no weapon pick opens")
	_check(w.pending_levelups == 2 and w.crystals_found == crystals + 2 * GameData.ELITE_CHEST_CRYSTALS and w.hud.mode == "level", "...it gives exactly two level-up chests (2 queued level-ups, %d crystals)" % (w.crystals_found - crystals))
	await _take(w)
	_check(w.pending_levelups == 1 and w.hud.mode == "level", "the second level-up follows the first")
	await _take(w)
	_check(w.pending_levelups == 0 and not get_tree().paused, "...and then play resumes")
	w.running = false
	# Standard mode: none of this
	w = await _start("standard", "vixen", 31)
	_quiet(w)
	await _collect(w, "trait_chest")
	_check(w.weapon_reward_queue.is_empty() and not w.weapon_reward_open and not w.lab_rewards(), "standard: a Trait Chest gives no weapon reward")
	w.queue_weapon_reward("new", "Outpost")
	_check(w.weapon_reward_queue.is_empty(), "standard: nothing can queue a weapon reward")
	w.running = false


## The bundled trait stats: each trait pick adds its tier's package, whichever trait is taken.
func _packages() -> void:
	var w = await _start("test", "vixen", 5)
	var wp = w.player.weapons.values()[0]
	for i in 4:
		wp.level_up()
	for tier in GameData.trait_tiers(wp.id):
		var pick: int = tier % 3
		wp.add_trait(GameData.tier_choices(wp.id, tier)[pick]["id"])
		_check(wp.stats == GameData.weapon_stats(wp.id, 5, true, tier + 1), "%s: tier %d trait grants its stat package" % [wp.id, tier + 1])
	var old: Dictionary = GameData.weapon_stats(wp.id, 10)
	var same := true
	for k in old:
		same = same and absf(float(old[k]) - float(wp.stats.get(k, 0.0))) < 0.0001
	_check(same, "...and with all 5 tiers it equals the old level 10")
	var s := ""
	for tier in GameData.trait_tiers(wp.id):
		s += GameData.describe_step(wp.id, GameData.tier_package(wp.id, tier)) + " | "
	_check(s.length() > 20 and not "?" in s, "package text reads: %s" % s)
	w.running = false


## The F12 tools: weapon rewards, two level-up chests, set a weapon's level, max all.
func _debug() -> void:
	var w = await _start("test", "vixen", 6)
	Meta.stock = {"reroll": 1, "banish": 1, "echo": 0}
	w.grant_weapon_reward("new")
	await _frames(2)
	_check(w.weapon_reward_open and w.weapon_reward_text()[0] == Loc.t("NEW WEAPON!"), "debug: grant a new-weapon reward")
	await _take(w)
	w.grant_weapon_reward("level")
	await _frames(2)
	_check(w.weapon_reward_open and w.weapon_reward_text()[0] == Loc.t("WEAPON LEVEL!"), "debug: grant a weapon-level reward")
	await _take(w)
	var before: int = w.pending_levelups
	w.grant_level_up_chests(2)
	await _frames(2)
	_check(w.pending_levelups == before + 2 and w.hud.mode == "level", "debug: two level-up chests give two level-ups")
	await _take(w)
	await _take(w)
	var wp = w.player.weapons.values()[0]
	wp.set_level(3)
	_check(wp.level == 3 and wp.stats == GameData.weapon_stats(wp.id, 3, true, wp.traits.size()), "debug: set a weapon's level")
	for x in w.player.weapons.values():
		x.set_level(x.max_level())
	_check(w.player.weapons.values().all(func(x): return x.level == 5), "debug: max all weapons")
	w.running = false
