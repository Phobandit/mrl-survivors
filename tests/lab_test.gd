extends Node
## Weapon rewards test (tried in the Test Lab, the only rules since 3 Dec 2026): weapons are rewards
## (level-ups offer traits only, Outposts give new weapons, Camps / Strongholds / events give weapon
## levels, max level 5, trait tiers carry stat packages), in both game modes. Never touches the real save.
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
	await _payday()
	await _chests()
	await _park()
	print("LAB TEST RESULT: ", "PASS" if failures.is_empty() else "FAIL (%d)" % failures.size())
	for f in failures:
		print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)


## The weapon data: WEAPON_LEVELS has 4 steps and one stat package per trait tier for every
## weapon; the old 10-level steps are gone.
func _data() -> void:
	_check(GameData.WEAPON_MAX_LEVEL == 5, "weapons cap at level 5")
	_check(not GameData.GAME_MODES["standard"].has("weapon_rewards") and not GameData.GAME_MODES["test"].has("weapon_rewards"), "no weapon_rewards flag left: it is the only rules")
	for id in GameData.WEAPONS:
		_check(not GameData.WEAPONS[id].has("steps"), "%s: the old 10-level steps are gone" % id)
		_check(GameData.WEAPON_LEVELS[id]["steps"].size() == GameData.WEAPON_MAX_LEVEL - 1 and GameData.WEAPON_LEVELS[id]["packages"].size() == GameData.trait_tiers(id), "%s: 4 level steps and one package per trait tier" % id)
		var bare: Dictionary = GameData.weapon_stats(id, 5)
		var full: Dictionary = GameData.weapon_stats(id, 5, GameData.trait_tiers(id))
		_check(float(full.get("damage", 0)) > float(bare.get("damage", 0)) and float(bare["damage"]) > float(GameData.WEAPONS[id]["base"]["damage"]), "%s: levels and trait packages both add power" % id)


func _modes() -> void:
	var UIs = preload("res://scripts/ui/ui.gd")
	var w = await _start("standard")
	_check(not UIs.c(), "MRL-Survivors run: the terminal skin is off")
	var wp = w.player.weapons.values()[0]
	_check(wp.max_level() == 5, "MRL-Survivors run: weapons cap at 5")
	wp.level = 3
	wp.level_up()
	_check(wp.level == 4 and wp.stats == GameData.weapon_stats(wp.id, 4), "MRL-Survivors run: level steps come from WEAPON_LEVELS")
	w = await _start("test")
	_check(UIs.c() and UIs.button("x").get_theme_stylebox("normal").get_corner_radius(CORNER_TOP_LEFT) == 0, "Test Lab run: the terminal skin is on (square corners)")
	w.hud.queue_free()
	await get_tree().process_frame
	_check(not UIs.c(), "...and off again once the run's HUD is gone")
	w = await _start("test")
	var fb = w.spawn_enemy("bat", w.player.position + Vector2(200, 0), false)
	var fk = w.spawn_enemy("brute", w.player.position + Vector2(-200, 0), false)
	fb.face_toward(-100.0)
	fk.face_toward(-100.0)
	_check(fb.face_dir == -1.0 and fk.face_dir == -1.0, "sprite enemies turn to face the way they walk (left)")
	fb.face_toward(3.0)
	_check(fb.face_dir == -1.0, "...and a tiny sideways drift does not flip them")
	fb.face_toward(100.0)
	_check(fb.face_dir == 1.0, "...and they turn back when walking right")
	w = await _start("test")
	wp = w.player.weapons.values()[0]
	_check(wp.max_level() == 5, "Test Lab run: weapons cap at 5")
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
	for section in 3:  # a sectioned camp brings out the next guards as each gate opens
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


## Level-ups (both modes): generic traits only, never a weapon card.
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
	_check(kinds.keys() == ["generic"], "MRL-Survivors level-ups offer generic traits only too (%s)" % str(kinds.keys()))
	w.running = false


