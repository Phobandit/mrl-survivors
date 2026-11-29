extends Node
## Persistent meta-progression: crystals, gacha collection, pity and run history.
## Saved to user://save.json.

signal changed

const SAVE_PATH := "user://save.json"
const STARTER_HERO := "vixen"

var crystals := 0
var heroes: Dictionary = {}  # hero id -> copies owned
var relics: Dictionary = {}  # relic id -> copies owned
var selected_hero := STARTER_HERO
var tokens: Dictionary = {}  # higher banner currencies: currency id -> amount (crystals separate)
var starlight: Dictionary = {"hero": 0, "relic": 0}  # Starlight meter per category, 0..STARLIGHT_MAX
var total_pulls := 0
var runs := 0
var best_time := 0.0
var best_kills := 0
var volume := 0.8  # master volume 0..1. A setting, not progress: kept across save resets
var hero_stats: Dictionary = {}  # hero id -> lifetime records (see HERO_RECORD_KEYS)
var selected_stage := "meadow"
var stages_cleared: Dictionary = {}  # stage id -> victories there
var base_levels: Dictionary = {}  # Haven building id -> level (1..BASE_MAX_LEVEL); missing = 1
# Workshop: crystals waiting in the hopper, plus lifetime totals of what it has converted.
var workshop: Dictionary = {"hopper": 0, "converted": 0, "made": 0}
var consumables: Dictionary = {}  # consumable id -> crafted stock
var packing: Dictionary = {}      # consumable id -> how many to take on the next run (see packed_count)
var equipment: Dictionary = {}    # hero id -> {slot id: item id}; empty slots are left out
var items: Dictionary = {}        # owned equipment: item id -> level (1..EQUIP_MAX_LEVEL)
var last_workshop: Dictionary = {}  # what the hopper did when the last run ended (not saved)

## A building was upgraded. Hook for future building effects (see building_effect()).
signal building_upgraded(id: String, level: int)

const HERO_RECORD_KEYS := ["runs", "wins", "play_time", "kills", "best_kills", "elite_kills", "boss_kills", "best_level", "best_time", "crystals"]
# Lifetime records per weapon, from every run that carried it. "traits" maps trait id -> times picked.
var weapon_stats: Dictionary = {}
const WEAPON_RECORD_KEYS := ["runs", "wins", "play_time", "damage", "kills", "elite_kills", "boss_kills", "best_hit",
	"best_run_kills", "best_run_damage", "maxed"]


func _ready() -> void:
	# A test that was killed mid-run leaves its backup behind: put the real save back first.
	if FileAccess.file_exists(TEST_BACKUP_PATH):
		_restore_test_backup()
	_migrate_old_save()
	load_game()


# Godot names the user:// folder after the project, so each rename moved it: "ClaudeTest",
# then "MRL Survivors", now "MRL-Survivors". Copy the newest old save over once.
const OLD_USER_DIR_NAMES := ["MRL Survivors", "ClaudeTest"]  # newest first


func _migrate_old_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		return
	for dir_name in OLD_USER_DIR_NAMES:
		var old_save: String = OS.get_user_data_dir().get_base_dir().path_join(dir_name).path_join("save.json")
		if FileAccess.file_exists(old_save):
			DirAccess.copy_absolute(old_save, ProjectSettings.globalize_path(SAVE_PATH))
			return


# --- Test sandbox: tests call these so they can never destroy real progress -------------
# The backup lives on disk (not in memory), so even if a test process is killed, the next
# launch of the game or any test restores it in _ready() above.
const TEST_BACKUP_PATH := "user://save.test_backup.json"


func begin_test_sandbox() -> void:
	if not FileAccess.file_exists(TEST_BACKUP_PATH) and FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(TEST_BACKUP_PATH))


func end_test_sandbox() -> void:
	if FileAccess.file_exists(TEST_BACKUP_PATH):
		_restore_test_backup()


