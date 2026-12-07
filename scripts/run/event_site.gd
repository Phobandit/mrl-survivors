extends Node2D
## One map event (GameData.EVENTS): its area on the ground, its task and progress.
## States: "idle" (waiting for you to arrive), "active" (task running, time limit ticking),
## then "done", "failed" or "expired" while it fades away. The EventDirector creates sites,
## updates them each frame and forwards enemy kills to them.
## In the Test Lab (planned events) every site is one variant of its type (GameData.EVENT_VARIANTS):
## Blood Ritual Pulse / Sacrifice, Champion Hunt Twins / Retinue, Beacon Drifting / Two Beacons,
## Nests Spread / Guarded. `def` is the type's row with the variant's keys merged over it.

const NestScript = preload("res://scripts/run/nest.gd")
const SPREAD_NEST_ZONE := 130.0  # Spread Nests: you start the event this close to a nest (plus the usual pad)

var world
var director
var type_id := ""
var def: Dictionary = {}
var color := Color.WHITE
var state := "idle"
var radius := 200.0
var goal := 1
var progress := 0.0      # in goal units (kills, champions, seconds, nests)
var time_left := 0.0
var idle_t := 0.0
var noticed := false
var t := 0.0
var fade := 1.0
var gone := false        # fully faded out: the director frees it
var members: Array = []  # champions / nests that belong to this event
var spawn_acc := 0.0
var wave_t := 1.5
var chest_pos := Vector2.ZERO
var player_inside := false
var wake_t := 0.0        # run time the director wakes this planned site (it may wait for a free slot)
var variant := ""        # "" (plain, old scheduler) or the variant id inside GameData.EVENT_VARIANTS[type_id]
var pulse_t := 1.5       # Blood Ritual: seconds to the next surge
var champs: Array = []   # Champion Hunt: the champions still standing
var twin_idx := {}       # Twins: how many swaps each twin has made
var swap_t := 0.0        # Twins: the swap beat; both twins are untouchable while it runs
var vuln = null          # Twins: the one that can be hurt
var beacon_rel: Array = []   # Two Beacons: each beacon's offset from position
var charges := [0.0, 0.0]    # Two Beacons: each beacon's charge, in seconds
var lock_t := [0.0, 0.0]     # Two Beacons: seconds a full beacon stays locked before it may drain
const BEACON_LOCK := 8.0
var nest_rel: Array = []     # Spread Nests: each nest's offset from position
var heading := 0.0       # Drifting Beacon: which way the light is moving
var drift_phase := 0.0
var trail: Array = []    # Drifting Beacon: where it has been (global positions)
var trail_t := 0.0


func setup(w, d, id: String, pos: Vector2, var_id: String = "") -> void:
	world = w
	director = d
	type_id = id
	variant = var_id
	def = GameData.event_def(id, var_id)
	color = def["color"]
	position = pos
	chest_pos = pos
	radius = float(def["radius"])
	time_left = float(def["time"])
	state = "dormant"
	_set_goal()
	_plan_geometry()
	heading = director.rng.randf() * TAU
	drift_phase = director.rng.randf() * TAU


## Where a variant's extra spots lie (second beacon, spread nests), picked clear of camps.
func _plan_geometry() -> void:
	var rr := radius + GameData.CAMP_PAD
	if variant == "two":
		var off := Vector2.from_angle(director.rng.randf() * TAU) * float(def["gap"])
		for attempt in 30:
			var o := Vector2.from_angle(director.rng.randf() * TAU) * float(def["gap"])
			if world.is_clear(position + o, rr):
				off = o
				break
		beacon_rel = [Vector2.ZERO, off]
	elif variant == "spread":
		var ring: Array = def["nest_ring"]
		var base: float = director.rng.randf() * TAU
		for i in int(def["count"]):
			var o := Vector2.from_angle(base + TAU * i / float(def["count"])) * float(ring[1])
			for attempt in 20:
				var c: Vector2 = Vector2.from_angle(base + TAU * i / float(def["count"]) + director.rng.randf_range(-0.3, 0.3)) * director.rng.randf_range(float(ring[0]), float(ring[1]))
				if world.is_clear(position + c, 90.0):
					o = c
					break
			nest_rel.append(o)


