extends Node2D
## A hostile projectile fired by the boss. Damages the player on contact.
## Registers itself in world.enemy_bullets so traits (Guardian) can destroy it.

const CreatureArt = preload("res://scripts/run/creature_art.gd")
const AnimeFx = preload("res://scripts/run/anime_fx.gd")

var world
var velocity := Vector2.ZERO
var damage := 10.0
var radius := 7.0
var life := 6.0
var color := Color("c77dff")
var chill := Vector2.ZERO  # Frostveil: (slow amount, seconds) applied on hit


func setup(w, pos: Vector2, vel: Vector2, dmg: float, col: Color = Color("c77dff")) -> void:
	color = col
	world = w
	position = pos
	velocity = vel
	damage = dmg
	world.enemy_bullets.append(self)


func destroy() -> void:
	world.enemy_bullets.erase(self)
	queue_free()


func _physics_process(delta: float) -> void:
	position += velocity * delta
	life -= delta
	if life <= 0.0 or world.boss_defeated:
		destroy()
		return
	if world.obstacles != null and world.obstacles.point_blocked(position):  # camp walls stop it
		world.wall_hits += 1
		world.spawn_effect("ring", position, Color("e8c07a"), 7.0, 0.15)
		destroy()
		return
	var p = world.player
	if position.distance_to(p.position) < radius + p.radius and not p.is_dodging():  # dodging: shots pass through
		if p.invuln <= 0.0 and p.roll_block():  # Block Chance (player stat)
			p.show_block(position)
			destroy()
			return
		p.take_damage(damage)
		if chill.x > 0.0:
			p.apply_chill(chill.x, chill.y)
		destroy()


func _draw() -> void:
	if CreatureArt.skin_c:  # Test Lab: inked pixel sprites, turned the way they fly
		CreatureArt.glow(self, Vector2.ZERO, radius * 3.5, color, 0.3)
		draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
		AnimeFx.draw_shot(self, 1 if chill.x > 0.0 else 0, radius, color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if chill.x > 0.0:  # ice shard: a glinting diamond pointing where it flies
		var d := velocity.normalized() if velocity != Vector2.ZERO else Vector2.RIGHT
		var s := d.orthogonal()
		draw_circle(Vector2.ZERO, radius * 1.8, Color(color, 0.18))
		draw_colored_polygon(PackedVector2Array([d * radius * 1.7, s * radius * 0.6, -d * radius * 1.1, -s * radius * 0.6]), color)
		draw_line(-d * radius * 0.6, d * radius * 1.2, Color("f2fdff"), 1.5)
		return
	draw_circle(Vector2.ZERO, radius * 1.9, Color(color, 0.22))
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2.ZERO, radius * 0.45, Color("ffe6ff"))