func _restore_test_backup() -> void:
	var backup := ProjectSettings.globalize_path(TEST_BACKUP_PATH)
	DirAccess.copy_absolute(backup, ProjectSettings.globalize_path(SAVE_PATH))
	DirAccess.remove_absolute(backup)


func reset() -> void:
	crystals = GameData.STARTING_CRYSTALS
	heroes = {STARTER_HERO: 1}
	relics = {}
	selected_hero = STARTER_HERO
	tokens = GameData.STARTER_TOKENS.duplicate()
	starlight = {"hero": 0, "relic": 0}
	total_pulls = 0
	runs = 0
	best_time = 0.0
	best_kills = 0
	hero_stats = {}
	weapon_stats = {}
	selected_stage = "meadow"
	stages_cleared = {}
	base_levels = {}
	workshop = {"hopper": 0, "converted": 0, "made": 0}
	consumables = {}
	packing = {}
	equipment = {}
	items = {}
	_grant_test_items()
	last_workshop = {}
	save_game()
	changed.emit()


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		reset()
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f else null
	if not data is Dictionary:
		reset()
		return
	crystals = int(data.get("crystals", 0))
	heroes = _clean_collection(data.get("heroes", {}), GameData.HEROES, GameData.max_copies("hero"))
	var raw_relics = data.get("relics", {})
	if raw_relics is Dictionary and raw_relics.has("phoenix"):  # Phoenix Feather became Ember Heart
		raw_relics["ember_heart"] = int(raw_relics.get("ember_heart", 0)) + int(raw_relics["phoenix"])
		raw_relics.erase("phoenix")
	relics = _clean_collection(raw_relics, GameData.RELICS, GameData.max_copies("relic"))
	selected_hero = str(data.get("selected_hero", STARTER_HERO))
	# Banner currencies. Saves from before banners existed get the starter amounts once.
	tokens = {}
	var raw_tokens = data.get("tokens", null)
	if raw_tokens is Dictionary:
		for id in raw_tokens:
			if GameData.CURRENCIES.has(id) and id != "crystals":
				tokens[id] = maxi(0, int(raw_tokens[id]))
	else:
		tokens = GameData.STARTER_TOKENS.duplicate()
	starlight = {"hero": 0, "relic": 0}
	var raw_star = data.get("starlight", null)
	if raw_star is Dictionary:
		for kind in starlight:
			starlight[kind] = clampi(int(raw_star.get(kind, 0)), 0, GameData.STARLIGHT_MAX)
	else:
		# Saves from the old pity system: progress toward each pity carries over into the meter
		# (as a share of that banner's old guarantee), capped just short of full.
		var old_hard := {"hero_common": 60, "hero_rare": 25, "hero_legend": 6, "relic_common": 60, "relic_rare": 25, "relic_legend": 6}
		var raw_pity = data.get("pity", 0)
		if not raw_pity is Dictionary:
			raw_pity = {"hero_common": raw_pity}
		for bid in raw_pity:
			if old_hard.has(bid):
				var kind: String = GameData.BANNERS[bid]["pool"]
				starlight[kind] += roundi(float(raw_pity[bid]) / old_hard[bid] * GameData.STARLIGHT_MAX)
		for kind in starlight:
			starlight[kind] = clampi(starlight[kind], 0, GameData.STARLIGHT_MAX - 1)
	total_pulls = int(data.get("total_pulls", 0))
	runs = int(data.get("runs", 0))
	best_time = float(data.get("best_time", 0.0))
	best_kills = int(data.get("best_kills", 0))
	# Older saves stored an on/off "sound_on" flag instead of a volume.
	var default_volume := 0.8 if bool(data.get("sound_on", true)) else 0.0
	volume = clampf(float(data.get("volume", default_volume)), 0.0, 1.0)
	hero_stats = {}
	var raw_stats = data.get("hero_stats", {})
	if raw_stats is Dictionary:
		for id in raw_stats:
			if GameData.HEROES.has(id) and raw_stats[id] is Dictionary:
				hero_stats[id] = raw_stats[id]
	weapon_stats = {}
	var raw_wstats = data.get("weapon_stats", {})
	if raw_wstats is Dictionary:
		for id in raw_wstats:
			if GameData.WEAPONS.has(id) and raw_wstats[id] is Dictionary:
				weapon_stats[id] = raw_wstats[id]
	stages_cleared = {}
	var raw_cleared = data.get("stages_cleared", null)
	if raw_cleared is Dictionary:
		for sid in raw_cleared:
			if GameData.STAGES.has(sid):
				stages_cleared[sid] = int(raw_cleared[sid])
	elif best_time >= GameData.RUN_LENGTH:
		# Saves from before stages existed: reaching the boss counts as clearing Stage 1.
		stages_cleared["meadow"] = 1
	base_levels = {}
	var raw_base = data.get("base_levels", null)
	if raw_base is Dictionary:
		for bid in raw_base:
			var id: String = "parlor" if bid == "observatory" else str(bid)  # renamed building
			if GameData.BASE_BUILDINGS.has(id):
				base_levels[id] = clampi(int(raw_base[bid]), 1, GameData.BASE_MAX_LEVEL)
	workshop = {"hopper": 0, "converted": 0, "made": 0}
	var raw_ws = data.get("workshop", null)
	if raw_ws is Dictionary:
		for k in workshop:
			workshop[k] = maxi(0, int(raw_ws.get(k, 0)))
	consumables = _clean_counts(data.get("consumables", {}))
	packing = _clean_counts(data.get("packing", {}))
	items = _clean_items(data.get("items", {}))
	_grant_test_items()
	equipment = _clean_equipment(data.get("equipment", {}))
	last_workshop = {}
	selected_stage = str(data.get("selected_stage", "meadow"))
	if not GameData.STAGES.has(selected_stage) or not is_stage_unlocked(selected_stage):
		selected_stage = "meadow"
	if heroes.is_empty():
		heroes[STARTER_HERO] = 1
	if not heroes.has(selected_hero):
		selected_hero = heroes.keys()[0]


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Could not write save file: %s" % SAVE_PATH)
		return
	f.store_string(JSON.stringify({
		"crystals": crystals,
		"heroes": heroes,
		"relics": relics,
		"selected_hero": selected_hero,
		"tokens": tokens,
		"starlight": starlight,
		"total_pulls": total_pulls,
		"runs": runs,
		"best_time": best_time,
		"best_kills": best_kills,
		"volume": volume,
		"hero_stats": hero_stats,
		"weapon_stats": weapon_stats,
		"selected_stage": selected_stage,
		"stages_cleared": stages_cleared,
		"base_levels": base_levels,
		"workshop": workshop,
		"consumables": consumables,
		"packing": packing,
		"equipment": equipment,
		"items": items,
	}, "\t"))


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	save_game()
	Sfx.apply_volume()


