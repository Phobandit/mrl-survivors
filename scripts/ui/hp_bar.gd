extends Control
## The "c" skin's health display: a segmented bar in a terminal frame (the health globe's stand-in,
## with the same `ratio` and `shield_ratio` fields). Lit segments are the health, a thin cyan line
## above the bar is the shield, and below 30% the bar blinks.

const UI = preload("res://scripts/ui/ui.gd")
const SEGMENTS := 26
const GAP := 2.0

var ratio := 1.0         # health / max health
var shield_ratio := 0.0  # shield / max health
var shown := 1.0         # what is drawn: eases toward ratio so hits drain visibly
var t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(300, 26)


func _process(delta: float) -> void:
	t += delta
	shown = move_toward(shown, ratio, delta * maxf(0.6, absf(shown - ratio) * 4.0))
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, UI.C_BG)
	var inner := r.grow(-4.0)
	var w := (inner.size.x - GAP * (SEGMENTS - 1)) / SEGMENTS
	var lit := ceili(clampf(shown, 0.0, 1.0) * SEGMENTS - 0.001)
	var col := UI.C_MAGENTA
	if shown < 0.3 and int(t * 4.0) % 2 == 0:
		col = Color("ffd0fb")  # blink below 30%
	for i in SEGMENTS:
		var x := inner.position.x + i * (w + GAP)
		draw_rect(Rect2(x, inner.position.y, w, inner.size.y), col if i < lit else Color("2a1530"))
	if shield_ratio > 0.0:
		draw_rect(Rect2(inner.position.x, r.position.y + 1.0, inner.size.x * clampf(shield_ratio, 0.0, 1.0), 2.0), UI.C_CYAN)
	draw_rect(r, UI.C_MAGENTA, false, 2.0)
	draw_rect(Rect2(-3.0, 0.0, 3.0, size.y), UI.C_CYAN)
