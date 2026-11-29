extends Node
## Automated smoke test: runs a sped-up run with random movement and auto-picked upgrades,
## then exercises the summon/collection screens. Prints a report and quits.
## Run: godot --path . res://tests/smoke_test.tscn

const MainScript = preload("res://scripts/main.gd")

var main
var elapsed := 0.0
var phase := "run"
var move_t := 0.0
var picks := 0
var max_enemies := 0
var frame_ms_max := 0.0
var slow_frames := 0
var last_ticks := 0


var trait_pick := -1  # --traits 0|1|2: max every weapon, always taking trait option 0, 1 or 2
var dot_damage_pending := false
var dot_specials_pending := false
var traits_granted := false
var hero_mode := false
var powerups_dropped := false
var dodge_timer := 1.0
var dodge_check := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Never touch the player's real progress: the save is backed up to disk and restored on
	# exit (or on the next launch, if this process gets killed).
	Meta.begin_test_sandbox()
	Meta.reset()
	if "--relics" in OS.get_cmdline_user_args():  # 10 copies of every relic: checks they apply
		for rid in GameData.RELICS:
			Meta.relics[rid] = 10
	var hero := "solenne"
	var hi := OS.get_cmdline_user_args().find("--hero")
	if hi >= 0:  # --hero <id>: short run with that hero's starting weapon
		hero = OS.get_cmdline_user_args()[hi + 1]
		hero_mode = true
	Meta.heroes[hero] = 1
	Meta.selected_hero = hero
	if "--relics" in OS.get_cmdline_user_args():
		print("RELIC MODS at 10 copies each: %s" % GameData.describe_mods(Meta.get_relic_mods()))
	var si := OS.get_cmdline_user_args().find("--stage")
	if si >= 0:  # --stage <id>: play that stage (every stage unlocked for the test)
		for sid in GameData.STAGE_ORDER:
			Meta.stages_cleared[sid] = 1
		Meta.selected_stage = OS.get_cmdline_user_args()[si + 1]
	main = MainScript.new()
	add_child(main)
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 16
	var args := OS.get_cmdline_user_args()
	var ti := args.find("--traits")
	if ti >= 0 and ti + 1 < args.size():
		trait_pick = int(args[ti + 1])
		Engine.time_scale = 1.0
	main.start_run()
	last_ticks = Time.get_ticks_usec()


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame_ms := (now - last_ticks) / 1000.0
	frame_ms_max = maxf(frame_ms_max, frame_ms) if elapsed > 1.0 else 0.0
	if elapsed > 1.0 and frame_ms > 50.0:
		slow_frames += 1
		print("SLOW FRAME %.0f ms at run time %.1f" % [frame_ms, main.current.time if main.current and "time" in main.current else -1.0])
	last_ticks = now
	elapsed += delta
	if phase == "run":
		_drive_run(delta)
	elif phase == "menus":
		_drive_menus()


func _drive_run(delta: float) -> void:
	var w = main.current
	if w == null or not w.has_method("choose_upgrade"):
		return
	max_enemies = maxi(max_enemies, w.enemies.size())
	if "--stress" in OS.get_cmdline_user_args():
		w.player.hp = w.player.max_hp  # invincible: measure late-game load
		if w.time < 450.0 and w.time > 1.0 and elapsed < 2.0:
			w.time = 450.0  # jump straight to late-game spawn rates
			w.next_elite = 460.0
			w.next_swarm = 455.0
	if trait_pick >= 0:
		_drive_traits(w)
	if not powerups_dropped and w.time > 2.0:
		powerups_dropped = true  # collect one of each power-up right away
		for id in GameData.POWERUPS:
			w.spawn_powerup(w.player.position, id)
	# Dodge through the real input action every 1.5s; once, check a dash ignores damage.
	if Input.is_action_pressed("dodge"):
		Input.action_release("dodge")
	dodge_timer -= delta
	if dodge_timer <= 0.0 and w.hud.mode == "":
		dodge_timer = 1.5
		Input.action_press("dodge")
	if dodge_check == "" and w.player.is_dodging():
		var hp_before: float = w.player.hp
		w.player.invuln = 0.0
		w.player.take_damage(50.0)
		dodge_check = "hp %.0f -> %.0f while dodging" % [hp_before, w.player.hp]
	if (w.hud.mode == "level" or w.hud.mode == "trait" or w.hud.mode == "reward") and w.hud.option_actions.size() > 0:
		w.hud.option_actions[0].call()
		picks += 1
	move_t -= delta
	if move_t <= 0.0:
		move_t = 1.0
		for a in ["move_left", "move_right", "move_up", "move_down"]:
			Input.action_release(a)
		Input.action_press(["move_left", "move_right", "move_up", "move_down"].pick_random())
	var stress := "--stress" in OS.get_cmdline_user_args()
	var boss_mode := "--boss" in OS.get_cmdline_user_args()
	if stress:
		Engine.time_scale = 1.0
	if boss_mode:
		_drive_boss(w)
	var finished: bool = not w.running
	if hero_mode:
		finished = finished or w.time > 120.0
	elif trait_pick >= 0:
		finished = finished or w.time > GameData.RUN_LENGTH + 40.0
	elif stress:
		finished = finished or w.time > 500.0
	elif not boss_mode:
		finished = finished or w.time > 200.0
	if finished:
		print("STAGE: %s boss=%s hp_mult_at_end=%.2f" % [w.stage_id, w.boss_def["name"], w._hp_mult()])
		if boss_mode:
			print("BOSS: spawned=%s defeated=%s enraged=%s attacks=%s boss_damage_taken_by_weapons=%.0f" % [w.boss_spawned, w.boss_defeated, boss_enraged, str(boss_attacks), boss_weapon_damage])
		print("FPS at end: %d" % Engine.get_frames_per_second())
		print("DODGE: %d dodges, %s" % [w.player.dodges, dodge_check])
		print("ENEMY ABILITIES: %s  shots in flight=%d" % [str(w.ability_uses), w.enemy_bullets.size()])
		var live: Array = w.enemies.filter(func(e): return not e.dead and not e.is_prop)
		print("STATUS: alive=%d stunned=%d slowed=%d burning=%d vulnerable=%d" % [live.size(), live.filter(func(e): return e.stun_t > 0.0).size(), live.filter(func(e): return e.slow_t > 0.0).size(), live.filter(func(e): return e.dot_t > 0.0).size(), live.filter(func(e): return e.vuln_t > 0.0).size()])
		print("RUN:time=%.1f kills=%d level=%d picks=%d max_enemies=%d hp=%.0f/%.0f weapons=%s passives=%s reward=%d worst_frame_ms=%.1f" % [
			w.time, w.kills, w.player.level, picks, max_enemies, w.player.hp, w.player.max_hp,
			str(w.player.weapons.keys()), str(w.player.passives), w.compute_reward(false), frame_ms_max])
		print("PROPS: alive=%d broken=%d powerups=%s active_buffs=%s shield=%.0f" % [w.prop_count, w.props_broken, str(w.powerups_taken), str(w.player.buffs), w.player.shield])
		print("PLAYER STATS: crit=%.0f%% x%.2f proj_speed=%.2f flat=%.1f area=%.2f armor=%.1f amount=%d" % [w.player.stats["crit_chance"] * 100.0, w.player.stats["crit_damage"], w.player.stats["proj_speed"], w.player.stats["flat_damage"], w.player.stats["area"], w.player.stats["armor"], w.player.stats["amount"]])
		print("GENERIC: taken=%s crit=%.0f%% x%.2f proj_speed=%.2f flat_dmg=%.0f" % [str(w.player.generic_taken), w.player.stats["crit_chance"] * 100.0, w.player.stats["crit_damage"], w.player.stats["proj_speed"], w.player.stats["flat_damage"]])
		# Per-weapon stats: every point of damage should be credited to some weapon.
		var credited := 0.0
		for wid in w.player.weapons:
			var wr: Dictionary = w.player.weapons[wid].run_record()
			credited += float(wr["damage"])
			print("WEAPON STATS %s: dmg=%.0f kills=%d elite=%d boss=%d best_hit=%.0f time=%.0fs lv=%d traits=%s" % [wid, wr["damage"], wr["kills"], wr["elite_kills"], wr["boss_kills"], wr["best_hit"], wr["time"], wr["level"], str(wr["traits"])])
		print("WEAPON CREDIT: %.0f of %.0f damage credited (%.1f%%)" % [credited, w.damage_dealt, 100.0 * credited / maxf(1.0, w.damage_dealt)])
		if w.running:
			w.abandon_run()
		phase = "menus"


