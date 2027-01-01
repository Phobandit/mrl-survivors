extends Node2D
## A single enemy. Movement and contact damage are driven by World for performance;
## this node holds stats, takes damage and draws itself.

var world
var type_id := ""
var hp := 10.0
var max_hp := 10.0
var speed := 60.0
var damage := 5.0
var radius := 10.0
var xp := 1
var color := Color.WHITE
var elite := false
var is_boss := false
var is_prop := false  # destructible object: takes hits and weapons aim at it, but never moves or attacks
var custom_move := false  # true = this enemy moves itself; World only handles contact damage
var knock_mult := 1.0
var dead := false
var knock := Vector2.ZERO
var flash := 0.0
# Status effects applied by weapon traits
var slow_t := 0.0
var slow_amount := 0.0
var dot_t := 0.0
var dot_dps := 0.0
var dot_tick := 0.5
var death_burst: Dictionary = {}  # {"damage", "radius", "color", "source"}: explode when killed
var dot_source = null   # weapon whose burn / poison is ticking (credited for its damage)
var dot_kind := ""      # "burn", "poison" or "bleed" while dot_t > 0 (relics boost each separately)
var dot_spread: Dictionary = {}  # {"weapon", "color", "strength"}: dying while it burns spreads it
var status_src: Dictionary = {}   # status id -> the weapon that last applied it (for expired / freeze triggers)
var dmg_taken: Dictionary = {}  # Damage-taken pool, timed part: key -> {"amt", "t"}; see take_damage / apply_vuln
var stun_t := 0.0       # stunned: can't move or deal contact damage
var weaken_t := 0.0     # weakened (Tactical Grenades): deals (1 - weaken_amount)x damage
var weaken_amount := 0.0
# --- Status effects ----------------------------------------------------------------------------
# Burn, poison and bleed each get their own slot (dots), Chill builds up to Frozen, Shocked makes
# hits arc, and stun / freeze weaken each time they land again.
var dots: Dictionary = {}   # kind -> {"t", "dps", "src", "spread"}; the dot_* vars above mirror the strongest slot
var last_dot_kind := ""     # the kind apply_dot touched last (Weapon.spread_dot marks that slot)
var bleed_cash_cd := 0.0
var chill_hold := 0.0  # weapon paths: seconds before the Chill meter starts to drain
var chill := 0.0            # Chill meter: slows by its own value (up to CHILL_SLOW_MAX), freezes when it reaches freeze_need()
var frozen_t := 0.0         # Frozen: can't move, attack or touch you
var freeze_count := 0       # freezes within the reset window: each raises the meter needed
var freeze_reset := 0.0
var stun_count := 0         # stuns within the reset window: each lasts half as long as the one before
var stun_reset := 0.0
var shock_t := 0.0          # Shocked: hits on it arc to nearby enemies
var shock_arc_cd := 0.0
var shock_arcs := 1         # targets per arc
var fx_t := 0.0             # clock for the animated status effects (flames, sparks, drops)
var shape := "slime"    # which drawing to use (see GameData.ENEMIES)
var glow := false       # molten cracks (Emberfall enemies)
var frost := false      # icy sheen and pale eyes (Frostveil enemies)
# Combat ability (GameData.ENEMY_ABILITIES), driven by World through ability_tick()
const ShotScript = preload("res://scripts/run/enemy_bullet.gd")
const AnimeStatus = preload("res://scripts/run/anime_status.gd")
const CreatureArt = preload("res://scripts/run/creature_art.gd")
var walk_phase := 0.0  # walk animation phase (animate())
var face_dir := 1.0    # +1 = heading right, -1 = heading left (hand-made sprites mirror to face their way)
var ability := ""
var ab: Dictionary = {}
var ab_cd := 0.0
var ab_state := ""      # "", "windup", "dash", "fade", "leap"
var ab_t := 0.0
var ab_dir := Vector2.RIGHT
var ab_from := Vector2.ZERO
var ab_to := Vector2.ZERO
var ab_vel := Vector2.ZERO  # movement while an ability is running (replaces walking)
var ab_trail_t := 0.0
var mini := false       # a small slime from a split: doesn't split again, drops no XP
var champion := false   # Bounty Hunt event: a much tougher, faster-acting version
var unique := false     # enemy class "unique": a named enemy (GameData.UNIQUES, unique.gd), e.g. Sugah, the Impaler
var unique_name := ""
var event_site = null   # the map event this enemy belongs to (champions, nests)
var marked := false     # Blood Ritual: Sacrifice: only marked kills fill the blood meter
var shielded := false   # can't be hurt, poisoned or burned (nothing sets it since Twins were replaced by Sugah)
var summon_t := 0.0     # Blood Ritual: being summoned in: it can't move or hit until this runs out
var summon_len := 1.0
var event_owner = null   # the event site that steers this enemy and filters its damage (not for progress: that is event_site)
var event_steer := false  # EventSite.steer_enemy() decides how this enemy moves (marked, twins, event guards)
var event_guard := 0      # Burn the Nests: Guarded: 1 a guard, 2 its Captain
var buff_stacks := 0      # Bounty Hunt: Retinue: how many fallen champions have empowered it
var vault := false      # Vault Guardian (GameData.VAULT_*): drops a Trait Chest, despawns when vault_t runs out
var vault_t := 0.0
var camp = null         # the enemy camp this guard belongs to (Test Lab), see camps/camp.gd
var home := Vector2.ZERO  # a guard's patrol spot, relative to its camp
var guard_t := 0.0        # a guard's pause before it picks its next patrol spot
var flee_t := 0.0         # > 0: its Warchief fell, so it runs from the hero and vanishes when this runs out


## Hoarder Goblin state (GameData.GOBLIN_*; AI and gem collection live in world.gd).
var is_goblin := false
var sack_xp := 0       # total XP of the gems it has collected: returned in full when it dies
var sack_count := 0    # how many gems that was (sets how big the sack looks)
var goblin_scan_t := 0.0
var goblin_goal := Vector2.ZERO  # nearest gem it is heading for (ZERO = none known)
var goblin_side := 1.0           # which way it swerves when fleeing
var goblin_side_t := 0.0


