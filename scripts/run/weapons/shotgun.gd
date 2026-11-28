extends "res://scripts/run/weapons/weapon.gd"
## Breacher Shotgun: a short-range spread of pellets at the nearest enemy, heavy knockback.
## "count" = pellets per blast. Traits: slug/choke, dragon/big_game, double/flechette,
## concussive/ricochet, auto/ring.

const COLOR := Color("ffb347")
const SLUG_COLOR := Color("fff1a8")
const RANGE := 330.0
const SPEED := 760.0
const LIFE := 0.36
const POINT_BLANK := 120.0

const FRAG_COLOR := Color("ffe0a0")
var blasts := 0
var pending: Array = []   # seconds until a Double Barrel / Full Auto follow-up blast
var auto_t := 5.0
var winds_t := 6.0   # Four Winds


func fire() -> bool:
	var target = target_near(player.position, RANGE)
	if target == null:
		return false
	_blast((target.position - player.position).normalized())
	if has("double"):
		pending.append(0.2)
	return true


func _blast(dir: Vector2) -> void:
	Sfx.play("shotgun")
	blasts += 1
	world.spawn_effect("ring", player.position + dir * 18.0, COLOR, 14.0, 0.12)
	if has("slug"):
		var s = _pellet(dir, dmg() * count() * 1.2, 1.6)
		s.pierce = 9999
		s.radius = 7.0 * area()
		s.color = SLUG_COLOR
		s.knockback = 420.0
	else:
		var n := count() + (3 if has("choke") else 0)
		var spread := 1.15 if has("choke") else 0.6
		for i in n:
			var off := (float(i) / maxf(1.0, n - 1) - 0.5) * spread + randf_range(-0.05, 0.05)
			_pellet(dir.rotated(off), dmg(), randf_range(0.85, 1.15))
	if has("ring") and blasts % 4 == 0:
		for i in 16:
			_pellet(Vector2.from_angle(TAU * i / 16.0), dmg(), 1.0)


func _pellet(dir: Vector2, damage: float, speed_k: float):
	var far := 1.5 if has("flechette") else 1.0
	var p = spawn_projectile(player.position + dir * 14.0, dir * SPEED * speed_k, damage, int(stats["pierce"]) + (2 if has("flechette") else 0), LIFE * far, 3.0 * area(), COLOR, 5)
	p.knockback = 600.0 if has("concussive") else 220.0
	if has("ricochet"):
		p.bounces = 2
	if has("ev_recall"):  # flies out, then back to you (twice the life, half of it outbound)
		p.returning = true
		p.pierce += 2
		p.set_life(LIFE * far * 2.0)
	return p


## Four Winds: full blasts in 4 directions (toward the nearest enemy and at right angles to
## it), and the shotgun is ready again at once.
func _four_winds() -> void:
	var t = target_near(player.position, RANGE * 1.5)
	var base: Vector2 = (t.position - player.position).normalized() if t != null else player.facing
	for i in 4:
		_blast(base.rotated(PI / 2.0 * i))
	cd_timer = 0.0


func on_projectile_hit(p, e) -> void:
	# Shrapnel Pellets: the first hit bursts the pellet into 3 fragments that fly on
	if has("ev_shrapnel") and not p.tags.has("frag") and not p.tags.has("fragged"):
		p.tags["fragged"] = true
		var base: Vector2 = p.velocity.normalized() if p.velocity != Vector2.ZERO else Vector2.RIGHT
		for a in [-0.4, 0.0, 0.4]:
			var d: Vector2 = base.rotated(a + randf_range(-0.1, 0.1))
			var f = spawn_projectile(e.position + d * (e.radius + 2.0), d * SPEED * 0.85, p.damage * 0.4, 2, 0.22, 2.5 * area(), FRAG_COLOR, 5)
			f.knockback = 80.0
			f.tags["frag"] = true
			f.hit[e.get_instance_id()] = true


func _tick(delta: float) -> void:
	for i in range(pending.size() - 1, -1, -1):
		pending[i] -= delta
		if pending[i] <= 0.0:
			pending.remove_at(i)
			var t = target_near(player.position, RANGE)
			_blast((t.position - player.position).normalized() if t != null else player.facing)
	if has("ev_winds"):
		winds_t -= delta
		if winds_t <= 0.0 and not enemies_near(player.position, RANGE * 1.5, false).is_empty():
			winds_t = 6.0
			_four_winds()
	if has("auto"):
		auto_t -= delta
		if auto_t <= 0.0:
			auto_t = 5.0
			for k in 6:
				pending.append(0.12 * (k + 1))


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	var dist: float = e.position.distance_to(player.position)
	var big: bool = has("big_game") and is_big(e)
	if big:
		amount *= 1.5
	if has("ev_close"):  # Close Quarters: up to double damage at point blank
		amount *= 1.0 + clampf(1.0 - dist / RANGE, 0.0, 1.0)
	e.take_damage(amount, kb)
	if has("ev_close") and e.dead and not e.is_prop and dist <= POINT_BLANK:
		player.heal(1.0)
	if big:
		e.apply_stun(0.6)  # elites shrug off half of it, bosses three quarters
	if has("dragon"):
		e.apply_dot(amount * 0.6 / 2.0, 2.0)
		spread_dot(e, Color("ff7a2e"))
	if has("concussive"):
		e.apply_slow(0.4, 1.5)
