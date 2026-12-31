extends "res://scripts/run/camps/obstacles.gd"
## What stands in the park blocks walking (TODO 125): the foot of each prop drawn right now
## (background.gd refills this as props come and go). Movement only: shots fly over. Chasers go
## round a prop by its corners (around()), so they don't press against its far side.

const CampScript = preload("res://scripts/run/camps/camp.gd")
const LOOK := 96.0  # how far ahead a chaser looks for something in the way

# Footprint per prop: [share of the sprite's width, depth up from the feet in px]. Anything not
# listed (manholes and floor art are never props) doesn't block.
const FOOT := {
	"bench": [0.9, 22.0], "bicycle": [0.8, 16.0], "bigfountain": [0.92, 90.0], "bin": [0.8, 20.0],
	"bush_a": [0.7, 18.0], "bush_b": [0.7, 16.0], "dumpster": [0.92, 40.0], "fence": [1.0, 14.0],
	"flowerbed": [0.9, 26.0], "fountain": [0.8, 22.0], "gazebo": [0.85, 70.0], "hotdog": [0.7, 34.0],
	"icecream": [0.8, 34.0], "lamp": [0.4, 10.0], "phonebooth": [0.9, 30.0], "restroom": [0.95, 80.0],
	"rocks": [0.8, 24.0], "seesaw": [0.85, 14.0], "sign": [0.6, 12.0], "slide": [0.8, 28.0],
	"statue": [0.8, 28.0], "stump": [0.8, 22.0], "swing": [0.85, 16.0], "table": [0.85, 34.0],
	"tree_a": [0.22, 22.0], "tree_b": [0.22, 22.0], "tree_c": [0.22, 22.0], "vending": [0.95, 28.0],
	"vending_b": [0.95, 28.0], "wreck": [0.9, 44.0],
}


func clear() -> void:
	rects.clear()
	cells.clear()


static func footprint(prop: String, feet: Vector2, width: float) -> Rect2:
	var f: Array = FOOT[prop]
	var w: float = width * float(f[0])
	return Rect2(feet.x - w / 2.0, feet.y - float(f[1]), w, float(f[1]))


## Where a circle of radius rad at `from`, heading for `to`, should walk: `to` when the way just
## ahead is clear, else the corner of the thing in the way that makes the trip shortest.
func around(from: Vector2, to: Vector2, rad: float) -> Vector2:
	var dist := from.distance_to(to)
	if dist < 1.0:
		return to
	var ahead := from.move_toward(to, LOOK)
	var hit := -1
	var near := INF
	for at in [from, ahead]:
		for i in cells.get(Vector2i(floori(at.x / CELL), floori(at.y / CELL)), []):
			var r: Rect2 = rects[i]
			var d := from.distance_squared_to(r.get_center())
			if d < near and CampScript._segment_hits(from, ahead, r.grow(rad * 0.7)):
				near = d
				hit = i
	if hit < 0:
		return to
	# The shortest way over the corners of the thing in the way and whatever stands close beside it
	# (props a chaser can't pass between are walked round as one).
	var group := _group(hit, rad)
	var bodies: Array = group.map(func(r): return r.grow(rad * 0.7))
	var corners: Array = []
	for r: Rect2 in group:
		var g := r.grow(rad + 2.0)
		for c in [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]:
			if not blocked(c, rad * 0.9):
				corners.append(c)
	var rest: Array = []  # what is left to walk from each corner
	var open: Array = []
	for i in corners.size():
		rest.append(corners[i].distance_to(to) if _clear(corners[i], to, bodies) else INF)
		open.append(i)
	while not open.is_empty():  # (Dijkstra from the target outwards)
		var near_i: int = open[0]
		for i in open:
			if rest[i] < rest[near_i]:
				near_i = i
		open.erase(near_i)
		if rest[near_i] == INF:
			break
		for i in open:
			var via: float = corners[i].distance_to(corners[near_i]) + rest[near_i]
			if via < rest[i] and _clear(corners[i], corners[near_i], bodies):
				rest[i] = via
	var best := to
	var cost := INF
	for i in corners.size():
		var c: Vector2 = corners[i]
		if from.distance_to(c) < 4.0 or not _clear(from, c, bodies):
			continue
		var k: float = from.distance_to(c) + rest[i]
		if k < cost:
			cost = k
			best = c
	return best


static func _clear(a: Vector2, b: Vector2, bodies: Array) -> bool:
	for r in bodies:
		if CampScript._segment_hits(a, b, r):
			return false
	return true


## The rect in the way plus those standing so close to it (or to one of those) that a chaser of
## radius rad can't pass between.
func _group(i: int, rad: float) -> Array:
	var group: Array = [rects[i]]
	var middle: Vector2 = (rects[i] as Rect2).get_center()
	var list: Array = cells.get(Vector2i(floori(middle.x / CELL), floori(middle.y / CELL)), [])
	for turn in 2:
		for j in list:
			var r: Rect2 = rects[j]
			if not r in group and group.any(func(o): return o.grow(rad * 2.0).intersects(r)):
				group.append(r)
	return group
