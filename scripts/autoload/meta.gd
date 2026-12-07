extends Node
const QuestBook = preload("res://scripts/quests/quest_book.gd")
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
var stock: Dictionary = {}  # consumable id -> how many you own (bought in the Royal Parlor shop, spent when used in a run)
var gear: Array = []              # owned equipment items (records with rolled affixes)
var equipped: Dictionary = {}      # slot -> uid of the item worn there (any hero)
var next_item_uid := 1
var grants: Array = []             # one-time gifts already given to this save (e.g. "ingots")
var quests: Dictionary = {}        # the Quests app's state (see QuestBook)
var consumables_unlocked := false  # Reroll, Banish and Echo open with the "Pick 100 level-up cards" challenge; older saves have them
var side_done: Array = []          # side tutorial parts finished or skipped: "quests", "cons"
var tutorial_return := ""          # the waiting tutorial step a side part interrupted
var quests_seen := false          # the Quests app was opened (before Daisy's Quests part, it starts right away)
var play_seconds := 0.0            # time played while logged in (Daisy tells you about the Quests app after a while)
# Tutorial progress (scripts/story/tutorial.gd): the checkpoint a new session resumes from, or
# "done". A fresh save starts at the first step; saves from before the tutorial skip it.
var tutorial := "done"
var no_tutorial := false  # tests and sims: the tutorial never starts or blocks input
var tutorials_off := false  # this user turned every tutorial off (saved in their own save, reset with it)
var salvage_rarity := 0     # Equipment app: the highest rarity "Salvage all" takes (0 R, 1 SR, 2 SSR)


const HERO_RECORD_KEYS := ["runs", "wins", "play_time", "kills", "best_kills", "elite_kills", "boss_kills", "best_level", "best_time", "crystals", "burned", "guards_killed"]
var hero_traits_unlocked: Dictionary = {}  # hero id -> ids of the hero traits earned by challenges (GameData.HERO_TRAITS)
var last_unlocks: Array = []  # the traits the run just recorded unlocked: [{"hero", "trait"}] (the end screen shows them)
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


## Parley servers that were renamed: a save's read marks and posted messages keep working.
const RENAMED_SERVERS := {"haven_hall": "mrl_fanclub"}


func _renamed_thread(thread_id: String) -> String:
	var slash := thread_id.find("/")
	if slash > 0 and RENAMED_SERVERS.has(thread_id.substr(0, slash)):
		return RENAMED_SERVERS[thread_id.substr(0, slash)] + thread_id.substr(slash)
	return thread_id


