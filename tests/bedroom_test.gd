extends Node
## The bedroom menu: game start, its click spots, sitting down, the PC round trip and the bed quitting.
## Run: godot --path . res://tests/bedroom_test.tscn   ("-- shots <folder>" also saves pictures; needs a window)

const MainScript = preload("res://scripts/main.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
var main
var fails := 0
var quits := 0
var folder := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Meta.begin_test_sandbox()
	var args := OS.get_cmdline_user_args()
	if args.size() > 1 and args[0] == "shots":
		folder = args[1]
	main = MainScript.new()
	main.no_quit = true
	main.quit_requested.connect(func(): quits += 1)
	add_child(main)
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("%s: %s" % ["OK" if ok else "FAIL", what])
	if not ok:
		fails += 1


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _shot(name_: String) -> void:
	if folder == "":
		return
	await _wait(0.2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(name_ + ".png"))


func _centre(room, id: String, index: int = 0) -> Vector2:
	var pts: PackedVector2Array = room.outlines(id)[index]
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	return box.intersection(Rect2(Vector2.ZERO, room.size)).get_center()


func _click(pos: Vector2) -> void:
	var at: Vector2 = get_viewport().get_screen_transform() * pos
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await get_tree().process_frame


func _check_run() -> bool:
	main.game_mode = "test"
	main.start_run()
	await _wait(1.5)
	var w = main.current
	var on_monitor: bool = w.get_viewport() != get_viewport() and w.get_viewport().get_parent() is SubViewportContainer
	var from: Vector2 = w.player.position
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	await _wait(0.8)
	var up := key.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	_check(w.player.position.x > from.x + 20.0, "the hero moves on the keys")
	await _shot("8_run")
	var pause := InputEventKey.new()
	pause.keycode = KEY_ESCAPE
	pause.physical_keycode = KEY_ESCAPE
	pause.pressed = true
	Input.parse_input_event(pause)
	await _wait(0.4)
	_check(get_tree().paused, "Esc pauses the run")
	await _shot("9_paused")
	var buttons: Array = w.hud.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree())
	var resumed := false
	for b: Button in buttons:
		if b.text == "Resume":
			var box: Control = w.get_viewport().get_parent()
			await _click(box.get_global_transform() * b.get_global_rect().get_center())
			await _wait(0.3)
			resumed = not get_tree().paused
			break
	_check(resumed, "the mouse works inside the monitor (Resume)")
	var f10 := InputEventKey.new()
	f10.keycode = KEY_F10
	f10.pressed = true
	Input.parse_input_event(f10)
	await _wait(0.3)
	await _shot("10_run_close")
	return on_monitor


func _run() -> void:
	await _wait(0.3)
	var pc = main.current
	_check(pc.stage == "disclaimer", "the game opens on the disclaimer")
	await _click(pc.size / 2.0)
	await _wait(0.5)
	var room = main.current
	_check(room.get("at") == "room", "the disclaimer leads to the bedroom")
	for id in ["cabinet", "pc", "bed"]:
		_check(room.spot_at(_centre(room, id)) == id, "clicking the middle of the %s hits it" % id)
	await _shot("1_room")
	_check(not room.powered, "the PC is off on launch")
	room._hover("bed")
	room.activate("bed")
	_check(quits == 0 and room.quit_armed, "one click on the bed only asks")

	room.activate("cabinet")
	await _wait(1.0)
	_check(room.at == "shelf" and room.shelf_panel.visible and room.back_button.visible, "the cabinet focuses the shelf")
	await _shot("2_shelf")
	room.back_button.pressed.emit()
	await _wait(1.0)
	_check(room.at == "room" and not room.shelf_panel.visible, "Back returns to the room")

	await _click(_centre(room, "pc"))
	await _wait(1.0)
	_check(room.at == "desk", "clicking the computer sits down at the desk")
	for i in 3:
		var p := _centre(room, "computer", i)
		_check(Rect2(Vector2.ZERO, room.size).has_point(p) and room.spot_at(p) == "computer", "the %s is in view and clickable" % ["monitor", "keyboard", "mouse"][i])
	room._hover("computer")
	await _shot("3_desk")
	await _click(_centre(room, "computer", 1))
	await _wait(1.2)
	pc = main.current
	_check(pc.get("stage") == "boot", "the first switch-on plays the load screen")
	await _shot("4_boot")
	pc.page.skip()
	await _wait(1.6)
	await _shot("4b_bootlog")
	pc.page.skip()
	await _wait(0.4)
	await _shot("5_login")
	pc.page.select(1)
	pc.page.log_in()
	await _shot("5b_name")
	pc.page.close_name_box()
	pc.page.stand_up.emit()
	await _wait(1.2)
	_check(main.current.get("at") != null, "Bedroom on Select User gets up from the desk")
	_check(main.current.powered, "the PC stays on after it has booted")
	await _shot("5c_room_on")
	main.current.go("desk")
	await _wait(1.0)
	await _shot("5d_desk_on")
	main.enter_pc()
	await _wait(0.4)
	pc = main.current
	_check(pc.page.has_signal("stand_up"), "sitting down again is at Select User, with no second boot")
	SaveSlots.log_in(0, "Tester")
	pc._on_logged_in(0, "Tester")
	await _wait(0.4)
	await _shot("6_desktop")
	var shown: Rect2 = pc.frame.content.get_global_rect()
	_check(shown.size.x > pc.size.x * 0.65 and shown.size.x < pc.size.x * 0.95, "the monitor fills most of the screen with the room around it (%d of %d px)" % [shown.size.x, pc.size.x])
	pc.page.open_start_menu()
	await _wait(0.3)
	await _shot("6b_start")
	pc.page.open_settings()
	await _wait(0.4)
	await _shot("7_window")
	var run_on_monitor: bool = await _check_run()
	_check(run_on_monitor, "a Test Lab run plays on the monitor")
	main.show_pc("desktop")
	await _wait(0.4)
	pc = main.current
	pc.page.bedroom_requested.emit()
	await _wait(1.2)
	room = main.current
	_check(room.get("at") == "room" and not room.moving, "the desktop's Bedroom button returns to the room")
	room.activate("pc")
	await _wait(1.0)
	room.activate("computer")
	await _wait(1.2)
	_check(main.current.get("stage") == "desktop", "the second time it goes straight to the desktop")
	main.show_bedroom()
	await _wait(0.4)
	room = main.current
	room._hover("bed")
	room.activate("bed")
	room.activate("bed")
	_check(quits == 1, "a second click on the bed quits")
	print("BEDROOM TEST RESULT: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	get_tree().quit()
