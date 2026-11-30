extends PanelContainer
## Desktop notification in the bottom-right corner, above the taskbar: an app's message with
## the sender's avatar, name and a preview. It slides in, stays SHOW_TIME seconds, then fades
## away. Hovering keeps it up; clicking it fires `clicked` (the desktop opens the
## conversation). show_message() again while it is up replaces the text and restarts the clock.

signal clicked(thread_id: String)

const PT = preload("res://scripts/ui/pc/parley/parley_theme.gd")
const Avatar = preload("res://scripts/ui/pc/parley/parley_avatar.gd")
const WIDTH := 340.0
const SHOW_TIME := 4.0
const FADE_TIME := 0.6
const MARGIN := 14.0

var bottom_gap := 48.0  # the taskbar's height
var thread_id := ""
var _hover := false
var _tween: Tween
var _row: HBoxContainer


func _ready() -> void:
	var s := PT.box(Color(0.11, 0.115, 0.13, 0.97), 10, 12)
	s.border_color = Color(1, 1, 1, 0.08)
	s.set_border_width_all(1)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 10
	add_theme_stylebox_override("panel", s)
	custom_minimum_size.x = WIDTH
	anchor_left = 1
	anchor_right = 1
	anchor_top = 1
	anchor_bottom = 1
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	modulate.a = 0.0
	visible = false
	mouse_entered.connect(func(): _hover = true)
	mouse_exited.connect(func(): _hover = false)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)


## Shows a message: sender profile (parley_store.gd profile()), its text, the app's name.
func show_message(tid: String, sender: Dictionary, text: String, app_name: String) -> void:
	thread_id = tid
	Tutorial.tag(self, "toast:" + tid)  # the tutorial points at "click this notification"
	for c in _row.get_children():
		c.queue_free()
	var av := Avatar.new(sender, 40.0)
	_row.add_child(av)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var n := PT.data_label(sender.get("name", ""), 15, sender.get("color", PT.HEADER))
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(n)
	top.add_child(PT.data_label(app_name, 12, PT.MUTED))
	var body := PT.data_label(text, 14, PT.TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.max_lines_visible = 2
	body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.custom_minimum_size.x = WIDTH - 90
	v.add_child(body)

	# Anchored bottom-right and growing up / left: the offsets mark that corner, and the panel
	# sizes itself to its content.
	var was_up := visible and modulate.a > 0.5
	visible = true
	offset_top = -bottom_gap - MARGIN
	offset_bottom = offset_top
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if not was_up:  # slide in from the right
		_set_right(-MARGIN + 40.0)
		_tween.set_parallel()
		_tween.tween_property(self, "modulate:a", 1.0, 0.2)
		_tween.tween_method(_set_right, -MARGIN + 40.0, -MARGIN, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.chain().tween_interval(SHOW_TIME)
	else:
		_set_right(-MARGIN)
		modulate.a = 1.0
		_tween.tween_interval(SHOW_TIME)
	_tween.chain().tween_callback(_fade)


func _set_right(x: float) -> void:
	offset_right = x
	offset_left = x


func _fade() -> void:
	if _hover or Tutorial.keeps_notification(thread_id):  # wait until the pointer leaves (or the tutorial is done with it)
		_tween = create_tween()
		_tween.tween_interval(0.5)
		_tween.tween_callback(_fade)
		return
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	_tween.tween_callback(func(): visible = false)


func dismiss() -> void:
	if _tween:
		_tween.kill()
	modulate.a = 0.0
	visible = false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tutorial_activate()


## Opens the conversation, as a click does (the tutorial calls this for keyboard and controller,
## since the notification can't take focus).
func tutorial_activate() -> void:
	Sfx.play("click")
	var tid := thread_id
	dismiss()
	clicked.emit(tid)
