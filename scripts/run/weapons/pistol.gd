extends "res://scripts/run/weapons/weapon.gd"
## Foxfire Pistol (Vixen Voss): very fast, rapid single shots at the nearest enemy.
## Built around speed and fire rate. Traits: run_gun/quickdraw, hot/ricochet, akimbo/fan,
## adrenaline/velocity, overdrive/foxfire.

const COLOR := Color("ff5fa8")
const CHARGED_COLOR := Color("ffd36b")
const FOX_COLOR := Color("b98cf0")
const SPEED := 900.0
const RANGE := 700.0

var shots := 0
var adrenaline := 0.0     # bonus fire rate from recent kills (0..0.45)
var adrenaline_t := 0.0
var overdrive_t := 10.0   # time until the next Overdrive
var overdrive_left := 0.0
var fan_t := 3.0
var fan_left := 0
var fan_tick := 0.0
# Event traits
const TRICK_COLOR := Color("ffd36b")
var bullets := 0          # every bullet fired (Hollow Points)
var hair_stacks := 0      # Hair Trigger: shots fired without a 1s pause
var hair_idle := 0.0
var volley_mult := 1.0
var kata_t := 0.0         # Gun Kata: double fire rate while > 0


## Fire rate multiplier from traits: 1.0 = normal, 2.0 = twice as fast.
func fire_rate() -> float:
	var rate := 1.0
	if has("run_gun") and player.moving:
		rate *= 1.35
	rate *= 1.0 + adrenaline
	if overdrive_left > 0.0:
		rate *= 3.0
	if kata_t > 0.0:
		rate *= 2.0
	return rate


func cooldown() -> float:
	return super() / fire_rate()


func fire() -> bool:
	var targets := enemies_near(player.position, RANGE)
	if targets.is_empty():
		return false
	Sfx.play("gunshot")
	shots += 1
	if has("ev_hair"):  # keep firing and every shot hits harder
		hair_stacks = mini(hair_stacks + 1, 15)
		hair_idle = 0.0
		volley_mult = 1.0 + 0.06 * hair_stacks
	_volley(targets[0])
	volley_mult = 1.0
	if has("akimbo") and targets.size() > 1:
		_volley(targets[1])
	if has("foxfire") and shots % 5 == 0:
		var dir: Vector2 = (targets[0].position - player.position).normalized()
		var f = spawn_projectile(player.position, dir.rotated(randf_range(-0.6, 0.6)) * 380.0, dmg(), 1, 2.2, 8.0 * area(), FOX_COLOR, 2)
		f.homing = 7.0
		f.tags["fox"] = true
		f.tags["tick"] = true
	return true


func _volley(target) -> void:
	var dir: Vector2 = (target.position - player.position).normalized()
	if has("quickdraw") and shots % 6 == 0:
		var c = _bullet(dir, dmg() * 3.0)
		c.pierce = 9999
		c.radius *= 1.8
		c.color = CHARGED_COLOR
		return
	var n := count()
	for i in n:
		_bullet(dir.rotated((i - (n - 1) / 2.0) * 0.07), dmg())


func _bullet(dir: Vector2, damage: float):
	var fast := has("velocity")
	var p = spawn_projectile(player.position + dir * 14.0, dir * SPEED * (1.5 if fast else 1.0), damage * volley_mult * (1.4 if fast else 1.0), int(stats["pierce"]), 0.8, 4.0 * area(), COLOR, 5)
	p.knockback = 40.0
	if has("ricochet"):
		p.bounces = 1
	bullets += 1
	if has("ev_hollow") and bullets % 5 == 0:
		p.tags["hollow"] = true
		p.radius *= 1.3
		p.color = Color("ff9a5a")
	return p


## Gun Kata: a ring of bullets as you dodge, then double fire rate for a moment.
func on_dodge(_dir: Vector2) -> void:
	if not has("ev_kata"):
		return
	kata_t = 2.5
	Sfx.play("gunshot", 0.0, 1.3)
	for i in 16:
		_bullet(Vector2.from_angle(TAU * i / 16.0), dmg())
	cd_timer = minf(cd_timer, 0.05)


func on_projectile_hit(p, e) -> void:
	if p.tags.has("hollow"):  # Hollow Points: the round bursts inside the target
		var r := 40.0 * area()
		world.spawn_effect("ring", e.position, Color("ff9a5a"), r, 0.2)
		for o in world.query_enemies(e.position, r):
			if not o.dead and o != e and o.position.distance_to(e.position) <= r + o.radius:
				deal(o, p.damage * 0.6)
		if not e.dead:
			deal(e, p.damage * 0.6)


func _physics_process(delta: float) -> void:
	super(delta)
	kata_t = maxf(0.0, kata_t - delta)
	if hair_stacks > 0:
		hair_idle += delta
		if hair_idle >= 1.0:
			hair_stacks = 0
	if adrenaline > 0.0:
		adrenaline_t -= delta
		if adrenaline_t <= 0.0:
			adrenaline = 0.0
	if has("overdrive"):
		overdrive_left = maxf(0.0, overdrive_left - delta)
		overdrive_t -= delta
		if overdrive_t <= 0.0:
			overdrive_t = 10.0
			overdrive_left = 4.0
			world.spawn_effect("ring", player.position, COLOR, 60.0, 0.35)
			world.spawn_effect("text", player.position + Vector2(0, -40), COLOR, 0.0, 1.0, "Overdrive!", 16)
	if has("fan"):
		fan_t -= delta
		if fan_t <= 0.0:
			fan_t = 3.0
			fan_left = 8
		if fan_left > 0:
			fan_tick -= delta
			if fan_tick <= 0.0:
				fan_tick = 0.05
				var target = world.nearest_enemy(player.position, RANGE)
				if target == null:
					fan_left = 0
				else:
					fan_left -= 1
					Sfx.play("gunshot", -1.0, 0.7)
					_bullet((target.position - player.position).normalized().rotated(randf_range(-0.22, 0.22)), dmg())


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	e.take_damage(amount, kb)
	if has("hot"):
		e.apply_dot(amount * 0.5 / 2.0, 2.0)
	if has("adrenaline") and e.dead:
		adrenaline = minf(0.45, adrenaline + 0.03)
		adrenaline_t = 4.0
	if has("ev_trick") and e.dead and not e.is_prop:  # Trick Shot: the kill fires a free bullet onward
		var next = world.nearest_enemy(e.position, 450.0, false)
		if next != null:
			var dir: Vector2 = (next.position - e.position).normalized()
			var p = spawn_projectile(e.position, dir * SPEED, dmg() * 1.2, 1, 0.6, 4.0 * area(), TRICK_COLOR, 5)
			p.knockback = 40.0
			world.spawn_effect("ring", e.position, TRICK_COLOR, 12.0, 0.15)


func on_projectile_tick(p, _delta: float) -> void:
	p.queue_redraw()  # foxfire flickers


func on_projectile_expire(p) -> void:
	if p.tags.has("fox"):
		var r := 50.0 * area()
		world.spawn_effect("ring", p.position, FOX_COLOR, r, 0.3)
		for e in world.query_enemies(p.position, r):
			if not e.dead and e.position.distance_to(p.position) <= r + e.radius:
				deal(e, dmg() * 1.5)
				e.apply_dot(dmg() * 0.4, 2.0)
