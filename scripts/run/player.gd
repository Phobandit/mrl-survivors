extends Node2D
## The player's hero: movement, computed stats, health, XP and weapons.
## Stats combine hero base + hero rank (gacha copies) + relics + hero perk + equipment + the
## weapon traits and generic traits taken this run.

const WEAPON_SCRIPTS := {
	"pistol": preload("res://scripts/run/weapons/pistol.gd"),
	"shotgun": preload("res://scripts/run/weapons/shotgun.gd"),
	"smg": preload("res://scripts/run/weapons/smg.gd"),
	"rifle": preload("res://scripts/run/weapons/rifle.gd"),
	"launcher": preload("res://scripts/run/weapons/launcher.gd"),
	"riot_shield": preload("res://scripts/run/weapons/riot_shield.gd"),
	"greataxe": preload("res://scripts/run/weapons/greataxe.gd"),
	"rapier": preload("res://scripts/run/weapons/rapier.gd"),
	"grenade": preload("res://scripts/run/weapons/grenade.gd"),
}
# Weapon slots: two ranged and one melee-only. When a kind's slots are full, new weapons of that
# kind stop appearing in level-up choices.
const CreatureArt = preload("res://scripts/run/creature_art.gd")
const AnimeStatus = preload("res://scripts/run/anime_status.gd")
const MAX_RANGED := 2
const MAX_MELEE := 1
const MAX_WEAPONS := MAX_RANGED + MAX_MELEE
const BASE_MAGNET := 90.0
const HIT_INVULN := 0.4

var world
var hero_id := ""
var hero: Dictionary = {}
var hero_traits: Array = []  # ids of this hero's unlocked hero traits (GameData.HERO_TRAITS)
var copies := 1
var radius := 14.0
var hp := 100.0
var max_hp := 100.0
var stats: Dictionary = {}
var meta_mods: Dictionary = {}
var facing := Vector2.RIGHT
var moving := false
var walk_t := 0.0
var invuln := 0.0
var level := 1
var xp := 0.0
var xp_next := 5.0
var weapons: Dictionary = {}   # weapon id -> weapon node
var generic_mods: Dictionary = {}   # summed mods from every generic trait taken
var generic_taken: Dictionary = {}  # generic trait id -> times taken
var generic_tiers: Dictionary = {}  # generic trait id -> [times taken at each rarity tier]
var dead := false
var sprite: Texture2D = null   # hero artwork, if the hero has one (else drawn in code)
var art_sprite: Sprite2D = null  # Test Lab's pixel-art body (see _draw_sprite)
var face_left := false         # artwork mirrors to face the last horizontal direction
var shield := 0.0              # Overshield: absorbs damage before HP, never recharges
var buffs: Dictionary = {}     # timed power-up id -> seconds left
var buff_max: Dictionary = {}  # ...and how long it lasted when last taken (the HUD icon's draining ring)
var dodge_cd := 0.0            # seconds until the next dodge is ready
var dodge_t := 0.0             # > 0: dashing / still untouchable after a dash
var dodge_dash := 0.0          # > 0: still moving in the dash
var dodge_dir := Vector2.RIGHT
var dodges := 0
var dodge_ghosts := 0          # Test Lab: counts afterimages, so they alternate colour
var ghosts: Array = []         # afterimages: [world position, age]
var chill_t := 0.0             # > 0: Chilled (Frostveil): walking is slowed by chill_amount
var chill_amount := 0.0
var payday_coins := 0          # Rizzi's Payday (rz_payday): coins in the meter
var hazard_t := 0.0            # > 0: Hazard Pay is giving Attack Speed (seconds left)
var hazard_bonus := 0.0        # ...and how much (set when the hit landed)
var cutrun_t := 0.0            # > 0: Cut and Run is giving armor and damage reduction (seconds left)
var payday_t := 0.0            # > 0: the Payday streak is running (seconds left)


