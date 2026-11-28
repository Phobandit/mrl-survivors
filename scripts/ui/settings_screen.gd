extends Control
## Settings: currently just master volume. Changes save immediately. Esc or Back returns.

const UI = preload("res://scripts/ui/ui.gd")
const Starfield = preload("res://scripts/ui/starfield.gd")

var main


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Starfield.new())
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel()
	center.add_child(panel)
	var v := UI.vbox(20)
	v.custom_minimum_size.x = 520
	panel.add_child(v)

	v.add_child(UI.label("SETTINGS", 40, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 5))
	v.add_child(UI.label("Audio", 20, UI.MUTED))
	var row := UI.volume_row()
	v.add_child(row)
	v.add_child(HSeparator.new())
	var back := UI.button("Back", 20, Color("555c78"))
	back.custom_minimum_size = Vector2(200, 48)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): main.show_menu())
	v.add_child(back)
	row.get_child(1).call_deferred("grab_focus")  # slider: arrow keys adjust volume


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		main.show_menu()
