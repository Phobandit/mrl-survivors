extends Node
## Enemy camps test (Test Lab only). Never touches the real save (test sandbox).
## Run: godot --headless --path . res://tests/camp_test.tscn
## Checks placement rules, walls (the hero can't pass them, even dodging, but can use the
## gates), enemies finding their way in, and that standard runs have no camps.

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


func _start(mode: String, rng: int = 1234):
	seed(rng)
	Meta.selected_hero = "vixen"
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
	return w


## Holds a direction for secs of run time, keeping the hero alive.
func _walk(w, dir: String, secs: float) -> void:
	Input.action_press(dir)
	var end: float = w.time + secs
	while w.time < end and w.running:
		await get_tree().physics_frame
		w.player.hp = w.player.max_hp
	Input.action_release(dir)


func _dir_action(v: Vector2) -> String:
	if absf(v.x) > absf(v.y):
		return "move_right" if v.x > 0.0 else "move_left"
	return "move_down" if v.y > 0.0 else "move_up"


func _run() -> void:
	Engine.time_scale = 2.0
	await _placement()
	await _walls()
	await _steering()
	await _guards()
	await _rewards()
	await _debug_and_results()
	await _map()
	await _shots()
	await _standard()
	await _trait_no_move()
	await _packs()
	await _block_chance()
	await _hud_layout()
	await _trait_milestones()
	await _vault()
	await _gateway()
	await _behind_buildings()
	await _sections()
	print("CAMP TEST RESULT: %s" % ("PASS" if failures.is_empty() else "FAIL (%d)" % failures.size()))
	for f in failures:
		print("  - " + f)
	Meta.end_test_sandbox()
	get_tree().quit()


func _placement() -> void:
	for rng in [1, 2, 3, 4, 5]:
		var w = await _start("standard", rng)
		var origin: Vector2 = w.player.position
		var by := {"small": [], "medium": [], "large": []}
		for c in w.camps.camps:
			by[c.size_id].append(c)
		print("CAMPS seed %d: small %d, medium %d, large %d, shrines %d" % [rng, by["small"].size(), by["medium"].size(), by["large"].size(), w.shrines.size()])
		_check(by["large"].size() == int(GameData.CAMPS["large"]["count"]), "seed %d: every Stronghold placed" % rng)
		_check(by["medium"].size() == int(GameData.CAMPS["medium"]["count"]), "seed %d: every Camp placed" % rng)
		_check(by["small"].size() >= 3 and by["small"].size() <= 8, "seed %d: a handful of Outposts (%d)" % [rng, by["small"].size()])
		var overlap := false
		var near_start := false
		for i in w.camps.camps.size():
			var a = w.camps.camps[i]
			if a.edge_dist(origin) < GameData.CAMP_START_CLEAR - 1.0:
				near_start = true
			for j in range(i + 1, w.camps.camps.size()):
				if a.outer_rect().intersects(w.camps.camps[j].outer_rect().grow(GameData.CAMP_PAD * 0.5)):
					overlap = true
		_check(not overlap, "seed %d: no camps overlap" % rng)
		_check(not near_start, "seed %d: the start area is clear" % rng)
		var far := true
		for c in by["large"]:
			far = far and c.position.distance_to(origin) >= GameData.CAMP_LARGE_DIST[0] - 1.0
		_check(far, "seed %d: Strongholds are far from the start" % rng)
		var spread := true
		for i in by["medium"].size():
			for j in range(i + 1, by["medium"].size()):
				spread = spread and by["medium"][i].position.distance_to(by["medium"][j].position) >= GameData.CAMP_MEDIUM_SPACING - 1.0
		_check(spread, "seed %d: Camps are spread apart" % rng)
		var outposts := 0
		for s in by["small"]:
			for m in by["medium"]:
				if s.position.distance_to(m.position) <= GameData.CAMP_OUTPOST_DIST[1] + 1.0:
					outposts += 1
					break
		_check(outposts >= by["medium"].size(), "seed %d: Outposts cluster around Camps (%d)" % [rng, outposts])
		var shrine_on_camp := false
		for s in w.shrines:
			if w.camps.blocked(s.position, 20.0):
				shrine_on_camp = true
		_check(not shrine_on_camp, "seed %d: no shrine on a camp" % rng)
		var gates_ok := true
		for c in w.camps.camps:
			var g: Array = GameData.CAMPS[c.size_id]["entrances"]
			gates_ok = gates_ok and c.layout["gates"].size() >= int(g[0]) and c.layout["gates"].size() <= int(g[1])
		_check(gates_ok, "seed %d: every camp has its number of gates" % rng)


## A Camp far from the others: the hero bumps into its palisade (walking and dodging) and gets
## in through a gate.
func _walls() -> void:
	var w = await _start("standard", 7)
	for e in w.enemies:
		e.dead = true
		e.visible = false
	w.enemies_dirty = true
	var c = w.camps.spawn_camp("medium", w.player.position + Vector2(0, 16000))
	await _frames(2)
	# A stretch of palisade with no gate: walk into it from outside.
	var wall: Dictionary = {}
	for wl in c.layout["walls"]:
		var r: Rect2 = wl["rect"]
		if (r.size.x if wl["horizontal"] else r.size.y) >= 150.0:
			wall = wl
			break
	_check(not wall.is_empty(), "a long stretch of wall exists")
	if wall.is_empty():
		return
	var r: Rect2 = wall["rect"]
	var mid: Vector2 = r.get_center() + c.position
	var out_dir: Vector2 = (mid - c.position)
	out_dir = Vector2(0, signf(out_dir.y)) if wall["horizontal"] else Vector2(signf(out_dir.x), 0)
	var mid_safe: Vector2 = mid
	w.player.position = mid_safe + out_dir * 70.0
	await _walk(w, _dir_action(-out_dir), 1.5)
	_check(not c.inside(w.player.position), "walking into the wall doesn't get through")
	_check((w.player.position - mid).dot(out_dir) > 0.0, "the hero stays on the outside of the wall")
	# Dodge into it (the dash is fast: sub-stepped so it can't tunnel)
	w.player.position = mid_safe + out_dir * 40.0
	w.player.facing = -out_dir
	w.player.dodge_cd = 0.0
	w.player.try_dodge()
	await _frames(20)
	_check(not c.inside(w.player.position), "dodging into the wall doesn't get through")
	# Through a gate
	var g: Dictionary = c.layout["gates"][0]
	w.player.position = c.position + g["outside"] + g["normal"] * 30.0
	await _walk(w, _dir_action(-g["normal"]), 1.6)
	_check(c.inside(w.player.position), "walking through a gate gets inside")


