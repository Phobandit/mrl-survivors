extends Node2D
## A single run: owns the player, enemies, pickups and spawning, and reports results to Meta.
## Enemy movement, separation and contact damage are processed here in one loop using a
## spatial grid, which is far cheaper than per-enemy physics bodies.

const PlayerScript = preload("res://scripts/run/player.gd")
const CreatureArt = preload("res://scripts/run/creature_art.gd")
const EnemyScript = preload("res://scripts/run/enemy.gd")
const HpCurve = preload("res://scripts/run/hp_curve.gd")
const BossScript = preload("res://scripts/run/boss.gd")
const PropScript = preload("res://scripts/run/prop.gd")
const PickupScript = preload("res://scripts/run/pickup.gd")
const ShrineScript = preload("res://scripts/run/shrine.gd")
const SlashFx = preload("res://scripts/run/slash_fx.gd")
const EffectScript = preload("res://scripts/run/effect.gd")
const BackgroundScript = preload("res://scripts/run/background.gd")
const HudScript = preload("res://scripts/run/hud.gd")

const CELL := 64.0
const MAX_ENEMIES := 320
const MAX_XP_GEMS := 2000
# Gem merging happens only while there are more than GEM_MERGE_MIN_COUNT gems on the floor, and
# only between two gems that are both off screen (camera rect + GEM_MERGE_MARGIN) and in the same
# GEM_MERGE_CELL px grid cell (so at most ~1.4 cells apart). Every GEM_MERGE_EVERY seconds up to
# GEM_MERGE_BASE + excess / GEM_MERGE_EXCESS_DIV merges happen (more gems = faster catch-up).
# MAX_XP_GEMS stays the hard backstop (see spawn_pickup).
const GEM_MERGE_MIN_COUNT := 1500
const GEM_MERGE_EVERY := 0.25
const GEM_MERGE_BASE := 8
const GEM_MERGE_EXCESS_DIV := 20
const GEM_MERGE_MARGIN := 200.0
const GEM_MERGE_CELL := 140.0
const MAX_DAMAGE_NUMBERS := 40
const DESPAWN_MARGIN := 350.0
const HazardScript = preload("res://scripts/run/hazard.gd")
const EventDirector = preload("res://scripts/run/event_director.gd")
const CampDirector = preload("res://scripts/run/camps/camp_director.gd")

var main
var player
var camera: Camera2D
var hud
var enemy_layer: Node2D
var ground_layer: Node2D  # Test Lab: lingering areas, under pickups and enemies
var pickup_layer: Node2D
var projectile_layer: Node2D
var fx_layer: Node2D
var hit_marks := 0        # Test Lab: crossed-cut marks alive (capped)
var shake_amp := 0.0      # Test Lab: camera jolt in pixels, dies away fast

var enemies: Array = []
var pickups: Array = []
var enemy_bullets: Array = []
var burst_depth := 0  # limits death-explosion chain reactions
var shatter_bonus := 0.0   # >0 while a trait makes every hit of a weapon shatter frozen enemies for this bonus
var shock_arcing := false  # true while a Shocked enemy's arc lands: arcs never arc again
var status_blocked := false  # true while a chained / forked projectile hits: no status effects
var trigger_depth := 0      # weapon triggers firing inside triggers: Enemy._emit stops at 3
var status_copy := false     # true while one enemy's statuses are copied to another (Contagion): no Status Duration again
var lightning_strikes := 0   # Stormcaller (ring unique) hits, counted for tests
var grid: Dictionary = {}
var enemies_dirty := false
var time := 0.0
var kills := 0
var crystals_found := 0
var spawn_acc := 0.0
var pack_opened := false
var next_elite := 60.0  # set from the stage in _ready
var next_swarm := 30.0
var pending_levelups := 0
var running := true
var dmg_numbers := 0
var xp_gems := 0
var gem_merge_t := 0.0
var pickup_phase := 0  # which quarter of the resting pickups is checked this step
var burned_count := 0       # enemies set ablaze this run (hero challenges, Meta.record_run)
var guards_killed := 0      # camp guards defeated this run
var goblin_cd := 0.0        # seconds until another Hoarder Goblin may spawn
var goblin_check_t := 0.0
var vault_from: Array = []            # where each waiting one's camp stands
var vault_pending := 0                 # Vault Guardians earned (camps cleared) and waiting to spawn
var vault_earned := {}                 # camp size id -> true once its Vault Guardian was earned
var vault_elite = null                  # the live Vault Guardian, if any
var vault_spawned := 0                  # this run (tests)
var gems_merged := 0 # offscreen gems folded into neighbours this run (tests)
var prop_count := 0
var guard_count := 0  # camp guards alive: like props, they don't count toward MAX_ENEMIES
var prop_t := 0.0
var props_broken := 0
var pending_splits: Array = []  # slimes to split next frame (see _spawn_splits)
var ability_uses := {}  # enemy ability id -> times used this run (for tests and tuning)
var damage_dealt := 0.0  # all damage the player dealt this run (for tests and tuning)
var damage_log = null        # balance bot only: {weapon id: damage dealt} when set to a Dictionary
var dmg_source = null    # the weapon whose code is running now: hits are credited to it
var elite_kills := 0
var boss_kills := 0
var tokens_found := {}  # banner currency id -> amount collected this run
var powerups_taken := {}  # power-up id -> shrines of that kind used
var shrines: Array = []   # shrines on the map (unused, or used and crumbling)
var shrines_spawned := 0
var shrines_rolled := 0   # how many the run's shrine roll gave (roll_shrine_count)
var game_mode := "standard"  # GameData.GAME_MODES id, set by Main before the run starts
var mode: Dictionary = {}     # that GAME_MODES entry: test-mode rules will read from here
var stage_id := "meadow"
var stage: Dictionary = {}     # GameData.STAGES entry: enemies, boss, difficulty, look
var boss_def: Dictionary = {}  # GameData.BOSSES entry for this stage's boss
var boss = null
var boss_spawned := false
var boss_defeated := false
var victory_timer := 0.0
var events                         # EventDirector: map events (see event_site.gd)
var camps = null                   # CampDirector in modes with "camps", else null
var obstacles = null               # its solid walls / buildings (camps/obstacles.gd), else null
var park = null                    # the park props' footprints (park_solids.gd): walking only
var wall_hits := 0                 # shots (yours and enemies') stopped by camp walls (tests)
var pending_rewards: Array = []    # Event / Camp Chest picks waiting to be shown: {"kind", "options": [{"weapon", "trait", "kind"}], plus "weapon" / "trait" of the first option}
var reward_open := false
const Chests = preload("res://scripts/run/chests.gd")
var event_traits_taken: Array = []  # event trait ids claimed this run
var consumables_used := {}       # id -> times used this run
var consumables_brought := {}    # id -> how many this run carries (filled on first look)
var offer: Array = []            # the level-up cards on screen now
# Debug tuning (F12 > Tuning; this run only, never saved): per enemy type a base HP and a spawn
# weight that replace the data's. They apply to enemies spawned from then on. (Enemy health over
# time is the saved curve in F12 > Health, see hp_curve.gd.)
var debug_rate_mult := 1.0            # multiplies the steady spawn rate (enemies per second; packs per second in pack mode)
var debug_density := 1.0              # pack mode: multiplies the map's density (pack sizes)
var debug_pack_spread := 70.0         # pack mode: how far round its spot a pack's members land (px)
var debug_enemy_pack := {}            # enemy id -> [min, max] pack size override (pack mode)
var debug_enemy_hp := {}              # enemy id -> base HP override
var debug_enemy_weight := {}          # enemy id -> spawn weight override (0 stops it spawning)
# Weapon rewards: picks waiting to show, {"kind": "new" (a new
# weapon, from an Outpost) or "level" (a weapon level, from a Camp, Stronghold or event), "source"}.
var weapon_reward_queue: Array = []
var weapon_reward_open := false  # a weapon reward pick is on screen (its cards are `offer`)
var weapon_rewards_taken := 0
var outposts_rewarded := 0       # Outposts that offered a new weapon
var trait_queue: Array = []      # Weapon Trait picks waiting among the level-ups: "chest" (a Trait Chest)
var trait_chests_opened := 0
# Tiered chests (GAME_MODES "tier_chests", scripts/run/chests.gd): chests waiting to open (by
# source), and the chest window on screen.
var tier_chests := false
var camp_sections := false        # GAME_MODES "camp_sections": shaped, gated camps (camps/camp_shapes.gd)
var chest_queue: Array = []
var chest_open := false
var chest_view: Dictionary = {}  # {"stage": "cards" / "currency" / "result", "tier", "source", "rows"}
var trait_pity := false          # the last Garrison chest had no weapon trait card


func _exit_tree() -> void:
	if GameData.paths_owner == get_instance_id():
		GameData.paths_on = false


func _ready() -> void:
	if not GameData.GAME_MODES.has(game_mode):
		game_mode = "standard"
	mode = GameData.GAME_MODES[game_mode]
	tier_chests = bool(mode.get("tier_chests", false))
	camp_sections = bool(mode.get("camp_sections", false))
	GameData.paths_on = bool(mode.get("weapon_paths", false))  # cleared again in _exit_tree
	GameData.paths_owner = get_instance_id()
	stage_id =Meta.selected_stage if Meta.is_stage_unlocked(Meta.selected_stage) else "meadow"
	stage = GameData.STAGES[stage_id]
	boss_def = GameData.BOSSES[stage["boss"]]
	next_elite = float(stage["elite_interval"])
	var bg = BackgroundScript.new()
	park = bg.solids
	bg.stage = stage
	add_child(bg)
	ground_layer = _layer(0)  # added first, so pickups draw over it
	pickup_layer = _layer(0)
	enemy_layer = _layer(1)
	player = PlayerScript.new()
	player.z_index = 2
	add_child(player)
	projectile_layer = _layer(3)
	fx_layer = _layer(4)
	player.setup(self, Meta.selected_hero)
	bg.target = player

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	player.add_child(camera)
	camera.make_current()

	_bake_art()
	# Soft dark edges over the world, under the HUD
	var vignette := CanvasLayer.new()
	vignette.layer = 5
	add_child(vignette)
	var vig_rect := TextureRect.new()
	vig_rect.texture = CreatureArt.vignette_texture()
	vig_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig_rect.stretch_mode = TextureRect.STRETCH_SCALE
	vig_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.add_child(vig_rect)

	hud = HudScript.new()
	add_child(hud)
	hud.setup(self)
	events = EventDirector.new()
	events.world = self
	add_child(events)
	hud.show_banner(Loc.t("%s: survive until %s, then defeat %s!") % [stage["name"], _fmt(GameData.RUN_LENGTH), boss_def["name"]])
	if mode.get("camps", false):  # placed first: props, shrines and events keep clear of them
		camps = CampDirector.new()
		camps.world = self
		add_child(camps)
		obstacles = camps.obstacles
		camps.place_camps()
	# Start with some props nearby, a few already in view.
	for i in 9:
		var pp: Vector2 = player.position + Vector2.from_angle(randf() * TAU) * randf_range(220.0, 1100.0)
		if is_clear(pp, 40.0):
			spawn_prop(_pick_prop(), pp)
	_place_shrines()


