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

var target: Node2D
var stage: Dictionary = {}  # GameData.STAGES entry: ground / grid colors and decor style
var t := 0.0
var chunks := {}  # Vector2i -> Node2D tile
var live_layer: Node2D


func _ready() -> void:
	z_index = -10
	live_layer = Node2D.new()
	live_layer.z_index = 1  # above every tile (they are added later, so tree order won't do)
	live_layer.z_as_relative = true
	live_layer.draw.connect(_draw_live)
	add_child(live_layer)


func _process(delta: float) -> void:
	t += delta
	if target == null:
		return
	queue_redraw()  # the ground fill: one rectangle
	_update_chunks()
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
			tile.draw.connect(_draw_chunk.bind(tile, rect))
			add_child(tile)
			chunks[key] = tile
	for key in chunks.keys():
		if key.x < lo.x - 1 or key.x > hi.x + 1 or key.y < lo.y - 1 or key.y > hi.y + 1:
			chunks[key].queue_free()
			chunks.erase(key)


func _draw() -> void:
	if target == null:
		return
	var half := _view_half() + Vector2(160, 160)
	draw_rect(Rect2(target.position - half, half * 2.0), stage.get("ground", Color("17211d")))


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
