extends "res://scripts/run/weapons/weapon.gd"
## Riot Shield: held toward the nearest enemy, it blocks enemy shots from the front and
## grants armor. Every cooldown it bashes a cone in front, dealing damage, knocking enemies
## back and stunning them. Traits: charge/wall/tower, spikes/reinforced/second_wind,
## concuss/shockwave/rebound, deflect/riot/intimidate, aegis/quake/phalanx.

const CreatureArt = preload("res://scripts/run/creature_art.gd")
const HELD := preload("res://assets/weapons/shield_c.png")
const COLOR := Color("8fb0d8")
const RIM := Color("e6f0ff")
const AIM_RANGE := 320.0
const BLOCK_REACH := 44.0     # shots this close to you on the shield's side are blocked
const BLOCK_ARC := 1.15        # half-width of the blocking arc (radians)
const BASH_ARC := 1.0          # half-width of the bash cone (radians)
const CHARGE_DIST := 90.0     # Shield Charge: extra bash reach (weapon traits never move the hero)

var aim := Vector2.RIGHT
var blocked := 0          # shots this shield has blocked this run
var bashes := 0
var bash_anim := 0.0
var spike_t := 0.0
var aegis_t := 12.0
# Event traits
const BATTERY_MAX := 25.0
const BATTERY_COLOR := Color("8ff7ff")
var battery := 0.0       # Kinetic Battery charge
var throw_t := 4.0       # Shield Throw
var retaliate_cd := 0.0  # Retaliation
const PHALANX_ORBIT := 74.0
const PHALANX_HIT := 22.0
var rebounds: Array = []  # Rebound: seconds until each pending pulse
var intimidate_t := 0.0
var phalanx_t := 9.0
var phalanx_left := 0.0
var phalanx_angle := 0.0


func interval() -> float:
	return super() * (1.15 if has("tower") else 1.0)


func _arc() -> float:
	return BASH_ARC * (1.4 if has("tower") else 1.0)


func trait_mods() -> Dictionary:
	var m := {"armor": 2.0}
	if has("reinforced"):
		m["armor"] = 6.0
		m["max_hp_pct"] = 0.15
	return m


func _stun_time() -> float:
	return float(stats["stun"]) * (2.0 if has("concuss") else 1.0) * (1.75 if has("ev_stunlock") else 1.0)


func _radius() -> float:
	return float(stats["radius"]) * area() * (1.3 if has("tower") else 1.0)


func fire() -> bool:
	var r := _radius()
	if enemies_near(player.position, r + 40.0 + (CHARGE_DIST if has("charge") else 0.0)).is_empty():
		return false
	bashes += 1
	if has("ev_battery") and battery >= BATTERY_MAX:  # Kinetic Battery discharge
		battery = 0.0
		world.spawn_effect("text", player.position + Vector2(0, -44), BATTERY_COLOR, 0.0, 0.8, "Discharge!", 16)
		world.spawn_effect("ring", player.position, BATTERY_COLOR, r * 2.5, 0.45)
		_bash(r * 2.5, TAU, dmg() * 3.0, 2.0, true)
	elif has("quake") and bashes % 3 == 0:
		_bash(r * 2.0, TAU, dmg() * 2.0, 1.5, true)
	else:
		if has("charge"):  # the bash surges forward without moving you: it reaches further
			r += CHARGE_DIST
		_bash(r, TAU if has("wall") else _arc() * 2.0, dmg() * (1.5 if has("charge") else 1.0), _stun_time(), false)
	if has("static"):
		rebounds.append(0.4)
	if has("shockwave"):
		for a in [-0.4, 0.0, 0.4]:
			var d := aim.rotated(a)
			var p = spawn_projectile(player.position + d * 20.0, d * 480.0, dmg() * 0.7, 9999, 0.6, 22.0 * area(), COLOR, 4)
			p.knockback = 260.0
	return true