## False if pos (with a margin r) lands on a camp: random props, shrines and events skip it.
func is_clear(pos: Vector2, r: float) -> bool:
	return camps == null or not camps.blocked(pos, r)


## Each enemy type is drawn once into a shared texture (first run of the session only); enemies
## that spawned meanwhile were drawn shape by shape, so they redraw from the texture now.
func _bake_art() -> void:
	await CreatureArt.bake(self)
	for e in enemies:
		if is_instance_valid(e):
			e.queue_redraw()
	for p in pickups:  # XP gems and crystals use the baked art too
		if is_instance_valid(p):
			p.queue_redraw()


func _layer(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	add_child(n)
	return n


func _fmt(t: float) -> String:
	return preload("res://scripts/ui/ui.gd").fmt_time(t)


func _physics_process(delta: float) -> void:
	if not running:
		return
	time += delta
	if boss_defeated:
		victory_timer -= delta
		if victory_timer <= 0.0:
			_end_run(true)
			return
	elif not boss_spawned and time >= GameData.RUN_LENGTH:
		_spawn_boss()
	if not pending_splits.is_empty():
		_spawn_splits()
	if enemies_dirty:
		_compact_enemies()
	_rebuild_grid()
	if not boss_defeated:
		_update_spawning(delta)
		_update_props(delta)
		events.update(delta)
	if camps != null:
		camps.update(delta)
	_update_enemies(delta)
	if running:
		_update_shrines(delta)
	if running:
		_update_pickups(delta)


# --- Spatial grid -----------------------------------------------------------------

func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func _rebuild_grid() -> void:
	grid.clear()
	for e in enemies:
		var c := _cell(e.position)
		if grid.has(c):
			grid[c].append(e)
		else:
			grid[c] = [e]


## Living enemies in grid cells overlapping the square around pos (caller does exact checks).
## The search is padded by the largest enemy radius (the boss) so big bodies are never missed.
func query_enemies(pos: Vector2, r: float) -> Array:
	r += GameData.MAX_BOSS_RADIUS
	var out: Array = []
	var c0 := _cell(pos - Vector2(r, r))
	var c1 := _cell(pos + Vector2(r, r))
	for x in range(c0.x, c1.x + 1):
		for y in range(c0.y, c1.y + 1):
			var bucket = grid.get(Vector2i(x, y))
			if bucket == null:
				continue
			for e in bucket:
				if not e.dead:
					out.append(e)
	return out


## Nearest thing for a weapon to aim at within max_r: enemies, and (unless include_props is
## false) destructible props. Props count as GameData.PROP_TARGET_BIAS times farther away than
## they are, so an enemy at a similar distance is chosen first.
func nearest_enemy(pos: Vector2, max_r: float, include_props: bool = true):
	var best = null
	var best_score := INF
	var max_sq := max_r * max_r
	var bias_sq := GameData.PROP_TARGET_BIAS * GameData.PROP_TARGET_BIAS
	for e in enemies:
		if e.dead or (e.is_prop and not include_props):
			continue
		var d: float = pos.distance_squared_to(e.position)
		if d > max_sq:
			continue
		var score: float = d * bias_sq if e.is_prop else d
		if score < best_score:
			best_score = score
			best = e
	return best


func _compact_enemies() -> void:
	var alive: Array = []
	for e in enemies:
		if e.dead:
			e.queue_free()
		else:
			alive.append(e)
	enemies = alive
	enemies_dirty = false


# --- Spawning ---------------------------------------------------------------------

func _spawn_radius() -> float:
	var view := get_viewport_rect().size / camera.zoom
	return view.length() * 0.5 + 40.0


## True while pos is on screen (plus a margin). The animated status effects only redraw then.
func is_on_screen(pos: Vector2, margin: float = 80.0) -> bool:
	var half := get_viewport_rect().size / camera.zoom * 0.5
	var d: Vector2 = pos - player.position
	return absf(d.x) <= half.x + margin and absf(d.y) <= half.y + margin


func _spawn_pos() -> Vector2:
	return player.position + Vector2.from_angle(randf() * TAU) * _spawn_radius()


func _pick_type(strongest: bool = false, at_time: float = -1.0) -> String:
	var t := time if at_time < 0.0 else at_time
	var ids: Array = []
	var weights: Array = []
	var total := 0.0
	var roster: Array = stage["enemies"]
	var best_id: String = roster[0]
	var best_hp := -1.0
	for id in roster:
		var d: Dictionary = GameData.ENEMIES[id]
		if t < d["from"] or t > d["until"]:
			continue
		ids.append(id)
		var wt: float = float(debug_enemy_weight.get(id, d["weight"]))
		weights.append(wt)
		total += wt
		if d["hp"] > best_hp:
			best_hp = d["hp"]
			best_id = id
	if strongest or ids.is_empty():
		return best_id
	var roll := randf() * total
	for i in ids.size():
		roll -= weights[i]
		if roll <= 0.0:
			return ids[i]
	return ids[-1]


## Enemy health multiplier at this moment: the stage's hp_mult times the run's health curve
## (scripts/run/hp_curve.gd, edited in F12 > Health; it already includes the old 0.7 base scale).
func _hp_mult(at_time: float = -1.0) -> float:
	var t := time if at_time < 0.0 else at_time
	return float(stage["hp_mult"]) * GameData.HP_BASELINE_SCALE * HpCurve.normal_at(t)


## The extra health multiplier for modified enemies (elites, champions, Vault Guardians, Warchiefs; not
## the stage boss), on top of `_hp_mult`.
func mod_hp_mult(at_time: float = -1.0) -> float:
	return HpCurve.modified_at(time if at_time < 0.0 else at_time)


## Enemy damage multiplier at this moment: the stage's damage_mult, growing by 100% every
## "damage_growth" seconds when the stage sets one (enemies hit harder as the night goes on).
func damage_scale() -> float:
	var growth := float(stage.get("damage_growth", 0.0))
	return float(stage.get("damage_mult", 1.0)) * (1.0 + (time / growth if growth > 0.0 else 0.0))


## Early-run spawn damping: SPAWN_RAMP_START at 0:00, rising linearly to 1.0 at SPAWN_RAMP_TIME.
func _spawn_ramp() -> float:
	return lerpf(GameData.SPAWN_RAMP_START, 1.0, clampf(time / GameData.SPAWN_RAMP_TIME, 0.0, 1.0))


## True when the steady spawns arrive in packs (GAME_MODES "pack_spawns": Test Lab).
func pack_mode() -> bool:
	return bool(mode.get("pack_spawns", false))


## Steady spawning: enemies per second, or packs per second in pack mode (the F12 > Tuning rate
## multiplier included).
func spawn_rate() -> float:
	var rate := (1.0 + time / GameData.SPAWN_GROWTH_TIME) * float(stage["spawn_mult"]) * _spawn_ramp() * GameData.SPAWN_COUNT_SCALE
	if boss_spawned:
		rate = (1.0 + GameData.RUN_LENGTH / GameData.SPAWN_GROWTH_TIME) * float(stage["spawn_mult"]) * float(boss_def["spawn_rate_mult"]) * GameData.SPAWN_COUNT_SCALE
	if pack_mode():
		rate = maxf(rate / GameData.PACK_RATE_DIVISOR, GameData.PACK_MIN_RATE)  # early on, don't wait ~30 s for a pack
	return rate * GameData.SPAWN_RATE_SCALE * debug_rate_mult


## The map's density: scales every pack's size (1.0 = normal; a hard mode or map modifier raises it).
func map_density() -> float:
	return float(stage.get("density", 1.0)) * debug_density


## A pack of this type: its [min, max] rolled, times the map's density, at least one.
func roll_pack_size(type_id: String) -> int:
	var range_: Array = debug_enemy_pack.get(type_id, GameData.ENEMY_PACKS.get(type_id, [1, 1]))
	return maxi(1, roundi(float(randi_range(int(range_[0]), int(range_[1]))) * map_density()))


## `n` enemies of one type arriving together in a loose group round one spot just off screen.
func _spawn_pack(type_id: String, n: int) -> void:
	var center := _spawn_pos()
	for i in n:
		if wave_count() >= MAX_ENEMIES:
			break
		var off := Vector2.ZERO if i == 0 else Vector2.from_angle(randf() * TAU) * sqrt(randf()) * debug_pack_spread
		spawn_enemy(type_id, center + off, false)


func _update_spawning(delta: float) -> void:
	if pack_mode() and not pack_opened:  # the first pack is nearly due at the start (feedback 97)
		pack_opened = true
		spawn_acc = GameData.PACK_OPENING_ACC
	spawn_acc += spawn_rate() * delta
	while spawn_acc >= 1.0:
		spawn_acc -= 1.0
		if wave_count() < MAX_ENEMIES:
			if pack_mode():
				var type_id := _pick_type()
				_spawn_pack(type_id, roll_pack_size(type_id))
			else:
				spawn_enemy(_pick_type(), _spawn_pos(), false)
	if boss_spawned:
		return  # no swarms or elites during the boss fight
	_update_goblin_spawner(delta)
	_update_vault(delta)
	if time >= next_swarm:
		next_swarm += float(stage["swarm_interval"])
		_spawn_swarm()
	if time >= next_elite:
		next_elite += float(stage["elite_interval"])
		spawn_enemy(_pick_type(true), _spawn_pos(), true)
		hud.show_banner("An elite foe approaches!", "warning")


## The Vault Guardian (GameData.VAULT_*): earned by clearing each size's chosen camp (see
## `earn_vault_elite`), one at a time, and despawns when its time runs out. A kill drops a Trait
## Chest (on_enemy_killed).
func _update_vault(delta: float) -> void:
	if vault_elite != null:
		if not is_instance_valid(vault_elite) or vault_elite.dead:
			vault_elite = null
		else:
			vault_elite.vault_t -= delta
			if vault_elite.vault_t <= 0.0:
				var v = vault_elite
				vault_elite = null
				v.dead = true
				v.visible = false
				enemies_dirty = true
				spawn_effect("ring", v.position, GameData.VAULT_COLOR, 80.0, 0.5)
				hud.show_banner("The Vault Guardian slipped away.", "warning")
		return
	if vault_pending <= 0:
		return
	vault_pending -= 1
	spawn_vault_elite(_vault_pos(Vector2.INF if vault_from.is_empty() else vault_from.pop_front()))


## The camp of size sid that carries the Vault Guardian was just cleared: one is earned, once per
## size (it spawns as soon as none is alive).
func earn_vault_elite(sid: String, from: Vector2 = Vector2.INF) -> void:
	if vault_earned.has(sid):
		return
	vault_earned[sid] = true
	vault_pending += 1
	vault_from.append(from)


## A spawn spot on the far side of the player from the camp at `from`, outside every camp.
func _vault_pos(from: Vector2) -> Vector2:
	if from == Vector2.INF:
		return _spawn_pos()
	var away := from.direction_to(player.position)
	var best: Vector2 = player.position + away * _spawn_radius()
	for i in 12:
		var p: Vector2 = player.position + away.rotated(randf_range(-0.7, 0.7)) * _spawn_radius()
		if camps == null or not camps.blocked(p, 120.0):
			return p
	return best


func spawn_vault_elite(pos: Vector2):
	var e = spawn_enemy(_pick_type(true), pos, true)
	e.make_vault()
	vault_elite = e
	vault_spawned += 1
	hud.show_vault_alert()
	return e


func _spawn_swarm() -> void:
	var n := maxi(2, roundi((14 + int(time / 15.0)) * _spawn_ramp() * GameData.SPAWN_COUNT_SCALE))
	var type_id := _pick_type()
	var r := _spawn_radius() * 0.85
	for i in n:
		if wave_count() + prop_count >= MAX_ENEMIES + 60:
			break
		spawn_enemy(type_id, player.position + Vector2.from_angle(TAU * i / n) * r, false)
	hud.show_banner("You are surrounded!", "warning")


func _spawn_boss() -> void:
	boss_spawned = true
	events.on_boss_spawned()
	boss = BossScript.new()
	boss.setup_boss(self, boss_def)
	boss.position = _spawn_pos()
	enemy_layer.add_child(boss)
	enemies.append(boss)
	hud.show_banner(Loc.t("%s has arrived!") % boss_def["name"], "boss")
	hud.show_boss_bar(boss_def["name"])


## Boss attack hazards (meteor targets, lava): drawn on the ground layer under enemies.
func spawn_hazard(pos: Vector2, r: float, delay: float, damage: float, dps: float = 0.0, duration: float = 0.0, color: Color = Color("ff6a2e"), chill: float = 0.0) -> void:
	var h = HazardScript.new()
	h.chill = chill
	h.world = self
	h.position = pos
	h.radius = r
	h.delay = delay
	h.damage = damage
	h.dps = dps
	h.duration = duration
	h.color = color
	pickup_layer.add_child(h)


func on_boss_enraged() -> void:
	hud.show_banner(Loc.t("%s is enraged!") % boss_def["name"], "boss_roar")
	spawn_effect("ring", boss.position, Color("ff3b3b"), 220.0, 0.6)


func _on_boss_defeated(b) -> void:
	boss_defeated = true
	victory_timer = 3.0
	hud.show_banner(Loc.t("%s is vanquished!") % boss_def["name"], "explosion")
	for i in 4:
		spawn_effect("ring", b.position, Color("ffd36b"), 120.0 + i * 90.0, 0.5 + i * 0.25)
	for i in GameData.BOSS_CRYSTALS:
		spawn_pickup("crystal", b.position + Vector2.from_angle(TAU * i / float(GameData.BOSS_CRYSTALS)) * 40.0, 1)
	# Higher-tier currency is a chance, not a given: each unit rolls VICTORY_TOKEN_CHANCE.
	var prizes: Dictionary = stage["victory_tokens"]
	for k in prizes:
		if GameData.drops_currency(k):
			var n := 0
			for i in int(prizes[k]):
				if randf() < GameData.VICTORY_TOKEN_CHANCE:
					n += 1
			if n > 0:
				_add_token(k, n)
	# The night ends: every remaining enemy crumbles.
	for e in enemies:
		if not e.dead and not e.is_prop:
			e.take_damage(e.hp + 1.0)


# --- Destructible props ------------------------------------------------------------------

func _pick_prop() -> String:
	var weights := {}
	for id in GameData.PROPS:
		weights[id] = GameData.PROPS[id]["weight"]
	return GameData.roll_weighted(weights)


func spawn_prop(type_id: String, pos: Vector2) -> void:
	var p = PropScript.new()
	p.setup_prop(self, type_id, 1.0 + time / 300.0)
	p.position = pos
	pickup_layer.add_child(p)  # drawn on the ground layer, under enemies
	enemies.append(p)
	prop_count += 1


## Keeps a handful of props around the player, spawning new ones just out of view.
func _update_props(delta: float) -> void:
	prop_t -= delta
	if prop_t > 0.0:
		return
	prop_t = GameData.PROP_RESPAWN_EVERY
	if prop_count < GameData.PROP_MAX:
		var r := _spawn_radius()
		var pp: Vector2 = player.position + Vector2.from_angle(randf() * TAU) * randf_range(r + 40.0, r + 600.0)
		if is_clear(pp, 40.0):
			spawn_prop(_pick_prop(), pp)


func _break_prop(e) -> void:
	prop_count -= 1
	props_broken += 1
	Sfx.play("break")
	var d: Dictionary = GameData.PROPS[e.type_id]
	world_scatter_xp(e.position, randi_range(d["xp"][0], d["xp"][1]))
	var crystals := randi_range(d["crystals"][0], d["crystals"][1])
	if crystals > 0:
		spawn_pickup("crystal", e.position + Vector2(randf_range(-12, 12), randf_range(-12, 12)), crystals)
	if randf() < float(d["heal"]):
		spawn_pickup("heal", e.position + Vector2(10, 6), 1)
	if randf() < float(d.get("token", 0.0)):
		spawn_token(e.position + Vector2(8, -10), ["silver_sigil", "silver_key"].filter(GameData.drops_currency).pick_random())
	for i in 5:  # splinters
		spawn_effect("ring", e.position + Vector2.from_angle(randf() * TAU) * e.radius * 0.6, Color("e8c07a"), 6.0, 0.25)


## Splits an XP total into a few gems scattered around pos.
func world_scatter_xp(pos: Vector2, total: int) -> void:
	while total > 0:
		var v := mini(total, randi_range(1, 3))
		total -= v
		spawn_pickup("xp", pos + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 22.0), v)


