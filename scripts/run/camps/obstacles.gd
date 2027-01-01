extends RefCounted
## Static solid rectangles (camp walls and buildings) for actors that aren't physics bodies.
## Each rectangle is registered, grown by MARGIN, in every CELL it touches, so one dictionary
## lookup at an actor's position finds everything it could overlap. resolve() pushes a circle
## out along the line to the closest point of each rectangle, which also makes actors slide
## along walls instead of sticking to them.

const CELL := 128.0
const MARGIN := 48.0  # the largest actor radius that is resolved correctly (the Warchief is 34)
const STEP := 8.0     # longest move per sub-step in move(), so a fast dodge can't tunnel a wall

var rects: Array = []   # Rect2, world space
var cells := {}         # Vector2i -> Array of rect indices


func add(r: Rect2) -> int:
	var i := rects.size()
	rects.append(r)
	var g := r.grow(MARGIN)
	for x in range(floori(g.position.x / CELL), floori(g.end.x / CELL) + 1):
		for y in range(floori(g.position.y / CELL), floori(g.end.y / CELL) + 1):
			var k := Vector2i(x, y)
			if cells.has(k):
				cells[k].append(i)
			else:
				cells[k] = [i]
	return i


## Takes rectangle i (from add) out again: an opened gate.
func disable(i: int) -> void:
	rects[i] = Rect2(-1e9, -1e9, 0, 0)


## pos pushed clear of every rectangle by a circle of radius rad.
func resolve(p: Vector2, rad: float) -> Vector2:
	var list = cells.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)))
	if list == null:
		return p
	for _pass in 3:
		var moved := false
		for i in list:
			var r: Rect2 = rects[i]
			var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
			var d := p - q
			var dsq := d.length_squared()
			if dsq >= rad * rad:
				continue
			if dsq > 0.0001:
				var dist := sqrt(dsq)
				p += d / dist * (rad - dist)
			else:  # the center is inside: out through the nearest side
				var l := p.x - r.position.x
				var rr := r.end.x - p.x
				var t := p.y - r.position.y
				var b := r.end.y - p.y
				var m := minf(minf(l, rr), minf(t, b))
				if m == l:
					p.x = r.position.x - rad
				elif m == rr:
					p.x = r.end.x + rad
				elif m == t:
					p.y = r.position.y - rad
				else:
					p.y = r.end.y + rad
			moved = true
		if not moved:
			break
	return p


## Moves a circle by motion in short steps, resolving after each one.
func move(p: Vector2, motion: Vector2, rad: float) -> Vector2:
	var steps := maxi(1, ceili(motion.length() / STEP))
	var s := motion / steps
	for i in steps:
		p = resolve(p + s, rad)
	return p


## True if the point p is inside a rectangle (shots: walls stop them).
func point_blocked(p: Vector2) -> bool:
	var list = cells.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)))
	if list == null:
		return false
	for i in list:
		if (rects[i] as Rect2).has_point(p):
			return true
	return false


## Where a shot flying from a to b first meets a wall: the last clear point before it, or null
## if the way is clear. Checked every 6 px, thinner than any wall.
func first_block(a: Vector2, b: Vector2):
	if not cells.has(Vector2i(floori(b.x / CELL), floori(b.y / CELL))) and not cells.has(Vector2i(floori(a.x / CELL), floori(a.y / CELL))):
		return null  # nowhere near a camp (the usual case): one lookup each end
	var steps := maxi(1, ceili(a.distance_to(b) / 6.0))
	for i in range(1, steps + 1):
		if point_blocked(a.lerp(b, float(i) / steps)):
			return a.lerp(b, float(i - 1) / steps)
	return null


## True if a circle at p would overlap any rectangle.
func blocked(p: Vector2, rad: float) -> bool:
	var list = cells.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)))
	if list == null:
		return false
	for i in list:
		var r: Rect2 = rects[i]
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		if p.distance_squared_to(q) < rad * rad:
			return true
	return false