func _clean_pc(raw) -> Dictionary:
	var out := {"read": {}, "flags": {}, "posted": []}
	if not raw is Dictionary:
		return out
	if raw.get("read") is Dictionary:
		for k in raw["read"]:
			var key := _renamed_thread(String(k))
			out["read"][key] = maxi(int(out["read"].get(key, 0)), maxi(0, int(raw["read"][k])))
	if raw.get("flags") is Dictionary:
		for k in raw["flags"]:
			out["flags"][String(k)] = true
	if raw.get("posted") is Array:
		for p in raw["posted"]:
			if p is Array and p.size() == 2 and p[1] is Dictionary:
				out["posted"].append([_renamed_thread(String(p[0])), p[1]])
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
	heroes = {STARTER_HERO: 1, "rizzi": 1}  # a fresh save owns both active heroes; extra copies (ranks) still come from banner pulls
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
	hero_traits_unlocked = {}
	last_unlocks = []
	weapon_stats = {}
	selected_stage = "meadow"
	stages_cleared = {}
	stock = {}
	gear = []
	equipped = {}
	next_item_uid = 1
	grants = GameData.SAVE_GRANTS.keys()  # catch-up gifts for old saves: a new save never gets them
	consumables_unlocked = false
	play_seconds = 0.0
	quests_seen = false
	side_done = []
	tutorial_return = ""
	quests = QuestBook.clean({})
	QuestBook.refresh()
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
	_rename_hero(data, "nyx", "rizzi")  # Nyx was replaced by Rizzi: an owned Nyx carries over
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
	hero_traits_unlocked = {}
	var raw_unlocked = data.get("hero_traits_unlocked", {})
	if raw_unlocked is Dictionary:
		for hid in raw_unlocked:
			if GameData.HERO_TRAITS.has(hid) and raw_unlocked[hid] is Array:
				var ids: Array = GameData.HERO_TRAITS[hid].map(func(t): return t["id"])
				hero_traits_unlocked[hid] = raw_unlocked[hid].filter(func(x): return x in ids)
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
	# The Workshop hopper and building upgrades were dropped: crystals left in an old save's
	# hopper go back to the wallet (its "base_levels" and Materials are simply not loaded).
	var raw_ws = data.get("workshop", null)
	if raw_ws is Dictionary:
		crystals += maxi(0, int(raw_ws.get("hopper", 0)))
	# Consumables you own. Older saves had Workshop tools ("tools": charges every run) or, before
	# that, crafted stock ("consumables"): either becomes that many in stock.
	var raw_stock = data.get("stock", null)
	if raw_stock == null:
		raw_stock = data.get("tools", data.get("consumables", {}))
	stock = _clean_stock(raw_stock)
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
	tutorial = str(data.get("tutorial", "done"))  # saves from before the tutorial skip it
	tutorials_off = bool(data.get("tutorials_off", false))  # (per user; settings.json held it before)
	salvage_rarity = clampi(int(data.get("salvage_rarity", 0)), 0, 2)
	consumables_unlocked = bool(data.get("consumables_unlocked", true))  # saves from before the lock have them
	play_seconds = maxf(0.0, float(data.get("play_seconds", 0.0)))
	quests_seen = bool(data.get("quests_seen", false))
	side_done = Array(data.get("side_done", []))
	tutorial_return = String(data.get("tutorial_return", ""))
	quests = QuestBook.clean(data.get("quests", {}))
	QuestBook.refresh()
	selected_stage = str(data.get("selected_stage", "meadow"))
	if not GameData.STAGES.has(selected_stage) or not is_stage_unlocked(selected_stage):
		selected_stage = "meadow"
	if heroes.is_empty():
		heroes[STARTER_HERO] = 1
	if not heroes.has(selected_hero) or bool(GameData.HEROES[selected_hero].get("disabled", false)):
		selected_hero = STARTER_HERO if heroes.has(STARTER_HERO) else heroes.keys()[0]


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
		"hero_traits_unlocked": hero_traits_unlocked,
		"weapon_stats": weapon_stats,
		"selected_stage": selected_stage,
		"stages_cleared": stages_cleared,
		"stock": stock,
		"gear": gear,
		"equipped": equipped,
		"next_item_uid": next_item_uid,
		"grants": grants,
		"tutorial": tutorial,
		"tutorials_off": tutorials_off,
		"salvage_rarity": salvage_rarity,
		"consumables_unlocked": consumables_unlocked,
		"play_seconds": play_seconds,
		"quests_seen": quests_seen,
		"side_done": side_done,
		"tutorial_return": tutorial_return,
		"quests": quests,
	}, "\t"))


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	save_settings()
	Sfx.apply_volume()


## Moves a renamed hero's copies, records, trait unlocks and selection in loaded save data to the new id.
func _rename_hero(data: Dictionary, old_id: String, new_id: String) -> void:
	for key in ["heroes", "hero_stats", "hero_traits_unlocked"]:
		var d = data.get(key, {})
		if d is Dictionary and d.has(old_id):
			if not d.has(new_id):
				d[new_id] = d[old_id]
			d.erase(old_id)
	if str(data.get("selected_hero", "")) == old_id:
		data["selected_hero"] = new_id


func _clean_collection(raw, defs: Dictionary, max_copies: int) -> Dictionary:
	# JSON numbers load as floats and ids may be stale; keep only known ids as ints.
	var out := {}
	if raw is Dictionary:
		for id in raw:
			if defs.has(id):
				out[id] = clampi(int(raw[id]), 1, max_copies)
	return out


