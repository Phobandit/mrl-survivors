extends "res://assets/bedroom/preview.gd"
## Test Lab: the bedroom as the between-runs menu (TODO 151). The look (room, lights, dither) is
## Art's preview.gd; this adds the three things to click. The PC takes the camera to the monitors and
## opens the desktop (whose taskbar leads back here), the toy cabinet moves to the shelf, the bed quits.
## Mouse, or Left/Right and Accept; Esc leaves the shelf.

const UI = preload("res://scripts/ui/ui.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const MOVE_TIME := 0.7
const ACCENT := Color("ff6ec7")
## Click boxes in the room's own coordinates (bedroom_handover.md); the glb's node names are generic.
const SPOTS := {
	"cabinet": {"name": "Toy shelf", "box": AABB(Vector3(-1.60, 0.0, 0.0), Vector3(0.71, 2.0, 0.5))},
	"pc": {"name": "Computer", "box": AABB(Vector3(-0.85, 0.80, 0.0), Vector3(1.70, 0.60, 0.5))},
	"bed": {"name": "Bed: quit the game", "box": AABB(Vector3(1.05, 0.0, 0.0), Vector3(1.14, 0.75, 2.0))},
}

var main
var from := "room"    # the view it opens on; "pc" pulls back to the room (coming from the desktop)
var at := "room"      # the view the camera is at or heading to
var hovered := ""
var moving := false
var quit_armed := false  # the bed was clicked once
var camera: Camera3D
var overlay: Control
var shelf_panel: PanelContainer
var back_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	super._ready()
	for c in get_children():
		if c is TextureRect:
			c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	camera = Camera3D.new()
	view.add_child(camera)
	_place(cameras.get(from, cameras["room"]))
	camera.current = true

	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.gui_input.connect(_on_overlay_input)
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)

	shelf_panel = UI.panel(Color(0.05, 0.04, 0.09, 0.9), ACCENT.darkened(0.3))
	shelf_panel.anchor_left = 0.66
	shelf_panel.anchor_right = 0.97
	shelf_panel.anchor_top = 0.2
	shelf_panel.anchor_bottom = 0.7
	var v := UI.vbox(10)
	shelf_panel.add_child(v)
	v.add_child(UI.label("Toy shelf", 22, Color.WHITE))
	var blurb := UI.label("Toy details will go here.", 15, UI.MUTED)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(blurb)
	shelf_panel.visible = false
	add_child(shelf_panel)

	back_button = UI.button("Back", 18, Color("555c78"))
	back_button.position = Vector2(20, 20)
	back_button.custom_minimum_size = Vector2(120, 44)
	back_button.pressed.connect(func(): go("room"))
	back_button.visible = false
	add_child(back_button)

	at = from
	if from != "room":
		go("room")


func _shoot(_folder: String) -> void:
	pass  # the preview's picture mode is not part of the menu


func _unhandled_key_input(_event: InputEvent) -> void:
	pass  # nor are its number keys


func _place(c: Camera3D) -> void:
	camera.global_transform = c.global_transform
	camera.fov = c.fov
	camera.keep_aspect = c.keep_aspect
	camera.near = c.near
	camera.far = c.far


## Glides the camera to a named view, then runs `done`.
func go(target: String, done: Callable = Callable()) -> void:
	if moving or not cameras.has(target):
		return
	moving = true
	at = target
	_hover("")
	shelf_panel.visible = false
	back_button.visible = false
	var to: Camera3D = cameras[target]
	var start := camera.global_transform
	var start_fov := camera.fov
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(k: float):
		camera.global_transform = start.interpolate_with(to.global_transform, k)
		camera.fov = lerpf(start_fov, to.fov, k), 0.0, 1.0, MOVE_TIME)
	tween.tween_callback(func():
		moving = false
		shelf_panel.visible = at == "shelf"
		back_button.visible = at == "shelf"
		if done.is_valid():
			done.call())


func activate(id: String) -> void:
	if moving or at != "room":
		return
	match id:
		"pc":
			Sfx.play("message")
			go("pc", func(): main.show_pc("desktop"))
		"cabinet":
			go("shelf")
		"bed":
			if not quit_armed:
				quit_armed = true
				overlay.queue_redraw()
				return
			SaveSlots.log_off()
			main.quit_game()


func _hover(id: String) -> void:
	if id == hovered:
		return
	hovered = id
	quit_armed = false
	overlay.mouse_default_cursor_shape = Control.CURSOR_ARROW if id == "" else Control.CURSOR_POINTING_HAND
	overlay.queue_redraw()


## Screen position <-> position in the small 3D picture (centred, letterboxed).
func _scale() -> float:
	return minf(size.x / SIZE.x, size.y / SIZE.y)


func _offset() -> Vector2:
	return (size - Vector2(SIZE) * _scale()) / 2.0


func spot_at(pos: Vector2) -> String:
	var p := (pos - _offset()) / _scale()
	var origin := camera.project_ray_origin(p)
	var dir := camera.project_ray_normal(p)
	var best := ""
	var best_d := INF
	for id in SPOTS:
		var hit = (SPOTS[id]["box"] as AABB).intersects_ray(origin, dir)
		if hit != null and origin.distance_to(hit) < best_d:
			best_d = origin.distance_to(hit)
			best = id
	return best


## The outline of a spot's box as it appears on screen.
func outline(id: String) -> PackedVector2Array:
	var box: AABB = SPOTS[id]["box"]
	var points := PackedVector2Array()
	for i in 8:
		var corner := box.get_endpoint(i)
		if not camera.is_position_behind(corner):
			points.append(_offset() + camera.unproject_position(corner) * _scale())
	return Geometry2D.convex_hull(points)


func _draw_overlay() -> void:
	if hovered == "" or at != "room":
		return
	var hull := outline(hovered)
	if hull.size() < 4:
		return
	overlay.draw_colored_polygon(hull.slice(0, hull.size() - 1), Color(ACCENT, 0.10))
	overlay.draw_polyline(hull, Color(ACCENT, 0.9), 3.0, true)
	var text: String = "Click again to quit" if quit_armed else SPOTS[hovered]["name"]
	var box := Rect2(hull[0], Vector2.ZERO)
	for p in hull:
		box = box.expand(p)
	var font := get_theme_default_font()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var where := Vector2(clampf(box.get_center().x - wide / 2.0, 8.0, size.x - wide - 8.0), maxf(box.position.y - 12.0, 30.0))
	overlay.draw_rect(Rect2(where + Vector2(-8, -22), Vector2(wide + 16, 30)), Color(0.05, 0.03, 0.09, 0.85))
	overlay.draw_string(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)


func _on_overlay_input(event: InputEvent) -> void:
	if moving or at != "room":
		return
	if event is InputEventMouseMotion:
		_hover(spot_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_hover(spot_at(event.position))
		if hovered != "":
			activate(hovered)


func _unhandled_input(event: InputEvent) -> void:
	if moving:
		return
	if at == "shelf":
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			go("room")
		return
	var step := int(event.is_action_pressed("ui_right")) - int(event.is_action_pressed("ui_left"))
	var ids := SPOTS.keys()
	if step != 0:
		var i := ids.find(hovered)
		_hover(ids[posmod(i + step, ids.size())] if i >= 0 else "pc")
	elif event.is_action_pressed("ui_accept") and hovered != "":
		activate(hovered)
	elif event.is_action_pressed("ui_cancel"):
		quit_armed = false
		overlay.queue_redraw()
	else:
		return
	get_viewport().set_input_as_handled()
