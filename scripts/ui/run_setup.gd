extends Control
## Pre-run screen (main menu > Start Run): shows the active hero, lets you pick the stage,
## and starts the run. Heroes are chosen in the Barracks (Haven); "Change hero" goes there
## and comes back here. Esc goes back to the menu.

const UI = preload("res://scripts/ui/ui.gd")
const Starfield = preload("res://scripts/ui/starfield.gd")
const Portrait = preload("res://scripts/ui/hero_portrait.gd")

var main
var start_button: Button
var stage_buttons := {}  # stage id -> Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Starfield.new())

	var m := UI.margin(20)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	var root := UI.vbox(14)
	m.add_child(root)

	var top := UI.hbox()
	root.add_child(top)
	var back := UI.button("< Back", 18, Color("555c78"))
	back.custom_minimum_size = Vector2(120, 68)  # same size as every other menu's Back
	back.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func(): main.show_menu())
	top.add_child(back)
	var title := UI.label("PREPARE FOR THE RUN", 34, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 5)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 120
	top.add_child(spacer)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(center)
	center.add_child(_hero_panel())

	root.add_child(UI.label("Choose a stage", 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var stages := UI.hbox(14)
	stages.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(stages)
	for sid in GameData.STAGE_ORDER:
		var sb := _stage_button(sid)
		stage_buttons[sid] = sb
		stages.add_child(sb)
	_style_stages()
	start_button = UI.button("Start Run", 26, Color("3a6fd8"))
	start_button.custom_minimum_size = Vector2(320, 60)
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_button.pressed.connect(func(): main.start_run())
	root.add_child(start_button)
	start_button.call_deferred("grab_focus")


## The active hero: portrait, name, rank, effective stats, weapon and perk.
func _hero_panel() -> Control:
	var id := Meta.selected_hero
	var h: Dictionary = GameData.HEROES[id]
	var rarity: int = h["rarity"]
	var col: Color = GameData.RARITY_COLORS[rarity]
	var s := Meta.get_hero_stats(id)
	var copies: int = Meta.heroes.get(id, 1)
	var panel := UI.panel(Color(0.07, 0.08, 0.13, 0.96), col.darkened(0.2))
	panel.custom_minimum_size.x = 760
	var row := UI.hbox(22)
	panel.add_child(row)
	var p := Portrait.new()
	p.color = h["color"]
	p.hero_id = id
	p.animate = true
	p.custom_minimum_size = Vector2(170, 170)
	row.add_child(p)
	var v := UI.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	v.add_child(UI.label("Your hero", 14, UI.MUTED))
	v.add_child(UI.label(h["name"], 38, col, HORIZONTAL_ALIGNMENT_LEFT, 4))
	v.add_child(UI.label("%s   -   %s   -   Rank %d / %d" % [h["title"], GameData.RARITY_NAMES[rarity], copies - 1, GameData.MAX_COPIES - 1], 16, UI.GOLD))
	v.add_child(UI.label("Max HP %d     Move speed %d     Damage %+d%%" % [roundi(s["max_hp"]), roundi(s["speed"]), roundi((s["might"] - 1.0) * 100.0)], 17, Color.WHITE))
	var w: Dictionary = GameData.WEAPONS[h["weapon"]]
	var wl := UI.wrap_label("Starting weapon:  %s  -  %s" % [w["name"], w["desc"]], 15, Color(0.88, 0.9, 0.97))
	wl.custom_minimum_size.x = 520
	v.add_child(wl)
	v.add_child(UI.wrap_label("Perk:  %s" % GameData.describe_mods(h["perk"]), 15, Color("9fe8a0")))
	var change := UI.button("Change hero  (Barracks)", 17, Color("5f9de0"))
	change.custom_minimum_size = Vector2(260, 42)
	change.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	change.pressed.connect(func(): main.show_barracks("run_setup"))
	v.add_child(change)
	return panel


## A stage choice: number, name, and either its boss or what unlocks it.
func _stage_button(sid: String) -> Button:
	var s: Dictionary = GameData.STAGES[sid]
	var unlocked := Meta.is_stage_unlocked(sid)
	var b := UI.button("", 16, s["accent"])
	b.custom_minimum_size = Vector2(290, 60)
	b.disabled = not unlocked
	var v := UI.vbox(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_right = -12
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	v.add_child(UI.label("Stage %d: %s" % [s["number"], s["name"]], 17, Color.WHITE if unlocked else Color(0.55, 0.55, 0.62)))
	var boss_name: String = GameData.BOSSES[s["boss"]]["name"]
	var sub := "Boss: %s" % boss_name
	if not unlocked:
		var need: String = s["unlock"]
		sub = "Locked: defeat %s" % GameData.BOSSES[GameData.STAGES[need]["boss"]]["name"]
	elif s["number"] > 1:
		sub += "   (harder)"
	v.add_child(UI.label(sub, 12, UI.MUTED))
	b.tooltip_text = s["desc"]
	b.pressed.connect(func():
		Meta.select_stage(sid)
		_style_stages())
	return b


func _style_stages() -> void:
	for sid in stage_buttons:
		var b: Button = stage_buttons[sid]
		var col: Color = GameData.STAGES[sid]["accent"]
		var on: bool = sid == Meta.selected_stage
		b.add_theme_stylebox_override("normal", UI.style(col.darkened(0.45) if on else col.darkened(0.75), Color.WHITE if on else col.darkened(0.3), 10, 3 if on else 2))
		b.add_theme_stylebox_override("hover", UI.style(col.darkened(0.35) if on else col.darkened(0.55), Color.WHITE if on else col.lightened(0.2), 10, 3 if on else 2))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		main.show_menu()
