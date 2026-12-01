extends CanvasLayer
## Dev feedback notes (debug builds only; Main adds it). F5 on any screen opens a small note box
## (the game pauses while it's open). Each note records when it was written, which screen was
## showing (and what was open on it) and a screenshot of that moment. When the game closes, the
## session's notes are appended to feedback/inbox.md in the project folder, which Claude reads and
## turns into the to-do list in feedback/TODO.md.
##
## Nothing is lost if the game crashes: every note is also kept in user://feedback_pending.json
## until it reaches the inbox, and a later launch moves anything left there into the inbox.
##
## Keys while the box is open: Ctrl+Enter saves, Esc cancels (the draft is kept for next time),
## F5 closes it too (keeping the draft).

const UI = preload("res://scripts/ui/ui.gd")
const PENDING_PATH := "user://feedback_pending.json"

var main
var out_dir := ""        # where inbox.md and shots/ go; "" = the default (see _default_dir)
var pending_path := PENDING_PATH
var notes: Array = []    # this session's notes not yet in the inbox: {"time", "screen", "text", "shot"}
var total := 0           # notes written this session
var flushed := false
var _box: Control
var _text: TextEdit
var _screen_label: Label
var _count_label: Label
var _shot: Image = null  # the screen as it was when F5 was pressed
var _screen := ""
var _was_paused := false


func _ready() -> void:
	layer = 110  # above the debug panel and the tutorial
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_recover()


## The project folder's feedback/ when running from the editor; user://feedback/ otherwise
## (an exported build can't write next to its own files).
func _default_dir() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://feedback")
	return ProjectSettings.globalize_path("user://feedback")


func _dir() -> String:
	return out_dir if out_dir != "" else _default_dir()


func is_open() -> bool:
	return _box.visible


# --- The note box ---------------------------------------------------------------------------

func _build() -> void:
	_box = Control.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.visible = false
	add_child(_box)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # the game underneath takes no clicks
	dim.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: _text.grab_focus())
	_box.add_child(dim)
	var panel := UI.panel(Color(0.06, 0.07, 0.11, 0.97), Color("5fe08a"))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_top = -190
	panel.offset_bottom = 190
	_box.add_child(panel)
	var v := UI.vbox(8)
	panel.add_child(v)
	var head := UI.hbox(10)
	v.add_child(head)
	var title := UI.label("Feedback note", 22, Color("5fe08a"))
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # a dev tool: English only
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_count_label = UI.label("", 13, UI.MUTED)
	_count_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.add_child(_count_label)
	_screen_label = UI.wrap_label("", 13, Color("9fc2ff"))
	_screen_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_screen_label.custom_minimum_size.x = 620
	v.add_child(_screen_label)
	_text = TextEdit.new()
	_text.custom_minimum_size = Vector2(620, 220)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.placeholder_text = "What should change here? (Ctrl+Enter saves, Esc cancels)"
	_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_text.add_theme_font_size_override("font_size", 16)
	v.add_child(_text)
	var row := UI.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	var cancel := UI.button("Cancel", 15, Color("6b3d3d"))
	cancel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	cancel.custom_minimum_size = Vector2(120, 38)
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.pressed.connect(close)
	row.add_child(cancel)
	var save := UI.button("Save note  (Ctrl+Enter)", 15, Color("2f8f6a"))
	save.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	save.custom_minimum_size = Vector2(220, 38)
	save.focus_mode = Control.FOCUS_NONE
	save.pressed.connect(save_note)
	row.add_child(save)


## F5: grabs the screen as it is, then shows the box with the screen's description.
func open() -> void:
	if is_open():
		return
	_shot = null
	if DisplayServer.get_name() != "headless":  # (headless tests have no picture to grab)
		var tex := get_viewport().get_texture()
		_shot = tex.get_image() if tex != null else null
	_screen = describe_screen()
	_screen_label.text = "Screen: " + _screen
	_count_label.text = "%d this session" % total
	_was_paused = get_tree().paused
	get_tree().paused = true
	_box.visible = true
	add_to_group("dev_overlay")  # the tutorial lets keys and clicks through while it's open
	_text.grab_focus()
	_text.set_caret_line(_text.get_line_count() - 1)
	_text.set_caret_column(_text.get_line(_text.get_line_count() - 1).length())


## Hides the box (the draft stays for next time) and restores the pause state.
func close() -> void:
	if not is_open():
		return
	_box.visible = false
	remove_from_group("dev_overlay")
	_text.release_focus()
	get_tree().paused = _was_paused
	_shot = null


func save_note() -> void:
	var body := _text.text.strip_edges()
	if body == "":
		close()
		return
	var stamp := Time.get_datetime_string_from_system(false, true)  # "YYYY-MM-DD HH:MM:SS"
	var shot_name := ""
	if _shot != null:
		var d := _dir().path_join("shots")
		DirAccess.make_dir_recursive_absolute(d)
		shot_name = "shots/%s.png" % stamp.replace(":", "").replace(" ", "_")
		if _shot.save_png(_dir().path_join(shot_name)) != OK:
			shot_name = ""
	notes.append({"time": stamp, "screen": _screen, "text": body, "shot": shot_name})
	total += 1
	_save_pending()
	_text.text = ""
	close()
	Sfx.play("click")


