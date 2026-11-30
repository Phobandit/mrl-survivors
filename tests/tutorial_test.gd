extends Node
## Tutorial test: plays the whole new-player tutorial (scripts/story/tutorial.gd) on a fresh
## save with real mouse and key events, and checks that clicks and keys away from the
## highlighted control are swallowed. Never touches the real save (test sandbox).
## Run: godot --headless --path . res://tests/tutorial_test.tscn

const MainScript = preload("res://scripts/main.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const StoryDirector = preload("res://scripts/story/story_director.gd")
const ParleyStore = preload("res://scripts/ui/pc/parley/parley_store.gd")
const ParleyWindow = preload("res://scripts/ui/pc/parley/parley_window.gd")
const ParlorWindow = preload("res://scripts/ui/pc/parlor/parlor_window.gd")
const RunSetup = preload("res://scripts/ui/run_setup.gd")
const World = preload("res://scripts/run/world.gd")

var main
var failures: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Meta.begin_test_sandbox()
	Meta.reset()
	Meta.no_tutorial = false  # the one test that wants it
	StoryDirector.time_scale = 0.05
	SaveSlots.clear_app_state()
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


## Waits (up to `secs`) for the tutorial to reach step `id`.
func _wait_step(id: String, secs: float = 5.0) -> bool:
	var t := 0.0
	while Tutorial.step_id() != id and t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
	await _frames(3)  # the overlay picks up the target
	return Tutorial.step_id() == id


## Feeds an event through Input, as the OS would.
func _send(ev: InputEvent) -> void:
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## A click (or double-click) on a control. Headless Godot does no mouse picking, so the click is
## put to the tutorial's filter (Tutorial.lets_click, what _input uses) at the control's centre;
## if it would get through, the control does what a real click does.
func _click_control(c: Control, double := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.double_click = double
	ev.position = c.get_global_rect().get_center()
	if Tutorial.lets_click(ev):
		if c.has_method("tutorial_activate"):  # the chat notification
			c.tutorial_activate()
		elif c.has_method("open"):  # a desktop icon
			if double:
				c.open()
		elif c is BaseButton and not c.disabled:
			c.pressed.emit()
	await _frames(3)


## A real key press (Enter for ui_accept, Esc for ui_cancel), as a player would send it.
func _key(action: String) -> void:
	var code: Key = KEY_ENTER if action == "ui_accept" else KEY_ESCAPE
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		_send(ev)
		await _frames(1)
	await _frames(2)


func _desktop():
	return get_tree().get_first_node_in_group("pc_desktop")


func _icon(app_id: String) -> Control:
	for i in _desktop().icons:
		if i.app["id"] == app_id:
			return i
	return null


func _run() -> void:
	_check(Meta.crystals == 0 and Meta.tokens.values().all(func(v): return int(v) == 0), "fresh save has no currency (crystals %d, tokens %s)" % [Meta.crystals, Meta.tokens])
	_check(Tutorial.is_active() and Meta.tutorial == "yukiko", "fresh save starts the tutorial")

	SaveSlots.log_in(0, "Tutee")
	main.show_pc("desktop")
	await _frames(5)
	_check(Tutorial.step_id() == "yukiko", "desktop plays Yukiko's messages")
	# While the messages arrive, the desktop ignores clicks.
	await _click_control(_icon("haven"), true)
	_check(_desktop() != null and main.current.page == _desktop(), "clicks are swallowed while Yukiko writes")

	_check(await _wait_step("parley_icon"), "info step: the Parley icon")
	var store = ParleyStore.get_store()
	_check(store.messages("dm_yukiko").size() == 3, "Yukiko sent 3 messages (%d)" % store.messages("dm_yukiko").size())
	await _click_control(_icon("parley"), true)
	_check(_desktop().window == null, "info step: double-clicking the highlighted Parley icon does nothing")
	await _click_control(_icon("haven"), true)
	_check(_desktop() != null, "info step: other icons are blocked")
	await _key("ui_accept")  # the bubble's Got it has focus
	_check(await _wait_step("yukiko_toast"), "Got it moves on to the notification")

	var toast = _desktop().toast
	await _frames(30)
	_check(toast.visible and toast.thread_id == "dm_yukiko", "Yukiko's notification is up")
	await get_tree().create_timer(5.0).timeout  # longer than a normal notification lasts
	_check(toast.visible and toast.modulate.a > 0.9, "the notification stays up during the tutorial")
	await _key("ui_cancel")
	_check(not _desktop().start_menu.visible, "Esc is swallowed (no Start menu)")
	_check(not Tutorial._bubble.get_global_rect().intersects(toast.get_global_rect()), "the hint bubble doesn't cover the notification")
	await _click_control(toast)
	_check(_desktop().window != null and _desktop().window.get_script() == ParleyWindow and _desktop().window.thread == "dm_yukiko",
		"clicking the notification opens Parley on Yukiko's DM")

	# Reading: the messages are lit (not dimmed), the X is blocked, and Got it waits for the last
	# message before it can be pressed.
	_check(await _wait_step("yukiko_read"), "step: read Yukiko's messages")
	var msgs: Control = Tutorial._target
	_check(msgs != null and msgs.get_meta("tutorial_id") == "parley_messages", "the highlight is on the messages")
	_check(Tutorial._bubble_ok.disabled, "Got it waits while Yukiko is still writing")
	_check(not Tutorial._bubble.get_global_rect().intersects(msgs.get_global_rect()), "the hint bubble doesn't cover the messages")
	var x0: Control = _desktop().window.find_children("*", "Button", true, false).filter(func(b): return b.get_meta("tutorial_id", "") == "window_close")[0]
	await _click_control(x0)
	_check(_desktop().window != null, "the X is blocked while reading")
	await get_tree().create_timer(0.5).timeout
	_check(store.messages("dm_yukiko").size() == 5, "Yukiko's DM follow-up arrived (%d)" % store.messages("dm_yukiko").size())
	_check(not Tutorial._bubble_ok.disabled, "Got it is ready once every message is in")
	await _key("ui_accept")
	_check(await _wait_step("yukiko_close"), "Got it moves on to closing Parley")
	await _key("ui_cancel")
	_check(_desktop().window != null, "Esc can't close Parley here")
	var x: Control = Tutorial._target
	_check(x != null and x.get_meta("tutorial_id") == "window_close", "the highlight is on the window's X")
	await _click_control(x)
	_check(_desktop().window == null, "X closes Parley")

	_check(await _wait_step("survivors"), "step: open MRL-Survivors")
	await _click_control(_icon("parlor"), true)
	_check(_desktop() != null and _desktop().window == null, "other apps stay closed")
	await _click_control(_icon("survivors"), true)
	await _frames(3)
	_check(main.current.get_script() == RunSetup, "double-click opens Start Run")

	_check(await _wait_step("start_run"), "step: Start Run")
	await _key("ui_cancel")
	_check(main.current.get_script() == RunSetup, "Esc (Exit Program) is swallowed")
	await _click_control(main.current.start_button)
	_check(main.current.get_script() == World, "Start Run starts the run")
	_check(await _wait_step("first_run"), "step: the first run (no overlay)")
	_check(not Tutorial._overlay.visible, "nothing blocks the run")
	await _frames(10)
	var before := Meta.crystals
	main.current.abandon_run()
	_check(await _wait_step("exit_program"), "the run's end moves on to Exit Program")
	main.show_run_setup()  # the results panel's Back to Start Run
	await _frames(5)
	_check(main.current.get_script() == RunSetup and Tutorial._target == main.current.exit_button, "Start Run highlights Exit Program")
	await _click_control(main.current.start_button)
	_check(main.current.get_script() == RunSetup, "Start Run is blocked now")
	await _click_control(main.current.exit_button)
	await _frames(5)
	_check(_desktop() != null, "Exit Program returns to the desktop")

	_check(await _wait_step("abby_toast"), "Abby's messages, then her notification (%s)" % Tutorial.step_id())
	_check(Meta.crystals == before + 900, "Abby gave 900 crystals (%d -> %d)" % [before, Meta.crystals])
	await _click_control(_desktop().toast)
	_check(await _wait_step("abby_read"), "notification opens Abby's DM, messages lit")
	await get_tree().create_timer(0.4).timeout
	_check(not Tutorial._bubble_ok.disabled and store.messages("dm_abby").size() == 4, "Abby's last message is in, Got it ready")
	await _key("ui_accept")
	_check(await _wait_step("abby_close"), "then close Parley")
	await _click_control(Tutorial._target)
	_check(await _wait_step("parlor"), "step: open The Royal Parlor")
	await _click_control(_icon("parlor"), true)
	_check(_desktop().window != null and _desktop().window.get_script() == ParlorWindow, "Royal Parlor opens")
	_check(await _wait_step("box_tab"), "step: Mystery Boxes tab")
	var parlor = _desktop().window
	await _click_control(parlor.nav_buttons["hero"])
	_check(parlor.tab == "featured", "other tabs are blocked")
	await _click_control(parlor.nav_buttons["relic"])
	_check(parlor.tab == "relic", "Mystery Boxes tab opens")
	_check(await _wait_step("box_x10"), "step: Open x10")
	_check(String(Tutorial._target.get_meta("tutorial_id")) == "pull:relic_common:10", "the highlight is on the Common Mystery Box x10")
	var toys_before := 0
	for id in Meta.relics:
		toys_before += int(Meta.relics[id])
	await _click_control(Tutorial._target)
	_check(Meta.total_pulls == 10, "x10 opened (%d pulls)" % Meta.total_pulls)
	_check(await _wait_step("box_done"), "step: Done")
	await _click_control(Tutorial._target)
	await _frames(3)
	_check(not Tutorial.is_active() and Meta.tutorial == "done", "tutorial finished")
	await get_tree().create_timer(0.3).timeout
	_check(store.messages("dm_abby").size() == 5, "Abby's closing message arrived (%d)" % store.messages("dm_abby").size())
	await _click_control(_icon("haven"), true)
	_check(main.current.get_script() != main.PcScreen, "after the tutorial the desktop is free again")

	# Users: the chat history, read state and story flags are saved in the user's own file, so a
	# restart (reloading the file) keeps them; another user has none of it; switching back
	# brings it all back.
	var read_before := SaveSlots.read_count("dm_yukiko")
	Meta.use_slot(0)  # as a restart would: everything comes from the file
	_check(store.messages("dm_abby").size() == 5 and SaveSlots.has_flag("event:tutorial_done") and SaveSlots.read_count("dm_yukiko") == read_before and read_before > 0,
		"chat, read state and story flags survive a reload (%d msgs, read %d)" % [store.messages("dm_abby").size(), SaveSlots.read_count("dm_yukiko")])
	var me := Meta.profile_name
	SaveSlots.log_off()
	SaveSlots.log_in(1, "  Second   User ")
	_check(Meta.profile_name == "Second User" and store.messages("dm_abby").is_empty() and not SaveSlots.has_flag("event:tutorial_done") and Meta.crystals == 0 and Meta.tutorial == "yukiko",
		"a second user starts fresh, with their own name and no chat")
	SaveSlots.log_off()
	SaveSlots.log_in(0)
	_check(store.messages("dm_abby").size() == 5 and Meta.tutorial == "done" and Meta.profile_name == me, "back to the first user: all of it is still there")

	# A save from before the tutorial skips it; a restart resumes from the checkpoint.
	Meta.tutorial = "parlor"
	Tutorial._resume()
	_check(Tutorial.step_id() == "parlor", "resumes from a saved checkpoint")
	Tutorial.skip()
	_check(not Tutorial.is_active(), "skip ends it")

	StoryDirector.time_scale = 1.0
	StoryDirector.reset()
	SaveSlots.clear_app_state()
	Meta.no_tutorial = true
	Meta.end_test_sandbox()
	print("TUTORIAL TEST RESULT: %s" % ("PASS" if failures.is_empty() else "FAIL (%d)" % failures.size()))
	get_tree().quit()
