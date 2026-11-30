extends RefCounted
## Draws a toy (GameData.RELICS entry) into a rectangle on any CanvasItem, in the heroes' art
## style (creature_art.gd): dark plum outlines, two-tone cel shading, big glossy anime eyes.
## One entry point, draw_toy(), picks the form by tier:
##   SSR: a large doll on a clear display stand (long dress, frills, long hair: the most detail)
##   SR:  a figure on a base (a themed base when the prop is one: books, a barrel, a geode...)
##   R:   flat merch, by the look's "item": acrylic stand, plush keychain, enamel pin, rubber
##        strap, metal keychain or can badge
## Everything about a toy comes from its "look" in game_data.gd: hair / hair2 / eyes / outfit /
## accent colors, "extra" (ears, horns, wings, hats, twins...) and "prop" (what it holds or
## stands on). To use a picture instead, add "sprite": "res://..." to the look.
## Locked (not owned) toys draw as a dark silhouette of the same shape.

const CA = preload("res://scripts/run/creature_art.gd")
const OUTLINE := Color("1d1326")
const SKIN := {"outline": OUTLINE, "shade": Color("f6cbbd"), "base": Color("ffe9de"), "light": Color("fff7f0"), "deep": Color("d98f86")}
const SIL := Color(0.12, 0.12, 0.17)
const RAINBOW := [Color("ff6a7a"), Color("ffb347"), Color("ffe066"), Color("6fd17a"), Color("6fb8ff"), Color("b38cff")]
# Props that the figure stands on instead of the plain round base
const BASE_PROPS := ["sword", "lens", "geode", "tinderbox", "hook", "bloodstone"]


static func look(id: String) -> Dictionary:
	return GameData.RELICS[id].get("look", {})


static func _c(lk: Dictionary, key: String, fallback: String = "b5bac1") -> Color:
	var v := String(lk.get(key, fallback))
	if v == "rainbow":
		return Color("ff8ee6")
	return Color(v) if v != "" else Color(fallback)


## The palettes a toy is drawn with (all silhouette when locked).
static func _pals(lk: Dictionary, locked: bool) -> Dictionary:
	if locked:
		var s := {"outline": Color(0.06, 0.06, 0.1), "shade": SIL, "base": SIL, "light": SIL, "deep": SIL}
		return {"hair": s, "hair2": s, "outfit": s, "accent": s, "skin": s, "eyes": SIL, "locked": true, "rainbow": false}
	return {"hair": CA.palette(_c(lk, "hair")), "hair2": CA.palette(_c(lk, "hair2", String(lk.get("hair", "b5bac1")))),
		"outfit": CA.palette(_c(lk, "outfit")), "accent": CA.palette(_c(lk, "accent")), "skin": SKIN,
		"eyes": _c(lk, "eyes"), "locked": false, "rainbow": String(lk.get("hair", "")) == "rainbow"}


## The main entry point. rect = the space the toy may fill; it keeps its own proportions and
## stands on the rect's bottom edge. locked = the dark "not owned" silhouette.
static func draw_toy(ci: CanvasItem, id: String, rect: Rect2, locked: bool = false) -> void:
	if not GameData.RELICS.has(id):
		return
	var lk := look(id)
	if lk.has("sprite") and ResourceLoader.exists(String(lk["sprite"])):
		var tex: Texture2D = load(String(lk["sprite"]))
		var k := minf(rect.size.x / tex.get_width(), rect.size.y / tex.get_height())
		var ts := tex.get_size() * k
		ci.draw_texture_rect(tex, Rect2(Vector2(rect.get_center().x - ts.x / 2.0, rect.end.y - ts.y), ts), false,
			Color(0.05, 0.05, 0.08) if locked else Color.WHITE)
		return
	var pals := _pals(lk, locked)
	match int(GameData.RELICS[id]["rarity"]):
		2:
			_doll(ci, lk, pals, rect)
		1:
			_figure(ci, lk, pals, rect)
		_:
			_merch(ci, lk, pals, rect)


# --- SSR: dolls ----------------------------------------------------------------------------