## A banner currency pickup (Silver Sigil / Silver Key ...).
func spawn_token(pos: Vector2, currency_id: String) -> void:
	spawn_pickup("token", pos, 1, currency_id)


func _add_token(currency_id: String, amount: int) -> void:
	tokens_found[currency_id] = int(tokens_found.get(currency_id, 0)) + amount
	var c: Dictionary = GameData.CURRENCIES[currency_id]
	spawn_effect("text", player.position + Vector2(0, -48), c["color"], 0.0, 1.4, "+" + GameData.currency_text(currency_id, amount), 17)


# --- Shrines -------------------------------------------------------------------------------

## Places a shrine granting power-up id (random by POWERUP_WEIGHTS unless given) at pos.
func spawn_shrine(pos: Vector2, id: String = ""):
	if id == "":
		id = GameData.roll_weighted(GameData.POWERUP_WEIGHTS)
	var s = ShrineScript.new()
	s.pid = id
	s.position = pos
	pickup_layer.add_child(s)  # on the ground, under enemies
	shrines.append(s)
	shrines_spawned += 1
	return s


func unused_shrines() -> int:
	return shrines.filter(func(s): return not s.used).size()


## How many shrines this run gets: a chain of rolls, the first at SHRINE_CHAIN_FIRST, each next
## at SHRINE_CHAIN_DECAY times the last, stopping at the first miss (at most SHRINE_MAX).
static func roll_shrine_count() -> int:
	var n := 0
	var p: float = GameData.SHRINE_CHAIN_FIRST
	while n < GameData.SHRINE_MAX and randf() < p:
		n += 1
		p *= GameData.SHRINE_CHAIN_DECAY
	return n


## The run's shrines, all placed now (see GameData shrine notes): a random number of them
## (roll_shrine_count), their kinds by POWERUP_WEIGHTS without repeats until every kind has
## appeared, in shuffled slices around the spawn point, kept SHRINE_SPACING apart; the first
## lands close to the start.
func _place_shrines() -> void:
	var n := roll_shrine_count()
	shrines_rolled = n
	if n == 0:
		return
	var kinds: Array = []
	var pool: Dictionary = GameData.POWERUP_WEIGHTS.duplicate()
	while kinds.size() < n:
		if pool.is_empty():
			pool = GameData.POWERUP_WEIGHTS.duplicate()
		var id: String = GameData.roll_weighted(pool)
		pool.erase(id)
		kinds.append(id)
	var slices: Array = range(n)
	slices.shuffle()
	var origin: Vector2 = player.position
	var placed: Array = []
	for i in n:
		var dist: Array = GameData.SHRINE_FIRST_DIST if i == 0 else GameData.SHRINE_DIST
		var pos := origin
		var best_gap := -1.0
		for attempt in 40:  # the spot in this slice furthest from the others wins if none is clear
			var a: float = (float(slices[i]) + randf()) * TAU / n
			var lo: float = dist[0]
			var hi: float = dist[1]
			var r := sqrt(randf_range(lo * lo, hi * hi))  # even spread over the ring's area
			var cand: Vector2 = origin + Vector2.from_angle(a) * r
			var gap := INF
			for q in placed:
				gap = minf(gap, cand.distance_to(q))
			if not is_clear(cand, 120.0):
				gap = -1.0 + randf() * 0.5  # on a camp: only if nothing better turns up
			if gap > best_gap:
				best_gap = gap
				pos = cand
			if gap >= GameData.SHRINE_SPACING:
				break
		placed.append(pos)
		spawn_shrine(pos, kinds[i])


## Animates shrines, uses one the hero touches and clears away spent ones once they crumble.
## Shrines are never added or brought back during a run.
func _update_shrines(delta: float) -> void:
	var ppos: Vector2 = player.position
	for s in shrines.duplicate():
		s.update(delta)
		if not s.used and s.position.distance_to(ppos) < GameData.SHRINE_RADIUS + player.radius:
			use_shrine(s)
			if not running:
				return
		if s.gone:
			shrines.erase(s)
			s.queue_free()


## The hero touched shrine s: its power-up takes effect and the shrine goes dark.
func use_shrine(s) -> void:
	s.use()
	var def: Dictionary = GameData.POWERUPS[s.pid]
	powerups_taken[s.pid] = int(powerups_taken.get(s.pid, 0)) + 1
	spawn_effect("text", player.position + Vector2(0, -34), def["color"], 0.0, 1.4, def["name"] + "!", 18)
	spawn_effect("ring", s.position + Vector2(0, -20), def["color"], 90.0, 0.5)
	spawn_effect("ring", player.position, def["color"], 70.0, 0.4)
	player.apply_powerup(s.pid)


## Enemies that count toward the caps: everything but props and camp guards.
func wave_count() -> int:
	return enemies.size() - prop_count - guard_count


func spawn_enemy(type_id: String, pos: Vector2, elite: bool, hp_mult := -1.0):
	var e = EnemyScript.new()
	e.setup(self, type_id, _hp_mult() if hp_mult < 0.0 else hp_mult, elite)
	e.position = pos
	enemy_layer.add_child(e)
	enemies.append(e)
	return e


