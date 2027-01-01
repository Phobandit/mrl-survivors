extends Node2D
## One enemy camp (GameData.CAMPS): its walls and buildings (solid, through the director's
## obstacle grid), the way in and out for chasing enemies (steer()), and its drawing.
## The drawing is static and only redrawn when the camp changes state; the fire, torches and
## flag sit on a small live layer that animates only while the camp is near the hero.

const Layout = preload("res://scripts/run/camps/camp_layout.gd")
const Shapes = preload("res://scripts/run/camps/camp_shapes.gd")
const MiniBoss = preload("res://scripts/run/camps/mini_boss.gd")
const CreatureArt = preload("res://scripts/run/creature_art.gd")
const CampArt = preload("res://scripts/run/camps/camp_art.gd")
const OUTLINE := Color("1d1326")

# Wood, canvas, roof, dirt and stone per stage look (STAGES "decor").
const LOOKS := {
	"meadow": {"wood": Color("8a5a34"), "canvas": Color("d2bf92"), "roof": Color("b08d4c"), "dirt": Color("3b3324"), "stone": Color("77736a")},
	"ember": {"wood": Color("634030"), "canvas": Color("b0603f"), "roof": Color("74463a"), "dirt": Color("35231b"), "stone": Color("574b46")},
	"frost": {"wood": Color("7c6652"), "canvas": Color("cfdae2"), "roof": Color("95a3af"), "dirt": Color("2e3a45"), "stone": Color("85919b")},
}

var world
var director
var size_id := "small"
var def: Dictionary = {}
var layout: Dictionary = {}
var look: Dictionary = {}
var color := Color.WHITE
var vault_camp := false   # clearing this camp earns the run's Vault Guardian for its size (chosen at placement)
var state := "asleep"   # asleep (guards not out yet), idle, alert, returning, cleared
var t := 0.0
var live: Node2D
var guards: Array = []    # living guard enemies while the camp is awake
var roster: Array = []    # guards still to come out: {"type", "elite", "boss", "hp"} (hp = fraction left)
var rolled := false       # the roster has been rolled (on first approach)
var leash_t := 0.0
var return_t := 0.0
var alerts := 0           # times this camp was alerted (tests)
var packs := 0            # times its guards were packed away (tests)
var frozen := false       # screenshots: the camp stays exactly as it is (no guards come out)
var squat := false        # Test Lab's park: drawn as a squatter camp (camp_art.gd)
# Shaped, sectioned camps (camp_shapes.gd; layout has "cells"):
var shaped := false
var open_level := 0       # sections 0..open_level can be walked; deeper gates are shut
var gate_ids: Array = []  # per inner gate, its rectangle in the obstacle grid
var flow := {}            # goal square -> {square: steps to it}, for chasers


func setup(w, d, sid: String, pos: Vector2) -> void:
	world = w
	director = d
	size_id = sid
	def = GameData.CAMPS[sid]
	color = def["color"]
	position = pos
	shaped = world.camp_sections
	layout = Shapes.build(sid, def["entrances"]) if shaped else Layout.build(sid, def["entrances"])
	if not shaped:
		_add_squares()
	look = LOOKS.get(world.stage.get("decor", "meadow"), LOOKS["meadow"])
	squat = CreatureArt.skin_c and world.stage.get("decor", "meadow") == "meadow"


func _ready() -> void:
	if squat:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	live = Node2D.new()
	live.draw.connect(_draw_live)
	add_child(live)


func title() -> String:
	return def["name"]


## Footprint radius (the corner of the footprint), used for spacing camps apart.
func radius() -> float:
	return layout["half"].length()


func outer_rect() -> Rect2:
	return Rect2(layout["outer"].position + position, layout["outer"].size)


## How far p is from the camp's footprint (0 inside it).
func edge_dist(p: Vector2) -> float:
	var r := outer_rect()
	return p.distance_to(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)))


func inside(p: Vector2) -> bool:
	return layout["inner"].has_point(p - position)


func is_cleared() -> bool:
	return state == "cleared"


## World-space solid rectangles: the palisade and every building.
func solid_rects() -> Array:
	var out: Array = []
	for wl in layout["walls"]:
		out.append(Rect2(wl["rect"].position + position, wl["rect"].size))
	for b in layout["buildings"]:
		out.append(Rect2(b["rect"].position + position, b["rect"].size))
	return out


## A plain camp's squares, for steer() (shaped camps come with them).
func _add_squares() -> void:
	var grid := Vector2i((layout["half"] * 2.0 / Layout.TILE).round())
	var solid := {}
	for x in grid.x:
		for y in grid.y:
			var mid := _cell_center(Vector2i(x, y))
			if layout["walls"].any(func(wl): return wl["rect"].grow(1.0).has_point(mid)):
				solid[Vector2i(x, y)] = true
	layout["grid"] = grid
	layout["solid"] = solid
	layout["inner_gates"] = []


## Tests: after swapping the layout, takes the new fences (the old ones stay far from everything).
func obstacles_reset(obstacles) -> void:
	_built_for = -1
	flow.clear()
	for r in solid_rects():
		obstacles.add(r)
	shut_gates(obstacles)


## The inner gates start shut: solid to walkers and shots.
func shut_gates(obstacles) -> void:
	gate_ids.clear()
	_built_for = -1
	for g in layout.get("inner_gates", []):
		gate_ids.append(obstacles.add(Rect2(g["rect"].position + position, g["rect"].size)))


