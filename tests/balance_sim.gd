extends Node
## Balance simulator: plays whole Stage 1 runs with a bot and reports how long it survives.
## Run headless and unthrottled (the engine simulates as fast as the CPU allows, at exact
## 1/60 s steps):
##   godot --headless --fixed-fps 60 --path . res://tests/balance_sim.tscn -- <scenario> <runs> <seed> [stats] [set k=v,k=v]
## "stats" prints the hero's starting stats; "set" overrides Meadow stage keys (or boss_hp) for
## this sim only, to try tuning values without editing game_data.gd.
## scenario:
##   fresh   a new save: the starter hero, no equipment, no toys
##   geared  the starter hero with a full set of R equipment (6 rolled R items, worn) and
##           25 toy copies opened from the Common Mystery Box (its 80/17/3 odds)
## The save file is never written (Meta.no_save), so several sims can run side by side.
##
## The bot is a moderately careful player: every few physics steps it scores 16 directions by
## how close they lead to enemies and enemy shots (weighted by their damage), leans toward XP
## gems when it is safe, and dodges when something is about to touch it. Level-ups go to the
## weapons it holds (and their traits) first, then new weapons, then the rarest generic trait.
## Event chests take the first card.
## Output: one "SIMRUN ..." line per run and a "SIMSUMMARY ..." line.

const MainScript = preload("res://scripts/main.gd")
const DIRS := 16
const LOOK := 300.0        # px around the hero the bot pays attention to
const DECIDE_EVERY := 2    # physics steps between steering decisions

var scenario := "fresh"
var runs := 4
var seed_base := 1
var main
var run_i := 0
var results: Array = []
var step := 0
var dir := Vector2.RIGHT
var dodge_held := false
var started := false
var min_hp := 1.0     # lowest health fraction this run
var hp_at_6 := -1.0   # health fraction at 6:00 (-1 = died before)
var overrides := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100  # steer before the hero moves
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		scenario = args[0]
	if args.size() > 1:
		runs = int(args[1])
	if args.size() > 2:
		seed_base = int(args[2])
	# Tuning overrides for this sim only: set key=value,key=value (Meadow stage keys, or
	# boss_hp for the Gloomwarden), e.g. set hp_growth=100,damage_growth=300
	var si := args.find("set")
	if si >= 0 and si + 1 < args.size():
		for kv in args[si + 1].split(","):
			var p := kv.split("=")
			if p.size() == 2:
				if p[0] == "boss_hp":
					GameData.BOSSES["gloomwarden"]["hp"] = float(p[1])
				else:
					GameData.STAGES["meadow"][p[0]] = float(p[1])
		overrides = args[si + 1]
	Meta.begin_test_sandbox()  # its own folder, never the real saves
	Meta.no_save = true
	Meta.no_tutorial = true
	main = MainScript.new()
	main.no_quit = true
	add_child(main)
	_start_run()


func _start_run() -> void:
	seed(seed_base * 1000 + run_i)
	Meta.reset()
	Meta.selected_stage = "meadow"
	if scenario == "geared":
		_gear_up()
	main.start_run()
	step = 0
	min_hp = 1.0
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
		_finish(w)
		return
	_menus(w)
	if w.hud.mode != "":
		return
	var frac: float = w.player.hp / maxf(1.0, w.player.max_hp)
	min_hp = minf(min_hp, frac)
	if hp_at_6 < 0.0 and w.time >= 360.0:
		hp_at_6 = frac
	step += 1
	if step == 1 and OS.get_cmdline_user_args().has("stats"):
		print("SIMSTATS scenario=%s max_hp=%.0f %s" % [scenario, w.player.max_hp, str(w.player.stats)])
	if dodge_held:
		Input.action_release("dodge")
		dodge_held = false
	if step % DECIDE_EVERY == 0:
		_steer(w)


func _menus(w) -> void:
	var mode: String = w.hud.mode
	if mode == "" or w.hud.option_actions.is_empty():
		return
	var pick := 0
	if mode == "level":
		var best := -INF
		for i in w.offer.size():
			var s := _card_score(w, w.offer[i])
			if s > best:
				best = s
				pick = i
	pick = mini(pick, w.hud.option_actions.size() - 1)
	w.hud.option_actions[pick].call()


func _card_score(w, o: Dictionary) -> float:
	match String(o.get("kind", "")):
		"trait":
			return 4.0
		"weapon":
			if int(o.get("level", 1)) > 1:
				return 3.0 + 0.05 * float(w.player.weapons[o["id"]].level)
			return 2.6 if w.player.weapons.size() < 3 else 1.5
		"generic":
			return 1.0 + 0.8 * float(o.get("tier", 0))
	return 0.0


