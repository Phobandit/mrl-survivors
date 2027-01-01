extends Control
## PC wallpaper behind the login screen and the desktop: the image at WALLPAPER_PATH, scaled to
## cover the screen (keeping its aspect, centered). Without one it falls back to a painted
## gradient with soft light blobs.

const WALLPAPER_PATH := "res://assets/ui/pc/wallpapers/towers.png"
const TOP := Color("1b2350")
const BOTTOM := Color("4a2a63")
const BLOBS := [[Vector2(0.78, 0.28), 0.34, Color(0.65, 0.48, 0.95, 0.10)],
	[Vector2(0.18, 0.75), 0.42, Color(0.3, 0.6, 0.95, 0.08)],
	[Vector2(0.55, 0.95), 0.30, Color(1.0, 0.75, 0.45, 0.07)]]

var dim := 0.0  # 0..1 darkening (the login screen dims it a little)
var _texture: Texture2D = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # pixel art, like the room
	if WALLPAPER_PATH != "" and ResourceLoader.exists(WALLPAPER_PATH):
		_texture = load(WALLPAPER_PATH)
	resized.connect(queue_redraw)


func _draw() -> void:
	var s := size
	if _texture != null:
		var k := maxf(s.x / _texture.get_width(), s.y / _texture.get_height())
		var ts := _texture.get_size() * k
		draw_texture_rect(_texture, Rect2((s - ts) / 2.0, ts), false, Color(0.8, 0.8, 0.8))
	else:
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
			PackedColorArray([TOP, TOP, BOTTOM, BOTTOM]))
		var r0 := minf(s.x, s.y)
		for b in BLOBS:
			var c: Vector2 = b[0] * s
			var col: Color = b[2]
			for i in 14:  # stacked faint circles fake a soft glow
				var f := 1.0 - i / 14.0
				draw_circle(c, r0 * float(b[1]) * f, Color(col, col.a * 0.17))
	if dim > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, dim))
