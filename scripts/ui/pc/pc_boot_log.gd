extends Control
## The boot log, after the boot screen (pc_boot.gd): MRL-OS's start-up lines and a block bar,
## Art's "B1-a" (TODO 153). It fills unevenly, stalling now and then, and the log lines appear as it does.
## Each boot slips two lines from POOL in among the fixed ones. Any key, click or controller
## button skips it, but nothing on screen says so (it would break the illusion; feedback 2026-12-01).

signal finished

const T = preload("res://scripts/ui/pc/pc_theme.gd")
const Scanlines = preload("res://scripts/ui/pc/pc_scanlines.gd")
const DURATION := 2.4  # was 1.2: a little longer, so it reads as a load
const BLOCKS := 48
const LAST := ["loading user profiles", ".."]
const FIXED := [["memory check", "OK"], ["display adapter", "OK"], ["sound device", "OK"], ["mounting /toybox", "OK"]]
const POOL := [
	["checking your hardware", "NICE"],
	["spinning up your hard drive", "OH MY"],
	["floppy drive detected", "NOT FOR LONG"],
	["inserting user key", "GENTLY"],
	["mounting your volumes", "EAGERLY"],
	["establishing handshake", "HOLD IT LONGER"],
	["expanding memory", "IMPRESSIVE"],
	["probing open ports", "OOH"],
	["syncing with your device", "IN RHYTHM"],
	["thermal check", "RUNNING HOT"],
	["overclocking", "DON'T STOP"],
	["granting root access", "BE GENTLE"],
	["lowering the firewall", "JUST FOR YOU"],
	["scanning the back door", "NOT TONIGHT"],
	["clearing browser history", "YOU'RE WELCOME"],
	["uploading affection.dll", "ALL OF IT"],
]

var log_lines: Array = []  # [text, state, from the pool]
var _t := 0.0
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	log_lines = pick_lines()
	add_child(Scanlines.new())


## The fixed lines in order, with two different POOL lines somewhere after the first and before
## the last.
static func pick_lines() -> Array:
	var out: Array = []
	for l in FIXED + [LAST]:
		out.append([l[0], l[1], false])
	var pool: Array = POOL.duplicate()
	pool.shuffle()
	for i in 2:
		out.insert(randi_range(1, out.size() - 1), [pool[i][0], pool[i][1], true])
	return out


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= DURATION:
		skip()


func _draw() -> void:
	var font := T.font()
	var full := load_curve(_t / DURATION)
	draw_rect(Rect2(Vector2.ZERO, size), T.BACK)
	_text(Vector2(70, 56), "MRL-OS  v2.7", 44, T.ACCENT)
	_text(Vector2(70, 104), "(c) MRL", 28, T.SOFT)
	var dot := font.get_string_size(".", HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	var column := dot * 32.0  # where the dots end
	for i in mini(1 + int(full * log_lines.size()), log_lines.size()):
		var line: Array = log_lines[i]
		var color: Color = T.ACCENT if line[2] else T.INK
		var y := 176.0 + i * 50.0
		var head := Loc.t(line[0]) + " "
		var dots := maxi(3, int((column - font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x) / dot))
		_text(Vector2(70, y), head + ".".repeat(dots), 36, color)
		var state: String = line[1]
		if state != "OK" and state != "..":  # those two read the same in every language
			state = Loc.t(state)
		_text(Vector2(630, y), "[ %s ]" % state, 36, color)
	_text(Vector2(70, 568), Loc.t("Starting MRL-OS"), 30, T.INK)
	draw_rect(Rect2(71, 611, 1138, 28), T.INK, false, 2.0)
	var step := 1132.0 / BLOCKS
	for i in int(BLOCKS * full):
		draw_rect(Rect2(76 + i * step, 616, step - 4.0, 18), T.INK)


## `at` is the text's top left corner.
func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := T.font()
	draw_string(font, at + Vector2(0, font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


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
		Sfx.stop("boot")  # skipped: the start-up sound (from pc_boot.gd) ends with it
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	var pressed: bool = event.is_pressed() and not event.is_echo()
	if pressed and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		skip()
