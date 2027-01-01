extends Node2D
## A lingering damage area (storm cloud, sunspot). Hits everything inside every `tick` seconds
## through its weapon's aoe(), so on-hit traits still apply.

const ZoneArt = preload("res://scripts/run/creature_art.gd")

const AnimeFx = preload("res://scripts/run/anime_fx.gd")

var weapon
var radius := 50.0
var damage := 5.0
var tick := 0.5
var duration := 2.0
var color := Color.WHITE
var style := 0  # Test Lab: an AnimeFx ground mode (SMOKE, TOXIC, FIRE); 0 = the plain area
var t := 0.0
var tick_t := 0.0
var drift := 0.0  # > 0: slides toward the nearest enemy at this speed
var wander := 0.0  # > 0: drifts at this speed in a slowly turning random direction (Plague Censer)
var wander_dir := Vector2.ZERO
var on_tick := Callable()  # optional: called with the zone each tick instead of a plain aoe()


func _physics_process(delta: float) -> void:
	t += delta
	if wander > 0.0:
		if wander_dir == Vector2.ZERO:
			wander_dir = Vector2.from_angle(randf() * TAU)
		wander_dir = wander_dir.rotated(randf_range(-2.5, 2.5) * delta)
		position += wander_dir * wander * delta
	if drift > 0.0:
		var target = weapon.world.nearest_enemy(position, 300.0, false)
		if target != null:
			position = position.move_toward(target.position, drift * delta)
	tick_t -= delta
	if tick_t <= 0.0:
		tick_t = tick
		var prev = weapon.world.dmg_source
		weapon.world.dmg_source = weapon
		if on_tick.is_valid():
			on_tick.call(self)
		else:
			weapon.aoe(position, radius, damage)
		weapon.world.dmg_source = prev
	if t >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a := clampf(1.0 - t / duration, 0.0, 1.0) * clampf(t * 6.0, 0.0, 1.0)
	# A soft glow that fades toward the edge, and one clean rim: readable without drowning the
	# creatures underneath when several overlap
	if ZoneArt.skin_c:  # Test Lab
		if material == null:
			material = AnimeFx.material(style if style > 0 else AnimeFx.ZONE, color, radius)
		(material as ShaderMaterial).set_shader_parameter("radius", radius)
		(material as ShaderMaterial).set_shader_parameter("t", a)
		var reach := radius * 1.1 + 34.0  # flames and crystals stand a little outside the ring
		draw_rect(Rect2(-reach, -reach, reach * 2.0, reach * 2.0), Color.WHITE)
		return
	var flick := 0.5 + 0.5 * sin(t * 6.0)
	ZoneArt.glow(self, Vector2.ZERO, radius * 1.05, color, (0.16 + 0.04 * flick) * a)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color, 0.4 * a), 1.5, true)
