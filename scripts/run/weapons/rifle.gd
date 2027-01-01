extends "res://scripts/run/weapons/weapon.gd"

const CreatureArt = preload("res://scripts/run/creature_art.gd")
const DRONE := preload("res://assets/weapons/drone_c.png")
## Vanguard Rifle: accurate piercing bursts at long range. "count" = rounds per burst.
## Traits: marksman/auto/barrel, ap/incendiary (Marking Rounds)/headhunter, grenade/suppress (Arc Rounds)/bayonet,
## explosive/shred/execute, overwatch/sweep/drone.

const COLOR := Color("9fd0ff")
const SNIPER_COLOR := Color("ff6b6b")
const GRENADE_COLOR := Color("8fd14f")
const RANGE := 800.0
const SPEED := 1050.0
const ROUND_GAP := 0.08

var bursts := 0
var queue_left := 0
var round_t := 0.0
var burst_dir := Vector2.RIGHT
var overwatch_t := 5.0
var sweep_t := 6.0
var sweep_left := 0
var sweep_tick := 0.0
var sweep_base := 0.0
# Event traits
const RAIL_COLOR := Color("c9f0ff")
const MARK_COLOR := Color("ff5a7a")
const RAIL_LENGTH := 1000.0
var mark_pending := false  # Hunter's Mark: the next round to hit marks its target
const BAYONET_RANGE := 70.0
const DRONE_COLOR := Color("ffd36b")
const DRONE_ORBIT := 46.0
var bayonet_t := 0.0
var drone_t := 0.0
var drone_angle := 0.0


func dmg() -> float:
	return super() * (1.4 if has("barrel") else 1.0)


func fire() -> bool:
	if queue_left > 0:
		return false  # still firing the last burst: try again shortly (keeps an instant reload)
	var target = target_near(player.position, RANGE)
	if target == null:
		return false
	bursts += 1
	burst_dir = (target.position - player.position).normalized()
	mark_pending = has("ev_mark")
	if has("ev_rail") and bursts % 5 == 0:
		_rail(burst_dir, dmg() * (count() + (3 if has("auto") else 0)) * 4.0)
	elif has("marksman"):
		Sfx.play("rifle")
		var n := count() + (3 if has("auto") else 0)
		var p = _round(burst_dir, dmg() * n * 1.5)
		p.pierce += 3
		p.radius *= 1.5
	else:
		queue_left = count() + (3 if has("auto") else 0)
		round_t = 0.0
	if (has("grenade") or has("p_frostnade")) and bursts % 4 == 0:
		var g = spawn_projectile(player.position, burst_dir * 520.0, 0.0, 1, minf(1.0, player.position.distance_to(target.position) / 520.0), 6.0, GRENADE_COLOR, 6)
		g.collides = false
		g.tags["grenade"] = true
	return true


