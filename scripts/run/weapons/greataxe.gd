extends "res://scripts/run/weapons/weapon.gd"
## Great-Axe (melee): slow, crushing swings that cleave a wide arc toward the nearest enemy.
## "radius" = reach. Traits: whirlwind/heavy/twin, rend/headsman/bloodthirst,
## wave/backswing/chop, frenzy/sunder/cripple, earthsplitter/harvest/warcry.

const CreatureArt = preload("res://scripts/run/creature_art.gd")
const HELD := preload("res://assets/weapons/greataxe_c_held.png")  # haft along +x, main blade on the -y side
const HELD_AXIS := 28.0        # the haft's centre row in that picture
const COLOR := Color("d8434e")
const EDGE := Color("f2e6d0")
const BLOOD := Color("c8323c")
const ARC := 2.4               # width of a normal swing (radians)
const SWING_TIME := 0.25       # swing animation length

var aim := Vector2.RIGHT
var swings := 0
var swing_anim := 0.0
var swing_from := 0.0          # start angle of the swing being animated (relative to aim)
var swing_span := ARC          # how far round it goes (Test Lab's axe follows the slash)
var pending: Array = []        # Backswing: [seconds left, angle]
var frenzy := 0.0              # Blood Frenzy bonus swing speed (0..0.4)
var frenzy_t := 0.0
var harvest := 0               # Reaper's Harvest: kills toward the next sweep
# Event traits
var throw_t := 3.0             # Returning Axe
var momentum := 0              # Momentum stacks (0..5)
const CHOP_ARC := 0.8
const WARCRY_COLOR := Color("ffb347")
var warcry_t := 10.0
var warcry_left := 0.0         # War Cry: faster swings while > 0



func _reach() -> float:
	return float(stats["radius"]) * area() * (1.0 + 0.1 * momentum)


func interval() -> float:
	return super() * (1.15 if has("heavy") else 1.0) / (1.35 if has("twin") else 1.0) / (1.0 + frenzy) / (1.3 if warcry_left > 0.0 else 1.0)


func dmg() -> float:
	var d := super() * (1.6 if has("heavy") else 1.0) * (0.75 if has("twin") else 1.0) * (1.0 + 0.1 * momentum)
	if has("ev_berserk"):  # up to double damage as HP falls to 25%
		var missing: float = 1.0 - float(player.hp) / maxf(1.0, float(player.max_hp))
		d *= 1.0 + clampf(missing / 0.75, 0.0, 1.0)
	return d


func fire() -> bool:
	var t = target_near(player.position, _reach() + 30.0)
	if t == null:
		return false
	aim = (t.position - player.position).normalized()
	swings += 1
	if has("p_guillotine") and swings % 5 == 0:
		_guillotine()
	elif has("p_eruption") and swings % 4 == 0:
		swing_anim = SWING_TIME
		Sfx.play("quake")
		path_burst(player.position, float(stats["radius"]) * 2.0, dmg() * 1.5, {"dot": [0.8, 3.0]}, "p_eruption")
	elif has("earthsplitter") and swings % 4 == 0:
		_slam()
	elif has("chop") and swings % 3 == 0:
		_swing(aim.angle(), dmg() * 2.5, CHOP_ARC, _reach() * 2.0)
	else:
		var hits := _swing(aim.angle(), dmg() * (0.85 if has("whirlwind") else 1.0), TAU if has("whirlwind") else ARC, _reach())
		if has("ev_momentum"):
			if hits >= 5:
				momentum = mini(5, momentum + 1)
			elif hits < 3:
				momentum = 0
	if has("backswing"):
		pending.append([0.25, aim.angle()])
	if has("wave") or has("p_flamewave"):
		var p = spawn_projectile(player.position + aim * 20.0, aim * 520.0, dmg() * 0.6, 9999, 0.7, 26.0 * area(), Color("ff7a2e") if has("p_flamewave") else EDGE, 4)
		p.knockback = 140.0
		if has("p_flamewave"):
			p.tags["flame"] = true
	return true


func on_projectile_hit(p, e) -> void:
	if p.tags.has("flame") and not e.dead and not e.is_prop:
		afflict(e, p.damage * 0.8 / 3.0, 3.0, "p_flamewave")


