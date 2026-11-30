extends "res://scripts/ui/pc/pc_window.gd"
## PC Settings window (Start > Settings): master volume and language (saved immediately,
## shared by every user), your lifetime records and the controls. (A user's save is deleted on
## Select User: Delete User.)

signal language_changed

var records_label: Label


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


func _show_records() -> void:
	records_label.text = Loc.t("Runs %d    Best time %s    Best kills %d") % [Meta.runs, UI.fmt_time(Meta.best_time), Meta.best_kills]
