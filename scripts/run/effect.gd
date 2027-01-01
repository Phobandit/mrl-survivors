extends Node2D
## Short-lived visual effect: expanding ring, lightning bolt, or floating text.

const CreatureArt = preload("res://scripts/run/creature_art.gd")
const AnimeFx = preload("res://scripts/run/anime_fx.gd")

const ANIME_FPS := 14.0
const MOVE_RED := Color("f0142f")

var world
var kind := "ring"   # "ring", "bolt", "arc", "text", "dmg"
var target := Vector2.ZERO  # "arc" / "beam": end point relative to position
var arc_angle := 2.0        # "slash": angular width (radius = reach)
var color := Color.WHITE
var radius := 50.0
var duration := 0.3
var text := ""
var font_size := 14
var t := 0.0
var points := PackedVector2Array()


func _ready() -> void:
	if kind == "bolt":
		var start := Vector2(randf_range(-40.0, 40.0), -340.0)
		for i in 9:
			var k := i / 8.0
			var p := start.lerp(Vector2.ZERO, k)
			if i > 0 and i < 8:
				p.x += randf_range(-18.0, 18.0)
			points.append(p)


func _exit_tree() -> void:
	if kind == "hit" and world:
		world.hit_marks -= 1


func _process(delta: float) -> void:
	t += delta
	if kind == "text" or kind == "dmg":
		position.y -= 45.0 * delta
	if t >= duration:
		if kind == "dmg" and world:
			world.dmg_numbers -= 1
		queue_free()
		return
	queue_redraw()


static var banners_shown := 0  # Test Lab: banners take the four looks in turn
var banner := -1


func _draw() -> void:
	var k := clampf(t / duration, 0.0, 1.0)
	var a := 1.0 - k
	if CreatureArt.skin_c and kind in ["ring", "boom", "beam", "arc", "bolt", "crack", "hit"]:
		_draw_anime(k)
		return
	if CreatureArt.skin_c and kind == "text" and _is_move_name():
		_draw_move_name(a)
		return
	match kind:
		"ring", "boom", "burst":
			var r := radius * (0.35 + 0.65 * k)
			draw_circle(Vector2.ZERO, r, Color(color, 0.08 * a))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(color, 0.8 * a), 1.5 + 3.5 * a, true)
		"arc":
			if points.is_empty():
				var side := target.orthogonal().normalized()
				for i in 7:
					var p := target * (i / 6.0)
					if i > 0 and i < 6:
						p += side * randf_range(-10.0, 10.0)
					points.append(p)
			draw_polyline(points, Color(color, a), 4.0)
			draw_polyline(points, Color(1, 1, 1, a), 1.5)
		"beam":  # radius = beam width
			draw_line(Vector2.ZERO, target, Color(color, 0.55 * a), radius * (1.0 + 0.4 * k))
			draw_line(Vector2.ZERO, target, Color(1, 1, 1, 0.9 * a), maxf(2.0, radius * 0.3))
		"slash":
			var reach := radius * (0.85 + 0.15 * k)
			draw_arc(Vector2.ZERO, reach * 0.72, -arc_angle / 2.0, arc_angle / 2.0, 32, Color(color, 0.55 * a), reach * 0.5)
			draw_arc(Vector2.ZERO, reach * 0.95, -arc_angle / 2.0, arc_angle / 2.0, 32, Color(1, 1, 1, 0.8 * a), 3.0)
		"bolt":
			draw_polyline(points, Color(color, a), 5.0)
			draw_polyline(points, Color(1, 1, 1, a), 2.0)
			draw_circle(Vector2.ZERO, radius * (0.6 + 0.4 * k), Color(color, 0.3 * a))
		"text", "dmg":
			var font := ThemeDB.fallback_font
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			draw_string_outline(font, Vector2(-w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, a))
			draw_string(font, Vector2(-w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, a))


## Test Lab: the same effects through anime_fx.gdshader.
func _draw_anime(k: float) -> void:
	var line := kind in ["beam", "arc", "bolt"]
	if material == null:
		if line:
			if kind == "arc" and points.is_empty():
				var side := target.orthogonal().normalized()
				for i in 7:
					var p := target * (i / 6.0)
					if i > 0 and i < 6:
						p += side * randf_range(-12.0, 12.0)
					points.append(p)
			var path := points if kind != "beam" else PackedVector2Array([Vector2.ZERO, target])
			var width := radius if kind == "beam" else (6.0 if kind == "arc" else 9.0)
			var mat := AnimeFx.material(AnimeFx.LINE, color, width)
			mat.set_shader_parameter("pts", path)
			mat.set_shader_parameter("count", path.size())
			mat.set_shader_parameter("jag", 1.0 if kind == "beam" else 0.0)
			material = mat
		else:
			var mode := AnimeFx.BOOM if kind == "boom" else (AnimeFx.SPARK if radius <= 16.0 else AnimeFx.RING)
			if kind == "crack" or kind == "hit":
				mode = AnimeFx.CRACK if kind == "crack" else AnimeFx.HIT
			material = AnimeFx.material(mode, color, radius)
	(material as ShaderMaterial).set_shader_parameter("t", floorf(t * ANIME_FPS) / ANIME_FPS / duration)  # held frames
	if line:
		var box := Rect2(Vector2.ZERO, Vector2.ZERO)
		if kind == "beam":
			box = box.expand(target)
		for p in points:
			box = box.expand(p)
		draw_rect(box.grow((radius if kind == "beam" else 9.0) * 2.4 + 16.0), Color.WHITE)
	else:
		var h := ceilf(radius * ({"boom": 2.8, "hit": 2.2}.get(kind, 1.5))) + 18.0
		draw_rect(Rect2(-h, -h, h * 2.0, h * 2.0), Color.WHITE)