func _clean_collection(raw, defs: Dictionary, max_copies: int) -> Dictionary:
	# JSON numbers load as floats and ids may be stale; keep only known ids as ints.
	var out := {}
	if raw is Dictionary:
		for id in raw:
			if defs.has(id):
				out[id] = clampi(int(raw[id]), 1, max_copies)
	return out


## Consumable counts from the save: known ids only, whole and never negative.
func _clean_counts(raw) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for id in raw:
			if GameData.CONSUMABLES.has(id) and int(raw[id]) > 0:
				out[id] = int(raw[id])
	return out


# --- Stages ----------------------------------------------------------------------------------

func is_stage_unlocked(stage_id: String) -> bool:
	var need: String = GameData.STAGES[stage_id]["unlock"]
	return need == "" or int(stages_cleared.get(need, 0)) > 0


func select_stage(stage_id: String) -> void:
	if GameData.STAGES.has(stage_id) and is_stage_unlocked(stage_id):
		selected_stage = stage_id
		save_game()
		changed.emit()


# --- Haven buildings ---------------------------------------------------------------------

func building_level(id: String) -> int:
	return clampi(int(base_levels.get(id, 1)), 1, GameData.BASE_MAX_LEVEL)


## Sets a Haven building's level (clamped), free of charge. Used by the debug menu to preview
## levels; real upgrades go through upgrade_building().
func set_building_level(id: String, level: int) -> void:
	if not GameData.BASE_BUILDINGS.has(id):
		return
	base_levels[id] = clampi(level, 1, GameData.BASE_MAX_LEVEL)
	save_game()
	changed.emit()


