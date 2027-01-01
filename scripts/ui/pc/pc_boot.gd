extends Control
## The boot screen, the first thing the PC shows: the MRL-OS logo with a small line and a bar
## under it, as an operating system starts up; the boot log (pc_boot_log.gd) follows. The look is
## Art's "B2. Logo on black" mock-up (tools/stage_art/bedroom_boot_login.py). Any key, click or
## controller button skips it.

signal finished

const T = preload("res://scripts/ui/pc/pc_theme.gd")
const Scanlines = preload("res://scripts/ui/pc/pc_scanlines.gd")
const BootLog = preload("res://scripts/ui/pc/pc_boot_log.gd")  # the bar fills the same way
const TITLE_LOGO: Texture2D = preload("res://assets/ui/title_logo.png")
const HEAD := Rect2(0, 0, 87, 73)  # the logo's character head
const SHADOW := Color("781e52")
const DURATION := 1.8
const BLOCKS := 24
const WORD_WIDTH := 660.0

var _t := 0.0
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(Scanlines.new())
	Sfx.play("boot", 0.0)  # computer start-up sounds (feedback 91); it runs on into the boot log


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= DURATION:
		skip()


func _draw() -> void:
	var font := T.font()
	draw_rect(Rect2(Vector2.ZERO, size), T.BACK)
	var head := HEAD.size * 4.0
	draw_texture_rect_region(TITLE_LOGO, Rect2(Vector2(640 - head.x / 2.0, 44), head), HEAD)
	var word_size := int(200.0 * WORD_WIDTH / font.get_string_size("MRL-OS", HORIZONTAL_ALIGNMENT_LEFT, -1, 200).x)
	var at := Vector2(640 - WORD_WIDTH / 2.0, 505)  # the baseline
	draw_string(font, at + Vector2(7, 7), "MRL-OS", HORIZONTAL_ALIGNMENT_LEFT, -1, word_size, SHADOW)
	draw_string(font, at, "MRL-OS", HORIZONTAL_ALIGNMENT_LEFT, -1, word_size, T.ACCENT)
	draw_rect(Rect2(421, 551, 438, 28), T.INK, false, 2.0)
	var step := 432.0 / BLOCKS
	for i in int(BLOCKS * BootLog.load_curve(_t / DURATION)):
		draw_rect(Rect2(426 + i * step, 556, step - 4.0, 18), T.INK)
	draw_string(font, Vector2(0, 592 + font.get_ascent(28)), Loc.t("Starting up..."), HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, T.SOFT)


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