func _bash(r: float, arc: float, damage: float, stun: float, quake: bool) -> void:
	Sfx.play("quake" if quake else "bash")
	bash_anim = 0.18
	if quake:
		world.spawn_effect("ring", player.position, COLOR, r, 0.4)
	else:
		world.spawn_slash(player.position, aim.angle(), r, arc, COLOR)
	var struck := 0
	for e in world.query_enemies(player.position, r):
		var diff: Vector2 = e.position - player.position
		if e.dead or diff.length() > r + e.radius:
			continue
		if arc < TAU and absf(wrapf(diff.angle() - aim.angle(), -PI, PI)) > arc / 2.0 + 0.2:
			continue
		var was_stunned: bool = e.is_stunned()
		world.spawn_hit(e.position, COLOR, 14.0)
		deal(e, damage * (3.0 if has("ev_stunlock") and was_stunned else 1.0), diff.normalized() * (520.0 if quake else 380.0))
		if not e.is_prop:
			struck += 1
		if has("ev_battery") and not e.is_prop:
			battery = minf(BATTERY_MAX, battery + 1.0)
		if not e.dead:
			_stun(e, stun)
			if has("coldsnap"):
				e.apply_weaken(0.3, 4.0)  # Dead Weight
			if has("ev_stunlock"):  # the stun spreads to whatever is pressed against it
				for o in world.query_enemies(e.position, e.radius + 40.0):
					if o != e and not o.dead and not o.is_prop and o.position.distance_to(e.position) <= e.radius + o.radius + 18.0:
						_stun(o, maxf(0.5, stun * 0.6))
	if has("second_wind") and struck > 0:
		player.heal(minf(3.0, 0.5 * struck))


## Dead Weight: weakened enemies take 25% more damage from the shield (the damage-taken pool).
func damage_taken_bonus(e) -> float:
	return 0.25 if has("coldsnap") and e.is_weakened() else 0.0


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("charge") and is_big(e):
		amount *= 2.0
	e.take_damage(amount, kb)


func _stun(e, t: float) -> void:
	e.apply_stun(t)
	if has("concuss"):
		e.apply_vuln(0.25, t, "concuss")
	if has("ev_stunlock"):
		e.apply_vuln(0.5, t, "stunlock")


func _tick(delta: float) -> void:
	# Turn the shield toward the nearest enemy (or the way you're moving).
	# Face enemies first (that's where shots come from); with none near, face a container to bash it.
	# Shield Charge turns toward elites and bosses first.
	var target = target_near(player.position, AIM_RANGE, false)
	if target == null:
		target = world.nearest_enemy(player.position, AIM_RANGE)
	var want: Vector2 = (target.position - player.position).normalized() if target != null else player.facing
	if want != Vector2.ZERO:
		aim = Vector2.from_angle(lerp_angle(aim.angle(), want.angle(), minf(1.0, 12.0 * delta)))
	bash_anim = maxf(0.0, bash_anim - delta)
	retaliate_cd = maxf(0.0, retaliate_cd - delta)
	_block()
	for i in range(rebounds.size() - 1, -1, -1):
		rebounds[i] -= delta
		if rebounds[i] <= 0.0:
			rebounds.remove_at(i)
			var r := _radius()
			world.spawn_effect("ring", player.position, RIM, r, 0.25)
			Sfx.play("bash", -4.0, 1.3)
			aoe(player.position, r, dmg() * 0.5, 220.0)
			if has("static"):  # Stun Pulse: the pulse stuns
				for e in world.query_enemies(player.position, r):
					if not e.dead and not e.is_prop and e.position.distance_to(player.position) <= r + e.radius:
						_stun(e, 0.6)
	if has("intimidate"):
		intimidate_t -= delta
		if intimidate_t <= 0.0:
			intimidate_t = 0.5
			var r := _radius()
			for e in world.query_enemies(player.position, r):
				if not e.dead and not e.is_prop and e.position.distance_to(player.position) <= r + e.radius:
					e.apply_weaken(0.3, 0.7)
	if has("phalanx"):
		phalanx_t -= delta
		if phalanx_t <= 0.0:
			phalanx_t = 9.0
			phalanx_left = 4.0
			Sfx.play("shield")
		if phalanx_left > 0.0:
			phalanx_left -= delta
			phalanx_angle += 3.5 * delta
			_phalanx()
	if has("ev_throw"):
		throw_t -= delta
		if throw_t <= 0.0:
			throw_t = 2.5
			Sfx.play("whoosh")
			var p = spawn_projectile(player.position + aim * 20.0, aim * 560.0, dmg() * 2.0, 9999, 1.1, 24.0 * area(), BATTERY_COLOR if has("ev_battery") else RIM, 4)
			p.returning = true
			p.knockback = 240.0
			p.rehit_interval = 0.4
			p.tags["throw"] = true
	if has("spikes"):
		spike_t -= delta
		if spike_t <= 0.0:
			spike_t = 0.5
			for e in world.query_enemies(player.position, player.radius + 40.0):
				var diff: Vector2 = e.position - player.position
				if not e.dead and not e.is_prop and diff.length() <= player.radius + e.radius + 8.0:
					deal(e, dmg() * 0.6, diff.normalized() * 300.0)
	if has("aegis"):
		aegis_t -= delta
		if aegis_t <= 0.0:
			aegis_t = 12.0
			var cap: float = player.max_hp * 0.5
			if player.shield < cap:
				player.shield = minf(player.shield + player.max_hp * 0.15, cap)
				Sfx.play("shield")
				world.spawn_effect("ring", player.position, Color("8fb8ff"), 40.0, 0.3)
	queue_redraw()


