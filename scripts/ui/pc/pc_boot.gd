extends Control
## The game's opening (and the PC's boot): the title logo and a filling bar on black, made to feel
## like a real load: it fills unevenly, stalling now and then. Any key, click or controller button
## skips it, but nothing on screen says so (it would break the illusion; feedback 2026-12-01).

signal finished

const UI = preload("res://scripts/ui/ui.gd")
const TITLE_LOGO: Texture2D = preload("res://assets/ui/title_logo.png")
const DURATION := 2.4  # was 1.2: a little longer, so it reads as a load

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
	Sfx.play("boot", 0.0)  # computer start-up sounds (feedback 91)


func _process(delta: float) -> void:
	_t += delta
	_bar.value = load_curve(_t / DURATION)
	if _t >= DURATION:
		skip()


## How full the bar is at share x of the time: quick at first, a stall around 40-55%, a slow
## middle and a fast finish, like a real loading bar.
static func load_curve(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	if x < 0.3:
		return x / 0.3 * 0.42
	if x < 0.5:
		return 0.42 + (x - 0.3) / 0.2 * 0.04  # the stall
	if x < 0.85:
		return 0.46 + (x - 0.5) / 0.35 * 0.38
	return 0.84 + (x - 0.85) / 0.15 * 0.16


func skip() -> void:
	if _done:
		return
	_done = true
	if _t < DURATION:
		Sfx.stop("boot")  # skipped: the sound ends with the screen
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	var pressed: bool = event.is_pressed() and not event.is_echo()
	if pressed and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		skip()
