extends "res://scripts/run/weapons/weapon.gd"
## Reaper Scythe: sweeps a crescent in the facing direction (more swings = spread around you).
## Traits: wide/wave, lifesteal/execute, double/heavy, bleed/mark, souls/spin.

const COLOR := Color("d0d6e6")
const ARC := 2.3  # crescent width in radians
const SPIN_EVERY := 5.0
const SPIN_TIME := 1.5

var pending: Array = []  # seconds until a Twin Reap follow-up swing
var soul_bonus := 0.0
var spin_t := SPIN_EVERY
var spinning := 0.0
var spin_tick := 0.0
var spin_angle := 0.0


func _radius() -> float:
	return float(stats["radius"]) * area()


func dmg() -> float:
	return super() * (1.8 if has("heavy") else 1.0) * (1.0 + soul_bonus)


func cooldown() -> float:
	return super() * (1.3 if has("heavy") else 1.0)


func fire() -> bool:
	_swing_all()
	if has("double"):
		pending.append(0.2)
	return true


func _swing_all() -> void:
	Sfx.play("swing")
	var n := count()
	var base: float = player.facing.angle()
	for i in n:
		_swing(base + TAU * i / n)


func _swing(a: float) -> void:
	var r := _radius()
	var arc := TAU if has("wide") else ARC
	world.spawn_slash(player.position, a, r, arc, COLOR)
	var hits := 0
	for e in world.query_enemies(player.position, r):
		var diff: Vector2 = e.position - player.position
		if e.dead or diff.length() > r + e.radius:
			continue
		if not has("wide") and absf(wrapf(diff.angle() - a, -PI, PI)) > arc / 2.0 + 0.2:
			continue
		deal(e, dmg(), diff.normalized() * (600.0 if has("heavy") else 180.0))
		hits += 1
	if has("lifesteal") and hits > 0:
		player.heal(mini(hits, 5))
	if has("wave"):
		var p = spawn_projectile(player.position, Vector2.from_angle(a) * 520.0, dmg() * 0.6, 9999, 0.6, 18.0 * area(), COLOR, 4)
		p.knockback = 60.0


func _physics_process(delta: float) -> void:
	super(delta)
	for i in range(pending.size() - 1, -1, -1):
		pending[i] -= delta
		if pending[i] <= 0.0:
			pending.remove_at(i)
			_swing_all()
	if has("spin"):
		spin_t -= delta
		if spin_t <= 0.0 and spinning <= 0.0:
			spin_t = SPIN_EVERY
			spinning = SPIN_TIME
		if spinning > 0.0:
			spinning -= delta
			spin_tick -= delta
			spin_angle += 14.0 * delta
			if spin_tick <= 0.0:
				spin_tick = 0.15
				Sfx.play("swing", -1.0, 0.6)
				world.spawn_slash(player.position, spin_angle, _radius(), TAU, COLOR)
				aoe(player.position, _radius(), dmg() * 0.4, 120.0)


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("execute") and not e.is_boss and e.hp - amount < e.max_hp * 0.15:
		amount = e.hp + 1.0
	e.take_damage(amount, kb)
	if has("bleed"):
		e.apply_dot(amount * 0.8 / 3.0, 3.0)
	if has("mark"):
		e.apply_vuln(0.4, 3.0)
	if has("souls") and e.dead:
		soul_bonus = minf(0.5, soul_bonus + 0.01)
