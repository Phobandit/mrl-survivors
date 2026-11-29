extends Node2D
## Endless ground: a faint grid plus deterministic scattered decorations around the camera.

const GRID := 64.0
const DECOR_CELL := 128.0
const PATCH_CELL := 300.0

var target: Node2D
var stage: Dictionary = {}  # GameData.STAGES entry: ground / grid colors and decor style
var t := 0.0


func _ready() -> void:
	z_index = -10


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	if target == null:
		return
	var center := target.position
	var half := get_viewport_rect().size * 0.5 + Vector2(160, 160)
	var tl := center - half
	var br := center + half
	var ground: Color = stage.get("ground", Color("17211d"))
	draw_rect(Rect2(tl, half * 2.0), ground)
	_draw_patches(tl, br, ground)

	var line_col: Color = stage.get("grid", Color(1, 1, 1, 0.035))
	line_col.a *= 0.45  # faint: the patches and decor now carry the sense of motion
	var x := floorf(tl.x / GRID) * GRID
	while x < br.x:
		draw_line(Vector2(x, tl.y), Vector2(x, br.y), line_col, 1.0)
		x += GRID
	var y := floorf(tl.y / GRID) * GRID
	while y < br.y:
		draw_line(Vector2(tl.x, y), Vector2(br.x, y), line_col, 1.0)
		y += GRID

	var decor: String = stage.get("decor", "meadow")
	var ember := decor == "ember"
	var frost := decor == "frost"
	for cx in range(floori(tl.x / DECOR_CELL), ceili(br.x / DECOR_CELL)):
		for cy in range(floori(tl.y / DECOR_CELL), ceili(br.y / DECOR_CELL)):
			var h := absi(hash(Vector2i(cx, cy)))
			var kind := h % 7
			var p := Vector2(cx * DECOR_CELL + (h >> 4) % 128, cy * DECOR_CELL + (h >> 12) % 128)
			if ember or frost:
				if kind > 2:
					continue
				if ember:
					_draw_ember_decor(kind, p, h)
				else:
					_draw_frost_decor(kind, p, h)
				continue
			if kind > 4:
				continue
			_draw_meadow_decor(kind, p, h)
	if frost:
		_draw_snowfall(tl, br)


## Large soft patches of lighter and darker ground, so the floor isn't one flat color.
func _draw_patches(tl: Vector2, br: Vector2, ground: Color) -> void:
	for cx in range(floori(tl.x / PATCH_CELL) - 1, ceili(br.x / PATCH_CELL) + 1):
		for cy in range(floori(tl.y / PATCH_CELL) - 1, ceili(br.y / PATCH_CELL) + 1):
			var h := absi(hash(Vector2i(cx * 31, cy * 17)))
			var p := Vector2(cx * PATCH_CELL + (h >> 3) % int(PATCH_CELL), cy * PATCH_CELL + (h >> 11) % int(PATCH_CELL))
			var light := h % 3 == 0
			var col := ground.lightened(0.12) if light else ground.darkened(0.35)
			col.h = ground.h  # keep the ground's own hue, so patches never look like grey fog
			var w := 90.0 + float((h >> 7) % 90)
			draw_set_transform(p, float(h % 314) / 100.0, Vector2(1.0, 0.55))
			draw_circle(Vector2.ZERO, w, Color(col, 0.09))
			draw_circle(Vector2(w * 0.3, 0), w * 0.7, Color(col, 0.08))
			draw_circle(Vector2(-w * 0.25, w * 0.15), w * 0.5, Color(col, 0.07))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Moonlit Meadow ground: outlined grass tufts, flowers, stones and mushrooms, in the same