func _tick(delta: float) -> void:
	if queue_left > 0:
		round_t -= delta
		if round_t <= 0.0:
			round_t = ROUND_GAP
			queue_left -= 1
			var t = target_near(player.position, RANGE)
			if t != null:
				burst_dir = (t.position - player.position).normalized()
			Sfx.play("rifle")
			_round(burst_dir.rotated(randf_range(-0.02, 0.02)), dmg())
	if has("bayonet"):
		bayonet_t -= delta
		if bayonet_t <= 0.0:
			var t = target_near(player.position, player.radius + BAYONET_RANGE)
			if t != null:
				bayonet_t = 0.8
				var d: Vector2 = (t.position - player.position).normalized()
				Sfx.play("whoosh", -4.0, 1.5)
				world.spawn_beam(player.position + d * 10.0, player.position + d * (player.radius + BAYONET_RANGE), 5.0, Color("e6f0ff"))
				deal(t, dmg() * 1.5, d * 320.0)
	if has("drone"):
		drone_angle += 2.2 * delta
		drone_t -= delta
		if drone_t <= 0.0:
			var near := enemies_near(player.position, RANGE * 0.7)
			if not near.is_empty():
				drone_t = 0.25
				var at: Vector2 = player.position + Vector2.from_angle(drone_angle) * DRONE_ORBIT
				var t = near[randi() % mini(6, near.size())]
				var d: Vector2 = (t.position - at).normalized()
				Sfx.play("rifle", -8.0, 1.4)
				var p = spawn_projectile(at + d * 8.0, d * SPEED, dmg() * 0.6, int(stats["pierce"]), 0.85, 3.0 * area(), DRONE_COLOR, 5)
				p.knockback = 40.0
		queue_redraw()
	if has("overwatch"):
		overwatch_t -= delta
		if overwatch_t <= 0.0:
			overwatch_t = 4.0
			_overwatch()
	if has("coldfront"):
		sweep_t -= delta
		if sweep_t <= 0.0:
			sweep_t = 6.0
			sweep_left = 20
			var t = world.nearest_enemy(player.position, RANGE)
			sweep_base = ((t.position - player.position).angle() if t != null else player.facing.angle()) - deg_to_rad(60.0)
		if sweep_left > 0:
			sweep_tick -= delta
			if sweep_tick <= 0.0:
				sweep_tick = 0.03
				Sfx.play("rifle", -1.0, 0.6)
				var sdir := Vector2.from_angle(sweep_base + deg_to_rad(120.0) * (20 - sweep_left) / 19.0)
				if has("coldfront"):  # Storm Front: the same sweep, in lightning shards that Shock
					var sp = _round(sdir, dmg() * 0.4)
					sp.tags["frost"] = true
					sp.color = Color("fff36b")
				else:
					_round(sdir, dmg())
				sweep_left -= 1


func _round(dir: Vector2, damage: float):
	var spd := SPEED * (1.3 if has("barrel") else 1.0)
	var p = spawn_projectile(player.position + dir * 16.0, dir * spd, damage, int(stats["pierce"]) + (3 if has("ap") else 0) + (2 if has("barrel") else 0) + (2 if has("ev_penetrator") else 0), 0.85, 3.5 * area(), COLOR, 5)
	p.knockback = 60.0
	if has("ev_ricochet"):
		p.bounces = 2
	return p


## Railgun: an instant beam that hits everything along a long line.
func _rail(dir: Vector2, damage: float) -> void:
	Sfx.play("sniper", 0.0, 0.8)
	var from: Vector2 = player.position + dir * 16.0
	var to: Vector2 = from + dir * RAIL_LENGTH
	var w := 18.0 * area()
	world.spawn_beam(from, to, w, RAIL_COLOR)
	world.spawn_effect("ring", from, RAIL_COLOR, 26.0, 0.2)
	var hits: Array = []
	for e in world.enemies:
		if e.dead:
			continue
		var closest := Geometry2D.get_closest_point_to_segment(e.position, from, to)
		if closest.distance_to(e.position) <= w + e.radius:
			hits.append(e)
	for e in hits:
		if not e.dead:
			deal(e, damage, dir * 260.0)
			_try_mark(e)


## Conductive Rounds: Shocked enemies take 20% more damage from the rifle (the damage-taken pool).
func damage_taken_bonus(e) -> float:
	return 0.2 if has("conduct") and e.shock_t > 0.0 else 0.0


func on_projectile_hit(p, e) -> void:
	if p.tags.has("frost"):
		e.apply_shock(3.0)  # Storm Front shards
	if has("explosive") and not p.tags.has("grenade"):
		_blast(e.position, p.damage * 0.4, e)
	if has("ev_penetrator"):  # each enemy pierced makes the round hit harder
		p.damage *= 1.2
	if has("ev_ricochet") and p.pierce <= 1 and p.bounces > 0:  # about to ricochet
		p.damage *= 1.25
	_try_mark(e)


## Explosive Rounds: a small blast around the enemy a round hit (not the enemy itself).
func _blast(pos: Vector2, damage: float, skip) -> void:
	var r := 48.0 * area()
	world.spawn_effect("burst", pos, GRENADE_COLOR.lerp(Color("ffb347"), 0.6), r, 0.18)
	Sfx.play("explode_small", -8.0, 1.6)
	for o in world.query_enemies(pos, r):
		if o != skip and not o.dead and o.position.distance_to(pos) <= r + o.radius:
			deal_area(o, damage, (o.position - pos).normalized() * 90.0)


