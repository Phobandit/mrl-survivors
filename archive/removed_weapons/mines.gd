extends "res://scripts/run/weapons/weapon.gd"
## Thorn Mines: lays mines that arm after a moment and explode when an enemy steps close.
## Traits: cluster/seeker, frost/thorns, big/field, chain/bramble, mega/rearm.

const COLOR := Color("c9a35a")
const MAX_MINES := 40
const ARM_TIME := 0.4
const LIFETIME := 12.0

var mines: Array = []    # {pos, arm, life, mega, rearm}
var bomblets: Array = [] # delayed cluster explosions: [time_left, pos, radius, damage]
var laid := 0
var clock := 0.0


func _ready() -> void:
	z_as_relative = false
	z_index = 0  # on the ground, under enemies


func _radius() -> float:
	return float(stats["radius"]) * area() * (1.5 if has("big") else 1.0)


func _trigger_radius() -> float:
	return 26.0 * area() * (1.5 if has("big") else 1.0)


func dmg() -> float:
	return super() * (1.5 if has("big") else 1.0)


func cooldown() -> float:
	return super() * (1.3 if has("big") else 1.0)


func fire() -> bool:
	var n := count() + (2 if has("field") else 0)
	Sfx.play("mine_drop")
	for i in n:
		var pos: Vector2
		if has("field"):
			pos = player.position + Vector2.from_angle(TAU * i / n + randf() * 0.3) * 140.0 * sqrt(area())
		else:
			pos = player.position + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 30.0 + 12.0 * n)
		laid += 1
		if mines.size() >= MAX_MINES:
			mines.pop_front()
		mines.append({"pos": pos, "arm": ARM_TIME, "life": LIFETIME, "mega": has("mega") and laid % 8 == 0, "rearm": has("rearm")})
	return true


func _physics_process(delta: float) -> void:
	super(delta)
	clock += delta
	var to_explode: Array = []
	for m in mines:
		m["life"] -= delta
		m["arm"] -= delta
		if m["arm"] > 0.0:
			continue
		if has("seeker"):
			var t = world.nearest_enemy(m["pos"], 160.0, false)  # mines only go off for enemies
			if t != null:
				m["pos"] = m["pos"].move_toward(t.position, 60.0 * delta)
		var tr := _trigger_radius()
		for e in world.query_enemies(m["pos"], tr):
			if not e.dead and not e.is_prop and e.position.distance_to(m["pos"]) <= tr + e.radius:
				to_explode.append(m)
				break
	for m in to_explode:
		if m in mines and m["arm"] <= 0.0:
			_explode(m)
	mines = mines.filter(func(m): return m["life"] > 0.0)

	for i in range(bomblets.size() - 1, -1, -1):
		bomblets[i][0] -= delta
		if bomblets[i][0] <= 0.0:
			var b: Array = bomblets[i]
			bomblets.remove_at(i)
			world.spawn_effect("ring", b[1], COLOR, b[2], 0.2)
			aoe(b[1], b[2], b[3], 100.0)
	queue_redraw()


func _explode(m: Dictionary) -> void:
	var mega: bool = m["mega"]
	var r := _radius() * (3.0 if mega else 1.0)
	var d := dmg() * (4.0 if mega else 1.0)
	var pos: Vector2 = m["pos"]
	if m["rearm"]:
		m["rearm"] = false
		m["arm"] = 1.0
	else:
		mines.erase(m)
	Sfx.play("explode_small", -1.0, 1.6 if mega else 1.0)
	world.spawn_effect("ring", pos, Color.WHITE if mega else COLOR, r, 0.35 if mega else 0.25)
	aoe(pos, r, d, 200.0)
	if has("cluster"):
		for i in 3:
			bomblets.append([0.25 + i * 0.05, pos + Vector2.from_angle(randf() * TAU) * r * randf_range(0.5, 1.0), r * 0.5, d * 0.4])
	if has("thorns"):
		for i in 8:
			spawn_projectile(pos, Vector2.from_angle(TAU * i / 8.0) * 420.0, d * 0.4, 2, 0.45, 5.0 * area(), Color("a8d46a"), 1)
	if has("bramble"):
		spawn_zone(pos, r * 0.8, d * 0.15, 0.5, 2.5, Color("7a9a4a"))
	if has("chain"):
		for other in mines.duplicate():
			if other["arm"] <= 0.0 and other["pos"].distance_to(pos) <= r:
				_explode(other)


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	e.take_damage(amount, kb)
	if has("frost"):
		e.apply_slow(0.5, 2.0)


func _draw() -> void:
	var blink := 0.5 + 0.5 * sin(clock * 8.0)
	for m in mines:
		var local: Vector2 = m["pos"] - player.position
		var armed: bool = m["arm"] <= 0.0
		var mega: bool = m["mega"]
		var r := 7.0 * (1.5 if has("big") else 1.0) * (1.6 if mega else 1.0)
		var body := Color("ff6b4a") if mega else COLOR
		var spikes := PackedVector2Array()
		for i in 12:
			spikes.append(local + Vector2.from_angle(TAU * i / 12.0) * (r * (1.6 if i % 2 == 0 else 1.0)))
		draw_colored_polygon(spikes, Color(body.darkened(0.3), 1.0 if armed else 0.5))
		draw_circle(local, r, Color(body, 1.0 if armed else 0.5))
		if armed:
			draw_circle(local, r * 0.35, Color(1.0, 0.3, 0.2, 0.4 + 0.6 * blink))
