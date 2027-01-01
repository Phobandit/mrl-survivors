extends "res://scripts/run/weapons/weapon.gd"
## 40mm Launcher: fires shells at enemies that explode on arrival, knocking enemies back.
## Its traits load crowd-control shells: concussion/incendiary/cryo (Thermobaric), bunker/shock (Cinder)/loader,
## cluster/gravity/skip, gas (Burning Gas)/airburst/shrapnel, barrage/payload/orbital.

const COLOR := Color("ff8a3d")
const FIRE_COLOR := Color("ff5a2a")
const BUNKER_COLOR := Color("ff4f6a")
const SHOCK_COLOR := Color("fff36b")

const GAS_COLOR := Color("b8d86b")
const GRAV_COLOR := Color("b98cf0")
const RANGE := 560.0
const SPEED := 620.0
const MAX_ZONES := 24

var shells := 0
var zones: Array = []
var barrage_t := 7.0
# Event traits
const QUAKE_COLOR := Color("ffd9a0")
var aftershocks: Array = []  # pending Aftershock waves: {"pos", "r", "dmg", "t"}


var danger_t := 6.0  # Danger Close
const CRYO_COLOR := Color("8fe3ff")
const ORBITAL_COLOR := Color("ff3b6b")
var orbital_t := 9.0
var strikes: Array = []  # Orbital Strike: {"pos", "t"}


func interval() -> float:
	return super() / (1.35 if has("loader") else 1.0)


func dmg() -> float:
	return super() * (0.85 if has("loader") else 1.0)


## Danger Close: a big shell lands at your feet (blasts never hurt you).
func _danger_close() -> void:
	_explode(player.position, _radius() * 1.4, dmg() * 2.0, false, true)
	for e in world.query_enemies(player.position, _radius() * 1.4):
		if not e.dead and not e.is_prop:
			e.knock += (e.position - player.position).normalized() * 520.0 * e.knock_mult


func _radius() -> float:
	return float(stats["radius"]) * area() * (1.6 if has("airburst") else 1.0)


func fire() -> bool:
	var targets := enemies_near(player.position, RANGE)
	if targets.is_empty():
		return false
	for i in count():
		var t = targets[i % targets.size()]
		_shoot(t.position + Vector2.from_angle(randf() * TAU) * (randf() * 20.0 if i > 0 else 0.0))
	return true


func _shoot(to: Vector2) -> void:
	shells += 1
	Sfx.play("launcher")
	var from: Vector2 = player.position
	var dir := (to - from).normalized()
	var heavy: bool = has("payload") and shells % 5 == 0
	var p = spawn_projectile(from + dir * 14.0, dir * SPEED, 0.0, 1, 1.0, (8.0 if heavy else 5.0), Color("ff3b3b") if heavy else _shell_color(), 6)
	p.collides = false
	p.set_life(maxf(0.08, from.distance_to(to) / p.velocity.length()))  # lands on its target
	p.tags["heavy"] = heavy
	if has("ev_mirv") and not heavy:  # splits halfway into 3 warheads around the target
		p.tags["mirv"] = to
		p.tags["tick"] = true


func on_projectile_tick(p, _delta: float) -> void:
	if p.tags.has("mirv") and p.life <= p.max_life * 0.5:
		_split(p)
		p.tags["spent"] = true
		p.life = 0.0  # expires this frame without exploding itself


func _split(p) -> void:
	var to: Vector2 = p.tags["mirv"]
	p.tags.erase("mirv")
	world.spawn_effect("ring", p.position, _shell_color(), 14.0, 0.15)
	var off := randf() * TAU
	for i in 3:
		var dest := to + Vector2.from_angle(off + TAU * i / 3.0) * randf_range(35.0, 60.0) * area()
		var w = spawn_projectile(p.position, (dest - p.position).normalized() * SPEED, 0.0, 1, 1.0, 4.0, _shell_color(), 6)
		w.collides = false
		w.set_life(maxf(0.06, p.position.distance_to(dest) / w.velocity.length()))
		w.tags["warhead"] = true


func _shell_color() -> Color:
	if has("bunker"):
		return BUNKER_COLOR
	if has("shock"):
		return SHOCK_COLOR
	if has("gas"):
		return GAS_COLOR
	if has("cryo"):
		return CRYO_COLOR
	return COLOR