func setup(w, id: String, hp_mult: float, is_elite: bool) -> void:
	world = w
	type_id = id
	elite = is_elite
	if CreatureArt.sprite_override(id) != null:  # hand-made pixel art stays crisp
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if id == GameData.GOBLIN_ID:
		is_goblin = true
		max_hp = GameData.GOBLIN_HP * hp_mult
		hp = max_hp
		speed = 0.0  # set every step from the hero's speed
		damage = 0.0
		radius = GameData.GOBLIN_RADIUS
		xp = 0  # its XP is the sack, handled by World.on_enemy_killed
		color = GameData.GOBLIN_COLOR
		shape = "goblin"
		knock_mult = 0.6
		goblin_scan_t = randf() * GameData.GOBLIN_SCAN_EVERY
		return
	var d: Dictionary = GameData.ENEMIES[id]
	max_hp = float(w.debug_enemy_hp.get(id, d["hp"])) * hp_mult
	speed = d["speed"]
	damage = float(d["damage"]) * w.damage_scale()
	radius = d["radius"]
	xp = d["xp"]
	color = d["color"]
	shape = d.get("shape", "slime")
	glow = d.get("glow", false)
	frost = d.get("frost", false)
	ability = d.get("ability", "")
	if ability != "":
		ab = GameData.ENEMY_ABILITIES[ability]
		ab_cd = randf_range(1.0, float(ab.get("cooldown", 3.0)))  # stagger the first use
	if elite:
		max_hp *= 14.0 * world.mod_hp_mult()  # (the modified-enemy curve of F12 > Health)
		radius *= 1.7
		damage *= 1.5
		speed *= 0.9
		xp *= 10
		knock_mult = 0.2
	hp = max_hp


## Turns this elite into a Vault Guardian: tougher, a little bigger, gold, and marked on the edge and
## the minimap while it lives.
func make_vault() -> void:
	vault = true
	vault_t = GameData.VAULT_LIFETIME
	max_hp *= GameData.VAULT_HP_MULT
	hp = max_hp
	radius *= GameData.VAULT_SIZE_MULT
	queue_redraw()


## Color for off-screen indicators (offscreen_indicators.gd); transparent = not pointed at.
func indicator_color() -> Color:
	return GameData.VAULT_COLOR if vault and not dead else Color(0, 0, 0, 0)


## Turns this enemy into an event champion: bigger, much tougher, hits harder and uses its
## ability twice as often (with an elite's spread shots).
func make_champion(hp_k: float, dmg_k: float) -> void:
	champion = true
	# Even a champion bat must be a real fight: HP counts at least a 30 HP base enemy.
	max_hp = maxf(max_hp, 30.0 * world._hp_mult()) * hp_k * world.mod_hp_mult()
	hp = max_hp
	radius *= 1.55
	damage *= dmg_k
	speed *= 1.1
	knock_mult = 0.25
	xp *= 8
	ab_cd = randf_range(0.5, 1.5)
	queue_redraw()


func _ready() -> void:
	set_process(false)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # the baked art, drawn smaller than baked


## All player damage lands here. Rolls the player's crit chance unless can_crit is false
## (damage-over-time ticks don't crit).
func take_damage(amount: float, kb: Vector2 = Vector2.ZERO, can_crit: bool = true) -> void:
	if dead:
		return
	if shielded:
		return  # a shielded enemy can't be hurt (nor poisoned or burned)
	var crit := false
	var src0 = world.dmg_source
	var crit_bonus := 0.0
	if src0 != null and is_instance_valid(src0) and src0.has_method("crit_chance_bonus"):
		crit_bonus = src0.crit_chance_bonus()
	if GameData.paths_on and src0 != null and is_instance_valid(src0) and src0.has_method("path_crit_bonus"):
		crit_bonus += src0.path_crit_bonus()
	if can_crit and world.player != null and randf() < float(world.player.stats["crit_chance"]) + crit_bonus:
		amount *= float(world.player.stats["crit_damage"])
		crit = true
	var pool := damage_taken_bonus(src0)  # the damage-taken pool: one additive sum, capped
	if pool > 0.0:
		amount *= 1.0 + pool
	if frozen_t > 0.0:  # Shatter: a crit (or a trait that sets world.shatter_bonus) breaks the ice for bonus damage
		var sh := 0.0
		if world.shatter_bonus > 0.0:
			sh = world.shatter_bonus
		elif crit:
			sh = GameData.SHATTER_BONUS
		if sh > 0.0:
			amount *= 1.0 + sh
			frozen_t = 0.0
			_emit("shatter", world.dmg_source, amount)
			world.spawn_effect("ring", position, GameData.CHILL_COLOR, radius * 2.0, 0.25)
			queue_redraw()
	var dealt := minf(amount, maxf(hp, 0.0))
	world.damage_dealt += dealt
	if world.damage_log != null:
		var by: String = src0.id if src0 != null and is_instance_valid(src0) and "id" in src0 else "other"
		world.damage_log[by] = float(world.damage_log.get(by, 0.0)) + dealt
	hp -= amount
	flash = 0.08
	Sfx.play("crit" if crit else "hit")
	knock += kb * knock_mult
	world.spawn_damage_number(position, amount, crit)
	set_process(true)
	queue_redraw()
	if hp <= 0.0:
		dead = true
		visible = false
	elif camp != null:
		camp.on_guard_hit()  # a shot guard calls the whole camp
	var src = world.dmg_source
	if src != null and is_instance_valid(src):
		src.credit(dealt, amount, self)
	if not is_prop:  # weapon triggers (GameData.TRIGGERS)
		if can_crit:
			_emit("hit", src, amount)
		if crit:
			_emit("crit", src, amount)  # Searing Rounds (ring unique)
	if dead:
		world.on_enemy_killed(self)
		_emit("kill", src, amount)
	elif _poisoned() and hp < max_hp * GameData.POISON_CLOUD_HP:
		world.maybe_poison_cloud(self)  # Plague Censer: a wandering cloud bursts out of it
	if GameData.paths_on and can_crit and not dead and not is_prop and src != null and is_instance_valid(src) and src.has_method("path_hit"):
		src.path_hit(self, amount)  # weapon paths: what this weapon's traits put on a direct hit
	if can_crit and not _cashing:
		if not dead and bleed_cash_cd <= 0.0 and dots.has("bleed"):
			_bleed_cash_in()  # Bleed: every direct hit cashes in a second of the bleed
		if shock_t > 0.0 and shock_arc_cd <= 0.0 and not world.shock_arcing:
			_shock_arc(amount)  # Shocked: the hit arcs to a neighbour


## Tells the weapon `src` that something it caused happened (GameData.TRIGGERS). Triggers fired
## inside triggers stop three deep, so a trait can't loop forever.
func _emit(event: String, src, arg = null) -> void:
	if src == null or not is_instance_valid(src) or not src.has_method("trigger") or world.trigger_depth >= 3:
		return
	world.trigger_depth += 1
	var prev = world.dmg_source
	world.dmg_source = src
	src.trigger(event, self, arg)
	world.dmg_source = prev
	world.trigger_depth -= 1


