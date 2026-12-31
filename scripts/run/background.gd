extends Node2D
## Endless ground: a faint grid plus deterministic scattered decorations around the camera.
## The ground never changes, so it is split into CHUNK-sized tiles: each tile draws its patches,
## grid and decor once when it comes near the view, and is dropped once far behind. (Redrawing
## hundreds of tufts and stones every frame cost ~7 ms.) This node itself only fills the ground
## color under the view. Only the moving bits (snowfall, ice glints, ember vents) sit on a small
## "live" layer, on top of the tiles, that redraws every frame.

const GRID := 64.0
const DECOR_CELL := 128.0
const PATCH_CELL := 300.0
const CHUNK := 512.0  # a whole number of GRID and DECOR_CELL steps, so tiles line up exactly
const CreatureArt = preload("res://scripts/run/creature_art.gd")
const MEADOW_ART := "res://assets/stages/meadow/"  # Test Lab only, built by tools/stage_art/meadow.py
const MEADOW_PLANTS := 8
const MEADOW_EXTRAS := 6  # rocks and mushrooms
# The park: winding paved walks running left to right every PATH_GAP px, furnished areas that repeat
# (park_layout.gd) and trees between them. What stands up blocks walking (park_solids.gd), not shots.
# Art and layout are built by tools/stage_art/park_export.py.
const Park = preload("res://scripts/run/park_layout.gd")
const Solids = preload("res://scripts/run/park_solids.gd")
const PATH_GAP := 1400.0
const LAMP_GAP := 520.0
const TREE_CELL := 256.0
const SCATTER := ["tree_a", "tree_b", "tree_c", "tree_a", "tree_b", "bush_a", "bush_b", "bush_a", "rocks", "stump"]
## Seconds for one sway of the empty play equipment: slow, as if in a light wind.
const SWAY_PERIOD := {"swing": 5.5, "seesaw": 9.0}
## Landmarks kept rare: the area only appears in one repeat block out of so many, across and down.
## The block at the start always has it.
const AREA_EVERY := {"rest": Vector2i(3, 2), "play": Vector2i(3, 2)}
const MANHOLE_GAP := 900.0  # px between covers along a walk (each shifts up to 100 either way)

var target: Node2D
var stage: Dictionary = {}  # GameData.STAGES entry: ground / grid colors and decor style
var t := 0.0
var chunks := {}  # Vector2i -> Node2D tile
var live_layer: Node2D
var floor_layer: Node2D  # paved areas, over every ground tile
var prop_layer: Node2D   # everything that stands up, sorted by its feet
var chunk_props := {}    # Vector2i -> Array of Sprite2D
var areas := {}          # Vector3i(area, block x, block y) -> {"floor": Sprite2D, "props": Array}
var solids = Solids.new()  # the footprints of the props standing now
var solids_stale := false
static var _art := {}  # file name -> Texture2D, loaded on first use


func _ready() -> void:
	z_index = -10
	live_layer = Node2D.new()
	live_layer.z_index = 1  # above every tile (they are added later, so tree order won't do)
	live_layer.z_as_relative = true
	live_layer.draw.connect(_draw_live)
	add_child(live_layer)
	floor_layer = Node2D.new()
	floor_layer.z_index = 2  # tiles 0, live 1: still under everything that moves
	floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(floor_layer)
	prop_layer = Node2D.new()
	prop_layer.z_index = 5  # -5 in the world: over the ground, under the hero and enemies
	prop_layer.y_sort_enabled = true
	prop_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(prop_layer)


func _process(delta: float) -> void:
	t += delta
	if target == null:
		return
	queue_redraw()  # the ground fill: one rectangle
	_update_chunks()
	if _pixel_meadow():
		_update_areas()
		_update_props()
		if solids_stale:
			_refill_solids()
	if stage.get("decor", "meadow") != "meadow":
		live_layer.queue_redraw()


