extends RefCounted
const QuestBook = preload("res://scripts/quests/quest_book.gd")
## Story events: storyline beats that play when something happens in the game. Events live in
## data/story/events.json; code only reports what happened:
##     StoryDirector.trigger("pc_settings_opened")
## Every event whose "trigger" matches, that the active user hasn't seen yet ("once", the
## default) and whose "requires" events have all played, starts at once: its steps run in
## order, each after its "delay" in seconds.
##
## Step types (add more in _run_step):
##   {"delay": s, "message": {"thread": id, "author": profile id, "text": text or {lang: text}}}
##       sends a Parley message (parley_store.gd post): unread badge, desktop notification
##   {"delay": s, "flag": name}      sets a story flag for the user (for later "requires_flags")
##   {"delay": s, "give": {currency id: amount}, "grant": id}
##       gives currency; with "grant", only once per save (Meta.grants)
##   {"delay": s, "tutorial": event}  reports `event` to the tutorial (scripts/story/tutorial.gd)
##
## Done events and flags are kept per save slot (save_slot_manager.gd), so each user gets the
## story once. Messages are stamped with the real time they arrive.

const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const ParleyStore = preload("res://scripts/ui/pc/parley/parley_store.gd")
const EVENTS_PATH := "res://data/story/events.json"

static var _events: Array = []
static var _loaded := false
static var time_scale := 1.0  # tests shrink the delays


static func events() -> Array:
	if not _loaded:
		_loaded = true
		_events = []
		var f := FileAccess.open(EVENTS_PATH, FileAccess.READ)
		var data = JSON.parse_string(f.get_as_text()) if f else null
		if data is Dictionary:
			_events = data.get("events", [])
		else:
			push_error("Story: could not read %s" % EVENTS_PATH)
	return _events


## Reports that something happened. Returns the ids of the events it started.
static func trigger(name: String) -> PackedStringArray:
	var started := PackedStringArray()
	var slot := maxi(SaveSlots.active_slot, 0)
	for ev in events():
		if String(ev.get("trigger", "")) != name or not can_play(ev, slot):
			continue
		var id := String(ev.get("id", ""))
		SaveSlots.set_flag("event:" + id, slot)  # marked first, so a quick re-trigger can't repeat it
		started.append(id)
		_run(ev, slot)
	return started


static func can_play(ev: Dictionary, slot: int) -> bool:
	if bool(ev.get("once", true)) and SaveSlots.has_flag("event:" + String(ev.get("id", "")), slot):
		return false
	for req in ev.get("requires", []):
		if not SaveSlots.has_flag("event:" + String(req), slot):
			return false
	for flag in ev.get("requires_flags", []):
		if not SaveSlots.has_flag(String(flag), slot):
			return false
	return true


static func has_played(id: String, slot: int = -1) -> bool:
	return SaveSlots.has_flag("event:" + id, slot)


## Pays an event's currency gifts at once, without its messages (a skipped tutorial still hands
## over the crystals it promised). Gifts with a "grant" are still paid only once per save.
static func give_now(id: String) -> void:
	var slot := maxi(SaveSlots.active_slot, 0)
	for ev in events():
		if String(ev.get("id", "")) != id:
			continue
		for step in ev.get("steps", []):
			if step.has("give") or step.has("claim_challenge"):
				_run_step({"give": step.get("give", {}), "grant": step.get("grant", ""), "claim_challenge": step.get("claim_challenge", "")}, slot)


## Cancels every event still running its steps (tests; a future "new game").
static func reset() -> void:
	_generation += 1


static var _generation := 0


static func _run(ev: Dictionary, slot: int) -> void:
	var gen := _generation
	var tree := Engine.get_main_loop() as SceneTree
	for step in ev.get("steps", []):
		var delay := float(step.get("delay", 0.0)) * time_scale
		if delay > 0.0 and tree != null:
			await tree.create_timer(delay, true, false, true).timeout
		if gen != _generation:
			return
		_run_step(step, slot)


static func _run_step(step: Dictionary, slot: int) -> void:
	if step.has("message"):
		var m: Dictionary = step["message"]
		var msg := {"author": String(m.get("author", "")), "text": m.get("text", ""),
			"time": Time.get_datetime_string_from_system().substr(0, 16)}
		ParleyStore.get_store().post(String(m.get("thread", "")), msg, slot)
	if step.has("flag"):
		SaveSlots.set_flag(String(step["flag"]), slot)
	if step.has("give"):  # currency gift, once per save: kept in Meta.grants under "grant"
		var gid := String(step.get("grant", ""))
		if gid == "" or not gid in Meta.grants:
			for cur in step["give"]:
				Meta.add_currency(String(cur), int(step["give"][cur]))
			if gid != "":
				Meta.grants.append(gid)
			Meta.save_game()
	if String(step.get("claim_challenge", "")) != "":  # pays a finished challenge's items now (idempotent)
		QuestBook.claim_challenge(String(step["claim_challenge"]))
	if step.has("tutorial"):
		var t := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Tutorial")
		if t != null:
			t.notify(String(step["tutorial"]))