## Guillotine (weapon paths): a narrow, very heavy strike that executes the badly hurt.
func _guillotine() -> void:
	var r := _reach() * 1.6
	_swing(aim.angle(), dmg() * 5.0, CHOP_ARC, r)
	for e in world.query_enemies(player.position, r):
		var diff: Vector2 = e.position - player.position
		if e.dead or e.is_boss or e.is_prop or diff.length() > r + e.radius or e.hp >= e.max_hp * 0.3:
			continue
		if absf(wrapf(diff.angle() - aim.angle(), -PI, PI)) <= CHOP_ARC / 2.0 + 0.15:
			e.take_damage(e.hp + 1.0, Vector2.ZERO, false)


## One swing: hits everything within reach inside the arc. Returns how many enemies it hit.
func _swing(angle: float, damage: float, arc: float, r: float) -> int:
	Sfx.play("whoosh", -2.0, 0.7)
	Sfx.play("bash", -3.0, 0.8)
	swing_anim = SWING_TIME
	swing_from = -minf(arc, PI) / 2.0
	swing_span = arc
	world.spawn_slash(player.position, angle, r, arc, COLOR)
	var hits := 0
	for e in world.query_enemies(player.position, r):
		var diff: Vector2 = e.position - player.position
		if e.dead or diff.length() > r + e.radius:
			continue
		if arc < TAU and absf(wrapf(diff.angle() - angle, -PI, PI)) > arc / 2.0 + 0.15:
			continue
		_hit(e, damage, diff.normalized() * (520.0 if has("heavy") else 260.0))
		if not e.is_prop:
			hits += 1
	if has("bloodthirst") and hits > 0:
		player.heal(minf(2.0, 0.25 * hits))
	return hits


## A hit that bursts the enemy on death with Bloodwave.
func _hit(e, damage: float, kb: Vector2) -> void:
	world.spawn_hit(e.position, COLOR, minf(e.radius, 24.0) + 8.0)
	if not has("ev_bloodwave") or e.is_prop:
		deal(e, damage, kb)
		return
	var old: Dictionary = e.death_burst
	e.death_burst = {"damage": damage * 0.4, "radius": 55.0 * area(), "color": BLOOD, "source": self}
	deal(e, damage, kb)
	if not e.dead:
		e.death_burst = old


## Earthsplitter: a shockwave all around you with double reach, 200% damage and a 1s stun.
func _slam() -> void:
	var r := _reach() * 2.0
	Sfx.play("quake")
	world.spawn_effect("ring", player.position, COLOR, r, 0.4)
	if CreatureArt.skin_c:
		world.spawn_effect("crack", player.position, COLOR, r * 0.8, 1.3)
		world.shake(7.0)
	swing_anim = SWING_TIME
	for e in world.query_enemies(player.position, r):
		var diff: Vector2 = e.position - player.position
		if e.dead or diff.length() > r + e.radius:
			continue
		_hit(e, dmg() * 2.0 * area_dmg(), diff.normalized() * 420.0)
		if not e.dead:
			e.apply_stun(1.0)


## Reaper's Harvest: a huge spinning sweep with triple reach for 300% damage.
func _harvest_sweep() -> void:
	world.spawn_effect("text", player.position + Vector2(0, -44), BLOOD, 0.0, 0.8, "Harvest!", 16)
	_swing(aim.angle(), dmg() * 3.0, TAU, _reach() * 3.0)


## Open Wounds: bleeding enemies take 25% more; Concussive Edge: stunned enemies take 50% more
## (the damage-taken pool).
func damage_taken_bonus(e) -> float:
	var b := 0.0
	if has("sunder") and e.dots.has("bleed"):
		b += 0.25
	if has("glacial") and e.is_stunned():
		b += 0.5
	return b


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("headsman") and is_big(e):
		amount *= 1.6
	e.take_damage(amount, kb)
	if e.dead:
		if e.is_prop:
			return
		if has("frenzy"):
			frenzy = minf(0.4, frenzy + 0.04)
			frenzy_t = 4.0
		if has("harvest"):
			player.heal(0.5)
			harvest += 1
			if harvest >= 25:
				harvest = 0
				_harvest_sweep()
		return
	if has("headsman") and not e.is_boss and not e.is_prop and e.hp < e.max_hp * 0.15:
		world.spawn_effect("text", e.position + Vector2(0, -18), BLOOD, 0.0, 0.5, "Executed", 12)
		e.take_damage(e.hp + 1.0, kb, false)
		return
	if has("rend") and dot_roll("rend"):
		afflict(e, amount * 0.6 / 3.0, 3.0, "rend")
		spread_dot(e, BLOOD)
	if has("glacial") and not e.is_prop:
		e.apply_stun(0.4)  # Concussive Edge


