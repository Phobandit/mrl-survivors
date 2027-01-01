extends PanelContainer
## A window on the PC desktop: a title bar (drag it to move the window) with minimize and close
## buttons, and a `content` box below for the window's own controls. Subclasses fill content in
## _build(). Opens centered; Esc closes it (the desktop routes Esc here first). Minimize hides it
## to a taskbar button (pc_desktop.gd), keeping everything as it was.

signal closed
signal minimize_requested

const UI = preload("res://scripts/ui/ui.gd")
const T = preload("res://scripts/ui/pc/pc_theme.gd")
const ACCENT := Color("8f74e8")

var title := "Window"
var content_margin := 20  # space around content (apps that fill the window set 0)
var content: VBoxContainer
var _dragging := false
var minimize_button: Button


func _ready() -> void:
	add_theme_stylebox_override("panel", T.box(T.BACK, T.INK, 2.0))
	var v := UI.vbox(0)
	add_child(v)

	var bar := PanelContainer.new()
	var bar_style := T.box(T.BAR, Color(0, 0, 0, 0), 4.0)
	bar_style.border_color = T.INK
	bar_style.border_width_bottom = 2
	bar_style.content_margin_left = 14
	bar.add_theme_stylebox_override("panel", bar_style)
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	bar.gui_input.connect(_on_bar_input)
	v.add_child(bar)
	var row := UI.hbox(8)
	bar.add_child(row)
	var t := UI.label("> " + Loc.t(title).to_upper(), 16, Color.WHITE)
	T.text(t, 32)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # translated above
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	var mini := UI.button("_", 14)
	T.button(mini, 24)
	mini.custom_minimum_size = Vector2(30, 28)
	mini.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mini.tooltip_text = Loc.t("Minimize")
	mini.focus_mode = Control.FOCUS_NONE
	mini.pressed.connect(func(): minimize_requested.emit())
	Tutorial.tag(mini, "window_minimize")
	row.add_child(mini)
	minimize_button = mini
	var x := UI.button("x", 14)
	T.button(x, 24, T.BACK, T.LINE, T.ACCENT)
	x.custom_minimum_size = Vector2(30, 28)
	x.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	x.tooltip_text = Loc.t("Close")  # translated here: the button itself doesn't auto-translate
	x.pressed.connect(close)
	Tutorial.tag(x, "window_close")
	row.add_child(x)

	var m := UI.margin(content_margin)
	v.add_child(m)
	content = UI.vbox(14)
	m.add_child(content)
	_build()
	_center.call_deferred()


## Subclasses add their controls to `content` here.
func _build() -> void:
	pass


func close() -> void:
	closed.emit()
	queue_free()


func _center() -> void:
	var parent := get_parent_area_size()
	position = ((parent - size) / 2.0).round()


func _on_bar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		# Stay on screen: at least part of the title bar remains reachable
		var parent := get_parent_area_size()
		position = (position + event.relative).clamp(Vector2(-size.x + 80, 0), parent - Vector2(80, 40))
