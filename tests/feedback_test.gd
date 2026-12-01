extends Node
## Dev feedback notes (F5) test. Writes only to its own temporary folder and the test sandbox.
## Run: godot --headless --path . res://tests/feedback_test.tscn

const MainScript = preload("res://scripts/main.gd")
const FeedbackNotes = preload("res://scripts/dev/feedback_notes.gd")

var main
var failures: PackedStringArray = []
var dir := ""
var pending := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Meta.begin_test_sandbox()
	Meta.reset()
	dir = ProjectSettings.globalize_path("user://test_feedback_%d" % OS.get_process_id())
	pending = "user://test_feedback_pending_%d.json" % OS.get_process_id()
	main = MainScript.new()
	main.no_quit = true
	add_child(main)
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _key(code: Key, ctrl := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.ctrl_pressed = ctrl
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await _frames(1)
	await _frames(1)


func _inbox() -> String:
	var p := dir.path_join("inbox.md")
	return FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else ""


func _run() -> void:
	var fb = main.feedback
	_check(fb != null, "debug builds get the feedback tool")
	if fb == null:
		_finish()
		return
	fb.out_dir = dir
	fb.pending_path = pending
	await _frames(5)
	# On the PC: F5 opens the box with the screen's name; Ctrl+Enter saves.
	await _key(KEY_F5)
	_check(fb.is_open() and get_tree().paused, "F5 opens the note box and pauses")
	_check("PC" in fb._screen_label.text, "it names the screen (%s)" % fb._screen_label.text)
	fb._text.text = "Boot screen feels slow."
	await _key(KEY_ENTER, true)
	_check(not fb.is_open() and not get_tree().paused, "Ctrl+Enter saves and closes")
	_check(fb.notes.size() == 1 and fb.notes[0]["text"] == "Boot screen feels slow.", "the note is kept")
	_check(FileAccess.file_exists(pending), "it is safe in the pending file at once")
	_check(_inbox() == "", "nothing reaches the inbox before the game closes")
	# In a run: the description has the mode, stage and time; Esc cancels and keeps the draft.
	main.start_run()
	await _frames(5)
	main.current.time = 75.0
	await _key(KEY_F5)
	_check(fb.is_open() and "Run - MRL-Survivors" in fb._screen and "01:15" in fb._screen, "in a run it notes mode, stage and time (%s)" % fb._screen)
	fb._text.text = "Bats are too fast"
	await _key(KEY_ESCAPE)
	_check(not fb.is_open() and not get_tree().paused and fb.notes.size() == 1, "Esc cancels without saving")
	_check(main.current.hud.mode == "", "Esc didn't reach the game (no pause menu)")
	main.current.hud.show_pause()
	await _frames(2)
	await _key(KEY_F5)
	_check(fb._text.text == "Bats are too fast", "the draft is still there")
	_check("pause menu open" in fb._screen, "it notes what is open (%s)" % fb._screen)
	await _key(KEY_ENTER, true)
	_check(get_tree().paused, "closing restores the pause the game was in")
	_check(fb.notes.size() == 2, "second note saved")
	# Empty notes aren't saved.
	await _key(KEY_F5)
	await _key(KEY_ENTER, true)
	_check(fb.notes.size() == 2 and not fb.is_open(), "an empty note isn't saved")
	# The side panel: this session's notes, newest first. Click one to edit it (its time and
	# screen stay; the new note's draft is kept), Delete removes one.
	var time0: String = fb.notes[0]["time"]
	var screen0: String = fb.notes[0]["screen"]
	await _key(KEY_F5)
	fb._text.text = "Draft in progress"
	_check(fb._list.get_child_count() == 2 and fb._list.get_child(0).text.contains("Bats") and fb._list.get_child(1).text.contains("Boot"), "the side panel lists this session's notes, newest first")
	fb._list.get_child(1).pressed.emit()  # the first note
	_check(fb.editing == 0 and fb._text.text == "Boot screen feels slow." and "Editing note" in fb._title.text and fb._delete_button.visible and "PC" in fb._screen_label.text,
		"clicking one loads it for editing, with its own screen (%s)" % fb._screen_label.text)
	fb._text.text = "Boot screen feels slow: cut it to 1 s."
	await _key(KEY_ENTER, true)
	_check(fb.is_open() and fb.editing == -1 and fb.notes[0]["text"] == "Boot screen feels slow: cut it to 1 s." and fb._text.text == "Draft in progress", "Save changes updates it and goes back to the draft")
	_check(fb.notes[0]["time"] == time0 and fb.notes[0]["screen"] == screen0, "...keeping its time and screen")
	_check(FileAccess.get_file_as_string(pending).contains("cut it to 1 s"), "the edit is in the pending file at once")
	await _key(KEY_ENTER, true)  # the draft becomes a third note
	_check(fb.notes.size() == 3 and not fb.is_open(), "the draft saves as a new note")
	await _key(KEY_F5)
	fb._list.get_child(0).pressed.emit()  # the newest: the draft
	fb._delete_button.pressed.emit()
	_check(fb.notes.size() == 2 and fb.is_open() and fb.editing == -1 and fb._list.get_child_count() == 2 and not fb._delete_button.visible, "Delete removes the note")
	fb._list.get_child(0).pressed.emit()
	await _key(KEY_ESCAPE)
	await _key(KEY_F5)
	_check(fb.editing == -1 and fb._text.text == "" and fb._title.text == "Feedback note", "after Esc mid-edit, F5 opens on a new note again")
	await _key(KEY_ESCAPE)
	# Closing the game writes them to the inbox.
	fb.flush()
	var text := _inbox()
	print(text)
	_check("Boot screen feels slow: cut it to 1 s." in text and "Bats are too fast" in text and not "Draft in progress" in text, "closing writes every note to inbox.md, as edited (the deleted one isn't there)")
	_check(text.count("Screen: ") == 2 and "Run - MRL-Survivors" in text, "each with its screen")
	_check(not FileAccess.file_exists(pending), "the pending file is cleared")
	# A crash: notes left in the pending file reach the inbox on the next launch.
	var f := FileAccess.open(pending, FileAccess.WRITE)
	f.store_string(JSON.stringify({"dir": dir, "notes": [{"time": "2026-12-01 10:00:00", "screen": "Haven", "text": "Lost note", "shot": ""}]}))
	f = null
	var again = FeedbackNotes.new()
	again.pending_path = pending
	add_child(again)
	await _frames(2)
	text = _inbox()
	_check("Lost note" in text and "recovered" in text and not FileAccess.file_exists(pending), "notes from a crash are recovered into the inbox")
	again.queue_free()
	_finish()


func _finish() -> void:
	get_tree().paused = false
	for f in (DirAccess.get_files_at(dir.path_join("shots")) if DirAccess.dir_exists_absolute(dir.path_join("shots")) else PackedStringArray()):
		DirAccess.remove_absolute(dir.path_join("shots").path_join(f))
	DirAccess.remove_absolute(dir.path_join("shots"))
	DirAccess.remove_absolute(dir.path_join("inbox.md"))
	DirAccess.remove_absolute(dir)
	if main.feedback != null:
		main.feedback.notes = []
		main.feedback.flushed = true  # nothing more goes anywhere
	print("FEEDBACK TEST RESULT: %s" % ("PASS" if failures.is_empty() else "FAIL (%d)" % failures.size()))
	Meta.end_test_sandbox()
	get_tree().quit()