# --- What's on screen -------------------------------------------------------------------------

## A short description of the screen and anything open on it, e.g.
## "Run - Test Lab, Moonlit Meadow, 03:12, level 5 - level-up menu open".
func describe_screen() -> String:
	if main == null or main.current == null:
		return "(no screen)"
	var cur = main.current
	var scr: String = String(cur.get_script().resource_path.get_file().get_basename()) if cur.get_script() != null else String(cur.name)
	var parts: PackedStringArray = []
	match scr:
		"world":
			var mode_name: String = GameData.GAME_MODES.get(cur.game_mode, {}).get("name", cur.game_mode)
			parts.append("Run - %s, %s, %s, level %d" % [mode_name, cur.stage.get("name", cur.stage_id), _fmt(cur.time), cur.player.level if cur.player != null else 0])
			var hm := String(cur.hud.mode) if cur.hud != null else ""
			if hm != "":
				parts.append({"level": "level-up menu open", "trait": "weapon trait choice open", "reward": "chest reward window open",
					"pause": "pause menu open", "end": "results screen"}.get(hm, hm + " open"))
			if cur.hud != null and cur.hud.minimap != null and cur.hud.minimap.open:
				parts.append("map open")
			if cur.boss_spawned:
				parts.append("boss fight")
			var site = cur.events.live_site() if cur.events != null else null
			if site != null:
				parts.append("event %s (%s)" % [site.title(), site.state])
			if cur.camps != null:
				var c = cur.camps.camp_at(cur.player.position, GameData.CAMP_ALERT_PAD)
				if c != null:
					parts.append("at a %s (%s)" % [c.title(), c.state])
		"pc_screen":
			var page = cur.page
			var page_name: String = String(page.get_script().resource_path.get_file().get_basename()) if page != null and page.get_script() != null else "?"
			parts.append("PC - " + page_name.trim_prefix("pc_"))
			var win = page.get("window") if page != null else null
			if win != null and is_instance_valid(win):
				parts.append("window: " + String(win.get("title")))
		"town_screen":
			parts.append("Haven")
			if String(cur.get("open_id")) != "":
				parts.append("panel: " + String(cur.open_id))
		"run_setup":
			parts.append("Run setup - " + String(GameData.GAME_MODES.get(main.game_mode, {}).get("name", main.game_mode)))
		_:
			parts.append(scr.replace("_", " ").capitalize())
	if main.debug_menu != null:
		parts.append("debug menu open")
	if Tutorial.is_active():
		parts.append("tutorial step " + Tutorial.step_id())
	parts.append("language " + Loc.language)
	return " - ".join(parts)


func _fmt(t: float) -> String:
	return UI.fmt_time(t)


# --- Keys ---------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	if event.keycode == KEY_F5 and not event.echo:
		get_viewport().set_input_as_handled()
		if is_open():
			close()
		else:
			open()
		return
	if not is_open():
		return
	if event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and event.ctrl_pressed:
		get_viewport().set_input_as_handled()
		save_note()


# --- Writing it out -----------------------------------------------------------------------------

func _save_pending() -> void:
	var f := FileAccess.open(pending_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"dir": _dir(), "notes": notes}, "\t"))


## A crash or a killed game left notes behind: they go to the inbox now.
func _recover() -> void:
	if not FileAccess.file_exists(pending_path):
		return
	var f := FileAccess.open(pending_path, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f != null else null
	f = null
	if data is Dictionary and data.get("notes", []) is Array and not data["notes"].is_empty():
		_append(String(data.get("dir", _dir())), data["notes"], "recovered after the game closed unexpectedly")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pending_path))


## Appends this session's notes to the inbox (once; called when the game closes).
func flush() -> void:
	if flushed:
		return
	flushed = true
	if not notes.is_empty():
		_append(_dir(), notes, "")
		notes = []
	if FileAccess.file_exists(pending_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(pending_path))


func _append(dir: String, list: Array, why: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("inbox.md")
	var is_new := not FileAccess.file_exists(path)
	var f := FileAccess.open(path, FileAccess.READ_WRITE if not is_new else FileAccess.WRITE)
	if f == null:
		push_error("Feedback: could not write %s" % path)
		return
	f.seek_end()
	var out := ""
	if is_new:
		out += "# Feedback inbox\n\nNotes written in-game with F5 (scripts/dev/feedback_notes.gd), newest session last. Claude moves them into TODO.md.\n"
	out += "\n## Session %s%s\n\n" % [Time.get_datetime_string_from_system(false, true), "  (%s)" % why if why != "" else ""]
	for n in list:
		out += "- [%s] %s\n  Screen: %s\n" % [String(n.get("time", "")).substr(11), String(n.get("text", "")).replace("\n", "\n  "), n.get("screen", "")]
		if String(n.get("shot", "")) != "":
			out += "  Screenshot: %s\n" % n["shot"]
	f.store_string(out)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush()


func _exit_tree() -> void:
	flush()  # Shut Down, the window's X, or anything else that ends the game
