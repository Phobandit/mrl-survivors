extends Control
## HUD dodge indicator: a round button-style icon that drains and refills like a clock while
## the dodge recharges, shows the seconds left, and flashes when the dodge is ready again.

const UI = preload("res://scripts/ui/ui.gd")
const READY := Color(0.55, 0.85, 1.0)
const SIZE := 64.0

var world
var was_ready := true
var flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIZE, SIZE + 22.0)


func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	var is_ready: bool = world.player.dodge_cd <= 0.0
	if is_ready and not was_ready:
		flash = 0.35
	was_ready = is_ready
	flash = maxf(0.0, flash - delta)
	queue_redraw()


func _draw() -> void:
	if world == null or world.player == null:
		return
	var p = world.player
	var r := SIZE / 2.0
	var c := Vector2(size.x / 2.0, r)
	var cd: float = p.dodge_cd
	var is_ready := cd <= 0.0
	var k := clampf(1.0 - cd / float(p.stats["dodge_cd"]), 0.0, 1.0)  # 0 = just used, 1 = ready

	if UI.c():
		_draw_c(c, k, cd, is_ready)
		return
	# Disc and recharge sweep (fills clockwise from the top)
	draw_circle(c, r, Color(0.04, 0.05, 0.09, 0.8))
	if is_ready:
		draw_circle(c, r - 4.0, Color(READY, 0.28 + 0.4 * flash / 0.35))
	else:
		var pts := PackedVector2Array([c])
		var steps := 40
		for i in steps + 1:
			pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * k * i / steps) * (r - 4.0))
		if pts.size() >= 3:
			draw_colored_polygon(pts, Color(READY, 0.18))
	draw_arc(c, r - 2.0, 0.0, TAU, 48, Color(0.2, 0.24, 0.34), 3.0)
	draw_arc(c, r - 2.0, -PI / 2.0, -PI / 2.0 + TAU * k, 48, READY if is_ready else Color(READY, 0.75), 3.0)

	# Dash icon: a running chevron with speed lines
	var ic := Color.WHITE if is_ready else Color(0.6, 0.65, 0.75, 0.25)  # faint behind the countdown
	var o := c + Vector2(4, 0)
	draw_colored_polygon(PackedVector2Array([o + Vector2(-4, -12), o + Vector2(10, 0), o + Vector2(-4, 12), o + Vector2(0, 0)]), ic)
	for i in 3:
		var y := -7.0 + i * 7.0
		draw_line(o + Vector2(-20, y), o + Vector2(-9 + absf(y) * 0.4, y), Color(ic, ic.a * 0.7), 2.0)

	var font := ThemeDB.fallback_font
	if not is_ready:  # seconds left over the icon
		var t := "%.1f" % cd
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string_outline(font, c + Vector2(-tw / 2.0, 7), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0, 0, 0, 0.9))
		draw_string(font, c + Vector2(-tw / 2.0, 7), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	if flash > 0.0:  # ready pulse
		draw_arc(c, r + 4.0 + 10.0 * (1.0 - flash / 0.35), 0.0, TAU, 48, Color(READY, flash / 0.35), 3.0)

	# Key label underneath
	var label := Loc.t("SPACE") if is_ready else Loc.t("DODGE")
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var ly := SIZE + 16.0
	draw_string_outline(font, Vector2(size.x / 2.0 - lw / 2.0, ly), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.85))
	draw_string(font, Vector2(size.x / 2.0 - lw / 2.0, ly), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, READY if is_ready else Color(0.6, 0.65, 0.75))


## Terminal skin: a square key-cap that fills from the bottom while the dodge recharges.
func _draw_c(c: Vector2, k: float, cd: float, is_ready: bool) -> void:
	var half := SIZE / 2.0 - 2.0
	var box := Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)
	draw_rect(box, UI.C_BG)
	var fill_h := box.size.y * k
	draw_rect(Rect2(box.position.x, box.end.y - fill_h, box.size.x, fill_h), Color(UI.C_CYAN, 0.55 + 0.4 * flash / 0.35 if is_ready else 0.3))
	draw_rect(box, UI.C_CYAN if is_ready else UI.C_DIM, false, 2.0)
	draw_rect(Rect2(box.position.x - 3.0, box.position.y, 3.0, box.size.y), UI.C_MAGENTA if is_ready else UI.C_DIM)
	var f := UI.pixel_font()
	var t := UI.pixel_font().get_string_size("%.1f" % cd, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	if is_ready:
		var s := ">>"
		var sw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		draw_string(f, c + Vector2(-sw / 2.0, 10), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, UI.C_TEXT)
	else:
		draw_string(f, c + Vector2(-t / 2.0, 9), "%.1f" % cd, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UI.C_TEXT)
	var label := Loc.t("SPACE") if is_ready else Loc.t("DODGE")
	var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(f, Vector2(size.x / 2.0 - lw / 2.0, SIZE + 16.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.C_CYAN if is_ready else UI.C_MUTED_TEXT)
