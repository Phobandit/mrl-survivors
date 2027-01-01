extends Node
## Balance simulator: plays whole runs with the bot (tests/bot/bot_player.gd) and reports them.
## tools/bot.ps1 runs many at once and adds them up. By hand, headless and unthrottled (exact
## 1/60 s steps, as fast as the CPU allows):
##   godot --headless --fixed-fps 60 --path . res://tests/balance_sim.tscn -- <scenario> <runs> <seed> [options]
## Without --headless and --fixed-fps you can watch it play.
## scenario:
##   fresh   a new save: no equipment, no toys
##   geared  a full set of R equipment (6 rolled items, worn) and 25 toy copies
## options:
##   mode=test|standard   which game mode (default test)
##   hero=<id>            default vixen
##   stage=<id>           default meadow
##   power=N (0-5)        start with a ready-made loadout instead of earning one (see _apply_power)
##   limit=S              stop a run after S game seconds (result "limit")
##   out=<file>           append one JSON line per run
##   set k=v,k=v          keys of the chosen stage (or boss_hp, its boss) for this sim only
##   outposts=k mediums=m camp counts for this sim only
## The real saves are never touched (Meta sandbox).
## Output: one "SIMRUN ..." line per run and a "SIMSUMMARY ..." line.

const MainScript = preload("res://scripts/main.gd")
const BotScript = preload("res://tests/bot/bot_player.gd")

var scenario := "fresh"
var runs := 4
var seed_base := 1
var main
var run_i := 0
var results: Array = []
var bot
var step := 0
var started := false
var hp_at_6 := -1.0   # health fraction at 6:00 (-1 = died before)
var overrides := ""
var power := 0
var opt := {"mode": "test", "hero": "vixen", "stage": "meadow", "limit": "0", "out": ""}
const POWER_EXTRA := ["shotgun", "rifle", "greataxe", "grenade", "launcher"]  # tried in this order for extra weapons


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		scenario = args[0]
	if args.size() > 1:
		runs = int(args[1])
	if args.size() > 2:
		seed_base = int(args[2])
	# Tuning overrides for this sim only: set key=value,key=value (keys of the chosen stage, or
	# boss_hp for its boss), e.g. set hp_growth=100,damage_growth=300
	for a in args:
		var kv := a.split("=", true, 1)
		if kv.size() == 2 and opt.has(kv[0]):
			opt[kv[0]] = kv[1]
	if not GameData.STAGES.has(opt["stage"]):
		push_error("No stage %s. Stages: %s" % [opt["stage"], ", ".join(PackedStringArray(GameData.STAGE_ORDER))])
		get_tree().quit(1)
		return
	for a in args:
		if a.begins_with("outposts="):
			var k := int(a.trim_prefix("outposts="))
			GameData.CAMPS["small"]["count"] = [[k, k + 1], 2 * k]
		elif a.begins_with("mediums="):
			GameData.CAMPS["medium"]["count"] = int(a.trim_prefix("mediums="))
	for a in args:
		if a.begins_with("power="):
			power = int(a.trim_prefix("power="))
	var si := args.find("set")
	if si >= 0 and si + 1 < args.size():
		for kv in args[si + 1].split(","):
			var p := kv.split("=")
			if p.size() == 2:
				if p[0] == "boss_hp":
					GameData.BOSSES[GameData.STAGES[opt["stage"]]["boss"]]["hp"] = float(p[1])
				else:
					GameData.STAGES[opt["stage"]][p[0]] = float(p[1])
		overrides = args[si + 1]
	Meta.begin_test_sandbox()  # its own folder, never the real saves
	Meta.no_save = true
	Meta.no_tutorial = true
	main = MainScript.new()
	main.no_quit = true
	add_child(main)
	bot = BotScript.new()
	bot.main = main
	for k in ["room", "out_w", "circle_w", "pull_w", "start_hp", "start_level", "camps_first", "camp_level", "camp_reach", "line", "finish_hold"]:  # playing-style overrides, k=v
		for arg in args:
			if arg.begins_with(k + "="):
				bot.set(k, float(arg.get_slice("=", 1)))
	add_child(bot)
	_start_run()


func _start_run() -> void:
	seed(seed_base * 1000 + run_i)
	Meta.reset()
	for id in GameData.STAGE_ORDER:  # any stage asked for, cleared or not (else the run falls back to stage 1)
		Meta.stages_cleared[id] = 1
	Meta.selected_stage = opt["stage"]
	Meta.selected_hero = opt["hero"]
	if scenario == "geared":
		_gear_up()
	main.game_mode = opt["mode"]
	main.start_run()
	main.current.damage_log = {}
	bot.reset()
	bot.active = true
	step = 0
	hp_at_6 = -1.0
	started = true


