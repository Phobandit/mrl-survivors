extends Node
## The Test Lab bedroom menu: its three click spots, the PC round trip and the bed quitting.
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


func _centre(room, id: String) -> Vector2:
	var pts: PackedVector2Array = room.outline(id)
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	return box.intersection(Rect2(Vector2.ZERO, room.size)).get_center()


func _run() -> void:
	main.show_test_lab()
	await _wait(0.3)
	var setup = main.current
	_check(setup.room_button != null and setup.room_button.visible, "Test Lab offers the Bedroom")
	await _shot("0_test_lab")
	setup.room_button.pressed.emit()
	await _wait(0.5)
	var room = main.current
	for id in ["cabinet", "pc", "bed"]:
		_check(room.spot_at(_centre(room, id)) == id, "clicking the middle of the %s hits it" % id)
	await _shot("1_room")
	room._hover("pc")
	await _shot("2_hover_pc")
	room._hover("bed")
	room.activate("bed")
	_check(quits == 0 and room.quit_armed, "one click on the bed only asks")
	await _shot("3_bed_armed")

	room.activate("cabinet")
	await _wait(1.0)
	_check(room.at == "shelf" and room.shelf_panel.visible and room.back_button.visible, "the cabinet focuses the shelf")
	await _shot("4_shelf")
	room.back_button.pressed.emit()
	await _wait(1.0)
	_check(room.at == "room" and not room.shelf_panel.visible, "Back returns to the room")

	SaveSlots.log_in(0, "Tester")
	room.activate("pc")
	await _wait(1.2)
	var pc = main.current
	_check(pc != room and pc.get("page") != null and pc.page.get("bedroom") == true, "the PC opens the desktop, with a way back")
	await _shot("5_desktop")
	pc.page.bedroom_requested.emit()
	await _wait(1.2)
	room = main.current
	_check(room.get("at") == "room" and not room.moving, "the desktop's Bedroom button returns to the room")

	room._hover("bed")
	room.activate("bed")
	room.activate("bed")
	_check(quits == 1, "a second click on the bed quits")
	print("BEDROOM TEST RESULT: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	get_tree().quit()