## An enemy outside the walls, the hero inside: it finds a gate and reaches the hero.
func _steering() -> void:
	var w = await _start("standard", 8)
	w.spawn_acc = -1e9  # no wave spawns
	w.next_swarm = 1e9
	w.next_elite = 1e9
	for e in w.enemies:
		e.dead = true
		e.visible = false
	w.enemies_dirty = true
	var c = w.camps.spawn_camp("medium", w.player.position + Vector2(0, 16000))
	w.player.position = c.position + c.layout["floor"][0]
	await _frames(2)
	# Put the enemy outside, across a wall from the hero, away from every gate.
	var best := Vector2.ZERO
	var best_d := -1.0
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var p: Vector2 = c.position + dir * (c.layout["half"].y if dir.x == 0.0 else c.layout["half"].x) + dir * 80.0
		var gd := INF
		for g in c.layout["gates"]:
			gd = minf(gd, p.distance_to(c.position + g["outside"]))
		if gd > best_d:
			best_d = gd
			best = p
	var e = w.spawn_enemy("skeleton", best, false)
	e.ability = ""
	e.ab = {}
	e.max_hp = 1e9  # the hero's gun must not kill it on the way
	e.hp = 1e9
	var reached := false
	var t0: float = w.time
	while w.time < t0 + 30.0:
		await get_tree().physics_frame
		w.player.hp = w.player.max_hp
		if e.dead:
			break
		if e.position.distance_to(w.player.position) < 60.0:
			reached = true
			break
	print("STEER: reached %s after %.1fs (enemy at %s)" % [reached, w.time - t0, e.position - c.position])
	_check(reached, "an enemy outside finds a gate and reaches the hero inside")


## Seconds of run time with the hero kept alive.
func _sim(w, secs: float) -> void:
	var end: float = w.time + secs
	while w.time < end and w.running:
		await get_tree().physics_frame
		w.player.hp = w.player.max_hp


func _quiet_run(rng: int):
	var w = await _start("standard", rng)
	w.spawn_acc = -1e9  # no wave spawns: only the camp's guards
	w.next_swarm = 1e9
	w.next_elite = 1e9
	for e in w.enemies:
		if e.camp == null:  # (the real camps' guards stay theirs to manage)
			e.dead = true
			e.visible = false
	w.enemies_dirty = true
	return w


## Pack spawns (Test Lab prototype, GAME_MODES "pack_spawns"): the steady spawn rate counts packs,
## each one enemy type with its own size range times the map's density; MRL-Survivors keeps single spawns.
func _packs() -> void:
	var w = await _start("test", 41)
	_check(w.pack_mode(), "the Test Lab spawns in packs")
	w.time = 300.0
	var enemies_per_s: float = (1.0 + 300.0 / GameData.SPAWN_GROWTH_TIME) * float(w.stage["spawn_mult"]) * w._spawn_ramp() * GameData.SPAWN_COUNT_SCALE * 1.3  # (Test Lab: 30% more spawns)
	_check(is_equal_approx(w.spawn_rate() * GameData.PACK_RATE_DIVISOR, enemies_per_s), "the steady rate counts packs per second (%.2f packs vs %.2f enemies)" % [w.spawn_rate(), enemies_per_s])
	w.debug_rate_mult = 2.0
	_check(is_equal_approx(w.spawn_rate() * GameData.PACK_RATE_DIVISOR, enemies_per_s * 2.0), "the debug rate multiplier doubles it")
	w.debug_rate_mult = 1.0
	_check(is_equal_approx(w._hp_mult(), float(w.stage["hp_mult"]) * 1.3 * load("res://scripts/run/hp_curve.gd").normal_at(w.time)), "enemies have 30%% more health (x%.3f)" % w._hp_mult())
	# Sizes: each type's own range; weak types in bigger packs than strong ones
	var in_range := true
	for id in w.stage["enemies"]:
		var rng: Array = GameData.ENEMY_PACKS[id]
		for i in 40:
			var n: int = w.roll_pack_size(id)
			in_range = in_range and n >= int(rng[0]) and n <= int(rng[1])
	_check(in_range, "every type rolls a pack inside its own size range")
	_check(int(GameData.ENEMY_PACKS["slime"][0]) > int(GameData.ENEMY_PACKS["brute"][1]), "many weak enemies, few strong ones (slime packs beat brute packs)")
	# The map's density scales a pack: 6 at 150% is 9
	w.debug_enemy_pack["slime"] = [6, 6]
	_check(w.roll_pack_size("slime") == 6, "a pack of 6 at density 1.0 is 6")
	w.debug_density = 1.5
	_check(w.roll_pack_size("slime") == 9, "a pack of 6 at density 150%% is 9 (%d)" % w.roll_pack_size("slime"))
	w.stage["density"] = 2.0  # the stage's own density multiplies with the debug one
	_check(w.roll_pack_size("slime") == 18, "a stage density of 2.0 on top makes it 18 (%d)" % w.roll_pack_size("slime"))
	w.stage["density"] = 1.0
	w.debug_density = 1.0
	# A pack lands as one type in a loose cluster
	var before: int = w.enemies.size()
	w._spawn_pack("slime", 6)
	var group: Array = w.enemies.slice(before)
	_check(group.size() == 6 and group.all(func(e): return e.type_id == "slime" and e.position.distance_to(group[0].position) <= w.debug_pack_spread + 1.0), "a pack of 6 is six slimes in one cluster")
	for e in group:
		e.dead = true
		e.visible = false
	w.enemies_dirty = true
	# The spawn timer fires whole packs
	for other in w.stage["enemies"]:
		w.debug_enemy_weight[other] = 1.0 if other == "slime" else 0.0
	w.debug_enemy_pack["slime"] = [5, 5]
	w.spawn_acc = 0.0
	w.next_swarm = 1e9  # (no swarm or elite in the count)
	w.next_elite = 1e9
	var wave0: int = w.wave_count()
	w._update_spawning(1.05 / w.spawn_rate())  # one pack's worth of time
	_check(w.wave_count() - wave0 == 5, "one pack event spawns the whole pack (%d)" % (w.wave_count() - wave0))
	# MRL-Survivors spawns in packs too (merged from the Test Lab, 9 Dec 2026)
	var std = await _start("standard", 42)
	_check(std.pack_mode(), "MRL-Survivors spawns in packs")
	std.time = 300.0
	_check(is_equal_approx(std.spawn_rate(), maxf((1.0 + 300.0 / GameData.SPAWN_GROWTH_TIME) * float(std.stage["spawn_mult"]) * std._spawn_ramp() * GameData.SPAWN_COUNT_SCALE / GameData.PACK_RATE_DIVISOR, GameData.PACK_MIN_RATE) * GameData.SPAWN_RATE_SCALE), "...and its rate counts packs")
	std.running = false