## The global centres of the event's areas: both beacons, else just its position (edge arrows, minimap).
func points() -> Array:
	var out: Array = []
	if variant == "two":
		for o in beacon_rel:
			out.append(position + o)
	else:
		out.append(position)
	return out


## How far p is from the event for starting it and showing its panel (compared with radius):
## the nearest beacon, or the nearest nest of a spread event, else the distance to its centre.
func trigger_dist(p: Vector2) -> float:
	if variant == "two":
		return minf(p.distance_to(position + beacon_rel[0]), p.distance_to(position + beacon_rel[1]))
	if variant == "spread":
		var best := INF
		for o in nest_rel:
			best = minf(best, p.distance_to(position + o))
		return best + radius - SPREAD_NEST_ZONE
	return p.distance_to(position)


func _set_goal() -> void:
	match type_id:
		"ritual":
			goal = 100 if variant == "sacrifice" else int(def["kills"]) + int(world.time / 60.0 * float(def["kills_per_min"]))
		"champions", "nests":
			goal = int(def["count"])
		"beacon":
			goal = int(def["charge"]) * (2 if variant == "two" else 1)


## A planned site becomes a live event (the director calls this at its wake time).
func wake() -> void:
	if state != "dormant":
		return
	state = "idle"
	idle_t = 0.0
	_set_goal()  # (the ritual's kill goal grows with the run clock)
	if type_id == "nests":
		_spawn_nests()
		if variant == "guarded":
			_spawn_guards()


## "1:30-3:00": where the wake time falls, to the nearest 15 s, as a vague window for the map.
## It is drawn after a small hourglass (`draw_hourglass`), not the word "around" (feedback 94).
func window_text() -> String:
	var half: float = GameData.EVENT_WINDOW / 2.0
	var a := roundf((wake_t - half) / 15.0) * 15.0
	var b := a + GameData.EVENT_WINDOW
	a = maxf(a, 0.0)
	return "%d:%02d-%d:%02d" % [int(a) / 60, int(a) % 60, int(b) / 60, int(b) % 60]


## A small hourglass centred on c, h px tall (drawn, since the game font has no hourglass glyph).
static func draw_hourglass(ci: CanvasItem, c: Vector2, h: float, col: Color) -> void:
	var w := h * 0.7
	var top := c.y - h / 2.0
	var bot := c.y + h / 2.0
	ci.draw_colored_polygon(PackedVector2Array([Vector2(c.x - w / 2.0, top), Vector2(c.x + w / 2.0, top), c]), col)
	ci.draw_colored_polygon(PackedVector2Array([c, Vector2(c.x + w / 2.0, bot), Vector2(c.x - w / 2.0, bot)]), col)
	ci.draw_line(Vector2(c.x - w / 2.0 - 1.0, top), Vector2(c.x + w / 2.0 + 1.0, top), col, 1.5)
	ci.draw_line(Vector2(c.x - w / 2.0 - 1.0, bot), Vector2(c.x + w / 2.0 + 1.0, bot), col, 1.5)


# --- Text for the HUD ----------------------------------------------------------------------

func title() -> String:
	return def["name"]


func task_text() -> String:
	var txt: String = Loc.t(def["task"]) if variant != "" else def["task"]
	if not "%d" in txt:
		return txt
	return txt % (int(def["charge"]) if variant == "two" else goal)


func progress_ratio() -> float:
	return clampf(progress / maxf(1.0, float(goal)), 0.0, 1.0)


