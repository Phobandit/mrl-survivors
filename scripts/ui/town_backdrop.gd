extends Control
## Haven's backdrop, drawn in code: night sky, moon, hills, the palisade wall, the ground,
## a path and the campfire in the middle of town. Positions scale with the screen size;
## TownScreen reads HORIZON / BACK_ROW / FRONT_ROW to stand the buildings on the ground.

const HORIZON := 0.47    # where the far hills meet the town (share of the height)
const BACK_ROW := 0.62   # ground line of the back row of buildings
const FRONT_ROW := 0.75  # ground line of the front row
const FIRE := Vector2(0.5, 0.875)

var stars: Array = []
var flies: Array = []
var t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 140:
		stars.append([Vector2(randf(), randf() * HORIZON * 0.95), randf_range(0.5, 1.8), randf() * TAU, randf_range(0.6, 2.0)])
	for i in 14:
		flies.append([Vector2(randf(), randf_range(0.66, 0.95)), randf() * TAU, randf_range(0.3, 0.7)])


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Sky: deep blue fading to a dusky violet at the horizon
	var bands := 24
	for i in bands:
		var k := float(i) / bands
		draw_rect(Rect2(0, h * HORIZON * k, w, h * HORIZON / bands + 1.0), Color("0a0d1c").lerp(Color("2b1f3d"), k * k))
	for s in stars:
		var a := 0.3 + 0.7 * (0.5 + 0.5 * sin(t * s[3] + s[2]))
		draw_circle(s[0] * Vector2(w, h), s[1], Color(0.82, 0.86, 1.0, a * 0.75))
	# Moon with a soft halo
	var moon := Vector2(w * 0.83, h * 0.13)
	draw_circle(moon, 70.0, Color(0.85, 0.88, 1.0, 0.05))
	draw_circle(moon, 46.0, Color(0.85, 0.88, 1.0, 0.07))
	draw_circle(moon, 28.0, Color("e9e6d8"))
	draw_circle(moon + Vector2(-8, -6), 6.0, Color("d4d0c0"))
	draw_circle(moon + Vector2(9, 7), 4.0, Color("d4d0c0"))
	# Two layers of rolling hills
	_hills(h * (HORIZON - 0.07), 46.0, 0.0045, 1.3, Color("1d1a2e"))
	_hills(h * (HORIZON - 0.02), 30.0, 0.0075, 4.1, Color("17202a"))
	# Ground, darker toward the bottom
	var g0 := h * HORIZON
	var gb := 12
	for i in gb:
		var k := float(i) / gb
		draw_rect(Rect2(0, g0 + (h - g0) * k, w, (h - g0) / gb + 1.0), Color("1f2a26").lerp(Color("121813"), k))
	# Palisade wall along the back of town
	var wy := h * (BACK_ROW - 0.085)
	var stake := 14.0
	var n := int(w / stake) + 1
	for i in n:
		var x := i * stake
		var sh := 34.0 + sin(i * 1.7) * 3.0
		draw_rect(Rect2(x, wy - sh, stake - 2.0, sh + 6.0), Color("2e2622"))
		draw_colored_polygon(PackedVector2Array([Vector2(x, wy - sh), Vector2(x + stake - 2.0, wy - sh), Vector2(x + (stake - 2.0) / 2.0, wy - sh - 8.0)]), Color("2e2622"))
	draw_rect(Rect2(0, wy - 22.0, w, 4.0), Color("3a302a"))
	# Dirt path from the bottom edge up through the middle of town
	var fire := FIRE * Vector2(w, h)
	draw_colored_polygon(PackedVector2Array([
		Vector2(w * 0.40, h), Vector2(w * 0.60, h), Vector2(w * 0.545, fire.y), Vector2(w * 0.52, h * BACK_ROW + 6.0),
		Vector2(w * 0.48, h * BACK_ROW + 6.0), Vector2(w * 0.455, fire.y)]), Color("2e2a22"))
	# A ring of light around the campfire
	var flick := 0.9 + 0.1 * sin(t * 7.0) + 0.05 * sin(t * 13.0)
	draw_set_transform(fire, 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 260.0 * flick, Color(1.0, 0.55, 0.2, 0.05))
	draw_circle(Vector2.ZERO, 150.0 * flick, Color(1.0, 0.6, 0.25, 0.08))
	draw_circle(Vector2.ZERO, 60.0, Color(0.1, 0.08, 0.07, 0.8))
	draw_set_transform(Vector2.ZERO)
	# Stones and logs
	for i in 9:
		var a := TAU * i / 9.0
		draw_circle(fire + Vector2(cos(a) * 30.0, sin(a) * 10.0 + 2.0), 6.0, Color("4a4650"))
	draw_line(fire + Vector2(-22, 4), fire + Vector2(20, -6), Color("4a3326"), 7.0)
	draw_line(fire + Vector2(-20, -6), fire + Vector2(22, 4), Color("5a3d2c"), 7.0)
	# Flames
	for i in 3:
		var fx := (i - 1) * 9.0
		var fh := (34.0 - absi(i - 1) * 10.0) * (0.85 + 0.15 * sin(t * 9.0 + i * 2.0))
		var sway := sin(t * 5.0 + i) * 3.0
		draw_colored_polygon(PackedVector2Array([fire + Vector2(fx - 9, -2), fire + Vector2(fx + 9, -2), fire + Vector2(fx + sway, -fh)]), Color(1.0, 0.45, 0.15, 0.9))
		draw_colored_polygon(PackedVector2Array([fire + Vector2(fx - 4, -2), fire + Vector2(fx + 4, -2), fire + Vector2(fx + sway * 0.6, -fh * 0.6)]), Color(1.0, 0.85, 0.4))
	for i in 5:  # embers
		var k := fposmod(t * 0.6 + i * 0.21, 1.0)
		draw_circle(fire + Vector2(sin(i * 3.1 + t) * 10.0, -20.0 - k * 70.0), 1.6, Color(1.0, 0.7, 0.3, 1.0 - k))
	# Fireflies
	for f in flies:
		var p: Vector2 = f[0] * Vector2(w, h) + Vector2(sin(t * f[2] + f[1]) * 30.0, cos(t * f[2] * 1.3 + f[1]) * 12.0)
		var a := 0.5 + 0.5 * sin(t * 2.0 + f[1] * 3.0)
		draw_circle(p, 5.0, Color(0.8, 1.0, 0.5, 0.08 * a))
		draw_circle(p, 1.6, Color(0.85, 1.0, 0.6, 0.8 * a))


func _hills(base_y: float, amp: float, freq: float, phase: float, col: Color) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(0, size.y * HORIZON + 2.0))
	var step := 16.0
	var x := 0.0
	while x <= size.x + step:
		pts.append(Vector2(x, base_y - amp * (0.6 + 0.4 * sin(x * freq + phase) * cos(x * freq * 0.37 + phase * 2.0))))
		x += step
	pts.append(Vector2(size.x + step, size.y * HORIZON + 2.0))
	draw_colored_polygon(pts, col)
