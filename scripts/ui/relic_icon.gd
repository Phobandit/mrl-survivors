extends Control
## Draws a relic's icon on a disc in its rarity color, scaled to fit the control.
## Locked relics show as a dark disc with a question mark.

var relic_id := ""
var locked := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The disc color behind an icon (used to "cut" crescents out of circles).
func frame_bg(rarity: int) -> Color:
	return GameData.RARITY_COLORS[rarity].darkened(0.7)


func _draw() -> void:
	var s := minf(size.x, size.y) * 0.5  # radius of the icon disc
	var c := size / 2.0
	var rarity: int = GameData.RELICS[relic_id]["rarity"]
	var frame: Color = GameData.RARITY_COLORS[rarity]
	draw_circle(c, s, Color(0.06, 0.07, 0.11) if locked else frame.darkened(0.7))
	draw_arc(c, s, 0.0, TAU, 48, frame.darkened(0.5) if locked else frame, maxf(2.0, s * 0.06))
	if locked:
		var font := ThemeDB.fallback_font
		var fs := int(s * 0.9)
		var w := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w / 2.0, fs * 0.35), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.4, 0.42, 0.52))
		return
	var k := s / 32.0  # icon art is designed on a 64 x 64 grid centered on c
	var p := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * k
	match relic_id:
		"iron_charm":  # chain loop + shield amulet
			draw_arc(p.call(0, -16), 9 * k, PI, TAU, 16, Color("b8bec9"), 2.5 * k)
			var shield := PackedVector2Array([p.call(-13, -10), p.call(13, -10), p.call(13, 4), p.call(0, 18), p.call(-13, 4)])
			draw_colored_polygon(shield, Color("8d96a5"))
			draw_polyline(shield + PackedVector2Array([shield[0]]), Color("dfe4ec"), 2.0 * k)
			draw_circle(p.call(0, 0), 4 * k, Color("3a4150"))
		"feather":
			var vane := PackedVector2Array([p.call(-14, 18), p.call(-8, 2), p.call(4, -14), p.call(16, -20), p.call(12, -6), p.call(0, 8)])
			draw_colored_polygon(vane, Color("e6f2ff"))
			draw_line(p.call(-18, 22), p.call(14, -18), Color("8fb3d9"), 2.0 * k)
			draw_line(p.call(-4, 0), p.call(4, 4), Color("8fb3d9"), 1.2 * k)
			draw_line(p.call(2, -8), p.call(10, -4), Color("8fb3d9"), 1.2 * k)
		"geode":  # cracked-open stone with a cluster of pink crystals inside
			var shell := PackedVector2Array([p.call(-20, 4), p.call(-16, -10), p.call(-4, -16), p.call(10, -14), p.call(20, -4), p.call(18, 10), p.call(6, 18), p.call(-10, 17)])
			draw_colored_polygon(shell, Color("6b5f58"))
			var inner := PackedVector2Array([p.call(-14, 4), p.call(-10, -6), p.call(0, -10), p.call(12, -8), p.call(14, 2), p.call(10, 11), p.call(-6, 12)])
			draw_colored_polygon(inner, Color("3a1f3d"))
			for cr in [[-6, 9, 13, 4.0], [1, 10, 18, 5.0], [8, 10, 12, 4.0]]:  # x, base y, height, half-width
				var bx: float = cr[0]
				var by: float = cr[1]
				var h: float = cr[2]
				var w: float = cr[3]
				draw_colored_polygon(PackedVector2Array([p.call(bx - w, by), p.call(bx - w, by - h * 0.6), p.call(bx, by - h), p.call(bx + w, by - h * 0.6), p.call(bx + w, by)]), Color("ff8ee6"))
				draw_colored_polygon(PackedVector2Array([p.call(bx - w, by), p.call(bx - w, by - h * 0.6), p.call(bx, by - h), p.call(bx, by)]), Color("ffc4f2"))
			draw_polyline(shell + PackedVector2Array([shell[0]]), Color("9a8d84"), 1.6 * k)
			draw_circle(p.call(-3, -4), 1.8 * k, Color.WHITE)
		"coin":
			draw_circle(p.call(0, 0), 18 * k, Color("e0a82e"))
			draw_arc(p.call(0, 0), 13 * k, 0.0, TAU, 32, Color("ffe08a"), 2.0 * k)
			var star := PackedVector2Array()
			for i in 10:
				star.append(p.call(0, 0) + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (8.0 if i % 2 == 0 else 3.5) * k)
			draw_colored_polygon(star, Color("fff3c4"))
		"whetstone":  # stone slab + blade being sharpened
			draw_set_transform(c, -0.5, Vector2.ONE)
			draw_rect(Rect2(Vector2(-18, -6) * k, Vector2(36, 12) * k), Color("6f7685"))
			draw_rect(Rect2(Vector2(-18, -6) * k, Vector2(36, 4) * k), Color("8d95a6"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_colored_polygon(PackedVector2Array([p.call(-6, -4), p.call(18, -22), p.call(-2, 0)]), Color("e4ecf5"))
			draw_line(p.call(-6, -4), p.call(-14, 4), Color("b0703a"), 3.0 * k)
		"lodestone":  # horseshoe magnet
			draw_arc(p.call(0, 2), 12 * k, 0.0, PI, 16, Color("d9463a"), 8.0 * k)
			draw_rect(Rect2(p.call(-16, -16), Vector2(8, 18) * k), Color("d9463a"))
			draw_rect(Rect2(p.call(8, -16), Vector2(8, 18) * k), Color("d9463a"))
			draw_rect(Rect2(p.call(-16, -20), Vector2(8, 6) * k), Color("dfe4ec"))
			draw_rect(Rect2(p.call(8, -20), Vector2(8, 6) * k), Color("dfe4ec"))
		"lens":  # magnifying glass
			draw_line(p.call(6, 6), p.call(18, 18), Color("8a5a2b"), 5.0 * k)
			draw_circle(p.call(-4, -4), 13 * k, Color(0.6, 0.85, 1.0, 0.35))
			draw_arc(p.call(-4, -4), 13 * k, 0.0, TAU, 32, Color("e0c27a"), 3.0 * k)
			draw_arc(p.call(-6, -6), 7 * k, PI, PI * 1.5, 8, Color(1, 1, 1, 0.8), 1.5 * k)
		"hourglass":
			draw_rect(Rect2(p.call(-14, -20), Vector2(28, 4) * k), Color("e0a82e"))
			draw_rect(Rect2(p.call(-14, 16), Vector2(28, 4) * k), Color("e0a82e"))
			draw_colored_polygon(PackedVector2Array([p.call(-11, -16), p.call(11, -16), p.call(0, 0)]), Color(0.75, 0.9, 1.0, 0.35))
			draw_colored_polygon(PackedVector2Array([p.call(-11, 16), p.call(11, 16), p.call(0, 0)]), Color(0.75, 0.9, 1.0, 0.35))
			draw_colored_polygon(PackedVector2Array([p.call(-5, -10), p.call(5, -10), p.call(0, -2)]), Color("ffd36b"))
			draw_colored_polygon(PackedVector2Array([p.call(-9, 16), p.call(9, 16), p.call(0, 8)]), Color("ffd36b"))
		"buckle":  # square steel buckle with a prong
			var loop := PackedVector2Array([p.call(-16, -14), p.call(16, -14), p.call(16, 14), p.call(-16, 14), p.call(-16, -14)])
			draw_polyline(loop, Color("aab3c2"), 5.0 * k)
			draw_line(p.call(-16, 0), p.call(10, 0), Color("dfe4ec"), 3.0 * k)
			draw_rect(Rect2(p.call(-26, -6), Vector2(10, 12) * k), Color("7a5a3a"))
			draw_rect(Rect2(p.call(16, -6), Vector2(10, 12) * k), Color("7a5a3a"))
		"fletching":  # arrow tail with feathers and speed lines
			draw_line(p.call(-20, 12), p.call(18, -12), Color("c9a15a"), 3.0 * k)
			draw_colored_polygon(PackedVector2Array([p.call(18, -12), p.call(8, -12), p.call(14, -4)]), Color("dfe4ec"))
			draw_colored_polygon(PackedVector2Array([p.call(-20, 12), p.call(-10, 0), p.call(-6, 4)]), Color("7fd4ff"))
			draw_colored_polygon(PackedVector2Array([p.call(-20, 12), p.call(-8, 10), p.call(-12, 16)]), Color("7fd4ff"))
			for i in 3:
				draw_line(p.call(-22 + i * 6, -8 - i * 4), p.call(-10 + i * 6, -16 - i * 4), Color(1, 1, 1, 0.5), 1.5 * k)
		"prism":  # triangular prism splitting a beam into colors
			var tri := PackedVector2Array([p.call(0, -18), p.call(16, 12), p.call(-16, 12)])
			draw_line(p.call(-24, -2), p.call(-6, 0), Color.WHITE, 2.0 * k)
			for i in 3:
				draw_line(p.call(6, 0), p.call(24, -8 + i * 8), [Color("ff5a5a"), Color("ffd36b"), Color("7fd4ff")][i], 2.0 * k)
			draw_colored_polygon(tri, Color(0.75, 0.9, 1.0, 0.55))
			draw_polyline(tri + PackedVector2Array([tri[0]]), Color("e8f4ff"), 2.0 * k)
		"monocle":  # lens with crosshair and a chain
			draw_line(p.call(10, 10), p.call(20, 22), Color("c9a15a"), 2.0 * k)
			draw_circle(p.call(-2, -2), 14 * k, Color(0.7, 0.9, 1.0, 0.3))
			draw_arc(p.call(-2, -2), 14 * k, 0.0, TAU, 32, Color("e0c27a"), 3.0 * k)
			draw_line(p.call(-2, -12), p.call(-2, 8), Color("ff5a5a"), 1.5 * k)
			draw_line(p.call(-12, -2), p.call(8, -2), Color("ff5a5a"), 1.5 * k)
		"fang":  # curved fang with a red tip
			var fang := PackedVector2Array([p.call(-10, -18), p.call(10, -18), p.call(6, 0), p.call(0, 18), p.call(-4, 2)])
			draw_colored_polygon(fang, Color("f2ead8"))
			draw_polyline(fang + PackedVector2Array([fang[0]]), Color("a89f8a"), 1.5 * k)
			draw_colored_polygon(PackedVector2Array([p.call(2, 8), p.call(4, 10), p.call(0, 18), p.call(-1, 12)]), Color("d9463a"))
		"knuckles":  # four brass rings on a grip
			draw_rect(Rect2(p.call(-18, 4), Vector2(36, 10) * k), Color("b8862e"))
			for i in 4:
				draw_arc(p.call(-13.5 + i * 9, -4), 5 * k, 0.0, TAU, 12, Color("e0b04a"), 3.0 * k)
		"twin_moons":  # two crescent moons on a chain
			draw_arc(p.call(0, -12), 10 * k, PI * 1.1, PI * 1.9, 10, Color("c9a15a"), 1.5 * k)
			for sx in [-1.0, 1.0]:
				var mc: Vector2 = p.call(sx * 9, 4)
				draw_circle(mc, 10 * k, Color("e8e2ff"))
				draw_circle(mc + Vector2(sx * 5, -3) * k, 8.5 * k, frame_bg(rarity))
		"dragon_eye":  # gold gem with a red slit pupil
			var eye := PackedVector2Array([p.call(-20, 0), p.call(-8, -12), p.call(8, -12), p.call(20, 0), p.call(8, 12), p.call(-8, 12)])
			draw_colored_polygon(eye, Color("ffcf5a"))
			draw_polyline(eye + PackedVector2Array([eye[0]]), Color("b8862e"), 2.0 * k)
			draw_colored_polygon(PackedVector2Array([p.call(0, -11), p.call(3, 0), p.call(0, 11), p.call(-3, 0)]), Color("b8242e"))
		"ember_heart":  # a glowing heart wreathed in flame
			draw_colored_polygon(PackedVector2Array([p.call(0, -24), p.call(-6, -12), p.call(-14, -16), p.call(-12, -6), p.call(12, -6), p.call(14, -16), p.call(6, -12)]), Color("ff6a2e"))
			var heart := PackedVector2Array()
			for i in 24:
				var t := TAU * i / 24.0
				heart.append(p.call(16 * pow(sin(t), 3) * 0.95, -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)) * 0.95 + 2))
			draw_colored_polygon(heart, Color("c0262e"))
			draw_polyline(heart + PackedVector2Array([heart[0]]), Color("5a0e14"), 1.5 * k)
			draw_circle(p.call(0, 2), 7 * k, Color("ff9a3d"))
			draw_circle(p.call(0, 2), 3.5 * k, Color("ffe08a"))
			draw_circle(p.call(-7, -5), 2.5 * k, Color(1, 1, 1, 0.5))
