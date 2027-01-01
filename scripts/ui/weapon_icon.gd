extends Control
## Draws a weapon's icon on a disc in the weapon's color, scaled to fit the control.
## dimmed = draw it faded (e.g. not available).

const CreatureArt = preload("res://scripts/run/creature_art.gd")
const LAB_ICONS := {  # Test Lab: painted sprites replace the drawn icons
	"pistol": preload("res://assets/weapons/pistol_c.png"),
	"shotgun": preload("res://assets/weapons/shotgun_c.png"),
	"smg": preload("res://assets/weapons/smg_c.png"),
	"rifle": preload("res://assets/weapons/rifle_c.png"),
	"launcher": preload("res://assets/weapons/launcher_c.png"),
	"riot_shield": preload("res://assets/weapons/riot_shield_c.png"),
	"greataxe": preload("res://assets/weapons/greataxe_c.png"),
	"rapier": preload("res://assets/weapons/rapier_c.png"),
	"grenade": preload("res://assets/weapons/grenade_c.png"),
}

const COLORS := {
	"pistol": Color("ff5fa8"), "shotgun": Color("ffb347"),
	"smg": Color("7dffb0"), "rifle": Color("9fd0ff"), "launcher": Color("ff8a3d"), "riot_shield": Color("8fb0d8"),
	"greataxe": Color("d8434e"), "rapier": Color("7fd6e8"), "grenade": Color("9ccf5a"),
}

var weapon_id := ""
var dimmed := false


static func color_of(id: String) -> Color:
	return COLORS.get(id, Color.WHITE)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	_draw_weapon(size / 2.0, minf(size.x, size.y) * 0.5)