## Weapon traits never move the hero (feedback 13): the rapier's Lunge and the riot shield's
## Shield Charge reach further instead. An enemy held 190 px away (beyond the plain reach of both,
## 135 and 95 px) still gets hit, and the hero standing still stays exactly where it was.
func _trait_no_move() -> void:
	for pair in [["rapier", "lunge"], ["riot_shield", "charge"]]:
		var w = await _quiet_run(21)
		var p = w.player
		for id in p.weapons.keys():  # only the weapon under test
			p.remove_child(p.weapons[id])
			p.weapons[id].queue_free()
		p.weapons.clear()
		p.add_weapon(pair[0])
		var wp = p.weapons[pair[0]]
		wp.traits.append(pair[1])
		var spot: Vector2 = p.position + Vector2(190, 0)
		var e = w.spawn_enemy("skeleton", spot, false)
		var start: Vector2 = p.position
		var hurt := false
		var moved := 0.0
		var end: float = w.time + 5.0
		while w.time < end and w.running:
			await get_tree().physics_frame
			p.hp = p.max_hp
			moved = maxf(moved, p.position.distance_to(start))
			if e == null or not is_instance_valid(e) or e.dead:
				hurt = true
				e = w.spawn_enemy("skeleton", spot, false)
			else:
				hurt = hurt or e.hp < e.max_hp
				e.position = spot  # held in place
		_check(hurt, "%s with %s reaches an enemy 190 px away" % [pair[0], pair[1]])
		_check(moved < 0.5, "...without moving the hero (moved %.1f px)" % moved)


## The weapon trait redesign (feedback 19, 47): weapons cap at level 5 (WEAPON_MAX_LEVEL) and
## level-ups only give stats: no level-up, milestone or not, is ever a Weapon Trait pick.
func _trait_milestones() -> void:
	var w = await _start("standard", 24)
	var p = w.player
	_check(p.weapons.values()[0].max_level() == GameData.WEAPON_MAX_LEVEL and GameData.WEAPON_MAX_LEVEL == 5, "weapons cap at level 5")
	var any_trait := false
	for i in 200:
		for o in p.get_upgrade_options(3):
			any_trait = any_trait or o["kind"] == "trait"
	_check(not any_trait, "normal level-ups never offer weapon traits")
	p.xp_next = 5.0
	var trait_offers := 0
	for lv in range(2, 21):
		p.add_xp(p.xp_next)
		await _frames(1)
		if w.hud.mode != "level":
			break
		if w.is_trait_offer():
			trait_offers += 1
		w.hud.option_actions[0].call()
		await _frames(1)
	_check(trait_offers == 0 and w.trait_queue.is_empty() and p.level >= 18, "no level-up (6, 12, 18...) is a Weapon Trait pick (%d offers, reached level %d)" % [trait_offers, p.level])
	var wp0 = p.weapons.values()[0]
	wp0.level = wp0.max_level()
	var none_for_maxed := true
	for i in 100:
		for o in p.get_upgrade_options(3):
			if o["kind"] == "weapon" and o["id"] == wp0.id:
				none_for_maxed = false
	_check(none_for_maxed, "a maxed weapon is never offered another level")
	get_tree().paused = false


## HUD layout (feedback 24): the XP bar along the bottom edge with the level just above it; the
## version and the map's name top right, above the corner minimap (Test Lab) or the kills.
## Vault Guardian (feedback 58h, 74, 83): each camp size has one randomly chosen camp; clearing it earns
## that size's Vault Guardian, once, one alive at a time; it despawns, and a kill drops a Trait Chest.
func _vault() -> void:
	var w = await _quiet_run(31)
	w.time = 500.0
	await _frames(3)
	_check(w.vault_elite == null and w.vault_spawned == 0 and w.vault_pending == 0, "no Vault Guardian on a timer, whatever the clock says")
	var by_size := {}
	var chosen := {}  # size -> its Vault camp
	for c in w.camps.camps:
		if not by_size.has(c.size_id):
			by_size[c.size_id] = []
		by_size[c.size_id].append(c)
		if c.vault_camp:
			_check(not chosen.has(c.size_id), "%s: only one camp carries the Vault Guardian" % c.size_id)
			chosen[c.size_id] = c
	_check(chosen.size() == 3 and by_size.size() == 3, "each of the three sizes has one chosen camp (%d)" % chosen.size())
	var earning: Array = GameData.CAMP_ORDER.filter(func(sid): return chosen.has(sid))
	if earning.size() < 3:
		return
	var first: String = earning[0]
	var list: Array = by_size[first]
	for c in list:  # clearing every other camp of the size earns nothing
		if c != chosen[first]:
			c.state = "cleared"
			w.camps.on_camp_cleared(c)
	_check(w.vault_pending == 0 and w.vault_spawned == 0, "%s: clearing the other camps earns no Vault Guardian" % first)
	chosen[first].state = "cleared"
	w.camps.on_camp_cleared(chosen[first])
	await _frames(3)
	var v = w.vault_elite
	_check(v != null and v.elite and v.vault and w.vault_spawned == 1, "%s: clearing its chosen camp earns a Vault Guardian" % first)
	if v == null:
		return
	var plain = w.spawn_enemy(v.type_id, w.player.position + Vector2(0, 6000), true)
	_check(v.max_hp >= plain.max_hp * GameData.VAULT_HP_MULT * 0.99 and v.radius > plain.radius, "the Vault Guardian is %.1fx a plain elite's HP and bigger" % (v.max_hp / plain.max_hp))
	plain.dead = true
	plain.visible = false
	v.max_hp = 1e9  # (the hero must not kill it before the despawn check)
	v.hp = 1e9
	_check(v.camp == null, "it is no camp guard")
	# More clears of the same size earn nothing more
	w.camps.on_camp_cleared(chosen[first])
	_check(w.vault_pending == 0 and w.vault_spawned == 1, "clearing it again earns no more")
	# A second size earned while one is alive waits its turn
	var second: String = earning[1]
	chosen[second].state = "cleared"
	w.camps.on_camp_cleared(chosen[second])
	await _frames(3)
	_check(w.vault_pending == 1 and w.vault_spawned == 1, "only one Vault Guardian at a time (the next one waits)")
	# The first despawns when its time runs out, and the waiting one comes
	v.vault_t = 0.02
	await _frames(4)
	_check(not is_instance_valid(v) or v.dead, "an unkilled Vault Guardian despawns (running %s, paused %s)" % [w.running, get_tree().paused])
	var v2 = w.vault_elite
	_check(v2 != null and v2 != v and w.vault_spawned == 2 and w.vault_pending == 0, "the waiting Vault Guardian follows")
	# Killed: a Trait Chest (pid vault) and no plain elite chest
	if v2 != null:
		v2.position = w.player.position + Vector2(0, 3000)
		var chests0: int = w.pickups.filter(func(p): return p.kind == "trait_chest").size()
		var plain_chests0: int = w.pickups.filter(func(p): return p.kind == "chest").size()
		v2.take_damage(v2.max_hp * 10.0)
		await _frames(2)
		var tc: Array = w.pickups.filter(func(p): return p.kind == "trait_chest" and p.pid == "vault")
		_check(tc.size() == 1 and w.pickups.filter(func(p): return p.kind == "trait_chest").size() == chests0 + 1, "killing it drops a Trait Chest")
		_check(w.pickups.filter(func(p): return p.kind == "chest").size() == plain_chests0, "...and not a plain elite chest")
		_check(w.vault_elite == null, "the slot frees when it dies")
	# The third size
	var third: String = earning[2]
	chosen[third].state = "cleared"
	w.camps.on_camp_cleared(chosen[third])
	await _frames(3)
	_check(w.vault_spawned == 3 and w.vault_elite != null, "the third size earns the third (and last) Vault Guardian")