func progress_text() -> String:
	match type_id:
		"ritual":
			if variant == "sacrifice":
				return Loc.t("Blood meter %d%%  -  only marked kills count") % int(progress)
			return Loc.t("%d / %d kills in the circle") % [int(progress), goal]
		"champions":
			return Loc.t("%d / %d champions slain") % [int(progress), goal]
		"beacon":
			if variant == "two":
				return Loc.t("Beacons: %d / %d s and %d / %d s%s") % [int(charges[0]), int(def["charge"]), int(charges[1]), int(def["charge"]), "" if player_inside else Loc.t("  -  get into a light!")]
			return Loc.t("%d / %d seconds in the light%s") % [int(progress), goal, "" if player_inside else Loc.t("  -  get back in!")]
		"nests":
			return Loc.t("%d / %d nests destroyed") % [int(progress), goal]
	return ""


func is_live() -> bool:
	return state == "idle" or state == "active"


# --- Update -------------------------------------------------------------------------------

func update(delta: float) -> void:
	t += delta
	var d: float = trigger_dist(world.player.position)
	match state:
		"dormant":
			pass  # a landmark on the ground and the map until the director wakes it
		"idle":
			idle_t += delta
			if d < radius + GameData.EVENT_START_PAD:
				_start()  # (shows the summary too, if you got here before seeing it)
			elif not noticed and d < GameData.EVENT_NOTICE_DIST + radius * 0.5:
				noticed = true
				world.hud.show_event_notice(self)
			elif idle_t > GameData.EVENT_IDLE_TIME and d > 900.0:
				finish("expired")
		"active":
			time_left -= delta
			player_inside = d < radius
			if variant == "spread":
				player_inside = false
			_tick_task(delta)
			if progress >= goal:
				_complete()
			elif time_left <= 0.0:
				finish("failed")
		_:
			fade -= delta / 1.2
			if fade <= 0.0:
				gone = true
	queue_redraw()


func _tick_task(delta: float) -> void:
	match type_id:
		"ritual":
			if variant == "":  # the plain ritual draws extra enemies toward the circle
				spawn_acc += float(def["spawn_rate"]) * delta
				while spawn_acc >= 1.0:
					spawn_acc -= 1.0
					_spawn_foe(position + Vector2.from_angle(randf() * TAU) * (radius + randf_range(200.0, 320.0)))
				return
			pulse_t -= delta
			if pulse_t <= 0.0:
				pulse_t = float(def["pulse_every"])
				_pulse()
			if variant == "sacrifice":  # the blood meter drains slowly and rests at zero
				progress = maxf(0.0, progress - float(def["drain"]) * delta)
		"champions":
			if variant == "twin":
				_tick_twins(delta)
		"beacon":
			if variant == "two":
				_tick_two(delta)
			else:
				if variant == "moving":
					_drift(delta)
				if player_inside:
					progress += delta
			wave_t -= delta
			if wave_t <= 0.0:
				wave_t = float(def["wave_every"])
				var n: int = int(def["wave_size"]) + int(world.time / 90.0)
				if variant == "two":
					n = ceili(n * 0.6)
				for c in points():
					var off := randf() * TAU
					for i in n:
						_spawn_foe(c + Vector2.from_angle(off + TAU * i / n) * (radius + 280.0))  # always outside the light


## Blood Ritual surge: a handful of enemies summoned into the circle (about 1 s to form). In
## Sacrifice, some are marked: tougher, slower to approach, and the only kills that fill the meter.
func _pulse() -> void:
	var n: int = int(def["pulse_size"]) + int(world.time / 60.0 * float(def["pulse_per_min"]))
	var sacrifice := variant == "sacrifice"
	var marked_n := 0
	for i in n:
		if world.wave_count() >= world.MAX_ENEMIES + 40:
			return
		var pos := position + Vector2.from_angle(randf() * TAU) * radius * sqrt(randf_range(0.04, 0.9))
		var e = world.spawn_enemy(world._pick_type(), pos, false)
		e.summon_t = float(def["summon_time"])
		e.summon_len = e.summon_t
		e.modulate = Color(1, 1, 1, 0.45)
		world.spawn_effect("ring", pos, color, e.radius * 2.2, e.summon_t)
		if sacrifice and (randf() < float(def["mark_chance"]) or (i == n - 1 and marked_n == 0)):
			marked_n += 1
			e.marked = true
			e.max_hp *= float(def["mark_hp"])
			e.hp = e.max_hp
			e.event_steer = true
			e.event_owner = self
			e.queue_redraw()


