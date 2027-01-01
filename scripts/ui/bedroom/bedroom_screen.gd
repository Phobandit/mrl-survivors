extends "res://assets/bedroom/preview.gd"
## The bedroom, the menu between runs (TODO 151, 152, 154). The look (room, lights, dither) is Art's
## preview.gd; this adds the camera moves and what can be clicked:
##   room: the computer (sit down at the desk), the toy cabinet (shelf), the bed (quits)
##   desk: the monitor, keyboard or mouse (into the PC)
## The PC itself is pc_screen.gd, which draws the desktop inside the monitor with this screen as a
## still backdrop (interactive = false, from = "use"). Mouse, or Left/Right and Accept; Esc goes back.

const UI = preload("res://scripts/ui/ui.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const Wallpaper = preload("res://scripts/ui/pc/pc_wallpaper.gd")
## The room model's screens (material names: main, left side, right upright), dark while the PC is
## off, and the lights that stand for their glow (positions in lights.json).
const MAIN_SCREEN := "img_d_w_wall_1.0"
const SIDE_SCREENS := ["img_d_w_side_1.0", "img_d_p_wolf_1.0"]
const SCREEN_LIGHTS := [Vector3(0.0, 1.12, 0.34), Vector3(-0.2, 1.25, 0.6)]
const PC_LEDS := "led_purple"  # keyboard keys and tower fans (and a strip on the desk)
const MOVE_TIME := 0.7
const ACCENT := Color("ff6ec7")
## Where the 16:9 desktop goes on the main monitor, and the two desk cameras (Art's values, in Godot
## coordinates). USE_AWAY sets how much of the width the screen fills: 0.59 = 78%.
const SCREEN_CENTER := Vector3(0.0, 1.14, 0.192)
const SCREEN_SIZE := Vector2(0.679, 0.382)
const USE_AWAY := 0.59
const USE_FOV := 45.0
const DESK_FROM := Vector3(0.0, 1.42, 1.25)
const DESK_LOOK := Vector3(0.0, 0.96, 0.28)
const DESK_FOV := 52.0
## What can be clicked in each view: boxes in the room's coordinates (the glb's node names are
## generic). A spot may have several boxes; they light up together.
const SPOTS := {
	"room": {
		"cabinet": {"name": "Toy shelf", "boxes": [AABB(Vector3(-1.60, 0.0, 0.0), Vector3(0.71, 2.0, 0.5))]},
		"pc": {"name": "Computer", "boxes": [AABB(Vector3(-0.85, 0.80, 0.0), Vector3(1.70, 0.60, 0.5))]},
		"bed": {"name": "Bed: quit the game", "boxes": [AABB(Vector3(1.05, 0.0, 0.0), Vector3(1.14, 0.75, 2.0))]},
	},
	"desk": {
		"computer": {"name": "Use the computer", "boxes": [
			AABB(Vector3(-0.36, 0.93, 0.15), Vector3(0.72, 0.42, 0.06)),   # monitor
			AABB(Vector3(-0.28, 0.79, 0.45), Vector3(0.44, 0.04, 0.15)),   # keyboard
			AABB(Vector3(0.21, 0.78, 0.46), Vector3(0.12, 0.07, 0.12)),    # mouse
		]},
	},
}

var main
var from := "room"    # the view it opens on: "room", "desk" or "use" (monitor filling the screen)
var then := ""        # a view to glide to straight away (pulling back from the PC)
var interactive := true
var powered := false  # the PC has been switched on (set before it enters the tree)
var at := "room"      # the view the camera is at or heading to
var hovered := ""
var moving := false
var quit_armed := false  # the bed was clicked once
var camera: Camera3D
var views := {}          # view name -> {"xform", "fov"}
var overlay: Control
var shelf_panel: PanelContainer
var back_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	super._ready()
	_dress_screens()
	for c in get_children():
		if c is TextureRect:
			c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key in cameras:
		var c: Camera3D = cameras[key]
		views[key] = {"xform": c.global_transform, "fov": c.fov}
	views["desk"] = {"xform": Transform3D(Basis(), DESK_FROM).looking_at(DESK_LOOK), "fov": DESK_FOV}
	views["use"] = {"xform": Transform3D(Basis(), SCREEN_CENTER + Vector3(0, 0, USE_AWAY)), "fov": USE_FOV}
	camera = Camera3D.new()
	view.add_child(camera)
	camera.global_transform = views[from]["xform"]
	camera.fov = views[from]["fov"]
	camera.current = true
	at = from
	if not interactive:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process_unhandled_input(false)
		return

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
	back_button.visible = at != "room"
	add_child(back_button)
	if then != "":
		go(then)


func _shoot(_folder: String) -> void:
	pass  # the preview's picture mode is not part of the menu


func _unhandled_key_input(_event: InputEvent) -> void:
	pass  # nor are its number keys


## Off: every screen dark, with no glow from them, the keyboard or the tower. On: the side screens
## as Art drew them and the desktop's wallpaper on the main one, exactly where the desktop is drawn
## when sitting at it. The model's stand-in desktop icons are hidden either way.
func _dress_screens() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.012, 0.016, 0.024)
	dark.roughness = 0.35
	dark.metallic_specular = 0.2
	var on_screen := AABB(Vector3(-SCREEN_SIZE.x / 2.0, SCREEN_CENTER.y - SCREEN_SIZE.y / 2.0, 0.17), Vector3(SCREEN_SIZE.x, SCREEN_SIZE.y, 0.08))
	for mesh: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		if box.size.x < 0.1 and on_screen.has_point(box.get_center()):
			mesh.visible = false
			continue
		for s in mesh.mesh.get_surface_count():
			var m := mesh.get_active_material(s)
			if m == null:
				continue
			if powered and m.resource_name == MAIN_SCREEN:
				mesh.visible = false  # the wallpaper below takes its place
			elif not powered and (m.resource_name == MAIN_SCREEN or m.resource_name in SIDE_SCREENS
					or (m.resource_name == PC_LEDS and box.size.x < 0.2)):  # not the long strip on the desk
				mesh.set_surface_override_material(s, dark)
	if not powered:
		for light: OmniLight3D in view.find_children("*", "OmniLight3D", true, false):
			for at_ in SCREEN_LIGHTS:
				if light.position.is_equal_approx(at_):
					light.visible = false
		return
	var image: Image = (load(Wallpaper.WALLPAPER_PATH) as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	image.generate_mipmaps()  # it is tiny from across the room
	var paper := StandardMaterial3D.new()
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.albedo_texture = ImageTexture.create_from_image(image)
	paper.albedo_color = Color(0.8, 0.8, 0.8)  # as bright as the desktop draws it
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# cropped like the desktop's: centred, covering the 16:9 screen
	var cover := maxf(16.0 / image.get_width(), 9.0 / image.get_height())
	var shown := Vector2(16.0 / (image.get_width() * cover), 9.0 / (image.get_height() * cover))
	paper.uv1_scale = Vector3(shown.x, shown.y, 1.0)
	paper.uv1_offset = Vector3((1.0 - shown.x) / 2.0, (1.0 - shown.y) / 2.0, 0.0)
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	(quad.mesh as QuadMesh).size = SCREEN_SIZE
	quad.material_override = paper
	quad.position = SCREEN_CENTER
	view.add_child(quad)


## Glides the camera to a view, then runs `done`.
func go(target: String, done: Callable = Callable()) -> void:
	if moving or not views.has(target):
		return
	moving = true
	at = target
	_hover("")
	shelf_panel.visible = false
	back_button.visible = false
	var start := camera.global_transform
	var start_fov := camera.fov
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(k: float):
		camera.global_transform = start.interpolate_with(views[target]["xform"], k)
		camera.fov = lerpf(start_fov, views[target]["fov"], k), 0.0, 1.0, MOVE_TIME)
	tween.tween_callback(func():
		moving = false
		shelf_panel.visible = at == "shelf"
		back_button.visible = at == "shelf" or at == "desk"
		if done.is_valid():
			done.call())


