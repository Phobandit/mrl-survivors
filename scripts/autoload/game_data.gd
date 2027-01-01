extends Node
## Static game definitions: gacha tuning, heroes, relics, weapons, traits and enemies.
## Everything here is plain data so balance can be tweaked in one place.

const RUN_LENGTH := 600.0  # seconds until the boss appears; defeating it wins the run
# --- Crystal economy (feedback 2026-12-01: much less income) -----------------------------------
# Target: a good push into a run (dying around 5-6 min) earns about 1 summon (100 crystals); a
# full run (the boss defeated) 2 to 3 (200-300), with only a chance at higher-tier currency.
# Run reward = (minutes x RUN_CRYSTALS_PER_MIN + kills x RUN_CRYSTALS_PER_KILL + crystals picked
# up + VICTORY_BONUS on a win) x crystal gain x the stage's reward_mult.
const VICTORY_BONUS := 75              # crystals for defeating the boss
const RUN_CRYSTALS_PER_MIN := 7.0      # was 12
const RUN_CRYSTALS_PER_KILL := 0.015   # was 0.08
const KILL_CRYSTAL_CHANCE := 0.012     # a normal kill drops a small crystal pickup...
const KILL_CRYSTALS := [1, 2]          # ...worth this much
const ELITE_CHEST_CRYSTALS := 5        # an elite's chest, beside its level-up
const BOSS_CRYSTALS := 12              # crystals in the boss's burst (12 pickups of 1; was 36)
const EVENT_TRAIT_SLOTS := 3            # a weapon holds at most this many event traits (feedback 2026-12-04)
const CHEST_CHOICES := 3                # an Event / Camp Chest offers up to this many traits to pick from (feedback 58e)
const CHEST_FALLBACK_CRYSTALS := 20    # an Event / Camp / Trait Chest with nothing left to give
const CRYSTAL_CARD := 5                # the "Crystal Cache" level-up card
const VICTORY_TOKEN_CHANCE := 0.35     # each gold currency in a stage's victory_tokens drops with this chance

# Spawn ramp: enemy spawning starts at SPAWN_RAMP_START of full rate and rises linearly to
# full rate at SPAWN_RAMP_TIME seconds. Applies to the steady spawns and swarm sizes.
const SPAWN_RAMP_START := 0.25
const SPAWN_RAMP_TIME := 480.0  # 8 minutes
# The steady spawn rate is (1 + time / SPAWN_GROWTH_TIME) enemies a second times the stage's
# spawn_mult and the ramp above: it gains one extra enemy a second every SPAWN_GROWTH_TIME
# seconds.
const SPAWN_GROWTH_TIME := 24.0
# Global multiplier on the steady spawn rate and swarm sizes (0.5 = half as many enemies).
const SPAWN_COUNT_SCALE := 0.5
# Baseline difficulty dials, both modes (Test Lab playtest, 7 Dec 2026: +30% spawns and +30% enemy health felt right).
const SPAWN_RATE_SCALE := 1.3          # multiplies the steady spawn rate
const HP_BASELINE_SCALE := 1.3         # multiplies every normal enemy's health (not the stage boss)
# Pack spawns (GAME_MODES "pack_spawns", Test Lab): the steady spawn rate above counts PACKS per second
# there, divided by PACK_RATE_DIVISOR (about an average pack's size, so the flow starts near the old
# enemies-per-second). Each pack is one enemy type, ENEMY_PACKS[type] = [min, max] rolled, times the
# map's "density" (a stage key, 1.0 = normal), rounded. Members land within PACK_SPREAD px of the spot.
const PACK_RATE_DIVISOR := 4.0
# The pack rate never drops below PACK_MIN_RATE (a pack every 10 s; only matters in the first ~35 s),
# and the run starts with PACK_OPENING_ACC of a pack already counted, so the first one is ~2 s in.
const PACK_MIN_RATE := 0.1
const PACK_OPENING_ACC := 0.8
const PACK_SPREAD := 70.0
const ENEMY_PACKS := {
	"slime": [6, 10], "ember_slime": [6, 10], "frost_slime": [6, 10],
	"bat": [4, 7], "imp": [4, 7], "snow_wisp": [4, 7],
	"skeleton": [2, 4], "ash_knight": [2, 4], "rime_archer": [2, 4],
	"wraith": [1, 3], "flame_wraith": [1, 3], "ice_wraith": [1, 3],
	"brute": [1, 2], "magma_brute": [1, 2], "yeti": [1, 2],
}
# Hoarder Goblin: a skittish, harmless thief that gathers XP gems off screen and drops all the XP
# it collected when killed. It is not in ENEMIES (never in a stage roster, never baked).
const GOBLIN_ID := "hoarder_goblin"
const GOBLIN_MAX_ALIVE := 2
const GOBLIN_COOLDOWN := 45.0         # seconds between spawns
const GOBLIN_CHECK_EVERY := 2.0       # how often the spawner looks for a gem cluster
const GOBLIN_CLUSTER_GEMS := 40       # an off-screen cluster this big attracts one
const GOBLIN_CLUSTER_CELL := 500.0    # cluster = gems in one grid square of this size (px)
const GOBLIN_SPAWN_NEAR := 260.0      # it appears within this distance of the cluster's centre
const GOBLIN_SPAWN_MARGIN := 250.0    # ...and always at least this far off screen
const GOBLIN_HP := 22.0               # base HP, times the run's enemy HP multiplier
const GOBLIN_RADIUS := 12.0
const GOBLIN_SPEED_MULT := 0.85       # of the hero's move speed
const GOBLIN_FLEE_DIST := 420.0       # it runs when the hero is closer than this
const GOBLIN_SEEK_DIST := 1400.0      # it heads for the nearest gem within this distance
const GOBLIN_COLLECT_RADIUS := 60.0   # gems this close are picked up
const GOBLIN_SCAN_EVERY := 0.2        # seconds between gem scans
const GOBLIN_COLLECT_PER_SCAN := 12   # gems picked up per scan, at most
const GOBLIN_BURST_MAX := 100         # gems its death burst makes, at most (also limited by room under the cap)
const GOBLIN_SACK_FULL := 300         # gem count at which the sack stops growing
const GOBLIN_SACK_GROWTH := 1.4       # extra sack size at full (1.0 = twice as big)
const GOBLIN_COLOR := Color("d9b24a")
# Vault Guardian (feedback 58h, 74): a rare, tougher elite that always drops a Trait Chest (a weapon
# trait pick plus a free weapon level). No timer: one is earned when half (rounded down) of the
# camps of a size are cleared, once per size (so 3 a run with the three camp sizes). One at a time,
# never a camp guard; it despawns if it is still alive after VAULT_LIFETIME.
const VAULT_LIFETIME := 90.0          # it despawns this long after appearing
const VAULT_HP_MULT := 2.0            # on top of an elite's own HP multiplier
const VAULT_SIZE_MULT := 1.15
const VAULT_COLOR := Color("ffc94d")
# Global HP scale for non-boss enemies (regular, elite, champion, nests). Bosses are unaffected.
const ENEMY_HP_SCALE := 0.7

# --- Gacha tuning -----------------------------------------------------------
const RARITY_NAMES := ["R", "SR", "SSR"]
const MAX_COPIES := 6         # heroes: first copy + 5 rank-ups
const MAX_RELIC_COPIES := 30  # toys (relics) stack much further, for long-term scaling
# Toy tiers by rarity: R = small merch, SR = figures, SSR = large dolls (var: translated by Loc)
var TOY_TIER_NAMES := ["Merch", "Figure", "Doll"]
var TOY_TIER_PLURALS := ["Merch", "Figures", "Dolls"]


var _sprite_cache := {}


## A hero's artwork texture, or null for heroes drawn in code. Loaded once and cached.
func hero_sprite(hero_id: String) -> Texture2D:
	if hero_id == "" or not HEROES.has(hero_id) or not HEROES[hero_id].has("sprite"):
		return null
	if not _sprite_cache.has(hero_id):
		_sprite_cache[hero_id] = load(HEROES[hero_id]["sprite"])
	return _sprite_cache[hero_id]


## Copy limit for a collection kind ("hero" or "relic").
## Heroes that are in the game right now (not "disabled"), in definition order.
func hero_ids() -> Array:
	return HEROES.keys().filter(func(id): return not bool(HEROES[id].get("disabled", false)))


func max_copies(kind: String) -> int:
	return MAX_RELIC_COPIES if kind == "relic" else MAX_COPIES
const OVERFLOW_REFUND := [10, 30, 100]  # crystals refunded for copies past max
const STARTING_CRYSTALS := 0  # a fresh save has no currency: the tutorial's gift buys its first Mystery Box x10
const HERO_RANK_BONUS := 0.06  # +HP and +damage per extra copy of a hero

var RARITY_COLORS := [Color("8fb3d9"), Color("c08cff"), Color("ffc94d")]

# Currencies. Crystals are the basic currency (both Common banners share them); every
# higher banner has its own: Sigils for hero banners, Keys for Mystery Boxes (toys), Ingots for
# equipment banners.
const CURRENCY_ORDER := ["crystals", "silver_sigil", "gold_sigil", "silver_key", "gold_key", "silver_ingot", "gold_ingot"]
# Scrap: what salvaging equipment gives (EQUIP_SALVAGE). A placeholder: nothing spends it yet.
# Rename it here (the id stays). Shown in the Equipment app, not in the banner wallets.
const SALVAGE_CURRENCY := "scrap"
const STARTER_TOKENS := {"silver_sigil": 3, "gold_sigil": 1, "silver_key": 3, "gold_key": 1, "silver_ingot": 3, "gold_ingot": 1}
var CURRENCIES := {
	"crystals": {"name": "Crystals", "plural": "Crystals", "color": Color("ff8ee6"), "source": "Earned from every run"},
	"silver_sigil": {"name": "Silver Sigil", "plural": "Silver Sigils", "color": Color("c9d3e3"), "source": "Elite chests and crystal clusters"},
	"gold_sigil": {"name": "Gold Sigil", "plural": "Gold Sigils", "color": Color("ffc94d"), "source": "Sometimes from defeating the boss"},
	"silver_key": {"name": "Silver Key", "plural": "Silver Keys", "color": Color("c9d3e3"), "source": "Elite chests and crystal clusters"},
	"gold_key": {"name": "Gold Key", "plural": "Gold Keys", "color": Color("ffc94d"), "source": "Sometimes from defeating the boss"},
	"silver_ingot": {"name": "Silver Ingot", "plural": "Silver Ingots", "color": Color("c9d3e3"), "source": "Elite chests"},
	"gold_ingot": {"name": "Gold Ingot", "plural": "Gold Ingots", "color": Color("ffc94d"), "source": "Sometimes from defeating a boss"},
	SALVAGE_CURRENCY: {"name": "Scrap", "plural": "Scrap", "color": Color("9fb8cc"), "source": "Salvaging equipment (what it buys comes later)"},
}

# How runs pay out the higher currencies.
const ELITE_TOKEN_CHANCE := 0.2  # an elite's chest also drops a Silver Sigil, Key or Ingot (evenly); was 0.35
const ELITE_TOKENS := ["silver_sigil", "silver_key", "silver_ingot"]
const VICTORY_TOKENS := {"gold_sigil": 1, "gold_key": 1, "gold_ingot": 1}

# Banners: each category (heroes, relics) has three tiers; higher tiers cost rarer currency
# and lean toward better rewards. rates = [R, SR, SSR], fixed per summon.
# guarantee10 = the minimum rarity a 10x summon always contains.
const BANNER_ORDER := {"hero": ["hero_common", "hero_rare", "hero_legend"], "relic": ["relic_common", "relic_rare", "relic_legend"],
	"equipment": ["equip_common", "equip_rare", "equip_legend"]}
const BANNER_CATEGORIES := ["hero", "relic", "equipment"]  # Summon screen tabs; equipment has no Starlight meter
# Toys (internally still "relics": the pool, RELICS, Meta.relics and the save keep that name).
# false switches them off: no Mystery Boxes, no Collection toys and no toy bonuses in runs.
# Owned toys stay in the save, so setting this back to true restores everything.
const RELICS_ENABLED := true


## Whether runs drop this currency: Keys only pay for relic banners, so they stop dropping
## while relics are off.
func drops_currency(id: String) -> bool:
	return RELICS_ENABLED or not id in ["silver_key", "gold_key"]


## The banner categories in play (BANNER_CATEGORIES without relics while they are off).
func banner_categories() -> Array:
	return BANNER_CATEGORIES.filter(func(c): return RELICS_ENABLED or c != "relic")
var BANNERS := {
	"hero_common": {"name": "Common Hero Banner", "pool": "hero", "tier": 0, "currency": "crystals", "cost": 100,
		"rates": [0.80, 0.17, 0.03], "guarantee10": 1,
		"desc": "Any hero. Paid with crystals, which it shares with the other Common banners."},
	"hero_rare": {"name": "Rare Hero Banner", "pool": "hero", "tier": 1, "currency": "silver_sigil", "cost": 1,
		"rates": [0.45, 0.47, 0.08], "guarantee10": 1,
		"desc": "Nearly half of all summons are SR heroes, and SSR odds are almost triple."},
	"hero_legend": {"name": "Legendary Hero Banner", "pool": "hero", "tier": 2, "currency": "gold_sigil", "cost": 1,
		"rates": [0.10, 0.55, 0.35], "guarantee10": 2,
		"desc": "The best SSR hero odds. Every 10x summon holds at least one SSR hero."},
	# Toys: the "relic" pool's banners are Mystery Boxes (Merch R, Figures SR, Dolls SSR)
	"relic_common": {"name": "Common Mystery Box", "pool": "relic", "tier": 0, "currency": "crystals", "cost": 100,
		"rates": [0.80, 0.17, 0.03], "guarantee10": 1,
		"desc": "Any toy. Paid with crystals, which it shares with the other Common banners."},
	"relic_rare": {"name": "Rare Mystery Box", "pool": "relic", "tier": 1, "currency": "silver_key", "cost": 1,
		"rates": [0.45, 0.47, 0.08], "guarantee10": 1,
		"desc": "Nearly half of all boxes hold a figure, and doll odds are almost triple."},
	"relic_legend": {"name": "Legendary Mystery Box", "pool": "relic", "tier": 2, "currency": "gold_key", "cost": 1,
		"rates": [0.10, 0.55, 0.35], "guarantee10": 2,
		"desc": "The best odds for a large doll. Every 10x opening holds at least one doll."},
	# Equipment: the slot is uniform at random, then the item's affixes roll (roll_equipment).
	"equip_common": {"name": "Common Equipment Banner", "pool": "equipment", "tier": 0, "currency": "crystals", "cost": 100,
		"rates": [0.80, 0.17, 0.03], "guarantee10": 1,
		"desc": "Any slot, with rolled stats. Paid with crystals, like the other Common banners."},
	"equip_rare": {"name": "Rare Equipment Banner", "pool": "equipment", "tier": 1, "currency": "silver_ingot", "cost": 1,
		"rates": [0.45, 0.47, 0.08], "guarantee10": 1,
		"desc": "Nearly half of all summons are SR items (3 affixes), and SSR odds are almost triple."},
	"equip_legend": {"name": "Legendary Equipment Banner", "pool": "equipment", "tier": 2, "currency": "gold_ingot", "cost": 1,
		"rates": [0.10, 0.55, 0.35], "guarantee10": 2,
		"desc": "The best SSR odds: 4 affixes, and SSR rings and necklaces carry a unique effect. Every 10x summon holds an SSR."},
}

# Starlight meters (replace pity): one per category. Only duplicates of items that are already
# maxed (the copies that refund crystals) fill that category's meter, by STARLIGHT_FILL[rarity]. A full
# meter opens that category's Starlight Banner: one free summon that is always an SSR the player
# has not maxed yet (new or a duplicate). If every SSR in the category is maxed, the meter stays
# full and waits, so the free summon is still there when new SSRs are added to the game.
const STARLIGHT_MAX := 100
const STARLIGHT_FILL := [4, 10, 25]  # R, SR, SSR duplicates
var STARLIGHT := {
	"hero": {"name": "Starlight Hero Banner", "desc": "One free summon that is always an SSR hero you haven't maxed: a new one or another copy."},
	"relic": {"name": "Starlight Mystery Box", "desc": "One free box that always holds a doll you haven't maxed: a new one or another copy."},
}
var STARLIGHT_COLOR := Color("ffd36b")
var BANNER_TIER_COLORS := [Color("5a7bb5"), Color("8e44c9"), Color("d4a017")]
var BANNER_TIER_NAMES := ["Common", "Rare", "Legendary"]


## "1 Gold Sigil", "9 Gold Sigils", "900 Crystals"
func currency_text(id: String, amount: int) -> String:
	var c: Dictionary = CURRENCIES[id]
	return "%d %s" % [amount, c["name"] if amount == 1 else c["plural"]]

# --- Burn / poison / bleed ---------------------------------------------------------
# Every damage-over-time effect is one of these kinds (Enemy.dot_kind). Each kind has its own
# chance and damage bonuses (relics), on top of the shared ones (Virulence, Agony).
const DOT_KINDS := ["burn", "poison", "bleed"]
var DOT_COLORS := {"burn": Color("ff6a3d"), "poison": Color("b6ff5a"), "bleed": Color("d8434e")}
# The SSR relics' once-owned effects:
const BURN_SPREAD_RANGE := 90.0     # Ember Brazier: how far a burn tick can leap (x area)
const POISON_CLOUD_HP := 0.2        # Plague Censer: a poisoned enemy below this HP releases a cloud
const POISON_CLOUD_TIME := 4.0
const POISON_CLOUD_RADIUS := 55.0   # x area
const POISON_CLOUD_WANDER := 45.0   # px/s, drifting in a random direction
const MAX_POISON_CLOUDS := 8
const BLEED_BURST_PCT := 0.10       # Crimson Chalice: a bleeding enemy's death blast, x its max HP
const BLEED_BURST_RADIUS := 70.0    # x area, plus the enemy's radius

# --- Status effects (rules since 3 Dec 2026; the old one-slot rules were deleted) ---------------------------------------
# Starting values, to tune in play. See the GDD's Status effects section.
const POISON_PCT_PER_SEC := 0.01    # poison deals this share of the enemy's max HP per second, plus its flat damage
const POISON_TICK_CAP_HITS := 8.0   # one poison tick never exceeds this many of the weapon's base hits
const BLEED_CASH_COOLDOWN := 0.2    # a bleeding enemy cashes in 1 s of bleed per direct hit, at most this often
const CHILL_FREEZE_BASE := 100.0    # Chill meter needed to freeze (x1.5, x2, x2.5 for repeated freezes)
const FREEZE_STEP := 0.5
const FREEZE_STEPS_MAX := 3
const FREEZE_TIME := 2.5            # was 1.5 (feedback 98)
# Cryo rework (feedback 98): weak enemies freeze at a lower meter, big hits add more Chill, and a
# Chill hit that would kill freezes the enemy first (so a "frozen enemy dies" trigger can fire).
const CHILL_REF_HP := 60.0          # an enemy with at least this much max HP needs the full meter...
const CHILL_NEED_MIN := 0.25        # ...weaker ones need proportionally less, down to this share
const CHILL_HIT_K := 4.0            # a hit adds its Chill x (1 + this x hit damage / enemy max HP)...
const CHILL_HIT_MAX := 3.0          # ...up to this many times the flat amount
const LETHAL_HIT_FREEZES := true    # a Chill hit that would kill freezes the enemy just before it dies
const PATH_CHILL_HOLD := 2.0      # weapon paths prototype: no drain this long after a Chill hit
const CHILL_DRAIN := 20.0           # meter lost per second
const CHILL_SLOW_MAX := 0.5         # the meter slows by its own value, up to this
# Trigger vocabulary (status effects plan, step 4): the events a weapon trait can react to. A weapon
# script reacts by defining _on_<event>(e, arg) (see Weapon.trigger); `arg` is the amount for hit /
# crit / shatter and the status id for applied / expired. Counting helpers: Weapon.every_n (every Nth
# time something happens) and Weapon.every_seconds (a repeating timer in _tick); stat inputs:
# Weapon.scaled_by (damage that scales with armor, projectile speed or any player stat).
const TRIGGERS := {
	"hit": "A direct hit by this weapon landed on an enemy (damage over time ticks, arcs and bleed pay-outs are not hits).",
	"crit": "That hit was a critical hit.",
	"kill": "An enemy died of damage this weapon dealt (a damage over time tick counts).",
	"applied": "This weapon put a status on an enemy (arg: the status id from STATUSES).",
	"expired": "A status this weapon put on an enemy ran out (arg: the status id).",
	"freeze": "A Chill meter this weapon filled froze an enemy.",
	"shatter": "A hit this weapon dealt shattered a frozen enemy (arg: the damage after the bonus).",
}

