extends Control
## Haven: the home base, reached from the main menu. A night-time town (TownBackdrop) with
## five buildings (TownBuilding, GameData.BASE_BUILDINGS) that work as menu buttons. Each one
## opens its menu: a building whose "screen" is set opens that screen (Main.show_<screen>()),
## the rest open a placeholder panel that shows the building's level and what it will hold.
## Mouse: hover + click. Keys: arrows pick a building, Enter opens it, Esc goes back.

const UI = preload("res://scripts/ui/ui.gd")
const Backdrop = preload("res://scripts/ui/town_backdrop.gd")
const Building = preload("res://scripts/ui/town_building.gd")
const FRONT_SCALE := 1.2
const BACK_SCALE := 1.02  # the back row stands a little farther away

var main
var backdrop: Control
var buildings := {}   # id -> TownBuilding
var order: Array = []  # building ids from left to right
var back_button: Button
var modal: Control = null
var open_id := ""     # building whose panel is open
var last_id := ""     # focused again when its panel closes


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop = Backdrop.new()
	add_child(backdrop)
	_build_buildings()
	_build_top_bar()
	var hint := UI.label("Click a building to enter      Arrows: choose  -  Enter: open  -  Esc: back", 14, Color(0.6, 0.63, 0.75), HORIZONTAL_ALIGNMENT_CENTER, 3)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_top = -34
	hint.offset_bottom = -12
	hint.offset_left = -400
	hint.offset_right = 400
	add_child(hint)
	resized.connect(_layout)
	_layout.call_deferred()


func _build_buildings() -> void:
	order = GameData.BASE_BUILDINGS.keys()
	order.sort_custom(func(a, b): return GameData.BASE_BUILDINGS[a]["x"] < GameData.BASE_BUILDINGS[b]["x"])
	# Back row first, so the front row draws over it
	var by_row := order.duplicate()
	by_row.sort_custom(func(a, b): return int(GameData.BASE_BUILDINGS[a]["row"]) < int(GameData.BASE_BUILDINGS[b]["row"]))
	for id in by_row:
		var b := Building.new()
		b.setup(id)
		b.name = "Building_" + id
		b.activated.connect(_open_building)
		add_child(b)
		var s := FRONT_SCALE if int(GameData.BASE_BUILDINGS[id]["row"]) == 1 else BACK_SCALE
		b.scale = Vector2(s, s)
		buildings[id] = b
	for i in order.size():  # arrow keys walk left / right through the town
		var b: Control = buildings[order[i]]
		b.focus_neighbor_left = buildings[order[maxi(0, i - 1)]].get_path()
		b.focus_neighbor_right = buildings[order[mini(order.size() - 1, i + 1)]].get_path()
		b.focus_neighbor_top = NodePath()  # set to the Back button once it exists