## A status was applied: remember who did it, and fire the "applied" trigger.
func _applied(status: String) -> void:
	var src = world.dmg_source
	if src != null and is_instance_valid(src):
		status_src[status] = src
	_emit("applied", src, status)


func _expired(status: String, src = null) -> void:
	_emit("expired", src if src != null else status_src.get(status), status)


## How this enemy takes a status (GameData.STATUSES "resist"): `field` is "time", "power" or "meter".
## Champions count as elites; 1.0 when the status has no rule for this kind of enemy.
func _res(status: String, field: String) -> float:
	var r: Dictionary = GameData.STATUSES[status]["resist"]
	var row: Dictionary = r.get("boss", {}) if is_boss else (r.get("elite", {}) if (elite or champion) else {})
	return float(row.get(field, 1.0))


## A timed status you cause lasts this much longer: the Status Duration stat. Not applied when a
## status is copied from one enemy to another (Contagion): its time left is already scaled.
func _dur(t: float) -> float:
	if world.player == null or world.status_copy:
		return t
	return t * float(world.player.stats["status_dur"])


func apply_slow(amount: float, duration: float) -> void:
	if dead or world.status_blocked:
		return
	amount *= _res("slow", "power")
	duration = _dur(duration)
	var was_slowed := slow_t > 0.0
	slow_amount = maxf(slow_amount if was_slowed else 0.0, amount)
	slow_t = maxf(slow_t, duration)
	if not was_slowed:
		queue_redraw()
	_applied("slow")


## Damage over time: "burn", "poison" or "bleed". Each kind has its own slot (see _apply_dot_slot).
func apply_dot(dps: float, duration: float, kind: String = "burn", mult: float = 1.0) -> void:
	if dead or world.status_blocked:
		return
	_apply_dot_slot(dps, _dur(duration), kind, mult)
	_applied(kind)


## Takes `amount` (0.25 = +25%) more damage for `duration` seconds. `key` names the source (a
## trait): a source refreshes its own entry (strongest amount, longest time) and different sources
## add up in the damage-taken pool (see damage_taken_bonus).
func apply_vuln(amount: float, duration: float, key: String = "generic") -> void:
	if dead or world.status_blocked:
		return
	duration = _dur(duration)
	var was := not dmg_taken.is_empty()
	var slot: Dictionary = dmg_taken.get(key, {})
	dmg_taken[key] = {"amt": maxf(float(slot.get("amt", 0.0)), amount), "t": maxf(float(slot.get("t", 0.0)), duration)}
	if not was:
		queue_redraw()
	_applied("vulnerable")


func is_vulnerable() -> bool:
	return not dmg_taken.is_empty()


## The damage-taken pool: every timed "takes more damage" entry plus whatever the weapon dealing
## this hit adds for a state it is waiting for (Weapon.damage_taken_bonus), summed and capped.
func damage_taken_bonus(src = null) -> float:
	var sum := 0.0
	for k in dmg_taken:
		sum += float(dmg_taken[k]["amt"])
	if src != null and is_instance_valid(src) and src.has_method("damage_taken_bonus"):
		sum += float(src.damage_taken_bonus(self))
	if GameData.paths_on and src != null and is_instance_valid(src) and src.has_method("path_bonus"):
		sum += float(src.path_bonus(self))
	return minf(sum, GameData.DAMAGE_TAKEN_CAP)


## Weaken: the enemy's touch and shots deal less damage.
func apply_weaken(amount: float, duration: float) -> void:
	if dead or is_prop or world.status_blocked:
		return
	amount *= _res("weakened", "power")
	duration = _dur(duration)
	var was := weaken_t > 0.0
	weaken_amount = minf(0.8, maxf(weaken_amount if was else 0.0, amount))
	weaken_t = maxf(weaken_t, duration)
	if not was:
		queue_redraw()
	_applied("weakened")


func is_weakened() -> bool:
	return weaken_t > 0.0


## Damage this enemy deals right now (contact and shots), after Weaken.
func hit_damage() -> float:
	return damage * (1.0 - weaken_amount if weaken_t > 0.0 else 1.0)


## Stuns: the enemy stops and can't hurt you by touch.
func apply_stun(duration: float) -> void:
	if dead or is_prop or world.status_blocked:
		return
	duration = _dur(duration) * _res("stun", "time")  # Status Duration (helmets), then the elite / boss reduction
	# each stun within the reset window lasts half as long; tiny or non-extending ones are ignored
	var n := stun_count if stun_reset > 0.0 else 0
	duration *= pow(GameData.STUN_DR, float(n))
	if duration < GameData.STUN_MIN or duration <= stun_t:
		return
	stun_count = n + 1
	stun_reset = duration + GameData.CONTROL_RESET
	var was := stun_t > 0.0
	stun_t = maxf(stun_t, duration)
	if not was:
		queue_redraw()
	_applied("stun")


func is_stunned() -> bool:
	return stun_t > 0.0


## Contact damage is off while stunned, mid-leap (in the air) or faded out mid-blink.
func can_touch() -> bool:
	return flee_t <= 0.0 and stun_t <= 0.0 and frozen_t <= 0.0 and ab_state != "leap" and ab_state != "fade"


# --- Abilities ------------------------------------------------------------------------

## Called by World each frame before moving this enemy. Returns true while an ability is
## controlling movement; World then moves the enemy by ab_vel instead of walking it.
func ability_tick(delta: float, to_p: Vector2, d: float) -> bool:
	if ab.is_empty() or ab["kind"] == "split":
		return false
	if stun_t > 0.0 or frozen_t > 0.0:
		if ab_state != "":
			_end_ability()  # a stun (or a freeze) interrupts it
		return false
	ab_vel = Vector2.ZERO
	match ab_state:
		"":
			ab_cd -= delta
			if ab_cd > 0.0:
				return false
			var r: Array = ab["range"]
			if d < float(r[0]) or d > float(r[1]):
				ab_cd = 0.4  # out of range: check again shortly
				return false
			_begin(to_p)
			return true
		"windup":
			ab_t -= delta
			queue_redraw()
			if ab_t <= 0.0:
				_release(to_p)
			return true
		"dash":
			ab_t -= delta
			ab_vel = ab_dir * float(ab["speed"])
			if ab.has("lava_dps"):
				ab_trail_t -= delta
				if ab_trail_t <= 0.0:
					ab_trail_t = 0.08
					world.spawn_hazard(position, radius * 1.3, 0.0, 0.0, damage * float(ab["lava_dps"]), float(ab["lava_time"]))
			elif ab.has("frost_trail"):
				ab_trail_t -= delta
				if ab_trail_t <= 0.0:
					ab_trail_t = 0.08
					world.spawn_hazard(position, radius * 1.4, 0.0, 0.0, 0.0, float(ab["trail_time"]), GameData.CHILL_COLOR, float(ab["frost_trail"]))
			if ab_t <= 0.0:
				_end_ability()
			return true
		"fade":
			ab_t -= delta
			modulate.a = clampf(ab_t / float(ab["windup"]), 0.0, 1.0)
			if ab_t <= 0.0:
				_blink_arrive()
			return true
		"leap":
			ab_t -= delta
			var k := clampf(1.0 - ab_t / float(ab["time"]), 0.0, 1.0)
			position = ab_from.lerp(ab_to, k)
			scale = Vector2.ONE * (1.0 + 0.45 * sin(k * PI))  # rises and falls
			if ab_t <= 0.0:
				_end_ability()
			return true
	return false