## Twin Champions: a swap beat after each threshold; the shielded twin backs off from the hero.
func _tick_twins(delta: float) -> void:
	if swap_t <= 0.0:
		return
	swap_t -= delta
	if swap_t <= 0.0:
		_finish_swap()


## Drifting Beacon: the light curves along a path, slower the further you are, steering round camps and other sites.
func _drift(delta: float) -> void:
	var pd: float = position.distance_to(world.player.position)
	var k := clampf((pd - float(def["drift_near"])) / (float(def["drift_far"]) - float(def["drift_near"])), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var spd: float = float(world.player.stats["speed"]) * float(def["drift_speed"]) * lerpf(1.0, float(def["drift_far_mult"]), k)
	chest_pos = position
	heading += sin(t * 0.45 + drift_phase) * 0.55 * delta
	for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4]:
		var np: Vector2 = position + Vector2.from_angle(heading + turn) * spd * delta
		if _drift_ok(np):
			position = np
			heading += turn * 0.5
			break
	trail_t -= delta
	if trail_t <= 0.0:
		trail_t = 0.35
		trail.append(position)
		if trail.size() > 40:
			trail.pop_front()


func _drift_ok(p: Vector2) -> bool:
	if not world.is_clear(p, radius * 0.7):
		return false
	for o in director.sites:
		if o != self and o.position.distance_to(p) < radius + o.radius + 60.0:
			return false
	return true


## Two Beacons: each charges while you stand in it and drains slowly when you leave it.
func _tick_two(delta: float) -> void:
	var cap := float(def["charge"])
	player_inside = false
	for i in 2:
		var c: Vector2 = position + beacon_rel[i]
		if world.player.position.distance_to(c) < radius:
			player_inside = true
			charges[i] = minf(cap, charges[i] + delta)
			lock_t[i] = BEACON_LOCK  # a full beacon stays lit for a while after you step away
			chest_pos = c
		elif charges[i] >= cap and lock_t[i] > 0.0:
			lock_t[i] -= delta
		else:
			charges[i] = maxf(0.0, charges[i] - float(def["drain"]) * delta)
	progress = charges[0] + charges[1]


func _spawn_foe(pos: Vector2) -> void:
	if world.wave_count() >= world.MAX_ENEMIES + 40:
		return
	world.spawn_enemy(world._pick_type(), pos, false)


func _start() -> void:
	state = "active"
	if not noticed:
		noticed = true
		world.hud.show_event_notice(self)
	world.hud.show_banner(Loc.t("%s has begun!") % title(), "enemy_charge")
	world.spawn_effect("ring", position, color, radius, 0.5)
	if type_id == "champions":
		_spawn_champions()
	elif variant == "sacrifice" or variant == "pulse":
		pulse_t = 0.6  # the first surge follows at once


func _spawn_champions() -> void:
	var types: Array = [world._pick_type(true)]
	while types.size() < goal:
		types.append(world._pick_type())
	for i in goal:
		var pos: Vector2 = position + Vector2.from_angle(TAU * i / goal + randf_range(-0.3, 0.3)) * (radius + 70.0)
		var e = world.spawn_enemy(types[i], pos, false)
		e.make_champion(float(def["hp_mult"]), float(def["damage_mult"]))
		e.event_site = self
		members.append(e)
		champs.append(e)
		world.spawn_effect("ring", pos, color, 60.0, 0.4)
		if variant == "twin":
			e.event_owner = self
			e.event_steer = true
			twin_idx[e] = 0
		elif variant == "retinue":  # a ring of ordinary enemies round each champion
			var rn: int = int(def["retinue"])
			for k in rn:
				var rp: Vector2 = pos + Vector2.from_angle(TAU * k / rn) * (e.radius + 46.0)
				var f = world.spawn_enemy(world._pick_type(), rp, false)
				members.append(f)
	if variant == "twin" and champs.size() == 2:
		vuln = champs[0]
		champs[1].shielded = true


