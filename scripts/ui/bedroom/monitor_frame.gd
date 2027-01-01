extends Control
## The bedroom seen from the chair, with the main monitor as the game's screen: whatever goes in
## `content` is drawn on it. The PC's pages are scaled onto it (pc_screen.gd); Test Lab runs are
## rendered into it (host()), to see how a run looks and plays there (said 2027-01-01).
## Debug builds: F10 steps through how much of the screen the monitor takes.

const Bedroom = preload("res://scripts/ui/bedroom/bedroom_screen.gd")
## The size pages and runs are laid out at.
const LOGICAL := Vector2i(1280, 720)
## Art's three camera distances: the monitor at 66%, 78% (the user's pick) and 90% of the width.
const DISTANCES := [0.698, 0.59, 0.512]

static var distance := 1  # index in DISTANCES, kept between screens

var room: Control
var content: Control       # sits exactly on the monitor's picture, LOGICAL in size
var viewport: SubViewport  # a run's own screen (host())


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room = Bedroom.new()
	room.from = "use"
	room.interactive = false
	room.powered = true  # only shown while the PC is in use
	add_child(room)
	content = Control.new()
	content.size = Vector2(LOGICAL)
	content.clip_contents = true
	add_child(content)
	room.resized.connect(_place)
	_place()


func _place() -> void:
	var away: float = DISTANCES[distance]
	room.camera.global_transform = Transform3D(Basis(), Bedroom.SCREEN_CENTER + Vector3(0, 0, away))
	var rect: Rect2 = room.screen_rect()
	content.position = rect.position
	content.scale = rect.size / Vector2(LOGICAL)


## Renders `node` (a run) on the monitor, in a screen of its own.
func host(node: Node) -> void:
	var box := SubViewportContainer.new()
	box.size = Vector2(LOGICAL)
	content.add_child(box)
	viewport = SubViewport.new()
	viewport.size = LOGICAL
	viewport.audio_listener_enable_2d = true
	viewport.canvas_item_default_texture_filter = ProjectSettings.get_setting(
		"rendering/textures/canvas_textures/default_texture_filter", Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR)
	box.add_child(viewport)
	viewport.add_child(node)


func _unhandled_key_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.pressed and not event.echo and event.keycode == KEY_F10:
		distance = (distance + 1) % DISTANCES.size()
		_place()
		get_viewport().set_input_as_handled()