func _begin(to_p: Vector2) -> void:
	world.ability_uses[ability] = int(world.ability_uses.get(ability, 0)) + 1
	ab_dir = to_p.normalized() if to_p != Vector2.ZERO else Vector2.RIGHT
	match ab["kind"]:
		"dash", "shoot":
			ab_state = "windup"
			ab_t = float(ab["windup"])
			Sfx.play("enemy_charge" if ab.get("lane", false) else "enemy_windup")
		"blink":
			ab_state = "fade"
			ab_t = float(ab["windup"])
			if ab.get("mark", false):
				# The landing spot is picked now and shown, so you can step away before it arrives.
				var near: Array = ab["near"]
				ab_to = world.player.position + Vector2.from_angle(randf() * TAU) * randf_range(float(near[0]), float(near[1]))
				world.spawn_hazard(ab_to, radius * 3.0, ab_t, 0.0, 0.0, 0.0, ab["color"])
			Sfx.play("blink")
		"leap":
			ab_state = "windup"
			ab_t = float(ab["windup"])
			ab_to = world.player.position
			# The landing spot is marked right away and strikes as the leap lands.
			world.spawn_hazard(ab_to, float(ab["radius"]) * (1.4 if elite or champion else 1.0), ab_t + float(ab["time"]), damage * float(ab["damage"]), 0.0, 0.0, ab["color"])
			Sfx.play("enemy_windup")
	queue_redraw()


func _release(to_p: Vector2) -> void:
	match ab["kind"]:
		"dash":
			ab_state = "dash"
			ab_t = float(ab["time"])
			ab_trail_t = 0.0
			Sfx.play("swoop" if not ab.get("lane", false) else "enemy_dash")
		"shoot":
			var aim := to_p.normalized() if to_p != Vector2.ZERO else ab_dir
			if elite or champion:  # elites and champions throw a spread of 3
				for a in [-0.25, 0.0, 0.25]:
					_ab_shoot(aim.rotated(a), float(ab["speed"]), float(ab["damage"]))
			else:
				_ab_shoot(aim, float(ab["speed"]), float(ab["damage"]))
			Sfx.play("enemy_throw")
			_end_ability()
		"leap":
			ab_state = "leap"
			ab_t = float(ab["time"])
			ab_from = position
			Sfx.play("whoosh")


func _ab_shoot(dir: Vector2, spd: float, dmg_mult: float) -> void:
	if world.enemy_bullets.size() >= GameData.ENEMY_SHOT_CAP:
		return
	var b = ShotScript.new()
	b.setup(world, position + dir * radius, dir * spd, hit_damage() * dmg_mult, ab["color"])
	b.radius = 7.0 if elite or champion else 5.0
	if ab.has("chill"):
		b.chill = Vector2(float(ab["chill"][0]), float(ab["chill"][1]))
	world.add_projectile(b)


func _blink_arrive() -> void:
	var near: Array = ab["near"]
	world.spawn_effect("ring", position, ab["color"], radius * 2.0, 0.3)
	if ab.get("mark", false):
		position = ab_to
	else:
		position = world.player.position + Vector2.from_angle(randf() * TAU) * randf_range(float(near[0]), float(near[1]))
	world.spawn_effect("ring", position, ab["color"], radius * 2.5, 0.35)
	if ab.has("burst"):
		var n: int = int(ab["burst"]) + (4 if elite or champion else 0)
		var off := randf() * TAU
		for i in n:
			_ab_shoot(Vector2.from_angle(off + TAU * i / n), float(ab["speed"]), float(ab["damage"]))
		Sfx.play("enemy_throw")
	_end_ability()


func _end_ability() -> void:
	ab_state = ""
	ab_cd = float(ab.get("cooldown", 3.0)) * (0.5 if champion else 0.7 if elite else 1.0) * randf_range(0.85, 1.15)
	modulate.a = 1.0
	scale = Vector2.ONE
	queue_redraw()


func move_mult() -> float:
	if stun_t > 0.0 or frozen_t > 0.0:
		return 0.0
	var sl := slow_amount if slow_t > 0.0 else 0.0
	if chill > 0.0:  # the Chill meter slows by its own value
		sl = maxf(sl, minf(GameData.CHILL_SLOW_MAX, chill / 100.0))
	return 1.0 - sl


## Called by World every physics frame.
func status_tick(delta: float) -> void:
	_status_tick_meters(delta)
	if stun_t > 0.0:
		stun_t -= delta
		if stun_t <= 0.0:
			queue_redraw()
			_expired("stun")
	if not dmg_taken.is_empty():
		var gone: Array = []
		for k in dmg_taken:
			dmg_taken[k]["t"] = float(dmg_taken[k]["t"]) - delta
			if float(dmg_taken[k]["t"]) <= 0.0:
				gone.append(k)
		for k in gone:
			dmg_taken.erase(k)
		if not gone.is_empty() and dmg_taken.is_empty():
			queue_redraw()
		for k in gone:
			_expired("vulnerable")
	if weaken_t > 0.0:
		weaken_t -= delta
		if weaken_t <= 0.0:
			weaken_amount = 0.0
			queue_redraw()
			_expired("weakened")
	if slow_t > 0.0:
		slow_t -= delta
		if slow_t <= 0.0:
			queue_redraw()
			_expired("slow")
	_dots_tick(delta)


# --- Status effects: slots, meters and visuals -------------------------------------------------

var _cashing := false
var _redraw_acc := 0.0