## Nobody left standing: the camp is cleared, or the next gate opens.
func _check_progress() -> void:
	if not guards.is_empty() or state == "cleared":
		return
	if roster.is_empty():
		_clear()
	elif state != "asleep" and roster.all(func(r): return int(r.get("sec", 0)) > open_level):
		_open_next()


func _open_next() -> void:
	open_level += 1
	flow.clear()
	for i in layout["inner_gates"].size():
		var g: Dictionary = layout["inner_gates"][i]
		if int(g["level"]) == open_level:
			world.obstacles.disable(gate_ids[i])
			world.spawn_effect("ring", position + g["center"], color, 90.0, 0.5)
	queue_redraw()
	world.hud.show_banner(Loc.t("%s: a gate opens deeper in.") % title(), "warning")
	_spawn_waiting()
	_check_progress()  # (a section that drew no guards opens the next one too)


func update(delta: float) -> void:
	t += delta
	var d := edge_dist(world.player.position)  # wake, pack and leash count from the walls, not the center
	if d < 1300.0:
		live.queue_redraw()
	if not guards.is_empty():  # guards removed some other way (freed, or vanished) no longer count
		for g in guards:
			if not is_instance_valid(g) or g.dead:
				guards = guards.filter(func(x): return is_instance_valid(x) and not x.dead)
				if not world.boss_defeated:
					_check_progress()
				break
	if frozen:
		return
	match state:
		"asleep":
			if d < GameData.CAMP_WAKE_DIST:
				_wake()
		"idle":
			if outer_rect().grow(GameData.CAMP_ALERT_PAD).has_point(world.player.position):
				alert()
			elif d > GameData.CAMP_PACK_DIST:
				_pack()
		"alert":
			if d > GameData.CAMP_LEASH_DIST:
				leash_t += delta
				if leash_t >= GameData.CAMP_LEASH_TIME:
					_go_home()
			else:
				leash_t = 0.0
		"returning":
			return_t += delta
			var home := true
			for g in guards:
				g.hp = minf(g.max_hp, g.hp + g.max_hp * 0.25 * delta)  # they lick their wounds
				if g.position.distance_to(position + g.home) > 30.0:
					home = false
			if outer_rect().grow(GameData.CAMP_ALERT_PAD).has_point(world.player.position):
				alert()
			elif home or return_t > 10.0:
				state = "idle"
				for g in guards:
					g.hp = g.max_hp
			elif d > GameData.CAMP_PACK_DIST:
				_pack()


# --- Guards ---------------------------------------------------------------------------------------

## The camp's guards, rolled on first approach: a number from the size's range of the run's
## current enemy types (CAMPS "guards"). Specials (elite, Warchief) are added in stage order.
func _roll() -> void:
	rolled = true
	var g: Array = def["guards"]
	var t := maxf(world.time, float(def.get("min_time", 0.0)))
	for i in randi_range(int(g[0]), int(g[1])):
		roster.append({"type": world._pick_type(false, t), "elite": false, "chief": false, "hp": 1.0})
	if def.get("elite", false):
		roster.append({"type": world._pick_type(true, t), "elite": true, "chief": false, "hp": 1.0})
	if def.get("chief", false):
		roster.append({"type": "", "elite": false, "chief": true, "hp": 1.0})
	if shaped:
		_assign_sections()


## Ordinary guards are shared out by each section's floor space; the Captain and the Warchief
## hold the deepest one.
func _assign_sections() -> void:
	var sections: Array = layout["sections"]
	var total := 0
	for s in sections:
		total += s.size()
	var regulars: Array = roster.filter(func(r): return not r["elite"] and not r["chief"])
	var k := 0
	var upto := 0
	for i in sections.size():
		upto += sections[i].size()
		var end: int = regulars.size() if i == sections.size() - 1 else roundi(float(regulars.size()) * upto / maxi(1, total))
		while k < end:
			regulars[k]["sec"] = i
			k += 1
	for r in roster:
		if r["elite"] or r["chief"]:
			r["sec"] = sections.size() - 1


## The Warchief's spot: in the yard, between the fire and the banner.
func chief_home() -> Vector2:
	return (layout["fire"] + layout["banner"]) * 0.5 + Vector2(0, 26)


## Brings the guards out at open spots inside the walls, with the run's current scaling.
func _wake() -> void:
	if not rolled:
		_roll()
	state = "idle"
	_spawn_waiting()
	_check_progress()


## Puts out the guards of every open section (all of them in a camp without sections).
func _spawn_waiting() -> void:
	var by_section := {}  # section -> its open spots, shuffled
	var later: Array = []
	var i := 0
	for r in roster:
		var sec := int(r.get("sec", 0))
		if sec > open_level:
			later.append(r)
			continue
		if not by_section.has(sec):
			var own: Array = layout["sections"][sec] if shaped else layout["floor"]
			var list: Array = (own if not own.is_empty() else layout["floor"]).duplicate()
			list.shuffle()
			by_section[sec] = list
		var spots: Array = by_section[sec]
		var spot: Vector2 = spots[i % spots.size()] + Vector2(randf_range(-6, 6), randf_range(-6, 6))
		i += 1
		var e
		if r["chief"]:
			spot = chief_home()
			e = MiniBoss.new()
			e.setup_warchief(world, world.stage_id)
			e.position = position + spot
			world.enemy_layer.add_child(e)
			world.enemies.append(e)
		else:
			var m: float = world._hp_mult(maxf(world.time, float(def.get("min_time", 0.0)))) * float(def.get("hp_k", 1.0))
			if r["elite"]:
				m *= float(def.get("elite_k", 1.0))
			e = world.spawn_enemy(r["type"], position + spot, r["elite"], m)
			if r["elite"]:
				e.radius *= float(def.get("captain_size", 1.0))
		e.camp = self
		e.set_meta("sec", sec)
		e.home = spot
		e.guard_t = randf_range(0.5, 4.0)
		e.hp = e.max_hp * float(r["hp"])
		guards.append(e)
	roster = later