## Half the world area on screen: the viewport divided by the camera's zoom (zoomed-out views,
## such as screenshots of a whole camp, need more ground).
func _view_half() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	var z: Vector2 = cam.zoom if cam != null else Vector2.ONE
	return get_viewport_rect().size * 0.5 / z.min(Vector2.ONE)


## Adds the tiles around the view that aren't there yet and frees the ones far behind.
func _update_chunks() -> void:
	# A full tile of margin: patches spill up to ~480 px past their own tile, so the tiles just
	# outside the view must already exist or their patches would pop in at the edge
	var half := _view_half() + Vector2(CHUNK, CHUNK)
	var lo := Vector2i(floori((target.position.x - half.x) / CHUNK), floori((target.position.y - half.y) / CHUNK))
	var hi := Vector2i(floori((target.position.x + half.x) / CHUNK), floori((target.position.y + half.y) / CHUNK))
	for cx in range(lo.x, hi.x + 1):
		for cy in range(lo.y, hi.y + 1):
			var key := Vector2i(cx, cy)
			if chunks.has(key):
				continue
			var tile := Node2D.new()
			var rect := Rect2(Vector2(cx, cy) * CHUNK, Vector2(CHUNK, CHUNK))
			if _pixel_meadow():
				tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				tile.draw.connect(_draw_meadow_chunk.bind(tile, rect))
				chunk_props[key] = _scatter(tile, rect)
			else:
				tile.draw.connect(_draw_chunk.bind(tile, rect))
			add_child(tile)
			chunks[key] = tile
	for key in chunks.keys():
		if key.x < lo.x - 1 or key.x > hi.x + 1 or key.y < lo.y - 1 or key.y > hi.y + 1:
			chunks[key].queue_free()
			chunks.erase(key)
			for prop in chunk_props.get(key, []):
				prop.queue_free()
				solids_stale = true
			chunk_props.erase(key)


func _draw() -> void:
	if target == null:
		return
	var half := _view_half() + Vector2(160, 160)
	draw_rect(Rect2(target.position - half, half * 2.0), stage.get("ground", Color("17211d")))


## Test Lab (the terminal skin) draws Moonlit Meadow from pixel art instead of the shapes below.
func _pixel_meadow() -> bool:
	return CreatureArt.skin_c and stage.get("decor", "meadow") == "meadow"


static func _tex(file: String) -> Texture2D:
	if not _art.has(file):
		_art[file] = load(MEADOW_ART + file + ".png")
	return _art[file]


## The height of walk number `lane` at x (the same curve park_export.py paved; period WALK_PERIOD).
static func _path_y(lane: int, x: float) -> float:
	return Park.PATH_Y + lane * PATH_GAP + 120.0 * sin(TAU * x / 1024.0) + 50.0 * sin(TAU * 3.0 * x / 2048.0 + 1.3)


## How far a point is above or below the nearest walk's middle.
static func _path_distance(p: Vector2) -> float:
	var lane := roundi((p.y - Park.PATH_Y) / PATH_GAP)
	return absf(p.y - _path_y(lane, p.x))


## The walks whose height can reach into this tile.
static func _lanes(rect: Rect2) -> Array:
	var spill := Park.WALK_HEIGHT / 2.0
	return range(ceili((rect.position.y - spill - Park.PATH_Y) / PATH_GAP), floori((rect.end.y + spill - Park.PATH_Y) / PATH_GAP) + 1)


