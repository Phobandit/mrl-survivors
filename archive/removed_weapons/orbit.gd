extends "res://scripts/run/weapons/weapon.gd"
## Warden Blades: blades orbit the player and hit each enemy at most once per hit interval.
## Traits: counter/shrapnel, pulse/heavy, toss/eye, bleed/guardian, whirl/flare.

const COLOR := Color("ffb067")
const FLARE_EVERY := 4.0
const FLARE_TIME := 0.6

var angle := 0.0
var clock := 0.0
var last_hit := [{}, {}]  # per ring: enemy instance id -> clock time of last hit
var blades: Array = []    # [local position, rotation, ring] computed each frame for drawing
var toss_t := 2.5
var flare_t := FLARE_EVERY
var eye_t := 0.0


func _blade_scale() -> float:
	return area() * (1.6 if has("heavy") else 1.0)


func _hit_interval() -> float:
	return 0.25 if has("whirl") else 0.5


func _spin() -> float:
	return float(stats["speed"]) * (0.75 if has("heavy") else 1.0) * (2.0 if has("whirl") else 1.0)


func _flaring() -> bool:
	return has("flare") and flare_t < 0.0


func _orbit_radius() -> float:
	var r := float(stats["radius"]) * area()
	if has("pulse"):
		r *= 1.15 + 0.55 * sin(clock * 2.2)
	if _flaring():
		r *= 1.0 + 1.5 * sin(clampf(-flare_t / FLARE_TIME, 0.0, 1.0) * PI)
	return r


func trait_mods() -> Dictionary:
	return {"armor": 3} if has("guardian") else {}


func _physics_process(delta: float) -> void:
	clock += delta
	angle = fmod(angle + _spin() * delta, TAU)
	if has("flare"):
		flare_t -= delta
		if flare_t <= -FLARE_TIME:
			flare_t = FLARE_EVERY

	var n := count()
	var r := _orbit_radius()
	var rings := [[r, angle, 0]]
	if has("counter"):
		rings.append([r * 1.6, -angle + PI / n, 1])
	var blade_r := 12.0 * _blade_scale()
	var damage := dmg() * (1.5 if has("heavy") else 1.0) * (2.0 if _flaring() else 1.0)
	var kb := 220.0 * (3.0 if has("heavy") else 1.0)
	var interval := _hit_interval()

	blades.clear()
	for ring in rings:
		var ring_r: float = ring[0]
		var hits: Dictionary = last_hit[ring[2]]
		for i in n:
			var a: float = ring[1] + TAU * i / n
			var local := Vector2.from_angle(a) * ring_r
			blades.append([local, a])
			var bp: Vector2 = player.position + local
			for e in world.query_enemies(bp, blade_r):
				if e.dead or bp.distance_to(e.position) > blade_r + e.radius:
					continue
				var key: int = e.get_instance_id()
				if clock - float(hits.get(key, -10.0)) < interval:
					continue
				hits[key] = clock
				deal(e, damage, (e.position - player.position).normalized() * kb)
				if has("shrapnel"):
					_shrapnel(e)
			if has("guardian"):
				for b in world.enemy_bullets.duplicate():
					if bp.distance_to(b.position) < blade_r + b.radius + 4.0:
						world.spawn_effect("ring", b.position, COLOR, 14.0, 0.2)
						b.destroy()
		if hits.size() > 600:
			hits.clear()

	if has("eye"):
		eye_t -= delta
		if eye_t <= 0.0:
			eye_t = 0.1
			for e in world.query_enemies(player.position, r):
				if e.position.distance_to(player.position) < r:
					e.apply_slow(0.5, 0.25)

	if has("toss"):
		toss_t -= delta
		if toss_t <= 0.0:
			var target = world.nearest_enemy(player.position, 500.0)
			if target != null:
				var dir: Vector2 = (target.position - player.position).normalized()
				spawn_projectile(player.position, dir * 650.0, dmg() * 2.0, 6, 0.9, 9.0 * _blade_scale(), COLOR, 1)
				toss_t = 2.5
			else:
				toss_t = 0.2
	queue_redraw()


func _shrapnel(e) -> void:
	for i in 3:
		var f = spawn_projectile(e.position, Vector2.from_angle(randf() * TAU) * 380.0, dmg() * 0.5, 1, 0.4, 4.0 * area(), COLOR.lightened(0.3), 1)
		f.hit[e.get_instance_id()] = true  # don't hit the enemy it burst out of
		f.knockback = 40.0


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	e.take_damage(amount, kb)
	if has("bleed"):
		e.apply_dot(amount / 3.0, 3.0)


func _draw() -> void:
	if has("eye"):
		var r := _orbit_radius()
		draw_circle(Vector2.ZERO, r, Color(0.6, 0.85, 1.0, 0.05))
	var s := _blade_scale()
	var blade := PackedVector2Array([Vector2(0, -15) * s, Vector2(5, 0) * s, Vector2(0, 15) * s, Vector2(-5, 0) * s])
	var col := COLOR.lightened(0.35) if _flaring() else COLOR
	for b in blades:
		draw_set_transform(b[0], b[1], Vector2.ONE)
		draw_colored_polygon(blade, col)
		draw_polyline(blade + PackedVector2Array([blade[0]]), col.lightened(0.5), 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