## Consumable stock from the save: known ids only, 1..CONSUMABLE_MAX_STOCK.
func _clean_stock(raw) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for id in raw:
			if GameData.CONSUMABLES.has(id) and int(raw[id]) > 0:
				out[id] = mini(int(raw[id]), GameData.CONSUMABLE_MAX_STOCK)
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


# --- Consumables ----------------------------------------------------------------------------
# Reroll Token, Banish Seal and Echo Charm: bought one at a time in the Royal Parlor shop
# (GameData.CONSUMABLES "price"), kept between runs, and used up one per use in a run.

func consumable_count(id: String) -> int:
	return int(stock.get(id, 0))


## Counts progress for the quests (see QuestBook): a stat that went up by `amount`.
func quest_add(stat: String, amount: int = 1) -> void:
	QuestBook.add(stat, amount)


## True when Reroll, Banish and Echo are available: the "Pick 100 level-up cards" challenge was done (or
## the save is older than the lock, tutorials are off, or this is a test or sim).
func consumables_open() -> bool:
	return consumables_unlocked or no_tutorial or tutorials_off


## Opens consumables for good (the challenge was completed) and tells the tutorial.
func unlock_consumables() -> void:
	if consumables_unlocked:
		return
	consumables_unlocked = true
	save_game()
	var t := get_node_or_null("/root/Tutorial")
	if t != null:
		t.notify("consumables_unlocked")
	changed.emit()


## How many of `id` a run brings in: your stock, up to GameData.CONSUMABLE_RUN_LIMIT.
func consumable_brought(id: String) -> int:
	if not consumables_open():
		return 0
	return mini(consumable_count(id), int(GameData.CONSUMABLE_RUN_LIMIT.get(id, 0)))


## True if one more can be bought now: affordable and under CONSUMABLE_MAX_STOCK.
func can_buy_consumable(id: String) -> bool:
	if not GameData.CONSUMABLES.has(id) or consumable_count(id) >= GameData.CONSUMABLE_MAX_STOCK:
		return false
	return crystals >= int(GameData.CONSUMABLES[id]["price"])


## How many of `id` can be bought right now: what the crystals pay for, up to CONSUMABLE_MAX_STOCK.
func max_buyable_consumable(id: String) -> int:
	if not GameData.CONSUMABLES.has(id):
		return 0
	var room: int = GameData.CONSUMABLE_MAX_STOCK - consumable_count(id)
	@warning_ignore("integer_division")
	return maxi(0, mini(room, crystals / int(GameData.CONSUMABLES[id]["price"])))


## Buys `amount` (default one) for crystals. False if it can't (nothing is bought then).
func buy_consumable(id: String, amount: int = 1) -> bool:
	if amount < 1 or amount > max_buyable_consumable(id):
		return false
	crystals -= int(GameData.CONSUMABLES[id]["price"]) * amount
	stock[id] = consumable_count(id) + amount
	save_game()
	changed.emit()
	return true


## Spends one (a use in a run). Saved straight away so quitting a run doesn't give it back.
func use_consumable(id: String) -> bool:
	if consumable_count(id) <= 0:
		return false
	stock[id] = consumable_count(id) - 1
	if stock[id] <= 0:
		stock.erase(id)
	QuestBook.add("consumables", 1)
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
	return int(b["cost"]) * count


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
			if defs[id]["rarity"] == rarity and not bool(defs[id].get("disabled", false)):
				pool.append(id)
		if pool.is_empty():  # every hero of that rarity is disabled: any hero that is in the game
			pool = GameData.hero_ids() if b["pool"] == "hero" else defs.keys()
		results.append(_grant(pool.pick_random(), b["pool"], true))
	if b["pool"] == "relic":
		QuestBook.add("boxes", count)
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
		if defs[id]["rarity"] == 2 and not bool(defs[id].get("disabled", false)) and int(store.get(id, 0)) < GameData.max_copies(kind):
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
	return no_tutorial or _past_equipment_part() or "equipment_unlocked" in grants