## Destroys enemy shots that reach the shield (from the front, or any side with Riot Wall).
## Shots reaching the shield's arc (every side with Riot Wall) are blocked with
## SHIELD_BLOCK_CHANCE, one roll per shot.
func _block() -> void:
	if world.enemy_bullets.is_empty():
		return
	for b in world.enemy_bullets.duplicate():
		var diff: Vector2 = b.position - player.position
		if diff.length() > player.radius + BLOCK_REACH + b.radius:
			continue
		if not has("wall") and absf(wrapf(diff.angle() - aim.angle(), -PI, PI)) > BLOCK_ARC * (1.4 if has("tower") else 1.0):
			continue
		# A chance, rolled once per shot (GameData.SHIELD_BLOCK_CHANCE); a missed roll lets it through.
		if not b.has_meta("shield_roll"):
			b.set_meta("shield_roll", randf() < GameData.SHIELD_BLOCK_CHANCE)
		if not bool(b.get_meta("shield_roll")):
			continue
		blocked += 1
		Sfx.play("block")
		world.spawn_effect("ring", b.position, RIM, 12.0, 0.18)
		if has("ev_battery"):
			battery = minf(BATTERY_MAX, battery + 2.0)
		_retaliate()
		if has("p_frostblock"):
			path_burst(player.position, 80.0, dmg() * 0.3, {"chill": [30.0, 0.0]}, "p_frostblock")
		if has("deflect"):
			var back: Vector2 = -b.velocity.normalized() if b.velocity != Vector2.ZERO else diff.normalized()
			var p = spawn_projectile(b.position, back * 600.0, dmg(), 2, 1.2, b.radius, RIM, 0)
			p.homing = 4.0
		b.destroy()


## Phalanx: three orbiting shields block shots and bash what they touch (each enemy at most
## every 0.5s).
func _phalanx() -> void:
	for k in 3:
		var at: Vector2 = player.position + Vector2.from_angle(phalanx_angle + TAU * k / 3.0) * PHALANX_ORBIT
		for b in world.enemy_bullets.duplicate():
			if b.position.distance_to(at) <= PHALANX_HIT + b.radius:
				world.spawn_effect("ring", b.position, RIM, 10.0, 0.15)
				b.destroy()
		for e in world.query_enemies(at, PHALANX_HIT + 30.0):
			if e.dead or e.position.distance_to(at) > PHALANX_HIT + e.radius:
				continue
			if world.time < float(e.get_meta("phalanx_next", 0.0)):
				continue
			e.set_meta("phalanx_next", world.time + 0.5)
			deal(e, dmg() * 0.8, (e.position - player.position).normalized() * 260.0)


func on_projectile_hit(p, e) -> void:
	if p.tags.has("throw") and not e.dead:
		_stun(e, 0.8)


func on_player_hurt() -> void:
	_retaliate()


## Retaliation: an instant bash all around you, at most once a second.
func _retaliate() -> void:
	if not has("ev_retaliate") or retaliate_cd > 0.0:
		return
	retaliate_cd = 1.0
	world.spawn_effect("ring", player.position, RIM, _radius(), 0.25)
	_bash(_radius(), TAU, dmg() * 1.5, _stun_time(), false)


## Test Lab: the shield stands upright at `at`; only its guard arc turns with the aim.
func _draw_shield(at: Vector2, alpha: float = 1.0) -> void:
	draw_texture(HELD, (at - HELD.get_size() / 2.0).round(), Color(1, 1, 1, alpha))


