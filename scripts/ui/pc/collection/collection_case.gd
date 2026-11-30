extends Control
## One glass display case of the Collection app, holding every toy of one tier:
##   tier 2 (dolls):   two tall black-lacquer cabinets, 2 x 2 large compartments each
##   tier 1 (figures): a dark-wood cabinet with three glass shelves (5, 4 and 4 figures)
##   tier 0 (merch):   a wide light-wood case with a pegboard back and staggered hooks
## Everything is drawn in code: frame, back, shelves, a warm LED strip at the top of every
## compartment, and a glass layer on top (diagonal reflections and edge highlights). Each toy is
## a ToySlot child, so the arrow keys / d-pad move between them.

signal chosen(id: String)

const ToySlot = preload("res://scripts/ui/pc/collection/toy_slot.gd")
const LED := Color(1.0, 0.84, 0.58)

var tier := 2
var slots: Array = []        # ToySlot nodes, in toy order
var _panes: Array = []        # Rect2 per glass pane (the glass layer draws over these)
var _compartments: Array = [] # Rect2 per compartment (back + LED drawn per compartment)
var _frames: Array = []       # [Rect2 outer, frame color, trim color] per cabinet
var _hooks: Array = []        # pegboard hook positions (merch)
var _glass: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_glass = Control.new()
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glass.draw.connect(_draw_glass)
	add_child(_glass)
	_layout.call_deferred()


## The toys of this case's tier, in data order.
func toy_ids() -> Array:
	var out: Array = []
	for id in GameData.RELICS:
		if int(GameData.RELICS[id]["rarity"]) == tier:
			out.append(id)
	return out


func _layout() -> void:
	if size.x < 10:
		return
	_panes.clear()
	_compartments.clear()
	_frames.clear()
	_hooks.clear()
	var places: Array = []  # Rect2 per toy
	match tier:
		2:
			places = _layout_dolls()
		1:
			places = _layout_figures()
		_:
			places = _layout_merch()
	var ids := toy_ids()
	if slots.is_empty():
		for id in ids:
			var s := ToySlot.new()
			s.toy_id = id
			s.chosen.connect(func(t): chosen.emit(t))
			add_child(s)
			slots.append(s)
		move_child(_glass, -1)
	for i in slots.size():
		if i < places.size():
			var r: Rect2 = places[i]
			slots[i].position = r.position
			slots[i].size = r.size
	queue_redraw()
	_glass.queue_redraw()


## Two tall cabinets side by side, 2 x 2 compartments each (8 places for the 7 dolls; the
## last stays an empty, lit compartment for a future doll).
func _layout_dolls() -> Array:
	var gap := 18.0
	var cab_w := (size.x - gap * 3.0) / 2.0
	var places: Array = []
	for c in 2:
		var outer := Rect2(Vector2(gap + c * (cab_w + gap), 8), Vector2(cab_w, size.y - 16))
		_frames.append([outer, Color("16121a"), Color("c9a15a")])
		var inner := outer.grow(-14)
		inner.position.y += 10  # crown molding on top
		inner.size.y -= 10
		var cw := (inner.size.x - 8) / 2.0
		var ch := (inner.size.y - 8) / 2.0
		for row in 2:
			for col in 2:
				var r := Rect2(inner.position + Vector2(col * (cw + 8), row * (ch + 8)), Vector2(cw, ch))
				_compartments.append(r)
				_panes.append(r)
				places.append(r.grow_individual(-6, -16, -6, -4))
	return places


## One cabinet, three glass shelves: 5, 4 and 4 figures.
func _layout_figures() -> Array:
	var outer := Rect2(Vector2(10, 8), Vector2(size.x - 20, size.y - 16))
	_frames.append([outer, Color("4a2e1c"), Color("8a5a34")])
	var inner := outer.grow(-14)
	var rows := [5, 4, 4]
	var rh := inner.size.y / rows.size()
	var places: Array = []
	for row in rows.size():
		var comp := Rect2(inner.position + Vector2(0, row * rh), Vector2(inner.size.x, rh - 6))
		_compartments.append(comp)
		var n: int = rows[row]
		var w := comp.size.x / n
		for i in n:
			places.append(Rect2(comp.position + Vector2(i * w + 4, 14), Vector2(w - 8, comp.size.y - 18)))
	_panes.append(inner)
	return places


