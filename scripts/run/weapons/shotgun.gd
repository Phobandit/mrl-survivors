extends "res://scripts/run/weapons/weapon.gd"
## Breacher Shotgun: a short-range spread of pellets at the nearest enemy, heavy knockback.
## "count" = pellets per blast. Traits: slug/choke/sawed, dragon/big_game/salt,
## double/flechette/frag_shell, concussive/ricochet/stagger, auto/ring/breach. Leads with Stun and Burn (salt = Flash Powder, ring = Inferno Blast).

const COLOR := Color("ffb347")
const SLUG_COLOR := Color("fff1a8")
const RANGE := 330.0
const SPEED := 760.0
const LIFE := 0.36
const POINT_BLANK := 120.0

const FRAG_COLOR := Color("ffe0a0")
var blasts := 0
var pending: Array = []   # seconds until a Double Barrel / Full Auto follow-up blast
var auto_t := 5.0
var winds_t := 6.0   # Four Winds
const BREACH_COLOR := Color("ff7043")
const BREACH_ARC := 1.6
var fragged_blast := 0   # Frag Shells: the last blast whose first hit already exploded
var breach_t := 6.0


## Targeting range (Sawed-Off is shorter).
func _range() -> float:
	return RANGE * (0.75 if has("sawed") else 1.0)  # (p_flechette only lengthens flight)


func dmg() -> float:
	return super() * (1.4 if has("sawed") else 1.0) * (payday_mult() if player.payday_t > 0.0 else 1.0)


## Payday's damage multiplier: 2x, plus 0.15 per point of Armor with The Boss's Cut.
func payday_mult() -> float:
	return GameData.PAYDAY_DAMAGE + (GameData.BOSS_DAMAGE_PER_ARMOR * player.total_armor() if has("rz_boss") else 0.0)


## Cut and Run: a dodge during Payday extends the streak; any other dodge gives a short armor buff.
func on_dodge(_dir: Vector2) -> void:
	if not (has("rz_cutrun") and bool(world.mode.get("rizzi_payday", false))):
		return
	if player.payday_t > 0.0:
		player.payday_t = minf(GameData.PAYDAY_MAX_TIME, player.payday_t + GameData.CUTRUN_EXTEND)
		world.spawn_effect("text", player.position + Vector2(0, -50), Color("ffd36b"), 0.0, 0.7, "+%.1fs" % GameData.CUTRUN_EXTEND, 16)
	else:
		player.cutrun_t = GameData.CUTRUN_TIME
		world.spawn_effect("ring", player.position, Color("8fb0d8"), 40.0, 0.2)


## Rizzi's Payday (Test Lab): on for her own shotgun when she has the trait and the mode allows it.
func _payday_on() -> bool:
	return has("rz_payday") and bool(world.mode.get("rizzi_payday", false))


func fire() -> bool:
	var target = target_near(player.position, _range())
	if target == null:
		return false
	_blast((target.position - player.position).normalized())
	if has("double"):
		pending.append(0.2)
	return true


func _blast(dir: Vector2) -> void:
	Sfx.play("shotgun")
	blasts += 1
	world.spawn_effect("ring", player.position + dir * 18.0, COLOR, 14.0, 0.12)
	if has("slug"):
		var s = _pellet(dir, dmg() * count() * 1.2, 1.6)
		s.pierce = 9999
		s.radius = 7.0 * area()
		s.color = SLUG_COLOR
		s.knockback = 420.0
	else:
		var n := count() + (3 if has("choke") else 0)
		var spread := 1.15 if has("choke") else 0.6
		for i in n:
			var off := (float(i) / maxf(1.0, n - 1) - 0.5) * spread + randf_range(-0.05, 0.05)
			_pellet(dir.rotated(off), dmg(), randf_range(0.85, 1.15))
	if (has("ring") or has("p_razor")) and blasts % 4 == 0:
		for i in 16:
			var rp = _pellet(Vector2.from_angle(TAU * i / 16.0), dmg(), 1.0)
			rp.tags["fire_ring"] = true  # Inferno Blast: these pellets may set enemies ablaze