func _draw_anime() -> void:
	var push := 10.0 * sin(bash_anim / 0.18 * PI) if bash_anim > 0.0 else 0.0
	var d: float = player.radius + 22.0 + push
	draw_set_transform(player.hand(), 0.0, Vector2.ONE)
	if has("wall"):
		draw_arc(Vector2.ZERO, d, 0.0, TAU, 40, Color(COLOR, 0.25), 2.0)
	draw_arc(Vector2.ZERO, d + 14.0, aim.angle() - 0.6, aim.angle() + 0.6, 20, Color(RIM, 0.55), 2.0)
	if has("ev_battery") and battery > 0.0:
		var k := battery / BATTERY_MAX
		var glow := 1.0 if k < 1.0 else 0.6 + 0.4 * sin(Time.get_ticks_msec() / 90.0)
		draw_arc(Vector2.ZERO, d + 19.0, aim.angle() - 0.6 * k, aim.angle() + 0.6 * k, 16, Color(BATTERY_COLOR, 0.9 * glow), 3.0)
	if has("spikes"):
		for i in 3:
			var a := aim.angle() + (i - 1) * 0.5
			var base := Vector2.from_angle(a) * (d + 14.0)
			draw_colored_polygon(PackedVector2Array([base + Vector2.from_angle(a + 1.57) * 3.0, base + Vector2.from_angle(a) * 8.0, base - Vector2.from_angle(a + 1.57) * 3.0]), RIM)
	_draw_shield(aim * d)
	if phalanx_left > 0.0:
		var fade := clampf(phalanx_left / 0.4, 0.0, 1.0)
		for k in 3:
			_draw_shield(Vector2.from_angle(phalanx_angle + TAU * k / 3.0) * PHALANX_ORBIT, fade)


func _draw() -> void:
	if CreatureArt.skin_c:
		_draw_anime()
		return
	var push := 10.0 * sin(bash_anim / 0.18 * PI) if bash_anim > 0.0 else 0.0
	draw_set_transform(Vector2.ZERO, aim.angle(), Vector2.ONE)
	var d: float = player.radius + 22.0 + push  # clear of the hero art
	if has("wall"):  # faint full ring: blocks from every side
		draw_arc(Vector2.ZERO, d, 0.0, TAU, 40, Color(COLOR, 0.25), 2.0)
	draw_arc(Vector2(-6.0, 0), d + 6.0, -0.75, 0.75, 20, Color(0.15, 0.2, 0.3, 0.9), 10.0)
	draw_arc(Vector2(-6.0, 0), d + 6.0, -0.72, 0.72, 20, COLOR, 7.0)
	draw_arc(Vector2(-6.0, 0), d + 9.0, -0.7, 0.7, 20, RIM, 1.5)
	# Viewport slit
	draw_line(Vector2(d - 2.0, -5.0), Vector2(d - 2.0, 5.0), Color(0.1, 0.15, 0.25, 0.9), 2.0)
	if has("ev_battery") and battery > 0.0:  # charge glows along the rim, pulsing when full
		var k := battery / BATTERY_MAX
		var glow := 1.0 if k < 1.0 else 0.6 + 0.4 * sin(Time.get_ticks_msec() / 90.0)
		draw_arc(Vector2(-6.0, 0), d + 12.0, -0.7 * k, 0.7 * k, 16, Color(BATTERY_COLOR, 0.9 * glow), 3.0)
	if has("spikes"):
		for i in 3:
			var a := (i - 1) * 0.45
			var base := Vector2.from_angle(a) * (d + 3.0) - Vector2(6.0, 0)
			draw_colored_polygon(PackedVector2Array([base + Vector2.from_angle(a + 1.57) * 3.0, base + Vector2.from_angle(a) * 9.0, base - Vector2.from_angle(a + 1.57) * 3.0]), RIM)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if phalanx_left > 0.0:
		var fade := clampf(phalanx_left / 0.4, 0.0, 1.0)
		for k in 3:
			var a := phalanx_angle + TAU * k / 3.0
			var at := Vector2.from_angle(a) * PHALANX_ORBIT
			draw_set_transform(at, a, Vector2.ONE)
			draw_arc(Vector2(-14.0, 0), 18.0, -0.7, 0.7, 12, Color(0.15, 0.2, 0.3, 0.85 * fade), 9.0)
			draw_arc(Vector2(-14.0, 0), 18.0, -0.68, 0.68, 12, Color(COLOR, fade), 6.0)
			draw_arc(Vector2(-14.0, 0), 21.0, -0.65, 0.65, 12, Color(RIM, fade), 1.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
