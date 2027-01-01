extends RefCounted
## Draws enemies in the heroes' art style (Vixen Voss): chibi proportions, a dark plum outline
## around every part, two-tone cel shading with hue-shifted shadows (toward violet) and
## highlights (toward warm), and big glossy eyes with a white sparkle.
##
## Every function draws onto `ci` (any CanvasItem, inside its _draw), centred on the creature's
## body, at radius `r`. `pal` comes from palette(); a flashing creature passes white().

const OUTLINE := Color("1d1326")


## Outline / shadow / base / light / deep tones for a body color.
static func palette(base: Color) -> Dictionary:
	if skin_c:  # terminal look: dark flat bodies with a hard neon rim (in the body's hue, pushed to magenta)
		var body := base.darkened(0.3)
		body.s = minf(1.0, body.s * 1.05)
		var rim := base.lightened(0.15).lerp(Color("ff3df2"), 0.6)
		return {"outline": rim, "shade": body.darkened(0.3), "base": body, "light": body.lightened(0.18), "deep": body.darkened(0.55)}
	var shade := base.darkened(0.32)
	shade.h = _shift_hue(base.h, 0.75, 0.06)  # shadows lean violet
	shade.s = minf(1.0, base.s * 1.1 + 0.08)
	var light := base.lightened(0.28)
	light.h = _shift_hue(base.h, 0.13, 0.04)  # highlights lean warm
	var deep := shade.darkened(0.35)
	return {"outline": OUTLINE.lerp(base.darkened(0.85), 0.25), "shade": shade, "base": base, "light": light, "deep": deep}


## Every tone white: the hit flash, keeping the dark outline so the silhouette still reads.
static func white() -> Dictionary:
	return {"outline": OUTLINE, "shade": Color.WHITE, "base": Color.WHITE, "light": Color.WHITE, "deep": Color.WHITE}


static func _shift_hue(h: float, toward: float, amount: float) -> float:
	var d := wrapf(toward - h, -0.5, 0.5)
	return wrapf(h + clampf(d, -amount, amount), 0.0, 1.0)


static var _glow_tex: Texture2D = null
static var _vignette_tex: Texture2D = null


## A soft round white glow (fades to clear), shared by everything that shines.
static func glow_texture() -> Texture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 64
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_glow_tex = t
	return _glow_tex


## Screen-edge darkening for a run, drawn over the world and under the HUD.
static func vignette_texture() -> Texture2D:
	if _vignette_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		g.colors = PackedColorArray([Color(0.02, 0.0, 0.05, 0.0), Color(0.02, 0.0, 0.05, 0.08), Color(0.02, 0.0, 0.05, 0.55)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 256
		t.height = 256
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.05, 0.5)
		_vignette_tex = t
	return _vignette_tex


## A soft glow of `col` around `p`, reaching `reach` px.
static func glow(ci: CanvasItem, p: Vector2, reach: float, col: Color, alpha: float) -> void:
	ci.draw_texture_rect(glow_texture(), Rect2(p - Vector2(reach, reach), Vector2(reach, reach) * 2.0), false, Color(col, alpha))


static func ow(r: float) -> float:
	return clampf(r * 0.13, 1.4, 3.2)


# --- Primitives -----------------------------------------------------------------------------

## A cel-shaded ball: outline, shadow, base offset up-left (leaving a shadow crescent at the
## bottom right), and a soft highlight.
static func ball(ci: CanvasItem, c: Vector2, r: float, pal: Dictionary, o: float, squash := Vector2.ONE) -> void:
	ci.draw_set_transform(c, 0.0, squash)
	ci.draw_circle(Vector2.ZERO, r + o, pal["outline"])
	ci.draw_circle(Vector2.ZERO, r, pal["shade"])
	ci.draw_circle(Vector2(-r * 0.12, -r * 0.14), r * 0.84, pal["base"])
	ci.draw_set_transform(c + Vector2(-r * 0.38, -r * 0.42) * squash, -0.6, squash * Vector2(1.0, 0.6))
	ci.draw_circle(Vector2.ZERO, r * 0.26, pal["light"])
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A filled polygon with an outline.
static func shape(ci: CanvasItem, pts: PackedVector2Array, fill: Color, line: Color, o: float) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, line, o * 2.0, true)
	for p in pts:
		ci.draw_circle(p, o, line)  # round the corners of the outline
	ci.draw_colored_polygon(pts, fill)


## A big glossy chibi eye: dark rim, iris, pupil and a white sparkle.
static func eye(ci: CanvasItem, p: Vector2, s: float, iris: Color, pupil := true) -> void:
	ci.draw_set_transform(p, 0.0, Vector2(0.85, 1.0))
	ci.draw_circle(Vector2.ZERO, s * 1.18, OUTLINE)
	ci.draw_circle(Vector2.ZERO, s, iris)
	ci.draw_circle(Vector2(0, s * 0.3), s * 0.55, iris.lightened(0.3))
	if pupil:
		ci.draw_circle(Vector2(0, -s * 0.05), s * 0.45, OUTLINE)
	ci.draw_circle(Vector2(-s * 0.35, -s * 0.4), s * 0.32, Color.WHITE)
	ci.draw_circle(Vector2(s * 0.3, s * 0.35), s * 0.13, Color(1, 1, 1, 0.8))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A tall anime eye, like the hero artwork's: a dark almond, the iris color filling its lower
