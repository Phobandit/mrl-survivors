extends RefCounted
## Test Lab: statuses, the overshield and the dodge, drawn the anime way: hard shapes, heavy ink,
## one hue plus white, held frames. Looks only.

const INK := Color("12061c")
const WHITE := Color("fffaf0")


## A filled shape with an ink line round it.
static func shape(ci: CanvasItem, pts: PackedVector2Array, fill: Color, line := 2.0) -> void:
	if line > 0.0:
		var closed = pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, Color(INK, fill.a), line * 2.0)
	ci.draw_colored_polygon(pts, fill)


## A four-point glint with a white heart.
static func star(ci: CanvasItem, at: Vector2, size: float, color: Color) -> void:
	for layer in [[1.0, color, 1.2], [0.45, WHITE, 0.0]]:
		var s: float = size * layer[0]
		var w = s * 0.28
		shape(ci, PackedVector2Array([at + Vector2(0, -s * 1.3), at + Vector2(w, -w), at + Vector2(s, 0), at + Vector2(w, w),
			at + Vector2(0, s * 1.3), at + Vector2(-w, w), at + Vector2(-s, 0), at + Vector2(-w, -w)]), layer[1], layer[2])


## A blade-like crystal from `base` pointing along `dir`.
static func shard(ci: CanvasItem, base: Vector2, dir: Vector2, length: float, width: float, color: Color) -> void:
	var side = dir.orthogonal() * width
	shape(ci, PackedVector2Array([base - side, base + dir * length, base + side, base - dir * width]), color, 1.4)
	ci.draw_line(base - side * 0.35, base + dir * length * 0.75, Color(WHITE, color.a), 1.2)


static func flame(ci: CanvasItem, base: Vector2, height: float, width: float, sway: float, color: Color) -> void:
	for layer in [[1.0, color, 1.4], [0.68, color.lerp(WHITE, 0.45), 0.0], [0.36, WHITE, 0.0]]:
		var k: float = layer[0]
		var h = height * k
		var w = width * k
		shape(ci, PackedVector2Array([base + Vector2(-w, 0), base + Vector2(-w * 0.9, -h * 0.4), base + Vector2(-w * 0.25 + sway * 0.5, -h * 0.55),
			base + Vector2(sway, -h), base + Vector2(w * 0.3 + sway * 0.3, -h * 0.5), base + Vector2(w * 0.95, -h * 0.36), base + Vector2(w, 0), base + Vector2(0, w * 0.5)]), layer[1], layer[2])