## Burn, poison and bleed each have their own slot. A new application keeps the stronger damage
## and the longer time left, per kind. `mult` is the player's damage bonus for the kind (it also
## scales poison's share of max HP).
func _apply_dot_slot(dps: float, duration: float, kind: String, mult: float) -> void:
	var slot: Dictionary = dots.get(kind, {})
	var was := not slot.is_empty()
	if not was or dps >= float(slot["dps"]):
		slot["src"] = world.dmg_source
	slot["dps"] = maxf(float(slot["dps"]) if was else 0.0, dps)
	slot["t"] = maxf(float(slot["t"]) if was else 0.0, duration)
	slot["mult"] = maxf(float(slot["mult"]) if was else 1.0, mult)
	if not slot.has("spread"):
		slot["spread"] = {}
	dots[kind] = slot
	last_dot_kind = kind
	_mirror_dots()
	if not was:
		queue_redraw()
		if kind == "burn" and world.player != null:
			world.burned_count += 1  # (hero challenges: enemies set ablaze)


## Keeps the old dot_* vars pointing at the strongest slot, so code that only knows one slot
## (Contagion, the relics) still sees something sensible.
func _mirror_dots() -> void:
	var best_kind := ""
	var best := -1.0
	for k in dots:
		if float(dots[k]["dps"]) > best:
			best = float(dots[k]["dps"])
			best_kind = k
	if best_kind == "":
		dot_t = 0.0
		dot_dps = 0.0
		dot_kind = ""
		dot_source = null
		dot_spread = {}
		return
	var sl: Dictionary = dots[best_kind]
	dot_t = float(sl["t"])
	dot_dps = float(sl["dps"])
	dot_kind = best_kind
	dot_source = sl.get("src")
	dot_spread = sl["spread"]


func _poisoned() -> bool:
	return dots.has("poison")


## Marks a slot so the enemy spreads that effect when it dies (Weapon.spread_dot).
func set_dot_spread(kind: String, spread: Dictionary) -> void:
	if dots.has(kind):
		dots[kind]["spread"] = spread
		_mirror_dots()


## Damage of one 0.5 s tick of a slot. Poison deals a share of max HP (a quarter of it on
## bosses) plus the trait's flat damage, capped at a few of the weapon's base hits.
func _dot_tick_damage(kind: String, slot: Dictionary) -> float:
	var tick := float(slot["dps"]) * 0.5
	if kind == "poison":
		var pct := GameData.POISON_PCT_PER_SEC * _res("poison", "power") * float(slot.get("mult", 1.0))
		tick = (max_hp * pct + float(slot["dps"])) * 0.5
		var src = slot.get("src")
		if src != null and is_instance_valid(src) and src.has_method("dmg"):
			tick = minf(tick, float(src.dmg()) * GameData.POISON_TICK_CAP_HITS)
	return tick


func _dots_tick(delta: float) -> void:
	if dots.is_empty():
		return
	dot_tick -= delta
	var fire := dot_tick <= 0.0
	if fire:
		dot_tick = 0.5
	var expired: Array = []
	var prev = world.dmg_source
	for kind in dots.keys():
		var slot: Dictionary = dots[kind]
		slot["t"] = float(slot["t"]) - delta
		if fire and not dead:
			var src = slot.get("src")
			world.dmg_source = src if src != null and is_instance_valid(src) else null
			take_damage(_dot_tick_damage(kind, slot), Vector2.ZERO, false)
			if kind == "burn" and not dead and world.player != null and randf() < float(world.player.stats["burn_spread"]):
				world.burn_spread_tick(self)  # Ember Brazier: the flames leap to a neighbour
		if float(slot["t"]) <= 0.0:
			expired.append(kind)
	world.dmg_source = prev
	if dead:
		return
	var gone_src: Dictionary = {}
	for kind in expired:
		gone_src[kind] = dots[kind].get("src")
		dots.erase(kind)
	if not expired.is_empty():
		_mirror_dots()
		queue_redraw()
	else:
		_mirror_dots()
	for kind in gone_src:
		_expired(kind, gone_src[kind])


func _status_tick_meters(delta: float) -> void:
	fx_t += delta
	if bleed_cash_cd > 0.0:
		bleed_cash_cd -= delta
	if shock_arc_cd > 0.0:
		shock_arc_cd -= delta
	if shock_t > 0.0:
		shock_t -= delta
		if shock_t <= 0.0:
			shock_arcs = 1
			queue_redraw()
			_expired("shocked")
	if frozen_t > 0.0:
		frozen_t -= delta
		if frozen_t <= 0.0:
			queue_redraw()
			_expired("frozen", status_src.get("chill"))
	elif chill > 0.0 and chill_hold > 0.0:
		chill_hold -= delta
	elif chill > 0.0:
		chill = maxf(0.0, chill - GameData.CHILL_DRAIN * delta)
		if chill <= 0.0:
			queue_redraw()
	if stun_reset > 0.0:
		stun_reset -= delta
		if stun_reset <= 0.0:
			stun_count = 0
	if freeze_reset > 0.0:
		freeze_reset -= delta
		if freeze_reset <= 0.0:
			freeze_count = 0
	# Animated effects (flames, sparks, drops) redraw about 20 times a second, only while they show
	if (dots.has("burn") or dots.has("bleed") or shock_t > 0.0 or chill > 0.0) and world.is_on_screen(position):
		_redraw_acc += delta
		if _redraw_acc >= 0.05:
			_redraw_acc = 0.0
			queue_redraw()


## Instant damage from a direct hit on a bleeding enemy: a second of the bleed paid out now.
func _bleed_cash_in() -> void:
	var slot: Dictionary = dots["bleed"]
	var amt := minf(1.0, float(slot["t"]))
	if amt <= 0.0:
		return
	bleed_cash_cd = GameData.BLEED_CASH_COOLDOWN
	slot["t"] = float(slot["t"]) - amt
	var dmg := float(slot["dps"]) * amt
	var prev = world.dmg_source
	var src = slot.get("src")
	world.dmg_source = src if src != null and is_instance_valid(src) else prev
	_cashing = true
	take_damage(dmg, Vector2.ZERO, false)
	_cashing = false
	world.dmg_source = prev
	if not dead and float(slot["t"]) <= 0.0:
		dots.erase("bleed")
		_mirror_dots()
		queue_redraw()


## Chill meter needed to freeze this enemy: 100, +50% of that per recent freeze (up to 250),
## doubled for elites and champions and tripled for bosses. Weak enemies need less: an enemy under
## CHILL_REF_HP max HP needs that share of it (never under CHILL_NEED_MIN).
func freeze_need() -> float:
	var n := GameData.CHILL_FREEZE_BASE * (1.0 + GameData.FREEZE_STEP * float(mini(freeze_count, GameData.FREEZE_STEPS_MAX)))
	var weak := clampf(max_hp / GameData.CHILL_REF_HP, GameData.CHILL_NEED_MIN, 1.0)
	return n * _res("chill", "meter") * weak


