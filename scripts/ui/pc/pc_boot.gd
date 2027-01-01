extends Control
## The boot screen, the first thing the PC shows: a text-art head beside the MRL-OS wordmark, a
## terminal-style system readout and a block bar, Art's "A5-c" (TODO 153; source:
## tools/stage_art/bedroom_boot_a5.py). The boot log (pc_boot_log.gd) follows. Any key, click or
## controller button skips it, but nothing on screen says so.

signal finished

const T = preload("res://scripts/ui/pc/pc_theme.gd")
const Scanlines = preload("res://scripts/ui/pc/pc_scanlines.gd")
const BootLog = preload("res://scripts/ui/pc/pc_boot_log.gd")  # the bar fills the same way
const ART := "res://assets/ui/pc/boot/"  # head.png and wordmark.png, drawn 1:1
const PINK := Color("ff8ab0")
const SWATCHES := ["142a38", "346476", "70a8bc", "a0e8f5", "ff8ab0", "be96ff", "f5cd4b", "5feb91"]
const DURATION := 2.5  # long enough to read the readout
const BLOCKS := 68

var head: Texture2D = null
var wordmark: Texture2D = null
var _t := 0.0
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(ART + "head.png"):
		head = load(ART + "head.png")
	if ResourceLoader.exists(ART + "wordmark.png"):
		wordmark = load(ART + "wordmark.png")
	var lines := Scanlines.new()
	lines.darkness = 0.28
	add_child(lines)
	Sfx.play("boot", 0.0)  # computer start-up sounds (feedback 91); it runs on into the boot log


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= DURATION:
		skip()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), T.BACK)
	if head != null:
		draw_texture(head, Vector2(84, 123))
	if wordmark != null:
		draw_texture(wordmark, Vector2(620, 132))
	else:
		_text(Vector2(620, 132), "MRL-OS", 160, PINK)
	draw_line(Vector2(620, 320), Vector2(1140, 320), T.SOFT, 2.0)
	# The keys, "guest@bedroom", "MRL-OS 2.7" and "toysh" are the computer's own: not translated
	var rows := [["user", "guest@bedroom"], ["os", "MRL-OS 2.7"], ["shell", "toysh"],
		["toys", Loc.t("%d on file") % GameData.RELICS.size()], ["uptime", Loc.t("0 days, 0:00")]]
	for i in rows.size():
		_text(Vector2(620, 340 + i * 40), rows[i][0], 32, PINK)
		_text(Vector2(800, 340 + i * 40), rows[i][1], 32, T.INK)
	for i in SWATCHES.size():
		draw_rect(Rect2(620 + i * 44, 556, 38, 24), Color(SWATCHES[i]))
	draw_rect(Rect2(91, 637, 1098, 22), T.INK, false, 2.0)
	for i in int(BLOCKS * BootLog.load_curve(_t / DURATION)):
		draw_rect(Rect2(96 + i * 16, 642, 12, 12), T.INK)


## `at` is the text's top left corner.
func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := T.font()
	draw_string(font, at + Vector2(0, font_size * 0.8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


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