## Materials needed to take a building to its next level, or -1 when it is fully upgraded.
func upgrade_cost(id: String) -> int:
	var lv := building_level(id)
	var costs: Array = GameData.BASE_BUILDINGS[id].get("upgrade_cost", GameData.BASE_UPGRADE_COST)
	if lv >= GameData.BASE_MAX_LEVEL or lv - 1 >= costs.size():
		return -1
	return int(costs[lv - 1])


func can_upgrade_building(id: String) -> bool:
	var cost := upgrade_cost(id)
	return cost >= 0 and currency(GameData.MATERIALS) >= cost


## Pays Materials and raises the building one level (saved at once). False if not possible.
func upgrade_building(id: String) -> bool:
	if not GameData.BASE_BUILDINGS.has(id) or not can_upgrade_building(id):
		return false
	add_currency(GameData.MATERIALS, -upgrade_cost(id))
	base_levels[id] = building_level(id) + 1
	save_game()
	building_upgraded.emit(id, building_level(id))
	changed.emit()
	return true


## Hook for what a building's level does. Only the Workshop has effects so far (its hopper
## rates, read straight from the WORKSHOP_* tables); give other buildings an entry here, or
## connect to building_upgraded, when their levels start to matter.
func building_effect(id: String) -> Dictionary:
	var lv := building_level(id)
	match id:
		"workshop":
			return {"throughput": int(GameData.WORKSHOP_THROUGHPUT[lv - 1]), "ratio": int(GameData.WORKSHOP_RATIO[lv - 1])}
	return {}


# --- Workshop: hopper ----------------------------------------------------------------------

func hopper() -> int:
	return int(workshop.get("hopper", 0))


## Moves crystals from the wallet into the hopper (as many as you have, up to amount).
func hopper_deposit(amount: int) -> int:
	var n := clampi(amount, 0, crystals)
	crystals -= n
	workshop["hopper"] = hopper() + n
	save_game()
	changed.emit()
	return n


## Takes every crystal back out of the hopper.
func hopper_withdraw() -> int:
	var n := hopper()
	crystals += n
	workshop["hopper"] = 0
	save_game()
	changed.emit()
	return n


## What one run's conversion would do with `amount` crystals at a Workshop level:
## {"crystals": spent, "materials": made}. Only whole Materials; the rest stays in the hopper.
func workshop_conversion(amount: int, level: int) -> Dictionary:
	var lv := clampi(level, 1, GameData.BASE_MAX_LEVEL)
	var ratio: int = GameData.WORKSHOP_RATIO[lv - 1]
	var cap: int = GameData.WORKSHOP_THROUGHPUT[lv - 1]
	@warning_ignore("integer_division")
	var made := mini(amount, cap) / ratio
	return {"crystals": made * ratio, "materials": made}


## Runs until the hopper can't make another Material at the current Workshop level.
func hopper_runs_left() -> int:
	var lv := building_level("workshop")
	var left := hopper()
	var n := 0
	var c := workshop_conversion(left, lv)
	while int(c["materials"]) > 0:
		left -= int(c["crystals"])
		n += 1
		c = workshop_conversion(left, lv)
	return n


