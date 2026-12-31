extends Node2D
## A collectible on the ground: XP gem, crystal, healing orb or elite chest.
## World handles magnet attraction and collection.

const CurrencyIcon = preload("res://scripts/ui/currency_icon.gd")
const CreatureArt = preload("res://scripts/run/creature_art.gd")

# Test Lab: gems and crystals are spinning pixel sprites (tools/stage_art/blender_items.py). Each file
# is a strip of GEM_FRAMES; the shader steps through it, so a gem never has to redraw to turn.
const GEM_FRAMES := 8
const SPIN_SHADER := "shader_type canvas_item;
varying flat float frame;
void vertex() {
	frame = floor(mod(TIME * 9.0 + abs(MODEL_MATRIX[3].x) * 0.07, %d.0));
}
void fragment() {
	COLOR = texture(TEXTURE, UV + vec2(frame / %d.0, 0.0));
}"
static var _spin: ShaderMaterial
static var _strips := {}  # look -> Texture2D

var kind := "xp"  # "xp", "crystal", "heal", "chest", "token", "event_chest", "camp_chest", "trait_chest", "cache"
var value := 1
var pid := ""  # banner currency id ("token")
var attracted := false
var speed := 0.0
var t := 0.0


func setup(k: String, v: int) -> void:
	kind = k
	value = v


func _ready() -> void:
	set_process(kind in ["token", "event_chest", "camp_chest", "trait_chest", "cache"])  # these animate (bob + pulse)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # baked gems are drawn at half their baked size
	if CreatureArt.skin_c and kind in ["xp", "crystal"]:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


## Color for off-screen indicators; transparent = not worth pointing at.
func indicator_color() -> Color:
	if kind == "token":
		return GameData.CURRENCIES[pid]["color"]
	if kind == "chest":
		return Color("ffd36b")
	if kind == "event_chest":
		return GameData.EVENT_TRAIT_COLOR
	if kind == "camp_chest":
		return GameData.WAR_CHEST_COLOR
	if kind == "trait_chest":
		return GameData.TRAIT_CHEST_COLOR
	if kind == "cache":
		return GameData.CAMPS["small"]["color"]
	return Color(0, 0, 0, 0)


func add_value(v: int) -> void:
	value += v
	queue_redraw()


## An XP gem or crystal (CreatureArt.GEM_LOOKS): one region of the shared baked texture once it
## is ready (thousands of gems then cost almost nothing to draw), else drawn shape by shape.
func _draw_gem_look(look: String) -> void:
	if CreatureArt.skin_c:
		_draw_gem_sprite(look)
		return
	var art: Array = CreatureArt.baked(look, false)
	if art.is_empty():
		CreatureArt.draw_gem(self, look, 1.0)
		return
	if material == null:  # the baked texture holds premultiplied colors (see CreatureArt.premult_material)
		material = CreatureArt.premult_material()
	var region: Rect2 = art[1]
	var k := 1.0 / CreatureArt.BAKE_SCALE
	draw_texture_rect_region(art[0], Rect2(-art[2] * k, region.size * k), region)


func _draw_gem_sprite(look: String) -> void:
	if not _strips.has(look):
		_strips[look] = load("res://assets/pickups/%s.png" % look)
	if _spin == null:
		var shader := Shader.new()
		shader.code = SPIN_SHADER % [GEM_FRAMES, GEM_FRAMES]
		_spin = ShaderMaterial.new()
		_spin.shader = shader
	material = _spin
	var tex: Texture2D = _strips[look]
	var size := Vector2(tex.get_width() / float(GEM_FRAMES), tex.get_height())
	draw_texture_rect_region(tex, Rect2(-(size / 2.0).floor(), size), Rect2(Vector2.ZERO, size))


func _diamond(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, -h), Vector2(w, 0), Vector2(0, h), Vector2(-w, 0)])


