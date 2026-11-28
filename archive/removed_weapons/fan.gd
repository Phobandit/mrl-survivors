extends "res://scripts/run/weapons/weapon.gd"
## Shard Fan: short-range spread of piercing shards in the facing direction.
## Traits: boomerang/wide, shatter/bleed, twin/focus, razor/traps, storm/execute.

const COLOR := Color("b6ff9c")
const BASE_SPREAD := 0.9  # total arc in radians
const SPEED := 600.0

var throws := 0


func fire() -> bool:
	var dir: Vector2 = player.facing
	Sfx.play("whoosh")
	_fan(dir)
	if has("twin"):
		_fan(-dir)
	throws += 1
	if has("storm") and throws % 3 == 0:
		for i in 16:
			_shard(Vector2.from_angle(TAU * i / 16.0), dmg())
	return true


func _fan(dir: Vector2) -> void:
	var n := count() + (2 if has("wide") else 0)
	var spread := BASE_SPREAD
	if has("wide"):
		spread = 2.8
	if has("focus"):
		spread = 0.25
	var damage := dmg() * (1.5 if has("focus") else 1.0)
	for i in n:
		var t := 0.5 if n == 1 else float(i) / (n - 1)
		_shard(dir.rotated((t - 0.5) * spread), damage)


func _shard(dir: Vector2, damage: float):
	var speed := SPEED * (1.6 if has("razor") else 1.0)
	var life := 0.45 * sqrt(area()) * (1.25 if has("razor") else 1.0)
	var pierce := int(stats["pierce"]) + (2 if has("focus") else 0) + (2 if has("boomerang") else 0)
	if has("boomerang"):
		life *= 2.0
	var p = spawn_projectile(player.position, dir * speed, damage, pierce, life, 6.0 * area(), COLOR, 1)
	p.returning = has("boomerang")
	if has("traps"):
		p.linger = 2.5
	return p


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("execute"):
		if e.is_boss:
			amount *= 1.5
		elif e.hp - amount < e.max_hp * 0.2:
			amount = e.hp + 1.0
	e.take_damage(amount, kb)
	if has("bleed"):
		e.apply_dot(amount * 0.6 / 3.0, 3.0)


func on_projectile_expire(p) -> void:
	if has("shatter") and not p.tags.has("child"):
		for i in 3:
			var f = spawn_projectile(p.position, Vector2.from_angle(randf() * TAU) * 450.0, p.damage * 0.4, 1, 0.3, p.radius * 0.6, COLOR, 1)
			f.tags["child"] = true
