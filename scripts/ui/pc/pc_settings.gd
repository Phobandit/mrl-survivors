extends "res://scripts/ui/pc/pc_window.gd"
## PC Settings window (Start > Settings): master volume and language (saved immediately,
## shared by every user), your lifetime records, the controls, and Reset progress (two clicks).

signal language_changed

var records_label: Label
var reset_button: Button
var reset_armed := false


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

	content.add_child(HSeparator.new())
	var reset_row := UI.hbox(12)
	content.add_child(reset_row)
	var note := UI.wrap_label("Erase all progress: heroes, gear, currencies, Haven and records. Settings are kept.", 13, UI.MUTED)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.custom_minimum_size.x = 310
	reset_row.add_child(note)
	reset_button = UI.button("Reset progress", 14, Color("6b3333"))
	reset_button.custom_minimum_size = Vector2(150, 40)
	reset_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset_button.pressed.connect(_on_reset)
	reset_row.add_child(reset_button)
	volume.get_child(1).call_deferred("grab_focus")  # slider: arrow keys adjust volume


func _show_records() -> void:
	records_label.text = Loc.t("Runs %d    Best time %s    Best kills %d") % [Meta.runs, UI.fmt_time(Meta.best_time), Meta.best_kills]


## Two clicks: the first arms it ("Erase all?"), the second erases everything (Meta.reset).
func _on_reset() -> void:
	if not reset_armed:
		reset_armed = true
		reset_button.text = "Erase all?"
		reset_button.tooltip_text = "Click again to erase ALL progress"
		return
	Meta.reset()
	reset_armed = false
	reset_button.text = "Progress erased"
	reset_button.disabled = true
	_show_records()
