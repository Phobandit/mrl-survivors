extends Control
## Draws thin dark gaps across a bar every `step` px, so a plain fill reads as segments (the "c" skin's XP bar).

var step := 16.0
var gap := 2.0
var color := Color(0.04, 0.05, 0.09)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var x := step - gap
	while x < size.x:
		draw_rect(Rect2(x, 0.0, gap, size.y), color)
		x += step