func _draw() -> void:
	match kind:
		"xp":
			_draw_gem_look("gem2" if value >= 10 else ("gem1" if value >= 3 else "gem0"))
		"crystal":
			_draw_gem_look("crystal")
		"heal":
			draw_circle(Vector2.ZERO, 9.0, Color("e2443b"))
			draw_rect(Rect2(-5, -1.5, 10, 3), Color.WHITE)
			draw_rect(Rect2(-1.5, -5, 3, 10), Color.WHITE)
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
		"trait_chest":  # a Camp's Trait Chest: a gilded strongbox with a glowing seal
			var col: Color = GameData.TRAIT_CHEST_COLOR
			var pulse := 0.5 + 0.5 * sin(t * 4.0)
			var c := Vector2(0, -4.0 - 3.0 * sin(t * 2.5))
			var ol := CreatureArt.OUTLINE
			draw_set_transform(Vector2(0, 15), 0.0, Vector2(1.0, 0.35))
			draw_circle(Vector2.ZERO, 20.0, Color(0, 0, 0, 0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_circle(c, 32.0 + 5.0 * pulse, Color(col, 0.12 + 0.1 * pulse))
			for i in 6:  # light rays
				var a := t * 0.7 + TAU * i / 6.0
				draw_line(c + Vector2.from_angle(a) * 22.0, c + Vector2.from_angle(a) * (34.0 + 4.0 * pulse), Color(col.lightened(0.4), 0.5), 2.0)
			var body := Rect2(c + Vector2(-18, -8), Vector2(36, 22))
			draw_rect(body, Color("2c3550"))
			var lid := PackedVector2Array([c + Vector2(-18, -8), c + Vector2(-15, -17), c + Vector2(15, -17), c + Vector2(18, -8)])
			CreatureArt.shape(self, lid, Color("3c4a6e"), ol, 2.0)
			draw_rect(Rect2(c + Vector2(-18, -2), Vector2(36, 3)), col)  # gilded band
			draw_rect(body, ol, false, 2.5)
			draw_circle(c + Vector2(0, -4), 5.5, col)  # the seal
			draw_circle(c + Vector2(0, -4), 5.5, ol, false, 1.5)
			draw_circle(c + Vector2(0, -4), 2.0, Color.WHITE)
		"camp_chest":  # a raider's war chest: dark wood, iron bands, bronze glow
			var col: Color = GameData.WAR_CHEST_COLOR
			var pulse := 0.5 + 0.5 * sin(t * 4.0)
			var c := Vector2(0, -4.0 - 3.0 * sin(t * 2.5))
			var ol := CreatureArt.OUTLINE
			draw_set_transform(Vector2(0, 15), 0.0, Vector2(1.0, 0.35))
			draw_circle(Vector2.ZERO, 20.0, Color(0, 0, 0, 0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_circle(c, 34.0 + 5.0 * pulse, Color(col, 0.12 + 0.1 * pulse))
			for i in 8:  # light rays
				var a := -t * 0.6 + TAU * i / 8.0
				draw_line(c + Vector2.from_angle(a) * 24.0, c + Vector2.from_angle(a) * (36.0 + 4.0 * pulse), Color(col.lightened(0.4), 0.5), 2.0)
			var body := Rect2(c + Vector2(-20, -8), Vector2(40, 22))
			var lid := PackedVector2Array([c + Vector2(-20, -8), c + Vector2(-17, -18), c + Vector2(17, -18), c + Vector2(20, -8)])
			draw_rect(body, Color("4a2e1c"))
			draw_rect(Rect2(body.position, Vector2(body.size.x, 7)), Color("5e3b24"))
			CreatureArt.shape(self, lid, Color("6b4428"), ol, 2.0)
			for x in [-12.0, 12.0]:  # iron bands
				draw_rect(Rect2(c + Vector2(x - 3, -18), Vector2(6, 32)), Color("5a5660"))
			draw_rect(body, ol, false, 2.5)
			draw_rect(Rect2(c + Vector2(-5, -10), Vector2(10, 11)), col)
			draw_rect(Rect2(c + Vector2(-5, -10), Vector2(10, 11)), ol, false, 1.5)
			draw_circle(c + Vector2(0, -5), 2.0, ol)
		"cache":  # an Outpost's supply cache: a lidded crate with a sack
			var col: Color = GameData.CAMPS["small"]["color"]
			var pulse := 0.5 + 0.5 * sin(t * 3.0)
			var ol := CreatureArt.OUTLINE
			draw_set_transform(Vector2(0, 12), 0.0, Vector2(1.0, 0.35))
			draw_circle(Vector2.ZERO, 22.0, Color(0, 0, 0, 0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_circle(Vector2(0, -2), 28.0 + 4.0 * pulse, Color(col, 0.1 + 0.08 * pulse))
			draw_circle(Vector2(14, 4), 9.0, ol)
			draw_circle(Vector2(14, 3), 7.5, Color("c9ac78"))  # sack
			draw_line(Vector2(11, -4), Vector2(17, -4), ol, 2.0)
			var box := Rect2(-16, -10, 26, 22)
			draw_rect(box, Color("9a6a3a"))
			draw_rect(Rect2(box.position, Vector2(box.size.x, 7)), Color("b4824c"))
			draw_line(box.position + Vector2(0, 7), box.end, Color("6e4824"), 2.0)
			draw_rect(box, ol, false, 2.0)
			draw_rect(Rect2(-6, -12, 6, 4), col)