## Called when a run ends: converts hopper crystals into Materials. Result kept in last_workshop.
func process_workshop() -> Dictionary:
	var c := workshop_conversion(hopper(), building_level("workshop"))
	workshop["hopper"] = hopper() - int(c["crystals"])
	workshop["converted"] = int(workshop.get("converted", 0)) + int(c["crystals"])
	workshop["made"] = int(workshop.get("made", 0)) + int(c["materials"])
	add_currency(GameData.MATERIALS, int(c["materials"]))
	last_workshop = {"materials": int(c["materials"]), "crystals": int(c["crystals"]), "hopper": hopper()}
	return last_workshop


# --- Workshop: consumables -------------------------------------------------------------------

func consumable_count(id: String) -> int:
	return int(consumables.get(id, 0))


func is_consumable_unlocked(id: String) -> bool:
	return building_level("workshop") >= int(GameData.CONSUMABLES[id]["unlock"])


func can_craft(id: String) -> bool:
	if not GameData.CONSUMABLES.has(id) or not is_consumable_unlocked(id):
		return false
	var cost: Dictionary = GameData.CONSUMABLES[id]["cost"]
	for cur in cost:
		if currency(cur) < int(cost[cur]):
			return false
	return true


func craft(id: String) -> bool:
	if not can_craft(id):
		return false
	var cost: Dictionary = GameData.CONSUMABLES[id]["cost"]
	for cur in cost:
		add_currency(cur, -int(cost[cur]))
	consumables[id] = consumable_count(id) + 1
	save_game()
	changed.emit()
	return true


## How many of a consumable the next run takes: the chosen amount, limited by stock and the
## carry limit. Packing doesn't remove anything from stock: a consumable is only spent from
## stock when it is used in a run (spend_consumable), so unused ones are never lost.
func packed_count(id: String) -> int:
	return clampi(int(packing.get(id, 0)), 0, mini(consumable_count(id), GameData.CONSUMABLE_CARRY_LIMIT))


func set_packing(id: String, n: int) -> void:
	if not GameData.CONSUMABLES.has(id):
		return
	packing[id] = clampi(n, 0, GameData.CONSUMABLE_CARRY_LIMIT)
	save_game()
	changed.emit()


## Uses one consumable from stock during a run (saved at once). False if there is none.
func spend_consumable(id: String) -> bool:
	if consumable_count(id) <= 0:
		return false
	consumables[id] = consumable_count(id) - 1
	if consumables[id] <= 0:
		consumables.erase(id)  # the save keeps only items you have (as load_game does)
	save_game()
	return true


# --- Currencies ----------------------------------------------------------------

func currency(id: String) -> int:
	return crystals if id == "crystals" else int(tokens.get(id, 0))


func add_currency(id: String, amount: int) -> void:
	if id == "crystals":
		crystals += amount
	else:
		tokens[id] = currency(id) + amount


# --- Gacha (per banner) --------------------------------------------------------------

func pull_cost(banner_id: String, count: int) -> int:
	var b: Dictionary = GameData.BANNERS[banner_id]
	return int(b["cost"]) if count == 1 else int(b["cost10"])


func can_pull(banner_id: String, count: int) -> bool:
	return currency(GameData.BANNERS[banner_id]["currency"]) >= pull_cost(banner_id, count)


## Performs 1 or 10 summons on a banner. Returns result dictionaries, or [] if unaffordable.
## Each result carries "fill": how much it added to its category's Starlight meter.
func pull(banner_id: String, count: int) -> Array:
	if not can_pull(banner_id, count):
		return []
	var b: Dictionary = GameData.BANNERS[banner_id]
	add_currency(b["currency"], -pull_cost(banner_id, count))
	var results: Array = []
	var best := 0
	for i in count:
		var rarity := _roll_rarity(banner_id)
		# A ten-pull always contains at least the banner's guaranteed rarity.
		if count >= 10 and i == count - 1 and best < int(b["guarantee10"]):
			rarity = maxi(rarity, int(b["guarantee10"]))
		best = maxi(best, rarity)
		var pool: Array = []
		var defs: Dictionary = GameData.HEROES if b["pool"] == "hero" else GameData.RELICS
		for id in defs:
			if defs[id]["rarity"] == rarity:
				pool.append(id)
		results.append(_grant(pool.pick_random(), b["pool"], true))
	save_game()
	changed.emit()
	return results


