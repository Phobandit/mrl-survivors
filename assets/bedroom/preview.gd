extends Control
## Art check for the between-runs bedroom: bedroom.glb with its lights, drawn small and dithered like an old console.
## Keys 1-4 switch camera (room, shelf, pc, mrl). "-- <folder>" saves a picture from each camera there and quits.
## The real menu screen (clicking, camera moves) is the game code's job; this only shows how the art looks in Godot.

const SIZE := Vector2i(480, 270)
const VIEWS := ["room", "shelf", "pc", "mrl"]
const DITHER := "shader_type canvas_item;
void fragment() {
	int i = int(mod(floor(FRAGCOORD.x), 4.0)) + int(mod(floor(FRAGCOORD.y), 4.0)) * 4;
	const float BAYER[16] = {0.,8.,2.,10.,12.,4.,14.,6.,3.,11.,1.,9.,15.,7.,13.,5.};
	vec3 c = texture(TEXTURE, UV).rgb;
	COLOR = vec4(floor(c * 31.0 + (BAYER[i] + 0.5) / 16.0) / 31.0, 1.0);
}"

var view: SubViewport
var cameras := {}


func _ready() -> void:
	view = SubViewport.new()
	view.size = SIZE
	view.own_world_3d = true
	add_child(view)
	var room: Node3D = load("res://assets/bedroom/bedroom.glb").instantiate()
	view.add_child(room)
	for mesh: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			var m := mesh.get_active_material(s) as BaseMaterial3D
			if m:
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for c: Camera3D in room.find_children("*", "Camera3D", true, false):
		cameras[String(c.name)] = c
	_light()
	var screen := TextureRect.new()
	screen.texture = view.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = DITHER
	screen.material = ShaderMaterial.new()
	screen.material.shader = shader
	add_child(screen)
	_show("room")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_shoot(args[0])


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.022, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.42, 0.6)
	env.ambient_light_energy = 0.18
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var lights: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/bedroom/lights.json"))
	for d: Dictionary in lights:
		var l := OmniLight3D.new()
		l.position = Vector3(d.pos[0], d.pos[1], d.pos[2])
		l.light_color = Color(d.color[0], d.color[1], d.color[2])
		# the six small strips inside the toy cabinet pile up in Godot, so they are turned down
		l.light_energy = d.energy * (0.018 if d.type == "AREA" and d.size == 0.5 else 0.045)
		l.omni_range = 3.0
		l.omni_attenuation = 1.4
		l.light_specular = 0.1
		view.add_child(l)


func _show(name_: String) -> void:
	if cameras.has(name_):
		cameras[name_].current = true


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.keycode >= KEY_1 and event.keycode <= KEY_4:
		_show(VIEWS[event.keycode - KEY_1])


func _shoot(folder: String) -> void:
	for v in VIEWS:
		_show(v)
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(folder.path_join("godot_%s.png" % v))
		print("SHOT ", v, " ", img.get_size(), " cameras ", cameras.keys())
	get_tree().quit()