func on_projectile_expire(p) -> void:
	if p.tags.has("spent") or p.tags.has("shrapnel"):  # shrapnel just fades out
		return
	if p.tags.has("mirv"):  # landed before it could split mid-air: split now
		_split(p)
		return
	if p.tags.has("warhead"):
		_explode(p.position, _radius() * 0.85, dmg() * 0.6, false, true)
		return
	if p.tags.has("bomblet"):
		_explode(p.position, _radius() * 0.45, dmg() * 0.4, false, false)
	elif p.tags.has("skipped"):
		_explode(p.position, _radius() * 0.8, dmg() * 0.6, false, false)
	else:
		_explode(p.position, _radius() * (2.0 if p.tags.get("heavy", false) else 1.0), dmg() * (4.0 if p.tags.get("heavy", false) else 1.0), p.tags.get("heavy", false), true)


func _explode(pos: Vector2, r: float, damage: float, heavy: bool, full: bool) -> void:
	damage *= area_dmg()
	Sfx.play("explosion" if heavy else "explode_small", -1.0, 0.8 if full else 0.45)
	world.spawn_effect("boom", pos, _shell_color() if not heavy else Color("ff3b3b"), r, 0.32)
	if has("gravity") and full:
		world.spawn_effect("ring", pos, GRAV_COLOR, r * 1.8, 0.4)
		for e in world.query_enemies(pos, r * 1.8):
			if not e.dead and not e.is_prop:
				e.knock += (pos - e.position) * 4.0 * e.knock_mult
	var hit: Array = []
	for e in world.query_enemies(pos, r):
		var diff: Vector2 = e.position - pos
		if e.dead or diff.length() > r + e.radius:
			continue
		var kb: Vector2 = Vector2.ZERO if has("gravity") else diff.normalized() * 260.0
		if has("ev_chain"):  # Chain Detonation: anything this kills explodes too
			deal_with_death_burst(e, damage, kb, damage * 0.5, r * 0.75, COLOR)
		else:
			deal(e, damage, kb)
		hit.append(e)
		if not e.dead:
			if heavy:
				e.apply_stun(2.0)
			elif has("concussion"):
				e.apply_stun(1.2)
			if has("cryo"):
				afflict(e, damage * 0.3 / 3.0, 3.0, "cryo")  # Thermobaric Shells
			if has("shock"):
				afflict(e, damage * 0.4 / 3.0, 3.0, "shock")  # Cinder Shells
	if not full:
		return
	if has("skip"):  # the shell bounces on and goes off again a little farther along
		var dir: Vector2 = (pos - player.position).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.from_angle(randf() * TAU)
		var to: Vector2 = pos + dir.rotated(randf_range(-0.3, 0.3)) * r * 1.6
		var s = spawn_projectile(pos, (to - pos).normalized() * 380.0, 0.0, 1, 1.0, 4.0, _shell_color(), 6)
		s.collides = false
		s.set_life(maxf(0.08, pos.distance_to(to) / 380.0))
		s.tags["skipped"] = true
	if has("shrapnel"):
		var off := randf() * TAU
		for i in 8:
			var d := Vector2.from_angle(off + TAU * i / 8.0)
			var sh = spawn_projectile(pos + d * 6.0, d * 560.0, dmg() * 0.35, 2, 0.32, 3.0 * area(), Color("d8d0b0"), 1)
			sh.knockback = 70.0
			sh.tags["shrapnel"] = true
	if (has("ev_aftershock") or has("p_aftershock")) and aftershocks.size() < 30:
		aftershocks.append({"pos": pos, "r": r * 1.6, "dmg": damage * 0.5, "t": 0.5})
	if has("shock"):  # Cinder Shells: embers ignite more enemies
		var arcs := 0
		for e in enemies_near(pos, r * 2.5):
			if arcs >= 5:
				break
			if e in hit:
				continue
			arcs += 1
			var fx = world.spawn_effect("arc", pos, FIRE_COLOR, 0.0, 0.2)
			fx.target = e.position - pos
			afflict(e, damage * 0.4 / 3.0, 3.0, "shock")
	if has("cluster"):
		for i in 4:
			var to := pos + Vector2.from_angle(TAU * i / 4.0 + randf_range(-0.4, 0.4)) * r * randf_range(0.9, 1.4)
			var b = spawn_projectile(pos, (to - pos).normalized() * 300.0, 0.0, 1, maxf(0.08, pos.distance_to(to) / 300.0), 4.0, _shell_color(), 2)
			b.collides = false
			b.tags["bomblet"] = true
	if has("incendiary"):
		_zone(pos, r * 0.9, dmg() * 0.25, 3.0, FIRE_COLOR, "fire")
	if has("gas"):
		_zone(pos, r * 1.2, dmg() * 0.1, 4.0, GAS_COLOR, "gas")


