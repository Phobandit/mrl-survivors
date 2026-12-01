extends RefCounted
## Camp layouts built from a template per size, with a random rotation (90 degree steps, so
## every wall and building stays an axis-aligned rectangle for the obstacle grid), a random
## mirror, random entrances and random buildings.
##
## Template key (one character per CAMP_TILE square):
##   #  palisade            e  possible entrance (a run of e's is one 2-tile gate)
##   T  tent  H  hut  W  watchtower  c  crates   (fixed slots: may swap to another kind)
##   ?  random building or nothing               F  campfire   B  banner pole
##   :  the Stronghold's fenced yard (posts only, not solid)    .  open ground
## Walls run along the middle of the edge squares, so the camp's footprint is half a square
## wider than its palisade on every side.

const TILE := 84.0   # GameData.CAMP_TILE
const WALL := 28.0   # GameData.CAMP_WALL
const GATE := 120.0  # a gate's opening (the walls beside it reach into its 2 squares)
const CLUTTER := {"small": [1, 3], "medium": [3, 6], "large": [5, 9]}  # extra crates / tents / huts on open squares

const TEMPLATES := {
	"small": [
		"####ee####",
		"#........#",
		"#.?....c.#",
		"e...FB...e",
		"e........e",
		"#.c....?.#",
		"#........#",
		"####ee####",
	],
	"medium": [
		"######ee######",
		"#............#",
		"#.T.....?..H.#",
		"#............#",
		"e..c.........e",
		"e.....F.B....e",
		"#.?.......c..#",
		"#............#",
		"#.W...?....T.#",
		"#............#",
		"#............#",
		"######ee######",
	],
	"large": [
		"#########ee#########",
		"#.W..............W.#",
		"#....?..T....H.....#",
		"#..c...........?...#",
		"#..................#",
		"e..H...........T...e",
		"e......:::::::.....e",
		"#..?...:F...B:..?..#",
		"#......:.....:.....#",
		"#..c...:::::::..c..#",
		"#..................#",
		"#..T...?.....?..H..#",
		"#.W..............W.#",
		"#..................#",
		"#.......c..........#",
		"#########ee#########",
	],
}
const KINDS := {"T": "tent", "H": "hut", "W": "tower", "c": "crates"}
const SWAP_KINDS := ["tent", "hut", "crates", "tent"]
const SIZES := {"tent": Vector2(78, 62), "hut": Vector2(90, 74), "tower": Vector2(66, 66), "crates": Vector2(58, 48)}