## Adds Chill. `hit_damage` (the hit that carries it, 0 = not a hit) scales it by how much of the
## enemy's max HP that hit is. `lethal`: the hit would kill, so it freezes the enemy outright
## (the caller applies this before the damage; GameData.LETHAL_HIT_FREEZES).
func apply_chill(amount: float, hit_damage: float = 0.0, lethal: bool = false) -> void:
	if dead or is_prop or frozen_t > 0.0 or world.status_blocked:
		return
	if hit_damage > 0.0:
		amount *= minf(GameData.CHILL_HIT_MAX, 1.0 + GameData.CHILL_HIT_K * hit_damage / maxf(max_hp, 1.0))
	var need := freeze_need()
	if lethal and GameData.LETHAL_HIT_FREEZES:
		amount = need
	var had := chill > 0.0
	if GameData.paths_on:
		chill_hold = GameData.PATH_CHILL_HOLD  # slow weapons: the meter waits before draining
	chill = minf(need, chill + amount)
	_applied("chill")
	if chill >= need:
		_freeze()
	elif not had:
		queue_redraw()


func _freeze() -> void:
	var t := _dur(GameData.FREEZE_TIME) * _res("frozen", "time")
	frozen_t = t
	chill = 0.0
	freeze_count += 1
	freeze_reset = t + GameData.CONTROL_RESET
	if ab_state != "":
		_end_ability()
	world.spawn_effect("ring", position, GameData.CHILL_COLOR, radius * 2.0, 0.3)
	queue_redraw()
	_emit("freeze", status_src.get("chill"))


func is_frozen() -> bool:
	return frozen_t > 0.0


## Shocked: for a few seconds, hits on this enemy arc to `arcs` nearby enemies. Bosses halve the time.
func apply_shock(duration: float, arcs: int = 1) -> void:
	if dead or is_prop or world.status_blocked:
		return
	duration = _dur(duration) * _res("shocked", "time")
	var was := shock_t > 0.0
	shock_arcs = maxi(shock_arcs if was else 1, arcs)
	shock_t = maxf(shock_t, duration)
	if not was:
		queue_redraw()
	_applied("shocked")


func _shock_arc(amount: float) -> void:
	shock_arc_cd = GameData.SHOCK_ARC_COOLDOWN
	var r := GameData.SHOCK_ARC_RANGE
	var cands: Array = []
	for o in world.query_enemies(position, r + 30.0):
		if o == self or o.dead or o.is_prop or position.distance_to(o.position) > r + o.radius:
			continue
		cands.append(o)
	if cands.is_empty():
		return
	cands.sort_custom(func(a, b): return a.position.distance_squared_to(position) < b.position.distance_squared_to(position))
	world.shock_arcing = true
	for o in cands.slice(0, shock_arcs):
		var fx = world.spawn_effect("arc", position, Color("fff3a0"), 0.0, 0.18)
		fx.target = o.position - position
		o.take_damage(amount * GameData.SHOCK_ARC_PCT, Vector2.ZERO, false)
	world.shock_arcing = false


## Status visuals: four channels, one effect each. Tint: frozen, then poisoned, then slowed.
## Feet: burn flames. Body: shock sparks, else bleed drops. Overhead: stun stars, else a vulnerable
## mark, else a weakened arrow. The Chill meter shows as a frost rim that fills toward a freeze.
func status_tint(c: Color) -> Color:
	if flash > 0.0:
		return c
	if frozen_t > 0.0:
		return c.lerp(Color("bfeaff"), 0.6)
	if dots.has("poison"):
		return c.lerp(GameData.DOT_COLORS["poison"], 0.35)
	if slow_t > 0.0 or chill > 0.0:
		var k := 0.35 if slow_t > 0.0 else 0.0
		if chill > 0.0:
			k = maxf(k, 0.15 + 0.35 * clampf(chill / freeze_need(), 0.0, 1.0))
		return c.lerp(Color("9fdcff"), k)
	return c


func _draw_status(r: float) -> void:
	if CreatureArt.skin_c:  # Test Lab: inked anime versions
		AnimeStatus.enemy(self, r)
		return
	var ice: Color = GameData.CHILL_COLOR
	# Frost: crystals while frozen, else a rim that fills as the Chill meter builds
	if frozen_t > 0.0:
		draw_arc(Vector2.ZERO, r * 1.08, 0.0, TAU, 24, Color(ice, 0.9), 2.5)
		for i in 4:
			var a := TAU * i / 4.0 + 0.5
			draw_line(Vector2.from_angle(a) * r, Vector2.from_angle(a) * r * 1.35, Color("e8fbff"), 2.0)
	elif chill > 0.0:
		var k := clampf(chill / freeze_need(), 0.0, 1.0)
		draw_arc(Vector2.ZERO, r * 1.08, -PI * 0.5, -PI * 0.5 + TAU * k, 24, Color(ice, 0.6), 2.0)
	# Feet: burn flames
	if dots.has("burn"):
		for i in 3:
			var base := Vector2((float(i) - 1.0) * r * 0.55, r * 0.9)
			var h := r * (0.55 + 0.25 * sin(fx_t * 11.0 + float(i) * 2.1))
			draw_colored_polygon(PackedVector2Array([base + Vector2(-r * 0.2, 0.0), base + Vector2(0.0, -h), base + Vector2(r * 0.2, 0.0)]), Color(GameData.DOT_COLORS["burn"], 0.9))
			draw_colored_polygon(PackedVector2Array([base + Vector2(-r * 0.1, 0.0), base + Vector2(0.0, -h * 0.6), base + Vector2(r * 0.1, 0.0)]), Color("ffd36b", 0.95))
	# Body: shock sparks crawling over the sprite, else red drops falling off it
	if shock_t > 0.0:
		var stp := int(fx_t * 14.0)
		for i in 3:
			var a := TAU * float((stp * 37 + i * 61) % 100) / 100.0
			var p0 := Vector2.from_angle(a) * r * 0.85
			var p1 := p0 + Vector2.from_angle(a + 1.3) * r * 0.35
			var p2 := p1 + Vector2.from_angle(a - 1.0) * r * 0.35
			draw_polyline(PackedVector2Array([p0, p1, p2]), Color("fff3a0"), 1.6)
	elif dots.has("bleed"):
		for i in 3:
			var ph := fmod(fx_t * 1.6 + float(i) * 0.33, 1.0)
			draw_circle(Vector2((float(i) - 1.0) * r * 0.5, -r * 0.2 + ph * r * 1.2), maxf(1.6, r * 0.12), Color(GameData.DOT_COLORS["bleed"], 1.0 - ph * 0.6))
	# Overhead: stun stars, else the vulnerable mark, else the weakened arrow
	var oy := -r - 8.0 - (r * 0.75 + 8.0 if elite or champion else 0.0)
	if stun_t > 0.0:
		for i in 3:
			var sp := Vector2((i - 1) * r * 0.6, oy + 2.0 - (4.0 if i == 1 else 0.0))
			var s := maxf(2.5, r * 0.22)
			draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -s), sp + Vector2(s * 0.3, -s * 0.3), sp + Vector2(s, 0), sp + Vector2(s * 0.3, s * 0.3), sp + Vector2(0, s), sp + Vector2(-s * 0.3, s * 0.3), sp + Vector2(-s, 0), sp + Vector2(-s * 0.3, -s * 0.3)]), Color("ffe066"))
	elif not dmg_taken.is_empty():
		var vs := maxf(3.0, r * 0.25)
		draw_colored_polygon(PackedVector2Array([Vector2(0, oy - vs), Vector2(vs, oy), Vector2(0, oy + vs), Vector2(-vs, oy)]), Color("c58cff"))
	elif weaken_t > 0.0:
		var ws := maxf(3.0, r * 0.25)
		draw_colored_polygon(PackedVector2Array([Vector2(-ws, oy - ws * 0.6), Vector2(ws, oy - ws * 0.6), Vector2(0, oy + ws)]), Color("9aa86a"))


