extends "res://scripts/run/weapons/weapon.gd"
## Arcane Bolt: fires a small volley at the nearest enemy.
## Traits: homing/split, ricochet/burst, stream/greater, frost/echo, storm/overcharge.

const COLOR := Color("8fd3ff")
const SPEED := 520.0
const RANGE := 650.0

var stream_left := 0
var stream_t := 0.0
var stream_mult := 1.0
var echo_t := -1.0
var volleys := 0


func _physics_process(delta: float) -> void:
	super(delta)
	if stream_left > 0:
		stream_t -= delta
		if stream_t <= 0.0:
			stream_t = 0.07
			stream_left -= 1
			var target = world.nearest_enemy(player.position, RANGE)
			if target != null:
				Sfx.play("zap", -1.0, 0.6)
				_bolt((target.position - player.position).normalized(), dmg() * stream_mult)
	if echo_t > 0.0:
		echo_t -= delta
		if echo_t <= 0.0:
			_volley(0.6)


func fire() -> bool:
	if world.nearest_enemy(player.position, RANGE) == null:
		return false
	Sfx.play("zap")
	_volley(1.0)
	if has("echo"):
		echo_t = 0.3
	volleys += 1
	if has("storm") and volleys % 4 == 0:
		for i in 16:
			_bolt(Vector2.from_angle(TAU * i / 16.0), dmg())
	return true


func _volley(mult: float) -> void:
	var target = world.nearest_enemy(player.position, RANGE)
	if target == null:
		return
	var n := count()
	var dir: Vector2 = (target.position - player.position).normalized()
	if has("greater"):
		var p = _bolt(dir, dmg() * n * 1.3 * mult)
		p.pierce = 9999
		p.radius *= 2.6
		p.velocity *= 0.6
		p.set_life(p.max_life * 1.6)
		return
	if has("stream"):
		stream_left = n + 2
		stream_t = 0.0
		stream_mult = mult
		return
	for i in n:
		_bolt(dir.rotated((i - (n - 1) / 2.0) * 0.12), dmg() * mult)


func _bolt(dir: Vector2, damage: float):
	var p = spawn_projectile(player.position, dir * SPEED, damage, int(stats["pierce"]), 1.6, 7.0 * area(), COLOR, 0)
	if has("homing"):
		p.homing = 5.0
		p.set_life(2.4)
	if has("ricochet"):
		p.bounces = 2
	return p


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("overcharge") and randf() < 0.25:
		amount *= 3.0
		world.spawn_effect("ring", e.position, Color.WHITE, 18.0, 0.2)
	e.take_damage(amount, kb)
	if has("frost"):
		e.apply_slow(0.4, 2.0)


func on_projectile_hit(p, _e) -> void:
	if has("split") and not p.tags.has("child") and not p.tags.has("split"):
		p.tags["split"] = true
		for s in [-0.6, 0.6]:
			var c = _bolt(p.velocity.normalized().rotated(s), p.damage * 0.5)
			c.position = p.position
			c.radius = p.radius * 0.7
			c.pierce = 1
			c.bounces = 0
			c.hit = p.hit.duplicate()
			c.tags["child"] = true


func on_projectile_expire(p) -> void:
	if has("burst"):
		var r := 55.0 * area()
		world.spawn_effect("ring", p.position, COLOR, r, 0.25)
		aoe(p.position, r, p.damage * 0.6, 120.0)