func _roll_rarity(banner_id: String) -> int:
	var rates: Array = GameData.BANNERS[banner_id]["rates"]
	total_pulls += 1
	var roll := randf()
	if roll < float(rates[2]):
		return 2
	if roll < float(rates[2]) + float(rates[1]):
		return 1
	return 0


## Adds one copy of an item (or refunds crystals if it is maxed). A copy of an already-maxed
## item fills its category's Starlight meter when fills_meter is true.
func _grant(id: String, kind: String, fills_meter: bool) -> Dictionary:
	var defs: Dictionary = GameData.HEROES if kind == "hero" else GameData.RELICS
	var rarity: int = defs[id]["rarity"]
	var store: Dictionary = heroes if kind == "hero" else relics
	var copies := int(store.get(id, 0))
	var duplicate := copies > 0
	var refund := 0
	if copies >= GameData.max_copies(kind):
		refund = GameData.OVERFLOW_REFUND[rarity]
		crystals += refund
	else:
		copies += 1
		store[id] = copies
	var fill := 0
	if refund > 0 and fills_meter:  # only copies past the max (which refund crystals) fill it
		var before := starlight_value(kind)
		starlight[kind] = mini(GameData.STARLIGHT_MAX, before + int(GameData.STARLIGHT_FILL[rarity]))
		fill = starlight_value(kind) - before
	return {"kind": kind, "id": id, "rarity": rarity, "is_new": not duplicate, "copies": copies, "refund": refund, "fill": fill}


# --- Starlight meters ---------------------------------------------------------------------

func starlight_value(kind: String) -> int:
	return int(starlight.get(kind, 0))


func starlight_full(kind: String) -> bool:
	return starlight_value(kind) >= GameData.STARLIGHT_MAX


## SSR items of this category the Starlight summon can give: anything not yet maxed.
func starlight_pool(kind: String) -> Array:
	var defs: Dictionary = GameData.HEROES if kind == "hero" else GameData.RELICS
	var store: Dictionary = heroes if kind == "hero" else relics
	var out: Array = []
	for id in defs:
		if defs[id]["rarity"] == 2 and int(store.get(id, 0)) < GameData.max_copies(kind):
			out.append(id)
	return out


func can_open_starlight(kind: String) -> bool:
	return starlight_full(kind) and not starlight_pool(kind).is_empty()


## The free Starlight summon: empties the meter and grants a non-maxed SSR. {} if not allowed.
func open_starlight(kind: String) -> Dictionary:
	if not can_open_starlight(kind):
		return {}
	starlight[kind] = 0
	total_pulls += 1
	var result := _grant(starlight_pool(kind).pick_random(), kind, false)
	save_game()
	changed.emit()
	return result


# --- Meta bonuses ---------------------------------------------------------------

## Combined stat modifiers from every owned relic.
func get_relic_mods() -> Dictionary:
	var mods := {}
	for id in relics:
		var def: Dictionary = GameData.RELICS[id]
		GameData.add_mods(mods, def["base"])
		GameData.add_mods(mods, def["per"], relics[id])
	return mods


## Modifiers a hero starts a run with: all relics, the hero's own perk and their equipment.
func get_start_mods(hero_id: String) -> Dictionary:
	var mods := get_relic_mods()
	GameData.add_mods(mods, GameData.HEROES[hero_id]["perk"])
	GameData.add_mods(mods, get_equipment_mods(hero_id))
	return mods


# --- Equipment (per hero) ---------------------------------------------------------------

## The item id in a hero's slot, or "" when the slot is empty.
func equipped(hero_id: String, slot: String) -> String:
	return str(equipment.get(hero_id, {}).get(slot, ""))


