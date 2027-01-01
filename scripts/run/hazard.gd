extends Node2D
## A boss hazard on the ground. During `delay` it shows a warning circle that fills up; then
## it strikes once for `damage` if the player is inside, and/or lingers for `duration`,
## hurting the player `dps` per second while they stand in it (lava). With `chill` > 0 it
## is ice instead: a strike also Chills, and the lingering patch Chills while you stand on it.

var world
var radius := 60.0
var delay := 1.0
var damage := 0.0
var dps := 0.0
var duration := 0.0
var color := Color("ff6a2e")
var chill := 0.0
var t := 0.0
var struck := false
var tick := 0.0
var crack_seed := 0.0  # varies the ice patch's crack pattern

const HazardArt = preload("res://scripts/run/creature_art.gd")
const AnimeFx = preload("res://scripts/run/anime_fx.gd")


func _ready() -> void:
	crack_seed = randf() * TAU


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
				if chill > 0.0:
					world.player.apply_chill(chill, 1.2)
		if duration <= 0.0:
			queue_free()
			return
	if struck and duration > 0.0:
		if chill > 0.0 and _player_inside():
			world.player.apply_chill(chill, 0.4)
		if dps > 0.0:
			tick -= delta
			if tick <= 0.0:
				tick = 0.5
				if _player_inside():
					world.player.take_damage(dps * 0.5)
		if t >= delay + duration:
			queue_free()
			return
	queue_redraw()


## Test Lab: the same warning and lingering patches drawn by the anime shader.
func _draw_anime() -> void:
	var mode: int = AnimeFx.WARN if not struck else (AnimeFx.ICE if chill > 0.0 else AnimeFx.FIRE)
	var tone := color
	if not struck:
		tone = Color(0.55, 0.85, 1.0) if chill > 0.0 else Color(1.0, 0.3, 0.16)
	if material == null:
		material = AnimeFx.material(mode, tone, radius)
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("mode", mode)
	mat.set_shader_parameter("tint", Color(tone, 1.0))
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("t", clampf(t / maxf(delay, 0.01), 0.0, 1.0) if not struck else clampf((delay + duration - t) / 0.5, 0.0, 1.0))
	var reach := radius * 1.1 + 34.0
	draw_rect(Rect2(-reach, -reach, reach * 2.0, reach * 2.0), Color.WHITE)


func _draw() -> void:
	if HazardArt.skin_c:
		_draw_anime()
		return
	if not struck:
		# Warning: a red circle that fills in as the strike approaches (ice: a pale blue one).
		var k := clampf(t / maxf(delay, 0.01), 0.0, 1.0)
		var wc := Color(0.55, 0.85, 1.0) if chill > 0.0 else Color(1.0, 0.3, 0.1)
		draw_circle(Vector2.ZERO, radius, Color(wc, 0.10))
		draw_circle(Vector2.ZERO, radius * k, Color(wc, 0.22))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(wc.lightened(0.15), 0.85), 2.0)
		if chill > 0.0:  # an icicle shadow growing in the middle
			draw_circle(Vector2.ZERO, radius * 0.25 * k, Color(1, 1, 1, 0.35))
		return
	var left := clampf((delay + duration - t) / 0.5, 0.0, 1.0)
	if chill > 0.0:
		# Lingering ice patch: pale sheet with a few cracks and a frosty rim.
		draw_circle(Vector2.ZERO, radius, Color(0.62, 0.86, 1.0, 0.30 * left))
		draw_circle(Vector2(-radius * 0.25, -radius * 0.25), radius * 0.45, Color(1, 1, 1, 0.12 * left))
		for i in 3:
			var a := crack_seed + TAU * i / 3.0
			var p1 := Vector2.from_angle(a) * radius * 0.15
			var p2 := Vector2.from_angle(a + 0.35) * radius * 0.55
			var p3 := Vector2.from_angle(a + 0.1) * radius * 0.85
			draw_polyline(PackedVector2Array([p1, p2, p3]), Color(1, 1, 1, 0.45 * left), 1.2)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(0.8, 0.95, 1.0, 0.7 * left), 2.0)
		return
	# Lingering lava pool, fading out at the end.
	var pulse := 0.5 + 0.5 * sin(t * 9.0)
	draw_circle(Vector2.ZERO, radius, Color(color.darkened(0.3), 0.55 * left))
	draw_circle(Vector2.ZERO, radius * 0.6, Color(1.0, 0.75, 0.3, (0.25 + 0.2 * pulse) * left))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(1.0, 0.5, 0.2, 0.7 * left), 2.0)