func _process(delta: float) -> void:
	flash -= delta
	if flash <= 0.0:
		set_process(false)
		queue_redraw()


## Mirror a hand-made sprite to face the way it is walking (vector creatures are symmetric, so they ignore it).
func face_toward(vx: float) -> void:
	if absf(vx) < 8.0:
		return
	var nd := 1.0 if vx > 0.0 else -1.0
	if nd != face_dir:
		face_dir = nd
		if CreatureArt.sprite_override(type_id) != null:
			queue_redraw()


## Idle / walk animation, called by World each physics frame while the enemy walks: slimes
## squash and stretch, bats bob and tilt, wraiths sway, the rest waddle. Node transform only,
## so it costs no redraw.
func animate(delta: float) -> void:
	if frozen_t > 0.0:
		return  # frozen solid: the pose is held
	if walk_phase == 0.0:
		walk_phase = randf() * TAU
	walk_phase += delta * (5.0 + speed * 0.03)
	match shape:
		"slime":
			var s := sin(walk_phase) * 0.08
			scale = Vector2(1.0 + s, 1.0 - s)
		"bat":
			rotation = sin(walk_phase * 0.8) * 0.12
			scale = Vector2(1.0, 1.0 + sin(walk_phase * 2.0) * 0.07)
		"wraith":
			rotation = sin(walk_phase * 0.45) * 0.09
		_:
			var s := absf(sin(walk_phase)) * 0.06
			scale = Vector2(1.0 - s * 0.5, 1.0 + s)
			rotation = sin(walk_phase) * 0.06