## A fresh layout for size_id with between entrances[0] and entrances[1] gates. All positions
## are relative to the camp's center:
##   half (footprint half size), outer / inner (footprint, and the area inside the palisade),
##   walls [{rect, horizontal}], gates [{center, normal, inside, outside}],
##   buildings [{kind, rect, flip}], fire, banner, posts (yard), floor (open squares' centers).
static func build(size_id: String, entrances: Array) -> Dictionary:
	var rows: Array = []
	for r in TEMPLATES[size_id]:
		var chars: Array = []
		for i in r.length():
			chars.append(r[i])
		rows.append(chars)
	for i in randi() % 4:
		rows = _rotate(rows)
	if randf() < 0.5:
		for r in rows:
			r.reverse()
	var h := rows.size()
	var w: int = rows[0].size()
	var half := Vector2(w, h) * TILE * 0.5
	var center_of := func(x: int, y: int) -> Vector2: return Vector2(x + 0.5, y + 0.5) * TILE - half

	# Gates: each run of e's is one candidate; open a random few, close the rest.
	var groups: Array = []
	var seen := {}
	for y in h:
		for x in w:
			if rows[y][x] != "e" or seen.has(Vector2i(x, y)):
				continue
			var g: Array = []
			var stack: Array = [Vector2i(x, y)]
			seen[Vector2i(x, y)] = true
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				g.append(c)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = c + d
					if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and rows[n.y][n.x] == "e" and not seen.has(n):
						seen[n] = true
						stack.append(n)
			groups.append(g)
	groups.shuffle()
	var open_n := clampi(randi_range(int(entrances[0]), int(entrances[1])), 1, groups.size())
	var gates: Array = []
	for gi in groups.size():
		var g: Array = groups[gi]
		if gi >= open_n:
			for c in g:
				rows[c.y][c.x] = "#"
			continue
		var mid := Vector2.ZERO
		for c in g:
			mid += center_of.call(c.x, c.y)
		mid /= g.size()
		var first: Vector2i = g[0]
		var normal := Vector2.ZERO
		if first.y == 0:
			normal = Vector2.UP
		elif first.y == h - 1:
			normal = Vector2.DOWN
		elif first.x == 0:
			normal = Vector2.LEFT
		else:
			normal = Vector2.RIGHT
		gates.append({"center": mid, "normal": normal, "width": GATE,
			"outside": mid + normal * TILE * 1.6, "inside": mid - normal * TILE * 1.6})

	# Palisade: runs of # along the top and bottom rows, then the left and right columns. A run
	# that meets a gate reaches into it, so every gate is GATE wide.
	var ext := (2.0 * TILE - GATE) * 0.5
	var walls: Array = []
	for y in [0, h - 1]:
		var ly: float = -half.y + TILE * 0.5 if y == 0 else half.y - TILE * 0.5
		var x := 0
		while x < w:
			if rows[y][x] != "#":
				x += 1
				continue
			var a := x
			while x < w and rows[y][x] == "#":
				x += 1
			var b := x - 1
			var x0: float = -half.x + a * TILE if a > 0 else -half.x + TILE * 0.5 - WALL * 0.5
			var x1: float = -half.x + (b + 1) * TILE if b < w - 1 else half.x - TILE * 0.5 + WALL * 0.5
			if a > 0 and rows[y][a - 1] == "e":
				x0 -= ext
			if b < w - 1 and rows[y][b + 1] == "e":
				x1 += ext
			walls.append({"rect": Rect2(x0, ly - WALL * 0.5, x1 - x0, WALL), "horizontal": true})
	for x in [0, w - 1]:
		var lx: float = -half.x + TILE * 0.5 if x == 0 else half.x - TILE * 0.5
		var y := 1
		while y < h - 1:
			if rows[y][x] != "#":
				y += 1
				continue
			var a := y
			while y < h - 1 and rows[y][x] == "#":
				y += 1
			var b := y - 1
			var y0: float = -half.y + a * TILE if a > 1 else -half.y + TILE * 0.5
			var y1: float = -half.y + (b + 1) * TILE if b < h - 2 else half.y - TILE * 0.5
			if a > 1 and rows[a - 1][x] == "e":
				y0 -= ext
			if b < h - 2 and rows[b + 1][x] == "e":
				y1 += ext
			walls.append({"rect": Rect2(lx - WALL * 0.5, y0, WALL, y1 - y0), "horizontal": false})

	# Buildings, the fire, the banner and the yard.
	var buildings: Array = []
	var fire := Vector2.ZERO
	var banner := Vector2.ZERO
	var posts: Array = []
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var ch: String = rows[y][x]
			var p: Vector2 = center_of.call(x, y)
			match ch:
				"F":
					fire = p
				"B":
					banner = p
				":":
					posts.append(p)
				"?":
					if randf() < 0.55:
						buildings.append(_building(SWAP_KINDS.pick_random(), p))
				_:
					if KINDS.has(ch):
						var kind: String = KINDS[ch]
						if kind != "tower" and randf() < 0.25:
							kind = SWAP_KINDS.pick_random()
						buildings.append(_building(kind, p))
	# Clutter: stacks of crates on some open squares, clear of the walls, the fire and the
	# trodden paths from each gate to the fire (so every way in stays open).
	var spots: Array = []
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			if rows[y][x] != ".":
				continue
			var p: Vector2 = center_of.call(x, y)
			if p.distance_to(fire) < TILE * 1.3 or p.distance_to(banner) < TILE:
				continue
			var on_path := false
			for g in gates:
				var n: Vector2 = g["normal"]
				var start: Vector2 = g["center"]
				var bend: Vector2 = start - n * start.dot(n)
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, start, bend)) < TILE * 0.75 \
						or p.distance_to(Geometry2D.get_closest_point_to_segment(p, bend, fire)) < TILE * 0.75:
					on_path = true
					break
			if not on_path:
				spots.append(p)
	spots.shuffle()
	var room: Array = CLUTTER[size_id]
	for i in mini(randi_range(int(room[0]), int(room[1])), spots.size()):
		var kind: String = ["crates", "crates", "crates", "tent", "hut"].pick_random()
		buildings.append(_building(kind, spots[i] + Vector2(randf_range(-10, 10), randf_range(-10, 10))))
	# More fence posts in the yard: one between each two neighbouring corner posts.
	var more: Array = []
	for i in posts.size():
		for j in range(i + 1, posts.size()):
			if posts[i].distance_to(posts[j]) < TILE * 1.05:
				more.append((posts[i] + posts[j]) * 0.5)
	posts.append_array(more)
	var floor_pts: Array = []
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var ch: String = rows[y][x]
			if ch != "." and ch != ":":
				continue
			var p: Vector2 = center_of.call(x, y)
			if p.distance_to(fire) < 60.0 or p.distance_to(banner) < 50.0:
				continue
			var clear := true
			for b in buildings:
				if b["rect"].grow(26.0).has_point(p):
					clear = false
					break
			if clear:
				floor_pts.append(p)
	var edge := TILE * 0.5 + WALL * 0.5
	return {
		"size": size_id, "half": half, "outer": Rect2(-half, half * 2.0),
		"inner": Rect2(-half + Vector2(edge, edge), (half - Vector2(edge, edge)) * 2.0),
		"walls": walls, "gates": gates, "buildings": buildings,
		"fire": fire, "banner": banner, "posts": posts, "floor": floor_pts,
	}


static func _building(kind: String, p: Vector2) -> Dictionary:
	var s: Vector2 = SIZES[kind]
	return {"kind": kind, "rect": Rect2(p - s * 0.5, s), "flip": randf() < 0.5, "seed": randi() % 1000}


## The character grid turned 90 degrees clockwise.
static func _rotate(rows: Array) -> Array:
	var h := rows.size()
	var w: int = rows[0].size()
	var out: Array = []
	for x in w:
		var r: Array = []
		for y in range(h - 1, -1, -1):
			r.append(rows[y][x])
		out.append(r)
	return out
