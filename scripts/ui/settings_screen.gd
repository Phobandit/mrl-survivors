extends Control
## Settings: master volume and language. Changes save immediately. Esc or Back returns.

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
	# Language: one button per language, the current one highlighted. Each name is written in
	# its own language (never translated), so you can always find your way back.
	v.add_child(UI.label("Language", 20, UI.MUTED))
	var langs := UI.hbox(12)
	v.add_child(langs)
	for l in Loc.LANGUAGES:
		var on: bool = Loc.language == l[0]
		var b := UI.button(l[1], 18, Color("3a6fd8") if on else Color("444a60"))
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.name = "Lang_" + l[0]
		b.custom_minimum_size = Vector2(170, 44)
		if on:
			b.add_theme_stylebox_override("normal", UI.style(Color("3a6fd8").darkened(0.2), Color.WHITE, 10, 2))
		b.pressed.connect(func():
			if Loc.language != l[0]:
				Loc.set_language(l[0])
				Sfx.play("click")
				main.show_settings())  # rebuild in the new language
		langs.add_child(b)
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
