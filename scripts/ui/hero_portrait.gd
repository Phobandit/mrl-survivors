extends Control
## Draws a hero the same way they look in a run (body, cape, eyes), scaled to fit.
## Locked heroes show as a dark silhouette with a question mark.

const CreatureArt = preload("res://scripts/run/creature_art.gd")
var color := Color.WHITE
var locked := false
var t := 0.0
var animate := false
var hero_id := ""  # set it so heroes with artwork (GameData "sprite") show their picture

# Artwork is 256 x 256 with the figure standing from about y 18 to y 242.
const ART_SIZE := 256.0
const ART_FEET := 242.0
const ART_HEIGHT := 224.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_process(animate)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var tex := GameData.hero_sprite(hero_id)
	if tex != null:
		_draw_art(tex)
		return
	# The same chibi figure the hero is in a run (creature_art.gd), fitted to the control
	var h := minf(size.y * 0.84, size.x * 1.15)  # ears and spikes reach a little above h
	var bob := sin(t * 3.0) * 0.04
	CreatureArt.draw_hero(self, Vector2(size.x / 2.0, size.y * 0.97), h, color, 1.0,
		{"style": CreatureArt.hero_style(hero_id), "locked": locked, "bob": bob})
	if locked:
		var font := ThemeDB.fallback_font
		var fs := int(h * 0.3)
		var w := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(size.x / 2.0 - w / 2.0, size.y * 0.97 - h * 0.6), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.45, 0.47, 0.58))


## Hand-drawn hero art, fitted to the control's height, standing on a shadow.
## Locked: a dark silhouette of the same art with a question mark.
func _draw_art(tex: Texture2D) -> void:
	var k := size.y * 0.98 / ART_HEIGHT
	var bob := sin(t * 3.0) * size.y * 0.012
	var feet := Vector2(size.x / 2.0, size.y * 0.99 - bob)
	draw_set_transform(Vector2(size.x / 2.0, size.y * 0.97), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, size.y * 0.22, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var rect := Rect2(feet - Vector2(ART_SIZE / 2.0, ART_FEET) * k, Vector2(ART_SIZE, ART_SIZE) * k)
	draw_texture_rect(tex, rect, false, Color(0.13, 0.14, 0.2) if locked else Color.WHITE)
	if locked:
		var font := ThemeDB.fallback_font
		var fs := int(size.y * 0.35)
		var w := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(size.x / 2.0 - w / 2.0, size.y * 0.62), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.45, 0.47, 0.58))