# Damage-taken pool: every "takes X% more damage" effect on an enemy (timed ones from apply_vuln, each
# kept under its own key, and the "while Shocked / Chilled..." bonuses a weapon reports through
# damage_taken_bonus) adds into one sum; the sum is capped here and applied as one multiplier.
const DAMAGE_TAKEN_CAP := 1.0       # +100%
const SHATTER_BONUS := 0.5          # a crit on a frozen enemy (or any trait that sets world.shatter_bonus; none does now): +50% damage, ends the freeze
const STUN_DR := 0.5                # each stun within the reset window lasts this much of the one before
const STUN_MIN := 0.2               # a stun shorter than this is ignored
const CONTROL_RESET := 5.0          # stun and freeze counts reset after this long without the effect
const SHOCK_ARC_COOLDOWN := 0.25
const SHOCK_ARC_RANGE := 120.0
const SHOCK_ARC_PCT := 0.3

# Status catalogue (status effects plan, step 2): one entry per effect. "kind" groups the Glossary page;
# "desc" is the rule in one or two sentences, a format string filled from "args" when shown. "resist" is
# how elites (champions count as elites) and bosses take it, in one place: "time" x how long it lasts,
# "power" x how strong it is (slow amount, weaken amount, poison's share of max HP), "meter" x the Chill
# meter needed to freeze. A missing entry means 1.0. Enemy._res reads these.
var STATUS_KINDS := ["Damage over time", "Control", "Debuff"]
var STATUSES := {
	"burn": {"name": "Burn", "kind": "Damage over time", "color": Color("ff6a3d"),
		"desc": "Damage over time, a tick every 0.5s. Each kind has its own slot, so a burn never replaces a poison or a bleed. Traits can make a burning enemy spread the flames when it dies.",
		"resist": {}},
	"poison": {"name": "Poison", "kind": "Damage over time", "color": Color("b6ff5a"),
		"desc": "Damage over time that grows with the enemy's max HP: %d%% of it every second plus the trait's own damage, with a cap on each tick.",
		"args": [roundi(POISON_PCT_PER_SEC * 100.0)],
		"resist": {"boss": {"power": 0.25}}},
	"bleed": {"name": "Bleed", "kind": "Damage over time", "color": Color("d8434e"),
		"desc": "Damage over time. Every direct hit on a bleeding enemy pays out one second of the bleed at once (at most every %.1fs).",
		"args": [BLEED_CASH_COOLDOWN],
		"resist": {}},
	"chill": {"name": "Chill", "kind": "Control", "color": Color("8fe3ff"),
		"desc": "A meter, not a timer: cold hits fill it, it slows the enemy by its own value (up to %d%%) and drains %d a second. A full meter (%d) freezes the enemy, and each recent freeze makes the next one need up to 2.5x as much.",
		"args": [roundi(CHILL_SLOW_MAX * 100.0), roundi(CHILL_DRAIN), roundi(CHILL_FREEZE_BASE)],
		"resist": {"elite": {"meter": 2.0}, "boss": {"meter": 3.0}}},
	"frozen": {"name": "Frozen", "kind": "Control", "color": Color("bfeaff"),
		"desc": "Can't move, attack or touch you for %.1fs. Only a crit shatters the ice: it deals +%d%% damage and ends the freeze. Back-to-back freezes within %ds need a fuller meter.",
		"args": [FREEZE_TIME, roundi(SHATTER_BONUS * 100.0), roundi(CONTROL_RESET)],
		"resist": {"elite": {"time": 0.5}, "boss": {"time": 0.25}}},
	"slow": {"name": "Slow", "kind": "Control", "color": Color("9fdcff"),
		"desc": "Cuts move speed by a set amount for a short time. It never builds up to anything; cold effects use Chill instead.",
		"resist": {"boss": {"power": 0.5}}},
	"stun": {"name": "Stun", "kind": "Control", "color": Color("ffe066"),
		"desc": "Can't move or touch you. Each stun within %ds of the last lasts half as long, and a stun under %.1fs is ignored.",
		"args": [roundi(CONTROL_RESET), STUN_MIN],
		"resist": {"elite": {"time": 0.5}, "boss": {"time": 0.25}}},
	"shocked": {"name": "Shocked", "kind": "Debuff", "color": Color("fff3a0"),
		"desc": "Hits on a Shocked enemy arc to nearby enemies within %d px for %d%% of the damage, at most every %.2fs.",
		"args": [roundi(SHOCK_ARC_RANGE), roundi(SHOCK_ARC_PCT * 100.0), SHOCK_ARC_COOLDOWN],
		"resist": {"boss": {"time": 0.5}}},
	"vulnerable": {"name": "Vulnerable", "kind": "Debuff", "color": Color("c58cff"),
		"desc": "Takes extra damage from everything for a short time. Also called Marked. Every source adds up (each trait refreshes its own), and the total, with the weapon bonuses against Shocked, Chilled, Stunned, Burning, Poisoned, Bleeding or Weakened enemies, is capped at +%d%%.",
		"args": [roundi(DAMAGE_TAKEN_CAP * 100.0)],
		"resist": {}},
	"weakened": {"name": "Weakened", "kind": "Debuff", "color": Color("9aa86a"),
		"desc": "Deals less damage with its touch and shots (up to 80% less) for a short time.",
		"resist": {"boss": {"power": 0.5}}},
}

# Which statuses each weapon's traits lead with (the weapon identity table of the status plan):
# the Glossary's "Led by" line, and tests/status_test.gd keeps every trait list inside it.
const WEAPON_STATUSES := {
	"pistol": ["burn"], "shotgun": ["stun", "burn"], "smg": ["chill", "frozen", "slow"], "rifle": ["shocked", "vulnerable"],
	"launcher": ["burn", "stun"], "grenade": ["poison", "weakened", "vulnerable"], "riot_shield": ["stun", "weakened"],
	"greataxe": ["bleed", "stun"], "rapier": ["bleed", "slow"],
}


## Names of the weapons that lead with a status (see WEAPON_STATUSES).
func weapons_leading(status: String) -> Array:
	var names: Array = []
	for wid in WEAPON_STATUSES:
		if status in WEAPON_STATUSES[wid]:
			names.append(WEAPONS[wid]["name"])
	return names


# Modifier keys shared by hero perks, relics, equipment and in-run traits.
# [label, is_percent] or [label, false, true] for an on/off effect (shown as the label alone)
var MOD_LABELS := {
	"max_hp_pct": ["Max HP", true],
	"speed_pct": ["Move Speed", true],
	"might_pct": ["Damage", true],
	"attack_speed": ["Attack Speed", true],  # weapon interval = base / (1 + attack speed)
	"area_pct": ["Area", true],
	"area_damage_pct": ["Area Damage", true],  # x damage of explosions, shockwaves, zones and bursts
	"magnet_pct": ["Pickup Radius", true],
	"xp_pct": ["XP Gain", true],
	"crystal_pct": ["Crystal Gain", true],
	"regen": ["HP Regen/s", false],
	"regen_pct": ["Max HP Regen/s", true],  # healing per second as a share of max HP
	"heal_pct": ["Healing Power", true],  # x every heal: regen, orbs, shrines, on-hit heals
	"armor": ["Armor", false],
	"amount": ["Projectiles", false],
	"kill_blast": ["Kill Explosion Chance", true],
	"crit_chance": ["Crit Chance", true],
	"crit_damage": ["Crit Damage", true],
	"proj_speed_pct": ["Projectile Speed", true],
	"flat_damage": ["Damage per hit", false],
	"max_hp_flat": ["Max HP", false],
	"speed_flat": ["Move Speed", false],
	"magnet_flat": ["Pickup Radius", false],
	"dodge_cd_pct": ["Dodge Cooldown", true],
	"dodge_dist_pct": ["Dodge Distance", true],
	"damage_reduction": ["Damage Reduction", true],  # after armor; capped (DAMAGE_REDUCTION_CAP)
	"block_chance": ["Block Chance", true],  # enemy shots blocked outright; capped (BLOCK_CHANCE_CAP)
	"stun_pct": ["Status Duration", true],  # x how long every timed status you cause lasts
	"powerup_pct": ["Power-up Duration", true],
	"proj_pierce": ["Pierce (projectile weapons)", false],
	"proj_amount": ["Projectiles (projectile weapons)", false],
	"chain_chance": ["Chain Chance (projectile weapons)", true],
	"fork_chance": ["Fork Chance (projectile weapons)", true],
	"proj_dot_damage_pct": ["Burn/Bleed Damage (projectile weapons)", true],
	"proj_dot_duration_pct": ["Burn/Bleed Duration (projectile weapons)", true],
	"u_crit_burn": ["Searing Rounds", false, true],
	"u_kill_lightning": ["Stormcaller", false, true],
	"u_seeker": ["Seeker Rounds", false, true],
	"u_conductive": ["Conductive Shots", false, true],
	"u_opening_gift": ["Herald's Gift", false, true],
	"u_dodge_ward": ["Dodge Ward", false, true],
	"u_fourth_card": ["Fourth Card", false, true],
	"u_powerup_heal": ["Vital Spark", false, true],
	"dot_chance": ["Burn/Poison/Bleed Chance", true],  # added to each trait's dot_chance
	"dot_damage_pct": ["Burn/Poison/Bleed Damage", true],
	"burn_chance": ["Burn Chance", true],  # added to burn traits' dot_chance only
	"poison_chance": ["Poison Chance", true],
	"bleed_chance": ["Bleed Chance", true],
	"burn_damage_pct": ["Burn Damage", true],
	"poison_damage_pct": ["Poison Damage", true],
	"bleed_damage_pct": ["Bleed Damage", true],
	"burn_spread": ["chance per burn tick to spread it to a nearby enemy", true],
	"poison_cloud": ["Poisoned enemies below %d%% HP release a wandering poison cloud" % roundi(POISON_CLOUD_HP * 100.0), false, true],
	"bleed_burst": ["Bleeding enemies explode on death for %d%% of their max HP" % roundi(BLEED_BURST_PCT * 100.0), false, true],
}

# --- Heroes (gacha) ---------------------------------------------------------
# A hero with "disabled": true is parked for now: not in Start Run, the summon pools or the glossary.
# Its data, the save's copies and records stay; delete the key to bring the hero back.
var HEROES := {
	"wren": {
		"disabled": true,
		"name": "Wren", "title": "Apprentice Mage", "rarity": 0, "color": Color("6fc3ff"),
		"hp": 100, "speed": 210.0, "weapon": "pistol", "perk": {"xp_pct": 0.10},
	},
	"pip": {
		"disabled": true,
		"name": "Pip", "title": "Nimble Scout", "rarity": 0, "color": Color("9be36b"),
		"hp": 80, "speed": 245.0, "weapon": "smg", "perk": {"magnet_pct": 0.25},
	},
	"brakka": {
		"disabled": true,
		"name": "Brakka", "title": "Ironhide Warden", "rarity": 1, "color": Color("d98a4e"),
		"hp": 150, "speed": 180.0, "weapon": "riot_shield", "perk": {"armor": 2},
	},
	"vesper": {
		"disabled": true,
		"name": "Vesper", "title": "Storm Witch", "rarity": 1, "color": Color("b387ff"),
		"hp": 95, "speed": 215.0, "weapon": "launcher", "perk": {"might_pct": 0.15},
	},
	"solenne": {
		"disabled": true,
		"name": "Solenne", "title": "Dawn Saint", "rarity": 2, "color": Color("ffe07a"),
		"hp": 130, "speed": 210.0, "weapon": "shotgun", "perk": {"regen": 1.0, "area_pct": 0.20},
	},
	"kairo": {
		"disabled": true,
		"name": "Kairo", "title": "Starblade", "rarity": 2, "color": Color("ff6f91"),
		"hp": 110, "speed": 225.0, "weapon": "smg", "perk": {"amount": 1, "attack_speed": 0.11},
	},
	"mirela": {
		"disabled": true,
		"name": "Mirela", "title": "Plague Alchemist", "rarity": 0, "color": Color("4fd1a5"),
		"hp": 95, "speed": 205.0, "weapon": "launcher", "perk": {"area_pct": 0.15},
	},
	"tock": {
		"disabled": true,
		"name": "Tock", "title": "Clockwork Sapper", "rarity": 0, "color": Color("c9a35a"),
		"hp": 105, "speed": 200.0, "weapon": "rifle", "perk": {"attack_speed": 0.09},
	},
	"lumi": {
		"disabled": true,
		"name": "Lumi", "title": "Spirit Caller", "rarity": 1, "color": Color("ffa8d8"),
		"hp": 90, "speed": 215.0, "weapon": "pistol", "perk": {"xp_pct": 0.15, "magnet_pct": 0.20},
	},
	"grimm": {
		"disabled": true,
		"name": "Grimm", "title": "Harvest Reaper", "rarity": 1, "color": Color("8a8f9e"),
		"hp": 140, "speed": 190.0, "weapon": "shotgun", "perk": {"regen": 0.6, "might_pct": 0.08},
	},
	"rizzi": {
		"name": "Rizzi", "title": "Street Boss", "rarity": 2, "color": Color("f29cc0"),
		"hp": 125, "speed": 215.0, "weapon": "shotgun", "perk": {"magnet_pct": 0.30, "regen": 0.5, "armor": 1},
		"sprite": "res://assets/heroes/rizzi.png",
	},
	# "sprite" = hand-drawn art used instead of the drawn circle body (menus and in runs).
	"vixen": {
		"name": "Vixen Voss", "title": "Foxfire Gunslinger", "rarity": 2, "color": Color("b98cf0"),
		"hp": 100, "speed": 245.0, "weapon": "pistol", "perk": {"speed_pct": 0.15, "attack_speed": 0.14},
		"sprite": "res://assets/heroes/vixen_voss.png",
		"sprite_c": "res://assets/heroes/vixen_voss_c_idle.png", "sprite_c_height": 130.0,  # Test Lab only: the pixel-art body (player.gd _lab_sprite); "sprite_c_height" = on-screen px
		"sprite_c_frames": 4, "sprite_c_fps": 4.0, "sprite_c_center": 55.5,  # an idle strip; "center" = where her feet are across one frame
		"sprite_c_walk": "res://assets/heroes/vixen_voss_c_walk.png", "sprite_c_walk_fps": 10.0, "sprite_c_walk_feet": 106.0,  # while moving: 8 frames per row, rows s se e ne n nw w sw, drawn at 1:1; "feet" = the ground row in a cell
		"sprite_c_idle8": "res://assets/heroes/vixen_voss_c_idle8.png", "sprite_c_idle8_frames": 4, "sprite_c_idle8_fps": 3.0, "sprite_c_idle8_feet": 107.0,  # standing still: same rows, breathing
		"sprite_c_hand": Vector2(0, -27),  # held weapons are drawn here, up from the hit circle
	},
}

# --- Hero traits (feedback/hero_traits_plan.md) ---------------------------------------------
# Signature effects that belong to a hero, not their gun: always on once unlocked. "slot" is the
# kind of effect (weapon / dodge / trigger / capstone). "challenge" = "" is unlocked from the start;
# the unlock system comes later, so only those load into a run for now. A "weapon" trait applies to
# the hero's starter weapon only (Weapon.has() checks it), so another hero's pistol never gets it.
const FOX_SHOT_CHANCE := 0.15  # Vixen's Gambit: how many shots are fox shots
const FOX_SHOT_DAMAGE := 3.0   # ...their damage multiplier (they also pierce everything)
const FOX_SHOT_FREE_WAIT := 0.04  # ...and the wait before the next shot after one (seconds)
# Foxfire Dash (dodge): a trail of foxfire where she dashed, and a damage boost on her next shots.
const DASH_TRAIL_PIECES := 5
const DASH_TRAIL_RADIUS := 46.0
const DASH_TRAIL_TIME := 3.0       # how long the trail lingers (s)
const DASH_BURN_DPS := 0.8         # burn per second, x her pistol damage
const DASH_BURN_TIME := 3.0
const DASH_BOOST_SHOTS := 6        # her next shots after a dodge...
const DASH_BOOST_DAMAGE := 1.8     # ...hit this much harder
# Kindling (trigger: a burning enemy dies): a foxfire spirit leaps to the nearest other enemy.
const KINDLE_RANGE := 450.0
const KINDLE_DAMAGE := 0.6         # the spirit's hit, x her pistol damage
const KINDLE_BURN_DPS := 0.8
const KINDLE_BURN_TIME := 3.0
const KINDLE_COOLDOWN := 0.15      # seconds between spirits, so a crowd can't chain forever in one frame
# Nine Tails (capstone): every 9th shot releases homing foxfire spirits that burn what they hit.
const TAILS_EVERY := 9
const TAILS_SPIRITS := 3
const TAILS_DAMAGE := 0.6          # each spirit's hit, x her pistol damage
const TAILS_BURN_DPS := 0.8
const TAILS_BURN_TIME := 3.0
# A hero trait with a "challenge" id stays locked until that challenge is done (HERO_CHALLENGES below).
# A challenge is a lifetime counter on that hero (Meta.get_hero_record) reaching "need". Counters:
# any HERO_RECORD_KEYS entry ("wins", "kills", "burned": enemies set ablaze, "guards_killed": camp
# guards defeated...). Unlocks are checked at the end of each run (Meta.record_run) and then kept.
var HERO_CHALLENGES := {
	"vx_burn_500": {"hero": "vixen", "stat": "burned", "need": 500, "title": "Set 500 enemies ablaze with Vixen"},
	"vx_guards_25": {"hero": "vixen", "stat": "guards_killed", "need": 25, "title": "Defeat 25 camp guards with Vixen"},
	"vx_win": {"hero": "vixen", "stat": "wins", "need": 1, "title": "Win a run with Vixen"},
	"rz_win": {"hero": "rizzi", "stat": "wins", "need": 1, "title": "Win a run with Rizzi"},  # placeholder, tailored later
	"rz_kills_1000": {"hero": "rizzi", "stat": "kills", "need": 1000, "title": "Defeat 1,000 enemies with Rizzi"},  # placeholder, tailored later
	"rz_kills_2000": {"hero": "rizzi", "stat": "kills", "need": 2000, "title": "Defeat 2,000 enemies with Rizzi"},  # placeholder, tailored later
}
var HERO_TRAITS := {
	"vixen": [
		{"id": "vx_gambit", "slot": "weapon", "name": "Vixen's Gambit", "challenge": "",
			"desc": "15% of her shots are fox shots: they pierce everything and deal 3x damage, and her next shot fires with no wait."},
		{"id": "vx_dash", "slot": "dodge", "name": "Foxfire Dash", "challenge": "vx_burn_500",
			"desc": "Dodging leaves a trail of foxfire that burns enemies for 3s, and her next 6 shots hit 80% harder."},
		{"id": "vx_kindle", "slot": "trigger", "name": "Kindling", "challenge": "vx_guards_25",
			"desc": "When a burning enemy dies, a foxfire spirit leaps to the nearest other enemy and sets it ablaze."},
		{"id": "vx_tails", "slot": "capstone", "name": "Nine Tails", "challenge": "vx_win",
			"desc": "Every 9th shot releases 3 homing foxfire spirits that burn the enemies they hit."},
	],
	# Test Lab only for now (mode flag "rizzi_payday"). Combat-only on purpose: no hero trait boosts the economy.
	"rizzi": [
		{"id": "rz_payday", "slot": "weapon", "name": "Payday", "challenge": "",
			"desc": "Every shotgun kill adds a coin. At 50 coins, Payday starts: 6s of double shotgun damage while the coins run out, then it starts over."},
		{"id": "rz_cutrun", "slot": "dodge", "name": "Cut and Run", "challenge": "rz_kills_2000",
			"desc": "Dodging during Payday adds 1.5s to the streak (up to 9s in all). Dodging any other time gives +2 Armor and +5% Damage Reduction for 3s."},
		{"id": "rz_hazard", "slot": "trigger", "name": "Hazard Pay", "challenge": "rz_kills_1000",
			"desc": "Taking a hit gives +8% Attack Speed for every point of Armor you have, for 4s. A new hit refreshes it."},
		{"id": "rz_boss", "slot": "capstone", "name": "The Boss's Cut", "challenge": "rz_win",
			"desc": "Every point of Armor makes Payday's double damage 0.15 stronger. Outside Payday, each shotgun kill adds 20% of an extra coin per point of Armor (100% is a guaranteed extra coin)."},
	],
}
# Rizzi's Payday (rz_payday): coins to fill the meter, streak length in seconds, and the shotgun damage multiplier.
const PAYDAY_COINS := 50
const PAYDAY_TIME := 6.0
const PAYDAY_DAMAGE := 2.0
# Rizzi's Cut and Run (rz_cutrun): a dodge during Payday adds CUTRUN_EXTEND seconds (the streak never passes
# PAYDAY_MAX_TIME); a dodge outside it gives flat armor and damage reduction for CUTRUN_TIME seconds.
const CUTRUN_EXTEND := 1.5
const PAYDAY_MAX_TIME := 9.0
const CUTRUN_ARMOR := 2.0
const CUTRUN_REDUCTION := 0.05
const CUTRUN_TIME := 3.0
# Rizzi's Hazard Pay (rz_hazard): a hit taken gives this much Attack Speed per point of Armor, for HAZARD_TIME seconds.
const HAZARD_ATTACK_PER_ARMOR := 0.08
const HAZARD_TIME := 4.0
# Rizzi's The Boss's Cut (rz_boss): each point of Armor adds this much to Payday's damage multiplier, and
# this much chance (over 100% = guaranteed extra coins) of an extra coin per shotgun kill outside the streak.
const BOSS_DAMAGE_PER_ARMOR := 0.15
const BOSS_COIN_PER_ARMOR := 0.2