var boss_stage := 0
var boss_weapon_damage := 0.0
var boss_enraged := false
var boss_attacks := {}


## Boss mode: invincible player, jump to 9:50, let the boss fight play for ~30s of game time,
## then force it through enrage and death to exercise the full victory flow.
func _drive_boss(w) -> void:
	w.player.hp = w.player.max_hp
	if boss_stage == 0 and w.time > 1.0:
		w.time = GameData.RUN_LENGTH - 10.0
		boss_stage = 1
	elif boss_stage == 1 and w.boss != null and w.time > GameData.RUN_LENGTH + 30.0:
		boss_weapon_damage = w.boss.max_hp - w.boss.hp
		w.boss.take_damage(w.boss.hp - w.boss.max_hp * 0.4)  # push into phase 2
		boss_stage = 2
	elif boss_stage == 2 and w.time > GameData.RUN_LENGTH + 45.0 and not w.boss_defeated:
		boss_enraged = w.boss.enraged
		boss_attacks = w.boss.attack_log.duplicate()
		w.boss.take_damage(w.boss.hp + 1.0)
		boss_stage = 3


## Traits mode: give the player all 5 weapons at level 15 with every trait from one side
## of each fork, jump to just before the boss, and stay invincible so every trait (including
## Guardian vs boss bullets) runs under late-game load.
func _drive_traits(w) -> void:
	w.player.hp = w.player.max_hp
	if dot_damage_pending:
		_check_dot_damage(w)
	elif dot_specials_pending:
		_check_dot_specials(w)
	if traits_granted or w.time < 0.5:
		return
	traits_granted = true
	var p = w.player
	# Virulence / Agony only appear once a weapon burns, poisons or bleeds.
	var gate_before: bool = p.has_dot_trait() or p.generic_available("virulence") or p.generic_available("agony")
	var only: Array = []  # --only a,b,c: just these weapons
	var oi := OS.get_cmdline_user_args().find("--only")
	if oi >= 0:
		only = Array(OS.get_cmdline_user_args()[oi + 1].split(","))
	for wid in GameData.WEAPONS:
		if not only.is_empty() and not wid in only:
			continue
		if not p.weapons.has(wid):
			p.add_weapon(wid)
		var wp = p.weapons[wid]
		while wp.level < wp.max_level():
			var next: int = wp.level + 1
			var o := {"kind": "weapon", "id": wid}
			if GameData.is_trait_level(next):
				o["trait"] = GameData.trait_choices(wid, next)[trait_pick]["id"]
			p.apply_upgrade(o)
		if "--events" in OS.get_cmdline_user_args():  # every event trait too
			for t in GameData.EVENT_TRAITS.get(wid, []):
				wp.add_event_trait(t["id"])
	var gate_after: bool = p.generic_available("virulence") and p.generic_available("agony")
	_report("DOT GATE", not gate_before and gate_after, "offered before any burn/poison/bleed trait=%s, after=%s" % [gate_before, gate_after])
	# Also stack every generic trait's legendary tier so their stats are exercised.
	for gid in GameData.GENERIC_TRAITS:
		p.apply_upgrade({"kind": "generic", "id": gid, "tier": 3})
	for wid in p.weapons:
		print("TRAITS %s Lv%d: %s  stats=%s" % [wid, p.weapons[wid].level, str(p.weapons[wid].traits), str(p.weapons[wid].stats)])
	# Burn / poison / bleed traits are a chance: dot_roll should land close to each dot_chance.
	var dot_parts: PackedStringArray = []
	var dot_ok := true
	for wid in p.weapons:
		for tier in GameData.WEAPONS[wid]["traits"]:
			for t in tier:
				if not t.has("dot_chance"):
					continue
				var hits := 0
				for i in 4000:
					if p.weapons[wid].dot_roll(t["id"]):
						hits += 1
				var rate := hits / 4000.0
				var want := minf(1.0, float(t["dot_chance"]) + float(p.stats[String(t["dot_kind"]) + "_chance"]))  # + Virulence, relics
				dot_ok = dot_ok and absf(rate - want) < 0.04
				dot_parts.append("%s/%s %.0f%%~%.0f%%" % [wid, t["id"], rate * 100.0, want * 100.0])
	_report("DOT CHANCE", dot_ok and dot_parts.size() == 9, "bonus +%.0f%%, damage x%.2f, %d traits: %s" % [float(p.stats["dot_chance"]) * 100.0, float(p.stats["dot_damage"]), dot_parts.size(), ", ".join(dot_parts)])
	dot_damage_pending = true  # checked once an enemy is around (_check_dot_damage)
	w.time = GameData.RUN_LENGTH - 15.0
	w.next_elite = GameData.RUN_LENGTH - 10.0
	w.next_swarm = GameData.RUN_LENGTH - 12.0


