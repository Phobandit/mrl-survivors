extends "res://scripts/run/weapons/weapon.gd"

const CreatureArt = preload("res://scripts/run/creature_art.gd")
const MINE := preload("res://assets/weapons/mine_c.png")
## Tactical Grenades: lobbed into the thickest crowd nearby. Every blast debuffs what it hits:
## Weaken (enemies deal 30% less damage) and a 20% slow, for "duration" seconds.
## Traits: flashbang (Rot Grenades)/frag/impact, smoke/disruptor/emp, sticky/cluster/mines, nerve/cryo (Corrosive
## Charge)/shock (Chain Charge),
## saturation/lingering/carpet.

const COLOR := Color("9ccf5a")
const SMOKE_COLOR := Color("b7c0c8")
const NERVE_COLOR := Color("c6e86b")

const DECOY_COLOR := Color("ffd36b")
const RANGE := 480.0
const SPEED := 430.0
const MAX_SMOKE := 10
const WEAKEN := 0.3

var smokes: Array = []
var stuck: Array = []          # Sticky Bombs: {"e", "t", "pos"}
var sat_t := 8.0               # Saturation
var ice_blasts := 0            # Flash Freeze (weapon paths)
var pandemic_t := 8.0          # Pandemic
var grounds: Array = []        # Permafrost and Toxic Cloud zones
# Event traits
var decoy_t := 10.0            # Decoy Beacon
var decoys: Array = []         # {"pos", "t", "fx"}
const SHOCK_COLOR := Color("fff36b")
const MINE_COLOR := Color("ff6b4a")
const MINE_TRIGGER := 34.0
const MAX_MINES := 12
var throws := 0
var mines: Array = []          # Proximity Mines: {"pos", "t", "blink"}
var mine_layer: Node2D        # Test Lab: draws them under the enemies
var carpet_t := 10.0
var carpet: Array = []         # Carpet Bomb: grenades still to throw, [seconds, pos]


func count() -> int:
	return super() + (1 if has("impact") else 0)


func _radius() -> float:
	return float(stats["radius"]) * area() * (1.4 if has("lingering") else 1.0)


func _duration() -> float:
	return float(stats["duration"]) * (2.0 if has("lingering") else 1.0)


func dmg() -> float:
	return super() * (2.0 if has("frag") else 1.0)


func fire() -> bool:
	var targets := enemies_near(player.position, RANGE, false)
	if targets.is_empty():
		return false
	var used: Array = []
	for i in count():
		var t = _best_target(targets, used)
		used.append(t)
		_throw(t.position, t)
	return true


## The thickest crowd among the nearest enemies (Sticky Bombs: elites and bosses first).
func _best_target(targets: Array, used: Array):
	if priority and is_big(targets[0]) and not targets[0] in used:
		return targets[0]
	var best = null
	var best_n := -1
	var r := _radius()
	for i in mini(12, targets.size()):
		var t = targets[i]
		if t in used:
			continue
		var n := 0
		for o in world.query_enemies(t.position, r):
			if not o.dead and not o.is_prop and o.position.distance_to(t.position) <= r:
				n += 1
		if n > best_n:
			best_n = n
			best = t
	return best if best != null else targets[randi() % targets.size()]


func _throw(to: Vector2, target = null, from: Vector2 = Vector2.INF, tags: Dictionary = {}) -> void:
	if from == Vector2.INF:
		from = player.position
	Sfx.play("whoosh", -6.0, 1.4)
	var dir := (to - from).normalized()
	var p = spawn_projectile(from + dir * 10.0, dir * SPEED * (2.0 if has("impact") else 1.0), 0.0, 1, 1.0, 5.0, COLOR, 3)
	p.collides = false
	p.set_life(maxf(0.08, from.distance_to(to) / p.velocity.length()))
	p.tags["target"] = target
	p.tags["grenade"] = true
	for k in tags:
		p.tags[k] = tags[k]