## part, and a big white sparkle. No light rim, so a pair never reads as glasses.
static func anime_eye(ci: CanvasItem, p: Vector2, s: float, iris: Color) -> void:
	ci.draw_set_transform(p, 0.0, Vector2(0.72, 1.0))
	ci.draw_circle(Vector2.ZERO, s, OUTLINE)
	ci.draw_circle(Vector2(0, s * 0.22), s * 0.72, iris)
	ci.draw_circle(Vector2(0, s * 0.42), s * 0.42, iris.lightened(0.35))
	ci.draw_circle(Vector2(0, s * 0.05), s * 0.32, OUTLINE)
	ci.draw_circle(Vector2(-s * 0.32, -s * 0.38), s * 0.36, Color.WHITE)
	ci.draw_circle(Vector2(s * 0.3, s * 0.45), s * 0.14, Color(1, 1, 1, 0.85))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A glowing eye (no pupil): a soft halo and a hot core, for wraiths, brutes and skulls.
static func glow_eye(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	ci.draw_circle(p, s * 2.0, Color(col, 0.22))
	ci.draw_circle(p, s * 1.15, OUTLINE)
	ci.draw_circle(p, s, col)
	ci.draw_circle(p + Vector2(-s * 0.25, -s * 0.25), s * 0.4, col.lightened(0.7))


static func fang(ci: CanvasItem, p: Vector2, s: float, o: float) -> void:
	shape(ci, PackedVector2Array([p + Vector2(-s * 0.5, 0), p + Vector2(s * 0.5, 0), p + Vector2(0, s)]), Color("fff6ea"), OUTLINE, o * 0.6)


static func soft_shadow(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_set_transform(c, 0.0, Vector2(1.0, 0.32))
	ci.draw_circle(Vector2.ZERO, r * 1.05, Color(0.05, 0.02, 0.08, 0.22))
	ci.draw_circle(Vector2.ZERO, r * 0.75, Color(0.05, 0.02, 0.08, 0.2))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- Baked creatures ----------------------------------------------------------------------------
# Drawing a creature takes ~50 shapes, and each is a draw call: hundreds of enemies made the game
# crawl. So each enemy type is drawn once, at BAKE_SCALE x its radius, into one shared atlas
# texture (plus an all-white copy for the hit flash), and enemies draw a single region of it.
# The shadow stays a live shape (it is translucent, and baking would darken it). Until the bake
# finishes, or where nothing renders (headless tests), enemies fall back to drawing shapes.

const BAKE_SCALE := 2.0
const BAKE_PAD := 3.0
const SHADOW_R := 40.0
static var _atlas: Texture2D = null
static var _regions := {}  # "type_id" / "type_id:flash" -> [region Rect2, centre Vector2 in the region]
static var _baking := false
static var skin_c := false  # the terminal skin (Test Lab "ui_c"): the atlas is baked per skin
static var _premult: CanvasItemMaterial = null

# XP gems by value (gem0 1-2, gem1 3-9, gem2 10+) and crystals: [height, color, halo strength]
const GEM_LOOKS := {"gem0": [7.0, Color("4fc3ff"), 0.7], "gem1": [8.5, Color("4ff08a"), 0.7], "gem2": [10.5, Color("ff4f6a"), 0.7], "crystal": [13.0, Color("ff7ae0"), 0.8]}


## Drawing into a transparent viewport stores colors premultiplied by their alpha, so baked art
## with soft, see-through parts (the gems' glow) must be drawn with this blend or its glow comes
## out too dark. (Enemies are nearly all solid, so they use the normal blend.)
static func premult_material() -> CanvasItemMaterial:
	if _premult == null:
		_premult = CanvasItemMaterial.new()
		_premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	return _premult


## A cut gem (or crystal) at the origin, scaled by k: halo, dark outline, a pale rim, two-tone
## faces and a white glint (crystals also get a sparkle). Bright and glowing, so they pop off
## the dark ground.
static func draw_gem(ci: CanvasItem, look: String, k: float) -> void:
	var d: Array = GEM_LOOKS[look]
	var h: float = d[0] * k
	var w: float = h * (0.654 if look == "crystal" else 0.72)
	var col: Color = d[1]
	glow(ci, Vector2.ZERO, h * 2.8, col, d[2])
	ci.draw_colored_polygon(_diamond(w + 2.2 * k, h + 2.8 * k), OUTLINE)
	ci.draw_colored_polygon(_diamond(w + 0.9 * k, h + 1.2 * k), col.lightened(0.65))
	ci.draw_colored_polygon(_diamond(w, h), col)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -h), Vector2(w, 0), Vector2(0, h)]), col.darkened(0.2))  # shaded half
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -h), Vector2(-w * 0.45, -h * 0.1), Vector2(0, h * 0.15)]), col.lightened(0.45))  # lit facet
	ci.draw_circle(Vector2(-w * 0.25, -h * 0.35), maxf(1.2 * k, w * 0.18), Color.WHITE)
	if look == "crystal":  # a four-pointed sparkle
		var p := Vector2(5.5, -9.0) * k
		var s := 4.0 * k
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.25, -s * 0.25), p + Vector2(s, 0), p + Vector2(s * 0.25, s * 0.25),
			p + Vector2(0, s), p + Vector2(-s * 0.25, s * 0.25), p + Vector2(-s, 0), p + Vector2(-s * 0.25, -s * 0.25)]), Color.WHITE)


static func _diamond(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, -h), Vector2(w, 0), Vector2(0, h), Vector2(-w, 0)])


## [atlas, region, centre] for an enemy type (flash = the white copy), or [] when not baked.
static func baked(type_id: String, flash: bool) -> Array:
	if _atlas == null:
		return []
	var key := type_id + (":flash" if flash else "")
	if not _regions.has(key):
		return []
	return [_atlas, _regions[key][0], _regions[key][1]]


