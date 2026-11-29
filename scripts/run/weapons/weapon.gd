extends Node2D
## Base class for auto-firing weapons. A weapon is a child of the player.
## Stats come from GameData.weapon_stats(id, level); traits are chosen every 3rd level.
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
	stats = GameData.weapon_stats(id, level)


func data() -> Dictionary:
	return stats


func max_level() -> int:
	return GameData.WEAPON_MAX_LEVEL


func has(trait_id: String) -> bool:
	return trait_id in traits or trait_id in event_traits


func dmg() -> float:
	return (float(stats["damage"]) + float(player.stats["flat_damage"])) * float(player.stats["might"])


func count() -> int:
	return int(stats.get("count", 1)) + int(player.stats["amount"])


func cooldown() -> float:
	return float(stats["cooldown"]) * float(player.stats["cooldown"])


func area() -> float:
	return float(player.stats["area"])


func level_up() -> void:
	level = mini(level + 1, max_level())
	stats = GameData.weapon_stats(id, level)


func add_trait(trait_id: String) -> void:
	if not has(trait_id):
		traits.append(trait_id)
		if GameData.find_trait(id, trait_id).get("priority", false):
			priority = true


func add_event_trait(trait_id: String) -> void:
	if not has(trait_id):
		event_traits.append(trait_id)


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
		cd_timer = cooldown() if fire() else 0.15
	_tick(delta)
	world.dmg_source = prev


func fire() -> bool:
	return true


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


## This run's record for Meta.record_run.
func run_record() -> Dictionary:
	return {"id": id, "time": run_time, "damage": run_damage, "kills": run_kills, "elite_kills": run_elite_kills,
		"boss_kills": run_boss_kills, "best_hit": run_best_hit, "level": level, "traits": traits + event_traits}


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
func afflict(e, dps: float, duration: float, trait_id: String) -> void:
	var kind := dot_kind_of(trait_id)
	e.apply_dot(dps * float(player.stats[kind + "_damage"]), duration, kind)


## Marks e so that if it dies while still burning / poisoned, the effect bursts onto every
## enemy around it (which then spread it on in turn, a little weaker each time).
func spread_dot(e, col: Color, strength: float = 1.0) -> void:
	if e.dead or e.is_prop:
		return
	e.dot_spread = {"weapon": self, "color": col, "strength": strength}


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
	p.setup(world, pos, vel * float(player.stats["proj_speed"]), damage, pierce, life, r, col, shape)
	p.weapon = self
	world.add_projectile(p)
	return p


## Damages every enemy within r of pos. Returns how many were hit.
func aoe(pos: Vector2, r: float, amount: float, kb: float = 0.0) -> int:
	var hits := 0
	for e in world.query_enemies(pos, r):
		var diff: Vector2 = e.position - pos
		if not e.dead and diff.length() <= r + e.radius:
			deal(e, amount, diff.normalized() * kb)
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
