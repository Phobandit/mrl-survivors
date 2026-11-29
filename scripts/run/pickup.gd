extends Node2D
## A collectible on the ground: XP gem, crystal, healing orb or elite chest.
## World handles magnet attraction and collection.

const CurrencyIcon = preload("res://scripts/ui/currency_icon.gd")
const CreatureArt = preload("res://scripts/run/creature_art.gd")

var kind := "xp"  # "xp", "crystal", "heal", "chest", "powerup", "token"
var value := 1
var pid := ""  # power-up id ("powerup") or banner currency id ("token")
var attracted := false
var speed := 0.0
var t := 0.0


func setup(k: String, v: int) -> void:
	kind = k
	value = v


func _ready() -> void:
	set_process(kind == "powerup" or kind == "token" or kind == "event_chest")  # these animate (bob + pulse)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


## Color for off-screen indicators; transparent = not worth pointing at.
func indicator_color() -> Color:
	if kind == "powerup":
		return GameData.POWERUPS[pid]["color"]
	if kind == "token":
		return GameData.CURRENCIES[pid]["color"]
	if kind == "chest":
		return Color("ffd36b")
	if kind == "event_chest":
		return GameData.EVENT_TRAIT_COLOR
	return Color(0, 0, 0, 0)


func add_value(v: int) -> void:
	value += v
	queue_redraw()


func _draw_powerup() -> void:
	var col: Color = GameData.POWERUPS[pid]["color"]
	var pulse := 0.5 + 0.5 * sin(t * 5.0)
	var c := Vector2(0, -3.0 - 3.0 * sin(t * 3.0))
	draw_set_transform(Vector2(0, 9), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(c, 18.0 + 4.0 * pulse, Color(col, 0.15 + 0.1 * pulse))
	draw_circle(c, 11.0, col.darkened(0.35))
	draw_arc(c, 11.0, 0.0, TAU, 24, col.lightened(0.4), 2.0)
	var w := Color.WHITE
	match pid:
		"berserk":  # crossed blades
			draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), w, 2.5)
			draw_line(c + Vector2(6, -6), c + Vector2(-6, 6), w, 2.5)
		"overclock":  # clock face
			draw_arc(c, 6.5, 0.0, TAU, 16, w, 1.8)
			draw_line(c, c + Vector2(0, -5), w, 2.0)
			draw_line(c, c + Vector2(4, 1), w, 2.0)
		"swift":  # double chevron
			draw_polyline(PackedVector2Array([c + Vector2(-6, -5), c + Vector2(-1, 0), c + Vector2(-6, 5)]), w, 2.2)
			draw_polyline(PackedVector2Array([c + Vector2(1, -5), c + Vector2(6, 0), c + Vector2(1, 5)]), w, 2.2)
		"shield":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -6), c + Vector2(6, -6), c + Vector2(6, 0), c + Vector2(0, 7), c + Vector2(-6, 0)]), w)
		"magnet":  # horseshoe with red tips
			draw_arc(c + Vector2(0, -1), 5.5, 0.0, PI, 12, w, 3.0)
			draw_line(c + Vector2(-5.5, -1), c + Vector2(-5.5, -6), Color("ff5a4f"), 3.0)
			draw_line(c + Vector2(5.5, -1), c + Vector2(5.5, -6), Color("ff5a4f"), 3.0)


func _diamond(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, -h), Vector2(w, 0), Vector2(0, h), Vector2(-w, 0)])


func _draw() -> void:
	match kind:
		"xp":
			var col := Color("5ab4ff")
			var s := 5.0
			if value >= 10:
				col = Color("ff5f6d")
				s = 8.0
			elif value >= 3:
				col = Color("5fe08a")
				s = 6.5
			CreatureArt.glow(self, Vector2.ZERO, s * 2.6, col, 0.35)
			draw_colored_polygon(_diamond(s * 0.75 + 1.6, s + 2.0), CreatureArt.OUTLINE)
			draw_colored_polygon(_diamond(s * 0.75, s), col)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -s), Vector2(s * 0.75, 0), Vector2(0, s)]), col.darkened(0.25))  # shaded half
			draw_colored_polygon(_diamond(s * 0.3, s * 0.45), col.lightened(0.6))
		"crystal":
			CreatureArt.glow(self, Vector2.ZERO, 20.0, Color("ff8ee6"), 0.4)
			draw_colored_polygon(_diamond(7.6, 12.2), CreatureArt.OUTLINE)
			draw_colored_polygon(_diamond(6.0, 10.0), Color("ff8ee6"))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(6, 0), Vector2(0, 10)]), Color("d65cc0"))
			draw_colored_polygon(_diamond(2.5, 5.0), Color.WHITE)
		"heal":
			draw_circle(Vector2.ZERO, 9.0, Color("e2443b"))
			draw_rect(Rect2(-5, -1.5, 10, 3), Color.WHITE)
			draw_rect(Rect2(-1.5, -5, 3, 10), Color.WHITE)
		"powerup":
			_draw_powerup()
		"token":
			var col: Color = GameData.CURRENCIES[pid]["color"]
			var pulse := 0.5 + 0.5 * sin(t * 4.0)
			var c := Vector2(0, -3.0 - 3.0 * sin(t * 3.0))
			draw_circle(c, 17.0 + 4.0 * pulse, Color(col, 0.14 + 0.1 * pulse))
			CurrencyIcon.draw_icon(self, pid, c, 11.0)
		"chest":
			draw_circle(Vector2.ZERO, 22.0, Color(1.0, 0.85, 0.3, 0.15))
			draw_rect(Rect2(-13, -9, 26, 18), Color("8a5a2b"))
			draw_rect(Rect2(-13, -9, 26, 18), Color("ffd36b"), false, 2.0)
			draw_rect(Rect2(-13, -2, 26, 3), Color("ffd36b"))
			draw_rect(Rect2(-2.5, -4, 5, 7), Color("fff2b0"))
		"event_chest":
			var col: Color = GameData.EVENT_TRAIT_COLOR
			var pulse := 0.5 + 0.5 * sin(t * 4.0)
			var c := Vector2(0, -4.0 - 3.0 * sin(t * 2.5))
			draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.35))
			draw_circle(Vector2.ZERO, 18.0, Color(0, 0, 0, 0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_circle(c, 32.0 + 5.0 * pulse, Color(col, 0.12 + 0.1 * pulse))
			for i in 6:  # light rays
				var a := t * 0.8 + TAU * i / 6.0
				draw_line(c + Vector2.from_angle(a) * 22.0, c + Vector2.from_angle(a) * (34.0 + 4.0 * pulse), Color(col.lightened(0.4), 0.5), 2.0)
			draw_rect(Rect2(c + Vector2(-18, -10), Vector2(36, 24)), Color("3d2152"))
			draw_rect(Rect2(c + Vector2(-18, -16), Vector2(36, 9)), Color("5b2f7a"))
			draw_rect(Rect2(c + Vector2(-18, -16), Vector2(36, 30)), col, false, 2.5)
			draw_rect(Rect2(c + Vector2(-18, -4), Vector2(36, 3)), Color("ffd36b"))
			draw_rect(Rect2(c + Vector2(-4, -8), Vector2(8, 10)), Color("ffd36b"))
			draw_circle(c + Vector2(0, -3), 2.0, Color("3d2152"))
