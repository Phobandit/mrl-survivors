extends "res://scripts/run/weapons/weapon.gd"
## Viper SMG: rapid bursts of inaccurate rounds at the nearest enemy.
## "count" = rounds per burst, fired ROUND_GAP apart. Traits: mag/tracer, spray/laser,
## hose/hot, toxic/ricochet, storm/drum.

const COLOR := Color("7dffb0")
const RANGE := 520.0
const SPEED := 820.0
const ROUND_GAP := 0.05

var bursts := 0
var queue_left := 0       # rounds still to fire in the current burst
var queue_index := 0      # position in the burst (Hot Barrel ramp)
var round_t := 0.0
var storm_t := 8.0
var storming := 0.0
var storm_tick := 0.0
var storm_angle := 0.0
# Event traits
const VENOM_COLOR := Color("b6ff5a")
var endless_added := 0    # rounds Endless Mag has added to the current burst
var venom_busy := false   # a Viper Strike burst is resolving (its hits don't count)
const SPACE_RANGE := 70.0 # Personal Space: how close an enemy must get (beyond touching)
var space_cd := 0.0


func cooldown() -> float:
	return super() * (0.5 if has("hose") else 1.0)


func dmg() -> float:
	return super() * (0.75 if has("hose") else 1.0)


func fire() -> bool:
	if queue_left > 0:
		return true
	if enemies_near(player.position, RANGE).is_empty():
		return false
	bursts += 1
	var n := count() + (4 if has("mag") else 0)
	if has("drum") and bursts % 3 == 0:
		n *= 3
	queue_left = n
	queue_index = 0
	round_t = 0.0
	endless_added = 0
	return true


## Personal Space: a ring of rounds when an enemy gets close, and a fresh burst right after.
func _personal_space() -> void:
	Sfx.play("smg", 0.0, 0.8)
	world.spawn_effect("ring", player.position, COLOR, SPACE_RANGE, 0.25)
	var off := randf() * TAU
	for i in 24:
		_round(Vector2.from_angle(off + TAU * i / 24.0), dmg())
	if queue_left <= 0 and fire():
		cd_timer = cooldown()


func on_projectile_hit(p, e) -> void:
	# Splitter Rounds: the first hit splits the round into two at half damage
	if has("ev_split") and not p.tags.has("split"):
		p.tags["split"] = true
		var base: Vector2 = p.velocity.normalized() if p.velocity != Vector2.ZERO else Vector2.RIGHT
		for a in [-0.45, 0.45]:
			var c = _round(base.rotated(a), p.damage * 0.5)
			c.position = e.position + base.rotated(a) * (e.radius + 2.0)
			c.tags["split"] = true
			c.hit[e.get_instance_id()] = true
			c.set_life(0.45)


func _tick(delta: float) -> void:
	if has("ev_space"):
		space_cd -= delta
		if space_cd <= 0.0 and world.nearest_enemy(player.position, player.radius + SPACE_RANGE, false) != null:
			space_cd = 3.0
			_personal_space()
	if queue_left > 0:
		round_t -= delta
		while round_t <= 0.0 and queue_left > 0:
			round_t += ROUND_GAP
			_fire_round()
	if has("storm"):
		storm_t -= delta
		if storm_t <= 0.0 and storming <= 0.0:
			storm_t = 8.0
			storming = 2.0
		if storming > 0.0:
			storming -= delta
			storm_tick -= delta
			storm_angle += 9.0 * delta
			if storm_tick <= 0.0:
				storm_tick = 0.04
				Sfx.play("smg", -1.0, 0.6)
				for k in 2:
					_round(Vector2.from_angle(storm_angle + PI * k), dmg())


func _fire_round() -> void:
	queue_left -= 1
	queue_index += 1
	var targets := enemies_near(player.position, RANGE)
	var dir: Vector2 = player.facing
	if not targets.is_empty():
		var t = targets[(queue_index - 1) % mini(5, targets.size())] if has("spray") else targets[0]
		dir = (t.position - player.position).normalized()
	var jitter := 0.04 if has("laser") else 0.2
	Sfx.play("smg")
	var damage := dmg() * (1.0 + 0.08 * (queue_index - 1) if has("hot") else 1.0)
	_round(dir.rotated(randf_range(-jitter, jitter)), damage)


func _round(dir: Vector2, damage: float):
	var p = spawn_projectile(player.position + dir * 14.0, dir * SPEED * randf_range(0.92, 1.08), damage, int(stats["pierce"]) + (1 if has("laser") else 0), 0.7, 3.0 * area(), COLOR, 5)
	p.knockback = 25.0
	if has("ricochet"):
		p.bounces = 2
	return p


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	e.take_damage(amount, kb)
	if e.dead:
		if has("ev_endless") and not e.is_prop and queue_left > 0 and endless_added < 24:
			queue_left += 2
			endless_added += 2
		return
	if has("tracer"):
		e.apply_vuln(0.15, 2.0)
	if has("toxic"):
		e.apply_dot(amount * 0.5 / 3.0, 3.0)
		spread_dot(e, VENOM_COLOR)
	if has("ev_viper") and not venom_busy:  # Viper Strike: every 6th hit on one enemy bursts
		var n: int = int(e.get_meta("viper", 0)) + 1
		if n >= 6:
			n = 0
			_venom_burst(e.position, amount * 2.5)
		if not e.dead:
			e.set_meta("viper", n)


func _venom_burst(pos: Vector2, damage: float) -> void:
	venom_busy = true
	var r := 55.0 * area()
	world.spawn_effect("ring", pos, VENOM_COLOR, r, 0.25)
	Sfx.play("explode_small", -2.0, 1.4)
	aoe(pos, r, damage, 60.0)
	venom_busy = false