## A named move, not a number or a notice.
func _is_move_name() -> bool:
	return font_size >= 14 and text.ends_with("!")


## Test Lab: a pop-up banner as big lettering with nothing behind it but its own flourish. Four looks, taken in
## turn: red letters slamming in, a gold starburst, a cyan dash in from the left, magenta letters dropping in.
func _draw_move_name(alpha: float) -> void:
	if banner < 0:
		banner = banners_shown % 4
		banners_shown += 1
	var font := ThemeDB.fallback_font
	var px := int(font_size * 3.0)
	var fade := clampf(alpha * 3.0, 0.0, 1.0)
	var word := text.to_upper()
	var w := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var face: Color = [MOVE_RED, Color("ffd23f"), Color("5ef0ff"), Color("ff4fc3")][banner]
	var rim: Color = [Color.WHITE, Color("7a2a00"), Color("083a5c"), Color.WHITE][banner]
	var lean := Transform2D.IDENTITY
	match banner:
		0:
			var jolt := maxf(0.0, 1.0 - t / 0.3) * 4.0
			lean = Transform2D(Vector2(1, -0.07), Vector2(-0.28, 1), Vector2(randf_range(-jolt, jolt), randf_range(-jolt, jolt)).round())
			draw_set_transform_matrix(lean)
			for i in 6:  # wedges torn off both ends
				var side := -1.0 if i % 2 == 0 else 1.0
				var y := -px * 0.7 + i * px * 0.14
				var reach := w / 2.0 + px * (0.8 + 0.9 * fmod(i * 0.618, 1.0)) * clampf(t / 0.1, 0.0, 1.0)
				draw_colored_polygon(PackedVector2Array([Vector2(side * (w / 2.0 + 6.0), y - 3.5), Vector2(side * maxf(w / 2.0 + 8.0, reach), y), Vector2(side * (w / 2.0 + 6.0), y + 3.5)]), Color(face, fade))
		1:
			var pop := 1.0 + 0.5 * sin(clampf(t / 0.16, 0.0, 1.0) * PI) - 0.5 * maxf(0.0, 1.0 - t / 0.08)
			lean = Transform2D(0.0, Vector2(pop, pop), 0.0, Vector2.ZERO)
			draw_set_transform_matrix(lean)
			var mid := Vector2(0, -px * 0.35)
			for i in 18:  # rays, slowly turning
				var dir := Vector2.from_angle(TAU * i / 18.0 + t * 0.7)
				var out := Vector2(dir.x * (w * 0.5 + px), dir.y * px * 1.25) * (1.0 if i % 2 == 0 else 0.72)
				var side := dir.orthogonal() * 4.0
				draw_colored_polygon(PackedVector2Array([mid + out * 0.55 + side, mid + out, mid + out * 0.55 - side]), Color(face if i % 2 == 0 else Color.WHITE, fade))
		2:
			var run := pow(maxf(0.0, 1.0 - t / 0.14), 2.0)
			lean = Transform2D(Vector2(1, 0), Vector2(-0.45, 1), Vector2(-run * 260.0, 0))
			draw_set_transform_matrix(lean)
			for i in 7:  # speed lines dragging behind it
				var y := -px * 0.78 + i * px * 0.15
				var start := -w / 2.0 - px * (0.7 + 1.6 * fmod(i * 0.618, 1.0)) - run * 160.0
				draw_line(Vector2(start, y), Vector2(-w / 2.0 - 8.0, y), Color(Color.WHITE if i % 3 == 0 else face, fade), 2.0 + 2.0 * (i % 2))
			draw_line(Vector2(-w / 2.0, px * 0.2), Vector2(w / 2.0 + px * 0.6, px * 0.2), Color(face, fade), 4.0)
		3:
			draw_set_transform_matrix(lean)
			for side in [-1.0, 1.0]:  # a four-point star at each end
				var mid := Vector2(side * (w / 2.0 + px * 0.55), -px * 0.4)
				var size := px * 0.42 * (0.75 + 0.25 * sin(t * 22.0 + side)) * clampf((t - 0.12) / 0.08, 0.0, 1.0)
				if size > 2.0:
					var pts := PackedVector2Array()
					for i in 8:
						pts.append(mid + Vector2.from_angle(TAU * i / 8.0) * (size if i % 2 == 0 else size * 0.24))
					draw_colored_polygon(pts, Color(Color("fff36b"), fade))
	var x := -w / 2.0
	for i in word.length():
		var ch := word[i]
		var advance := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var age := t - 0.03 - (i * 0.018 if banner != 2 else 0.0)
		if age > 0.0:
			var grow := 1.0
			var turn := 0.0
			var mid := Vector2(x + advance / 2.0, -px * 0.35)
			match banner:
				0:
					grow = 1.0 + 2.0 * maxf(0.0, 1.0 - age / 0.1)  # starts huge and lands
				3:
					var drop := maxf(0.0, 1.0 - age / 0.12)
					mid.y += (-4.0 if i % 2 == 0 else 4.0) - drop * drop * px * 1.4
					turn = (-0.13 if i % 2 == 0 else 0.13)
			draw_set_transform_matrix(lean * Transform2D(turn, Vector2(grow, grow), 0.0, mid))
			var at := Vector2(-advance / 2.0, px * 0.35)
			draw_string_outline(font, at + Vector2(4, 4), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 10, Color(0.04, 0, 0.05, 0.85 * fade))
			draw_string_outline(font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 12, Color(0.04, 0, 0.05, fade))
			draw_string_outline(font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, Color(rim, fade))
			draw_string_outline(font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, Color(face, fade))
			draw_string(font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(face, fade))
		x += advance
	draw_set_transform_matrix(Transform2D.IDENTITY)
