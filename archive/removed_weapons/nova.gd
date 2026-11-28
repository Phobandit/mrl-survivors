extends "res://scripts/run/weapons/weapon.gd"
## Sun Nova: periodic burst around the player that damages and knocks back.
## Traits: double/aura, flare/repulse, sunspot/heal, corona/overheat, supernova/radiance.

const COLOR := Color("ffe07a")

var pulses := 0
var second_t := -1.0
var aura_t := 0.5


func _radius() -> float:
	return float(stats["radius"]) * area() * (1.4 if has("corona") else 1.0)


func dmg() -> float:
	return super() * (1.8 if has("overheat") else 1.0)


func cooldown() -> float:
	return super() * (1.25 if has("overheat") else 1.0)


func fire() -> bool:
	pulses += 1
	var is_super := has("supernova") and pulses % 4 == 0
	_pulse(4.0 if is_super else 1.0, 2.0 if is_super else 1.0)
	if has("double"):
		second_t = 0.35
	if has("flare"):
		var offset := randf() * TAU
		for i in 8:
			spawn_projectile(player.position, Vector2.from_angle(offset + TAU * i / 8.0) * 420.0, dmg() * 0.7, 3, 0.8, 7.0 * area(), Color("ffb347"), 0)
	if has("sunspot"):
		spawn_zone(player.position, _radius() * 0.5, dmg() * 0.35, 0.5, 3.0, Color("ff9a3d"))
	return true


func _pulse(mult: float, radius_mult: float) -> void:
	var r := _radius() * radius_mult
	Sfx.play("nova", -1.0, 1.6 if mult > 1.0 else 1.0)
	world.spawn_effect("ring", player.position, Color.WHITE if mult > 1.0 else COLOR, r, 0.45 if mult > 1.0 else 0.35)
	var kb := 380.0 * (3.0 if has("repulse") else 1.0)
	var hits := 0
	for e in world.query_enemies(player.position, r):
		var diff: Vector2 = e.position - player.position
		if not e.dead and diff.length() <= r + e.radius:
			deal(e, dmg() * mult, diff.normalized() * kb)
			if has("repulse"):
				e.apply_slow(0.4, 1.5)
			hits += 1
	if has("heal") and hits > 0:
		player.heal(mini(hits, 8))


func _physics_process(delta: float) -> void:
	super(delta)
	if second_t > 0.0:
		second_t -= delta
		if second_t <= 0.0:
			_pulse(0.6, 1.0)
	if has("aura"):
		aura_t -= delta
		if aura_t <= 0.0:
			aura_t = 0.5
			aoe(player.position, _radius(), dmg() * 0.2)


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("radiance"):
		deal_with_death_burst(e, amount, kb, dmg() * 0.6, 70.0 * area(), COLOR)
	else:
		e.take_damage(amount, kb)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var r := _radius()
	var strength := 0.12 if has("aura") else 0.05
	draw_circle(Vector2.ZERO, r, Color(COLOR, strength))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(COLOR, 0.25), 1.5)