## Far away and calm: the guards are folded back into the roster (their HP kept) until you return.
func _pack() -> void:
	for g in guards:
		if g.dead:
			continue
		roster.append({"type": g.type_id, "elite": g.elite, "chief": "warchief" in g, "hp": g.hp / g.max_hp, "sec": g.get_meta("sec", 0)})
		g.dead = true
		g.visible = false
	guards.clear()
	world.enemies_dirty = true
	packs += 1
	state = "asleep"


## The guards spotted you (you came close, or shot one): the whole camp attacks.
func alert() -> void:
	if state == "alert" or state == "cleared" or state == "asleep":
		return
	state = "alert"
	leash_t = 0.0
	alerts += 1
	for g in guards:
		g.guard_t = 0.0
		world.spawn_effect("ring", g.position, color, g.radius * 2.2, 0.35)
	if not world.boss_spawned:
		world.hud.show_banner(Loc.t("%s: the guards have spotted you!") % title(), "warning")


## You ran too far: the guards give up and walk back to their own spots.
func _go_home() -> void:
	state = "returning"
	return_t = 0.0
	for g in guards:
		g.knock = Vector2.ZERO


func on_guard_hit() -> void:
	if state == "idle" or state == "returning":
		alert()


func on_guard_killed(e) -> void:
	guards.erase(e)
	if world.boss_defeated:
		return  # the night is over: guards crumble with everything else, nothing is cleared
	if "warchief" in e:  # the Stronghold's prize: a Camp Chest and a burst of crystals
		world.spawn_pickup("camp_chest", e.position, 1)
		for i in GameData.CAMP_CHIEF_CRYSTALS:
			world.spawn_pickup("crystal", e.position + Vector2.from_angle(TAU * i / GameData.CAMP_CHIEF_CRYSTALS) * 46.0, 1)
		for i in 3:
			world.spawn_effect("ring", e.position, GameData.WAR_CHEST_COLOR, 60.0 + i * 50.0, 0.4 + i * 0.2)
		world.hud.show_banner(Loc.t("%s is defeated!  A War Chest appeared.") % Loc.t(e.title_name), "trait")
		_rout()
		return
	if state == "idle" or state == "returning":
		alert()
	_check_progress()


## The Warchief fell: the Stronghold is cleared at once and the guards left standing flee
## from the hero, vanishing after a few seconds (no kill credit; hitting one still kills it).
func _rout() -> void:
	var left := guards.duplicate()
	guards.clear()
	roster.clear()
	for g in left:
		if is_instance_valid(g) and not g.dead:
			g.flee_t = randf_range(GameData.CAMP_FLEE_TIME[0], GameData.CAMP_FLEE_TIME[1])
			g.knock = Vector2.ZERO
	if state != "cleared":
		_clear()


## Patrol: a nearby open spot (or any, now and then) for an idle guard to stroll to.
func patrol_point(from: Vector2) -> Vector2:
	var pts: Array = layout["floor"]
	if shaped:  # stroll within its own section
		var own: Array = layout["sections"][mini(int(layout["section_of"].get(_cell(from), 0)), layout["sections"].size() - 1)]
		if not own.is_empty():
			pts = own
	for i in 6:
		var p: Vector2 = pts.pick_random()
		if p.distance_to(from) < 130.0 or randf() < 0.15:
			return p + Vector2(randf_range(-8, 8), randf_range(-8, 8))
	return from


## Every guard is dead: the banner falls and the fires go out. Rewards come in later stages.
func _clear() -> void:
	state = "cleared"
	queue_redraw()
	live.queue_redraw()
	for i in 3:
		world.spawn_effect("ring", position, color, 80.0 + i * 70.0, 0.4 + i * 0.2)
	var beside: float = 34.0 if def.get("trait_chest", false) else 0.0  # a Garrison's cache and chest sit side by side
	if def.get("cache", false):  # every camp leaves its supplies behind
		world.spawn_pickup("cache", position + layout["fire"] + Vector2(-beside, 40), 1, size_id)
	if def.get("trait_chest", false):  # a Garrison leaves a Trait Chest (a Weapon Trait pick)
		world.spawn_pickup("trait_chest", position + layout["fire"] + Vector2(beside, 40), 1)
	world.hud.show_banner(Loc.t("%s cleared!") % title(), "trait")
	director.on_camp_cleared(self)


# Chasers head straight for the target when nothing is between, else square by square along the
# shortest way round fences and buildings (a flood from the target's square, kept until a gate opens).

const STEPS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const MARGIN_CELLS := 2  # squares of open ground round the camp that paths may use
const BODY := 12.0       # fences count this much wider when looking for a clear line


func _cell(v: Vector2) -> Vector2i:
	var u: Vector2 = (v + layout["half"]) / Layout.TILE
	return Vector2i(floori(u.x), floori(u.y))


func _cell_center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Layout.TILE - layout["half"]


