extends "res://scripts/run/weapons/weapon.gd"
## Storm Call: lightning strikes enemies near the player, with a small blast.
## Traits: chain/thunder, static/overload, focus/scatter, linger/double, tempest/ball.

const RANGE := 450.0
const COLOR := Color("d8c2ff")
const TEMPEST_EVERY := 6.0

var pending: Array = []  # delayed repeat strikes: [time_left, position, damage_mult]
var tempest_t := TEMPEST_EVERY


func _blast_radius() -> float:
	return float(stats["radius"]) * area() * (1.6 if has("thunder") else 1.0)


## Enemies in range; if there are none, destructible props in range (strikes aren't wasted
## on props while enemies are around, since targets are random).
func _nearby_enemies() -> Array:
	var out: Array = []
	var props: Array = []
	for e in world.query_enemies(player.position, RANGE):
		if e.dead or e.position.distance_to(player.position) > RANGE:
			continue
		if e.is_prop:
			props.append(e)
		else:
			out.append(e)
	return out if not out.is_empty() else props


func fire() -> bool:
	var candidates := _nearby_enemies()
	if candidates.is_empty():
		return false
	var n := count() + (3 if has("scatter") else 0)
	var mult := (0.75 if has("scatter") else 1.0) * (1.6 if has("focus") else 1.0)
	if has("focus"):
		candidates.sort_custom(func(a, b): return a.hp > b.hp)
	else:
		candidates.shuffle()
	for i in mini(n, candidates.size()):
		_strike(candidates[i].position, mult, true)
	if has("ball"):
		var dir: Vector2 = (candidates[0].position - player.position).normalized()
		var p = spawn_projectile(player.position, dir * 90.0, dmg() * 0.2, 9999, 4.0, 10.0 * area(), COLOR, 2)
		p.rehit_interval = 0.5
		p.knockback = 0.0
		p.tags["tick"] = true
		p.tags["zap"] = 0.4
	return true


func _strike(pos: Vector2, mult: float, can_repeat: bool) -> void:
	var r := _blast_radius()
	Sfx.play("thunder")
	world.spawn_effect("bolt", pos, COLOR, r, 0.25)
	aoe(pos, r, dmg() * mult, 260.0 if has("thunder") else 0.0)
	if has("chain"):
		var others: Array = []
		for e in world.query_enemies(pos, 170.0):
			var d: float = e.position.distance_to(pos)
			if d > r and d <= 170.0:
				others.append(e)
		others.sort_custom(func(a, b): return a.position.distance_squared_to(pos) < b.position.distance_squared_to(pos))
		for i in mini(2, others.size()):
			world.spawn_arc(pos, others[i].position, COLOR)
			deal(others[i], dmg() * mult * 0.6)
	if has("linger"):
		spawn_zone(pos, r * 1.1, dmg() * 0.25, 0.4, 2.0, COLOR)
	if has("double") and can_repeat:
		pending.append([0.25, pos, mult])


func _physics_process(delta: float) -> void:
	super(delta)
	for i in range(pending.size() - 1, -1, -1):
		pending[i][0] -= delta
		if pending[i][0] <= 0.0:
			var s: Array = pending[i]
			pending.remove_at(i)
			_strike(s[1], s[2], false)
	if has("tempest"):
		tempest_t -= delta
		if tempest_t <= 0.0:
			tempest_t = TEMPEST_EVERY
			var targets := _nearby_enemies()
			targets.shuffle()
			for i in mini(12, targets.size()):
				_strike(targets[i].position, 1.0, true)


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("overload"):
		deal_with_death_burst(e, amount, kb, dmg() * 0.5, 60.0 * area(), COLOR)
	else:
		e.take_damage(amount, kb)
	if has("static"):
		e.apply_slow(0.5, 1.5)


func on_projectile_tick(p, delta: float) -> void:
	p.queue_redraw()
	p.tags["zap"] -= delta
	if p.tags["zap"] > 0.0:
		return
	p.tags["zap"] = 0.4
	var near: Array = []
	for e in world.query_enemies(p.position, 140.0):
		if e.position.distance_to(p.position) <= 140.0:
			near.append(e)
	near.sort_custom(func(a, b): return a.position.distance_squared_to(p.position) < b.position.distance_squared_to(p.position))
	for i in mini(3, near.size()):
		world.spawn_arc(p.position, near[i].position, COLOR)
		deal(near[i], dmg() * 0.4)
