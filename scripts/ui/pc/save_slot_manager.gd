extends RefCounted
## Save slots for the PC menu's users: one user = one slot. STUB for the PC mock-up: logging in
## only records which slot is active, and every user still shares Meta's single save
## (user://save.json). Static, so the active slot survives Main swapping screens.
## To make slots real later: have load_slot() point Meta at slot_path(i) and call
## Meta.load_game(), have save_slot() call Meta.save_game(), and decide which settings (volume,
## language) stay shared across slots.

const SLOT_COUNT := 3

static var active_slot := -1  # 0..SLOT_COUNT-1 while a user is logged in, -1 when nobody is
static var last_slot := 0     # the user picked last time, preselected on the Select User screen


static func slot_name(i: int) -> String:
	return Loc.t("User %d") % (i + 1)


## Where slot i's save will live once slots are real (unused by the stub).
static func slot_path(i: int) -> String:
	return "user://save_slot_%d.json" % (i + 1)


static func is_logged_in() -> bool:
	return active_slot >= 0


static func log_in(i: int) -> void:
	active_slot = clampi(i, 0, SLOT_COUNT - 1)
	last_slot = active_slot
	load_slot(active_slot)


static func log_off() -> void:
	if active_slot >= 0:
		save_slot(active_slot)
	active_slot = -1


# --- Per-slot app state (stub: in memory only, lost when the game closes) ---------------
# When slots become real, save _read, _flags and _posted with the slot.
# Parley read state: slot -> {thread id -> number of its messages that user has read}.
static var _read: Dictionary = {}


## How many of a Parley thread's messages the active user has read.
static func read_count(thread_id: String) -> int:
	return int(_read.get(maxi(active_slot, 0), {}).get(thread_id, 0))


static func mark_read(thread_id: String, count: int) -> void:
	var slot := maxi(active_slot, 0)
	if not _read.has(slot):
		_read[slot] = {}
	_read[slot][thread_id] = maxi(count, read_count(thread_id))


# Story flags: slot -> {flag -> true}. Story events mark themselves done here ("event:<id>").
static var _flags: Dictionary = {}


static func has_flag(flag: String, slot: int = -1) -> bool:
	return _flags.get(_slot(slot), {}).has(flag)


static func set_flag(flag: String, slot: int = -1) -> void:
	var s := _slot(slot)
	if not _flags.has(s):
		_flags[s] = {}
	_flags[s][flag] = true


# Parley messages that arrived during play (story events): slot -> [[thread id, message]],
# in arrival order. Each user only sees their own.
static var _posted: Dictionary = {}


static func posted_messages(slot: int = -1) -> Array:
	return _posted.get(_slot(slot), [])


static func add_posted(thread_id: String, message: Dictionary, slot: int = -1) -> void:
	var s := _slot(slot)
	if not _posted.has(s):
		_posted[s] = []
	_posted[s].append([thread_id, message])


## Forgets every user's app state (tests).
static func clear_app_state() -> void:
	_read.clear()
	_flags.clear()
	_posted.clear()


static func _slot(slot: int) -> int:
	return slot if slot >= 0 else maxi(active_slot, 0)


static func load_slot(_i: int) -> void:
	pass  # stub: every slot shares Meta's save for now


static func save_slot(_i: int) -> void:
	pass  # stub: Meta saves itself whenever progress changes
