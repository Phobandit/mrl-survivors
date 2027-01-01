extends Node
## Enemy camps for game modes with "camps" (Test Lab). Places every camp once at run start
## around the spawn point (GameData CAMP_* rules), owns the obstacle grid their walls and
## buildings go into, and tells chasing enemies how to get past the walls. World calls
## update() each physics frame. Standard runs never create one.

const CampScript = preload("res://scripts/run/camps/camp.gd")
const Layout = preload("res://scripts/run/camps/camp_layout.gd")
const Shapes = preload("res://scripts/run/camps/camp_shapes.gd")
const Obstacles = preload("res://scripts/run/camps/obstacles.gd")
const LOOK_CELL := 512.0
const LOOK_PAD := 260.0  # enemies this close to a camp's footprint steer around / through it

var world
var camps: Array = []
var obstacles = Obstacles.new()
var lookup := {}  # Vector2i (LOOK_CELL) -> camps whose footprint (+ LOOK_PAD) touches that cell


## Footprint radius of a size's template (the same at any rotation).
func template_radius(sid: String) -> float:
	if world.camp_sections:
		return Shapes.radius(sid)
	var rows: Array = Layout.TEMPLATES[sid]
	return (Vector2(rows[0].length(), rows.size()) * Layout.TILE * 0.5).length()


## The run's camps: Strongholds far out, Camps spread apart, Outposts around each Camp plus a
## few loose ones. None overlap or come near the start.
func place_camps() -> void:
	var origin: Vector2 = world.player.position
	var placed: Array = []  # [center, radius]
	var large: Array = []
	for i in int(GameData.CAMPS["large"]["count"]):
		var p = _spot(origin, origin, GameData.CAMP_LARGE_DIST, template_radius("large"), placed, large, GameData.CAMP_LARGE_SPACING)
		if p != null:
			large.append(p)
			spawn_camp("large", p, placed)
	var medium: Array = []
	for i in int(GameData.CAMPS["medium"]["count"]):
		var p = _spot(origin, origin, GameData.CAMP_MEDIUM_DIST, template_radius("medium"), placed, medium, GameData.CAMP_MEDIUM_SPACING)
		if p != null:
			medium.append(p)
			spawn_camp("medium", p, placed)
	var counts: Array = GameData.CAMPS["small"]["count"]
	var rs := template_radius("small")
	for m in medium:
		for i in randi_range(int(counts[0][0]), int(counts[0][1])):
			var p = _spot(origin, m, GameData.CAMP_OUTPOST_DIST, rs, placed, [], 0.0)
			if p != null:
				spawn_camp("small", p, placed)
	for i in int(counts[1]):
		var p = _spot(origin, origin, GameData.CAMP_LOOSE_DIST, rs, placed, [], 0.0)
		if p != null:
			spawn_camp("small", p, placed)
	for sid in GameData.CAMP_ORDER:  # one random camp per size carries its Vault Guardian
		var of_size: Array = camps.filter(func(c): return c.size_id == sid)
		if not of_size.is_empty():
			of_size.pick_random().vault_camp = true


## A random free spot dist[0]..dist[1] from center (even over the ring's area), or null.
func _spot(origin: Vector2, center: Vector2, dist: Array, rad: float, placed: Array, same: Array, spacing: float):
	var lo: float = dist[0]
	var hi: float = dist[1]
	for attempt in 80:
		var p := center + Vector2.from_angle(randf() * TAU) * sqrt(randf_range(lo * lo, hi * hi))
		if p.distance_to(origin) - rad < GameData.CAMP_START_CLEAR:
			continue
		var ok := true
		for q in placed:
			if p.distance_to(q[0]) < rad + float(q[1]) + GameData.CAMP_PAD:
				ok = false
				break
		if ok:
			for q in same:
				if p.distance_to(q) < spacing:
					ok = false
					break
		if ok:
			return p
	return null


## Builds a camp of size sid at pos: drawn on the ground layer, its walls made solid.
func spawn_camp(sid: String, pos: Vector2, placed = null):
	var c = CampScript.new()
	c.setup(world, self, sid, pos)
	world.pickup_layer.add_child(c)
	camps.append(c)
	if placed != null:
		placed.append([pos, c.radius()])
	for r in c.solid_rects():
		obstacles.add(r)
	c.shut_gates(obstacles)
	var g: Rect2 = c.outer_rect().grow(LOOK_PAD)
	for x in range(floori(g.position.x / LOOK_CELL), floori(g.end.x / LOOK_CELL) + 1):
		for y in range(floori(g.position.y / LOOK_CELL), floori(g.end.y / LOOK_CELL) + 1):
			var k := Vector2i(x, y)
			if lookup.has(k):
				lookup[k].append(c)
			else:
				lookup[k] = [c]
	return c


func update(delta: float) -> void:
	var n := 0
	for c in camps:
		c.update(delta)
		n += c.guards.size()
	world.guard_count = n  # recounted each frame, so a guard removed any way never skews the cap


## A camp's last guard fell (rewards are paid by the camp itself).
func on_camp_cleared(c) -> void:
	if c.vault_camp:
		world.earn_vault_elite(c.size_id, c.position)


func _near(p: Vector2) -> Array:
	return lookup.get(Vector2i(floori(p.x / LOOK_CELL), floori(p.y / LOOK_CELL)), [])


## The camp whose footprint (grown by pad) holds p, or null.
func camp_at(p: Vector2, pad: float = 0.0):
	for c in _near(p):
		if c.outer_rect().grow(pad).has_point(p):
			return c
	return null


## True if a circle of radius rad at p would touch any camp's footprint (for placing other things).
func blocked(p: Vector2, rad: float) -> bool:
	for c in camps:
		if c.outer_rect().grow(rad).has_point(p):
			return true
	return false


## Where an enemy at e chasing p should head: p, or a waypoint past the nearest camp's walls.
func steer(e: Vector2, p: Vector2) -> Vector2:
	var list := _near(e)
	if list.is_empty():
		return p
	for c in list:
		if c.outer_rect().grow(LOOK_PAD).has_point(e):
			return c.steer(e, p)
	return p


## F12 debug: a camp of size sid just ahead of the hero (its walls clear of the hero).
func debug_spawn(sid: String):
	var dir: Vector2 = world.player.facing if world.player.facing != Vector2.ZERO else Vector2.UP
	return spawn_camp(sid, world.player.position + dir * (template_radius(sid) + 140.0))


## F12 debug: the nearest camp not yet cleared is cleared at once (its guards slain, so its
## rewards drop as if you had won the fight).
func clear_nearest() -> void:
	var ppos: Vector2 = world.player.position
	var best = null
	for c in camps:
		if not c.is_cleared() and (best == null or c.position.distance_squared_to(ppos) < best.position.distance_squared_to(ppos)):
			best = c
	if best == null:
		return
	if best.state == "asleep":
		best._wake()
	for section in 3:  # (a sectioned camp brings out the next guards as each gate opens)
		for g in best.guards.duplicate():
			if is_instance_valid(g) and not g.dead:
				g.take_damage(g.hp + 1.0, Vector2.ZERO, false)


## {size: [cleared, total]} for the results screen.
func summary() -> Dictionary:
	var out := {}
	for sid in GameData.CAMP_ORDER:
		out[sid] = [0, 0]
	for c in camps:
		out[c.size_id][1] += 1
		if c.is_cleared():
			out[c.size_id][0] += 1
	return out