# Steering runs for every chaser near a camp, every tick (feedback 149: it was the camps' lag), so
# what stands in the way is gathered once per gate state and looked up from then on.
var _blockers: Array[Rect2] = []  # everything a clear line has to miss, grown by BODY
var _walk := {}                   # square -> walkable
var _built_for := -1              # the open_level both were built for (-1 = rebuild)


func _refresh_blockers() -> void:
	_built_for = open_level
	_walk.clear()
	_blockers.clear()
	for bd in layout["buildings"]:
		_blockers.append(bd["rect"].grow(BODY))
	for wl in layout["walls"]:
		_blockers.append(wl["rect"].grow(BODY))
	for g in layout["inner_gates"]:
		if int(g["level"]) > open_level:
			_blockers.append(g["rect"].grow(BODY))


func _walkable(c: Vector2i) -> bool:
	if _built_for != open_level:
		_refresh_blockers()
	var known = _walk.get(c)
	if known == null:
		known = _check_walkable(c)
		_walk[c] = known
	return known


func _check_walkable(c: Vector2i) -> bool:
	var grid: Vector2i = layout["grid"]
	if c.x < -MARGIN_CELLS or c.y < -MARGIN_CELLS or c.x >= grid.x + MARGIN_CELLS or c.y >= grid.y + MARGIN_CELLS:
		return false
	if layout["solid"].has(c):
		return false
	var mid := _cell_center(c)
	for b in layout["buildings"]:
		if b["rect"].grow(6.0).has_point(mid):
			return false
	for g in layout["inner_gates"]:
		if int(g["level"]) > open_level and g["rect"].grow(Layout.TILE * 0.3).has_point(_cell_center(c)):
			return false
	return true


func _sight(a: Vector2, b: Vector2) -> bool:
	if _built_for != open_level:
		_refresh_blockers()
	var box := Rect2(a.min(b), (b - a).abs())
	for r in _blockers:
		if box.intersects(r, true) and _segment_hits(a, b, r):  # most are nowhere near the line
			return false
	return true


## The walkable square for a point: its own, else the nearest neighbour it can see.
func _square_of(v: Vector2) -> Vector2i:
	var grid: Vector2i = layout["grid"]
	var c := _cell(v).clamp(Vector2i(-MARGIN_CELLS, -MARGIN_CELLS), grid + Vector2i(MARGIN_CELLS - 1, MARGIN_CELLS - 1))
	if _walkable(c):
		return c
	var best := c
	var cost := INF
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var n := c + Vector2i(dx, dy)
			if not _walkable(n):
				continue
			var k := v.distance_to(_cell_center(n)) + (0.0 if _sight(v, _cell_center(n)) else 1000.0)
			if k < cost:
				cost = k
				best = n
	return best


func _flow_to(goal: Vector2i) -> Dictionary:
	if flow.has(goal):
		return flow[goal]
	if flow.size() > 40:
		flow.clear()
	var steps := {goal: 0}
	var queue: Array = [goal]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d in STEPS:
			var n: Vector2i = c + d
			if not steps.has(n) and _walkable(n):
				steps[n] = int(steps[c]) + 1
				queue.append(n)
	flow[goal] = steps
	return steps


func steer(e: Vector2, p: Vector2) -> Vector2:
	var le := e - position
	var lp := p - position
	if _sight(le, lp):
		return p
	var steps := _flow_to(_square_of(lp))
	var cur := _square_of(le)
	if not steps.has(cur):
		return p  # shut off from the target: press towards it
	var way := _cell_center(cur)
	for i in 6:  # look ahead for the farthest square along the way still in plain sight
		if int(steps[cur]) == 0:
			return p if le.distance_to(way) < 30.0 else position + way
		var next := cur
		for d in STEPS:
			if int(steps.get(cur + d, 1 << 30)) < int(steps[cur]):
				next = cur + d
				break
		var centre := _cell_center(next)
		if le.distance_to(way) > 14.0 and not _sight(le, centre):
			break
		cur = next
		way = centre
	return position + way


