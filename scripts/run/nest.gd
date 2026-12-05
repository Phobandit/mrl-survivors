extends "res://scripts/run/enemy.gd"
## A nest for the "Burn the Nests" event: a stationary mound that weapons can target and
## destroy. Once its event has started, it hatches an enemy every few seconds while you're
## nearby. It never moves and doesn't hurt you by touch.

var spawn_every := 2.2
var spawn_t := 1.0
var pulse_t := 0.0
var hatched := 0


func setup_nest(w, site, hp_total: float, every: float) -> void:
	world = w
	event_site = site
	type_id = "nest"
	max_hp = hp_total
	hp = hp_total
	radius = 26.0
	damage = 0.0
	speed = 0.0
	xp = 8
	color = GameData.EVENTS["nests"]["color"]
	custom_move = true
	knock_mult = 0.0
	spawn_every = every
	spawn_t = randf_range(0.5, every)


func _ready() -> void:
	set_process(true)  # it pulses


func can_touch() -> bool:
	return false


func apply_stun(_duration: float) -> void:
	pass  # mounds don't get dizzy


func _process(delta: float) -> void:
	flash -= delta
	pulse_t += delta
	queue_redraw()


func _physics_process(delta: float) -> void:
	if dead or event_site == null or event_site.state != "active":
		return
	spawn_t -= delta
	if spawn_t > 0.0:
		return
	spawn_t = spawn_every * event_site.hatch_scale(position)  # (Spread Nests hatch slowly while you are away)
	if world.player.position.distance_to(position) > 1100.0:
		return
	if world.wave_count() >= world.MAX_ENEMIES + 40:
		return
	var e = world.spawn_enemy(world._pick_type(), position + Vector2.from_angle(randf() * TAU) * (radius + 6.0), false)
	e.knock = (e.position - position).normalized() * 260.0  # pops out of the mound
	hatched += 1
	world.spawn_effect("ring", position, color, radius + 10.0, 0.25)


func _draw() -> void:
	var c := status_tint(Color.WHITE if flash > 0.0 else color)
	var r := radius
	var beat := 0.5 + 0.5 * sin(pulse_t * (6.0 if event_site != null and event_site.state == "active" else 2.5))
	draw_set_transform(Vector2(0, r * 0.55), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, r * 1.15, Color(0, 0, 0, 0.32))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Mound with a glowing heart and eggs around it
	draw_circle(Vector2(0, 4), r, Color("3b3a22"))
	draw_circle(Vector2(0, 2), r * 0.82, c.darkened(0.55))
	draw_circle(Vector2(0, 0), r * (0.32 + 0.08 * beat), Color(c.lightened(0.35), 0.85))
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		var ep := Vector2.from_angle(a) * r * 0.62 + Vector2(0, 3)
		draw_circle(ep, r * 0.2, c.darkened(0.15))
		draw_circle(ep + Vector2(-1.5, -1.5), r * 0.07, Color(1, 1, 1, 0.5))
	draw_arc(Vector2(0, 4), r, 0.0, TAU, 28, c.darkened(0.7), 2.0)
	var w := r * 2.2
	draw_rect(Rect2(-w / 2.0, -r - 12.0, w, 5.0), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(-w / 2.0, -r - 12.0, w * clampf(hp / max_hp, 0.0, 1.0), 5.0), color)