## A wide case with a pegboard back; hooks in two staggered rows of three.
func _layout_merch() -> Array:
	var outer := Rect2(Vector2(10, 40), Vector2(size.x - 20, size.y - 80))
	_frames.append([outer, Color("b08a5a"), Color("e0c08a")])
	var inner := outer.grow(-14)
	_compartments.append(inner)
	_panes.append(inner)
	var places: Array = []
	var w := 170.0
	var h := (inner.size.y - 30) / 2.0
	for row in 2:
		var offset := 0.0 if row == 0 else w * 0.5
		var step := (inner.size.x - w * 3.0 - offset) / 4.0
		for i in 3:
			var x := inner.position.x + step + offset + i * (w + step)
			var y := inner.position.y + 14 + row * (h + 4)
			var place := Rect2(Vector2(x, y + 10), Vector2(w, h - 6))
			# The hook sits where the merch's ring hangs (toy_slot draws the toy in a rect inset
			# 22 px at the top and 8 at the bottom; toy_art._merch hangs its ring ~1.1 s above it)
			var art_h := place.size.y - 30.0
			var s := minf((w - 16.0) * 0.9, art_h * 0.78)
			_hooks.append(Vector2(x + w / 2.0, place.position.y + 22.0 + art_h - s * 1.12))
			places.append(place)
	return places


func _draw() -> void:
	for f in _frames:
		var outer: Rect2 = f[0]
		var frame: Color = f[1]
		var trim: Color = f[2]
		draw_rect(outer.grow(4), Color(0, 0, 0, 0.35))  # shadow
		draw_rect(outer, frame)
		draw_rect(Rect2(outer.position, Vector2(outer.size.x, 5)), frame.lightened(0.25))  # top edge catches the light
		draw_rect(Rect2(outer.position + Vector2(0, outer.size.y - 6), Vector2(outer.size.x, 6)), frame.darkened(0.35))
		draw_rect(outer.grow(-10), trim, false, 1.5)  # thin inner trim
	var back := Color("120e16") if tier == 2 else (Color("1d1410") if tier == 1 else Color("d9c4a0"))
	for comp in _compartments:
		var r: Rect2 = comp
		draw_rect(r, back)
		# warm LED strip at the top, its light falling down the back
		draw_rect(Rect2(r.position + Vector2(6, 2), Vector2(r.size.x - 12, 3)), LED)
		for i in 6:
			draw_rect(Rect2(r.position + Vector2(0, 5 + i * 8), Vector2(r.size.x, 8)), Color(LED, 0.07 * (6 - i) / 6.0))
		if tier == 1:  # the glass shelf the figures stand on
			var shelf := Rect2(Vector2(r.position.x, r.end.y - 2), Vector2(r.size.x, 6))
			draw_rect(shelf, Color(0.75, 0.9, 1.0, 0.35))
			draw_line(shelf.position, shelf.position + Vector2(shelf.size.x, 0), Color(1, 1, 1, 0.5), 1.0)
	if tier == 0 and not _compartments.is_empty():  # pegboard holes and hooks
		var r: Rect2 = _compartments[0]
		var y := r.position.y + 16.0
		while y < r.end.y - 8:
			var x := r.position.x + 14.0
			while x < r.end.x - 8:
				draw_circle(Vector2(x, y), 2.0, Color(0.45, 0.35, 0.22, 0.55))
				x += 22.0
			y += 22.0
		for hk in _hooks:
			draw_line(hk, hk + Vector2(0, 12), Color("8a8f9e"), 2.5)
			draw_circle(hk, 3.0, Color("b8bec9"))
	if tier == 2:  # the empty eighth compartment gets a small plaque
		var places_n := toy_ids().size()
		if _compartments.size() > places_n:
			var r: Rect2 = _compartments[places_n]
			var font := get_theme_default_font()
			var t := Loc.t("Coming soon")
			var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(font, r.get_center() + Vector2(-w / 2.0, 4), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.9, 0.7, 0.35))


## Glass over the compartments: two soft diagonal reflections and a bright edge.
func _draw_glass() -> void:
	for pane in _panes:
		var r: Rect2 = pane
		var a := r.position
		var w := r.size.x
		var h := r.size.y
		_glass.draw_colored_polygon(PackedVector2Array([a + Vector2(w * 0.08, 0), a + Vector2(w * 0.30, 0), a + Vector2(w * 0.02, h * 0.55), a + Vector2(0, h * 0.55), a + Vector2(0, h * 0.18)]), Color(1, 1, 1, 0.055))
		_glass.draw_colored_polygon(PackedVector2Array([a + Vector2(w * 0.36, 0), a + Vector2(w * 0.42, 0), a + Vector2(w * 0.08, h * 0.7), a + Vector2(w * 0.02, h * 0.7)]), Color(1, 1, 1, 0.07))
		_glass.draw_line(a + Vector2(1, 1), a + Vector2(w - 1, 1), Color(1, 1, 1, 0.22), 1.0)
		_glass.draw_line(a + Vector2(1, 1), a + Vector2(1, h - 1), Color(1, 1, 1, 0.16), 1.0)
