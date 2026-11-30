extends RefCounted
## The PC's users: one user = one save slot with its own file (Meta.slot_path(i)) holding their
## progress, their name, their Parley history and read state, and their story flags. Logging in
## loads that file into Meta; everything the user does saves back to it. Volume and language
## are shared settings (Meta.save_settings). Static, so the active user survives Main swapping
## screens.

const SLOT_COUNT := 3
const NAME_MAX := 16  # characters in a user's name (Select User's name box)

static var active_slot := -1  # 0..SLOT_COUNT-1 while a user is logged in, -1 when nobody is


## The user picked last time (preselected on Select User; kept in the shared settings).
static func last_slot() -> int:
	return Meta.last_user


## A user's name for Select User: their chosen name, or "New User" for an empty slot. (A save
## from before names existed shows "User <n>" until its owner picks a name.)
static func slot_name(i: int) -> String:
	var s: Dictionary = Meta.slot_summary(i)
	if String(s["name"]) != "":
		return String(s["name"])
	return Loc.t("User %d") % (i + 1) if s["exists"] else Loc.t("New User")


## The logged-in user's name (taskbar, Start menu, Parley).
static func display_name() -> String:
	if Meta.profile_name != "":
		return Meta.profile_name
	return Loc.t("User %d") % (maxi(active_slot, 0) + 1)


## Whether user i still needs to pick a name before logging in (a new user, or a save from
## before names).
static func needs_name(i: int) -> bool:
	return String(Meta.slot_summary(i)["name"]) == ""


## Tidies a typed name: no control characters, single spaces, no spaces at the ends, at most
## NAME_MAX characters. "" means it can't be used.
static func clean_name(raw: String) -> String:
	var out := ""
	var space := false
	for ch in raw:
		if ch.unicode_at(0) < 32 or ch.unicode_at(0) == 127:
			continue
		if ch == " " or ch == "\t" or ch == "　":
			space = out != ""
			continue
		if space:
			out += " "
			space = false
		out += ch
	return out.substr(0, NAME_MAX).strip_edges()


static func is_logged_in() -> bool:
	return active_slot >= 0


## Logs user i in: their save is loaded into Meta (a new user starts a fresh save, with the
## tutorial). A name given here is saved with it.
static func log_in(i: int, user_name: String = "") -> void:
	active_slot = clampi(i, 0, SLOT_COUNT - 1)
	Meta.last_user = active_slot
	Meta.save_settings()
	Meta.use_slot(active_slot)
	var n := clean_name(user_name)
	if n != "":
		Meta.profile_name = n
		Meta.save_game()
	var tut = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Tutorial")
	if tut != null:
		tut.reload()  # this user's tutorial progress


## Whether user i has a save to delete.
static func has_save(i: int) -> bool:
	return bool(Meta.slot_summary(i)["exists"])


## Deletes user i: their save file, for good (Select User's Delete User, after confirming).
## The logged-in user can't be deleted (Select User only shows while nobody is logged in).
static func delete_user(i: int) -> bool:
	if i == active_slot:
		return false
	return Meta.delete_slot(i)


static func log_off() -> void:
	if active_slot >= 0:
		Meta.save_game()
	active_slot = -1


# --- The user's PC state (Meta.pc, saved in their file) -----------------------------------
# Functions taking `slot` default to the logged-in user; another user's state is read from (and
# written to) their file, for story events still running after a log off.

static func _slot(slot: int) -> int:
	return slot if slot >= 0 else maxi(active_slot, 0)


static func _state(slot: int) -> Dictionary:
	return Meta.slot_pc_state(_slot(slot))


static func _change(slot: int, what: Callable) -> void:
	Meta.slot_pc_state(_slot(slot), what)


## How many of a Parley thread's messages the active user has read.
static func read_count(thread_id: String) -> int:
	return int(_state(-1)["read"].get(thread_id, 0))


static func mark_read(thread_id: String, count: int) -> void:
	if count <= read_count(thread_id):
		return
	_change(-1, func(s: Dictionary): s["read"][thread_id] = count)


## Story flags (story events mark themselves done as "event:<id>").
static func has_flag(flag: String, slot: int = -1) -> bool:
	return _state(slot)["flags"].has(flag)


static func set_flag(flag: String, slot: int = -1) -> void:
	_change(slot, func(s: Dictionary): s["flags"][flag] = true)


## Parley messages that arrived during play (story events), [[thread id, message]] in arrival
## order. Each user only sees their own.
static func posted_messages(slot: int = -1) -> Array:
	return _state(slot)["posted"]


static func add_posted(thread_id: String, message: Dictionary, slot: int = -1) -> void:
	_change(slot, func(s: Dictionary): s["posted"].append([thread_id, message]))


## Forgets the active user's PC state (tests).
static func clear_app_state() -> void:
	Meta.pc = {"read": {}, "flags": {}, "posted": []}
	Meta.save_game()
