extends "res://scripts/run/weapons/weapon.gd"
## Foxfire Pistol (Vixen Voss): very fast, rapid single shots at the nearest enemy.
## Built around speed and fire rate. Traits: piercing/quickdraw/magnum, hot/ricochet/shock,
## akimbo/fan/triple, adrenaline/bounty/steady, overdrive/foxfire/lucky.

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
const FAN_SHOTS := 10
var fan_t := 3.0
var fan_left := 0
var fan_tick := 0.0
# Event traits
const TRICK_COLOR := Color("ffd36b")
var bullets := 0          # every bullet fired (Hollow Points)
var hair_stacks := 0      # Hair Trigger: shots fired without a 1s pause
var hair_idle := 0.0
var volley_mult := 1.0
var kata_t := 0.0         # Kill Streak: double fire rate while > 0
var streak := 0           # Kill Streak: kills toward the next ring
const SHOCK_COLOR := Color("9fe0ff")
var hits := 0             # Shock Rounds: hits toward the next arc
var shocking := false     # an arc is resolving (its hits don't count)
var steady_t := 0.0       # Steady Hand: seconds since you were last hit


## Fire rate multiplier from traits: 1.0 = normal, 2.0 = twice as fast.
func fire_rate() -> float:
	var rate := (1.0 + adrenaline) * (0.8 if has("magnum") else 1.0)
	if overdrive_left > 0.0:
		rate *= 3.0
	if kata_t > 0.0:
		rate *= 2.0
	return rate


func interval() -> float:
	return super() / fire_rate()


func dmg() -> float:
	var d := super() * (1.6 if has("magnum") else 1.0)
	if has("steady"):
		d *= 1.0 + minf(0.5, 0.05 * floorf(steady_t))
	return d


func on_player_hurt() -> void:
	steady_t = 0.0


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
	if has("lucky") and shots % 7 == 0:
		var off := randf() * TAU
		for i in 14:
			var b = _bullet(Vector2.from_angle(off + TAU * i / 14.0), dmg())
			b.bounces = maxi(b.bounces, 1)
			b.color = CHARGED_COLOR
	if has("foxfire") and shots % 4 == 0:
		var dir: Vector2 = (targets[0].position - player.position).normalized()
		var f = spawn_projectile(player.position, dir.rotated(randf_range(-0.6, 0.6)) * 380.0, dmg(), 1, 2.2, 9.0 * area(), FOX_COLOR, 2)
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
	if has("triple"):
		for a in [-0.12, 0.12]:
			_bullet(dir.rotated(a + (n - 1) / 2.0 * 0.07 * signf(a)), dmg() * 0.6)


func _bullet(dir: Vector2, damage: float):
	var p = spawn_projectile(player.position + dir * 14.0, dir * SPEED, damage * volley_mult, int(stats["pierce"]) + (2 if has("piercing") else 0), 0.8, 4.0 * area() * (1.3 if has("magnum") else 1.0), COLOR, 5)
	p.knockback = 160.0 if has("magnum") else 40.0
	if has("ricochet"):
		p.bounces = 2
	bullets += 1
	if has("ev_hollow") and bullets % 5 == 0:
		p.tags["hollow"] = true
		p.radius *= 1.3
		p.color = Color("ff9a5a")
	return p


## Kill Streak: every 20 kills, a ring of bullets and double fire rate for a moment.
func _kill_streak() -> void:
	kata_t = 3.0
	Sfx.play("gunshot", 0.0, 1.3)
	world.spawn_effect("text", player.position + Vector2(0, -40), COLOR, 0.0, 0.8, "Kill Streak!", 15)
	var off := randf() * TAU
	for i in 16:
		_bullet(Vector2.from_angle(off + TAU * i / 16.0), dmg())
	cd_timer = minf(cd_timer, 0.05)


func on_projectile_hit(p, e) -> void:
	if has("piercing") and not p.tags.has("fox"):  # each enemy passed through makes it hit harder
		p.damage *= 1.2
	if p.tags.has("hollow"):  # Hollow Points: the round bursts inside the target
		var r := 40.0 * area()
		world.spawn_effect("ring", e.position, Color("ff9a5a"), r, 0.2)
		for o in world.query_enemies(e.position, r):
			if not o.dead and o != e and o.position.distance_to(e.position) <= r + o.radius:
				deal_area(o, p.damage * 0.6)
		if not e.dead:
			deal(e, p.damage * 0.6)


func _tick(delta: float) -> void:
	kata_t = maxf(0.0, kata_t - delta)
	steady_t += delta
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
			fan_left = FAN_SHOTS
		if fan_left > 0:
			fan_tick -= delta
			if fan_tick <= 0.0:
				fan_tick = 0.05
				var targets := enemies_near(player.position, RANGE)
				if targets.is_empty():
					fan_left = 0
				else:
					# each shot of the fan goes to the next enemy in line
					var target = targets[(FAN_SHOTS - fan_left) % targets.size()]
					fan_left -= 1
					Sfx.play("gunshot", -1.0, 0.7)
					_bullet((target.position - player.position).normalized().rotated(randf_range(-0.05, 0.05)), dmg())


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("bounty") and is_big(e):
		amount *= 1.5
	e.take_damage(amount, kb)
	if has("hot") and dot_roll("hot"):
		afflict(e, amount * 0.5 / 2.0, 2.0, "hot")
		spread_dot(e, Color("ff7a2e"))
	if has("shock") and not shocking and not e.is_prop:
		hits += 1
		if hits >= 5:
			hits = 0
			_shock(e, amount * 0.6)
	if has("ev_streak") and e.dead and not e.is_prop:
		streak += 1
		if streak >= 20:
			streak = 0
			_kill_streak()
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


## Shock Rounds: lightning arcs from the enemy that was hit to up to 3 others nearby.
func _shock(from_e, damage: float) -> void:
	shocking = true
	var pos: Vector2 = from_e.position
	var arcs := 0
	for o in enemies_near(pos, 180.0, false):
		if arcs >= 3:
			break
		if o == from_e:
			continue
		arcs += 1
		var fx = world.spawn_effect("arc", pos, SHOCK_COLOR, 0.0, 0.18)
		fx.target = o.position - pos
		deal(o, damage)
	shocking = false


func on_projectile_tick(p, _delta: float) -> void:
	p.queue_redraw()  # foxfire flickers


func on_projectile_expire(p) -> void:
	if p.tags.has("fox"):
		var r := 85.0 * area()
		Sfx.play("explode_small", -3.0, 1.3)
		world.spawn_effect("ring", p.position, FOX_COLOR, r, 0.3)
		for e in world.query_enemies(p.position, r):
			if not e.dead and e.position.distance_to(p.position) <= r + e.radius:
				deal_area(e, dmg() * 2.0)
				if dot_roll("foxfire"):
					afflict(e, dmg() * 0.5, 2.0, "foxfire")
