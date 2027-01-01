extends Node2D
const CreatureArt = preload("res://scripts/run/creature_art.gd")
const AnimeFx = preload("res://scripts/run/anime_fx.gd")
## A player projectile. Flies, damages enemies on contact until its pierce runs out,
## and supports trait behaviors: homing, bouncing, boomerang return and lingering traps.
## When it has an owning weapon, damage goes through weapon.deal() and the weapon gets
## on_projectile_hit / on_projectile_expire / on_projectile_tick callbacks.

var world
var weapon = null
var velocity := Vector2.ZERO
var damage := 10.0
var pierce := 1
var life := 1.0
var max_life := 1.0
var radius := 6.0
var color := Color.WHITE
var shape := 0  # 0 = orb, 1 = shard, 2 = ball, 3 = flask, 4 = crescent, 5 = bullet
var collides := true  # false: flies without hitting anything (lobbed flasks)
var knockback := 120.0
var hit := {}
var tags := {}  # free-form flags for weapon logic (e.g. "child", "tick")

var homing := 0.0          # max turn rate in rad/s toward the nearest enemy
var bounces := 0           # redirects to a new enemy when pierce runs out
var returning := false     # boomerang: flies back to the player after half its life
var has_returned := false
var linger := 0.0          # seconds to sit still as a trap when its flight ends
var lingering := false
var rehit_interval := 0.0  # > 0: can hit the same enemy again after this many seconds
var rehit_t := 0.0
var trail := PackedVector2Array()  # Test Lab: recent positions of lobbed and heavy shots, for a ribbon


func setup(w, pos: Vector2, vel: Vector2, dmg: float, pierce_count: int, lifetime: float, r: float, col: Color, shape_id: int) -> void:
	world = w
	position = pos
	velocity = vel
	rotation = vel.angle()
	damage = dmg
	pierce = pierce_count
	life = lifetime
	max_life = lifetime
	radius = r
	color = col
	shape = shape_id


func set_life(t: float) -> void:
	life = t
	max_life = t


func _physics_process(delta: float) -> void:
	var prev = world.dmg_source
	world.dmg_source = weapon  # hits, bursts and expiry blasts are credited to the weapon
	_step(delta)
	world.dmg_source = prev


func _step(delta: float) -> void:
	if homing > 0.0 and not lingering and not has_returned:
		var target = world.nearest_enemy(position, 320.0)
		if target != null:
			var diff := wrapf((target.position - position).angle() - velocity.angle(), -PI, PI)
			velocity = velocity.rotated(clampf(diff, -homing * delta, homing * delta))
	if returning and not has_returned and life < max_life * 0.5:
		has_returned = true
		hit.clear()
	if has_returned:
		var to_p: Vector2 = world.player.position - position
		if to_p.length() < 18.0:
			queue_free()
			return
		velocity = to_p.normalized() * maxf(velocity.length(), 300.0)
	var prev := position
	position += velocity * delta
	if CreatureArt.skin_c and shape in [2, 3, 6]:
		trail.append(position)
		if trail.size() > 16:
			trail.remove_at(0)
		queue_redraw()
	if velocity != Vector2.ZERO and shape != 2:
		rotation = velocity.angle()
	if rehit_interval > 0.0:
		rehit_t -= delta
		if rehit_t <= 0.0:
			rehit_t = rehit_interval
			hit.clear()
	if weapon != null and tags.has("tick"):
		weapon.on_projectile_tick(self, delta)

	life -= delta
	if life <= 0.0:
		if linger > 0.0 and not lingering and not returning:
			lingering = true
			velocity = Vector2.ZERO
			life = linger
			pierce = 9999
			rehit_interval = maxf(rehit_interval, 0.5)
			queue_redraw()
		else:
			_expire()
			return

	if not collides:
		return  # lobbed (flasks, grenades): sails over walls too
	# Camp walls and buildings (Test Lab) stop shots: the flight ends where it meets one, and
	# only enemies before that point can be hit.
	var wall_hit := false
	if world.obstacles != null and not lingering:
		var stop = world.obstacles.first_block(prev, position)
		if stop != null:
			position = stop
			wall_hit = true
	# Swept test: check the whole path travelled this frame, so fast projectiles can't skip
	# over small enemies between frames.
	var mid := (prev + position) / 2.0
	var half := prev.distance_to(position) / 2.0
	var candidates: Array = world.query_enemies(mid, radius + half)
	if half > 1.0:
		candidates.sort_custom(func(a, b): return a.position.distance_squared_to(prev) < b.position.distance_squared_to(prev))
	for e in candidates:
		var key: int = e.get_instance_id()
		if hit.has(key) or e.dead:
			continue
		var closest := Geometry2D.get_closest_point_to_segment(e.position, prev, position)
		if closest.distance_to(e.position) > radius + e.radius:
			continue
		hit[key] = true
		var kb := velocity.normalized() * knockback
		if weapon != null:
			# Chained and forked projectiles (ring affixes) deal damage only, unless the player
			# has Conductive Shots (ring unique): no burns, slows, stuns...
			var blocked: bool = tags.has("ring_child") and not weapon.player.stats["u_conductive"]
			world.status_blocked = blocked
			weapon.deal(e, damage, kb)
			weapon.on_projectile_hit(self, e)
			world.status_blocked = false
			weapon.try_fork(self)
		else:
			e.take_damage(damage, kb)
		pierce -= 1
		if pierce <= 0:
			if bounces > 0 and _bounce():
				return
			if weapon != null and weapon.try_chain(self):
				return
			_expire()
			return
	if wall_hit:
		world.wall_hits += 1
		world.spawn_effect("ring", position, Color("e8c07a"), 7.0, 0.15)  # a puff of splinters
		_expire()


