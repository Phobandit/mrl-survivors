extends Node2D
## A shrine on the map. It glows with the color of the power-up it grants (GameData.POWERUPS)
## until the hero touches it; then it goes dark, lingers a moment and crumbles away.
## World keeps a few around the hero (see World._update_shrines) and points arrows at them.

const CreatureArt = preload("res://scripts/run/creature_art.gd")
const ART := "res://assets/shrine/"  # Test Lab only: tools/stage_art/blender_items.py
const ORB_FRAMES := 8
static var _art := {}

var pid := ""        # power-up id this shrine grants
var used := false
var gone := false    # faded out: World removes it
var t := 0.0
var used_t := 0.0    # seconds since it was used


func _ready() -> void:
	t = randf() * 10.0  # shrines don't pulse in step
	if CreatureArt.skin_c:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func update(delta: float) -> void:
	t += delta
	if used:
		used_t += delta
		modulate.a = clampf(1.0 - (used_t - GameData.SHRINE_LINGER) / 0.8, 0.0, 1.0)
		if used_t >= GameData.SHRINE_LINGER + 0.8:
			gone = true
	queue_redraw()


func use() -> void:
	used = true
	used_t = 0.0
	queue_redraw()


func title() -> String:
	return GameData.POWERUPS[pid]["shrine"]


## Color for off-screen indicators; transparent = not worth pointing at.
func indicator_color() -> Color:
	return Color(0, 0, 0, 0) if used else GameData.POWERUPS[pid]["color"]


func _draw() -> void:
	var col: Color = GameData.POWERUPS[pid]["color"]
	var stone := Color("6f6a80")
	var dark := Color("3e3a4c")
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	# Shadow and a ring of light on the ground (what the hero steps into).
	draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.3))
	if not used:
		draw_circle(Vector2.ZERO, GameData.SHRINE_RADIUS + 6.0 * pulse, Color(col, 0.10 + 0.08 * pulse))
		draw_arc(Vector2.ZERO, GameData.SHRINE_RADIUS + 6.0 * pulse, 0.0, TAU, 40, Color(col, 0.55), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if CreatureArt.skin_c:
		_draw_sprites(col, pulse)
		return
	# Stone base: two steps and a pillar.
	draw_rect(Rect2(-24, 6, 48, 10), dark)
	draw_rect(Rect2(-24, 6, 48, 3), stone)
	draw_rect(Rect2(-17, -2, 34, 9), stone.darkened(0.2))
	draw_rect(Rect2(-17, -2, 34, 3), stone.lightened(0.1))
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -2), Vector2(-8, -34), Vector2(8, -34), Vector2(10, -2)]), stone)
	draw_line(Vector2(-10, -2), Vector2(-8, -34), stone.darkened(0.35), 1.5)
	draw_line(Vector2(10, -2), Vector2(8, -34), stone.lightened(0.25), 1.5)
	draw_rect(Rect2(-12, -38, 24, 5), stone.lightened(0.15))
	# A rune on the pillar, lit in the shrine's color.
	var rune := col if not used else dark
	draw_line(Vector2(0, -28), Vector2(0, -9), rune, 2.0)
	draw_line(Vector2(-4, -22), Vector2(4, -16), rune, 1.5)
	draw_line(Vector2(4, -22), Vector2(-4, -16), rune, 1.5)
	# The floating orb with the power-up's sign.
	var c := Vector2(0, -56.0 - 4.0 * sin(t * 2.2))
	if used:
		draw_circle(Vector2(0, -50), 9.0, dark)
		draw_arc(Vector2(0, -50), 9.0, 0.0, TAU, 20, stone, 1.5)
		return
	draw_circle(c, 24.0 + 5.0 * pulse, Color(col, 0.12 + 0.08 * pulse))
	draw_circle(c, 16.0 + 2.0 * pulse, Color(col, 0.22 + 0.1 * pulse))
	for i in 4:  # motes rising off the orb
		var a := t * 1.3 + TAU * i / 4.0
		var rise := fmod(t * 0.7 + i * 0.25, 1.0)
		draw_circle(c + Vector2(cos(a) * 14.0, 10.0 - rise * 34.0), 2.0 * (1.0 - rise), Color(col.lightened(0.4), 1.0 - rise))
	draw_powerup_icon(self, pid, c, col)


