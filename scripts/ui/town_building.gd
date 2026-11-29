extends Control
## One building in Haven (GameData.BASE_BUILDINGS), drawn in code. It works as a button:
## click it, or focus it with the arrow keys and press Enter, and it emits `activated`.
## Its look depends on its level (Meta.building_level): level 2 grows it and lights more
## windows, level 3 adds banners, gold trim and a glow. A name plate sits at its foot.

signal activated(id: String)

const SIZE := Vector2(230, 290)
const PLATE_H := 34.0          # name plate under the ground line
const WALL := Color("3b3546")  # stone / timber, lit by moonlight
const WALL_DARK := Color("2a2533")
const WOOD := Color("5a4334")
const WOOD_DARK := Color("3d2d24")
const ROOF := Color("2c2838")
const WINDOW := Color("ffcf6e")
const WINDOW_OFF := Color("1c1a24")
const GOLD := Color("ffd36b")

var id := ""
var def: Dictionary = {}
var level := 1
var accent := Color.WHITE
var t := 0.0
var lift := 0.0       # eases up while highlighted
var hot := false      # hovered or focused
var o := Vector2.ZERO  # ground point under the building's center


func setup(building_id: String) -> void:
	id = building_id
	def = GameData.BASE_BUILDINGS[id]
	accent = def["color"]
	level = Meta.building_level(id)


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = Vector2(SIZE.x / 2.0, SIZE.y)
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = ""
	mouse_entered.connect(func():
		if not has_focus():
			grab_focus())
	focus_entered.connect(func():
		hot = true
		Sfx.play("hover"))
	focus_exited.connect(func(): hot = false)
	t = randf() * 10.0


func _process(delta: float) -> void:
	t += delta
	lift = move_toward(lift, 1.0 if hot else 0.0, delta * 6.0)
	queue_redraw()


## Only the building itself and its plate take the mouse, not the empty corners of the box.
func _has_point(point: Vector2) -> bool:
	return absf(point.x - SIZE.x / 2.0) <= 100.0 and point.y >= 0.0 and point.y <= SIZE.y


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_activate()
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		_activate()


func _activate() -> void:
	Sfx.play("click")
	activated.emit(id)


# --- Drawing helpers: x from the building's center, y measured UP from the ground ----------

func _box(x: float, y: float, w: float, h: float, col: Color, filled: bool = true, width: float = 2.0) -> void:
	draw_rect(Rect2(o.x + x, o.y - y - h, w, h), col, filled, -1.0 if filled else width)


func _poly(pts: Array, col: Color) -> void:
	var p := PackedVector2Array()
	for q in pts:
		p.append(Vector2(o.x + q.x, o.y - q.y))
	draw_colored_polygon(p, col)


func _line(a: Vector2, b: Vector2, col: Color, width: float = 2.0) -> void:
	draw_line(Vector2(o.x + a.x, o.y - a.y), Vector2(o.x + b.x, o.y - b.y), col, width)


func _circle(c: Vector2, r: float, col: Color) -> void:
	draw_circle(Vector2(o.x + c.x, o.y - c.y), r, col)


func _arc(c: Vector2, r: float, a0: float, a1: float, col: Color, width: float = 2.0) -> void:
	draw_arc(Vector2(o.x + c.x, o.y - c.y), r, a0, a1, 32, col, width)


## A window: lit ones flicker very slightly. `seed_i` keeps the flicker apart per window.
func _window(x: float, y: float, w: float, h: float, lit: bool, seed_i: int = 0) -> void:
	_box(x - 2, y - 2, w + 4, h + 4, WALL_DARK)
	if lit:
		var k := 0.85 + 0.15 * sin(t * 2.3 + seed_i * 1.7)
		_box(x - 6, y - 6, w + 12, h + 12, Color(WINDOW, 0.10 * k))
		_box(x, y, w, h, WINDOW.darkened(0.15 * (1.0 - k)))
		_line(Vector2(x + w / 2.0, y), Vector2(x + w / 2.0, y + h), WALL_DARK, 2.0)
	else:
		_box(x, y, w, h, WINDOW_OFF)


## A hanging banner in the accent color (level 3).
func _banner(x: float, top: float, h: float = 46.0) -> void:
	var sway := sin(t * 1.6 + x * 0.05) * 2.0
	_line(Vector2(x - 12, top), Vector2(x + 12, top), WOOD_DARK, 3.0)
	_poly([Vector2(x - 10, top), Vector2(x + 10, top), Vector2(x + 10 + sway, top - h), Vector2(x + sway, top - h + 9), Vector2(x - 10 + sway, top - h)], accent.darkened(0.15))
	_line(Vector2(x - 10, top - 4), Vector2(x + 10, top - 4), GOLD, 2.0)
	_circle(Vector2(x + sway * 0.5, top - h * 0.45), 4.0, GOLD)


