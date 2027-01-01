extends "res://scripts/run/weapons/weapon.gd"
## Foxfire Pistol (Vixen Voss): very fast, rapid single shots at the nearest enemy.
## Built around speed and fire rate. Traits: piercing/quickdraw/magnum, hot/ricochet/flashpoint,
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
var hair_stacks := 0      # Hair Trigger: shots fired without a 1s pause
var hair_idle := 0.0
var volley_mult := 1.0
var kata_t := 0.0         # Kill Streak: double fire rate while > 0
var steady_t := 0.0       # Steady Hand: seconds since you were last hit
var free_next := false    # Vixen's Gambit: the last shot was a fox shot, so the next comes at once
var fox_shots := 0        # fox shots fired this run (tests)
var dash_shots := 0       # Foxfire Dash: shots left that hit harder after a dodge
var kindle_cd := 0.0      # Kindling: wait before the next spirit
var kindle_spirits := 0   # spirits released this run (tests)
var tail_bursts := 0      # Nine Tails: bursts released this run (tests)
var high_noon := false    # High Noon (weapon paths): the next shot is a charged round


## Fire rate multiplier from traits: 1.0 = normal, 2.0 = twice as fast.
func fire_rate() -> float:
	var rate := (1.0 + adrenaline) * (0.8 if has("magnum") else 1.0)
	if overdrive_left > 0.0:
		rate *= 3.0
	if kata_t > 0.0:
		rate *= 2.0
	return rate


func interval() -> float:
	if free_next:
		return GameData.FOX_SHOT_FREE_WAIT  # (fire() clears it when the next shot goes out)
	return super() / fire_rate()


func dmg() -> float:
	var d := super() * (1.6 if has("magnum") else 1.0)
	if dash_shots > 0:
		d *= GameData.DASH_BOOST_DAMAGE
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
	free_next = false
	if has("ev_hair"):  # keep firing and every shot hits harder
		hair_stacks = mini(hair_stacks + 1, 15)
		hair_idle = 0.0
		volley_mult = 1.0 + 0.06 * hair_stacks
	_volley(targets[0])
	volley_mult = 1.0
	if has("vx_tails") and shots % GameData.TAILS_EVERY == 0:
		_nine_tails(targets[0])
	if dash_shots > 0:
		dash_shots -= 1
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
	if (has("quickdraw") and shots % 6 == 0) or high_noon:
		high_noon = false
		var c = _bullet(dir, dmg() * 3.0)
		c.pierce = 9999
		c.radius *= 1.8
		c.color = CHARGED_COLOR
		return
	var fox := has("vx_gambit") and randf() < GameData.FOX_SHOT_CHANCE  # Vixen's Gambit
	if fox:
		free_next = true
		fox_shots += 1
	var n := count()
	for i in n:
		var b = _bullet(dir.rotated((i - (n - 1) / 2.0) * 0.07), dmg() * (GameData.FOX_SHOT_DAMAGE if fox else 1.0))
		if fox:
			b.pierce = 9999
			b.radius *= 1.4
			b.color = FOX_COLOR
			b.tags["fox_shot"] = true
	if has("triple"):
		for a in [-0.12, 0.12]:
			_bullet(dir.rotated(a + (n - 1) / 2.0 * 0.07 * signf(a)), dmg() * 0.6)


func _bullet(dir: Vector2, damage: float):
	var p = spawn_projectile(player.position + dir * 14.0, dir * SPEED, damage * volley_mult, int(stats["pierce"]) + (2 if has("piercing") or has("p_deadeye") else 0), 0.8, 4.0 * area() * (1.3 if has("magnum") else 1.0), COLOR, 5)
	p.knockback = 160.0 if has("magnum") else 40.0
	if has("ricochet"):
		p.bounces = 2
	if has("ev_hollow") and every_n("hollow", 5):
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


## Foxfire Dash (hero trait): a trail of foxfire along the dash that burns whoever stands in it,
## and the next few shots hit harder.
func on_dodge(dir: Vector2) -> void:
	if not has("vx_dash"):
		return
	dash_shots = GameData.DASH_BOOST_SHOTS
	var dist := float(player.stats["dodge_dist"])
	for i in GameData.DASH_TRAIL_PIECES:
		var at: Vector2 = player.position + dir * dist * (float(i) + 0.5) / GameData.DASH_TRAIL_PIECES
		var z = spawn_zone(at, GameData.DASH_TRAIL_RADIUS * area(), 0.0, 0.5, GameData.DASH_TRAIL_TIME, FOX_COLOR)
		z.style = Zone.AnimeFx.FIRE
		z.on_tick = _trail_tick