## Liang-Barsky: does the segment a-b cross rectangle r?
static func _segment_hits(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var d := b - a
	var end := r.end
	var t0 := 0.0
	var t1 := 1.0
	if absf(d.x) < 0.00001:
		if a.x < r.position.x or a.x > end.x:
			return false
	else:
		var k0 := (r.position.x - a.x) / d.x
		var k1 := (end.x - a.x) / d.x
		t0 = maxf(t0, minf(k0, k1))
		t1 = minf(t1, maxf(k0, k1))
	if absf(d.y) < 0.00001:
		if a.y < r.position.y or a.y > end.y:
			return false
	else:
		var k0 := (r.position.y - a.y) / d.y
		var k1 := (end.y - a.y) / d.y
		t0 = maxf(t0, minf(k0, k1))
		t1 = minf(t1, maxf(k0, k1))
	return t0 <= t1


# --- Drawing --------------------------------------------------------------------------------------

func _draw() -> void:
	var cleared := is_cleared()
	var dim := 0.0 if not cleared else 0.35  # a cleared camp turns ashen
	var inner: Rect2 = layout["inner"]
	# Trampled dirt inside the palisade, with darker patches and paths from the gates.
	var dirt: Color = look["dirt"]
	var paved: Array = []  # a shaped camp: one patch per open square, reaching the fences
	if shaped:
		for cell: Vector2i in layout["open"]:  # out to a fence's line, back to it at an entrance
			var r := Rect2(_cell_center(cell) - Vector2(Layout.TILE, Layout.TILE) * 0.5, Vector2(Layout.TILE, Layout.TILE))
			for side in [[SIDE_LEFT, Vector2i.LEFT], [SIDE_TOP, Vector2i.UP], [SIDE_RIGHT, Vector2i.RIGHT], [SIDE_BOTTOM, Vector2i.DOWN]]:
				var next: Vector2i = cell + side[1]
				if layout["solid"].has(next):
					r = r.grow_side(side[0], Layout.TILE * 0.5)
				elif not layout["open"].has(next):
					r = r.grow_side(side[0], -Layout.TILE * 0.5)
			paved.append(r)
		for r in paved:
			draw_rect(r, dirt)
	else:
		draw_rect(inner.grow(6.0), Color(dirt, 1.0 if squat else 0.9))  # the park's walk must not show through
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position)
	for i in mini(int(inner.get_area() / 30000.0), 70):
		var p := inner.position + Vector2(rng.randf(), rng.randf()) * inner.size
		if shaped and not paved.any(func(r): return minf(r.size.x, r.size.y) > 80.0 and r.grow(-40.0).has_point(p)):
			continue
		draw_circle(p, rng.randf_range(18.0, 52.0), Color(dirt.darkened(0.25), 0.55))
	for g in layout["gates"]:
		# straight in from the gate, then across to the fire: an L-shaped trodden path
		var n: Vector2 = g["normal"]
		var start: Vector2 = g["center"] + n * 22.0
		var bend: Vector2 = start - n * (start.dot(n))  # level with the camp's center line
		var path_col := Color(dirt.lightened(0.08), 0.8)
		if shaped:  # the way to the fire bends round fences, so only the mouth is trodden
			draw_line(start, start - n * Layout.TILE * 2.0, path_col, 30.0)
			continue
		draw_line(start, bend, path_col, 30.0)
		draw_line(bend, layout["fire"], path_col, 26.0)
		draw_circle(bend, 15.0, path_col)
	for p in layout["posts"]:  # the Stronghold's yard: a ring of short fence posts
		draw_circle(p + Vector2(0, 3), 4.5, OUTLINE)
		draw_circle(p, 3.5, look["wood"].lightened(0.2).lerp(Color(0.4, 0.4, 0.4), dim))

	# Everything with height, back to front.
	var items: Array = []
	for wl in layout["walls"]:
		items.append([wl["rect"].end.y, "wall", wl])
	for b in layout["buildings"]:
		items.append([b["rect"].end.y, b["kind"], b])
	for g in layout["gates"]:
		var side: Vector2 = g["normal"].orthogonal() * g["width"] * 0.5
		items.append([g["center"].y + side.y + 12.0, "gatepost", g["center"] + side])
		items.append([g["center"].y - side.y + 12.0, "gatepost", g["center"] - side])
	for gate in layout.get("inner_gates", []):
		items.append([gate["rect"].end.y, "innergate", gate])
	items.append([layout["fire"].y + 8.0, "fire", layout["fire"]])
	items.append([layout["banner"].y + 4.0, "banner", layout["banner"]])
	items.sort_custom(func(a, b): return a[0] < b[0])
	for it in items:
		if squat and it[1] != "innergate" and CampArt.item(self, it, cleared):
			continue
		match it[1]:
			"innergate":
				_draw_inner_gate(it[2], cleared, dim)
			"wall":
				_draw_wall(it[2], dim)
			"tent":
				_draw_tent(it[2]["rect"], dim)
			"hut":
				_draw_hut(it[2]["rect"], dim)
			"tower":
				_draw_tower(it[2]["rect"], dim)
			"crates":
				_draw_crates(it[2]["rect"], it[2]["flip"], dim)
			"gatepost":
				_draw_stake(it[2] + Vector2(0, 12), 12.0, 40.0, _wood(dim), true)
			"fire":
				_scaled_at(it[2])
				_draw_fire_pit(it[2], dim)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"banner":
				_scaled_at(it[2])
				_draw_banner_pole(it[2], cleared)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A gate between two sections: shut and padlocked until its section's guards are dead.
func _draw_inner_gate(g: Dictionary, cleared: bool, dim: float) -> void:
	var shut: bool = int(g["level"]) > open_level and not cleared
	var half: Vector2 = (Vector2.RIGHT if g["horizontal"] else Vector2.DOWN) * Layout.GATE * 0.5
	var a: Vector2 = g["center"] - half
	var b: Vector2 = g["center"] + half
	if squat:
		CampArt.gate(self, a, b, shut, g["into"], Color(0.66, 0.66, 0.72) if cleared else Color.WHITE)
		return
	for post in [a, b]:
		_draw_stake(post + Vector2(0, 12), 12.0, 40.0, _wood(dim), true)
	if shut:
		var r: Rect2 = g["rect"]
		draw_rect(r.grow_individual(0, 14, 0, 0), _wood(dim).darkened(0.15))
		draw_rect(r.grow_individual(0, 14, 0, 0), OUTLINE, false, 2.0)
		draw_rect(Rect2(g["center"] - Vector2(8, 14), Vector2(16, 14)), Color("d4a017"))


func _wood(dim: float) -> Color:
	return look["wood"].lerp(Color(0.38, 0.38, 0.4), dim)


