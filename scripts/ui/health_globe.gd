extends Control
## The hero's health as a glass globe of red liquid in a bronze frame (bottom-left of the HUD).
## The liquid level is the health fraction, its surface sloshes gently, and a shield shows as a
## blue band floating on top. Below half health the liquid darkens, and under 30% the globe
## pulses. Draws inside its own rect; the globe is a circle as wide as the control.

var ratio := 1.0         # health / max health
var shield_ratio := 0.0  # shield / max health (stacked on top of the health)
var t := 0.0
var shown := 1.0         # the level being drawn: eases toward ratio so hits drain visibly


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	t += delta
	shown = move_toward(shown, ratio, delta * maxf(0.6, absf(shown - ratio) * 4.0))
	queue_redraw()


## The liquid below `level` (0..1 of the globe's height): a wavy surface from the left wall to
## the right, then the globe's own arc back round underneath. The wave tapers to nothing at the
## walls, so the outline never crosses itself. Empty when there's (almost) no liquid.
func _liquid(c: Vector2, r: float, level: float, wave: float, phase: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if level <= 0.01:
		return pts
	if level >= 0.99:
		for i in 48:
			pts.append(c + Vector2.from_angle(TAU * i / 48.0) * r)
		return pts
	var dy := r - 2.0 * r * level  # the surface, relative to the centre (down is +)
	var theta := asin(clampf(dy / r, -1.0, 1.0))  # angle of the right-hand wall crossing
	var half_w := r * cos(theta)
	wave = minf(wave, (r - dy) * 0.3)  # a shallow pool gets a small wave, so it never dips through the bottom
	for i in 17:  # the surface, left to right
		var k := -1.0 + 2.0 * i / 16.0
		var x := half_w * k
		pts.append(c + Vector2(x, dy + sin(x / r * 3.2 + phase) * wave * (1.0 - k * k)))
	var steps := maxi(4, int((PI - 2.0 * theta) / TAU * 64.0))
	for i in range(1, steps):  # the arc under it, right wall round the bottom to the left wall
		var a := theta + (PI - 2.0 * theta) * i / steps
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5 - 6.0
	var c := Vector2(size.x * 0.5, r + 6.0)
	var low := ratio < 0.3
	var pulse := 0.5 + 0.5 * sin(t * 6.0) if low else 0.0
	# Glow behind the globe while health is low
	if low:
		draw_circle(c, r + 12.0 + 4.0 * pulse, Color(1.0, 0.1, 0.1, 0.10 + 0.12 * pulse))
	# Bronze frame: a dark rim and a metal ring with light on the upper left
	draw_circle(c, r + 6.0, Color("1d1326"))
	draw_circle(c, r + 4.5, Color("8a5a2b"))
	draw_arc(c, r + 3.2, PI * 1.05, PI * 1.7, 24, Color("e0b06a"), 2.0, true)
	draw_arc(c, r + 3.2, PI * 0.05, PI * 0.7, 24, Color("4a2e16"), 2.0, true)
	draw_circle(c, r + 1.5, Color("1d1326"))
	# The empty glass: deep and dark
	draw_circle(c, r, Color(0.06, 0.03, 0.05))
	draw_circle(c + Vector2(r * 0.15, r * 0.2), r * 0.85, Color(0.1, 0.04, 0.06))
	var level := clampf(shown, 0.0, 1.0)
	var wave := r * 0.05 * (1.0 if level > 0.02 and level < 0.98 else 0.0)
	# Shield: a blue band floating on the health
	if shield_ratio > 0.0:
		var band := _liquid(c, r, clampf(level + shield_ratio, 0.0, 1.0), wave, t * 2.2 + 1.0)
		if band.size() >= 3:
			draw_colored_polygon(band, Color(0.35, 0.6, 1.0, 0.85))
	# The liquid: dark red body, a brighter core, and a light line along its surface
	var shape := _liquid(c, r, level, wave, t * 2.2)
	if shape.size() >= 3:
		var deep := Color("6a0d12") if level >= 0.5 else Color("4f0a10")
		var body := Color("b3161f") if level >= 0.5 else Color("8c1219")
		draw_colored_polygon(shape, deep)
		var inner := shape.duplicate()
		for i in inner.size():  # a slightly smaller, up-left copy: the lit side of the liquid
			inner[i] = c + (inner[i] - c) * 0.86 + Vector2(-r * 0.06, -r * 0.02)
		draw_colored_polygon(inner, body.lightened(0.1 * pulse))
		if level < 0.98:
			var surface := c.y + r - 2.0 * r * level
			var half_w := sqrt(maxf(0.0, r * r - (surface - c.y) * (surface - c.y))) * 0.92
			var line := PackedVector2Array()
			for i in 17:
				var x := -half_w + 2.0 * half_w * i / 16.0
				line.append(Vector2(c.x + x, surface + sin(x / r * 3.2 + t * 2.2) * wave))
			draw_polyline(line, Color(1.0, 0.55, 0.5, 0.75), 1.5, true)
		# A few bubbles rising through it
		for i in 4:
			var k := fmod(t * 0.35 + i * 0.27, 1.0)
			var bx := c.x + sin(i * 2.1 + t) * r * 0.45
			var by := c.y + r * 0.85 - k * 2.0 * r * level
			if by > c.y + r - 2.0 * r * level + 3.0:
				draw_circle(Vector2(bx, by), 1.5 + i % 2, Color(1.0, 0.6, 0.55, 0.35 * (1.0 - k)))
	# Glass shine: a soft curved highlight on the upper left and a small glint
	draw_arc(c, r * 0.78, PI * 1.12, PI * 1.45, 18, Color(1, 1, 1, 0.22), r * 0.12, true)
	draw_circle(c + Vector2(-r * 0.42, -r * 0.5), r * 0.07, Color(1, 1, 1, 0.55))