func setup(w, id: String) -> void:
	world = w
	hero_id = id
	hero = GameData.HEROES[id]
	hero_traits = []
	for t in GameData.HERO_TRAITS.get(id, []):
		# Debug "fresh character": only the traits that need no challenge (unlocked from the start)
		var fresh_ok: bool = String(t["challenge"]) == ""
		if (fresh_ok or not Meta.debug_no_hero_traits) and Meta.hero_trait_unlocked(id, t["id"]):
			hero_traits.append(t["id"])
	sprite = GameData.hero_sprite(id)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	copies = int(Meta.heroes.get(id, 1))
	meta_mods = Meta.get_start_mods(id)
	_recalc(true)
	add_weapon(hero["weapon"])
	_recalc(true)  # include stats granted by the starting weapon
	if stats["u_opening_gift"]:  # Herald's Gift (necklace unique): a random power-up to start
		var g: Dictionary = GameData.EQUIPMENT_UNIQUES["opening_gift"]
		apply_powerup(g["powerups"].pick_random(), float(g["duration"]), false)


func _recalc(initial: bool = false) -> void:
	var m: Dictionary = meta_mods.duplicate()
	for w in weapons.values():
		GameData.add_mods(m, w.trait_mods())
	GameData.add_mods(m, generic_mods)
	for bid in buffs:
		GameData.add_mods(m, GameData.POWERUPS[bid]["mods"])
	if hazard_t > 0.0:  # Rizzi's Hazard Pay
		m["attack_speed"] = float(m.get("attack_speed", 0.0)) + hazard_bonus
	var rank_bonus := (copies - 1) * GameData.HERO_RANK_BONUS
	var old_max := max_hp
	stats = GameData.derive_stats(hero, m, rank_bonus)
	max_hp = float(stats["max_hp"])
	if initial:
		hp = max_hp
	elif max_hp > old_max:
		hp += max_hp - old_max
	hp = minf(hp, max_hp)  # max can drop when a buff ends (TODO 143)


## Walks (or dashes) by motion; park props and camp walls block it (Test Lab), dodges included.
func _move(motion: Vector2) -> void:
	if world.park != null:
		motion = world.park.move(position, motion, radius) - position
	if world.obstacles != null:
		position = world.obstacles.move(position, motion, radius)
	else:
		position += motion


func _physics_process(delta: float) -> void:
	if dead:
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	moving = dir != Vector2.ZERO
	if moving:
		facing = dir.normalized()
	dodge_cd = maxf(0.0, dodge_cd - delta)
	dodge_t = maxf(0.0, dodge_t - delta)
	cutrun_t = maxf(0.0, cutrun_t - delta)
	if hazard_t > 0.0:
		hazard_t = maxf(0.0, hazard_t - delta)
		if hazard_t <= 0.0:
			hazard_bonus = 0.0
			_recalc()
	if Input.is_action_just_pressed("dodge"):
		try_dodge()
	if dodge_dash > 0.0:
		var step := minf(dodge_dash, delta)
		dodge_dash -= step
		_move(dodge_dir * float(stats["dodge_dist"]) / GameData.DODGE_TIME * step)
		walk_t += delta
		ghosts.append([position, 0.0])
		if CreatureArt.skin_c:
			AnimeStatus.ghost(self)
	elif moving:
		_move(dir * float(stats["speed"]) * chill_mult() * delta)
		walk_t += delta
	if chill_t > 0.0:
		chill_t -= delta
		if chill_t <= 0.0:
			chill_amount = 0.0
	for g in ghosts:
		g[1] += delta
	ghosts = ghosts.filter(func(g): return g[1] < 0.25)
	if invuln > 0.0:
		invuln -= delta
	var regen_rate: float = float(stats["regen"]) + float(stats["regen_pct"]) * max_hp
	if regen_rate > 0.0:
		heal(regen_rate * delta)
	if not buffs.is_empty():
		var expired := false
		for bid in buffs.keys():
			buffs[bid] -= delta
			if buffs[bid] <= 0.0:
				buffs.erase(bid)
				buff_max.erase(bid)
				expired = true
		if expired:
			_recalc()
	queue_redraw()