static func _doll(ci: CanvasItem, lk: Dictionary, pals: Dictionary, rect: Rect2) -> void:
	var twins := String(lk.get("extra", "")) == "twins"
	var h := minf(rect.size.y * 0.95, rect.size.x * (1.25 if twins else 2.0))
	var feet := Vector2(rect.get_center().x, rect.end.y - h * 0.05)
	# Clear acrylic display stand: a disc and a rod up the back
	var u := h / 2.9
	if not pals["locked"]:
		ci.draw_line(feet + Vector2(0, -u * 0.05), feet + Vector2(0, -u * 1.3), Color(0.8, 0.92, 1.0, 0.35), maxf(2.0, u * 0.08))
	ci.draw_set_transform(feet, 0.0, Vector2(1.0, 0.28))
	ci.draw_circle(Vector2.ZERO, u * 0.85, Color(0.85, 0.95, 1.0, 0.18) if not pals["locked"] else Color(0.1, 0.1, 0.14))
	ci.draw_arc(Vector2.ZERO, u * 0.85, 0, TAU, 32, Color(1, 1, 1, 0.45) if not pals["locked"] else Color(0.2, 0.2, 0.25), 1.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if twins:
		var pals2 := pals.duplicate()
		pals2["hair"] = pals["hair2"]
		if not pals["locked"]:
			pals2["outfit"] = CA.palette(_c(lk, "hair2").lerp(Color("2a2448"), 0.3))
		_girl(ci, feet + Vector2(-u * 0.55, 0), h * 0.92, lk, pals, "doll", 1.0)
		_girl(ci, feet + Vector2(u * 0.55, 0), h * 0.92, lk, pals2, "doll", -1.0)
		if not pals["locked"]:  # the held hands
			CA.ball(ci, feet + Vector2(0, -u * 0.85), u * 0.1, SKIN, 1.2)
	else:
		_girl(ci, feet, h, lk, pals, "doll", 1.0)


# --- SR: figures -----------------------------------------------------------------------------

static func _figure(ci: CanvasItem, lk: Dictionary, pals: Dictionary, rect: Rect2) -> void:
	var h := minf(rect.size.y * 0.98, rect.size.x * 1.7)
	var feet := Vector2(rect.get_center().x, rect.end.y)
	var u := h / 2.9
	var prop := String(lk.get("prop", ""))
	var lift := u * 0.32
	if prop in BASE_PROPS:
		lift = _themed_base(ci, prop, feet, u, pals)
	else:  # a round black plinth with an accent band
		var top := feet + Vector2(0, -u * 0.22)
		ci.draw_rect(Rect2(top + Vector2(-u * 0.78, 0), Vector2(u * 1.56, u * 0.2)), pals["outfit"]["deep"] if not pals["locked"] else SIL)
		ci.draw_set_transform(feet, 0.0, Vector2(1.0, 0.3))
		ci.draw_circle(Vector2.ZERO, u * 0.8, OUTLINE)
		ci.draw_set_transform(top, 0.0, Vector2(1.0, 0.3))
		ci.draw_circle(Vector2.ZERO, u * 0.8, Color("2a2230") if not pals["locked"] else SIL)
		ci.draw_arc(Vector2.ZERO, u * 0.8, 0, PI, 24, pals["accent"]["base"], maxf(1.5, u * 0.06))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		lift = u * 0.22
	var extra := String(lk.get("extra", ""))
	if extra == "golem":
		_golem(ci, feet + Vector2(0, -lift), h * 0.82, lk, pals)
	else:
		_girl(ci, feet + Vector2(0, -lift), h * 0.86, lk, pals, "figure", 1.0)


## Bases that are part of the character: returns how high the figure stands on it.
static func _themed_base(ci: CanvasItem, prop: String, feet: Vector2, u: float, pals: Dictionary) -> float:
	var o := clampf(u * 0.09, 1.2, 3.0)
	var L: bool = pals["locked"]
	match prop:
		"sword":  # a whetstone slab
			CA.shape(ci, PackedVector2Array([feet + Vector2(-u * 0.85, 0), feet + Vector2(u * 0.85, 0), feet + Vector2(u * 0.7, -u * 0.32), feet + Vector2(-u * 0.7, -u * 0.32)]), SIL if L else Color("6f7685"), OUTLINE, o)
			ci.draw_line(feet + Vector2(-u * 0.6, -u * 0.26), feet + Vector2(u * 0.6, -u * 0.26), SIL if L else Color("9aa1b2"), o)
			return u * 0.3
		"lens":  # a stack of books
			var cols := [Color("8a3a3a"), Color("3a6fb0"), Color("3d6b5c")]
			for i in 3:
				var w := u * (1.5 - i * 0.18)
				var r := Rect2(feet + Vector2(-w / 2.0 + (i - 1) * u * 0.06, -u * 0.18 * (i + 1)), Vector2(w, u * 0.18))
				ci.draw_rect(r.grow(o * 0.5), OUTLINE)
				ci.draw_rect(r, SIL if L else cols[i])
				ci.draw_rect(Rect2(r.position + Vector2(r.size.x - u * 0.12, 0), Vector2(u * 0.08, r.size.y)), SIL if L else Color("f2ead8"))
			return u * 0.54
		"geode":  # a cracked geode full of pink crystals
			CA.ball(ci, feet + Vector2(0, -u * 0.3), u * 0.55, {"outline": OUTLINE, "shade": SIL, "base": SIL, "light": SIL} if L else CA.palette(Color("6b5f58")), o, Vector2(1.3, 0.62))
			if not L:
				for k in 4:
					var x := -u * 0.4 + k * u * 0.27
					CA.shape(ci, PackedVector2Array([feet + Vector2(x - u * 0.08, -u * 0.42), feet + Vector2(x, -u * 0.72), feet + Vector2(x + u * 0.08, -u * 0.42)]), Color("ff8ee6"), OUTLINE, o * 0.6)
			return u * 0.6
		"tinderbox":  # an open wooden box with sparks
			ci.draw_rect(Rect2(feet + Vector2(-u * 0.6, -u * 0.5), Vector2(u * 1.2, u * 0.5)).grow(o), OUTLINE)
			ci.draw_rect(Rect2(feet + Vector2(-u * 0.6, -u * 0.5), Vector2(u * 1.2, u * 0.5)), SIL if L else Color("8a5a2e"))
			ci.draw_rect(Rect2(feet + Vector2(-u * 0.6, -u * 0.5), Vector2(u * 1.2, u * 0.08)), SIL if L else Color("c9a15a"))
			CA.shape(ci, PackedVector2Array([feet + Vector2(-u * 0.6, -u * 0.5), feet + Vector2(u * 0.6, -u * 0.5), feet + Vector2(u * 0.5, -u * 0.85), feet + Vector2(-u * 0.5, -u * 0.85)]), SIL if L else Color("6b4a2e"), OUTLINE, o * 0.7)
			return u * 0.5
		"hook":  # a barrel
			CA.ball(ci, feet + Vector2(0, -u * 0.38), u * 0.5, {"outline": OUTLINE, "shade": SIL, "base": SIL, "light": SIL} if L else CA.palette(Color("8a5a2e")), o, Vector2(1.15, 0.85))
			if not L:
				for dy in [-0.62, -0.16]:
					ci.draw_line(feet + Vector2(-u * 0.55, u * dy), feet + Vector2(u * 0.55, u * dy), Color("5a5f6e"), o * 1.4)
			return u * 0.78
		"bloodstone":  # a dark stone flecked with red
			CA.ball(ci, feet + Vector2(0, -u * 0.25), u * 0.5, {"outline": OUTLINE, "shade": SIL, "base": SIL, "light": SIL} if L else CA.palette(Color("1f4a36")), o, Vector2(1.4, 0.55))
			if not L:
				for f in [[-0.3, -0.3], [0.2, -0.22], [0.0, -0.12], [0.4, -0.35]]:
					ci.draw_circle(feet + Vector2(f[0], f[1]) * u, u * 0.05, Color("d8434e"))
			return u * 0.45
	return u * 0.3


# --- R: merch ------------------------------------------------------------------------------

static func _merch(ci: CanvasItem, lk: Dictionary, pals: Dictionary, rect: Rect2) -> void:
	var item := String(lk.get("item", "badge"))
	var s := minf(rect.size.x * 0.9, rect.size.y * 0.78)
	var c := Vector2(rect.get_center().x, rect.end.y - s * 0.5)
	var o := clampf(s * 0.025, 1.2, 3.0)
	var L: bool = pals["locked"]
	match item:
		"stand":  # clear acrylic with the chibi printed on it, in a slotted base
			var w := s * 0.62
			var panel := Rect2(c + Vector2(-w / 2.0, -s * 0.5), Vector2(w, s * 0.86))
			_round_rect(ci, panel, s * 0.08, Color(0.85, 0.95, 1.0, 0.25) if not L else SIL, Color(0.75, 0.9, 1.0, 0.9) if not L else Color(0.2, 0.2, 0.26), o)
			_chibi(ci, panel.get_center() + Vector2(0, s * 0.33), s * 0.72, lk, pals)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.34, s * 0.36), Vector2(s * 0.68, s * 0.1)).grow(o * 0.6), OUTLINE)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.34, s * 0.36), Vector2(s * 0.68, s * 0.1)), Color(0.8, 0.92, 1.0, 0.55) if not L else SIL)
			if not L:
				ci.draw_line(panel.position + Vector2(w * 0.15, s * 0.06), panel.position + Vector2(w * 0.05, s * 0.4), Color(1, 1, 1, 0.5), o)
		"plush":  # a soft round body with feather wings, on a ring and chain
			_chain(ci, c + Vector2(0, -s * 0.42), s, L)
			for sx in [-1.0, 1.0]:
				var wing := PackedVector2Array([c + Vector2(sx * s * 0.22, -s * 0.05), c + Vector2(sx * s * 0.5, -s * 0.22), c + Vector2(sx * s * 0.46, s * 0.02), c + Vector2(sx * s * 0.5, s * 0.14), c + Vector2(sx * s * 0.24, s * 0.12)])
				CA.shape(ci, wing, pals["accent"]["base"], pals["accent"]["outline"], o)
			CA.ball(ci, c + Vector2(0, s * 0.02), s * 0.3, pals["outfit"], o, Vector2(1.0, 0.95))
			_face(ci, c + Vector2(0, -s * 0.02), s * 0.22, lk, pals, true)
			if not L:  # hair tuft and stitches
				CA.shape(ci, PackedVector2Array([c + Vector2(-s * 0.08, -s * 0.26), c + Vector2(0, -s * 0.38), c + Vector2(s * 0.1, -s * 0.26)]), pals["hair"]["base"], OUTLINE, o * 0.8)
				for k in 4:
					ci.draw_line(c + Vector2(-s * 0.12 + k * s * 0.08, s * 0.28), c + Vector2(-s * 0.1 + k * s * 0.08, s * 0.31), Color(0, 0, 0, 0.35), 1.0)
		"pin", "badge":  # an enamel pin (gold rim) or a glossy can badge
			var r := s * 0.4
			ci.draw_circle(c, r + o, OUTLINE)
			ci.draw_circle(c, r, (Color("e0a82e") if item == "pin" else Color("f2f4f8")) if not L else SIL)
			ci.draw_circle(c, r * (0.86 if item == "pin" else 0.94), pals["outfit"]["base"] if item == "pin" else (pals["accent"]["light"] if not L else SIL))
			_chibi(ci, c + Vector2(0, r * 0.95), r * 1.75, lk, pals, true)
			if not L:
				if item == "badge":  # gloss
					ci.draw_arc(c, r * 0.82, PI * 1.1, PI * 1.45, 12, Color(1, 1, 1, 0.75), o * 1.2)
				else:
					_prop(ci, "coin", c + Vector2(r * 0.55, r * 0.35), r * 0.4, pals)
		"strap":  # a rubber strap: the chibi with a thick soft rim, on a little chain
			_chain(ci, c + Vector2(0, -s * 0.46), s, L)
			var body := Rect2(c + Vector2(-s * 0.32, -s * 0.44), Vector2(s * 0.64, s * 0.9))
			_round_rect(ci, body, s * 0.2, pals["accent"]["light"] if not L else SIL, OUTLINE, o * 1.6)
			_chibi(ci, body.get_center() + Vector2(0, s * 0.38), s * 0.8, lk, pals)
		"keychain":  # a metal charm cut to the chibi's outline, on a ring
			_chain(ci, c + Vector2(0, -s * 0.46), s, L)
			var plate := Rect2(c + Vector2(-s * 0.3, -s * 0.42), Vector2(s * 0.6, s * 0.86))
			_round_rect(ci, plate, s * 0.26, Color("c8d0dc") if not L else SIL, Color("6a7385") if not L else OUTLINE, o * 1.4)
			_chibi(ci, plate.get_center() + Vector2(0, s * 0.36), s * 0.76, lk, pals)