func _hud_layout() -> void:
	for mode in ["test", "standard"]:
		var w = await _start(mode, 23)
		await _frames(3)
		var h = w.hud
		var vp: Vector2 = h.root.size
		var bar: Rect2 = h.xp_bar.get_global_rect()
		# Headless runs use a dummy text server whose line heights are ~3x a real font's, so label
		# heights come from the layout (offsets) and font size, never from the rendered rect.
		var lv := Rect2(0.0, vp.y + h.level_label.offset_top, 124.0, h.level_label.offset_bottom - h.level_label.offset_top)
		w.player.xp = w.player.xp_next * 0.5 if w.player.xp_next < 1e8 else 0.0
		await _frames(2)
		var skinned: bool = h.level_label.get_parent() != h.root  # the terminal skin puts the level under the health bar
		_check(absf(bar.end.y - vp.y) < 1.0 and bar.size.x >= vp.x - 1.0 and (skinned or (lv.end.y <= bar.position.y + 1.0 and lv.position.y > vp.y - 80.0)),
			"%s: XP bar along the bottom (%s), the level just above it (%s)" % [mode, bar, lv])
		var info_ok: bool = h.version_label.text == GameData.version_text() and h.version_label.text.begins_with("v") and h.map_label.text == String(w.stage["name"])
		var info_bottom: float = h.version_label.get_global_rect().position.y + _text_height(h.version_label) + _text_height(h.map_label)
		var below: Rect2 = h.minimap_corner.get_global_rect() if h.minimap_corner != null else h.kills_label.get_global_rect()
		_check(info_ok and info_bottom <= below.position.y + 1.0, "%s: version %s and map %s top right, above the %s" % [mode, h.version_label.text, h.map_label.text, "minimap" if h.minimap_corner != null else "kills"])
		var near_bottom: bool = h.health_globe.get_global_rect().end.y <= bar.position.y + 1.0 and h.weapon_row.get_global_rect().end.y <= bar.position.y + 1.0
		_check(near_bottom, "%s: the health globe and weapons sit above the bar" % mode)


## A label's line height for layout checks: the rendered one in a real window, an estimate
## (font size x 1.4) under the headless dummy text server.
func _text_height(l: Label) -> float:
	if DisplayServer.get_name() == "headless":
		return float(l.get_theme_font_size("font_size")) * 1.4
	return l.get_global_rect().size.y


## Blocking is a chance (feedback 21): the Riot Shield blocks shots in its arc with
## SHIELD_BLOCK_CHANCE, rolled once per shot; Riot Wall covers every side at that same chance;
## the player's own Block Chance stat blocks any shot that would hit.
func _block_chance() -> void:
	var w = await _quiet_run(22)
	var p = w.player
	for id in p.weapons.keys():
		p.remove_child(p.weapons[id])
		p.weapons[id].queue_free()
	p.weapons.clear()
	p.add_weapon("riot_shield")
	var wp = p.weapons["riot_shield"]
	var Shot = load("res://scripts/run/enemy_bullet.gd")
	var fire := func(from_dir: Vector2) -> void:  # one shot at the hero; waits until it is gone
		p.invuln = 0.0
		p.hp = p.max_hp
		var b = Shot.new()
		b.setup(w, p.position + from_dir * 160.0, -from_dir * 700.0, 5.0)
		w.add_projectile(b)
		for k in 30:
			await get_tree().physics_frame
			if not is_instance_valid(b) or not w.enemy_bullets.has(b):
				break
	# Without Riot Wall, shots from behind the shield are never blocked by it
	wp.aim = Vector2.RIGHT
	var before: int = wp.blocked
	for i in 20:
		wp.aim = Vector2.RIGHT
		await fire.call(Vector2.LEFT)
	_check(wp.blocked == before, "the plain shield doesn't block shots from behind (%d)" % (wp.blocked - before))
	# Riot Wall: every side, but only about half the time (one roll per shot)
	wp.traits.append("wall")
	before = wp.blocked
	var n := 120
	for i in n:
		await fire.call(Vector2.from_angle(randf() * TAU))
	var rate := float(wp.blocked - before) / n
	_check(absf(rate - GameData.SHIELD_BLOCK_CHANCE) < 0.15, "Riot Wall blocks from every side at about %d%% (%d of %d)" % [roundi(GameData.SHIELD_BLOCK_CHANCE * 100.0), wp.blocked - before, n])
	# The player's Block Chance stat: shots that get through are blocked on its own roll
	p.remove_child(wp)
	wp.queue_free()
	p.weapons.clear()
	p.stats["block_chance"] = 1.0
	var hp0: float = p.max_hp
	var hurt := false
	for i in 10:
		await fire.call(Vector2.from_angle(randf() * TAU))
		hurt = hurt or p.hp < hp0
	_check(not hurt, "with 100% Block Chance no shot does damage")
	p.stats["block_chance"] = 0.0
	await fire.call(Vector2.UP)
	_check(p.hp < hp0, "with none, a shot hits")
	p._recalc()
	_check(float(p.stats["block_chance"]) == 0.0 and GameData.MOD_LABELS.has("block_chance"), "Block Chance is a player stat (0 by default, listed with the other stats)")


