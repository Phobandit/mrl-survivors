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


var trait_pick := -1  # --traits 0|1: max every weapon, always taking trait option 0 or 1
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
	if traits_granted or w.time < 0.5:
		return
	traits_granted = true
	var p = w.player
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
	# Also stack every generic trait's legendary tier so their stats are exercised.
	for gid in GameData.GENERIC_TRAITS:
		p.apply_upgrade({"kind": "generic", "id": gid, "tier": 3})
	for wid in p.weapons:
		print("TRAITS %s Lv%d: %s  stats=%s" % [wid, p.weapons[wid].level, str(p.weapons[wid].traits), str(p.weapons[wid].stats)])
	w.time = GameData.RUN_LENGTH - 15.0
	w.next_elite = GameData.RUN_LENGTH - 10.0
	w.next_swarm = GameData.RUN_LENGTH - 12.0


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
		ar._back()
		await get_tree().process_frame
	var ar_back_ok: bool = main.current.get_script() == main.TownScreen
	var bad_a: bool = not is_armory or ar_tabs != ["relics", "weapons"] or ar_viewed != GameData.RELICS.size() + GameData.WEAPONS.size() or not ar_back_ok
	print("ARMORY: opened=%s, tabs %s, viewed %d relics+weapons, back to Haven %s%s" % [is_armory, str(ar_tabs), ar_viewed, ar_back_ok, "  FAIL" if bad_a else ""])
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
	var bad_b: bool = not is_barracks or viewed != GameData.HEROES.size() or picked != target or tabs_seen != ["heroes"] or br.tab_buttons.size() != 0
	print("BARRACKS: opened=%s, tabs %s, viewed %d heroes, chose %s (was %s)%s" % [is_barracks, str(tabs_seen), viewed, picked, before_hero, "  FAIL" if bad_b else ""])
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
	Meta.end_test_sandbox()
	print("SMOKE TEST DONE (save restored)")
	get_tree().quit()