## Draws the baked ground shadow for a creature of radius r centred at c ([] art = not baked).
static func baked_shadow(ci: CanvasItem, c: Vector2, r: float) -> bool:
	if _atlas == null or not _regions.has("shadow"):
		return false
	var region: Rect2 = _regions["shadow"][0]
	var k := r / SHADOW_R / BAKE_SCALE
	ci.draw_texture_rect_region(_atlas, Rect2(c - region.size * k / 2.0, region.size * k), region)
	return true


static var _sprites := {}  # path -> Texture2D (null: no such file)

## The hand-made sprite for an enemy type, or null to keep its vector art. An enemy opts in with
## "sprite_override": "res://assets/enemies/<id>.png" in GameData.ENEMIES. The sprite is fitted
## into the same box the vector creature occupies (_extent), bottom-aligned, so hit radius,
## scaling, flash and status tints all work unchanged. A missing file falls back to vector art.
static func sprite_override(type_id: String) -> Texture2D:
	var path: String = GameData.ENEMIES.get(type_id, {}).get("sprite_override", "")
	if not skin_c:  # (sprites are for the terminal-skin look, Test Lab, until they replace the vector art everywhere)
		return null
	if path == "":
		return null
	# Kept: enemies ask on every redraw, and a texture nobody holds is read from disk again each
	# time (the stutter of TODO 145).
	if not _sprites.has(path):
		_sprites[path] = load(path) if ResourceLoader.exists(path) else null
	return _sprites[path]


## Draws tex into the creature's extent box around the origin: as large as fits, aspect kept,
## centred sideways and standing on the box's bottom edge. r is the (baked) radius.
static func _draw_sprite_fit(ci: CanvasItem, tex: Texture2D, ext: Rect2, r: float) -> void:
	var box := Rect2(ext.position * r, ext.size * r)
	var s := minf(box.size.x / tex.get_width(), box.size.y / tex.get_height())
	var size := Vector2(tex.get_width(), tex.get_height()) * s
	ci.draw_texture_rect(tex, Rect2(Vector2(box.get_center().x - size.x / 2.0, box.end.y - size.y), size), false)


static var _white_mat: ShaderMaterial = null

## Paints a sprite solid white (keeping its alpha), for the hit-flash copy in the atlas.
static func _white_material() -> ShaderMaterial:
	if _white_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nvoid fragment() { COLOR = vec4(1.0, 1.0, 1.0, texture(TEXTURE, UV).a * COLOR.a); }"
		_white_mat = ShaderMaterial.new()
		_white_mat.shader = sh
	return _white_mat


const SPRITE_SCALE := 1.5  # hand-made sprites are drawn this much bigger than the vector art's box (still bottom-centred)


## The box a type's art fills: the vector creature's, or that enlarged for a sprite override.
static func _art_extent(type_id: String) -> Rect2:
	var ext := _extent(GameData.ENEMIES[type_id].get("shape", "slime"))
	if sprite_override(type_id) == null:
		return ext
	var cx := ext.get_center().x
	var k: float = float(GameData.ENEMIES[type_id].get("sprite_scale", SPRITE_SCALE))  # big creatures need less enlarging
	return Rect2(cx - ext.size.x * k / 2.0, ext.end.y - ext.size.y * k, ext.size.x * k, ext.size.y * k)


## How far a creature's art reaches from its centre, in radii (wings, horns, crowns, cloaks).
static func _extent(kind: String) -> Rect2:
	match kind:
		"bat":
			return Rect2(-2.45, -1.75, 4.9, 3.35)
		"wraith":
			return Rect2(-1.25, -1.6, 2.5, 3.6)
		"brute":
			return Rect2(-1.45, -1.7, 2.9, 2.6)
		"skeleton":
			return Rect2(-1.2, -1.45, 2.95, 2.65)
	return Rect2(-1.45, -1.3, 2.9, 2.45)