## Guards: wake on approach, patrol inside, aggro, leash home, pack away, come back, and clear.
func _guards() -> void:
	var w = await _quiet_run(10)
	w.time = 200.0
	var c = w.camps.spawn_camp("medium", w.player.position + Vector2(0, 16000))
	await _frames(2)
	_check(c.state == "asleep" and c.guards.is_empty(), "a far camp sleeps with no guards out")
	w.player.position = c.position + Vector2(0, c.layout["half"].y + 700.0)
	await _frames(3)
	var g: Array = GameData.CAMPS["medium"]["guards"]
	var n: int = c.guards.size()
	_check(c.state == "idle", "the camp wakes when you come within %d of its walls" % int(GameData.CAMP_WAKE_DIST))
	_check(n >= int(g[0]) + 1 and n <= int(g[1]) + 1, "Camp guards: %d (+1 elite)" % (n - 1))
	_check(c.guards.filter(func(e): return e.elite).size() == 1, "a Camp has one elite guard")
	var cap = c.guards.filter(func(e): return e.elite)[0]
	var plain = w.spawn_enemy(cap.type_id, c.position, true)
	_check(cap.max_hp >= plain.max_hp * 1.6 * 3.0 * 0.99, "the Captain is %.1fx a wave elite's HP" % (cap.max_hp / plain.max_hp))
	plain.dead = true
	plain.visible = false
	# An early raid: guards are built as if it were min_time, not the run clock.
	# Area Damage: x damage on aoe hits, nothing on direct ones.
	var wp = w.player.weapons.values()[0]
	var dummy = w.spawn_enemy("slime", c.position + Vector2(0, 5000), false, 1e6)
	await _frames(2)
	var h0: float = dummy.hp
	wp.aoe(dummy.position, 50.0, 100.0)
	var base_loss: float = h0 - dummy.hp
	w.player.generic_mods["area_damage_pct"] = 1.0
	w.player._recalc()
	h0 = dummy.hp
	wp.aoe(dummy.position, 50.0, 100.0)
	_check(absf((h0 - dummy.hp) - base_loss * 2.0) < base_loss * 0.05 + 0.01 and base_loss > 0.0, "Area Damage +100%% doubles an area hit (%.0f -> %.0f)" % [base_loss, h0 - dummy.hp])
	w.player.generic_mods.erase("area_damage_pct")
	w.player._recalc()
	dummy.dead = true
	dummy.visible = false
	var early = w.camps.spawn_camp("medium", w.player.position + Vector2(0, 20000))
	w.time = 47.0
	early._roll()
	early._wake()
	var guard = early.guards.filter(func(e): return not e.elite)[0]
	var base: float = float(GameData.ENEMIES[guard.type_id]["hp"]) * w._hp_mult()
	_check(guard.max_hp >= base * 2.0, "a Camp raided at 0:47 has guards %.1fx a wave enemy's HP" % (guard.max_hp / base))
	early._pack()
	await _frames(3)
	w.time = 200.0
	var all_guards := 0
	for cc in w.camps.camps:
		all_guards += cc.guards.size()
	_check(w.guard_count == all_guards and w.wave_count() == w.enemies.size() - w.prop_count - all_guards, "guards are counted apart from the wave cap")
	for e in c.guards:  # tough enough to survive the hero's gun through the test
		e.max_hp = 1e6
		e.hp = 1e6
	await _sim(w, 4.0)
	var inside: int = c.guards.filter(func(e): return c.inside(e.position)).size()
	_check(c.state == "idle" and inside == n, "idle guards stay inside the walls (%d / %d)" % [inside, n])
	var moved: int = c.guards.filter(func(e): return e.position.distance_to(c.position + e.home) > 1.0 or e.guard_t > 0.0).size()
	_check(moved > 0, "idle guards patrol")
	# Walk up to the walls: aggro.
	w.player.position = c.position + Vector2(0, c.layout["half"].y + 100.0)
	await _frames(3)
	_check(c.state == "alert" and c.alerts == 1, "coming close alerts the camp")
	var before := 0.0
	for e in c.guards:
		before += e.position.distance_to(w.player.position)
	await _sim(w, 2.5)
	var after := 0.0
	for e in c.guards:
		after += e.position.distance_to(w.player.position)
	_check(after < before * 0.8, "alerted guards come for you (%.0f -> %.0f avg)" % [before / n, after / n])
	# Run far away: they give up and go home.
	w.player.position = c.position + Vector2(0, c.layout["half"].y + GameData.CAMP_LEASH_DIST + 200.0)
	await _sim(w, GameData.CAMP_LEASH_TIME + 0.5)
	_check(c.state == "returning" or c.state == "idle", "guards leash back when you run (%s)" % c.state)
	await _sim(w, 16.0)
	inside = c.guards.filter(func(e): return c.inside(e.position)).size()
	_check(c.state == "idle", "...and settle down again (%s)" % c.state)
	_check(inside >= c.guards.size() - 1, "...back inside the walls (%d / %d)" % [inside, c.guards.size()])
	# Far away: packed; back again: the same guards return.
	var count: int = c.guards.size()
	w.player.position = c.position + Vector2(0, c.layout["half"].y + GameData.CAMP_PACK_DIST + 300.0)
	await _frames(3)
	_check(c.state == "asleep" and c.guards.is_empty() and c.roster.size() == count and w.guard_count == 0, "a calm camp is packed away when you're far")
	w.player.position = c.position + Vector2(0, c.layout["half"].y + 700.0)
	await _frames(3)
	_check(c.state == "idle" and c.guards.size() == count and w.guard_count == count, "...and its guards come back when you return")
	# Shooting a guard alerts the camp; killing them all clears it.
	c.guards[0].take_damage(1.0, Vector2.ZERO, false)
	await _frames(1)
	_check(c.state == "alert", "hitting a guard alerts the camp")
	for e in c.guards.duplicate():
		e.take_damage(e.hp + 10.0, Vector2.ZERO, false)
	await _frames(2)
	_check(c.state == "cleared" and w.guard_count == 0, "killing every guard clears the camp")
	_check(w.camps.summary()["medium"][0] >= 1, "the summary counts it as cleared")
	w.player.position = c.position + Vector2(0, 600)
	await _sim(w, 1.0)
	_check(c.state == "cleared" and c.guards.is_empty(), "a cleared camp stays empty")


func _pickups(w, kind: String) -> Array:
	return w.pickups.filter(func(p): return is_instance_valid(p) and p.kind == kind)


## A camp near the hero, awake, its guards' HP noted.
func _awake_camp(w, sid: String):
	var c = w.camps.spawn_camp(sid, w.player.position + Vector2(0, 16000))
	w.player.position = c.position + Vector2(0, c.layout["half"].y + 700.0)
	await _frames(3)
	return c