## A full set of R equipment, worn, and 25 toy copies from the Common Mystery Box.
func _gear_up() -> void:
	for slot in GameData.EQUIP_SLOTS:
		var it := Meta.add_item(GameData.roll_equipment(slot, 0))
		Meta.equip_item(int(it["uid"]))
	var rates: Array = GameData.BANNERS["relic_common"]["rates"]
	var by_rarity := [[], [], []]
	for id in GameData.RELICS:
		by_rarity[int(GameData.RELICS[id]["rarity"])].append(id)
	for i in 25:
		var roll := randf()
		var r := 2 if roll < rates[2] else (1 if roll < rates[2] + rates[1] else 0)
		var id: String = by_rarity[r].pick_random()
		Meta.relics[id] = mini(int(Meta.relics.get(id, 0)) + 1, GameData.MAX_RELIC_COPIES)


func _physics_process(_delta: float) -> void:
	if not started:
		return
	var w = main.current
	if w == null or not "player" in w or w.player == null:
		return
	if not w.running:
		_finish(w, "victory" if w.boss_defeated else "death")
		return
	if float(opt["limit"]) > 0.0 and w.time >= float(opt["limit"]):
		_finish(w, "limit")
		return
	if w.hud.mode != "":
		return
	if hp_at_6 < 0.0 and w.time >= 360.0:
		hp_at_6 = w.player.hp / maxf(1.0, w.player.max_hp)
	step += 1
	if step == 1 and power > 0:
		_apply_power(w)


## Power N: the starter weapon at level 1+N (max 5) with N trait tiers (first option each), up to
## two extra weapons (min(N, 2)) at the same level and tiers, and 2N generic stat cards.
func _apply_power(w) -> void:
	var p = w.player
	var lv := mini(1 + power, GameData.WEAPON_MAX_LEVEL)
	var extras := 0
	for id in POWER_EXTRA:
		if extras >= mini(power, 2):
			break
		if not p.weapons.has(id) and p.has_slot_for(id):
			p.add_weapon(id)
			extras += 1
	for id in p.weapons.keys():
		var wp = p.weapons[id]
		wp.set_level(lv)
		for t in mini(power, GameData.trait_tiers(id)):
			wp.add_trait(GameData.tier_choices(id, t)[0]["id"])
	for i in 2 * power:
		var opts: Array = p.get_upgrade_options(1)
		if not opts.is_empty():
			p.apply_upgrade(opts[0])
	p._recalc()


func _finish(w, result: String) -> void:
	var cleared := {"small": 0, "medium": 0, "large": 0}
	if w.camps != null:
		for c in w.camps.camps:
			if c.is_cleared():
				cleared[c.size_id] += 1
	var weapons := {}
	for id in w.player.weapons:
		var wp = w.player.weapons[id]
		weapons[id] = {"level": wp.level, "traits": wp.traits.size(), "damage": roundi(float(w.damage_log.get(id, 0.0)))}
	var lost := {}
	for m in bot.hp_lost:
		lost[str(m)] = snappedf(float(bot.hp_lost[m]), 0.01)
	var spent := {}
	for k in bot.goals:
		spent[k] = roundi(float(bot.goals[k]))
	var rec := {"run": run_i, "seed": seed_base * 1000 + run_i, "scenario": scenario, "power": power, "mode": opt["mode"],
		"hero": opt["hero"], "stage": w.stage_id, "set": overrides, "result": result, "time": roundi(w.time),
		"level": w.player.level, "kills": w.kills, "min_hp": snappedf(bot.min_hp, 0.01), "hp_at_6": snappedf(hp_at_6, 0.01),
		"hp_lost_by_minute": lost, "level_by_minute": bot.levels, "weapons": weapons, "other_damage": roundi(float(w.damage_log.get("other", 0.0))),
		"camps": cleared, "events": bot.event_results(), "goal_seconds": spent, "dodges": bot.dodges, "picks": bot.picks}
	if opt["out"] != "":
		var f := FileAccess.open(opt["out"], FileAccess.READ_WRITE if FileAccess.file_exists(opt["out"]) else FileAccess.WRITE)
		f.seek_end()
		f.store_line(JSON.stringify(rec))
		f.close()
	var wl: Array = []
	for id in weapons:
		wl.append("%s:L%d/T%d/%d" % [id, weapons[id]["level"], weapons[id]["traits"], weapons[id]["damage"]])
	print("SIMRUN stage=%s run=%d result=%s time=%d level=%d kills=%d min_hp=%.2f camps=%s events=%d weapons=%s" % [
		w.stage_id, run_i, result, rec["time"], rec["level"], rec["kills"], bot.min_hp, str(cleared), rec["events"].size(), ",".join(PackedStringArray(wl))])
	results.append({"victory": result == "victory", "time": w.time})
	run_i += 1
	started = false
	bot.active = false
	bot.release()
	if run_i >= runs:
		var wins := results.filter(func(r): return r["victory"]).size()
		var times: Array = results.map(func(r): return r["time"])
		times.sort()
		print("SIMSUMMARY scenario=%s set=%s runs=%d victories=%d median_time=%.0f times=%s" % [
			scenario, overrides, runs, wins, times[times.size() / 2], str(times.map(func(t): return roundi(t)))])
		get_tree().quit()
		return
	_start_run.call_deferred()


func _toy_total() -> int:
	var n := 0
	for id in Meta.relics:
		n += int(Meta.relics[id])
	return n
