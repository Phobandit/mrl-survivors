extends Node
## Persistent meta-progression: crystals, gacha collection, pity and run history.
## Holds the logged-in PC user's progress, saved to their own file (save_path,
## user://save_slot_<n>.json); volume and language are shared settings (user://settings.json).

signal changed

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
var language := "en"  # Loc.LANGUAGES code. A setting too: kept across save resets
var hero_stats: Dictionary = {}  # hero id -> lifetime records (see HERO_RECORD_KEYS)
var selected_stage := "meadow"
var stages_cleared: Dictionary = {}  # stage id -> victories there
var base_levels: Dictionary = {}  # Haven building id -> level (1..BASE_MAX_LEVEL); missing = 1
# Workshop: crystals waiting in the hopper, plus lifetime totals of what it has converted.
var workshop: Dictionary = {"hopper": 0, "converted": 0, "made": 0}
var tools: Dictionary = {}  # Workshop tool id -> charges per run (absent = not built yet)
var gear: Array = []              # owned equipment items (records with rolled affixes)
var equipped: Dictionary = {}      # slot -> uid of the item worn there (any hero)
var next_item_uid := 1
var grants: Array = []             # one-time gifts already given to this save (e.g. "ingots")
var last_workshop: Dictionary = {}  # what the hopper did when the last run ended (not saved)
# Tutorial progress (scripts/story/tutorial.gd): the checkpoint a new session resumes from, or
# "done". A fresh save starts at the first step; saves from before the tutorial skip it.
var tutorial := "done"
var no_tutorial := false  # tests and sims: the tutorial never starts or blocks input
var tutorials_off := false  # this user turned every tutorial off (saved in their own save, reset with it)
var salvage_rarity := 0     # Equipment app: the highest rarity "Salvage all" takes (0 R, 1 SR, 2 SSR)

## A building was upgraded. Hook for future building effects (see building_effect()).
signal building_upgraded(id: String, level: int)

const HERO_RECORD_KEYS := ["runs", "wins", "play_time", "kills", "best_kills", "elite_kills", "boss_kills", "best_level", "best_time", "crystals"]
# Lifetime records per weapon, from every run that carried it. "traits" maps trait id -> times picked.
var weapon_stats: Dictionary = {}
const WEAPON_RECORD_KEYS := ["runs", "wins", "play_time", "damage", "kills", "elite_kills", "boss_kills", "best_hit",
	"best_run_kills", "best_run_damage", "maxed"]


func _ready() -> void:
	_clean_old_sandboxes()
	_migrate_old_save()
	_migrate_to_users()
	load_settings()
	use_slot(0)  # until someone logs in (tests and sims work on this one)


# --- Users: one save file per PC user (save_slot_manager.gd) ------------------------------
# Each user's progress, name, Parley history and story flags live in their own file. Volume,
# language and the last user picked are device settings, shared by every user (settings.json).
# Every file lives in data_dir: user:// for the game, a private folder per test process.

const SLOT_COUNT := 3

var data_dir := "user://"
var save_path := ""      # the active user's save file
var slot_index := 0      # whose save is loaded
var profile_name := ""   # the user's name ("" = not chosen yet: Select User asks for one)
var last_user := 0       # the user picked last time (preselected on Select User)
# The user's PC state: Parley read counts {thread -> n}, story flags {flag -> true} and the
# messages that arrived during play [[thread, message]].
var pc: Dictionary = {"read": {}, "flags": {}, "posted": []}

var SETTINGS_PATH: String:
	get: return data_dir.path_join("settings.json")
var LEGACY_SAVE_PATH: String:  # the single save from before users existed
	get: return data_dir.path_join("save.json")
var LEGACY_BACKUP_PATH: String:  # the same, kept after it was moved into User 1
	get: return data_dir.path_join("save.pre_users.json")


func slot_path(i: int) -> String:
	return data_dir.path_join("save_slot_%d.json" % (i + 1))


## Makes user i the active one: their save is loaded (a user with no file yet gets a fresh
## save in memory, written on the first save).
func use_slot(i: int) -> void:
	slot_index = clampi(i, 0, SLOT_COUNT - 1)
	save_path = slot_path(slot_index)
	load_game()


