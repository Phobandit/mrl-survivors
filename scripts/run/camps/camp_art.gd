extends RefCounted
## Test Lab: camps in the park are squatter camps, drawn from the pixel sprites built by
## tools/stage_art/camp_squatter.py instead of camp.gd's shapes. Looks only: walls, gates and
## footprints are the same.

const DIR := "res://assets/stages/meadow/camp/"
const PIECE := 42.0          # the fence sprites tile at this width
const FLAME_RISE := 36.0     # the fire burns out of the drum, not on the ground
static var _art := {}


static func tex(file: String) -> Texture2D:
	if not _art.has(file):
		_art[file] = load(DIR + file + ".png")
	return _art[file]


## A sprite standing with its bottom centre on `feet`.
static func stand(ci: CanvasItem, file: String, feet: Vector2, tint: Color, k := 1.0) -> void:
	var t := tex(file)
	var size := t.get_size() * k
	ci.draw_texture_rect(t, Rect2((feet - Vector2(size.x / 2.0, size.y)).round(), size), false, tint)


static func _shadow(ci: CanvasItem, feet: Vector2, width: float) -> void:
	ci.draw_set_transform(feet + Vector2(3, -3), 0.0, Vector2(1.0, 0.3))
	ci.draw_circle(Vector2.ZERO, width * 0.55, Color(0.02, 0.01, 0.05, 0.4))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draws one of camp.gd's items [depth, kind, data]; false leaves it to camp.gd (the banner).
static func item(ci: CanvasItem, it: Array, cleared: bool) -> bool:
	var tint := Color(0.66, 0.66, 0.72) if cleared else Color.WHITE  # a cleared camp turns ashen
	match it[1]:
		"wall":
			_wall(ci, it[2], tint)
		"gatepost":
			var feet: Vector2 = it[2] + Vector2(0, 12)
			_shadow(ci, feet, 16.0)
			stand(ci, "post", feet, tint)
		"fire":
			var feet: Vector2 = it[2] + Vector2(0, 14)
			_shadow(ci, feet, 46.0)
			stand(ci, "drum", feet, tint, 1.4)
		"tent", "hut", "tower", "crates":
			var r: Rect2 = it[2]["rect"]
			var feet := Vector2(r.get_center().x, r.end.y)
			var pick := absi(hash(Vector2i(r.position)))
			var file: String = {"tent": "tent_%d" % (pick % 3), "hut": "shack", "tower": "lookout", "crates": "junk_%d" % (pick % 3)}[it[1]]
			_shadow(ci, feet, r.size.x)
			stand(ci, file, feet, tint)
		_:
			return false
	return true


## camp.gd's axis-aligned walls, drawn as fence runs.
static func _wall(ci: CanvasItem, wall: Dictionary, tint: Color) -> void:
	var r: Rect2 = wall["rect"]
	if wall["horizontal"]:
		fence(ci, Vector2(r.position.x, r.end.y - 6.0), Vector2(r.end.x, r.end.y - 6.0), tint)
	else:
		var x := r.get_center().x
		fence(ci, Vector2(x, r.position.y), Vector2(x, r.end.y), tint)


# ---- fences and gates ---------------------------------------------------------------------------
# The pieces for any outline, outer wall or inner divider. `a` and `b` are points on the ground.
# Any angle works: runs up to STEEP from level are drawn as upright panels standing on the line;
# steeper ones are seen edge-on, as a narrow strip. Both ends get a post where they need one, so
# corners at any angle close up. Draw runs back to front (by their lower end) so overlaps sit right.

const STEEP := 68.0          # degrees from level


## A run of chain-link mixed with sheet metal from a to b.
static func fence(ci: CanvasItem, a: Vector2, b: Vector2, tint: Color = Color.WHITE) -> void:
	if a.x > b.x:
		var swap := a
		a = b
		b = swap
	var run := b - a
	if absf(rad_to_deg(atan2(run.y, run.x))) > STEEP:
		_edge_on(ci, a, b, tint)
		return
	var n := maxi(1, ceili(run.length() / PIECE - 0.05))
	var order := range(n) if run.y >= 0.0 else range(n - 1, -1, -1)  # far panels first
	ci.draw_line(a + Vector2(3, 5), b + Vector2(3, 5), Color(0, 0, 0, 0.25), 8.0)
	for i in order:
		var p := a + run * (float(i) / n)
		var q := a + run * (float(i + 1) / n)
		var file := _panel(p)
		_quad(ci, file, p, q, minf(p.distance_to(q) / PIECE, 1.0), tint)
		if file != "chainlink":  # the mesh sprite carries its own post
			stand(ci, "post", p + Vector2(0, 2), tint, 0.85)
	stand(ci, "post", b + Vector2(0, 2), tint, 0.85)


## A gateway from a to b: two posts, and two leaves. Shut, they meet in the middle under a padlock;
## open, they stand swung towards `into` (a direction, the side the gate opens to).
static func gate(ci: CanvasItem, a: Vector2, b: Vector2, shut: bool, into: Vector2, tint: Color = Color.WHITE) -> void:
	var half := a.distance_to(b) / 2.0
	var mid := (a + b) / 2.0
	for post in ([a, b] if a.y <= b.y else [b, a]):
		var end: Vector2 = mid if shut else post + into.normalized() * half * 0.9 + (post - mid).normalized() * half * 0.25
		var p: Vector2 = post
		if absf(rad_to_deg((end - p).angle())) > STEEP and absf(rad_to_deg((end - p).angle())) < 180.0 - STEEP:
			_edge_on(ci, p, end, tint)
		else:
			_quad(ci, "gate_leaf", p if p.x <= end.x else end, end if p.x <= end.x else p, 1.0, tint)
		stand(ci, "post", p + Vector2(0, 2), tint)
	if shut:
		stand(ci, "padlock", mid + Vector2(0, -14), tint, 1.4)


static func _panel(at: Vector2) -> String:
	var pick := absi(hash(Vector2i(at.round()))) % 9
	return "sheet_%d" % (pick % 3) if pick < 4 else "chainlink"


## An upright panel standing on the line p-q (p left of q), `part` of the sprite's width.
static func _quad(ci: CanvasItem, file: String, p: Vector2, q: Vector2, part: float, tint: Color) -> void:
	var t := tex(file)
	var up := Vector2(0, -t.get_size().y)
	ci.draw_polygon(PackedVector2Array([p, q, q + up, p + up]), PackedColorArray([tint, tint, tint, tint]),
			PackedVector2Array([Vector2(0, 1), Vector2(part, 1), Vector2(part, 0), Vector2(0, 0)]), t)


## A run going away from the viewer: stretches of mesh and sheet seen edge-on.
static func _edge_on(ci: CanvasItem, a: Vector2, b: Vector2, tint: Color) -> void:
	if a.y > b.y:
		var swap := a
		a = b
		b = swap
	var w := 8.5
	var from := a + Vector2(0, -30)
	var run := b - from
	var n := maxi(1, ceili(run.length() / PIECE))
	for i in n:
		var p := from + run * (float(i) / n)
		var q := from + run * (float(i + 1) / n)
		var t := tex("chain_side" if _panel(p) == "chainlink" else "sheet_side")
		var part := minf(p.distance_to(q) / PIECE, 1.0)
		ci.draw_polygon(PackedVector2Array([p - Vector2(w, 0), p + Vector2(w, 0), q + Vector2(w, 0), q - Vector2(w, 0)]),
				PackedColorArray([tint, tint, tint, tint]),
				PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, part), Vector2(0, part)]), t)