## Bakes every enemy type into the atlas, once per session. `host` keeps the render viewport
## alive for the one frame it needs.
static func bake(host: Node) -> void:
	var want_c: bool = bool(host.mode.get("ui_c", false)) if "mode" in host else false
	if want_c != skin_c and not _baking:  # a run in the other look: bake again
		skin_c = want_c
		_atlas = null
		_regions.clear()
	if _atlas != null or _baking or DisplayServer.get_name() == "headless":
		return
	_baking = true
	var cells: Array = []  # [key, type_id, flash, Rect2 cell in the atlas, centre]
	var x := 0.0
	var y := 0.0
	var row_h := 0.0
	const WIDTH := 2048.0
	# The shared ground shadow first (a soft dark oval, baked at radius 40 x BAKE_SCALE), so every
	# enemy draws from this one texture and the renderer can batch them together
	var sh_size := Vector2(SHADOW_R * 2.2, SHADOW_R * 0.75) * BAKE_SCALE + Vector2.ONE * BAKE_PAD * 2.0
	cells.append(["shadow", "", false, Rect2(Vector2.ZERO, sh_size.ceil()), sh_size.ceil() / 2.0])
	x = ceilf(sh_size.x)
	row_h = ceilf(sh_size.y)
	for look in GEM_LOOKS:  # XP gems and crystals, glow included
		var reach: float = float(GEM_LOOKS[look][0]) * 2.8 * BAKE_SCALE + BAKE_PAD
		var gsize := Vector2(ceilf(reach * 2.0), ceilf(reach * 2.0))
		cells.append([look, "gem", false, Rect2(Vector2(x, 0), gsize), gsize / 2.0])
		x += gsize.x
		row_h = maxf(row_h, gsize.y)
	for id in GameData.ENEMIES:
		var d: Dictionary = GameData.ENEMIES[id]
		var r: float = float(d["radius"]) * BAKE_SCALE
		var ext := _art_extent(id)
		var size := Vector2(ceilf(ext.size.x * r + BAKE_PAD * 2.0), ceilf(ext.size.y * r + BAKE_PAD * 2.0))
		for flash in [false, true]:
			if x + size.x > WIDTH:
				x = 0.0
				y += row_h
				row_h = 0.0
			var centre := Vector2(-ext.position.x * r + BAKE_PAD, -ext.position.y * r + BAKE_PAD)
			cells.append([id + (":flash" if flash else ""), id, flash, Rect2(Vector2(x, y), size), centre])
			x += size.x
			row_h = maxf(row_h, size.y)
	var vp := SubViewport.new()
	vp.size = Vector2i(int(WIDTH), int(ceilf(y + row_h)))
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for c in cells:  # one node per creature, placed at its cell's centre
		var node := Node2D.new()
		node.position = c[3].position + c[4]
		var id: String = c[1]
		var flash: bool = c[2]
		if id == "":
			node.draw.connect(func(): soft_shadow(node, Vector2.ZERO, SHADOW_R * BAKE_SCALE))
			vp.add_child(node)
			continue
		if id == "gem":
			var look: String = c[0]
			node.draw.connect(func(): draw_gem(node, look, BAKE_SCALE))
			vp.add_child(node)
			continue
		var tex := sprite_override(id)
		if tex != null:  # hand-made art replaces the vector creature (see sprite_override)
			node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if flash:
				node.material = _white_material()
			node.draw.connect(func(): _draw_sprite_fit(node, tex, _art_extent(id), float(GameData.ENEMIES[id]["radius"]) * BAKE_SCALE))
			vp.add_child(node)
			continue
		node.draw.connect(func():
			var d: Dictionary = GameData.ENEMIES[id]
			draw_creature(node, d.get("shape", "slime"), float(d["radius"]) * BAKE_SCALE, white() if flash else palette(d["color"]),
				{"glow": d.get("glow", false), "frost": d.get("frost", false), "type": id, "flash": flash, "no_shadow": true}))
		vp.add_child(node)
	host.add_child(vp)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		_baking = false
		return
	var img := vp.get_texture().get_image()
	vp.queue_free()
	_baking = false
	if img == null or img.is_empty():
		return
	img.generate_mipmaps()  # smooth when drawn small (split-off mini slimes)
	_atlas = ImageTexture.create_from_image(img)
	for c in cells:
		_regions[c[0]] = [c[3], c[4]]


# --- Creatures --------------------------------------------------------------------------------
# opts: "glow" (molten cracks), "frost" (ice crystals), "type" (enemy id for small variants),
# "flash" (hit flash: no glowing details).

static func draw_creature(ci: CanvasItem, kind: String, r: float, pal: Dictionary, opts: Dictionary) -> void:
	if not opts.get("no_shadow", false):
		soft_shadow(ci, Vector2(0, r * 0.9), r)
	match kind:
		"bat":
			_bat(ci, r, pal, opts)
		"skeleton":
			_skeleton(ci, r, pal, opts)
		"brute":
			_brute(ci, r, pal, opts)
		"wraith":
			_wraith(ci, r, pal, opts)
		_:
			_slime(ci, r, pal, opts)


static func _slime(ci: CanvasItem, r: float, pal: Dictionary, opts: Dictionary) -> void:
	var o := ow(r)
	# A dome that sits on the ground: a wide squashed ball with a flat-ish base and drips
	ball(ci, Vector2(0, r * 0.12), r * 1.02, pal, o, Vector2(1.15, 0.88))
	for k in [-0.62, 0.05, 0.55]:
		var dp := Vector2(r * k, r * 0.82)
		ci.draw_circle(dp, r * 0.2 + o, pal["outline"])
		ci.draw_circle(dp, r * 0.2, pal["shade"])
	ci.draw_set_transform(Vector2(0, r * 0.12), 0.0, Vector2(1.15, 0.88))
	ci.draw_circle(Vector2(-r * 0.12, -r * 0.14), r * 0.84, pal["base"])  # cover the drip seams
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Glossy highlight band, like wet jelly
	ci.draw_arc(Vector2(0, r * 0.05), r * 0.72, PI * 1.12, PI * 1.5, 12, pal["light"], maxf(1.5, r * 0.16), true)
	ci.draw_circle(Vector2(r * 0.42, -r * 0.48), r * 0.1, Color(1, 1, 1, 0.85))
	var flash: bool = opts.get("flash", false)
	if opts.get("glow", false) and not flash:
		_cracks(ci, r)
	if opts.get("frost", false) and not flash:
		_ice_crown(ci, r, Vector2(0, -r * 0.62), o)
	var iris := Color("2a1d3a")
	if opts.get("glow", false):
		iris = Color("ffcf5a")
	elif opts.get("frost", false):
		iris = Color("2a6fa8")
	eye(ci, Vector2(-r * 0.36, -r * 0.02), r * 0.24, iris)
	eye(ci, Vector2(r * 0.36, -r * 0.02), r * 0.24, iris)
	# A small happy-menacing mouth
	ci.draw_arc(Vector2(0, r * 0.24), r * 0.14, 0.2, PI - 0.2, 8, pal["outline"], maxf(1.2, o * 0.7), true)
	ci.draw_circle(Vector2(-r * 0.58, r * 0.22), r * 0.11, Color(1.0, 0.45, 0.6, 0.45))  # blush
	ci.draw_circle(Vector2(r * 0.58, r * 0.22), r * 0.11, Color(1.0, 0.45, 0.6, 0.45))