## A power-up picked up (or granted). duration < 0 = the power-up's own; either way it is
## scaled by Power-up Duration (helmets).
func apply_powerup(id: String, duration: float = -1.0, picked_up: bool = true) -> void:
	var def: Dictionary = GameData.POWERUPS[id]
	if picked_up and stats["u_powerup_heal"]:  # Vital Spark (necklace unique)
		heal(max_hp * float(GameData.EQUIPMENT_UNIQUES["powerup_heal"]["heal_pct"]))
	match id:
		"shield":
			Sfx.play("shield")
			shield = minf(shield + max_hp * float(def["amount_pct"]), max_hp)
		"magnet":
			Sfx.play("magnet")
			world.magnet_all()
		_:
			Sfx.play("powerup")
			var t: float = float(def["duration"]) if duration < 0.0 else duration
			buffs[id] = maxf(float(buffs.get(id, 0.0)), t * float(stats["powerup"]))  # picking it up again refreshes the timer
			buff_max[id] = buffs[id]
			_recalc()


## Dash the way you're moving (or facing, if standing still). Untouchable while dashing.
func try_dodge() -> bool:
	if dead or dodge_cd > 0.0 or dodge_dash > 0.0:
		return false
	dodges += 1
	dodge_dir = facing
	dodge_dash = GameData.DODGE_TIME
	dodge_t = GameData.DODGE_TIME + GameData.DODGE_GRACE
	dodge_cd = float(stats["dodge_cd"])
	Sfx.play("dodge")
	if stats["u_dodge_ward"]:  # Dodge Ward (necklace unique): a small overshield
		shield = minf(shield + max_hp * float(GameData.EQUIPMENT_UNIQUES["dodge_ward"]["shield_pct"]), max_hp)
	var prev = world.dmg_source
	for w in weapons.values():
		world.dmg_source = w
		w.on_dodge(dodge_dir)
	world.dmg_source = prev
	return true


## The weapon this hero started with (event traits apply to it).
func start_weapon():
	return weapons.get(hero["weapon"])


func is_dodging() -> bool:
	return dodge_t > 0.0


## Chill: slows walking (not dodging) by `amount` for `duration` seconds. The strongest
## active chill wins; it never goes past GameData.CHILL_MAX. Dodging shrugs it off.
func apply_chill(amount: float, duration: float) -> void:
	if dead or dodge_t > 0.0 or world.boss_defeated:
		return
	chill_amount = minf(GameData.CHILL_MAX, maxf(chill_amount if chill_t > 0.0 else 0.0, amount))
	chill_t = maxf(chill_t, duration)


func chill_mult() -> float:
	return 1.0 - chill_amount if chill_t > 0.0 else 1.0


## Block Chance: an enemy shot about to hit is blocked (no damage) on a successful roll.
func roll_block() -> bool:
	return float(stats.get("block_chance", 0.0)) > 0.0 and randf() < float(stats["block_chance"])


## The "Blocked" pop over the hero.
func show_block(at: Vector2) -> void:
	Sfx.play("block")
	world.spawn_effect("ring", at, Color("8fb0d8"), 12.0, 0.18)
	world.spawn_effect("text", position + Vector2(0, -30), Color("cfe0ff"), 0.0, 0.5, "Blocked", 14)


## Flat armor right now: the stat plus Cut and Run's temporary bonus (Hazard Pay and The Boss's Cut read this).
func total_armor() -> float:
	return float(stats["armor"]) + (GameData.CUTRUN_ARMOR if cutrun_t > 0.0 else 0.0)


