extends Control
## Pre-run screen (the PC desktop's MRL-Survivors icon): shows the active hero, lets you pick the stage, lists
## the Workshop tools the run starts with (all their charges), and starts the run. Heroes are chosen in the Barracks (Haven); "Change hero" goes there
## and comes back here. Every run ends back here; Exit Program (bottom left) or Esc closes the
## program and returns to the PC desktop.

const UI = preload("res://scripts/ui/ui.gd")
const Starfield = preload("res://scripts/ui/starfield.gd")
const Portrait = preload("res://scripts/ui/hero_portrait.gd")

var main
var start_button: Button
var exit_button: Button
var stage_buttons := {}  # stage id -> Button
var tools_row: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Starfield.new())

	var m := UI.margin(20)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	var root := UI.vbox(10)
	m.add_child(root)

	# The game mode (MRL-Survivors or Test Lab) heads the screen.
	var gm: Dictionary = GameData.GAME_MODES.get(main.game_mode if main != null else "standard", GameData.GAME_MODES["standard"])
	var title := UI.label(gm["title"], 34, gm["color"], HORIZONTAL_ALIGNMENT_CENTER, 5)
	title.custom_minimum_size.y = 52
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(title)
	if gm.has("desc"):  # one line under a slimmer title, so the screen still fits
		title.custom_minimum_size.y = 36
		root.add_theme_constant_override("separation", 6)
		root.add_child(UI.label(gm["desc"], 14, gm["color"].lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER))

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
	root.add_child(UI.label("Workshop tools  (every run starts with all their charges)", 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	tools_row = UI.hbox(14)
	tools_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(tools_row)
	_build_tools()
	start_button = UI.button("Start Run", 26, Color("3a6fd8"))
	start_button.custom_minimum_size = Vector2(320, 56)
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_button.pressed.connect(func(): main.start_run())
	root.add_child(start_button)
	start_button.call_deferred("grab_focus")
	Tutorial.tag(start_button, "start_run")

	# Exit Program: closes MRL-Survivors and goes back to the PC desktop (Esc too). Runs end
	# back on this screen, so this is the only way out.
	exit_button = UI.button("Exit Program", 16, Color("8a3b3b"))
	exit_button.custom_minimum_size = Vector2(170, 44)
	exit_button.anchor_top = 1
	exit_button.anchor_bottom = 1
	exit_button.offset_left = 20
	exit_button.offset_right = 190
	exit_button.offset_top = -64
	exit_button.offset_bottom = -20
	exit_button.pressed.connect(exit_program)
	add_child(exit_button)
	Tutorial.tag(exit_button, "exit_program")
	Tutorial.notify("run_setup_shown")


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
	p.custom_minimum_size = Vector2(150, 150)
	row.add_child(p)
	var v := UI.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	v.add_child(UI.label("Your hero", 14, UI.MUTED))
	v.add_child(UI.label(h["name"], 38, col, HORIZONTAL_ALIGNMENT_LEFT, 4))
	v.add_child(UI.label(Loc.t("%s   -   %s   -   Rank %d / %d") % [h["title"], GameData.RARITY_NAMES[rarity], copies - 1, GameData.MAX_COPIES - 1], 16, UI.GOLD))
	v.add_child(UI.label(Loc.t("Max HP %d     Move speed %d     Damage %+d%%") % [roundi(s["max_hp"]), roundi(s["speed"]), roundi((s["might"] - 1.0) * 100.0)], 17, Color.WHITE))
	var w: Dictionary = GameData.WEAPONS[h["weapon"]]
	var wl := UI.wrap_label(Loc.t("Starting weapon:  %s  -  %s") % [w["name"], w["desc"]], 15, Color(0.88, 0.9, 0.97))
	wl.custom_minimum_size.x = 520
	v.add_child(wl)
	v.add_child(UI.wrap_label(Loc.t("Perk:  %s") % GameData.describe_mods(h["perk"]), 15, Color("9fe8a0")))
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
	v.add_child(UI.label(Loc.t("Stage %d: %s") % [s["number"], s["name"]], 17, Color.WHITE if unlocked else Color(0.55, 0.55, 0.62)))
	var boss_name: String = GameData.BOSSES[s["boss"]]["name"]
	var sub := Loc.t("Boss: %s") % boss_name
	if not unlocked:
		var need: String = s["unlock"]
		sub = Loc.t("Locked: defeat %s") % GameData.BOSSES[GameData.STAGES[need]["boss"]]["name"]
	elif s["number"] > 1:
		sub += Loc.t("   (harder)")
	v.add_child(UI.label(sub, 12, UI.MUTED))
	b.tooltip_text = s["desc"]
	b.pressed.connect(func():
		Meta.select_stage(sid)
		_style_stages())
	return b


## One card per Workshop tool: its charges per run, or how to get it.
func _build_tools() -> void:
	for id in GameData.CONSUMABLE_ORDER:
		var c: Dictionary = GameData.CONSUMABLES[id]
		var n := Meta.tool_charges(id)
		var col: Color = c["color"]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UI.style(col.darkened(0.8) if n > 0 else Color(0.1, 0.1, 0.13), col.darkened(0.3) if n > 0 else Color(0.25, 0.27, 0.35), 10, 2, 8.0))
		card.tooltip_text = Loc.t("%s: %s\nBuild and upgrade it in the Workshop's Craft tab (Haven).") % [c["name"], c["desc"]]
		card.custom_minimum_size.x = 190
		tools_row.add_child(card)
		var text := UI.vbox(0)
		card.add_child(text)
		text.add_child(UI.label(c["name"], 15, col.lightened(0.25) if n > 0 else Color(0.55, 0.55, 0.62)))
		var sub := (Loc.t("%d charge%s per run") % [n, Loc.s(n)]) if n > 0 else "Not built yet (Workshop)"
		text.add_child(UI.label(sub, 12, UI.GOLD if n > 0 else UI.MUTED))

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
		exit_program()


## Closes MRL-Survivors: back to the PC desktop.
func exit_program() -> void:
	main.show_pc("desktop")
