extends "res://scripts/ui/pc/pc_window.gd"
## PC Settings window (Start > Settings): master volume, language and whether tutorials show
## (saved immediately, shared by every user), your lifetime records and the controls. (A user's save is deleted on
## Select User: Delete User.)

signal language_changed

var records_label: Label
var tutorials_check: CheckBox


func _init() -> void:
	title = "Settings"


func _build() -> void:
	content.custom_minimum_size.x = 480
	content.add_theme_constant_override("separation", 10)
	content.add_child(UI.label("Audio", 18, UI.MUTED))
	var volume := UI.volume_row()
	content.add_child(volume)
	content.add_child(UI.label("Language", 18, UI.MUTED))
	# The desktop rebuilds itself in the new language and reopens this window
	content.add_child(UI.language_row(func(): language_changed.emit(), 150.0))
	content.add_child(UI.label("Tutorials", 18, UI.MUTED))
	# This user's own setting (saved in their save, so a new or reset user has tutorials on).
	# Turning them back on shows tutorials still to come; ones skipped or finished stay that way.
	var tut := CheckBox.new()
	tut.text = "Show tutorials"
	tut.add_theme_font_size_override("font_size", 16)
	tut.button_pressed = not Meta.tutorials_off
	# Drawn boxes with a bright border, so an unchecked one still reads as a checkbox (feedback 93)
	tut.add_theme_icon_override("unchecked", _box_icon(false))
	tut.add_theme_icon_override("checked", _box_icon(true))
	tut.add_theme_icon_override("unchecked_disabled", _box_icon(false))
	tut.add_theme_icon_override("checked_disabled", _box_icon(true))
	tut.tooltip_text = "Your own setting: other users on this PC keep theirs. Turned off, the rest of the tutorial is skipped (you still get its gifts)."
	tut.toggled.connect(func(on: bool):
		if not on and Tutorial.is_active():
			Tutorial.skip_part(true)  # ends the one running now, and saves the setting
		else:
			Meta.tutorials_off = not on
			Meta.save_game())
	content.add_child(tut)
	tutorials_check = tut

	content.add_child(HSeparator.new())
	content.add_child(UI.label("Records", 18, UI.MUTED))
	records_label = UI.label("", 15, Color.WHITE)
	content.add_child(records_label)
	_show_records()
	content.add_child(UI.label("Controls", 18, UI.MUTED))
	var controls := UI.wrap_label("Move: WASD / arrows / left stick     Dodge: Space     Pause: Esc", 14, UI.MUTED)
	controls.custom_minimum_size.x = 480  # a wrapping label needs a width, or it grows very tall
	content.add_child(controls)
	volume.get_child(1).call_deferred("grab_focus")  # slider: arrow keys adjust volume


## A 22 px checkbox picture: a light 2 px border round a dark box, with a green tick when checked.
static func _box_icon(checked: bool) -> ImageTexture:
	var n := 22
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var border := Color(0.85, 0.88, 1.0)
	var fill := Color(0.2, 0.55, 0.3) if checked else Color(0.1, 0.1, 0.16)
	for y in n:
		for x in n:
			var edge := x < 2 or y < 2 or x >= n - 2 or y >= n - 2
			img.set_pixel(x, y, border if edge else fill)
	if checked:  # tick: down-right then up-right, 2 px thick
		var pts := []
		for i in 4:
			pts.append(Vector2i(5 + i, 11 + i))
		for i in 8:
			pts.append(Vector2i(8 + i, 14 - i))
		for p in pts:
			for d in [Vector2i(0, 0), Vector2i(0, 1)]:
				img.set_pixelv(p + d, Color.WHITE)
	return ImageTexture.create_from_image(img)


func _show_records() -> void:
	records_label.text = Loc.t("Runs %d    Best time %s    Best kills %d") % [Meta.runs, UI.fmt_time(Meta.best_time), Meta.best_kills]