## Slimes that split on death: queued in on_enemy_killed and spawned at the start of the next
## frame (never while the enemy list is being iterated).
func _spawn_splits() -> void:
	var queued := pending_splits
	pending_splits = []
	for s in queued:
		if wave_count() >= MAX_ENEMIES + 60:
			return
		ability_uses["split"] = int(ability_uses.get("split", 0)) + 1
		var n: int = s["count"]
		for i in n:
			var pos: Vector2 = s["pos"] + Vector2.from_angle(TAU * i / n + randf()) * 14.0
			var m = spawn_enemy(s["type"], pos, false)
			m.mini = true
			m.max_hp = maxf(1.0, float(s["max_hp"]) * (0.2 if s["elite"] else 0.35))
			m.hp = m.max_hp
			m.radius *= 1.0 if s["elite"] else 0.65
			m.speed *= 1.15
			m.xp = 0
			m.knock = Vector2.from_angle(TAU * i / n) * 220.0  # pop apart
			m.queue_redraw()


# --- Enemy update -------------------------------------------------------------------

func _update_enemies(delta: float) -> void:
	var ppos: Vector2 = player.position
	var pr: float = player.radius
	var despawn_r := _spawn_radius() + DESPAWN_MARGIN
	var decay := maxf(0.0, 1.0 - 8.0 * delta)
	for e in enemies:
		if e.dead:
			continue
		e.status_tick(delta)
		if e.dead:
			continue
		var epos: Vector2 = e.position
		var to_p := ppos - epos
		var d := to_p.length()
		if e.is_prop:
			if d > despawn_r + 1200.0:  # left far behind: quietly remove so new ones spawn ahead
				e.dead = true
				e.visible = false
				enemies_dirty = true
				prop_count -= 1
			continue
		if e.is_goblin:
			_update_goblin(e, delta, to_p, d, despawn_r)
			continue
		if e.custom_move:
			if d < e.radius + pr and e.can_touch():
				player.take_damage(e.hit_damage())
				if not running:
					return
			continue
		if e.summon_t > 0.0:  # Blood Ritual: still being summoned in, so it neither moves nor hits
			e.summon_t -= delta
			if e.summon_t <= 0.0:
				e.modulate = Color.WHITE
			e.queue_redraw()
			continue
		var vel := Vector2.ZERO
		if e.flee_t > 0.0:  # a routed guard: runs from the hero, then quietly vanishes
			e.flee_t -= delta
			if e.flee_t <= 0.0:
				e.dead = true
				e.visible = false
				enemies_dirty = true
				spawn_effect("ring", e.position, e.color, e.radius * 2.0, 0.3)
				continue
			vel = -to_p / maxf(d, 0.001) * float(e.speed) * 1.3 * e.move_mult()
		elif e.camp != null and e.camp.state != "alert":
			vel = _guard_walk(e, epos, delta)  # a calm guard: patrols, or walks home after a leash
		elif e.ability != "" and e.ability_tick(delta, to_p, d):
			vel = e.ab_vel        # winding up, dashing, leaping or blinking
			epos = e.position     # a leap or blink may have moved it
		elif d > 0.001:
			var goal: Vector2 = ppos
			if camps != null:  # past camp walls via their gates (camp.gd steer)
				goal = camps.steer(epos, goal)
			if park != null:   # round park props (park_solids.gd)
				goal = park.around(epos, goal, e.radius)
			var to_g := goal - epos
			vel = to_g.normalized() * float(e.speed) * e.move_mult() if to_g.length_squared() > 1.0 else Vector2.ZERO
		if e.event_steer and e.event_owner != null:  # marked, twin and guard enemies: their event steers them
			vel = e.event_owner.steer_enemy(e, vel, to_p, d)
		# Soft separation against enemies sharing this grid cell.
		var push := Vector2.ZERO
		var bucket = grid.get(_cell(epos))
		if bucket != null:
			var er: float = e.radius
			for o in bucket:
				if o == e:
					continue
				var diff: Vector2 = epos - o.position
				var min_d: float = er + o.radius
				var dist_sq := diff.length_squared()
				if dist_sq < min_d * min_d and dist_sq > 0.0001:
					var dist := sqrt(dist_sq)
					push += diff / dist * (min_d - dist)
		e.position = epos + vel * delta + push * 0.3 + e.knock * delta
		if obstacles != null:
			e.position = obstacles.resolve(e.position, e.radius)
		if park != null:
			e.position = park.resolve(e.position, e.radius)
		e.knock *= decay
		e.face_toward(vel.x)
		e.animate(delta)
		if d < e.radius + pr and e.can_touch():
			player.take_damage(e.hit_damage())
			if not running:
				return
		elif d > despawn_r and e.camp == null and not e.event_steer:  # guards stay at their camp
			e.position = _spawn_pos()


# --- Hoarder Goblin ------------------------------------------------------------------
# A skittish thief (GameData.GOBLIN_*): it gathers XP gems off screen into its sack (sack_xp /
# sack_count on the enemy) and drops exactly that XP when it dies. Its gems leave the pickup list,
# so the Magnet cannot pull them out of it, and it never despawns while carrying any.

## Every GOBLIN_CHECK_EVERY seconds (once its cooldown is over, and fewer than GOBLIN_MAX_ALIVE
## live): looks for an off-screen square holding GOBLIN_CLUSTER_GEMS or more gems and spawns one
## near the fullest, also off screen.
func _update_goblin_spawner(delta: float) -> void:
	goblin_cd -= delta
	goblin_check_t -= delta
	if goblin_cd > 0.0 or goblin_check_t > 0.0:
		return
	goblin_check_t = GameData.GOBLIN_CHECK_EVERY
	var alive := 0
	for e in enemies:
		if e.is_goblin and not e.dead:
			alive += 1
	if alive >= GameData.GOBLIN_MAX_ALIVE or xp_gems < GameData.GOBLIN_CLUSTER_GEMS:
		return
	var cells := {}  # Vector2i -> [gem count, sum of positions]
	for p in pickups:
		if p.kind != "xp" or p.attracted or is_on_screen(p.position, 0.0):
			continue
		var cell := Vector2i((p.position / GameData.GOBLIN_CLUSTER_CELL).floor())
		var c = cells.get(cell)
		if c == null:
			cells[cell] = [1, p.position]
		else:
			c[0] += 1
			c[1] += p.position
	var best = null
	for c in cells.values():
		if c[0] >= GameData.GOBLIN_CLUSTER_GEMS and (best == null or c[0] > best[0]):
			best = c
	if best == null:
		return
	var centre: Vector2 = best[1] / float(best[0])
	for i in 8:
		var pos := centre + Vector2.from_angle(randf() * TAU) * randf_range(60.0, GameData.GOBLIN_SPAWN_NEAR)
		if not is_on_screen(pos, GameData.GOBLIN_SPAWN_MARGIN):
			spawn_enemy(GameData.GOBLIN_ID, pos, false, _hp_mult())
			goblin_cd = GameData.GOBLIN_COOLDOWN
			return


func _update_goblin(e, delta: float, to_p: Vector2, d: float, despawn_r: float) -> void:
	e.goblin_scan_t -= delta
	if e.goblin_scan_t <= 0.0:
		e.goblin_scan_t = GameData.GOBLIN_SCAN_EVERY
		_goblin_scan(e)
	var spd: float = float(player.stats["speed"]) * GameData.GOBLIN_SPEED_MULT * e.move_mult()
	var dir := Vector2.ZERO
	e.goblin_side_t -= delta
	if d < GameData.GOBLIN_FLEE_DIST and d > 0.001:
		if e.goblin_side_t <= 0.0:  # swerve a little so it doesn't pin itself against a wall
			e.goblin_side_t = randf_range(0.8, 1.8)
			e.goblin_side = -e.goblin_side
		dir = (-to_p / d).rotated(0.55 * e.goblin_side)
	elif e.goblin_goal != Vector2.ZERO:
		var to_g: Vector2 = e.goblin_goal - e.position
		if to_g.length_squared() > 64.0:
			dir = to_g.normalized()
	var before: Vector2 = e.position
	e.position += dir * spd * delta + e.knock * delta
	if obstacles != null:
		e.position = obstacles.resolve(e.position, e.radius)
	if park != null:
		e.position = park.resolve(e.position, e.radius)
	e.knock *= maxf(0.0, 1.0 - 8.0 * delta)
	if dir != Vector2.ZERO and before.distance_to(e.position) < spd * delta * 0.3:
		e.goblin_side = -e.goblin_side  # blocked: try the other way round
	e.animate(delta)
	if e.sack_count == 0 and d > despawn_r + 1200.0:  # left far behind and empty: quietly remove
		e.dead = true
		e.visible = false
		enemies_dirty = true


## The goblin's gem scan: picks up the XP gems within GOBLIN_COLLECT_RADIUS (up to
## GOBLIN_COLLECT_PER_SCAN) and remembers the nearest remaining one to walk to. Gems already
## flying to the hero are left alone.
func _goblin_scan(e) -> void:
	var take: Array = []
	var near_d := GameData.GOBLIN_SEEK_DIST * GameData.GOBLIN_SEEK_DIST
	var goal := Vector2.ZERO
	var r2 := GameData.GOBLIN_COLLECT_RADIUS * GameData.GOBLIN_COLLECT_RADIUS
	for p in pickups:
		if p.kind != "xp" or p.attracted:
			continue
		var dd: float = p.position.distance_squared_to(e.position)
		if dd <= r2:
			if take.size() < GameData.GOBLIN_COLLECT_PER_SCAN:
				take.append(p)
		elif dd < near_d:
			near_d = dd
			goal = p.position
	for g in take:
		e.sack_xp += g.value
		e.sack_count += 1
		pickups.erase(g)
		g.queue_free()
		xp_gems -= 1
	e.goblin_goal = goal
	if not take.is_empty():
		e.queue_redraw()


## Drops `total` XP as at most max_gems gems around pos, limited by the room left under
## MAX_XP_GEMS; with no room (or nothing to split) the XP folds into an existing gem instead
## (spawn_pickup does that at the cap). The gems' values add up to exactly `total`.
func deposit_xp(pos: Vector2, total: int, max_gems: int) -> void:
	if total <= 0:
		return
	var n := mini(mini(max_gems, total), MAX_XP_GEMS - xp_gems)
	if n <= 0:
		spawn_pickup("xp", pos, total)
		return
	var base := total / n
	var extra := total % n
	for i in n:
		var v := base + (1 if i < extra else 0)
		spawn_pickup("xp", pos + Vector2.from_angle(TAU * i / n + randf()) * randf_range(8.0, 48.0), v)


## A calm camp guard's step: idle guards stroll between open spots inside the walls, now and
## then pausing; after a leash they walk back home (through a gate if need be).
func _guard_walk(e, epos: Vector2, delta: float) -> Vector2:
	var c = e.camp
	var target: Vector2 = c.position + e.home
	var returning: bool = c.state == "returning"
	var to: Vector2 = camps.steer(epos, target) - epos
	var dist := to.length()
	if dist < 6.0:
		e.guard_t -= delta
		if e.guard_t <= 0.0 and not returning:
			e.home = c.patrol_point(e.home)
			e.guard_t = randf_range(1.5, 4.5)
		return Vector2.ZERO
	return to / dist * float(e.speed) * (1.15 if returning else 0.35) * e.move_mult()