# --- Equipment (account-wide, the PC Equipment app; summoned on Equipment Banners) --------
# Every item is its own record with rolled stats (see roll_equipment), so items never stack as
# copies the way relics do. One item per slot, worn by whichever hero is active; the bonuses go
# in the same bucket as relics: base x (rank bonus + relics + perk + equipment).
# An item record: {"uid": int, "slot", "rarity" (0 R, 1 SR, 2 SSR), "affixes": {affix id: value},
# "unique": EQUIPMENT_UNIQUES id or "", "locked": bool}. Names are generated (equipment_name).
const EQUIP_SLOTS := ["helmet", "necklace", "body", "gloves", "boots", "ring"]
var EQUIP_SLOT_NAMES := {"helmet": "Helmet", "necklace": "Necklace", "body": "Body Armor", "gloves": "Gloves", "boots": "Boots", "ring": "Ring"}
var EQUIP_SLOT_NOUNS := {"helmet": "Helm", "necklace": "Necklace", "body": "Armor", "gloves": "Gloves", "boots": "Boots", "ring": "Ring"}
const EQUIP_AFFIX_COUNT := [2, 3, 4]        # affixes per item, by rarity (R, SR, SSR)
const EQUIP_UNIQUE_SLOTS := ["ring", "necklace"]  # an SSR in these slots also gets a unique effect
const EQUIP_INVENTORY_CAP := 200            # summoning is blocked when the inventory is full
const EQUIP_SALVAGE := [10, 30, 100]        # Scrap (SALVAGE_CURRENCY) for salvaging an item, by rarity
const EQUIP_DODGE_MIN := 1.0                # the dodge cooldown never drops below this (seconds)
const DAMAGE_REDUCTION_CAP := 0.5           # total damage reduction (applied after armor)
# Blocking enemy shots is always a chance (feedback 2026-12-01). Block Chance ("block_chance") is a
# player stat: any enemy shot that would hit you is blocked with that chance. Nothing grants it
# yet (design note: equipment, toys or blocking weapon traits could). The Riot Shield blocks
# shots in its arc (every side with Riot Wall) with its own chance, rolled once per shot.
const BLOCK_CHANCE_CAP := 0.35  # was 0.75 (feedback 2026-12-05: too high)
const SHIELD_BLOCK_CHANCE := 0.5


## The build's version (project.godot application/config/version), shown as "v0.1.6".
func version_text() -> String:
	var v := String(ProjectSettings.get_setting("application/config/version", ""))
	return "v" + v if v != "" else ""


const CHAIN_DAMAGE := 0.7                   # a chaining projectile's damage after it redirects
const CHAIN_RANGE := 260.0                  # how far a chain can jump (px)
const FORK_DAMAGE := 0.5                    # each of the two forks, x the original's damage
const FORK_ANGLE := 30.0                    # degrees either side of the original's heading
# One-time gifts for existing saves: grant id -> {currency: amount}. New saves count as given.
const SAVE_GRANTS := {"ingots": {"silver_ingot": 3, "gold_ingot": 1}}

# Affix pools. "slots" = where the affix can roll (necklaces roll from every slot's pool);
# "mod" = the stat key it adds (see MOD_LABELS); "values" = [min, max] per rarity [R, SR, SSR]
# (null = can't roll at that rarity); "step" = rolled values are rounded to this; "prefix" /
# "suffix" name items ("Fleetstep Boots", "Ring of Forking"). Ring affixes (the proj_* stats)
# only affect weapons that fire projectiles ("projectile": true in WEAPONS).
var EQUIPMENT_AFFIXES := {
	# Boots
	"move_speed": {"slots": ["boots"], "mod": "speed_pct", "values": [[0.03, 0.04], [0.05, 0.06], [0.07, 0.09]], "step": 0.01, "prefix": "Fleetstep", "suffix": "Swiftness"},
	"dodge_cd": {"slots": ["boots"], "mod": "dodge_cd_pct", "values": [[-0.05, -0.05], [-0.08, -0.08], [-0.12, -0.12]], "step": 0.01, "prefix": "Quickstep", "suffix": "Evasion"},
	"dodge_dist": {"slots": ["boots"], "mod": "dodge_dist_pct", "values": [[0.08, 0.08], [0.12, 0.12], [0.20, 0.20]], "step": 0.01, "prefix": "Longstride", "suffix": "Leaping"},
	# Body Armor
	"max_hp": {"slots": ["body"], "mod": "max_hp_pct", "values": [[0.05, 0.05], [0.08, 0.08], [0.12, 0.12]], "step": 0.01, "prefix": "Stalwart", "suffix": "Vitality"},
	"max_hp_flat": {"slots": ["body"], "mod": "max_hp_flat", "values": [[10.0, 10.0], [20.0, 20.0], [35.0, 35.0]], "step": 1.0, "prefix": "Sturdy", "suffix": "Endurance"},
	"regen": {"slots": ["body"], "mod": "regen", "values": [[0.2, 0.2], [0.3, 0.3], [0.5, 0.5]], "step": 0.1, "prefix": "Mending", "suffix": "Renewal"},
	"regen_pct": {"slots": ["body"], "mod": "regen_pct", "values": [[0.001, 0.001], [0.002, 0.002], [0.003, 0.003]], "step": 0.001, "prefix": "Lifewell", "suffix": "the Wellspring"},
	"heal_pct": {"slots": ["body", "helmet"], "mod": "heal_pct", "values": [[0.05, 0.05], [0.08, 0.08], [0.12, 0.12]], "step": 0.01, "prefix": "Soothing", "suffix": "Remedy"},
	"armor": {"slots": ["body"], "mod": "armor", "values": [[0.5, 0.5], [1.0, 1.0], [2.0, 2.0]], "step": 0.5, "prefix": "Ironbound", "suffix": "Plating"},
	"damage_reduction": {"slots": ["body"], "mod": "damage_reduction", "values": [[0.02, 0.02], [0.04, 0.04], [0.06, 0.06]], "step": 0.01, "prefix": "Warded", "suffix": "Warding"},
	# Gloves
	"attack_speed": {"slots": ["gloves"], "mod": "attack_speed", "values": [[0.03, 0.03], [0.05, 0.05], [0.08, 0.08]], "step": 0.01, "prefix": "Quickdraw", "suffix": "Haste"},
	"flat_damage": {"slots": ["gloves"], "mod": "flat_damage", "values": [[0.3, 0.3], [0.6, 0.6], [1.0, 1.0]], "step": 0.1, "prefix": "Spiked", "suffix": "Impact"},
	"weapon_damage": {"slots": ["gloves"], "mod": "might_pct", "values": [[0.04, 0.04], [0.07, 0.07], [0.11, 0.11]], "step": 0.01, "prefix": "Brutal", "suffix": "Power"},
	"crit_chance": {"slots": ["gloves"], "mod": "crit_chance", "values": [[0.01, 0.01], [0.02, 0.02], [0.03, 0.03]], "step": 0.01, "prefix": "Keen", "suffix": "Precision"},
	"crit_damage": {"slots": ["gloves"], "mod": "crit_damage", "values": [[0.05, 0.05], [0.10, 0.10], [0.15, 0.15]], "step": 0.01, "prefix": "Vicious", "suffix": "Ruin"},
	# Helmet
	"xp_gain": {"slots": ["helmet"], "mod": "xp_pct", "values": [[0.03, 0.03], [0.06, 0.06], [0.10, 0.10]], "step": 0.01, "prefix": "Sage's", "suffix": "Insight"},
	"crystal_gain": {"slots": ["helmet"], "mod": "crystal_pct", "values": [[0.05, 0.05], [0.08, 0.08], [0.12, 0.12]], "step": 0.01, "prefix": "Gilded", "suffix": "Fortune"},
	"pickup_radius": {"slots": ["helmet"], "mod": "magnet_pct", "values": [[0.08, 0.08], [0.15, 0.15], [0.25, 0.25]], "step": 0.01, "prefix": "Magnetic", "suffix": "Attraction"},
	"area": {"slots": ["helmet"], "mod": "area_pct", "values": [[0.03, 0.03], [0.05, 0.05], [0.08, 0.08]], "step": 0.01, "prefix": "Sweeping", "suffix": "Reach"},
	"area_damage": {"slots": ["helmet"], "mod": "area_damage_pct", "values": [[0.04, 0.04], [0.07, 0.07], [0.11, 0.11]], "step": 0.01, "prefix": "Blasting", "suffix": "Detonation"},
	"stun_duration": {"slots": ["helmet"], "mod": "stun_pct", "values": [[0.08, 0.08], [0.15, 0.15], [0.25, 0.25]], "step": 0.01, "prefix": "Prolonged", "suffix": "Affliction"},
	"powerup_duration": {"slots": ["helmet"], "mod": "powerup_pct", "values": [[0.08, 0.08], [0.15, 0.15], [0.25, 0.25]], "step": 0.01, "prefix": "Charged", "suffix": "Empowerment"},
	# Ring (projectile weapons only)
	"pierce": {"slots": ["ring"], "mod": "proj_pierce", "values": [null, [1.0, 1.0], [1.0, 1.0]], "step": 1.0, "prefix": "Piercing", "suffix": "Piercing"},
	"chain_chance": {"slots": ["ring"], "mod": "chain_chance", "values": [[0.05, 0.05], [0.10, 0.10], [0.15, 0.15]], "step": 0.01, "prefix": "Arcing", "suffix": "Chaining"},
	"fork_chance": {"slots": ["ring"], "mod": "fork_chance", "values": [[0.05, 0.05], [0.10, 0.10], [0.15, 0.15]], "step": 0.01, "prefix": "Splitting", "suffix": "Forking"},
	"dot_damage": {"slots": ["ring"], "mod": "proj_dot_damage_pct", "values": [[0.08, 0.08], [0.14, 0.14], [0.22, 0.22]], "step": 0.01, "prefix": "Searing", "suffix": "Agony"},
	"dot_duration": {"slots": ["ring"], "mod": "proj_dot_duration_pct", "values": [[0.10, 0.10], [0.15, 0.15], [0.25, 0.25]], "step": 0.01, "prefix": "Lingering", "suffix": "Smoldering"},
	"extra_projectile": {"slots": ["ring"], "mod": "proj_amount", "values": [null, null, [1.0, 1.0]], "step": 1.0, "prefix": "Twinned", "suffix": "Multitudes"},
}

# Unique effects: one per SSR Ring or Necklace. "mod" is an on/off stat key the run reads;
# "adds_projectiles" keeps the Extra projectile affix off the same item. Numbers live here.
var EQUIPMENT_UNIQUES := {
	"searing_crits": {"slot": "ring", "name": "Searing Rounds", "title": "Emberstrike", "mod": "u_crit_burn",
		"desc": "Crits from projectile weapons set the target burning for 25% of the hit per second for 2 s.",
		"burn_pct": 0.25, "burn_time": 2.0},
	"storm_kills": {"slot": "ring", "name": "Stormcaller", "title": "Stormcaller", "mod": "u_kill_lightning",
		"desc": "Kills by projectile weapons release chain lightning at the 2 nearest enemies within 180 px, for 60% of the weapon's damage each. Shares the 3-deep chain limit.",
		"targets": 2, "range": 180.0, "damage_pct": 0.6},
	"seeker": {"slot": "ring", "name": "Seeker Rounds", "title": "Seeker's", "mod": "u_seeker",
		"desc": "Every 6th projectile from projectile weapons homes in on its target.", "every": 6, "turn": 7.0},
	"conductive": {"slot": "ring", "name": "Conductive Shots", "title": "Conduit", "mod": "u_conductive",
		"desc": "Chained and forked projectiles can apply burns, slows, stuns and other status effects."},
	"opening_gift": {"slot": "necklace", "name": "Herald's Gift", "title": "Herald's", "mod": "u_opening_gift",
		"desc": "Start every run with a random 12 s power-up (Berserk, Overclock or Swiftness).", "duration": 12.0,
		"powerups": ["berserk", "overclock", "swift"]},
	"dodge_ward": {"slot": "necklace", "name": "Dodge Ward", "title": "Warding", "mod": "u_dodge_ward",
		"desc": "Dodging grants an overshield worth 6% of max HP (stacking up to max HP).", "shield_pct": 0.06},
	"fourth_card": {"slot": "necklace", "name": "Fourth Card", "title": "Oracle's", "mod": "u_fourth_card",
		"desc": "Level-ups offer 4 cards instead of 3."},
	"powerup_heal": {"slot": "necklace", "name": "Vital Spark", "title": "Lifespark", "mod": "u_powerup_heal",
		"desc": "Using a shrine heals 10% of max HP.", "heal_pct": 0.10},
}


## Affix ids an item in `slot` can roll at `rarity` (a necklace rolls from every slot's pool).
func equipment_pool(slot: String, rarity: int) -> Array:
	var out: Array = []
	for aid in EQUIPMENT_AFFIXES:
		var a: Dictionary = EQUIPMENT_AFFIXES[aid]
		if a["values"][rarity] == null:
			continue
		if slot == "necklace" or slot in a["slots"]:
			out.append(aid)
	return out


## Rolls a new item: EQUIP_AFFIX_COUNT[rarity] different affixes from the slot's pool, each
## within its rarity's range, plus a unique effect on an SSR Ring or Necklace. No uid yet.
func roll_equipment(slot: String, rarity: int) -> Dictionary:
	var unique := ""
	if rarity == 2 and slot in EQUIP_UNIQUE_SLOTS:
		var ids: Array = EQUIPMENT_UNIQUES.keys().filter(func(u): return EQUIPMENT_UNIQUES[u]["slot"] == slot)
		unique = ids.pick_random()
	var pool := equipment_pool(slot, rarity)
	if unique != "" and EQUIPMENT_UNIQUES[unique].get("adds_projectiles", false):
		pool.erase("extra_projectile")
	pool.shuffle()
	var affixes := {}
	for aid in pool.slice(0, mini(EQUIP_AFFIX_COUNT[rarity], pool.size())):
		affixes[aid] = roll_affix(aid, rarity)
	return {"slot": slot, "rarity": rarity, "affixes": affixes, "unique": unique, "locked": false}


func roll_affix(aid: String, rarity: int) -> float:
	var a: Dictionary = EQUIPMENT_AFFIXES[aid]
	var r: Array = a["values"][rarity]
	return snappedf(randf_range(float(r[0]), float(r[1])), float(a["step"]))


## How strong an affix roll is, 0..1 of the best value it can ever have (for naming).
func affix_strength(aid: String, value: float) -> float:
	var best := 0.0
	for r in EQUIPMENT_AFFIXES[aid]["values"]:
		if r != null:
			best = maxf(best, absf(float(r[1])))
	return absf(value) / best if best > 0.0 else 0.0


## Affix ids of an item, strongest first.
func affixes_by_strength(item: Dictionary) -> Array:
	var ids: Array = item["affixes"].keys()
	ids.sort_custom(func(a, b): return affix_strength(a, item["affixes"][a]) > affix_strength(b, item["affixes"][b]))
	return ids


## "Fleetstep Boots" (R), "Boots of Swiftness" (SR), "Fleetstep Boots of Evasion" (SSR) or,
## with a unique effect, "Stormcaller Ring".
func equipment_name(item: Dictionary) -> String:
	# Chinese puts every word before the noun, with no spaces: "<suffix>之<prefix><noun>"
	var cjk: bool = Loc.is_cjk()
	var noun: String = EQUIP_SLOT_NOUNS[item["slot"]]
	if String(item.get("unique", "")) != "":
		return ("%s%s" if cjk else "%s %s") % [EQUIPMENT_UNIQUES[item["unique"]]["title"], noun]
	var ids := affixes_by_strength(item)
	if ids.is_empty():
		return noun
	var top: Dictionary = EQUIPMENT_AFFIXES[ids[0]]
	match int(item["rarity"]):
		0:
			return ("%s%s" if cjk else "%s %s") % [top["prefix"], noun]
		1:
			return "%s之%s" % [top["suffix"], noun] if cjk else "%s of %s" % [noun, top["suffix"]]
	var second: String = EQUIPMENT_AFFIXES[ids[1]]["suffix"] if ids.size() > 1 else top["suffix"]
	return "%s之%s%s" % [second, top["prefix"], noun] if cjk else "%s %s of %s" % [top["prefix"], noun, second]


## The stat mods an item gives (its affixes, plus its unique effect's on/off key).
func equipment_mods(item: Dictionary) -> Dictionary:
	var mods := {}
	for aid in item["affixes"]:
		add_mods(mods, {EQUIPMENT_AFFIXES[aid]["mod"]: float(item["affixes"][aid])})
	if String(item.get("unique", "")) != "":
		mods[EQUIPMENT_UNIQUES[item["unique"]]["mod"]] = 1.0
	return mods


## "+8% Move Speed" for one affix roll.
func describe_affix(aid: String, value: float) -> String:
	return describe_mods({EQUIPMENT_AFFIXES[aid]["mod"]: value})


## A saved item made safe: unknown slots give {}, unknown affix and unique ids are dropped,
## rolled values are clamped to their rarity's range. Keeps the uid and lock.
func clean_equipment_item(raw) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or not EQUIP_SLOTS.has(String(raw.get("slot", ""))):
		return {}
	var rarity := clampi(int(raw.get("rarity", 0)), 0, 2)
	var slot := String(raw["slot"])
	var affixes := {}
	var raw_aff = raw.get("affixes", {})
	if typeof(raw_aff) == TYPE_DICTIONARY:
		for aid in raw_aff:
			if EQUIPMENT_AFFIXES.has(aid) and aid in equipment_pool(slot, rarity):
				var r: Array = EQUIPMENT_AFFIXES[aid]["values"][rarity]
				var lo := minf(float(r[0]), float(r[1]))
				var hi := maxf(float(r[0]), float(r[1]))
				affixes[aid] = clampf(float(raw_aff[aid]), lo, hi)
	var unique := String(raw.get("unique", ""))
	if not EQUIPMENT_UNIQUES.has(unique) or EQUIPMENT_UNIQUES[unique]["slot"] != slot or rarity != 2:
		unique = ""
	return {"uid": int(raw.get("uid", 0)), "slot": slot, "rarity": rarity, "affixes": affixes,
		"unique": unique, "locked": bool(raw.get("locked", false))}