func on_projectile_expire(p) -> void:
	if not p.tags.has("grenade"):  # shrapnel just fades out
		return
	if p.tags.has("decoy"):
		world.spawn_effect("ring", p.position, DECOY_COLOR, 18.0, 3.0)
		decoys.append({"pos": p.position, "t": 3.0, "pulse": 0.0})
		return
	if p.tags.has("bomblet"):
		_blast(p.position, _radius() * 0.5, dmg() * 0.5, false)
		return
	if p.tags.has("mine"):
		if mines.size() < MAX_MINES:
			mines.append({"pos": p.position, "t": 8.0, "blink": 0.0})
		return
	if has("mines") and not p.tags.has("bounced") and not p.tags.has("carpet"):
		throws += 1
		if throws % 3 == 0:  # drop a mine a little beyond where this one lands
			var off: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(40.0, 70.0)
			_throw(p.position + off, null, p.position, {"mine": true})
	var t = p.tags.get("target")
	if has("sticky") and t != null and is_instance_valid(t) and not t.dead and not t.is_prop:
		stuck.append({"e": t, "t": 1.0, "pos": t.position})
		return
	_blast(p.position, _radius(), dmg(), true)
	if has("ev_bounce") and not p.tags.has("bounced"):  # bounce onward and go off again
		var next = world.nearest_enemy(p.position + p.velocity.normalized() * 120.0, 160.0, false)
		var to: Vector2 = next.position if next != null else p.position + p.velocity.normalized() * 110.0
		_throw(to, null, p.position, {"bounced": true})


func _blast(pos: Vector2, r: float, damage: float, full: bool) -> void:
	damage *= area_dmg()
	Sfx.play("explode_small", -1.0, 1.1 if full else 1.4)
	world.spawn_effect("boom", pos, Color("ff9a3d"), r, 0.3)
	var hit: Array = []
	for e in world.query_enemies(pos, r):
		var diff: Vector2 = e.position - pos
		if e.dead or diff.length() > r + e.radius:
			continue
		var was_weak: bool = e.is_weakened()
		deal(e, damage, diff.normalized() * 140.0)
		hit.append(e)
		if not e.dead and not e.is_prop:
			_debuff(e, was_weak)
	if has("emp"):
		for b in world.enemy_bullets.duplicate():
			if b.position.distance_to(pos) <= r + b.radius:
				b.destroy()
	if not full:
		return
	if has("shock"):
		var arcs := 0
		for e in enemies_near(pos, r * 2.5, false):
			if arcs >= 4:
				break
			if e in hit:
				continue
			arcs += 1
			var fx = world.spawn_effect("arc", pos, SHOCK_COLOR, 0.0, 0.2)
			fx.target = e.position - pos
			var was_weak: bool = e.is_weakened()
			deal(e, damage * 0.8)
			if not e.dead:
				_debuff(e, was_weak)
	if has("frag"):
		var off := randf() * TAU
		for i in 6:
			var d := Vector2.from_angle(off + TAU * i / 6.0)
			var s = spawn_projectile(pos + d * 6.0, d * 520.0, dmg() * 0.4, 2, 0.3, 3.0 * area(), Color("d8d0b0"), 1)
			s.knockback = 60.0
	if has("cluster"):
		for i in 3:
			var to := pos + Vector2.from_angle(TAU * i / 3.0 + randf_range(-0.4, 0.4)) * r * randf_range(0.9, 1.3)
			_throw(to, null, pos, {"bomblet": true})
	if has("smoke"):
		_smoke(pos, r * 1.2)
	if has("p_permafrost"):
		_ground(pos, r, GameData.CHILL_COLOR, func(e): e.apply_chill(12.0))
	if has("p_cloud"):
		_ground(pos, r, NERVE_COLOR, func(e): afflict(e, dmg() * 0.15, 2.0, "p_cloud"))
	if has("p_flashfreeze"):
		ice_blasts += 1
		if ice_blasts % 4 == 0:
			world.spawn_effect("ring", pos, GameData.CHILL_COLOR, r * 1.2, 0.35)
			for e in hit:
				if not e.dead and not e.is_prop:
					e.apply_chill(100.0)


## A patch of ground that does `each` to the enemies standing on it, twice a second for 3s.
func _ground(pos: Vector2, r: float, col: Color, each: Callable) -> void:
	grounds = grounds.filter(func(z): return is_instance_valid(z))
	if grounds.size() >= MAX_SMOKE:
		return
	var z = spawn_zone(pos, r, 0.0, 0.5, 3.0, col)
	z.style = Zone.AnimeFx.TOXIC
	z.on_tick = func(zz):
		for e in world.query_enemies(zz.position, zz.radius):
			if not e.dead and not e.is_prop and e.position.distance_to(zz.position) <= zz.radius + e.radius:
				each.call(e)
	grounds.append(z)


