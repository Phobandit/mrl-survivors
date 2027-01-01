extends Node
## Automated smoke test: runs a sped-up run with random movement and auto-picked upgrades,
## then exercises the summon/collection screens. Prints a report and quits.
## Run: godot --path . res://tests/smoke_test.tscn

const TestHeroes = preload("res://tests/test_heroes.gd")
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
var shrines_placed: Array = []
var shrine_check := ""
var shrine_ok := false
var shrine_stage := 0
var gems_checked := false
var dodge_timer := 1.0
var dodge_check := ""
var startup_ok := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Never touch the player's real progress: from here on every save file lives in this
	# process's own folder (Meta.begin_test_sandbox), deleted at the end.
	Meta.begin_test_sandbox()
	Meta.reset()
	_check_attack_speed()
	_check_equipment_rolls()
	if not "--traits" in OS.get_cmdline_user_args() and OS.get_cmdline_user_args().find("--hero") < 0:
		_equip_test_gear()
	if "--relics" in OS.get_cmdline_user_args():  # 10 copies of every relic: checks they apply
		for rid in GameData.RELICS:
			Meta.relics[rid] = 10
	TestHeroes.add(GameData.HEROES)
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
	main.no_quit = true  # PC Shut Down must not end the test
	add_child(main)
	# The game opens on the PC's disclaimer, then its boot screen (there is no main menu any more)
	startup_ok = main.current != null and main.current.get_script() == main.PcScreen and main.current.stage == "disclaimer"
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 16
	var args := OS.get_cmdline_user_args()
	var ti := args.find("--traits")
	if ti >= 0 and ti + 1 < args.size():
		trait_pick = int(args[ti + 1])
		Engine.time_scale = 1.0
	_check_test_lab()
	main.start_run()
	last_ticks = Time.get_ticks_usec()


## The Test Lab desktop app: opens the pre-run screen in the "test" game mode, its runs carry
## that mode, coming back from a run keeps it, and MRL-Survivors' icon switches back.
func _check_test_lab() -> void:
	var Apps = preload("res://scripts/ui/pc/pc_apps.gd")
	var app: Dictionary = {}
	for a in Apps.APPS:
		if a["id"] == "test_lab":
			app = a
	var icon_ok: bool = not app.is_empty() and main.has_method("show_" + String(app.get("screen", "")))
	main.call("show_" + String(app.get("screen", "test_lab")), Apps.RETURN_TO)
	var setup_mode: String = main.game_mode
	var titled: bool = main.current.get_script() == main.RunSetup and main.current.find_children("*", "Label", true, false).any(
		func(l): return l.text == Loc.t(GameData.GAME_MODES["test"]["title"]))
	main.start_run()
	var run_mode: String = main.current.game_mode
	var rules_ok: bool = main.current.mode == GameData.GAME_MODES["test"]
	main.show_run_setup()  # the end of a run comes back here
	var kept: String = main.game_mode
	main.show_run_setup(Apps.RETURN_TO)  # the MRL-Survivors icon
	var back: String = main.game_mode
	_report("TEST LAB", icon_ok and setup_mode == "test" and titled and run_mode == "test" and rules_ok and kept == "test" and back == "standard",
		"icon %s, setup mode %s, titled %s, run mode %s, rules %s, after the run %s, MRL-Survivors icon -> %s" % [icon_ok, setup_mode, titled, run_mode, rules_ok, kept, back])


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
	if trait_pick < 0 and not hero_mode and not "--boss" in OS.get_cmdline_user_args() and not "--stress" in OS.get_cmdline_user_args():
		_drive_gear(w)  # boss / stress modes jump the clock ahead
	if not gems_checked and w.time > 3.0:
		gems_checked = true
		_check_gem_merge(w)
		_check_goblin(w)
		_check_hero_trait(w)
		_check_hero_unlock()
		_check_parley_rename()
	if not powerups_dropped and w.time > 2.0:
		powerups_dropped = true  # a shrine of each kind right under the hero: all used at once
		shrine_stage = 1
		# All placed at load: the right count, every kind, spread out, one close to the start.
		var placed: Array = w.shrines.duplicate()
		var min_gap := INF
		var nearest := INF
		var far := 0.0
		for a in placed:
			nearest = minf(nearest, a.position.length())
			far = maxf(far, a.position.length())
			for b in placed:
				if a != b:
					min_gap = minf(min_gap, a.position.distance_to(b.position))
		# Kinds don't repeat until every kind has appeared.
		var distinct := {}
		for s in placed:
			distinct[s.pid] = true
		var kinds_ok: bool = distinct.size() == mini(placed.size(), GameData.POWERUPS.size())
		# The count is a diminishing chain of rolls: check its spread over many rolls.
		var total := 0
		var zero := 0
		var most := 0
		for k in 20000:
			var c: int = w.roll_shrine_count()
			total += c
			zero += 1 if c == 0 else 0
			most = maxi(most, c)
		var mean := total / 20000.0
		var chain_ok: bool = mean > 3.1 and mean < 3.65 and zero > 700 and zero < 1300 and most <= GameData.SHRINE_MAX
		shrine_ok = w.shrines_spawned == w.shrines_rolled and placed.size() == w.shrines_rolled and kinds_ok and chain_ok \
			and (placed.size() < 2 or min_gap >= GameData.SHRINE_SPACING * 0.8) \
			and (placed.is_empty() or nearest <= float(GameData.SHRINE_FIRST_DIST[1]) + 300.0)
		shrine_check = "rolled %d (chain: mean %.2f, none %.1f%%, most %d), no repeats %s, closest gap %.0f, nearest %.0f, furthest %.0f" % [w.shrines_rolled, mean, zero / 200.0, most, kinds_ok, min_gap, nearest, far]
		for id in GameData.POWERUPS:
			shrines_placed.append(w.spawn_shrine(w.player.position, id))
	if shrine_stage == 1 and w.time > 3.0:
		shrine_stage = 2
		var all_used: bool = shrines_placed.all(func(s): return s.used)
		var every_kind: bool = GameData.POWERUPS.keys().all(func(id): return int(w.powerups_taken.get(id, 0)) >= 1)
		var no_drops: bool = w.pickups.all(func(p): return p.kind != "powerup")
		shrine_check += ", all used %s, every kind taken %s, no power-up pickups %s" % [all_used, every_kind, no_drops]
		shrine_ok = shrine_ok and all_used and every_kind and no_drops
		# Buff icons (top right): one per active timed buff, its ring draining, a tooltip on hover.
		var icons: Array = w.hud.buff_row.get_children().filter(func(ch): return not ch.is_queued_for_deletion())
		var icon_ids: Array = icons.map(func(ch): return ch.buff_id)
		var timed: Array = GameData.POWERUPS.keys().filter(func(id): return w.player.buffs.has(id))
		var draining: bool = icons.all(func(ch): return ch.fraction() > 0.0 and ch.fraction() < 1.0)
		var tip_ok := false
		if not icons.is_empty():
			w.hud._show_tooltip(icons[0])
			var tip_text := ""
			for l in w.hud.tooltip.find_children("*", "Label", true, false):
				tip_text += l.text + " | "
			tip_ok = GameData.POWERUPS[icons[0].buff_id]["name"] in tip_text and GameData.POWERUPS[icons[0].buff_id]["desc"] in tip_text
			w.hud._hide_tooltip()
		var icons_ok: bool = icon_ids == timed and not timed.is_empty() and draining and tip_ok
		shrine_check += ", buff icons %s (%s, draining %s, tooltip %s)" % [icons_ok, ",".join(icon_ids), draining, tip_ok]
		shrine_ok = shrine_ok and icons_ok
	if shrine_stage == 2 and w.time > 3.0 + GameData.SHRINE_LINGER + 1.5:
		shrine_stage = 3
		var cleared: bool = shrines_placed.all(func(s): return not s in w.shrines)
		shrine_check += ", spent ones cleared %s" % cleared
		shrine_ok = shrine_ok and cleared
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
		print("STATUS: alive=%d stunned=%d slowed=%d burning=%d vulnerable=%d" % [live.size(), live.filter(func(e): return e.stun_t > 0.0).size(), live.filter(func(e): return e.slow_t > 0.0).size(), live.filter(func(e): return e.dot_t > 0.0).size(), live.filter(func(e): return e.is_vulnerable()).size()])
		print("RUN:time=%.1f kills=%d level=%d picks=%d max_enemies=%d hp=%.0f/%.0f weapons=%s reward=%d worst_frame_ms=%.1f" % [
			w.time, w.kills, w.player.level, picks, max_enemies, w.player.hp, w.player.max_hp,
			str(w.player.weapons.keys()), w.compute_reward(false), frame_ms_max])
		print("PROPS: alive=%d broken=%d powerups=%s active_buffs=%s shield=%.0f" % [w.prop_count, w.props_broken, str(w.powerups_taken), str(w.player.buffs), w.player.shield])
		if trait_pick < 0 and not hero_mode and not boss_mode and not stress:
			# No shrine is ever added later (only the load-time ones and the test's own).
			var later: int = w.shrines_spawned - w.shrines_rolled - GameData.POWERUPS.size()
			_report("SHRINES", shrine_ok and shrine_stage == 3 and later == 0,
				"%s, added later %d, unused now %d" % [shrine_check, later, w.unused_shrines()])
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
			p.apply_upgrade({"kind": "weapon", "id": wid})
		for tier in GameData.trait_tiers(wid):  # every trait tier (Weapon Trait picks), option trait_pick
			p.apply_upgrade({"kind": "add_trait", "id": wid, "trait": GameData.tier_choices(wid, tier)[trait_pick]["id"]})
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
		e.dmg_taken.clear()  # exact damage numbers below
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


## Equipment rolls: every slot rolls only from its own pool (necklaces from all), values stay
## in their rarity's range, no affix repeats, uniques only on SSR rings / necklaces, and loading
## drops unknown affix / unique ids.
func _check_equipment_rolls() -> void:
	var bad: PackedStringArray = []
	var uniques_seen := {}
	var names := {}
	var n := 0
	for slot in GameData.EQUIP_SLOTS:
		for rarity in 3:
			for i in 400:
				var it := GameData.roll_equipment(slot, rarity)
				n += 1
				var pool := GameData.equipment_pool(slot, rarity)
				var want := mini(GameData.EQUIP_AFFIX_COUNT[rarity], pool.size())
				if it["affixes"].size() != want:
					bad.append("%s r%d has %d affixes" % [slot, rarity, it["affixes"].size()])
				for aid in it["affixes"]:
					var a: Dictionary = GameData.EQUIPMENT_AFFIXES[aid]
					if slot != "necklace" and not slot in a["slots"]:
						bad.append("%s rolled %s" % [slot, aid])
					var r = a["values"][rarity]
					var v := float(it["affixes"][aid])
					if r == null or v < minf(r[0], r[1]) - 0.0001 or v > maxf(r[0], r[1]) + 0.0001:
						bad.append("%s r%d %s=%s out of range" % [slot, rarity, aid, v])
				var u: String = it["unique"]
				var wants_unique: bool = rarity == 2 and slot in GameData.EQUIP_UNIQUE_SLOTS
				if (u != "") != wants_unique or (u != "" and GameData.EQUIPMENT_UNIQUES[u]["slot"] != slot):
					bad.append("%s r%d unique '%s'" % [slot, rarity, u])
				if u != "":
					uniques_seen[u] = true
					if GameData.EQUIPMENT_UNIQUES[u].get("adds_projectiles", false) and it["affixes"].has("extra_projectile"):
						bad.append("extra projectile with %s" % u)
				var nm := GameData.equipment_name(it)
				names[nm] = true
				if nm == "":
					bad.append("no name")
	# Loading: unknown affix / unique ids are dropped, values clamped into range.
	var raw := {"uid": 5, "slot": "boots", "rarity": 1, "affixes": {"move_speed": 0.5, "bogus": 1.0, "pierce": 1.0}, "unique": "bogus", "locked": true}
	var clean := GameData.clean_equipment_item(raw)
	var load_ok: bool = clean["affixes"].keys() == ["move_speed"] and is_equal_approx(float(clean["affixes"]["move_speed"]), 0.06) and clean["unique"] == "" and clean["locked"]
	var unknown_slot := GameData.clean_equipment_item({"slot": "cape", "rarity": 0}).is_empty()
	if uniques_seen.size() != GameData.EQUIPMENT_UNIQUES.size():
		bad.append("uniques seen %d" % uniques_seen.size())
	var examples: PackedStringArray = []
	for nm in names.keys().slice(0, 6):
		examples.append(nm)
	_report("EQUIP ROLLS", bad.is_empty() and load_ok and unknown_slot, "%d items rolled, %d names (e.g. %s), uniques %d/%d, load cleaning %s/%s%s" % [n, names.size(), ", ".join(examples), uniques_seen.size(), GameData.EQUIPMENT_UNIQUES.size(), load_ok, unknown_slot, (", bad: " + ", ".join(bad.slice(0, 5))) if not bad.is_empty() else ""])


