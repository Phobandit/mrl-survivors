extends RefCounted
## Parley's data: profiles (data/parley/profiles.json) and conversations
## (data/parley/conversations.json), loaded once and shared (ParleyStore.get_store()).
## The UI only reads from here, so new conversations need no code.
##
## Threads: every channel and DM is a thread with an id ("<server>/<channel>" or the DM id)
## and a messages array. Unread = messages beyond the active user's read count, kept per save
## slot by save_slot_manager.gd.
##
## Patch notes: the "patch_notes" channel of the MRL Fanclub server is filled from
## data/patch_notes.json, one message per version (oldest first) by MRL Fanclub Bot, so each new
## build's notes arrive as an unread message.
##
## Mods: profiles with "mod": true are listed under Mod and always shown in pink (MOD_COLOR);
## any other profile that would come out pink is shifted off pink.
##
## Live messages: post(thread_id, {"author": id, "time": "...", "text": ...}) adds a message
## for one user (story events do this); message_posted lets an open Parley window redraw and
## the desktop show a notification. They are kept per save slot (in memory until slots save).

signal message_posted(thread_id: String)

const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const PROFILES_PATH := "res://data/parley/profiles.json"
const CONVERSATIONS_PATH := "res://data/parley/conversations.json"
const PATCH_NOTES_PATH := "res://data/patch_notes.json"
const PATCH_NOTES_THREAD := "haven_hall/patch_notes"  # (the server's id predates its MRL Fanclub name)
const PATCH_BOT := "fanclub_bot"
const MOD_COLOR := Color("ff6fb5")  # = parley_theme.gd MOD_COLOR
const PLAYER := "player"

static var _store = null

var profiles: Dictionary = {}
var servers: Array = []
var dms: Array = []
var threads: Dictionary = {}  # thread id -> {"messages": Array, "name": text, "server": id or "", "with": id or ""}


static func get_store():
	if _store == null:
		_store = load("res://scripts/ui/pc/parley/parley_store.gd").new()
		_store.load_data()
	return _store


## Rereads the data files into the shared store (tests, live editing). The store object stays
## the same, so whatever listens to message_posted keeps listening.
static func reload() -> void:
	if _store != null:
		_store.load_data()


func load_data() -> void:
	profiles = _read_json(PROFILES_PATH)
	profiles.erase("_help")
	var conv := _read_json(CONVERSATIONS_PATH)
	servers = conv.get("servers", [])
	dms = conv.get("dms", [])
	threads.clear()
	for s in servers:
		for cat in s.get("categories", []):
			for ch in cat.get("channels", []):
				threads[thread_id(s, ch)] = {"messages": ch.get("messages", []), "name": ch.get("name", ""), "server": s.get("id", ""), "with": ""}
	for dm in dms:
		threads[String(dm.get("id", ""))] = {"messages": dm.get("messages", []), "name": "", "server": "", "with": dm.get("with", "")}
	if threads.has(PATCH_NOTES_THREAD):
		threads[PATCH_NOTES_THREAD]["messages"] = patch_note_messages()


## data/patch_notes.json as channel messages, oldest version first: "v0.1.6" then a line per note.
func patch_note_messages() -> Array:
	var data := _read_json(PATCH_NOTES_PATH)
	var out: Array = []
	var versions: Array = data.get("versions", [])
	for i in range(versions.size() - 1, -1, -1):
		var v: Dictionary = versions[i]
		var text := {}
		var notes = v.get("notes", {})
		for lang in (notes.keys() if notes is Dictionary else []):
			var lines: PackedStringArray = ["v%s" % v.get("version", "?")]
			for n in notes[lang]:
				lines.append("• " + String(n))
			text[lang] = "\n".join(lines)
		out.append({"author": PATCH_BOT, "time": "%sT12:00" % v.get("date", "2026-01-01"), "text": text})
	return out


## Pink-ish hues are kept for mods.
static func is_pink(c: Color) -> bool:
	return c.s > 0.2 and (c.h >= 0.83 or c.h < 0.005)


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Parley: could not open %s" % path)
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if not data is Dictionary:
		push_error("Parley: %s is not valid JSON" % path)
		return {}
	return data