## Weapon rewards: Outposts give new weapons (the first two), Camps / Strongholds / events give a
## weapon level behind their own pick; the fallback is two level-up chests; Reroll and Banish work.
func _rewards() -> void:
	Meta.stock = {"reroll": 5, "banish": 5, "echo": 2}
	var w = await _start("test", "vixen", 31)
	w.tier_chests = false  # this part checks the fixed rewards the other modes still use
	_quiet(w)
	w.time = 120.0
	_check(w.player.weapons.size() == 1, "a Test Lab run starts with the hero's weapon only")
	var chance0: Dictionary = GameData.OUTPOST_NEW_WEAPON_CHANCE.duplicate()
	_check(chance0[2] > chance0[1] and chance0[1] > chance0[0] and chance0[0] == 0.0 and chance0[2] >= 0.8, "an Outpost leans hard to a new weapon with 2 empty slots, somewhat with 1, never with none")
	GameData.OUTPOST_NEW_WEAPON_CHANCE = {0: 0.0, 1: 1.0, 2: 1.0}  # (the real odds are random: pin them for the checks below)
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
	_check(w.player.banished.has("weapon:" + banned) and w.offer[0].get("banished", false) and w.offer.size() == shown.size() and not w.offer_all_banished() or shown.size() == 1, "Banish keeps the card crossed out in its slot")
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
	# Banishing every card leaves an empty menu with Continue, which spends the pick
	Meta.stock["banish"] = 9
	w.consumables_brought["banish"] = 9  # (a run only brings 3 Banish Seals)
	for i in w.offer.size():
		w.banish_card(i)
	await _frames(2)
	_check(w.offer_all_banished() and w.weapon_reward_open and w.hud.mode == "level", "banishing every card leaves a pick of crossed-out cards")
	var cont_btn = null
	for b in w.hud.modal.find_children("*", "Button", true, false):
		if b.text == "Continue":
			cont_btn = b
	_check(cont_btn != null, "the all-banished window has a Continue button")
	if cont_btn != null:
		cont_btn.pressed.emit()  # the real button, not the world call: it must also close the window
	else:
		w.skip_empty_offer()
	await _frames(3)
	_check(not w.weapon_reward_open and w.player.weapons.size() == 2 and not get_tree().paused, "Continue spends it and resumes")
	_check(w.hud.mode == "" and w.hud.modal == null, "Continue closes the window")
	w.player.banished.clear()  # the seals just spent shouldn't change the rest of this test
	w.queue_weapon_reward("new", "Outpost")
	await _frames(3)
	_check(w.weapon_reward_open and not w.offer.is_empty(), "the next reward still offers cards")
	await _take(w)
	_check(w.player.weapons.size() == 3, "three weapons carried")
	await _clear_camp(w, "small")
	w.player.position = _pickups(w, "cache")[0].position
	await _frames(3)
	_check(not w.weapon_reward_open and w.pending_levelups == 1 and w.hud.level_source == "chest" and w.outposts_rewarded == 2, "an Outpost with no empty weapon slot gives a weapon trait pick")
	var ot: Dictionary = w.offer[0]
	w.choose_upgrade({"kind": "add_trait", "id": ot["id"], "trait": GameData.tier_choices(ot["id"], int(ot["tier"]))[0]["id"]})
	await _frames(2)
	GameData.OUTPOST_NEW_WEAPON_CHANCE = chance0
	# Medium camp: Trait Chest -> its trait pick, and no weapon level (only elites give those)
	w.weapon_rewards_taken = 0
	var pre := {}
	for wid in w.player.weapons:
		pre[wid] = w.player.weapons[wid].level
	await _clear_camp(w, "medium")
	var tc := _pickups(w, "trait_chest")
	_check(tc.size() == 1, "a cleared Garrison leaves one Trait Chest")
	_check(_pickups(w, "cache").any(func(p): return p.pid == "medium"), "...and a Supply Cache of its own")
	w.player.position = tc[0].position
	await _frames(3)
	_check(w.hud.level_source == "chest" and w.weapon_reward_queue.is_empty(), "the Trait Chest gives its trait pick and no weapon reward")
	var t: Dictionary = w.offer[0]
	w.choose_upgrade({"kind": "add_trait", "id": t["id"], "trait": GameData.tier_choices(t["id"], int(t["tier"]))[0]["id"]})
	await _frames(2)
	_check(not w.weapon_reward_open and w.weapon_reward_queue.is_empty() and not get_tree().paused, "...and play resumes (no weapon level)")
	# Stronghold (Camp Chest) and Event Chest: a trait pick each, no weapon level
	var big = await _clear_camp(w, "large")
	_check(big.state == "cleared" and _pickups(w, "cache").any(func(p): return p.pid == "large"), "a cleared Stronghold leaves a Supply Cache too")
	await _collect(w, "camp_chest")
	_check(w.hud.mode == "reward" and w.weapon_reward_queue.is_empty() and String(w.pending_rewards[0].get("kind", "")) == "event" and String(w.pending_rewards[0].get("title", "")) == "STRONGHOLD", "a Warchief's chest is a pick of event traits (STRONGHOLD) and queues no weapon level")
	await _take(w)
	_check(not w.weapon_reward_open and not get_tree().paused, "...and play resumes")
	await _collect(w, "event_chest")
	_check(w.hud.mode == "reward" and w.weapon_reward_queue.is_empty(), "an Event Chest shows its event trait and queues no weapon level")
	await _take(w)
	_check(not w.weapon_reward_open and not get_tree().paused, "...and play resumes")
	# A Vault Guardian's chest: a pick of three event traits (titled VAULT GUARDIAN), no weapon level
	w.spawn_pickup("trait_chest", w.player.position + Vector2(4, 0), 1, "vault")
	await _frames(3)
	_check(w.hud.mode == "reward" and w.pending_rewards.size() == 1 and String(w.pending_rewards[0].get("title", "")) == "VAULT GUARDIAN" and w.pending_rewards[0]["options"].size() >= 1, "a Vault Guardian's chest is an event trait pick")
	_check(w.pending_rewards[0]["options"].size() <= GameData.CHEST_CHOICES and w.weapon_reward_queue.is_empty(), "...up to %d cards, and no weapon level" % GameData.CHEST_CHOICES)
	await _take(w)
	_check(not w.weapon_reward_open and w.weapon_reward_queue.is_empty() and not get_tree().paused, "...and play resumes")
	# A regular elite's chest: the weapon level pick
	await _collect(w, "chest")
	_check(w.weapon_reward_open and w.weapon_reward_text()[0] == Loc.t("WEAPON LEVEL!"), "an elite's chest opens the weapon level pick")
	_check(w.offer.size() == 3 and w.offer.all(func(o): return o["kind"] == "weapon" and o["level"] == w.player.weapons[o["id"]].level + 1), "...one level card per held weapon")
	_check(not w.use_banish_check(w.offer[0])[0], "weapon levels can't be banished")
	var lvl_id: String = w.offer[0]["id"]
	await _take(w)
	_check(w.player.weapons[lvl_id].level == pre[lvl_id] + 1 and w.weapon_rewards_taken == 1 and w.weapon_reward_queue.is_empty(), "one weapon gains exactly one level")
	# Queued behind an open level-up
	w.request_level_up()
	_check(w.hud.mode == "level" and w.pending_levelups == 1, "a level-up is open")
	w.queue_weapon_reward("level", "Camp")
	_check(not w.weapon_reward_open and w.weapon_reward_queue.size() == 1, "a weapon reward queues behind an open level-up")
	await _take(w)
	_check(w.weapon_reward_open, "...and shows when the level-up closes")
	await _take(w)
	# Fallback: everything maxed -> one bonus level-up of Rare or better traits
	for wp in w.player.weapons.values():
		while wp.level < wp.max_level():
			wp.level_up()
		_check(wp.level == 5 and wp.max_level() == 5, "%s caps at level 5" % wp.id)
	_check(w.player.weapon_reward_options("level").is_empty(), "no weapon level card is left")
	var pend: int = w.pending_levelups
	w.queue_weapon_reward("level", "Camp")
	await _frames(2)
	_check(w.weapon_reward_open and w.weapon_reward_is_bonus() and w.pending_levelups == pend, "with every weapon maxed a bonus level-up opens, not two level-ups")
	_check(w.weapon_reward_text()[0] == Loc.t("BONUS LEVEL-UP!"), "...headed BONUS LEVEL-UP!")
	var rare_ok := true
	for k in 40:
		for bc in w.player.bonus_options(3, [], GameData.REWARD_BONUS_MIN_TIER):
			if bc["kind"] != "generic" or int(bc["tier"]) < GameData.REWARD_BONUS_MIN_TIER:
				rare_ok = false
	_check(w.offer.size() == 3 and w.offer.all(func(c): return c["kind"] == "generic" and int(c["tier"]) >= GameData.REWARD_BONUS_MIN_TIER) and rare_ok, "...and every card is a Rare or better generic trait (120 rolls)")
	var tiers := {}
	for k in 400:
		tiers[GameData.roll_generic_tier(1)] = true
	_check(not tiers.has(0) and tiers.has(1) and tiers.has(2), "roll_generic_tier(1) never rolls Common")
	Meta.stock = {"reroll": 1, "banish": 1, "echo": 1}
	_check(w.reroll_check()[0] and not w.use_echo_check(w.offer[0])[0], "Reroll works on it, Echo doesn't")
	_check(w.reroll_offer() and w.offer.size() == 3 and w.offer.all(func(c): return int(c["tier"]) >= 1), "...a reroll keeps them Rare or better")
	var taken: int = w.weapon_rewards_taken
	await _take(w)
	_check(w.weapon_rewards_taken == taken + 1 and w.pending_levelups == pend and not w.weapon_reward_open and w.weapon_reward_queue.is_empty(), "taking one spends no level-up and it fires once")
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
		_check(wp.stats == GameData.weapon_stats(wp.id, 5, tier + 1), "%s: tier %d trait grants its stat package" % [wp.id, tier + 1])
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
	_check(wp.level == 3 and wp.stats == GameData.weapon_stats(wp.id, 3, wp.traits.size()), "debug: set a weapon's level")
	for x in w.player.weapons.values():
		x.set_level(x.max_level())
	_check(w.player.weapons.values().all(func(x): return x.level == 5), "debug: max all weapons")
	w.running = false