## outlined, two-tone style as the characters.
func _draw_meadow_decor(kind: int, p: Vector2, h: int) -> void:
	var ol := Color("0f1712")
	match kind:
		0, 3:  # grass tuft: three or four blades, dark rim, two greens
			var n := 3 + h % 2
			for pass_i in 2:
				for k in n:
					var x := (k - (n - 1) / 2.0) * 4.0
					var tip := p + Vector2(x * 1.6, -9.0 - float((h >> (k * 3)) % 6))
					if pass_i == 0:
						draw_line(p + Vector2(x, 0), tip, ol, 4.0, true)
					else:
						draw_line(p + Vector2(x, 0), tip, Color("3f7a4a") if k % 2 == 0 else Color("2f5e3c"), 2.0, true)
		1:  # stone: rim, body, light top
			var r := 4.0 + (h >> 20) % 4
			draw_set_transform(p, 0.0, Vector2(1.3, 0.85))
			draw_circle(Vector2.ZERO, r + 1.5, ol)
			draw_circle(Vector2.ZERO, r, Color("3a4440"))
			draw_circle(Vector2(-r * 0.2, -r * 0.3), r * 0.6, Color("4d5a55"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		2:  # flower: five petals around a bright centre
			var petal: Color = [Color("b08ae0"), Color("e07aa8"), Color("e0c66a")][h % 3]
			for k in 5:
				var pp := p + Vector2.from_angle(TAU * k / 5.0 + float(h % 10)) * 3.2
				draw_circle(pp, 3.2, ol)
			for k in 5:
				var pp := p + Vector2.from_angle(TAU * k / 5.0 + float(h % 10)) * 3.2
				draw_circle(pp, 2.2, petal)
			draw_circle(p, 1.8, Color("fff1b0"))
		4:  # a little glowing mushroom
			var glow := 0.5 + 0.5 * sin(t * 1.3 + float(h % 50))
			draw_circle(p + Vector2(0, -5), 9.0, Color(0.5, 0.9, 1.0, 0.05 + 0.05 * glow))
			draw_rect(Rect2(p + Vector2(-2.5, -5), Vector2(5, 6)), ol)
			draw_rect(Rect2(p + Vector2(-1.5, -5), Vector2(3, 5)), Color("d8d0c0"))
			draw_set_transform(p + Vector2(0, -6), 0.0, Vector2(1.0, 0.65))
			draw_circle(Vector2.ZERO, 6.5, ol)
			draw_circle(Vector2.ZERO, 5.0, Color("4fa8c8"))
			draw_circle(Vector2(-1.5, -1.5), 2.0, Color("9fe0f0"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Frostveil ground: snow drifts, cracked ice sheets and glinting ice crystals.
func _draw_frost_decor(kind: int, p: Vector2, h: int) -> void:
	match kind:
		0:  # snow drift: soft white mound with a shadowed lower edge
			var w := 16.0 + (h >> 20) % 14
			draw_set_transform(p, 0.0, Vector2(1.0, 0.45))
			draw_circle(Vector2(0, 3), w, Color(0.55, 0.7, 0.85, 0.10))
			draw_circle(Vector2.ZERO, w, Color(0.88, 0.95, 1.0, 0.16))
			draw_circle(Vector2(-w * 0.3, -w * 0.25), w * 0.55, Color(1, 1, 1, 0.12))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		1:  # cracked ice sheet
			var a := float(h % 628) / 100.0
			draw_circle(p, 13.0, Color(0.55, 0.8, 1.0, 0.08))
			for k in 3:
				var d := Vector2.from_angle(a + TAU * k / 3.0)
				draw_line(p, p + d * (9.0 + k * 3.0), Color(0.75, 0.92, 1.0, 0.35), 1.2)
		2:  # ice crystal cluster, glinting now and then
			var glint := maxf(0.0, sin(t * 1.5 + float(h % 100)))
			for k in 3:
				var cp := p + Vector2((k - 1) * 5.0, 0)
				var ht := 9.0 if k == 1 else 6.0
				draw_colored_polygon(PackedVector2Array([cp + Vector2(-2.5, 0), cp + Vector2(0, -ht), cp + Vector2(2.5, 0)]), Color(0.6, 0.85, 1.0, 0.55))
			draw_circle(p + Vector2(0, -7), 1.5 + 1.5 * glint, Color(1, 1, 1, 0.3 + 0.6 * glint))


## Gentle snowfall drifting across the view (screen-space flakes wrapped around the camera).
func _draw_snowfall(tl: Vector2, br: Vector2) -> void:
	var size := br - tl
	for i in 90:
		var hx := absi(hash(i * 7919))
		var sp := 30.0 + float(hx % 40)
		var px := fposmod(float(hx % 4096) + t * 14.0 + sin(t * 0.8 + i) * 18.0, size.x)
		var py := fposmod(float((hx >> 12) % 4096) + t * sp, size.y)
		var r := 1.0 + float((hx >> 8) % 3) * 0.6
		draw_circle(tl + Vector2(px, py), r, Color(1, 1, 1, 0.35 + 0.1 * float(hx % 4)))


## Emberfall ground: glowing cracks, dark rocks and pulsing ember vents.
func _draw_ember_decor(kind: int, p: Vector2, h: int) -> void:
	match kind:
		0:  # crack with a molten glow
			var a := float(h % 628) / 100.0
			var d := Vector2.from_angle(a)
			var s := d.orthogonal()
			var pts := PackedVector2Array([p - d * 22.0, p - d * 8.0 + s * 4.0, p + d * 4.0 - s * 3.0, p + d * 18.0 + s * 2.0])
			draw_polyline(pts, Color(1.0, 0.35, 0.1, 0.25), 5.0)
			draw_polyline(pts, Color("ff7a2e"), 1.5)
		1:  # basalt rock
			var r := 5.0 + (h >> 20) % 5
			draw_circle(p, r, Color("2b2220"))
			draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.4, Color("3a2e2a"))
		2:  # ember vent, gently pulsing
			var pulse := 0.5 + 0.5 * sin(t * 2.0 + float(h % 100))
			draw_circle(p, 7.0, Color(1.0, 0.4, 0.1, 0.12 + 0.12 * pulse))
			draw_circle(p, 2.5, Color(1.0, 0.75, 0.3, 0.6 + 0.4 * pulse))
