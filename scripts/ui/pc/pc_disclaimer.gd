extends Control
## The very first screen when the game opens, before the boot load screen: a fan-project
## disclaimer typed out slowly on black. In an export it cannot be skipped: input is ignored until
## the whole text is shown and the "Press any button to continue" prompt appears; then any key,
## mouse click or controller button moves on to the boot screen. Debug builds can skip it at once.

signal finished

const UI = preload("res://scripts/ui/ui.gd")
const TEXT := "This is a fan-made, 100% AI-Slop project with zero affiliation to MRL or any of its branch companies."
const PROMPT := "Press any button to continue"
const LEAD_IN := 0.8  # black screen before the first letter
const CHARS_PER_SECOND := 16.0  # slow, deliberate typing
const PROMPT_DELAY := 1.0  # pause after the last letter before the prompt shows

var _t := 0.0
var _done := false
var debug_skip := true  # tests turn this off to check the export behaviour
var _text: Label
var _prompt: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("05060a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := UI.vbox(48)
	center.add_child(v)
	_text = UI.label(TEXT, 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(820, 0)
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING  # wrapping stays put while it types
	_text.visible_characters = 0
	v.add_child(_text)
	_prompt = UI.label(PROMPT, 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.modulate.a = 0.0
	v.add_child(_prompt)


## Seconds until the prompt shows (and input starts to count).
func prompt_time() -> float:
	return LEAD_IN + _text.get_total_character_count() / CHARS_PER_SECOND + PROMPT_DELAY


func can_continue() -> bool:
	return _t >= prompt_time() or skippable()


## Debug builds (the editor, test runs) can skip the disclaimer at any time. Exports can't.
func skippable() -> bool:
	return debug_skip and OS.is_debug_build()


func _process(delta: float) -> void:
	_t += delta
	var total := _text.get_total_character_count()
	_text.visible_characters = clampi(int((_t - LEAD_IN) * CHARS_PER_SECOND), 0, total)
	if _t >= prompt_time():
		# fades in, then pulses gently
		var since := _t - prompt_time()
		_prompt.modulate.a = minf(since / 0.5, 1.0) * (0.65 + 0.35 * cos(since * 3.0))


func finish() -> void:
	if _done or not can_continue():
		return
	_done = true
	finished.emit()


## _input, not _unhandled_input: the full-screen black ColorRect would swallow mouse clicks first.
func _input(event: InputEvent) -> void:
	var pressed: bool = event.is_pressed() and not event.is_echo()
	if pressed and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()  # swallowed even before the prompt (unskippable)
		finish()
