extends RefCounted
## Test Lab camps (GAME_MODES "camp_sections", TODO 141 / 142): right-angle shapes that aren't
## plain rectangles, the larger ones split into sections by inner fences with a gate that opens
## when the section's guards are dead. Returns the same dictionary as camp_layout.gd, plus
## "cells" (open squares, for paving), "sections" (open squares' centres per section),
## "section_of" (Vector2i -> section), "inner_gates" [{level, center, horizontal, into, rect}].
##
## Template key (one character per CAMP_TILE square), top row = deepest:
##   (space) outside            #  fence                    e  possible entrance (2 squares)
##   1 / 2   inner gate to section 1 / 2 (2 squares)        T H W c ? F B .  as camp_layout.gd
## Camps with sections only turn 0 or 180 degrees, so their inner gates stay level.

const Layout = preload("res://scripts/run/camps/camp_layout.gd")

const TEMPLATES := {
	"small": [
		[
			"##ee##    ",
			"#....#    ",
			"#.c..#    ",
			"#....#####",
			"e....F.B.#",
			"e........e",
			"#.?....c.e",
			"#........#",
			"####ee####",
		],
		[
			"   ####   ",
			"####..####",
			"#........#",
			"e...FB...e",
			"e........e",
			"#.c....?.#",
			"###....###",
			"  #....#  ",
			"  ##ee##  ",
		],
		[
			"  ##ee##  ",
			" ##....## ",
			"##......##",
			"e...FB...e",
			"e........e",
			"##.c..?.##",
			" ##....## ",
			"  ##ee##  ",
		],
	],
	"medium": [
		[
			"   ########   ",
			"   #......#   ",
			"   #..FB..#   ",
			"   #......#   ",
			"   #......#   ",
			"######11######",
			"#............#",
			"#.T........H.#",
			"e..c......?..e",
			"e............e",
			"#..?.....c...#",
			"#............#",
			"######ee######",
		],
		[
			"########      ",
			"#......#      ",
			"#.FB...#      ",
			"#......#      ",
			"#......#      ",
			"###11#########",
			"#............#",
			"#.T.......H..#",
			"e............e",
			"e..c....?....e",
			"#............#",
			"#####ee#######",
		],
	],
	"large": [
		[
			"    ##########    ",
			"    #.W....W.#    ",
			"    #........#    ",
			"    #...FB...#    ",
			"    #........#    ",
			"    #........#    ",
			"  ######22######  ",
			"  #............#  ",
			"  #.T...c...H..#  ",
			"  #............#  ",
			"  #..?......?..#  ",
			"  #............#  ",
			"########11########",
			"#................#",
			"#.T..........T...#",
			"e................e",
			"e..c....?.....c..e",
			"#................#",
			"#.W............W.#",
			"########ee########",
		],
		[
			"########          ",
			"#.W....#          ",
			"#..FB..#          ",
			"#......#          ",
			"#......#          ",
			"###22#########    ",
			"#............#    ",
			"#..T....H....#    ",
			"#..........c.#    ",
			"#....?.......#    ",
			"########11########",
			"#................#",
			"#.T..........?...#",
			"e................e",
			"e....c........T..e",
			"#................#",
			"#.W............W.#",
			"########ee########",
		],
	],
}


## The widest footprint radius a size can have (for keeping camps apart).
static func radius(size_id: String) -> float:
	var best := 0.0
	for rows in TEMPLATES[size_id]:
		best = maxf(best, (Vector2(rows[0].length(), rows.size()) * Layout.TILE * 0.5).length())
	return best


