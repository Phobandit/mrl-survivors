extends Node2D
## A hostile projectile fired by the boss. Damages the player on contact.
## Registers itself in world.enemy_bullets so traits (Guardian) can destroy it.

var world
var velocity := Vector2.ZERO
var damage := 10.0
var radius := 7.0
var life := 6.0
var color := Color("c77dff")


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
	var p = world.player
	if position.distance_to(p.position) < radius + p.radius and not p.is_dodging():  # dodging: shots pass through
		p.take_damage(damage)
		destroy()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius * 1.9, Color(color, 0.22))
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2.ZERO, radius * 0.45, Color("ffe6ff"))