func take_damage(amount: float) -> void:
	if dead or invuln > 0.0 or dodge_t > 0.0 or world.boss_defeated:
		return
	# Armor removes a flat amount, then damage reduction (body armor) a share of the rest.
	var armor := float(stats["armor"])
	var reduction := float(stats["damage_reduction"])
	if cutrun_t > 0.0:  # Rizzi's Cut and Run
		armor += GameData.CUTRUN_ARMOR
		reduction = minf(GameData.DAMAGE_REDUCTION_CAP, reduction + GameData.CUTRUN_REDUCTION)
	var dmg := maxf(1.0, (amount - armor) * (1.0 - reduction))
	invuln = HIT_INVULN
	if "rz_hazard" in hero_traits and bool(world.mode.get("rizzi_payday", false)):  # Hazard Pay: Attack Speed per point of Armor
		hazard_bonus = GameData.HAZARD_ATTACK_PER_ARMOR * maxf(0.0, armor)
		hazard_t = GameData.HAZARD_TIME
		_recalc()
	if shield > 0.0:
		var absorbed := minf(shield, dmg)
		shield -= absorbed
		dmg -= absorbed
		world.spawn_effect("text", position + Vector2(0, -24), Color("8fb8ff"), 0.0, 0.6, str(roundi(absorbed)), 16)
		if dmg <= 0.0:
			Sfx.play("shield_hit")
			_notify_hurt()
			return
	hp -= dmg
	Sfx.play("hurt")
	world.spawn_effect("text", position + Vector2(0, -24), Color("ff6b6b"), 0.0, 0.6, str(roundi(dmg)), 16)
	if hp <= 0.0:
		hp = 0.0
		dead = true
		world.on_player_died()
		return
	_notify_hurt()


func _notify_hurt() -> void:
	var prev = world.dmg_source
	for w in weapons.values():
		world.dmg_source = w
		w.on_player_hurt()
	world.dmg_source = prev


func heal(amount: float) -> void:
	hp = minf(hp + amount * float(stats["heal_mult"]), max_hp)


func add_xp(amount: float) -> void:
	xp += amount * float(stats["xp"])
	while xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = 5.0 + (level - 1) * 9.0 + maxi(0, level - 20) * 6.0
		world.request_level_up()


## How many held weapons are melee (true) or ranged (false).
func weapon_count(melee: bool) -> int:
	var n := 0
	for wid in weapons:
		if GameData.is_melee(wid) == melee:
			n += 1
	return n


## True if a free slot of the right kind (ranged / melee) is open for this weapon.
func has_slot_for(id: String) -> bool:
	var melee := GameData.is_melee(id)
	return weapon_count(melee) < (MAX_MELEE if melee else MAX_RANGED)


func add_weapon(id: String) -> void:
	var w = WEAPON_SCRIPTS[id].new()
	w.setup(self, world, id)
	weapons[id] = w
	add_child(w)


# --- Level-up choices ------------------------------------------------------------

## Rolls n level-up cards: generic stat traits with a rolled rarity tier (weapons come from rewards,
## see weapon_reward_options). `exclude` = option keys (option_key) already on screen, so a
## refilled slot never repeats a card. Banished cards (Banish Seal) never appear. No repeated
## generic stat per menu.
func get_upgrade_options(n: int = 3, exclude: Array = []) -> Array:
	var result: Array = []
	var used_generic := {}
	for o in exclude:
		if o.begins_with("generic:"):
			used_generic[o.trim_prefix("generic:")] = true
	for i in n:
		var generic := _roll_generic(used_generic)
		if not generic.is_empty():
			result.append(generic)
		# else: nothing left to offer (everything banished), so the menu is shorter
	return result


## Weapon cards: a level for each held weapon below its cap (`levels`) and a new weapon for each
## one you don't hold, with a free slot and not banished (`new_weapons`).
func _weapon_cards(levels: bool, new_weapons: bool) -> Array:
	var opts: Array = []
	if levels:
		for wid in weapons:
			var w = weapons[wid]
			if w.level < w.max_level():
				opts.append({"kind": "weapon", "id": wid, "level": w.level + 1})  # (levels are all stats)
	if new_weapons:
		for wid in GameData.WEAPONS:
			if not weapons.has(wid) and has_slot_for(wid) and not banished.has("weapon:" + wid):
				opts.append({"kind": "weapon", "id": wid, "level": 1})
	return opts