# --- Toys (gacha, permanent passive bonuses; internally "relics") -------------------
# Collectible anime toys from the Mystery Boxes. The tier follows the rarity: R = small merch,
# SR = figures, SSR = large dolls (TOY_TIER_NAMES). "base" applies once when owned, "per" applies
# per copy. The ids are the old relic ids, so saves load unchanged; only the names, text and art
# are the toys'. "look" drives the drawn art (toy_art.gd): hair / eyes / outfit / accent colors,
# "extra" features (ears, horns, wings...) and "prop" (a small object drawn with the toy); merch
# also names its "item" form (stand, plush, pin, strap, keychain, badge).
var RELICS := {
	"iron_charm": {"name": "Guardian Gwen Acrylic Stand", "rarity": 0, "base": {}, "per": {"max_hp_pct": 0.05},
		"desc": "A chibi knight raising her shield, printed on clear acrylic. Stand her up and blows hurt a little less.",
		"look": {"item": "stand", "hair": "c9a66b", "eyes": "4f7fd9", "outfit": "8d96a5", "accent": "dfe4ec", "prop": "shield"}},
	"feather": {"name": "Hopi the Harpy Plush Keychain", "rarity": 0, "base": {}, "per": {"speed_pct": 0.03},
		"desc": "A round plush harpy with soft feather wings. Clip her on and your stride feels lighter.",
		"look": {"item": "plush", "hair": "8fd4ff", "eyes": "2a6fb0", "outfit": "e6f2ff", "accent": "7fc4f0", "extra": "wings_feather"}},
	"coin": {"name": "Kohana Lucky Cat Pin", "rarity": 0, "base": {}, "per": {"crystal_pct": 0.06},
		"desc": "An enamel pin of a cat-eared girl waving a gold coin. Crystals seem to find their way to whoever wears it.",
		"look": {"item": "pin", "hair": "f2ead8", "eyes": "e0a82e", "outfit": "d9463a", "accent": "e0a82e", "extra": "ears_cat", "prop": "coin"}},
	"whetstone": {"name": "Kiri the Whetblade", "rarity": 1, "base": {}, "per": {"might_pct": 0.06},
		"desc": "A swordswoman caught mid-draw on a slab of whetstone. Every edge cuts a little deeper.",
		"look": {"hair": "2a2f45", "eyes": "9fb3ff", "outfit": "5a6fb0", "accent": "e4ecf5", "prop": "sword"}},
	"lodestone": {"name": "Magna", "rarity": 1, "base": {}, "per": {"magnet_pct": 0.15},
		"desc": "A grease-smudged mechanic hefting a horseshoe magnet twice her size. Scattered treasure drifts toward you.",
		"look": {"hair": "e0833a", "eyes": "5a4030", "outfit": "3a6fb0", "accent": "d9463a", "prop": "magnet"}},
	"lens": {"name": "Sage Nori", "rarity": 1, "base": {}, "per": {"xp_pct": 0.06},
		"desc": "A bookish girl in round glasses, peering through her magnifying glass from a stack of books. Every fight teaches more.",
		"look": {"hair": "6b4a8a", "eyes": "8a5ab0", "outfit": "3d6b5c", "accent": "e0c27a", "extra": "glasses", "prop": "lens"}},
	"hourglass": {"name": "Chronelle, the Clockwork Maiden", "rarity": 2, "base": {}, "per": {"attack_speed": 0.06},
		"desc": "A silver-haired doll in a navy maid dress, with hourglass hairpins and a pocket watch on a chain. She steals a sliver of time back for every weapon.",
		"look": {"hair": "dfe4ec", "eyes": "4f9fe0", "outfit": "2a3560", "accent": "e0a82e", "prop": "hourglass"}},
	"ember_heart": {"name": "Ignis, Blaze Heart", "rarity": 2, "base": {"kill_blast": 0.05}, "per": {"kill_blast": 0.01},
		"desc": "A magical-girl doll in red and gold, with flame-tipped twin tails and a burning heart wand. Slain enemies may explode, dealing 30% of their max HP to everything around them.",
		"look": {"hair": "ff6a3d", "eyes": "ffd36b", "outfit": "c0262e", "accent": "ffd36b", "extra": "twintails", "prop": "heart_wand"}},
	"buckle": {"name": "Bastion Bea Rubber Strap", "rarity": 0, "base": {}, "per": {"armor": 0.25},
		"desc": "A rubber strap of a chibi girl in plate armor and a big buckled belt. Blows glance off.",
		"look": {"item": "strap", "hair": "7a5a3a", "eyes": "6fa05a", "outfit": "aab3c2", "accent": "7a5a3a", "prop": "buckle"}},
	"fletching": {"name": "Archer Aria Keychain", "rarity": 0, "base": {}, "per": {"proj_speed_pct": 0.03},
		"desc": "A metal keychain of a chibi archer loosing an arrow. Every missile hurries.",
		"look": {"item": "keychain", "hair": "6fc48a", "eyes": "3a7a4a", "outfit": "c9a15a", "accent": "7fd4ff", "prop": "arrow"}},
	"prism": {"name": "Spectra Can Badge", "rarity": 0, "base": {}, "per": {"area_pct": 0.02},
		"desc": "A round can badge of a rainbow-haired idol mid-song. Your power reaches a little wider.",
		"look": {"item": "badge", "hair": "rainbow", "eyes": "ff8ee6", "outfit": "ffffff", "accent": "7fd4ff", "prop": "star"}},
	"geode": {"name": "Garnet the Gem Miner", "rarity": 1, "base": {}, "per": {"crystal_pct": 5.0 / 30.0},
		"desc": "A miner girl with a helmet lamp, sitting on a cracked-open geode full of pink crystals. +500% crystals at 30 copies.",
		"look": {"hair": "8a3a3a", "eyes": "ff8ee6", "outfit": "a0784a", "accent": "ffd36b", "extra": "helmet", "prop": "geode"}},
	"monocle": {"name": "Detective Hana", "rarity": 1, "base": {}, "per": {"crit_chance": 0.01},
		"desc": "A detective in a caped coat, peering through a gold monocle. She finds the weak spot before you do.",
		"look": {"hair": "d9a066", "eyes": "4a8a5a", "outfit": "8a6a4a", "accent": "e0c27a", "extra": "cape", "prop": "monocle"}},
	"fang": {"name": "Fenna the Wolf Girl", "rarity": 1, "base": {}, "per": {"crit_damage": 0.05},
		"desc": "A wolf-eared girl crouched low with a fanged grin. When she bites, she bites deep.",
		"look": {"hair": "8a8f9e", "eyes": "ffd36b", "outfit": "3a3f52", "accent": "f2ead8", "extra": "ears_wolf"}},
	"knuckles": {"name": "Brawler Rin", "rarity": 1, "base": {}, "per": {"flat_damage": 0.3},
		"desc": "A street fighter in a bomber jacket, brass knuckles raised. A little extra behind every hit.",
		"look": {"hair": "2a2224", "eyes": "d9463a", "outfit": "4a5a3a", "accent": "e0b04a", "prop": "knuckles"}},
	"twin_moons": {"name": "Luna & Selene, Twin Moon Set", "rarity": 2, "base": {"amount": 1}, "per": {"proj_speed_pct": 0.02},
		"desc": "Twin-sister dolls holding hands, one silver and one indigo, each in a crescent tiara. Every weapon fires one more projectile.",
		"look": {"hair": "e8e2ff", "hair2": "4a3a9a", "eyes": "8f74e8", "outfit": "e8e2ff", "accent": "c9a15a", "extra": "twins", "prop": "moon"}},
	"dragon_eye": {"name": "Ryuka of the Dragon Eye", "rarity": 2, "base": {"crit_damage": 0.25}, "per": {"crit_chance": 0.01, "crit_damage": 0.03},
		"desc": "A dragon-girl doll with small horns and a tail, gold slit-pupil eyes and jade robes. She sees every opening.",
		"look": {"hair": "1f4a36", "eyes": "ffcf5a", "outfit": "2f8f6a", "accent": "ffcf5a", "extra": "horns", "prop": "dragon_eye"}},
	"tinderbox": {"name": "Hinoko the Spark Fairy", "rarity": 1, "base": {}, "per": {"burn_chance": 0.01},
		"desc": "A tiny fairy with flame wings, perched on an open tinderbox. Burn traits take hold more often.",
		"look": {"hair": "ffb347", "eyes": "ff6a3d", "outfit": "ff7a3d", "accent": "ffe08a", "extra": "wings_flame", "prop": "tinderbox"}},
	"ember_coal": {"name": "Cinder the Coal Golem", "rarity": 1, "base": {}, "per": {"burn_damage_pct": 0.04},
		"desc": "A round little coal golem with glowing cracks and a happy face. Burns deal more damage.",
		"look": {"hair": "2a2224", "eyes": "ffb347", "outfit": "2a2224", "accent": "ff7a3d", "extra": "golem"}},
	"ember_brazier": {"name": "Pyra, Brazier Shrine Maiden", "rarity": 2, "base": {"burn_chance": 0.05, "burn_damage_pct": 0.20, "burn_spread": 0.25}, "per": {"burn_chance": 0.01, "burn_damage_pct": 0.03},
		"desc": "A shrine-maiden doll in white and red, holding a small gold brazier of flame. Burns leap from foe to foe.",
		"look": {"hair": "2a2224", "eyes": "d9463a", "outfit": "f2ead8", "accent": "c0262e", "prop": "brazier"}},
	"viper_gland": {"name": "Vipa, Naga Princess", "rarity": 1, "base": {}, "per": {"poison_chance": 0.01},
		"desc": "A naga girl coiled on green scales, wearing a small tiara. Poison traits take hold more often.",
		"look": {"hair": "2f8f4a", "eyes": "ffe066", "outfit": "4fd17a", "accent": "e0b04a", "extra": "naga"}},
	"witch_vial": {"name": "Bella the Apprentice Witch", "rarity": 1, "base": {}, "per": {"poison_damage_pct": 0.04},
		"desc": "A witch in an oversized hat, holding up a bubbling green vial. Poisons deal more damage.",
		"look": {"hair": "8a5ab0", "eyes": "6fd14f", "outfit": "3a2a5a", "accent": "6fd14f", "extra": "witch_hat", "prop": "vial"}},
	"plague_censer": {"name": "Miasma Mina", "rarity": 2, "base": {"poison_chance": 0.05, "poison_damage_pct": 0.20, "poison_cloud": 1}, "per": {"poison_chance": 0.01, "poison_damage_pct": 0.03},
		"desc": "A gothic doll in a beaked hood, swinging a brass censer of green smoke. Poisoned enemies near death release a drifting cloud.",
		"look": {"hair": "2a2a35", "eyes": "9fd06b", "outfit": "2a2a35", "accent": "c9a15a", "extra": "beak_hood", "prop": "censer"}},
	"barbed_hook": {"name": "Corsair Marina", "rarity": 1, "base": {}, "per": {"bleed_chance": 0.01},
		"desc": "A pirate girl with a hook and a tricorn hat, standing on a barrel. Bleed traits take hold more often.",
		"look": {"hair": "3a6fd8", "eyes": "2a3a6a", "outfit": "8a2a2a", "accent": "c8d0dc", "extra": "tricorn", "prop": "hook"}},
	"bloodstone": {"name": "Ruby the Bat Girl", "rarity": 1, "base": {}, "per": {"bleed_damage_pct": 0.04},
		"desc": "A bat-winged girl hugging a dark stone flecked with red. Bleeds deal more damage.",
		"look": {"hair": "3a2a4a", "eyes": "d8434e", "outfit": "5a2a3a", "accent": "d8434e", "extra": "wings_bat", "prop": "bloodstone"}},
	"crimson_chalice": {"name": "Countess Rouge", "rarity": 2, "base": {"bleed_chance": 0.05, "bleed_damage_pct": 0.20, "bleed_burst": 1}, "per": {"bleed_chance": 0.01, "bleed_damage_pct": 0.03},
		"desc": "A vampire noble doll in a crimson ballgown, raising a gold chalice. What bleeds out, bursts.",
		"look": {"hair": "f2ead8", "eyes": "d8434e", "outfit": "8a1a2a", "accent": "d4a017", "extra": "fangs", "prop": "chalice"}},
}

# --- Weapons (in-run) ---------------------------------------------------------
# Weapons level 1..WEAPON_MAX_LEVEL from "base": the level steps and trait-tier stat packages are
# in WEAPON_LEVELS (see "Weapon rewards" below). Weapons come from rewards, not level-ups.
# Traits (5 tiers of 3, taken in tier order) are separate from levels (feedback 2026-12-01, the
# weapon trait redesign): level-ups never give traits (feedback 47); a Camp's Trait Chest gives a
# Weapon Trait pick. The player picks a weapon, then one of the three traits of its next tier.
const WEAPON_MAX_LEVEL := 5