## Rizzi's Payday (Test Lab only): shotgun kills fill the coin meter, at 50 the streak doubles shotgun damage for 6 s while the coins run out.
func _payday() -> void:
	var w = await _start("test", "rizzi")
	var p = w.player
	var sg = p.weapons.values()[0]
	_check("rz_payday" in p.hero_traits, "Rizzi starts with Payday")
	var base: float = sg.dmg()
	var foe = w.spawn_enemy("slime", p.position + Vector2(900, 0), false)
	for i in GameData.PAYDAY_COINS - 1:
		sg._on_kill(foe, 1.0)
	_check(p.payday_coins == GameData.PAYDAY_COINS - 1 and p.payday_t <= 0.0, "49 kills: the meter is nearly full, no streak yet")
	sg._on_kill(foe, 1.0)
	_check(p.payday_t > 5.9 and is_equal_approx(sg.dmg(), base * GameData.PAYDAY_DAMAGE), "the 50th kill starts the streak and doubles shotgun damage")
	sg._on_kill(foe, 1.0)
	_check(p.payday_coins == GameData.PAYDAY_COINS, "kills during the streak add no coins")
	sg._tick(3.0)
	_check(p.payday_coins > 20 and p.payday_coins < 30, "the coins run out over the streak")
	sg._tick(3.5)
	_check(p.payday_t <= 0.0 and p.payday_coins == 0 and is_equal_approx(sg.dmg(), base), "the streak ends: meter empty, damage back to normal")
	# Cut and Run (dodge trait, unlocked by its challenge)
	Meta.unlock_all_hero_traits()
	var w3 = await _start("test", "rizzi")
	var p3 = w3.player
	var sg3 = p3.weapons.values()[0]
	_check("rz_cutrun" in p3.hero_traits, "Cut and Run is in the trait list once unlocked")
	var hit_before := 10.0
	sg3.on_dodge(Vector2.RIGHT)
	_check(p3.cutrun_t > 2.9 and p3.payday_t <= 0.0, "a dodge outside Payday gives the armor buff")
	_check(is_equal_approx(p3.stats["armor"] + GameData.CUTRUN_ARMOR, float(p3.stats["armor"]) + 2.0), "buff constants are wired")
	p3.payday_t = 7.0
	sg3.on_dodge(Vector2.RIGHT)
	_check(is_equal_approx(p3.payday_t, 8.5), "a dodge during Payday adds 1.5 s")
	sg3.on_dodge(Vector2.RIGHT)
	sg3.on_dodge(Vector2.RIGHT)
	_check(is_equal_approx(p3.payday_t, GameData.PAYDAY_MAX_TIME), "the streak caps at 9 s")
	p3.cutrun_t = 0.0
	p3.hp = p3.max_hp
	p3.take_damage(10.0)
	var plain: float = p3.max_hp - p3.hp
	p3.invuln = 0.0
	p3.hp = p3.max_hp
	p3.cutrun_t = 3.0
	p3.take_damage(10.0)
	_check(p3.max_hp - p3.hp < plain, "armor and damage reduction cut the damage taken")
	# Hazard Pay (trigger trait): a hit gives Attack Speed per point of Armor
	p3.invuln = 0.0
	p3.cutrun_t = 0.0
	p3.hazard_t = 0.0  # the earlier armor test's hit already started one
	p3.hazard_bonus = 0.0
	p3._recalc()
	var iv_before: float = p3.stats["interval"]
	var armor_now: float = p3.stats["armor"]
	p3.take_damage(5.0)
	var foe3 = w3.spawn_enemy("slime", p3.position + Vector2(900, 0), false)
	_check("rz_hazard" in p3.hero_traits and p3.hazard_t > 3.9, "a hit starts Hazard Pay")
	_check(is_equal_approx(p3.hazard_bonus, GameData.HAZARD_ATTACK_PER_ARMOR * armor_now) and p3.stats["interval"] < iv_before, "it gives 8% Attack Speed per Armor and shortens the interval")
	p3.invuln = 0.0
	p3.cutrun_t = 3.0
	p3.take_damage(5.0)
	_check(is_equal_approx(p3.hazard_bonus, GameData.HAZARD_ATTACK_PER_ARMOR * (armor_now + GameData.CUTRUN_ARMOR)), "Cut and Run's armor counts towards it")
	p3.hazard_t = 0.01
	p3._physics_process(0.1)
	_check(p3.hazard_t <= 0.0 and is_equal_approx(p3.stats["interval"], iv_before), "it ends and the attack speed goes back")
	# The Boss's Cut (capstone): armor strengthens the streak and adds extra coins outside it
	_check("rz_boss" in p3.hero_traits, "The Boss's Cut is in the trait list once unlocked")
	p3.payday_t = 0.0
	p3.payday_coins = 0
	p3.cutrun_t = 0.0
	p3.stats["armor"] = 10.0
	sg3._on_kill(foe3, 1.0)
	_check(p3.payday_coins == 3, "at 10 armor a kill adds 1 coin plus 2 guaranteed extras")
	p3.payday_coins = 0
	p3.stats["armor"] = 7.0
	var got := 0
	for i in 200:
		p3.payday_coins = 0
		sg3._on_kill(foe3, 1.0)
		got += p3.payday_coins
	_check(got > 200 * 2.2 and got < 200 * 2.6, "at 7 armor a kill adds 1 plus 1 sure extra and a 40%% chance of a second (avg ~%.2f)" % (got / 200.0))
	p3.payday_coins = 48
	p3.stats["armor"] = 10.0
	sg3._on_kill(foe3, 1.0)
	_check(p3.payday_t > 0.0, "extra coins fill the meter and start the streak")
	var base3: float = sg3.dmg() / sg3.payday_mult()
	_check(is_equal_approx(sg3.payday_mult(), GameData.PAYDAY_DAMAGE + GameData.BOSS_DAMAGE_PER_ARMOR * 10.0), "the streak multiplier grows 0.15 per armor (x3.5 at 10 armor)")
	p3.payday_t = 0.0
	p3.payday_coins = 0
	var w2 = await _start("standard", "rizzi")
	var sg2 = w2.player.weapons.values()[0]
	var foe2 = w2.spawn_enemy(w2.stage["enemies"][0], w2.player.position + Vector2(0, 600), false)
	sg2._on_kill(foe2, 1.0)
	_check(w2.player.payday_coins >= 1, "Payday also works in MRL-Survivors mode (merged 9 Dec 2026)")