## Pandemic: every poisoned enemy nearby has its poison doubled and passes it on.
func _pandemic() -> void:
	var sick: Array = enemies_near(player.position, RANGE, false).filter(func(e): return e.dots.has("poison"))
	for e in sick:
		var dps := float(e.dots["poison"]["dps"]) * 2.0
		e.apply_dot(dps, 4.0, "poison")
		world.spawn_effect("ring", e.position, NERVE_COLOR, 40.0, 0.25)
		for o in world.query_enemies(e.position, 60.0):
			if o != e and not o.dead and not o.is_prop and not o.dots.has("poison"):
				o.apply_dot(dps * 0.5, 4.0, "poison")


## Every debuff a grenade applies.
func _debuff(e, was_weak: bool) -> void:
	var d := _duration()
	e.apply_weaken(0.5 if has("emp") else WEAKEN, d)
	e.apply_slow(0.2, d)
	if has("flashbang"):  # Rot Grenades
		afflict(e, dmg() * 0.4 / 3.0, 3.0 * (2.0 if has("lingering") else 1.0), "flashbang")
	if has("disruptor"):
		e.apply_vuln(0.3, d, "disruptor")
	if has("ev_expose") and was_weak:
		e.apply_vuln(0.4, d, "expose")
	if has("nerve") and dot_roll("nerve"):
		afflict(e, dmg() / 4.0, 4.0 * (2.0 if has("lingering") else 1.0), "nerve")
		spread_dot(e, NERVE_COLOR)
	if has("ev_contagion"):
		e.set_meta("contagion", self)


## Contagion: a weakened enemy died (World calls this), so its debuffs leap to its neighbours.
func contagion(e) -> void:
	if e.weaken_t <= 0.0:
		return
	var r := 75.0 * area()
	world.spawn_effect("ring", e.position, Color("9aa86a"), r, 0.3)
	world.status_copy = true  # the time left was already scaled by Status Duration
	for o in world.query_enemies(e.position, r):
		if o == e or o.dead or o.is_prop or o.position.distance_to(e.position) > r + o.radius:
			continue
		o.apply_weaken(e.weaken_amount, e.weaken_t)
		if e.slow_t > 0.0:
			o.apply_slow(e.slow_amount, e.slow_t)
		for k in e.dmg_taken:
			o.apply_vuln(float(e.dmg_taken[k]["amt"]), float(e.dmg_taken[k]["t"]), k)
		for kind in e.dots:
			o.apply_dot(float(e.dots[kind]["dps"]), float(e.dots[kind]["t"]), kind, float(e.dots[kind].get("mult", 1.0)))
		o.set_meta("contagion", self)
	world.status_copy = false


func _smoke(pos: Vector2, r: float) -> void:
	smokes = smokes.filter(func(z): return is_instance_valid(z))
	if smokes.size() >= MAX_SMOKE:
		return
	var z = spawn_zone(pos, r, 0.0, 0.25, 4.0, SMOKE_COLOR)
	z.style = Zone.AnimeFx.SMOKE
	z.on_tick = func(zz):
		for e in world.query_enemies(zz.position, zz.radius):
			if not e.dead and not e.is_prop and e.position.distance_to(zz.position) <= zz.radius + e.radius:
				e.apply_weaken(0.5, 0.6)
		for b in world.enemy_bullets.duplicate():
			if b.position.distance_to(zz.position) <= zz.radius:
				b.destroy()
	smokes.append(z)


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	e.take_damage(amount, kb)


## Corrosive Charge: poisoned enemies take 20% more damage from grenades (the damage-taken pool).
func damage_taken_bonus(e) -> float:
	return 0.2 if has("cryo") and e.dots.has("poison") else 0.0


