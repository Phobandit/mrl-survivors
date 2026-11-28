extends Node2D
## A boss hazard on the ground. During `delay` it shows a warning circle that fills up; then
## it strikes once for `damage` if the player is inside, and/or lingers for `duration`,
## hurting the player `dps` per second while they stand in it (lava).

var world
var radius := 60.0
var delay := 1.0
var damage := 0.0
var dps := 0.0
var duration := 0.0
var color := Color("ff6a2e")
var t := 0.0
var struck := false
var tick := 0.0


func _player_inside() -> bool:
	var p = world.player
	return position.distance_to(p.position) <= radius + p.radius * 0.6


func _physics_process(delta: float) -> void:
	if world.boss_defeated:
		queue_free()
		return
	t += delta
	if not struck and t >= delay:
		struck = true
		if damage > 0.0:
			Sfx.play("explode_small")
			world.spawn_effect("bolt", position, color, radius, 0.25)
			world.spawn_effect("ring", position, color, radius * 1.2, 0.35)
			if _player_inside():
				world.player.take_damage(damage)
		if duration <= 0.0:
			queue_free()
			return
	if struck and dps > 0.0:
		tick -= delta
		if tick <= 0.0:
			tick = 0.5
			if _player_inside():
				world.player.take_damage(dps * 0.5)
		if t >= delay + duration:
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	if not struck:
		# Warning: a red circle that fills in as the strike approaches.
		var k := clampf(t / maxf(delay, 0.01), 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.2, 0.1, 0.10))
		draw_circle(Vector2.ZERO, radius * k, Color(1.0, 0.3, 0.1, 0.22))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(1.0, 0.35, 0.2, 0.8), 2.0)
		return
	# Lingering lava pool, fading out at the end.
	var left := clampf((delay + duration - t) / 0.5, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(t * 9.0)
	draw_circle(Vector2.ZERO, radius, Color(color.darkened(0.3), 0.55 * left))
	draw_circle(Vector2.ZERO, radius * 0.6, Color(1.0, 0.75, 0.3, (0.25 + 0.2 * pulse) * left))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(1.0, 0.5, 0.2, 0.7 * left), 2.0)
