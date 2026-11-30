extends Control
## The game's opening (and the PC's boot): the title logo and a filling bar on black. Any key, click or controller
## button skips it.

signal finished

const UI = preload("res://scripts/ui/ui.gd")
const TITLE_LOGO: Texture2D = preload("res://assets/ui/title_logo.png")
const DURATION := 1.2

var _t := 0.0
var _done := false
var _bar: ProgressBar


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("05060a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := UI.vbox(14)
	center.add_child(v)
	# The game's pixel-art title logo, scaled 2x with nearest filtering so it stays crisp
	var logo := TextureRect.new()
	logo.texture = TITLE_LOGO
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = TITLE_LOGO.get_size() * 2.0
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(logo)
	v.add_child(UI.label("Starting up...", 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(260, 8)
	_bar.add_theme_stylebox_override("background", UI.style(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 4, 0, 0.0))
	_bar.add_theme_stylebox_override("fill", UI.style(Color("8f74e8"), Color(0, 0, 0, 0), 4, 0, 0.0))
	v.add_child(_bar)
	var skip := UI.label("Press any key to skip", 13, Color(0.45, 0.47, 0.58), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(skip)


func _process(delta: float) -> void:
	_t += delta
	_bar.value = _t / DURATION
	if _t >= DURATION:
		skip()


func skip() -> void:
	if _done:
		return
	_done = true
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	var pressed: bool = event.is_pressed() and not event.is_echo()
	if pressed and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		skip()