static func enemy(e, r: float) -> void:
	var ice: Color = GameData.CHILL_COLOR
	var beat = floorf(e.fx_t * 10.0)
	if e.frozen_t > 0.0:  # a burst of ice round the feet and shoulders
		e.draw_circle(Vector2.ZERO, r * 1.05, Color(ice, 0.25))
		for i in 7:
			var a = PI * (-0.1 + 1.2 * i / 6.0)
			var dir = Vector2(cos(a), sin(a) * 0.5 - 0.75).normalized()
			shard(e, Vector2(cos(a) * r * 0.85, r * 0.55 + sin(a) * r * 0.35), dir, r * (0.7 + 0.35 * float(i % 3)), r * 0.2, Color(ice, 0.95))
	elif e.chill > 0.0:  # the meter: ice teeth growing round the ring
		var k = clampf(e.chill / e.freeze_need(), 0.0, 1.0)
		var n = int(ceilf(k * 10.0))
		for i in n:
			var dir = Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0)
			shard(e, dir * r * 1.06, dir, r * 0.28 + 2.0, r * 0.1 + 0.8, Color(ice, 0.9))
	if e.dots.has("burn"):
		for i in 3:
			var h = r * (0.75 + 0.4 * sin(beat * 2.3 + i * 2.1)) + 4.0
			flame(e, Vector2((i - 1) * r * 0.62, r * 0.92), h, r * 0.24 + 1.5, sin(beat * 1.7 + i) * r * 0.18, GameData.DOT_COLORS["burn"])
	if e.dots.has("poison"):  # bubbles boiling off it
		var green: Color = GameData.DOT_COLORS["poison"]
		for i in 3:
			var ph = fmod(e.fx_t * 0.9 + i * 0.37, 1.0)
			var at = Vector2((i - 1) * r * 0.65 + sin(ph * 7.0 + i) * 2.0, r * 0.5 - ph * r * 1.5)
			var s = r * 0.1 + 1.5 + ph * 1.5
			e.draw_circle(at, s + 1.4, Color(INK, 1.0 - ph * 0.5))
			e.draw_circle(at, s, Color(green, 1.0 - ph * 0.5))
			e.draw_circle(at - Vector2(s, s) * 0.35, s * 0.3, Color(WHITE, 1.0 - ph * 0.5))
	if e.shock_t > 0.0:  # two jagged bolts that jump each beat
		for i in 2:
			var a = fmod(beat * 2.4 + i * PI + 0.7 * i, TAU)
			var dir = Vector2.from_angle(a)
			var side = dir.orthogonal()
			var pts = PackedVector2Array([dir * r * 0.35, dir * r * 0.75 + side * r * 0.3, dir * r * 0.8 - side * r * 0.12, dir * r * 1.4])
			e.draw_polyline(pts, INK, 4.5)
			e.draw_polyline(pts, Color("ffe14a"), 2.6)
			e.draw_polyline(pts, WHITE, 1.0)
	elif e.dots.has("bleed"):  # slash marks and flying drops
		var red: Color = GameData.DOT_COLORS["bleed"]
		shard(e, Vector2(-r * 0.45, -r * 0.3), Vector2(0.75, 0.66).normalized(), r * 1.1, r * 0.09 + 0.6, red)
		for i in 3:
			var ph = fmod(e.fx_t * 1.6 + i * 0.33, 1.0)
			var at = Vector2((i - 1) * r * 0.6, -r * 0.2 + ph * ph * r * 1.4)
			var s = maxf(1.8, r * 0.13)
			shape(e, PackedVector2Array([at + Vector2(0, -s * 2.0), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0)]), Color(red, 1.0 - ph * 0.5), 1.0)
	var oy: float = -r - 8.0 - (r * 0.75 + 8.0 if e.elite or e.champion else 0.0)
	if e.stun_t > 0.0:  # stars going round the head
		for i in 3:
			var a = e.fx_t * 5.0 + TAU * i / 3.0
			star(e, Vector2(cos(a) * r * 0.75, oy + 2.0 + sin(a) * r * 0.25), maxf(3.5, r * 0.26), Color("ffe066"))
	elif not e.dmg_taken.is_empty():  # vulnerable: a cracked target
		var s = maxf(4.5, r * 0.32)
		shape(e, PackedVector2Array([Vector2(0, oy - s), Vector2(s, oy), Vector2(0, oy + s), Vector2(-s, oy)]), Color("c58cff"))
		e.draw_polyline(PackedVector2Array([Vector2(s * 0.15, oy - s * 0.8), Vector2(-s * 0.2, oy - s * 0.1), Vector2(s * 0.2, oy + s * 0.15), Vector2(-s * 0.1, oy + s * 0.8)]), INK, 1.6)
	elif e.weaken_t > 0.0:  # weakened: a fat down arrow
		var s = maxf(4.5, r * 0.32)
		shape(e, PackedVector2Array([Vector2(-s * 0.4, oy - s), Vector2(s * 0.4, oy - s), Vector2(s * 0.4, oy), Vector2(s, oy),
			Vector2(0, oy + s), Vector2(-s, oy), Vector2(-s * 0.4, oy)]), Color("b9c46a"))