## Equipment Banners can be summoned on once Daisy's equipment tutorial is finished or skipped
## (or tutorials are off: the tutorial counts as done). Tests and sims run with them open.
func equipment_summons_open() -> bool:
	return no_tutorial or _past_equipment_part()


## True once Daisy's equipment part is over (the Quests and consumables parts come after it).
func _past_equipment_part() -> bool:
	if tutorial_return in ["eq_wait"]:
		return false  # a side part is playing while the equipment part still waits
	return tutorial in ["q_wait", "q_daisy", "q_app", "c_wait", "c_daisy", "c_survivors", "done"]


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
	r["burned"] += int(s.get("burned", 0))
	r["guards_killed"] += int(s.get("guards_killed", 0))
	hero_stats[s["hero"]] = r
	last_unlocks = _check_hero_unlocks(s["hero"])
	QuestBook.add("runs", 1)
	QuestBook.add("kills", int(s["kills"]))
	QuestBook.add("events", int(s.get("events", 0)))
	QuestBook.add("camps", int(s.get("camps", 0)))
	QuestBook.add("boss", int(s["boss_kills"]))
	QuestBook.best("level", int(s["level"]))
	for w in s.get("weapons", []):
		_record_weapon(w, s["victory"])
	var earned: Dictionary = s.get("tokens", {})
	for id in earned:
		add_currency(id, earned[id])
	if s["victory"] and s.has("stage"):
		stages_cleared[s["stage"]] = int(stages_cleared.get(s["stage"], 0)) + 1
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
	if bool(w.get("maxed", int(w["level"]) >= 10)):  # (records without "maxed" are from the old 10-level rules)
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


## Debug menu: runs start with no hero traits (the save's unlocks are untouched; not saved, so it
## resets when the game closes). For testing a fresh character (feedback 95).
var debug_no_hero_traits := false


## Is this hero trait active for the hero: no challenge, or its challenge has been completed?
func hero_trait_unlocked(hero_id: String, trait_id: String) -> bool:
	for t in GameData.HERO_TRAITS.get(hero_id, []):
		if t["id"] == trait_id:
			return String(t["challenge"]) == "" or trait_id in hero_traits_unlocked.get(hero_id, [])
	return false


## [progress, need] of a challenge (lifetime counter on its hero, capped at need).
func challenge_progress(challenge_id: String) -> Array:
	var c: Dictionary = GameData.HERO_CHALLENGES[challenge_id]
	var have := int(get_hero_record(c["hero"]).get(c["stat"], 0))
	return [mini(have, int(c["need"])), int(c["need"])]


## Unlocks every hero trait of the hero whose challenge is now done. Returns the new ones.
func _check_hero_unlocks(hero_id: String) -> Array:
	var fresh: Array = []
	var have: Array = hero_traits_unlocked.get(hero_id, [])
	for t in GameData.HERO_TRAITS.get(hero_id, []):
		var cid := String(t["challenge"])
		if cid == "" or t["id"] in have or not GameData.HERO_CHALLENGES.has(cid):
			continue
		var pr := challenge_progress(cid)
		if pr[0] >= pr[1]:
			have.append(t["id"])
			fresh.append({"hero": hero_id, "trait": t["id"]})
	if not fresh.is_empty():
		hero_traits_unlocked[hero_id] = have
	return fresh


## Debug menu: every hero trait unlocked, whatever the challenges say.
func unlock_all_hero_traits() -> void:
	for hid in GameData.HERO_TRAITS:
		hero_traits_unlocked[hid] = GameData.HERO_TRAITS[hid].map(func(t): return t["id"])
	save_game()
	changed.emit()


## A hero's lifetime records, with every field present (zeros when never played).
func get_hero_record(hero_id: String) -> Dictionary:
	var stored: Dictionary = hero_stats.get(hero_id, {})
	var r := {}
	for k in HERO_RECORD_KEYS:
		r[k] = stored.get(k, 0)
	return r
