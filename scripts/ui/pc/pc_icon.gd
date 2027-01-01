extends Control
## One desktop icon (an entry from pc_apps.gd): image or placeholder tile, caption below.
## Click selects it; double-click, Enter or controller A (ui_accept) opens it.

signal opened(app: Dictionary)

const TILE := 64.0
const SIZE := Vector2(132, 110)

const T = preload("res://scripts/ui/pc/pc_theme.gd")

var app: Dictionary
var _texture: Texture2D = null
var _glyph: Texture2D = null  # the theme's pixel icon (white), tinted with the app's color
var _hover := false
var _caption: Label
var compact := false  # taskbar use: just the tile, no caption, selection or input (set before adding)


func _ready() -> void:
	custom_minimum_size = SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_glyph = T.glyph(String(app["id"]))
	var path: String = app.get("icon", "")
	if path != "" and ResourceLoader.exists(path):
		_texture = load(path)
	if compact:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_caption = Label.new()
	_caption.text = app["name"]
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	T.text(_caption, 24)
	_caption.add_theme_color_override("font_shadow_color", Color.BLACK)
	_caption.add_theme_constant_override("shadow_offset_x", 2)
	_caption.add_theme_constant_override("shadow_offset_y", 2)
	_caption.add_theme_constant_override("line_spacing", -6)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.position = Vector2(2, TILE + 14)
	_caption.size = Vector2(SIZE.x - 4, SIZE.y - TILE - 14)
	add_child(_caption)
	mouse_entered.connect(func():
		_hover = true
		Sfx.play("hover")
		queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func open() -> void:
	Sfx.play("click")
	opened.emit(app)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		grab_focus()
		if event.double_click:
			open()
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		open()


func _draw() -> void:
	var col: Color = T.APP_COLORS.get(app.get("id", ""), app.get("color", T.INK))
	var tile := Rect2(Vector2((SIZE.x - TILE) / 2.0, 8), Vector2(TILE, TILE))
	if not compact:
		var picked := has_focus()
		if picked and _caption != null:  # an accent block behind the caption
			var lines := mini(_caption.get_line_count(), 2)
			draw_rect(Rect2(4, TILE + 13, SIZE.x - 8, 22.0 * lines + 2), T.ACCENT)
		_caption.add_theme_color_override("font_color", T.BACK if picked else T.INK)
		_caption.add_theme_color_override("font_shadow_color", Color.TRANSPARENT if picked else Color.BLACK)
	draw_style_box(T.box(T.BACK.lightened(0.08) if _hover else T.BACK, col), tile)
	if _glyph != null:
		var s := Vector2(48, 48)
		draw_texture_rect(_glyph, Rect2(tile.get_center() - s / 2.0, s), false, col)
		return
	if _texture != null:  # no themed icon: the app's own image
		draw_texture_rect(_texture, tile.grow(-4), false)
		return
	# No themed icon yet: the drawn mark, or the initial
	if app.get("glyph", "") == "chat":
		_draw_chat(tile.get_center())
		return
	if app.get("glyph", "") == "case":
		_draw_case(tile.get_center())
		return
	if app.get("glyph", "") == "flask":
		_draw_flask(tile.get_center())
		return
	if app.get("glyph", "") == "armor":
		_draw_armor(tile.get_center())
		return
	if app.get("glyph", "") == "shop":
		_draw_shop(tile.get_center())
		return
	if app.get("glyph", "") == "book":
		_draw_book(tile.get_center())
		return
	if app.get("glyph", "") == "scroll":  # Quests: the same parchment as its window's mark
		preload("res://scripts/ui/pc/quests/quests_window.gd").ScrollGlyph.draw_scroll(self, tile.get_center(), 0.9)
		return
	var font := get_theme_default_font()
	var letter: String = Loc.t(app["name"]).substr(0, 1).to_upper()
	var fs := 34
	var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, tile.position + Vector2((TILE - w) / 2.0, TILE * 0.68), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.55))
	draw_string(font, tile.position + Vector2((TILE - w) / 2.0, TILE * 0.68), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## "chat" glyph: two overlapping speech bubbles (Parley's mark).
func _draw_chat(c: Vector2) -> void:
	draw_style_box(_box(Color(1, 1, 1, 0.5), Color(0, 0, 0, 0), 9, 0), Rect2(c + Vector2(-6, -18), Vector2(26, 20)))
	draw_style_box(_box(Color.WHITE, Color(0, 0, 0, 0), 10, 0), Rect2(c + Vector2(-20, -8), Vector2(29, 21)))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-14, 11), c + Vector2(-18, 20), c + Vector2(-5, 12)]), Color.WHITE)
	for i in 3:  # typing dots
		draw_circle(c + Vector2(-13 + i * 7.5, 2.5), 2.2, app.get("color", Color("6c6ff2")).darkened(0.2))