## One pixel-art tile: the repeating grass (exactly CHUNK wide), the paved walk, plants beside it
## (now and then a rock or mushroom) and flat litter. Each piece stays inside its tile, so no
## neighbour covers it.
func _draw_meadow_chunk(ci: Node2D, rect: Rect2) -> void:
	ci.draw_texture_rect(_tex("ground"), rect, false)
	for lane in _lanes(rect):
		_draw_path(ci, rect, lane)
	for cx in range(roundi(rect.position.x / DECOR_CELL), roundi(rect.end.x / DECOR_CELL)):
		for cy in range(roundi(rect.position.y / DECOR_CELL), roundi(rect.end.y / DECOR_CELL)):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(Vector2i(cx, cy))
			var corner := Vector2(cx, cy) * DECOR_CELL
			for i in rng.randi_range(0, 2):
				var file := "plant_%d" % rng.randi_range(0, MEADOW_PLANTS - 1)
				if rng.randf() < 0.14:
					file = "extra_%d" % rng.randi_range(0, MEADOW_EXTRAS - 1)
				var tex := _tex(file)
				var at := _place(rng, corner, tex.get_size())
				if _path_distance(at + tex.get_size() / 2.0) > Park.PATH_HALF + tex.get_height():
					ci.draw_texture(tex, at)
			_draw_litter(ci, rng, corner)


## A random whole-pixel position for something of this size inside a decor cell.
static func _place(rng: RandomNumberGenerator, corner: Vector2, size: Vector2) -> Vector2:
	return (corner + Vector2(rng.randf(), rng.randf()) * (Vector2(DECOR_CELL, DECOR_CELL) - size)).round()


## Spent shells anywhere, and the odd can or wrapper.
func _draw_litter(ci: Node2D, rng: RandomNumberGenerator, corner: Vector2) -> void:
	for i in rng.randi_range(0, 2):
		var from := _place(rng, corner, Vector2(6, 6))
		var dir: Vector2 = [Vector2(4, 1), Vector2(3, 3), Vector2(1, 4), Vector2(4, -2)][rng.randi_range(0, 3)]
		ci.draw_line(from + Vector2(0, 2), from + Vector2(0, 2) + dir, Color("8a6f3c"), 2.0)
	if rng.randf() < 0.2:
		var tex := _tex("can" if rng.randf() < 0.6 else "litter")
		ci.draw_texture(tex, _place(rng, corner, tex.get_size()))


## One walk across this tile: the matching part of the paved strip (tiles line up with its period).
func _draw_path(ci: Node2D, rect: Rect2, lane: int) -> void:
	var top := Park.PATH_Y + lane * PATH_GAP - Park.WALK_HEIGHT / 2.0
	var part := rect.intersection(Rect2(rect.position.x, top, rect.size.x, Park.WALK_HEIGHT))
	if part.has_area():
		var from := Vector2(fposmod(part.position.x, Park.WALK_PERIOD), part.position.y - top)
		ci.draw_texture_rect_region(_tex("park/walk"), part, Rect2(from, part.size))


## True if a point is in (or within `margin` of) one of the furnished areas.
static func _in_area(p: Vector2, margin: float) -> bool:
	for area in Park.AREAS:
		var at: Vector2 = area["at"]
		var size: Vector2 = area["size"]
		var block := ((p - at) / Park.BLOCK).round()
		var off := (p - at - block * Park.BLOCK).abs()
		if off.x < size.x / 2.0 + margin and off.y < size.y / 2.0 + margin and _area_here(area, int(block.x), int(block.y)):
			return true
	return false


## Whether a furnished area appears in repeat block (bx, by) at all.
static func _area_here(area: Dictionary, bx: int, by: int) -> bool:
	var every: Vector2i = AREA_EVERY.get(area["name"], Vector2i.ONE)
	return posmod(bx, every.x) == 0 and posmod(by, every.y) == 0


## Whether any camp stands on this rectangle (the park keeps its landmarks and props out of camps).
func _camp_on(r: Rect2) -> bool:
	var camps = get_parent().get("camps")
	if camps == null:
		return false
	for c in camps.camps:
		if c.outer_rect().intersects(r):
			return true
	return false


## A standing thing with its feet at `feet`.
func _prop(file: String, feet: Vector2, frames := 1) -> Sprite2D:
	var s := Sprite2D.new()
	var tex := _tex("park/" + (file + "_00" if frames > 1 else file))
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height())
	s.position = feet
	if frames > 1:
		s.set_meta("anim", [file, frames])
	if Solids.FOOT.has(file):
		s.set_meta("solid", Solids.footprint(file, feet, tex.get_width()))
		solids_stale = true
	prop_layer.add_child(s)
	return s