## Agony / Witch's Vial / Plague Censer: afflict() multiplies the damage per second it applies.
func _check_dot_damage(w) -> void:
	var probe = world_enemy_probe(w)
	if probe == null:
		return
	dot_damage_pending = false
	var p = w.player
	var parts: PackedStringArray = []
	var ok := true
	for wp in p.weapons.values():  # every burn / poison / bleed trait, whether taken or not
		for tier in GameData.WEAPONS[wp.id]["traits"]:
			for t in tier:
				if not t.has("dot_kind"):
					continue
				var kind: String = t["dot_kind"]
				var mult := float(p.stats[kind + "_damage"])
				probe.dot_t = 0.0  # a fresh application, not merged with a burn it already had
				probe.dot_dps = 0.0
				wp.afflict(probe, 10.0, 1.0, t["id"])
				ok = ok and is_equal_approx(probe.dot_dps, 10.0 * mult) and probe.dot_kind == kind
				parts.append("%s %s %.1f/s" % [t["id"], kind, probe.dot_dps])
	probe.dot_t = 0.0
	probe.dot_dps = 0.0
	probe.dot_kind = ""
	_report("DOT DAMAGE", ok and not parts.is_empty(), "afflict 10/s with burn x%.2f poison x%.2f bleed x%.2f: %s" % [p.stats["burn_damage"], p.stats["poison_damage"], p.stats["bleed_damage"], ", ".join(parts)])
	dot_specials_pending = true


## The burn / poison / bleed SSR relics' once-owned effects (Ember Brazier, Plague Censer,
## Crimson Chalice), tried on two enemies standing close together. Their mods are switched on
## for this check only, then the player's stats go back to what the run had.
func _check_dot_specials(w) -> void:
	var a = null
	var b = null
	for e in w.enemies:
		if e.dead or e.is_prop or e.is_boss:
			continue
		var near: Array = w.query_enemies(e.position, 50.0)
		if not e in near:
			continue  # spawned after this frame's grid rebuild: the grid can't see it yet
		for o in near:
			if o != e and not o.dead and not o.is_prop and not o.is_boss and o.position.distance_to(e.position) <= 50.0:
				a = e
				b = o
				break
		if a != null:
			break
	if a == null:
		return
	dot_specials_pending = false
	var p = w.player
	var saved: Dictionary = p.meta_mods.duplicate()
	p.meta_mods["burn_spread"] = 1.0
	p.meta_mods["poison_cloud"] = 1.0
	p.meta_mods["bleed_burst"] = 1.0
	p._recalc()
	var prev = w.dmg_source
	w.dmg_source = p.weapons.values()[0]
	for e in [a, b]:
		e.hp = e.max_hp
		e.dot_t = 0.0
		e.dot_dps = 0.0
		e.vuln_t = 0.0  # exact damage numbers below
	# Ember Brazier: a burn tick leaps to the neighbour
	a.apply_dot(20.0, 3.0, "burn")
	var caught = w.burn_spread_tick(a)  # the nearest enemy not already burning harder
	var spread_ok: bool = caught != null and caught != a and caught.dot_t > 0.0 and caught.dot_kind == "burn"
	# Plague Censer: a poisoned enemy dropping under 20% HP releases one wandering cloud
	a.dot_t = 0.0
	a.apply_dot(20.0, 3.0, "poison")
	var clouds_before: int = w.poison_clouds.filter(func(z): return is_instance_valid(z)).size()
	a.take_damage(a.max_hp * 0.85, Vector2.ZERO, false)
	a.take_damage(1.0, Vector2.ZERO, false)  # once per enemy: no second cloud
	var clouds_after: int = w.poison_clouds.filter(func(z): return is_instance_valid(z)).size()
	var cloud = w.poison_clouds.back() if not w.poison_clouds.is_empty() else null
	var cloud_ok: bool = clouds_after == clouds_before + 1 and cloud != null and cloud.wander > 0.0
	# Crimson Chalice: a bleeding enemy bursts on death for 10% of its max HP
	b.dot_t = 0.0
	b.apply_dot(20.0, 3.0, "bleed")
	a.dot_t = 0.0
	a.hp = a.max_hp
	var a_before: float = a.hp
	var burst_want: float = b.max_hp * GameData.BLEED_BURST_PCT
	b.take_damage(b.hp + 1.0, Vector2.ZERO, false)
	var burst_dealt: float = a_before - a.hp if not a.dead else a_before
	var burst_ok: bool = a.dead or burst_dealt >= burst_want * 0.99
	w.dmg_source = prev
	p.meta_mods = saved
	p._recalc()
	_report("DOT SPECIALS", spread_ok and cloud_ok and burst_ok, "burn spread=%s, poison cloud=%s (%d -> %d, wandering), bleed burst=%s (%.0f of %.0f)" % [spread_ok, cloud_ok, clouds_before, clouds_after, burst_ok, burst_dealt, burst_want])


## Any living enemy (not a prop) to try status effects on, or null.
func world_enemy_probe(w):
	for e in w.enemies:
		if not e.dead and not e.is_prop:
			return e
	return null