## The PC Equipment app (it replaced the Armory's Equipment tab): equip / unequip through the
## buttons, the slot filter, lock, salvage refunds (locked and worn items are skipped), "Salvage
## all unlocked R", and the run setup hero popup's equipment line. (Drag and drop: tests/equipment_test.tscn.)
func _check_equipment_menus() -> void:
	Meta.gear.clear()
	Meta.equipped.clear()
	Meta.crystals = 0
	var made: Array = []
	for slot in GameData.EQUIP_SLOTS:
		for rarity in 3:
			made.append(Meta.add_item(GameData.roll_equipment(slot, rarity)))
	var arm = preload("res://scripts/ui/pc/equipment/equipment_window.gd").new()
	add_child(arm)
	await get_tree().process_frame
	var bad: PackedStringArray = []
	if arm.rows.size() != made.size():
		bad.append("rows %d" % arm.rows.size())
	# Equip an SR helmet through the button; its bonus reaches the start mods
	var helm: Dictionary = made.filter(func(i): return i["slot"] == "helmet" and int(i["rarity"]) == 1)[0]
	arm.select(str(helm["uid"]))
	arm.toggle_equip()
	if Meta.equipped.get("helmet", 0) != helm["uid"] or arm.equip_button.text != "Unequip":
		bad.append("equip")
	var mods := Meta.get_start_mods(Meta.selected_hero)
	for aid in helm["affixes"]:
		var key: String = GameData.EQUIPMENT_AFFIXES[aid]["mod"]
		if float(mods.get(key, 0.0)) < float(helm["affixes"][aid]) - 0.0001:
			bad.append("start mods miss %s" % key)
	# The doll shows the slot; an empty slot can be viewed
	arm.select("slot:boots")
	if not arm._item(arm.selected).is_empty() or not arm.equip_button.disabled:
		bad.append("empty slot view")
	# Filters
	arm.set_filter("ring")
	var rings_only: bool = arm.rows.size() == 3
	arm.set_filter("")
	if not rings_only or arm.rows.size() != made.size():
		bad.append("filters %s/%d" % [rings_only, arm.rows.size()])
	# Lock an R ring, wear an R boots; salvage refuses both, refunds the right amounts
	var r_ring: Dictionary = made.filter(func(i): return i["slot"] == "ring" and int(i["rarity"]) == 0)[0]
	var r_boots: Dictionary = made.filter(func(i): return i["slot"] == "boots" and int(i["rarity"]) == 0)[0]
	arm.select(str(r_ring["uid"]))
	arm.toggle_lock()
	var locked_refused: bool = arm.salvage_selected() == 0 and arm.salvage_button.disabled and not Meta.find_item(int(r_ring["uid"])).is_empty()
	arm.select(str(r_boots["uid"]))
	arm.toggle_equip()
	var worn_refused: bool = arm.salvage_selected() == 0 and not Meta.find_item(int(r_boots["uid"])).is_empty()
	var ssr_body: Dictionary = made.filter(func(i): return i["slot"] == "body" and int(i["rarity"]) == 2)[0]
	var sr_gloves: Dictionary = made.filter(func(i): return i["slot"] == "gloves" and int(i["rarity"]) == 1)[0]
	arm.select(str(ssr_body["uid"]))
	var got_ssr: int = arm.salvage_selected()
	arm.select(str(sr_gloves["uid"]))
	var got_sr: int = arm.salvage_selected()
	var refunds_ok: bool = got_ssr == 100 and got_sr == 30 and Meta.currency(GameData.SALVAGE_CURRENCY) == 130 and Meta.crystals == 0  # Scrap, not crystals
	# Salvage all unlocked R: 6 R items minus the locked ring and the worn boots = 4 x 10
	Meta.salvage_rarity = 0  # (Up to R)
	var res: Array = arm.salvage_all()
	var all_r_ok: bool = res == [4, 40] and Meta.currency(GameData.SALVAGE_CURRENCY) == 170 and not Meta.find_item(int(r_ring["uid"])).is_empty() and not Meta.find_item(int(r_boots["uid"])).is_empty()
	if not (locked_refused and worn_refused and refunds_ok and all_r_ok):
		bad.append("salvage locked %s worn %s refunds %d/%d all R %s" % [locked_refused, worn_refused, got_ssr, got_sr, str(res)])
	# Unequip
	arm.select(str(r_boots["uid"]))
	arm.toggle_equip()
	if Meta.equipped.has("boots"):
		bad.append("unequip")
	var gear_left: int = Meta.gear.size()
	arm.queue_free()
	# Run setup's hero popup (character sheet) lists the equipment bonuses
	main.show_run_setup()
	await get_tree().process_frame
	main.current.show_details()
	await get_tree().process_frame
	var found := false
	# (the character sheet's Max HP row lists the worn equipment among its sources)
	for ch in main.current.details_overlay.find_children("*", "HBoxContainer", true, false):
		if "label_text" in ch and ch.label_text == "Max HP":
			for src in ch.sources:
				if src["name"] == "Equipment" and not src["mods"].is_empty():
					found = true
	main.current.close_details()
	if not found:
		bad.append("hero popup line")
	_report("EQUIP MENUS", bad.is_empty(), "%d items, helmet worn, salvage SSR +%d SR +%d, all R %s, %d left, hero popup line %s%s" % [made.size(), got_ssr, got_sr, str(res), gear_left, found, (", bad: " + ", ".join(bad)) if not bad.is_empty() else ""])
	main.show_pc("desktop")
	await get_tree().process_frame


## A known set of items for the smoke run (equipped before it starts).
func _equip_test_gear() -> void:
	var defs := [
		{"slot": "body", "rarity": 2, "affixes": {"damage_reduction": 0.06, "armor": 2.0}},
		{"slot": "gloves", "rarity": 1, "affixes": {"attack_speed": 0.05, "crit_chance": 0.02}},
		{"slot": "boots", "rarity": 2, "affixes": {"dodge_dist": 0.2, "dodge_cd": -0.12}},
		{"slot": "helmet", "rarity": 2, "affixes": {"stun_duration": 0.25, "powerup_duration": 0.25}},
	]
	for d in defs:
		d["unique"] = ""
		var it := Meta.add_item(d)
		Meta.equipped[d["slot"]] = it["uid"]


var gear_stage := 0
var gear_report := {}
var gear_base_mods := {}
var gear_counts := {}


## In the run: equipped bonuses show up in the player's stats, the damage reduction cap holds,
## and ring stats (chain, fork, pierce, extra projectile, burn / bleed boosts) work on
## projectile weapons while melee weapons are untouched.
func _drive_gear(w) -> void:
	var p = w.player
	if gear_stage == 0 and w.time > 3.0 and w.hud.mode == "":
		gear_stage = 1
		var stats_ok: bool = is_equal_approx(p.stats["damage_reduction"], 0.06) and is_equal_approx(p.stats["dodge_dist"], GameData.DODGE_DISTANCE * 1.2) \
			and is_equal_approx(p.stats["status_dur"], 1.25) and is_equal_approx(p.stats["powerup"], 1.25) and is_equal_approx(p.stats["dodge_cd"], GameData.DODGE_COOLDOWN * 0.88) \
			and p.stats["attack_speed"] >= 0.05 - 0.0001
		# Damage reduction: armor first, then the reduction, never past the cap.
		gear_base_mods = p.meta_mods.duplicate()
		p.meta_mods["damage_reduction"] = 0.9
		p._recalc()
		var capped: bool = is_equal_approx(p.stats["damage_reduction"], GameData.DAMAGE_REDUCTION_CAP)
		p.invuln = 0.0
		p.dodge_t = 0.0
		var hp0: float = p.hp
		var shield0: float = p.shield
		p.shield = 0.0
		p.take_damage(42.0)
		var took: float = hp0 - p.hp
		var want: float = (42.0 - float(p.stats["armor"])) * 0.5
		p.hp = hp0
		p.shield = shield0
		p.meta_mods = gear_base_mods.duplicate()
		p._recalc()
		gear_report["stats"] = "stats %s, DR cap %s (took %.1f of 42, want %.1f)" % [stats_ok, capped, took, want]
		gear_report["stats_ok"] = stats_ok and capped and absf(took - want) < 0.01
		# Ring stats on: every projectile chains and forks, +1 pierce / projectile, bigger burns.
		if not p.weapons.has("greataxe") and p.has_slot_for("greataxe"):
			p.add_weapon("greataxe")
		var before := {}
		for wid in p.weapons:
			before[wid] = p.weapons[wid].count()
		var ring := {"chain_chance": 1.0, "fork_chance": 1.0, "proj_amount": 1.0, "proj_dot_damage_pct": 0.5, "proj_dot_duration_pct": 0.5}
		for k in ring:
			p.meta_mods[k] = ring[k]
		p._recalc()
		for wid in p.weapons:
			var wpn = p.weapons[wid]
			gear_counts[wid] = [before[wid], wpn.count(), wpn.is_projectile()]
			wpn.forks = 0
			wpn.chains = 0
	elif gear_stage == 1 and w.time > 25.0:
		gear_stage = 2
		var rows: PackedStringArray = []
		var ok := true
		var some_proj := false
		var some_melee := false
		for wid in gear_counts:  # the weapons held when the ring stats went on
			if not p.weapons.has(wid):
				continue
			var wpn = p.weapons[wid]
			var c: Array = gear_counts.get(wid, [wpn.count(), wpn.count(), wpn.is_projectile()])
			# Pierce: +1 on projectile weapons' projectiles (checked on one spawned off-screen)
			p.meta_mods["proj_pierce"] = 1.0
			p._recalc()
			var probe = wpn.spawn_projectile(p.position + Vector2(5000, 5000), Vector2.RIGHT, 1.0, 2, 0.01, 1.0, Color.WHITE, 0)
			var pierce_add: int = probe.pierce - 2
			probe.queue_free()
			p.meta_mods.erase("proj_pierce")
			p._recalc()
			# A burn applied through this weapon: projectile weapons get +50% dps and duration.
			var e = null
			for o in w.enemies:
				if not o.dead and not o.is_prop:
					e = o
					break
			var dps_ratio := -1.0
			var t_ratio := -1.0
			if e != null and c[2]:
				# Chain: a pellet that runs out of pierce beside an enemy always chains (chance 1).
				# Checked on a probe too, since high-pierce traits can keep real ones from ever
				# running out within the test window.
				var cp = wpn.spawn_projectile(e.position + Vector2(40, 0), Vector2.RIGHT, 1.0, 1, 0.01, 1.0, Color.WHITE, 0)
				w._rebuild_grid()  # (the enemy grid is rebuilt once a frame: make sure it has e where it is now)
				wpn.try_chain(cp)
				cp.queue_free()
			if e != null:
				e.dot_t = 0.0
				e.dot_dps = 0.0
				e.dots.clear()  # (burns live in per-kind slots; the last weapon's would win)
				var prev = w.dmg_source
				w.dmg_source = wpn
				wpn.afflict(e, 10.0, 2.0, "")
				w.dmg_source = prev
				dps_ratio = e.dot_dps / (10.0 * float(p.stats["burn_damage"]))
				t_ratio = e.dot_t / 2.0 / float(p.stats["status_dur"])  # (Status Duration lengthens every timed status too; the ring's Burn/Bleed Duration is what this checks)
				e.dot_t = 0.0
				e.dot_dps = 0.0
			if c[2]:
				some_proj = true
				var good: bool = c[1] == c[0] + 1 and pierce_add == 1 and wpn.forks > 0 and wpn.chains > 0 and (e == null or (is_equal_approx(dps_ratio, 1.5) and absf(t_ratio - 1.5) < 0.05))
				ok = ok and good
				rows.append("%s (projectile): count %d->%d, pierce +%d, forks %d, chains %d, burn x%.2f for x%.2f%s" % [wid, c[0], c[1], pierce_add, wpn.forks, wpn.chains, dps_ratio, t_ratio, "" if good else " BAD"])
			else:
				if GameData.is_melee(wid):
					some_melee = true
				var good: bool = c[1] == c[0] and pierce_add == 0 and wpn.forks == 0 and wpn.chains == 0 and (e == null or (is_equal_approx(dps_ratio, 1.0) and absf(t_ratio - 1.0) < 0.05))
				ok = ok and good
				rows.append("%s (not projectile): count %d->%d, pierce +%d, forks %d, chains %d, burn x%.2f for x%.2f%s" % [wid, c[0], c[1], pierce_add, wpn.forks, wpn.chains, dps_ratio, t_ratio, "" if good else " BAD"])
		p.meta_mods = gear_base_mods.duplicate()
		p._recalc()
		_report("EQUIP IN RUN", bool(gear_report.get("stats_ok", false)) and ok and some_proj and some_melee, "%s; %s" % [gear_report.get("stats", "?"), "; ".join(rows)])


## Attack speed: interval = base / (1 + attack speed), floored at 35% of base, and the values
## converted from the old cooldown sources (attack speed = 1 / cooldown multiplier - 1).
func _check_attack_speed() -> void:
	var math_ok := is_equal_approx(GameData.attack_interval(0.0), 1.0) and is_equal_approx(GameData.attack_interval(0.25), 0.8) \
		and is_equal_approx(GameData.attack_interval(1.0), 0.5) and is_equal_approx(GameData.attack_interval(1.9), 0.35) and GameData.attack_interval(1.8) > 0.35 \
		and is_equal_approx(GameData.attack_interval(5.0), 0.35)
	var floor_at := 1.0 / GameData.MIN_INTERVAL - 1.0  # about +186%
	# [source, new value, old cooldown multiplier at its usual / full stack, stacks]
	var table := [
		["Vixen perk", float(GameData.HEROES["vixen"]["perk"]["attack_speed"]), 0.88, 1],
		["Focus Common", float(GameData.GENERIC_TRAITS["focus"]["tiers"][0]["attack_speed"]), 0.98, 1],
		["Focus Rare", float(GameData.GENERIC_TRAITS["focus"]["tiers"][1]["attack_speed"]), 0.96, 1],
		["Focus Epic", float(GameData.GENERIC_TRAITS["focus"]["tiers"][2]["attack_speed"]), 0.94, 1],
		["Focus Legendary", float(GameData.GENERIC_TRAITS["focus"]["tiers"][3]["attack_speed"]), 0.90, 1],
		["Overclock", float(GameData.POWERUPS["overclock"]["mods"]["attack_speed"]), 0.60, 1],
		["Hourglass x31", float(GameData.RELICS["hourglass"]["per"]["attack_speed"]), GameData.MIN_INTERVAL, 31],
	]
	var bad: PackedStringArray = []
	var rows: PackedStringArray = []
	for r in table:
		var total: float = r[1] * r[3]
		var want: float = minf(1.0 / r[2] - 1.0, floor_at)
		rows.append("%s %+.1f%% (want %+.1f%%)" % [r[0], total * 100.0, want * 100.0])
		if absf(total - want) > 0.012 + 0.005 * r[3]:  # rounded to whole (or half) percents
			bad.append(r[0])
	var no_old := true
	for src in [GameData.HEROES, GameData.RELICS, GameData.POWERUPS, GameData.GENERIC_TRAITS]:
		if str(src).contains("cooldown_pct"):
			no_old = false
	_report("ATTACK SPEED", math_ok and bad.is_empty() and no_old, "math %s, floor at +%.0f%%, no cooldown_pct left %s, %s%s" % [math_ok, floor_at * 100.0, no_old, ", ".join(rows), (", off: " + ", ".join(bad)) if not bad.is_empty() else ""])


