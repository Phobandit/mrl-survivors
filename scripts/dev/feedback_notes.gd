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
##
## The side panel lists this session's notes (feedback 2026-12-01): click one to edit its text
## (its time, screen and screenshot stay), then Save changes, or Delete it; New note goes back
## to the note being written, whose draft is kept meanwhile.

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
var _title: Label
var _list: VBoxContainer   # the side panel: this session's notes
var _save_button: Button
var _delete_button: Button
var _new_button: Button
var editing := -1          # index in notes being edited, -1 = writing a new note
var _draft := ""           # the new note's text, kept while an old one is edited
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
	panel.offset_left = -540
	panel.offset_right = 540
	panel.offset_top = -210
	panel.offset_bottom = 210
	_box.add_child(panel)
	var cols := UI.hbox(14)
	panel.add_child(cols)
	# Side panel: this session's notes, newest first
	var side := UI.vbox(6)
	side.custom_minimum_size.x = 330
	cols.add_child(side)
	var side_title := UI.label("This session", 16, Color("9fc2ff"))
	side_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	side.add_child(side_title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(scroll)
	_list = UI.vbox(4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_new_button = UI.button("+ New note", 14, Color("2f6f8f"))
	_new_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_new_button.custom_minimum_size.y = 34
	_new_button.focus_mode = Control.FOCUS_NONE
	_new_button.pressed.connect(new_note)
	side.add_child(_new_button)
	cols.add_child(VSeparator.new())
	var v := UI.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(v)
	var head := UI.hbox(10)
	v.add_child(head)
	_title = UI.label("Feedback note", 22, Color("5fe08a"))
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # a dev tool: English only
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_count_label = UI.label("", 13, UI.MUTED)
	_count_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.add_child(_count_label)
	_screen_label = UI.wrap_label("", 13, Color("9fc2ff"))
	_screen_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_screen_label.custom_minimum_size.x = 620
	v.add_child(_screen_label)
	_text = TextEdit.new()
	_text.custom_minimum_size = Vector2(620, 250)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.placeholder_text = "What should change here? (Ctrl+Enter saves, Esc cancels)"
	_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_text.add_theme_font_size_override("font_size", 16)
	v.add_child(_text)
	var row := UI.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	_delete_button = UI.button("Delete note", 15, Color("8a3b3b"))
	_delete_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_delete_button.custom_minimum_size = Vector2(130, 38)
	_delete_button.focus_mode = Control.FOCUS_NONE
	_delete_button.pressed.connect(delete_note)
	row.add_child(_delete_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var cancel := UI.button("Cancel", 15, Color("6b3d3d"))
	cancel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	cancel.custom_minimum_size = Vector2(120, 38)
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.pressed.connect(close)
	row.add_child(cancel)
	_save_button = UI.button("Save note  (Ctrl+Enter)", 15, Color("2f8f6a"))
	_save_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_save_button.custom_minimum_size = Vector2(240, 38)
	_save_button.focus_mode = Control.FOCUS_NONE
	_save_button.pressed.connect(save_note)
	row.add_child(_save_button)


## F5: grabs the screen as it is, then shows the box with the screen's description.
func open() -> void:
	if is_open():
		return
	_shot = null
	if DisplayServer.get_name() != "headless":  # (headless tests have no picture to grab)
		var tex := get_viewport().get_texture()
		_shot = tex.get_image() if tex != null else null
	_screen = describe_screen()
	editing = -1
	_show_mode()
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
	if editing >= 0:  # back to the new note's draft next time
		editing = -1
		_text.text = _draft
	remove_from_group("dev_overlay")
	_text.release_focus()
	get_tree().paused = _was_paused
	_shot = null


func save_note() -> void:
	var body := _text.text.strip_edges()
	if editing >= 0:  # an earlier note: its text changes, the box stays open on the new note
		if body != "":
			notes[editing]["text"] = body
			_save_pending()
			Sfx.play("click")
		new_note()
		return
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
	_draft = ""
	close()
	Sfx.play("click")


## Side panel: loads note i into the editor (the new note's draft is kept meanwhile).
func edit_note(i: int) -> void:
	if i < 0 or i >= notes.size():
		return
	if editing < 0:
		_draft = _text.text
	editing = i
	_text.text = String(notes[i]["text"])
	_show_mode()


## Back to writing a new note (its draft as it was).
func new_note() -> void:
	if editing >= 0:
		editing = -1
		_text.text = _draft
	_show_mode()


## Deletes the note being edited (and its screenshot).
func delete_note() -> void:
	if editing < 0 or editing >= notes.size():
		return
	var shot := String(notes[editing].get("shot", ""))
	if shot != "" and FileAccess.file_exists(_dir().path_join(shot)):
		DirAccess.remove_absolute(_dir().path_join(shot))
	notes.remove_at(editing)
	_save_pending()
	editing = -1
	_text.text = _draft
	Sfx.play("click")
	_show_mode()


## Title, screen line, buttons and the side list for the current mode (new note or editing).
func _show_mode() -> void:
	var n: Dictionary = notes[editing] if editing >= 0 else {}
	_title.text = "Editing note from %s" % String(n["time"]).substr(11) if editing >= 0 else "Feedback note"
	_screen_label.text = "Screen: " + (String(n["screen"]) if editing >= 0 else _screen)
	_count_label.text = "%d this session" % notes.size()
	_save_button.text = "Save changes  (Ctrl+Enter)" if editing >= 0 else "Save note  (Ctrl+Enter)"
	_delete_button.visible = editing >= 0
	_new_button.visible = editing >= 0
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	if notes.is_empty():
		var none := UI.wrap_label("No notes yet this session.", 13, UI.MUTED)
		none.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_list.add_child(none)
	for i in range(notes.size() - 1, -1, -1):  # newest first
		var note: Dictionary = notes[i]
		var b := Button.new()
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(316, 46)
		var first := String(note["text"]).split("\n")[0]
		b.text = "%s   %s\n%s" % [String(note["time"]).substr(11, 5), first, String(note["screen"]).split(" - ")[0]]
		b.add_theme_font_size_override("font_size", 12)
		var on := i == editing
		b.add_theme_stylebox_override("normal", UI.style(Color("1d3a2c") if on else Color(0.1, 0.11, 0.17), Color("5fe08a") if on else Color(1, 1, 1, 0.08), 6, 1, 6.0))
		b.add_theme_stylebox_override("hover", UI.style(Color(0.14, 0.16, 0.24), Color("5fe08a"), 6, 1, 6.0))
		b.tooltip_text = String(note["text"])
		b.pressed.connect(edit_note.bind(i))
		_list.add_child(b)
	_text.grab_focus()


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
