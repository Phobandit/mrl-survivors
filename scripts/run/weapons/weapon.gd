extends Node2D
## Base class for auto-firing weapons. A weapon is a child of the player.
## Stats come from GameData.weapon_stats(id, level, trait tiers taken); traits come from Weapon Trait picks.
## Subclasses override fire() (return false when there was nothing to shoot), or
## _tick(delta) for always-on behavior, and the hooks below to implement traits.
## While a weapon's code runs, World.dmg_source names it, so every hit it causes (including
## burns, zones and death bursts) is credited to its run stats below.

const Projectile = preload("res://scripts/run/projectile.gd")
const Zone = preload("res://scripts/run/zone.gd")
const DOT_SPREAD_RADIUS := 75.0

var id := ""
var level := 1
var traits: Array = []
var event_traits: Array = []  # from Event Chests (GameData.EVENT_TRAITS)
var camp_traits: Array = []   # from Camp Chests (GameData.CAMP_TRAITS, Test Lab); code at the end
var cp := {}                  # camp trait counters and timers
var stats: Dictionary = {}
var player
var world
var cd_timer := 0.3
var priority := false  # a "priority" trait: aim at elites, champions and bosses first
var dot_chances := {}  # trait id -> chance to burn / poison / bleed (see dot_roll)
# Run stats (saved per weapon at the end of the run, see Meta.weapon_stats)
var run_time := 0.0
var run_damage := 0.0
var run_kills := 0
var run_elite_kills := 0
var run_boss_kills := 0
var run_best_hit := 0.0


func setup(p, w, weapon_id: String) -> void:
	player = p
	world = w
	id = weapon_id
	_refresh_stats()


func _refresh_stats() -> void:
	stats = GameData.weapon_stats(id, level, traits.size())  # each trait tier taken adds its stat package


func data() -> Dictionary:
	return stats


func max_level() -> int:
	return GameData.WEAPON_MAX_LEVEL


func has(trait_id: String) -> bool:
	if trait_id in traits or trait_id in event_traits or trait_id in camp_traits:
		return true
	# A hero's weapon trait (GameData.HERO_TRAITS) works only on that hero's starter weapon
	return trait_id in player.hero_traits and id == String(player.hero.get("weapon", ""))


func dmg() -> float:
	return (float(stats["damage"]) + float(player.stats["flat_damage"])) * float(player.stats["might"])


func count() -> int:
	return int(stats.get("count", 1)) + int(player.stats["amount"]) + (int(player.stats["proj_amount"]) if is_projectile() else 0)


## Fires projectiles: the only kind of weapon Ring affixes and Ring uniques affect.
func is_projectile() -> bool:
	return GameData.is_projectile(id)


## Seconds between attacks: the weapon's base interval / (1 + attack speed), floored at 35%.
func interval() -> float:
	return float(stats["interval"]) * float(player.stats["interval"])


func area() -> float:
	return float(player.stats["area"])


## Area Damage stat: x the damage of explosions, shockwaves, zones and bursts.
func area_dmg() -> float:
	return float(player.stats["area_damage"])