var WEAPONS := {
	"pistol": {
		"name": "Foxfire Pistol", "projectile": true, "desc": "Rapid-fire shots at the nearest enemy. Low damage per shot, very high attack speed.", "unit": "barrel",
		"base": {"damage": 4.0, "count": 1, "interval": 0.4, "pierce": 1},
		"traits": [
			[{"id": "piercing", "name": "Piercing Rounds", "desc": "Bullets pierce 2 more enemies and hit 20% harder for each enemy they pass through."},
			 {"id": "quickdraw", "name": "Quickdraw", "desc": "Every 6th shot is a charged round: 3x damage, pierces everything."},
			 {"id": "magnum", "name": "Magnum Rounds", "desc": "+60% damage and heavy knockback, but -20% attack speed."}],
			[{"id": "hot", "name": "Hot Rounds", "dot_chance": 0.3, "dot_kind": "burn", "desc": "Hits have a 30% chance to set enemies ablaze for 50% of the damage over 2s. Burning enemies that die spread the flames to everything around them."},
			 {"id": "ricochet", "name": "Ricochet", "desc": "Bullets bounce to 2 more enemies after their last hit."},
			 {"id": "flashpoint", "name": "Flashpoint", "dot_kind": "burn", "desc": "+15% critical hit chance. Critical hits set enemies ablaze for 100% of the hit's damage over 3s."}],
			[{"id": "akimbo", "name": "Akimbo", "desc": "A second pistol fires at the second-nearest enemy every shot."},
			 {"id": "fan", "name": "Fan the Hammer", "desc": "Every 3s, unload 10 rapid shots, each at a different nearby enemy."},
			 {"id": "triple", "name": "Triple Tap", "desc": "Every shot also fires 2 extra bullets in a narrow spread for 60% damage."}],
			[{"id": "adrenaline", "name": "Adrenaline", "desc": "Each kill gives +3% attack speed for 4s, stacking up to +45%."},
			 {"id": "bounty", "name": "Bounty Hunter", "priority": true, "desc": "Shots aim at elites and bosses first and deal +50% damage to them."},
			 {"id": "steady", "name": "Steady Hand", "desc": "Each second without taking a hit adds +5% damage, up to +50%. Getting hit resets it."}],
			[{"id": "overdrive", "name": "Overdrive", "desc": "Every 10s, +200% attack speed for 4s."},
			 {"id": "foxfire", "name": "Foxfire Spirit", "dot_chance": 0.5, "dot_kind": "burn", "desc": "Every 4th shot also looses a homing foxfire that explodes in a wide blast for 200% damage, with a 50% chance to burn each enemy caught."},
			 {"id": "lucky", "name": "Lucky Sevens", "desc": "Every 7th shot also fires a ring of 14 bullets all around you, each bouncing to 1 more enemy."}],
		],
	},
	"shotgun": {
		"name": "Breacher Shotgun", "projectile": true, "desc": "Blasts a short-range spread of pellets with heavy knockback. Each pellet pierces one enemy.", "unit": "pellet",
		"base": {"damage": 5.0, "count": 5, "interval": 1.2, "pierce": 2},  # pierce = enemies a pellet hits: 2 = passes through 1 (feedback 2026-12-01)
		"traits": [
			[{"id": "slug", "name": "Slug Rounds", "desc": "Fire one heavy slug instead of pellets: all the pellets' damage x1.2, piercing everything."},
			 {"id": "choke", "name": "Wide Choke", "desc": "+3 pellets and a much wider spread."},
			 {"id": "sawed", "name": "Sawed-Off", "desc": "+40% damage and stronger knockback, but 25% shorter range."}],
			[{"id": "dragon", "name": "Dragon's Breath", "dot_chance": 0.3, "dot_kind": "burn", "desc": "Pellets have a 30% chance to set enemies ablaze for 60% of the damage over 2s. Burning enemies that die spread the flames to everything around them."},
			 {"id": "big_game", "name": "Big Game Shells", "priority": true, "desc": "Blasts aim at elites and bosses first. Pellets deal +50% damage to them and stun them."},
			 {"id": "salt", "name": "Flash Powder", "desc": "Pellets have a 15% chance to stun enemies for 0.6s. Stunned enemies take 20% more damage from the shotgun."}],
			[{"id": "double", "name": "Double Barrel", "desc": "Every blast is followed by a second blast 0.2s later."},
			 {"id": "flechette", "name": "Flechettes", "desc": "Pellets pierce 2 more enemies and fly 50% farther."},
			 {"id": "frag_shell", "name": "Frag Shells", "desc": "The first pellet of each blast to hit explodes, dealing 150% damage to everything around the target."}],
			[{"id": "concussive", "name": "Concussive Shells", "desc": "Huge knockback, and hits stun enemies for 0.3s."},
			 {"id": "ricochet", "name": "Ricochet", "desc": "Pellets bounce to 2 more enemies after their last hit."},
			 {"id": "stagger", "name": "Stagger", "desc": "An enemy hit by 3 or more pellets from one blast is stunned for 1s."}],
			[{"id": "auto", "name": "Full Auto", "desc": "Every 5s, fire 6 blasts in quick succession."},
			 {"id": "ring", "name": "Inferno Blast", "dot_chance": 0.5, "dot_kind": "burn", "desc": "Every 4th blast also fires a ring of 16 pellets all around you. Each pellet has a 50% chance to set enemies ablaze for 60% of the damage over 2s."},
			 {"id": "breach", "name": "Breaching Charge", "desc": "Every 6s, a shaped charge blasts a wide cone in front of you for 400% damage with huge knockback."}],
		],
	},
	"smg": {
		"name": "Viper SMG", "projectile": true, "desc": "Sprays quick bursts of inaccurate rounds at the nearest enemy.", "unit": "round",
		"base": {"damage": 3.0, "count": 5, "interval": 1.0, "pierce": 1},
		"traits": [
			[{"id": "mag", "name": "Extended Mag", "desc": "+4 rounds per burst."},
			 {"id": "tracer", "name": "Tracer Rounds", "priority": true, "desc": "Bursts lock onto elites and bosses first. Hits add 3 Chill."},
			 {"id": "light", "name": "Light Rounds", "desc": "Rounds fly 40% faster, and +20% attack speed."}],
			[{"id": "spray", "name": "Spray and Pray", "desc": "Bursts spread across up to 5 different targets."},
			 {"id": "laser", "name": "Laser Sight", "desc": "A tight spread and +1 pierce."},
			 {"id": "frostbite", "name": "Frostbite Rounds", "desc": "Each round adds 6 Chill. A sustained burst freezes one enemy in about a second."}],
			[{"id": "hose", "name": "Bullet Hose", "desc": "+100% attack speed, at 25% less damage per round."},
			 {"id": "hot", "name": "Hot Barrel", "desc": "Each round in a burst deals 8% more than the last."},
			 {"id": "twin", "name": "Twin SMGs", "desc": "Every round is matched by a round from a second SMG at the second-nearest enemy, for 50% damage."}],
			[{"id": "toxic", "name": "Winter Rounds", "desc": "Hits slow enemies by 30% for 2s, or by 50% if they have any Chill."},
			 {"id": "livewire", "name": "Deep Freeze", "desc": "Every enemy you freeze sends out a burst of frost: 40 Chill to enemies within 120 px."},
			 {"id": "corrode", "name": "Brittle Cold", "desc": "Enemies with any Chill take 15% more damage from the SMG."}],
			[{"id": "storm", "name": "Lead Storm", "desc": "Every 8s, spin and spray rounds in every direction for 2s."},
			 {"id": "drum", "name": "Drum Mag", "desc": "Every 3rd burst is three times as long."},
			 {"id": "sentry", "name": "Sentry Turret", "desc": "Every 10s, drop a turret for 6s that fires rounds at the nearest enemy 8 times a second."}],
		],
	},
	"rifle": {
		"name": "Vanguard Rifle", "projectile": true, "desc": "Fires accurate 3-round bursts that pierce, at long range.", "unit": "round",
		"base": {"damage": 8.0, "count": 3, "interval": 1.2, "pierce": 2},
		"traits": [
			[{"id": "marksman", "name": "Marksman", "desc": "Fire one heavy round per burst that deals the whole burst's damage x1.5, with +3 pierce."},
			 {"id": "auto", "name": "Full Auto", "desc": "+3 rounds per burst."},
			 {"id": "barrel", "name": "Long Barrel", "desc": "+40% damage, +2 pierce, and rounds fly 30% faster."}],
			[{"id": "ap", "name": "Armor Piercing", "priority": true, "desc": "Bursts aim at elites and bosses first. +3 pierce, and +40% damage to elites and bosses."},
			 {"id": "incendiary", "name": "Marking Rounds", "desc": "Hits make enemies take 15% more damage from everything for 3s."},
			 {"id": "headhunter", "name": "Headhunter", "desc": "Hits deal +60% damage to enemies above 75% HP."}],
			[{"id": "grenade", "name": "Underbarrel Grenade", "desc": "Every 4th burst also fires a grenade that explodes for 200% damage."},
			 {"id": "suppress", "name": "Arc Rounds", "desc": "Hits have a 25% chance to leave enemies Shocked for 3s."},
			 {"id": "bayonet", "name": "Bayonet", "desc": "Every 0.8s, stab an enemy that gets within close range for 150% damage, shoving it away."}],
			[{"id": "explosive", "name": "Explosive Rounds", "desc": "Every hit sets off a small blast that deals 40% damage to enemies around the target."},
			 {"id": "conduct", "name": "Conductive Rounds", "desc": "Hits leave every enemy the round pierces Shocked for 3s, and Shocked enemies take 20% more damage from the rifle."},
			 {"id": "execute", "name": "Executioner", "desc": "Hits deal +60% damage to enemies under 40% HP."}],
			[{"id": "overwatch", "name": "Overwatch", "desc": "Every 4s, a sniper round hits the toughest enemy in range (elites and bosses first) for 10x damage."},
			 {"id": "coldfront", "name": "Storm Front", "desc": "Every 6s, fire a fan of 20 lightning shards across a 120 degree arc. Each deals 40% damage and leaves enemies Shocked for 3s."},
			 {"id": "drone", "name": "Support Drone", "desc": "A drone circles you, firing a round at a random nearby enemy 4 times a second."}],
		],
	},
	"launcher": {
		"name": "40mm Launcher", "desc": "Fires 40mm shells that explode and knock enemies back. Traits load crowd-control shells.", "unit": "shell",
		"base": {"damage": 22.0, "count": 1, "interval": 2.0, "radius": 55.0},
		"traits": [
			[{"id": "concussion", "name": "Concussion Shells", "desc": "Blasts stun enemies for 1.2s."},
			 {"id": "incendiary", "name": "Incendiary Shells", "dot_chance": 0.5, "dot_kind": "burn", "desc": "Blasts leave burning ground for 3s. Every 0.5s, enemies on it have a 50% chance to catch fire."},
			 {"id": "cryo", "name": "Thermobaric Shells", "dot_kind": "burn", "desc": "Blasts set every enemy hit ablaze for 30% of the damage over 3s. Burning enemies take 25% more damage from the launcher."}],
			[{"id": "bunker", "name": "Bunker Buster", "priority": true, "desc": "Shells aim at elites and bosses first and deal +60% damage to them."},
			 {"id": "shock", "name": "Cinder Shells", "dot_kind": "burn", "desc": "Blasts set every enemy hit ablaze for 40% of the damage over 3s, and scatter embers that ignite up to 5 more enemies nearby."},
			 {"id": "loader", "name": "Autoloader", "desc": "+35% attack speed, at 15% less damage per shell."}],
			[{"id": "cluster", "name": "Cluster Shells", "desc": "Blasts scatter 4 bomblets that explode for 40% damage."},
			 {"id": "gravity", "name": "Gravity Shells", "desc": "Blasts pull enemies in toward the center."},
			 {"id": "skip", "name": "Skip Shells", "desc": "Shells bounce on after landing and explode again a little farther on, for 60% damage."}],
			[{"id": "gas", "name": "Burning Gas", "dot_kind": "burn", "desc": "Blasts leave a gas cloud for 4s that sets the enemies inside ablaze."},
			 {"id": "airburst", "name": "Airburst", "desc": "Blasts are 60% bigger."},
			 {"id": "shrapnel", "name": "Shrapnel Shells", "desc": "Blasts throw 8 shrapnel pieces that pierce 2 enemies each for 35% damage."}],
			[{"id": "barrage", "name": "Barrage", "desc": "Every 7s, fire 8 shells in a ring around you."},
			 {"id": "payload", "name": "Heavy Payload", "desc": "Every 5th shell has double radius, 4x damage and stuns for 2s."},
			 {"id": "orbital", "name": "Orbital Strike", "desc": "Every 9s, mark the thickest crowd nearby. 1s later a strike hits it: triple radius, 5x damage and a 1.5s stun."}],
		],
	},
	"riot_shield": {
		"name": "Riot Shield", "desc": "Has a 50% chance to block each enemy shot from the front, and bashes nearby enemies, knocking them back and stunning them. +2 armor.", "unit": "bash", "melee": true,
		"base": {"damage": 14.0, "interval": 2.2, "radius": 95.0, "stun": 0.5},
		"traits": [
			[{"id": "charge", "name": "Shield Charge", "priority": true, "desc": "The shield turns toward elites and bosses first. Bashes surge 90 px further, deal +50% damage, and double damage to elites and bosses."},
			 {"id": "wall", "name": "Riot Wall", "desc": "Bashes hit all around you, and the shield's 50% block chance covers every side."},
			 {"id": "tower", "name": "Tower Shield", "desc": "Bashes reach 30% farther in a wider cone and the shield blocks a wider arc, but -13% attack speed."}],
			[{"id": "spikes", "name": "Spiked Shield", "desc": "Enemies touching you take 60% bash damage every 0.5s and are shoved away."},
			 {"id": "reinforced", "name": "Reinforced", "desc": "+4 armor and +15% max HP."},
			 {"id": "second_wind", "name": "Second Wind", "desc": "Each bash heals 0.5 HP for every enemy it hits (up to 3 HP)."}],
			[{"id": "concuss", "name": "Concussion", "desc": "Stuns last twice as long, and stunned enemies take 25% more damage."},
			 {"id": "shockwave", "name": "Shockwave", "desc": "Bashes send 3 piercing shockwaves out in a fan (70% damage each)."},
			 {"id": "static", "name": "Stun Pulse", "desc": "Each bash is followed 0.4s later by a pulse all around you for 50% damage that stuns enemies for 0.6s."}],
			[{"id": "deflect", "name": "Deflector", "desc": "Blocked shots are fired back as your own, dealing 100% bash damage."},
			 {"id": "coldsnap", "name": "Dead Weight", "desc": "Bashes weaken enemies for 4s (they deal 30% less damage). Weakened enemies take 25% more damage from the shield."},
			 {"id": "intimidate", "name": "Intimidate", "desc": "Enemies within bash range are weakened: they deal 30% less damage."}],
			[{"id": "aegis", "name": "Aegis", "desc": "Every 12s, gain an overshield worth 15% of max HP (up to 50%)."},
			 {"id": "quake", "name": "Earthshaker", "desc": "Every 3rd bash slams the ground: twice the radius, double damage and a 1.5s stun all around."},
			 {"id": "phalanx", "name": "Phalanx", "desc": "Every 9s, three shields orbit you for 4s, blocking enemy shots and bashing enemies they touch for 80% damage."}],
		],
	},
	"greataxe": {
		"name": "Great-Axe", "desc": "Slow, crushing swings that cleave through everything in a wide arc in front of you.", "unit": "swing", "melee": true,
		"base": {"damage": 26.0, "interval": 1.8, "radius": 115.0},
		"traits": [
			[{"id": "whirlwind", "name": "Whirlwind", "desc": "Swings spin all the way around you, at 85% damage."},
			 {"id": "heavy", "name": "Heavy Head", "desc": "+60% damage and huge knockback, but -13% attack speed."},
			 {"id": "twin", "name": "Twin Axes", "desc": "+35% attack speed, at 25% less damage."}],
			[{"id": "rend", "name": "Rending Edge", "dot_chance": 0.5, "dot_kind": "bleed", "desc": "Hits have a 50% chance to make enemies bleed for 60% of the damage over 3s. Bleeding enemies that die spread it to everything around them."},
			 {"id": "headsman", "name": "Headsman", "priority": true, "desc": "Swings turn toward elites and bosses first and deal +60% damage to them. Non-boss enemies left under 15% HP are executed."},
			 {"id": "bloodthirst", "name": "Bloodthirst", "desc": "Each swing heals 0.25 HP for every enemy it hits (up to 2 HP)."}],
			[{"id": "wave", "name": "Cleaving Wave", "desc": "Each swing also sends a piercing crescent flying forward for 60% damage."},
			 {"id": "backswing", "name": "Backswing", "desc": "Every swing is followed by a backswing 0.25s later for 70% damage."},
			 {"id": "chop", "name": "Overhead Chop", "desc": "Every 3rd swing is an overhead chop: a narrow strike with double the reach for 250% damage."}],
			[{"id": "frenzy", "name": "Blood Frenzy", "desc": "Each kill gives +4% attack speed for 4s, stacking up to +40%."},
			 {"id": "sunder", "name": "Open Wounds", "desc": "Bleeding enemies take 25% more damage from the axe."},
			 {"id": "glacial", "name": "Concussive Edge", "desc": "Hits stun enemies for 0.4s. Stunned enemies take 50% more damage from the axe."}],
			[{"id": "earthsplitter", "name": "Earthsplitter", "desc": "Every 4th swing slams the ground: a shockwave all around you with double the reach, 200% damage and a 1s stun."},
			 {"id": "harvest", "name": "Reaper's Harvest", "desc": "Kills heal 0.5 HP. Every 25 kills, unleash a huge spinning sweep with triple the reach for 300% damage."},
			 {"id": "warcry", "name": "War Cry", "desc": "Every 10s, roar: enemies around you are stunned for 1.2s, and you get +30% attack speed for 4s."}],
		],
	},
	"rapier": {
		"name": "Duelist's Rapier", "desc": "Lightning-fast thrusts that pierce everything in a narrow line toward the nearest enemies.", "unit": "thrust", "melee": true,
		"base": {"damage": 9.0, "count": 1, "interval": 0.7, "length": 135.0},
		"traits": [
			[{"id": "riposte", "name": "Riposte", "desc": "When you're hit, instantly counter with 5 thrusts at nearby enemies for 150% damage (at most once per second)."},
			 {"id": "longblade", "name": "Long Blade", "desc": "+60% reach and wider thrusts."},
			 {"id": "lunge", "name": "Lunge", "desc": "Thrusts lunge 50 px further and deal +30% damage."}],
			[{"id": "pin", "name": "Pinning Thrust", "priority": true, "desc": "Thrusts aim at elites and bosses first, deal +50% damage to them and slow them by 40% for 2s."},
			 {"id": "opening", "name": "First Blood", "desc": "Thrusts deal triple damage to enemies at full HP."},
			 {"id": "bleed", "name": "Serrated Tip", "dot_chance": 0.4, "dot_kind": "bleed", "desc": "Thrusts have a 40% chance to make enemies bleed for 60% of the damage over 3s."}],
			[{"id": "fan", "name": "Fan of Blades", "desc": "Each thrust also stabs two lines to either side (25 degrees apart) for 60% damage."},
			 {"id": "flurry", "name": "Flurry", "desc": "+2 thrusts per attack, each at 75% damage."},
			 {"id": "gale", "name": "Piercing Gale", "desc": "Each thrust also sends a wind blade flying on from its tip that pierces everything for 50% damage."}],
			[{"id": "chain", "name": "Chain Thrust", "desc": "Killing an enemy instantly thrusts at the next nearest one, up to 5 times in a row."},
			 {"id": "vital", "name": "Vital Strike", "desc": "Every 5th thrust is a vital strike: 4x damage along a line three times as long."},
			 {"id": "weakpoint", "name": "Weak Point", "desc": "Each hit on the same enemy deals 10% more than the last, up to +60%."}],
			[{"id": "dance", "name": "Blade Dance", "desc": "Every 6s, perform 12 thrusts in a star all around you over 1s."},
			 {"id": "phantom", "name": "Phantom Blade", "desc": "Every thrust is echoed by a phantom thrust 0.2s later for 50% damage."},
			 {"id": "needles", "name": "Thousand Needles", "desc": "Every 7s, fire 24 needles in a spiral all around you, each piercing 2 enemies for 100% damage."}],
		],
	},
	"grenade": {
		"name": "Tactical Grenades", "desc": "Lobs grenades into the thickest crowds. Blasts weaken enemies (they deal 30% less damage) and slow them by 20%.", "unit": "grenade",
		"base": {"damage": 10.0, "count": 1, "interval": 2.4, "radius": 70.0, "duration": 2.5},
		"traits": [
			[{"id": "flashbang", "name": "Rot Grenades", "dot_kind": "poison", "desc": "Blasts poison enemies for 40% of the damage over 3s."},
			 {"id": "frag", "name": "Fragmentation", "desc": "+100% blast damage, and each blast throws 6 shrapnel pieces for 40% damage."},
			 {"id": "impact", "name": "Impact Fuse", "desc": "Grenades fly twice as fast, and you throw 1 more each time."}],
			[{"id": "smoke", "name": "Smoke Screen", "desc": "Blasts leave smoke for 4s: enemies inside are weakened by 50%, and enemy shots that enter it are snuffed out."},
			 {"id": "disruptor", "name": "Disruptor", "desc": "Blasts make enemies vulnerable: they take 30% more damage from everything while the debuff lasts."},
			 {"id": "emp", "name": "EMP", "desc": "Blasts destroy enemy shots inside them and weaken enemies by 50% instead of 30%."}],
			[{"id": "sticky", "name": "Sticky Bombs", "priority": true, "desc": "Grenades are thrown at elites and bosses first and stick to them, exploding 1s later for 250% damage."},
			 {"id": "cluster", "name": "Cluster Charge", "desc": "Each blast scatters 3 bomblets that burst for 50% damage with the same debuffs."},
			 {"id": "mines", "name": "Proximity Mines", "desc": "Every 3rd grenade also leaves a mine for up to 8s that goes off for 200% damage when an enemy comes close."}],
			[{"id": "nerve", "name": "Nerve Gas", "dot_chance": 0.5, "dot_kind": "poison", "desc": "Blasts have a 50% chance to poison each enemy for 100% damage over 4s. Poisoned enemies that die spread it to everything around them."},
			 {"id": "cryo", "name": "Corrosive Charge", "desc": "Poisoned enemies take 20% more damage from grenades."},
			 {"id": "shock", "name": "Chain Charge", "desc": "Blasts also chain to 4 enemies outside the blast for 80% damage, debuffing them too."}],
			[{"id": "saturation", "name": "Saturation", "desc": "Every 8s, throw 8 grenades at enemies all around you."},
			 {"id": "lingering", "name": "Lingering Agents", "desc": "Debuffs from grenades last twice as long, and blasts are 40% bigger."},
			 {"id": "carpet", "name": "Carpet Bomb", "desc": "Every 10s, 7 grenades land one after another in a line through the thickest crowd nearby."}],
		],
	},
}


# --- Weapon rewards ----------------------------------------------------------------------------
# Tried in the Test Lab, the only rules since 3 Dec 2026 (the old 10-level rules, where level-ups
# rolled weapon cards, were deleted then).
# Weapons are earned, not rolled on level-ups: level-ups offer generic traits only. An Outpost's
# Supply Cache offers a new weapon (the first OUTPOST_WEAPONS of them); a Camp's Trait Chest, a
# Stronghold's Camp Chest and an Event Chest each also give one weapon level. Weapons level
# 1..WEAPON_MAX_LEVEL with 4 bigger steps, and the stats of the old rules' 5 other steps are baked into
# the trait tiers: picking any trait of tier n also grants "packages"[n] (so power is the same as the
# old 9 steps, whatever trait is picked).
# Per weapon: steps + packages together equal WEAPONS' 9 steps (checked in tests/camp_test.gd).
const WEAPON_REWARD_CARDS := 3            # cards on a weapon reward screen
const REWARD_BONUS_MIN_TIER := 1          # fallback (no weapon card to offer): a level-up of Rare (1) or better traits
var WEAPON_LEVELS := {
	"pistol": {
		"steps": [{"interval": 0.88, "damage": 2.0}, {"count": 1, "damage": 2.0}, {"interval": 0.88, "pierce": 1, "damage": 1.0}, {"damage": 3.0}],
		"packages": [{"damage": 1.0}, {"damage": 1.0}, {"damage": 1.0}, {"count": 1}, {"interval": 0.88, "damage": 1.0}],
	},
	"shotgun": {
		"steps": [{"count": 1, "damage": 3.0}, {"interval": 0.88, "damage": 1.0}, {"count": 1, "pierce": 1, "damage": 2.0}, {"damage": 2.0}],
		"packages": [{"damage": 1.0}, {"count": 1}, {"damage": 1.0}, {"interval": 0.88, "damage": 1.0}, {"count": 1, "damage": 1.0}],
	},
	"smg": {
		"steps": [{"count": 2, "damage": 1.0}, {"interval": 0.88, "damage": 1.0}, {"count": 2, "pierce": 1, "damage": 1.0}, {"damage": 1.0}],
		"packages": [{"damage": 1.0}, {"count": 1}, {"damage": 1.0}, {"interval": 0.88, "damage": 1.0}, {"count": 1}],
	},
	"rifle": {
		"steps": [{"damage": 5.0, "count": 1}, {"interval": 0.88, "damage": 2.0}, {"pierce": 1, "damage": 2.0, "count": 1}, {"damage": 3.0}],
		"packages": [{"damage": 1.0}, {"pierce": 1}, {"damage": 1.0}, {"interval": 0.88, "damage": 0.5}, {"damage": 0.5}],
	},
	"launcher": {
		"steps": [{"damage": 13.0, "radius": 10.0}, {"interval": 0.88, "damage": 4.0}, {"count": 1, "radius": 10.0, "damage": 4.0}, {"damage": 5.0}],
		"packages": [{"damage": 2.0}, {"damage": 2.0}, {"count": 1, "damage": 1.0}, {"interval": 0.88, "damage": 3.0}, {"damage": 2.0}],
	},
	"riot_shield": {
		"steps": [{"damage": 10.0, "radius": 12.0}, {"stun": 0.2, "damage": 3.0, "interval": 0.88}, {"radius": 12.0, "damage": 3.0}, {"damage": 4.0, "stun": 0.2}],
		"packages": [{"damage": 2.0}, {"damage": 2.0}, {"damage": 2.0}, {"interval": 0.88, "damage": 2.0}, {"damage": 2.0}],
	},
	"greataxe": {
		"steps": [{"damage": 14.0, "radius": 12.0}, {"interval": 0.88, "damage": 6.0, "radius": 12.0}, {"damage": 6.0, "radius": 14.0}, {"damage": 6.0}],
		"packages": [{"damage": 4.0}, {"damage": 4.0}, {"damage": 4.0}, {"interval": 0.88, "damage": 4.0}, {"damage": 4.0}],
	},
	"rapier": {
		"steps": [{"damage": 6.0, "count": 1}, {"interval": 0.88, "damage": 3.0, "length": 10.0}, {"damage": 3.0, "count": 1}, {"damage": 3.0}],
		"packages": [{"damage": 2.0}, {"length": 10.0, "damage": 1.0}, {"damage": 2.0}, {"interval": 0.88}, {"damage": 2.0}],
	},
	"grenade": {
		"steps": [{"radius": 10.0, "duration": 0.5}, {"interval": 0.88, "count": 1}, {"damage": 3.0, "radius": 10.0}, {"duration": 0.5, "damage": 1.0}],
		"packages": [{"damage": 1.0}, {"damage": 1.0}, {"count": 1}, {"interval": 0.88}, {}],
	},
}


# --- Dodge (Space / right bumper) ---------------------------------------------------
# A quick dash in the direction you're moving (or facing). You can't be hurt while dashing,
# for a short grace period after it, and enemy shots pass through you.
const PLAYER_BASE_MAGNET := 90.0  # pickup radius before bonuses (same as Player.BASE_MAGNET)
const DODGE_COOLDOWN := 2.0    # seconds between dodges
const DODGE_DISTANCE := 150.0  # pixels travelled
const DODGE_TIME := 0.16       # dash duration
const DODGE_GRACE := 0.1       # extra invulnerability after the dash ends