static func _bat(ci: CanvasItem, r: float, pal: Dictionary, opts: Dictionary) -> void:
	var o := ow(r)
	var imp: bool = opts.get("type", "") == "imp"
	var wisp: bool = opts.get("type", "") == "snow_wisp"
	var flap: float = opts.get("flap", 0.0)  # -1..1
	# Wings: scalloped membranes with finger bones, raised or lowered by the flap
	for side in [-1.0, 1.0]:
		var tip := Vector2(side * r * 2.25, -r * (0.95 + 0.45 * flap))
		var pts := PackedVector2Array([Vector2(side * r * 0.45, -r * 0.35), tip,
			Vector2(side * r * 2.0, -r * 0.1 - r * 0.25 * flap), Vector2(side * r * 1.6, r * 0.25 - r * 0.15 * flap),
			Vector2(side * r * 1.25, r * 0.05), Vector2(side * r * 0.95, r * 0.45), Vector2(side * r * 0.4, r * 0.25)])
		var wing_col: Color = pal["shade"] if not wisp else Color(pal["light"], 0.8)
		shape(ci, pts, wing_col, pal["outline"], o * 0.8)
		for f in [Vector2(side * r * 1.6, r * 0.25 - r * 0.15 * flap), Vector2(side * r * 0.95, r * 0.45)]:
			ci.draw_line(Vector2(side * r * 0.5, -r * 0.2), f, pal["deep"], maxf(1.0, o * 0.55), true)
	# Ears (or horns for imps)
	for side in [-1.0, 1.0]:
		if imp:
			shape(ci, PackedVector2Array([Vector2(side * r * 0.25, -r * 0.75), Vector2(side * r * 0.75, -r * 1.55), Vector2(side * r * 0.65, -r * 0.6)]), Color("3a2230"), pal["outline"], o * 0.7)
		else:
			shape(ci, PackedVector2Array([Vector2(side * r * 0.2, -r * 0.7), Vector2(side * r * 0.62, -r * 1.45), Vector2(side * r * 0.75, -r * 0.45)]), pal["base"], pal["outline"], o * 0.7)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(side * r * 0.35, -r * 0.72), Vector2(side * r * 0.6, -r * 1.2), Vector2(side * r * 0.64, -r * 0.62)]), Color(1.0, 0.6, 0.75, 0.7))
	ball(ci, Vector2.ZERO, r, pal, o)
	if imp:  # a little forked tail
		ci.draw_line(Vector2(0, r * 0.8), Vector2(r * 0.5, r * 1.45), pal["outline"], o * 1.6, true)
		ci.draw_line(Vector2(0, r * 0.8), Vector2(r * 0.5, r * 1.45), pal["shade"], o * 0.6, true)
	var iris := Color("ff3b5c")
	if imp:
		iris = Color("fff1a8")
	elif opts.get("frost", false):
		iris = Color("2a6fa8")
	eye(ci, Vector2(-r * 0.34, -r * 0.08), r * 0.28, iris)
	eye(ci, Vector2(r * 0.34, -r * 0.08), r * 0.28, iris)
	fang(ci, Vector2(-r * 0.16, r * 0.38), r * 0.26, o)
	fang(ci, Vector2(r * 0.16, r * 0.38), r * 0.26, o)


static func _skeleton(ci: CanvasItem, r: float, pal: Dictionary, opts: Dictionary) -> void:
	var o := ow(r)
	var t: String = opts.get("type", "")
	var flash: bool = opts.get("flash", false)
	# A small bony body under a big chibi skull
	var body := PackedVector2Array([Vector2(-r * 0.45, r * 0.35), Vector2(r * 0.45, r * 0.35), Vector2(r * 0.35, r * 1.05), Vector2(-r * 0.35, r * 1.05)])
	shape(ci, body, pal["shade"], pal["outline"], o)
	for k in 3:  # ribs
		var y := r * (0.5 + k * 0.17)
		ci.draw_line(Vector2(-r * 0.3, y), Vector2(r * 0.3, y), pal["light"], maxf(1.0, o * 0.6), true)
	for side in [-1.0, 1.0]:  # arms
		ci.draw_line(Vector2(side * r * 0.42, r * 0.45), Vector2(side * r * 0.85, r * 0.85), pal["outline"], o * 2.4, true)
		ci.draw_line(Vector2(side * r * 0.42, r * 0.45), Vector2(side * r * 0.85, r * 0.85), pal["base"], o * 0.9, true)
	if t == "rime_archer" and not flash:  # a frosty bow held to one side
		ci.draw_arc(Vector2(r * 1.0, r * 0.45), r * 0.75, -1.2, 1.2, 12, pal["outline"], o * 2.2, true)
		ci.draw_arc(Vector2(r * 1.0, r * 0.45), r * 0.75, -1.2, 1.2, 12, Color("bfe9ff"), o * 0.9, true)
	ball(ci, Vector2(0, -r * 0.2), r * 0.92, pal, o)
	# Jaw
	var jaw := PackedVector2Array([Vector2(-r * 0.42, r * 0.28), Vector2(r * 0.42, r * 0.28), Vector2(r * 0.32, r * 0.55), Vector2(-r * 0.32, r * 0.55)])
	shape(ci, jaw, pal["base"], pal["outline"], o * 0.8)
	for k in 3:
		var x := r * (-0.18 + k * 0.18)
		ci.draw_line(Vector2(x, r * 0.3), Vector2(x, r * 0.5), pal["outline"], maxf(1.0, o * 0.5))
	if t == "ash_knight":  # an iron helm with a glowing visor slit
		var helm := PackedVector2Array([Vector2(-r * 0.98, -r * 0.05), Vector2(-r * 0.8, -r * 0.85), Vector2(0, -r * 1.25), Vector2(r * 0.8, -r * 0.85), Vector2(r * 0.98, -r * 0.05)])
		shape(ci, helm, Color("5a5059") if not flash else Color.WHITE, pal["outline"], o)
		ci.draw_line(Vector2(0, -r * 1.2), Vector2(0, -r * 0.4), Color("7a6e78") if not flash else Color.WHITE, o)
		ci.draw_rect(Rect2(-r * 0.62, -r * 0.32, r * 1.24, r * 0.2), pal["outline"])
		if not flash:
			ci.draw_rect(Rect2(-r * 0.55, -r * 0.28, r * 1.1, r * 0.12), Color("ff7a3d"))
			ci.draw_circle(Vector2(0, -r * 0.22), r * 0.5, Color(1.0, 0.45, 0.2, 0.12))
		return
	if t == "rime_archer" and not flash:  # a pale hood
		ci.draw_arc(Vector2(0, -r * 0.2), r * 0.98, PI * 1.05, PI * 1.95, 16, pal["outline"], o * 3.0, true)
		ci.draw_arc(Vector2(0, -r * 0.2), r * 0.98, PI * 1.05, PI * 1.95, 16, Color("dff3ff"), o * 1.4, true)
	var sock: Color = GameData.CHILL_COLOR if opts.get("frost", false) else Color("ff5a7a")
	for side in [-1.0, 1.0]:
		var p := Vector2(side * r * 0.36, -r * 0.12)
		ci.draw_set_transform(p, 0.0, Vector2(1.0, 1.1))
		ci.draw_circle(Vector2.ZERO, r * 0.27, pal["outline"])
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if not flash:
			glow_eye(ci, p + Vector2(0, r * 0.03), r * 0.1, sock)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, r * 0.08), Vector2(-r * 0.08, r * 0.2), Vector2(r * 0.08, r * 0.2)]), pal["outline"])