func on_enemy_killed(e) -> void:
	enemies_dirty = true
	if e.is_prop:
		_break_prop(e)
		return
	if e.camp != null:
		e.camp.on_guard_killed(e)
		guards_killed += 1
	kills += 1
	if not boss_defeated:
		events.on_enemy_killed(e)
	if e.is_boss:
		boss_kills += 1
	elif e.elite:
		elite_kills += 1
	Sfx.play("pop")
	enemies_dirty = true
	if e.is_boss:
		_on_boss_defeated(e)
		return
	if e.is_goblin:  # killed by anything: its whole sack comes back as gems (XP only), even after the boss
		var sack: int = e.sack_xp
		e.sack_xp = 0
		e.sack_count = 0
		deposit_xp(e.position, sack, GameData.GOBLIN_BURST_MAX)
		spawn_effect("ring", e.position, GameData.GOBLIN_COLOR, 70.0, 0.35)
		return
	if boss_defeated:
		return  # enemies crumbling after the boss drop nothing
	if not e.death_burst.is_empty() and burst_depth < 3:
		_death_burst(e)
	var bleeding: bool = e.dots.has("bleed")
	if player.stats["bleed_burst"] and bleeding and not e.is_prop and burst_depth < 3:
		bleed_burst(e)
	for kind in e.dots.keys():  # each slot spreads on its own
		var sl: Dictionary = e.dots[kind]
		if not sl["spread"].is_empty() and float(sl["dps"]) > 0.0 and burst_depth < 3:
			burst_depth += 1
			_spread_dot(e, kind)
			burst_depth -= 1
	if e.has_meta("contagion") and burst_depth < 3:  # Tactical Grenades: Contagion
		var cw = e.get_meta("contagion")
		if is_instance_valid(cw):
			burst_depth += 1
			var prev_src = dmg_source
			dmg_source = cw
			cw.contagion(e)
			dmg_source = prev_src
			burst_depth -= 1
	if burst_depth < 3 and randf() < float(player.stats["kill_blast"]):
		_ember_blast(e)
	if burst_depth < 3 and player.stats["u_kill_lightning"] and dmg_source != null and is_instance_valid(dmg_source) \
			and dmg_source.has_method("is_projectile") and dmg_source.is_projectile():
		_kill_lightning(e, dmg_source)
	if e.ability != "" and e.ab["kind"] == "split" and not e.mini:
		pending_splits.append({"type": e.type_id, "pos": e.position, "max_hp": e.max_hp, "elite": e.elite, "count": int(e.ab["count"]) + (1 if e.elite else 0)})
		if randf() < float(e.ab.get("fire_chance", 0.0)):
			spawn_hazard(e.position, float(e.ab["fire_radius"]), 0.0, 0.0, e.damage, float(e.ab["fire_time"]))
		if randf() < float(e.ab.get("frost_chance", 0.0)):
			spawn_hazard(e.position, float(e.ab["frost_radius"]), 0.0, 0.0, 0.0, float(e.ab["frost_time"]), GameData.CHILL_COLOR, float(e.ab["frost_chill"]))
	if e.xp <= 0:
		return  # split-off minis drop nothing
	if e.elite:
		if e.vault:  # a Vault Guardian always drops a Trait Chest
			spawn_pickup("trait_chest", e.position, 1, "vault")
		elif e.camp == null:  # (a Camp's elite guard doesn't: Camps give a Trait Chest instead)
			spawn_pickup("chest", e.position, 1)
		if randf() < GameData.ELITE_TOKEN_CHANCE:
			spawn_token(e.position + Vector2(24, 8), GameData.ELITE_TOKENS.filter(GameData.drops_currency).pick_random())  # Sigil, Key or Ingot, evenly (no Keys while relics are off)
	else:
		spawn_pickup("xp", e.position, e.xp)
	var roll := randf()
	if roll < GameData.KILL_CRYSTAL_CHANCE:
		spawn_pickup("crystal", e.position + Vector2(8, 0), randi_range(int(GameData.KILL_CRYSTALS[0]), int(GameData.KILL_CRYSTALS[1])))
	elif roll < GameData.KILL_CRYSTAL_CHANCE + 0.006:
		spawn_pickup("heal", e.position + Vector2(-8, 0), 1)


## Explosion from a marked enemy (Overload / Radiance traits). Can chain, up to 3 deep.
func _death_burst(e) -> void:
	var b: Dictionary = e.death_burst
	var r: float = b["radius"]
	burst_depth += 1
	var prev = dmg_source
	dmg_source = b.get("source")
	spawn_effect("burst", e.position, b["color"], r, 0.3)
	for o in query_enemies(e.position, r):
		if o != e and e.position.distance_to(o.position) <= r + o.radius:
			o.take_damage(float(b["damage"]) * float(player.stats["area_damage"]))
	dmg_source = prev
	burst_depth -= 1


## Ember Heart relic: a slain enemy explodes for 30% of its max HP. Credited to whichever
## weapon made the kill (dmg_source is still set), and can chain up to 3 deep.
const EMBER_BLAST_RADIUS := 70.0
const EMBER_COLOR := Color("ff7a3d")

func _ember_blast(e) -> void:
	var r: float = EMBER_BLAST_RADIUS * float(player.stats["area"]) + e.radius
	var dmg: float = e.max_hp * 0.3 * float(player.stats["area_damage"])
	burst_depth += 1
	spawn_effect("burst", e.position, EMBER_COLOR, r, 0.3)
	Sfx.play("explode_small", -4.0, 0.5)
	for o in query_enemies(e.position, r):
		if o != e and not o.dead and not o.is_prop and e.position.distance_to(o.position) <= r + o.radius:
			o.take_damage(dmg, (o.position - e.position).normalized() * 120.0, false)
	burst_depth -= 1


## Stormcaller (ring unique): a kill by a projectile weapon arcs lightning to the nearest
## enemies. Credited to that weapon; the hits don't crit and count toward the 3-deep chain limit.
func _kill_lightning(e, src) -> void:
	var u: Dictionary = GameData.EQUIPMENT_UNIQUES["storm_kills"]
	var dmg: float = src.dmg() * float(u["damage_pct"])
	var targets: Array = []
	for o in query_enemies(e.position, float(u["range"])):
		if o != e and not o.dead and not o.is_prop and e.position.distance_to(o.position) <= float(u["range"]):
			targets.append(o)
	targets.sort_custom(func(a, b): return a.position.distance_squared_to(e.position) < b.position.distance_squared_to(e.position))
	burst_depth += 1
	for o in targets.slice(0, int(u["targets"])):
		var fx = spawn_effect("arc", e.position, Color("9fd8ff"), 0.0, 0.18)
		fx.target = o.position - e.position
		lightning_strikes += 1
		o.take_damage(dmg, Vector2.ZERO, false)
	burst_depth -= 1


## Crimson Chalice: a bleeding enemy bursts on death for 10% of its max HP around it, credited
## to the weapon whose bleed it carried. Counts toward the 3-deep chain limit.
func bleed_burst(e) -> void:
	var r: float = GameData.BLEED_BURST_RADIUS * float(player.stats["area"]) + e.radius
	var dmg: float = e.max_hp * GameData.BLEED_BURST_PCT * float(player.stats["area_damage"])
	var col: Color = GameData.DOT_COLORS["bleed"]
	burst_depth += 1
	var prev = dmg_source
	var bsrc = e.dots["bleed"].get("src") if e.dots.has("bleed") else null
	dmg_source = bsrc if bsrc != null and is_instance_valid(bsrc) else null
	spawn_effect("ring", e.position, col, r, 0.3)
	Sfx.play("explode_small", -5.0, 1.2)
	for o in query_enemies(e.position, r):
		if o != e and not o.dead and not o.is_prop and e.position.distance_to(o.position) <= r + o.radius:
			o.take_damage(dmg, (o.position - e.position).normalized() * 100.0, false)
	dmg_source = prev
	burst_depth -= 1


## Ember Brazier: one burn tick leaps to the nearest enemy that isn't already burning harder.
## Called by Enemy.status_tick with dmg_source set to the burn's weapon. Returns that enemy.
func burn_spread_tick(e):
	var r: float = GameData.BURN_SPREAD_RANGE * float(player.stats["area"])
	var e_burn: float = float(e.dots["burn"]["dps"]) if e.dots.has("burn") else 0.0
	var e_burn_t: float = float(e.dots["burn"]["t"]) if e.dots.has("burn") else 0.0
	var best = null
	var best_d := INF
	for o in query_enemies(e.position, r + 30.0):
		if o == e or o.dead or o.is_prop:
			continue
		var d: float = o.position.distance_to(e.position)
		var o_burn: float = float(o.dots["burn"]["dps"]) if o.dots.has("burn") else 0.0
		if d > r + o.radius or d >= best_d or o_burn >= e_burn:
			continue
		best = o
		best_d = d
	if best != null:
		best.apply_dot(e_burn, maxf(1.0, e_burn_t), "burn")
		var fx = spawn_effect("arc", e.position, GameData.DOT_COLORS["burn"], 0.0, 0.18)
		fx.target = best.position - e.position
	return best


## Plague Censer: a poisoned enemy that drops below 20% HP releases a wandering cloud (once
## per enemy) that poisons everything it drifts over with that enemy's poison.
var poison_clouds: Array = []

func maybe_poison_cloud(e) -> void:
	if not player.stats["poison_cloud"] or e.is_prop or e.has_meta("poison_cloud"):
		return
	var w = e.dots["poison"].get("src") if e.dots.has("poison") else null
	if w == null or not is_instance_valid(w):
		return
	poison_clouds = poison_clouds.filter(func(z): return is_instance_valid(z))
	if poison_clouds.size() >= GameData.MAX_POISON_CLOUDS:
		return
	e.set_meta("poison_cloud", true)
	var dps: float = float(e.dots["poison"]["dps"]) if e.dots.has("poison") else 0.0
	var z = w.spawn_zone(e.position, GameData.POISON_CLOUD_RADIUS * float(player.stats["area"]), 0.0, 0.5, GameData.POISON_CLOUD_TIME, GameData.DOT_COLORS["poison"])
	z.wander = GameData.POISON_CLOUD_WANDER
	z.style = 8  # Test Lab: AnimeFx.TOXIC
	z.on_tick = func(zz):
		for o in query_enemies(zz.position, zz.radius):
			if not o.dead and not o.is_prop and o.position.distance_to(zz.position) <= zz.radius + o.radius:
				o.apply_dot(dps, 2.0, "poison")
	poison_clouds.append(z)


## A burning / poisoned enemy died: its flames (or poison) leap onto every enemy around it,
## a little weaker each hop, and those spread it again when they die (see Weapon.spread_dot).
func _spread_dot(e, kind: String) -> void:
	var slot: Dictionary = e.dots.get(kind, {})
	if slot.is_empty():
		return
	var s: Dictionary = slot["spread"]
	var spread_kind: String = kind
	var w = s["weapon"]
	if not is_instance_valid(w):
		return
	var strength: float = s["strength"]
	var r: float = w.DOT_SPREAD_RADIUS * float(player.stats["area"])
	var dps: float = float(slot["dps"]) * strength
	if dps < 0.5:
		return
	var prev = dmg_source
	dmg_source = w
	spawn_effect("ring", e.position, s["color"], r, 0.3)
	for o in query_enemies(e.position, r):
		if o == e or o.dead or o.is_prop or e.position.distance_to(o.position) > r + o.radius:
			continue
		o.take_damage(dps * 0.5, Vector2.ZERO, false)  # the flare-up itself
		if not o.dead:
			o.apply_dot(dps, 2.0, spread_kind)
			o.set_dot_spread(spread_kind, {"weapon": w, "color": s["color"], "strength": strength * 0.8})
	dmg_source = prev


