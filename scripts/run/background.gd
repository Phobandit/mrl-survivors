extends Node2D
## Endless ground: a faint grid plus deterministic scattered decorations around the camera.

const GRID := 64.0
const DECOR_CELL := 128.0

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
	draw_rect(Rect2(tl, half * 2.0), stage.get("ground", Color("17211d")))

	var line_col: Color = stage.get("grid", Color(1, 1, 1, 0.035))
	var x := floorf(tl.x / GRID) * GRID
	while x < br.x:
		draw_line(Vector2(x, tl.y), Vector2(x, br.y), line_col, 1.0)
		x += GRID
	var y := floorf(tl.y / GRID) * GRID
	while y < br.y:
		draw_line(Vector2(tl.x, y), Vector2(br.x, y), line_col, 1.0)
		y += GRID

	var ember: bool = stage.get("decor", "meadow") == "ember"
	for cx in range(floori(tl.x / DECOR_CELL), ceili(br.x / DECOR_CELL)):
		for cy in range(floori(tl.y / DECOR_CELL), ceili(br.y / DECOR_CELL)):
			var h := absi(hash(Vector2i(cx, cy)))
			var kind := h % 7
			if kind > 2:
				continue
			var p := Vector2(cx * DECOR_CELL + (h >> 4) % 128, cy * DECOR_CELL + (h >> 12) % 128)
			if ember:
				_draw_ember_decor(kind, p, h)
				continue
			match kind:
				0:  # grass tuft
					var g := Color("2c4a35")
					draw_line(p, p + Vector2(-4, -9), g, 2.0)
					draw_line(p, p + Vector2(0, -12), g, 2.0)
					draw_line(p, p + Vector2(4, -9), g, 2.0)
				1:  # pebble
					draw_circle(p, 4.0 + (h >> 20) % 4, Color("2a3330"))
				2:  # flower
					draw_circle(p, 3.0, Color("4a3a5c"))
					draw_circle(p, 1.2, Color("8a7aa8"))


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
