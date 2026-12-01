extends Control
## An active shrine buff in the run HUD (top right): the power-up's sign (as drawn on its shrine,
## shrine.gd draw_powerup_icon) in a frame of its color, a ring that drains clockwise as the
## buff runs out, and the seconds left in the corner. It blinks in its last 5 seconds. The HUD
## shows a tooltip on hover (hud.gd _show_tooltip).

const Shrine = preload("res://scripts/run/shrine.gd")

var buff_id := ""
var player


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


func _process(_delta: float) -> void:
	queue_redraw()


func time_left() -> float:
	return float(player.buffs.get(buff_id, 0.0)) if player != null else 0.0


## Share of the buff still to run (0..1), against the length it had when last taken.
func fraction() -> float:
	var full: float = float(player.buff_max.get(buff_id, 0.0)) if player != null else 0.0
	return clampf(time_left() / full, 0.0, 1.0) if full > 0.0 else 0.0


func _draw() -> void:
	if buff_id == "" or not GameData.POWERUPS.has(buff_id):
		return
	var col: Color = GameData.POWERUPS[buff_id]["color"]
	var s: float = minf(size.x, size.y)
	var c := Vector2(size.x / 2.0, s / 2.0)
	var left := time_left()
	var blink := left < 5.0 and fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.07, 0.11, 0.85).lerp(col, 0.15)
	box.border_color = Color(col, 0.55)
	box.set_border_width_all(2)
	box.set_corner_radius_all(roundi(s * 0.18))
	draw_style_box(box, Rect2(Vector2(c.x - s / 2.0, 0), Vector2(s, s)))
	# The draining ring: full at the start, emptying clockwise from the top
	var r := s * 0.42
	draw_arc(c, r, 0.0, TAU, 40, Color(0, 0, 0, 0.55), 4.0)
	var f := fraction()
	if f > 0.0:
		draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * f, maxi(8, roundi(40 * f)), col.lightened(0.25) if not blink else Color.WHITE, 4.0)
	# The sign, scaled from the shrine's 11 px badge
	var k := s * 0.31 / 11.0
	draw_set_transform(c, 0.0, Vector2(k, k))
	Shrine.draw_powerup_icon(self, buff_id, Vector2.ZERO, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Seconds left, bottom-right corner
	var font := ThemeDB.fallback_font
	var fs := maxi(10, roundi(s * 0.3))
	var txt := str(ceili(left))
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := Vector2(c.x + s / 2.0 - tw - 3.0, s - 4.0)
	draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
	draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ff6b6b") if left < 5.0 else Color.WHITE)