## The overshield: a faceted barrier round the whole hero, with a glint running round it.
static func overshield(p, body: Vector2) -> void:
	var c: Vector2 = body + Vector2(0, p.radius + 2.0 - 31.0)
	var blue = Color("7fb8ff")
	var pts = PackedVector2Array()
	for i in 9:
		var a = TAU * i / 8.0 - PI * 0.5
		pts.append(c + Vector2(cos(a) * 34.0, sin(a) * 40.0))
	p.draw_colored_polygon(pts.slice(0, 8), Color(blue, 0.10))
	p.draw_polyline(pts, Color(INK, 0.85), 4.5)
	p.draw_polyline(pts, Color(blue, 0.95), 2.0)
	var t = fmod(Time.get_ticks_msec() / 140.0, 8.0)
	var i = int(t)
	p.draw_line(pts[i].lerp(pts[i + 1], fmod(t, 1.0) * 0.5), pts[i].lerp(pts[i + 1], minf(1.0, fmod(t, 1.0) * 0.5 + 0.5)), WHITE, 3.0)
	for k in [0, 2, 4, 6]:
		star(p, pts[k], 3.5, blue)


## Chilled: ice teeth round the feet.
static func chilled(p, _body: Vector2) -> void:
	var ice: Color = GameData.CHILL_COLOR
	var fade = clampf(p.chill_t / 0.4, 0.0, 1.0)
	var feet = Vector2(0, p.radius * 0.9)
	for i in 9:
		var a = TAU * i / 9.0 + 0.2
		var at = feet + Vector2(cos(a) * (p.radius + 8.0), sin(a) * (p.radius + 8.0) * 0.42)
		shard(p, at, Vector2(cos(a) * 0.5, -1.0).normalized(), 7.0 + 4.0 * float(i % 2), 2.6, Color(ice, fade))


## While dashing: speed lines streaming back from the hero.
static func speed_lines(p) -> void:
	if p.ghosts.is_empty():
		return
	var back: Vector2 = -p.dodge_dir
	var side = back.orthogonal()
	var fade = clampf(1.0 - float(p.ghosts[-1][1]) / 0.2, 0.0, 1.0)
	var flick = int(Time.get_ticks_msec() / 40)
	for i in 6:
		var off = (i - 2.5) * 10.0 + float((flick * 7 + i * 13) % 7) - 3.0
		var from: Vector2 = Vector2(0, -24.0) + side * off + back * (14.0 + float((i * 11) % 13))
		var length = 30.0 + float((flick * 5 + i * 17) % 34)
		shard(p, from, back, length * fade, 1.8, Color(Color("ff4fb0") if i % 2 == 0 else Color("63e6ff"), fade))


## An afterimage: the hero's current frame as a flat colour, left behind and gone in a quarter second.
static func ghost(p) -> void:
	var art: Sprite2D = p.art_sprite
	if art == null or art.texture == null or p.get_parent() == null:
		return
	var g = Sprite2D.new()
	for key in ["texture", "hframes", "vframes", "frame", "flip_h", "centered", "texture_filter"]:
		g.set(key, art.get(key))
	g.position = p.position + art.position * p.scale
	g.scale = art.scale * p.scale
	var shader = Shader.new()
	shader.code = "shader_type canvas_item;\nuniform vec4 flat_color : source_color;\nvarying float fade;\nvoid vertex() { fade = COLOR.a; }\nvoid fragment() { COLOR = vec4(flat_color.rgb, texture(TEXTURE, UV).a * fade); }"
	var mat = ShaderMaterial.new()
	mat.shader = shader
	p.dodge_ghosts += 1
	mat.set_shader_parameter("flat_color", Color("ff3fa8") if p.dodge_ghosts % 2 == 0 else Color("52dcff"))
	g.material = mat
	g.modulate.a = 0.7
	g.z_index = p.z_index
	p.get_parent().add_child(g)
	p.get_parent().move_child(g, p.get_index())
	var tw = g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.25)
	tw.tween_callback(g.queue_free)