static func _chain(ci: CanvasItem, top: Vector2, s: float, locked: bool) -> void:
	var col := Color("b8bec9") if not locked else SIL
	ci.draw_arc(top + Vector2(0, -s * 0.12), s * 0.07, 0, TAU, 16, col, maxf(1.5, s * 0.02))
	for k in 2:
		ci.draw_arc(top + Vector2(0, -s * 0.02 + k * s * 0.05), s * 0.025, 0, TAU, 8, col, 1.2)


static func _round_rect(ci: CanvasItem, r: Rect2, radius: float, fill: Color, line: Color, o: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = line
	sb.set_border_width_all(int(maxf(1.0, o)))
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


# --- The characters ----------------------------------------------------------------------

## A chibi (merch): big head, tiny body. feet = the bottom of the body.
static func _chibi(ci: CanvasItem, feet: Vector2, h: float, lk: Dictionary, pals: Dictionary, bust := false) -> void:
	var u := h / 2.0
	var o := clampf(u * 0.1, 1.0, 2.6)
	var head := feet + Vector2(0, -u * (0.95 if bust else 1.25))
	var hr := u * 0.55
	if not bust:  # tiny body and feet
		CA.shape(ci, PackedVector2Array([feet + Vector2(-u * 0.3, -u * 0.72), feet + Vector2(u * 0.3, -u * 0.72), feet + Vector2(u * 0.4, -u * 0.05), feet + Vector2(-u * 0.4, -u * 0.05)]), pals["outfit"]["base"], pals["outfit"]["outline"], o)
		ci.draw_line(feet + Vector2(-u * 0.32, -u * 0.38), feet + Vector2(u * 0.32, -u * 0.38), pals["accent"]["base"], maxf(1.2, o))
		_prop(ci, String(lk.get("prop", "")), feet + Vector2(u * 0.48, -u * 0.42), u * 0.38, pals)
	else:
		CA.shape(ci, PackedVector2Array([head + Vector2(-u * 0.5, hr * 0.8), head + Vector2(u * 0.5, hr * 0.8), head + Vector2(u * 0.62, hr * 1.5), head + Vector2(-u * 0.62, hr * 1.5)]), pals["outfit"]["base"], pals["outfit"]["outline"], o)
	_head(ci, head, hr, lk, pals, o)


## A full girl (dolls and figures). mode: "doll" (long frilled dress, long hair) or "figure".
static func _girl(ci: CanvasItem, feet: Vector2, h: float, lk: Dictionary, pals: Dictionary, mode: String, fx: float) -> void:
	var u := h / 2.9
	var o := clampf(u * 0.1, 1.2, 3.2)
	var P := func(x: float, y: float) -> Vector2: return feet + Vector2(x * fx, y) * u
	var extra := String(lk.get("extra", ""))
	var prop := String(lk.get("prop", ""))
	var head: Vector2 = P.call(0.0, -2.05)
	var hr := u * 0.62
	var outfit: Dictionary = pals["outfit"]
	var hair: Dictionary = pals["hair"]
	var acc: Dictionary = pals["accent"]
	var doll := mode == "doll"

	# Behind: wings, cape, long hair
	if extra.begins_with("wings"):
		_wings(ci, P.call(0, -1.3), u, extra, pals, o)
	if extra == "cape":
		CA.shape(ci, PackedVector2Array([P.call(-0.5, -1.55), P.call(0.5, -1.55), P.call(0.75, -0.35), P.call(-0.75, -0.35)]), acc["shade"], acc["outline"], o)
	if doll or extra == "twintails":
		var back := PackedVector2Array([P.call(-0.72, -2.2), P.call(0.72, -2.2), P.call(0.78, -1.0), P.call(0.35, -1.15), P.call(0.0, -0.95), P.call(-0.35, -1.15), P.call(-0.78, -1.0)])
		CA.shape(ci, back, hair["shade"], hair["outline"], o)

	# Legs (figures) or the naga tail
	if extra == "naga":
		CA.shape(ci, PackedVector2Array([P.call(-0.4, -0.75), P.call(0.4, -0.75), P.call(0.9, -0.3), P.call(0.6, 0.0), P.call(-0.7, 0.0), P.call(-0.85, -0.25)]), outfit["base"], outfit["outline"], o)
		ci.draw_arc(P.call(0.1, -0.22), u * 0.35, PI, TAU, 12, outfit["light"], maxf(1.2, o))
	elif not doll:
		for s in [-1.0, 1.0]:
			CA.shape(ci, PackedVector2Array([P.call(s * 0.13 - 0.11, -0.75), P.call(s * 0.13 + 0.11, -0.75), P.call(s * 0.15 + 0.11, -0.05), P.call(s * 0.15 - 0.12, -0.05)]), pals["skin"]["base"], OUTLINE, o)
			CA.shape(ci, PackedVector2Array([P.call(s * 0.15 - 0.15, -0.25), P.call(s * 0.15 + 0.15, -0.25), P.call(s * 0.15 + 0.18, 0.0), P.call(s * 0.15 - 0.18, 0.0)]), outfit["deep"] if not pals["locked"] else outfit["base"], outfit["outline"], o)

	# Body: a long flared dress with a frilled hem (dolls) or a short outfit (figures)
	if doll:
		var dress := PackedVector2Array([P.call(-0.36, -1.5), P.call(0.36, -1.5), P.call(0.48, -1.05), P.call(0.82, -0.12), P.call(-0.82, -0.12), P.call(-0.48, -1.05)])
		CA.shape(ci, dress, outfit["base"], outfit["outline"], o)
		ci.draw_colored_polygon(PackedVector2Array([P.call(0.1, -1.45), P.call(0.36, -1.5), P.call(0.48, -1.05), P.call(0.82, -0.12), P.call(0.3, -0.12)]), outfit["shade"])
		for k in 7:  # frills along the hem
			var x := -0.72 + k * 0.24
			ci.draw_circle(P.call(x, -0.1), u * 0.13, outfit["outline"])
			ci.draw_circle(P.call(x, -0.12), u * 0.11, Color("f8f2ff") if not pals["locked"] else outfit["base"])  # white lace
		ci.draw_line(P.call(-0.5, -1.05), P.call(0.5, -1.05), acc["base"], maxf(1.5, o * 1.3), true)  # sash
		if not pals["locked"]:  # bow at the collar
			for s in [-1.0, 1.0]:
				CA.shape(ci, PackedVector2Array([P.call(0, -1.48), P.call(s * 0.24, -1.6), P.call(s * 0.24, -1.36)]), acc["base"], acc["outline"], o * 0.7)
			ci.draw_circle(P.call(0, -1.48), u * 0.06, acc["light"])
	else:
		var top := PackedVector2Array([P.call(-0.4, -1.5), P.call(0.4, -1.5), P.call(0.5, -0.7), P.call(-0.5, -0.7)])
		CA.shape(ci, top, outfit["base"], outfit["outline"], o)
		ci.draw_colored_polygon(PackedVector2Array([P.call(0.08, -1.5), P.call(0.4, -1.5), P.call(0.5, -0.7), P.call(0.22, -0.7)]), outfit["shade"])
		ci.draw_line(P.call(-0.48, -0.85), P.call(0.48, -0.85), acc["base"], maxf(1.4, o * 1.1), true)
	if prop == "dragon_eye" and not pals["locked"]:
		_prop(ci, "dragon_eye", P.call(0, -1.2), u * 0.3, pals)

	# Arms and hands; the right hand holds the prop
	for s in [-1.0, 1.0]:
		var hand: Vector2 = P.call(s * 0.62, -0.98)
		ci.draw_line(P.call(s * 0.36, -1.42), hand, outfit["outline"], o * 3.0, true)
		ci.draw_line(P.call(s * 0.36, -1.42), hand, outfit["base"], o * 1.2, true)
		CA.ball(ci, hand, u * 0.1, pals["skin"], o * 0.7)
	if not prop in ["geode", "tinderbox", "bloodstone", "dragon_eye", "moon", "hourglass"]:  # these sit elsewhere
		_prop(ci, prop, P.call(0.82, -1.1), u * 0.45, pals)

	_head(ci, head, hr, lk, pals, o, fx)


## Head, hair, extras and face.
static func _head(ci: CanvasItem, head: Vector2, hr: float, lk: Dictionary, pals: Dictionary, o: float, fx: float = 1.0) -> void:
	var extra := String(lk.get("extra", ""))
	var hair: Dictionary = pals["hair"]
	var L: bool = pals["locked"]
	if extra in ["ears_cat", "ears_wolf"]:
		for s in [-1.0, 1.0]:
			var tall := 1.25 if extra == "ears_wolf" else 1.0
			CA.shape(ci, PackedVector2Array([head + Vector2(s * hr * 0.35, -hr * 0.7), head + Vector2(s * hr * 0.85, -hr * 1.45 * tall), head + Vector2(s * hr * 1.0, -hr * 0.45)]), hair["base"], hair["outline"], o)
			if not L:
				ci.draw_colored_polygon(PackedVector2Array([head + Vector2(s * hr * 0.55, -hr * 0.72), head + Vector2(s * hr * 0.82, -hr * 1.22 * tall), head + Vector2(s * hr * 0.9, -hr * 0.6)]), Color(1.0, 0.72, 0.8))
	if extra == "horns":
		for s in [-1.0, 1.0]:
			CA.shape(ci, PackedVector2Array([head + Vector2(s * hr * 0.4, -hr * 0.8), head + Vector2(s * hr * 0.75, -hr * 1.5), head + Vector2(s * hr * 0.7, -hr * 0.7)]), Color("e8dcc0") if not L else SIL, OUTLINE, o)
	if extra == "twintails":
		for s in [-1.0, 1.0]:
			var tail := PackedVector2Array([head + Vector2(s * hr * 0.9, -hr * 0.4), head + Vector2(s * hr * 1.6, -hr * 0.1), head + Vector2(s * hr * 1.5, hr * 1.4), head + Vector2(s * hr * 1.1, hr * 0.9)])
			CA.shape(ci, tail, hair["base"], hair["outline"], o)
			if not L:  # flame tips
				ci.draw_colored_polygon(PackedVector2Array([head + Vector2(s * hr * 1.5, hr * 1.0), head + Vector2(s * hr * 1.62, hr * 1.7), head + Vector2(s * hr * 1.25, hr * 1.15)]), Color("ffd36b"))
	CA.ball(ci, head, hr, pals["skin"], o)
	# Hair cap with bangs
	var cap := PackedVector2Array()
	for k in 13:
		var a := PI + PI * k / 12.0
		cap.append(head + Vector2(cos(a), sin(a) * 1.02) * hr * 1.1)
	for b in [[0.98, 0.1], [0.72, -0.3], [0.5, -0.22], [0.26, -0.42], [0.0, -0.24], [-0.26, -0.42], [-0.5, -0.22], [-0.72, -0.3], [-0.98, 0.1]]:
		cap.append(head + Vector2(b[0], b[1]) * hr)
	var hood := extra == "beak_hood"
	CA.shape(ci, cap, (pals["outfit"]["base"] if hood else hair["base"]), hair["outline"], o)
	if pals["rainbow"] and not L:  # rainbow streaks
		for i in RAINBOW.size():
			ci.draw_arc(head + Vector2(0, hr * 0.35), hr * (1.0 - i * 0.06), PI * 1.15, PI * 1.85, 12, RAINBOW[i], maxf(1.2, hr * 0.06))
	if not L:
		ci.draw_arc(head + Vector2(-0.05, -0.2) * hr, hr * 0.78, PI * 1.2, PI * 1.55, 10, (pals["outfit"]["light"] if hood else hair["light"]), maxf(1.4, o))
	# Hats and head pieces
	match extra:
		"witch_hat":
			CA.shape(ci, PackedVector2Array([head + Vector2(-hr * 1.5, -hr * 0.65), head + Vector2(hr * 1.5, -hr * 0.65), head + Vector2(hr * 0.5, -hr * 1.0), head + Vector2(hr * 0.9, -hr * 2.6), head + Vector2(-hr * 0.5, -hr * 1.0)]), pals["outfit"]["base"], OUTLINE, o)
			if not L:
				ci.draw_line(head + Vector2(-hr * 0.6, -hr * 1.0), head + Vector2(hr * 0.55, -hr * 1.0), pals["accent"]["base"], maxf(1.4, o * 1.2))
		"tricorn":
			CA.shape(ci, PackedVector2Array([head + Vector2(-hr * 1.35, -hr * 0.6), head + Vector2(0, -hr * 1.05), head + Vector2(hr * 1.35, -hr * 0.6), head + Vector2(hr * 0.7, -hr * 1.45), head + Vector2(-hr * 0.7, -hr * 1.45)]), Color("2a2224") if not L else SIL, OUTLINE, o)
			if not L:
				ci.draw_line(head + Vector2(-hr * 0.9, -hr * 0.8), head + Vector2(hr * 0.9, -hr * 0.8), Color("e0b04a"), o)
		"helmet":
			CA.shape(ci, PackedVector2Array([head + Vector2(-hr * 1.15, -hr * 0.35), head + Vector2(-hr * 0.9, -hr * 1.1), head + Vector2(0, -hr * 1.35), head + Vector2(hr * 0.9, -hr * 1.1), head + Vector2(hr * 1.15, -hr * 0.35)]), Color("ffd36b") if not L else SIL, OUTLINE, o)
			if not L:
				ci.draw_circle(head + Vector2(0, -hr * 0.95), hr * 0.22, OUTLINE)
				ci.draw_circle(head + Vector2(0, -hr * 0.95), hr * 0.17, Color("fff3c4"))
				CA.glow(ci, head + Vector2(0, -hr * 0.95), hr * 0.8, Color("fff3c4"), 0.35)
	if pals["locked"]:
		return
	# Tiaras and hair pins from the prop
	var prop := String(lk.get("prop", ""))
	if prop == "moon":
		ci.draw_arc(head + Vector2(0, -hr * 0.9), hr * 0.28, PI * 0.2, PI * 1.6, 12, pals["accent"]["base"], maxf(1.5, o * 1.2))
	if prop == "hourglass":
		_prop(ci, "hourglass", head + Vector2(hr * 0.85, -hr * 0.65), hr * 0.45, pals)
	_face(ci, head, hr, lk, pals, false, fx, hood)


static func _face(ci: CanvasItem, head: Vector2, hr: float, lk: Dictionary, pals: Dictionary, plush := false, fx := 1.0, hood := false) -> void:
	if pals["locked"]:
		return
	var extra := String(lk.get("extra", ""))
	var eye_col: Color = pals["eyes"]
	for s in [-1.0, 1.0]:
		ci.draw_circle(head + Vector2(s * hr * 0.58 + 0.06 * hr * fx, hr * 0.42), hr * 0.14, Color(1.0, 0.45, 0.55, 0.4))  # blush
		if plush:
			ci.draw_circle(head + Vector2(s * hr * 0.35, hr * 0.08), hr * 0.13, OUTLINE)
			ci.draw_circle(head + Vector2(s * hr * 0.35 - hr * 0.04, hr * 0.03), hr * 0.05, Color.WHITE)
		else:
			CA.anime_eye(ci, head + Vector2(s * hr * 0.36 + 0.08 * hr * fx, hr * 0.12), hr * 0.27, eye_col)
	if extra == "glasses":
		for s in [-1.0, 1.0]:
			ci.draw_arc(head + Vector2(s * hr * 0.36 + 0.08 * hr * fx, hr * 0.12), hr * 0.3, 0, TAU, 20, Color("6b4a2e"), maxf(1.2, hr * 0.06))
	if hood:  # a beaked mask below the eyes
		CA.shape(ci, PackedVector2Array([head + Vector2(-hr * 0.35, hr * 0.38), head + Vector2(hr * 0.35, hr * 0.38), head + Vector2(hr * 0.05, hr * 1.05)]), Color("c9a15a"), OUTLINE, maxf(1.0, hr * 0.05))
		return
	ci.draw_arc(head + Vector2(0.08 * hr * fx, hr * 0.5), hr * 0.12, 0.3, PI - 0.3, 6, OUTLINE, maxf(1.0, hr * 0.05), true)
	if extra in ["fangs", "ears_wolf"]:
		CA.fang(ci, head + Vector2(hr * 0.12 * fx, hr * 0.55), hr * 0.12, maxf(1.0, hr * 0.05))


static func _wings(ci: CanvasItem, back: Vector2, u: float, kind: String, pals: Dictionary, o: float) -> void:
	for s in [-1.0, 1.0]:
		var pts: PackedVector2Array
		if kind == "wings_bat":
			pts = PackedVector2Array([back, back + Vector2(s * u * 1.3, -u * 0.6), back + Vector2(s * u * 1.15, u * 0.05), back + Vector2(s * u * 0.85, -u * 0.12), back + Vector2(s * u * 0.62, u * 0.2), back + Vector2(s * u * 0.35, u * 0.05)])
			CA.shape(ci, pts, pals["outfit"]["deep"] if not pals["locked"] else SIL, OUTLINE, o)
		elif kind == "wings_flame":
			pts = PackedVector2Array([back, back + Vector2(s * u * 1.0, -u * 0.9), back + Vector2(s * u * 0.8, -u * 0.2), back + Vector2(s * u * 1.05, u * 0.15), back + Vector2(s * u * 0.3, u * 0.2)])
			CA.shape(ci, pts, Color("ff9a3d") if not pals["locked"] else SIL, OUTLINE, o)
			if not pals["locked"]:
				ci.draw_colored_polygon(PackedVector2Array([back + Vector2(s * u * 0.2, 0), back + Vector2(s * u * 0.7, -u * 0.55), back + Vector2(s * u * 0.5, 0.05 * u)]), Color("ffe08a"))
		else:  # feathers
			pts = PackedVector2Array([back, back + Vector2(s * u * 1.1, -u * 0.5), back + Vector2(s * u * 1.0, -u * 0.1), back + Vector2(s * u * 1.1, u * 0.15), back + Vector2(s * u * 0.85, u * 0.3), back + Vector2(s * u * 0.3, u * 0.2)])
			CA.shape(ci, pts, pals["accent"]["light"] if not pals["locked"] else SIL, OUTLINE, o)


## The round coal golem (Cinder): a body of coal with glowing cracks and a happy face.
static func _golem(ci: CanvasItem, feet: Vector2, h: float, lk: Dictionary, pals: Dictionary) -> void:
	var r := h * 0.3
	var c := feet + Vector2(0, -r * 1.05)
	var o := clampf(r * 0.08, 1.4, 3.0)
	var coal: Dictionary = {"outline": OUTLINE, "shade": Color("1a1416"), "base": Color("2a2224"), "light": Color("4a3a3c"), "deep": Color("120c0e")} if not pals["locked"] else pals["outfit"]
	for s in [-1.0, 1.0]:
		CA.ball(ci, c + Vector2(s * r * 0.95, r * 0.25), r * 0.28, coal, o)
		CA.ball(ci, feet + Vector2(s * r * 0.45, -r * 0.18), r * 0.25, coal, o, Vector2(1.2, 0.8))
	CA.ball(ci, c, r, coal, o)
	if pals["locked"]:
		return
	for crack in [[Vector2(-0.6, -0.2), Vector2(-0.25, 0.1), Vector2(-0.35, 0.5)], [Vector2(0.3, -0.55), Vector2(0.45, -0.1), Vector2(0.75, 0.05)]]:
		var pts := PackedVector2Array()
		for p in crack:
			pts.append(c + p * r)
		ci.draw_polyline(pts, Color("ff9a3d"), maxf(1.5, r * 0.07), true)
	CA.glow(ci, c, r * 1.5, Color("ff7a3d"), 0.25)
	for s in [-1.0, 1.0]:
		CA.glow_eye(ci, c + Vector2(s * r * 0.32, -r * 0.1), r * 0.12, Color("ffb347"))
	ci.draw_arc(c + Vector2(0, r * 0.18), r * 0.18, 0.3, PI - 0.3, 8, Color("ffb347"), maxf(1.2, r * 0.05), true)


# --- Props -----------------------------------------------------------------------------------

## A small object drawn at p, about `s` across (held items, hair pins, badges' extras).
static func _prop(ci: CanvasItem, prop: String, p: Vector2, s: float, pals: Dictionary) -> void:
	if prop == "":
		return
	var o := clampf(s * 0.1, 1.0, 2.4)
	var L: bool = pals["locked"]
	var acc: Color = pals["accent"]["base"]
	var gold := Color("e0a82e") if not L else SIL
	match prop:
		"shield":
			CA.shape(ci, PackedVector2Array([p + Vector2(-s * 0.4, -s * 0.45), p + Vector2(s * 0.4, -s * 0.45), p + Vector2(s * 0.4, s * 0.1), p + Vector2(0, s * 0.5), p + Vector2(-s * 0.4, s * 0.1)]), Color("8d96a5") if not L else SIL, OUTLINE, o)
			if not L:
				ci.draw_line(p + Vector2(0, -s * 0.35), p + Vector2(0, s * 0.35), Color("dfe4ec"), o)
		"coin":
			ci.draw_circle(p, s * 0.42 + o, OUTLINE)
			ci.draw_circle(p, s * 0.42, gold)
			if not L:
				ci.draw_arc(p, s * 0.3, 0, TAU, 16, Color("ffe08a"), o)
		"sword", "arrow":
			ci.draw_line(p + Vector2(-s * 0.1, s * 0.5), p + Vector2(s * 0.35, -s * 0.6), OUTLINE, o * 3.0, true)
			ci.draw_line(p + Vector2(-s * 0.1, s * 0.5), p + Vector2(s * 0.35, -s * 0.6), Color("e4ecf5") if not L else SIL, o * 1.4, true)
			if prop == "arrow" and not L:
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.1, s * 0.5), p + Vector2(-s * 0.3, s * 0.35), p + Vector2(0, s * 0.3)]), acc)
		"magnet":
			ci.draw_arc(p, s * 0.32, 0, PI, 12, OUTLINE, s * 0.3)
			ci.draw_arc(p, s * 0.32, 0, PI, 12, Color("d9463a") if not L else SIL, s * 0.2)
			if not L:
				for sx in [-1.0, 1.0]:
					ci.draw_rect(Rect2(p + Vector2(sx * s * 0.32 - s * 0.1, -s * 0.15), Vector2(s * 0.2, s * 0.15)), Color("dfe4ec"))
		"lens", "monocle":
			ci.draw_line(p + Vector2(s * 0.2, s * 0.2), p + Vector2(s * 0.5, s * 0.55), Color("8a5a2b") if not L else SIL, o * 2.0)
			ci.draw_circle(p, s * 0.32 + o, OUTLINE)
			ci.draw_circle(p, s * 0.32, Color(0.7, 0.9, 1.0, 0.6) if not L else SIL)
			ci.draw_arc(p, s * 0.32, 0, TAU, 16, gold, o)
		"hourglass":
			CA.shape(ci, PackedVector2Array([p + Vector2(-s * 0.25, -s * 0.4), p + Vector2(s * 0.25, -s * 0.4), p + Vector2(0, 0), p + Vector2(s * 0.25, s * 0.4), p + Vector2(-s * 0.25, s * 0.4), p + Vector2(0, 0)]), Color(0.8, 0.92, 1.0) if not L else SIL, OUTLINE, o * 0.8)
			if not L:
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.16, s * 0.38), p + Vector2(s * 0.16, s * 0.38), p + Vector2(0, s * 0.15)]), Color("ffd36b"))
				ci.draw_line(p + Vector2(-s * 0.3, -s * 0.42), p + Vector2(s * 0.3, -s * 0.42), gold, o * 1.4)
		"heart_wand":
			ci.draw_line(p + Vector2(0, s * 0.6), p + Vector2(0, -s * 0.1), Color("ffd36b") if not L else SIL, o * 1.4)
			var heart := PackedVector2Array()
			for i in 16:
				var t := TAU * i / 16.0
				heart.append(p + Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)) - 14) * s * 0.022)
			CA.shape(ci, heart, Color("c0262e") if not L else SIL, OUTLINE, o * 0.8)
			if not L:
				CA.glow(ci, p + Vector2(0, -s * 0.3), s * 0.6, Color("ff6a3d"), 0.5)
		"knuckles":
			for i in 4:
				ci.draw_arc(p + Vector2(-s * 0.3 + i * s * 0.2, 0), s * 0.11, 0, TAU, 8, gold, o * 1.3)
		"star":
			var st := PackedVector2Array()
			for i in 10:
				st.append(p + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (s * 0.42 if i % 2 == 0 else s * 0.18))
			CA.shape(ci, st, Color("ffe066") if not L else SIL, OUTLINE, o * 0.7)
		"dragon_eye":
			CA.shape(ci, PackedVector2Array([p + Vector2(-s * 0.45, 0), p + Vector2(0, -s * 0.28), p + Vector2(s * 0.45, 0), p + Vector2(0, s * 0.28)]), Color("ffcf5a") if not L else SIL, OUTLINE, o * 0.7)
			if not L:
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.24), p + Vector2(s * 0.06, 0), p + Vector2(0, s * 0.24), p + Vector2(-s * 0.06, 0)]), Color("b8242e"))
		"brazier", "chalice", "censer":
			var bowl: Color = Color("d4a017") if not (L or prop == "censer") else (SIL if L else Color("c9a15a"))
			CA.shape(ci, PackedVector2Array([p + Vector2(-s * 0.4, -s * 0.15), p + Vector2(s * 0.4, -s * 0.15), p + Vector2(s * 0.28, s * 0.15), p + Vector2(-s * 0.28, s * 0.15)]), bowl, OUTLINE, o)
			ci.draw_line(p + Vector2(0, s * 0.15), p + Vector2(0, s * 0.45), bowl, o * 1.6)
			if not L:
				match prop:
					"brazier":
						CA.shape(ci, PackedVector2Array([p + Vector2(-s * 0.25, -s * 0.15), p + Vector2(0, -s * 0.7), p + Vector2(s * 0.25, -s * 0.15)]), Color("ff7a3d"), OUTLINE, o * 0.6)
						CA.glow(ci, p + Vector2(0, -s * 0.35), s * 0.7, Color("ff9a3d"), 0.45)
					"chalice":
						ci.draw_line(p + Vector2(-s * 0.36, -s * 0.12), p + Vector2(s * 0.36, -s * 0.12), Color("b8242e"), o * 1.6)
					"censer":
						for k in 3:
							ci.draw_circle(p + Vector2(-s * 0.3 + k * s * 0.3, -s * 0.45 - k * s * 0.08), s * 0.16, Color("9fd06b", 0.55))
		"vial":
			ci.draw_circle(p + Vector2(0, s * 0.1), s * 0.32 + o, OUTLINE)
			ci.draw_circle(p + Vector2(0, s * 0.1), s * 0.32, Color("6fd14f") if not L else SIL)
			ci.draw_rect(Rect2(p + Vector2(-s * 0.08, -s * 0.45), Vector2(s * 0.16, s * 0.26)), Color("cfe6f0") if not L else SIL)
			if not L:
				ci.draw_circle(p + Vector2(-s * 0.1, s * 0.02), s * 0.07, Color("c6ff9a"))
		"buckle":
			ci.draw_rect(Rect2(p - Vector2(s * 0.25, s * 0.2), Vector2(s * 0.5, s * 0.4)), gold, false, o * 1.5)
		"hook":
			ci.draw_line(p + Vector2(s * 0.15, -s * 0.5), p + Vector2(s * 0.15, s * 0.1), OUTLINE, o * 3.0)
			ci.draw_line(p + Vector2(s * 0.15, -s * 0.5), p + Vector2(s * 0.15, s * 0.1), Color("c8d0dc") if not L else SIL, o * 1.4)
			ci.draw_arc(p + Vector2(-s * 0.05, s * 0.1), s * 0.2, 0, PI, 10, Color("c8d0dc") if not L else SIL, o * 1.4)
		"geode", "tinderbox", "bloodstone":
			pass  # drawn as the figure's base
