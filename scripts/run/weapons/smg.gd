extends "res://scripts/run/weapons/weapon.gd"

const CreatureArt = preload("res://scripts/run/creature_art.gd")
const TURRET_BASE := preload("res://assets/weapons/turret_base_c.png")
const TURRET_HEAD := preload("res://assets/weapons/turret_head_c.png")  # barrels along +x
## Viper SMG: rapid bursts of inaccurate rounds at the nearest enemy.
## "count" = rounds per burst, fired ROUND_GAP apart. Traits: mag/tracer/light,
## spray/laser/frostbite, hose/hot/twin, toxic (Winter Rounds)/livewire (Deep Freeze)/corrode
## (Brittle Cold), storm/drum/sentry. Leads with Chill and Slow.

const COLOR := Color("7dffb0")
const RANGE := 520.0
const SPEED := 820.0
const ROUND_GAP := 0.05

var bursts := 0
var queue_left := 0       # rounds still to fire in the current burst
var queue_index := 0      # position in the burst (Hot Barrel ramp)
var round_t := 0.0
var storm_t := 8.0
var storming := 0.0
var storm_tick := 0.0
var storm_angle := 0.0
# Event traits
const VENOM_COLOR := Color("b6ff5a")
var endless_added := 0    # rounds Endless Mag has added to the current burst
var venom_busy := false   # a Viper Strike burst is resolving (its hits don't count)
const SPACE_RANGE := 70.0 # Personal Space: how close an enemy must get (beyond touching)
var space_cd := 0.0
const SENTRY_COLOR := Color("5fd18f")
const SENTRY_RANGE := 420.0
var sentry_t := 4.0
var sentries: Array = []   # {"pos", "t", "shot", "fx"}


const FROSTBITE_CHILL := 6.0   # Frostbite Rounds: Chill added per round
const TRACER_CHILL := 3.0      # Tracer Rounds: Chill added per hit
const DEEP_FREEZE_CHILL := 40.0  # Deep Freeze: Chill the burst adds
const DEEP_FREEZE_RADIUS := 120.0


## Deep Freeze: an enemy this SMG froze bursts frost on its neighbours (a trigger, see Weapon.trigger).
func _on_freeze(e, _arg) -> void:
	if not has("livewire"):
		return
	world.spawn_effect("ring", e.position, GameData.CHILL_COLOR, DEEP_FREEZE_RADIUS, 0.3)
	for o in world.query_enemies(e.position, DEEP_FREEZE_RADIUS):
		if o != e and not o.dead and not o.is_prop and o.position.distance_to(e.position) <= DEEP_FREEZE_RADIUS + o.radius:
			o.apply_chill(DEEP_FREEZE_CHILL)


## Brittle Cold: enemies with any Chill take 15% more damage from the SMG (the damage-taken pool).
func damage_taken_bonus(e) -> float:
	return 0.15 if has("corrode") and (e.chill > 0.0 or e.frozen_t > 0.0) else 0.0

func interval() -> float:
	return super() * (0.5 if has("hose") else 1.0) / (1.2 if has("light") else 1.0)


func dmg() -> float:
	return super() * (0.75 if has("hose") else 1.0)


func fire() -> bool:
	if queue_left > 0:
		return true
	if enemies_near(player.position, RANGE).is_empty():
		return false
	bursts += 1
	var n := count() + (4 if has("mag") else 0)
	if has("drum") and bursts % 3 == 0:
		n *= 3
	queue_left = n
	queue_index = 0
	round_t = 0.0
	endless_added = 0
	return true


## Personal Space: a ring of rounds when an enemy gets close, and a fresh burst right after.
func _personal_space() -> void:
	Sfx.play("smg", 0.0, 0.8)
	world.spawn_effect("ring", player.position, COLOR, SPACE_RANGE, 0.25)
	var off := randf() * TAU
	for i in 24:
		_round(Vector2.from_angle(off + TAU * i / 24.0), dmg())
	if queue_left <= 0 and fire():
		cd_timer = interval()