## Weapon reward cards: kind "new" = new weapons you could carry, "level" = a level for each
## held weapon below its cap. Up to n, never one of `exclude` (option keys), banishes removed.
func weapon_reward_options(kind: String, n: int = 3, exclude: Array = []) -> Array:
	var cards: Array = []
	for o in _weapon_cards(kind == "level", kind == "new"):
		if not option_key(o) in exclude:
			cards.append(o)
	cards.shuffle()
	return cards.slice(0, n)


## A Weapon Trait pick (a Trait Chest): one card per held weapon
## with a trait tier left, for its next tier ({"kind": "trait", "id", "tier"}). [] if none has.
func get_trait_options() -> Array:
	var opts: Array = []
	for wid in weapons:
		var tier: int = weapons[wid].traits.size()
		if tier < GameData.trait_tiers(wid):
			opts.append({"kind": "trait", "id": wid, "tier": tier})
	return opts


## Weapon reward fallback: n generic trait cards that are all at least `min_tier` rarity, none of
## `exclude` (option keys), no repeated stat.
func bonus_options(n: int, exclude: Array = [], min_tier: int = 1) -> Array:
	var used := {}
	for o in exclude:
		if o.begins_with("generic:"):
			used[o.trim_prefix("generic:")] = true
	var cards: Array = []
	for i in n:
		var c := _roll_generic(used, min_tier)
		if not c.is_empty():
			cards.append(c)
	return cards


## A generic trait card, or {} when every generic stat is used in this menu or banished.
func _roll_generic(used: Dictionary, min_tier: int = 0) -> Dictionary:
	var ids: Array = GameData.GENERIC_TRAITS.keys().filter(func(k): return not used.has(k) and generic_available(k))
	if ids.is_empty():
		return {}
	var id: String = ids.pick_random()
	used[id] = true
	return {"kind": "generic", "id": id, "tier": GameData.roll_generic_tier(min_tier)}


## True if a level-up menu could show at least one card right now.
func has_any_option() -> bool:
	for k in GameData.GENERIC_TRAITS:
		if generic_available(k):
			return true
	return false


## Whether a generic trait can show up on a card: not banished, and for "needs_dot" ones
## (Virulence, Agony) only once a weapon has a burn / poison / bleed trait.
func generic_available(k: String) -> bool:
	if banished.has("generic:" + k):
		return false
	return not GameData.GENERIC_TRAITS[k].get("needs_dot", false) or has_dot_trait()


## True if any weapon carries a trait that burns, poisons or bleeds (has a "dot_chance").
func has_dot_trait() -> bool:
	for w in weapons.values():
		for t in w.traits:
			if GameData.find_trait(w.id, t).has("dot_chance"):
				return true
	return false


## What a card is, for banishing and de-duplication: "generic:might",
## "weapon:rapier" (a new weapon or a level of one), "trait:rifle" (a weapon trait fork).
static func option_key(o: Dictionary) -> String:
	return "%s:%s" % [o["kind"], o["id"]]


# --- Consumables (Banish Seal, Echo Charm) ----------------------------------------
# Banishing removes the natural unit behind a card for the rest of the run: a generic trait
# with all its tiers, or a weapon you don't hold. Levels and
# trait forks of weapons you hold are the game's required progression: never banishable.

var banished := {}  # option_key -> true, for this run only (never saved)


## [can_banish, reason when not]
func banish_check(o: Dictionary) -> Array:
	match o["kind"]:
		"trait":
			return [false, Loc.t("Weapon trait forks are part of the weapon's progression and can't be banished.")]
		"weapon":
			if weapons.has(o["id"]):
				return [false, Loc.t("Levels of a weapon you carry can't be banished.")]
			return [true, Loc.t("Banish %s: it won't be offered again this run.") % GameData.WEAPONS[o["id"]]["name"]]
		"generic":
			return [true, Loc.t("Banish %s and all its tiers for the rest of this run.") % GameData.GENERIC_TRAITS[o["id"]]["name"]]
	return [false, Loc.t("This card can't be banished.")]


func banish(o: Dictionary) -> void:
	banished[option_key(o)] = true