# --- Pickups ----------------------------------------------------------------------

func spawn_pickup(kind: String, pos: Vector2, value: int, pid: String = "") -> void:
	if kind == "xp" and xp_gems >= MAX_XP_GEMS:
		# Too many gems on the floor: fold this one into the gem nearest to where it dropped
		# (any gem within 64 px will do, so the search usually stops at once mid-fight).
		var nearest = null
		var best := INF
		for other in pickups:
			if other.kind == "xp":
				var d: float = other.position.distance_squared_to(pos)
				if d < best:
					best = d
					nearest = other
					if d < 64.0 * 64.0:
						break
		if nearest != null:
			nearest.add_value(value)
			return
	var p = PickupScript.new()
	p.setup(kind, value)
	p.pid = pid
	p.position = pos
	pickup_layer.add_child(p)
	pickups.append(p)
	if kind == "xp":
		xp_gems += 1


func _update_pickups(delta: float) -> void:
	gem_merge_t -= delta
	if gem_merge_t <= 0.0:
		gem_merge_t = GEM_MERGE_EVERY
		_merge_offscreen_gems()
	var ppos: Vector2 = player.position
	var mag: float = player.stats["magnet"]
	var grab: float = player.radius + 6.0
	# With up to MAX_XP_GEMS on the ground, resting XP gems are checked a quarter at a time (each
	# one every 4th physics step, ~1/15 s). Everything else (chests, crystals, tokens)
	# and gems already flying to you are checked every step.
	pickup_phase = (pickup_phase + 1) % 4
	for i in range(pickups.size() - 1, -1, -1):
		var p = pickups[i]
		if not p.attracted and i % 4 != pickup_phase and p.kind == "xp":
			continue
		var d: float = p.position.distance_to(ppos)
		if not p.attracted and d < mag:
			p.attracted = true
		if p.attracted:
			p.speed = minf(p.speed + 1400.0 * delta, 1100.0)
			p.position = p.position.move_toward(ppos, p.speed * delta)
			d = p.position.distance_to(ppos)
		if d < grab:
			pickups.remove_at(i)
			_collect(p)
			p.queue_free()
			if not running:
				return


## Folds pairs of nearby, both-off-screen XP gems together while more than GEM_MERGE_MIN_COUNT
## lie on the floor. One pass over the gems, bucketing them into a grid: a gem landing in an
## occupied cell gives its XP to the occupant (the bigger of the two survives), so there is no
## all-pairs search. Gems flying to the hero (Magnet) are left alone. Returns the merges done.
func _merge_offscreen_gems() -> int:
	var excess := xp_gems - GEM_MERGE_MIN_COUNT
	if excess <= 0:
		return 0
	var budget := GEM_MERGE_BASE + excess / GEM_MERGE_EXCESS_DIV
	var cells := {}  # Vector2i -> the surviving gem in that cell
	var gone: Array = []
	for p in pickups:
		if p.kind != "xp" or p.attracted or is_on_screen(p.position, GEM_MERGE_MARGIN):
			continue
		var cell := Vector2i((p.position / GEM_MERGE_CELL).floor())
		var other = cells.get(cell)
		if other == null:
			cells[cell] = p
			continue
		var keep = other if other.value >= p.value else p
		var lose = p if keep == other else other
		keep.add_value(lose.value)
		cells[cell] = keep
		gone.append(lose)
		if gone.size() >= budget:
			break
	for g in gone:
		pickups.erase(g)
		g.queue_free()
		xp_gems -= 1
	gems_merged += gone.size()
	return gone.size()


## Magnet power-up: every item on the map flies to the player.
func magnet_all() -> void:
	for p in pickups:
		p.attracted = true
		p.speed = maxf(p.speed, 500.0)


func _collect(p) -> void:
	match p.kind:
		"xp":
			xp_gems -= 1
			Sfx.play("blip")
			player.add_xp(p.value)
		"crystal":
			Sfx.play("sparkle")
			crystals_found += p.value
			spawn_effect("text", player.position + Vector2(0, -30), Color("ff8ee6"), 0.0, 0.8, Loc.t("+%d crystals") % p.value, 15)
		"heal":
			Sfx.play("heal")
			player.heal(30.0)
			spawn_effect("text", player.position + Vector2(0, -30), Color("7dff8a"), 0.0, 0.8, "+30 HP", 15)
		"token":
			Sfx.play("powerup")
			_add_token(p.pid, p.value)
		"chest":
			Sfx.play("chest")
			crystals_found += GameData.ELITE_CHEST_CRYSTALS
			spawn_effect("text", player.position + Vector2(0, -30), Color("ffd36b"), 0.0, 1.0, Loc.t("Treasure! +%d crystals") % GameData.ELITE_CHEST_CRYSTALS, 16)
			if tier_chests:
				open_tier_chest("elite")
			else:
				queue_weapon_reward("level", "Elite")  # elites are where weapon levels come from (feedback 75)
		"event_chest":
			if tier_chests:
				open_tier_chest("event")
			else:
				open_event_chest()
		"camp_chest":  # a Stronghold's Warchief: a pick of event traits
			if tier_chests:
				open_tier_chest("stronghold")
			else:
				open_event_chest("STRONGHOLD")
		"trait_chest":
			if tier_chests:
				open_tier_chest("vault" if p.pid == "vault" else "garrison")
			elif p.pid == "vault":  # a Vault Guardian: a pick of three event traits
				open_event_chest("VAULT GUARDIAN")
			else:
				open_trait_chest()
		"cache":  # a camp's Supply Cache: crystals, XP and a heal (an Outpost's also gives a weapon or a weapon trait)
			Sfx.play("chest")
			var ccol: Color = GameData.CAMPS.get(p.pid, GameData.CAMPS["small"])["color"]
			var n := randi_range(int(GameData.CAMP_CACHE_CRYSTALS[0]), int(GameData.CAMP_CACHE_CRYSTALS[1])) + GameData.CAMP_CACHE_BONUS
			crystals_found += n
			world_scatter_xp(player.position, GameData.CAMP_CACHE_XP)
			if randf() < GameData.CAMP_CACHE_HEAL:
				spawn_pickup("heal", player.position + Vector2(18, 0), 1)
			spawn_effect("ring", player.position, ccol, 70.0, 0.4)
			spawn_effect("text", player.position + Vector2(0, -32), ccol, 0.0, 1.2, Loc.t("Supply Cache: +%d crystals") % n, 16)
			if p.pid == "" or p.pid == "small":
				if tier_chests:
					open_tier_chest("outpost")
				else:
					_outpost_reward()


# --- Event Chests ------------------------------------------------------------------------

## An Outpost's extra reward: a new weapon (85% likely with two weapon slots empty, 50% with one,
## never with none), otherwise a Weapon Trait pick (nothing if every trait is already taken).
func _outpost_reward() -> void:
	var empty: int = clampi(player.MAX_WEAPONS - player.weapons.size(), 0, 2)
	if not player.weapon_reward_options("new", 1).is_empty() and randf() < float(GameData.OUTPOST_NEW_WEAPON_CHANCE[empty]):
		outposts_rewarded += 1
		queue_weapon_reward("new", "Outpost")
	elif not player.get_trait_options().is_empty():
		queue_trait_pick("chest")
		request_level_up()


## An Event Chest offers up to GameData.CHEST_CHOICES event traits you don't have yet, for the
## guns you're carrying (each unowned trait of each gun is equally likely); you pick one. With
## none left, it pays out crystals and healing instead.
func open_event_chest(title: String = "") -> void:
	Sfx.play("chest")
	spawn_effect("ring", player.position, GameData.EVENT_TRAIT_COLOR, 90.0, 0.45)
	var pool := event_trait_pool()
	if pool.is_empty():
		crystals_found += GameData.CHEST_FALLBACK_CRYSTALS
		player.heal(player.max_hp * 0.3)
		spawn_effect("text", player.position + Vector2(0, -34), GameData.EVENT_TRAIT_COLOR, 0.0, 1.4, Loc.t("Event Chest: +%d crystals, +30%% HP") % GameData.CHEST_FALLBACK_CRYSTALS, 17)
		return
	var entry := _roll_reward("event")
	if title != "":
		entry["title"] = title  # shown on the chest window instead of EVENT CHEST
	pending_rewards.append(entry)
	if pending_levelups == 0 and not reward_open and not weapon_reward_open and not chest_open:
		_show_reward()


## A Trait Chest (a cleared Camp): a Weapon Trait pick, 
## With every held weapon's traits all taken, it pays out crystals and healing instead.
func open_trait_chest() -> void:
	Sfx.play("chest")
	trait_chests_opened += 1
	spawn_effect("ring", player.position, GameData.TRAIT_CHEST_COLOR, 90.0, 0.45)
	if player.get_trait_options().is_empty():
		crystals_found += GameData.CHEST_FALLBACK_CRYSTALS
		player.heal(player.max_hp * 0.3)
		spawn_effect("text", player.position + Vector2(0, -34), GameData.TRAIT_CHEST_COLOR, 0.0, 1.4, Loc.t("Trait Chest: +%d crystals, +30%% HP") % GameData.CHEST_FALLBACK_CRYSTALS, 17)
		return
	queue_trait_pick("chest")
	request_level_up()


## The next level-up (one already waiting, or the one about to be requested) is a Weapon Trait pick.
func queue_trait_pick(source: String) -> void:
	trait_queue.append(source)


## Every event trait an Event Chest could hold right now: {"weapon", "trait", "kind"} for each
## gun you carry and each of its event traits you don't own and haven't got waiting in a chest.
func event_trait_pool() -> Array:
	return _trait_pool("event")


func _trait_pool(kind: String) -> Array:
	var table: Dictionary = GameData.EVENT_TRAITS
	var queued: Array = []
	for r in pending_rewards:
		for o in r["options"]:
			queued.append(o["trait"]["id"])
	var pool: Array = []
	for wid in player.weapons:
		var w = player.weapons[wid]
		if kind == "event" and w.event_traits.size() >= GameData.EVENT_TRAIT_SLOTS:
			continue  # its event slots are full
		for t in table.get(wid, []):
			if GameData.paths_on and t["id"] in GameData.PathTraits.REPLACED_EVENTS.get(wid, []):
				continue  # a weapon-path trait does this now
			if not w.has(t["id"]) and not t["id"] in queued and not player.banished.has(kind + ":" + t["id"]):
				pool.append({"weapon": wid, "trait": t, "kind": kind})
	return pool