## Puts an item in a hero's slot (saved right away). An item is worn by one hero at a time, so
## it comes off whoever had it. Fails for unowned heroes or items, unknown ids, or an item that
## doesn't fit the slot's type.
func equip(hero_id: String, slot: String, item_id: String) -> bool:
	if not heroes.has(hero_id) or not GameData.EQUIP_SLOT_INFO.has(slot) or not items.has(item_id):
		return false
	if GameData.EQUIPMENT[item_id]["slot"] != GameData.EQUIP_SLOT_INFO[slot]["type"]:
		return false
	var held := item_holder(item_id)
	if held.size() == 2:
		equipment[held[0]].erase(held[1])
		if equipment[held[0]].is_empty():
			equipment.erase(held[0])
	if not equipment.has(hero_id):
		equipment[hero_id] = {}
	equipment[hero_id][slot] = item_id
	save_game()
	changed.emit()
	return true


## [hero id, slot] wearing an item, or [] when nobody is.
func item_holder(item_id: String) -> Array:
	for hid in equipment:
		for slot in equipment[hid]:
			if equipment[hid][slot] == item_id:
				return [hid, slot]
	return []


## An owned item's level (1..EQUIP_MAX_LEVEL), or 0 when not owned.
func item_level(item_id: String) -> int:
	return int(items.get(item_id, 0))


func can_upgrade_item(item_id: String) -> bool:
	var cost := GameData.equip_upgrade_cost(item_level(item_id))
	return items.has(item_id) and cost > 0 and crystals >= cost


## Raises an item one level for crystals (saved right away).
func upgrade_item(item_id: String) -> bool:
	if not can_upgrade_item(item_id):
		return false
	crystals -= GameData.equip_upgrade_cost(item_level(item_id))
	items[item_id] = item_level(item_id) + 1
	save_game()
	changed.emit()
	return true


## TEST ITEMS: every save owns each item flagged "test" (at level 1 when new).
func _grant_test_items() -> void:
	for id in GameData.EQUIPMENT:
		if GameData.EQUIPMENT[id].get("test", false) and not items.has(id):
			items[id] = 1


func unequip(hero_id: String, slot: String) -> void:
	if equipment.has(hero_id) and equipment[hero_id].has(slot):
		equipment[hero_id].erase(slot)
		if equipment[hero_id].is_empty():
			equipment.erase(hero_id)
		save_game()
		changed.emit()


## Combined stat modifiers from everything a hero has equipped.
func get_equipment_mods(hero_id: String) -> Dictionary:
	var mods := {}
	for slot in GameData.EQUIP_SLOTS:
		var item := equipped(hero_id, slot)
		if item != "":
			GameData.add_mods(mods, GameData.item_mods(item, item_level(item)))
	return mods


## Owned items from the save: known ids, levels clamped to 1..EQUIP_MAX_LEVEL.
func _clean_items(raw) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for id in raw:
			if GameData.EQUIPMENT.has(id):
				out[id] = clampi(int(raw[id]), 1, GameData.EQUIP_MAX_LEVEL)
	return out


## Equipment from the save: known heroes and slots, owned fitting items, each worn once.
func _clean_equipment(raw) -> Dictionary:
	var out := {}
	var worn := {}
	if raw is Dictionary:
		for hid in raw:
			if not GameData.HEROES.has(hid) or not raw[hid] is Dictionary:
				continue
			var slots := {}
			for slot in raw[hid]:
				var item := str(raw[hid][slot])
				if GameData.EQUIP_SLOT_INFO.has(slot) and items.has(item) and not worn.has(item) and GameData.EQUIPMENT[item]["slot"] == GameData.EQUIP_SLOT_INFO[slot]["type"]:
					slots[slot] = item
					worn[item] = true
			if not slots.is_empty():
				out[hid] = slots
	return out