static func _tex(file: String) -> Texture2D:
	if not _art.has(file):
		_art[file] = load(ART + file + ".png")
	return _art[file]


## The pixel-art shrine: grey stone, its rune and floating orb tinted with the power-up's color.
func _draw_sprites(col: Color, pulse: float) -> void:
	var stone := _tex("stone")
	var at := Vector2(-floorf(stone.get_width() / 2.0), 20.0 - stone.get_height())
	draw_texture(stone, at)
	draw_texture(_tex("rune"), at, Color("2a2838") if used else col.lightened(0.15 + 0.35 * pulse))
	if used:
		return
	var orb := _tex("orb")
	var size := Vector2(orb.get_width() / float(ORB_FRAMES), orb.get_height())
	var c := Vector2(0, roundf(at.y - 18.0 - 4.0 * sin(t * 2.2)))
	draw_circle(c, 24.0 + 5.0 * pulse, Color(col, 0.10 + 0.08 * pulse))
	draw_texture_rect_region(orb, Rect2(c - (size / 2.0).floor(), size), Rect2(Vector2(size.x * (int(t * 8.0) % ORB_FRAMES), 0), size), col.lightened(0.35))
	for i in 4:  # motes rising off the orb
		var a := t * 1.3 + TAU * i / 4.0
		var rise := fmod(t * 0.7 + i * 0.25, 1.0)
		var mote := (c + Vector2(cos(a) * 20.0, 12.0 - rise * 34.0)).round()
		draw_rect(Rect2(mote, Vector2(2, 2)), Color(col.lightened(0.4), 1.0 - rise))
	var icon := _tex("icon_" + pid)
	draw_texture(icon, c - (icon.get_size() / 2.0).floor())


## The round power-up badge: a colored orb with the power-up's white sign.
static func draw_powerup_icon(ci: CanvasItem, id: String, c: Vector2, col: Color) -> void:
	ci.draw_circle(c, 11.0, col.darkened(0.35))
	ci.draw_arc(c, 11.0, 0.0, TAU, 24, col.lightened(0.4), 2.0)
	var w := Color.WHITE
	match id:
		"berserk":  # crossed blades
			ci.draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), w, 2.5)
			ci.draw_line(c + Vector2(6, -6), c + Vector2(-6, 6), w, 2.5)
		"overclock":  # clock face
			ci.draw_arc(c, 6.5, 0.0, TAU, 16, w, 1.8)
			ci.draw_line(c, c + Vector2(0, -5), w, 2.0)
			ci.draw_line(c, c + Vector2(4, 1), w, 2.0)
		"swift":  # double chevron
			ci.draw_polyline(PackedVector2Array([c + Vector2(-6, -5), c + Vector2(-1, 0), c + Vector2(-6, 5)]), w, 2.2)
			ci.draw_polyline(PackedVector2Array([c + Vector2(1, -5), c + Vector2(6, 0), c + Vector2(1, 5)]), w, 2.2)
		"shield":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -6), c + Vector2(6, -6), c + Vector2(6, 0), c + Vector2(0, 7), c + Vector2(-6, 0)]), w)
		"insight":  # an open book
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.8, -3), c + Vector2(-7, -5.5), c + Vector2(-7, 4), c + Vector2(-0.8, 6)]), w)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.8, -3), c + Vector2(7, -5.5), c + Vector2(7, 4), c + Vector2(0.8, 6)]), w)
			ci.draw_line(c + Vector2(-5.5, -2), c + Vector2(-2.3, -0.8), col.darkened(0.35), 1.0)
			ci.draw_line(c + Vector2(-5.5, 0.8), c + Vector2(-2.3, 2), col.darkened(0.35), 1.0)
			ci.draw_line(c + Vector2(5.5, -2), c + Vector2(2.3, -0.8), col.darkened(0.35), 1.0)
			ci.draw_line(c + Vector2(5.5, 0.8), c + Vector2(2.3, 2), col.darkened(0.35), 1.0)
		"magnet":  # horseshoe with red tips
			ci.draw_arc(c + Vector2(0, -1), 5.5, 0.0, PI, 12, w, 3.0)
			ci.draw_line(c + Vector2(-5.5, -1), c + Vector2(-5.5, -6), Color("ff5a4f"), 3.0)
			ci.draw_line(c + Vector2(5.5, -1), c + Vector2(5.5, -6), Color("ff5a4f"), 3.0)