## War Cry: stuns and exposes everything around you, and you swing faster for a while.
func _warcry() -> void:
	var r := _reach() * 2.2
	warcry_left = 4.0
	Sfx.play("quake", -2.0, 1.4)
	world.spawn_effect("ring", player.position, WARCRY_COLOR, r, 0.45)
	world.spawn_effect("text", player.position + Vector2(0, -44), WARCRY_COLOR, 0.0, 0.8, "War Cry!", 16)
	for e in world.query_enemies(player.position, r):
		if e.dead or e.is_prop or e.position.distance_to(player.position) > r + e.radius:
			continue
		e.apply_stun(1.2)


func _tick(delta: float) -> void:
	swing_anim = maxf(0.0, swing_anim - delta)
	warcry_left = maxf(0.0, warcry_left - delta)
	if has("warcry"):
		warcry_t -= delta
		if warcry_t <= 0.0 and world.nearest_enemy(player.position, _reach() * 2.2, false) != null:
			warcry_t = 10.0
			_warcry()
	if frenzy > 0.0:
		frenzy_t -= delta
		if frenzy_t <= 0.0:
			frenzy = 0.0
	for i in range(pending.size() - 1, -1, -1):
		pending[i][0] -= delta
		if pending[i][0] <= 0.0:
			var ang: float = pending[i][1]
			pending.remove_at(i)
			_swing(ang, dmg() * 0.7, TAU if has("whirlwind") else ARC, _reach())
	if has("ev_throw"):
		throw_t -= delta
		if throw_t <= 0.0 and world.nearest_enemy(player.position, 420.0, false) != null:
			throw_t = 3.0
			Sfx.play("whoosh")
			var t = target_near(player.position, 420.0, false)
			var d: Vector2 = (t.position - player.position).normalized() if t != null else aim
			var p = spawn_projectile(player.position + d * 20.0, d * 560.0, dmg() * 1.5, 9999, 1.1, 24.0 * area(), BLOOD, 4)
			p.returning = true
			p.knockback = 200.0
			p.rehit_interval = 0.4
	# The axe rests toward the nearest enemy between swings
	if swing_anim <= 0.0:
		var t = world.nearest_enemy(player.position, 360.0, false)
		var want: Vector2 = (t.position - player.position).normalized() if t != null else player.facing
		if want != Vector2.ZERO:
			aim = Vector2.from_angle(lerp_angle(aim.angle(), want.angle(), minf(1.0, 10.0 * delta)))
	queue_redraw()


func _draw() -> void:
	# The axe sweeps across the arc while swinging, otherwise it is held out toward the aim.
	var ang := aim.angle() + 0.9
	if swing_anim > 0.0:
		var k := 1.0 - swing_anim / SWING_TIME
		ang = aim.angle() + swing_from + (-2.0 * swing_from) * k
		if CreatureArt.skin_c:  # whip round with the slash's leading edge
			ang = aim.angle() + swing_span * (0.5 - pow(1.0 - k, 3.0))
	draw_set_transform(player.hand(), ang, Vector2.ONE)
	var d: float = player.radius + 10.0
	if CreatureArt.skin_c:  # Test Lab: the reaver axe sprite, 1:1
		draw_texture(HELD, Vector2(player.radius - 8.0, -HELD_AXIS))
		if momentum > 0:
			draw_arc(Vector2(player.radius + 48.0, -12), 16.0, 0.0, TAU, 16, Color(COLOR, 0.25 + 0.1 * momentum), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	draw_line(Vector2(d - 6.0, 0), Vector2(d + 34.0, 0), Color("6b4a2e"), 4.0)
	var hx := d + 30.0
	var blade := PackedVector2Array([Vector2(hx - 6, -2), Vector2(hx - 2, -16), Vector2(hx + 12, -20), Vector2(hx + 10, -2)])
	draw_colored_polygon(blade, Color("9aa3b2"))
	draw_polyline(PackedVector2Array([Vector2(hx - 2, -16), Vector2(hx + 12, -20), Vector2(hx + 10, -2)]), EDGE, 2.0)
	var blade2 := PackedVector2Array([Vector2(hx - 6, 2), Vector2(hx + 10, 2), Vector2(hx + 12, 16), Vector2(hx - 2, 12)])
	draw_colored_polygon(blade2, Color("7d8594"))
	if momentum > 0:
		draw_arc(Vector2(hx + 4, -9), 12.0, 0.0, TAU, 12, Color(COLOR, 0.25 + 0.1 * momentum), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