## Offscreen gems merge only above GEM_MERGE_MIN_COUNT, only when both are offscreen and close,
## never touch onscreen gems, and never change the total XP.
func _check_gem_merge(w) -> void:
	for p in w.pickups.duplicate():  # gems already dropped by early kills would skew the check
		if p.kind == "xp":
			w.pickups.erase(p)
			p.queue_free()
			w.xp_gems -= 1
	var pp: Vector2 = w.player.position
	var total := 0
	var on_screen: Array = []
	for i in 10:  # onscreen gems, stacked in one cell: must never merge
		w.spawn_pickup("xp", pp + Vector2(i, 0), 2)
		on_screen.append(w.pickups.back())
		total += 2
	var far := pp + Vector2(4000, 0)
	for i in w.GEM_MERGE_MIN_COUNT + 50 - 10:  # offscreen pairs sharing cells
		var v: int = 1 + i % 3
		w.spawn_pickup("xp", far + Vector2((i / 2) * w.GEM_MERGE_CELL * 1.5 + (i % 2) * 10.0, 0.0), v)
		total += v
	var below_ok := true
	var before: int = w.gems_merged
	var n_before: int = w.xp_gems
	w.xp_gems -= 100  # pretend we are under the threshold: nothing may merge
	below_ok = w._merge_offscreen_gems() == 0
	w.xp_gems += 100
	var done: int = w._merge_offscreen_gems()
	var want: int = w.GEM_MERGE_BASE + (n_before - w.GEM_MERGE_MIN_COUNT) / w.GEM_MERGE_EXCESS_DIV
	var sum := 0
	for p in w.pickups:
		if p.kind == "xp":
			sum += p.value
	var onscreen_ok: bool = on_screen.all(func(g): return is_instance_valid(g) and g in w.pickups and g.value == 2)
	var count_ok: bool = w.xp_gems == n_before - done and done > 0 and done <= want
	var ok: bool = below_ok and onscreen_ok and count_ok and sum == total and w.gems_merged == before + done
	_report("GEM MERGE", ok, "below threshold idle=%s, onscreen untouched=%s, merged %d (budget %d), gem count ok=%s, XP %d (want %d)" % [below_ok, onscreen_ok, done, want, count_ok, sum, total])

## Hoarder Goblin: spawns near a 40+ gem offscreen cluster (max 2, 45 s cooldown), collects gems into
## its sack, the Magnet can't reach them, and its death returns exactly that XP (also when the
## cap leaves no room for gems).
func _check_goblin(w) -> void:
	for p in w.pickups.duplicate():
		if p.kind == "xp":
			w.pickups.erase(p)
			p.queue_free()
			w.xp_gems -= 1
	for e in w.enemies:
		if e.is_goblin:
			e.dead = true
	var far: Vector2 = w.player.position + Vector2(5000, 0)
	var cs: float = GameData.GOBLIN_CLUSTER_CELL
	far = Vector2(floorf(far.x / cs) + 0.5, floorf(far.y / cs) + 0.5) * cs  # centre of a cluster cell: the gems can't straddle two
	var total := 0
	for i in 45:
		var v: int = 1 + i % 4
		w.spawn_pickup("xp", far + Vector2.from_angle(i) * (20.0 + i * 4.0), v)
		total += v
	w.goblin_cd = 0.0
	w.goblin_check_t = 0.0
	w._update_goblin_spawner(0.0)
	var goblins: Array = w.enemies.filter(func(e): return e.is_goblin and not e.dead)
	var spawned: bool = goblins.size() == 1 and not w.is_on_screen(goblins[0].position, 0.0) and absf(w.goblin_cd - GameData.GOBLIN_COOLDOWN) < 0.01
	w.goblin_check_t = 0.0
	w._update_goblin_spawner(0.0)  # cooldown: no second one
	var cooled: bool = w.enemies.filter(func(e): return e.is_goblin and not e.dead).size() == 1
	var g = goblins[0] if not goblins.is_empty() else null
	if g == null:
		_report("GOBLIN", false, "no goblin spawned near the 45-gem cluster")
		return
	g.position = far
	for k in 6:
		w._goblin_scan(g)
	w.magnet_all()
	var in_list := 0
	for p in w.pickups:
		if p.kind == "xp":
			in_list += p.value
	var collected: bool = g.sack_count > 0 and g.sack_xp + in_list == total and w.xp_gems == 45 - g.sack_count
	var held: int = g.sack_xp
	var held_n: int = g.sack_count
	# Kill it: every XP point of the sack comes back as gems.
	g.take_damage(1.0e9, Vector2.ZERO, false)
	var back := 0
	for p in w.pickups:
		if p.kind == "xp":
			back += p.value
	var burst_ok: bool = back == total and held > 0
	# Cap case: no room under the cap folds the XP into an existing gem instead.
	var n_before: int = w.xp_gems
	var saved_gems: int = w.xp_gems
	w.xp_gems = w.MAX_XP_GEMS  # pretend the floor is full
	w.deposit_xp(far, 77, 100)
	var folded := 0
	for p in w.pickups:
		if p.kind == "xp":
			folded += p.value
	w.xp_gems = saved_gems
	var cap_ok: bool = folded == total + 77 and w.pickups.filter(func(p): return p.kind == "xp").size() == n_before
	_report("GOBLIN", spawned and cooled and collected and burst_ok and cap_ok, "spawned offscreen near cluster=%s, cooldown holds=%s, sack %d XP / %d gems and magnet-proof=%s, death returns %d of %d XP=%s, full-cap fold=%s" % [spawned, cooled, held, held_n, collected, back, total, burst_ok, cap_ok])


## Vixen's Gambit (hero trait): about 15% of volleys are fox shots (3x damage, pierce everything) and
## each one makes the next shot come at once; only the hero's own starter weapon has the trait.
func _check_hero_trait(w) -> void:
	var p = w.player
	var saved_traits: Array = p.hero_traits
	var saved_hero: Dictionary = p.hero
	p.hero_traits = ["vx_gambit"]
	p.hero = {"weapon": "pistol"}
	var pw = load("res://scripts/run/weapons/pistol.gd").new()
	pw.setup(p, w, "pistol")
	var dummy := Node2D.new()
	dummy.position = p.position + Vector2(300, 0)
	var n := 1000
	var big := 0
	var wait_ok := true
	for i in n:
		var before: int = pw.fox_shots
		pw.free_next = false
		pw._volley(dummy)
		if pw.fox_shots > before:
			big += 1
			wait_ok = wait_ok and pw.free_next and absf(pw.interval() - GameData.FOX_SHOT_FREE_WAIT) < 0.0001
	var rate := float(big) / n
	var has_ok: bool = pw.has("vx_gambit")
	p.hero = {"weapon": "smg"}  # another hero's gun: no trait
	var other_ok: bool = not pw.has("vx_gambit")
	p.hero = {"weapon": "pistol"}
	p.hero_traits = ["vx_gambit", "vx_dash", "vx_kindle"]
	# Foxfire Dash: a dodge arms the damage boost for the next shots
	var base_dmg: float = pw.dmg()
	pw.on_dodge(Vector2.RIGHT)
	var trail := 0
	for z in w.projectile_layer.get_children():  # the trail's zones belong to this test weapon: remove them
		if "weapon" in z and z.weapon == pw:
			trail += 1 if "tick_t" in z else 0  # (zones only: the volleys' bullets are removed too)
			z.free()
	var dash_ok: bool = trail == GameData.DASH_TRAIL_PIECES and pw.dash_shots == GameData.DASH_BOOST_SHOTS and absf(pw.dmg() / base_dmg - GameData.DASH_BOOST_DAMAGE) < 0.01
	pw.dash_shots = 0
	# Kindling: a burning enemy dying releases a spirit, a plain one does not
	var plain = w.spawn_enemy("slime", p.position + Vector2(900, 0), false)
	var burning = w.spawn_enemy("slime", p.position + Vector2(960, 0), false)
	var victim = w.spawn_enemy("slime", p.position + Vector2(1000, 0), false)
	w._rebuild_grid()  # (the new enemies must be in the search grid)
	var prev_src = w.dmg_source
	w.dmg_source = pw
	pw.kindle_cd = 0.0
	plain.take_damage(1.0e9, Vector2.ZERO, false)
	var none_for_plain: bool = pw.kindle_spirits == 0
	burning.apply_dot(5.0, 3.0, "burn")
	burning.take_damage(1.0e9, Vector2.ZERO, false)
	var spirit_ok: bool = pw.kindle_spirits == 1 and none_for_plain
	w.dmg_source = prev_src
	victim.take_damage(1.0e9, Vector2.ZERO, false)
	for q in w.projectile_layer.get_children():  # the spirit it released: remove it with this test weapon
		if "weapon" in q and q.weapon == pw:
			q.free()
	# Nine Tails: every 9th shot releases a burst of spirits
	p.hero_traits = ["vx_gambit", "vx_dash", "vx_kindle", "vx_tails"]
	var target = w.spawn_enemy("slime", p.position + Vector2(300, 0), false)
	w._rebuild_grid()
	pw.shots = 0
	pw.tail_bursts = 0
	for i in 18:
		pw.fire()
	var tails_ok: bool = pw.tail_bursts == 2
	target.dead = true
	for q in w.projectile_layer.get_children():
		if "weapon" in q and q.weapon == pw:
			q.free()
	p.hero = {"weapon": "smg"}
	var gated: bool = not pw.has("vx_dash") and not pw.has("vx_kindle")
	p.hero = saved_hero
	p.hero_traits = saved_traits
	pw.free()
	dummy.free()
	var ok: bool = has_ok and other_ok and wait_ok and rate > 0.10 and rate < 0.20 and dash_ok and spirit_ok and tails_ok and gated
	_report("HERO TRAIT", ok, "Gambit fox-shot rate %.1f%% (want ~15%%), next shot free=%s, only on the hero's own weapon=%s, Foxfire Dash boost=%s, Kindling spirit only for a burning kill=%s, Nine Tails bursts in 18 shots=%s, other hero's gun gated=%s" % [rate * 100.0, wait_ok, has_ok and other_ok, dash_ok, spirit_ok, tails_ok, gated])


## Hero trait unlocks: challenges are lifetime counters on the hero; a trait unlocks once, when its
## counter reaches the goal, and the weapon trait is unlocked from the start.
func _check_hero_unlock() -> void:
	var saved_stats: Dictionary = Meta.hero_stats.duplicate(true)
	var saved_unlocked: Dictionary = Meta.hero_traits_unlocked.duplicate(true)
	Meta.hero_stats.erase("vixen")
	Meta.hero_traits_unlocked.erase("vixen")
	var start_ok: bool = Meta.hero_trait_unlocked("vixen", "vx_gambit") and not Meta.hero_trait_unlocked("vixen", "vx_dash") 		and not Meta.hero_trait_unlocked("vixen", "vx_kindle") and not Meta.hero_trait_unlocked("vixen", "vx_tails")
	Meta.hero_stats["vixen"] = {"burned": 499, "guards_killed": 24, "wins": 0}
	var none_early: bool = Meta._check_hero_unlocks("vixen").is_empty()
	Meta.hero_stats["vixen"] = {"burned": 520, "guards_killed": 24, "wins": 0}
	var first: Array = Meta._check_hero_unlocks("vixen")
	var dash_ok: bool = first.size() == 1 and first[0]["trait"] == "vx_dash" and Meta.hero_trait_unlocked("vixen", "vx_dash")
	var once: bool = Meta._check_hero_unlocks("vixen").is_empty()  # already unlocked: nothing new
	Meta.hero_stats["vixen"] = {"burned": 520, "guards_killed": 30, "wins": 1}
	var rest: Array = Meta._check_hero_unlocks("vixen")
	var rest_ok: bool = rest.size() == 2 and Meta.hero_trait_unlocked("vixen", "vx_kindle") and Meta.hero_trait_unlocked("vixen", "vx_tails")
	var pr: Array = Meta.challenge_progress("vx_burn_500")
	var prog_ok: bool = pr[0] == 500 and pr[1] == 500  # capped at the goal
	Meta.hero_stats = saved_stats
	Meta.hero_traits_unlocked = saved_unlocked
	_report("HERO UNLOCK", start_ok and none_early and dash_ok and once and rest_ok and prog_ok, "weapon trait free, others locked=%s, nothing at 499=%s, unlocks at 500=%s, only once=%s, kills/wins unlock the others=%s, progress capped=%s" % [start_ok, none_early, dash_ok, once, rest_ok, prog_ok])


