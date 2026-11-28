extends Control
## Pre-run screen (main menu > Start Run): shows the active hero, lets you pick the stage and
## pack Workshop consumables (Meta.packing), and starts the run. Heroes are chosen in the Barracks (Haven); "Change hero" goes there
## and comes back here. Esc goes back to the menu.

const UI = preload("res://scripts/ui/ui.gd")
const Starfield = preload("res://scripts/ui/starfield.gd")
const Portrait = preload("res://scripts/ui/hero_portrait.gd")

var main
var start_button: Button
var stage_buttons := {}  # stage id -> Button
var pack_row: HBoxContainer
var pack_buttons := {}   # "<consumable id>_minus" / "_plus" -> Button (for tests)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Starfield.new())

	var m := UI.margin(20)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	var root := UI.vbox(10)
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
	root.add_child(UI.label("Pack consumables  (up to %d of each; only the ones you use are spent)" % GameData.CONSUMABLE_CARRY_LIMIT, 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	pack_row = UI.hbox(14)
	pack_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(pack_row)
	_build_packing()
	start_button = UI.button("Start Run", 26, Color("3a6fd8"))
	start_button.custom_minimum_size = Vector2(320, 56)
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
	p.custom_minimum_size = Vector2(150, 150)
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


## One card per consumable: stock, and - / + to choose how many to take (Meta.packing).
func _build_packing() -> void:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focus_name := String(focused.name) if focused != null and pack_row.is_ancestor_of(focused) else ""
	for c in pack_row.get_children():
		pack_row.remove_child(c)
		c.queue_free()
	pack_buttons.clear()
	for id in GameData.CONSUMABLE_ORDER:
		var c: Dictionary = GameData.CONSUMABLES[id]
		var stock := Meta.consumable_count(id)
		var packed := Meta.packed_count(id)
		var col: Color = c["color"]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UI.style(col.darkened(0.8) if stock > 0 else Color(0.1, 0.1, 0.13), col.darkened(0.3) if packed > 0 else Color(0.25, 0.27, 0.35), 10, 2, 8.0))
		card.tooltip_text = "%s: %s\nCraft more in the Workshop (Haven)." % [c["name"], c["desc"]]
		pack_row.add_child(card)
		var row := UI.hbox(8)
		card.add_child(row)
		var text := UI.vbox(0)
		text.custom_minimum_size.x = 140
		row.add_child(text)
		text.add_child(UI.label(c["name"], 15, col.lightened(0.25) if stock > 0 else Color(0.55, 0.55, 0.62)))
		text.add_child(UI.label("Stock %d" % stock, 12, UI.MUTED))
		var minus := UI.button("-", 18, Color("555c78"))
		minus.name = "Pack_%s_minus" % id
		minus.custom_minimum_size = Vector2(38, 38)
		minus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		minus.disabled = packed <= 0
		minus.pressed.connect(func(): _pack(id, -1))
		row.add_child(minus)
		var n := UI.label(str(packed), 20, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		n.custom_minimum_size.x = 22
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(n)
		var plus := UI.button("+", 18, col.darkened(0.2))
		plus.name = "Pack_%s_plus" % id
		plus.custom_minimum_size = Vector2(38, 38)
		plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		plus.disabled = packed >= mini(stock, GameData.CONSUMABLE_CARRY_LIMIT)
		plus.pressed.connect(func(): _pack(id, 1))
		row.add_child(plus)
		pack_buttons[id + "_minus"] = minus
		pack_buttons[id + "_plus"] = plus
	if focus_name != "":
		var target = pack_row.find_child(focus_name, true, false)
		if target != null and not target.disabled:
			target.call_deferred("grab_focus")
		elif start_button != null:
			start_button.call_deferred("grab_focus")


func _pack(id: String, delta: int) -> void:
	Meta.set_packing(id, Meta.packed_count(id) + delta)
	_build_packing()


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
