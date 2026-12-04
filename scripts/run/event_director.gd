extends Node
## Schedules map events during a run: the first at GameData.EVENT_FIRST, then another every
## EVENT_SPAWN_GAP seconds (or EVENT_GAP after one ends) while fewer than max_live() are on the map
## (1, then 2 and 3 later in the run), none in the last minute before the boss. Events are optional
## and wait for you (they fade only when ignored for EVENT_IDLE_TIME). Types don't repeat until every type has appeared once; then a new round starts (never
## opening with the type that just ended the last one). World calls update() each physics
## frame and forwards enemy kills.

const SiteScript = preload("res://scripts/run/event_site.gd")

var world
var sites: Array = []        # every site still on the map (live or fading out)
var next_t := GameData.EVENT_FIRST
var used_types: Array = []   # event types already spawned in this round (a round ends when all have appeared)
var stats := {"spawned": 0, "completed": 0, "failed": 0, "expired": 0}


func update(delta: float) -> void:
	for s in sites.duplicate():
		s.update(delta)
		if s.gone:
			sites.erase(s)
			s.queue_free()
	if world.boss_spawned or live_sites().size() >= max_live():
		return
	if world.time >= next_t and world.time < GameData.RUN_LENGTH - GameData.EVENT_LAST_CALL:
		spawn_event()


## The first event on the map that's waiting or running, if any.
func live_site():
	for s in sites:
		if s.is_live():
			return s
	return null


## Every event on the map that's waiting or running.
func live_sites() -> Array:
	return sites.filter(func(s): return s.is_live())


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


## How many events may be on the map at once: 1, a second from EVENT_SECOND_AT, a third from EVENT_THIRD_AT.
func max_live() -> int:
	return 1 + (1 if world.time >= GameData.EVENT_SECOND_AT else 0) + (1 if world.time >= GameData.EVENT_THIRD_AT else 0)


## Event types that haven't appeared yet this round.
func remaining_types() -> Array:
	return GameData.EVENTS.keys().filter(func(id): return not id in used_types)


## Places an event (a random unused type unless given) off-screen, or at pos if given.
## A given type_id skips the no-repeat rule (the debug menu uses it).
func spawn_event(type_id: String = "", pos = null):
	if type_id == "":
		var last = used_types.back() if not used_types.is_empty() else ""
		if remaining_types().is_empty():  # every type has appeared: a new round
			used_types = []
		var weights := {}
		for id in remaining_types():
			if id != last or remaining_types().size() == 1 or GameData.EVENTS.size() == 1:  # (never the same type twice in a row)
				weights[id] = GameData.EVENTS[id]["weight"]
		if weights.is_empty():
			return null
		type_id = GameData.roll_weighted(weights)
	if not type_id in used_types:
		used_types.append(type_id)
	if pos == null:
		var dist: Array = GameData.EVENT_SPAWN_DIST
		var r := float(GameData.EVENTS[type_id]["radius"]) + GameData.CAMP_PAD
		for attempt in 60:  # keep clear of camps (Test Lab) and of the other events
			pos = world.player.position + Vector2.from_angle(randf() * TAU) * randf_range(float(dist[0]), float(dist[1]))
			var apart := live_sites().all(func(o): return o.position.distance_to(pos) >= GameData.EVENT_MIN_SEPARATION)
			if apart and world.is_clear(pos, r):
				break
	var s = SiteScript.new()
	s.setup(world, self, type_id, pos)
	world.pickup_layer.add_child(s)  # on the ground, under enemies
	sites.append(s)
	next_t = world.time + GameData.EVENT_SPAWN_GAP
	stats["spawned"] += 1
	world.hud.show_banner(Loc.t("Event nearby: %s!  Follow the arrow.") % s.title(), "powerup")
	return s


func on_enemy_killed(e) -> void:
	for s in sites:
		s.on_enemy_killed(e)


func on_site_finished(s) -> void:
	stats[s.state if s.state != "done" else "completed"] += 1
	next_t = maxf(next_t, world.time + GameData.EVENT_GAP)


## The boss fight is about to start: any event still waiting or running quietly ends.
func on_boss_spawned() -> void:
	for s in sites:
		if s.state == "idle":
			s.finish("expired")
		elif s.state == "active":
			s.finish("failed")