## The weapon's disc and art, centred on c with radius s (also used by WeaponSlot).
func _draw_weapon(c: Vector2, s: float) -> void:
	var col: Color = color_of(weapon_id)
	draw_circle(c, s, col.darkened(0.6 if CreatureArt.skin_c else 0.78))  # Test Lab: the darker art needs a lighter disc
	draw_arc(c, s, 0.0, TAU, 48, col.darkened(0.3), maxf(2.0, s * 0.06))
	var k := s / 32.0  # art on a 64 x 64 grid centered on c
	var p := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * k
	var metal := Color("4a5160")
	var light := Color("c9d0dc")
	if CreatureArt.skin_c and LAB_ICONS.has(weapon_id):
		var tex: Texture2D = LAB_ICONS[weapon_id]
		var fit := tex.get_size() * (s * 1.7 / maxf(tex.get_width(), tex.get_height()))
		draw_texture_rect(tex, Rect2(c - fit / 2.0, fit), false)
	match "" if CreatureArt.skin_c and LAB_ICONS.has(weapon_id) else weapon_id:
		"pistol":
			draw_rect(Rect2(p.call(-18, -10), Vector2(32, 9) * k), metal)
			draw_rect(Rect2(p.call(-18, -10), Vector2(32, 3) * k), light)
			draw_colored_polygon(PackedVector2Array([p.call(-16, -1), p.call(-6, -1), p.call(-2, 18), p.call(-12, 18)]), col.darkened(0.2))
			draw_circle(p.call(18, -6), 3 * k, col)
		"shotgun":
			draw_rect(Rect2(p.call(-8, -12), Vector2(34, 5) * k), light)
			draw_rect(Rect2(p.call(-8, -7), Vector2(30, 5) * k), metal)
			draw_rect(Rect2(p.call(-2, -2), Vector2(14, 5) * k), Color("8a6a44"))
			draw_colored_polygon(PackedVector2Array([p.call(-8, -12), p.call(-8, -2), p.call(-26, 10), p.call(-28, 2)]), Color("8a6a44"))
			for i in 3:
				draw_circle(p.call(26, -16 + i * 7), 2 * k, col)
		"smg":
			draw_rect(Rect2(p.call(-16, -10), Vector2(30, 10) * k), metal)
			draw_rect(Rect2(p.call(14, -7), Vector2(10, 4) * k), light)
			draw_rect(Rect2(p.call(-2, 0), Vector2(6, 18) * k), col.darkened(0.3))
			draw_colored_polygon(PackedVector2Array([p.call(-14, 0), p.call(-8, 0), p.call(-10, 12), p.call(-16, 12)]), metal)
			draw_line(p.call(-16, -6), p.call(-26, -6), metal, 3 * k)
		"rifle":
			draw_rect(Rect2(p.call(-14, -8), Vector2(26, 8) * k), metal)
			draw_rect(Rect2(p.call(12, -6), Vector2(16, 3) * k), light)
			draw_rect(Rect2(p.call(-6, -14), Vector2(12, 5) * k), col)
			draw_colored_polygon(PackedVector2Array([p.call(2, 0), p.call(8, 0), p.call(10, 16), p.call(4, 16)]), metal)
			draw_colored_polygon(PackedVector2Array([p.call(-14, -8), p.call(-14, 0), p.call(-28, 6), p.call(-28, -6)]), metal.lightened(0.1))
		"launcher":
			draw_rect(Rect2(p.call(-20, -12), Vector2(30, 14) * k), Color("55603f"))
			draw_rect(Rect2(p.call(-20, -12), Vector2(30, 4) * k), Color("7a8a5a"))
			draw_colored_polygon(PackedVector2Array([p.call(-6, 2), p.call(2, 2), p.call(0, 18), p.call(-8, 18)]), metal)
			draw_rect(Rect2(p.call(12, -10), Vector2(8, 10) * k), Color("c9a24a"))
			draw_circle(p.call(21, -5), 5 * k, col)
		"riot_shield":
			var sh := PackedVector2Array([p.call(-15, -22), p.call(15, -22), p.call(17, 8), p.call(0, 24), p.call(-17, 8)])
			draw_colored_polygon(sh, col.darkened(0.15))
			draw_polyline(sh + PackedVector2Array([sh[0]]), Color("e6f0ff"), 2 * k)
			draw_rect(Rect2(p.call(-9, -14), Vector2(18, 5) * k), Color(0.12, 0.17, 0.27, 0.9))
			draw_line(p.call(0, -4), p.call(0, 16), Color("e6f0ff", 0.6), 2 * k)
		"greataxe":  # long haft with a double-bladed head
			draw_line(p.call(-16, 22), p.call(12, -18), Color("8a5a2e"), 4 * k)
			var head := PackedVector2Array([p.call(2, -24), p.call(-14, -26), p.call(-20, -12), p.call(-4, -10)])
			draw_colored_polygon(head, Color("aeb6c4"))
			draw_polyline(PackedVector2Array([p.call(-14, -26), p.call(-20, -12)]), Color("f2e6d0"), 2.5 * k)
			var head2 := PackedVector2Array([p.call(10, -18), p.call(24, -10), p.call(20, 4), p.call(8, -6)])
			draw_colored_polygon(head2, Color("8e96a6"))
			draw_polyline(PackedVector2Array([p.call(24, -10), p.call(20, 4)]), Color("f2e6d0"), 2.5 * k)
			draw_circle(p.call(6, -12), 3 * k, col)
		"rapier":  # slim diagonal blade with a swept guard
			draw_line(p.call(-10, 10), p.call(24, -24), Color("dfe8f2"), 2.5 * k)
			draw_circle(p.call(24, -24), 1.5 * k, Color.WHITE)
			draw_arc(p.call(-8, 8), 9 * k, -2.4, 0.8, 12, Color("e0b04a"), 2.5 * k)
			draw_line(p.call(-10, 10), p.call(-20, 20), Color("5a3a22"), 4 * k)
			draw_circle(p.call(-21, 21), 3 * k, Color("e0b04a"))
		"grenade":  # pineapple grenade with lever and pin
			draw_circle(p.call(-2, 6), 15 * k, Color("55703a"))
			for gx in [-8.0, 0.0, 8.0]:
				draw_line(p.call(gx - 2, -6), p.call(gx - 2, 18), Color("3d5229"), 1.5 * k)
			draw_line(p.call(-14, 4), p.call(10, 4), Color("3d5229"), 1.5 * k)
			draw_rect(Rect2(p.call(-7, -14), Vector2(10, 7) * k), Color("8a8f99"))
			draw_line(p.call(3, -12), p.call(16, -2), Color("b8bec8"), 3 * k)
			draw_arc(p.call(-10, -14), 5 * k, 0.0, TAU, 12, Color("e0b04a"), 1.8 * k)
			draw_circle(p.call(-8, 0), 3 * k, Color(1, 1, 1, 0.25))
	if dimmed:
		draw_circle(c, s, Color(0.05, 0.05, 0.08, 0.55))
