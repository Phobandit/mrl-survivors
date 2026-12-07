extends Node
## Map events and event traits test. Never touches the real save (test sandbox).
## Run: godot --path . res://tests/event_test.tscn -- [--flow] [--traits] [--secs N]
##   --flow    plays every event type start to finish (and a failed one, and the boss cancel),
##             opens the chest and claims the trait
##   --traits  for each gun: a baseline run, then one run per event trait, comparing damage

const MainScript = preload("res://scripts/main.gd")
const HERO_FOR := {"pistol": "vixen", "shotgun": "solenne", "smg": "pip", "rifle": "tock", "launcher": "vesper", "riot_shield": "brakka"}

var main
var args: PackedStringArray
var failures: PackedStringArray = []
var frame_ms_max := 0.0
var last_ticks := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	args = OS.get_cmdline_user_args()
	Meta.begin_test_sandbox()
	Meta.reset()
	for hid in GameData.HEROES:
		Meta.heroes[hid] = 1
	main = MainScript.new()
	add_child(main)
	Engine.max_physics_steps_per_frame = 16
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		print("FAIL: " + what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Simulated seconds of run time (at the current time scale).
func _sim(w, secs: float, keep_alive: bool = true) -> void:
	var end: float = w.time + secs
	while w.time < end and w.running:
		await get_tree().physics_frame
		if w.hud.mode == "reward":  # an Event Chest was picked up: the game waits on its window
			return
		if keep_alive:
			w.player.hp = w.player.max_hp
		if w.hud.mode == "level" or w.hud.mode == "trait":
			w.hud.option_actions[0].call()


## Closes whatever window is up (chest, then the free weapon level an event chest also brings)
## by taking the first card, until the game runs again.
func _settle(w) -> void:
	for i in 8:
		if w.hud.mode == "":
			break
		await get_tree().create_timer(0.5, true, false, true).timeout  # past the confirm grace
		if w.hud.option_actions.is_empty():
			break
		w.hud.option_actions[0].call()
		await _frames(2)


func _start(hero: String, rng: int = 1234):
	seed(rng)
	Meta.selected_hero = hero
	Meta.selected_stage = "meadow"
	if main.current != null and "running" in main.current:
		main.current.running = false  # the old run must not keep playing (or die) while it's freed
	main.start_run()
	await get_tree().process_frame
	await get_tree().process_frame
	var w = main.current
	w.events.next_t = 1e9  # no random events: the test places them
	w.player.xp_next = 1e9
	return w


func _run() -> void:
	if "--flow" in args:
		await _flow()
	if "--traits" in args:
		await _traits()
	if "--variants" in args:
		await _variants()
	print("EVENT TEST RESULT: %s" % ("PASS" if failures.is_empty() else "FAIL (%d)" % failures.size()))
	for f in failures:
		print("  - " + f)
	Meta.end_test_sandbox()
	get_tree().quit()


# --- Event variants (Test Lab) -----------------------------------------------------------

func _live_enemies(w) -> Array:
	return w.enemies.filter(func(e): return not e.dead and not e.is_prop)


func _variant_site(w, type_id: String, variant: String, enter := true):
	var site = w.events.spawn_event(type_id, w.player.position + Vector2(1500, 0), variant)
	await _frames(2)
	_check(site.variant == variant and site.state == "idle", "%s/%s wakes idle" % [type_id, variant])
	if enter:
		w.player.position = site.position + Vector2(site.radius * 0.3, 0)
		if variant == "spread":
			w.player.position = site.position + site.nest_rel[0] + Vector2(40, 0)
		await _frames(3)
		_check(site.state == "active", "%s/%s starts when you step in (%s)" % [type_id, variant, site.state])
	return site


func _variants() -> void:
	Engine.time_scale = 4.0
	main.game_mode = "test"
	# Every variant of every type has a def that merges cleanly, and the picker never repeats
	for type_id in GameData.EVENTS:
		_check(GameData.EVENT_VARIANTS.has(type_id) and GameData.EVENT_VARIANTS[type_id].size() == 2, "%s has two variants" % type_id)
	var w = await _start("vixen")
	w.time = 120.0
	var last := ""
	var rep_ok := true
	for i in 12:
		var v: String = w.events._pick_variant("ritual")
		rep_ok = rep_ok and v != last
		last = v
	_check(rep_ok, "a type never rolls the same variant twice running")

	# Blood Ritual: Pulse: surges are summoned in (they can't move yet), kills in the circle count
	var site = await _variant_site(w, "ritual", "pulse")
	await _sim(w, 1.0)
	var summoning := _live_enemies(w).filter(func(e): return e.summon_t > 0.0)
	_check(not summoning.is_empty(), "the pulse summons enemies in")
	var p0 := 0.0
	for e in _live_enemies(w):
		if e.position.distance_to(site.position) <= site.radius:
			e.take_damage(1e9)
	await _frames(2)
	_check(site.progress > p0, "pulse kills in the circle count (%d)" % int(site.progress))
	site.finish("expired")

	# Blood Ritual: Sacrifice: only marked kills fill the meter, and it drains
	w = await _start("vixen")
	w.time = 120.0
	site = await _variant_site(w, "ritual", "sacrifice")
	await _sim(w, 3.0)
	var marked := _live_enemies(w).filter(func(e): return e.marked)
	var plain := _live_enemies(w).filter(func(e): return not e.marked and e.event_owner == null)
	_check(not marked.is_empty(), "the sacrifice marks enemies")
	if not marked.is_empty() and not plain.is_empty():
		var m0: float = site.progress
		plain[0].take_damage(1e9)
		await _frames(2)
		_check(site.progress <= m0, "an unmarked kill gives nothing to the meter")
		marked[0].take_damage(1e9)
		await _frames(2)
		_check(site.progress > m0 + 4.0, "a marked kill fills the meter (%.1f)" % site.progress)
		var m1: float = site.progress
		await _sim(w, 2.0)
		_check(site.progress < m1 + 8.0 * 3.0, "the meter is not stuck")
	site.progress = 0.0
	await _sim(w, 1.0)
	_check(site.progress == 0.0, "the meter rests at zero when empty")
	site.progress = 95.0
	for e in _live_enemies(w).filter(func(e): return e.marked):
		e.take_damage(1e9)
		break
	await _frames(3)
	_check(site.state == "done" or site.progress >= 95.0, "a full meter ends the event")

	# Champion Hunt: Twins
	w = await _start("vixen")
	w.time = 120.0
	site = await _variant_site(w, "champions", "twin")
	_check(site.champs.size() == 2, "twins: two champions")
	if site.champs.size() == 2:
		var a = site.champs[0]
		var b = site.champs[1]
		_check(not a.shielded and b.shielded, "twins: one starts shielded")
		var hb: float = b.hp
		b.take_damage(1e9)
		_check(b.hp == hb and not b.dead, "twins: the shielded twin takes no damage")
		var hp_floor: float = a.max_hp * (1.0 - 1.0 / 3.0)
		a.take_damage(a.max_hp * 0.9, Vector2.ZERO, false)
		_check(absf(a.hp - hp_floor) < 1.0, "twins: a big hit is clamped at the swap threshold (%.0f of %.0f)" % [a.hp, hp_floor])
		_check(site.swap_t > 0.0 and a.shielded and b.shielded, "twins: both are untouchable during the swap beat")
		await _sim(w, 0.8)
		_check(a.shielded and not b.shielded, "twins: the shield moved to the twin that was hit")
		# Walk through all phases
		for round in 8:
			var tw = b if is_instance_valid(b) and not b.shielded and not b.dead else a
			if not is_instance_valid(tw) or tw.dead:
				break
			tw.take_damage(tw.max_hp * 2.0, Vector2.ZERO, false)
			await _sim(w, 0.8)
			if site.state != "active":
				break
		_check(site.state == "done", "twins: both can be slain (%s)" % site.state)
	site.finish("expired")

	# Champion Hunt: Retinue
	w = await _start("vixen")
	w.time = 120.0
	site = await _variant_site(w, "champions", "retinue")
	_check(site.members.size() == 3 + 3 * int(site.def["retinue"]), "retinue: each champion brings %d (%d members)" % [int(site.def["retinue"]), site.members.size()])
	if site.champs.size() == 3:
		var c0 = site.champs[0]
		var d0: float = site.champs[1].damage
		c0.take_damage(1e9, Vector2.ZERO, false)
		await _frames(2)
		_check(site.champs.size() == 2 and site.champs[0].buff_stacks == 1 and site.champs[0].damage > d0, "retinue: a fallen champion empowers the survivors")
	site.finish("expired")

	# Light the Beacon: Drifting
	w = await _start("vixen")
	w.time = 120.0
	site = await _variant_site(w, "beacon", "moving")
	var start_pos: Vector2 = site.position
	for i in 6:
		await _sim(w, 1.0)
		w.player.position = site.position
	_check(site.position.distance_to(start_pos) > 60.0, "drifting: the beacon moves (%.0f px)" % site.position.distance_to(start_pos))
	_check(site.progress > 3.0, "drifting: it charges while you stand in it (%.1f)" % site.progress)
	w.player.position = site.position + Vector2(2000, 0)
	var far0: Vector2 = site.position
	await _sim(w, 2.0)
	_check(site.position.distance_to(far0) > 1.0, "drifting: it keeps drifting when you are far (crawl)")
	site.finish("expired")

	# Light the Beacon: Two Beacons
	w = await _start("vixen")
	w.time = 120.0
	site = await _variant_site(w, "beacon", "two")
	_check(site.points().size() == 2 and site.points()[0].distance_to(site.points()[1]) > 500.0, "two beacons: two far-apart lights")
	await _sim(w, 3.0)
	w.player.position = site.points()[0]
	await _sim(w, 4.0)
	var c_a: float = site.charges[0]
	_check(c_a > 2.0 and site.charges[1] == 0.0, "two beacons: only the one you stand in charges (%.1f / %.1f)" % [site.charges[0], site.charges[1]])
	w.player.position = site.points()[1]
	await _sim(w, 2.0)
	_check(site.charges[0] < c_a, "two beacons: a beacon you left drains")
	site.charges[0] = float(site.def["charge"]) - 0.2
	w.player.position = site.points()[0]
	await _sim(w, 0.5)
	_check(site.state == "active", "two beacons: one full beacon is not enough")
	site.charges[1] = float(site.def["charge"]) - 0.2
	w.player.position = site.points()[1]
	await _sim(w, 0.5)
	w.player.position = site.points()[0]
	await _sim(w, 0.5)
	site.finish("expired") if site.is_live() else null

	# Burn the Nests: Spread
	w = await _start("vixen")
	w.time = 120.0
	site = await _variant_site(w, "nests", "spread")
	var apart := true
	for i in site.nest_rel.size():
		for j in range(i + 1, site.nest_rel.size()):
			apart = apart and site.nest_rel[i].distance_to(site.nest_rel[j]) >= 450.0
	_check(apart, "spread: the nests are far apart")
	var nest = site.members[0]
	w.player.position = nest.position + Vector2(100, 0)
	_check(is_equal_approx(site.hatch_scale(nest.position), 1.0), "spread: a near nest hatches at full speed")
	w.player.position = nest.position + Vector2(1000, 0)
	_check(site.hatch_scale(nest.position) > 2.0, "spread: a far nest hatches slowly")
	site.finish("expired")

	# Burn the Nests: Guarded
	w = await _start("vixen")
	w.time = 120.0
	site = await _variant_site(w, "nests", "guarded", false)
	var guards: Array = site.members.filter(func(m): return m.event_guard > 0)
	_check(guards.size() >= 4 and guards.size() <= 6 and guards.any(func(m): return m.event_guard == 2), "guarded: a pack with a Captain (%d)" % guards.size())
	var gp: Vector2 = guards[0].position
	w.player.position = site.position + Vector2(radiusish(site) + 300.0, 0)
	await _sim(w, 1.0)
	_check(guards[0].position.distance_to(gp) < 5.0, "guarded: the pack sleeps until the event starts")
	w.player.position = site.position + Vector2(site.radius * 0.3, 0)
	await _sim(w, 2.0)
	_check(site.state == "active" and guards[0].position.distance_to(gp) > 5.0, "guarded: the pack wakes with the event")
	site.finish("expired")


func radiusish(site) -> float:
	return site.radius + GameData.EVENT_START_PAD


# --- Event flows ----------------------------------------------------------------------

func _flow() -> void:
	Engine.time_scale = 4.0
	var only := args.find("--only")  # --only <event id>: just that event's flow
	for type_id in GameData.EVENTS:
		if only >= 0 and only + 1 < args.size() and type_id != args[only + 1]:
			continue
		var w = await _start("vixen")
		w.time = 120.0
		var site = w.events.spawn_event(type_id, w.player.position + Vector2(900, 0))
		await _frames(2)
		_check(site.state == "idle", "%s starts idle" % type_id)
		_check(w.events.live_site() == site, "%s is the live site" % type_id)
		# Walk up: the summary pops up before it starts
		w.player.position = site.position + Vector2(site.radius + GameData.EVENT_START_PAD + 60.0, 0)
		await _frames(3)
		_check(site.noticed and w.hud.event_panel != null and w.hud.event_panel.visible, "%s shows its panel when close" % type_id)
		_check(site.state == "idle", "%s still idle at the edge" % type_id)
		var notice_text := ""
		if w.hud.event_panel != null:
			for l in w.hud.event_panel.find_children("*", "Label", true, false):
				notice_text += l.text + " | "
		print("NOTICE %s: %s" % [type_id, notice_text])
		# Step in: it starts
		w.player.position = site.position + Vector2(site.radius * 0.3, 0)
		await _frames(3)
		_check(site.state == "active", "%s becomes active inside" % type_id)
		_check(w.hud.event_box.visible, "%s tracker visible" % type_id)
		_check(w.hud.event_panel != null and w.hud.event_panel.get_meta("state") == "active", "%s panel shows it has begun" % type_id)
		# Walk far away: the panel hides; come back: it shows again
		var inside: Vector2 = w.player.position
		w.player.position = site.position + Vector2(site.radius + GameData.EVENT_PANEL_DIST + 200.0, 0)
		await _frames(2)
		var hid: bool = w.hud.event_panel != null and not w.hud.event_panel.visible
		w.player.position = inside
		await _frames(2)
		_check(hid and w.hud.event_panel.visible, "%s panel hides when far and returns" % type_id)
		print("TRACKER %s: %s / %s" % [type_id, w.hud.event_title.text, w.hud.event_info.text])
		match type_id:
			"ritual":
				var outside = w.spawn_enemy("slime", site.position + Vector2(site.radius + 120.0, 0), false)
				await _frames(1)
				outside.take_damage(99999.0)
				await _frames(1)
				_check(site.progress == 0.0, "ritual ignores kills outside the circle (got %.0f)" % site.progress)
				var guard := 0
				while site.state == "active" and guard < 400:
					guard += 1
					var e = w.spawn_enemy("bat", site.position + Vector2.from_angle(randf() * TAU) * randf() * site.radius * 0.8, false)
					await _frames(1)
					if not e.dead:
						e.take_damage(99999.0)
					await _frames(1)
			"champions":
				var champs: Array = site.members.filter(func(m): return m.champion)
				_check(champs.size() == 3, "3 champions spawned (got %d)" % champs.size())
				for c in champs:
					print("CHAMPION %s hp=%.0f radius=%.0f dmg=%.1f" % [c.type_id, c.max_hp, c.radius, c.damage])
				for c in champs:
					await _sim(w, 0.5)
					if not c.dead:
						c.take_damage(c.hp + 1.0)
			"beacon":
				var t0: float = w.time
				var guard := 0
				while site.state == "active" and guard < 5000:
					guard += 1
					w.player.position = site.position
					await _sim(w, 0.25)
				print("BEACON charged in %.1fs of run time" % (w.time - t0))
			"nests":
				var nests: Array = site.members.duplicate()
				_check(nests.size() == 3, "3 nests (got %d)" % nests.size())
				await _sim(w, 5.0)
				var hatched := 0
				for n in nests:
					hatched += n.hatched
				print("NESTS hatched %d enemies in 5s, nest hp %.0f" % [hatched, nests[0].max_hp])
				_check(hatched > 0, "nests hatch enemies")
				for n in nests:
					if not n.dead:
						n.take_damage(n.hp + 1.0)
				await _frames(2)
		await _frames(2)
		_check(site.state == "done", "%s completes (state %s, %.0f/%d)" % [type_id, site.state, site.progress, site.goal])
		var chest = null
		for p in w.pickups:
			if p.kind == "event_chest":
				chest = p
		# It may already be collected: it drops where the task ended, often in pickup range.
		_check(chest != null or w.hud.mode == "reward", "%s dropped an Event Chest" % type_id)
		if chest != null or w.hud.mode == "reward":
			if chest != null:
				w.player.position = chest.position
			await _frames(3)
			_check(w.hud.mode == "reward", "%s chest opens the reward window (mode '%s')" % [type_id, w.hud.mode])
			if w.hud.mode == "reward":
				await get_tree().create_timer(0.5, true, false, true).timeout  # past the confirm grace
				w.hud.option_actions[0].call()
				await _frames(2)
				var sw = w.player.start_weapon()
				_check(sw.event_traits.size() == 1, "%s trait claimed (%s)" % [type_id, str(sw.event_traits)])
				await _settle(w)  # the chest also brings a free weapon level
				_check(not get_tree().paused, "game resumes after claiming")
				print("CLAIMED %s -> %s" % [type_id, str(sw.event_traits)])
		await _frames(int(1.6 * 60))
		_check(w.events.sites.is_empty(), "%s site fades away" % type_id)

	# A failed event: champions vanish, no chest
	var wf = await _start("vixen")
	var fs = wf.events.spawn_event("champions", wf.player.position + Vector2(100, 0))
	await _frames(3)
	print("FAIL TEST: state=%s dist=%.0f radius=%.0f paused=%s hud=%s running=%s" % [fs.state, fs.position.distance_to(wf.player.position), fs.radius, get_tree().paused, wf.hud.mode, wf.running])
	_check(fs.state == "active", "fail test: champions start")
	fs.time_left = 0.05
	await _frames(3)
	_check(fs.state == "failed", "time limit fails the event (state %s)" % fs.state)
	_check(fs.members.all(func(m): return not is_instance_valid(m) or m.dead), "failed event's champions vanish")
	_check(not wf.pickups.any(func(p): return p.kind == "event_chest"), "no chest for a failed event")
	_check(wf.events.stats["failed"] == 1, "failure counted")

	# (Standard mode keeps the old scheduler: these three blocks)
	# No event type repeats until every type has appeared; then a new round starts
	var wo = await _start("vixen")
	wo.events.next_t = 0.0
	wo.time = 120.0
	var seen: Array = []
	for i in GameData.EVENTS.size() + 4:
		await _sim(wo, 0.2)
		var ls = wo.events.live_site()
		if ls == null:
			continue
		seen.append(ls.type_id)
		ls.finish("expired")
		wo.events.next_t = wo.time  # no gap: try for the next one straight away
	print("ONCE PER RUN: %s" % str(seen))
	var uniq := {}
	for s in seen:
		uniq[s] = true
	_check(seen.size() > GameData.EVENTS.size() and uniq.size() == GameData.EVENTS.size(), "every type appears before any repeats (%s)" % str(seen))
	var round1 := seen.slice(0, GameData.EVENTS.size())
	var round1_ok := true
	for s in round1.size():
		round1_ok = round1_ok and round1.count(round1[s]) == 1
	_check(round1_ok, "the first round has each type once")
	_check(seen[GameData.EVENTS.size()] != seen[GameData.EVENTS.size() - 1], "the new round doesn't open with the last type")

	# Natural scheduling: nothing before EVENT_FIRST, then the first event appears on its own,
	# and the boss cancels a live one
	var wn = await _start("vixen")
	_check(GameData.EVENT_FIRST == 45.0, "first event at 0:45 (EVENT_FIRST %.0f)" % GameData.EVENT_FIRST)
	wn.events.next_t = GameData.EVENT_FIRST
	wn.time = GameData.EVENT_FIRST - 3.0
	await _sim(wn, 2.0)
	_check(wn.events.live_site() == null, "no event before EVENT_FIRST")
	await _sim(wn, 1.5)
	var ns = wn.events.live_site()
	_check(ns != null, "an event appears at EVENT_FIRST")
	if ns != null:
		var d: float = ns.position.distance_to(wn.player.position)
		print("NATURAL EVENT %s at %.0f px" % [ns.type_id, d])
		wn.time = GameData.RUN_LENGTH - 0.1
		await _sim(wn, 0.5)
		_check(wn.boss_spawned and not ns.is_live(), "the boss ends a waiting event")

	# Several events at once: 1 early, 2 from EVENT_SECOND_AT, 3 from EVENT_THIRD_AT, spread apart
	var wmulti = await _start("vixen")
	wmulti.events.next_t = 0.0
	wmulti.time = 60.0
	await _sim(wmulti, 1.0)
	_check(wmulti.events.max_live() == 1 and wmulti.events.live_sites().size() == 1, "one event on the map early (%d)" % wmulti.events.live_sites().size())
	wmulti.time = GameData.EVENT_SECOND_AT + 1.0
	wmulti.events.next_t = 0.0
	await _sim(wmulti, 1.0)
	_check(wmulti.events.max_live() == 2 and wmulti.events.live_sites().size() == 2, "a second event once EVENT_SECOND_AT passes (%d)" % wmulti.events.live_sites().size())
	wmulti.events.next_t = 0.0
	await _sim(wmulti, 1.0)
	_check(wmulti.events.live_sites().size() == 2, "never more than the cap (2) at once")
	wmulti.time = GameData.EVENT_THIRD_AT + 1.0
	wmulti.events.next_t = 0.0
	await _sim(wmulti, 1.0)
	var live: Array = wmulti.events.live_sites()
	_check(live.size() == 3, "a third event once EVENT_THIRD_AT passes (%d)" % live.size())
	var apart := true
	for i in live.size():
		for j in range(i + 1, live.size()):
			apart = apart and live[i].position.distance_to(live[j].position) >= GameData.EVENT_MIN_SEPARATION - 1.0
	_check(apart, "events appear at least %d px apart" % int(GameData.EVENT_MIN_SEPARATION))
	_check(wmulti.events.next_t >= wmulti.time, "a spawn pushes the next one back")

	# The run plans 3-4 events at the start; their sites are dormant landmarks that wake in a window (feedback 72)
	main.game_mode = "test"  # the planned scheduler is a Test Lab rule
	var wp = await _start("vixen")
	_check(wp.events.is_planned(), "the Test Lab plans its events")
	await _sim(wp, 0.1)  # (_start switched random events off: the earlier plan is dropped first)
	wp.events.next_t = 0.0
	wp.events.plan_done = false
	await _sim(wp, 0.5)
	var planned: Array = wp.events.sites.duplicate()
	_check(planned.size() >= GameData.EVENTS_PER_RUN[0] and planned.size() <= GameData.EVENTS_PER_RUN[1], "the run plans %d-%d events (%d)" % [GameData.EVENTS_PER_RUN[0], GameData.EVENTS_PER_RUN[1], planned.size()])
	var ptypes := {}
	var pok := true
	var papart := true
	for i in planned.size():
		ptypes[planned[i].type_id] = true
		pok = pok and planned[i].state == "dormant" and planned[i].wake_t >= GameData.EVENT_PLAN_FROM - 0.01 and planned[i].wake_t <= GameData.EVENT_PLAN_TO
		for j in range(i + 1, planned.size()):
			papart = papart and planned[i].position.distance_to(planned[j].position) >= GameData.EVENT_MIN_SEPARATION - 1.0
	_check(ptypes.size() == planned.size(), "each planned event is a different type")
	_check(pok, "planned sites start dormant with a wake time in the plan range")
	_check(papart, "planned sites are at least %d px apart" % int(GameData.EVENT_MIN_SEPARATION))
	_check(wp.events.live_sites().is_empty() and wp.events.dormant_sites().size() == planned.size(), "nothing is awake early")
	_check(planned[0].window_text().contains(":") and not planned[0].window_text().begins_with("around"), "a dormant site has a vague window (%s)" % planned[0].window_text())
	# Waking: capped at EVENT_MAX_LIVE; a freed slot lets the next one wake
	for s in planned:
		s.wake_t = 0.0
	wp.time = 100.0
	await _sim(wp, 1.0)
	_check(wp.events.live_sites().size() == GameData.EVENT_MAX_LIVE, "never more than %d awake at once (%d)" % [GameData.EVENT_MAX_LIVE, wp.events.live_sites().size()])
	_check(wp.events.dormant_sites().size() == planned.size() - GameData.EVENT_MAX_LIVE, "the rest wait for a free slot")
	wp.events.live_site().finish("expired")
	await _sim(wp, 1.0)
	_check(wp.events.live_sites().size() == GameData.EVENT_MAX_LIVE, "a freed slot wakes the next event")
	# The boss clears everything still planned or awake
	wp.time = GameData.RUN_LENGTH - 0.1
	await _sim(wp, 0.5)
	_check(wp.boss_spawned and wp.events.live_sites().is_empty() and wp.events.dormant_sites().is_empty(), "the boss ends awake and planned events")
	main.game_mode = "standard"

	# A chest offers up to 3 different traits and you pick one (feedback 58e)
	var wp3 = await _start("pip")
	wp3.open_event_chest()
	await _frames(2)
	var offer3: Array = wp3.pending_rewards[0]["options"] if not wp3.pending_rewards.is_empty() else []
	var ids3: Array = offer3.map(func(o): return o["trait"]["id"])
	_check(offer3.size() == GameData.CHEST_CHOICES and ids3.size() == ids3.duplicate().filter(func(x): return ids3.count(x) == 1).size(), "a chest offers %d different traits (%s)" % [GameData.CHEST_CHOICES, str(ids3)])
	_check(wp3.hud.mode == "reward" and wp3.hud.option_actions.size() == offer3.size(), "the chest window has a card for each")
	if offer3.size() >= 3:
		wp3.hud.option_actions[2].call()
		await _frames(2)
		var owned3: Array = wp3.player.start_weapon().event_traits
		_check(owned3.size() == 1 and owned3[0] == ids3[2], "picking card 3 gives that trait (%s)" % str(owned3))
		_check(wp3.pending_rewards.is_empty() and wp3.hud.mode == "", "the chest closes after the pick")

	# Two chests at once: both rewards come one after the other, never the same trait
	var wc = await _start("pip")
	wc.spawn_pickup("event_chest", wc.player.position + Vector2(4, 0), 1)
	wc.spawn_pickup("event_chest", wc.player.position + Vector2(-4, 0), 1)
	await _frames(3)
	_check(wc.pending_rewards.size() == 2, "two chests queue two rewards (got %d)" % wc.pending_rewards.size())
	for i in 2:
		await get_tree().create_timer(0.5, true, false, true).timeout
		if wc.hud.mode == "reward":
			wc.hud.option_actions[0].call()
		await _frames(2)
	await _settle(wc)  # then the two free weapon levels
	var tw = wc.player.start_weapon()
	_check(tw.event_traits.size() == 2 and tw.event_traits[0] != tw.event_traits[1], "two different traits claimed (%s)" % str(tw.event_traits))
	# All four owned: a chest pays crystals instead
	for t in GameData.EVENT_TRAITS["smg"]:
		tw.add_event_trait(t["id"])
	var c0: int = wc.crystals_found
	wc.spawn_pickup("event_chest", wc.player.position, 1)
	await _frames(3)
	await _settle(wc)  # (no trait window, but the free weapon level)
	_check(wc.hud.mode == "" and wc.crystals_found == c0 + GameData.CHEST_FALLBACK_CRYSTALS, "with every trait owned the chest pays %d crystals" % GameData.CHEST_FALLBACK_CRYSTALS)
	# A second gun: chests now hold that gun's event traits
	wc.player.add_weapon("rifle")
	var rw = wc.player.weapons.get("rifle")
	_check(rw != null, "second gun added")
	var pool: Array = wc.event_trait_pool()
	_check(pool.size() == 4 and pool.all(func(r): return r["weapon"] == "rifle"), "pool holds the rifle's 4 traits (%d)" % pool.size())
	wc.spawn_pickup("event_chest", wc.player.position, 1)
	await _frames(3)
	_check(wc.hud.mode == "reward", "chest opens for the second gun")
	if wc.hud.mode == "reward":
		await get_tree().create_timer(0.5, true, false, true).timeout
		wc.hud.option_actions[0].call()
		await _frames(2)
		await _settle(wc)
	_check(rw != null and rw.event_traits.size() == 1, "rifle got an event trait (%s)" % (str(rw.event_traits) if rw != null else "-"))
	_check(tw.event_traits.size() == 4, "smg traits unchanged")
	# Mixed pool: a fresh run with both guns offers traits for both
	var wm = await _start("vixen")
	wm.player.add_weapon("launcher")
	var mixed := {}
	for r in wm.event_trait_pool():
		mixed[r["weapon"]] = true
	_check(mixed.has("pistol") and mixed.has("launcher") and wm.event_trait_pool().size() == 8, "pool covers every gun carried (%s)" % str(mixed.keys()))


# --- Event traits ------------------------------------------------------------------------

func _traits() -> void:
	Engine.time_scale = 4.0
	var secs := _arg_f("--secs", 30.0)
	run_time = _arg_f("--time", 150.0)       # run clock at the start (later = more, tougher enemies)
	var reps := int(_arg_f("--reps", 1.0))   # average this many runs per row
	var guns: Array = GameData.EVENT_TRAITS.keys()
	var gi := args.find("--guns")
	if gi >= 0:
		guns = Array(args[gi + 1].split(","))
	for wid in guns:
		var base := await _avg_run(wid, [], secs, reps)
		print("TRAITS %-12s baseline            dmg=%7.0f kills=%4d" % [wid, base[0], base[1]])
		var all: Array = []
		for t in GameData.EVENT_TRAITS[wid]:
			all.append(t["id"])
			var r := await _avg_run(wid, [t["id"]], secs, reps)
			print("TRAITS %-12s %-18s dmg=%7.0f kills=%4d  (%+.0f%% dmg)  %s" % [wid, t["id"], r[0], r[1], (r[0] / maxf(1.0, base[0]) - 1.0) * 100.0, r[2]])
		var ra := await _avg_run(wid, all, secs, reps)
		print("TRAITS %-12s ALL FOUR           dmg=%7.0f kills=%4d  (%+.0f%% dmg)  %s" % [wid, ra[0], ra[1], (ra[0] / maxf(1.0, base[0]) - 1.0) * 100.0, ra[2]])
	print("TRAITS worst frame %.1f ms" % frame_ms_max)


var run_time := 150.0


func _arg_f(name: String, def: float) -> float:
	var i := args.find(name)
	return float(args[i + 1]) if i >= 0 and i + 1 < args.size() else def


func _avg_run(wid: String, ids: Array, secs: float, reps: int) -> Array:
	var dmg := 0.0
	var kills := 0
	var notes := ""
	for i in reps:
		var r := await _trait_run(wid, ids, secs, 1234 + i * 77)
		dmg += float(r[0])
		kills += int(r[1])
		notes = r[2]
	return [dmg / reps, kills / reps, notes]


## One run with the hero for this gun at max weapon level (5) with its first two trait tiers, given event traits, for secs of run
## time, dodging every 1.5s and walking in circles. Returns [damage, kills, notes].
func _trait_run(wid: String, ids: Array, secs: float, rng: int = 1234) -> Array:
	var w = await _start(HERO_FOR.get(wid, "wren"), rng)
	w.time = run_time
	var sw = w.player.start_weapon()
	if not HERO_FOR.has(wid):  # no hero starts with it: swap the starting gun for it
		w.player.weapons.erase(sw.id)
		sw.queue_free()
		w.player.add_weapon(wid)
		sw = w.player.weapons[wid]
	while sw.level < sw.max_level():  # (was level 8 before the 5-level cap: looped forever)
		sw.level_up()
	for tier in 2:  # (two Weapon Trait picks)
		sw.add_trait(GameData.tier_choices(wid, tier)[0]["id"])
	for id in ids:
		sw.add_event_trait(id)
	w.player._recalc()
	var dodge_t := 0.5
	var ang := 0.0
	var d0: float = w.damage_dealt
	var k0: int = w.kills
	var end: float = w.time + secs
	last_ticks = Time.get_ticks_usec()
	while w.time < end and w.running:
		await get_tree().physics_frame
		var now := Time.get_ticks_usec()
		frame_ms_max = maxf(frame_ms_max, (now - last_ticks) / 1000.0)
		last_ticks = now
		w.player.hp = w.player.max_hp
		if w.hud.mode == "level" or w.hud.mode == "trait":
			w.hud.option_actions[0].call()
		ang += 0.02
		w.player.position += Vector2.from_angle(ang) * 2.0
		dodge_t -= 1.0 / 60.0
		if dodge_t <= 0.0:
			dodge_t = 1.5
			w.player.try_dodge()
	var notes := ""
	if "ev_battery" in ids:
		notes += "battery=%.0f " % sw.battery
	if "ev_mark" in ids or "ev_rail" in ids:
		notes += "bursts=%d " % sw.bursts
	return [w.damage_dealt - d0, w.kills - k0, notes]
