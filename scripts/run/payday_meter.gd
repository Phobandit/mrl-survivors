extends Control
## HUD coin meter for Rizzi's Payday (rz_payday): a bar of coins that fills with shotgun kills, then
## turns gold and counts down while the Payday streak runs.

const GOLD := Color("ffd36b")
const COIN := Color("c9a227")

var world


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(150, 40)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if world == null or world.player == null:
		return
	var p = world.player
	var font := ThemeDB.fallback_font
	if p.hazard_t > 0.0:  # Hazard Pay: the Attack Speed bonus and its seconds left, under the bar
		var ht := "%s +%d%%  %.1fs" % [Loc.t("Attack Speed"), roundi(p.hazard_bonus * 100.0), p.hazard_t]
		draw_string_outline(font, Vector2(0, 52), ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(0, 52), ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("ffb347"))
	if not ("rz_payday" in p.hero_traits):
		return
	var streak: bool = p.payday_t > 0.0
	var k := clampf(float(p.payday_coins) / GameData.PAYDAY_COINS, 0.0, 1.0)
	var bar := Rect2(0, 18, size.x, 18)
	draw_rect(bar, Color(0.04, 0.05, 0.09, 0.8))
	var fill := Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y))
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 90.0)
	draw_rect(fill, Color(GOLD, pulse) if streak else COIN)
	draw_rect(bar, GOLD if streak else Color(0.2, 0.24, 0.34), false, 2.0)
	# a tick every 10 coins
	for i in range(1, GameData.PAYDAY_COINS / 10):
		var x := bar.position.x + bar.size.x * i * 10.0 / GameData.PAYDAY_COINS
		draw_line(Vector2(x, bar.position.y + 12), Vector2(x, bar.end.y), Color(0, 0, 0, 0.5), 1.0)
	# coin icon
	draw_circle(Vector2(8, 8), 7.0, GOLD)
	draw_arc(Vector2(8, 8), 7.0, 0.0, TAU, 20, Color(0.45, 0.33, 0.05), 1.5)
	var label := (Loc.t("PAYDAY!") + " x%.2f  %.1fs" % [_mult(p), p.payday_t]) if streak else "%d / %d" % [p.payday_coins, GameData.PAYDAY_COINS]
	draw_string_outline(font, Vector2(20, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.85))
	draw_string(font, Vector2(20, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD if streak else Color(0.9, 0.9, 0.95))
	if p.cutrun_t > 0.0:  # Cut and Run: a small shield with the seconds left
		var c := Vector2(size.x - 14, 8)
		var sh := PackedVector2Array([c + Vector2(-6, -6), c + Vector2(6, -6), c + Vector2(6, 1), c + Vector2(0, 8), c + Vector2(-6, 1)])
		draw_colored_polygon(sh, Color("8fb0d8"))
		var t := "%.1f" % p.cutrun_t
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string_outline(font, Vector2(c.x - 14 - tw, 13), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(c.x - 14 - tw, 13), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("cfe0ff"))


## The streak's damage multiplier as the shotgun uses it (shown on the meter).
func _mult(p) -> float:
	var m := GameData.PAYDAY_DAMAGE
	if "rz_boss" in p.hero_traits:
		m += GameData.BOSS_DAMAGE_PER_ARMOR * p.total_armor()
	return m
