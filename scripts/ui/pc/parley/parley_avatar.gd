extends Control
## A round avatar for a Parley profile (parley_store.gd profile()): the hero's portrait cropped
## to the head, an image, or colored initials. Optional status dot at the bottom right, cut
## into the avatar's edge.

const PT = preload("res://scripts/ui/pc/parley/parley_theme.gd")
const Portrait = preload("res://scripts/ui/hero_portrait.gd")
# How much bigger than the circle the portrait is drawn, and where its head sits (fractions
# of the circle): drawn chibi heroes, and heroes with artwork
const DRAWN_ZOOM := 1.7
const DRAWN_HEAD_Y := 0.44
const ART_ZOOM := 2.3
const ART_HEAD_Y := 0.27

var profile: Dictionary
var diameter := 40.0
var show_status := false
var ring := PT.SIDEBAR  # background color behind the status dot (the cutout)
var dim := false            # offline members are drawn faded


func _init(p: Dictionary = {}, d: float = 40.0, status: bool = false) -> void:
	profile = p
	diameter = d
	show_status = status


func _ready() -> void:
	custom_minimum_size = Vector2(diameter, diameter)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if dim:
		modulate = Color(1, 1, 1, 0.45)
	var disc := Control.new()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW  # the portrait stays inside the circle
	disc.size = Vector2(diameter, diameter)
	var col: Color = profile.get("color", Color("5865f2"))
	var hero: String = profile.get("hero", "")
	var initials := _initials(String(profile.get("name", "?")))
	disc.draw.connect(func():
		var r := diameter / 2.0
		disc.draw_circle(Vector2(r, r), r, col.darkened(0.45) if hero != "" else col.darkened(0.2))
		if hero == "" and _texture() == null:
			var font := disc.get_theme_default_font()
			var fs := int(diameter * 0.4)
			var w := font.get_string_size(initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			disc.draw_string(font, Vector2(r - w / 2.0, r + fs * 0.36), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE))
	add_child(disc)

	if hero != "":
		var has_art := GameData.hero_sprite(hero) != null
		var zoom := ART_ZOOM if has_art else DRAWN_ZOOM
		var p := Portrait.new()
		p.hero_id = hero
		p.color = col
		p.size = Vector2.ONE * diameter * zoom
		# Center the face (HEAD_Y of the way down the portrait) in the circle
		var head_y := (ART_HEAD_Y if has_art else DRAWN_HEAD_Y) * p.size.y
		p.position = Vector2((diameter - p.size.x) / 2.0, diameter * 0.5 - head_y)
		disc.add_child(p)
	elif _texture() != null:
		var tr := TextureRect.new()
		tr.texture = _texture()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.size = Vector2(diameter, diameter)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc.add_child(tr)

	if show_status:
		var dot := Control.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.size = Vector2(diameter, diameter)
		var status := String(profile.get("status", "offline"))
		dot.draw.connect(func():
			var r := maxf(diameter * 0.16, 4.0)
			var c := Vector2(diameter - r, diameter - r)
			dot.draw_circle(c, r + 2.5, ring)
			dot.draw_circle(c, r, PT.STATUS.get(status, PT.STATUS["offline"]))
			if status == "offline":
				dot.draw_circle(c, r * 0.45, ring)
			elif status == "idle":
				dot.draw_circle(c + Vector2(-r * 0.45, -r * 0.45), r * 0.6, ring))
		add_child(dot)


func _texture() -> Texture2D:
	var a := String(profile.get("avatar", ""))
	if a.begins_with("res://") and ResourceLoader.exists(a):
		return load(a)
	return null


static func _initials(n: String) -> String:
	var parts := n.strip_edges().split(" ", false)
	if parts.is_empty():
		return "?"
	var s := parts[0].substr(0, 1)
	if parts.size() > 1 and parts[0].length() > 0 and parts[0].unicode_at(0) < 0x2E80:  # not for CJK names
		s += parts[parts.size() - 1].substr(0, 1)
	return s.to_upper()
