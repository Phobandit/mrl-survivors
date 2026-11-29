extends Control
## Draws an equipment slot's outline (helmet, necklace, body armor, gloves, boots, ring) on a
## rounded tile, scaled to fit the control. An empty slot is a dim outline; `filled` brightens it.

var slot := "helmet"
var filled := false
var locked := false
var item_id := ""  # set: draws that item (its slot type, rarity-colored frame) instead of a slot


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := minf(size.x, size.y) * 0.5
	var c := size / 2.0
	var tile := Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.12)
	var frame := Color("c9b27a")
	if item_id != "":
		filled = true
		frame = GameData.RARITY_COLORS[GameData.EQUIPMENT[item_id]["rarity"]]
	sb.border_color = Color(0.3, 0.32, 0.42) if not filled else frame
	sb.set_border_width_all(maxi(2, int(s * 0.05)))
	sb.set_corner_radius_all(int(s * 0.22))
	draw_style_box(sb, tile)
	var ink := Color(0.32, 0.34, 0.44) if locked else (Color("e8dcb8") if filled else Color(0.55, 0.58, 0.7))
	var fill := Color(ink, 0.18)
	var k := s / 32.0  # art is designed on a 64 x 64 grid centered on c
	var p := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * k
	var w := 2.2 * k
	var shape := func(pts: Array) -> void:
		var poly := PackedVector2Array()
		for q in pts:
			poly.append(p.call(q[0], q[1]))
		draw_colored_polygon(poly, fill)
		poly.append(poly[0])
		draw_polyline(poly, ink, w, true)
	var type: String = GameData.EQUIPMENT[item_id]["slot"] if item_id != "" else GameData.EQUIP_SLOT_INFO[slot]["type"]
	match type:
		"helmet":
			draw_arc(p.call(0, 2), 16 * k, PI, TAU, 24, ink, w, true)
			shape.call([[-16, 2], [-16, 14], [-6, 14], [-6, 4], [6, 4], [6, 14], [16, 14], [16, 2]])
			draw_line(p.call(0, -14), p.call(0, -2), ink, w)
		"necklace":
			draw_arc(p.call(0, -10), 15 * k, 0.15 * PI, 0.85 * PI, 20, ink, w, true)
			shape.call([[0, 4], [7, 11], [0, 19], [-7, 11]])
			draw_circle(p.call(0, 11), 2.2 * k, ink)
		"body":
			shape.call([[-8, -16], [-3, -12], [3, -12], [8, -16], [18, -10], [14, 0], [11, -2], [11, 18], [-11, 18], [-11, -2], [-14, 0], [-18, -10]])
			draw_line(p.call(-11, 4), p.call(11, 4), ink, 1.4 * k)
		"gloves":
			shape.call([[-10, 18], [-10, 2], [-14, -4], [-11, -6], [-6, 0], [-7, -14], [-3, -15], [-2, -4], [-1, -17], [3, -17], [3, -4], [5, -15], [9, -14], [8, -2], [11, -11], [14, -9], [10, 8], [10, 18]])
			draw_line(p.call(-10, 12), p.call(10, 12), ink, 1.4 * k)
		"boots":
			shape.call([[-12, -16], [2, -16], [2, 6], [16, 10], [16, 17], [-12, 17]])
			draw_line(p.call(-12, -9), p.call(2, -9), ink, 1.4 * k)
		"ring":
			draw_arc(p.call(0, 5), 12 * k, 0.0, TAU, 32, ink, w * 1.3, true)
			shape.call([[0, -17], [7, -10], [0, -4], [-7, -10]])