func _tick(delta: float) -> void:
	for i in range(stuck.size() - 1, -1, -1):
		var s: Dictionary = stuck[i]
		s["t"] -= delta
		if is_instance_valid(s["e"]) and not s["e"].dead:
			s["pos"] = s["e"].position
		if s["t"] <= 0.0:
			stuck.remove_at(i)
			_blast(s["pos"], _radius(), dmg() * 2.5, true)
	for i in range(decoys.size() - 1, -1, -1):
		var dc: Dictionary = decoys[i]
		dc["t"] -= delta
		dc["pulse"] -= delta
		if dc["pulse"] <= 0.0:
			dc["pulse"] = 0.5
			world.spawn_effect("ring", dc["pos"], DECOY_COLOR, 240.0, 0.45)
		for e in world.query_enemies(dc["pos"], 260.0):  # drag everything nearby toward it
			if not e.dead and not e.is_prop:
				e.knock += (dc["pos"] - e.position).normalized() * 900.0 * delta * e.knock_mult
		if dc["t"] <= 0.0:
			decoys.remove_at(i)
			_blast(dc["pos"], _radius() * 1.6, dmg() * 3.0, true)
	if has("p_pandemic"):
		pandemic_t -= delta
		if pandemic_t <= 0.0:
			pandemic_t = 8.0
			_pandemic()
	if has("saturation"):
		sat_t -= delta
		if sat_t <= 0.0:
			var targets := enemies_near(player.position, RANGE, false)
			if not targets.is_empty():
				sat_t = 8.0
				for i in 8:
					var t = targets[i % targets.size()]
					_throw(t.position + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 30.0), t)
	for i in range(mines.size() - 1, -1, -1):
		var m: Dictionary = mines[i]
		m["t"] -= delta
		var near = world.nearest_enemy(m["pos"], MINE_TRIGGER + 30.0, false)
		var close: bool = near != null and near.position.distance_to(m["pos"]) <= MINE_TRIGGER + near.radius
		if m["t"] <= 0.0 or close:
			mines.remove_at(i)
			if close:
				_blast(m["pos"], _radius() * 0.9, dmg() * 2.0, false)
	if has("mines"):
		queue_redraw()
	if has("carpet"):
		carpet_t -= delta
		if carpet_t <= 0.0:
			var targets := enemies_near(player.position, RANGE, false)
			if not targets.is_empty():
				carpet_t = 10.0
				var c: Vector2 = _best_target(targets, []).position
				var dir: Vector2 = (c - player.position).normalized()
				for k in 7:  # a line through the crowd, from the near side to the far side
					carpet.append([0.12 * k, c + dir * (k - 3) * _radius() * 0.9])
		for i in range(carpet.size() - 1, -1, -1):
			carpet[i][0] -= delta
			if carpet[i][0] <= 0.0:
				var to: Vector2 = carpet[i][1]
				carpet.remove_at(i)
				_throw(to, null, Vector2.INF, {"carpet": true})
	if has("ev_decoy"):
		decoy_t -= delta
		if decoy_t <= 0.0:
			var targets := enemies_near(player.position, RANGE, false)
			if not targets.is_empty():
				decoy_t = 10.0
				_throw(_best_target(targets, []).position, null, Vector2.INF, {"decoy": true})


## Proximity Mines (drawn from the grenade node, which moves with the player).
## Test Lab: the mines are drawn by a child on the ground's depth, so enemies walk over them.
func _draw_mines() -> void:
	for m in mines:
		var at: Vector2 = to_local(m["pos"])
		mine_layer.draw_texture(MINE, (at - MINE.get_size() / 2.0).round())
		if fmod(float(m["t"]), 0.6) < 0.15:  # its lamp blinking
			mine_layer.draw_circle(at + Vector2(0, -3), 5.0, Color(MINE_COLOR, 0.5))
			mine_layer.draw_rect(Rect2(at + Vector2(-1, -4), Vector2(2, 2)), Color.WHITE)


func _draw() -> void:
	if CreatureArt.skin_c:
		if mine_layer == null:
			mine_layer = Node2D.new()
			mine_layer.z_as_relative = false  # z 0: the ground, below the enemy layer
			mine_layer.draw.connect(_draw_mines)
			add_child(mine_layer)
		mine_layer.queue_redraw()
		return
	for m in mines:
		var at: Vector2 = to_local(m["pos"])
		var on: bool = fmod(float(m["t"]), 0.6) < 0.15
		draw_circle(at, 7.0, Color(0.15, 0.13, 0.12, 0.95))
		draw_arc(at, 7.0, 0.0, TAU, 14, Color(MINE_COLOR, 0.8), 1.5)
		draw_circle(at, 2.5, MINE_COLOR if on else Color(MINE_COLOR, 0.35))