## [can_echo, reason when not]. Echo applies a card twice, so it needs room for two steps.
func echo_check(o: Dictionary) -> Array:
	match o["kind"]:
		"trait":
			return [false, Loc.t("A weapon trait fork is a single permanent choice: it can't be taken twice.")]
		"weapon":
			if int(o["level"]) == 1:
				return [false, Loc.t("A new weapon is a one-time unlock: it can't be taken twice.")]
			var after := int(o["level"]) + 1
			var cap := GameData.WEAPON_MAX_LEVEL
			if after > cap:
				return [false, Loc.t("This weapon reaches its level cap (%d) with this pick.") % cap]
			return [true, Loc.t("Echo: %s gains two levels (to %d).") % [GameData.WEAPONS[o["id"]]["name"], after]]
		"generic":
			return [true, Loc.t("Echo: take %s twice.") % GameData.GENERIC_TRAITS[o["id"]]["name"]]
	return [false, Loc.t("This card can't be echoed.")]


func apply_upgrade(o: Dictionary) -> void:
	match o["kind"]:
		"weapon":
			if weapons.has(o["id"]):
				weapons[o["id"]].level_up()
			else:
				add_weapon(o["id"])
			_recalc()  # some weapons grant stats (Riot Shield armor)
		"add_trait":  # a Weapon Trait pick: the trait only, no level
			if weapons.has(o["id"]):
				weapons[o["id"]].add_trait(o["trait"])
				_recalc()
		"generic":
			GameData.add_mods(generic_mods, GameData.GENERIC_TRAITS[o["id"]]["tiers"][o["tier"]])
			generic_taken[o["id"]] = int(generic_taken.get(o["id"], 0)) + 1
			if not generic_tiers.has(o["id"]):
				generic_tiers[o["id"]] = [0, 0, 0, 0]
			generic_tiers[o["id"]][o["tier"]] += 1
			_recalc()
		"heal":
			heal(max_hp * 0.3)
		"crystals":
			world.crystals_found += GameData.CRYSTAL_CARD


# --- Drawing ---------------------------------------------------------------------