## Outpost -> Supply Cache (with a free level-up), Camp -> Trait Chest (its elite drops no chest),
## Stronghold -> Warchief -> Camp Chest. The first Outposts' Cache offers a new weapon instead of
## the level-up, and the chests also queue a weapon level (details in tests/lab_test.gd).
func _rewards() -> void:
	var w = await _quiet_run(11)
	w.time = 300.0
	# Outpost
	var c = await _awake_camp(w, "small")
	var g: Array = GameData.CAMPS["small"]["guards"]
	_check(c.guards.size() >= int(g[0]) and c.guards.size() <= int(g[1]), "Outpost guards: %d" % c.guards.size())
	for e in c.guards.duplicate():
		e.take_damage(e.hp + 10.0, Vector2.ZERO, false)
	await _frames(2)
	var caches := _pickups(w, "cache")
	_check(c.state == "cleared" and caches.size() == 1, "a cleared Outpost leaves a Supply Cache")
	if caches.size() == 1:
		var before: int = w.crystals_found
		w.player.position = caches[0].position
		await _frames(3)
		var got: int = w.crystals_found - before
		var lo: int = int(GameData.CAMP_CACHE_CRYSTALS[0]) + GameData.CAMP_CACHE_BONUS
		_check(got >= lo and got <= int(GameData.CAMP_CACHE_CRYSTALS[1]) + GameData.CAMP_CACHE_BONUS + 3, "the Supply Cache pays %d crystals" % got)
		_check(w.hud.mode == "level" and w.weapon_reward_open and w.offer.all(func(o): return o["kind"] == "weapon" and int(o["level"]) == 1), "...and a new weapon pick (the first Outposts)")
		if w.hud.mode == "level":
			w.hud.option_actions[0].call()
			await _frames(2)
		_check(w.player.weapons.size() == 2 and not w.weapon_reward_open, "...which adds a second weapon")
	# Camp: its elite drops no chest; clearing it leaves a Trait Chest
	c = await _awake_camp(w, "medium")
	var elite = c.guards.filter(func(e): return e.elite)[0]
	elite.take_damage(elite.hp + 10.0, Vector2.ZERO, false)
	await _frames(2)
	_check(_pickups(w, "chest").is_empty() and w.elite_kills >= 1, "the Camp's elite drops no elite chest")
	for k in 300:
		for e in c.guards.duplicate():
			if is_instance_valid(e) and not e.dead:
				e.take_damage(e.hp + 10.0, Vector2.ZERO, false)
		await _frames(1)
		if c.is_cleared():
			break
	await _frames(2)
	var tchests := _pickups(w, "trait_chest")
	_check(c.is_cleared() and tchests.size() == 1, "a cleared Camp leaves a Trait Chest")
	if tchests.size() == 1:
		var wp = w.player.weapons.values()[0]
		var traits_before: int = wp.traits.size()
		var lv_before: int = wp.level
		w.player.position = tchests[0].position
		await _frames(3)
		_check(w.hud.mode == "level" and w.hud.level_source == "chest" and w.is_trait_offer(), "the Trait Chest opens a Weapon Trait pick")
		if w.hud.mode == "level":
			var card := 0
			for i in w.offer.size():
				if w.offer[i]["id"] == wp.id:
					card = i
			w.hud.option_actions[card].call()  # the weapon...
			await _frames(1)
			w.hud.option_actions[0].call()  # ...then its trait
			await _frames(2)
		_check(wp.traits.size() == traits_before + 1 and wp.level == lv_before and w.trait_queue.is_empty(), "...giving that weapon its next trait (no level)")
		_check(not w.weapon_reward_open and w.weapon_reward_queue.is_empty() and not get_tree().paused, "...and play resumes (no weapon level: only elites give those)")
	# Stronghold: the Warchief
	c = await _awake_camp(w, "large")
	var chiefs: Array = c.guards.filter(func(e): return "warchief" in e)
	_check(chiefs.size() == 1, "a Stronghold has its Warchief")
	if chiefs.is_empty():
		return
	var chief = chiefs[0]
	var strongest: Dictionary = GameData.ENEMIES[w._pick_type(true)]
	var elite_hp: float = float(strongest["hp"]) * w._hp_mult() * 14.0 * w.mod_hp_mult()
	print("WARCHIEF: %s hp %.0f (elite %.0f, boss %.0f), radius %.0f, damage %.1f" % [chief.title_name, chief.max_hp, elite_hp, float(w.boss_def["hp"]), chief.radius, chief.damage])
	_check(chief.max_hp > elite_hp and chief.max_hp <= float(w.boss_def["hp"]) * GameData.WARCHIEF["hp_cap"] + 1.0, "the Warchief sits between an elite and the boss")
	_check(chief.position.distance_to(c.position + c.chief_home()) < 20.0, "the Warchief waits in its yard")
	chief.max_hp = 1e7
	chief.hp = 1e7
	w.player.position = c.position + Vector2(0, c.layout["half"].y + 120.0)
	await _sim(w, 14.0)
	print("WARCHIEF attacks: %s" % chief.attack_log)
	_check(c.state == "alert" and chief.attack_log.size() >= 2, "the alerted Warchief uses its attacks")
	chief.position = c.position + c.chief_home()  # back in its yard, out of the hero's magnet range
	chief.take_damage(chief.hp + 10.0, Vector2.ZERO, false)
	await _frames(2)
	_check(_pickups(w, "camp_chest").size() == 1, "the Warchief drops a Camp Chest")
	_check(_pickups(w, "crystal").size() >= GameData.CAMP_CHIEF_CRYSTALS, "...and a burst of crystals")
	_check(c.state == "cleared", "the Warchief's death clears the Stronghold at once")
	var routed: Array = w.enemies.filter(func(e): return is_instance_valid(e) and not e.dead and e.camp == c)
	_check(not routed.is_empty() and routed.all(func(e): return e.flee_t > 0.0), "...and the guards left standing flee")
	w.player.position = c.position + Vector2(0, 4000.0)  # out of the way: nothing here should hurt or hold the hero
	await _sim(w, GameData.CAMP_FLEE_TIME[1] + 1.0)
	_check(routed.all(func(e): return not is_instance_valid(e) or e.dead), "...then vanish")


## F12 debug (spawn a camp ahead, clear the nearest) and the results screen's camps line.
func _debug_and_results() -> void:
	var w = await _quiet_run(14)
	w.player.position += Vector2(0, 16000)
	w.player.facing = Vector2.RIGHT
	var n: int = w.camps.camps.size()
	var c = w.camps.debug_spawn("medium")
	await _frames(2)
	_check(w.camps.camps.size() == n + 1 and not c.outer_rect().has_point(w.player.position), "debug: a camp spawns just ahead of the hero")
	w.camps.clear_nearest()
	await _frames(2)
	_check(c.state == "cleared", "debug: Clear nearest camp clears it")
	var cs: Dictionary = w.camps.summary()
	_check(cs["medium"][0] == 1 and cs["medium"][1] == GameData.CAMPS["medium"]["count"] + 1, "the summary counts cleared / total per size")
	for p in _pickups(w, "chest"):  # the elite's chest from the clear: not now
		w.pickups.erase(p)
		p.queue_free()
	await _frames(2)
	w.abandon_run()
	await _frames(3)
	var text := ""
	for l in w.hud.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			text += l.text + " | "
	_check("Camps cleared" in text and ("medium 1/%d" % (GameData.CAMPS["medium"]["count"] + 1)) in text, "the results screen shows Camps cleared per size")
	get_tree().paused = false


