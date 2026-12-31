extends "res://scripts/ui/weapon_icon.gd"
## A held weapon in the run HUD: the weapon's icon in a rounded frame of its colour, with its
## level in the top-right corner (gold once maxed) and a pip along the bottom for each trait
## taken (event traits in the event colour). Same frame and badge style as TraitIcon.
## empty = an unused weapon slot (dim frame only).

const UI = preload("res://scripts/ui/ui.gd")

var level := 1
var maxed := false
var traits := 0
var event_traits := 0  # shown as gold stars in a column left of the frame (GameData.EVENT_TRAIT_SLOTS)
var empty := false
var melee_slot := false  # the melee-only slot: an empty one shows a faint sword


func _draw() -> void:
	# The frame is inset from the top and right so the level badge fits inside this control.
	var full: float = minf(size.x, size.y)
	var inset := full * 0.12
	var s: float = full - inset
	var k := s / 48.0
	var ox := star_width(full)  # room for the event-trait stars on the left
	var c := Vector2(ox + s / 2.0, inset + s / 2.0)
	var col: Color = Color("5a6478") if empty else color_of(weapon_id)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.07, 0.11, 0.85).lerp(col, 0.15)
	box.border_color = col
	box.set_border_width_all(maxi(1, roundi(2.0 * k)))
	box.set_corner_radius_all(roundi(8.0 * k))
	if empty:
		box.bg_color = Color(0.06, 0.07, 0.11, 0.45)
		box.border_color = Color(col, 0.5)
	if UI.c():  # terminal skin: square frame, the weapon colour only as a cyan/magenta edge
		box.set_corner_radius_all(0)
		box.bg_color = UI.C_BG
		box.border_color = UI.C_DIM if empty else UI.C_MAGENTA
	draw_style_box(box, Rect2(Vector2(c.x - s / 2.0, c.y - s / 2.0), Vector2(s, s)))
	if UI.c() and not empty:
		draw_rect(Rect2(c.x - s / 2.0 - 3.0, c.y - s / 2.0, 3.0, s), UI.C_CYAN)
	if empty:
		if melee_slot:  # faint crossed-sword mark: only melee weapons fit here
			var faint := Color(0.75, 0.8, 0.9, 0.3)
			for sx in [-1.0, 1.0]:
				draw_line(c + Vector2(-12 * sx, 12) * k, c + Vector2(12 * sx, -12) * k, faint, 2.5 * k)
				draw_line(c + Vector2(-14 * sx, 6) * k, c + Vector2(-6 * sx, 14) * k, faint, 2.5 * k)
		return
	_draw_weapon(c + Vector2(0, -2.0 * k), s * 0.44)
	# Event traits: a column of stars left of the frame, bottom up, lit once taken
	var slots: int = GameData.EVENT_TRAIT_SLOTS
	for i in slots:
		var sp := Vector2(ox * 0.5, c.y + s / 2.0 - s * (0.2 + 0.3 * i))
		_draw_star(sp, 7.0 * k, i < event_traits)
	# Trait pips along the bottom edge (event traits have their stars)
	var pips := traits
	if pips > 0:
		var gap := 6.0 * k
		var x0 := c.x - gap * (pips - 1) / 2.0
		for i in pips:
			var pc := Color("ffd36b")
			var pos := Vector2(x0 + gap * i, c.y + s / 2.0 - 5.0 * k)
			draw_circle(pos, 2.4 * k, Color(0, 0, 0, 0.8))
			draw_circle(pos, 1.7 * k, pc)
	# Level, top-right corner
	var font := ThemeDB.fallback_font
	var fs := maxi(9, roundi(13.0 * k))
	var txt := str(level)
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var br := maxf(8.0 * k, tw / 2.0 + 4.0 * k)
	var bc := Vector2(minf(c.x + s / 2.0 - 2.0 * k, ox + full - br - 1.5 * k), maxf(c.y - s / 2.0 + 2.0 * k, br + 1.5 * k))
	var badge := Color("d4a017") if maxed else col
	if UI.c():
		var sq := Rect2(bc - Vector2(br, br), Vector2(br, br) * 2.0)
		draw_rect(sq, UI.C_BG)
		draw_rect(sq, UI.C_CYAN if not maxed else UI.C_MAGENTA, false, 1.5)
		draw_string(UI.pixel_font(), bc + Vector2(-tw / 2.0, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs + 2, UI.C_TEXT)
		return
	draw_circle(bc, br + 1.5 * k, Color(0, 0, 0, 0.8))
	draw_circle(bc, br, badge.darkened(0.45))
	draw_arc(bc, br, 0.0, TAU, 16, badge.lightened(0.3), 1.2 * k)
	draw_string(font, bc + Vector2(-tw / 2.0, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## Width of the star column for a slot of this height.
static func star_width(full: float) -> float:
	return full * 0.36


func _draw_star(p: Vector2, r: float, lit: bool) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(p + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * rr)
	if lit:
		draw_colored_polygon(pts, Color("ffd24a"))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.35, 0.22, 0.0, 0.9), 1.0)
	else:
		draw_colored_polygon(pts, Color(0.1, 0.11, 0.16, 0.7))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.55, 0.58, 0.68, 0.55), 1.0)