func _draw() -> void:
	var bob := sin(walk_t * 14.0) * 2.0 if moving else 0.0
	var body := Vector2(0, -bob)

	# Dodge afterimages, fading out behind the dash
	if CreatureArt.skin_c:
		AnimeStatus.speed_lines(self)
	for g in ([] if CreatureArt.skin_c else ghosts):
		var ga: float = 0.45 * (1.0 - float(g[1]) / 0.25)
		var off: Vector2 = g[0] - position
		if sprite != null:
			_draw_sprite(body + off, Color(0.6, 0.85, 1.0, ga))
		else:
			draw_circle(body + off, radius, Color(0.6, 0.85, 1.0, ga))

	draw_set_transform(Vector2(0, radius * 0.9), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if sprite != null:
		_draw_sprite(body)
	else:
		# A chibi figure in the same style as the hero artwork (creature_art.gd)
		if absf(facing.x) > 0.2:
			face_left = facing.x < 0.0
		var blink := invuln > 0.0 and int(invuln * 20.0) % 2 == 0
		CreatureArt.draw_hero(self, Vector2(0, radius + 2.0), 56.0, hero["color"], -1.0 if face_left else 1.0,
			{"style": CreatureArt.hero_style(hero_id), "flash": blink, "bob": bob / 56.0 * 2.6})

	# Active buffs: small colored motes circling the hero
	var i := 0
	for bid in buffs:
		var a := walk_t * 3.0 + Time.get_ticks_msec() / 400.0 + i * TAU / buffs.size()
		if CreatureArt.skin_c:
			AnimeStatus.star(self, body + Vector2.from_angle(a) * (radius + 11.0), 5.0, GameData.POWERUPS[bid]["color"])
		else:
			draw_circle(body + Vector2.from_angle(a) * (radius + 9.0), 3.0, GameData.POWERUPS[bid]["color"])
		i += 1
	if shield > 0.0:
		if CreatureArt.skin_c:
			AnimeStatus.overshield(self, body)
		else:
			_draw_shield(body)
	if chill_t > 0.0 and CreatureArt.skin_c:
		AnimeStatus.chilled(self, body)
	elif chill_t > 0.0:  # Chilled: a frosty ring with ice crystals around the feet
		var cc: Color = GameData.CHILL_COLOR
		var fade := clampf(chill_t / 0.4, 0.0, 1.0)
		draw_set_transform(Vector2(0, radius * 0.9), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, radius + 8.0, Color(cc, 0.18 * fade))
		draw_arc(Vector2.ZERO, radius + 8.0, 0.0, TAU, 32, Color(cc, 0.8 * fade), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for k in 4:
			var cp := body + Vector2.from_angle(TAU * k / 4.0 + Time.get_ticks_msec() / 900.0) * (radius + 6.0)
			draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -4), cp + Vector2(2, 0), cp + Vector2(0, 4), cp + Vector2(-2, 0)]), Color(cc.lightened(0.4), fade))

	var w := 38.0
	var y := radius + 9.0
	draw_rect(Rect2(-w / 2.0, y, w, 5.0), Color(0.1, 0.0, 0.0, 0.8))
	draw_rect(Rect2(-w / 2.0, y, w * clampf(hp / max_hp, 0.0, 1.0), 5.0), Color("e2443b"))
	if shield > 0.0:
		draw_rect(Rect2(-w / 2.0, y + 6.0, w * clampf(shield / max_hp, 0.0, 1.0), 3.0), Color("8fb8ff"))
		y += 4.0
	# Dodge recharge: a thin bar that fills while on cooldown, then a pip when it's ready
	if dodge_cd > 0.0:
		var k := clampf(1.0 - dodge_cd / float(stats["dodge_cd"]), 0.0, 1.0)
		draw_rect(Rect2(-w / 2.0, y + 7.0, w, 2.0), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-w / 2.0, y + 7.0, w * k, 2.0), Color(0.55, 0.85, 1.0, 0.85))
	else:
		draw_circle(Vector2(0, y + 8.5), 2.2, Color(0.55, 0.85, 1.0, 0.9))


## The overshield: a glassy bubble around the whole drawn hero (it used to be a ring the size of
## the 14 px hit circle, which only went round the feet; feedback 2026-12-01). A slow shimmer runs
## round its edge.
func _draw_shield(body: Vector2) -> void:
	var h := 66.0 if sprite != null else 56.0  # the hero art's height above the feet
	var feet := body + Vector2(0, radius + 2.0)
	var c := feet + Vector2(0, -h * 0.47)
	var rx := h * 0.52  # wide enough for tails and capes
	var ry := h * 0.6
	draw_set_transform(c, 0.0, Vector2(rx / ry, 1.0))
	draw_circle(Vector2.ZERO, ry, Color(0.55, 0.72, 1.0, 0.13))
	draw_arc(Vector2.ZERO, ry, 0.0, TAU, 48, Color(0.6, 0.78, 1.0, 0.85), 2.5 * ry / rx)
	var a := Time.get_ticks_msec() / 700.0
	draw_arc(Vector2.ZERO, ry - 3.0, a, a + 0.9, 16, Color(0.9, 0.96, 1.0, 0.55), 2.0 * ry / rx)
	draw_arc(Vector2.ZERO, ry * 0.8, PI * 1.15, PI * 1.45, 10, Color(1, 1, 1, 0.35), 3.0 * ry / rx)  # glint
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The Test Lab pixel-art body for this hero ("sprite_c" in GameData.HEROES), or null (menus and the main game keep "sprite").
func _lab_sprite() -> Texture2D:
	if not CreatureArt.skin_c or not GameData.HEROES[hero_id].has("sprite_c"):
		return null
	var path: String = GameData.HEROES[hero_id]["sprite_c"]
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Test Lab: where this hero's hands are, from the hit circle, so held weapons and swings are drawn there (looks only).
func hand() -> Vector2:
	return GameData.HEROES[hero_id].get("sprite_c_hand", Vector2.ZERO) if CreatureArt.skin_c else Vector2.ZERO