## Effective starting stats for a hero (rank + relics + perk), as shown in menus.
func get_hero_stats(hero_id: String) -> Dictionary:
	var h: Dictionary = GameData.HEROES[hero_id]
	var m := get_start_mods(hero_id)
	var rank_bonus := maxi(0, int(heroes.get(hero_id, 1)) - 1) * GameData.HERO_RANK_BONUS
	return {
		"max_hp": float(h["hp"]) * (1.0 + float(m.get("max_hp_pct", 0.0)) + rank_bonus),
		"speed": float(h["speed"]) * (1.0 + float(m.get("speed_pct", 0.0))),
		"might": 1.0 + float(m.get("might_pct", 0.0)) + rank_bonus,
		"rank_bonus": rank_bonus,
	}


func select_hero(id: String) -> void:
	if heroes.has(id):
		selected_hero = id
		save_game()
		changed.emit()


## Records a finished run. `s` = {hero, time, kills, victory, level, elite_kills, boss_kills}.
func record_run(reward: int, s: Dictionary) -> void:
	crystals += reward
	runs += 1
	best_time = maxf(best_time, s["time"])
	best_kills = maxi(best_kills, s["kills"])
	var r := get_hero_record(s["hero"])
	r["runs"] += 1
	if s["victory"]:
		r["wins"] += 1
	r["play_time"] += s["time"]
	r["kills"] += s["kills"]
	r["best_kills"] = maxi(int(r["best_kills"]), s["kills"])
	r["elite_kills"] += s["elite_kills"]
	r["boss_kills"] += s["boss_kills"]
	r["best_level"] = maxi(int(r["best_level"]), s["level"])
	r["best_time"] = maxf(float(r["best_time"]), s["time"])
	r["crystals"] += reward
	hero_stats[s["hero"]] = r
	for w in s.get("weapons", []):
		_record_weapon(w, s["victory"])
	var earned: Dictionary = s.get("tokens", {})
	for id in earned:
		add_currency(id, earned[id])
	if s["victory"] and s.has("stage"):
		stages_cleared[s["stage"]] = int(stages_cleared.get(s["stage"], 0)) + 1
	process_workshop()
	save_game()
	changed.emit()


## Adds one run's numbers for a weapon (see Weapon.run_record) to its lifetime records.
func _record_weapon(w: Dictionary, victory: bool) -> void:
	var id: String = w["id"]
	if not GameData.WEAPONS.has(id):
		return
	var r := get_weapon_record(id)
	r["runs"] += 1
	if victory:
		r["wins"] += 1
	r["play_time"] += float(w["time"])
	r["damage"] += float(w["damage"])
	r["kills"] += int(w["kills"])
	r["elite_kills"] += int(w["elite_kills"])
	r["boss_kills"] += int(w["boss_kills"])
	r["best_hit"] = maxf(float(r["best_hit"]), float(w["best_hit"]))
	r["best_run_kills"] = maxi(int(r["best_run_kills"]), int(w["kills"]))
	r["best_run_damage"] = maxf(float(r["best_run_damage"]), float(w["damage"]))
	if int(w["level"]) >= GameData.WEAPON_MAX_LEVEL:
		r["maxed"] += 1
	var picks: Dictionary = r["traits"]
	for t in w["traits"]:
		picks[t] = int(picks.get(t, 0)) + 1
	weapon_stats[id] = r


## A weapon's lifetime records, with every field present (zeros when never used).
func get_weapon_record(weapon_id: String) -> Dictionary:
	var stored: Dictionary = weapon_stats.get(weapon_id, {})
	var r := {}
	for k in WEAPON_RECORD_KEYS:
		r[k] = stored.get(k, 0)
	var picks = stored.get("traits", {})
	r["traits"] = picks.duplicate() if picks is Dictionary else {}
	return r


## A hero's lifetime records, with every field present (zeros when never played).
func get_hero_record(hero_id: String) -> Dictionary:
	var stored: Dictionary = hero_stats.get(hero_id, {})
	var r := {}
	for k in HERO_RECORD_KEYS:
		r[k] = stored.get(k, 0)
	return r