static func build(size_id: String, entrances: Array, pick: int = -1) -> Dictionary:
	var list: Array = TEMPLATES[size_id]
	var rows: Array = []
	for r: String in list[pick if pick >= 0 else randi() % list.size()]:
		var chars: Array = []
		for i in r.length():
			chars.append(r[i])
		rows.append(chars)
	if size_id == "small":
		for i in randi() % 4:
			rows = Layout._rotate(rows)
	elif randf() < 0.5:  # half a turn
		rows.reverse()
		for r in rows:
			r.reverse()
	if randf() < 0.5:
		for r in rows:
			r.reverse()
	var h := rows.size()
	var w: int = rows[0].size()
	var half := Vector2(w, h) * Layout.TILE * 0.5
	var center_of := func(x: int, y: int) -> Vector2: return Vector2(x + 0.5, y + 0.5) * Layout.TILE - half
	var at := func(c: Vector2i) -> String:
		return rows[c.y][c.x] if c.x >= 0 and c.y >= 0 and c.x < w and c.y < h else " "

	# Entrances: each pair of e's is one candidate; open a random few, fence the rest.
	var pairs := _pairs(rows, "e")
	pairs.shuffle()
	var open_n := clampi(randi_range(int(entrances[0]), int(entrances[1])), 1, pairs.size())
	var gates: Array = []
	for i in pairs.size():
		var pair: Array = pairs[i]
		if i >= open_n:
			for c: Vector2i in pair:
				rows[c.y][c.x] = "#"
			continue
		var a: Vector2i = pair[0]
		var normal := Vector2.ZERO
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if at.call(a + d) == " ":
				normal = Vector2(d)
		var mid: Vector2 = (center_of.call(a.x, a.y) + center_of.call(pair[1].x, pair[1].y)) * 0.5
		gates.append({"center": mid, "normal": normal, "width": Layout.GATE,
			"outside": mid + normal * Layout.TILE * 1.6, "inside": mid - normal * Layout.TILE * 1.6})

	# Fence runs: along rows, then along columns, joining the centres of neighbouring '#' squares
	# and reaching into the gates beside them so every opening is GATE wide.
	var walls: Array = []
	var reach := Layout.TILE - Layout.GATE * 0.5  # from a gate-side square's centre towards the gap
	var is_gate := func(c: Vector2i) -> bool: return at.call(c) in ["e", "1", "2"]
	for flat in [true, false]:
		var step := Vector2i.RIGHT if flat else Vector2i.DOWN
		for y in h:
			for x in w:
				var a := Vector2i(x, y)
				if at.call(a) != "#" or at.call(a - step) == "#":
					continue
				var b := a
				while at.call(b + step) == "#":
					b += step
				var lo: bool = is_gate.call(a - step)
				var hi: bool = is_gate.call(b + step)
				if a == b and not lo and not hi:
					continue  # part of a run the other way
				var from: Vector2 = center_of.call(a.x, a.y) - Vector2(step) * (Layout.TILE * 0.5 + reach if lo else Layout.WALL * 0.5)
				var to: Vector2 = center_of.call(b.x, b.y) + Vector2(step) * (Layout.TILE * 0.5 + reach if hi else Layout.WALL * 0.5)
				var side := Vector2(0, Layout.WALL * 0.5) if flat else Vector2(Layout.WALL * 0.5, 0)
				walls.append({"rect": Rect2(from - side, to - from + side * 2.0), "horizontal": flat})

	# Inner gates.
	var inner_gates: Array = []
	for level in [1, 2]:
		for pair: Array in _pairs(rows, str(level)):
			var a: Vector2i = pair[0]
			var flat: bool = pair[1].y == a.y
			var mid: Vector2 = (center_of.call(a.x, a.y) + center_of.call(pair[1].x, pair[1].y)) * 0.5
			var size := Vector2(Layout.GATE, Layout.WALL) if flat else Vector2(Layout.WALL, Layout.GATE)
			inner_gates.append({"level": level, "center": mid, "horizontal": flat, "into": Vector2.UP, "rect": Rect2(mid - size * 0.5, size)})

	# Sections: flood from the entrances, then on through each inner gate.
	var section_of := {}
	var seeds: Array = []
	for i in open_n:
		seeds.append_array(pairs[i])
	for level in 3:
		var stack: Array = seeds.duplicate()
		var next: Array = []
		for c in stack:
			section_of[c] = level
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var n: Vector2i = c + d
				var ch: String = at.call(n)
				if ch in [" ", "#"] or section_of.has(n):
					continue
				if ch == str(level + 1):
					next.append(n)
					continue
				section_of[n] = level
				stack.append(n)
		if next.is_empty():
			break
		seeds = next
	for g in inner_gates:  # the gate opens into the deeper side
		var probe: Vector2 = g["center"] + (Vector2.UP if g["horizontal"] else Vector2.LEFT) * Layout.TILE
		var cell := Vector2i(floori((probe.x + half.x) / Layout.TILE), floori((probe.y + half.y) / Layout.TILE))
		var dir := Vector2.UP if g["horizontal"] else Vector2.LEFT
		g["into"] = dir if int(section_of.get(cell, 0)) >= int(g["level"]) else -dir

	var buildings: Array = []
	var fire := Vector2.ZERO
	var banner := Vector2.ZERO
	var cells: Array = []
	var open := {}
	var spots: Array = []
	var gate_points: Array = []
	for g in gates + inner_gates:
		gate_points.append(g["center"])
	for y in h:
		for x in w:
			var ch: String = rows[y][x]
			if ch in [" ", "#"]:
				continue
			var p: Vector2 = center_of.call(x, y)
			cells.append(p)
			open[Vector2i(x, y)] = true
			match ch:
				"F":
					fire = p
				"B":
					banner = p
				"?":
					if randf() < 0.55:
						buildings.append(Layout._building(Layout.SWAP_KINDS.pick_random(), p))
				".":
					if gate_points.all(func(g): return p.distance_to(g) > Layout.TILE * 1.7):
						spots.append(p)
				_:
					if Layout.KINDS.has(ch):
						buildings.append(Layout._building(Layout.KINDS[ch], p))
	# Clutter on open squares against a fence, well clear of every gate and the fire.
	spots = spots.filter(func(p): return p.distance_to(fire) > Layout.TILE * 1.6 and p.distance_to(banner) > Layout.TILE)
	spots.shuffle()
	var room: Array = Layout.CLUTTER[size_id]
	var placed := 0
	for p: Vector2 in spots:
		if placed >= randi_range(int(room[0]), int(room[1])):
			break
		if buildings.all(func(b): return b["rect"].get_center().distance_to(p) > Layout.TILE * 1.5):
			buildings.append(Layout._building(["crates", "crates", "crates", "tent", "hut"].pick_random(), p))
			placed += 1

	var sections: Array = [[], [], []]
	var floor_pts: Array = []
	for c: Vector2i in section_of:
		if at.call(c) != ".":
			continue
		var p: Vector2 = center_of.call(c.x, c.y)
		if p.distance_to(fire) < 60.0 or p.distance_to(banner) < 50.0 or buildings.any(func(b): return b["rect"].grow(26.0).has_point(p)):
			continue
		sections[section_of[c]].append(p)
		floor_pts.append(p)
	var count := 1
	for g in inner_gates:
		count = maxi(count, int(g["level"]) + 1)
	sections.resize(count)

	return {
		"size": size_id, "half": half, "outer": Rect2(-half, half * 2.0),
		"inner": Rect2(-half, half * 2.0).grow(-(Layout.TILE * 0.5 + Layout.WALL * 0.5)),
		"walls": walls, "gates": gates, "buildings": buildings, "fire": fire, "banner": banner, "posts": [], "floor": floor_pts,
		"cells": cells, "open": open, "sections": sections, "section_of": section_of, "inner_gates": inner_gates,
		"grid": Vector2i(w, h), "solid": _solid_cells(rows),
	}


## Every "xx" pair of squares marked ch, as [Vector2i, Vector2i].
static func _pairs(rows: Array, ch: String) -> Array:
	var out: Array = []
	var seen := {}
	for y in rows.size():
		for x in rows[y].size():
			if rows[y][x] != ch or seen.has(Vector2i(x, y)):
				continue
			var other := Vector2i(x + 1, y) if x + 1 < rows[y].size() and rows[y][x + 1] == ch else Vector2i(x, y + 1)
			seen[Vector2i(x, y)] = true
			seen[other] = true
			out.append([Vector2i(x, y), other])
	return out


static func _solid_cells(rows: Array) -> Dictionary:
	var out := {}
	for y in rows.size():
		for x in rows[y].size():
			if rows[y][x] == "#":
				out[Vector2i(x, y)] = true
	return out