## A chest's offer: up to CHEST_CHOICES different traits from the pool of `kind`.
func _roll_reward(kind: String) -> Dictionary:
	var pool := _trait_pool(kind)
	pool.shuffle()
	return _reward_entry(kind, pool.slice(0, GameData.CHEST_CHOICES))


## The pending-reward dict for these options (the first option is also mirrored at the top level).
func _reward_entry(kind: String, options: Array) -> Dictionary:
	return {"kind": kind, "options": options, "weapon": options[0]["weapon"], "trait": options[0]["trait"]}


## The pool the chest on screen draws from (its kind: "event").
func _reward_pool() -> Array:
	return _trait_pool(_reward_kind())


func _reward_kind() -> String:
	return String(pending_rewards[0].get("kind", "event")) if not pending_rewards.is_empty() else "event"


func _show_reward() -> void:
	reward_open = true
	get_tree().paused = true
	hud.show_event_reward(pending_rewards[0])


## The player took the trait at `index` in the Event Chest window.
func claim_event_reward(index: int = 0) -> void:
	if pending_rewards.is_empty():
		return
	var entry: Dictionary = pending_rewards.pop_front()
	var r: Dictionary = entry["options"][clampi(index, 0, entry["options"].size() - 1)]
	var w = player.weapons.get(r["weapon"])
	if w != null:
		if w.event_traits.size() >= GameData.EVENT_TRAIT_SLOTS:  # filled by an earlier chest while this one waited
			crystals_found += GameData.CHEST_FALLBACK_CRYSTALS
			player.heal(player.max_hp * 0.3)
		else:
			w.add_event_trait(r["trait"]["id"])
			event_traits_taken.append(r["trait"]["id"])
		player._recalc()  # Rocket Jump changes the dodge cooldown
	reward_open = false
	_next_modal()


## After a menu closes: show the next queued Event Chest, then pending level-ups, or resume.
func _next_modal() -> void:
	if not pending_rewards.is_empty():
		_show_reward()
	elif not weapon_reward_queue.is_empty():
		_show_weapon_reward()
	elif pending_levelups > 0:
		_show_level_up()
	elif not chest_queue.is_empty():
		_show_chest()
	elif running:
		get_tree().paused = false


# --- Effects & projectiles ----------------------------------------------------------

func add_projectile(p: Node2D) -> void:
	projectile_layer.add_child(p)


## A lingering area (zone.gd). Test Lab draws it on the ground, under the enemies standing in it.
func add_zone(z: Node2D) -> void:
	(ground_layer if CreatureArt.skin_c else projectile_layer).add_child(z)