func _refill_solids() -> void:
	solids_stale = false
	solids.clear()
	for p in prop_layer.get_children():
		if p.has_meta("solid") and not p.is_queued_for_deletion():
			solids.add(p.get_meta("solid"))


## This tile's lamps beside the walk and its trees, bushes and rocks. The lamps' light goes on the tile.
func _scatter(tile: Node2D, rect: Rect2) -> Array:
	var out := []
	for lane in _lanes(rect):
		for i in range(floori(rect.position.x / LAMP_GAP) - 1, ceili(rect.end.x / LAMP_GAP) + 1):
			var x := i * LAMP_GAP + 140.0
			var side := -1.0 if posmod(i, 2) == 0 else 1.0
			var foot := Vector2(x, _path_y(lane, x) + side * (Park.PATH_HALF + 22.0)).round()
			if not rect.has_point(foot) or _in_area(foot, 30.0) or _camp_on(Rect2(foot, Vector2.ZERO).grow(40.0)):
				continue
			var glow := Sprite2D.new()
			glow.texture = _tex("glow")
			glow.position = foot
			glow.z_index = 1
			tile.add_child(glow)
			out.append(_prop("lamp", foot))
	for cx in range(roundi(rect.position.x / TREE_CELL), roundi(rect.end.x / TREE_CELL)):
		for cy in range(roundi(rect.position.y / TREE_CELL), roundi(rect.end.y / TREE_CELL)):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(Vector3i(cx, cy, 7))
			var feet := (Vector2(cx, cy) * TREE_CELL + Vector2(rng.randf(), rng.randf()) * TREE_CELL).round()
			if rng.randf() > 0.34 or feet.length() < 300.0 or _in_area(feet, 70.0) or _path_distance(feet) < Park.PATH_HALF + 80.0 or _camp_on(Rect2(feet, Vector2.ZERO).grow(60.0)):
				continue
			out.append(_prop(SCATTER[rng.randi_range(0, SCATTER.size() - 1)], feet))
	# manhole covers: well apart, on the middle of the walk
	for lane in _lanes(rect):
		for i in range(floori(rect.position.x / MANHOLE_GAP) - 1, ceili(rect.end.x / MANHOLE_GAP) + 1):
			var x := i * MANHOLE_GAP + 430.0 + float(absi(hash(Vector2i(i, lane))) % 200 - 100)
			var at := Vector2(x, _path_y(lane, x)).round()
			if not rect.has_point(at) or _in_area(at, 30.0) or _camp_on(Rect2(at, Vector2.ZERO).grow(30.0)):
				continue
			var lid := Sprite2D.new()
			lid.texture = _tex("manhole")
			lid.position = at
			lid.z_index = 1  # over the next tile's ground, so a cover on a border stays whole
			tile.add_child(lid)
	return out


## Creates the furnished areas coming into view and frees the ones left behind.
func _update_areas() -> void:
	var half := _view_half() + Vector2(260, 260)
	var wanted := {}
	for i in Park.AREAS.size():
		var area: Dictionary = Park.AREAS[i]
		var at: Vector2 = area["at"]
		var reach: Vector2 = half + area["size"] / 2.0
		var lo := ((target.position - reach - at) / Park.BLOCK).ceil()
		var hi := ((target.position + reach - at) / Park.BLOCK).floor()
		for bx in range(int(lo.x), int(hi.x) + 1):
			for by in range(int(lo.y), int(hi.y) + 1):
				var size: Vector2 = area["size"]
				var on := Rect2(at + Vector2(bx, by) * Park.BLOCK - size / 2.0, size)
				if _area_here(area, bx, by) and not _camp_on(on):
					wanted[Vector3i(i, bx, by)] = true
	for key in wanted:
		if areas.has(key):
			continue
		var area: Dictionary = Park.AREAS[key.x]
		var shift := Vector2(key.y, key.z) * Park.BLOCK
		var floor_sprite := Sprite2D.new()
		floor_sprite.texture = _tex("park/floor_" + area["name"])
		floor_sprite.position = area["at"] + shift
		floor_layer.add_child(floor_sprite)
		var props := []
		for p in area["props"]:
			props.append(_prop(p[0], p[1] + shift, p[2]))
		areas[key] = {"floor": floor_sprite, "props": props}
	for key in areas.keys():
		if not wanted.has(key):
			areas[key]["floor"].queue_free()
			for p in areas[key]["props"]:
				p.queue_free()
				solids_stale = true
			areas.erase(key)