# Consumables: bought one at a time with crystals in the Royal Parlor shop (Consumables), kept
# between runs, and used up one per use: on level-up cards and Event/Camp Chests. "price" in
# crystals (placeholder prices: tune them here).
const CONSUMABLE_MAX_STOCK := 99
## How many of each a run brings in (the rest of your stock stays home). A quest challenge will
## raise these later.
const CONSUMABLE_RUN_LIMIT := {"reroll": 4, "banish": 3, "echo": 2}
const CONSUMABLE_ORDER := ["reroll", "banish", "echo"]
var CONSUMABLES := {
	"reroll": {"name": "Reroll Token", "short": "Reroll", "color": Color("4fa8ff"), "price": 25,
		"desc": "Replaces all the offered cards with a new roll."},
	"banish": {"name": "Banish Seal", "short": "Banish", "color": Color("e0605a"), "price": 40,
		"desc": "Removes a card's trait or new weapon from the pool for the rest of the run. The offer refills that slot."},
	"echo": {"name": "Echo Charm", "short": "Echo", "color": Color("c08cff"), "price": 60,
		"desc": "Applies the chosen card twice."},
}

# --- Quests (feedback 100; the Quests app) -----------------------------------------------------------
# Daily and weekly quests are picked at random (the same set for everyone on a given real day / week:
# seeded by the date) from the pools below. "stat" is what the game counts (QuestBook.add / best);
# "mode": "sum" adds up, "max" keeps the best single run. Each quest pays crystals when claimed,
# weeklies also 1-2 silver banner currencies, and every claimed quest adds activity points to the one
# shared Activity track; its chest (QUEST_CHEST) opens at QUEST_ACTIVITY_MAX. A week starts on Monday.
# "title" holds a %d for the target. "needs_consumables": only offered once consumables are unlocked.
const QUEST_DAILY_COUNT := 3
const QUEST_WEEKLY_COUNT := 3
const QUEST_ACTIVITY_MAX := 100
const QUEST_DAILY_POINTS := 5
const QUEST_WEEKLY_POINTS := 25
const QUEST_DAILY_CRYSTALS := 15
const QUEST_WEEKLY_CRYSTALS := 80
const QUEST_WEEKLY_TOKENS := ["silver_sigil", "silver_key", "silver_ingot"]  # a weekly pays 1-2 of one of these
const QUEST_CHEST := {"gold_sigil": 1, "gold_key": 1, "gold_ingot": 1}  # the Activity chest: one of each SSR banner currency
var QUESTS := {
	"d_run": {"cadence": "daily", "title": "Finish a run", "stat": "runs", "target": 1, "mode": "sum"},
	"d_kills": {"cadence": "daily", "title": "Defeat %d enemies", "stat": "kills", "target": 500, "mode": "sum"},
	"d_events": {"cadence": "daily", "title": "Clear %d events", "stat": "events", "target": 5, "mode": "sum"},
	"d_camp": {"cadence": "daily", "title": "Clear a camp", "stat": "camps", "target": 1, "mode": "sum"},
	"d_consumable": {"cadence": "daily", "title": "Use a consumable in a run", "stat": "consumables", "target": 1, "mode": "sum", "needs_consumables": true},
	"w_boxes": {"cadence": "weekly", "title": "Open %d Mystery Boxes", "stat": "boxes", "target": 50, "mode": "sum"},
	"w_level": {"cadence": "weekly", "title": "Reach level %d in a run", "stat": "level", "target": 30, "mode": "max"},
	"w_boss": {"cadence": "weekly", "title": "Defeat a boss", "stat": "boss", "target": 1, "mode": "sum"},
	"w_kills": {"cadence": "weekly", "title": "Defeat %d enemies", "stat": "kills", "target": 5000, "mode": "sum"},
	"w_runs": {"cadence": "weekly", "title": "Finish %d runs", "stat": "runs", "target": 10, "mode": "sum"},
	# Challenges never reset. This one unlocks consumables (feedback 88) and pays one run's worth of each.
	"c_levelups": {"cadence": "challenge", "title": "Pick %d level-up cards", "stat": "levelups", "target": 100, "mode": "sum",
		"unlocks": "consumables", "items": {"reroll": 4, "banish": 3, "echo": 2}},
}
# After this much play time (seconds, counted while a user is logged in) Daisy tells the player about the Quests app.
const QUESTS_TUTORIAL_SECONDS := 1200.0

# --- Map events -----------------------------------------------------------------------
# The run plans 3-4 events at the start (feedback 72), each a different type: their sites are fixed
# and drawn on the map (dormant, with a vague window of when each wakes). A site wakes inside its
# window (an arrow on the screen edge then points to it). Walking up to it shows a short summary of
# its task; stepping into its area starts it, with a time limit. Clearing it drops an Event Chest
# holding an event trait for one of the guns you have (EVENT_TRAITS below). At most EVENT_MAX_LIVE
# are awake at once.
# (The Test Lab's planned events became the only scheduler on 9 Dec 2026; the old one is gone.)
const EVENTS_PER_RUN := [3, 4]        # how many events a run plans (never more than there are types)
const EVENT_PLAN_FROM := 75.0         # earliest a site may wake (run seconds)
const EVENT_PLAN_TO := 480.0          # latest a site may wake; wake times are spread between these
const EVENT_WINDOW := 90.0            # the width of the "around m:ss-m:ss" hint on the map
const EVENT_MAX_LIVE := 2             # events awake at once (a third waits for a free slot)
const EVENT_MIN_SEPARATION := 2000.0  # sites are at least this far apart
const EVENT_LAST_CALL := 60.0     # no events wake in the last minute before the boss
const EVENT_SITE_DIST := [1800.0, 4500.0]  # how far from the start a site is placed
const EVENT_NOTICE_DIST := 430.0  # the task panel (right edge) appears when you get this close
const EVENT_PANEL_DIST := 1100.0  # ...and hides while you're further than this from the event's edge
const EVENT_START_PAD := 40.0     # the event starts when you're this close to its area
const EVENT_IDLE_TIME := 150.0    # an event nobody visits fades away after this long
var EVENT_TRAIT_COLOR := Color("e07bff")
# "time" = time limit once started. %d in "task" is filled with the goal (kills, count...).
var EVENTS := {
	"ritual": {"name": "Blood Ritual", "task": "Kill %d enemies inside the circle.", "start_hint": "Step into the circle to begin.",
		"color": Color("ff4f6d"), "weight": 3, "radius": 230.0, "time": 60.0,
		"kills": 25, "kills_per_min": 5, "spawn_rate": 1.5},
	"champions": {"name": "Bounty Hunt", "task": "Slay the %d champions guarding this place.", "start_hint": "Approach the altar to call them out.",
		"color": Color("ffb13d"), "weight": 3, "radius": 120.0, "time": 90.0,
		"count": 3, "hp_mult": 7.0, "damage_mult": 1.5},
	"beacon": {"name": "Light the Beacon", "task": "Stand in the light for %d seconds to kindle the beacon.", "start_hint": "Step into the light to begin.",
		"color": Color("7fe3ff"), "weight": 2, "radius": 280.0, "time": 60.0,
		"charge": 15, "wave_every": 4.0, "wave_size": 6},
	"nests": {"name": "Burn the Nests", "task": "Destroy the %d nests before they overrun you.", "start_hint": "Get close to wake them.",
		"color": Color("9be36b"), "weight": 2, "radius": 240.0, "time": 75.0,
		"count": 3, "nest_hp": 120.0, "spawn_every": 2.2},
}

# Event variants: every planned event is one of these forms, picked at random
# within its type and never the same twice running. A variant's keys are merged over its type's row in
# EVENTS, so "name", "task", "start_hint", "radius", "time" and any tuning number can differ. The
# plain rows above are the base each variant builds on. See event_site.gd for what each variant does.
var EVENT_VARIANTS := {
	"ritual": {
		"pulse": {"name": "Blood Ritual: Pulse", "task": "Kill %d enemies inside the circle. Surges are summoned into it.",
			"radius": 340.0, "pulse_every": 5.0, "pulse_size": 6, "pulse_per_min": 1.0, "summon_time": 1.0, "pulse_hp": 2.0},
		"sacrifice": {"name": "Blood Ritual: Sacrifice", "task": "Slay the marked enemies to fill the blood meter. Other kills give nothing.",
			"start_hint": "Step into the circle to begin.", "radius": 500.0, "time": 75.0,
			"pulse_every": 6.0, "pulse_size": 8, "pulse_per_min": 1.0, "summon_time": 0.8,
			"mark_chance": 0.25, "per_mark": 8.0, "drain": 1.0, "mark_hp": 2.0, "mark_speed": 0.45, "mark_wake": 650.0},
	},
	"champions": {
		"unique": {"name": "Bounty Hunt: Most Wanted", "task": "A dangerous outlaw is on the loose. Hunt the target down and slay it.",
			"count": 1, "hp_mult": 14.0, "time": 120.0, "pool": ["sugah"]},  # the target is one of GameData.UNIQUES
		"retinue": {"name": "Bounty Hunt: Retinue", "task": "Slay the %d champions. Each brings a retinue, and the survivors grow stronger as one falls.",
			"retinue": 6, "buff_damage": 0.25, "buff_speed": 0.15, "time": 120.0},
	},
	"beacon": {
		"moving": {"name": "Light the Beacon: Drifting", "task": "Stand in the drifting light for %d seconds. It wanders, so follow it.",
			"radius": 320.0, "charge": 18, "drift_speed": 0.6, "drift_near": 300.0, "drift_far": 900.0, "drift_far_mult": 0.1},
		"two": {"name": "Light the Beacon: Two Beacons", "task": "Charge both beacons for %d seconds each. A beacon you leave slowly drains.",
			"radius": 220.0, "charge": 15, "time": 90.0, "gap": 700.0, "drain": 0.25},
	},
	"nests": {
		"spread": {"name": "Burn the Nests: Spread", "task": "Destroy the %d nests, far apart. A nest hatches slowly while you are away from it.",
			"radius": 400.0, "far_rate": 0.4, "near_dist": 600.0, "time": 105.0, "nest_ring": [330.0, 440.0]},
		"guarded": {"name": "Burn the Nests: Guarded", "task": "Destroy the %d nests. A guard pack waits and joins the fight at the nearest nest.",
			"guards": [3, 5], "guard_hp": 1.6, "guard_leash": 320.0, "time": 90.0},
	},
}

## An event's row with its variant's keys merged over it (variant "" = the plain row).
func event_def(type_id: String, variant: String = "") -> Dictionary:
	var d: Dictionary = EVENTS[type_id].duplicate()
	if variant != "":
		d.merge(EVENT_VARIANTS[type_id][variant], true)
	return d


# --- Event traits -------------------------------------------------------------------
# Rewards from Event Chests: powerful traits that change how a gun works. Each chest holds one
# you don't have yet, for any gun you're carrying; they stack with the normal level-up traits.
var EVENT_TRAITS := {
	"pistol": [
		{"id": "ev_trick", "name": "Trick Shot", "desc": "Kills fire a free bullet at the nearest other enemy. Trick shots can chain."},
		{"id": "ev_hair", "name": "Hair Trigger", "desc": "Firing nonstop heats the trigger: each shot adds +6% damage, up to +90%, until you go 1s without shooting."},
		{"id": "ev_streak", "name": "Kill Streak", "desc": "Every 20 kills, fire a ring of 16 bullets all around you and +100% attack speed for 3s."},
		{"id": "ev_hollow", "name": "Hollow Points", "desc": "Every 5th bullet explodes on hit, dealing 60% damage around the target."},
	],
	"shotgun": [
		{"id": "ev_shrapnel", "name": "Shrapnel Pellets", "desc": "Pellets burst into 3 fragments on their first hit, which keep flying through the crowd (40% damage)."},
		{"id": "ev_recall", "name": "Recall Shells", "desc": "Pellets fly back to you after their flight, hitting enemies again on the way. +2 pierce."},
		{"id": "ev_winds", "name": "Four Winds", "desc": "Every 6s, fire full blasts in 4 directions at once and instantly reload the shotgun."},
		{"id": "ev_close", "name": "Close Quarters", "desc": "Up to +100% damage the closer the target is. Kills within 120 range heal 1 HP."},
	],
	"smg": [
		{"id": "ev_endless", "name": "Endless Mag", "desc": "Kills during a burst add 2 rounds to it (up to +24 per burst)."},
		{"id": "ev_viper", "name": "Viper Strike", "desc": "Every 6th hit on the same enemy injects venom that bursts for 250% damage around it."},
		{"id": "ev_split", "name": "Splitter Rounds", "desc": "Rounds split into 2 on their first hit, each dealing 50% damage."},
		{"id": "ev_space", "name": "Personal Space", "desc": "When an enemy gets close to you, spray 24 rounds in every direction and start a full burst (at most every 3s)."},
	],
	"rifle": [
		{"id": "ev_penetrator", "name": "Penetrator", "desc": "+2 pierce, and rounds deal +20% damage for each enemy they've already pierced."},
		{"id": "ev_mark", "name": "Hunter's Mark", "desc": "The first enemy each burst hits is marked for 4s and takes 75% more damage. Killing it reloads the rifle instantly and passes the mark to the nearest enemy."},
		{"id": "ev_rail", "name": "Railgun", "desc": "Every 5th burst is a rail shot: a beam that hits everything in a long line for 4x the burst's damage."},
		{"id": "ev_ricochet", "name": "Ricochet Rounds", "desc": "When a round runs out of pierce, it ricochets to 2 more enemies, gaining +25% damage each bounce."},
	],
	"launcher": [
		{"id": "ev_chain", "name": "Chain Detonation", "desc": "Enemies killed by your blasts explode for 50% of the blast's damage. Explosions can chain."},
		{"id": "ev_mirv", "name": "MIRV Shells", "desc": "Each shell splits in mid-air into 3 warheads that land around the target for 60% damage each."},
		{"id": "ev_aftershock", "name": "Aftershock", "desc": "0.5s after each blast, a shockwave 1.6x as wide hits for 50% damage and stuns for 0.6s."},
		{"id": "ev_danger", "name": "Danger Close", "desc": "Every 6s, a big shell lands at your feet: 200% damage in a 40% wider blast that hurls enemies away. It can't hurt you."},
	],
	"riot_shield": [
		{"id": "ev_stunlock", "name": "Stun Lock", "desc": "Bash stuns last 75% longer, spread to enemies next to each one hit, and make stunned enemies take 50% more damage. Bashes deal triple damage to enemies already stunned."},
		{"id": "ev_battery", "name": "Kinetic Battery", "desc": "Blocked shots and bash hits store charge. At 25, your next bash is a shockwave all around you: 2.5x radius, 3x damage, 2s stun."},
		{"id": "ev_throw", "name": "Shield Throw", "desc": "Every 2.5s, hurl a spectral shield that flies out and back for double bash damage, piercing everything and stunning for 0.8s."},
		{"id": "ev_retaliate", "name": "Retaliation", "desc": "When you're hit or block a shot, instantly bash all around you for +50% damage (at most once per second)."},
	],
	"greataxe": [
		{"id": "ev_berserk", "name": "Berserker", "desc": "The lower your HP, the harder you swing: up to +100% damage at 25% HP or less."},
		{"id": "ev_throw", "name": "Returning Axe", "desc": "Every 3s, hurl a spectral axe that spins out and back, piercing everything for 150% damage."},
		{"id": "ev_bloodwave", "name": "Bloodwave", "desc": "Enemies killed by a swing burst for 40% of the swing's damage. Bursts can chain."},
		{"id": "ev_momentum", "name": "Momentum", "desc": "Each swing that hits 5 or more enemies grows the axe: +10% reach and damage, up to 5 stacks. A swing that hits fewer than 3 loses them all."},
	],
	"rapier": [
		{"id": "ev_cuts", "name": "Thousand Cuts", "desc": "Every thrust that hits an enemy leaves a cut. At 8 cuts, it bursts for 300% damage around the enemy."},
		{"id": "ev_parry", "name": "Parry", "desc": "Thrusts cut down enemy shots along their line, and every shot parried sends a thrust back at the nearest enemy."},
		{"id": "ev_tempo", "name": "Tempo", "desc": "Each attack that kills something gives the rapier +10% attack speed, up to +50%. Resets after 2s without a kill."},
		{"id": "ev_crescent", "name": "Crescent Cut", "desc": "Every 4th attack ends with a full-circle slash for 150% damage."},
	],
	"grenade": [
		{"id": "ev_contagion", "name": "Contagion", "desc": "When a weakened enemy dies, all of its debuffs leap to every enemy around it."},
		{"id": "ev_decoy", "name": "Decoy Beacon", "desc": "Every 10s, throw a decoy that drags enemies toward it for 3s, then explodes for 300% damage."},
		{"id": "ev_bounce", "name": "Overcharged Fuse", "desc": "Grenades bounce onward after their first blast and explode a second time."},
		{"id": "ev_expose", "name": "Expose Weakness", "desc": "Blasts make already-weakened enemies take 40% more damage from everything."},
	],
}


func find_event_trait(weapon_id: String, trait_id: String) -> Dictionary:
	for t in EVENT_TRAITS.get(weapon_id, []):
		if t["id"] == trait_id:
			return t
	return {}

# --- Generic traits (in-run stat boons) ------------------------------------------------
# Unlimited, stackable stat boosts mixed into level-up choices. Each roll picks a rarity tier:
# low tiers give small flat bonuses, high tiers give percentage bonuses or much larger flats.
# They have no slots and never max out, so they also keep late-game menus fresh.
const GENERIC_TIER_WEIGHTS := [60, 28, 10, 2]
var GENERIC_TIER_NAMES := ["Common", "Rare", "Epic", "Legendary"]
var GENERIC_TIER_COLORS := [Color("7d8597"), Color("3a7bd5"), Color("8e44c9"), Color("d4a017")]

const BASE_CRIT_CHANCE := 0.05
const BASE_CRIT_DAMAGE := 1.5  # crit hits deal this multiple

var GENERIC_TRAITS := {
	"crit_chance": {"name": "Keen Eye", "tiers": [
		{"crit_chance": 0.03}, {"crit_chance": 0.05}, {"crit_chance": 0.08}, {"crit_chance": 0.12}]},
	"crit_damage": {"name": "Brutality", "tiers": [
		{"crit_damage": 0.10}, {"crit_damage": 0.20}, {"crit_damage": 0.35}, {"crit_damage": 0.60}]},
	"proj_speed": {"name": "Velocity", "tiers": [
		{"proj_speed_pct": 0.05}, {"proj_speed_pct": 0.10}, {"proj_speed_pct": 0.18}, {"proj_speed_pct": 0.30}]},
	"toughness": {"name": "Toughness", "tiers": [
		{"max_hp_flat": 8}, {"max_hp_flat": 20}, {"max_hp_pct": 0.10}, {"max_hp_flat": 40, "max_hp_pct": 0.10}]},
	"might": {"name": "Might", "tiers": [
		{"flat_damage": 1}, {"flat_damage": 2}, {"might_pct": 0.06}, {"flat_damage": 3, "might_pct": 0.10}]},
	"focus": {"name": "Focus", "tiers": [
		{"attack_speed": 0.02}, {"attack_speed": 0.04}, {"attack_speed": 0.06}, {"attack_speed": 0.11}]},
	"expanse": {"name": "Expanse", "tiers": [
		{"area_pct": 0.03}, {"area_pct": 0.06}, {"area_pct": 0.10}, {"area_pct": 0.16}]},
	"demolition": {"name": "Demolition", "tiers": [
		{"area_damage_pct": 0.05}, {"area_damage_pct": 0.10}, {"area_damage_pct": 0.16}, {"area_damage_pct": 0.25}]},
	"fleet": {"name": "Fleet Foot", "tiers": [
		{"speed_flat": 5}, {"speed_flat": 12}, {"speed_pct": 0.06}, {"speed_flat": 15, "speed_pct": 0.08}]},
	"bulwark": {"name": "Bulwark", "tiers": [
		{"armor": 0.5}, {"armor": 1}, {"armor": 2}, {"armor": 4}]},
	"vigor": {"name": "Vigor", "tiers": [
		{"regen": 0.15}, {"regen": 0.3}, {"regen": 0.5}, {"regen": 0.8}]},
	"wellspring": {"name": "Wellspring", "tiers": [
		{"regen_pct": 0.001}, {"regen_pct": 0.002}, {"regen_pct": 0.003}, {"regen_pct": 0.005}]},
	"remedy": {"name": "Remedy", "tiers": [
		{"heal_pct": 0.05}, {"heal_pct": 0.08}, {"heal_pct": 0.12}, {"heal_pct": 0.20}]},
	"attraction": {"name": "Attraction", "tiers": [
		{"magnet_flat": 10}, {"magnet_flat": 25}, {"magnet_pct": 0.20}, {"magnet_flat": 30, "magnet_pct": 0.30}]},
	"insight": {"name": "Insight", "tiers": [
		{"xp_pct": 0.03}, {"xp_pct": 0.06}, {"xp_pct": 0.10}, {"xp_pct": 0.16}]},
	# "needs_dot": only offered once a weapon has a burn / poison / bleed trait (Player.has_dot_trait).
	"virulence": {"name": "Virulence", "needs_dot": true, "tiers": [
		{"dot_chance": 0.03}, {"dot_chance": 0.05}, {"dot_chance": 0.08}, {"dot_chance": 0.12}]},
	"agony": {"name": "Agony", "needs_dot": true, "tiers": [
		{"dot_damage_pct": 0.10}, {"dot_damage_pct": 0.20}, {"dot_damage_pct": 0.35}, {"dot_damage_pct": 0.60}]},
}