func _tab() -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_TAB
		ev.physical_keycode = KEY_TAB
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await _frames(1)
	await _frames(1)


## The Tab map (Test Lab): toggles, shows every camp where it is, steps aside for menus, and
## the camps have no edge arrows.
func _map() -> void:
	var w = await _quiet_run(15)
	var m = w.hud.minimap
	_check(m != null and not m.visible, "Test Lab runs have the map, closed at first")
	if m == null:
		return
	var mc = w.hud.minimap_corner
	await _frames(2)
	_check(mc != null and mc.visible and mc.corner and mc.size.is_equal_approx(Vector2(mc.CORNER_SIZE, mc.CORNER_SIZE)), "a corner minimap shows while the big map is closed")
	if mc != null:
		var r: Rect2 = mc.get_global_rect()
		_check(r.end.x <= w.hud.root.size.x and r.position.y < 60.0 and r.position.x > w.hud.root.size.x - 260.0, "...in the top-right corner")
		_check(w.hud.kills_label.get_global_rect().position.y >= r.end.y, "kills and crystals sit below it")
		_check(mc.to_map(w.player.global_position).is_equal_approx(mc.size / 2.0) and mc.map_scale > m.map_scale, "it centers on the hero, closer in than the big map")
	await _tab()
	_check(m.open and m.visible and not get_tree().paused, "Tab opens the map; the run keeps going")
	_check(mc == null or not mc.visible, "the corner minimap hides while the big map is open")
	var c = w.camps.camps[0]
	var expect: Vector2 = m.size / 2.0 + (c.global_position - w.player.global_position) * m.SCALE
	_check(m.to_map(c.global_position).is_equal_approx(expect), "camps are placed on the map around the hero")
	var on_map := 0
	for cc in w.camps.camps:
		if m._inside(m.to_map(cc.global_position)):
			on_map += 1
	_check(on_map >= w.camps.camps.size() - 2, "almost every camp fits on the map (%d / %d)" % [on_map, w.camps.camps.size()])
	# Fog: camps always show; a shrine you haven't been near doesn't, until you go near it.
	var far_shrine = null
	for s in w.shrines:
		if s.global_position.distance_to(w.player.global_position) > m.REVEAL + m.EXPLORE_CELL * 1.5:
			far_shrine = s
			break
	_check(m.is_explored(w.player.global_position), "the ground around the hero is explored")
	if far_shrine != null:
		_check(not m.is_explored(far_shrine.global_position), "a far shrine starts unexplored (hidden on the map)")
		var back: Vector2 = w.player.position
		w.player.position = far_shrine.global_position + Vector2(300, 0)
		await _frames(20)
		_check(m.is_explored(far_shrine.global_position), "walking near it reveals it")
		w.player.position = back
		await _frames(2)
	await _tab()
	_check(not m.open and not m.visible, "Tab closes it")
	await _tab()
	w.request_level_up()
	await _frames(2)
	_check(not m.open, "a level-up closes the map")
	await _tab()
	_check(not m.open and w.hud.mode == "level", "Tab does nothing while a menu is up")
	w.hud.option_actions[0].call()
	await _frames(2)
	var src := FileAccess.get_file_as_string("res://scripts/run/offscreen_indicators.gd")
	_check(not "_camp_arrows" in src and not "camps.camps" in src, "camps have no edge arrows")
	w.running = false


## Shots and walls: your shot stops at the palisade (the enemy behind it is unhurt), the same
## shot in the open hits, and an enemy's shot can't come through the wall at you either.
func _shots() -> void:
	var w = await _quiet_run(16)
	for wp in w.player.weapons.values():
		wp.process_mode = Node.PROCESS_MODE_DISABLED  # only the shots this test fires
	var c = await _awake_camp(w, "medium")
	c.frozen = true
	for g in c.guards:
		g.dead = true
		g.visible = false
	w.enemies_dirty = true
	await _frames(2)
	# A long stretch of wall facing down (the bottom side), the hero below it.
	var wall: Dictionary = {}
	for wl in c.layout["walls"]:
		if wl["horizontal"] and wl["rect"].position.y > 0.0 and wl["rect"].size.x >= 200.0:
			wall = wl
	_check(not wall.is_empty(), "a long bottom wall to shoot at")
	if wall.is_empty():
		return
	var mid: Vector2 = c.position + wall["rect"].get_center()
	w.player.position = mid + Vector2(0, 160)
	var target = w.spawn_enemy("brute", mid + Vector2(0, -90), false)  # just inside the wall
	target.speed = 0.0
	target.ability = ""  # no charging at the hero
	target.ab = {}
	target.max_hp = 1e6
	target.hp = 1e6
	await _frames(2)
	var wp = w.player.weapons.values()[0]
	var hits0: int = w.wall_hits
	var p = wp.spawn_projectile(w.player.position, Vector2(0, -600), 10.0, 1, 1.0, 4.0, Color.WHITE, 5)
	await _frames(40)
	_check(target.hp == 1e6, "a shot at an enemy behind the wall doesn't reach it")
	_check(w.wall_hits > hits0 and not is_instance_valid(p), "the wall stops the shot (%d stopped)" % (w.wall_hits - hits0))
	# The same shot with no wall in the way does hit.
	target.position = w.player.position + Vector2(300, -10)
	await _frames(2)
	wp.spawn_projectile(w.player.position, Vector2(600, 0), 10.0, 1, 1.0, 4.0, Color.WHITE, 5)
	await _frames(40)
	_check(target.hp < 1e6, "in the open the same shot hits")
	# An enemy shot from inside, at the hero outside: the wall takes it.
	var hp0: float = w.player.hp
	var hits1: int = w.wall_hits
	var b = load("res://scripts/run/enemy_bullet.gd").new()
	b.setup(w, mid + Vector2(0, -90), Vector2(0, 300), 25.0)
	w.add_projectile(b)
	await _frames(60)
	_check(w.player.hp == hp0 and w.wall_hits > hits1, "enemy shots can't come through walls either (hp %.0f -> %.0f, stopped %d)" % [hp0, w.player.hp, w.wall_hits - hits1])
	w.running = false