static func _brute(ci: CanvasItem, r: float, pal: Dictionary, opts: Dictionary) -> void:
	var o := ow(r)
	var yeti: bool = opts.get("type", "") == "yeti"
	var flash: bool = opts.get("flash", false)
	var horn := Color("efe3c8") if not flash else Color.WHITE
	# Horns curving up out of the head
	for side in [-1.0, 1.0]:
		if yeti:
			continue
		var pts := PackedVector2Array([Vector2(side * r * 0.45, -r * 0.6), Vector2(side * r * 1.05, -r * 0.9), Vector2(side * r * 1.0, -r * 1.55), Vector2(side * r * 0.72, -r * 1.0), Vector2(side * r * 0.3, -r * 0.85)])
		shape(ci, pts, horn, pal["outline"], o)
		ci.draw_line(Vector2(side * r * 0.72, -r * 0.95), Vector2(side * r * 0.95, -r * 1.35), Color(horn.darkened(0.25), 0.9), maxf(1.0, o * 0.7), true)
	# Fists to either side
	for side in [-1.0, 1.0]:
		ball(ci, Vector2(side * r * 0.95, r * 0.45), r * 0.34, pal, o)
	ball(ci, Vector2.ZERO, r, pal, o, Vector2(1.08, 0.98))
	if yeti and not flash:  # shaggy fur tufts around the face
		for k in 7:
			var a := PI * (1.05 + 0.9 * k / 6.0)
			var p := Vector2.from_angle(a) * r * 0.95
			ci.draw_circle(p, r * 0.22 + o, pal["outline"])
			ci.draw_circle(p, r * 0.22, pal["light"])
		ci.draw_set_transform(Vector2(0, r * 0.05), 0.0, Vector2(1.0, 0.8))
		ci.draw_circle(Vector2.ZERO, r * 0.55, Color("8fb3c9"))  # the blue face
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if opts.get("glow", false) and not flash:
		_cracks(ci, r)
	# Heavy brow, angry glowing eyes, tusks
	ci.draw_line(Vector2(-r * 0.62, -r * 0.42), Vector2(-r * 0.1, -r * 0.22), pal["outline"], o * 1.6, true)
	ci.draw_line(Vector2(r * 0.62, -r * 0.42), Vector2(r * 0.1, -r * 0.22), pal["outline"], o * 1.6, true)
	var eye_col := Color("ff3b3b")
	if opts.get("glow", false):
		eye_col = Color("fff1a8")
	elif yeti:
		eye_col = Color("2a6fa8")
	if not flash:
		glow_eye(ci, Vector2(-r * 0.32, -r * 0.1), r * 0.13, eye_col)
		glow_eye(ci, Vector2(r * 0.32, -r * 0.1), r * 0.13, eye_col)
	ci.draw_arc(Vector2(0, r * 0.42), r * 0.32, PI + 0.4, TAU - 0.4, 10, pal["outline"], o, true)
	for side in [-1.0, 1.0]:
		shape(ci, PackedVector2Array([Vector2(side * r * 0.3, r * 0.3), Vector2(side * r * 0.16, r * 0.3), Vector2(side * r * 0.28, r * 0.02)]), horn, pal["outline"], o * 0.6)


