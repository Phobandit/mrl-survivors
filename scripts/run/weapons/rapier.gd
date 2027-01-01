extends "res://scripts/run/weapons/weapon.gd"
## Duelist's Rapier (melee): quick thrusts that pierce everything along a narrow line.
## "count" = thrusts per attack, each at the next nearest enemy; "length" = reach.
## Traits: riposte/longblade/lunge, pin/opening/bleed, fan/flurry/gale, chain/vital/weakpoint,
## dance/phantom/needles.

const CreatureArt = preload("res://scripts/run/creature_art.gd")
const HELD := preload("res://assets/weapons/rapier_c_held.png")  # blade along +x
const COLOR := Color("7fd6e8")
const TIP := Color("f4fbff")
const CUT_COLOR := Color("ff6b8a")
const WIDTH := 14.0

var aim := Vector2.RIGHT
var thrust_anim := 0.0
var thrusts := 0
var attacks := 0
var pending: Array = []        # Phantom Blade echoes: [seconds left, dir, damage mult]
var chain_depth := 0           # Chain Thrust: thrusts chained from the current kill
var riposte_cd := 0.0
var dance_t := 6.0
var dancing := 0               # Blade Dance thrusts still to perform
var dance_tick := 0.0
var dance_angle := 0.0
# Event traits
var tempo := 0.0               # Tempo bonus attack speed (0..0.5)
var tempo_t := 0.0
var attack_killed := false
var cuts_busy := false         # a Thousand Cuts burst is resolving
const LUNGE_DIST := 50.0       # Lunge: extra thrust reach (weapon traits never move the hero)
var needles_t := 7.0


func dmg() -> float:
	return super() * (1.3 if has("lunge") else 1.0)


func _length() -> float:
	return float(stats["length"]) * area() * (1.6 if has("longblade") else 1.0) + (LUNGE_DIST if has("lunge") else 0.0)


func _width() -> float:
	return WIDTH * area() * (1.6 if has("longblade") else 1.0)


func interval() -> float:
	return super() / (1.0 + tempo)


func fire() -> bool:
	var targets := enemies_near(player.position, _length() + 20.0)
	if targets.is_empty():
		return false
	attacks += 1
	attack_killed = false
	var n := count() + (2 if has("flurry") else 0)
	var mult := 0.75 if has("flurry") else 1.0
	for i in n:
		var t = targets[i % targets.size()]
		if not is_instance_valid(t) or t.dead:
			continue
		_thrust((t.position - player.position).normalized(), mult)
	if has("ev_tempo") and attack_killed:
		tempo = minf(0.5, tempo + 0.1)
		tempo_t = 2.0
	if has("ev_crescent") and attacks % 4 == 0:
		var r := _length() * 0.8
		Sfx.play("whoosh", -1.0, 1.2)
		world.spawn_slash(player.position, aim.angle(), r, TAU, COLOR)
		aoe(player.position, r, dmg() * 1.5, 160.0)
	return true


## One thrust (plus Fan of Blades side stabs, Vital Strike and Phantom Blade echoes).
func _thrust(dir: Vector2, mult: float, echo: bool = true) -> void:
	thrusts += 1
	var vital: bool = has("vital") and thrusts % 5 == 0
	var length := _length() * (3.0 if vital else 1.0)
	var damage := dmg() * mult * (4.0 if vital else 1.0)
	Sfx.play("whoosh", -4.0, 1.6)
	aim = dir
	thrust_anim = 0.12
	_line(dir, length, damage, TIP if vital else COLOR)
	if has("fan"):
		for a in [-0.44, 0.44]:
			_line(dir.rotated(a), length, damage * 0.6, COLOR)
	if has("phantom") and echo:
		pending.append([0.2, dir, mult * 0.5])
	if has("gale") or has("p_bolt"):
		var tip: Vector2 = player.position + dir * (player.radius * 0.6 + length)
		var g = spawn_projectile(tip, dir * 600.0, damage * 0.5, 9999, 0.45, 12.0 * area(), Color(COLOR, 0.8), 4)
		g.knockback = 60.0
		if has("p_bolt"):
			g.color = Color("fff36b")
			g.tags["bolt"] = true


func on_projectile_hit(p, e) -> void:
	if p.tags.has("bolt") and not e.dead and not e.is_prop:
		e.apply_shock(3.0)  # Lightning Gale