func _spawn_nests() -> void:
	for i in goal:
		var n = NestScript.new()
		n.setup_nest(world, self, float(def["nest_hp"]) * world._hp_mult(), float(def["spawn_every"]))
		if variant == "spread":
			n.position = position + nest_rel[i]
		else:
			n.position = position + Vector2.from_angle(TAU * i / goal + randf_range(-0.35, 0.35)) * radius * randf_range(0.45, 0.7)
		world.enemy_layer.add_child(n)
		world.enemies.append(n)
		members.append(n)


## Guarded Nests: one pack (guards plus a Captain) that sleeps until the event starts, then holds the
## ground near whichever nest you are closest to. It never respawns.
func _spawn_guards() -> void:
	var g: Array = def["guards"]
	var n := randi_range(int(g[0]), int(g[1]))
	for i in n + 1:
		var pos := position + Vector2.from_angle(randf() * TAU) * randf_range(40.0, radius * 0.5)
		var e = world.spawn_enemy(world._pick_type(), pos, false, world._hp_mult() * float(def["guard_hp"]))
		e.event_guard = 2 if i == n else 1
		if i == n:
			e.radius *= 1.3
			e.xp *= 3
		e.event_steer = true
		e.event_owner = self
		members.append(e)


## Nest hatch speed: a spread nest hatches slowly while you are away from it.
func hatch_scale(nest_pos: Vector2) -> float:
	if variant == "spread" and world.player.position.distance_to(nest_pos) > float(def["near_dist"]):
		return 1.0 / float(def["far_rate"])
	return 1.0


## Twin Champions: nothing is hurt during the swap beat or while shielded, and a hit that would cross the
## twin's next swap threshold is cut off there (the extra damage is lost) and starts the swap.
func filter_damage(e, amount: float) -> float:
	if variant != "twin" or not is_live():
		return amount
	if swap_t > 0.0 or e.shielded:
		return 0.0
	var n: int = int(def["swaps"])
	var done: int = int(twin_idx.get(e, n))
	var other = _partner(e)
	if done >= n or other == null:
		return amount
	var floor_hp: float = e.max_hp * (1.0 - float(done + 1) / float(n + 1))
	if e.hp - amount > floor_hp:
		return amount
	twin_idx[e] = done + 1
	_begin_swap(e, other)
	return maxf(e.hp - floor_hp, 0.0)


func _partner(e):
	for c in champs:
		if c != e and is_instance_valid(c) and not c.dead:
			return c
	return null


func _begin_swap(e, other) -> void:
	swap_t = float(def["swap_beat"])
	e.flash = swap_t
	other.flash = swap_t
	world.spawn_effect("ring", e.position, color, e.radius * 3.0, swap_t)
	world.spawn_effect("ring", other.position, color, other.radius * 3.0, swap_t)
	e.set_process(true)
	other.set_process(true)
	vuln = other  # (applied when the beat ends)
	e.shielded = true
	other.shielded = true  # both untouchable during the beat


func _finish_swap() -> void:
	for c in champs:
		if is_instance_valid(c) and not c.dead:
			c.shielded = c != vuln
			c.queue_redraw()