## Deletes user i's save file for good (Select User > Delete User): their progress, name, chats
## and story flags. If that save is the one loaded, a fresh one replaces it in memory. Nothing
## is deleted while saving is off (sims). Returns whether a file was removed.
func delete_slot(i: int) -> bool:
	var path := slot_path(clampi(i, 0, SLOT_COUNT - 1))
	if no_save or not FileAccess.file_exists(path):
		return false
	var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if err != OK:
		push_error("Could not delete %s (error %d)" % [path, err])
		return false
	if path == save_path:
		load_game()  # no file now: a fresh save in memory
	return true


## What Select User shows for user i without loading it: {"exists", "name"}.
func slot_summary(i: int) -> Dictionary:
	var path := slot_path(i)
	if not FileAccess.file_exists(path):
		return {"exists": false, "name": ""}
	var f := FileAccess.open(path, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f else null
	return {"exists": true, "name": String(data.get("name", "")) if data is Dictionary else ""}


## Reads (and with `changes`, rewrites) another user's PC state in their file, for story
## events still running after that user logged off.
func slot_pc_state(i: int, changes: Callable = Callable()) -> Dictionary:
	var path := slot_path(i)
	if path == save_path:
		if changes.is_valid():
			changes.call(pc)
			save_game()
		return pc
	var data = {}
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		data = JSON.parse_string(f.get_as_text()) if f else {}
	if not data is Dictionary:
		data = {}
	var state := _clean_pc(data.get("pc", {}))
	if changes.is_valid() and not no_save:
		changes.call(state)
		data["pc"] = state
		var w := FileAccess.open(path, FileAccess.WRITE)
		if w != null:
			w.store_string(JSON.stringify(data, "\t"))
	return state


func _clean_pc(raw) -> Dictionary:
	var out := {"read": {}, "flags": {}, "posted": []}
	if not raw is Dictionary:
		return out
	if raw.get("read") is Dictionary:
		for k in raw["read"]:
			out["read"][String(k)] = maxi(0, int(raw["read"][k]))
	if raw.get("flags") is Dictionary:
		for k in raw["flags"]:
			out["flags"][String(k)] = true
	if raw.get("posted") is Array:
		for p in raw["posted"]:
			if p is Array and p.size() == 2 and p[1] is Dictionary:
				out["posted"].append([String(p[0]), p[1]])
	return out


func load_settings() -> void:
	var data = null
	if FileAccess.file_exists(SETTINGS_PATH):
		var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		data = JSON.parse_string(f.get_as_text()) if f else null
	if not data is Dictionary:
		data = {}
	volume = clampf(float(data.get("volume", 0.8)), 0.0, 1.0)
	language = String(data.get("language", "en"))
	last_user = clampi(int(data.get("last_user", 0)), 0, SLOT_COUNT - 1)


func save_settings() -> void:
	if no_save:
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Could not write settings: %s" % SETTINGS_PATH)
		return
	f.store_string(JSON.stringify({"volume": volume, "language": language, "last_user": last_user}, "\t"))


## The single save from before users existed becomes User 1 (its name is asked for at the next
## log in); its volume and language become the shared settings. The old file is kept, renamed.
func _migrate_to_users() -> void:
	if not FileAccess.file_exists(LEGACY_SAVE_PATH):
		return
	for i in SLOT_COUNT:
		if FileAccess.file_exists(slot_path(i)):
			return  # already migrated
	var f := FileAccess.open(LEGACY_SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f else null
	f = null
	if data is Dictionary and not FileAccess.file_exists(SETTINGS_PATH):
		var default_volume := 0.8 if bool(data.get("sound_on", true)) else 0.0  # oldest saves had an on/off flag
		volume = clampf(float(data.get("volume", default_volume)), 0.0, 1.0)
		language = String(data.get("language", "en"))
		last_user = 0
		save_settings()
	var legacy := ProjectSettings.globalize_path(LEGACY_SAVE_PATH)
	DirAccess.copy_absolute(legacy, ProjectSettings.globalize_path(slot_path(0)))
	DirAccess.rename_absolute(legacy, ProjectSettings.globalize_path(LEGACY_BACKUP_PATH))


# Godot names the user:// folder after the project, so each rename moved it: "ClaudeTest",
# then "MRL Survivors", now "MRL-Survivors". Copy the newest old save over once.
const OLD_USER_DIR_NAMES := ["MRL Survivors", "ClaudeTest"]  # newest first


func _migrate_old_save() -> void:
	for p in [LEGACY_SAVE_PATH, LEGACY_BACKUP_PATH, SETTINGS_PATH, slot_path(0), slot_path(1), slot_path(2)]:
		if FileAccess.file_exists(p):
			return
	for dir_name in OLD_USER_DIR_NAMES:
		var old_save: String = OS.get_user_data_dir().get_base_dir().path_join(dir_name).path_join("save.json")
		if FileAccess.file_exists(old_save):
			DirAccess.copy_absolute(old_save, ProjectSettings.globalize_path(LEGACY_SAVE_PATH))
			return


# --- Test sandbox: tests call these so they can never touch real progress -----------------
# From begin_test_sandbox() on, every file this process reads or writes lives in its own folder
# (user://test_sandbox/<process id>/), so the real saves are never opened for writing, and
# several tests can run side by side. What was already loaded stays in memory (screenshots
# show the real save's content), but saving goes to the private folder. The folder is deleted
# at the end, or at the next launch if the test was killed.
const SANDBOX_ROOT := "user://test_sandbox"


func begin_test_sandbox() -> void:
	no_tutorial = true
	if data_dir != "user://":
		return  # already sandboxed
	data_dir = SANDBOX_ROOT.path_join(str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(data_dir))
	save_path = slot_path(slot_index)


func end_test_sandbox() -> void:
	if data_dir == "user://":
		return
	no_save = true  # whatever happens next (the process is quitting) never reaches the real saves
	_remove_dir(data_dir)


func _remove_dir(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		_remove_dir(path.path_join(sub))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Removes sandbox folders left by test processes that were killed (and that aren't running).
func _clean_old_sandboxes() -> void:
	var d := DirAccess.open(SANDBOX_ROOT)
	if d == null:
		return
	for sub in d.get_directories():
		if not sub.is_valid_int() or not OS.is_process_running(int(sub)):
			_remove_dir(SANDBOX_ROOT.path_join(sub))


## Erases this user's progress (tests, the balance sim): a fresh save, with the tutorial from
## the start. The user's name and the shared settings stay. (Players delete a whole user on
## Select User instead: delete_slot.)
func reset() -> void:
	_reset_state()
	save_game()
	changed.emit()
	var t := get_node_or_null("/root/Tutorial")
	if t != null:  # (at the very first launch it starts itself once loaded)
		t.restart()


## A fresh save in memory (nothing written).
func _reset_state() -> void:
	crystals = GameData.STARTING_CRYSTALS  # 0: a fresh save starts with no currency at all
	heroes = {STARTER_HERO: 1}
	relics = {}
	selected_hero = STARTER_HERO
	tokens = {}
	tutorial = "yukiko"
	tutorials_off = false
	salvage_rarity = 0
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
	tools = {}
	gear = []
	equipped = {}
	next_item_uid = 1
	grants = GameData.SAVE_GRANTS.keys()  # catch-up gifts for old saves: a new save never gets them
	last_workshop = {}
	pc = {"read": {}, "flags": {}, "posted": []}


## Loads the active user's save (save_path). No file, or a broken one: a fresh save in memory
## (the user's name, if the file had one, is kept).
func load_game() -> void:
	var data = null
	if FileAccess.file_exists(save_path):
		var f := FileAccess.open(save_path, FileAccess.READ)
		data = JSON.parse_string(f.get_as_text()) if f else null
	if not data is Dictionary:
		profile_name = ""
		_reset_state()
		changed.emit()
		return
	profile_name = String(data.get("name", ""))
	pc = _clean_pc(data.get("pc", {}))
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
	hero_stats = {}  # (volume and language now live in settings.json, shared by every user)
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
	tools = _clean_tools(data.get("tools", {}))
	# Older saves had crafted stock ("consumables"): any tool you had some of is built, at 1 charge
	var old_stock = data.get("consumables", {})
	if old_stock is Dictionary:
		for id in old_stock:
			if GameData.CONSUMABLES.has(id) and int(old_stock[id]) > 0 and not tools.has(id):
				tools[id] = 1
	# Equipment (older saves, including the old per-hero test items, start with none)
	gear = _clean_gear(data.get("gear", []))
	next_item_uid = maxi(1, int(data.get("next_item_uid", 1)))
	for it in gear:
		next_item_uid = maxi(next_item_uid, int(it["uid"]) + 1)
	equipped = _clean_equipped(data.get("equipped", {}))
	grants = []
	var raw_grants = data.get("grants", [])
	if raw_grants is Array:
		for g in raw_grants:
			grants.append(str(g))
	_give_grants()
	last_workshop = {}
	tutorial = str(data.get("tutorial", "done"))  # saves from before the tutorial skip it
	tutorials_off = bool(data.get("tutorials_off", false))  # (per user; settings.json held it before)
	salvage_rarity = clampi(int(data.get("salvage_rarity", 0)), 0, 2)
	selected_stage = str(data.get("selected_stage", "meadow"))
	if not GameData.STAGES.has(selected_stage) or not is_stage_unlocked(selected_stage):
		selected_stage = "meadow"
	if heroes.is_empty():
		heroes[STARTER_HERO] = 1
	if not heroes.has(selected_hero):
		selected_hero = heroes.keys()[0]


## Simulations (tests/balance_sim) set this so they never write the save file, which also lets
## several run side by side.
var no_save := false


func save_game() -> void:
	if no_save or save_path == "":
		return
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_error("Could not write save file: %s" % save_path)
		return
	f.store_string(JSON.stringify({
		"name": profile_name,
		"pc": pc,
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
		"hero_stats": hero_stats,
		"weapon_stats": weapon_stats,
		"selected_stage": selected_stage,
		"stages_cleared": stages_cleared,
		"base_levels": base_levels,
		"workshop": workshop,
		"tools": tools,
		"gear": gear,
		"equipped": equipped,
		"next_item_uid": next_item_uid,
		"grants": grants,
		"tutorial": tutorial,
		"tutorials_off": tutorials_off,
		"salvage_rarity": salvage_rarity,
	}, "\t"))


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	save_settings()
	Sfx.apply_volume()


func _clean_collection(raw, defs: Dictionary, max_copies: int) -> Dictionary:
	# JSON numbers load as floats and ids may be stale; keep only known ids as ints.
	var out := {}
	if raw is Dictionary:
		for id in raw:
			if defs.has(id):
				out[id] = clampi(int(raw[id]), 1, max_copies)
	return out


## Tool charges from the save: known tools only, 1..TOOL_MAX_CHARGES.
func _clean_tools(raw) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for id in raw:
			if GameData.CONSUMABLES.has(id) and int(raw[id]) > 0:
				out[id] = mini(int(raw[id]), GameData.TOOL_MAX_CHARGES)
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


## Hook for what a building's level does: the Workshop's hopper rates (WORKSHOP_* tables) and
## nothing else yet; give other buildings an entry here, or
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


# --- Workshop: tools --------------------------------------------------------------------------
# Built once, kept for good. tool_charges() is how many uses every run starts with; a run spends
# its own copy (World.consumable_left), so they refill by themselves when the next run starts.

func tool_charges(id: String) -> int:
	return int(tools.get(id, 0))


func is_tool_built(id: String) -> bool:
	return tool_charges(id) > 0


func is_consumable_unlocked(id: String) -> bool:
	return building_level("workshop") >= int(GameData.CONSUMABLES[id]["unlock"])


## What the next step costs: building it (at 0 charges) or its next upgrade. {} when maxed.
func tool_next_cost(id: String) -> Dictionary:
	var c := tool_charges(id)
	if c <= 0:
		return GameData.CONSUMABLES[id]["cost"]
	var ups: Array = GameData.CONSUMABLES[id]["upgrades"]
	if c >= GameData.TOOL_MAX_CHARGES or c - 1 >= ups.size():
		return {}
	return ups[c - 1]


## True if the tool can be built or upgraded now: unlocked, not maxed, and affordable.
func can_craft(id: String) -> bool:
	if not GameData.CONSUMABLES.has(id) or not is_consumable_unlocked(id):
		return false
	var cost := tool_next_cost(id)
	if cost.is_empty():
		return false
	for cur in cost:
		if currency(cur) < int(cost[cur]):
			return false
	return true


## Builds the tool (1 charge) or upgrades it (+1 charge). False if it can't.
func craft(id: String) -> bool:
	if not can_craft(id):
		return false
	var cost := tool_next_cost(id)
	for cur in cost:
		add_currency(cur, -int(cost[cur]))
	tools[id] = tool_charges(id) + 1
	save_game()
	changed.emit()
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
	if pull_blocked(banner_id, count):
		return false
	if GameData.BANNERS[banner_id]["pool"] == "equipment" and not equipment_summons_open():
		return false  # Equipment Banners open with Daisy's equipment tutorial done
	return currency(GameData.BANNERS[banner_id]["currency"]) >= pull_cost(banner_id, count)


## Equipment summons need room in the inventory for every item (EQUIP_INVENTORY_CAP).
## Relic banners are closed while relics are off (GameData.RELICS_ENABLED).
func pull_blocked(banner_id: String, count: int) -> bool:
	var pool: String = GameData.BANNERS[banner_id]["pool"]
	if pool == "relic" and not GameData.RELICS_ENABLED:
		return true
	return pool == "equipment" and gear.size() + count > GameData.EQUIP_INVENTORY_CAP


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
		if b["pool"] == "equipment":  # a random slot, then the item's affixes roll; no Starlight
			var rec := add_item(GameData.roll_equipment(GameData.EQUIP_SLOTS.pick_random(), rarity))
			results.append({"kind": "equipment", "id": str(rec["uid"]), "item": rec, "rarity": rarity, "is_new": true, "copies": 1, "refund": 0, "fill": 0})
			continue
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
	if kind == "relic" and not GameData.RELICS_ENABLED:
		return false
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
	if not GameData.RELICS_ENABLED:
		return mods
	for id in relics:
		var def: Dictionary = GameData.RELICS[id]
		GameData.add_mods(mods, def["base"])
		GameData.add_mods(mods, def["per"], relics[id])
	return mods


## Modifiers a hero starts a run with: all relics, the hero's own perk and the equipment worn.
func get_start_mods(hero_id: String) -> Dictionary:
	var mods := get_relic_mods()
	GameData.add_mods(mods, GameData.HEROES[hero_id]["perk"])
	GameData.add_mods(mods, get_equipment_mods())
	return mods


# --- Equipment (account-wide) -----------------------------------------------------------
# gear holds every owned item record (see GameData.roll_equipment); equipped maps a slot to the
# uid of the item in it. Equipment applies to whichever hero is active.

## Equipment counts as introduced once Daisy's equipment tutorial reaches the Royal Parlor (the
## "equipment_unlocked" grant), or once the tutorial is done or skipped (saves from before it
## count as done).
func equipment_unlocked() -> bool:
	return no_tutorial or tutorial == "done" or "equipment_unlocked" in grants


## Equipment Banners can be summoned on once Daisy's equipment tutorial is finished or skipped
## (or tutorials are off: the tutorial counts as done). Tests and sims run with them open.
func equipment_summons_open() -> bool:
	return no_tutorial or tutorial == "done"


func unlock_equipment() -> void:
	if not "equipment_unlocked" in grants:
		grants.append("equipment_unlocked")
		save_game()
		changed.emit()


# Daily Deals: a one-time free R body armor. The card only appears once Daisy's equipment
# tutorial brings the player to it ("deal_free_armor_offered"); skipping her part gives the armor
# straight away instead. Claiming records "deal_free_armor" and the item's uid in grants.
const FREE_ARMOR_GRANT := "deal_free_armor"
const FREE_ARMOR_OFFER := "deal_free_armor_offered"


func free_armor_claimed() -> bool:
	return FREE_ARMOR_GRANT in grants


## Whether Daily Deals shows the card at all (offered by the tutorial, or already claimed).
func free_armor_shown() -> bool:
	return FREE_ARMOR_OFFER in grants or free_armor_claimed()


func offer_free_armor() -> void:
	if not FREE_ARMOR_OFFER in grants:
		grants.append(FREE_ARMOR_OFFER)
		save_game()
		changed.emit()


func free_armor_available() -> bool:
	return FREE_ARMOR_OFFER in grants and not free_armor_claimed() and not inventory_full()


## Claims the free armor: a fresh R body armor into the inventory. Returns it ({} if refused).
## gift: a skipped tutorial pays it without the Daily Deals offer (with a full inventory it is
## offered there instead, to claim later).
func claim_free_armor(gift: bool = false) -> Dictionary:
	if gift and not free_armor_claimed() and inventory_full():
		offer_free_armor()
		return {}
	if not (free_armor_available() or (gift and not free_armor_claimed())):
		return {}
	var rec := add_item(GameData.roll_equipment("body", 0))
	grants.append(FREE_ARMOR_GRANT)
	grants.append("free_armor_uid:%d" % int(rec["uid"]))
	save_game()
	changed.emit()
	return rec


## The uid of the claimed free armor (0 if not claimed, or it's gone).
func free_armor_uid() -> int:
	for g in grants:
		if String(g).begins_with("free_armor_uid:"):
			var uid := int(String(g).trim_prefix("free_armor_uid:"))
			return uid if not find_item(uid).is_empty() else 0
	return 0


## A new item into the inventory (gets the next uid). Returns the stored record.
func add_item(item: Dictionary) -> Dictionary:
	var rec := item.duplicate(true)
	rec["uid"] = next_item_uid
	next_item_uid += 1
	rec["locked"] = bool(rec.get("locked", false))
	gear.append(rec)
	return rec


func find_item(uid: int) -> Dictionary:
	for it in gear:
		if int(it["uid"]) == uid:
			return it
	return {}


## The item in a slot, or {} when it is empty.
func equipped_item(slot: String) -> Dictionary:
	return find_item(int(equipped.get(slot, 0))) if equipped.has(slot) else {}


func is_equipped(uid: int) -> bool:
	for slot in equipped:
		if int(equipped[slot]) == uid:
			return true
	return false


## Puts an owned item in its slot (replacing what was there). Saved right away.
func equip_item(uid: int) -> bool:
	var it := find_item(uid)
	if it.is_empty():
		return false
	equipped[it["slot"]] = uid
	save_game()
	changed.emit()
	return true


func unequip_slot(slot: String) -> void:
	if equipped.has(slot):
		equipped.erase(slot)
		save_game()
		changed.emit()


func set_item_locked(uid: int, on: bool) -> void:
	var it := find_item(uid)
	if not it.is_empty():
		it["locked"] = on
		save_game()
		changed.emit()


func inventory_full() -> bool:
	return gear.size() >= GameData.EQUIP_INVENTORY_CAP


## Locked and equipped items can't be salvaged.
func can_salvage(uid: int) -> bool:
	var it := find_item(uid)
	return not it.is_empty() and not bool(it["locked"]) and not is_equipped(uid)


## Breaks an item down for Scrap (GameData.SALVAGE_CURRENCY, EQUIP_SALVAGE by rarity). Returns
## the Scrap, 0 if refused.
func salvage_item(uid: int, save: bool = true) -> int:
	if not can_salvage(uid):
		return 0
	var it := find_item(uid)
	var refund: int = GameData.EQUIP_SALVAGE[int(it["rarity"])]
	gear.erase(it)
	add_currency(GameData.SALVAGE_CURRENCY, refund)
	if save:
		save_game()
		changed.emit()
	return refund


## The items "Salvage all" would take: unlocked, unworn, of rarity max_rarity or below
## (0 R, 1 SR, 2 SSR).
func salvage_all_targets(max_rarity: int) -> Array:
	return gear.filter(func(it): return int(it["rarity"]) <= max_rarity and can_salvage(int(it["uid"])))


## Salvages every unlocked, unworn item of rarity max_rarity or below. Returns [items, Scrap].
func salvage_all_unlocked(max_rarity: int) -> Array:
	var count := 0
	var total := 0
	for it in salvage_all_targets(max_rarity):
		total += salvage_item(int(it["uid"]), false)
		count += 1
	if count > 0:
		save_game()
		changed.emit()
	return [count, total]


## Combined stat modifiers from everything equipped (the same for every hero).
func get_equipment_mods(_hero_id: String = "") -> Dictionary:
	var mods := {}
	for slot in GameData.EQUIP_SLOTS:
		var it := equipped_item(slot)
		if not it.is_empty():
			GameData.add_mods(mods, GameData.equipment_mods(it))
	return mods


## Items from the save: known slots, unknown affix / unique ids dropped, unique uids.
func _clean_gear(raw) -> Array:
	var out: Array = []
	var seen := {}
	if raw is Array:
		for r in raw:
			var it := GameData.clean_equipment_item(r)
			if it.is_empty() or int(it["uid"]) <= 0 or seen.has(int(it["uid"])):
				continue
			seen[int(it["uid"])] = true
			out.append(it)
	return out


## Equipped slots from the save: an owned item of that slot's type in each.
func _clean_equipped(raw) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for slot in raw:
			var it := find_item(int(raw[slot]))
			if GameData.EQUIP_SLOTS.has(slot) and not it.is_empty() and it["slot"] == slot:
				out[slot] = int(raw[slot])
	return out

## One-time gifts (GameData.SAVE_GRANTS) for saves made before they existed.
func _give_grants() -> void:
	for gid in GameData.SAVE_GRANTS:
		if gid in grants:
			continue
		for cur in GameData.SAVE_GRANTS[gid]:
			tokens[cur] = int(tokens.get(cur, 0)) + int(GameData.SAVE_GRANTS[gid][cur])
		grants.append(gid)


## Effective starting stats for a hero (rank + relics + perk + equipment), as shown in menus.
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
