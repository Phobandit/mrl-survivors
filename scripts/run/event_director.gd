extends Node
## Schedules the run's map events. Two schedulers, picked by the mode flag "planned_events" (Test Lab):
## - planned (feedback 72): on the first frame it picks 3-4 different event types
## (GameData.EVENTS_PER_RUN), places a dormant site for each (kept clear of camps and 2,000 px apart)
## and gives each a wake time spread over EVENT_PLAN_FROM..EVENT_PLAN_TO. Sites are drawn on the map
## from the start with a vague window ("around 2:00-3:30"). A site wakes at its time if fewer than
## EVENT_MAX_LIVE are awake (otherwise it waits), none in the last minute before the boss. Awake events
## wait for you (they fade only when ignored for EVENT_IDLE_TIME). World calls update() each physics
## frame and forwards enemy kills.
## next_t >= 1e8 means "no random events" (tests and screenshots set it): nothing is planned, and
## spawn_event() still places one by hand (debug menu).
## - old (other modes): the first event at EVENT_FIRST, then another every EVENT_SPAWN_GAP (or EVENT_GAP
##   after one ends) while fewer than max_live() (1, then 2 and 3 later) are up; none in the last minute
##   before the boss. Types don't repeat until all have appeared, then a new round starts.

const SiteScript = preload("res://scripts/run/event_site.gd")

var world
var sites: Array = []        # every site on the map: dormant, live, or fading out
var next_t := 0.0            # nothing wakes before this run time (1e9 turns random events off)
var plan_done := false
var used_types: Array = []   # old scheduler: types already spawned this round
var last_variant := {}       # planned scheduler: the variant each type used last (never the same twice running)
var rng := RandomNumberGenerator.new()  # own stream: planning never shifts the run's seeded randomness
var stats := {"spawned": 0, "completed": 0, "failed": 0, "expired": 0}


func is_planned() -> bool:
	return bool(world.mode.get("planned_events", false))


func _ready() -> void:
	if not is_planned():
		next_t = GameData.EVENT_FIRST


func update(delta: float) -> void:
	if not is_planned():
		_update_old(delta)
		return
	if next_t >= 1e8:  # random events switched off: drop whatever was planned
		plan_done = true
		for s in dormant_sites():
			sites.erase(s)
			s.queue_free()
	elif not plan_done:
		_plan_run()
	for s in sites.duplicate():
		s.update(delta)
		if s.gone:
			sites.erase(s)
			s.queue_free()
	if world.boss_spawned or world.time < next_t or world.time >= GameData.RUN_LENGTH - GameData.EVENT_LAST_CALL:
		return
	var live := live_sites().size()
	for s in sites:
		if live >= GameData.EVENT_MAX_LIVE:
			break
		if s.state == "dormant" and world.time >= s.wake_t:
			_wake(s)
			live += 1


## The old scheduler's frame.
func _update_old(delta: float) -> void:
	for s in sites.duplicate():
		s.update(delta)
		if s.gone:
			sites.erase(s)
			s.queue_free()
	if world.boss_spawned or live_sites().size() >= max_live():
		return
	if world.time >= next_t and world.time < GameData.RUN_LENGTH - GameData.EVENT_LAST_CALL:
		spawn_event()
		next_t = world.time + GameData.EVENT_SPAWN_GAP


## Event types that haven't appeared yet this round (old scheduler).
func remaining_types() -> Array:
	return GameData.EVENTS.keys().filter(func(id): return not id in used_types)


## Rolls the run's events: which types, where, and when each wakes.
func _plan_run() -> void:
	plan_done = true
	rng.randomize()
	var ids: Array = GameData.EVENTS.keys()
	for i in range(ids.size() - 1, 0, -1):  # shuffle
		var j := rng.randi_range(0, i)
		var tmp = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	var per: Array = GameData.EVENTS_PER_RUN
	var n := mini(rng.randi_range(int(per[0]), int(per[1])), ids.size())
	var span: float = (GameData.EVENT_PLAN_TO - GameData.EVENT_PLAN_FROM) / float(n)
	for i in n:
		var centre: float = GameData.EVENT_PLAN_FROM + span * (i + 0.5)
		var wake_t: float = centre + rng.randf_range(-span * 0.3, span * 0.3)
		var v := _pick_variant(ids[i])
		_add_site(ids[i], _pick_site(ids[i], v), wake_t, v)


## A random variant of the type, never the one it had last ("" in the old scheduler, which has only plain events).
func _pick_variant(type_id: String) -> String:
	if not is_planned() or not GameData.EVENT_VARIANTS.has(type_id):
		return ""
	var options: Array = GameData.EVENT_VARIANTS[type_id].keys().filter(func(v): return v != last_variant.get(type_id, ""))
	var v: String = options[rng.randi_range(0, options.size() - 1)]
	last_variant[type_id] = v
	return v