## A wall torch / lantern with a flickering glow.
func _torch(x: float, y: float) -> void:
	var f := 0.8 + 0.2 * sin(t * 11.0 + x) + 0.1 * sin(t * 17.0)
	_circle(Vector2(x, y + 8), 22.0 * f, Color(1.0, 0.6, 0.25, 0.10))
	_box(x - 2, y - 10, 4, 14, WOOD_DARK)
	_circle(Vector2(x, y + 8), 5.0 * f, Color(1.0, 0.55, 0.2))
	_circle(Vector2(x, y + 9), 2.5 * f, Color(1.0, 0.9, 0.55))


func _smoke(x: float, y: float, n: int = 4) -> void:
	for i in n:
		var k := fposmod(t * 0.35 + i / float(n), 1.0)
		_circle(Vector2(x + sin(k * 5.0 + i) * 6.0 + k * 14.0, y + k * 70.0), 5.0 + k * 9.0, Color(0.7, 0.7, 0.78, 0.28 * (1.0 - k)))


# --- Drawing -------------------------------------------------------------------------------

func _draw() -> void:
	o = Vector2(SIZE.x / 2.0, SIZE.y - PLATE_H - 4.0 * lift)
	# Highlight: a warm pool of light on the ground and a soft halo in the accent color
	if lift > 0.0:
		draw_set_transform(Vector2(o.x, o.y + 4.0 * lift), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, 118.0, Color(accent, 0.22 * lift))
		draw_set_transform(Vector2.ZERO)
	draw_set_transform(Vector2(o.x, o.y), 0.0, Vector2(1.0, 0.18))
	draw_circle(Vector2.ZERO, 92.0, Color(0, 0, 0, 0.35))  # contact shadow
	draw_set_transform(Vector2.ZERO)
	match id:
		"armory":
			_draw_armory()
		"barracks":
			_draw_barracks()
		"parlor":
			_draw_parlor()
		"workshop":
			_draw_workshop()
		"watchtower":
			_draw_watchtower()
	if level >= 3:  # floating motes of light around a fully upgraded building
		for i in 6:
			var k := fposmod(t * 0.18 + i / 6.0, 1.0)
			_circle(Vector2(sin(i * 2.1 + t * 0.7) * 80.0, 20.0 + k * 190.0), 2.0, Color(GOLD, 0.6 * sin(k * PI)))
	_draw_plate()