## A rarity tier by GENERIC_TIER_WEIGHTS; with `min_tier` only tiers from there up can roll (the
## weights keep their proportions).
func roll_generic_tier(min_tier: int = 0) -> int:
	var total := 0
	for i in range(min_tier, GENERIC_TIER_WEIGHTS.size()):
		total += GENERIC_TIER_WEIGHTS[i]
	var roll := randi() % total
	for i in range(min_tier, GENERIC_TIER_WEIGHTS.size()):
		roll -= GENERIC_TIER_WEIGHTS[i]
		if roll < 0:
			return i
	return min_tier


# --- Destructible props ----------------------------------------------------------------
# Scattered around the map; any weapon can break them. xp/crystals are [min, max] totals.
# heal is a drop chance. weight = how often this prop type spawns.
const PROP_TARGET_BIAS := 1.5  # weapons aim at props too; a prop counts as this much farther than an enemy
const PROP_MAX := 14           # props kept around the player at once
const PROP_RESPAWN_EVERY := 2.5

var PROPS := {
	"crate": {"name": "Crate", "hp": 18, "radius": 15.0, "weight": 5, "xp": [3, 6], "crystals": [0, 0], "heal": 0.20},
	"urn": {"name": "Urn", "hp": 10, "radius": 12.0, "weight": 4, "xp": [0, 2], "crystals": [1, 3], "heal": 0.05},
	"cluster": {"name": "Crystal Cluster", "hp": 60, "radius": 20.0, "weight": 1, "xp": [6, 12], "crystals": [4, 8], "heal": 0.0, "token": 0.10},
}

# --- Power-ups ---------------------------------------------------------------------------
# Power-ups come from shrines on the map (scripts/run/shrine.gd); "shrine" is the shrine's
# name. Timed buffs apply "mods" for "duration" seconds (another shrine of the same kind
# refreshes it). Overshield absorbs damage before HP and never recharges; Magnet pulls in
# every item.
var POWERUPS := {
	"berserk": {"name": "Berserk", "shrine": "Shrine of Fury", "desc": "+60% damage, +20% crit chance", "color": Color("ff5a4f"), "duration": SHRINE_DURATION, "mods": {"might_pct": 0.60, "crit_chance": 0.20}},
	"overclock": {"name": "Overclock", "shrine": "Shrine of Haste", "desc": "+67% attack speed", "color": Color("4fd8ff"), "duration": SHRINE_DURATION, "mods": {"attack_speed": 0.67}},
	"swift": {"name": "Swiftness", "shrine": "Shrine of the Wind", "desc": "+50% move and projectile speed", "color": Color("7dff8a"), "duration": SHRINE_DURATION, "mods": {"speed_pct": 0.50, "proj_speed_pct": 0.50}},
	"shield": {"name": "Overshield", "shrine": "Shrine of Warding", "desc": "Shield worth 50% of max HP. Doesn't recharge.", "color": Color("8fb8ff"), "amount_pct": 0.5},
	"magnet": {"name": "Magnet", "shrine": "Shrine of Greed", "desc": "Pulls in every item on the map", "color": Color("ffd36b")},
	"insight": {"name": "Insight", "shrine": "Shrine of Wisdom", "desc": "+100% XP gain", "color": Color("c79bff"), "duration": SHRINE_DURATION, "mods": {"xp_pct": 1.0}},
}
var POWERUP_WEIGHTS := {"berserk": 25, "overclock": 25, "swift": 20, "shield": 20, "magnet": 10, "insight": 15}

# --- Shrines -----------------------------------------------------------------------------
# All of a run's shrines are placed when the run loads and never come back once used: one
# of each power-up, the rest rolled by POWERUP_WEIGHTS. They are spread around the spawn
# point, one per slice of the circle (in a shuffled order), SHRINE_DIST away and at least
# SHRINE_SPACING apart; the first stands in view (SHRINE_FIRST_DIST). Touching one (within
# SHRINE_RADIUS) grants its power-up; it then goes dark and crumbles after SHRINE_LINGER s.
# Edge arrows point at the SHRINE_ARROWS nearest unused shrines.
const SHRINE_DURATION := 60.0  # base length of the timed shrine power-ups (x Power-up Duration)
# How many: a chain of rolls (feedback 2026-12-01: shrines should be random). The first shrine
# appears at SHRINE_CHAIN_FIRST, each next at SHRINE_CHAIN_DECAY times the last chance, and the
# chain stops at the first miss: about 3.4 a run on average, 5% of runs none, at most SHRINE_MAX.
const SHRINE_CHAIN_FIRST := 0.95
const SHRINE_CHAIN_DECAY := 0.9
const SHRINE_MAX := 10
const SHRINE_DIST := [650.0, 2800.0]
const SHRINE_FIRST_DIST := [280.0, 380.0]
const SHRINE_SPACING := 700.0
const SHRINE_ARROWS := 3
const SHRINE_RADIUS := 30.0
const SHRINE_LINGER := 3.0

# --- Game modes ----------------------------------------------------------------------------
# Which program a run was started from. "standard" is MRL-Survivors; "test" is the Test Lab
# desktop app, a sandbox for trying new game modes. A run knows its mode (World.game_mode /
# World.mode). Test Lab runs pay real rewards and progress like any run, and try one new rule
# at a time behind a flag. "title" heads the pre-run screen, "desc" (optional) goes under it.
var GAME_MODES := {
	# Enemy camps and the Tab map / corner minimap were tried in the Test Lab first and are in the
	# main game since 1 Dec 2026 (feedback): both modes have them. Weapon rewards (WEAPON_LEVELS, now
	# the only rules) and the frost and shock status effects followed on 3 Dec 2026.
	"standard": {"name": "MRL-Survivors", "title": "PREPARE FOR THE RUN", "color": Color("ffd36b"), "camps": true, "minimap": true,
		"pack_spawns": true, "rizzi_payday": true},  # merged from the Test Lab on 9 Dec 2026
	"test": {"name": "Test Lab", "title": "TEST LAB", "color": Color("5fe08a"),
		"desc": "Testing: events are planned at the start of a run (3-4 sites on the map, each waking in a time window), and enemies arrive in packs.",
		"camps": true, "minimap": true, "pack_spawns": true, "rizzi_payday": true, "ui_c": true, "weapon_paths": true, "tier_chests": true, "camp_sections": true},
}

# --- Enemy camps (GAME_MODES "camps": both modes) --------------------------------------------
# Walled camps placed once at run start around the spawn point. Guards wait inside until you come
# close; clearing a camp pays its reward. Layout templates live in scripts/run/camps/camp_layout.gd.
const CAMP_TILE := 84.0                # layout grid step (px); camps were 2.3x smaller at 36 (feedback 2026-12-01)
const CAMP_WALL := 28.0                # palisade thickness (px)
const CAMP_PAD := 600.0                # min gap between camps; 120 felt crowded (feedback 2026-12-01)
const CAMP_START_CLEAR := 2000.0       # no camp edge closer than this to the start
const CAMP_MEDIUM_DIST := [3000.0, 7000.0]
const CAMP_MEDIUM_SPACING := 3800.0
const CAMP_LARGE_DIST := [5000.0, 8500.0]
const CAMP_LARGE_SPACING := 6000.0
const CAMP_OUTPOST_DIST := [1900.0, 2500.0]  # small camps around each medium (center to center)
const CAMP_LOOSE_DIST := [2600.0, 7500.0]   # the loose small camps
const CAMP_WAKE_DIST := 1000.0         # guards appear when you come this close to a camp's walls
const CAMP_PACK_DIST := 2000.0         # ...and are packed away again (if calm) beyond this from them
const CAMP_ALERT_PAD := 150.0          # aggro when you're this close to the walls
const CAMP_LEASH_DIST := 900.0         # guards give up when you're this far from the walls...
const CAMP_LEASH_TIME := 3.0           # ...for this long
# "count": small = [per medium camp, loose]; others = how many. "guards" = [min, max].
# "hp_k" multiplies guard HP; "min_time" is a floor on the run clock used for guard HP and type
# choice, so an early raid still meets tough guards (feedback 2026-12-01: Camps too easy).
# "elite_k" extra HP multiplier for the Camp's elite (its Captain, drawn a little bigger).
var CAMPS := {
	"small": {"name": "Outpost", "count": [[1, 2], 2], "guards": [6, 8], "entrances": [2, 2], "color": Color("9fc27a"), "cache": true, "hp_k": 1.0, "min_time": 0.0},
	"medium": {"name": "Garrison", "count": 3, "guards": [20, 26], "entrances": [3, 4], "color": Color("ffd36b"), "cache": true, "elite": true, "trait_chest": true, "hp_k": 1.6, "min_time": 150.0, "elite_k": 3.0, "captain_size": 1.15},
	"large": {"name": "Stronghold", "count": 2, "guards": [24, 30], "entrances": [3, 4], "color": Color("ff5a4a"), "cache": true, "chief": true, "hp_k": 1.0, "min_time": 0.0},
}
const CAMP_ORDER := ["small", "medium", "large"]
# "Camp" means any of the three sizes: Outpost (small), Garrison (medium), Stronghold (large).
# Every cleared camp leaves a Supply Cache in the middle: crystals, XP and a healing orb. On top:
# an Outpost's cache also gives a new weapon (likely while weapon slots are empty) or else a
# Weapon Trait pick; a Garrison leaves a Trait Chest (a Weapon Trait pick); a Stronghold's
# Warchief drops a chest with an event trait pick.
var OUTPOST_NEW_WEAPON_CHANCE := {0: 0.0, 1: 0.5, 2: 0.85}   # by empty weapon slots (of 3), when a new weapon can be offered
const CAMP_CACHE_BONUS := 5           # crystals on top of CAMP_CACHE_CRYSTALS (the elite chest's, ELITE_CHEST_CRYSTALS)
var TRAIT_CHEST_COLOR := Color("ffc94d")
const CAMP_CACHE_CRYSTALS := [3, 6]   # crystal economy
const CAMP_CACHE_XP := 25
const CAMP_CACHE_HEAL := 1.0          # chance of the healing orb (every cache has one)
const CAMP_CHIEF_CRYSTALS := 10       # the Warchief bursts into this many 1-crystal pickups (were 3 each)
const CAMP_FLEE_TIME := [3.0, 5.0]       # seconds the guards run before vanishing once the Warchief falls
var WAR_CHEST_COLOR := Color("e0a04a")
# The Stronghold's Warchief (scripts/run/camps/mini_boss.gd): one per stage, drawn as that stage's
# brute scaled up with a war helm. HP = an elite of the strongest current type x hp_k (at least
# hp_min), times the run's HP scaling, never above hp_cap x the stage boss's HP.
var WARCHIEFS := {
	"meadow": {"name": "Bramble Warchief", "base": "brute", "trim": Color("9fc27a")},
	"emberfall": {"name": "Cinder Warlord", "base": "magma_brute", "trim": Color("ff9a3d")},
	"frostveil": {"name": "Frost Jarl", "base": "yeti", "trim": Color("8fe3ff")},
}
const WARCHIEF := {
	"radius": 34.0, "speed": 70.0, "hp_k": 42.0, "hp_min": 1500.0, "hp_cap": 0.35,
	"damage_k": 1.5,              # contact damage x the strongest type's (an elite's)
	"bullet_k": 0.7,              # each bullet x its contact damage
	"attack_interval": [3.0, 2.2],  # seconds between attacks: [healthy, below half HP]
	"slam_radius": 130.0, "slam_windup": 0.9, "slam_k": 1.3,
	"charge_windup": 0.7, "charge_speed": 520.0, "charge_time": 0.5,
	"volley_speed": 240.0,
}


func roll_weighted(weights: Dictionary) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var roll := randf() * total
	for k in weights:
		roll -= float(weights[k])
		if roll <= 0.0:
			return k
	return weights.keys()[0]


# --- Enemies -------------------------------------------------------------------
# "from"/"until": seconds into the run when this type is in the spawn pool. "shape" picks the
# drawing; "glow" adds molten cracks. Which types appear is set per stage (STAGES below).
# Optional per-enemy "sprite_override": "res://assets/enemies/<id>.png" swaps the vector art for a sprite (creature_art.gd)
var ENEMIES := {
	# Stage 1: Moonlit Meadow
	"slime": {"hp": 9, "speed": 65.0, "damage": 6, "radius": 11.0, "xp": 1, "color": Color("6ccf5f"), "from": 0.0, "until": 300.0, "weight": 3.0, "shape": "slime", "ability": "split", "sprite_override": "res://assets/enemies/slime.png", "sprite_faces": "left"},
	"bat": {"hp": 6, "speed": 115.0, "damage": 5, "radius": 8.0, "xp": 1, "color": Color("a070e0"), "from": 45.0, "until": 9999.0, "weight": 3.0, "shape": "bat", "ability": "swoop", "sprite_override": "res://assets/enemies/bat.png", "sprite_faces": "left", "sprite_scale": 1.4},
	"skeleton": {"hp": 26, "speed": 78.0, "damage": 9, "radius": 12.0, "xp": 2, "color": Color("ddd6c1"), "from": 120.0, "until": 9999.0, "weight": 2.5, "shape": "skeleton", "ability": "throw", "sprite_override": "res://assets/enemies/skeleton.png", "sprite_faces": "left", "sprite_scale": 1.8},
	"brute": {"hp": 90, "speed": 55.0, "damage": 16, "radius": 19.0, "xp": 5, "color": Color("c4573a"), "from": 240.0, "until": 9999.0, "weight": 1.2, "shape": "brute", "ability": "charge", "sprite_override": "res://assets/enemies/brute.png", "sprite_faces": "left", "sprite_scale": 1.15},
	"wraith": {"hp": 55, "speed": 125.0, "damage": 12, "radius": 12.0, "xp": 4, "color": Color("5fd0d0"), "from": 360.0, "until": 9999.0, "weight": 1.8, "shape": "wraith", "ability": "blink", "sprite_override": "res://assets/enemies/wraith.png", "sprite_scale": 1.6},
	# Stage 2: Emberfall Wastes (a little tougher, faster and earlier than their meadow cousins)
	"ember_slime": {"hp": 11, "speed": 70.0, "damage": 7, "radius": 11.0, "xp": 1, "color": Color("e0552f"), "from": 0.0, "until": 300.0, "weight": 3.0, "shape": "slime", "glow": true, "ability": "ember_split", "sprite_override": "res://assets/enemies/ember_slime.png", "sprite_faces": "left"},
	"imp": {"hp": 7, "speed": 125.0, "damage": 6, "radius": 8.0, "xp": 1, "color": Color("ff7a3d"), "from": 40.0, "until": 9999.0, "weight": 3.0, "shape": "bat", "ability": "fireball", "sprite_override": "res://assets/enemies/imp.png", "sprite_faces": "left", "sprite_scale": 1.4},
	"ash_knight": {"hp": 30, "speed": 80.0, "damage": 10, "radius": 13.0, "xp": 2, "color": Color("9a8f88"), "from": 100.0, "until": 9999.0, "weight": 2.5, "shape": "skeleton", "ability": "leap", "sprite_override": "res://assets/enemies/ash_knight.png", "sprite_faces": "left", "sprite_scale": 1.8},
	"magma_brute": {"hp": 100, "speed": 58.0, "damage": 18, "radius": 20.0, "xp": 5, "color": Color("b83a1e"), "from": 220.0, "until": 9999.0, "weight": 1.2, "shape": "brute", "glow": true, "ability": "lava_charge", "sprite_override": "res://assets/enemies/magma_brute.png", "sprite_faces": "left", "sprite_scale": 1.15},
	"flame_wraith": {"hp": 60, "speed": 132.0, "damage": 13, "radius": 12.0, "xp": 4, "color": Color("ffb347"), "from": 330.0, "until": 9999.0, "weight": 1.8, "shape": "wraith", "ability": "blink_burst", "sprite_override": "res://assets/enemies/flame_wraith.png", "sprite_scale": 1.6},
	# Stage 3: Frostveil Peaks ("frost" adds an icy sheen). Many of their attacks Chill you:
	# a short slow on your movement (dodging is never slowed).
	"frost_slime": {"hp": 13, "speed": 72.0, "damage": 8, "radius": 11.0, "xp": 1, "color": Color("7fd3f0"), "from": 0.0, "until": 300.0, "weight": 3.0, "shape": "slime", "frost": true, "ability": "frost_split", "sprite_override": "res://assets/enemies/frost_slime.png", "sprite_faces": "left"},
	"snow_wisp": {"hp": 8, "speed": 130.0, "damage": 7, "radius": 8.0, "xp": 1, "color": Color("dff6ff"), "from": 35.0, "until": 9999.0, "weight": 3.0, "shape": "bat", "frost": true, "ability": "frost_swoop", "sprite_override": "res://assets/enemies/snow_wisp.png", "sprite_faces": "left", "sprite_scale": 1.4},
	"rime_archer": {"hp": 34, "speed": 82.0, "damage": 11, "radius": 13.0, "xp": 2, "color": Color("a9c7d6"), "from": 90.0, "until": 9999.0, "weight": 2.5, "shape": "skeleton", "frost": true, "ability": "ice_shard", "sprite_override": "res://assets/enemies/rime_archer.png", "sprite_faces": "left", "sprite_scale": 1.8},
	"yeti": {"hp": 115, "speed": 60.0, "damage": 20, "radius": 21.0, "xp": 5, "color": Color("e8eef2"), "from": 200.0, "until": 9999.0, "weight": 1.2, "shape": "brute", "ability": "avalanche", "sprite_override": "res://assets/enemies/yeti.png", "sprite_faces": "left", "sprite_scale": 1.15},
	"ice_wraith": {"hp": 66, "speed": 138.0, "damage": 14, "radius": 12.0, "xp": 4, "color": Color("9fe8ff"), "from": 300.0, "until": 9999.0, "weight": 1.8, "shape": "wraith", "frost": true, "ability": "frost_step", "sprite_override": "res://assets/enemies/ice_wraith.png", "sprite_scale": 1.6},
}

# Chill (Frostveil): slows the player's walking by `amount` for `time` seconds. The strongest
# active chill applies; it never stacks past CHILL_MAX and never slows a dodge.
const CHILL_MAX := 0.55
var CHILL_COLOR := Color("8fe3ff")