static func _wraith(ci: CanvasItem, r: float, pal: Dictionary, opts: Dictionary) -> void:
	var o := ow(r)
	var flash: bool = opts.get("flash", false)
	var sway: float = opts.get("flap", 0.0)
	# A hooded cloak trailing off into tattered wisps
	var cloak := PackedVector2Array([Vector2(-r * 0.95, -r * 0.1), Vector2(-r * 0.75, -r * 0.85), Vector2(0, -r * 1.25), Vector2(r * 0.75, -r * 0.85),
		Vector2(r * 0.95, -r * 0.1), Vector2(r * 0.85, r * 0.8), Vector2(r * (0.5 + 0.1 * sway), r * 1.65), Vector2(r * 0.25, r * 1.0),
		Vector2(r * (0.0 + 0.1 * sway), r * 1.9), Vector2(-r * 0.25, r * 1.0), Vector2(-r * (0.55 - 0.1 * sway), r * 1.7), Vector2(-r * 0.85, r * 0.8)])
	shape(ci, cloak, Color(pal["shade"], 0.95), pal["outline"], o)
	var inner := PackedVector2Array([Vector2(-r * 0.7, -r * 0.15), Vector2(-r * 0.55, -r * 0.75), Vector2(0, -r * 1.05), Vector2(r * 0.55, -r * 0.75), Vector2(r * 0.7, -r * 0.15), Vector2(r * 0.6, r * 0.6), Vector2(-r * 0.6, r * 0.6)])
	ci.draw_colored_polygon(inner, pal["base"])
	ci.draw_arc(Vector2(-r * 0.1, -r * 0.3), r * 0.62, PI * 1.15, PI * 1.55, 10, pal["light"], maxf(1.4, r * 0.12), true)
	# The dark hollow of the hood, with two burning eyes
	ci.draw_set_transform(Vector2(0, -r * 0.15), 0.0, Vector2(1.0, 0.85))
	ci.draw_circle(Vector2.ZERO, r * 0.52, pal["outline"])
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var eye_col := Color("ff3b5c")
	if opts.get("type", "") == "flame_wraith":
		eye_col = Color("fff1a8")
	elif opts.get("frost", false):
		eye_col = Color("bff4ff")
	if not flash:
		glow_eye(ci, Vector2(-r * 0.2, -r * 0.15), r * 0.12, eye_col)
		glow_eye(ci, Vector2(r * 0.2, -r * 0.15), r * 0.12, eye_col)
	# Wispy hands
	for side in [-1.0, 1.0]:
		ball(ci, Vector2(side * r * 0.85, r * 0.35 + r * 0.1 * sway * side), r * 0.2, pal, o * 0.8)
	if opts.get("frost", false) and not flash:
		_ice_crown(ci, r, Vector2(0, -r * 1.1), o)


# --- Heroes without artwork -----------------------------------------------------------------
# A chibi figure in the same style as the hand-drawn heroes: a big head with hair and glossy
# eyes in the hero's color, a dark outfit with a colored trim, and a cape. `feet` is where it
# stands, `h` its height, `fx` 1 facing right or -1 facing left. opts: "style" (hair: 0 spiky,
# 1 long, 2 animal ears), "flash" (hit flicker: all white), "locked" (a dark silhouette).

static func hero_style(hero_id: String) -> int:
	return absi(hash(hero_id)) % 3


