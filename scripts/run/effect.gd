extends Node2D
## Short-lived visual effect: expanding ring, lightning bolt, or floating text.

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


func _draw() -> void:
	var k := clampf(t / duration, 0.0, 1.0)
	var a := 1.0 - k
	match kind:
		"ring":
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
