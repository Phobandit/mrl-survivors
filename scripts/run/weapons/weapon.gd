extends Node2D
## Base class for auto-firing weapons. A weapon is a child of the player.
## Stats come from GameData.weapon_stats(id, level); traits are chosen every 3rd level.
## Subclasses override fire() (return false when there was nothing to shoot), or
## _physics_process for always-on weapons, and the hooks below to implement traits.

const Projectile = preload("res://scripts/run/projectile.gd")
const Zone = preload("res://scripts/run/zone.gd")

var id := ""
var level := 1
var traits: Array = []
var event_traits: Array = []  # from Event Chests (GameData.EVENT_TRAITS)
var stats: Dictionary = {}
var player
var world
var cd_timer := 0.3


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
	cd_timer -= delta
	if cd_timer <= 0.0:
		cd_timer = cooldown() if fire() else 0.15


func fire() -> bool:
	return true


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
		return d * GameData.PROP_TARGET_BIAS if e.is_prop else d
	out.sort_custom(func(a, b): return score.call(a) < score.call(b))
	return out


## Marks an enemy to explode on death, runs the hit, and unmarks it if it survived.
func deal_with_death_burst(e, amount: float, kb: Vector2, burst_damage: float, burst_radius: float, col: Color) -> void:
	var old: Dictionary = e.death_burst
	e.death_burst = {"damage": burst_damage, "radius": burst_radius, "color": col}
	e.take_damage(amount, kb)
	if not e.dead:
		e.death_burst = old
