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
	Meta.tutorials_off = false  # (whatever this PC's real settings say; the sandbox keeps it from saving there)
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


## Esc's skip prompt: Skip moves on to the next part, Skip with "Turn off all tutorials" ends
## it and turns tutorials off on this PC (new users then skip it, gift included), and Settings
## turns them back on.
func _skip_prompt() -> void:
	var store = ParleyStore.get_store()
	SaveSlots.log_off()
	SaveSlots.log_in(2, "Skipper")
	main.show_pc("desktop")
	await _frames(5)
	_check(Tutorial.step_id() == "yukiko", "a new user starts the tutorial")
	await _key("ui_cancel")
	_check(Tutorial.is_asking(), "Esc while Yukiko writes asks to skip")
	await _click_control(Tutorial._ask_skip)
	_check(not Tutorial.is_asking() and Tutorial.step_id() == "abby" and Meta.tutorial == "abby", "Skip jumps to Abby's part (%s)" % Tutorial.step_id())
	await get_tree().create_timer(0.6).timeout
	_check(store.messages("dm_yukiko").size() < 5, "Yukiko's skipped messages stop (%d)" % store.messages("dm_yukiko").size())
	_check(await _wait_step("abby_toast"), "Abby's part plays on")
	var crystals := Meta.crystals
	_check(crystals == 1000, "Abby's gift arrived as usual (%d)" % crystals)
	await _key("ui_cancel")
	_check(Tutorial.is_asking() and "Abby" in Tutorial._ask_text.text, "the prompt names Abby's part")
	Tutorial._ask_all.button_pressed = true
	_check(Tutorial._ask_skip.text == Loc.t("Skip all"), "ticking all-off turns Skip into Skip all")
	await _click_control(Tutorial._ask_skip)
	_check(not Tutorial.is_active() and Meta.tutorial == "done" and Meta.tutorials_off, "Skip all ends it and turns tutorials off")
	_check(Meta.crystals == crystals, "Abby's gift isn't paid twice (%d)" % Meta.crystals)
	await get_tree().create_timer(2.0).timeout
	_check(store.messages("dm_abby").size() == 3, "no wrap-up message after a skip (%d)" % store.messages("dm_abby").size())
	var f := FileAccess.open(Meta.save_path, FileAccess.READ)
	_check(f != null and bool(JSON.parse_string(f.get_as_text()).get("tutorials_off", false)), "the setting is saved in this user's own save")
	f = null
	var sf := FileAccess.open(Meta.SETTINGS_PATH, FileAccess.READ)
	_check(sf == null or not JSON.parse_string(sf.get_as_text()).has("tutorials_off"), "...not in the PC-wide settings")
	sf = null
	var gift := Meta.find_item(Meta.free_armor_uid())
	_check(Meta.free_armor_claimed() and gift.get("slot", "") == "body", "Skip all still gives Daisy's free Body Armor")
	await _click_control(_icon("survivors"), true)
	_check(main.current.get_script() != main.PcScreen, "nothing blocks once it's off")
	# A reset (deleted and re-created) user starts over: tutorials on, no currency.
	main.show_pc("desktop")
	await _frames(3)
	SaveSlots.log_off()
	SaveSlots.delete_user(2)
	SaveSlots.log_in(2, "Newbie")
	await _frames(3)
	_check(Tutorial.is_active() and Tutorial.step_id() == "yukiko" and not Meta.tutorials_off and Meta.crystals == 0, "a reset user gets the tutorial again, with 0 crystals (%d)" % Meta.crystals)
	# Settings: this user's checkbox. Off mid-tutorial skips the rest (gifts paid); back on again.
	_desktop().open_settings()
	await _frames(3)
	var win = _desktop().window
	if win != null and "tutorials_check" in win:
		_check(win.tutorials_check.button_pressed, "Settings shows tutorials as on")
		win.tutorials_check.button_pressed = false
		await _frames(2)
		_check(not Tutorial.is_active() and Meta.tutorials_off and Meta.crystals == 1000, "Settings turns them off for this user: the rest is skipped, gifts paid (%d)" % Meta.crystals)
		win.tutorials_check.button_pressed = true
		_check(not Meta.tutorials_off, "...and back on")
	else:
		_check(false, "Settings window opens")
	Meta.tutorials_off = false
	SaveSlots.log_off()
	SaveSlots.delete_user(2)
	SaveSlots.log_in(2, "Fresh")
	await _frames(3)
	_check(Tutorial.is_active() and Tutorial.step_id() == "yukiko", "a new user gets the tutorial")
	# Skipping Abby's part moves on to Daisy's (no "cute haul" message); skipping Daisy's opens
	# equipment and still gives the free armor.
	Meta.tutorial = "abby"
	Tutorial._resume()
	Tutorial.skip_part(false)
	_check(Tutorial.step_id() == "eq_wait" and SaveSlots.has_flag("event:tutorial_done") and not Meta.equipment_unlocked(), "Skip in Abby's part moves on to Daisy's (%s)" % Tutorial.step_id())
	Tutorial.skip_part(false)
	_check(Meta.tutorial == "q_wait" and Meta.equipment_unlocked() and Meta.free_armor_claimed() and not Meta.find_item(Meta.free_armor_uid()).is_empty(), "Skip in Daisy's part ends it and still gives the free Body Armor")
	_check(Meta.equipment_summons_open(), "...and opens the Equipment Banners")
	# Either order: at the Quests part's wait, unlocking consumables plays Daisy's consumables part first
	# and then goes back to waiting; then the timer starts the Quests part.
	_check(Tutorial.step_id() == "q_wait", "waiting for the Quests part (%s)" % Tutorial.step_id())
	Meta.unlock_consumables()
	_check(Tutorial.step_id() in ["c_exit", "c_daisy"] and Meta.tutorial_return == "q_wait", "consumables unlocked first: their part plays (%s)" % Tutorial.step_id())
	Tutorial.skip_part(false)
	_check(Tutorial.step_id() == "q_wait" and "cons" in Meta.side_done, "...then back to waiting for the Quests part (%s)" % Tutorial.step_id())
	Tutorial.notify("quests_time")
	_check(Tutorial.step_id() in ["q_exit", "q_daisy"] and Tutorial._entry == "quests_time", "after enough play time the Quests part starts (%s)" % Tutorial.step_id())
	Tutorial.skip_part(false)
	_check(not Tutorial.is_active() and Meta.tutorial == "done", "both done: the tutorial is over (%s)" % Meta.tutorial)
	# The Quests window is already open when Daisy asks to open it: no hanging on "open the app"
	Meta.side_done = []
	Meta.tutorial = "q_app"
	main.show_pc("desktop")
	await _frames(3)
	_desktop().open_window(load("res://scripts/ui/pc/quests/quests_window.gd"))
	await _frames(3)
	Tutorial._resume()
	await _frames(5)
	_check(Tutorial.step_id() == "q_info", "Quests already open at the 'open Quests' step moves on (%s)" % Tutorial.step_id())
	Tutorial.skip()
	# Quests was opened early and is minimized (Parley opened over it): bringing it back moves on
	Meta.side_done = []
	Meta.tutorial = "eq_wait"
	main.show_pc("desktop")
	await _frames(3)
	var quests_script = load("res://scripts/ui/pc/quests/quests_window.gd")
	_desktop().open_window(quests_script)
	await _frames(3)
	var quests_win = _desktop().window
	_desktop().minimize_window(quests_win)
	Tutorial.skip()
	Meta.side_done = []
	Meta.tutorial = "q_app"
	Tutorial._resume()
	await _frames(5)
	_check(Tutorial.step_id() == "q_app", "Quests minimized at the 'open Quests' step: still waiting (%s)" % Tutorial.step_id())
	_desktop().open_window(quests_script)
	await _frames(5)
	_check(Tutorial.step_id() == "q_info", "bringing the minimized Quests back moves on (%s)" % Tutorial.step_id())
	Tutorial.skip()
	# ...and the usual way: the app opens while that step waits
	Meta.side_done = []
	Meta.tutorial = "q_app"
	main.show_pc("desktop")
	await _frames(3)
	Tutorial._resume()
	await _frames(3)
	_check(Tutorial.step_id() == "q_app", "waiting for Quests to be opened (%s)" % Tutorial.step_id())
	_desktop().open_window(load("res://scripts/ui/pc/quests/quests_window.gd"))
	await _frames(5)
	_check(Tutorial.step_id() == "q_info", "opening Quests moves on (%s)" % Tutorial.step_id())
	Tutorial.skip()
	await get_tree().create_timer(1.0).timeout
	_check(store.messages("dm_abby").is_empty(), "no Abby messages after skipping (%d)" % store.messages("dm_abby").size())
	Tutorial.skip()


