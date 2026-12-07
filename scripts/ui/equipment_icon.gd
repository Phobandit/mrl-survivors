extends Control
## Draws an equipment item (or an empty slot) on a disc in its rarity color, scaled to fit the
## control, in the style of relic_icon.gd. Metal goes iron (R), steel (SR) and gold (SSR); an
## item with a unique effect gets a glowing star. Set slot and rarity (-1 = an empty slot).

var slot := "helmet"
var rarity := -1          # -1 = empty slot outline
var unique := false
var gem := Color("7fd6ff")  # accent for gems and trim (set from the item's strongest affix)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Sets everything from an item record ({} = empty slot of `empty_slot`).
func show_item(item: Dictionary, empty_slot: String = "") -> void:
	if item.is_empty():
		slot = empty_slot
		rarity = -1
		unique = false
	else:
		slot = item["slot"]
		rarity = int(item["rarity"])
		unique = String(item.get("unique", "")) != ""
		var ids := GameData.affixes_by_strength(item)
		gem = accent_of(ids[0] if not ids.is_empty() else "")
	queue_redraw()


## An affix's color, so items with the same main stat look alike.
static func accent_of(aid: String) -> Color:
	match aid:
		"move_speed", "dodge_cd", "dodge_dist":
			return Color("8ff0a8")
		"max_hp", "max_hp_flat", "regen", "regen_pct", "heal_pct":
			return Color("ff7a8a")
		"armor", "damage_reduction":
			return Color("a8c4ff")
		"attack_speed", "flat_damage", "weapon_damage":
			return Color("ffb347")
		"crit_chance", "crit_damage":
			return Color("ffe066")
		"xp_gain", "crystal_gain", "pickup_radius":
			return Color("c79bff")
		"chain_chance", "fork_chance", "pierce", "extra_projectile":
			return Color("7fd6ff")
		"dot_damage", "dot_duration":
			return Color("ff8a3d")
	return Color("9fe8ff")


func _draw() -> void:
	var s := minf(size.x, size.y) * 0.5
	var c := size / 2.0
	var empty := rarity < 0
	var frame: Color = Color(0.35, 0.37, 0.45) if empty else GameData.RARITY_COLORS[rarity]
	draw_circle(c, s, Color(0.06, 0.07, 0.11) if empty else frame.darkened(0.7))
	draw_arc(c, s, 0.0, TAU, 48, frame.darkened(0.3) if empty else frame, maxf(2.0, s * 0.06))
	var k := s / 32.0
	var p := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * k
	var metal: Color = [Color("9aa1ad"), Color("8fb4d9"), Color("e8c25a")][maxi(rarity, 0)]
	var dark: Color = metal.darkened(0.45)
	var light: Color = metal.lightened(0.35)
	var accent := gem
	if empty:  # a faint outline of the slot's shape
		metal = Color(0.25, 0.27, 0.33)
		dark = Color(0.16, 0.17, 0.22)
		light = Color(0.33, 0.35, 0.42)
		accent = Color(0.3, 0.32, 0.4)
	match slot:
		"helmet":
			draw_colored_polygon(PackedVector2Array([p.call(-18, 10), p.call(-18, -2), p.call(-12, -14), p.call(0, -19), p.call(12, -14), p.call(18, -2), p.call(18, 10)]), metal)
			draw_rect(Rect2(p.call(-14, -2), Vector2(28, 6) * k), dark)                # visor slit
			draw_line(p.call(0, -19), p.call(0, -4), light, 2.0 * k)                    # crest ridge
			draw_rect(Rect2(p.call(-20, 10), Vector2(40, 5) * k), dark)                 # rim
			draw_circle(p.call(0, -12), 3.0 * k, accent)
		"necklace":
			draw_arc(p.call(0, -12), 16 * k, 0.15 * PI, 0.85 * PI, 20, light, 2.0 * k)
			for i in 7:
				var a := 0.18 * PI + i * 0.107 * PI
				draw_circle(p.call(0, -12) + Vector2.from_angle(a) * 16 * k, 1.6 * k, metal)
			var drop := PackedVector2Array([p.call(0, 0), p.call(8, 9), p.call(0, 20), p.call(-8, 9)])
			draw_colored_polygon(drop, metal)
			draw_colored_polygon(PackedVector2Array([p.call(0, 4), p.call(5, 9), p.call(0, 16), p.call(-5, 9)]), accent)
		"body":
			var plate := PackedVector2Array([p.call(-20, -14), p.call(-8, -18), p.call(0, -12), p.call(8, -18), p.call(20, -14), p.call(16, 2), p.call(14, 18), p.call(-14, 18), p.call(-16, 2)])
			draw_colored_polygon(plate, metal)
			draw_polyline(plate + PackedVector2Array([plate[0]]), dark, 1.6 * k)
			draw_line(p.call(0, -12), p.call(0, 18), dark, 1.6 * k)
			draw_line(p.call(-13, 4), p.call(13, 4), light, 1.4 * k)
			draw_circle(p.call(0, -4), 3.2 * k, accent)
		"gloves":
			draw_colored_polygon(PackedVector2Array([p.call(-12, 18), p.call(-14, 2), p.call(-12, -6), p.call(10, -6), p.call(14, 2), p.call(12, 18)]), metal)
			for fx in [-10.0, -4.0, 2.0, 8.0]:  # fingers
				draw_rect(Rect2(p.call(fx, -18), Vector2(4.6, 13) * k), metal)
				draw_rect(Rect2(p.call(fx, -18), Vector2(4.6, 2.5) * k), light)
			draw_colored_polygon(PackedVector2Array([p.call(14, 2), p.call(20, -4), p.call(22, 2), p.call(16, 10)]), metal)  # thumb
			draw_rect(Rect2(p.call(-13, 12), Vector2(26, 6) * k), dark)                 # cuff
			draw_circle(p.call(0, 15), 2.2 * k, accent)
		"boots":
			draw_colored_polygon(PackedVector2Array([p.call(-10, -18), p.call(4, -18), p.call(4, 6), p.call(18, 10), p.call(18, 18), p.call(-12, 18), p.call(-12, 2)]), metal)
			draw_rect(Rect2(p.call(-12, 14), Vector2(30, 4) * k), dark)                 # sole
			draw_rect(Rect2(p.call(-10, -18), Vector2(14, 4) * k), light)               # top band
			draw_colored_polygon(PackedVector2Array([p.call(-2, -6), p.call(8, -12), p.call(6, -4)]), accent)  # wing
		_:  # ring
			draw_arc(p.call(0, 6), 13 * k, 0.0, TAU, 32, metal, 5.0 * k)
			draw_arc(p.call(0, 6), 15.5 * k, PI * 1.1, PI * 1.6, 10, light, 1.4 * k)
			draw_colored_polygon(PackedVector2Array([p.call(0, -18), p.call(8, -10), p.call(0, -3), p.call(-8, -10)]), accent)
			draw_colored_polygon(PackedVector2Array([p.call(0, -18), p.call(8, -10), p.call(0, -10)]), accent.lightened(0.4))
	if unique and not empty:  # a glowing star in the corner
		var star := PackedVector2Array()
		var sc: Vector2 = p.call(20, -20)
		for i in 10:
			star.append(sc + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (6.5 if i % 2 == 0 else 2.8) * k)
		draw_circle(sc, 8.0 * k, Color(1.0, 0.85, 0.4, 0.25))
		draw_colored_polygon(star, Color("fff1b0"))