func _build_top_bar() -> void:
	var bar := UI.margin(20)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	var row := UI.hbox(18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(row)
	# Back sits top-left, the same place and size as on every other menu screen
	back_button = UI.button("< Back", 18, Color("555c78"))
	back_button.custom_minimum_size = Vector2(120, 68)
	back_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	back_button.pressed.connect(func(): main.show_menu())
	row.add_child(back_button)
	var titles := UI.vbox(0)
	titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(titles)
	titles.add_child(UI.label(GameData.BASE_NAME.to_upper(), 40, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 5))
	titles.add_child(UI.label("Your home between runs. Each building will open its own menu.", 15, UI.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 3))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var wallet_panel := PanelContainer.new()
	wallet_panel.add_theme_stylebox_override("panel", UI.style(Color(0.05, 0.06, 0.1, 0.8), Color(0.28, 0.33, 0.5), 10, 1, 10.0))
	wallet_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wallet_panel.add_child(UI.wallet(16))
	row.add_child(wallet_panel)
	for id in buildings:
		buildings[id].focus_neighbor_top = buildings[id].get_path_to(back_button)
	back_button.focus_neighbor_bottom = back_button.get_path_to(buildings[order[middle()]])


## Stands each building on its row's ground line, at its share of the screen width.
func _layout() -> void:
	var w := size.x
	var h := size.y
	for id in buildings:
		var b: Control = buildings[id]
		var d: Dictionary = GameData.BASE_BUILDINGS[id]
		var front := int(d["row"]) == 1
		var s := FRONT_SCALE if front else BACK_SCALE
		var ground := h * (Backdrop.FRONT_ROW if front else Backdrop.BACK_ROW)
		# The pivot is the control's bottom center; the ground line sits PLATE_H above it.
		b.position = Vector2(w * float(d["x"]) - Building.SIZE.x / 2.0, ground - (Building.SIZE.y - Building.PLATE_H * s))


func middle() -> int:
	return int(order.size() / 2.0)


# --- Building menus ------------------------------------------------------------------------

func _open_building(id: String) -> void:
	if modal != null:
		return
	last_id = id
	var screen: String = GameData.BASE_BUILDINGS[id].get("screen", "")
	if screen != "" and main != null and main.has_method("show_" + screen):
		main.call("show_" + screen)
		return
	_show_placeholder(id)


## Placeholder menu for a building that has no screen yet: name, level, what it's for.
func _show_placeholder(id: String) -> void:
	var d: Dictionary = GameData.BASE_BUILDINGS[id]
	var col: Color = d["color"]
	var level := Meta.building_level(id)
	open_id = id
	modal = ColorRect.new()
	modal.color = Color(0, 0, 0, 0.6)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var panel := UI.panel(Color(0.07, 0.07, 0.11, 0.97), col)
	center.add_child(panel)
	var v := UI.vbox(12)
	v.custom_minimum_size.x = 520
	panel.add_child(v)

	v.add_child(UI.label(d["name"].to_upper(), 36, col.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER, 4))
	var lv_row := UI.hbox(8)
	lv_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(lv_row)
	lv_row.add_child(UI.label("Level %d / %d" % [level, GameData.BASE_MAX_LEVEL], 17, UI.GOLD))
	for i in GameData.BASE_MAX_LEVEL:  # level pips
		var pip := PanelContainer.new()
		pip.custom_minimum_size = Vector2(18, 10)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.add_theme_stylebox_override("panel", UI.style(UI.GOLD if i < level else Color(0.2, 0.2, 0.26), Color(0, 0, 0, 0), 3, 0, 0.0))
		lv_row.add_child(pip)
	v.add_child(UI.wrap_label(d["blurb"], 16, Color(0.88, 0.88, 0.95), HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(HSeparator.new())
	var future := UI.panel(col.darkened(0.82), col.darkened(0.4))
	v.add_child(future)
	var fv := UI.vbox(4)
	future.add_child(fv)
	fv.add_child(UI.label("Coming soon", 18, col.lightened(0.2)))
	fv.add_child(UI.wrap_label(d["future"], 15, UI.MUTED))
	fv.add_child(UI.wrap_label("This building is a placeholder: its menu will go here.", 13, Color(0.55, 0.58, 0.7)))

	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var upgrade := UI.button("Upgrade  (not yet)" if level < GameData.BASE_MAX_LEVEL else "Fully upgraded", 17, col.darkened(0.2))
	upgrade.custom_minimum_size = Vector2(210, 46)
	upgrade.disabled = true
	upgrade.tooltip_text = "Building upgrades will cost resources once this building's menu exists."
	row.add_child(upgrade)
	var close := UI.button("Close", 17, Color("555c78"))
	close.custom_minimum_size = Vector2(150, 46)
	close.pressed.connect(_close_placeholder)
	row.add_child(close)
	close.call_deferred("grab_focus")


func _close_placeholder() -> void:
	if modal == null:
		return
	modal.queue_free()
	modal = null
	open_id = ""
	if buildings.has(last_id):
		buildings[last_id].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if modal != null:
			_close_placeholder()
		else:
			main.show_menu()
	elif modal == null and get_viewport().gui_get_focus_owner() == null and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_accept")):
		# Nothing focused yet (mouse users never need it): the first key press picks a building.
		get_viewport().set_input_as_handled()
		buildings[order[middle()]].grab_focus()