func _trail_tick(z) -> void:
	for e in world.query_enemies(z.position, z.radius):
		if not e.dead and not e.is_prop and e.position.distance_to(z.position) <= z.radius + e.radius:
			afflict(e, dmg() * GameData.DASH_BURN_DPS, GameData.DASH_BURN_TIME, "vx_dash")


## Kindling (hero trait): a burning enemy died, so a foxfire spirit flies to the nearest other enemy
## and sets it ablaze.
func _kindle(from) -> void:
	var next = null
	var best := GameData.KINDLE_RANGE * GameData.KINDLE_RANGE
	for o in world.query_enemies(from.position, GameData.KINDLE_RANGE):
		if o == from or o.dead or o.is_prop:
			continue
		var d: float = o.position.distance_squared_to(from.position)
		if d < best:
			best = d
			next = o
	if next == null:
		return
	kindle_cd = GameData.KINDLE_COOLDOWN
	kindle_spirits += 1
	var dir: Vector2 = (next.position - from.position).normalized()
	var p = spawn_projectile(from.position, dir * 520.0, dmg() * GameData.KINDLE_DAMAGE, 1, 1.0, 7.0 * area(), FOX_COLOR, 2)
	p.homing = 9.0
	p.tags["kindle"] = true
	p.tags["tick"] = true
	world.spawn_effect("ring", from.position, FOX_COLOR, 36.0, 0.25)


## Nine Tails (hero trait): fans out foxfire spirits around the shot's line. They home in and burn.
func _nine_tails(target) -> void:
	tail_bursts += 1
	var base: Vector2 = (target.position - player.position).normalized()
	for i in GameData.TAILS_SPIRITS:
		var a := (i - (GameData.TAILS_SPIRITS - 1) / 2.0) * 0.9 + randf_range(-0.15, 0.15)
		var p = spawn_projectile(player.position, base.rotated(a) * 420.0, dmg() * GameData.TAILS_DAMAGE, 1, 1.6, 7.0 * area(), FOX_COLOR, 2)
		p.homing = 8.0
		p.tags["tails"] = true
		p.tags["tick"] = true
	world.spawn_effect("ring", player.position, FOX_COLOR, 40.0, 0.25)


func on_projectile_hit(p, e) -> void:
	if p.tags.has("kindle") and not e.dead:
		afflict(e, dmg() * GameData.KINDLE_BURN_DPS, GameData.KINDLE_BURN_TIME, "vx_kindle")
	if p.tags.has("tails") and not e.dead:
		afflict(e, dmg() * GameData.TAILS_BURN_DPS, GameData.TAILS_BURN_TIME, "vx_tails")
	if has("piercing") and not p.tags.has("fox") and not p.tags.has("fox_shot"):  # each enemy passed through makes it hit harder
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
	kindle_cd = maxf(0.0, kindle_cd - delta)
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
	if has("adrenaline") and e.dead:
		adrenaline = minf(0.45, adrenaline + 0.03)
		adrenaline_t = 4.0


## Kill trigger (see Weapon.trigger): Kill Streak counts kills, Trick Shot fires a free bullet onward.
## Any kill this pistol caused counts, burn ticks included.
func _on_kill(e, _amount) -> void:
	if e.is_prop:
		return
	if has("vx_kindle") and e.dots.has("burn") and kindle_cd <= 0.0:
		_kindle(e)
	if has("ev_streak") and every_n("streak", 20):
		_kill_streak()
	if has("ev_trick"):
		var next = world.nearest_enemy(e.position, 450.0, false)
		if next != null:
			var dir: Vector2 = (next.position - e.position).normalized()
			var p = spawn_projectile(e.position, dir * SPEED, dmg() * 1.2, 1, 0.6, 4.0 * area(), TRICK_COLOR, 5)
			p.knockback = 40.0
			world.spawn_effect("ring", e.position, TRICK_COLOR, 12.0, 0.15)


## Flashpoint: +15% critical chance, and a crit sets the target ablaze (Burn is this pistol's
## effect). The weapon's own burn tick never crits, so this can't loop.
func crit_chance_bonus() -> float:
	return 0.15 if has("flashpoint") else 0.0


func _on_crit(e, amount: float) -> void:
	super(e, amount)  # Searing Rounds (ring unique)
	if has("p_highnoon") and e.dead and not e.is_prop:
		high_noon = true
	if has("flashpoint") and not e.is_prop and not e.dead:
		afflict(e, amount / 3.0, 3.0, "flashpoint")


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