static func thread_id(server: Dictionary, channel: Dictionary) -> String:
	return "%s/%s" % [server.get("id", ""), channel.get("id", "")]


## Picks the current language from a data text field: plain text, or {"en": ..., "zh_CN": ...}.
static func text(v) -> String:
	if v is Dictionary:
		if v.has(Loc.language):
			return String(v[Loc.language])
		if v.has("en"):
			return String(v["en"])
		return String(v.values()[0]) if not v.is_empty() else ""
	return str(v) if v != null else ""


## A profile with everything filled in: name, color, status, avatar, hero ("" if none).
func profile(id: String) -> Dictionary:
	if id == PLAYER:
		return {"id": id, "name": SaveSlots.display_name(), "color": Color("8fb6ff"),
			"status": "online", "avatar": "", "hero": "", "mod": false}
	var p: Dictionary = profiles.get(id, {})
	var avatar := String(p.get("avatar", ""))
	var hero := avatar.substr(5) if avatar.begins_with("hero:") else ""
	var hd: Dictionary = GameData.HEROES.get(hero, {})
	var shown := text(p["name"]) if p.has("name") else String(hd.get("name", id.capitalize()))
	var color: Color = Color(String(p["color"])) if p.has("color") else hd.get("color", Color("b5bac1"))
	var mod := bool(p.get("mod", false))
	if mod:
		color = MOD_COLOR
	elif is_pink(color):
		color = Color.from_hsv(0.04, color.s, color.v)  # (give it a color of its own in profiles.json)
	return {"id": id, "name": shown, "color": color, "status": String(p.get("status", "offline")),
		"avatar": avatar, "hero": hero, "mod": mod}


## A thread's messages: the data file's, then the ones that arrived during play for the
## active user (story events).
func messages(tid: String) -> Array:
	var out: Array = threads.get(tid, {}).get("messages", []).duplicate()
	for p in SaveSlots.posted_messages():
		if p[0] == tid:
			out.append(p[1])
	return out


## What a thread is: {"server": id or "", "with": profile id or "", "name": text}. Threads that
## only exist because a message arrived during play are DMs with that message's author.
func thread_info(tid: String) -> Dictionary:
	if threads.has(tid):
		return threads[tid]
	for p in SaveSlots.posted_messages():
		if p[0] == tid:
			return {"server": "", "with": String(p[1].get("author", "")), "name": ""}
	return {}


func has_thread(tid: String) -> bool:
	return not thread_info(tid).is_empty()


## The active user's DMs, most recent conversation first: [{"id", "with"}].
func dm_list() -> Array:
	var out: Array = []
	var seen := {}
	for dm in dms:
		out.append({"id": String(dm.get("id", "")), "with": String(dm.get("with", ""))})
		seen[String(dm.get("id", ""))] = true
	for p in SaveSlots.posted_messages():
		if not threads.has(p[0]) and not seen.has(p[0]):
			seen[p[0]] = true
			out.append({"id": p[0], "with": String(p[1].get("author", ""))})
	var last := {}
	for d in out:
		var m := messages(d["id"])
		last[d["id"]] = String(m.back().get("time", "")) if not m.is_empty() else ""
	out.sort_custom(func(a, b): return last[a["id"]] > last[b["id"]])
	return out


func unread(tid: String) -> int:
	return maxi(0, messages(tid).size() - SaveSlots.read_count(tid))


func mark_read(tid: String) -> void:
	SaveSlots.mark_read(tid, messages(tid).size())


func server_unread(server: Dictionary) -> int:
	var n := 0
	for cat in server.get("categories", []):
		for ch in cat.get("channels", []):
			n += unread(thread_id(server, ch))
	return n


func dm_unread() -> int:
	var n := 0
	for dm in dm_list():
		n += unread(dm["id"])
	return n


## A message arrives (story events, see scripts/story/story_director.gd). It is kept for that
## user (slot, default the active one) and announced with message_posted when that user is
## logged in. A thread that doesn't exist yet becomes a DM with the author.
func post(tid: String, message: Dictionary, slot: int = -1) -> void:
	var s := slot if slot >= 0 else maxi(SaveSlots.active_slot, 0)
	SaveSlots.add_posted(tid, message, s)
	if s == maxi(SaveSlots.active_slot, 0):
		message_posted.emit(tid)
