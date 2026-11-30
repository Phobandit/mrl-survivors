extends Control
## One icon on Parley's server rail: the Direct Messages home button or a server. A pill on the
## left marks it (short when unread, taller on hover, tall when selected), and the icon morphs
## from a circle to a rounded square on hover / when selected. A red badge shows unread counts
## (home button only; servers show the unread pill).

signal pressed

const PT = preload("res://scripts/ui/pc/parley/parley_theme.gd")
const SIZE := 48.0
const WIDTH := 72.0

var label_text := ""   # tooltip (the server's name)
var color := PT.ACCENT
var initials := ""      # shown when there is no glyph
var glyph := ""         # "home": the app's speech-bubble mark
var selected := false: set = set_selected
var unread := 0: set = set_unread
var badge_count := 0: set = set_badge

var _hover := false
var _morph := 0.0:  # 0 = circle, 1 = rounded square
	set(v):
		_morph = v
		queue_redraw()
var _pill := 0.0:   # pill height
	set(v):
		_pill = v
		queue_redraw()


func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, SIZE + 8)
	tooltip_text = label_text
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func():
		_hover = true
		Sfx.play("hover")
		_animate())
	mouse_exited.connect(func():
		_hover = false
		_animate())
	_morph = 1.0 if selected else 0.0
	_pill = _pill_target()


func set_selected(v: bool) -> void:
	selected = v
	_animate()


func set_unread(v: int) -> void:
	unread = v
	_animate()


func set_badge(v: int) -> void:
	badge_count = v
	queue_redraw()


func _pill_target() -> float:
	if selected:
		return 40.0
	if _hover:
		return 20.0
	return 8.0 if unread > 0 else 0.0


func _animate() -> void:
	if not is_inside_tree():
		return
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_morph", 1.0 if selected or _hover else 0.0, 0.15)
	tw.tween_property(self, "_pill", _pill_target(), 0.15)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
		accept_event()
		Sfx.play("click")
		pressed.emit()


func _draw() -> void:
	var top := (size.y - SIZE) / 2.0
	var rect := Rect2(Vector2((WIDTH - SIZE) / 2.0, top), Vector2(SIZE, SIZE))
	if _pill > 0.5:
		var pill := StyleBoxFlat.new()
		pill.bg_color = PT.HEADER
		pill.corner_radius_top_right = 4
		pill.corner_radius_bottom_right = 4
		draw_style_box(pill, Rect2(Vector2(0, size.y / 2.0 - _pill / 2.0), Vector2(4, _pill)))
	var lit := selected or _hover
	var bg := color if lit or glyph == "" else PT.CHAT
	if glyph == "home" and not lit:
		bg = PT.CHAT
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(int(lerpf(SIZE / 2.0, 16.0, _morph)))
	s.anti_aliasing = true
	draw_style_box(s, rect)
	var fg := Color.WHITE if lit or glyph == "" else PT.TEXT
	if glyph == "home":
		_draw_bubble(rect.get_center(), fg)
	else:
		var font := get_theme_default_font()
		var fs := 17
		var w := font.get_string_size(initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, rect.get_center() + Vector2(-w / 2.0, fs * 0.36), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fg)
	if badge_count > 0:
		var t := str(badge_count)
		var font := get_theme_default_font()
		var bw := maxf(18.0, font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10.0)
		var br := Rect2(rect.end - Vector2(bw - 2, 18), Vector2(bw, 18))
		var b := StyleBoxFlat.new()
		b.bg_color = PT.UNREAD
		b.set_corner_radius_all(9)
		b.border_color = PT.RAIL
		b.set_border_width_all(3)
		b.expand_margin_left = 3
		b.expand_margin_right = 3
		b.expand_margin_top = 3
		b.expand_margin_bottom = 3
		draw_style_box(b, br)
		draw_string(font, br.position + Vector2((bw - font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) / 2.0, 13), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


## Parley's mark (original): two overlapping speech bubbles.
func _draw_bubble(c: Vector2, col: Color) -> void:
	var back := Rect2(c + Vector2(-4, -13), Vector2(18, 14))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col, 0.55)
	sb.set_corner_radius_all(6)
	draw_style_box(sb, back)
	var front := Rect2(c + Vector2(-14, -6), Vector2(20, 15))
	sb = StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(7)
	draw_style_box(sb, front)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-10, 7), c + Vector2(-13, 14), c + Vector2(-4, 8)]), col)
