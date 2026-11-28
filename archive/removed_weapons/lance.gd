extends "res://scripts/run/weapons/weapon.gd"
## Void Lance: instant beams through the nearest enemies, hitting everything along the line.
## Traits: sweep/fork, rend/burst, overcharge/rapid, scar/crit, ray/prism.

const COLOR := Color("a98bff")
const RAY_EVERY := 6.0

var volleys := 0
var sweeps: Array = []  # active sweeping beams (Sweeping Beam, Annihilation Ray)
var ray_t := RAY_EVERY


func _length() -> float:
	return float(stats["length"]) * sqrt(area())


func _width() -> float:
	return float(stats["width"]) * area()


func cooldown() -> float:
	return super() * (0.5 if has("rapid") else 1.0)


func dmg() -> float:
	return super() * (0.6 if has("rapid") else 1.0)


func fire() -> bool:
	var targets := enemies_near(player.position, _length()).slice(0, count())
	if targets.is_empty():
		return false
	Sfx.play("lance")
	volleys += 1
	var charged := has("overcharge") and volleys % 3 == 0
	var dmg_m := 2.0 if charged else 1.0
	var w_m := 3.0 if charged else 1.0
	var l_m := 2.0 if charged else 1.0
	for t in targets:
		var dir: Vector2 = (t.position - player.position).normalized()
		var dirs := [dir]
		if has("prism"):
			dirs = [dir, -dir, dir.orthogonal(), -dir.orthogonal()]
		for d in dirs:
			if has("sweep"):
				_start_sweep(d.rotated(-PI / 4.0), PI / 2.0, 0.35, _length() * l_m, _width() * w_m, dmg() * dmg_m)
			else:
				beam(player.position, d, _length() * l_m, _width() * w_m, dmg() * dmg_m, true, {})
	return true


## Fires one instant beam. `hitset` is shared with forks so nothing is hit twice.
func beam(origin: Vector2, dir: Vector2, length: float, width: float, damage: float, can_fork: bool, hitset: Dictionary) -> void:
	var end := origin + dir * length
	world.spawn_beam(origin, end, width, COLOR)
	var first := true
	for e in _line_hits(origin, end, width, hitset):
		deal(e, damage * (2.0 if first and has("crit") else 1.0), dir * 80.0)
		first = false
	if has("fork") and can_fork:
		for s in [-0.6, 0.6]:
			beam(end, dir.rotated(s), length * 0.5, width * 0.8, damage * 0.6, false, hitset)
	if has("burst"):
		var r := 55.0 * area()
		world.spawn_effect("ring", end, COLOR, r, 0.25)
		aoe(end, r, damage * 0.6)
	if has("scar"):
		for i in 4:
			spawn_zone(origin + dir * (i + 0.5) * length / 4.0, length / 8.0, damage * 0.2, 0.5, 2.0, COLOR)


## Living enemies touching the segment a-b (not already in hitset), nearest to `a` first.
func _line_hits(a: Vector2, b: Vector2, width: float, hitset: Dictionary) -> Array:
	var out: Array = []
	for e in world.query_enemies((a + b) / 2.0, a.distance_to(b) / 2.0 + width):
		var key: int = e.get_instance_id()
		if e.dead or hitset.has(key):
			continue
		var cp := Geometry2D.get_closest_point_to_segment(e.position, a, b)
		if cp.distance_to(e.position) <= width * 0.5 + e.radius:
			hitset[key] = true
			out.append(e)
	out.sort_custom(func(p, q): return p.position.distance_squared_to(a) < q.position.distance_squared_to(a))
	return out


func _start_sweep(dir: Vector2, sweep: float, duration: float, length: float, width: float, damage: float) -> void:
	sweeps.append({"dir": dir, "sweep": sweep, "t": 0.0, "dur": duration, "length": length, "width": width, "damage": damage, "hit": {}})


func _sweep_dir(s: Dictionary) -> Vector2:
	return s["dir"].rotated(s["sweep"] * minf(1.0, s["t"] / s["dur"]))


func _physics_process(delta: float) -> void:
	super(delta)
	for i in range(sweeps.size() - 1, -1, -1):
		var s: Dictionary = sweeps[i]
		s["t"] += delta
		var d := _sweep_dir(s)
		for e in _line_hits(player.position, player.position + d * s["length"], s["width"], s["hit"]):
			deal(e, s["damage"], d * 60.0)
		if s["t"] >= s["dur"]:
			sweeps.remove_at(i)
	if has("ray"):
		ray_t -= delta
		if ray_t <= 0.0:
			ray_t = RAY_EVERY
			Sfx.play("lance", 0.0, 1.5)
			_start_sweep(player.facing, TAU, 1.2, _length() * 1.3, _width() * 2.0, dmg() * 2.0)
	queue_redraw()


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	e.take_damage(amount, kb)
	if has("rend"):
		e.apply_vuln(0.3, 3.0)


func _draw() -> void:
	for s in sweeps:
		var end: Vector2 = _sweep_dir(s) * s["length"]
		draw_line(Vector2.ZERO, end, Color(COLOR, 0.5), s["width"])
		draw_line(Vector2.ZERO, end, Color(1, 1, 1, 0.85), maxf(2.0, s["width"] * 0.3))