func activate(id: String) -> void:
	if moving or not spots().has(id):
		return
	match id:
		"pc":
			go("desk")
		"computer":
			go("use", func(): main.enter_pc())
		"cabinet":
			go("shelf")
		"bed":
			if not quit_armed:
				quit_armed = true
				overlay.queue_redraw()
				return
			SaveSlots.log_off()
			main.quit_game()


func spots() -> Dictionary:
	return SPOTS.get(at, {})


func _hover(id: String) -> void:
	if id == hovered or overlay == null:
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


func _to_screen(point: Vector3) -> Vector2:
	return _offset() + camera.unproject_position(point) * _scale()


## Where the monitor's picture appears on screen in the current view.
func screen_rect() -> Rect2:
	var half := Vector3(SCREEN_SIZE.x, SCREEN_SIZE.y, 0.0) / 2.0
	var top_left := _to_screen(SCREEN_CENTER + Vector3(-half.x, half.y, 0.0))
	return Rect2(top_left, _to_screen(SCREEN_CENTER + Vector3(half.x, -half.y, 0.0)) - top_left)


func spot_at(pos: Vector2) -> String:
	var p := (pos - _offset()) / _scale()
	var origin := camera.project_ray_origin(p)
	var dir := camera.project_ray_normal(p)
	var best := ""
	var best_d := INF
	for id in spots():
		for box: AABB in spots()[id]["boxes"]:
			var hit = box.intersects_ray(origin, dir)
			if hit != null and origin.distance_to(hit) < best_d:
				best_d = origin.distance_to(hit)
				best = id
	return best


