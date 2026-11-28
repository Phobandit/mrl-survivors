extends Control
## Animated twinkling-star backdrop for menu screens.

var stars: Array = []
var t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 160:
		stars.append([Vector2(randf(), randf()), randf_range(0.6, 2.0), randf() * TAU, randf_range(0.8, 2.2)])


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0b0d18"))
	for s in stars:
		var a := 0.35 + 0.65 * (0.5 + 0.5 * sin(t * s[3] + s[2]))
		draw_circle(s[0] * size, s[1], Color(0.8, 0.85, 1.0, a * 0.8))