## One pointed palisade stake standing at base (bottom center): lit left face, shaded right.
func _draw_stake(base: Vector2, w: float, h: float, wood: Color, cap := false) -> void:
	var l := base.x - w * 0.5
	var r := base.x + w * 0.5
	var top := base.y - h
	var tip := top - w * 0.6
	var pts := PackedVector2Array([Vector2(l, base.y), Vector2(l, top), Vector2(base.x, tip), Vector2(r, top), Vector2(r, base.y)])
	draw_colored_polygon(pts, wood.lightened(0.12))
	draw_colored_polygon(PackedVector2Array([Vector2(base.x, base.y), Vector2(base.x, tip), Vector2(r, top), Vector2(r, base.y)]), wood.darkened(0.28))
	pts.append(pts[0])
	draw_polyline(pts, OUTLINE, 2.0)
	if cap:  # gate posts: an iron band
		draw_rect(Rect2(l, top + 6.0, w, 4.0), Color("3a3640"))


## A run of palisade. Horizontal runs show the stakes' faces; vertical runs show them stacked
## one behind another, drawn top to bottom so the nearer stakes overlap.
## Batched: every stake's two-tone faces go out as one triangle list and all their outlines as
## one multiline, so a whole run costs a handful of draw calls (one call per stake was ~3x the
## enemies' draw calls when a big camp was on screen).
func _draw_wall(wl: Dictionary, dim: float) -> void:
	var r: Rect2 = wl["rect"]
	var wood := _wood(dim)
	var lit := wood.lightened(0.12)
	var shade := wood.darkened(0.28)
	draw_rect(Rect2(r.position + Vector2(4, 8), r.size), Color(0, 0, 0, 0.28))  # shadow
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var lines := PackedVector2Array()
	if wl["horizontal"]:
		var n := maxi(1, roundi(r.size.x / 9.0))
		var sw := r.size.x / n
		for i in n:
			var h := 30.0 + float((i * 7 + int(r.position.x)) % 5) * 1.6
			_stake_tris(Vector2(r.position.x + sw * (i + 0.5), r.end.y), sw, h, lit, shade, pts, cols, idx, lines)
	else:
		# Seen end-on down its length: one tall column of stakes, banded where each meets the next,
		# with the end stake's point at the top.
		var w := r.size.x * 0.62
		var l := r.get_center().x - w * 0.5
		var rr := l + w
		var top := r.position.y - 30.0
		var cx := r.get_center().x
		var o := 0
		for q in [[Vector2(l, top), Vector2(cx, top), Vector2(cx, r.end.y), Vector2(l, r.end.y), lit], [Vector2(cx, top), Vector2(rr, top), Vector2(rr, r.end.y), Vector2(cx, r.end.y), shade]]:
			for k in 4:
				pts.append(q[k])
				cols.append(q[4])
			idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
			o += 4
		for p in [Vector2(l, top), Vector2(cx, top - w * 0.6), Vector2(cx, top)]:
			pts.append(p)
			cols.append(lit)
		for p in [Vector2(cx, top), Vector2(cx, top - w * 0.6), Vector2(rr, top)]:
			pts.append(p)
			cols.append(shade)
		idx.append_array([o, o + 1, o + 2, o + 3, o + 4, o + 5])
		lines.append_array([Vector2(l, top), Vector2(l, r.end.y), Vector2(rr, top), Vector2(rr, r.end.y), Vector2(l, r.end.y), Vector2(rr, r.end.y),
			Vector2(l, top), Vector2(cx, top - w * 0.6), Vector2(cx, top - w * 0.6), Vector2(rr, top)])
		var n := maxi(1, roundi(r.size.y / 10.0))
		for i in range(1, n):
			var y := top + 30.0 + r.size.y * i / n
			lines.append_array([Vector2(l + 1.0, y), Vector2(rr - 1.0, y)])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)
	draw_multiline(lines, OUTLINE, 2.0)
	if wl["horizontal"]:
		draw_line(Vector2(r.position.x, r.end.y - 18.0), Vector2(r.end.x, r.end.y - 18.0), OUTLINE.lerp(wood, 0.25), 3.0)


## One stake (as _draw_stake) appended to a batch: triangles with colors, and outline segments.
func _stake_tris(base: Vector2, w: float, h: float, lit: Color, shade: Color, pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, lines: PackedVector2Array) -> void:
	var l := base.x - w * 0.5
	var r := base.x + w * 0.5
	var top := base.y - h
	var tip := Vector2(base.x, top - w * 0.6)
	var o := pts.size()
	for p in [Vector2(l, base.y), Vector2(l, top), tip, Vector2(base.x, base.y)]:  # lit left half
		pts.append(p)
		cols.append(lit)
	for p in [Vector2(base.x, base.y), tip, Vector2(r, top), Vector2(r, base.y)]:  # shaded right half
		pts.append(p)
		cols.append(shade)
	idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3, o + 4, o + 5, o + 6, o + 4, o + 6, o + 7])
	lines.append_array([Vector2(l, base.y), Vector2(l, top), Vector2(l, top), tip, tip, Vector2(r, top), Vector2(r, top), Vector2(r, base.y)])


func _shadow(r: Rect2) -> void:
	draw_set_transform(Vector2(r.get_center().x + 4.0, r.end.y - 2.0), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, r.size.x * 0.62, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _outline_poly(pts: PackedVector2Array, w := 2.0) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, OUTLINE, w)