## "case" glyph: a little glass display cabinet with three lit shelves (Collection).
func _draw_case(c: Vector2) -> void:
	draw_rect(Rect2(c + Vector2(-16, -20), Vector2(32, 40)), Color("2a1a10"))
	draw_rect(Rect2(c + Vector2(-13, -17), Vector2(26, 34)), Color("1a1218"))
	for i in 3:
		var y := -15.0 + i * 11.0
		draw_rect(Rect2(c + Vector2(-12, y), Vector2(24, 1.5)), Color("ffd9a0"))  # LED
		draw_circle(c + Vector2(-5 + i * 5, y + 7), 2.6, [Color("ff8ee6"), Color("ffd36b"), Color("7fd4ff")][i])
		draw_rect(Rect2(c + Vector2(-13, y + 9.5), Vector2(26, 1)), Color(1, 1, 1, 0.5))  # glass shelf
	draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -17), c + Vector2(-6, -17), c + Vector2(-12, -5)]), Color(1, 1, 1, 0.18))


## "armor" glyph: a chest plate with pauldrons and a gold trim (Equipment).
func _draw_armor(c: Vector2) -> void:
	var ol := Color(0.1, 0.08, 0.14, 0.9)
	var plate := PackedVector2Array([c + Vector2(-8, -18), c + Vector2(-3, -13), c + Vector2(3, -13), c + Vector2(8, -18),
		c + Vector2(17, -14), c + Vector2(20, -4), c + Vector2(13, -2), c + Vector2(12, 16), c + Vector2(0, 20),
		c + Vector2(-12, 16), c + Vector2(-13, -2), c + Vector2(-20, -4), c + Vector2(-17, -14)])
	draw_colored_polygon(plate, Color(0.88, 0.9, 0.96))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -13), c + Vector2(3, -13), c + Vector2(8, -18), c + Vector2(17, -14),
		c + Vector2(20, -4), c + Vector2(13, -2), c + Vector2(12, 16), c + Vector2(0, 20)]), Color(0.66, 0.7, 0.8))  # shaded half
	var closed := plate.duplicate()
	closed.append(plate[0])
	draw_polyline(closed, ol, 2.0)
	draw_line(c + Vector2(0, -12), c + Vector2(0, 19), ol, 1.5)
	draw_polyline(PackedVector2Array([c + Vector2(-12, 4), c + Vector2(0, 8), c + Vector2(12, 4)]), Color("ffd36b"), 2.5)
	draw_circle(c + Vector2(0, -4), 3.0, Color("ffd36b"))


