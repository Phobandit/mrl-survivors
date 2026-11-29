extends Control
## Icon for a generic (stat) trait: a symbol on a badge framed in the rarity tier's colour,
## with how many times it was taken in the top-right corner. Drawn in a 48x48 space.
## Also used for passives (set passive_id): the same symbol as the trait for that stat, in a
## green passive frame, with the passive's level in the corner (gold once maxed).
## empty = an unused passive slot (dim frame, no symbol or badge).

const PASSIVE_COLOR := Color("2f9e6a")
const PASSIVE_SYMBOLS := {
	"vitality": "toughness", "swiftness": "fleet", "power": "might", "haste": "focus",
	"reach": "expanse", "magnetism": "attraction", "wisdom": "insight", "renewal": "vigor",
	"plating": "bulwark",
}

var trait_id := ""
var passive_id := ""
var tier := 0
var count := 1
var maxed := false
var empty := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	# The frame is inset from the top and right so the count badge fits inside this control.
	var full: float = minf(size.x, size.y)
	var inset := full * 0.12
	var s: float = full - inset
	var k := s / 48.0
	var c := Vector2(s / 2.0, inset + s / 2.0)
	var p := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * k
	var col: Color = PASSIVE_COLOR if passive_id != "" or empty else GameData.GENERIC_TIER_COLORS[tier]
	# Rounded frame in the tier colour
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.07, 0.11, 0.85).lerp(col, 0.18)
	box.border_color = col.lightened(0.15)
	box.set_border_width_all(maxi(1, roundi(2.0 * k)))
	box.set_corner_radius_all(roundi(8.0 * k))
	if empty:
		box.bg_color = Color(0.06, 0.07, 0.11, 0.45)
		box.border_color = Color(col, 0.35)
	draw_style_box(box, Rect2(Vector2(c.x - s / 2.0, c.y - s / 2.0), Vector2(s, s)))
	if empty:
		return
	var ink := Color(0.93, 0.95, 1.0)
	var symbol: String = PASSIVE_SYMBOLS.get(passive_id, trait_id) if passive_id != "" else trait_id
	match symbol:
		"crit_chance":  # crosshair
			draw_arc(p.call(0, 0), 12 * k, 0.0, TAU, 24, Color("ff6b6b"), 2.5 * k)
			for a in 4:
				var d := Vector2.from_angle(a * PI / 2.0)
				draw_line(c + d * 7 * k, c + d * 17 * k, ink, 2.5 * k)
			draw_circle(c, 2.5 * k, Color("ff6b6b"))
		"crit_damage":  # jagged burst
			var star := PackedVector2Array()
			for i in 16:
				star.append(c + Vector2.from_angle(TAU * i / 16.0 - PI / 2.0) * (17.0 if i % 2 == 0 else 7.0) * k)
			draw_colored_polygon(star, Color("ff7a3d"))
			draw_circle(c, 5 * k, Color("ffe08a"))
		"proj_speed":  # arrow with speed lines
			draw_line(p.call(-14, 0), p.call(10, 0), ink, 3 * k)
			draw_colored_polygon(PackedVector2Array([p.call(16, 0), p.call(6, -8), p.call(6, 8)]), Color("8fe3ff"))
			draw_line(p.call(-16, -8), p.call(-4, -8), Color(ink, 0.6), 2 * k)
			draw_line(p.call(-16, 8), p.call(-4, 8), Color(ink, 0.6), 2 * k)
		"toughness":  # heart
			var heart := PackedVector2Array()
			for i in 24:
				var t := TAU * i / 24.0
				heart.append(p.call(16 * pow(sin(t), 3) * 0.95, -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)) * 0.95 + 1))
			draw_colored_polygon(heart, Color("e0434f"))
			draw_circle(p.call(-6, -5), 2.5 * k, Color(1, 1, 1, 0.5))
		"might":  # upright sword
			draw_colored_polygon(PackedVector2Array([p.call(0, -18), p.call(4, -12), p.call(4, 6), p.call(-4, 6), p.call(-4, -12)]), Color("d8e2f0"))
			draw_line(p.call(0, -14), p.call(0, 5), Color("8a97ad"), 1.5 * k)
			draw_line(p.call(-10, 7), p.call(10, 7), Color("e0b04a"), 3.5 * k)
			draw_line(p.call(0, 8), p.call(0, 16), Color("8a5a2e"), 3.5 * k)
			draw_circle(p.call(0, 17), 2.5 * k, Color("e0b04a"))
		"focus":  # clock
			draw_circle(c, 15 * k, Color("2a3550"))
			draw_arc(c, 15 * k, 0.0, TAU, 28, Color("8fb8ff"), 2.5 * k)
			draw_line(c, p.call(0, -10), ink, 2.5 * k)
			draw_line(c, p.call(7, 3), ink, 2.5 * k)
			draw_circle(c, 2 * k, ink)
		"expanse":  # arrows bursting outward
			draw_circle(c, 4 * k, Color("b98cf0"))
			for a in 4:
				var ang := PI / 4.0 + a * PI / 2.0
				var d := Vector2.from_angle(ang)
				var tip := c + d * 17 * k
				draw_line(c + d * 7 * k, tip, Color("b98cf0"), 2.5 * k)
				draw_colored_polygon(PackedVector2Array([tip + d * 2 * k, tip - d * 6 * k + d.orthogonal() * 5 * k, tip - d * 6 * k - d.orthogonal() * 5 * k]), Color("b98cf0"))
		"fleet":  # winged double chevron
			for ox in [-6.0, 4.0]:
				draw_polyline(PackedVector2Array([p.call(ox - 5, -11), p.call(ox + 5, 0), p.call(ox - 5, 11)]), Color("9be36b"), 4 * k)
			draw_line(p.call(-17, -4), p.call(-10, -4), Color(ink, 0.6), 2 * k)
			draw_line(p.call(-17, 4), p.call(-10, 4), Color(ink, 0.6), 2 * k)
		"bulwark":  # shield
			var sh := PackedVector2Array([p.call(0, -17), p.call(14, -11), p.call(12, 4), p.call(0, 17), p.call(-12, 4), p.call(-14, -11)])
			draw_colored_polygon(sh, Color("5f7fae"))
			draw_polyline(sh + PackedVector2Array([sh[0]]), Color("d8e6ff"), 2 * k)
			draw_line(p.call(0, -13), p.call(0, 12), Color("d8e6ff"), 2 * k)
		"vigor":  # healing cross
			draw_rect(Rect2(p.call(-5, -15), Vector2(10, 30) * k), Color("4fd17a"))
			draw_rect(Rect2(p.call(-15, -5), Vector2(30, 10) * k), Color("4fd17a"))
			draw_rect(Rect2(p.call(-3, -13), Vector2(3, 10) * k), Color(1, 1, 1, 0.45))
		"attraction":  # horseshoe magnet
			draw_arc(p.call(0, 2), 11 * k, 0.0, PI, 16, Color("d9463a"), 7 * k)
			draw_line(p.call(-11, 2), p.call(-11, -10), Color("d9463a"), 7 * k)
			draw_line(p.call(11, 2), p.call(11, -10), Color("d9463a"), 7 * k)
			draw_line(p.call(-11, -10), p.call(-11, -16), Color("e8edf5"), 7 * k)
			draw_line(p.call(11, -10), p.call(11, -16), Color("e8edf5"), 7 * k)
		"insight":  # open book
			draw_colored_polygon(PackedVector2Array([p.call(0, -9), p.call(-16, -13), p.call(-16, 11), p.call(0, 15)]), Color("4fa8ff"))
			draw_colored_polygon(PackedVector2Array([p.call(0, -9), p.call(16, -13), p.call(16, 11), p.call(0, 15)]), Color("6fc3ff"))
			draw_line(p.call(0, -9), p.call(0, 15), Color("1d3a66"), 1.5 * k)
			for y in [-4.0, 1.0, 6.0]:
				draw_line(p.call(-12, y - 3), p.call(-4, y - 1), Color(1, 1, 1, 0.6), 1.2 * k)
				draw_line(p.call(4, y - 1), p.call(12, y - 3), Color(1, 1, 1, 0.6), 1.2 * k)
		"virulence":  # three small flames: burn, poison and bleed
			for f in [[-9.0, 4.0, Color("ff7a3d")], [0.0, -4.0, Color("9be36b")], [9.0, 4.0, Color("e0434f")]]:
				var fx: float = f[0]
				var fy: float = f[1]
				var fc: Color = f[2]
				draw_colored_polygon(PackedVector2Array([p.call(fx, fy - 12), p.call(fx + 5, fy - 2), p.call(fx + 4, fy + 6), p.call(fx, fy + 9), p.call(fx - 4, fy + 6), p.call(fx - 5, fy - 2)]), fc)
				draw_circle(p.call(fx, fy + 4), 2 * k, fc.lightened(0.5))
		"agony":  # one big flame with a white-hot core
			draw_colored_polygon(PackedVector2Array([p.call(0, -18), p.call(7, -8), p.call(12, 2), p.call(10, 11), p.call(0, 17), p.call(-10, 11), p.call(-12, 2), p.call(-6, -4), p.call(-3, -12)]), Color("e0434f"))
			draw_colored_polygon(PackedVector2Array([p.call(0, -8), p.call(6, 2), p.call(5, 10), p.call(0, 14), p.call(-5, 10), p.call(-6, 3)]), Color("ff9a3d"))
			draw_circle(p.call(0, 8), 3.5 * k, Color("fff1a8"))
		_:
			draw_circle(c, 10 * k, ink)
	# Times taken, top-right corner
	var font := ThemeDB.fallback_font
	var fs := maxi(9, roundi(13.0 * k))
	var txt := str(count)
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var br := maxf(8.0 * k, tw / 2.0 + 4.0 * k)
	var bc := Vector2(minf(c.x + s / 2.0 - 2.0 * k, full - br - 1.5 * k), maxf(c.y - s / 2.0 + 2.0 * k, br + 1.5 * k))
	draw_circle(bc, br + 1.5 * k, Color(0, 0, 0, 0.8))
	var badge := Color("d4a017") if maxed else col
	draw_circle(bc, br, badge.darkened(0.35))
	draw_arc(bc, br, 0.0, TAU, 16, badge.lightened(0.4), 1.2 * k)
	draw_string(font, bc + Vector2(-tw / 2.0, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