func _pick_site(type_id: String, variant: String = ""):
	if not is_planned():  # old scheduler: out of sight of where you are now (global randomness, as before)
		var d: Array = GameData.EVENT_SPAWN_DIST
		var rr := float(GameData.EVENTS[type_id]["radius"]) + GameData.CAMP_PAD
		var p: Vector2 = world.player.position
		for attempt in 60:
			p = world.player.position + Vector2.from_angle(randf() * TAU) * randf_range(float(d[0]), float(d[1]))
			var ok := live_sites().all(func(o): return o.position.distance_to(p) >= GameData.EVENT_MIN_SEPARATION)
			if ok and world.is_clear(p, rr):
				break
		return p
	var dist: Array = GameData.EVENT_SITE_DIST
	var r := float(GameData.event_def(type_id, variant)["radius"]) + GameData.CAMP_PAD
	var pos: Vector2 = world.player.position
	for attempt in 80:
		pos = world.player.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(float(dist[0]), float(dist[1]))
		var apart := sites.all(func(o): return o.position.distance_to(pos) >= GameData.EVENT_MIN_SEPARATION)
		if apart and world.is_clear(pos, r):
			break
	return pos


func _add_site(type_id: String, pos: Vector2, wake_t: float, variant: String = ""):
	var s = SiteScript.new()
	s.setup(world, self, type_id, pos, variant)
	s.wake_t = wake_t
	world.pickup_layer.add_child(s)  # on the ground, under enemies
	sites.append(s)
	return s


func _wake(s) -> void:
	s.wake()
	stats["spawned"] += 1
	world.hud.show_banner(Loc.t("Event nearby: %s!  Follow the arrow.") % s.title(), "powerup")


## The first event on the map that's waiting or running, if any.
func live_site():
	for s in sites:
		if s.is_live():
			return s
	return null


## Every event on the map that's awake (waiting or running).
func live_sites() -> Array:
	return sites.filter(func(s): return s.is_live())


## Planned events that haven't woken yet.
func dormant_sites() -> Array:
	return sites.filter(func(s): return s.state == "dormant")


## The running (started) event nearest the hero, if any: the HUD's progress bar follows it.
func active_site():
	var best = null
	var best_d := INF
	for s in sites:
		if s.state == "active":
			var d: float = s.position.distance_squared_to(world.player.position)
			if d < best_d:
				best_d = d
				best = s
	return best


## How many events may be awake at once.
func max_live() -> int:
	if is_planned():
		return GameData.EVENT_MAX_LIVE
	return 1 + (1 if world.time >= GameData.EVENT_SECOND_AT else 0) + (1 if world.time >= GameData.EVENT_THIRD_AT else 0)


## Places an event awake right now (a random type unless given), at pos if given.
## Outside the run's plan: the debug menu and the tests use it.
func spawn_event(type_id: String = "", pos = null, variant: String = ""):
	if type_id == "" and is_planned():
		var weights := {}
		for id in GameData.EVENTS:
			weights[id] = GameData.EVENTS[id]["weight"]
		type_id = GameData.roll_weighted(weights)
	elif type_id == "":  # old scheduler: a type that hasn't appeared this round, never the same one twice running
		var last = used_types.back() if not used_types.is_empty() else ""
		if remaining_types().is_empty():
			used_types = []
		var weights := {}
		for id in remaining_types():
			if id != last or remaining_types().size() == 1 or GameData.EVENTS.size() == 1:
				weights[id] = GameData.EVENTS[id]["weight"]
		if weights.is_empty():
			return null
		type_id = GameData.roll_weighted(weights)
	if not type_id in used_types:
		used_types.append(type_id)
	if variant == "":
		variant = _pick_variant(type_id)
	if pos == null:
		pos = _pick_site(type_id, variant)
	var s = _add_site(type_id, pos, world.time, variant)
	_wake(s)
	return s


func on_enemy_killed(e) -> void:
	for s in sites:
		s.on_enemy_killed(e)


func on_site_finished(s) -> void:
	stats[s.state if s.state != "done" else "completed"] += 1
	if not is_planned():
		next_t = maxf(next_t, world.time + GameData.EVENT_GAP)


## The boss fight is about to start: dormant sites vanish, and any event still waiting or running quietly ends.
func on_boss_spawned() -> void:
	for s in sites:
		if s.state == "dormant":
			s.gone = true
		elif s.state == "idle":
			s.finish("expired")
		elif s.state == "active":
			s.finish("failed")