## Daisy's equipment part: after one more standard run (a Test Lab one doesn't count), Daisy
## writes, the Parlor opens Equipment Banners, the free Body Armor is claimed in Daily Deals and
## dragged onto its slot in the Equipment app.
func _daisy_part(store) -> void:
	main.show_test_lab()
	await _frames(5)
	await _click_control(main.current.next_button)
	await _click_control(main.current.start_button)
	_check(main.current.get_script() == World and main.current.game_mode == "test", "a Test Lab run starts")
	await _frames(5)
	main.current.abandon_run()
	await _frames(5)
	_check(Tutorial.step_id() == "eq_wait", "a Test Lab run doesn't count (%s)" % Tutorial.step_id())
	main.show_run_setup("pc")
	await _frames(5)
	await _click_control(main.current.next_button)
	await _click_control(main.current.start_button)
	_check(main.current.get_script() == World and not Tutorial._overlay.visible, "the next run starts, nothing blocks")
	await _frames(10)
	main.current.abandon_run()
	_check(await _wait_step("eq_exit"), "the run's end: Daisy wants you on the PC")
	var leave: Control = Tutorial._target
	_check(leave is Button and leave.text == "Exit to Desktop", "the results screen's Exit to Desktop is highlighted")
	await _click_control(leave)
	await _frames(5)
	_check(_desktop() != null, "Exit to Desktop goes straight to the desktop")
	_check(await _wait_step("daisy_toast"), "Daisy's messages, then her notification (%s)" % Tutorial.step_id())
	_check(store.messages("dm_daisy").size() == 3, "Daisy sent 3 messages (%d)" % store.messages("dm_daisy").size())
	await _click_control(_desktop().toast)
	_check(await _wait_step("daisy_read"), "the notification opens Daisy's DM")
	await get_tree().create_timer(0.4).timeout
	_check(not Tutorial._bubble_ok.disabled and store.messages("dm_daisy").size() == 4, "Daisy's last message is in, Got it ready")
	_check(not Meta.equipment_unlocked(), "still locked while reading")
	await _key("ui_accept")
	_check(await _wait_step("daisy_close"), "then close Parley")
	await _click_control(Tutorial._target)
	_check(await _wait_step("eq_parlor"), "step: open The Royal Parlor")
	_check(Meta.equipment_unlocked() and not Meta.can_pull("equip_common", 1) and not Meta.free_armor_shown(), "Daisy reached the Parlor: Equipment Banners still locked, no armor card yet")
	await _click_control(_icon("parlor"), true)
	var parlor = _desktop().window
	_check(parlor != null and parlor.get_script() == ParlorWindow, "Royal Parlor opens")
	_check(await _wait_step("eq_banner"), "step: Equipment Summons tab")
	await _click_control(parlor.nav_buttons["shop"])
	_check(parlor.tab != "shop", "other tabs are blocked")
	await _click_control(parlor.nav_buttons["equipment"])
	_check(await _wait_step("eq_banner_info"), "step: about Equipment Banners")
	_check(Tutorial._target != null and Tutorial._target.get_meta("tutorial_id") == "parlor_banner_detail", "the highlight is on the banner")
	await _key("ui_accept")
	_check(await _wait_step("eq_shop"), "Got it, then the Shop tab")
	await _click_control(parlor.nav_buttons["shop"])
	_check(await _wait_step("eq_deal"), "step: claim the free armor")
	_check(Meta.free_armor_shown() and Meta.free_armor_available(), "the Shop step put the free armor in Daily Deals")
	var gear_before := Meta.gear.size()
	await _click_control(Tutorial._target)
	_check(Meta.free_armor_claimed() and Meta.gear.size() == gear_before + 1, "Claim adds the free armor")
	var gift := Meta.find_item(Meta.free_armor_uid())
	_check(not gift.is_empty() and gift["slot"] == "body" and int(gift["rarity"]) == 0, "it's an R body armor")
	_check(not Meta.free_armor_available(), "the deal is one-time")
	_check(await _wait_step("eq_close"), "then close the Parlor")
	await _click_control(Tutorial._target)
	_check(await _wait_step("eq_app"), "step: open Equipment")
	await _click_control(_icon("equipment"), true)
	_check(await _wait_step("eq_drag"), "step: drag the armor onto its slot")
	var w = _desktop().window
	_check(Tutorial._target != null and Tutorial._target == w.rows.get(str(int(gift["uid"]))), "the highlight is on the free armor")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = w.sockets["body"].get_global_rect().get_center()
	var press := release.duplicate()
	press.pressed = true
	_check(Tutorial.lets_click(release) and not Tutorial.lets_click(press), "the drop can land on the slot (a release passes, a press away from the armor doesn't)")
	var data := {"equip_uid": int(gift["uid"]), "slot": "body"}
	if w.sockets["body"]._can_drop_data(Vector2.ZERO, data):
		w.sockets["body"]._drop_data(Vector2.ZERO, data)
	_check(await _wait_step("eq_done"), "dropping it wears it: the last step")
	_check(Meta.is_equipped(int(gift["uid"])), "the free armor is worn")
	await _key("ui_accept")
	await _frames(3)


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
	await _click_control(_icon("survivors"), true)
	_check(_desktop() != null and main.current.page == _desktop(), "clicks are swallowed while Yukiko writes")

	_check(await _wait_step("parley_icon"), "info step: the Parley icon")
	var store = ParleyStore.get_store()
	_check(store.messages("dm_yukiko").size() == 3, "Yukiko sent 3 messages (%d)" % store.messages("dm_yukiko").size())
	await _click_control(_icon("parley"), true)
	_check(_desktop().window == null, "info step: double-clicking the highlighted Parley icon does nothing")
	await _click_control(_icon("survivors"), true)
	_check(_desktop() != null, "info step: other icons are blocked")
	await _key("ui_accept")  # the bubble's Got it has focus
	_check(await _wait_step("yukiko_toast"), "Got it moves on to the notification")

	var toast = _desktop().toast
	await _frames(30)
	_check(toast.visible and toast.thread_id == "dm_yukiko", "Yukiko's notification is up")
	await get_tree().create_timer(5.0).timeout  # longer than a normal notification lasts
	_check(toast.visible and toast.modulate.a > 0.9, "the notification stays up during the tutorial")
	await _key("ui_cancel")
	_check(not _desktop().start_menu.visible and Tutorial.is_asking(), "Esc asks to skip the tutorial (no Start menu)")
	_check("Yukiko" in Tutorial._ask_text.text and not Tutorial._ask_all.button_pressed, "the prompt names Yukiko's part, all-off unticked")
	_check(Tutorial._ask_keep.has_focus(), "Keep going has the focus")
	await _click_control(_icon("survivors"), true)
	_check(main.current.page == _desktop() and _desktop().window == null, "clicks behind the prompt are blocked")
	await _key("ui_cancel")
	_check(not Tutorial.is_asking() and Tutorial.step_id() == "yukiko_toast" and not _desktop().start_menu.visible, "Esc again keeps going, same step")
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
	_check(_desktop().window != null and Tutorial.is_asking(), "Esc can't close Parley here: it asks to skip")
	await _click_control(Tutorial._ask_keep)
	_check(not Tutorial.is_asking() and Tutorial.step_id() == "yukiko_close", "Keep going closes the prompt")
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
	_check(main.current.get_script() == RunSetup and Tutorial.is_asking(), "Esc (Exit Program) is swallowed: it asks to skip")
	await _key("ui_cancel")
	_check(not Tutorial.is_asking(), "...and Esc again keeps going")
	await _click_control(main.current.next_button)
	_check(main.current.stage_page.visible and Tutorial._target == main.current.start_button, "Next opens the stage page and Start Run is highlighted")
	await _click_control(main.current.start_button)
	_check(main.current.get_script() == World, "Start Run starts the run")
	_check(await _wait_step("first_run"), "step: the first run (no overlay)")
	_check(not Tutorial._overlay.visible, "nothing blocks the run")
	await _frames(10)
	var before := Meta.crystals
	main.current.abandon_run()
	_check(await _wait_step("exit_program"), "the run's end moves on to Exit Program")
	var leave: Control = Tutorial._target
	_check(leave is Button and leave.text == "Exit to Desktop" and main.current.get_script() == World, "the results screen highlights its Exit to Desktop button")
	main.show_run_setup()  # (or the results panel's Back to Start Run)
	await _frames(5)
	_check(main.current.get_script() == RunSetup and Tutorial._target == main.current.exit_button, "Start Run highlights Exit Program")
	await _click_control(main.current.next_button)
	_check(main.current.get_script() == RunSetup and not main.current.stage_page.visible, "Next is blocked now")
	await _click_control(main.current.exit_button)
	await _frames(5)
	_check(_desktop() != null, "Exit Program returns to the desktop")

	_check(await _wait_step("abby_toast"), "Abby's messages, then her notification (%s)" % Tutorial.step_id())
	_check(Meta.crystals == before + 1000, "Abby gave 1000 crystals (%d -> %d)" % [before, Meta.crystals])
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
	_check(Tutorial.step_id() == "eq_wait" and Meta.tutorial == "eq_wait", "the toys part is done: Daisy's part waits for one more run (%s)" % Tutorial.step_id())
	await get_tree().create_timer(0.3).timeout
	_check(store.messages("dm_abby").size() == 5, "Abby's closing message arrived (%d)" % store.messages("dm_abby").size())
	_check(not Meta.equipment_unlocked() and not Meta.can_pull("equip_common", 1) and not Meta.free_armor_shown(), "no equipment summons, and no free armor card before Daisy's part")
	_desktop().window.show_tab("equipment")
	await _frames(2)
	var locked_note: bool = _desktop().window.find_children("*", "Label", true, false).any(func(l): return l.text.begins_with("Locked: Equipment Banners"))
	_check(locked_note, "the Equipment Summons tab says they're locked")
	_desktop().window.close()
	await _frames(3)
	await _click_control(_icon("survivors"), true)
	_check(main.current.get_script() != main.PcScreen, "while Daisy's part waits, nothing blocks")
	# The Quests part is a side part: opening the app while the equipment part still waits starts it
	# at once (the early entrance), and when it ends the tutorial goes back to waiting for the run.
	Tutorial.notify("quests_opened")
	_check(Meta.quests_seen and Tutorial.step_id() in ["q_exit", "q_daisy"] and Meta.tutorial_return == "eq_wait" and Tutorial._entry == "quests_opened", "opening the Quests app early starts Daisy's Quests part (%s)" % Tutorial.step_id())
	_check(not Meta.equipment_summons_open(), "...while the Equipment Banners stay locked")
	Tutorial.skip_part(false)
	_check(Tutorial.step_id() == "eq_wait" and "quests" in Meta.side_done and Meta.tutorial_return == "", "ending it goes back to waiting for the equipment part (%s)" % Tutorial.step_id())
	await _daisy_part(store)
	_check(Meta.tutorial == "c_wait", "Daisy's equipment part finished; the Quests part was played already, so only consumables wait (%s)" % Meta.tutorial)
	_check(Meta.equipment_summons_open() and Meta.can_pull("equip_common", 1) == (Meta.crystals >= 100), "the finished equipment tutorial opens the Equipment Banners")
	Tutorial.skip_part(false)  # skip the consumables part
	_check(Meta.tutorial == "done", "skipping it ends the tutorial (%s)" % Meta.tutorial)
	main.show_pc("desktop")
	await _frames(3)
	await _click_control(_icon("survivors"), true)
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
	await _skip_prompt()

	StoryDirector.time_scale = 1.0
	StoryDirector.reset()
	SaveSlots.clear_app_state()
	Meta.no_tutorial = true
	Meta.end_test_sandbox()
	print("TUTORIAL TEST RESULT: %s" % ("PASS" if failures.is_empty() else "FAIL (%d)" % failures.size()))
	get_tree().quit()