func spawn_beam(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var fx = spawn_effect("beam", from, color, width, 0.2)
	fx.target = to - from


func spawn_slash(pos: Vector2, angle: float, reach: float, arc: float, color: Color) -> void:
	if CreatureArt.skin_c:  # Test Lab: the anime slash, following the hero
		var slash = SlashFx.new()
		slash.follow = player if pos.distance_to(player.position) < 1.0 else null
		slash.position = pos + player.hand() if slash.follow != null else pos
		slash.reach = reach
		slash.facing = angle
		slash.arc = arc
		slash.color = color
		fx_layer.add_child(slash)
		return
	var fx = spawn_effect("slash", pos, color, reach, 0.18)
	fx.rotation = angle
	fx.arc_angle = arc


func spawn_arc(from: Vector2, to: Vector2, color: Color) -> void:
	var fx = spawn_effect("arc", from, color, 0.0, 0.18)
	fx.target = to - from


func spawn_effect(kind: String, pos: Vector2, color: Color, radius: float = 0.0, duration: float = 0.3, text: String = "", font_size: int = 14) -> Node2D:
	var fx = EffectScript.new()
	fx.world = self
	fx.kind = kind
	fx.color = color
	fx.radius = radius
	fx.duration = duration
	fx.text = Loc.t(text) if kind == "text" else text  # pop-up words are translated; damage numbers aren't
	fx.font_size = font_size
	fx.position = pos
	if CreatureArt.skin_c and kind == "text" and font_size >= 14 and text.ends_with("!"):
		fx.duration = duration * 1.4  # a move's name stays up long enough to land
	if CreatureArt.skin_c and kind == "crack":
		pickup_layer.add_child(fx)  # on the ground, under everyone
		return fx
	if CreatureArt.skin_c and kind == "boom":
		fx.duration = duration * 2.1  # impact frames, then fire turning to ink
		spawn_effect("crack", pos, color, radius * 0.95, 1.1)
		shake(clampf(radius / 16.0, 2.0, 7.0))
	fx_layer.add_child(fx)
	return fx


## Test Lab: a melee blow leaves a crossed cut on what it hit.
func spawn_hit(pos: Vector2, color: Color, size: float) -> void:
	if not CreatureArt.skin_c or hit_marks >= 12:
		return
	hit_marks += 1
	spawn_effect("hit", pos, color, size, 0.24)


func shake(pixels: float) -> void:
	if CreatureArt.skin_c:
		shake_amp = maxf(shake_amp, pixels)


func _process(delta: float) -> void:
	if camera == null or (shake_amp <= 0.0 and camera.offset == Vector2.ZERO):
		return
	shake_amp = maxf(0.0, shake_amp - delta * 30.0)
	camera.offset = Vector2(randf_range(-shake_amp, shake_amp), randf_range(-shake_amp, shake_amp)).round()


func spawn_damage_number(pos: Vector2, amount: float, crit: bool = false) -> void:
	if dmg_numbers >= MAX_DAMAGE_NUMBERS:
		return
	dmg_numbers += 1
	if crit:
		spawn_effect("dmg", pos + Vector2(randf_range(-8.0, 8.0), -16.0), Color("ffd36b"), 0.0, 0.6, "%d!" % roundi(amount), 17)
	else:
		spawn_effect("dmg", pos + Vector2(randf_range(-8.0, 8.0), -12.0), Color.WHITE, 0.0, 0.45, str(roundi(amount)), 13)


# --- Level ups & run flow -------------------------------------------------------------

func request_level_up() -> void:
	if boss_defeated:
		return  # don't interrupt the victory moment
	pending_levelups += 1
	if pending_levelups == 1 and not reward_open and not weapon_reward_open and not chest_open:
		_show_level_up()


func _show_level_up() -> void:
	get_tree().paused = true
	while not trait_queue.is_empty():  # a Weapon Trait pick (a Trait Chest)
		offer = player.get_trait_options()
		if not offer.is_empty():
			hud.show_level_up(offer, false, String(trait_queue[0]))
			return
		# Every weapon's traits are taken: a chest pays out
		if trait_queue.pop_front() == "chest":
			crystals_found += GameData.CHEST_FALLBACK_CRYSTALS
			player.heal(player.max_hp * 0.3)
			pending_levelups -= 1
			if pending_levelups <= 0:
				pending_levelups = 0
				_next_modal()
				return
	offer = player.get_upgrade_options(4 if player.stats["u_fourth_card"] else 3)  # Fourth Card (necklace unique)
	hud.show_level_up(offer)


## True while the offer on screen is a Weapon Trait pick.
func is_trait_offer() -> bool:
	return not offer.is_empty() and offer.all(func(o): return o["kind"] == "trait")


# --- Weapon rewards ------------------------------------------------------------------
# An Outpost's Supply Cache offers a new weapon; a regular elite's chest gives one weapon level (the
# only source of weapon levels; no other chest gives one). The pick uses the level-up menu's cards (Reroll and Banish
# work; Echo doesn't), pauses the game and waits behind whatever menu is open. With no weapon card
# to offer, the reward becomes one bonus level-up of Rare or better traits (weapon_reward_is_bonus).

func _modal_open() -> bool:
	return pending_levelups > 0 or reward_open or weapon_reward_open or chest_open or not pending_rewards.is_empty()


## Queues a weapon reward pick (kind "new" or "level") from `source` (a camp size or "Event").
## Does nothing once the night is won.
func queue_weapon_reward(kind: String, source: String) -> void:
	if boss_defeated:
		return
	weapon_reward_queue.append({"kind": kind, "source": source})
	if not _modal_open():
		_show_weapon_reward()


func _weapon_reward_kind() -> String:
	return String(weapon_reward_queue[0]["kind"]) if not weapon_reward_queue.is_empty() else "level"


func _show_weapon_reward() -> void:
	get_tree().paused = true
	var kind := _weapon_reward_kind()
	offer = [] if kind == "package" else player.weapon_reward_options(kind, int(weapon_reward_queue[0].get("cards", GameData.WEAPON_REWARD_CARDS)))
	weapon_reward_queue[0]["bonus"] = offer.is_empty()
	if offer.is_empty():  # nothing to take (or a chest's training): a bonus level-up of Rare or better traits
		offer = player.bonus_options(GameData.WEAPON_REWARD_CARDS, [], _bonus_floor())
		if offer.is_empty():  # every generic stat banished: nothing at all
			weapon_reward_queue.pop_front()
			_next_modal()
			return
	weapon_reward_open = true
	hud.show_level_up(offer, false, "weapon")


## The rarity floor of the bonus / package cards on screen.
func _bonus_floor() -> int:
	if weapon_reward_queue.is_empty():
		return GameData.REWARD_BONUS_MIN_TIER
	return int(weapon_reward_queue[0].get("min_tier", GameData.REWARD_BONUS_MIN_TIER))


## True while the reward on screen is the fallback: no weapon card could be offered, so it is a
## single level-up whose cards are all Rare or better (REWARD_BONUS_MIN_TIER).
func weapon_reward_is_bonus() -> bool:
	return weapon_reward_open and not weapon_reward_queue.is_empty() and bool(weapon_reward_queue[0].get("bonus", false))


## The elite chest's payout, `n` times: crystals and a level-up each (they queue as usual).
func grant_level_up_chests(n: int) -> void:
	for i in n:
		crystals_found += GameData.ELITE_CHEST_CRYSTALS
		spawn_effect("text", player.position + Vector2(0, -30 - i * 18), Color("ffd36b"), 0.0, 1.0, Loc.t("Treasure! +%d crystals") % GameData.ELITE_CHEST_CRYSTALS, 16)
		request_level_up()


## What the weapon reward on screen is, for its menu: [title, why].
func weapon_reward_text() -> Array:
	var r: Dictionary = weapon_reward_queue[0] if not weapon_reward_queue.is_empty() else {"kind": "level", "source": ""}
	var src := Loc.t(String(r["source"]))
	if r["kind"] == "package":
		return ["TRAINING!", "%s chest: a free upgrade, %s or better." % [src, GameData.GENERIC_TIER_NAMES[_bonus_floor()]]]
	if r.get("bonus", false):
		return [Loc.t("BONUS LEVEL-UP!"), Loc.t("%s reward: no weapon to offer, so every trait is Rare or better.") % src]
	if r["kind"] == "new":
		return [Loc.t("NEW WEAPON!"), Loc.t("%s cleared: choose a new weapon.") % src]
	return [Loc.t("WEAPON LEVEL!"), Loc.t("%s reward: choose a weapon to level up.") % src]


## Debug (F12): a weapon reward now ("new" or "level").
func grant_weapon_reward(kind: String) -> void:
	queue_weapon_reward(kind, "Debug")


## echo = the Echo Charm was used on this card: it is applied twice.
## Continue on a pick whose every card was banished: the pick is spent and nothing is taken.
func skip_empty_offer() -> void:
	if not offer.is_empty() and not offer_all_banished():
		return
	offer = []
	if weapon_reward_open:
		weapon_reward_queue.pop_front()
		weapon_reward_open = false
	else:
		pending_levelups -= 1
	_next_modal()


func choose_upgrade(o: Dictionary, echo: bool = false) -> void:
	if weapon_reward_open:  # a weapon reward pick: no level-up is spent, Echo doesn't apply
		player.apply_upgrade(o)
		Sfx.play("trait")
		if _weapon_reward_kind() != "package":
			weapon_rewards_taken += 1
		weapon_reward_queue.pop_front()
		weapon_reward_open = false
		offer = []
		_next_modal()
		return
	if echo and use_echo_check(o)[0] and _use_consumable("echo"):
		player.apply_upgrade(o)
		spawn_effect("text", player.position + Vector2(0, -34), GameData.CONSUMABLES["echo"]["color"], 0.0, 1.2, "Echo!", 18)
	player.apply_upgrade(o)
	Meta.quest_add("levelups")  # (the "Pick 100 level-up cards" challenge counts every level-up card taken)
	if o["kind"] == "add_trait" and not trait_queue.is_empty():
		trait_queue.pop_front()
	pending_levelups -= 1
	offer = []
	_next_modal()


# --- Tiered chests (scripts/run/chests.gd) ------------------------------------------------

func open_tier_chest(source: String) -> void:
	if boss_defeated:
		return
	Sfx.play("chest")
	spawn_effect("ring", player.position, Chests.TIER_COLORS[Chests.SOURCES[source]["tier"]], 90.0, 0.45)
	chest_queue.append(source)
	if not _modal_open():
		_show_chest()


func _show_chest() -> void:
	var source: String = chest_queue.pop_front()
	chest_open = true
	get_tree().paused = true
	chest_view = {"stage": "cards", "source": source, "tier": Chests.SOURCES[source]["tier"],
		"rows": Chests.roll(self, source)}  # rolled now, so it matches what you hold now
	hud.show_chest(chest_view)


## The player took row `index` of the chest window.
func pick_chest(index: int) -> void:
	if not chest_open:
		return
	var rows: Array = chest_view["rows"]
	var row: Dictionary = rows[clampi(index, 0, rows.size() - 1)]
	var source: String = chest_view["source"]
	var tier: String = chest_view["tier"]
	match String(chest_view["stage"]):
		"currency":
			Chests.pay(self, row["currency"], row["amount"])
		"cards":
			if row["random"]:
				var got := Chests.resolve_random(self, tier, row)
				if not got.is_empty():
					chest_view = {"stage": "result", "source": source, "tier": tier, "rows": got}
					hud.show_chest(chest_view)
					return
			elif row["cat"] == "currency":
				chest_view = {"stage": "currency", "source": source, "tier": tier, "rows": Chests.currency_choices(tier)}
				hud.show_chest(chest_view)
				return
			else:  # the pick opens one of the usual menus (chest_open is still set, so it only queues)
				var src_name: String = Chests.SOURCES[source]["name"]
				match String(row["cat"]):
					"weapon":
						queue_weapon_reward("level", src_name)
					"new_weapon":
						weapon_reward_queue.append({"kind": "new", "source": src_name, "cards": int(row["count"])})
					"trait":
						queue_trait_pick("chest")
						request_level_up()
					"relic":
						pending_rewards.append(_roll_reward("event"))
						pending_rewards.back()["title"] = "RELIC"
					"hero":
						for i in int(row["count"]):
							weapon_reward_queue.append({"kind": "package", "source": src_name, "min_tier": int(row["floor"])})
	chest_open = false
	chest_view = {}
	hud.close_chest()
	_next_modal()


# --- Consumables --------------------------------------------------------------------------

## How many of a consumable you own (the run uses Meta's stock directly).
## Only what the run brought (Meta.consumable_brought at its start) can be used.
func consumable_left(id: String) -> int:
	if not consumables_brought.has(id):
		consumables_brought[id] = Meta.consumable_brought(id)
	return maxi(0, mini(int(consumables_brought[id]) - int(consumables_used.get(id, 0)), Meta.consumable_count(id)))


## Uses one up for good (Meta.use_consumable).
func _use_consumable(id: String) -> bool:
	if not Meta.use_consumable(id):
		return false
	consumables_used[id] = int(consumables_used.get(id, 0)) + 1
	Sfx.play("sparkle")
	return true


## [usable, reason when not] for the Reroll Token on the current level-up offer.
func reroll_check() -> Array:
	if consumable_left("reroll") <= 0:
		return [false, Loc.t("You have no Reroll Tokens.")]
	if is_trait_offer():
		return [false, Loc.t("A Weapon Trait pick can't be rerolled: choose the weapon, then its trait.")]
	if weapon_reward_open:
		if weapon_reward_is_bonus():
			return [true, Loc.t("Replace every card with a new roll.")]
		if player.weapon_reward_options(_weapon_reward_kind(), 99).size() <= offer.size():
			return [false, Loc.t("Nothing else can be offered.")]
		return [true, Loc.t("Replace every card with a new roll.")]
	if not player.has_any_option():
		return [false, Loc.t("Nothing else can be offered.")]
	return [true, Loc.t("Replace every card with a new roll.")]


func _offer_sig(cards: Array) -> String:
	var keys: Array = cards.map(func(c): return "%s/%d/%d" % [player.option_key(c), int(c.get("level", 0)), int(c.get("tier", -1))])
	keys.sort()
	return ",".join(keys)


## Reroll Token: a new set of cards (different from the current set whenever possible).
func reroll_offer() -> bool:
	if not reroll_check()[0] or not _use_consumable("reroll"):
		return false
	var before := _offer_sig(offer)
	var next: Array = _refill_cards(offer.size(), [])
	for i in 12:
		if _offer_sig(next) != before:
			break
		next = _refill_cards(offer.size(), [])
	offer = next
	hud.show_level_up(offer, true, "weapon" if weapon_reward_open else "")
	return true


## n new cards for the menu on screen (a weapon reward's, or a level-up's), none of `exclude` (option keys).
func _refill_cards(n: int, exclude: Array) -> Array:
	if weapon_reward_is_bonus():
		return player.bonus_options(n, exclude, _bonus_floor())
	if weapon_reward_open:
		return player.weapon_reward_options(_weapon_reward_kind(), n, exclude)
	return player.get_upgrade_options(n, exclude)


func use_banish_check(o: Dictionary) -> Array:
	if consumable_left("banish") <= 0:
		return [false, Loc.t("You have no Banish Seals.")]
	var check: Array = player.banish_check(o)
	if not check[0]:
		return check
	return check  # banishing the last card is fine: the menu then offers Continue (skip_empty_offer)


## Banish Seal on offer[index]: removes it from the pool for this run and refills the slot.
func banish_card(index: int) -> bool:
	if index < 0 or index >= offer.size():
		return false
	var o: Dictionary = offer[index]
	if not use_banish_check(o)[0] or not _use_consumable("banish"):
		return false
	player.banish(o)
	o["banished"] = true  # the card stays, crossed out and not pickable; no replacement (feedback 2026-12-03)
	hud.show_level_up(offer, true, "weapon" if weapon_reward_open else "")
	return true


## True when every card on the level-up menu on screen has been banished (nothing left to take).
func offer_all_banished() -> bool:
	return not offer.is_empty() and offer.all(func(o): return o.get("banished", false))


func use_echo_check(o: Dictionary) -> Array:
	if consumable_left("echo") <= 0:
		return [false, Loc.t("You have no Echo Charms.")]
	if weapon_reward_open:
		return [false, Loc.t("A weapon reward is a single pick: it can't be applied twice.")]
	return player.echo_check(o)


## Event Chest: [usable, reason] for rerolling or banishing the event trait it holds.
func reward_reroll_check() -> Array:
	if consumable_left("reroll") <= 0:
		return [false, Loc.t("You have no Reroll Tokens.")]
	if _reward_pool().is_empty():
		return [false, Loc.t("No other event trait is left to roll.")]
	return [true, Loc.t("Roll a different event trait.")]


func reward_banish_check(index: int = 0) -> Array:
	if consumable_left("banish") <= 0:
		return [false, Loc.t("You have no Banish Seals.")]
	return [false, Loc.t("Event chest traits can't be banished.")]


func reroll_reward() -> bool:
	if pending_rewards.is_empty() or not reward_reroll_check()[0] or not _use_consumable("reroll"):
		return false
	pending_rewards[0] = _roll_reward(_reward_kind())  # all the cards are rolled again (the old ones are out of the pool)
	hud.show_event_reward(pending_rewards[0], true)
	return true


## Banishes the trait at `index` for the rest of the run; another one (if any is left) takes its place.
func banish_reward(index: int = 0) -> bool:
	if pending_rewards.is_empty() or not reward_banish_check(index)[0] or not _use_consumable("banish"):
		return false
	var kind := _reward_kind()
	var opts: Array = pending_rewards[0]["options"].duplicate()
	index = clampi(index, 0, opts.size() - 1)
	player.banished[kind + ":" + str(opts[index]["trait"]["id"])] = true
	var pool := _reward_pool()  # (excludes every trait already on the cards)
	if pool.is_empty():
		opts.remove_at(index)
	else:
		opts[index] = pool.pick_random()
	pending_rewards[0] = _reward_entry(kind, opts)
	hud.show_event_reward(pending_rewards[0], true)
	return true




func on_player_died() -> void:
	_end_run(false)


func abandon_run() -> void:
	_end_run(false)


func _end_run(victory: bool) -> void:
	if not running:
		return
	running = false
	var reward := compute_reward(victory)
	Meta.record_run(reward, {
		"hero": player.hero_id, "time": time, "kills": kills, "victory": victory,
		"level": player.level, "elite_kills": elite_kills, "boss_kills": boss_kills,
		"tokens": tokens_found, "stage": stage_id, "burned": burned_count, "guards_killed": guards_killed,
		"events": int(events.stats["completed"]) if events != null else 0, "camps": _camps_cleared(),
		"weapons": player.weapons.values().map(func(w): return w.run_record()),
	})
	get_tree().paused = true
	hud.show_end(victory, reward)
	Tutorial.notify("run_ended")
	if game_mode == "standard":
		Tutorial.notify("standard_run_ended")  # (Daisy's equipment tutorial waits for one)


## Camps cleared this run (all sizes), for the quests.
func _camps_cleared() -> int:
	if camps == null:
		return 0
	var n := 0
	for sid in camps.summary():
		n += int(camps.summary()[sid][0])
	return n


func compute_reward(victory: bool) -> int:
	var base := kills * GameData.RUN_CRYSTALS_PER_KILL + time / 60.0 * GameData.RUN_CRYSTALS_PER_MIN + crystals_found
	if victory:
		base += GameData.VICTORY_BONUS
	return roundi(base * float(player.stats["crystal"]) * float(stage["reward_mult"]))