## Picks the safest of 16 directions (and a dodge if something is about to land).
func _steer(w) -> void:
	var p = w.player
	var pos: Vector2 = p.position
	var near: Array = []
	for e in w.query_enemies(pos, LOOK):
		if e.dead or e.is_prop:
			continue
		if pos.distance_squared_to(e.position) < LOOK * LOOK:
			near.append(e)
	var shots: Array = []
	for b in w.enemy_bullets:
		if is_instance_valid(b) and pos.distance_squared_to(b.position) < 260.0 * 260.0:
			shots.append(b)
	var gem := Vector2.ZERO
	var gem_d := 380.0
	for k in w.pickups:
		if not is_instance_valid(k):
			continue
		var d: float = pos.distance_to(k.position)
		if d < gem_d and (k.kind == "xp" or k.kind == "heal" or k.kind == "chest"):
			gem_d = d
			gem = (k.position - pos) / maxf(d, 1.0)
	for s in w.shrines:  # a player follows the shrine arrows, so the bot heads for shrines from afar
		var d: float = pos.distance_to(s.position)
		if not s.used and d < 1400.0 and d * 0.27 < gem_d:
			gem_d = d * 0.27
			gem = (s.position - pos) / maxf(d, 1.0)
	var hp_frac: float = p.hp / maxf(1.0, p.max_hp)
	var best_dir := dir
	var best := INF
	var threat_here := 0.0
	for i in DIRS:
		var d := Vector2.from_angle(TAU * i / DIRS)
		var q := pos + d * 70.0
		var danger := 0.0
		for e in near:
			var reach: float = 60.0 + float(e.radius) * 2.0 + (90.0 if e == w.boss else 0.0)
			var gap: float = q.distance_to(e.position)
			if gap < reach:
				var k := 1.0 - gap / reach
				danger += k * k * (1.0 + float(e.damage) * 0.08)
		for b in shots:
			for t in [0.15, 0.35]:
				var bp: Vector2 = b.position + b.velocity * t
				var g: float = q.distance_to(bp)
				if g < 40.0:
					danger += (1.0 - g / 40.0) * 2.0
		var score := danger
		if gem != Vector2.ZERO:
			score -= 0.35 * d.dot(gem) * (1.0 if hp_frac > 0.35 else 0.4)
		score -= 0.12 * d.dot(dir)  # keep heading the same way (no jitter)
		if score < best:
			best = score
			best_dir = d
	# Is something about to touch the hero right now?
	for e in near:
		if pos.distance_to(e.position) < float(e.radius) + float(p.radius) + 22.0:
			threat_here += 1.0
	for b in shots:
		if pos.distance_to(b.position + b.velocity * 0.12) < 26.0:
			threat_here += 1.0
	dir = best_dir
	_press(dir)
	if threat_here > 0.0 and p.dodge_cd <= 0.0:
		Input.action_press("dodge")
		dodge_held = true


func _press(d: Vector2) -> void:
	for a in [["move_right", d.x], ["move_left", -d.x], ["move_down", d.y], ["move_up", -d.y]]:
		if a[1] > 0.05:
			Input.action_press(a[0], minf(1.0, a[1]))
		else:
			Input.action_release(a[0])


func _finish(w) -> void:
	var victory: bool = w.boss_defeated
	var line := "SIMRUN scenario=%s run=%d result=%s time=%.0f level=%d kills=%d min_hp=%.2f hp_at_6=%.2f weapons=%s toys=%d gear=%d" % [
		scenario, run_i, "victory" if victory else "death", w.time, w.player.level, w.kills, min_hp, hp_at_6,
		",".join(PackedStringArray(w.player.weapons.keys())), _toy_total(), Meta.equipped.size()]
	print(line)
	results.append({"victory": victory, "time": w.time})
	run_i += 1
	started = false
	for a in ["move_right", "move_left", "move_down", "move_up", "dodge"]:
		Input.action_release(a)
	if run_i >= runs:
		var wins := results.filter(func(r): return r["victory"]).size()
		var times: Array = results.map(func(r): return r["time"])
		times.sort()
		var past6 := results.filter(func(r): return r["time"] > 360.0).size()
		print("SIMSUMMARY scenario=%s set=%s runs=%d victories=%d past_6min=%d median_time=%.0f times=%s" % [
			scenario, overrides, runs, wins, past6, times[times.size() / 2], str(times.map(func(t): return roundi(t)))])
		get_tree().quit()
		return
	_start_run.call_deferred()


func _toy_total() -> int:
	var n := 0
	for id in Meta.relics:
		n += int(Meta.relics[id])
	return n