## Moving things (swings, seesaw), and anything the hero is standing behind turns see-through over her.
func _update_props() -> void:
	var feet := target.position + Vector2(0, 18)
	for p: Sprite2D in prop_layer.get_children():
		if p.has_meta("anim"):
			var anim: Array = p.get_meta("anim")
			p.texture = _tex("park/%s_%02d" % [anim[0], int(t * int(anim[1]) / SWAY_PERIOD[anim[0]]) % int(anim[1])])
		var size := p.texture.get_size()
		var behind: bool = feet.y < p.position.y and Rect2(p.position + p.offset, size).grow(-4.0).has_point(target.position)
		p.z_index = 8 if behind else 0
		p.self_modulate.a = 0.45 if behind else 1.0


## One tile: the patches, grid lines and decor whose cells start inside it (so each is drawn
## by exactly one tile; patches may spill over the edge, which is fine on a translucent layer).
func _draw_chunk(ci: Node2D, rect: Rect2) -> void:
	var ground: Color = stage.get("ground", Color("17211d"))
	for cx in range(ceili(rect.position.x / PATCH_CELL), ceili(rect.end.x / PATCH_CELL)):
		for cy in range(ceili(rect.position.y / PATCH_CELL), ceili(rect.end.y / PATCH_CELL)):
			_draw_patch(ci, cx, cy, ground)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var line_col: Color = stage.get("grid", Color(1, 1, 1, 0.035))
	line_col.a *= 0.45  # faint: the patches and decor carry the sense of motion
	var x := rect.position.x
	while x < rect.end.x:
		ci.draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), line_col, 1.0)
		x += GRID
	var y := rect.position.y
	while y < rect.end.y:
		ci.draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), line_col, 1.0)
		y += GRID

	var decor: String = stage.get("decor", "meadow")
	for cx in range(roundi(rect.position.x / DECOR_CELL), roundi(rect.end.x / DECOR_CELL)):
		for cy in range(roundi(rect.position.y / DECOR_CELL), roundi(rect.end.y / DECOR_CELL)):
			var h := absi(hash(Vector2i(cx, cy)))
			var kind := h % 7
			var p := Vector2(cx * DECOR_CELL + (h >> 4) % 128, cy * DECOR_CELL + (h >> 12) % 128)
			match decor:
				"ember":
					if kind <= 2:
						_draw_ember_decor(ci, kind, p, h)
				"frost":
					if kind <= 2:
						_draw_frost_decor(ci, kind, p, h)
				_:
					if kind <= 4:
						_draw_meadow_decor(ci, kind, p, h)