func _pellet(dir: Vector2, damage: float, speed_k: float):
	var far := (1.5 if has("flechette") or has("p_flechette") else 1.0) * (0.75 if has("sawed") else 1.0)
	var p = spawn_projectile(player.position + dir * 14.0, dir * SPEED * speed_k, damage, int(stats["pierce"]) + (2 if has("flechette") or has("p_flechette") else 0), LIFE * far, 3.0 * area(), COLOR, 5)
	p.knockback = 600.0 if has("concussive") or has("p_concussive") else (330.0 if has("sawed") else 220.0)
	p.tags["blast"] = blasts
	if has("ricochet"):
		p.bounces = 2
	if has("ev_recall"):  # flies out, then back to you (twice the life, half of it outbound)
		p.returning = true
		p.pierce += 2
		p.set_life(LIFE * far * 2.0)
	return p


## Four Winds: full blasts in 4 directions (toward the nearest enemy and at right angles to
## it), and the shotgun is ready again at once.
func _four_winds() -> void:
	var t = target_near(player.position, RANGE * 1.5)
	var base: Vector2 = (t.position - player.position).normalized() if t != null else player.facing
	for i in 4:
		_blast(base.rotated(PI / 2.0 * i))
	cd_timer = 0.0


func on_projectile_hit(p, e) -> void:
	if p.tags.has("fire_ring") and not e.is_prop and has("p_razor"):
		afflict(e, p.damage * 0.6 / 3.0, 3.0, "p_razor")
	elif p.tags.has("fire_ring") and not e.is_prop and dot_roll("ring"):
		afflict(e, p.damage * 0.6 / 2.0, 2.0, "ring")
	# Frag Shells: the first pellet of a blast to hit explodes around its target
	if (has("frag_shell") or has("p_frag")) and p.tags.has("blast") and int(p.tags["blast"]) != fragged_blast:
		fragged_blast = int(p.tags["blast"])
		var r := 70.0 * area()
		Sfx.play("explode_small", -3.0, 1.2)
		world.spawn_effect("ring", e.position, BREACH_COLOR, r, 0.22)
		for o in world.query_enemies(e.position, r):
			var diff: Vector2 = o.position - e.position
			if not o.dead and diff.length() <= r + o.radius:
				deal_area(o, dmg() * 1.5, diff.normalized() * 160.0)
				if has("p_frag") and not o.dead:
					o.apply_stun(0.5)
	# Stagger: 3 pellets of one blast on the same enemy stun it
	if has("stagger") and p.tags.has("blast") and not e.dead and not e.is_prop:
		var mark: Array = e.get_meta("sg_stagger", [-1, 0])
		if int(mark[0]) != int(p.tags["blast"]):
			mark = [int(p.tags["blast"]), 0]
		mark[1] = int(mark[1]) + 1
		if mark[1] == 3:
			e.apply_stun(1.0)
			world.spawn_effect("ring", e.position, SLUG_COLOR, e.radius + 8.0, 0.2)
		e.set_meta("sg_stagger", mark)
	# Shrapnel Pellets: the first hit bursts the pellet into 3 fragments that fly on
	if has("ev_shrapnel") and not p.tags.has("frag") and not p.tags.has("fragged"):
		p.tags["fragged"] = true
		var base: Vector2 = p.velocity.normalized() if p.velocity != Vector2.ZERO else Vector2.RIGHT
		for a in [-0.4, 0.0, 0.4]:
			var d: Vector2 = base.rotated(a + randf_range(-0.1, 0.1))
			var f = spawn_projectile(e.position + d * (e.radius + 2.0), d * SPEED * 0.85, p.damage * 0.4, 2, 0.22, 2.5 * area(), FRAG_COLOR, 5)
			f.knockback = 80.0
			f.tags["frag"] = true
			f.hit[e.get_instance_id()] = true