# --- Enemy abilities ---------------------------------------------------------------------
# Each enemy type has one. "kind" picks the behavior; "cooldown" is seconds between uses
# (elites use theirs 30% more often); "range" is [min, max] distance to the player to start
# it; "damage" multiplies the enemy's contact damage. Every active ability is telegraphed:
# a wind-up pause (with a pulsing ring, a danger lane or a landing circle) before it lands.
# A stun cancels an ability in progress. Abilities only trigger near the player (on screen).
const ENEMY_SHOT_CAP := 140  # max hostile shots from regular enemies at once
var ENEMY_ABILITIES := {
	"split": {"kind": "split", "name": "Split", "desc": "Splits into 2 small slimes when killed.", "count": 2},
	"ember_split": {"kind": "split", "name": "Ember Split", "desc": "Splits into 2 small slimes when killed, and may leave burning ground.", "count": 2, "fire_chance": 0.35, "fire_radius": 30.0, "fire_time": 2.0},
	"swoop": {"kind": "dash", "name": "Swoop", "desc": "Dives at you in a fast swoop.", "cooldown": 4.0, "range": [70.0, 240.0], "windup": 0.35, "speed": 400.0, "time": 0.45, "color": Color("c9a6ff")},
	"throw": {"kind": "shoot", "name": "Bone Toss", "desc": "Throws bones from range.", "cooldown": 4.2, "range": [0.0, 380.0], "windup": 0.4, "speed": 230.0, "damage": 0.8, "color": Color("eee6cf")},
	"fireball": {"kind": "shoot", "name": "Fireball", "desc": "Hurls fireballs from range.", "cooldown": 3.4, "range": [0.0, 340.0], "windup": 0.3, "speed": 290.0, "damage": 0.75, "color": Color("ff8a3d")},
	"charge": {"kind": "dash", "name": "Charge", "desc": "Winds up, then charges in a straight line.", "cooldown": 5.0, "range": [60.0, 340.0], "windup": 0.8, "speed": 470.0, "time": 0.6, "lane": true, "color": Color("ff4a3a")},
	"lava_charge": {"kind": "dash", "name": "Molten Charge", "desc": "Charges in a straight line, leaving lava behind.", "cooldown": 5.5, "range": [60.0, 340.0], "windup": 0.8, "speed": 450.0, "time": 0.6, "lane": true, "lava_dps": 0.6, "lava_time": 2.2, "color": Color("ff7a2e")},
	"blink": {"kind": "blink", "name": "Phase Step", "desc": "Marks a spot near you, fades out and reappears there.", "cooldown": 9.0, "range": [200.0, 520.0], "windup": 0.7, "near": [150.0, 220.0], "mark": true, "color": Color("8ff0f0")},
	"blink_burst": {"kind": "blink", "name": "Flame Step", "desc": "Fades out, reappears near you and bursts into a ring of fireballs.", "cooldown": 6.5, "range": [200.0, 520.0], "windup": 0.45, "near": [110.0, 150.0], "burst": 8, "speed": 170.0, "damage": 0.6, "color": Color("ffb347")},
	"leap": {"kind": "leap", "name": "Leap Slam", "desc": "Leaps onto a marked spot where you stand and slams the ground.", "cooldown": 5.5, "range": [110.0, 320.0], "windup": 0.25, "time": 0.85, "radius": 46.0, "damage": 1.3, "color": Color("ff9a6a")},
	# Frostveil. "chill" = [slow amount, seconds] on hit; "frost_trail" leaves chilling ice.
	"frost_split": {"kind": "split", "name": "Frost Split", "desc": "Splits into 2 small slimes when killed, and may leave a patch of chilling ice.", "count": 2, "frost_chance": 0.35, "frost_radius": 34.0, "frost_time": 3.0, "frost_chill": 0.35},
	"frost_swoop": {"kind": "dash", "name": "Gust Dive", "desc": "Rides the wind in a fast diving swoop.", "cooldown": 3.6, "range": [70.0, 260.0], "windup": 0.35, "speed": 430.0, "time": 0.45, "color": Color("dff6ff")},
	"ice_shard": {"kind": "shoot", "name": "Ice Shard", "desc": "Fires ice shards that Chill you.", "cooldown": 3.8, "range": [0.0, 400.0], "windup": 0.4, "speed": 300.0, "damage": 0.7, "chill": [0.3, 1.5], "color": Color("8fe3ff")},
	"avalanche": {"kind": "dash", "name": "Avalanche Charge", "desc": "Charges in a straight line, leaving a trail of chilling ice.", "cooldown": 5.5, "range": [60.0, 340.0], "windup": 0.8, "speed": 460.0, "time": 0.6, "lane": true, "frost_trail": 0.4, "trail_time": 3.0, "color": Color("bfefff")},
	"frost_step": {"kind": "blink", "name": "Frost Step", "desc": "Fades out, reappears near you and bursts into a ring of chilling shards.", "cooldown": 6.5, "range": [200.0, 520.0], "windup": 0.45, "near": [110.0, 150.0], "burst": 10, "speed": 175.0, "damage": 0.55, "chill": [0.25, 1.2], "color": Color("9fe8ff")},
}

# --- Bosses (one per stage, spawns at RUN_LENGTH) --------------------------------------
# "attacks" = the moves it cycles through (never the same twice in a row). "look" = drawing.
const MAX_BOSS_RADIUS := 52.0  # hit queries are padded by this so big bodies are never missed
# Unique enemies (enemy class "unique"): named, hand-built mini bosses that events and, later, camps and vaults place.
# Health is `hp_mult` x a 30 HP base x the run's modified-enemy health curve (like a champion). unique.gd runs the attacks.
var UNIQUES := {
	"sugah": {
		"name": "Sugah, the Impaler", "look": "impaler",
		"speed": 78.0, "damage": 22, "bullet_damage": 12, "radius": 34.0, "color": Color("e8456f"), "xp": 60,
		"enrage_at": 0.5,               # fraction of HP where phase 2 starts
		"attack_interval": [2.6, 1.7],  # seconds between attacks: [phase 1, phase 2]
		"attacks": ["lunge", "volley", "stakes"],
	},
}

var BOSSES := {
	"gloomwarden": {
		"name": "The Gloomwarden", "look": "gloom",
		"sprite": "res://assets/bosses/gloomwarden.png", "sprite_h": 2.9,  # hand-made art (Test Lab skin only)
		"hp": 12000.0, "speed": 72.0, "damage": 25, "bullet_damage": 14, "radius": 46.0, "color": Color("4b2a6e"),
		"enrage_at": 0.5,               # fraction of HP where phase 2 starts
		"attack_interval": [3.2, 2.2],  # seconds between attacks: [phase 1, phase 2]
		"spawn_rate_mult": 0.4,         # normal spawns slow down during the fight
		"attacks": ["burst", "dash", "summon"],
	},
	"ember_tyrant": {
		"name": "The Ember Tyrant", "look": "tyrant",
		"hp": 16000.0, "speed": 66.0, "damage": 30, "bullet_damage": 16, "radius": 52.0, "color": Color("6b2414"),
		"enrage_at": 0.5,
		"attack_interval": [3.0, 2.0],
		"spawn_rate_mult": 0.45,
		"attacks": ["spiral", "meteors", "lava_dash", "summon"],
		"meteor_damage": 24,  # each meteor impact
		"lava_dps": 16,       # standing in its lava trail
	},
	"rime_sovereign": {
		"name": "The Rime Sovereign", "look": "rime",
		"sprite": "res://assets/bosses/rime_sovereign.png", "sprite_h": 2.9,  # hand-made art (Test Lab skin only)
		"hp": 21000.0, "speed": 70.0, "damage": 32, "bullet_damage": 17, "radius": 50.0, "color": Color("4f93bd"),
		"enrage_at": 0.5,
		"attack_interval": [2.9, 1.9],
		"spawn_rate_mult": 0.45,
		"attacks": ["shard_fan", "icicles", "frost_dash", "spiral", "summon"],
		"bullet_color": Color("9fe8ff"),
		"shot_chill": [0.3, 1.2],  # every shot it fires Chills on hit
		"icicle_damage": 26,       # each icicle strike
		"frost_chill": 0.45,       # standing on the ice its charge leaves behind
	},
}

# --- Stages ----------------------------------------------------------------------------------
# Each stage sets its enemies, boss, look and difficulty. Enemy HP at time t is
# hp_mult x the run's health curve (scripts/run/hp_curve.gd). "unlock" = the stage whose boss must be beaten first.
const STAGE_ORDER := ["meadow", "emberfall", "frostveil"]
var STAGES := {
	"meadow": {
		"name": "Moonlit Meadow", "number": 1, "unlock": "",
		"desc": "Grassland under a pale moon. The Gloomwarden waits at 10:00.",
		"boss": "gloomwarden", "enemies": ["slime", "bat", "skeleton", "brute", "wraith"],
		# Balance pass (tests/balance_sim): weaker, more numerous enemies whose hits double
		# every 4 minutes, plus a health surge from 4:30, so flat armor and regen from gear pay
		# off and a fresh save rarely sees 6:00 (about 1 in 4), while a full R set with ~25 toys
		# clears about two runs in three.
		"hp_mult": 1.0, "density": 1.0, "spawn_mult": 1.0, "damage_mult": 0.72,  # spawn_mult was 1.35 (3 Dec 2026: late game too crowded)
		"damage_growth": 240.0,
		"elite_interval": 60.0, "swarm_interval": 45.0,
		"reward_mult": 1.0, "victory_tokens": {"gold_sigil": 1, "gold_key": 1, "gold_ingot": 1},
		"ground": Color("17211d"), "grid": Color(1, 1, 1, 0.035), "decor": "meadow", "accent": Color("8fb3d9"),
	},
	"emberfall": {
		"name": "Emberfall Wastes", "number": 2, "unlock": "meadow",
		"desc": "Scorched ground and falling ash. Tougher, faster foes; the Ember Tyrant rules here.",
		"boss": "ember_tyrant", "enemies": ["ember_slime", "imp", "ash_knight", "magma_brute", "flame_wraith"],
		"hp_mult": 1.15, "density": 1.0, "spawn_mult": 1.1, "damage_mult": 1.1,
		"elite_interval": 50.0, "swarm_interval": 40.0,
		"reward_mult": 1.35, "victory_tokens": {"gold_sigil": 2, "gold_key": 2, "gold_ingot": 1},
		"ground": Color("1f1513"), "grid": Color(1.0, 0.55, 0.35, 0.04), "decor": "ember", "accent": Color("ff7a3d"),
	},
	"frostveil": {
		"name": "Frostveil Peaks", "number": 3, "unlock": "emberfall",
		"desc": "Frozen heights in a ceaseless snowfall. Ice and shards Chill your steps; the Rime Sovereign holds the summit.",
		"boss": "rime_sovereign", "enemies": ["frost_slime", "snow_wisp", "rime_archer", "yeti", "ice_wraith"],
		"hp_mult": 1.3, "density": 1.0, "spawn_mult": 1.2, "damage_mult": 1.2,
		"elite_interval": 45.0, "swarm_interval": 36.0,
		"reward_mult": 1.7, "victory_tokens": {"gold_sigil": 3, "gold_key": 3, "gold_ingot": 1},
		"ground": Color("141c24"), "grid": Color(0.7, 0.9, 1.0, 0.045), "decor": "frost", "accent": Color("8fe3ff"),
	},
}


## Melee weapons only fit the melee slot (the third weapon slot).
func is_melee(weapon_id: String) -> bool:
	return bool(WEAPONS.get(weapon_id, {}).get("melee", false))


## Weapons that fire projectiles: the only ones Ring affixes and Ring uniques affect.
func is_projectile(weapon_id: String) -> bool:
	return bool(WEAPONS.get(weapon_id, {}).get("projectile", false))


## Weapon paths prototype (GAME_MODES "weapon_paths", Test Lab): set by World for the length of a run.
const PathTraits = preload("res://scripts/run/weapons/path_traits.gd")
var paths_on := false
var paths_owner := 0  # the run that set it: an older run is freed after the next one starts


## The three trait options of a weapon's trait tier (0 = the first).
func tier_choices(weapon_id: String, tier: int) -> Array:
	if not paths_on or not PathTraits.TIERS.has(weapon_id):
		return WEAPONS[weapon_id]["traits"][tier]
	return PathTraits.TIERS[weapon_id][tier].map(func(t): return find_trait(weapon_id, t) if t is String else t)


func trait_tiers(weapon_id: String) -> int:
	return WEAPONS[weapon_id]["traits"].size()


func find_trait(weapon_id: String, trait_id: String) -> Dictionary:
	for tier in WEAPONS[weapon_id]["traits"]:
		for t in tier:
			if t["id"] == trait_id:
				return t
	for tier in PathTraits.TIERS.get(weapon_id, []):
		for t in tier:
			if t is Dictionary and t["id"] == trait_id:
				return t
	return {}


## Stat step applied when reaching a level (2..WEAPON_MAX_LEVEL).
func step_for_level(weapon_id: String, level: int) -> Dictionary:
	var steps: Array = WEAPON_LEVELS[weapon_id]["steps"]
	return steps[clampi(level - 2, 0, steps.size() - 1)]


## The stats a trait pick of tier `tier` (0 = the first) grants its weapon.
func tier_package(weapon_id: String, tier: int) -> Dictionary:
	var pk: Array = WEAPON_LEVELS[weapon_id]["packages"]
	return pk[tier] if tier >= 0 and tier < pk.size() else {}


## Full stats of a weapon at a level, plus the packages of the first `tiers` trait tiers taken
## (traits themselves not included).
func weapon_stats(weapon_id: String, level: int, tiers: int = 0) -> Dictionary:
	var stats: Dictionary = WEAPONS[weapon_id]["base"].duplicate()
	var steps: Array = WEAPON_LEVELS[weapon_id]["steps"]
	for lv in range(2, mini(level, WEAPON_MAX_LEVEL) + 1):
		_apply_step(stats, steps[lv - 2])
	var pk: Array = WEAPON_LEVELS[weapon_id]["packages"]
	for t in mini(tiers, pk.size()):
		_apply_step(stats, pk[t])
	return stats


func _apply_step(stats: Dictionary, step: Dictionary) -> void:
	for key in step:
		if key == "interval":
			stats[key] = float(stats[key]) * float(step[key])
		else:
			stats[key] = stats.get(key, 0) + step[key]


func describe_step(weapon_id: String, step: Dictionary) -> String:
	var unit: String = WEAPONS[weapon_id]["unit"]
	var parts: PackedStringArray = []
	for key in step:
		var v = step[key]
		match key:
			"count":
				parts.append(Loc.t("+%d %s%s") % [v, unit, Loc.s(v)])
			"damage":
				parts.append(Loc.t("+%d damage") % roundi(v))
			"pierce":
				parts.append(Loc.t("+%d pierce") % v)
			"interval":
				parts.append(Loc.t("+%d%% attack speed") % roundi((1.0 / v - 1.0) * 100.0))
			"radius":
				parts.append(Loc.t("+%d radius") % roundi(v))
			"speed":
				parts.append(Loc.t("Faster %ss") % unit)
			"length":
				parts.append(Loc.t("+%d range") % roundi(v))
			"width":
				parts.append(Loc.t("Wider %ss") % unit)
			"duration":
				parts.append(Loc.t("+%.1fs duration") % v)
			"stun":
				parts.append(Loc.t("+%.1fs stun") % v)
	return Loc.t(", ").join(parts)  # "，" in Chinese


## Attack speed: a weapon attacks every base_interval / (1 + attack speed) seconds, but never
## faster than MIN_INTERVAL of its base (about +186% attack speed). Returns that multiplier.
const MIN_INTERVAL := 0.35
func attack_interval(attack_speed: float) -> float:
	return maxf(MIN_INTERVAL, 1.0 / maxf(0.01, 1.0 + attack_speed))


## Every player stat from a hero's base numbers and the summed mods `m` (shared by the run and the
## character sheet on Start Run). Includes "max_hp".
func derive_stats(hero: Dictionary, m: Dictionary, rank_bonus: float) -> Dictionary:
	var max_hp: float = (float(hero["hp"]) + float(m.get("max_hp_flat", 0.0))) * (1.0 + float(m.get("max_hp_pct", 0.0)) + rank_bonus)
	var stats := {
		"max_hp": max_hp,
		"speed": (float(hero["speed"]) + float(m.get("speed_flat", 0.0))) * (1.0 + float(m.get("speed_pct", 0.0))),
		"might": 1.0 + float(m.get("might_pct", 0.0)) + rank_bonus,
		"flat_damage": float(m.get("flat_damage", 0.0)),
		"crit_chance": clampf(GameData.BASE_CRIT_CHANCE + float(m.get("crit_chance", 0.0)), 0.0, 1.0),
		"crit_damage": GameData.BASE_CRIT_DAMAGE + float(m.get("crit_damage", 0.0)),
		"proj_speed": maxf(0.3, 1.0 + float(m.get("proj_speed_pct", 0.0))),
		"attack_speed": float(m.get("attack_speed", 0.0)),  # bonus, e.g. 0.25 = +25%
		"interval": GameData.attack_interval(float(m.get("attack_speed", 0.0))),  # x each weapon's interval
		"area": maxf(0.3, 1.0 + float(m.get("area_pct", 0.0))),
		"area_damage": maxf(0.1, 1.0 + float(m.get("area_damage_pct", 0.0))),  # x explosions, shockwaves, zones, bursts
		"magnet": (PLAYER_BASE_MAGNET + float(m.get("magnet_flat", 0.0))) * (1.0 + float(m.get("magnet_pct", 0.0))),
		"xp": 1.0 + float(m.get("xp_pct", 0.0)),
		"crystal": 1.0 + float(m.get("crystal_pct", 0.0)),
		"regen": float(m.get("regen", 0.0)),                    # flat HP a second (hero perks)
		"regen_pct": maxf(0.0, float(m.get("regen_pct", 0.0))),  # share of max HP a second (Wellspring, Lifewell)
		"heal_mult": maxf(0.1, 1.0 + float(m.get("heal_pct", 0.0))),  # x every heal (Remedy, Soothing)
		"armor": float(m.get("armor", 0.0)),
		"amount": int(m.get("amount", 0.0)),
		"kill_blast": clampf(float(m.get("kill_blast", 0.0)), 0.0, 1.0),
		"dodge_cd": maxf(GameData.EQUIP_DODGE_MIN, GameData.DODGE_COOLDOWN * (1.0 + float(m.get("dodge_cd_pct", 0.0)))),
		"dodge_dist": GameData.DODGE_DISTANCE * maxf(0.3, 1.0 + float(m.get("dodge_dist_pct", 0.0))),
		"damage_reduction": clampf(float(m.get("damage_reduction", 0.0)), 0.0, GameData.DAMAGE_REDUCTION_CAP),
		"block_chance": clampf(float(m.get("block_chance", 0.0)), 0.0, GameData.BLOCK_CHANCE_CAP),
		"status_dur": maxf(0.0, 1.0 + float(m.get("stun_pct", 0.0))),    # x how long every timed status you cause lasts (Status Duration)
		"powerup": maxf(0.1, 1.0 + float(m.get("powerup_pct", 0.0))),     # x timed power-up duration
		# Ring stats: only weapons that fire projectiles use these (Weapon.is_projectile)
		"proj_pierce": int(m.get("proj_pierce", 0.0)),
		"proj_amount": int(m.get("proj_amount", 0.0)),
		"chain_chance": clampf(float(m.get("chain_chance", 0.0)), 0.0, 1.0),
		"fork_chance": clampf(float(m.get("fork_chance", 0.0)), 0.0, 1.0),
		"proj_dot_damage": maxf(0.0, 1.0 + float(m.get("proj_dot_damage_pct", 0.0))),
		"proj_dot_duration": maxf(0.1, 1.0 + float(m.get("proj_dot_duration_pct", 0.0))),
		"dot_chance": maxf(0.0, float(m.get("dot_chance", 0.0))),          # added to each trait's chance
		"dot_damage": maxf(0.0, 1.0 + float(m.get("dot_damage_pct", 0.0))),  # burn / poison / bleed damage
		"burn_spread": clampf(float(m.get("burn_spread", 0.0)), 0.0, 1.0),  # Ember Brazier
		"poison_cloud": float(m.get("poison_cloud", 0.0)) > 0.0,            # Plague Censer
		"bleed_burst": float(m.get("bleed_burst", 0.0)) > 0.0,              # Crimson Chalice
	}
	for uid in GameData.EQUIPMENT_UNIQUES:  # unique effects from equipment: on/off
		var key: String = GameData.EQUIPMENT_UNIQUES[uid]["mod"]
		stats[key] = float(m.get(key, 0.0)) > 0.0
	# Per kind: the shared bonus (Virulence, Agony) plus that kind's own (its relics).
	for kind in GameData.DOT_KINDS:
		stats[kind + "_chance"] = stats["dot_chance"] + maxf(0.0, float(m.get(kind + "_chance", 0.0)))
		stats[kind + "_damage"] = maxf(0.0, stats["dot_damage"] + float(m.get(kind + "_damage_pct", 0.0)))
	return stats


func add_mods(into: Dictionary, mods: Dictionary, mult: float = 1.0) -> void:
	for k in mods:
		into[k] = float(into.get(k, 0.0)) + float(mods[k]) * mult


func describe_mods(mods: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in mods:
		var v := float(mods[k])
		if is_zero_approx(v):
			continue
		var info: Array = MOD_LABELS.get(k, [k, false])
		var prefix := "+" if v > 0.0 else ""
		if info.size() > 2 and info[2]:  # an on/off effect: just say what it does
			parts.append(info[0])
		elif info[1]:
			parts.append("%s%s%% %s" % [prefix, _num(snappedf(v * 100.0, 0.1)), info[0]])
		else:
			parts.append("%s%s %s" % [prefix, _num(v), info[0]])
	return Loc.t(", ").join(parts)  # "，" in Chinese


func _num(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(roundi(v))
	if is_equal_approx(v * 10.0, roundf(v * 10.0)):
		return "%.1f" % v
	return "%.2f" % v