## Tiered chests (Test Lab): category cards, random and chosen payouts, the Garrison's pity.
func _chests() -> void:
	var w = await _start("test", "vixen", 12)
	var C = w.Chests
	_check(w.tier_chests, "Test Lab deals tiered chests")
	var seen := {}
	for i in 200:
		for row in C.roll(w, "stronghold"):
			if row["cat"] == "new_weapon":
				seen[row["count"]] = not row["random"]
	_check(seen.keys().all(func(n): return n in [2, 3]) and seen.has(2) and seen.has(3) and not false in seen.values(), "a chest's weapon card is a choice of 2 or 3 (%s)" % str(seen.keys()))
	w.chest_open = true
	w.chest_view = {"stage": "cards", "source": "stronghold", "tier": "grand",
		"rows": [{"cat": "new_weapon", "random": false, "count": 2}]}
	w.pick_chest(0)
	await _frames(2)
	_check(w.weapon_reward_open and w.offer.size() == 2 and bool(w.reroll_check()[0]) == (w.consumable_left("reroll") > 0), "two weapons offered, and a Reroll Token can be used on them")
	w.hud._close_modal()
	w.choose_upgrade(w.offer[0])
	await _frames(2)
	for source in C.SOURCES:
		var want: int = C.TIERS[C.SOURCES[source]["tier"]]["cards"]
		for i in 40:
			var rows: Array = C.roll(w, source)
			if rows.size() != want:
				_check(false, "%s chest deals %d cards (got %d)" % [source, want, rows.size()])
				break
	# Pity: a Garrison with no trait card guarantees one at the next
	var misses := 0
	var last_missed := false
	var broke := false
	for i in 400:
		var has_trait: bool = C.roll(w, "garrison").any(func(r): return r["cat"] == "trait")
		if not has_trait:
			broke = broke or last_missed
			misses += 1
		last_missed = not has_trait
	_check(misses > 0 and not broke, "no two Garrison chests in a row lack a weapon trait (%d misses)" % misses)

	# Every card, chosen and random, pays out and hands the game back
	for source in C.SOURCES:
		for i in 12:
			w.spawn_pickup("trait_chest" if source == "vault" else {"elite": "chest", "outpost": "cache", "event": "event_chest",
				"garrison": "trait_chest", "stronghold": "camp_chest"}[source], w.player.position, 1, "vault" if source == "vault" else "")
			await _frames(3)
			_check(w.chest_open and w.hud.mode == "chest" and get_tree().paused, "%s: the chest window opens" % source)
			w.pick_chest(randi() % w.chest_view["rows"].size())
			for step in 12:
				await _frames(2)
				if w.chest_open:
					w.pick_chest(0)
				elif w.reward_open:
					w.hud.option_actions[0].call()
				elif w.weapon_reward_open:
					w.hud._close_modal()  # (as the card buttons do)
					w.choose_upgrade(w.offer[0])
				elif w.pending_levelups > 0:
					var o: Dictionary = w.offer[0]
					w.hud._close_modal()
					if o["kind"] == "trait":
						w.choose_upgrade({"kind": "add_trait", "id": o["id"], "trait": GameData.tier_choices(o["id"], int(o["tier"]))[0]["id"]})
					else:
						w.choose_upgrade(o)
				else:
					break
			await _frames(2)
			if w._modal_open() or get_tree().paused or w.hud.mode != "":
				_check(false, "%s: the chest resolves and play resumes (mode %s)" % [source, w.hud.mode])
				return
	_check(w.weapon_reward_queue.is_empty() and w.chest_queue.is_empty(), "nothing is left waiting after the chests")