func _tick(delta: float) -> void:
	if player.payday_t > 0.0:  # the streak: the coins run out over its length
		player.payday_t = maxf(0.0, player.payday_t - delta)
		player.payday_coins = mini(GameData.PAYDAY_COINS, int(ceil(GameData.PAYDAY_COINS * player.payday_t / GameData.PAYDAY_TIME)))
	for i in range(pending.size() - 1, -1, -1):
		pending[i] -= delta
		if pending[i] <= 0.0:
			pending.remove_at(i)
			var t = target_near(player.position, _range())
			_blast((t.position - player.position).normalized() if t != null else player.facing)
	if has("breach"):
		breach_t -= delta
		if breach_t <= 0.0:
			var t = target_near(player.position, RANGE * 1.2, false)
			if t != null:
				breach_t = 6.0
				_breach((t.position - player.position).normalized())
	if has("ev_winds"):
		winds_t -= delta
		if winds_t <= 0.0 and not enemies_near(player.position, RANGE * 1.5, false).is_empty():
			winds_t = 6.0
			_four_winds()
	if has("auto"):
		auto_t -= delta
		if auto_t <= 0.0:
			auto_t = 5.0
			for k in 6:
				pending.append(0.12 * (k + 1))


## Breaching Charge: a wide cone of force in front of you.
func _breach(dir: Vector2) -> void:
	var r := RANGE * 1.1 * area()
	Sfx.play("explosion", -2.0, 1.1)
	world.spawn_slash(player.position, dir.angle(), r, BREACH_ARC, BREACH_COLOR)
	world.spawn_effect("text", player.position + Vector2(0, -40), BREACH_COLOR, 0.0, 0.7, "Breach!", 15)
	for e in world.query_enemies(player.position, r):
		var diff: Vector2 = e.position - player.position
		if e.dead or diff.length() > r + e.radius:
			continue
		if absf(wrapf(diff.angle() - dir.angle(), -PI, PI)) > BREACH_ARC / 2.0 + 0.15:
			continue
		deal(e, dmg() * 4.0, diff.normalized() * 700.0)


## Close Quarters: a kill within point-blank range heals 1 HP (kill trigger, see Weapon.trigger).
func _on_kill(e, _amount) -> void:
	# Payday: kills fill the coin meter, except while the streak runs (no chaining)
	if _payday_on() and not e.is_prop and player.payday_t <= 0.0:
		var gain := 1.0
		if has("rz_boss"):  # The Boss's Cut: 20% of an extra coin per Armor; the whole part is sure, the rest a chance
			var extra: float = GameData.BOSS_COIN_PER_ARMOR * player.total_armor()
			gain += floorf(extra) + (1.0 if randf() < extra - floorf(extra) else 0.0)
		player.payday_coins = mini(GameData.PAYDAY_COINS, player.payday_coins + int(gain))
		if player.payday_coins >= GameData.PAYDAY_COINS:
			player.payday_t = GameData.PAYDAY_TIME
			world.spawn_effect("text", player.position + Vector2(0, -50), Color("ffd36b"), 0.0, 1.0, "PAYDAY!", 20)
			world.spawn_effect("ring", player.position, Color("ffd36b"), 90.0, 0.3)
	if (has("ev_close") or has("p_close")) and not e.is_prop and e.position.distance_to(player.position) <= POINT_BLANK:
		player.heal(1.0)


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	var dist: float = e.position.distance_to(player.position)
	var big: bool = has("big_game") and is_big(e)
	if big or (has("p_biggame") and is_big(e)):
		amount *= 1.5
	if has("ev_close") or has("p_close"):  # Close Quarters: up to double damage at point blank
		amount *= 1.0 + clampf(1.0 - dist / RANGE, 0.0, 1.0)
	e.take_damage(amount, kb)
	if big:
		e.apply_stun(0.6)  # elites shrug off half of it, bosses three quarters
	if has("dragon") and dot_roll("dragon"):
		afflict(e, amount * 0.6 / 2.0, 2.0, "dragon")
		spread_dot(e, Color("ff7a2e"))
	if has("concussive") and not e.dead and not e.is_prop:
		e.apply_stun(0.3)
	if has("salt") and not e.dead and not e.is_prop and randf() < 0.15:
		e.apply_stun(0.6)


## Flash Powder: stunned enemies take 20% more damage from the shotgun.
func damage_taken_bonus(e) -> float:
	return 0.2 if has("salt") and e.stun_t > 0.0 else 0.0
