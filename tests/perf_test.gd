extends Node
## Frame-time benchmark for crowded fights, with real rendering (run it windowed, not headless).
## Usage: godot --path . res://tests/perf_test.tscn -- [enemies N] [idle] [seconds S]
##   enemies: how many enemies to keep alive around the hero (default 320)
##   idle: weapons off, so only drawing and movement are measured (no hits, deaths or drops)
## Keeps the crowd topped up within view, the hero invincible and a late-game build firing,
## then prints frame times and the engine's own process / physics / draw-call counters.
## The save is sandboxed, so this never changes real progress.

const MainScript = preload("res://scripts/main.gd")

var main
var w
var target := 320
var idle := false
var seconds := 6.0
var t := 0.0
var samples: Array = []
var process_ms: Array = []
var physics_ms: Array = []
var draw_calls: Array = []
var primitives: Array = []
var alive: Array = []
var last_us := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("enemies")
	if i >= 0 and i + 1 < args.size():
		target = int(args[i + 1])
	i = args.find("seconds")
	if i >= 0 and i + 1 < args.size():
		seconds = float(args[i + 1])
	idle = "idle" in args
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Meta.begin_test_sandbox()
	Meta.selected_stage = "meadow"
	main = MainScript.new()
	add_child(main)
	# "camps": a Test Lab run with the hero inside a Stronghold and a Camp next door, both awake
	# (their guards come on top of the crowd; walls and gate steering work on everything)
	var camps := "camps" in args
	if camps:
		main.game_mode = "test"
	main.start_run()
	await get_tree().process_frame
	w = main.current
	if camps:
		var big = w.camps.spawn_camp("large", w.player.position + Vector2(0, 9000))
		w.camps.spawn_camp("medium", big.position + Vector2(900, 0))
		w.player.position = big.position + big.layout["floor"][0]
	w.time = 420.0  # late-game enemy mix and HP
	w.next_elite = 99999.0
	w.next_swarm = 99999.0
	w.player.xp_next = 99999999.0  # no level-up menus
	for wid in ["shotgun", "smg", "launcher", "greataxe"]:
		if not w.player.weapons.has(wid) and w.player.has_slot_for(wid):
			w.player.add_weapon(wid)
	for wn in w.player.weapons.values():
		wn.level = GameData.WEAPON_MAX_LEVEL
		for lv in range(3, GameData.WEAPON_MAX_LEVEL + 1, 3):
			var ch: Array = GameData.trait_choices(wn.id, lv)
			if not ch.is_empty():
				wn.add_trait(ch[0]["id"])
		if idle:
			wn.process_mode = Node.PROCESS_MODE_DISABLED
	w.player._recalc()
	# "gems N": that many XP gems scattered around (half on screen, half far off it)
	var gi := args.find("gems")
	if gi >= 0 and gi + 1 < args.size():
		for k in int(args[gi + 1]):
			var dist := randf_range(200.0, 600.0) if k % 2 == 0 else randf_range(1600.0, 4000.0)
			w.spawn_pickup("xp", w.player.position + Vector2.from_angle(randf() * TAU) * dist, 1 + k % 12)
	# Diagnostics: "off <part>" stops that part's per-frame work to see what it costs
	var oi := args.find("off")
	if oi >= 0 and oi + 1 < args.size():
		for n in w.find_children("*", "", true, false):
			var path: String = n.get_script().resource_path if n.get_script() != null else ""
			if path.ends_with("/%s.gd" % args[oi + 1]):
				n.set_process(false)
				print("OFF: %s" % n.name)
	last_us = Time.get_ticks_usec()


func _process(delta: float) -> void:
	if w == null:
		return
	w.player.hp = w.player.max_hp
	w.player.invuln = 1.0
	# Keep the crowd at the target size, spread over the visible area
	var live := 0
	for e in w.enemies:
		if not e.dead and not e.is_prop and e.camp == null:  # camp guards come on top
			live += 1
	var ids: Array = w.stage["enemies"] if w.stage.has("enemies") else GameData.ENEMIES.keys()
	while live < target:
		var pos: Vector2 = w.player.position + Vector2.from_angle(randf() * TAU) * randf_range(120.0, 620.0)
		w.spawn_enemy(ids.pick_random(), pos, false)
		live += 1
	var now := Time.get_ticks_usec()
	var ms := (now - last_us) / 1000.0
	last_us = now
	t += delta
	if t < 2.0:
		return  # warm-up
	samples.append(ms)
	process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	draw_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	alive.append(live)
	if t >= 2.0 + seconds:
		_report()
		set_process(false)
		get_tree().quit()


func _avg(a: Array) -> float:
	var s := 0.0
	for v in a:
		s += float(v)
	return s / maxf(1.0, a.size())


func _pct(a: Array, p: float) -> float:
	var s := a.duplicate()
	s.sort()
	return float(s[clampi(int(s.size() * p), 0, s.size() - 1)])


func _report() -> void:
	if w.camps != null:
		print("PERF CAMPS: %d camps placed, %d guards awake on top of the crowd, %d wall / building rectangles" % [w.camps.camps.size(), w.guard_count, w.obstacles.rects.size()])
	print("PERF %s enemies=%d (alive avg %.0f) frames=%d: avg %.2f ms (%.0f fps), p95 %.2f ms, worst %.2f ms | process %.2f ms, physics %.2f ms | draw calls %.0f, primitives %.0f, projectiles %d, pickups %d" % [
		"idle" if idle else "combat", target, _avg(alive), samples.size(), _avg(samples), 1000.0 / maxf(0.001, _avg(samples)), _pct(samples, 0.95), _pct(samples, 1.0),
		_avg(process_ms), _avg(physics_ms), _avg(draw_calls), _avg(primitives), w.projectile_layer.get_child_count(), w.pickup_layer.get_child_count()])