func _draw_tent(r: Rect2, dim: float) -> void:
	_shadow(r)
	var canvas: Color = look["canvas"].lerp(Color(0.45, 0.45, 0.47), dim)
	var base := r.end.y
	var cx := r.get_center().x
	var apex := Vector2(cx, r.position.y - 14.0)
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, base), apex, Vector2(cx, base)]), canvas.lightened(0.08))
	draw_colored_polygon(PackedVector2Array([Vector2(cx, base), apex, Vector2(r.end.x, base)]), canvas.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 8.0, base), Vector2(cx, base - 22.0), Vector2(cx + 8.0, base)]), OUTLINE.lerp(canvas, 0.2))
	_outline_poly(PackedVector2Array([Vector2(r.position.x, base), apex, Vector2(r.end.x, base)]))
	draw_line(apex, apex + Vector2(0, -8), OUTLINE, 3.0)
	draw_line(apex + Vector2(0, -8), apex + Vector2(7, -5), color.lerp(Color(0.4, 0.4, 0.4), dim * 2.0), 3.0)  # pennant


func _draw_hut(r: Rect2, dim: float) -> void:
	_shadow(r)
	var wood := _wood(dim)
	var roof: Color = look["roof"].lerp(Color(0.42, 0.42, 0.44), dim)
	var wall := Rect2(r.position.x + 3.0, r.position.y + r.size.y * 0.3, r.size.x - 6.0, r.size.y * 0.7)
	draw_rect(wall, wood.darkened(0.12))
	for i in range(1, 4):
		var y := wall.position.y + wall.size.y * i / 4.0
		draw_line(Vector2(wall.position.x, y), Vector2(wall.end.x, y), wood.darkened(0.35), 1.5)
	draw_rect(Rect2(wall.get_center().x - 7.0, wall.end.y - 18.0, 14.0, 18.0), OUTLINE.lerp(wood, 0.15))
	draw_rect(wall, OUTLINE, false, 2.0)
	var eave := r.position.y + r.size.y * 0.42
	var ridge := r.position.y - 12.0
	var cx := r.get_center().x
	var left := PackedVector2Array([Vector2(r.position.x - 5.0, eave), Vector2(r.position.x + 8.0, ridge), Vector2(cx, ridge), Vector2(cx, eave)])
	var right := PackedVector2Array([Vector2(cx, eave), Vector2(cx, ridge), Vector2(r.end.x - 8.0, ridge), Vector2(r.end.x + 5.0, eave)])
	draw_colored_polygon(left, roof.lightened(0.1))
	draw_colored_polygon(right, roof.darkened(0.22))
	for i in range(1, 3):  # thatch rows
		var y := lerpf(ridge, eave, i / 3.0)
		draw_line(Vector2(r.position.x - 1.0, y), Vector2(r.end.x + 1.0, y), roof.darkened(0.4), 1.5)
	_outline_poly(PackedVector2Array([Vector2(r.position.x - 5.0, eave), Vector2(r.position.x + 8.0, ridge), Vector2(r.end.x - 8.0, ridge), Vector2(r.end.x + 5.0, eave)]))


func _draw_tower(r: Rect2, dim: float) -> void:
	_shadow(r)
	var wood := _wood(dim)
	var deck := r.position.y - 30.0
	for x in [r.position.x + 4.0, r.end.x - 4.0]:  # legs and braces
		draw_line(Vector2(x, r.end.y), Vector2(x, deck + 10.0), OUTLINE, 6.0)
		draw_line(Vector2(x, r.end.y), Vector2(x, deck + 10.0), wood.darkened(0.15), 3.5)
	draw_line(Vector2(r.position.x + 4.0, r.end.y - 4.0), Vector2(r.end.x - 4.0, deck + 14.0), wood.darkened(0.4), 2.5)
	draw_line(Vector2(r.end.x - 4.0, r.end.y - 4.0), Vector2(r.position.x + 4.0, deck + 14.0), wood.darkened(0.4), 2.5)
	var top := Rect2(r.position.x - 5.0, deck, r.size.x + 10.0, 12.0)
	draw_rect(top, wood.lightened(0.1))
	draw_rect(Rect2(top.position.x, top.end.y - 5.0, top.size.x, 5.0), wood.darkened(0.3))
	draw_rect(top, OUTLINE, false, 2.0)
	for i in 4:  # railing
		var x := top.position.x + 3.0 + (top.size.x - 6.0) * i / 3.0
		draw_line(Vector2(x, deck), Vector2(x, deck - 12.0), OUTLINE, 3.0)
	draw_line(Vector2(top.position.x + 2.0, deck - 12.0), Vector2(top.end.x - 2.0, deck - 12.0), OUTLINE, 3.0)
	draw_line(Vector2(top.position.x + 2.0, deck - 12.0), Vector2(top.end.x - 2.0, deck - 12.0), wood.lightened(0.2), 1.5)


func _draw_crates(r: Rect2, flip: bool, dim: float) -> void:
	_shadow(r)
	var wood: Color = Color("9a6a3a").lerp(Color(0.42, 0.42, 0.44), dim)
	var k: float = r.size.x / 36.0  # the boxes were laid out for a 36 px wide stack
	var boxes := [Rect2(0, 8, 22, 22), Rect2(18, 12, 18, 18), Rect2(6, -8, 18, 17)]
	if flip:
		boxes = [Rect2(14, 8, 22, 22), Rect2(0, 12, 18, 18), Rect2(12, -8, 18, 17)]
	boxes = boxes.map(func(b): return Rect2(r.position + b.position * k, b.size * k))
	for b in boxes:
		draw_rect(b, wood)
		draw_rect(Rect2(b.position, Vector2(b.size.x, b.size.y * 0.3)), wood.lightened(0.15))
		draw_line(b.position + Vector2(0, b.size.y * 0.3), b.end, wood.darkened(0.35), 2.0)
		draw_rect(b, OUTLINE, false, 2.0)


