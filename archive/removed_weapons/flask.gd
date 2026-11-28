extends "res://scripts/run/weapons/weapon.gd"
## Plague Flask: lobs flasks at enemies; they shatter into poison pools that tick damage.
## "damage" is per tick (every 0.5s). Traits: corrode/splash, tar/volatile, great/quick,
## contagion/miasma, plague/rain.

const COLOR := Color("7ddc5a")
const THROW_RANGE := 420.0
const THROW_SPEED := 420.0
const MAX_POOLS := 40
const RAIN_EVERY := 6.0

var pools: Array = []
var stacks := {}  # Plague: enemy id -> [stacks, last hit clock]
var clock := 0.0
var rain_t := RAIN_EVERY


func _pool_radius() -> float:
	return float(stats["radius"]) * area() * (1.6 if has("great") else 1.0) * (0.75 if has("quick") else 1.0)


func _pool_duration() -> float:
	return float(stats["duration"]) * (1.5 if has("great") else 1.0)


func cooldown() -> float:
	return super() * (0.6 if has("quick") else 1.0)


func fire() -> bool:
	var targets := enemies_near(player.position, THROW_RANGE, false)
	if targets.is_empty():  # nothing hostile around: lob at containers instead
		targets = enemies_near(player.position, THROW_RANGE)
	if targets.is_empty():
		return false
	targets.shuffle()
	for i in mini(count(), targets.size()):
		_throw(targets[i].position)
	return true


func _throw(to: Vector2) -> void:
	var from: Vector2 = player.position
	var dist := from.distance_to(to)
	var p = spawn_projectile(from, (to - from).normalized() * THROW_SPEED, 0.0, 1, 1.0, 6.0, COLOR, 3)
	p.collides = false
	p.set_life(maxf(0.08, dist / p.velocity.length()))  # land on target at any projectile speed
	Sfx.play("throw")


func on_projectile_expire(p) -> void:
	_shatter(p.position)


func _shatter(pos: Vector2) -> void:
	Sfx.play("splash")
	var r := _pool_radius()
	if has("volatile"):
		world.spawn_effect("ring", pos, COLOR, r, 0.25)
		aoe(pos, r, dmg() * 3.0)
	if has("splash"):
		for i in 3:
			_pool(pos + Vector2.from_angle(TAU * i / 3.0 + randf()) * r * 0.8, r * 0.6, _pool_duration())
	else:
		_pool(pos, r, _pool_duration())


func _pool(pos: Vector2, r: float, duration: float) -> void:
	pools = pools.filter(func(z): return is_instance_valid(z))
	if pools.size() >= MAX_POOLS:
		return
	var z = spawn_zone(pos, r, dmg(), 0.5, duration, COLOR)
	if has("miasma"):
		z.drift = 35.0
	pools.append(z)


func _physics_process(delta: float) -> void:
	super(delta)
	clock += delta
	if has("rain"):
		rain_t -= delta
		if rain_t <= 0.0:
			rain_t = RAIN_EVERY
			for i in 10:
				_throw(player.position + Vector2.from_angle(randf() * TAU) * randf_range(60.0, 260.0))
	if stacks.size() > 800:
		stacks.clear()


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("plague"):
		var key: int = e.get_instance_id()
		var st: Array = stacks.get(key, [0, -10.0])
		if clock - float(st[1]) > 1.0:
			st[0] = 0
		st[0] = mini(int(st[0]) + 1, 11)
		st[1] = clock
		stacks[key] = st
		amount *= 1.0 + 0.2 * (int(st[0]) - 1)
	e.take_damage(amount, kb)
	if has("corrode"):
		e.apply_vuln(0.25, 1.0)
	if has("tar"):
		e.apply_slow(0.4, 0.6)
	if has("contagion") and e.dead:
		_pool(e.position, _pool_radius() * 0.5, 1.5)