## The moving bits, around the hero's current view: ice glints, ember vents and snowfall.
func _draw_live() -> void:
	if target == null:
		return
	var half := get_viewport_rect().size * 0.5 + Vector2(64, 64)
	var tl := target.position - half
	var br := target.position + half
	var decor: String = stage.get("decor", "meadow")
	for cx in range(floori(tl.x / DECOR_CELL), ceili(br.x / DECOR_CELL)):
		for cy in range(floori(tl.y / DECOR_CELL), ceili(br.y / DECOR_CELL)):
			var h := absi(hash(Vector2i(cx, cy)))
			if h % 7 != 2:
				continue
			var p := Vector2(cx * DECOR_CELL + (h >> 4) % 128, cy * DECOR_CELL + (h >> 12) % 128)
			if decor == "frost":  # a crystal cluster glinting now and then
				var glint := maxf(0.0, sin(t * 1.5 + float(h % 100)))
				live_layer.draw_circle(p + Vector2(0, -7), 1.5 + 1.5 * glint, Color(1, 1, 1, 0.3 + 0.6 * glint))
			elif decor == "ember":  # an ember vent, gently pulsing
				var pulse := 0.5 + 0.5 * sin(t * 2.0 + float(h % 100))
				live_layer.draw_circle(p, 7.0, Color(1.0, 0.4, 0.1, 0.12 + 0.12 * pulse))
				live_layer.draw_circle(p, 2.5, Color(1.0, 0.75, 0.3, 0.6 + 0.4 * pulse))
	if decor == "frost":
		_draw_snowfall(tl, br)


## A large soft patch of lighter or darker ground, so the floor isn't one flat color.
func _draw_patch(ci: Node2D, cx: int, cy: int, ground: Color) -> void:
	var h := absi(hash(Vector2i(cx * 31, cy * 17)))
	var p := Vector2(cx * PATCH_CELL + (h >> 3) % int(PATCH_CELL), cy * PATCH_CELL + (h >> 11) % int(PATCH_CELL))
	var light := h % 3 == 0
	var col := ground.lightened(0.12) if light else ground.darkened(0.35)
	col.h = ground.h  # keep the ground's own hue, so patches never look like grey fog
	var w := 90.0 + float((h >> 7) % 90)
	ci.draw_set_transform(p, float(h % 314) / 100.0, Vector2(1.0, 0.55))
	ci.draw_circle(Vector2.ZERO, w, Color(col, 0.09))
	ci.draw_circle(Vector2(w * 0.3, 0), w * 0.7, Color(col, 0.08))
	ci.draw_circle(Vector2(-w * 0.25, w * 0.15), w * 0.5, Color(col, 0.07))