## Aftershock: a wider ground wave that hits again and stuns.
func _aftershock(pos: Vector2, r: float, damage: float) -> void:
	damage *= area_dmg()
	Sfx.play("quake", -4.0, 1.3)
	world.spawn_effect("ring", pos, QUAKE_COLOR, r, 0.35)
	for e in world.query_enemies(pos, r):
		var diff: Vector2 = e.position - pos
		if e.dead or diff.length() > r + e.radius:
			continue
		deal(e, damage, diff.normalized() * 160.0)
		if not e.dead:
			e.apply_stun(0.6)


func _zone(pos: Vector2, r: float, damage: float, duration: float, col: Color, kind: String) -> void:
	zones = zones.filter(func(z): return is_instance_valid(z))
	if zones.size() >= MAX_ZONES:
		return
	if has("p_napalm"):
		r *= 1.3
		duration *= 2.0
	var z = spawn_zone(pos, r, damage, 0.5, duration, col)
	z.style = Zone.AnimeFx.FIRE if kind == "fire" else Zone.AnimeFx.SMOKE
	z.on_tick = func(zz):
		for e in world.query_enemies(zz.position, zz.radius):
			if e.dead or e.position.distance_to(zz.position) > zz.radius + e.radius:
				continue
			if kind == "fire":
				if dot_roll("incendiary"):
					afflict(e, zz.damage * 2.0, 1.0, "incendiary")
			else:
				e.take_damage(zz.damage * area_dmg(), Vector2.ZERO, false)
				if not e.dead and not e.is_prop:
					afflict(e, zz.damage * 2.0, 1.0, "gas")  # Burning Gas
	zones.append(z)


## The position of the thickest crowd among the nearest enemies within r, or null.
func _crowd(r: float):
	var targets := enemies_near(player.position, r, false)
	if targets.is_empty():
		return null
	var best: Vector2 = targets[0].position
	var best_n := -1
	var cr := _radius() * 2.0
	for i in mini(12, targets.size()):
		var n: int = world.query_enemies(targets[i].position, cr).size()
		if n > best_n:
			best_n = n
			best = targets[i].position
	return best


## Thermobaric Shells: burning enemies take 25% more damage from the launcher (the damage-taken pool).
func damage_taken_bonus(e) -> float:
	return 0.25 if has("cryo") and e.dots.has("burn") else 0.0


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("bunker") and is_big(e):
		amount *= 1.6
	e.take_damage(amount, kb)


func _tick(delta: float) -> void:
	if has("ev_danger"):
		danger_t -= delta
		if danger_t <= 0.0 and world.nearest_enemy(player.position, _radius() * 1.4, false) != null:
			danger_t = 6.0
			_danger_close()
	for i in range(aftershocks.size() - 1, -1, -1):
		var a: Dictionary = aftershocks[i]
		a["t"] -= delta
		if a["t"] <= 0.0:
			aftershocks.remove_at(i)
			_aftershock(a["pos"], a["r"], a["dmg"])
	if has("orbital"):
		orbital_t -= delta
		if orbital_t <= 0.0:
			var c = _crowd(RANGE)
			if c != null:
				orbital_t = 9.0
				strikes.append({"pos": c, "t": 1.0})
				world.spawn_effect("ring", c, ORBITAL_COLOR, _radius() * 3.0, 1.0)
				world.spawn_effect("text", c + Vector2(0, -30), ORBITAL_COLOR, 0.0, 0.9, "Strike inbound", 13)
		for i in range(strikes.size() - 1, -1, -1):
			strikes[i]["t"] -= delta
			if strikes[i]["t"] <= 0.0:
				var at: Vector2 = strikes[i]["pos"]
				strikes.remove_at(i)
				var r := _radius() * 3.0
				world.spawn_beam(at + Vector2(0, -600), at, 22.0, ORBITAL_COLOR)
				Sfx.play("explosion", 0.0, 0.7)
				_explode(at, r, dmg() * 5.0, false, false)
				for e in world.query_enemies(at, r):
					if not e.dead and e.position.distance_to(at) <= r + e.radius:
						e.apply_stun(1.5)
	if has("barrage"):
		barrage_t -= delta
		if barrage_t <= 0.0:
			barrage_t = 7.0
			for i in 8:
				_shoot(player.position + Vector2.from_angle(TAU * i / 8.0 + randf_range(-0.2, 0.2)) * randf_range(150.0, 230.0))