## A save written before the Parley server was renamed (haven_hall -> mrl_fanclub) keeps its read marks and
## posted messages under the new ids.
func _check_parley_rename() -> void:
	var raw := {"read": {"haven_hall/general": 5, "mrl_fanclub/general": 3, "other/x": 2},
		"flags": {}, "posted": [["haven_hall/patch_notes", {"author": "a", "text": "t"}], ["dm/abby", {"author": "b", "text": "u"}]]}
	var out: Dictionary = Meta._clean_pc(raw)
	var read_ok: bool = out["read"].get("mrl_fanclub/general", 0) == 5 and not out["read"].has("haven_hall/general") and out["read"].get("other/x", 0) == 2
	var posted_ok: bool = out["posted"].size() == 2 and out["posted"][0][0] == "mrl_fanclub/patch_notes" and out["posted"][1][0] == "dm/abby"
	var data_ok: bool = Parley_ids_ok()
	_report("PARLEY RENAME", read_ok and posted_ok and data_ok, "old read marks moved (and the larger kept)=%s, old posted messages moved=%s, server id in the data files=%s" % [read_ok, posted_ok, data_ok])


func Parley_ids_ok() -> bool:
	var store = load("res://scripts/ui/pc/parley/parley_store.gd").get_store()
	return store.threads.has("mrl_fanclub/general") and not store.threads.has("haven_hall/general")


func _report(tag: String, ok: bool, detail: String) -> void:
	print("%s: %s%s" % [tag, detail, "" if ok else "  FAIL"])


## Consumables (all inside the save sandbox).
func _check_workshop() -> void:
	# Consumables are bought one at a time in the Royal Parlor shop, for crystals only.
	Meta.crystals = 100
	Meta.stock = {}
	var shop = preload("res://scripts/ui/pc/parlor/parlor_consumables.gd").new()
	get_tree().root.add_child(shop)
	await get_tree().process_frame
	var buy_r: Button = shop.find_child("Buy_reroll", true, false)
	var buy_e: Button = shop.find_child("Buy_echo", true, false)
	var shop_ok: bool = buy_r != null and buy_e != null and not buy_e.disabled
	if buy_r != null:
		buy_r.pressed.emit()
		await get_tree().process_frame
		shop.find_child("Confirm", true, false).pressed.emit()
	var reroll_price := int(GameData.CONSUMABLES["reroll"]["price"])
	var echo_price := int(GameData.CONSUMABLES["echo"]["price"])
	var bought_one: bool = Meta.consumable_count("reroll") == 1 and Meta.crystals == 100 - reroll_price
	shop.queue_free()
	# Buy popup: Buy opens it; +/-, +10/-10 and typing set the amount (clamped to what the crystals
	# pay for); its Buy button makes the purchase, Cancel doesn't
	Meta.crystals = 1000
	Meta.stock = {}
	shop = preload("res://scripts/ui/pc/parlor/parlor_consumables.gd").new()
	get_tree().root.add_child(shop)
	await get_tree().process_frame
	shop.find_child("Buy_echo", true, false).pressed.emit()
	await get_tree().process_frame
	var amt_e: LineEdit = shop.find_child("Amount", true, false)
	var amount_ok: bool = amt_e != null and Meta.consumable_count("echo") == 0 and Meta.crystals == 1000  # opening buys nothing
	var pb := func(n: String) -> Button: return shop.find_child(n, true, false)
	amount_ok = amount_ok and pb.call("Minus").disabled and pb.call("Minus10").disabled
	pb.call("Plus10").pressed.emit()
	amount_ok = amount_ok and amt_e.text == "11"
	pb.call("Minus").pressed.emit()
	amount_ok = amount_ok and amt_e.text == "10"
	pb.call("Minus10").pressed.emit()
	amount_ok = amount_ok and amt_e.text == "1"
	amt_e.text = "99"
	amt_e.text_changed.emit("99")
	var most_e: int = 1000 / echo_price
	amount_ok = amount_ok and amt_e.text == str(most_e) and pb.call("Plus").disabled  # clamped to the 1,000 crystals
	pb.call("Cancel").pressed.emit()
	await get_tree().process_frame
	amount_ok = amount_ok and shop.find_child("Amount", true, false) == null and Meta.consumable_count("echo") == 0
	shop.find_child("Buy_echo", true, false).pressed.emit()
	await get_tree().process_frame
	amt_e = shop.find_child("Amount", true, false)
	amt_e.text = "5"
	amt_e.text_changed.emit("5")
	pb.call("Confirm").pressed.emit()
	await get_tree().process_frame
	amount_ok = amount_ok and Meta.consumable_count("echo") == 5 and Meta.crystals == 1000 - 5 * echo_price and shop.find_child("Amount", true, false) == null
	shop.queue_free()
	Meta.stock = {}
	Meta.crystals = echo_price - 1
	var poor_refused := not Meta.buy_consumable("echo") and Meta.consumable_count("echo") == 0 and Meta.crystals == echo_price - 1
	Meta.crystals = echo_price * 2
	var two_ok := Meta.buy_consumable("echo") and Meta.buy_consumable("echo") and Meta.consumable_count("echo") == 2 and Meta.crystals == 0
	Meta.crystals = 100000
	Meta.stock["banish"] = GameData.CONSUMABLE_MAX_STOCK
	var max_refused := not Meta.buy_consumable("banish") and Meta.crystals == 100000
	_report("SHOP CONSUMABLES", shop_ok and bought_one and amount_ok and poor_refused and two_ok and max_refused,
		"shop buttons=%s, Buy Reroll -> 1 owned, -%d crystals=%s, buy popup amount=%s, unaffordable refused=%s, bought 2 Echo=%s, past %d refused=%s" % [shop_ok, reroll_price, bought_one, amount_ok, poor_refused, two_ok, GameData.CONSUMABLE_MAX_STOCK, max_refused])

	# --- The pre-run screen lists every consumable with how many you own ---------------------
	Meta.stock = {"reroll": 3, "banish": 3, "echo": 2}
	main.show_run_setup()
	await get_tree().process_frame
	var rs = main.current
	var tool_texts: Array = rs.tools_row.find_children("*", "Label", true, false).map(func(l): return l.text)
	_report("RUN TOOLS", rs.tools_row.get_child_count() == GameData.CONSUMABLE_ORDER.size() and "Bringing 2 of 2  (max 2)" in tool_texts and "Bringing 3 of 3  (max 3)" in tool_texts, str(tool_texts))
	# A big stock only brings the per-run limit in (4 Reroll, 3 Banish, 2 Echo)
	Meta.stock = {"reroll": 30, "banish": 30, "echo": 30}
	var cap_ok: bool = Meta.consumable_brought("reroll") == 4 and Meta.consumable_brought("banish") == 3 and Meta.consumable_brought("echo") == 2
	var cap_label_ok := false
	main.show_run_setup()
	await get_tree().process_frame
	cap_label_ok = "Bringing 4 of 30  (max 4)" in main.current.tools_row.find_children("*", "Label", true, false).map(func(l): return l.text)
	_report("RUN CONSUMABLE LIMIT", cap_ok and cap_label_ok, "brought=%s label=%s" % [cap_ok, cap_label_ok])
	Meta.stock = {"reroll": 3, "banish": 3, "echo": 2}
	main.show_run_setup()
	await get_tree().process_frame

	# --- In a run: Reroll, Banish and Echo on a level-up offer, then the Event Chest --------
	main.start_run()
	for i in 5:
		await get_tree().process_frame
	var w = main.current
	var packed_ok: bool = w.consumable_left("reroll") == 3 and w.consumable_left("banish") == 3 and w.consumable_left("echo") == 2
	# Debug tuning (F12 > Tuning): a type's base HP and spawn weight; the Health tab holds the health curves
	main.open_debug_menu()
	await get_tree().process_frame
	var tune_ok: bool = main.debug_menu.find_child("Tuning", true, false) != null and main.debug_menu.find_child("Health", true, false) != null
	var tune_id: String = w.stage["enemies"][0]
	w.debug_enemy_hp[tune_id] = 500.0
	var tune_e = w.spawn_enemy(tune_id, w.player.position + Vector2(900, 0), false, 1.0)
	tune_ok = tune_ok and is_equal_approx(tune_e.max_hp, 500.0)
	tune_e.queue_free()
	w.enemies.erase(tune_e)
	for other in w.stage["enemies"]:
		w.debug_enemy_weight[other] = 1.0 if other == tune_id else 0.0
	var tune_picks := 0
	for i in 40:
		if w._pick_type() == tune_id:
			tune_picks += 1
	tune_ok = tune_ok and tune_picks == 40
	# Spawn rate multiplier (F12 > Tuning): scales the steady spawn rate (the pack mechanics are in camp_test _packs)
	var rate1: float = w.spawn_rate()
	w.debug_rate_mult = 2.0
	var dens_ok: bool = is_equal_approx(w.spawn_rate(), rate1 * 2.0)
	w.debug_rate_mult = 1.0
	_report("DEBUG SPAWNING", dens_ok, "the rate multiplier doubles the spawn rate (%s)" % dens_ok)
	w.debug_enemy_hp.clear()
	w.debug_enemy_weight.clear()
	main.close_debug_menu()
	_report("DEBUG TUNING", tune_ok, "tabs built, base HP override, weight 0 for the other types (%d/40 picks)" % tune_picks)
	# Health curves (hp_curve.gd): smooth, hits its points, feeds _hp_mult / mod_hp_mult, and survives a save
	var HpC = preload("res://scripts/run/hp_curve.gd")
	var n0: Array = HpC.normal.duplicate()
	var m0: Array = HpC.modified.duplicate()
	var curve_ok: bool = is_equal_approx(HpC.value(HpC.normal, 120.0), float(HpC.normal[2])) and is_equal_approx(HpC.value(HpC.normal, 5000.0), float(HpC.normal[10]))
	var prev := -1.0
	var steady := true
	for sec in range(0, 601, 5):  # a rising set of points gives a rising curve with no dips or overshoot
		var cv: float = HpC.value(HpC.DEFAULT_NORMAL, float(sec))
		steady = steady and cv >= prev - 0.0001 and cv <= 3.0001
		prev = cv
	curve_ok = curve_ok and steady and is_equal_approx(HpC.value(HpC.DEFAULT_NORMAL, 600.0), 3.0)
	var hp_base: float = w._hp_mult(30.0)
	HpC.normal = HpC.normal.map(func(x): return float(x) * 2.0)  # (every point, so the smooth curve scales exactly)
	curve_ok = curve_ok and is_equal_approx(w._hp_mult(30.0), hp_base * 2.0)
	var elite_hp0: float = w.spawn_enemy(w.stage["enemies"][0], w.player.position + Vector2(0, 7000), true, 1.0).max_hp
	HpC.modified = HpC.modified.map(func(x): return float(x) * 2.0)
	var elite2 = w.spawn_enemy(w.stage["enemies"][0], w.player.position + Vector2(0, 7000), true, 1.0)
	curve_ok = curve_ok and is_equal_approx(elite2.max_hp, elite_hp0 * 2.0)
	HpC.path_override = "user://hp_curve_test.json"
	var saved_n: Array = HpC.normal.duplicate()
	curve_ok = curve_ok and HpC.save()
	HpC.normal = []
	HpC.modified = []
	HpC.reload()
	var round_trip: bool = HpC.normal.size() == HpC.MINUTES
	for i in HpC.MINUTES:
		round_trip = round_trip and absf(float(HpC.normal[i]) - float(saved_n[i])) < 0.011
	curve_ok = curve_ok and round_trip
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://hp_curve_test.json"))
	HpC.path_override = ""
	HpC.normal = n0
	HpC.modified = m0
	_report("HEALTH CURVE", curve_ok, "points hit, rising and smooth, feeds _hp_mult and elites, saves and reloads")
	w.request_level_up()
	await get_tree().process_frame
	# Reroll through its R shortcut: the cards change and one Reroll Token is used up for good.
	var sig_before: String = w._offer_sig(w.offer)
	var key_r := InputEventKey.new()
	key_r.keycode = KEY_R
	key_r.pressed = true
	w.hud._unhandled_input(key_r)
	await get_tree().process_frame
	var reroll_ok: bool = w._offer_sig(w.offer) != sig_before and Meta.consumable_count("reroll") == 2
	# Banish (Shift+N) a generic trait card: it never appears again this run.
	var bi := -1
	for i in w.offer.size():
		if w.offer[i]["kind"] == "generic":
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
	var banish_ok: bool = w.player.banished.has(banned_key) and w.offer.size() == size_before and w.offer[bi].get("banished", false) and reappeared == 0 \
		and not banned_key in w.offer.filter(func(o): return not o.get("banished", false)).map(func(o): return w.player.option_key(o)) and Meta.consumable_count("banish") == 2
	# Banish refuses what the game requires, and Echo refuses what can't be applied twice.
	var refuse_ok: bool = not w.player.banish_check({"kind": "trait", "id": w.player.weapons.keys()[0], "tier": 0})[0] \
		and not w.player.banish_check({"kind": "weapon", "id": w.player.weapons.keys()[0], "level": 2})[0] \
		and not w.player.echo_check({"kind": "trait", "id": w.player.weapons.keys()[0], "tier": 0})[0] \
		and not w.player.echo_check({"kind": "weapon", "id": "rapier", "level": 1})[0] \
		and not w.player.echo_check({"kind": "weapon", "id": w.player.weapons.keys()[0], "level": GameData.WEAPON_MAX_LEVEL})[0] \
		and w.player.echo_check({"kind": "weapon", "id": w.player.weapons.keys()[0], "level": 2})[0]  # (levels are all stats now: 2 -> 3 is fine; the cap isn't)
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
	var echo_ok: bool = int(w.player.generic_taken.get(gid, 0)) == taken_before + 2 and w.consumable_left("echo") == 1 and w.hud.mode != "level"
	# Echo on a weapon level: two levels (4 -> 5, no trait fork in between).
	w.request_level_up()
	await get_tree().process_frame
	var ewid: String = w.player.weapons.keys()[0]
	w.player.weapons[ewid].level = 3
	w.offer[0] = {"kind": "weapon", "id": ewid, "level": 4}
	w.hud.show_level_up(w.offer, true)
	await get_tree().process_frame
	w.hud._unhandled_input(key_e)
	await get_tree().process_frame
	var echo_p_ok: bool = int(w.player.weapons[ewid].level) == 5 and w.consumable_left("echo") == 0
	# Event Chest: Banish is refused (feedback item 48); the trait stays and no Seal is spent.
	w.open_event_chest()
	await get_tree().process_frame
	var ev_first: String = w.pending_rewards[0]["trait"]["id"] if not w.pending_rewards.is_empty() else ""
	var ev_banished: bool = w.banish_reward()
	await get_tree().process_frame
	var ev_now: String = w.pending_rewards[0]["trait"]["id"] if not w.pending_rewards.is_empty() else ""
	var ev_ok: bool = ev_first != "" and not ev_banished and ev_now == ev_first and not w.player.banished.has("event:" + ev_first) \
		and not w.reward_banish_check()[0]
	w.claim_event_reward()
	await get_tree().process_frame
	var used: Dictionary = w.consumables_used.duplicate()
	w.abandon_run()
	await get_tree().process_frame
	# Uses come out of what you own (spent Echo Charms leave no entry), and it's saved at once.
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Meta.save_path)).get("stock", {})
	var return_ok: bool = Meta.stock == {"reroll": 2, "banish": 2} and used == {"reroll": 1, "banish": 1, "echo": 2} 		and int(saved.get("reroll", 0)) == 2 and int(saved.get("banish", 0)) == 2 and not saved.has("echo")
	var end_texts: Array = w.hud.modal.find_children("*", "Label", true, false).map(func(l): return l.text) if w.hud.modal != null else []
	var no_ws_line: bool = not end_texts.any(func(t): return t.begins_with("Workshop:"))
	_report("CONSUMABLES", packed_ok and reroll_ok and banish_ok and refuse_ok and echo_ok and echo_p_ok and ev_ok and return_ok,
		"started full=%s reroll=%s banish=%s (%s, reappeared %d) refusals=%s echo generic=%s echo weapon=%s event chest=%s used=%s owned after=%s" % [packed_ok, reroll_ok, banish_ok, banned_key, reappeared, refuse_ok, echo_ok, echo_p_ok, ev_ok, str(used), str(Meta.stock)])
	_report("RUN END", no_ws_line and not w.hud.modal == null, "results screen shown, no Workshop line=%s" % no_ws_line)

	# --- Save and reload; old saves: tools become stock, hopper crystals come back, levels and
	# Materials are dropped; Reset clears it all ---------------------------------------------
	var before := Meta.stock.duplicate()
	Meta.save_game()
	Meta.load_game()
	var reload_ok: bool = _sorted_str([before]) == _sorted_str([Meta.stock])
	var f := FileAccess.open(Meta.save_path, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var no_keys: bool = not data.has("workshop") and not data.has("base_levels") and not data["tokens"].has("materials")
	data.erase("stock")
	data["tools"] = {"banish": 2}  # old Workshop tool charges: become that many in stock
	data["workshop"] = {"hopper": 300, "converted": 50, "made": 10}
	data["base_levels"] = {"armory": 3}
	data["tokens"]["materials"] = 77
	var wallet_before := int(data["crystals"])
	f = FileAccess.open(Meta.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	Meta.load_game()
	var old_ok: bool = Meta.stock == {"banish": 2} and Meta.crystals == wallet_before + 300 and Meta.currency("materials") == 0
	Meta.save_game()
	var resaved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Meta.save_path))
	var cleaned: bool = not resaved.has("workshop") and not resaved.has("base_levels") and not resaved.has("tools") and not resaved["tokens"].has("materials")
	Meta.stock = {"reroll": 1}
	Meta.reset()
	var reset_ok: bool = Meta.stock.is_empty()
	_report("CONSUMABLE SAVE", reload_ok and no_keys and old_ok and cleaned and reset_ok, "reload same=%s, no hopper/levels/Materials saved=%s, old save (tools -> stock, +300 hopper crystals, Materials dropped)=%s, cleaned on save=%s, reset clears=%s" % [reload_ok, no_keys, old_ok, cleaned, reset_ok])
	main.show_menu()
	await get_tree().process_frame
	await _check_equipment_save()