## TODO 125: park props block walking, and chasers go round them.
func _park() -> void:
	var w = await _start("test", "vixen", 4)
	await _frames(5)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(w.park.rects.size() > 5, "the park's standing things are solid (%d)" % w.park.rects.size())
	var r: Rect2 = w.park.rects[0]
	var mid := r.get_center()
	w.player.position = mid + Vector2(0, 120)
	for i in 60:
		w.player._move(Vector2(0, -4))
	_check(w.player.position.y > r.end.y, "the hero stops at a prop's foot")
	var stuck := []
	var tried := 0
	for i in w.park.rects.size():
		var b: Rect2 = w.park.rects[i]
		for side in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var half: Vector2 = b.size / 2.0
			var reach: float = absf(side.x) * half.x + absf(side.y) * half.y + 40.0
			var target: Vector2 = b.get_center() + side * reach
			var at: Vector2 = b.get_center() - side * reach
			if w.park.blocked(target, 16.0) or w.park.blocked(at, 14.0):
				continue  # another prop is there
			tried += 1
			for step in 300:
				var goal: Vector2 = w.park.around(at, target, 14.0)
				at = w.park.move(at, at.direction_to(goal) * 6.0, 14.0)
				if at.distance_to(target) < 24.0:
					break
			if at.distance_to(target) >= 24.0:
				stuck.append([b.size, side])
	_check(tried > 10 and stuck.is_empty(), "chasers get round every prop (%d tries, %d stuck: %s)" % [tried, stuck.size(), str(stuck.slice(0, 3))])