## The outlines of a spot's boxes as they appear on screen.
func outlines(id: String) -> Array:
	var out: Array = []
	for box: AABB in spots()[id]["boxes"]:
		var points := PackedVector2Array()
		for i in 8:
			var corner := box.get_endpoint(i)
			if not camera.is_position_behind(corner):
				points.append(_to_screen(corner))
		out.append(Geometry2D.convex_hull(points))
	return out


func _draw_overlay() -> void:
	if hovered == "" or not spots().has(hovered):
		return
	var around := Rect2()
	for hull: PackedVector2Array in outlines(hovered):
		if hull.size() < 4:
			continue
		overlay.draw_colored_polygon(hull.slice(0, hull.size() - 1), Color(ACCENT, 0.10))
		overlay.draw_polyline(hull, Color(ACCENT, 0.9), 3.0, true)
		for p in hull:
			around = Rect2(p, Vector2.ZERO) if around == Rect2() else around.expand(p)
	var text: String = "Click again to quit" if quit_armed else spots()[hovered]["name"]
	var font := get_theme_default_font()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var where := Vector2(clampf(around.get_center().x - wide / 2.0, 8.0, size.x - wide - 8.0), maxf(around.position.y - 12.0, 30.0))
	overlay.draw_rect(Rect2(where + Vector2(-8, -22), Vector2(wide + 16, 30)), Color(0.05, 0.03, 0.09, 0.85))
	overlay.draw_string(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)


func _on_overlay_input(event: InputEvent) -> void:
	if moving:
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
	var step := int(event.is_action_pressed("ui_right")) - int(event.is_action_pressed("ui_left"))
	var ids := spots().keys()
	if step != 0 and not ids.is_empty():
		var i := ids.find(hovered)
		_hover(ids[posmod(i + step, ids.size())] if i >= 0 else ids[mini(1, ids.size() - 1)])
	elif event.is_action_pressed("ui_accept") and hovered != "":
		activate(hovered)
	elif event.is_action_pressed("ui_cancel"):
		if at != "room":
			go("room")
		quit_armed = false
		overlay.queue_redraw()
	else:
		return
	get_viewport().set_input_as_handled()