## Equipment in save.json: items with their rolled values, what is worn, locks, the next uid
## and the Ingots survive a reload; unknown affix / unique ids are dropped; older saves load
## with no equipment; Reset clears it all. Also the F12 debug buttons.
func _check_equipment_save() -> void:
	Meta.reset()
	main.open_debug_menu()
	await get_tree().process_frame
	var dm = main.debug_menu
	var added_rnd: int = dm.add_random_items(10)
	var added_ssr: int = dm.add_ssr_each_slot()
	var ing_before := [Meta.currency("silver_ingot"), Meta.currency("gold_ingot")]
	dm.add_ssr_each_slot()
	Meta.add_currency("silver_ingot", 10)
	dm._change("gold_ingot", 10)
	var ingots_ok: bool = Meta.currency("silver_ingot") == ing_before[0] + 10 and Meta.currency("gold_ingot") == ing_before[1] + 10
	var ssr_ok: bool = Meta.gear.slice(10, 16).all(func(i): return int(i["rarity"]) == 2) and Meta.gear.slice(10, 16).map(func(i): return i["slot"]) == GameData.EQUIP_SLOTS
	main.close_debug_menu()
	await get_tree().process_frame
	var debug_ok: bool = added_rnd == 10 and added_ssr == 6 and ssr_ok and ingots_ok
	# Wear a few, lock one, then reload
	Meta.equip_item(int(Meta.gear[10]["uid"]))
	Meta.equip_item(int(Meta.gear[15]["uid"]))
	Meta.set_item_locked(int(Meta.gear[3]["uid"]), true)
	var before := [JSON.stringify(Meta.gear), Meta.equipped.duplicate(), Meta.next_item_uid, Meta.currency("silver_ingot"), Meta.currency("gold_ingot")]
	Meta.load_game()
	var after := [JSON.stringify(Meta.gear), Meta.equipped.duplicate(), Meta.next_item_uid, Meta.currency("silver_ingot"), Meta.currency("gold_ingot")]
	var reload_ok: bool = _sorted_str(before) == _sorted_str(after) and bool(Meta.gear[3]["locked"])
	# Unknown ids in the file are dropped (the item itself stays)
	var f := FileAccess.open(Meta.save_path, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	data["gear"][0]["affixes"]["no_such_affix"] = 0.5
	data["gear"][15]["unique"] = "no_such_unique"
	data["gear"].append({"uid": 999, "slot": "cape", "rarity": 1, "affixes": {}, "unique": ""})
	data["equipped"]["cape"] = 999
	f = FileAccess.open(Meta.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	Meta.load_game()
	var dropped_ok: bool = not Meta.gear[0]["affixes"].has("no_such_affix") and Meta.gear[15]["unique"] == "" and Meta.find_item(999).is_empty() and not Meta.equipped.has("cape") and Meta.gear.size() == 22
	# An older save: no equipment fields at all (and the old per-hero "equipment" / "items")
	data.erase("gear")
	data.erase("equipped")
	data.erase("next_item_uid")
	data["equipment"] = {"vixen": {"helmet": "test_helmet"}}
	data["items"] = {"test_helmet": 3}
	f = FileAccess.open(Meta.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	Meta.load_game()
	var old_ok: bool = Meta.gear.is_empty() and Meta.equipped.is_empty() and Meta.next_item_uid == 1 and Meta.get_equipment_mods().is_empty()
	Meta.add_item(GameData.roll_equipment("boots", 1))
	Meta.equipped["boots"] = 1
	Meta.reset()
	# A fresh save has no currency at all (and isn't owed the old saves' ingot gift)
	var reset_ok: bool = Meta.gear.is_empty() and Meta.equipped.is_empty() and Meta.next_item_uid == 1 and Meta.currency("silver_ingot") == 0 and Meta.currency("gold_ingot") == 0 \
		and Meta.crystals == 0 and "ingots" in Meta.grants
	_report("EQUIP SAVE", debug_ok and reload_ok and dropped_ok and old_ok and reset_ok, "debug +%d random, +%d SSR (one per slot %s), +10 Ingots %s; reload same %s; unknown ids dropped %s; old save empty %s; reset clears %s" % [added_rnd, added_ssr, ssr_ok, ingots_ok, reload_ok, dropped_ok, old_ok, reset_ok])


func _drive_menus() -> void:
	Engine.time_scale = 1.0
	phase = "done"
	main.show_pc("desktop")
	await get_tree().process_frame
	print("WALLET after run: %s" % str(GameData.CURRENCY_ORDER.map(func(c): return "%s=%d" % [c, Meta.currency(c)])))
	# Summon x1 and x10 on every banner through Meta, funding each one first.
	for cat in GameData.banner_categories():
		for bid in GameData.BANNER_ORDER[cat]:
			var b: Dictionary = GameData.BANNERS[bid]
			Meta.add_currency(b["currency"], int(b["cost"]) * 11)
			var meter_before := Meta.starlight_value(cat)
			Meta.pull(bid, 10)
			Meta.pull(bid, 1)
			print("BANNER %s: wallet %s=%d, starlight %s %d -> %d, items %d" % [bid, b["currency"], Meta.currency(b["currency"]), cat, meter_before, Meta.starlight_value(cat), Meta.gear.size()])
			await get_tree().process_frame
	print("GACHA: heroes=%s relics=%s" % [str(Meta.heroes), str(Meta.relics)])
	# Starlight: a full meter opens exactly one free, non-maxed SSR; a maxed category can't open.
	if not GameData.RELICS_ENABLED:  # relics off: their banners refuse, and they give no bonuses
		Meta.relics["hourglass"] = 5
		Meta.add_currency("crystals", 1000)
		var tabs_ok: bool = not GameData.banner_categories().has("relic")
		var refused: bool = Meta.pull("relic_common", 1).is_empty() and not Meta.can_open_starlight("relic")
		var no_mods: bool = Meta.get_relic_mods().is_empty()
		var no_keys: bool = GameData.ELITE_TOKENS.filter(GameData.drops_currency) == ["silver_sigil", "silver_ingot"] and not GameData.drops_currency("gold_key") and GameData.drops_currency("gold_ingot")
		print("RELICS OFF: no relic tab %s, relic summons refused %s, no relic bonuses %s, no Key drops %s%s" % [tabs_ok, refused, no_mods, no_keys, "" if tabs_ok and refused and no_mods and no_keys else "  FAIL"])
		Meta.relics.erase("hourglass")
	for cat in (["hero", "relic"] if GameData.RELICS_ENABLED else ["hero"]):
		Meta.starlight[cat] = GameData.STARLIGHT_MAX
		var store: Dictionary = Meta.heroes if cat == "hero" else Meta.relics
		var before_copies := store.duplicate()
		Meta.open_starlight(cat)
		var got := ""
		for id in store:
			if int(store[id]) != int(before_copies.get(id, 0)):
				got = id
		var defs: Dictionary = GameData.HEROES if cat == "hero" else GameData.RELICS
		print("STARLIGHT %s: got %s (rarity %d, %d/%d copies), meter now %d" % [cat, got, defs[got]["rarity"] if got != "" else -1, int(store.get(got, 0)), GameData.max_copies(cat), Meta.starlight_value(cat)])
		for id in defs:  # max out every SSR, refill: opening must be refused
			if defs[id]["rarity"] == 2:
				store[id] = GameData.max_copies(cat)
		Meta.starlight[cat] = GameData.STARLIGHT_MAX
		var refused := Meta.open_starlight(cat).is_empty()
		print("STARLIGHT %s all SSR maxed: can_open=%s refused=%s meter kept=%d" % [cat, Meta.can_open_starlight(cat), refused, Meta.starlight_value(cat)])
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
		var rates: Array = GameData.BANNERS[bid]["rates"]
		var rates_ok: bool = guaranteed == 2000
		for k in 3:  # within 2 points of the listed rate (the 10x guarantee lifts SR / SSR a little)
			rates_ok = rates_ok and absf(counts[k] / 20000.0 - float(rates[k])) < 0.02
		print("RATES %s over 20000 (in 10x): R=%.1f%% SR=%.1f%% SSR=%.1f%% (listed %d/%d/%d)  guarantee met %d/2000%s" % [bid, counts[0] / 200.0, counts[1] / 200.0, counts[2] / 200.0, roundi(rates[0] * 100), roundi(rates[1] * 100), roundi(rates[2] * 100), guaranteed, "" if rates_ok else "  FAIL"])
	await _check_equipment_banners()
	await get_tree().create_timer(0.5).timeout
	print("RECORD %s: %s" % [Meta.selected_hero, str(Meta.get_hero_record(Meta.selected_hero))])
	for wid in Meta.weapon_stats:
		print("WEAPON RECORD %s: %s" % [wid, str(Meta.get_weapon_record(wid))])
	# Haven, Barracks and the old summon screen are gone: heroes are chosen on the run setup
	# screen, summons are the PC Royal Parlor's
	var no_haven: bool = not main.has_method("show_town") and not main.has_method("show_gacha") and not main.has_method("show_barracks") \
		and not ResourceLoader.exists("res://scripts/ui/town_screen.gd") and not ResourceLoader.exists("res://scripts/ui/gacha_screen.gd") \
		and not ResourceLoader.exists("res://scripts/ui/barracks_screen.gd")
	print("HAVEN: removed=%s%s" % [no_haven, "" if no_haven else "  FAIL"])
	await _check_equipment_menus()
	main.show_pc("desktop")
	await get_tree().process_frame
	# Run setup: owned heroes are picked right on the screen (arrows cycle, roster strip picks)
	main.show_run_setup()
	await get_tree().process_frame
	var rs = main.current
	var owned_n := 0
	for hid in GameData.hero_ids():
		if Meta.heroes.has(hid):
			owned_n += 1
	var hero_before := Meta.selected_hero
	rs.cycle_hero(1)
	await get_tree().process_frame
	var cycled_ok: bool = owned_n < 2 or Meta.selected_hero != hero_before
	rs.cycle_hero(-1)
	await get_tree().process_frame
	var back_ok: bool = Meta.selected_hero == hero_before and rs.roster_row.get_child_count() == GameData.hero_ids().size()
	rs.show_details()
	await get_tree().process_frame
	var det_ok: bool = rs.details_overlay != null
	var page_ok: bool = rs.details_page == "details" and rs.details_overlay.find_child("Flip", true, false).text == "Records"
	rs.details_overlay.find_child("Flip", true, false).pressed.emit()
	await get_tree().process_frame
	page_ok = page_ok and rs.details_page == "records" and rs.details_overlay.find_child("Flip", true, false).text == "Details"
	rs.browse_details(1)  # browsing keeps the page
	await get_tree().process_frame
	page_ok = page_ok and rs.details_page == "records"
	rs.show_details("", "details")
	await get_tree().process_frame
	page_ok = page_ok and rs.details_page == "details"
	print("RUN SETUP: details/records pages toggle %s%s" % [page_ok, "" if page_ok else "  FAIL"])
	rs.close_details()
	await get_tree().process_frame
	back_ok = back_ok and det_ok and rs.details_overlay == null
	print("RUN SETUP: hero picker cycles %s, returns %s%s" % [cycled_ok, back_ok, "" if cycled_ok and back_ok else "  FAIL"])
	await _check_hero_picker_input(rs)
	_report("STARTUP", startup_ok, "the game opens on the PC disclaimer (then boot)")
	await _check_pc()
	await _check_workshop()
	Meta.end_test_sandbox()
	print("SMOKE TEST DONE (sandbox removed)")
	get_tree().quit()


## Sends a press and release through the viewport, the way a real key or pad button arrives.
func _press(e_down: InputEvent, e_up: InputEvent) -> void:
	get_viewport().push_input(e_down)
	await get_tree().process_frame
	get_viewport().push_input(e_up)
	await get_tree().process_frame


func _key_event(code: Key, down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	return e


func _pad_event(button: JoyButton, down: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	return e


## Run setup hero picker by real input: Right arrow (with Start Run focused), D, the D-pad and RB
## each step the hero; Left/Right on a focused stage button stay stage navigation; a locked
## hero's token opens the details popup on that hero; the popup browses every hero and Choose
## picks an owned one; Start Run is on screen.
func _check_hero_picker_input(rs) -> void:
	for hid in ["vixen", "solenne", "vesper"]:
		Meta.heroes[hid] = maxi(1, int(Meta.heroes.get(hid, 0)))
	Meta.select_hero("vixen")
	main.show_run_setup()
	for i in 3:
		await get_tree().process_frame
	rs = main.current
	var owned: Array = rs._owned_order().filter(func(i): return Meta.heroes.has(i))
	var at := func(): return owned.find(Meta.selected_hero)
	var steps: PackedStringArray = []
	var start_i: int = at.call()
	rs.next_button.grab_focus()
	await get_tree().process_frame
	await _press(_key_event(KEY_RIGHT, true), _key_event(KEY_RIGHT, false))
	steps.append("Right %s" % (at.call() == posmod(start_i + 1, owned.size())))
	await _press(_key_event(KEY_D, true), _key_event(KEY_D, false))
	steps.append("D %s" % (at.call() == posmod(start_i + 2, owned.size())))
	await _press(_pad_event(JOY_BUTTON_DPAD_LEFT, true), _pad_event(JOY_BUTTON_DPAD_LEFT, false))
	steps.append("D-pad %s" % (at.call() == posmod(start_i + 1, owned.size())))
	await _press(_pad_event(JOY_BUTTON_RIGHT_SHOULDER, true), _pad_event(JOY_BUTTON_RIGHT_SHOULDER, false))
	var keys_ok: bool = at.call() == posmod(start_i + 2, owned.size())
	steps.append("RB %s" % keys_ok)
	keys_ok = keys_ok and not steps.has("Right false") and not steps.has("D false") and not steps.has("D-pad false")
	# Left/Right on a stage button: focus moves, the hero doesn't change
	var hero_now: String = Meta.selected_hero
	rs.next_button.pressed.emit()  # Next opens the stage page
	await get_tree().process_frame
	var pages_ok: bool = rs.stage_page.visible and not rs.hero_body.visible and rs.start_button.visible and not rs.next_button.visible
	rs.stage_buttons[GameData.STAGE_ORDER[0]].grab_focus()
	await get_tree().process_frame
	await _press(_key_event(KEY_RIGHT, true), _key_event(KEY_RIGHT, false))
	await _press(_key_event(KEY_A, true), _key_event(KEY_A, false))
	var stage_nav_ok: bool = Meta.selected_hero == hero_now and pages_ok
	await _press(_key_event(KEY_ESCAPE, true), _key_event(KEY_ESCAPE, false))  # Esc backs out to the hero page
	await get_tree().process_frame
	stage_nav_ok = stage_nav_ok and rs.hero_body.visible and not rs.stage_page.visible and rs.next_button.visible and main.current == rs
	# A locked hero's token: the popup on that hero, Choose disabled; browsing reaches an owned
	# one, and Choose makes it the active hero.
	var locked_id := ""
	for hid in rs._owned_order():
		if not Meta.heroes.has(hid):
			locked_id = hid
			break
	var locked_ok := true
	if locked_id != "":
		var tok: Button = rs.roster_row.get_child(rs._owned_order().find(locked_id))
		tok.pressed.emit()
		await get_tree().process_frame
		var ch: Button = rs.details_overlay.find_child("Choose", true, false) if rs.details_overlay != null else null
		locked_ok = rs.details_id == locked_id and ch != null and ch.disabled
	var target := ""
	for hid in owned:
		if hid != Meta.selected_hero:
			target = hid
	rs.show_details(target)
	await get_tree().process_frame
	await _press(_key_event(KEY_D, true), _key_event(KEY_D, false))
	var browsed: bool = rs.details_id != target
	await _press(_key_event(KEY_A, true), _key_event(KEY_A, false))
	browsed = browsed and rs.details_id == target
	var choose: Button = rs.details_overlay.find_child("Choose", true, false)
	choose.pressed.emit()
	await get_tree().process_frame
	var chose_ok: bool = Meta.selected_hero == target and rs.details_overlay != null
	rs.close_details()
	await get_tree().process_frame
	var vp := get_viewport().get_visible_rect()
	var on_screen: bool = vp.encloses(rs.next_button.get_global_rect()) and vp.encloses(rs.tools_row.get_global_rect())
	if DisplayServer.get_name() == "headless":  # the dummy text server makes buttons ~2x too tall: check where they start
		var sb: Rect2 = rs.next_button.get_global_rect()
		var tr: Rect2 = rs.tools_row.get_global_rect()
		on_screen = vp.has_point(sb.position) and sb.end.x <= vp.end.x and vp.has_point(tr.position) and tr.end.x <= vp.end.x
	var ok: bool = keys_ok and stage_nav_ok and locked_ok and browsed and chose_ok and on_screen
	_report("HERO PICKER INPUT", ok, "%s, Next opens the stage page, Left/Right and Esc there=%s, locked token -> popup (Choose off)=%s, popup browses=%s, Choose picks=%s, Next and consumables on screen=%s" % [", ".join(steps), stage_nav_ok, locked_ok, browsed, chose_ok, on_screen])


## PC: disclaimer (unskippable until its prompt) -> boot -> boot log (both skipped) -> Select User -> desktop -> apps and back -> Log Off -> Select User ->
## log in -> Shut Down (quits) ; Select User's Shut Down quits too, its Esc does nothing.
func _check_pc() -> void:
	const PcDisclaimer = preload("res://scripts/ui/pc/pc_disclaimer.gd")
	const PcBoot = preload("res://scripts/ui/pc/pc_boot.gd")
	const PcBootLog = preload("res://scripts/ui/pc/pc_boot_log.gd")
	const PcLogin = preload("res://scripts/ui/pc/pc_login.gd")
	const PcDesktop = preload("res://scripts/ui/pc/pc_desktop.gd")
	const PcApps = preload("res://scripts/ui/pc/pc_apps.gd")
	const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
	var bad: PackedStringArray = []
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	var page_is := func(script) -> bool:
		return main.current.get_script() == main.PcScreen and main.current.page != null and main.current.page.get_script() == script
	var quits := [0]
	main.quit_requested.connect(func(): quits[0] += 1)
	main.show_pc("disclaimer")
	await get_tree().process_frame
	if not page_is.call(PcDisclaimer):
		bad.append("no disclaimer at game start")
	else:
		var disc = main.current.page
		disc.debug_skip = false  # check the export behaviour first
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.pressed = true
		disc._input(key)  # before the prompt: ignored
		await get_tree().process_frame
		if not page_is.call(PcDisclaimer):
			bad.append("disclaimer skipped before its prompt")
		elif disc.prompt_time() < 5.0:
			bad.append("disclaimer types too fast (%.1f s)" % disc.prompt_time())
		else:
			disc._t = disc.prompt_time() + 0.3  # the prompt has started fading in
			disc._process(0.0)
			if disc._text.visible_characters != disc._text.get_total_character_count() or disc._prompt.modulate.a <= 0.0:
				bad.append("disclaimer text/prompt not shown at the end")
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			disc._input(click)  # after the prompt: a mouse click continues
			await get_tree().process_frame
			if page_is.call(PcDisclaimer):
				bad.append("mouse click did not continue past the disclaimer")
	# The disclaimer leads to the bedroom; sitting down at the PC boots it
	if main.current.get_script() != main.Bedroom:
		bad.append("disclaimer did not lead to the bedroom")
	main.pc_booted = false
	main.enter_pc()
	await get_tree().process_frame
	if not page_is.call(PcBoot):
		bad.append("PC did not boot")
	else:
		main.current.page.skip()
		await get_tree().process_frame
	if not page_is.call(PcBootLog):
		bad.append("no boot log after the boot screen")
	else:
		main.current.page.skip()
		await get_tree().process_frame
	if not page_is.call(PcLogin):
		bad.append("no Select User after boot")
	else:
		var login = main.current.page
		if login.cards.size() != SaveSlots.SLOT_COUNT:
			bad.append("%d user cards" % login.cards.size())
		login.select(1)
		login.log_in()  # a new user: asks for a name first
		await get_tree().process_frame
		if login.name_panel == null:
			bad.append("new user: no name box")
		else:
			login.name_edit.text = "   "
			login._update_name_box()
			if not login.name_ok.disabled:
				bad.append("name box accepts a blank name")
			login.close_name_box()  # Cancel: back to the cards
			if login.name_panel != null or SaveSlots.is_logged_in():
				bad.append("name box Cancel")
			login.log_in()
			login.name_edit.text = "  Test \t  Pilot  "
			login.confirm_name()
			await get_tree().process_frame
			if Meta.profile_name != "Test Pilot" or Meta.save_path != Meta.slot_path(1):
				bad.append("name saved as '%s' in %s" % [Meta.profile_name, Meta.save_path])
			if SaveSlots.clean_name("abcdefghijklmnopqrstuvwxyz").length() != SaveSlots.NAME_MAX:
				bad.append("names aren't capped at %d characters" % SaveSlots.NAME_MAX)
			Meta.crystals = 5000  # the new user's fresh save: enough for the Parlor checks below
			_check_user_migration(bad)
	if not page_is.call(PcDesktop) or SaveSlots.active_slot != 1:
		bad.append("login: desktop=%s slot=%d" % [page_is.call(PcDesktop), SaveSlots.active_slot])
	else:
		var desk = main.current.page
		if desk.icons.size() != PcApps.APPS.size():
			bad.append("%d icons" % desk.icons.size())
		# Start > Settings: a window with the volume slider and language buttons; switching the
		# language rebuilds the desktop with the window still open; Esc closes it
		desk.open_settings()
		await get_tree().process_frame
		var lang_before := Loc.language
		var other: String = "zh_CN" if lang_before != "zh_CN" else "en"
		var lang_button = desk.window.find_child("Lang_" + other, true, false) if desk.window != null else null
		var has_slider: bool = desk.window != null and not desk.window.find_children("*", "HSlider", true, false).is_empty()
		if lang_button == null or not has_slider:
			bad.append("Settings window: slider=%s language button=%s" % [has_slider, lang_button != null])
		else:
			lang_button.pressed.emit()
			await get_tree().process_frame
			desk = main.current.page
			if Loc.language != other or desk.window == null:
				bad.append("language switch: now %s, window reopened=%s" % [Loc.language, desk.window != null])
			Loc.set_language(lang_before)
			main.current.show_desktop()
			await get_tree().process_frame
			desk = main.current.page
			desk.open_settings()
			await get_tree().process_frame
			if desk.window.has_method("_on_reset") or desk.window.get("reset_button") != null:
				bad.append("Settings still has Reset progress")
			desk._unhandled_input(esc)
			await get_tree().process_frame
			if desk.window != null or desk.start_menu.visible:
				bad.append("Esc did not close the Settings window")
		await _check_parley(desk, bad)
		var confirm := InputEventAction.new()  # keyboard / controller confirm on the first icon
		confirm.action = "ui_accept"
		confirm.pressed = true
		var icon_for := func(id: String):
			for ic in desk.icons:
				if ic.app["id"] == id:
					return ic
			return null
		# MRL-Survivors: opens run setup, which has Exit Program (and no Back); a run that ends
		# (here: abandoned) returns to run setup; Exit Program and Esc return to the desktop
		icon_for.call("survivors")._gui_input(confirm)
		await get_tree().process_frame
		if main.current.get_script() != main.RunSetup:
			bad.append("MRL-Survivors icon did not open run setup")
		else:
			var labels: Array = main.current.find_children("*", "Button", true, false).map(func(b): return b.text)
			if not "Exit Program" in labels or "< Back" in labels:
				bad.append("run setup buttons: %s" % str(labels))
			main.start_run()
			await get_tree().process_frame
			main.current.abandon_run()
			await get_tree().process_frame
			var again: Array = main.current.hud.find_children("*", "Button", true, false).filter(func(b): return b.text == "Back to Start Run")
			if again.is_empty():
				bad.append("results screen has no Back to Start Run")
			else:
				again[0].pressed.emit()
				await get_tree().process_frame
				if main.current.get_script() != main.RunSetup:
					bad.append("Back to Start Run did not open run setup")
			if main.current.get_script() == main.RunSetup:
				main.current.exit_program()
				await get_tree().process_frame
				if not page_is.call(PcDesktop):
					bad.append("Exit Program did not return to the desktop")
			main.show_run_setup()
			await get_tree().process_frame
			main.current._unhandled_input(esc)
			await get_tree().process_frame
			if not page_is.call(PcDesktop):
				bad.append("run setup Esc did not return to the desktop")
		desk = main.current.page
		icon_for = func(id: String):
			for ic in desk.icons:
				if ic.app["id"] == id:
					return ic
			return null
		if icon_for.call("haven") != null:
			bad.append("The desktop still has a Haven icon")
		# Start > Debug opens the debug panel (debug builds); Close shuts it
		var dbg_buttons: Array = desk.start_menu.find_children("*", "Button", true, false).filter(func(b): return b.text == "Debug")
		if dbg_buttons.size() != (1 if OS.is_debug_build() else 0):
			bad.append("Start menu Debug buttons: %d" % dbg_buttons.size())
		elif not dbg_buttons.is_empty():
			dbg_buttons[0].pressed.emit()
			await get_tree().process_frame
			var opened: bool = main.debug_menu != null
			main.close_debug_menu()
			await get_tree().process_frame
			if not opened or main.debug_menu != null or not page_is.call(PcDesktop):
				bad.append("Start > Debug: opened %s, closed %s" % [opened, main.debug_menu == null])
		desk = main.current.page
		icon_for = func(id: String):
			for ic in desk.icons:
				if ic.app["id"] == id:
					return ic
			return null
		icon_for.call("parlor")._gui_input(confirm)
		await get_tree().process_frame
		await _check_parlor_app(desk, bad)
		desk._unhandled_input(esc)  # Esc closes the window
		await get_tree().process_frame
		if desk.window != null:
			bad.append("Esc did not close the Royal Parlor window")
		await _check_collection(desk, bad, esc)
	if not page_is.call(PcDesktop) or SaveSlots.active_slot != 1:
		bad.append("Royal Parlor did not return to the desktop")
	else:
		main.current.page.toggle_start_menu()
		main.current.page.log_off.emit()
		await get_tree().process_frame
	if not page_is.call(PcLogin) or SaveSlots.is_logged_in():
		bad.append("Log Off did not return to Select User")
	else:
		_check_delete_user(main.current.page, bad)
		main.current.page.log_in()
		await get_tree().process_frame
		main.current.page.shut_down.emit()
		await get_tree().process_frame
	if quits[0] != 1 or SaveSlots.is_logged_in():
		bad.append("desktop Shut Down: quit requests %d, logged in %s" % [quits[0], SaveSlots.is_logged_in()])
	main.show_menu()  # nobody logged in: the hub is Select User
	await get_tree().process_frame
	if not page_is.call(PcLogin):
		bad.append("show_menu() while logged off did not show Select User")
	else:
		var login_page = main.current.page
		login_page.get_viewport().push_input(esc)  # Esc does nothing here
		await get_tree().process_frame
		if not page_is.call(PcLogin) or quits[0] != 1:
			bad.append("Esc on Select User changed something")
		login_page.shut_down.emit()
		await get_tree().process_frame
		if quits[0] != 2:
			bad.append("Select User Shut Down did not quit")
	_report("PC MENU", bad.is_empty(), "disclaimer, boot, login, desktop, settings window, Parlor and back, log off, shut down" if bad.is_empty() else ", ".join(bad))


## Delete User on Select User: unavailable for an empty slot; Cancel keeps the save; Delete
## removes the file and the card becomes "New User". Leaves user 2 logged out, without a save.
func _check_delete_user(login, bad: PackedStringArray) -> void:
	const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
	login.select(2)  # never used: nothing to delete
	login.open_delete_box()
	if not login.delete_button.disabled or login.delete_panel != null:
		bad.append("Delete User offered for an empty slot")
	login.select(1)  # Test Pilot, saved by the checks above
	if login.delete_button.disabled or not FileAccess.file_exists(Meta.slot_path(1)):
		bad.append("Delete User unavailable for a saved user")
	login.open_delete_box()
	if login.delete_panel == null:
		bad.append("Delete User: no confirmation")
		return
	login.close_delete_box()  # Cancel
	if not FileAccess.file_exists(Meta.slot_path(1)):
		bad.append("Delete User: Cancel deleted the save")
	login.open_delete_box()
	login.confirm_delete()
	var label_ok := false
	for l in login.cards[1].find_children("*", "Label", true, false):
		label_ok = label_ok or l.text == Loc.t("New User")
	if FileAccess.file_exists(Meta.slot_path(1)) or not label_ok or not login.delete_button.disabled or login.delete_panel != null:
		bad.append("Delete User: file left %s, card shows New User %s" % [FileAccess.file_exists(Meta.slot_path(1)), label_ok])
	login.select(1)


## Users: a save from before users existed (user://save.json) becomes User 1 with its progress,
## its volume and language become the shared settings, and the old file is kept renamed. Run
## in a folder of its own inside the sandbox, then the test's own user is put back.
func _check_user_migration(bad: PackedStringArray) -> void:
	const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
	var keep_dir: String = Meta.data_dir
	var keep_slot: int = Meta.slot_index
	Meta.save_game()
	Meta.data_dir = keep_dir.path_join("migration")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Meta.data_dir))
	var f := FileAccess.open(Meta.LEGACY_SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"crystals": 777, "volume": 0.3, "language": "en", "runs": 4}))
	f = null
	Meta._migrate_to_users()
	Meta.load_settings()
	Meta.use_slot(0)
	var ok: bool = FileAccess.file_exists(Meta.slot_path(0)) and not FileAccess.file_exists(Meta.LEGACY_SAVE_PATH) \
		and FileAccess.file_exists(Meta.LEGACY_BACKUP_PATH) and Meta.crystals == 777 and Meta.runs == 4 \
		and is_equal_approx(Meta.volume, 0.3) and Meta.profile_name == "" and SaveSlots.needs_name(0) \
		and SaveSlots.slot_name(0) == Loc.t("User %d") % 1 and SaveSlots.slot_name(1) == Loc.t("New User")
	if not ok:
		bad.append("old save -> User 1: crystals %d runs %d volume %.2f name '%s'" % [Meta.crystals, Meta.runs, Meta.volume, Meta.profile_name])
	Meta._remove_dir(Meta.data_dir)
	Meta.data_dir = keep_dir
	Meta.load_settings()
	Meta.use_slot(keep_slot)


## Toys and the Collection app: an old save's relics (including the pre-rename "phoenix") load
## as toys with their copies; the desktop icon opens the window; each case holds its tier's
## toys with the right copy counts; focusing a toy fills the detail panel; E / Q switch cases;
## Esc closes it.
func _check_collection(desk, bad: PackedStringArray, esc: InputEventAction) -> void:
	const CollectionWindow = preload("res://scripts/ui/pc/collection/collection_window.gd")
	# An old save: relic ids and copy counts, as saves held them before toys
	var path := ProjectSettings.globalize_path(Meta.save_path)
	var f := FileAccess.open(path, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f else {}
	if f:
		f.close()
	var before_relics: Dictionary = Meta.relics.duplicate()
	data["relics"] = {"hourglass": 3, "coin": 1, "phoenix": 2, "no_such_relic": 4}
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	Meta.load_game()
	var loaded_ok: bool = Meta.relics == {"hourglass": 3, "coin": 1, "ember_heart": 2}
	if not loaded_ok:
		bad.append("old save relics loaded as %s" % str(Meta.relics))

	var app: Dictionary = {}
	for a in preload("res://scripts/ui/pc/pc_apps.gd").APPS:
		if a["id"] == "collection":
			app = a
	main.current.open_app(app)
	await get_tree().process_frame
	await get_tree().process_frame
	var cw = desk.window
	if cw == null or cw.get_script() != CollectionWindow:
		bad.append("Collection icon did not open its window")
		Meta.relics = before_relics
		return
	var counts := {}
	for t in [2, 1, 0]:
		cw.show_case(t)
		await get_tree().process_frame
		await get_tree().process_frame
		var slots: Array = cw.case_view.slots
		var want := 0
		for id in GameData.RELICS:
			if int(GameData.RELICS[id]["rarity"]) == t:
				want += 1
		counts[t] = slots.size()
		if slots.size() != want:
			bad.append("Collection case %d: %d slots, want %d" % [t, slots.size(), want])
		for s in slots:
			if s.copies != int(Meta.relics.get(s.toy_id, 0)):
				bad.append("Collection %s shows %d copies" % [s.toy_id, s.copies])
	cw.show_case(2)
	await get_tree().process_frame
	await get_tree().process_frame
	var hg = cw.case_view.slots.filter(func(s): return s.toy_id == "hourglass")
	if not hg.is_empty():
		hg[0].grab_focus()
		await get_tree().process_frame
	var texts: Array = cw.detail.find_children("*", "Label", true, false).map(func(l): return l.text)
	var shows_name: bool = cw.selected == "hourglass" and texts.has(GameData.RELICS["hourglass"]["name"])
	var shows_bonus: bool = texts.any(func(t): return "Attack Speed" in t)
	if not shows_name or not shows_bonus:
		bad.append("Collection detail: selected %s, name %s, bonus %s" % [cw.selected, shows_name, shows_bonus])
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	cw._unhandled_input(key)
	await get_tree().process_frame
	if cw.tier != 1:
		bad.append("E did not switch to the figure case (tier %d)" % cw.tier)
	desk._unhandled_input(esc)
	await get_tree().process_frame
	if desk.window != null:
		bad.append("Esc did not close the Collection")
	Meta.relics = before_relics
	Meta.save_game()
	print("COLLECTION: old save as toys %s, cases %s, detail %s" % [loaded_ok, str(counts), shows_name and shows_bonus])


## Royal Parlor PC app: the icon opens it as a window; every tab opens (Relic Summons only while
## relics are on); a 10x hero summon spends the banner's cost, shows 10 result cards and adds
## a history entry; Done returns to the tab; a Featured tile opens its summon tab.
func _check_parlor_app(desk, bad: PackedStringArray) -> void:
	const ParlorWindow = preload("res://scripts/ui/pc/parlor/parlor_window.gd")
	const ParlorResults = preload("res://scripts/ui/pc/parlor/parlor_results.gd")
	var pw = desk.window
	if pw == null or pw.get_script() != ParlorWindow:
		bad.append("Royal Parlor icon did not open its window")
		return
	var opened: Array = []
	for t in ParlorWindow.TABS:
		pw.show_tab(t["id"])
		await get_tree().process_frame
		if pw.tab == t["id"]:
			opened.append(t["id"])
	var want: int = ParlorWindow.TABS.size() - (0 if GameData.RELICS_ENABLED else 1)
	if opened.size() != want:
		bad.append("Parlor tabs opened: %s" % str(opened))
	ParlorWindow.history.clear()
	Meta.crystals += 2000
	var before := Meta.crystals
	pw.show_tab("hero", "hero_common")
	await get_tree().process_frame
	pw.summon("hero_common", 10)
	await get_tree().process_frame
	# Toy result cards: hovering shows the toy's numbers (custom tooltip, not just a name)
	var toy_card = ParlorResults.ToyCard.new()
	toy_card.toy_id = GameData.RELICS.keys()[0]
	var toy_tip = toy_card._make_custom_tooltip("x")
	var toy_tip_ok: bool = toy_tip is PanelContainer and toy_tip.find_children("*", "GridContainer", true, false).size() == 1
	print("TOY TOOLTIP: %s%s" % [toy_tip_ok, "" if toy_tip_ok else "  FAIL"])
	toy_tip.free()
	toy_card.free()
	var res_page = pw.page
	var cost: int = GameData.BANNERS["hero_common"]["cost"] * 10
	var refunds := 0
	if res_page != null and res_page.get_script() == ParlorResults:
		for r in res_page.results:
			refunds += int(r.get("refund", 0))
	if res_page == null or res_page.get_script() != ParlorResults or res_page.cards.size() != 10 \
			or Meta.crystals != before - cost + refunds or ParlorWindow.history.size() != 1:
		bad.append("Parlor 10x summon: page %s, %d cards, crystals %d -> %d, history %d" % [
			res_page.get_script().resource_path.get_file() if res_page else "none", res_page.cards.size() if res_page and "cards" in res_page else 0,
			before, Meta.crystals, ParlorWindow.history.size()])
	else:
		res_page.get_child(res_page.get_child_count() - 1).get_children().filter(func(c): return c is Button and c.text == "Done")[0].pressed.emit()
		await get_tree().process_frame
		if pw.tab != "hero" or pw.page.get_script() == ParlorResults:
			bad.append("Parlor Done did not return to Hero Summons")
	pw.show_tab("featured")
	await get_tree().process_frame
	var tiles: Array = pw.page.find_children("*", "Button", true, false).filter(func(b): return b.size_flags_horizontal == Control.SIZE_EXPAND_FILL)
	if tiles.is_empty():
		bad.append("Featured has no banner tiles")
	else:
		tiles[0].pressed.emit()
		await get_tree().process_frame
		if pw.tab == "featured":
			bad.append("Featured tile did not open its summon tab")


## Parley (PC chat app): opens from its desktop icon as a window on #general with the member
## list; DMs start unread and opening one clears its badge; a live post() shows as unread;
## the close button returns to the desktop.
func _check_parley(desk, bad: PackedStringArray) -> void:
	const ParleyStore = preload("res://scripts/ui/pc/parley/parley_store.gd")
	const ParleyWindow = preload("res://scripts/ui/pc/parley/parley_window.gd")
	preload("res://scripts/story/story_director.gd").reset()  # no story messages arriving mid-check
	ParleyStore.reload()
	var app: Dictionary = {}
	for a in preload("res://scripts/ui/pc/pc_apps.gd").APPS:
		if a["id"] == "parley":
			app = a
	if app.is_empty():
		bad.append("no Parley icon")
		return
	main.current.open_app(app)
	await get_tree().process_frame
	var pw = desk.window
	if pw == null or pw.get_script() != ParleyWindow:
		bad.append("Parley did not open as a window")
		return
	var store = ParleyStore.get_store()
	var general_msgs: int = store.messages("mrl_fanclub/general").size()
	var rendered: int = pw.chat.list.get_child_count()
	if pw.thread != "mrl_fanclub/general" or general_msgs < 8 or not pw.members.visible or rendered < 4:
		bad.append("Parley server view: thread %s, %d messages, %d rows, members %s" % [pw.thread, general_msgs, rendered, pw.members.visible])
	if store.unread("mrl_fanclub/general") != 0 or store.unread("mrl_fanclub/announcements") == 0:
		bad.append("Parley channel unread: general %d, announcements %d" % [store.unread("mrl_fanclub/general"), store.unread("mrl_fanclub/announcements")])
	# MRL Fanclub: the bot posts data/patch_notes.json in #patch-notes (newest version last, led by
	# its number, which is this build's); mods are pink and listed first; nobody else is pink.
	var server_name := ParleyStore.text(store.servers[0]["name"])
	var notes: Array = store.messages("mrl_fanclub/patch_notes")
	var version := String(ProjectSettings.get_setting("application/config/version", ""))
	var last_text := ParleyStore.text(notes.back()["text"]) if not notes.is_empty() else ""
	if server_name != Loc.t("MRL Fanclub") and server_name != "MRL Fanclub" or notes.is_empty() or notes.back()["author"] != "fanclub_bot" \
			or version == "" or not last_text.begins_with("v" + version) or store.unread("mrl_fanclub/patch_notes") != notes.size():
		bad.append("patch notes: server %s, %d posts, version %s, last %s" % [server_name, notes.size(), version, last_text.substr(0, 20)])
	var pink_bad: PackedStringArray = []
	for id in store.profiles:
		var pr: Dictionary = store.profile(id)
		if pr["mod"] != (pr["color"] == ParleyStore.MOD_COLOR) or (not pr["mod"] and ParleyStore.is_pink(pr["color"])):
			pink_bad.append(id)
	var mods_listed: Array = []
	var group_titles: Array = []
	for c in pw.members.list.get_children():
		if c is Label:
			group_titles.append(c.text)
	if not pink_bad.is_empty() or not String(group_titles[0] if not group_titles.is_empty() else "").begins_with(Loc.t("Mod — %d").split(" ")[0].to_upper()) \
			or not ["fanclub_bot", "abby", "daisy", "yukiko"].all(func(m): return store.profile(m)["mod"]):
		bad.append("mods: pink mismatch %s, groups %s" % [pink_bad, group_titles])
	pw.show_dms()
	await get_tree().process_frame
	var opened: String = pw.thread
	var before: int = store.dm_unread()
	var other := "dm_tock" if opened != "dm_tock" else "dm_lumi"
	var other_unread: int = store.unread(other)
	pw.sidebar.rows[other].pressed.emit()
	await get_tree().process_frame
	if pw.members.visible or other_unread == 0 or store.unread(other) != 0 or store.dm_unread() >= before or pw.home_icon.badge_count != store.dm_unread():
		bad.append("Parley DMs: %s unread %d -> %d, total %d -> %d, badge %d" % [other, other_unread, store.unread(other), before, store.dm_unread(), pw.home_icon.badge_count])
	store.post("dm_lumi", {"author": "lumi", "time": "2026-11-29T09:00", "text": "Live message test"})
	await get_tree().process_frame
	if store.unread("dm_lumi") == 0 and pw.thread != "dm_lumi":
		bad.append("Parley live post not unread")
	pw.close()
	await get_tree().process_frame
	if desk.window != null or main.current.page != desk:
		bad.append("Parley close did not return to the desktop")
	ParleyStore.reload()
	preload("res://scripts/ui/pc/save_slot_manager.gd").clear_app_state()
	await _check_story_daisy(desk, bad)


## Story event: the first time Settings opens, Daisy's welcome DM arrives (3 messages, unread,
## a notification each); opening Settings again doesn't repeat it; another user gets it too.
func _check_story_daisy(desk, bad: PackedStringArray) -> void:
	const StoryDirector = preload("res://scripts/story/story_director.gd")
	const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
	const ParleyStore = preload("res://scripts/ui/pc/parley/parley_store.gd")
	var store = ParleyStore.get_store()
	StoryDirector.reset()  # drop the welcome started by the Settings check above
	SaveSlots.clear_app_state()
	StoryDirector.time_scale = 0.02
	var before: int = store.messages("dm_daisy").size()
	desk.open_settings()
	var waited := 0.0
	while store.messages("dm_daisy").size() < 3 and waited < 5.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	var got: int = store.messages("dm_daisy").size()
	var toast_up: bool = desk.toast.visible and desk.toast.thread_id == "dm_daisy"
	var listed: bool = store.dm_list().any(func(d): return d["id"] == "dm_daisy")
	if before != 0 or got != 3 or store.unread("dm_daisy") != 3 or not toast_up or not listed:
		bad.append("Daisy event: %d -> %d messages, unread %d, notification %s, in DMs %s" % [before, got, store.unread("dm_daisy"), toast_up, listed])
	desk.window.close()
	desk.open_settings()  # second time: no repeat
	for i in 10:
		await get_tree().process_frame
	if store.messages("dm_daisy").size() != 3:
		bad.append("Daisy event repeated (%d messages)" % store.messages("dm_daisy").size())
	desk.window.close()
	desk.toast.clicked.emit("dm_daisy")  # clicking the notification opens the chat on it
	await get_tree().process_frame
	if desk.window == null or desk.window.thread != "dm_daisy" or store.unread("dm_daisy") != 0:
		bad.append("notification click did not open Daisy's chat")
	elif desk.window.sidebar.rows.keys().front() != "dm_daisy":
		bad.append("Daisy's new DM is not first in the list")
	if desk.window != null:
		desk.window.close()
	var slot := SaveSlots.active_slot
	SaveSlots.active_slot = (slot + 1) % SaveSlots.SLOT_COUNT  # another user hasn't seen it
	var other_has: int = store.messages("dm_daisy").size()
	var other_can: bool = StoryDirector.can_play(StoryDirector.events()[0], SaveSlots.active_slot)
	SaveSlots.active_slot = slot
	if other_has != 0 or not other_can:
		bad.append("Daisy event leaked to another user (%d messages, can play %s)" % [other_has, other_can])
	StoryDirector.time_scale = 1.0
	StoryDirector.reset()
	SaveSlots.clear_app_state()


## Equipment banners through Meta.pull: rarity and slot spread over real summons, the 10x
## guarantee, a full inventory blocking summons (with the Salvage hint), Ingot drops and the
## one-time Ingot gift for older saves.
func _check_equipment_banners() -> void:
	var bad: PackedStringArray = []
	var rows: PackedStringArray = []
	# Locked until Daisy's equipment tutorial is done (or skipped): nothing can be summoned.
	Meta.add_currency("crystals", 1000)
	Meta.no_tutorial = false
	var tut_before := Meta.tutorial
	Meta.tutorial = "eq_parlor"
	var closed: bool = not Meta.equipment_summons_open() and not Meta.can_pull("equip_common", 1) and Meta.pull("equip_common", 1).is_empty()
	Meta.tutorial = "done"
	closed = closed and Meta.equipment_summons_open() and Meta.can_pull("equip_common", 1)
	if not closed:
		bad.append("Equipment Banners should be locked until the equipment tutorial is done")
	Meta.tutorial = tut_before
	Meta.no_tutorial = true
	for bid in GameData.BANNER_ORDER["equipment"]:
		var b: Dictionary = GameData.BANNERS[bid]
		var rar := [0, 0, 0]
		var slots := {}
		var guar := true
		for i in 300:  # 3000 real summons per tier
			Meta.gear.clear()
			Meta.equipped.clear()
			Meta.add_currency(b["currency"], int(b["cost"]) * 10)
			var res: Array = Meta.pull(bid, 10)
			if res.size() != 10:
				bad.append("%s pull %d gave %d" % [bid, i, res.size()])
				break
			var best := 0
			for r in res:
				rar[int(r["rarity"])] += 1
				best = maxi(best, int(r["rarity"]))
				slots[r["item"]["slot"]] = int(slots.get(r["item"]["slot"], 0)) + 1
				if Meta.find_item(int(r["item"]["uid"])).is_empty():
					bad.append("item not stored")
			guar = guar and best >= int(b["guarantee10"])
		for s in GameData.EQUIP_SLOTS:
			if absf(float(slots.get(s, 0)) / 3000.0 - 1.0 / 6.0) > 0.03:
				bad.append("%s slot %s at %d" % [bid, s, int(slots.get(s, 0))])
		for k in 3:
			if absf(rar[k] / 3000.0 - float(b["rates"][k])) > 0.035:
				bad.append("%s rarity %d at %.1f%%" % [bid, k, rar[k] / 30.0])
		if not guar:
			bad.append("%s guarantee" % bid)
		rows.append("%s R/SR/SSR %.1f/%.1f/%.1f%%" % [bid, rar[0] / 30.0, rar[1] / 30.0, rar[2] / 30.0])
	# Full inventory: summons are refused and the screen points to Salvage
	Meta.gear.clear()
	for i in GameData.EQUIP_INVENTORY_CAP - 5:
		Meta.add_item(GameData.roll_equipment("ring", 0))
	Meta.add_currency("crystals", 2000)
	var x1_ok := Meta.can_pull("equip_common", 1)
	var x10_blocked := not Meta.can_pull("equip_common", 10) and Meta.pull("equip_common", 10).is_empty()
	for i in 5:
		Meta.add_item(GameData.roll_equipment("ring", 0))
	var full_blocked := Meta.inventory_full() and not Meta.can_pull("equip_common", 1) and Meta.pull("equip_common", 1).is_empty() and Meta.gear.size() == GameData.EQUIP_INVENTORY_CAP
	if not (x1_ok and x10_blocked and full_blocked):
		bad.append("cap: x1 at 195 %s, x10 blocked %s, full blocked %s" % [x1_ok, x10_blocked, full_blocked])
	Meta.gear.clear()
	# Drops: elites pick evenly among Sigil, Key and Ingot; every boss adds a Gold Ingot
	var drops_ok: bool = GameData.ELITE_TOKENS == ["silver_sigil", "silver_key", "silver_ingot"]
	for sid in GameData.STAGES:
		drops_ok = drops_ok and int(GameData.STAGES[sid]["victory_tokens"].get("gold_ingot", 0)) == 1
	# Older saves get 3 Silver and 1 Gold Ingot once
	Meta.grants = []
	Meta.tokens.erase("silver_ingot")
	Meta.tokens.erase("gold_ingot")
	Meta.save_game()
	Meta.load_game()
	var gift1 := Meta.currency("silver_ingot") == 3 and Meta.currency("gold_ingot") == 1
	Meta.save_game()
	Meta.load_game()
	var gift_once := Meta.currency("silver_ingot") == 3 and Meta.currency("gold_ingot") == 1 and "ingots" in Meta.grants
	if not (drops_ok and gift1 and gift_once):
		bad.append("drops %s, gift %s, once %s" % [drops_ok, gift1, gift_once])
	_report("EQUIP BANNERS", bad.is_empty(), "locked until the tutorial " + str(closed) + "; %s; cap blocks at %d (x1 at 195 %s, x10 refused %s); drops %s; old-save Ingot gift %s, once %s%s" % ["; ".join(rows), GameData.EQUIP_INVENTORY_CAP, x1_ok, x10_blocked, drops_ok, gift1, gift_once, (", bad: " + ", ".join(bad.slice(0, 6))) if not bad.is_empty() else ""])