## Hits everything along a line from the player. Parry (event trait) cuts down enemy shots on it.
func _line(dir: Vector2, length: float, damage: float, col: Color, parry: bool = true) -> void:
	var from: Vector2 = player.position + dir * (player.radius * 0.6)
	var to: Vector2 = from + dir * length
	var w := _width()
	world.spawn_beam(from + player.hand(), to + player.hand(), w * 0.5, col)
	world.spawn_effect("ring", to + player.hand(), col, 6.0, 0.12)
	for e in world.query_enemies((from + to) / 2.0, length / 2.0 + w + 30.0):
		if e.dead:
			continue
		var closest := Geometry2D.get_closest_point_to_segment(e.position, from, to)
		if closest.distance_to(e.position) <= w + e.radius:
			world.spawn_hit(e.position, col, 12.0)
			deal(e, damage, dir * 90.0)
	if parry and has("ev_parry") and not world.enemy_bullets.is_empty():
		var parried := 0
		for b in world.enemy_bullets.duplicate():
			var c := Geometry2D.get_closest_point_to_segment(b.position, from, to)
			if c.distance_to(b.position) <= w + b.radius + 6.0:
				Sfx.play("block")
				world.spawn_effect("ring", b.position, TIP, 10.0, 0.15)
				b.destroy()
				parried += 1
		for i in mini(parried, 3):  # each parry sends a thrust back
			var t = world.nearest_enemy(player.position, _length() * 1.5, false)
			if t != null:
				_line((t.position - player.position).normalized(), _length(), dmg(), TIP, false)


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	if has("pin") and is_big(e):
		amount *= 1.5
		e.apply_slow(0.4, 2.0)
	if has("opening") and not e.is_prop and e.hp >= e.max_hp:
		amount *= 3.0
	if has("weakpoint") and not e.is_prop:
		var stacks: int = int(e.get_meta("weakpoint", 0))
		amount *= 1.0 + 0.1 * stacks
		e.set_meta("weakpoint", mini(6, stacks + 1))
	e.take_damage(amount, kb)
	if e.dead:
		if e.is_prop:
			return
		attack_killed = true
		if has("chain") and chain_depth < 5:  # thrust on at the next nearest enemy
			var next = world.nearest_enemy(e.position, _length() * 1.5, false)
			if next != null:
				chain_depth += 1
				_line((next.position - player.position).normalized(), _length(), dmg(), COLOR, false)
				chain_depth -= 1
		return
	if has("bleed") and not e.is_prop and dot_roll("bleed"):
		afflict(e, amount * 0.6 / 3.0, 3.0, "bleed")
	if has("ev_cuts") and not cuts_busy and not e.is_prop:
		var n: int = int(e.get_meta("cuts", 0)) + 1
		if n >= 8:
			n = 0
			cuts_busy = true
			var r := 50.0 * area()
			world.spawn_effect("ring", e.position, CUT_COLOR, r, 0.25)
			Sfx.play("explode_small", -3.0, 1.5)
			aoe(e.position, r, dmg() * 3.0, 80.0)
			cuts_busy = false
		if not e.dead:
			e.set_meta("cuts", n)


## Riposte: when you're hit, counter with 5 thrusts at nearby enemies.
func on_player_hurt() -> void:
	if not has("riposte") or riposte_cd > 0.0:
		return
	var targets := enemies_near(player.position, _length() * 1.2, false)
	if targets.is_empty():
		return
	riposte_cd = 1.0
	world.spawn_effect("text", player.position + Vector2(0, -40), TIP, 0.0, 0.6, "Riposte!", 14)
	for i in 5:
		var t = targets[i % targets.size()]
		if is_instance_valid(t) and not t.dead:
			_thrust((t.position - player.position).normalized(), 1.5, false)


func _tick(delta: float) -> void:
	thrust_anim = maxf(0.0, thrust_anim - delta)
	riposte_cd = maxf(0.0, riposte_cd - delta)
	if has("needles"):
		needles_t -= delta
		if needles_t <= 0.0 and world.nearest_enemy(player.position, _length() * 2.5, false) != null:
			needles_t = 7.0
			Sfx.play("whoosh", -1.0, 1.8)
			var off := randf() * TAU
			for i in 24:
				var d := Vector2.from_angle(off + TAU * i / 24.0 + i * 0.05)
				var p = spawn_projectile(player.position + d * 12.0, d * (480.0 + 10.0 * i), dmg(), 2, 0.7, 3.0 * area(), TIP, 1)
				p.knockback = 40.0
	if tempo > 0.0:
		tempo_t -= delta
		if tempo_t <= 0.0:
			tempo = 0.0
	for i in range(pending.size() - 1, -1, -1):
		pending[i][0] -= delta
		if pending[i][0] <= 0.0:
			var p: Array = pending[i]
			pending.remove_at(i)
			_thrust(p[1], p[2], false)
	if has("dance"):
		dance_t -= delta
		if dance_t <= 0.0 and dancing <= 0 and world.nearest_enemy(player.position, _length() * 1.5, false) != null:
			dance_t = 6.0
			dancing = 12
			dance_angle = randf() * TAU
		if dancing > 0:
			dance_tick -= delta
			if dance_tick <= 0.0:
				dance_tick = 1.0 / 12.0
				dancing -= 1
				dance_angle += TAU * 5.0 / 12.0  # star pattern
				_thrust(Vector2.from_angle(dance_angle), 1.0, false)
	if thrust_anim <= 0.0:
		var t = world.nearest_enemy(player.position, 360.0, false)
		var want: Vector2 = (t.position - player.position).normalized() if t != null else player.facing
		if want != Vector2.ZERO:
			aim = Vector2.from_angle(lerp_angle(aim.angle(), want.angle(), minf(1.0, 12.0 * delta)))
	queue_redraw()


func _draw() -> void:
	var ext := 14.0 * sin(thrust_anim / 0.12 * PI) if thrust_anim > 0.0 else 0.0
	draw_set_transform(player.hand(), aim.angle(), Vector2.ONE)
	var d: float = player.radius + 4.0 + ext
	if CreatureArt.skin_c:  # Test Lab: the sprite
		draw_texture(HELD, Vector2(d - 16.0, -13.0))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	draw_arc(Vector2(d, 0), 6.0, -1.3, 1.3, 10, Color("e0b04a"), 2.0)  # swept hilt guard
	draw_line(Vector2(d - 6.0, 0), Vector2(d, 0), Color("5a3a22"), 3.0)
	draw_line(Vector2(d, 0), Vector2(d + 40.0, 0), Color("dfe8f2"), 2.0)
	draw_circle(Vector2(d + 40.0, 0), 1.2, TIP)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