## How an event-owned enemy moves: marked enemies (Sacrifice) loiter and approach slowly, the shielded twin backs
## off from you, guards (Guarded Nests) sleep and then hold the nearest nest. `vel` is its normal chase velocity.
func steer_enemy(e, vel: Vector2, to_p: Vector2, d: float) -> Vector2:
	if e.marked:
		if d > float(def["mark_wake"]):
			return Vector2.ZERO
		return vel * float(def["mark_speed"])
	if variant == "twin":
		if swap_t > 0.0:
			return Vector2.ZERO
		if e.shielded:
			var other = _partner(e)
			if other == null:
				return vel
			var away: Vector2 = (other.position - world.player.position).normalized()
			var target: Vector2 = other.position + away * 220.0
			if e.position.distance_to(other.position) > float(def["leash"]):
				target = other.position
			var to: Vector2 = target - e.position
			if to.length() < 24.0:
				return Vector2.ZERO
			return to.normalized() * float(e.speed) * minf(1.0, to.length() / 80.0)
		return vel
	if e.event_guard > 0:
		if state != "active":
			return Vector2.ZERO  # asleep until you step into the nest area
		var best = null
		var best_d := INF
		for m in members:
			if is_instance_valid(m) and not m.dead and m.type_id == "nest":
				var dd: float = m.position.distance_squared_to(world.player.position)
				if dd < best_d:
					best_d = dd
					best = m
		if best != null and e.position.distance_to(best.position) > float(def["guard_leash"]):
			return (best.position - e.position).normalized() * float(e.speed)
		return vel
	return vel


## Called by the director for every enemy killed (while this site is live).
func on_enemy_killed(e) -> void:
	if not is_live():
		return
	match type_id:
		"ritual":
			if variant == "sacrifice":
				if state == "active" and e.marked:  # only marked kills count, wherever they die
					progress = minf(float(goal), progress + float(def["per_mark"]))
					world.spawn_effect("ring", e.position, color, 40.0, 0.35)
			elif state == "active" and not e.is_prop and e.position.distance_to(position) <= radius + e.radius:
				progress += 1.0
				world.spawn_effect("ring", e.position, color, 14.0, 0.25)
		"champions", "nests":
			if e.event_site == self:
				progress += 1.0
				chest_pos = e.position if type_id == "champions" else position
				if type_id == "champions":
					_champion_fell(e)
	if progress >= goal:
		_complete()


## A champion died: its twin loses the shield, or (Retinue) the survivors grow stronger.
func _champion_fell(e) -> void:
	champs.erase(e)
	for c in champs:
		if not is_instance_valid(c) or c.dead:
			continue
		if variant == "twin":
			c.shielded = false
			vuln = c
			swap_t = 0.0
			c.queue_redraw()
		elif variant == "retinue":
			c.damage *= 1.0 + float(def["buff_damage"])
			c.speed *= 1.0 + float(def["buff_speed"])
			c.buff_stacks += 1
			c.queue_redraw()
			world.spawn_effect("ring", c.position, Color("ff5a3a"), c.radius * 3.0, 0.4)


## The event is over: its marked enemies, twins and guards go back to being ordinary enemies.
func _release_enemies() -> void:
	for e in world.enemies:
		if e.event_owner == self:
			e.event_owner = null
			e.event_steer = false
			e.shielded = false
			e.marked = false
			e.event_guard = 0
			e.queue_redraw()


func _complete() -> void:
	if not is_live():
		return
	_release_enemies()
	state = "done"
	progress = goal
	world.spawn_pickup("event_chest", chest_pos, 1)
	world.hud.show_banner(Loc.t("%s complete!  An Event Chest appeared.") % title(), "trait")
	for i in 3:
		world.spawn_effect("ring", chest_pos, GameData.EVENT_TRAIT_COLOR, 60.0 + i * 50.0, 0.4 + i * 0.2)
	director.on_site_finished(self)


## Ends the event without a reward: "failed" (time ran out) or "expired" (never visited, or
## the boss arrived). Its champions and nests vanish.
func finish(reason: String) -> void:
	if not is_live():
		return
	var was_active := state == "active"
	_release_enemies()
	state = reason
	for m in members:
		if is_instance_valid(m) and not m.dead:
			m.dead = true
			m.visible = false
			world.spawn_effect("ring", m.position, color, m.radius * 2.0, 0.35)
	world.enemies_dirty = true
	if reason == "failed" or was_active:
		world.hud.show_banner(Loc.t("%s failed.") % title(), "")
	director.on_site_finished(self)


# --- Drawing ------------------------------------------------------------------------------