## str() of a value with every dictionary's keys sorted, so key order doesn't matter.
func _sorted_str(v) -> String:
	if v is Dictionary:
		var keys: Array = v.keys()
		keys.sort()
		return "{" + ",".join(keys.map(func(k): return "%s:%s" % [k, _sorted_str(v[k])])) + "}"
	if v is Array:
		return "[" + ",".join(v.map(func(x): return _sorted_str(x))) + "]"
	return str(int(v)) if (v is float and v == floorf(v)) else str(v)


func _report(tag: String, ok: bool, detail: String) -> void:
	print("%s: %s%s" % [tag, detail, "" if ok else "  FAIL"])


## Workshop, Materials, building upgrades and consumables (all inside the save sandbox).
func _check_workshop() -> void:
	var M := GameData.MATERIALS
	# --- Hopper conversion at every Workshop level, full and partial ---------------------
	var conv_ok := true
	var conv_lines: PackedStringArray = []
	for lv in range(1, GameData.BASE_MAX_LEVEL + 1):
		Meta.set_building_level("workshop", lv)
		var cap: int = GameData.WORKSHOP_THROUGHPUT[lv - 1]
		var ratio: int = GameData.WORKSHOP_RATIO[lv - 1]
		for start in [1203, 13, ratio - 1, 0]:
			Meta.tokens[M] = 0
			Meta.workshop["hopper"] = start
			var r := Meta.process_workshop()
			@warning_ignore("integer_division")
			var want_made: int = mini(start, cap) / ratio
			var want_left: int = start - want_made * ratio
			var ok: bool = r["materials"] == want_made and Meta.hopper() == want_left and Meta.currency(M) == want_made
			conv_ok = conv_ok and ok
			conv_lines.append("Lv%d %d->+%d left %d" % [lv, start, r["materials"], Meta.hopper()])
	_report("WORKSHOP CONVERT", conv_ok, ", ".join(conv_lines))
	# Deposit / withdraw move crystals between wallet and hopper; runs-left counts down to empty.
	Meta.set_building_level("workshop", 1)
	Meta.crystals = 1000
	Meta.workshop["hopper"] = 0
	var d1 := Meta.hopper_deposit(100)
	var d2 := Meta.hopper_deposit(5000)  # more than you have: only what's in the wallet
	var runs_left := Meta.hopper_runs_left()  # 1000 crystals at 200 per run = 5 runs
	var back := Meta.hopper_withdraw()
	_report("WORKSHOP HOPPER", d1 == 100 and d2 == 900 and runs_left == 5 and back == 1000 and Meta.crystals == 1000 and Meta.hopper() == 0,
		"deposit 100 -> %d, deposit 5000 -> %d, runs left %d, withdraw %d, wallet %d" % [d1, d2, runs_left, back, Meta.crystals])

	# --- Upgrades: costs charged, levels clamp at 3 ------------------------------------
	Meta.set_building_level("barracks", 1)
	Meta.tokens[M] = 119
	var fail_poor := not Meta.upgrade_building("barracks")
	Meta.tokens[M] = 120
	var up1 := Meta.upgrade_building("barracks")
	var after1 := Meta.currency(M)
	Meta.tokens[M] = 350
	var up2 := Meta.upgrade_building("barracks")
	var after2 := Meta.currency(M)
	var up3 := Meta.upgrade_building("barracks")  # already level 3
	var lv_now := Meta.building_level("barracks")
	_report("UPGRADES", fail_poor and up1 and after1 == 0 and up2 and after2 == 50 and not up3 and lv_now == 3 and Meta.currency(M) == 50 and Meta.upgrade_cost("barracks") == -1,
		"119 refused=%s, 1->2 ok=%s left %d, 2->3 ok=%s left %d, past 3 refused=%s, level %d" % [fail_poor, up1, after1, up2, after2, not up3, lv_now])

	# --- Haven UI: Workshop panel deposits and crafts; Upgrades panel upgrades ------------
	Meta.set_building_level("workshop", 1)
	Meta.crystals = 2000
	Meta.tokens[M] = 500
	Meta.consumables = {}
	main.show_town()
	await get_tree().process_frame
	var town = main.current
	town.buildings["workshop"]._activate()
	await get_tree().process_frame
	var dep: Button = town.modal.find_child("Deposit_100", true, false)
	if dep != null:
		dep.pressed.emit()
	await get_tree().process_frame
	var hop_ui := Meta.hopper()
	var tab: Button = town.modal.find_child("Tab_craft", true, false)
	if tab != null:
		tab.pressed.emit()
	await get_tree().process_frame
	var craft_r: Button = town.modal.find_child("Craft_reroll", true, false)
	var craft_e: Button = town.modal.find_child("Craft_echo", true, false)
	var echo_locked: bool = craft_e != null and craft_e.disabled
	if craft_r != null:
		craft_r.pressed.emit()
	await get_tree().process_frame
	var crafted := Meta.consumable_count("reroll")
	var wup: Button = town.modal.find_child("Upgrade_workshop", true, false)
	if wup != null:
		wup.pressed.emit()  # 120 Materials: Workshop to level 2
	await get_tree().process_frame
	var ws_lv := Meta.building_level("workshop")
	town._close_placeholder()
	town._show_upgrades()
	await get_tree().process_frame
	var ups: Button = town.modal.find_child("Upgrade_armory", true, false)
	if ups != null:
		ups.pressed.emit()
	await get_tree().process_frame
	var armory_lv := Meta.building_level("armory")
	town._close_placeholder()
	_report("HAVEN UI", hop_ui == 100 and crafted == 1 and echo_locked and ws_lv == 2 and armory_lv == 2 and Meta.crystals == 2000 - 100 - 150,
		"deposit button -> hopper %d, craft Reroll -> %d owned, Echo locked at Lv1=%s, Workshop upgrade -> Lv%d, Upgrades panel Armory -> Lv%d, crystals %d" % [hop_ui, crafted, echo_locked, ws_lv, armory_lv, Meta.crystals])
	# Crafting rules: locked below the unlock level, costs both currencies.
	Meta.set_building_level("workshop", 2)
	var echo_refused := not Meta.craft("echo")
	Meta.set_building_level("workshop", 3)
	Meta.crystals = 400
	Meta.tokens[M] = 20
	var echo_made := Meta.craft("echo")
	_report("CRAFT", echo_refused and echo_made and Meta.crystals == 0 and Meta.currency(M) == 0 and not Meta.craft("echo"),
		"Echo at Lv2 refused=%s, at Lv3 crafted=%s, crystals %d, %s %d" % [echo_refused, echo_made, Meta.crystals, GameData.MATERIALS_NAME, Meta.currency(M)])

	# --- Packing on the pre-run screen: limited by stock and the carry limit ---------------
	Meta.consumables = {"reroll": 5, "banish": 5, "echo": 2}
	Meta.packing = {}
	main.show_run_setup()
	await get_tree().process_frame
	var rs = main.current
	for i in 6:
		rs.pack_buttons["reroll_plus"].pressed.emit()
		rs.pack_buttons["echo_plus"].pressed.emit()
		await get_tree().process_frame
	for i in 3:
		rs.pack_buttons["banish_plus"].pressed.emit()
		await get_tree().process_frame
	_report("PACKING", Meta.packed_count("reroll") == GameData.CONSUMABLE_CARRY_LIMIT and Meta.packed_count("echo") == 2 and Meta.packed_count("banish") == 3,
		"reroll %d (limit %d), echo %d (stock 2), banish %d" % [Meta.packed_count("reroll"), GameData.CONSUMABLE_CARRY_LIMIT, Meta.packed_count("echo"), Meta.packed_count("banish")])

	# --- In a run: Reroll, Banish and Echo on a level-up offer, then the Event Chest --------
	Meta.workshop["hopper"] = 1000
	Meta.set_building_level("workshop", 1)
	Meta.tokens[M] = 0
	main.start_run()
	for i in 5:
		await get_tree().process_frame
	var w = main.current
	var packed_ok: bool = w.packed == {"reroll": 3, "banish": 3, "echo": 2}
	w.request_level_up()
	await get_tree().process_frame
	# Reroll through its R shortcut: the cards change, one token is spent from stock.
	var sig_before: String = w._offer_sig(w.offer)
	var key_r := InputEventKey.new()
	key_r.keycode = KEY_R
	key_r.pressed = true
	w.hud._unhandled_input(key_r)
	await get_tree().process_frame
	var reroll_ok: bool = w._offer_sig(w.offer) != sig_before and Meta.consumable_count("reroll") == 4 and w.consumable_left("reroll") == 2
	# Banish (Shift+N) a generic or passive card: it never appears again this run.
	var bi := -1
	for i in w.offer.size():
		if w.offer[i]["kind"] in ["generic", "passive"]:
			bi = i
			break
	if bi < 0:  # make sure there is one to banish
		w.offer[0] = {"kind": "generic", "id": "might", "tier": 0}
		w.hud.show_level_up(w.offer, true)
		bi = 0
		await get_tree().process_frame
	var banned_key: String = w.player.option_key(w.offer[bi])
	var size_before: int = w.offer.size()
	var key_b := InputEventKey.new()
	key_b.keycode = KEY_1 + bi
	key_b.shift_pressed = true
	key_b.pressed = true
	w.hud._unhandled_input(key_b)
	await get_tree().process_frame
	var reappeared := 0
	for i in 400:
		for o in w.player.get_upgrade_options():
			if w.player.option_key(o) == banned_key:
				reappeared += 1
	var banish_ok: bool = w.player.banished.has(banned_key) and w.offer.size() == size_before and reappeared == 0 \
		and not banned_key in w.offer.map(func(o): return w.player.option_key(o)) and Meta.consumable_count("banish") == 4
	# Banish refuses what the game requires, and Echo refuses what can't be applied twice.
	var refuse_ok: bool = not w.player.banish_check({"kind": "trait", "id": w.player.weapons.keys()[0], "level": 3})[0] \
		and not w.player.banish_check({"kind": "weapon", "id": w.player.weapons.keys()[0], "level": 2})[0] \
		and not w.player.echo_check({"kind": "trait", "id": w.player.weapons.keys()[0], "level": 3})[0] \
		and not w.player.echo_check({"kind": "weapon", "id": "rapier", "level": 1})[0] \
		and not w.player.echo_check({"kind": "passive", "id": "power", "level": GameData.PASSIVE_MAX_LEVEL})[0] \
		and not w.player.echo_check({"kind": "weapon", "id": w.player.weapons.keys()[0], "level": 2})[0]  # level 3 is a fork
	# Echo (Ctrl+N) on a generic trait: applied twice.
	var gid: String = "insight" if banned_key != "generic:insight" else "focus"
	w.offer[0] = {"kind": "generic", "id": gid, "tier": 1}
	w.hud.show_level_up(w.offer, true)
	await get_tree().process_frame
	var taken_before: int = int(w.player.generic_taken.get(gid, 0))
	var key_e := InputEventKey.new()
	key_e.keycode = KEY_1
	key_e.ctrl_pressed = true
	key_e.pressed = true
	w.hud._unhandled_input(key_e)
	await get_tree().process_frame
	var echo_ok: bool = int(w.player.generic_taken.get(gid, 0)) == taken_before + 2 and Meta.consumable_count("echo") == 1 and w.hud.mode != "level"
	# Echo on a passive: two levels.
	w.request_level_up()
	await get_tree().process_frame
	var pid := "vitality"
	var plv: int = int(w.player.passives.get(pid, 0))
	w.offer[0] = {"kind": "passive", "id": pid, "level": plv + 1}
	w.hud.show_level_up(w.offer, true)
	await get_tree().process_frame
	w.hud._unhandled_input(key_e)
	await get_tree().process_frame
	var echo_p_ok: bool = int(w.player.passives.get(pid, 0)) == plv + 2 and Meta.consumable_count("echo") == 0
	# Event Chest: Banish swaps in a different event trait and bans the first for the run.
	w.open_event_chest()
	await get_tree().process_frame
	var ev_first: String = w.pending_rewards[0]["trait"]["id"] if not w.pending_rewards.is_empty() else ""
	var ev_banished: bool = w.banish_reward()
	await get_tree().process_frame
	var ev_now: String = w.pending_rewards[0]["trait"]["id"] if not w.pending_rewards.is_empty() else ""
	var ev_ok: bool = ev_first != "" and ev_banished and ev_now != ev_first and w.player.banished.has("event:" + ev_first) \
		and not w.event_trait_pool().any(func(r): return r["trait"]["id"] == ev_first)
	w.claim_event_reward()
	await get_tree().process_frame
	var used: Dictionary = w.consumables_used.duplicate()
	w.abandon_run()
	await get_tree().process_frame
	# Unused packed consumables stay in stock: stock = start - used.
	var return_ok: bool = Meta.consumable_count("reroll") == 5 - int(used.get("reroll", 0)) and Meta.consumable_count("banish") == 5 - int(used.get("banish", 0)) \
		and Meta.consumable_count("echo") == 2 - int(used.get("echo", 0)) and used == {"reroll": 1, "banish": 2, "echo": 2}
	var end_texts: Array = w.hud.modal.find_children("*", "Label", true, false).map(func(l): return l.text) if w.hud.modal != null else []
	var ws_line := ""
	for t in end_texts:
		if t.begins_with("Workshop:"):
			ws_line = t
	var run_ws_ok: bool = Meta.currency(M) == 40 and Meta.hopper() == 800 and ws_line == "Workshop: +40 %s (800 crystals left in hopper)" % GameData.MATERIALS_NAME
	_report("CONSUMABLES", packed_ok and reroll_ok and banish_ok and refuse_ok and echo_ok and echo_p_ok and ev_ok and return_ok,
		"packed=%s reroll=%s banish=%s (%s, reappeared %d) refusals=%s echo generic=%s echo passive=%s event chest=%s used=%s stock after=%s" % [packed_ok, reroll_ok, banish_ok, banned_key, reappeared, refuse_ok, echo_ok, echo_p_ok, ev_ok, str(used), str(Meta.consumables)])
	_report("RUN END WORKSHOP", run_ws_ok, "%s, now %d %s, hopper %d" % [ws_line, Meta.currency(M), GameData.MATERIALS_NAME, Meta.hopper()])

	# --- Save and reload; older saves load with zero defaults; Reset clears it all -------
	Meta.set_building_level("workshop", 2)
	Meta.workshop["hopper"] = 777
	var before := [Meta.currency(M), Meta.hopper(), Meta.consumables.duplicate(), Meta.packing.duplicate(), int(Meta.workshop["made"]), Meta.building_level("workshop"), Meta.building_level("barracks")]
	Meta.save_game()
	Meta.load_game()
	var after := [Meta.currency(M), Meta.hopper(), Meta.consumables, Meta.packing, int(Meta.workshop["made"]), Meta.building_level("workshop"), Meta.building_level("barracks")]
	var reload_ok: bool = _sorted_str(before) == _sorted_str(after)  # the save writes keys sorted
	# An older save without any of the new fields
	var f := FileAccess.open(Meta.SAVE_PATH, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	for k in ["workshop", "consumables", "packing"]:
		data.erase(k)
	data["tokens"].erase(M)
	f = FileAccess.open(Meta.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	Meta.load_game()
	var old_ok: bool = Meta.currency(M) == 0 and Meta.hopper() == 0 and Meta.consumables.is_empty() and Meta.packing.is_empty() and int(Meta.workshop["made"]) == 0
	Meta.workshop["hopper"] = 50
	Meta.consumables = {"reroll": 1}
	Meta.tokens[M] = 9
	Meta.reset()
	var reset_ok: bool = Meta.currency(M) == 0 and Meta.hopper() == 0 and Meta.consumables.is_empty() and Meta.packing.is_empty() and Meta.building_level("workshop") == 1
	_report("WORKSHOP SAVE", reload_ok and old_ok and reset_ok, "reload same=%s (%s), old save defaults=%s, reset clears=%s" % [reload_ok, str(after), old_ok, reset_ok])
	main.show_menu()
	await get_tree().process_frame


func _drive_menus() -> void:
	Engine.time_scale = 1.0
	phase = "done"
	main.show_gacha()
	await get_tree().process_frame
	print("WALLET after run: %s" % str(GameData.CURRENCY_ORDER.map(func(c): return "%s=%d" % [c, Meta.currency(c)])))
	var g = main.current
	# Summon x1 and x10 on every banner through the screen, funding each one first.
	for cat in ["hero", "relic"]:
		g._select_category(cat)
		for bid in GameData.BANNER_ORDER[cat]:
			var b: Dictionary = GameData.BANNERS[bid]
			Meta.add_currency(b["currency"], int(b["cost"]) + int(b["cost10"]))
			g._select_banner(bid)
			var meter_before := Meta.starlight_value(cat)
			g._do_pull(10)
			g._do_pull(1)
			print("BANNER %s: wallet %s=%d, starlight %s %d -> %d" % [bid, b["currency"], Meta.currency(b["currency"]), cat, meter_before, Meta.starlight_value(cat)])
			await get_tree().process_frame
	print("GACHA: heroes=%s relics=%s" % [str(Meta.heroes), str(Meta.relics)])
	# Starlight: a full meter opens exactly one free, non-maxed SSR; a maxed category can't open.
	for cat in ["hero", "relic"]:
		g._select_category(cat)
		Meta.starlight[cat] = GameData.STARLIGHT_MAX
		g._select_banner("starlight")
		var store: Dictionary = Meta.heroes if cat == "hero" else Meta.relics
		var before_copies := store.duplicate()
		g._do_pull(1)
		var got := ""
		for id in store:
			if int(store[id]) != int(before_copies.get(id, 0)):
				got = id
		var defs: Dictionary = GameData.HEROES if cat == "hero" else GameData.RELICS
		print("STARLIGHT %s: got %s (rarity %d, %d/%d copies), meter now %d, button disabled=%s" % [cat, got, defs[got]["rarity"] if got != "" else -1, int(store.get(got, 0)), GameData.max_copies(cat), Meta.starlight_value(cat), g.pull1.disabled])
		for id in defs:  # max out every SSR, refill: opening must be refused
			if defs[id]["rarity"] == 2:
				store[id] = GameData.max_copies(cat)
		Meta.starlight[cat] = GameData.STARLIGHT_MAX
		g._select_banner("starlight")
		var refused := Meta.open_starlight(cat).is_empty()
		print("STARLIGHT %s all SSR maxed: can_open=%s refused=%s button disabled=%s meter kept=%d" % [cat, Meta.can_open_starlight(cat), refused, g.pull1.disabled, Meta.starlight_value(cat)])
		await get_tree().process_frame
	# Statistical check of each banner's rates (10x guarantee included).
	for bid in GameData.BANNERS:
		var counts := [0, 0, 0]
		var guaranteed := 0
		for i in 2000:  # 2000 ten-pulls
			var best := 0
			for j in 10:
				var r: int = Meta._roll_rarity(bid)
				if j == 9 and best < int(GameData.BANNERS[bid]["guarantee10"]):
					r = maxi(r, int(GameData.BANNERS[bid]["guarantee10"]))
				best = maxi(best, r)
				counts[r] += 1
			if best >= int(GameData.BANNERS[bid]["guarantee10"]):
				guaranteed += 1
		print("RATES %s over 20000 (in 10x): R=%.1f%% SR=%.1f%% SSR=%.1f%%  guarantee met %d/2000" % [bid, counts[0] / 200.0, counts[1] / 200.0, counts[2] / 200.0, guaranteed])
	await get_tree().create_timer(0.5).timeout
	print("RECORD %s: %s" % [Meta.selected_hero, str(Meta.get_hero_record(Meta.selected_hero))])
	for wid in Meta.weapon_stats:
		print("WEAPON RECORD %s: %s" % [wid, str(Meta.get_weapon_record(wid))])
	# Haven: buildings without a screen open (and close) their placeholder menu; levels save
	# and clamp
	main.show_town()
	await get_tree().process_frame
	await get_tree().process_frame
	var town = main.current
	var opened := 0
	var placeholders := 0
	for bid in GameData.BASE_BUILDINGS:
		if GameData.BASE_BUILDINGS[bid]["screen"] != "":
			continue
		placeholders += 1
		town.buildings[bid]._activate()
		await get_tree().process_frame
		if town.modal != null and town.open_id == bid:
			opened += 1
		town._close_placeholder()
		await get_tree().process_frame
	Meta.set_building_level("workshop", 99)
	var clamped := Meta.building_level("workshop")
	Meta.load_game()
	var reloaded := Meta.building_level("workshop")
	Meta.set_building_level("workshop", 1)
	var bad: bool = town.buildings.size() != 5 or opened != placeholders or town.modal != null or clamped != GameData.BASE_MAX_LEVEL or reloaded != GameData.BASE_MAX_LEVEL or not town.buildings.has("parlor")
	print("TOWN: %d buildings, %d / %d placeholder menus opened, level clamp %d, after reload %d%s" % [town.buildings.size(), opened, placeholders, clamped, reloaded, "  FAIL" if bad else ""])
	# Armory: opened from its building; relics and weapons tabs; view every relic and weapon
	town.buildings["armory"]._activate()
	await get_tree().process_frame
	await get_tree().process_frame
	var ar = main.current
	var is_armory: bool = ar.get_script() == main.ArmoryScreen
	var ar_tabs: Array = []
	var ar_viewed := 0
	if is_armory:
		ar_tabs = ar.tab_buttons.keys()
		for id in GameData.RELICS:
			ar._view(id)
			ar_viewed += 1
			await get_tree().process_frame
		ar._set_tab("weapons")
		for id in GameData.WEAPONS:
			ar._view(id)
			ar_viewed += 1
			await get_tree().process_frame
		ar._set_tab("equipment")
		for id in GameData.EQUIPMENT:
			ar._view(id)
			ar_viewed += 1
			await get_tree().process_frame
		ar._back()
		await get_tree().process_frame
	var ar_back_ok: bool = main.current.get_script() == main.TownScreen
	var bad_a: bool = not is_armory or ar_tabs != ["relics", "weapons", "equipment"] or ar_viewed != GameData.RELICS.size() + GameData.WEAPONS.size() + GameData.EQUIPMENT.size() or not ar_back_ok
	print("ARMORY: opened=%s, tabs %s, viewed %d relics+weapons+items, back to Haven %s%s" % [is_armory, str(ar_tabs), ar_viewed, ar_back_ok, "  FAIL" if bad_a else ""])
	# The Royal Parlor: opens the summon screen; Esc returns to Haven
	town = main.current
	town.buildings["parlor"]._activate()
	await get_tree().process_frame
	await get_tree().process_frame
	var is_gacha: bool = main.current.get_script() == main.GachaScreen
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	if is_gacha:
		main.current._unhandled_input(esc)
		await get_tree().process_frame
	var parlor_back: bool = main.current.get_script() == main.TownScreen
	print("PARLOR: opens summon=%s, Esc back to Haven=%s%s" % [is_gacha, parlor_back, "" if is_gacha and parlor_back else "  FAIL"])
	# Barracks: opened from its building; heroes only; view every hero; choose another owned hero
	town = main.current
	town.buildings["barracks"]._activate()
	await get_tree().process_frame
	await get_tree().process_frame
	var br = main.current
	var is_barracks: bool = br.get_script() == main.BarracksScreen
	var viewed := 0
	var tabs_seen: Array = []
	if is_barracks:
		tabs_seen = br._tabs()
		for id in br.roster():
			br._view(id)
			viewed += 1
			await get_tree().process_frame
	Meta.heroes["solenne"] = maxi(1, int(Meta.heroes.get("solenne", 0)))
	var before_hero := Meta.selected_hero
	var target := "solenne" if before_hero != "solenne" else "wren"
	Meta.heroes[target] = maxi(1, int(Meta.heroes.get(target, 0)))
	if is_barracks:
		br.choose(target)
		br.choose("__nobody__")  # unknown ids are ignored
	var locked_id := ""
	for id in GameData.HEROES:
		if not Meta.heroes.has(id):
			locked_id = id
	if is_barracks and locked_id != "":
		br.choose(locked_id)  # locked heroes can't be chosen
	var picked := Meta.selected_hero
	var bad_b: bool = not is_barracks or viewed != GameData.HEROES.size() or picked != target or tabs_seen != ["heroes", "equipment"] or br.tab_buttons.size() != 2
	print("BARRACKS: opened=%s, tabs %s, viewed %d heroes, chose %s (was %s)%s" % [is_barracks, str(tabs_seen), viewed, picked, before_hero, "  FAIL" if bad_b else ""])
	# Equipment: the hero page's Equipment button opens the viewed hero's 7 slots; viewing each
	# slot works; the button returns to the hero; equip rejects bad input; saves round-trip.
	var eq_ok := false
	var eq_note := ""
	if is_barracks:
		br._view(target)
		br.equip_button.pressed.emit()
		await get_tree().process_frame
		var slot_cards: Array = br.cards.keys()
		for slot in GameData.EQUIP_SLOTS:
			br._view(slot)
			await get_tree().process_frame
		var on_equip: bool = br.tab == "equipment" and br.viewing_hero == target
		br.equip_button.pressed.emit()
		await get_tree().process_frame
		var back_hero: bool = br.tab == "heroes" and br.cards.has(target)
		# Test items: all owned at level 1; equip rules, the picker, moving between heroes, saves.
		var tests_owned := true
		for iid in GameData.EQUIPMENT:
			if GameData.EQUIPMENT[iid].get("test", false) and Meta.item_level(iid) != 1:
				tests_owned = false
		var bad1 := not Meta.equip(target, "helmet", "test_ring_a")   # wrong slot type
		var bad2 := not Meta.equip(target, "ring1", "__nothing")       # unknown item
		var bad3 := locked_id == "" or not Meta.equip(locked_id, "ring1", "test_ring_a")  # locked hero
		var hp_before := float(Meta.get_start_mods(target).get("max_hp_flat", 0.0))
		br._set_tab("equipment")
		br._view("body")
		var picked_ui: bool = br.equip("test_body")  # the Barracks picker
		var hp_after := float(Meta.get_start_mods(target).get("max_hp_flat", 0.0))
		var mods_ok := is_equal_approx(hp_after - hp_before, 8.0)  # Toughness Common tier x level 1
		var both_rings := Meta.equip(target, "ring1", "test_ring_a") and Meta.equip(target, "ring2", "test_ring_b")
		var other := "solenne" if target != "solenne" else "wren"
		Meta.heroes[other] = maxi(1, int(Meta.heroes.get(other, 0)))
		var moved := Meta.equip(other, "ring1", "test_ring_a") and Meta.equipped(target, "ring1") == "" and Meta.item_holder("test_ring_a") == [other, "ring1"]
		Meta.load_game()
		var loaded := Meta.equipped(target, "body") == "test_body" and Meta.equipped(target, "ring2") == "test_ring_b" and Meta.equipped(other, "ring1") == "test_ring_a"
		for hid in [target, other]:
			for slot in GameData.EQUIP_SLOTS:
				Meta.unequip(hid, slot)
		var cleared := Meta.equipment.is_empty()
		eq_ok = slot_cards == GameData.EQUIP_SLOTS and on_equip and back_hero and tests_owned and bad1 and bad2 and bad3 and picked_ui and mods_ok and both_rings and moved and loaded and cleared
		eq_note = "slots %s, opened %s, back %s, test items %s, rejects %s/%s/%s, picker %s, mods %s, rings %s, moved %s, saved %s, cleared %s" % [str(slot_cards), on_equip, back_hero, tests_owned, bad1, bad2, bad3, picked_ui, mods_ok, both_rings, moved, loaded, cleared]
	print("EQUIPMENT: %s%s" % [eq_note, "" if eq_ok else "  FAIL"])
	# Armory upgrades: crystals per level, refused when poor or maxed, level 5 = 5x the bonus.
	main.show_armory()
	await get_tree().process_frame
	var arm = main.current
	arm._set_tab("equipment")
	arm._view("test_gloves")
	Meta.crystals = 99
	var poor: bool = not arm.upgrade_viewed()
	Meta.crystals = 100 + 200 + 350 + 500 + 7
	var ups := 0
	for i in 5:
		if arm.upgrade_viewed():
			ups += 1
	var up_lv := Meta.item_level("test_gloves")
	var gm := GameData.item_mods("test_gloves", up_lv)
	var up_ok: bool = poor and ups == 4 and up_lv == 5 and Meta.crystals == 7 and is_equal_approx(float(gm.get("flat_damage", 0.0)), 5.0) and is_equal_approx(float(gm.get("crit_chance", 0.0)), 0.15) and arm.upgrade_button.disabled and arm.upgrade_button.text == "Max level"
	Meta.load_game()
	var up_saved := Meta.item_level("test_gloves") == 5
	print("EQUIP UPGRADE: poor refused %s, %d upgrades to Lv %d, crystals left %d, Lv5 bonus %s, saved %s%s" % [poor, ups, up_lv, Meta.crystals, GameData.describe_mods(gm), up_saved, "" if up_ok and up_saved else "  FAIL"])
	main.show_town()
	await get_tree().process_frame
	# Run setup: shows the active hero; Change hero goes to the Barracks and Back returns here
	main.show_run_setup()
	await get_tree().process_frame
	main.show_barracks("run_setup")
	await get_tree().process_frame
	main.current._back()
	await get_tree().process_frame
	var back_ok: bool = main.current.get_script() == main.RunSetup
	print("RUN SETUP: Barracks back returns to run setup: %s%s" % [back_ok, "" if back_ok else "  FAIL"])
	main.show_menu()
	await get_tree().process_frame
	var menu_buttons: Array = main.current.find_children("*", "Button", true, false).map(func(b): return b.text)
	var menu_ok: bool = not "Summon" in menu_buttons and not "Collection" in menu_buttons and GameData.BASE_NAME in menu_buttons
	print("MAIN MENU: buttons %s%s" % [str(menu_buttons), "" if menu_ok else "  FAIL"])
	await _check_workshop()
	Meta.end_test_sandbox()
	print("SMOKE TEST DONE (save restored)")
	get_tree().quit()