func _draw_plate() -> void:
	var font := ThemeDB.fallback_font
	var name_text: String = def["name"]
	var lv_text := Loc.t("Lv %d") % level
	var fs := 17
	var w := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + font.get_string_size(lv_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 34.0
	var top := SIZE.y - PLATE_H + 5.0
	var r := Rect2(SIZE.x / 2.0 - w / 2.0, top, w, 26.0)
	var border := accent if hot else accent.darkened(0.45)
	draw_rect(r.grow(2.0), Color(0, 0, 0, 0.5))
	draw_rect(r, WOOD_DARK.darkened(0.2) if not hot else WOOD.darkened(0.1))
	draw_rect(r, border, false, 2.0)
	var x := r.position.x + 12.0
	draw_string_outline(font, Vector2(x, top + 19), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(x, top + 19), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if hot else Color(0.88, 0.86, 0.92))
	x += font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 10.0
	draw_string(font, Vector2(x, top + 18), lv_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD if level >= GameData.BASE_MAX_LEVEL else accent.lightened(0.3))


## Stone keep with battlements; level 2 adds a forge annex, level 3 banners and gold trim.
func _draw_armory() -> void:
	var w := 140.0
	var h := 74.0 + 24.0 * (level - 1)
	if level >= 2:  # forge annex on the right, glowing
		_box(w / 2.0 - 8, 0, 52, 52, WALL_DARK)
		_poly([Vector2(w / 2.0 - 10, 52), Vector2(w / 2.0 + 46, 52), Vector2(w / 2.0 + 46, 62), Vector2(w / 2.0 - 10, 70)], ROOF)
		var g := 0.75 + 0.25 * sin(t * 6.0)
		_box(w / 2.0 + 8, 8, 24, 22, Color(1.0, 0.45, 0.15, g))
		_box(w / 2.0 + 30, 62, 10, 22, WALL)
		_smoke(w / 2.0 + 35, 86, 4)
	_box(-w / 2.0, 0, w, h, WALL)
	for i in 4:  # stone courses
		_line(Vector2(-w / 2.0, 18 + i * 20), Vector2(w / 2.0, 18 + i * 20), WALL_DARK, 1.0)
	# Battlements
	var merlons := 6
	var mw := w / (merlons * 2 - 1)
	for i in merlons:
		var mx := -w / 2.0 + i * mw * 2.0
		_box(mx, h, mw, 14, WALL)
		if level >= 3:
			_box(mx, h + 11, mw, 3, GOLD)
	if level >= 3:
		_box(-w / 2.0, h - 4, w, 4, GOLD)
	# Door with iron bands
	_box(-20, 0, 40, 50, WOOD_DARK)
	_arc(Vector2(0, 50), 20, PI, TAU, WOOD_DARK, 6.0)
	_poly([Vector2(-20, 50), Vector2(20, 50), Vector2(0, 66)], WOOD_DARK)
	for yy in [12.0, 34.0]:
		_line(Vector2(-20, yy), Vector2(20, yy), Color(0.15, 0.15, 0.18), 3.0)
	# Crossed-guns sign over the door
	var sy := h - 24.0
	_circle(Vector2(0, sy), 15.0, accent.darkened(0.5))
	_arc(Vector2(0, sy), 15.0, 0, TAU, accent, 2.0)
	_line(Vector2(-10, sy - 8), Vector2(10, sy + 8), Color(0.85, 0.85, 0.9), 3.0)
	_line(Vector2(10, sy - 8), Vector2(-10, sy + 8), Color(0.85, 0.85, 0.9), 3.0)
	# Arrow-slit windows
	_window(-54, 30, 10, 20, true, 1)
	_window(44, 30, 10, 20, level >= 2, 2)
	if level >= 2:
		_window(-54, 62, 10, 16, level >= 3, 3)
		_window(44, 62, 10, 16, true, 4)
	if level >= 3:
		_banner(-36, h - 6)
		_banner(36, h - 6)
		_torch(-30, 44)
		_torch(30, 44)


## Long timber hall with a pitched roof; level 2 adds a loft, level 3 torches and banner.
func _draw_barracks() -> void:
	var w := 176.0
	var h := 58.0
	# Flag pole on the left
	var ph := 120.0 + 20.0 * (level - 1)
	_line(Vector2(-w / 2.0 - 8, 0), Vector2(-w / 2.0 - 8, ph), WOOD_DARK, 3.0)
	var wave := sin(t * 3.0) * 3.0
	var fw := 30.0 + 10.0 * (level - 1)
	_poly([Vector2(-w / 2.0 - 7, ph), Vector2(-w / 2.0 - 7 + fw, ph - 4 + wave), Vector2(-w / 2.0 - 7 + fw, ph - 20 + wave), Vector2(-w / 2.0 - 7, ph - 18)], accent)
	_box(-w / 2.0, 0, w, h, WOOD)
	for i in 8:  # planks
		_line(Vector2(-w / 2.0 + 4 + i * 22, 0), Vector2(-w / 2.0 + 4 + i * 22, h), WOOD_DARK, 1.0)
	var roof_base := h
	if level >= 2:  # loft storey
		_box(-w / 2.0 + 18, h, w - 36, 34, WOOD.darkened(0.1))
		_window(-38, h + 8, 16, 16, true, 5)
		_window(22, h + 8, 16, 16, level >= 3, 6)
		roof_base = h + 34.0
		_box(-w / 2.0 - 6, h - 6, w + 12, 8, ROOF)  # eave between storeys
	var rx := w / 2.0 + 10 - (18.0 if level >= 2 else 0.0)
	_poly([Vector2(-rx, roof_base), Vector2(rx, roof_base), Vector2(0, roof_base + 46)], ROOF)
	_line(Vector2(-rx, roof_base), Vector2(0, roof_base + 46), accent.darkened(0.3) if level < 3 else GOLD, 3.0)
	_line(Vector2(rx, roof_base), Vector2(0, roof_base + 46), accent.darkened(0.3) if level < 3 else GOLD, 3.0)
	# Door and windows
	_box(-16, 0, 32, 44, WOOD_DARK)
	_circle(Vector2(9, 22), 2.5, GOLD)
	_window(-70, 20, 18, 18, true, 7)
	_window(-42, 20, 18, 18, level >= 2, 8)
	_window(24, 20, 18, 18, true, 9)
	_window(52, 20, 18, 18, level >= 3, 10)
	# Shield emblem in the gable
	_circle(Vector2(0, roof_base + 16), 9.0, accent)
	_arc(Vector2(0, roof_base + 16), 9.0, 0, TAU, Color(0.1, 0.1, 0.15), 2.0)
	if level >= 2:  # training dummy beside the hall
		_line(Vector2(w / 2.0 + 18, 0), Vector2(w / 2.0 + 18, 44), WOOD_DARK, 4.0)
		_line(Vector2(w / 2.0 + 6, 32), Vector2(w / 2.0 + 30, 32), WOOD_DARK, 4.0)
		_circle(Vector2(w / 2.0 + 18, 50), 7.0, Color("c9a66b"))
	if level >= 3:
		_torch(-26, 34)
		_torch(26, 34)
		_banner(-w / 2.0 + 14, h - 4, 40)


## The Royal Parlor: a neoclassical mansion with a columned portico and a pediment on wide
## steps. Level 2 adds two wings with a balustrade; level 3 a gilded dome, gold trim, lamps
## by the steps and banners on the wings.
func _draw_parlor() -> void:
	var stone := Color("6f6a7c")
	var stone_lit := Color("8d879b")
	var stone_dark := Color("4e4a5a")
	var trim := GOLD if level >= 3 else stone_lit.lightened(0.15)
	var top := 98.0 + 8.0 * (level - 1)   # top of the entablature
	var col_top := top - 12.0
	# Steps
	for i in 3:
		_box(-66 + i * 6, i * 5, 132 - i * 12, 5, stone_lit.darkened(0.1 * i))
	var floor_y := 15.0
	# Wings (level 2+): lower blocks either side, tall windows, balustrade on the roof
	if level >= 2:
		for s in [-1.0, 1.0]:
			var x0: float = -106.0 if s < 0 else 58.0
			var wh := 62.0 + 6.0 * (level - 2)
			_box(x0, 0, 48, wh, stone)
			_box(x0 - 2, wh, 52, 5, stone_lit)  # cornice
			for p in 6:  # balusters
				_box(x0 + 2 + p * 8, wh + 5, 4, 8, stone_lit.darkened(0.1))
			_box(x0 - 2, wh + 13, 52, 3, trim)
			_window(x0 + 8, 12, 12, 30, true, 20 + int(s))
			_window(x0 + 28, 12, 12, 30, level >= 3 or s > 0, 22 + int(s))
			if level >= 3:
				_banner(x0 + 24, wh - 2, 34)
	# Dome behind the pediment (level 3)
	if level >= 3:
		var dc := Vector2(0, top + 30)
		_box(-24, top + 8, 48, 24, stone)
		for i in 4:
			_box(-18 + i * 11, top + 12, 4, 16, stone_dark)
		var pts: Array = []
		for i in 17:
			var a := PI * i / 16.0
			pts.append(dc + Vector2(cos(a) * 26.0, sin(a) * 26.0))
		_poly(pts, accent.darkened(0.45))
		_arc(dc, 26.0, PI, TAU, GOLD, 2.5)
		_line(dc + Vector2(0, 26), dc + Vector2(0, 40), GOLD, 3.0)
		_circle(dc + Vector2(0, 42), 4.0, GOLD)
	# Main block behind the portico
	_box(-60, floor_y, 120, top - floor_y, stone)
	for i in 4:  # ashlar courses
		_line(Vector2(-60, floor_y + 18 + i * 18), Vector2(60, floor_y + 18 + i * 18), stone_dark, 1.0)
	# Door and tall windows between the columns
	_box(-11, floor_y, 22, 44, WOOD_DARK)
	_arc(Vector2(0, floor_y + 44), 11, PI, TAU, WOOD_DARK, 4.0)
	_box(-11, floor_y + 44, 22, 6, WOOD_DARK)
	_circle(Vector2(6, floor_y + 22), 2.0, GOLD)
	_window(-36, floor_y + 14, 12, 34, true, 24)
	_window(24, floor_y + 14, 12, 34, level >= 2, 25)
	_window(-36, floor_y + 54, 12, 14, level >= 3, 26)
	_window(24, floor_y + 54, 12, 14, true, 27)
	# Columns: base, fluted shaft, capital
	for cx in [-52.0, -21.0, 21.0, 52.0]:
		_box(cx - 7, floor_y, 14, 5, stone_lit)
		_box(cx - 5, floor_y + 5, 10, col_top - floor_y - 10, stone_lit.lightened(0.08))
		_line(Vector2(cx - 1.5, floor_y + 7), Vector2(cx - 1.5, col_top - 7), stone, 1.0)
		_line(Vector2(cx + 2.0, floor_y + 7), Vector2(cx + 2.0, col_top - 7), stone, 1.0)
		_box(cx - 8, col_top - 5, 16, 5, trim if level >= 3 else stone_lit)
	# Entablature and pediment
	_box(-64, col_top, 128, 12, stone_lit)
	_line(Vector2(-64, col_top + 4), Vector2(64, col_top + 4), stone, 1.0)
	_poly([Vector2(-68, top), Vector2(68, top), Vector2(0, top + 32)], stone_lit)
	_poly([Vector2(-54, top + 4), Vector2(54, top + 4), Vector2(0, top + 25)], stone_dark)
	_line(Vector2(-68, top), Vector2(0, top + 32), trim, 2.5)
	_line(Vector2(68, top), Vector2(0, top + 32), trim, 2.5)
	_line(Vector2(-68, top), Vector2(68, top), trim, 2.0)
	# Royal crest in the pediment: a little crown
	var cy := top + 9.0
	_poly([Vector2(-9, cy), Vector2(9, cy), Vector2(9, cy + 8), Vector2(5, cy + 4), Vector2(0, cy + 10), Vector2(-5, cy + 4), Vector2(-9, cy + 8)], accent if level < 3 else GOLD)
	if level >= 3:  # lamps flanking the steps
		_torch(-72, 6)
		_torch(72, 6)
	# Stars still drift over the royal house at night
	for i in 2 + level:
		var sp := Vector2(sin(i * 2.4) * 90.0, top + 60.0 + fposmod(i * 37.0, 50.0))
		var k := 0.5 + 0.5 * sin(t * 2.0 + i)
		_circle(sp, 1.2 + k, Color(accent.lightened(0.6), 0.3 + 0.4 * k))

## Brick workshop with a shed roof, chimney smoke and a turning gear; level 2 adds a crane,
## level 3 a glowing gear and lanterns.
func _draw_workshop() -> void:
	var w := 150.0
	var h := 64.0 + 20.0 * (level - 1)
	var brick := Color("4a3438")
	_box(w / 2.0 - 34, h, 16, 34 + 8 * level, brick.darkened(0.2))  # chimney
	_smoke(w / 2.0 - 26, h + 34 + 8 * level, 3 + level)
	if level >= 2:  # second chimney
		_box(-w / 2.0 + 22, h, 12, 26, brick.darkened(0.25))
		_smoke(-w / 2.0 + 28, h + 26, 3)
	_box(-w / 2.0, 0, w, h, brick)
	for row in int(h / 12.0):  # bricks
		var yy := 6.0 + row * 12.0
		_line(Vector2(-w / 2.0, yy), Vector2(w / 2.0, yy), brick.darkened(0.3), 1.0)
	_poly([Vector2(-w / 2.0 - 8, h), Vector2(w / 2.0 + 8, h), Vector2(w / 2.0 + 8, h + 12), Vector2(-w / 2.0 - 8, h + 34)], ROOF)
	# Big sliding door
	_box(-w / 2.0 + 14, 0, 50, 46, WOOD_DARK)
	_line(Vector2(-w / 2.0 + 39, 0), Vector2(-w / 2.0 + 39, 46), WOOD, 2.0)
	_line(Vector2(-w / 2.0 + 14, 46), Vector2(-w / 2.0 + 64, 0), WOOD, 2.0)
	_window(18, 18, 18, 16, true, 15)
	_window(44, 18, 18, 16, level >= 2, 16)
	# Gear on the facade
	var gc := Vector2(30, h - 6 + (6.0 if level >= 2 else 0.0))
	var teeth := 8
	var gr := 13.0 + 2.0 * level
	var gcol := accent if level < 3 else GOLD
	if level >= 3:
		_circle(gc, gr + 12.0, Color(GOLD, 0.15 + 0.05 * sin(t * 3.0)))
	for i in teeth:
		var a := t * 0.9 + TAU * i / teeth
		_line(gc + Vector2(cos(a), sin(a)) * (gr - 2), gc + Vector2(cos(a), sin(a)) * (gr + 5), gcol, 5.0)
	_circle(gc, gr, gcol.darkened(0.2))
	_circle(gc, gr * 0.4, brick.darkened(0.3))
	if level >= 2:  # crane arm with a hanging crate
		var cx := -w / 2.0 - 4
		_line(Vector2(cx, 0), Vector2(cx, h + 46), WOOD_DARK, 4.0)
		_line(Vector2(cx, h + 46), Vector2(cx - 40, h + 40), WOOD_DARK, 4.0)
		var sw := sin(t * 1.2) * 3.0
		_line(Vector2(cx - 36, h + 41), Vector2(cx - 36 + sw, h + 10), Color(0.6, 0.6, 0.6), 1.0)
		_box(cx - 45 + sw, h - 6, 18, 16, WOOD)
	if level >= 3:
		_torch(-6, 40)
		_banner(w / 2.0 - 12, h - 8, 40)


## Wooden lookout tower on stilts; level 2 makes it taller with a ladder, level 3 lights a
## beacon fire on top.
func _draw_watchtower() -> void:
	var ph := 118.0 + 30.0 * (level - 1)  # platform height
	var lw := 46.0   # leg spread at the ground
	var tw := 34.0   # leg spread under the platform
	for s in [-1.0, 1.0]:
		_line(Vector2(s * lw, 0), Vector2(s * tw, ph), WOOD_DARK, 6.0)
	var braces := 2 + level
	for i in braces:  # cross bracing
		var y0 := ph * i / braces
		var y1 := ph * (i + 1) / braces
		var x0 := lerpf(lw, tw, y0 / ph)
		var x1 := lerpf(lw, tw, y1 / ph)
		_line(Vector2(-x0, y0), Vector2(x1, y1), WOOD, 3.0)
		_line(Vector2(x0, y0), Vector2(-x1, y1), WOOD, 3.0)
	if level >= 2:  # ladder
		_line(Vector2(-6, 0), Vector2(-6, ph), WOOD.lightened(0.1), 2.0)
		_line(Vector2(6, 0), Vector2(6, ph), WOOD.lightened(0.1), 2.0)
		for i in int(ph / 14.0):
			_line(Vector2(-6, 7 + i * 14), Vector2(6, 7 + i * 14), WOOD.lightened(0.1), 2.0)
	# Platform and lookout cabin
	_box(-50, ph, 100, 8, WOOD_DARK)
	_box(-40, ph + 8, 80, 38, WOOD)
	for i in 5:
		_line(Vector2(-40 + i * 20, ph + 8), Vector2(-40 + i * 20, ph + 46), WOOD_DARK, 1.0)
	_window(-28, ph + 18, 20, 16, true, 17)
	_window(8, ph + 18, 20, 16, level >= 2, 18)
	_poly([Vector2(-50, ph + 46), Vector2(50, ph + 46), Vector2(0, ph + 82)], ROOF)
	_line(Vector2(-50, ph + 46), Vector2(0, ph + 82), accent.darkened(0.3) if level < 3 else GOLD, 3.0)
	_line(Vector2(50, ph + 46), Vector2(0, ph + 82), accent.darkened(0.3) if level < 3 else GOLD, 3.0)
	# Pennant on the roof tip
	var top := ph + 82.0
	_line(Vector2(0, top), Vector2(0, top + 24), WOOD_DARK, 2.0)
	var wave := sin(t * 3.4) * 3.0
	_poly([Vector2(1, top + 24), Vector2(24 + 6 * level, top + 19 + wave), Vector2(1, top + 13)], accent)
	if level >= 3:  # beacon fire on a bracket at the cabin's side
		var f := 0.85 + 0.15 * sin(t * 9.0) + 0.08 * sin(t * 15.0)
		var bc := Vector2(58, ph + 30)
		_line(Vector2(40, ph + 22), bc + Vector2(0, -6), WOOD_DARK, 3.0)
		_circle(bc + Vector2(0, 6), 30.0 * f, Color(1.0, 0.65, 0.3, 0.07))
		_circle(bc + Vector2(0, 6), 16.0 * f, Color(1.0, 0.65, 0.3, 0.12))
		_poly([bc + Vector2(-8, -4), bc + Vector2(8, -4), bc + Vector2(2, 18 * f), bc + Vector2(-2, 14 * f)], Color(1.0, 0.55, 0.2))
		_circle(bc + Vector2(0, 2), 4.0, Color(1.0, 0.92, 0.6))
		_banner(-28, ph - 2, 40)
		_banner(28, ph - 2, 40)
