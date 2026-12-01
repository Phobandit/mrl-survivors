extends Control
## Small icon for a currency: a pink crystal, a star sigil (hero banners), a key (Mystery Boxes)
## or bronze ingots with a cog (Materials, for Haven upgrades).
## draw_icon() is static so in-run pickups can draw the same picture.

var currency := "crystals"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_icon(self, currency, size / 2.0, minf(size.x, size.y) / 2.0)


static func draw_icon(ci: CanvasItem, id: String, c: Vector2, r: float) -> void:
	var col: Color = GameData.CURRENCIES[id]["color"]
	match id:
		"crystals":
			var d := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.62, 0), c + Vector2(0, r), c + Vector2(-r * 0.62, 0)])
			ci.draw_colored_polygon(d, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.5), c + Vector2(r * 0.26, 0), c + Vector2(0, r * 0.5), c + Vector2(-r * 0.26, 0)]), Color(1, 1, 1, 0.8))
		"silver_sigil", "gold_sigil":
			ci.draw_circle(c, r, col.darkened(0.45))
			ci.draw_arc(c, r * 0.92, 0.0, TAU, 24, col, maxf(1.5, r * 0.14))
			var star := PackedVector2Array()
			for i in 10:
				star.append(c + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * r * (0.62 if i % 2 == 0 else 0.26))
			ci.draw_colored_polygon(star, col.lightened(0.35))
		"silver_key", "gold_key":
			var w := maxf(1.5, r * 0.22)
			ci.draw_arc(c + Vector2(-r * 0.45, -r * 0.3), r * 0.38, 0.0, TAU, 16, col, w)
			ci.draw_line(c + Vector2(-r * 0.18, -r * 0.03), c + Vector2(r * 0.8, r * 0.75), col, w)
			ci.draw_line(c + Vector2(r * 0.42, r * 0.39), c + Vector2(r * 0.66, r * 0.15), col, w)
			ci.draw_line(c + Vector2(r * 0.64, r * 0.6), c + Vector2(r * 0.88, r * 0.36), col, w)
		"silver_ingot", "gold_ingot":  # one bar with a stamped anvil (equipment banners)
			var top := PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.42), c + Vector2(r * 0.55, -r * 0.42), c + Vector2(r * 0.95, r * 0.42), c + Vector2(-r * 0.95, r * 0.42)])
			ci.draw_colored_polygon(top, col.darkened(0.15))
			ci.draw_colored_polygon(PackedVector2Array([top[2], top[3], c + Vector2(-r * 0.95, r * 0.62), c + Vector2(r * 0.95, r * 0.62)]), col.darkened(0.5))
			ci.draw_line(top[0], top[1], col.lightened(0.5), maxf(1.0, r * 0.12))
			var a := c + Vector2(0, r * 0.02)  # anvil stamp
			ci.draw_colored_polygon(PackedVector2Array([a + Vector2(-r * 0.42, -r * 0.16), a + Vector2(r * 0.42, -r * 0.16), a + Vector2(r * 0.2, r * 0.02), a + Vector2(r * 0.12, r * 0.22), a + Vector2(-r * 0.12, r * 0.22), a + Vector2(-r * 0.2, r * 0.02)]), col.darkened(0.55))
		"scrap":  # GameData.SALVAGE_CURRENCY: a bent plate, a bolt and a nut
			var plate := PackedVector2Array([c + Vector2(-r * 0.85, r * 0.1), c + Vector2(-r * 0.2, -r * 0.55), c + Vector2(r * 0.45, -r * 0.1), c + Vector2(r * 0.1, r * 0.35), c + Vector2(-r * 0.35, r * 0.6)])
			ci.draw_colored_polygon(plate, col.darkened(0.25))
			ci.draw_polyline(plate + PackedVector2Array([plate[0]]), col.lightened(0.3), maxf(1.0, r * 0.1))
			ci.draw_circle(c + Vector2(-r * 0.3, r * 0.05), r * 0.09, col.darkened(0.6))  # rivet holes
			ci.draw_circle(c + Vector2(r * 0.02, -r * 0.2), r * 0.09, col.darkened(0.6))
			var w := maxf(1.5, r * 0.2)
			ci.draw_line(c + Vector2(r * 0.25, r * 0.85), c + Vector2(r * 0.75, r * 0.2), col.lightened(0.15), w)  # bolt
			ci.draw_line(c + Vector2(r * 0.6, r * 0.12), c + Vector2(r * 0.9, r * 0.36), col.lightened(0.15), w * 1.3)
			var hexagon := PackedVector2Array()
			for i in 6:
				hexagon.append(c + Vector2(r * 0.55, -r * 0.62) + Vector2.from_angle(i * TAU / 6.0) * r * 0.3)
			ci.draw_colored_polygon(hexagon, col)
			ci.draw_circle(c + Vector2(r * 0.55, -r * 0.62), r * 0.12, col.darkened(0.6))
		"materials":  # GameData.MATERIALS (match needs a literal)
			# Two stacked bronze ingots with a small cog on top: town-building stock.
			var ingot := func(y: float, sh: float):
				var top := PackedVector2Array([c + Vector2(-r * 0.62, y - r * 0.24), c + Vector2(r * 0.62, y - r * 0.24), c + Vector2(r * 0.88, y + r * 0.2), c + Vector2(-r * 0.88, y + r * 0.2)])
				ci.draw_colored_polygon(top, col.darkened(sh))
				ci.draw_line(top[0], top[1], col.lightened(0.45), maxf(1.0, r * 0.1))
			ingot.call(r * 0.62, 0.15)
			ingot.call(r * 0.12, 0.0)
			var g := c + Vector2(r * 0.05, -r * 0.5)
			var gr := r * 0.34
			for i in 6:
				var d := Vector2.from_angle(i * TAU / 6.0)
				ci.draw_line(g + d * gr * 0.7, g + d * gr * 1.25, col.lightened(0.25), maxf(1.5, r * 0.2))
			ci.draw_circle(g, gr, col.lightened(0.25))
			ci.draw_circle(g, gr * 0.42, col.darkened(0.55))