## deal() for an area hit (the damage is already base damage; the Area Damage stat is applied here).
func deal_area(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	deal(e, amount * area_dmg(), kb)


func level_up() -> void:
	level = mini(level + 1, max_level())
	_refresh_stats()


## Debug (F12): jump to a level (1..max), keeping the traits.
func set_level(lv: int) -> void:
	level = clampi(lv, 1, max_level())
	_refresh_stats()
	player._recalc()


func add_trait(trait_id: String) -> void:
	if not has(trait_id):
		traits.append(trait_id)
		if GameData.find_trait(id, trait_id).get("priority", false):
			priority = true
		_refresh_stats()  # the tier's stat package


func add_event_trait(trait_id: String) -> void:
	if not has(trait_id):
		event_traits.append(trait_id)


func add_camp_trait(trait_id: String) -> void:
	if not has(trait_id):
		camp_traits.append(trait_id)


## Player stat modifiers granted by this weapon's traits.
func trait_mods() -> Dictionary:
	return {}


## Called when the player dodges (before the dash moves them). dir = dash direction.
func on_dodge(_dir: Vector2) -> void:
	pass


## Called after the player takes a hit (HP or shield).
func on_player_hurt() -> void:
	pass


func _physics_process(delta: float) -> void:
	run_time += delta
	var prev = world.dmg_source
	world.dmg_source = self
	cd_timer -= delta
	if cd_timer <= 0.0:
		cd_timer = interval() * _camp_speed() if fire() else 0.15
	_tick(delta)
	if not camp_traits.is_empty():
		_camp_tick(delta)
	world.dmg_source = prev


func fire() -> bool:
	return true


## Trigger vocabulary (GameData.TRIGGERS): Enemy calls this when something this weapon caused
## happens. A weapon script reacts by defining _on_<event>(e, arg), for example _on_crit(e, amount)
## or _on_applied(e, status). Runs with this weapon as the damage source.
func trigger(event: String, e, arg = null) -> void:
	var m := "_on_" + event
	if has_method(m):
		call(m, e, arg)


var _counts: Dictionary = {}
var _timers: Dictionary = {}


## True on every nth call with the same key (the 5th, 10th...): "every 5th hit" in one line.
func every_n(key: String, n: int) -> bool:
	var c: int = int(_counts.get(key, 0)) + 1
	if c >= n:
		_counts[key] = 0
		return true
	_counts[key] = c
	return false


## True once every `period` seconds when called each frame from _tick(delta): "every 6s".
func every_seconds(key: String, period: float, delta: float) -> bool:
	var t: float = float(_timers.get(key, period)) - delta
	if t <= 0.0:
		_timers[key] = t + period
		return true
	_timers[key] = t
	return false


## A damage multiplier that grows with a player stat: 1 + per_unit x (stat - base), at most `cap`.
## Armor: scaled_by("armor", 0.02) is +2% per point. Projectile speed (guns only, 1.0 = normal):
## scaled_by("proj_speed", 0.5, 1.0) is +50% for every +100% of speed. A weapon asks for it where its
## trait applies the damage; melee weapons have no projectile speed and get 1.0 for it.
func scaled_by(stat: String, per_unit: float, base: float = 0.0, cap: float = INF) -> float:
	if stat == "proj_speed" and not is_projectile():
		return 1.0
	return minf(cap, maxf(0.0, 1.0 + per_unit * (float(player.stats[stat]) - base)))


## Per-frame trait logic (timers, bursts in progress). Runs with this weapon as damage source.
func _tick(_delta: float) -> void:
	pass


## Called by Enemy for every hit this weapon caused. `dealt` is capped at the HP it took away.
func credit(dealt: float, hit: float, e) -> void:
	run_damage += dealt
	if e.is_prop:
		return
	run_best_hit = maxf(run_best_hit, hit)
	if e.dead:
		run_kills += 1
		if e.is_boss:
			run_boss_kills += 1
		elif e.elite:
			run_elite_kills += 1
	if not camp_traits.is_empty():
		_camp_on_hit(e)


## This run's record for Meta.record_run.
func run_record() -> Dictionary:
	return {"id": id, "time": run_time, "damage": run_damage, "kills": run_kills, "elite_kills": run_elite_kills,
		"boss_kills": run_boss_kills, "best_hit": run_best_hit, "level": level, "maxed": level >= max_level(), "traits": traits + event_traits + camp_traits}


## Elites, champions and bosses: what priority traits aim at first.
static func is_big(e) -> bool:
	return not e.is_prop and (e.is_boss or e.elite or e.champion)


## The best target within r of pos, or null (see enemies_near).
func target_near(pos: Vector2, r: float, include_props: bool = true):
	var t := enemies_near(pos, r, include_props)
	return null if t.is_empty() else t[0]


## Burn / poison / bleed traits only take hold some of the time: rolls the trait's
## "dot_chance" (GameData.WEAPONS traits; 1.0 when it has none) plus the player's chance
## bonus for its kind (Virulence for all; Tinderbox, Viper Gland, Barbed Hook... per kind).
func dot_roll(trait_id: String) -> bool:
	if not dot_chances.has(trait_id):
		dot_chances[trait_id] = float(GameData.find_trait(id, trait_id).get("dot_chance", 1.0))
	return randf() < float(dot_chances[trait_id]) + float(player.stats[dot_kind_of(trait_id) + "_chance"])


## "burn", "poison" or "bleed": the kind of damage over time a trait causes.
func dot_kind_of(trait_id: String) -> String:
	return String(GameData.find_trait(id, trait_id).get("dot_kind", "burn"))


## Burns, poisons or bleeds an enemy (the kind trait_id causes) for dps over duration,
## boosted by the player's damage bonus for that kind (Agony for all; Ember Coal... per kind).
## Ring affixes add burn / bleed damage and duration for projectile weapons.
func afflict(e, dps: float, duration: float, trait_id: String) -> void:
	var kind := dot_kind_of(trait_id)
	var kmult := float(player.stats[kind + "_damage"])
	dps *= kmult
	if is_projectile() and kind != "poison":
		dps *= float(player.stats["proj_dot_damage"])
		duration *= float(player.stats["proj_dot_duration"])
	e.apply_dot(dps, duration, kind, kmult)


# --- Ring affixes and uniques (projectile weapons only) -------------------------------------

var shots_fired := 0  # Seeker Rounds: every Nth projectile homes


## Extra critical hit chance this weapon adds to its own hits (Enemy.take_damage adds it to the
## player's). A trait overrides it, for example Flashpoint.
func crit_chance_bonus() -> float:
	return 0.0


## Crit trigger (see trigger). Searing Rounds (ring unique): the target burns for a share of the
## hit. Burn ticks never crit, so this can't loop.
func _on_crit(e, amount: float) -> void:
	if not is_projectile() or not player.stats["u_crit_burn"] or e.is_prop or e.dead:
		return
	var u: Dictionary = GameData.EQUIPMENT_UNIQUES["searing_crits"]
	var dps: float = amount * float(u["burn_pct"]) * float(player.stats["burn_damage"]) * float(player.stats["proj_dot_damage"])
	e.apply_dot(dps, float(u["burn_time"]) * float(player.stats["proj_dot_duration"]), "burn")


## Fork (ring affix): on a projectile's first hit, it may split into two weaker projectiles at
## +-FORK_ANGLE. Forks and chains never fork or chain again, so one shot can't multiply.
func try_fork(p) -> void:
	if not is_projectile() or p.tags.has("ring_child") or p.hit.size() != 1:
		return
	if randf() >= float(player.stats["fork_chance"]):
		return
	for side in [-1.0, 1.0]:
		var q = Projectile.new()
		q.setup(world, p.position, p.velocity.rotated(deg_to_rad(GameData.FORK_ANGLE * side)), p.damage * GameData.FORK_DAMAGE, 1, maxf(p.life, 0.35), p.radius, p.color, p.shape)
		q.weapon = self
		q.knockback = p.knockback * 0.5
		q.hit = p.hit.duplicate()
		q.tags = {"ring_child": true, "forked": true}
		world.add_projectile(q)
	forks += 1


## Chain (ring affix): when a projectile is used up on a hit, it may redirect to one nearby
## enemy it hasn't hit, at CHAIN_DAMAGE of its damage. Returns true if it chained.
func try_chain(p) -> bool:
	if not is_projectile() or p.tags.has("ring_child"):
		return false
	if randf() >= float(player.stats["chain_chance"]):
		return false
	var best = null
	var best_d := GameData.CHAIN_RANGE * GameData.CHAIN_RANGE
	for e in world.query_enemies(p.position, GameData.CHAIN_RANGE):
		if e.dead or e.is_prop or p.hit.has(e.get_instance_id()):
			continue
		var d: float = p.position.distance_squared_to(e.position)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return false
	p.velocity = (best.position - p.position).normalized() * maxf(p.velocity.length(), 300.0)
	p.damage *= GameData.CHAIN_DAMAGE
	p.pierce = 1
	p.life = maxf(p.life, 0.5)
	p.tags["ring_child"] = true
	p.tags["chained"] = true
	chains += 1
	return true


var forks := 0   # counted for tests
var chains := 0


## Marks e so that if it dies while still burning / poisoned, the effect bursts onto every
## enemy around it (which then spread it on in turn, a little weaker each time).
func spread_dot(e, col: Color, strength: float = 1.0) -> void:
	if e.dead or e.is_prop:
		return
	e.set_dot_spread(e.last_dot_kind, {"weapon": self, "color": col, "strength": strength})


# --- Hooks for traits ---------------------------------------------------------------

## All weapon damage goes through here so on-hit traits (crit, slow, bleed...) apply.
func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	e.take_damage(amount, kb)


func on_projectile_hit(_p, _e) -> void:
	pass


func on_projectile_expire(_p) -> void:
	pass


func on_projectile_tick(_p, _delta: float) -> void:
	pass


# --- Helpers ------------------------------------------------------------------------

func spawn_projectile(pos: Vector2, vel: Vector2, damage: float, pierce: int, life: float, r: float, col: Color, shape: int):
	var p = Projectile.new()
	if is_projectile():
		pierce += int(player.stats["proj_pierce"])  # Ring: +1 pierce
	p.setup(world, pos, vel * float(player.stats["proj_speed"]), damage, pierce, life, r, col, shape)
	p.weapon = self
	if is_projectile() and player.stats["u_seeker"]:  # Seeker Rounds: every Nth projectile homes
		shots_fired += 1
		var u: Dictionary = GameData.EQUIPMENT_UNIQUES["seeker"]
		if shots_fired % int(u["every"]) == 0:
			p.homing = maxf(p.homing, float(u["turn"]))
			p.tags["seeker"] = true
	world.add_projectile(p)
	return p


## Damages every enemy within r of pos. Returns how many were hit.
func aoe(pos: Vector2, r: float, amount: float, kb: float = 0.0) -> int:
	var hits := 0
	for e in world.query_enemies(pos, r):
		var diff: Vector2 = e.position - pos
		if not e.dead and diff.length() <= r + e.radius:
			deal_area(e, amount, diff.normalized() * kb)
			hits += 1
	return hits


func spawn_zone(pos: Vector2, r: float, damage: float, tick: float, duration: float, col: Color):
	var z = Zone.new()
	z.weapon = self
	z.position = pos
	z.radius = r
	z.damage = damage
	z.tick = tick
	z.duration = duration
	z.color = col
	world.add_projectile(z)
	return z


## Targets within r of pos (exact distance check), best first: enemies and destructible props
## (unless include_props is false). Props sort as GameData.PROP_TARGET_BIAS times farther away.
func enemies_near(pos: Vector2, r: float, include_props: bool = true) -> Array:
	var out: Array = []
	for e in world.query_enemies(pos, r):
		if not e.dead and (include_props or not e.is_prop) and e.position.distance_to(pos) <= r:
			out.append(e)
	var score := func(e) -> float:
		var d: float = e.position.distance_to(pos)
		if priority and is_big(e):
			return d - 100000.0  # priority traits: big targets before anything else
		return d * GameData.PROP_TARGET_BIAS if e.is_prop else d
	out.sort_custom(func(a, b): return score.call(a) < score.call(b))
	return out


## Marks an enemy to explode on death, runs the hit, and unmarks it if it survived.
func deal_with_death_burst(e, amount: float, kb: Vector2, burst_damage: float, burst_radius: float, col: Color) -> void:
	var old: Dictionary = e.death_burst
	e.death_burst = {"damage": burst_damage, "radius": burst_radius, "color": col, "source": self}
	e.take_damage(amount, kb)
	if not e.dead:
		e.death_burst = old


# --- Camp traits (GameData.CAMP_TRAITS, Test Lab) ---------------------------------------------
# Generic: they work through the damage multiplier below (Enemy.take_damage asks the weapon that
# is dealing the hit), credit() for hits and kills, and the attack interval.

const CAMP_FIRE := Color("ff7a2e")
var siege_zones: Array = []


## Extra "takes more damage" this weapon adds to the damage-taken pool for a hit on e, for a state
## its traits wait for (Shocked, Chilled...). 0.0 unless a weapon overrides it; the pool caps the sum.
func damage_taken_bonus(_e) -> float:
	return 0.0


## Damage multiplier for a hit this weapon is about to deal to e (before crits).
func camp_hit_mult(e) -> float:
	if camp_traits.is_empty() or e.is_prop:
		return 1.0
	var m := 1.0
	if has("cp_bounty") and (e.elite or e.champion or e.camp != null):
		m *= 1.5
	if has("cp_breach") and e.hp >= e.max_hp:
		m *= 1.6
		e.apply_stun(0.4)  # the breach also staggers it
	if has("cp_watch") and float(cp.get("still", 0.0)) >= 1.0:
		m *= 1.5
	if has("cp_duel") and is_instance_valid(cp.get("duel")) and cp.get("duel") == e:
		m *= 1.75
	return m


## Attack interval multiplier from camp traits (below 1 = faster).
func _camp_speed() -> float:
	if camp_traits.is_empty():
		return 1.0
	var k := 1.0
	if has("cp_watch") and float(cp.get("still", 0.0)) >= 1.0:
		k /= 1.3
	if has("cp_duel") and float(cp.get("fast_t", 0.0)) > 0.0:
		k /= 1.3
	return k


func _camp_tick(delta: float) -> void:
	if has("cp_watch"):
		cp["still"] = 0.0 if player.moving else float(cp.get("still", 0.0)) + delta
	if has("cp_duel"):
		cp["fast_t"] = maxf(0.0, float(cp.get("fast_t", 0.0)) - delta)
		cp["pick_t"] = float(cp.get("pick_t", 0.0)) - delta
		if float(cp["pick_t"]) <= 0.0:  # challenge the toughest enemy near you
			cp["pick_t"] = 0.5
			var best = null
			for e in world.query_enemies(player.position, 320.0):
				if not e.dead and not e.is_prop and e.position.distance_to(player.position) <= 320.0 and (best == null or e.max_hp > best.max_hp):
					best = e
			cp["duel"] = best


## A hit (or kill: e.dead) this weapon dealt.
func _camp_on_hit(e) -> void:
	if has("cp_bounty") and e.dead and (e.elite or e.champion or e.camp != null):
		for i in 8:
			spawn_projectile(e.position, Vector2.from_angle(TAU * i / 8.0) * 520.0, dmg() * 0.8, 1, 0.7, 4.0 * area(), Color("ffd36b"), 5)
		cp["bounties"] = int(cp.get("bounties", 0)) + 1
	if has("cp_suppress") and not e.dead:
		var rec: Array = e.get_meta("cp_sup", [0, -9.0])
		if world.time - float(rec[1]) > 1.0:
			rec = [0, world.time]
		rec[0] = int(rec[0]) + 1
		if int(rec[0]) >= 4:
			e.apply_slow(0.4, 2.0)
			e.apply_chill(30.0)
			rec = [0, world.time]
			cp["suppressed"] = int(cp.get("suppressed", 0)) + 1
		e.set_meta("cp_sup", rec)
	if has("cp_siege") and e.dead:
		siege_zones = siege_zones.filter(func(z): return is_instance_valid(z))
		if siege_zones.size() < 10:  # a kill inside burning ground can't flood the map
			siege_zones.append(spawn_zone(e.position, 55.0 * area(), dmg() * 0.2, 0.5, 2.5, CAMP_FIRE))
	if has("cp_bulwark"):
		var cap: float = player.max_hp * 0.2
		if player.shield < cap:
			player.shield = minf(player.shield + 3.0, cap)
	if has("cp_pillage") and e.dead:
		cp["pillage"] = int(cp.get("pillage", 0)) + 1
		if int(cp["pillage"]) % 25 == 0:
			world.spawn_pickup("heal", e.position + Vector2(10, 0), 1)
			world.spawn_pickup("crystal", e.position + Vector2(-10, 0), 3)
		if randf() < 0.1:
			world.spawn_pickup("xp", e.position + Vector2(0, 8), 5)
	if has("cp_duel") and e.dead and cp.get("duel") == e:
		cp["fast_t"] = 5.0
		cp["duel"] = null
		world.spawn_effect("ring", player.position, Color("ffd36b"), 60.0, 0.3)
	if has("cp_keg") and not e.dead:
		cp["keg"] = int(cp.get("keg", 0)) + 1
		if int(cp["keg"]) >= 12:
			cp["keg"] = 0
			_powder_keg(e.position)


func _powder_keg(pos: Vector2) -> void:
	var r := 90.0 * area()
	world.spawn_effect("ring", pos, CAMP_FIRE, r, 0.35)
	world.spawn_effect("bolt", pos, CAMP_FIRE, r * 0.7, 0.25)
	Sfx.play("explode_small")
	cp["kegs"] = int(cp.get("kegs", 0)) + 1
	for o in world.query_enemies(pos, r):
		if not o.dead and not o.is_prop and o.position.distance_to(pos) <= r + o.radius:
			o.apply_dot(dmg() * 0.3, 3.0, "poison")
			deal(o, dmg() * 2.5, (o.position - pos).normalized() * 160.0)