## The Hoarder Goblin: a small gold-eared thief with a sack on its back that swells with the
## gems it has gathered. Drawn shape by shape (there is only ever a couple of them).
func _draw_goblin() -> void:
	var r := radius
	var ol := CreatureArt.OUTLINE
	var c := status_tint(color)
	var fill := clampf(float(sack_count) / float(GameData.GOBLIN_SACK_FULL), 0.0, 1.0)
	var sr := r * (0.65 + GameData.GOBLIN_SACK_GROWTH * fill)
	draw_set_transform(Vector2(0, r * 0.9), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, r * 1.2 + sr * 0.5, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var sc := Vector2(-r * 0.55, -sr * 0.35)  # the sack, behind and above the body
	draw_circle(sc, sr + 2.0, ol)
	draw_circle(sc, sr, status_tint(Color("a98a52")))
	draw_circle(sc + Vector2(-sr * 0.3, -sr * 0.3), sr * 0.35, status_tint(Color("c9ac78")))
	draw_line(sc + Vector2(-sr * 0.35, -sr * 0.85), sc + Vector2(sr * 0.35, -sr * 0.85), ol, 3.0)
	if sack_count > 0:  # a glint of XP showing at the sack's mouth
		draw_circle(sc + Vector2(0, -sr * 0.95), 2.5 + 3.0 * fill, status_tint(Color("7be0ff")))
	for s in [-1.0, 1.0]:  # long ears
		CreatureArt.shape(self, PackedVector2Array([Vector2(s * r * 0.5, -r * 0.5), Vector2(s * r * 1.5, -r * 0.9), Vector2(s * r * 0.8, -r * 0.1)]), c, ol, 1.5)
	draw_circle(Vector2.ZERO, r + 2.0, ol)
	draw_circle(Vector2.ZERO, r, c)
	draw_circle(Vector2(-r * 0.3, -r * 0.2), r * 0.18, Color.WHITE if flash > 0.0 else Color("2b1d12"))
	draw_circle(Vector2(r * 0.3, -r * 0.2), r * 0.18, Color.WHITE if flash > 0.0 else Color("2b1d12"))
	_draw_status(r)


var art_top := 0.0  # top of the hand-made sprite as last drawn (0 for vector art): bars go above it


func _draw() -> void:
	if is_goblin:
		_draw_goblin()
		return
	var c := status_tint(color)
	var r := radius
	# Ability telegraphs: a danger lane before a charge, a tightening ring before other moves
	if ab_state == "windup":
		var k := 1.0 - ab_t / maxf(float(ab["windup"]), 0.01)
		var tc: Color = ab["color"]
		if ab.get("lane", false):
			var lane := ab_dir * float(ab["speed"]) * float(ab["time"])
			draw_line(Vector2.ZERO, lane, Color(tc, 0.12 + 0.22 * k), r * 2.0)
			draw_line(Vector2.ZERO, lane, Color(tc.lightened(0.3), 0.75), 2.0)
		else:
			draw_arc(Vector2.ZERO, r + 4.0 + 10.0 * (1.0 - k), 0.0, TAU, 24, Color(tc, 0.35 + 0.6 * k), 2.5)
	# Elites and champions stand in a glowing pool of their color, under their feet
	if elite or champion:
		var gc: Color = GameData.EVENTS["champions"]["color"] if champion else (GameData.VAULT_COLOR if vault else Color("ffd36b"))
		draw_set_transform(Vector2(0, r * 0.9), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, r * 1.7, Color(gc, 0.14))
		draw_circle(Vector2.ZERO, r * 1.3, Color(gc, 0.18))
		draw_arc(Vector2.ZERO, r * 1.7, 0.0, TAU, 40, Color(gc, 0.85), 2.5 / 0.36 * 0.5)
		if vault:  # a second, wider ring so it reads apart from a plain elite
			draw_arc(Vector2.ZERO, r * 2.2, 0.0, TAU, 40, Color(gc, 0.55), 2.5 / 0.36 * 0.4)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Camp guards are ringed in red, so they read as a camp's from a distance (feedback 59, 78)
	if camp != null:
		draw_arc(Vector2.ZERO, r * 1.2 + 2.0, 0.0, TAU, 32, Color("ff4d3a", 0.9), 3.0)
	# The creature itself, in the heroes' outlined, cel-shaded style (creature_art.gd): one baked
	# picture when the atlas is ready (status effects tint it), else drawn shape by shape
	var art: Array = CreatureArt.baked(type_id, flash > 0.0)
	art_top = 0.0
	if not art.is_empty():
		CreatureArt.baked_shadow(self, Vector2(0, r * 0.9), r)
		var k := r / (float(GameData.ENEMIES[type_id]["radius"]) * CreatureArt.BAKE_SCALE)
		var region: Rect2 = art[1]
		var centre: Vector2 = art[2]
		if CreatureArt.sprite_override(type_id) != null:
			art_top = -centre.y * k
		var mirror: bool = (face_dir > 0.0) != (GameData.ENEMIES[type_id].get("sprite_faces", "right") == "right") and CreatureArt.sprite_override(type_id) != null
		if mirror:  # flipped about the hitbox centre
			draw_texture_rect_region(art[0], Rect2(Vector2((centre.x - region.size.x) * k, -centre.y * k), Vector2(-region.size.x * k, region.size.y * k)), region, status_tint(Color.WHITE))
		else:
			draw_texture_rect_region(art[0], Rect2(-centre * k, region.size * k), region, status_tint(Color.WHITE))
	else:
		var pal: Dictionary = CreatureArt.white() if flash > 0.0 else CreatureArt.palette(c)
		CreatureArt.draw_creature(self, shape, r, pal, {"glow": glow, "frost": frost, "type": type_id, "flash": flash > 0.0})

	_draw_status(r)
	_draw_event_marks(r)
	# Health bar over the head (above horns and ears) with an outline; champions also wear a crown
	if elite or champion:
		var bc: Color = GameData.EVENTS["champions"]["color"] if champion else (GameData.VAULT_COLOR if vault else Color("ffd36b"))
		var w := r * 2.2
		var by := minf(-r * 1.75 - 8.0, art_top - 10.0)
		if champion:
			var top := minf(-r * 1.6, art_top - 2.0)
			CreatureArt.shape(self, PackedVector2Array([Vector2(-r * 0.5, top), Vector2(-r * 0.55, top - r * 0.45), Vector2(-r * 0.25, top - r * 0.2),
				Vector2(0, top - r * 0.6), Vector2(r * 0.25, top - r * 0.2), Vector2(r * 0.55, top - r * 0.45), Vector2(r * 0.5, top)]), bc, CreatureArt.OUTLINE, 1.5)
			by = top - r * 0.6 - 10.0
		draw_rect(Rect2(-w / 2.0 - 1.5, by - 1.5, w + 3.0, 8.0), CreatureArt.OUTLINE)
		draw_rect(Rect2(-w / 2.0, by, w * clampf(hp / max_hp, 0.0, 1.0), 5.0), bc)
		if vault:  # a little treasure chest above the bar: this one pays out a Trait Chest
			var cy := by - 14.0
			draw_rect(Rect2(-9.0, cy - 1.0, 18.0, 13.0), CreatureArt.OUTLINE)
			draw_rect(Rect2(-7.5, cy + 0.5, 15.0, 6.0), bc.lightened(0.15))
			draw_rect(Rect2(-7.5, cy + 6.5, 15.0, 4.0), bc.darkened(0.2))
			draw_rect(Rect2(-1.5, cy + 4.5, 3.0, 4.0), CreatureArt.OUTLINE)


## Event overlays: summoning glow, Sacrifice sigil, shield, retinue buff aura, event guard pennant.
func _draw_event_marks(r: float) -> void:
	var tm := Time.get_ticks_msec() / 1000.0
	if summon_t > 0.0:
		var k := 1.0 - summon_t / maxf(summon_len, 0.01)
		var rc: Color = GameData.EVENTS["ritual"]["color"]
		draw_arc(Vector2.ZERO, r * (2.2 - 1.2 * k), 0.0, TAU, 28, Color(rc, 0.4 + 0.5 * k), 2.5)
		draw_circle(Vector2.ZERO, r * (0.5 + 0.9 * k), Color(rc, 0.18))
	if marked:
		var rc2: Color = GameData.EVENTS["ritual"]["color"]
		var pr := r * 1.5 + sin(tm * 5.0) * 2.0
		draw_arc(Vector2.ZERO, pr, 0.0, TAU, 32, Color(rc2, 0.9), 3.0)
		for i in 5:  # a little pentagram sigil over its head
			var a0 := -PI / 2.0 + TAU * i / 5.0 + tm
			var a1 := -PI / 2.0 + TAU * ((i + 2) % 5) / 5.0 + tm
			draw_line(Vector2.from_angle(a0) * r * 0.9 + Vector2(0, -r * 2.0), Vector2.from_angle(a1) * r * 0.9 + Vector2(0, -r * 2.0), Color(rc2.lightened(0.2), 0.95), 2.0)
	if shielded:
		draw_circle(Vector2.ZERO, r * 1.45, Color(0.5, 0.85, 1.0, 0.2))
		draw_arc(Vector2.ZERO, r * 1.45, 0.0, TAU, 32, Color(0.7, 0.92, 1.0, 0.9), 3.0)
	for i in buff_stacks:
		draw_arc(Vector2.ZERO, r * (1.9 + 0.3 * i), 0.0, TAU, 28, Color(1.0, 0.35, 0.2, 0.75), 2.5)
	if event_guard > 0:  # an event guard wears an amber ring; its Captain a pennant too
		draw_arc(Vector2.ZERO, r * 1.2 + 2.0, 0.0, TAU, 32, Color(GameData.EVENTS["nests"]["color"], 0.95), 3.0)
		if event_guard == 2:
			var top := -r * 1.5
			draw_line(Vector2(0, top), Vector2(0, top - 26.0), Color(0.15, 0.1, 0.1), 3.0)
			draw_colored_polygon(PackedVector2Array([Vector2(0, top - 26.0), Vector2(18, top - 20.0), Vector2(0, top - 14.0)]), Color(GameData.EVENTS["nests"]["color"]))