func _draw_fire_pit(p: Vector2, dim: float) -> void:
	draw_circle(p + Vector2(0, 2), 17.0, Color(0, 0, 0, 0.3))
	for i in 7:
		var s := p + Vector2.from_angle(TAU * i / 7.0) * Vector2(14.0, 10.0)
		draw_circle(s, 5.0, OUTLINE)
		draw_circle(s + Vector2(-0.5, -0.5), 3.8, look["stone"].lerp(Color(0.3, 0.3, 0.3), dim))
	draw_line(p + Vector2(-9, 4), p + Vector2(9, -3), Color("4a2e1c"), 5.0)
	draw_line(p + Vector2(-9, -3), p + Vector2(9, 4), Color("5a3a24"), 5.0)
	if is_cleared():
		draw_circle(p, 7.0, Color(0.25, 0.24, 0.24))


func _draw_banner_pole(p: Vector2, cleared: bool) -> void:
	if cleared:  # snapped pole, the flag lying in the dirt
		draw_line(p, p + Vector2(0, -16), OUTLINE, 6.0)
		draw_line(p, p + Vector2(0, -16), look["wood"].darkened(0.1), 3.5)
		draw_line(p + Vector2(4, 6), p + Vector2(46, 2), OUTLINE, 5.0)
		draw_line(p + Vector2(4, 6), p + Vector2(46, 2), look["wood"].darkened(0.1), 3.0)
		var flag := PackedVector2Array([p + Vector2(30, 4), p + Vector2(52, 8), p + Vector2(44, 16), p + Vector2(26, 14)])
		draw_colored_polygon(flag, color.darkened(0.55))
		_outline_poly(flag, 1.5)
		return
	draw_circle(p + Vector2(3, 2), 6.0, Color(0, 0, 0, 0.3))
	draw_line(p, p + Vector2(0, -70), OUTLINE, 6.0)
	draw_line(p, p + Vector2(0, -70), look["wood"].lightened(0.1), 3.5)
	draw_circle(p + Vector2(0, -72), 4.0, OUTLINE)
	draw_circle(p + Vector2(0, -72), 2.6, Color("e8c07a"))


## The animated bits: flames (or smoke once cleared), gate torches and the waving flag.
## The fire and the banner are drawn PROP_K times larger, around their own spot, to suit the yard.
const PROP_K := 1.7

func _scaled_at(p: Vector2, ci: CanvasItem = null) -> void:
	(ci if ci != null else self).draw_set_transform(p - p * PROP_K, 0.0, Vector2(PROP_K, PROP_K))


func _draw_live() -> void:
	var cleared := is_cleared()
	var f: Vector2 = layout["fire"]
	if squat:
		f.y -= CampArt.FLAME_RISE
	_scaled_at(f, live)
	if cleared:
		for i in 3:
			var k := fmod(t * 0.35 + i / 3.0, 1.0)
			live.draw_circle(f + Vector2(sin(t + i * 2.0) * 6.0 + k * 10.0, -10.0 - k * 50.0), 5.0 + k * 9.0, Color(0.55, 0.55, 0.58, 0.32 * (1.0 - k)))
	else:
		CreatureArt.glow(live, f + Vector2(0, -6), 60.0, Color("ff9a3d"), 0.22 + 0.05 * sin(t * 9.0))
		for i in 3:
			var fl := 0.8 + 0.25 * sin(t * (11.0 + i * 3.0) + i)
			var x := (i - 1) * 5.0
			var pts := PackedVector2Array([f + Vector2(x - 6, 2), f + Vector2(x, -20.0 * fl - (6.0 if i == 1 else 0.0)), f + Vector2(x + 6, 2)])
			live.draw_colored_polygon(pts, Color("ff7a2e") if i != 1 else Color("ffb347"))
		live.draw_colored_polygon(PackedVector2Array([f + Vector2(-3, 2), f + Vector2(0, -9.0 - 2.0 * sin(t * 13.0)), f + Vector2(3, 2)]), Color("fff0a0"))
		live.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for g in layout["gates"]:  # a torch on each gate post
			var side: Vector2 = g["normal"].orthogonal() * g["width"] * 0.5
			for s in [side, -side]:
				var tp: Vector2 = g["center"] + s + Vector2(0, 12 - 40.0 - 12.0)
				CreatureArt.glow(live, tp, 26.0, Color("ffb347"), 0.25)
				live.draw_circle(tp, 4.0 + 1.2 * sin(t * 12.0 + s.x), Color("ffb347"))
				live.draw_circle(tp + Vector2(0, -1), 2.0, Color("fff0a0"))
		_scaled_at(layout["banner"], live)
		var b: Vector2 = layout["banner"] + Vector2(0, -68)
		var pts := PackedVector2Array()
		for i in 7:  # the flag's top edge, waving
			pts.append(b + Vector2(i * 6.0, sin(t * 4.0 - i * 0.8) * (i * 0.6)))
		for i in range(6, -1, -1):
			pts.append(b + Vector2(i * 6.0, 22.0 - i * 1.2 + sin(t * 4.0 - i * 0.8) * (i * 0.6)))
		live.draw_colored_polygon(pts, color.darkened(0.15))
		var half_pts := PackedVector2Array()
		for i in 7:
			half_pts.append(pts[i])
		for i in range(6, -1, -1):
			half_pts.append(pts[i].lerp(pts[13 - i], 0.4))
		live.draw_colored_polygon(half_pts, color.lightened(0.15))
		pts.append(pts[0])
		live.draw_polyline(pts, OUTLINE, 2.0)
		live.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