static func draw_hero(ci: CanvasItem, feet: Vector2, h: float, col: Color, fx: float, opts: Dictionary = {}) -> void:
	var u := h / 2.6
	var o := clampf(u * 0.11, 1.4, 3.4)
	var style: int = opts.get("style", 0)
	var flash: bool = opts.get("flash", false)
	var locked: bool = opts.get("locked", false)
	var bob: float = opts.get("bob", 0.0)
	var hair := palette(col)
	var suit := palette(col.darkened(0.6).lerp(Color("2b2438"), 0.55))
	var skin := {"outline": OUTLINE, "shade": Color("f6cbbd"), "base": Color("ffe9de"), "light": Color("fff7f0"), "deep": Color("d98f86")}
	var trim := col
	var eye_col := col.darkened(0.3)
	eye_col.s = minf(1.0, eye_col.s + 0.15)
	if flash:
		hair = white()
		suit = white()
		skin = white()
		trim = Color.WHITE
	if locked:
		var sil := Color(0.13, 0.14, 0.2)
		hair = {"outline": Color(0.07, 0.07, 0.11), "shade": sil, "base": sil, "light": sil, "deep": sil}
		suit = hair
		skin = hair
		trim = sil
	var P := func(x: float, y: float) -> Vector2: return feet + Vector2(x * fx, y - (bob if y < -0.5 else 0.0)) * u
	soft_shadow(ci, feet, u * 0.75)
	var head: Vector2 = P.call(0.0, -1.78)
	var hr := u * 0.74

	# Behind the body: a cape, and long hair falling down the back
	var cape := PackedVector2Array([P.call(-0.45, -1.2), P.call(0.35, -1.2), P.call(-0.1, -0.35), P.call(-0.75, -0.2), P.call(-0.95, -0.55)])
	shape(ci, cape, trim.darkened(0.45) if not (flash or locked) else trim, suit["outline"], o)
	if style == 1:
		var back := PackedVector2Array([P.call(-0.8, -1.95), P.call(0.8, -1.95), P.call(0.85, -0.95), P.call(0.45, -1.1), P.call(0.0, -0.85), P.call(-0.45, -1.1), P.call(-0.85, -0.95)])
		shape(ci, back, hair["shade"], hair["outline"], o)

	# Legs and boots
	for s in [-1.0, 1.0]:
		var leg := PackedVector2Array([P.call(s * 0.12 - 0.13, -0.6), P.call(s * 0.12 + 0.13, -0.6), P.call(s * 0.14 + 0.13, -0.05), P.call(s * 0.14 - 0.15, -0.05)])
		shape(ci, leg, suit["base"], suit["outline"], o)
		var boot := PackedVector2Array([P.call(s * 0.14 - 0.17, -0.28), P.call(s * 0.14 + 0.17, -0.28), P.call(s * 0.14 + 0.2, 0.0), P.call(s * 0.14 - 0.2, 0.0)])
		shape(ci, boot, suit["light"] if not (flash or locked) else suit["base"], suit["outline"], o)

	# Body: a jacket in the dark outfit color with a trim and a belt in the hero's color
	var torso := PackedVector2Array([P.call(-0.42, -1.25), P.call(0.42, -1.25), P.call(0.48, -0.55), P.call(-0.48, -0.55)])
	shape(ci, torso, suit["base"], suit["outline"], o)
	ci.draw_colored_polygon(PackedVector2Array([P.call(0.05, -1.25), P.call(0.42, -1.25), P.call(0.48, -0.55), P.call(0.18, -0.55)]), suit["shade"])
	ci.draw_line(P.call(0.0, -1.22), P.call(0.0, -0.6), trim, maxf(1.2, o * 0.9), true)
	ci.draw_line(P.call(-0.46, -0.68), P.call(0.46, -0.68), trim.darkened(0.2), maxf(1.4, o * 1.1), true)
	# Arms with little hands
	for s in [-1.0, 1.0]:
		ci.draw_line(P.call(s * 0.4, -1.15), P.call(s * 0.55, -0.72), suit["outline"], o * 3.2, true)
		ci.draw_line(P.call(s * 0.4, -1.15), P.call(s * 0.55, -0.72), suit["base"], o * 1.3, true)
		ball(ci, P.call(s * 0.57, -0.66), u * 0.12, skin, o * 0.8)

	# Head: face, then hair over the top with bangs across the forehead
	ball(ci, head, hr, skin, o)
	if style == 2:  # animal ears
		for s in [-1.0, 1.0]:
			var ear := PackedVector2Array([P.call(s * 0.25, -2.35), P.call(s * 0.6, -2.78), P.call(s * 0.78, -2.15)])
			shape(ci, ear, hair["base"], hair["outline"], o)
			ci.draw_colored_polygon(PackedVector2Array([P.call(s * 0.38, -2.35), P.call(s * 0.58, -2.62), P.call(s * 0.68, -2.25)]), Color(1.0, 0.7, 0.8) if not (flash or locked) else hair["base"])
	var cap := PackedVector2Array()
	for k in 13:  # the top of the head, ear to ear
		var a := PI + PI * k / 12.0
		cap.append(head + Vector2(cos(a) * fx, sin(a) * 1.02) * hr * 1.1)
	var bangs := [[0.8, -1.55], [0.55, -1.72], [0.42, -1.5], [0.18, -1.7], [0.0, -1.48], [-0.2, -1.7], [-0.42, -1.48], [-0.6, -1.7], [-0.82, -1.5]]
	for b in bangs:
		cap.append(P.call(b[0], b[1]))
	shape(ci, cap, hair["base"], hair["outline"], o)
	ci.draw_arc(head + Vector2(-0.05 * fx, -0.2) * hr, hr * 0.78, PI * 1.2, PI * 1.55, 10, hair["light"], maxf(1.4, o), true)  # hair shine
	if style == 0:  # a few spikes on top
		for k in 3:
			var sx := -0.4 + k * 0.4
			var spike := PackedVector2Array([P.call(sx - 0.18, -2.45), P.call(sx + 0.05, -2.85 + absf(sx) * 0.3), P.call(sx + 0.22, -2.42)])
			shape(ci, spike, hair["base"], hair["outline"], o)
		cap.resize(13)
		ci.draw_colored_polygon(cap, hair["base"])  # hide the spike seams
	if style == 1:  # side locks framing the face
		for s in [-1.0, 1.0]:
			var lock := PackedVector2Array([P.call(s * 0.62, -1.9), P.call(s * 0.86, -1.75), P.call(s * 0.8, -1.05), P.call(s * 0.6, -1.2)])
			shape(ci, lock, hair["base"], hair["outline"], o)
	if locked:
		return
	# Big glossy eyes, blush and a small smile, looking the way the hero faces
	for s in [-1.0, 1.0]:
		ci.draw_circle(P.call(s * 0.5 + 0.06, -1.3), u * 0.1, Color(1.0, 0.45, 0.55, 0.4))
		anime_eye(ci, P.call(s * 0.27 + 0.07, -1.52), u * 0.21, eye_col)
	ci.draw_arc(P.call(0.07, -1.27), u * 0.07, 0.3, PI - 0.3, 6, skin["outline"], maxf(1.0, o * 0.5), true)


static func _cracks(ci: CanvasItem, r: float) -> void:
	var hot := Color("ffcf5a")
	var w := maxf(1.5, r * 0.1)
	var a := PackedVector2Array([Vector2(-r * 0.75, r * 0.3), Vector2(-r * 0.4, r * 0.5), Vector2(-r * 0.1, r * 0.32), Vector2(r * 0.3, r * 0.6)])
	var b := PackedVector2Array([Vector2(r * 0.6, -r * 0.5), Vector2(r * 0.42, -r * 0.3), Vector2(r * 0.66, -r * 0.1)])
	for line in [a, b]:
		ci.draw_polyline(line, Color(1.0, 0.45, 0.1, 0.35), w * 2.6, true)
		ci.draw_polyline(line, hot, w, true)


static func _ice_crown(ci: CanvasItem, r: float, c: Vector2, o: float) -> void:
	for k in 3:
		var cp := c + Vector2((k - 1) * r * 0.36, (0.0 if k == 1 else r * 0.12))
		var s := r * (0.2 if k == 1 else 0.14)
		shape(ci, PackedVector2Array([cp + Vector2(0, -s * 1.8), cp + Vector2(s * 0.55, 0), cp + Vector2(-s * 0.55, 0)]), Color("e8fbff"), OUTLINE, o * 0.6)