## The areas to draw: {"off", "r", "k"} each. Two Beacons has two lights (k = its own charge); Spread Nests a
## small ring round each nest; everything else one circle.
func _spots() -> Array:
	if variant == "two":
		var cap := float(def["charge"])
		return [{"off": beacon_rel[0], "r": radius, "k": charges[0] / cap}, {"off": beacon_rel[1], "r": radius, "k": charges[1] / cap}]
	if variant == "spread":
		var out: Array = []
		for o in nest_rel:
			out.append({"off": o, "r": SPREAD_NEST_ZONE, "k": progress_ratio()})
		return out
	return [{"off": Vector2.ZERO, "r": radius, "k": progress_ratio()}]


func _draw() -> void:
	var a := fade * (0.5 if state == "dormant" else 1.0)  # a dormant site is a faint landmark
	var active := state == "active"
	var col := color
	if variant == "moving" and trail.size() > 1:  # where the drifting light has been
		var pts := PackedVector2Array()
		for p in trail:
			pts.append(p - position)
		pts.append(Vector2.ZERO)
		draw_polyline(pts, Color(col, 0.28 * a), 3.0)
	for sp in _spots():
		var off: Vector2 = sp["off"]
		var rad: float = sp["r"]
		var k: float = sp["k"]
		draw_set_transform(off, 0.0, Vector2.ONE)
		_draw_spot(rad, k, a, active)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if type_id == "nests" and state == "dormant":  # scorched mounds where the nests will rise
		for i in goal:
			var mp: Vector2 = Vector2.from_angle(TAU * i / 3.0 + 0.5) * radius * 0.5 if variant != "spread" else nest_rel[i]
			draw_circle(mp, 26.0, Color(0.15, 0.1, 0.1, a))
			draw_arc(mp, 26.0, 0.0, TAU, 20, Color(col, 0.6 * a), 2.0)
	if variant == "sacrifice" and state == "active":  # the blood meter, a ring inside the rim
		draw_arc(Vector2.ZERO, radius - 12.0, -PI / 2.0, -PI / 2.0 + TAU * progress_ratio(), 64, Color(1.0, 0.35, 0.4, a), 6.0)
	if state == "dormant":  # name and when it is expected to wake (a hint, not a timer)
		_label(def["name"], Vector2(0, -radius * 0.25 - 40.0), 18, col, a * 1.6)
		var wt := window_text()
		var tw := ThemeDB.fallback_font.get_string_size(wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_label(wt, Vector2(6, -radius * 0.25 - 18.0), 14, Color.WHITE, a * 1.6)
		draw_hourglass(self, Vector2(6.0 - tw / 2.0 - 7.0, -radius * 0.25 - 23.0), 11.0, Color(1, 1, 1, minf(a * 1.6, 1.0)))
	# Floating marker while it waits for you (once it runs, the HUD tracker shows the timer)
	if state == "idle":
		var y := -radius * 0.25 - 46.0 + sin(t * 3.0) * 5.0
		draw_circle(Vector2(0, y), 15.0, Color(0, 0, 0, 0.5 * a))
		draw_circle(Vector2(0, y), 12.0, Color(col, a))
		draw_rect(Rect2(-2, y - 7, 4, 9), Color(0.1, 0.05, 0.1, a))
		draw_rect(Rect2(-2, y + 4, 4, 3), Color(0.1, 0.05, 0.1, a))
		_label(def["name"], Vector2(0, y - 24.0), 18, col, a)


## One area of the event, centred on the current transform: standing stones, ground, rim, and its centrepiece.
func _draw_spot(rad: float, k: float, a: float, active: bool) -> void:
	var col := color
	var spin := t * (0.6 if active else 0.2)
	# Standing stones round the rim: decorative terrain, so the spot reads as a place to route to
	# (a drifting light leaves them behind, so it has none once it moves)
	if variant != "moving" or state == "dormant" or state == "idle":
		for i in (9 if rad > 200.0 else 5):
			var n := 9.0 if rad > 200.0 else 5.0
			var ang := TAU * i / n + sin(i * 12.9898 + position.x * 0.001) * 0.25
			var rr := rad * (0.9 + 0.12 * absf(sin(i * 78.233 + position.y * 0.001)))
			var sp := Vector2.from_angle(ang) * rr
			var sh := 14.0 + 10.0 * absf(sin(i * 3.7))
			draw_rect(Rect2(sp + Vector2(-7, -sh), Vector2(14, sh)), Color(0.3, 0.3, 0.33, a))
			draw_rect(Rect2(sp + Vector2(-7, -sh), Vector2(14, 5)), Color(col.lightened(0.2), 0.6 * a))
	# Ground area and its rim of rotating dashes
	draw_circle(Vector2.ZERO, rad, Color(col, (0.11 if active else 0.06) * a))
	var dashes := 24
	for i in dashes:
		var a0 := spin + TAU * i / dashes
		draw_arc(Vector2.ZERO, rad, a0, a0 + TAU / dashes * 0.55, 6, Color(col, (0.85 if active else 0.5) * a), 3.0)
	if (active or state == "done") and variant != "sacrifice":  # progress around the rim
		draw_arc(Vector2.ZERO, rad + 7.0, -PI / 2.0, -PI / 2.0 + TAU * k, 64, Color(col.lightened(0.35), a), 5.0)

	match type_id:
		"ritual":
			var r := rad * 0.45
			var pts: Array = []
			for i in 5:
				pts.append(Vector2.from_angle(-PI / 2.0 + TAU * i / 5.0 - spin * 0.5) * r)
			for i in 5:  # pentagram
				draw_line(pts[i], pts[(i + 2) % 5], Color(col, 0.7 * a), 2.5)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(col, 0.6 * a), 2.0)
			for p in pts:  # candles
				draw_rect(Rect2(p + Vector2(-3, -8), Vector2(6, 10)), Color(0.9, 0.85, 0.75, a))
				draw_circle(p + Vector2(0, -11), 3.0 + sin(t * 9.0 + p.x) * 0.8, Color(1.0, 0.75, 0.3, a))
		"champions":
			draw_rect(Rect2(-34, -12, 68, 26), Color(0.25, 0.22, 0.22, a))
			draw_rect(Rect2(-40, 10, 80, 10), Color(0.32, 0.28, 0.27, a))
			draw_rect(Rect2(-34, -12, 68, 26), Color(col, 0.6 * a), false, 2.0)
			for i in goal:  # one mark per champion, struck through once slain
				var sx := (i - (goal - 1) / 2.0) * 20.0
				var slain := i < int(progress)
				draw_circle(Vector2(sx, 0), 6.0, Color(col if not slain else Color(0.4, 0.4, 0.4), a))
				if slain:
					draw_line(Vector2(sx - 6, -6), Vector2(sx + 6, 6), Color(0, 0, 0, a), 2.0)
		"beacon":
			if active or state == "done":  # pillar of light that grows as it charges
				var h := 80.0 + 260.0 * k
				draw_rect(Rect2(-14, -h, 28, h), Color(col, (0.12 + 0.25 * k) * a))
				draw_rect(Rect2(-5, -h, 10, h), Color(col.lightened(0.5), (0.2 + 0.4 * k) * a))
			draw_rect(Rect2(-20, -6, 40, 18), Color(0.3, 0.32, 0.36, a))
			draw_rect(Rect2(-26, 10, 52, 8), Color(0.38, 0.4, 0.44, a))
			draw_circle(Vector2(0, -12), 9.0 + 9.0 * k + sin(t * 8.0) * 1.5, Color(col.lightened(0.3), (0.5 + 0.5 * k) * a))
			draw_circle(Vector2(0, -12), 4.0 + 4.0 * k, Color(1, 1, 1, 0.8 * a))


func _label(text: String, pos: Vector2, fsize: int, col: Color, a: float) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var p := pos + Vector2(-w / 2.0, 0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 4, Color(0, 0, 0, 0.85 * a))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(col.lightened(0.25), a))