func on_projectile_hit(p, e) -> void:
	if p.tags.has("turret") and not e.dead and not e.is_prop and randf() < 0.3:
		e.apply_shock(3.0)  # Arc Turret
	# Splitter Rounds: the first hit splits the round into two at half damage
	if has("ev_split") and not p.tags.has("split"):
		p.tags["split"] = true
		var base: Vector2 = p.velocity.normalized() if p.velocity != Vector2.ZERO else Vector2.RIGHT
		for a in [-0.45, 0.45]:
			var c = _round(base.rotated(a), p.damage * 0.5)
			c.position = e.position + base.rotated(a) * (e.radius + 2.0)
			c.tags["split"] = true
			c.hit[e.get_instance_id()] = true
			c.set_life(0.45)


func _tick(delta: float) -> void:
	if has("ev_space"):
		space_cd -= delta
		if space_cd <= 0.0 and world.nearest_enemy(player.position, player.radius + SPACE_RANGE, false) != null:
			space_cd = 3.0
			_personal_space()
	if queue_left > 0:
		round_t -= delta
		while round_t <= 0.0 and queue_left > 0:
			round_t += ROUND_GAP
			_fire_round()
	var arc_turret := has("p_sentry") or has("p_twinsentry") or has("p_tesla")  # any turret trait drops turrets
	if has("sentry") or arc_turret:
		sentry_t -= delta
		if sentry_t <= 0.0 and world.nearest_enemy(player.position, SENTRY_RANGE, false) != null:
			sentry_t = 10.0
			world.spawn_effect("ring", player.position, SENTRY_COLOR, 30.0, 0.3)
			var life := 8.0 if has("p_twinsentry") else 6.0
			sentries.append({"pos": player.position, "t": life, "shot": 0.0, "aim": player.facing, "zap": 0.0})
			if has("p_twinsentry"):
				sentries.append({"pos": player.position + Vector2(60, 0), "t": life, "shot": 0.06, "aim": player.facing, "zap": 0.5})
		for i in range(sentries.size() - 1, -1, -1):
			var s: Dictionary = sentries[i]
			s["t"] -= delta
			s["shot"] -= delta
			if s["t"] <= 0.0:
				sentries.remove_at(i)
				continue
			if has("p_tesla"):
				s["zap"] = float(s.get("zap", 0.0)) - delta
				if s["zap"] <= 0.0:
					s["zap"] = 1.0
					path_burst(s["pos"], 80.0, dmg(), {"shock": 1.0}, "p_tesla")
			if s["shot"] <= 0.0:
				s["shot"] = 0.125
				var t = target_near(s["pos"], SENTRY_RANGE)
				if t != null:
					var d: Vector2 = (t.position - s["pos"]).normalized()
					s["aim"] = d
					Sfx.play("smg", -6.0, 1.3)
					var p = spawn_projectile(s["pos"] + d * 10.0, d * SPEED, dmg(), int(stats["pierce"]), 0.7, 3.0 * area(), SENTRY_COLOR, 5)
					p.knockback = 25.0
					if arc_turret:
						p.tags["turret"] = true
		queue_redraw()
	if has("storm"):
		storm_t -= delta
		if storm_t <= 0.0 and storming <= 0.0:
			storm_t = 8.0
			storming = 2.0
		if storming > 0.0:
			storming -= delta
			storm_tick -= delta
			storm_angle += 9.0 * delta
			if storm_tick <= 0.0:
				storm_tick = 0.04
				Sfx.play("smg", -1.0, 0.6)
				for k in 2:
					_round(Vector2.from_angle(storm_angle + PI * k), dmg())