## Test Lab's 8-facing sheet for this hero ("sprite_c_walk" or "sprite_c_idle8"), or null.
func _lab_sheet(key: String) -> Texture2D:
	var path: String = GameData.HEROES[hero_id].get(key, "")
	return load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null


## Hero artwork, about 66 px tall with the feet just below the hit circle. It mirrors to face
## the way the hero last moved and flickers while invulnerable after a hit.
func _draw_sprite(body: Vector2, tint: Color = Color.WHITE) -> void:
	var lab_tex := _lab_sprite()
	if lab_tex != null:  # Test Lab: the pixel-art body that matches the enemy sprites (a child Sprite2D: draw_texture came out as a white box)
		if absf(facing.x) > 0.2:
			face_left = facing.x < 0.0
		if art_sprite == null:
			art_sprite = Sprite2D.new()
			art_sprite.centered = false
			art_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(art_sprite)
		var hero: Dictionary = GameData.HEROES[hero_id]
		var frames := int(hero.get("sprite_c_frames", 1))
		var key := "sprite_c_walk" if moving else "sprite_c_idle8"
		var sheet := _lab_sheet(key)
		if sheet != null:  # all eight facings are their own frames, so nothing mirrors
			var columns := int(hero.get(key + "_frames", 8))
			var cell := sheet.get_size() / Vector2(columns, 8)
			var row := posmod(roundi(atan2(facing.x, facing.y) / (PI / 4.0)), 8)  # 0 = toward the camera, then anticlockwise on screen
			var clock := walk_t if moving else Time.get_ticks_msec() * 0.001
			art_sprite.frame = 0
			art_sprite.texture = sheet
			art_sprite.hframes = columns
			art_sprite.vframes = 8
			art_sprite.frame = row * columns + int(clock * float(hero.get(key + "_fps", 10.0))) % columns
			art_sprite.scale = Vector2.ONE
			art_sprite.position = body + Vector2(-floorf(cell.x * 0.5), radius + 2.0 - float(hero.get(key + "_feet", cell.y)))
			art_sprite.visible = true
			var blw := invuln > 0.0 and int(invuln * 20.0) % 2 == 0
			art_sprite.modulate = Color(1.6, 1.6, 1.6, 0.7) if blw and tint == Color.WHITE else tint
			return
		art_sprite.frame = 0
		art_sprite.vframes = 1
		art_sprite.texture = lab_tex
		art_sprite.hframes = frames
		art_sprite.frame = int(Time.get_ticks_msec() * 0.001 * float(hero.get("sprite_c_fps", 0.0))) % frames
		art_sprite.visible = true
		var kk := float(GameData.HEROES[hero_id].get("sprite_c_height", 84.0)) / lab_tex.get_height()
		art_sprite.scale = Vector2(-kk if face_left else kk, kk)
		var mid := float(hero.get("sprite_c_center", lab_tex.get_width() * 0.5 / frames))
		art_sprite.position = body + Vector2(mid * kk if face_left else -mid * kk, radius + 2.0 - lab_tex.get_height() * kk)
		var bl := invuln > 0.0 and int(invuln * 20.0) % 2 == 0
		art_sprite.modulate = Color(1.6, 1.6, 1.6, 0.7) if bl and tint == Color.WHITE else tint
		return
	if art_sprite != null:
		art_sprite.visible = false
	const ART := 256.0
	const FEET := 242.0
	const HEIGHT := 224.0
	if absf(facing.x) > 0.2:
		face_left = facing.x < 0.0
	var k := 66.0 / HEIGHT
	var feet := body + Vector2(0, radius + 2.0)
	var blink := invuln > 0.0 and int(invuln * 20.0) % 2 == 0
	draw_set_transform(feet, 0.0, Vector2(-k if face_left else k, k))
	draw_texture(sprite, Vector2(-ART / 2.0, -FEET), Color(1.6, 1.6, 1.6, 0.7) if blink and tint == Color.WHITE else tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