func _standard() -> void:
	var w = await _start("standard", 9)  # (feedback 29: camps and the map moved into MRL-Survivors)
	_check(w.camps != null and w.obstacles != null and w.camps.camps.size() > 0, "MRL-Survivors runs have enemy camps (%d)" % (w.camps.camps.size() if w.camps != null else 0))
	_check(w.hud.minimap != null and w.hud.minimap_corner != null and w.hud.minimap_corner.visible, "...and the Tab map and corner minimap")
	w.abandon_run()
	await _frames(3)
	var text := ""
	for l in w.hud.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			text += l.text + " | "
	_check("Camps cleared" in text, "MRL-Survivors results have the camps line")
	get_tree().paused = false
	w.running = false


## TODO 139: standing in a gateway, chasers come to you instead of running to a corner.
func _gateway() -> void:
	var w = await _start("standard", 31)
	var c = w.camps.camps[0]
	var bad := []
	for g in c.layout["gates"]:
		var n: Vector2 = g["normal"]
		var target: Vector2 = c.position + g["center"]
		for k in 24:  # chasers on a ring outside the walls
			var e: Vector2 = c.position + Vector2.from_angle(TAU * k / 24.0) * (c.radius() + 60.0)
			var at := e
			for step in 700:  # (the long way round a Stronghold is ~3400 px)
				var goal: Vector2 = c.steer(at, target)
				at += at.direction_to(goal) * 8.0
				at = w.obstacles.resolve(at, 14.0)
				if at.distance_to(target) < 30.0:
					break
			if at.distance_to(target) >= 30.0:
				bad.append([g["normal"], k, at - target])
	_check(bad.is_empty(), "chasers reach a player standing in a gateway (%d stuck: %s)" % [bad.size(), str(bad.slice(0, 3))])


## TODO 141 / 142: every shaped template is walkable, deeper sections are shut until the guards
## before them are dead, and chasers find their way through.
func _sections() -> void:
	var w = await _start("test", 12)
	_check(w.camp_sections, "the Test Lab builds shaped camps")
	var Shapes = load("res://scripts/run/camps/camp_shapes.gd")
	var want := {"small": 1, "medium": 2, "large": 3}
	var n := 0
	for sid in want:
		for pick in Shapes.TEMPLATES[sid].size():
			for turn in 3:
				var first: int = w.obstacles.rects.size()
				var c = w.camps.spawn_camp(sid, Vector2(40000 + 4000 * n, 40000))
				n += 1
				c.frozen = true
				var L: Dictionary = Shapes.build(sid, [3, 4], pick)
				c.layout = L  # this exact template
				for i in range(first, w.obstacles.rects.size()):  # drop the random layout's fences
					w.obstacles.disable(i)
				c.obstacles_reset(w.obstacles)
				_check(L["sections"].size() == want[sid] and L["sections"].all(func(s): return s.size() >= 4),
					"%s %d: %d sections with room for guards (%s)" % [sid, pick, want[sid], str(L["sections"].map(func(s): return s.size()))])
				for level in want[sid]:
					c.open_level = level
					c.flow.clear()
					var lost := 0
					var shut := 0
					for gate in L["gates"]:
						var from: Vector2 = c.position + gate["outside"]
						for sec in want[sid]:
							var list: Array = L["sections"][sec]
							var goal: Vector2 = c.position + list[(turn * 7) % list.size()]
							var at := from
							for step in 900:
								var way: Vector2 = c.steer(at, goal)
								at = w.obstacles.resolve(at + at.direction_to(way) * 7.0, 13.0)
								if at.distance_to(goal) < 45.0:
									break
							var got := at.distance_to(goal) < 45.0
							if sec <= level and not got:
								lost += 1
							elif sec > level and got:
								shut += 1
					_check(lost == 0 and shut == 0, "%s %d, open to %d: chasers reach open sections only (%d lost, %d leaked)" % [sid, pick, level, lost, shut])
					if level + 1 < want[sid]:
						for i in L["inner_gates"].size():
							if int(L["inner_gates"][i]["level"]) == level + 1:
								w.obstacles.disable(c.gate_ids[i])
	# Guards: one section at a time
	var g = w.camps.spawn_camp("large", w.player.position + Vector2(0, 16000))
	w.player.position = g.position + Vector2(0, g.layout["half"].y + 700.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	var total: int = g.guards.size() + g.roster.size()
	_check(g.open_level == 0 and g.guards.size() > 0 and g.roster.size() > 0, "a Stronghold puts out its yard guards first (%d of %d)" % [g.guards.size(), total])
	for section in 3:
		var before: int = g.open_level
		for e in g.guards.duplicate():
			e.take_damage(e.hp + 1e6, Vector2.ZERO, false)
		await get_tree().physics_frame
		await get_tree().physics_frame
		if section < 2:
			_check(g.open_level == before + 1 and g.guards.size() > 0, "gate %d opens when its guards die, and the next ones come out" % (section + 1))
	_check(g.is_cleared(), "killing the last section clears the camp")


## TODO 144: a hero on one side of a hut, tent or crate stack doesn't leave chasers pressed
## against the other; in plain and shaped camps, inside and from outside.
func _behind_buildings() -> void:
	for mode in ["standard", "test"]:
		var w = await _start(mode, 31)
		var tried := 0
		var bad := []
		for i in 8:
			var sid: String = ["small", "medium", "large"][i % 3]
			var c = w.camps.spawn_camp(sid, Vector2(60000 + 4000 * i, 60000))
			c.frozen = true
			c.open_level = 2
			for id in c.gate_ids:
				w.obstacles.disable(id)
			for b in c.layout["buildings"]:
				var r: Rect2 = b["rect"]
				for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					for rad in [13.0, 18.0]:
						var reach: float = absf((r.size * d).x + (r.size * d).y) * 0.5
						var goal: Vector2 = c.position + r.get_center() + d * (reach + 34.0)
						var at: Vector2 = c.position + r.get_center() - d * (reach + 40.0)
						if w.obstacles.blocked(goal, rad) or w.obstacles.blocked(at, rad):
							continue  # no room on that side
						tried += 1
						for step in 600:
							var way: Vector2 = w.camps.steer(at, goal)
							at = w.obstacles.resolve(at + at.direction_to(way) * 6.0, rad)
							if at.distance_to(goal) < 40.0:
								break
						if at.distance_to(goal) >= 40.0:
							bad.append([sid, b["kind"], d, rad])
		_check(bad.is_empty() and tried > 50, "%s camps: chasers walk round buildings (%d of %d stuck: %s)" % [mode, bad.size(), tried, str(bad.slice(0, 4))])