## Sentry Turrets (drawn from the SMG, which moves with the player).
func _draw() -> void:
	for s in sentries:
		var at: Vector2 = to_local(s["pos"])
		var a: Vector2 = s["aim"]
		var fade := clampf(float(s["t"]) / 0.5, 0.0, 1.0)
		if CreatureArt.skin_c:  # Test Lab: tripod and a gun that turns (mirrored rather than upside down)
			var tint := Color(1, 1, 1, fade)
			draw_texture(TURRET_BASE, (at + Vector2(-TURRET_BASE.get_width() / 2.0, -8.0)).round(), tint)
			draw_set_transform(at + Vector2(0, -10), a.angle(), Vector2(1, -1.0 if a.x < 0.0 else 1.0))
			draw_texture(TURRET_HEAD, Vector2(-10.0, -TURRET_HEAD.get_height() / 2.0), tint)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			continue
		draw_circle(at, 11.0, Color(0.1, 0.16, 0.13, 0.9 * fade))
		draw_arc(at, 11.0, 0.0, TAU, 18, Color(SENTRY_COLOR, fade), 2.0)
		draw_line(at, at + a * 16.0, Color(SENTRY_COLOR.lightened(0.3), fade), 4.0)
		draw_circle(at, 4.0, Color(SENTRY_COLOR, fade))


func _fire_round() -> void:
	queue_left -= 1
	queue_index += 1
	var targets := enemies_near(player.position, RANGE)
	var dir: Vector2 = player.facing
	if not targets.is_empty():
		var t = targets[(queue_index - 1) % mini(5, targets.size())] if has("spray") else targets[0]
		dir = (t.position - player.position).normalized()
	var jitter := 0.04 if has("laser") else 0.2
	Sfx.play("smg")
	var damage := dmg() * (1.0 + 0.08 * (queue_index - 1) if has("hot") else 1.0)
	_round(dir.rotated(randf_range(-jitter, jitter)), damage)
	if has("twin"):
		var d2: Vector2 = dir
		if targets.size() > 1:
			d2 = (targets[1].position - player.position).normalized()
		_round(d2.rotated(randf_range(-jitter, jitter)), damage * 0.5)


func _round(dir: Vector2, damage: float):
	var spd := SPEED * (1.4 if has("light") else 1.0)
	var p = spawn_projectile(player.position + dir * 14.0, dir * spd * randf_range(0.92, 1.08), damage, int(stats["pierce"]) + (1 if has("laser") else 0), 0.7, 3.0 * area(), COLOR, 5)
	p.knockback = 25.0
	return p


## Endless Mag: a kill during a burst adds 2 rounds to it (kill trigger, see Weapon.trigger).
func _on_kill(e, _amount) -> void:
	if has("ev_endless") and not e.is_prop and queue_left > 0 and endless_added < 24:
		queue_left += 2
		endless_added += 2


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	var flat := (TRACER_CHILL if has("tracer") else 0.0) + (FROSTBITE_CHILL if has("frostbite") else 0.0)
	var lethal: bool = flat > 0.0 and not e.is_prop and e.event_owner == null and not e.shielded and amount >= e.hp
	if lethal:
		e.apply_chill(flat, amount, true)  # a hit that would kill freezes it first (feedback 98)
	e.take_damage(amount, kb)
	if e.dead:
		return
	if has("tracer"):
		e.apply_chill(TRACER_CHILL, amount)  # Tracer Rounds: hits add Chill (more for a big hit)
	if has("frostbite"):
		e.apply_chill(FROSTBITE_CHILL, amount)  # Frostbite Rounds: every round builds Chill
	if has("toxic") and not e.is_prop:  # Winter Rounds
		e.apply_slow(0.5 if (e.chill > 0.0 or e.frozen_t > 0.0) else 0.3, 2.0)
	if has("ev_viper") and not venom_busy:  # Viper Strike: every 6th hit on one enemy bursts
		var n: int = int(e.get_meta("viper", 0)) + 1
		if n >= 6:
			n = 0
			_venom_burst(e.position, amount * 2.5)
		if not e.dead:
			e.set_meta("viper", n)


func _venom_burst(pos: Vector2, damage: float) -> void:
	venom_busy = true
	var r := 55.0 * area()
	world.spawn_effect("ring", pos, VENOM_COLOR, r, 0.25)
	Sfx.play("explode_small", -2.0, 1.4)
	aoe(pos, r, damage, 60.0)
	venom_busy = false