func _bounce() -> bool:
	var best = null
	var best_d := 300.0 * 300.0
	for e in world.query_enemies(position, 300.0):
		if e.dead or hit.has(e.get_instance_id()):
			continue
		var d: float = position.distance_squared_to(e.position)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return false
	bounces -= 1
	pierce = 1
	velocity = (best.position - position).normalized() * velocity.length()
	return true


func _expire() -> void:
	if weapon != null:
		weapon.on_projectile_expire(self)
	queue_free()


func _draw() -> void:
	if CreatureArt.skin_c:  # Test Lab: inked pixel sprites
		if trail.size() > 1:  # a long white ribbon behind, jacketed in ink
			var back := get_transform().affine_inverse()
			for pass_i in 2:
				for i in trail.size() - 1:
					var grow := float(i + 1) / trail.size()
					draw_line(back * trail[i], back * trail[i + 1], Color(0.06, 0.015, 0.07, grow) if pass_i == 0 else Color(1, 0.98, 0.94, grow),
						roundf(1.0 + 5.0 * grow) + (4.0 if pass_i == 0 else 0.0))
		if shape in [0, 1, 2, 5]:
			CreatureArt.glow(self, Vector2.ZERO, radius * 3.5, color, 0.22)
		if lingering:
			draw_arc(Vector2.ZERO, radius * 2.0, 0.0, TAU, 16, Color(color, 0.4), 1.5)
		AnimeFx.draw_shot(self, shape, radius, color.lightened(0.3) if lingering else color)
		return
	if shape in [0, 1, 2, 5]:  # bolts, darts, orbs and bullets shine
		CreatureArt.glow(self, Vector2.ZERO, radius * 4.5, color, 0.45)
	match shape:
		1:
			var pts := PackedVector2Array([Vector2(radius * 2.2, 0), Vector2(0, radius * 0.6), Vector2(-radius * 1.4, 0), Vector2(0, -radius * 0.6)])
			draw_colored_polygon(pts, color if not lingering else color.lightened(0.3))
			if lingering:
				draw_arc(Vector2.ZERO, radius * 2.0, 0.0, TAU, 16, Color(color, 0.4), 1.5)
		3:
			draw_circle(Vector2.ZERO, radius, color)
			draw_rect(Rect2(radius * 0.6, -radius * 0.3, radius * 0.9, radius * 0.6), color.darkened(0.3))
			draw_circle(Vector2(-radius * 0.3, -radius * 0.3), radius * 0.3, Color(1, 1, 1, 0.6))
		5:  # bullet: bright tip with a short glowing tracer behind it
			draw_line(Vector2(-radius * 5.0, 0), Vector2.ZERO, Color(color, 0.35), radius * 1.4)
			draw_line(Vector2(-radius * 2.5, 0), Vector2(radius, 0), color, radius * 0.9)
			draw_circle(Vector2(radius * 0.8, 0), radius * 0.45, Color.WHITE)
		6:  # 40mm shell: brass casing with a colored nose and a smoke trail
			draw_line(Vector2(-radius * 4.0, 0), Vector2(-radius, 0), Color(0.8, 0.8, 0.8, 0.25), radius * 1.2)
			draw_rect(Rect2(-radius * 1.1, -radius * 0.7, radius * 1.4, radius * 1.4), Color("c9a24a"))
			draw_circle(Vector2(radius * 0.3, 0), radius * 0.7, color)
			draw_rect(Rect2(-radius * 1.1, -radius * 0.7, radius * 0.3, radius * 1.4), Color("8a6a2a"))
		4:
			draw_arc(Vector2.ZERO, radius, -1.1, 1.1, 16, Color(color, 0.85), radius * 0.35)
			draw_arc(Vector2.ZERO, radius * 1.12, -1.0, 1.0, 16, Color(1, 1, 1, 0.7), 2.0)
		2:
			draw_circle(Vector2.ZERO, radius * 2.2, Color(color, 0.18))
			draw_circle(Vector2.ZERO, radius, color)
			draw_arc(Vector2.ZERO, radius * 1.5, randf() * TAU, randf() * TAU + 2.0, 8, Color.WHITE, 1.5)
		_:
			draw_circle(Vector2.ZERO, radius * 1.8, Color(color, 0.25))
			draw_circle(Vector2.ZERO, radius, color)
			draw_circle(Vector2.ZERO, radius * 0.45, Color.WHITE)