## Moonlit Meadow ground: outlined grass tufts, flowers, stones and mushrooms, in the same
## outlined, two-tone style as the characters. Decor stays dim and earthy so it never competes
## with XP gems and crystals: no glow, and no bright blue, green, red or pink.
func _draw_meadow_decor(ci: Node2D, kind: int, p: Vector2, h: int) -> void:
	var ol := Color("0f1712")
	match kind:
		0, 3:  # grass tuft: three or four blades, dark rim, two greens
			var n := 3 + h % 2
			for pass_i in 2:
				for k in n:
					var x := (k - (n - 1) / 2.0) * 4.0
					var tip := p + Vector2(x * 1.6, -9.0 - float((h >> (k * 3)) % 6))
					if pass_i == 0:
						ci.draw_line(p + Vector2(x, 0), tip, ol, 4.0, true)
					else:
						ci.draw_line(p + Vector2(x, 0), tip, Color("3f7a4a") if k % 2 == 0 else Color("2f5e3c"), 2.0, true)
		1:  # stone: rim, body, light top
			var r := 4.0 + (h >> 20) % 4
			ci.draw_set_transform(p, 0.0, Vector2(1.3, 0.85))
			ci.draw_circle(Vector2.ZERO, r + 1.5, ol)
			ci.draw_circle(Vector2.ZERO, r, Color("3a4440"))
			ci.draw_circle(Vector2(-r * 0.2, -r * 0.3), r * 0.6, Color("4d5a55"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		2:  # flower: five muted petals
			var petal: Color = [Color("6a5a80"), Color("7a6a58")][h % 2]
			for k in 5:
				var pp := p + Vector2.from_angle(TAU * k / 5.0 + float(h % 10)) * 2.8
				ci.draw_circle(pp, 2.8, ol)
			for k in 5:
				var pp := p + Vector2.from_angle(TAU * k / 5.0 + float(h % 10)) * 2.8
				ci.draw_circle(pp, 1.9, petal)
			ci.draw_circle(p, 1.4, Color("a89a6a"))
		4:  # a little brown mushroom
			ci.draw_rect(Rect2(p + Vector2(-2.5, -5), Vector2(5, 6)), ol)
			ci.draw_rect(Rect2(p + Vector2(-1.5, -5), Vector2(3, 5)), Color("8a8272"))
			ci.draw_set_transform(p + Vector2(0, -6), 0.0, Vector2(1.0, 0.65))
			ci.draw_circle(Vector2.ZERO, 6.5, ol)
			ci.draw_circle(Vector2.ZERO, 5.0, Color("6a4a3a"))
			ci.draw_circle(Vector2(-1.5, -1.5), 2.0, Color("82604c"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Frostveil ground: snow drifts, cracked ice sheets and ice crystals (they glint on the live layer).
func _draw_frost_decor(ci: Node2D, kind: int, p: Vector2, h: int) -> void:
	match kind:
		0:  # snow drift: soft white mound with a shadowed lower edge
			var w := 16.0 + (h >> 20) % 14
			ci.draw_set_transform(p, 0.0, Vector2(1.0, 0.45))
			ci.draw_circle(Vector2(0, 3), w, Color(0.55, 0.7, 0.85, 0.10))
			ci.draw_circle(Vector2.ZERO, w, Color(0.88, 0.95, 1.0, 0.16))
			ci.draw_circle(Vector2(-w * 0.3, -w * 0.25), w * 0.55, Color(1, 1, 1, 0.12))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		1:  # cracked ice sheet
			var a := float(h % 628) / 100.0
			ci.draw_circle(p, 13.0, Color(0.55, 0.8, 1.0, 0.08))
			for k in 3:
				var d := Vector2.from_angle(a + TAU * k / 3.0)
				ci.draw_line(p, p + d * (9.0 + k * 3.0), Color(0.75, 0.92, 1.0, 0.35), 1.2)
		2:  # ice crystal cluster
			for k in 3:
				var cp := p + Vector2((k - 1) * 5.0, 0)
				var ht := 9.0 if k == 1 else 6.0
				ci.draw_colored_polygon(PackedVector2Array([cp + Vector2(-2.5, 0), cp + Vector2(0, -ht), cp + Vector2(2.5, 0)]), Color(0.6, 0.85, 1.0, 0.55))


## Gentle snowfall drifting across the view (screen-space flakes wrapped around the camera).
func _draw_snowfall(tl: Vector2, br: Vector2) -> void:
	var size := br - tl
	for i in 90:
		var hx := absi(hash(i * 7919))
		var sp := 30.0 + float(hx % 40)
		var px := fposmod(float(hx % 4096) + t * 14.0 + sin(t * 0.8 + i) * 18.0, size.x)
		var py := fposmod(float((hx >> 12) % 4096) + t * sp, size.y)
		var r := 1.0 + float((hx >> 8) % 3) * 0.6
		live_layer.draw_circle(tl + Vector2(px, py), r, Color(1, 1, 1, 0.35 + 0.1 * float(hx % 4)))


## Emberfall ground: glowing cracks and dark rocks (the ember vents pulse on the live layer).
func _draw_ember_decor(ci: Node2D, kind: int, p: Vector2, h: int) -> void:
	match kind:
		0:  # crack with a molten glow
			var a := float(h % 628) / 100.0
			var d := Vector2.from_angle(a)
			var s := d.orthogonal()
			var pts := PackedVector2Array([p - d * 22.0, p - d * 8.0 + s * 4.0, p + d * 4.0 - s * 3.0, p + d * 18.0 + s * 2.0])
			ci.draw_polyline(pts, Color(1.0, 0.35, 0.1, 0.25), 5.0)
			ci.draw_polyline(pts, Color("ff7a2e"), 1.5)
		1:  # basalt rock
			var r := 5.0 + (h >> 20) % 5
			ci.draw_circle(p, r, Color("2b2220"))
			ci.draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.4, Color("3a2e2a"))