## "shop" glyph: a little storefront with a striped awning, a lit window and a crown sign (Royal Parlor).
func _draw_shop(c: Vector2) -> void:
	var ol := Color(0.1, 0.08, 0.14, 0.9)
	var wall := Rect2(c + Vector2(-17, -4), Vector2(34, 22))
	draw_rect(wall, Color("f3ecff"))
	draw_rect(wall, ol, false, 1.5)
	draw_rect(Rect2(c + Vector2(-13, 2), Vector2(12, 9)), Color("ffd36b"))  # lit shop window
	draw_rect(Rect2(c + Vector2(-13, 2), Vector2(12, 9)), ol, false, 1.0)
	draw_rect(Rect2(c + Vector2(3, 1), Vector2(9, 17)), Color("6b4fb3"))  # door
	draw_circle(c + Vector2(10, 10), 1.0, Color("ffd36b"))
	for i in 5:  # striped awning, scalloped edge
		var x := -20.0 + i * 8.0
		var col := Color("ff7eb6") if i % 2 == 0 else Color.WHITE
		draw_colored_polygon(PackedVector2Array([c + Vector2(x, -12), c + Vector2(x + 8, -12), c + Vector2(x + 8, -4), c + Vector2(x, -4)]), col)
		draw_circle(c + Vector2(x + 4, -4), 4.0, col)
	draw_line(c + Vector2(-20, -12), c + Vector2(20, -12), ol, 1.5)
	var crown := PackedVector2Array([c + Vector2(-7, -15), c + Vector2(-7, -22), c + Vector2(-3.5, -18), c + Vector2(0, -23),
		c + Vector2(3.5, -18), c + Vector2(7, -22), c + Vector2(7, -15)])  # the crown sign on the roof
	draw_colored_polygon(crown, Color("ffd36b"))
	draw_polyline(crown + PackedVector2Array([crown[0]]), ol, 1.2)


## "flask" glyph: a lab flask half full of bubbling green liquid (Test Lab).
func _draw_flask(c: Vector2) -> void:
	var glass := PackedVector2Array([c + Vector2(-5, -20), c + Vector2(5, -20), c + Vector2(5, -6), c + Vector2(17, 16),
		c + Vector2(14, 20), c + Vector2(-14, 20), c + Vector2(-17, 16), c + Vector2(-5, -6)])
	draw_colored_polygon(glass, Color(1, 1, 1, 0.9))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-9.5, 3), c + Vector2(9.5, 3), c + Vector2(15, 15.5),
		c + Vector2(12.5, 18), c + Vector2(-12.5, 18), c + Vector2(-15, 15.5)]), Color("5fe08a"))
	draw_rect(Rect2(c + Vector2(-7, -23), Vector2(14, 4)), Color.WHITE)  # rim
	for b in [[Vector2(-4, 10), 2.4], [Vector2(4, 13), 1.8], [Vector2(1, 6), 1.5], [Vector2(2, -2), 1.6], [Vector2(-1, -10), 1.2]]:
		draw_circle(c + b[0], b[1], Color("d8ffe4"))  # bubbles rising
	draw_line(c + Vector2(-2.5, -18), c + Vector2(-2.5, -8), Color(1, 1, 1, 0.6), 1.5)  # glint


## "book" glyph: an open book with lines of text and a ribbon bookmark (Glossary).
func _draw_book(c: Vector2) -> void:
	var ol := Color(0.1, 0.08, 0.14, 0.9)
	var left := PackedVector2Array([c + Vector2(-22, -14), c + Vector2(0, -10), c + Vector2(0, 18), c + Vector2(-22, 14)])
	var right := PackedVector2Array([c + Vector2(22, -14), c + Vector2(0, -10), c + Vector2(0, 18), c + Vector2(22, 14)])
	draw_colored_polygon(left, Color("f6efe0"))
	draw_colored_polygon(right, Color("e4dac4"))
	draw_polyline(left + PackedVector2Array([left[0]]), ol, 1.5)
	draw_polyline(right + PackedVector2Array([right[0]]), ol, 1.5)
	for i in 3:  # lines of text
		draw_line(c + Vector2(-18, -7 + i * 6), c + Vector2(-4, -4 + i * 6), Color(0.4, 0.33, 0.25, 0.6), 1.5)
		draw_line(c + Vector2(4, -4 + i * 6), c + Vector2(18, -7 + i * 6), Color(0.4, 0.33, 0.25, 0.6), 1.5)
	draw_rect(Rect2(c + Vector2(8, -13), Vector2(4, 14)), Color("e0605a"))  # ribbon


func _box(bg: Color, border: Color, radius: int = 8, width: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	return s
