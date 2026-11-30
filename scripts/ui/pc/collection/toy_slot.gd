extends Control
## One display position in a Collection case: the toy standing on its spot with a warm glow
## under it and a copy badge (gold at the max), or, if not owned yet, a dark silhouette on an
## empty stand marked "?". Click or focus it (arrow keys / d-pad) to show its details.

signal chosen(id: String)

const ToyArt = preload("res://scripts/ui/toy_art.gd")
const GOLD := Color("ffd36b")

var toy_id := ""
var copies := 0
var _hover := false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	copies = int(Meta.relics.get(toy_id, 0))
	tooltip_text = String(GameData.RELICS[toy_id]["name"]) if copies > 0 else "?"
	mouse_entered.connect(func():
		_hover = true
		Sfx.play("hover")
		queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		queue_redraw())
	focus_entered.connect(func():
		queue_redraw()
		chosen.emit(toy_id))
	focus_exited.connect(queue_redraw)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		Sfx.play("click")
		grab_focus()
		chosen.emit(toy_id)


func _draw() -> void:
	var owned := copies > 0
	var foot := Vector2(size.x / 2.0, size.y - 6.0)
	# The spot it stands on: a warm pool of light when owned, an empty grey stand when not
	if owned:
		for i in 5:
			var f := 1.0 - i / 5.0
			draw_set_transform(foot, 0.0, Vector2(1.0, 0.28))
			draw_circle(Vector2.ZERO, size.x * 0.42 * f, Color(1.0, 0.82, 0.5, 0.08))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_set_transform(foot, 0.0, Vector2(1.0, 0.25))
		draw_circle(Vector2.ZERO, size.x * 0.26, Color(0.25, 0.25, 0.3, 0.9))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ToyArt.draw_toy(self, toy_id, Rect2(Vector2(8, 22), Vector2(size.x - 16, size.y - 30)), not owned)
	if not owned:
		var font := get_theme_default_font()
		var fs := int(clampf(size.y * 0.16, 14, 30))
		var w := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(font, Vector2(size.x / 2.0 - w / 2.0, size.y * 0.55), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(size.x / 2.0 - w / 2.0, size.y * 0.55), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.75, 0.75, 0.85))
	else:  # copy badge, top right; gold at the max
		var maxed := copies >= GameData.MAX_RELIC_COPIES
		var text := "%d/%d" % [copies, GameData.MAX_RELIC_COPIES] if maxed else "x%d" % copies
		var font := get_theme_default_font()
		var fs := 12
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var br := Rect2(Vector2(size.x - tw - 16, 4), Vector2(tw + 12, 18))
		var sb := StyleBoxFlat.new()
		sb.bg_color = GOLD if maxed else Color(0.08, 0.07, 0.1, 0.85)
		sb.border_color = GOLD.darkened(0.3) if maxed else Color(1, 1, 1, 0.25)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(9)
		draw_style_box(sb, br)
		draw_string(font, br.position + Vector2(6, 13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("2a1d00") if maxed else Color.WHITE)
	if has_focus() or _hover:  # selection frame
		var sel := StyleBoxFlat.new()
		sel.bg_color = Color(1, 1, 1, 0.0)
		sel.border_color = Color(1.0, 0.9, 0.6, 0.9 if has_focus() else 0.45)
		sel.set_border_width_all(2)
		sel.set_corner_radius_all(8)
		draw_style_box(sel, Rect2(Vector2(2, 2), size - Vector2(4, 4)))