## Hunter's Mark: the first enemy hit by a burst takes +75% damage for 4s.
func _try_mark(e) -> void:
	if not mark_pending or e.dead or e.is_prop:
		return
	mark_pending = false
	e.apply_vuln(0.75, 4.0, "mark")
	e.set_meta("rifle_mark", world.time + 4.0)
	world.spawn_effect("ring", e.position, MARK_COLOR, e.radius + 12.0, 0.35)


## Sniper round: an instant hit on the toughest enemy in range.
func _overwatch() -> void:
	var best = null
	for e in enemies_near(player.position, RANGE, false):  # snipes enemies only; big targets first
		if best == null or (is_big(e) and not is_big(best)) or (is_big(e) == is_big(best) and e.hp > best.hp):
			best = e
	if best == null:
		return
	Sfx.play("sniper")
	var eff = world.spawn_effect("beam", player.position, SNIPER_COLOR, 4.0, 0.25)
	eff.target = best.position - player.position
	deal(best, dmg() * 10.0, (best.position - player.position).normalized() * 200.0)


func on_projectile_expire(p) -> void:
	if p.tags.has("grenade"):
		var r := 70.0 * area()
		Sfx.play("explode_small")
		world.spawn_effect("boom", p.position, GRENADE_COLOR, r, 0.3)
		aoe(p.position, r, dmg() * 2.0, 220.0)
		if has("p_frostnade"):
			for e in world.query_enemies(p.position, r):
				if not e.dead and not e.is_prop and e.position.distance_to(p.position) <= r + e.radius:
					e.apply_chill(70.0)


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("ap") and is_big(e):
		amount *= 1.4
	if not e.is_prop:
		if has("headhunter") and e.hp > e.max_hp * 0.75:
			amount *= 1.6
		if has("execute") and e.hp < e.max_hp * 0.4:
			amount *= 1.6
	e.take_damage(amount, kb)
	if has("conduct"):
		e.apply_shock(3.0)  # every enemy a round pierces is left Shocked
	if e.dead and e.has_meta("rifle_mark") and world.time <= float(e.get_meta("rifle_mark")):
		e.remove_meta("rifle_mark")
		cd_timer = 0.0  # the marked prey fell: reload at once, and hunt the next one
		world.spawn_effect("text", player.position + Vector2(0, -40), MARK_COLOR, 0.0, 0.7, "Reload!", 15)
		var next = world.nearest_enemy(e.position, RANGE, false)
		if next != null:
			mark_pending = true
			_try_mark(next)
	if has("incendiary") and not e.is_prop:
		e.apply_vuln(0.15, 3.0, "marking")  # Marking Rounds
	if has("suppress") and not e.is_prop and randf() < 0.25:
		e.apply_shock(3.0)  # Arc Rounds


## Support Drone, circling the player (the rifle node moves with the player).
func _draw() -> void:
	if not has("drone"):
		return
	var at := Vector2.from_angle(drone_angle) * DRONE_ORBIT
	if CreatureArt.skin_c:  # Test Lab: the sprite, bobbing
		at.y += roundf(2.0 * sin(Time.get_ticks_msec() / 140.0))
		draw_texture(DRONE, (at - DRONE.get_size() / 2.0).round())
		return
	draw_circle(at, 7.0, Color(0.12, 0.12, 0.16, 0.95))
	draw_arc(at, 7.0, 0.0, TAU, 14, DRONE_COLOR, 2.0)
	for k in 2:
		var side := Vector2.from_angle(drone_angle + PI / 2.0 + PI * k) * 9.0
		draw_line(at + side * 0.6, at + side * 1.4, Color(DRONE_COLOR, 0.7), 2.0)
	draw_circle(at, 2.5, Color("ff6b6b"))
