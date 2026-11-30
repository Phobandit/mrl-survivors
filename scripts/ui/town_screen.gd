extends Control
## Haven: the home base, reached from the PC desktop's Haven icon. A night-time town (TownBackdrop) with
## five buildings (TownBuilding, GameData.BASE_BUILDINGS) that work as menu buttons. Each one
## opens its menu: a building whose "screen" is set opens that screen (Main.show_<screen>()),
## the Workshop opens its own panel (workshop_panel.gd), and the rest open a placeholder panel
## with the building's level and its Upgrade button. The Upgrades button in the top bar lists
## every building with its upgrade cost (the only way to upgrade buildings that open a screen).
## Mouse: hover + click. Keys: arrows pick a building, Enter opens it, Esc goes back.

const UI = preload("res://scripts/ui/ui.gd")
const Backdrop = preload("res://scripts/ui/town_backdrop.gd")
const Building = preload("res://scripts/ui/town_building.gd")
const WorkshopPanel = preload("res://scripts/ui/workshop_panel.gd")
const FRONT_SCALE := 1.2
const BACK_SCALE := 1.02  # the back row stands a little farther away

var main
var backdrop: Control
var buildings := {}   # id -> TownBuilding
var order: Array = []  # building ids from left to right
var back_button: Button
var upgrades_button: Button
var wallet_panel: PanelContainer
var modal: Control = null
var modal_box: VBoxContainer = null  # the open panel's content, rebuilt when progress changes
var open_id := ""     # building whose panel is open ("upgrades" for the Upgrades list)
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
	Meta.changed.connect(_on_progress_changed)


## Deposits, upgrades and crafting change the wallet and levels: redraw what shows them.
func _on_progress_changed() -> void:
	if not is_inside_tree():
		return
	_refresh_wallet()
	for id in buildings:
		buildings[id].level = Meta.building_level(id)
	if modal != null:
		_rebuild_modal()


func _refresh_wallet() -> void:
	for c in wallet_panel.get_children():
		c.queue_free()
	wallet_panel.add_child(UI.wallet(16, GameData.TOWN_CURRENCIES))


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
	back_button.pressed.connect(_back)
	row.add_child(back_button)
	var titles := UI.vbox(0)
	titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(titles)
	titles.add_child(UI.label(GameData.BASE_NAME.to_upper(), 40, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 5))
	titles.add_child(UI.label("Your home between runs.", 15, UI.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 3))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	upgrades_button = UI.button("Upgrades", 17, Color("c0733a"))
	upgrades_button.custom_minimum_size = Vector2(140, 48)
	upgrades_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	upgrades_button.tooltip_text = Loc.t("Upgrade any building with %s") % GameData.MATERIALS_NAME
	upgrades_button.pressed.connect(_show_upgrades)
	row.add_child(upgrades_button)
	wallet_panel = PanelContainer.new()
	wallet_panel.add_theme_stylebox_override("panel", UI.style(Color(0.05, 0.06, 0.1, 0.8), Color(0.28, 0.33, 0.5), 10, 1, 10.0))
	wallet_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(wallet_panel)
	_refresh_wallet()
	for id in buildings:
		buildings[id].focus_neighbor_top = buildings[id].get_path_to(back_button)
	back_button.focus_neighbor_bottom = back_button.get_path_to(buildings[order[middle()]])
	back_button.focus_neighbor_right = back_button.get_path_to(upgrades_button)
	upgrades_button.focus_neighbor_left = upgrades_button.get_path_to(back_button)
	upgrades_button.focus_neighbor_bottom = upgrades_button.get_path_to(buildings[order[middle()]])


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
	_open_panel(id)


## Opens a building's panel (or "upgrades" for the Upgrades list) in a modal over the town.
func _open_panel(id: String) -> void:
	if modal != null:
		return
	open_id = id
	modal = ColorRect.new()
	modal.color = Color(0, 0, 0, 0.6)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal)
	_rebuild_modal()


## (Re)builds the open panel's content, keeping keyboard focus on the same button by name.
func _rebuild_modal() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var focus_name := String(focused.name) if focused != null and modal.is_ancestor_of(focused) else ""
	for c in modal.get_children():
		modal.remove_child(c)
		c.queue_free()
	var col: Color = Color("c0733a") if open_id == "upgrades" else GameData.BASE_BUILDINGS[open_id]["color"]
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var panel := UI.panel(Color(0.07, 0.07, 0.11, 0.97), col)
	center.add_child(panel)
	modal_box = UI.vbox(12)
	modal_box.custom_minimum_size.x = 560
	panel.add_child(modal_box)
	var default_focus: Control
	if open_id == "upgrades":
		default_focus = _build_upgrades(modal_box)
	elif open_id == "workshop":
		default_focus = WorkshopPanel.build(self, modal_box)
	else:
		default_focus = _build_placeholder(modal_box, open_id)
	var target: Control = modal_box.find_child(focus_name, true, false) if focus_name != "" else null
	if target == null or (target is BaseButton and target.disabled):
		target = default_focus
	target.call_deferred("grab_focus")


## Title, level pips and blurb shared by every building panel.
func building_header(v: VBoxContainer, id: String, blurb: bool = true) -> void:
	var d: Dictionary = GameData.BASE_BUILDINGS[id]
	var col: Color = d["color"]
	var level := Meta.building_level(id)
	v.add_child(UI.label(d["name"].to_upper(), 36, col.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER, 4))
	var lv_row := UI.hbox(8)
	lv_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(lv_row)
	lv_row.add_child(UI.label(Loc.t("Level %d / %d") % [level, GameData.BASE_MAX_LEVEL], 17, UI.GOLD))
	for i in GameData.BASE_MAX_LEVEL:  # level pips
		var pip := PanelContainer.new()
		pip.custom_minimum_size = Vector2(18, 10)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.add_theme_stylebox_override("panel", UI.style(UI.GOLD if i < level else Color(0.2, 0.2, 0.26), Color(0, 0, 0, 0), 3, 0, 0.0))
		lv_row.add_child(pip)
	if blurb:
		v.add_child(UI.wrap_label(d["blurb"], 16, Color(0.88, 0.88, 0.95), HORIZONTAL_ALIGNMENT_CENTER))


## "Upgrade to Lv N  -  cost" button for a building: disabled (with the reason in its tooltip)
## when it is maxed or you can't afford it.
func upgrade_button(id: String) -> Button:
	var col: Color = GameData.BASE_BUILDINGS[id]["color"]
	var cost := Meta.upgrade_cost(id)
	var b: Button
	if cost < 0:
		b = UI.button("Fully upgraded", 16, col.darkened(0.2))
		b.disabled = true
		b.tooltip_text = Loc.t("Already at level %d, the highest.") % GameData.BASE_MAX_LEVEL
	else:
		b = UI.button(Loc.t("Upgrade to Lv %d  -  %d %s") % [Meta.building_level(id) + 1, cost, GameData.MATERIALS_NAME], 16, col.darkened(0.2))
		b.disabled = not Meta.can_upgrade_building(id)
		var have := Meta.currency(GameData.MATERIALS)
		b.tooltip_text = Loc.t("Costs %d %s (you have %d).") % [cost, GameData.MATERIALS_NAME, have]
		if b.disabled:
			b.tooltip_text += Loc.t(" The Workshop makes %s from crystals in its hopper.") % GameData.MATERIALS_NAME
	b.name = "Upgrade_" + id
	b.custom_minimum_size = Vector2(300, 46)
	b.pressed.connect(func(): upgrade(id))
	return b


## Pays for and applies one upgrade level. Returns true on success.
func upgrade(id: String) -> bool:
	if not Meta.upgrade_building(id):
		return false
	Sfx.play("sparkle")
	return true


## Panel for a building without its own screen yet: level, what it will hold, Upgrade.
func _build_placeholder(v: VBoxContainer, id: String) -> Control:
	var d: Dictionary = GameData.BASE_BUILDINGS[id]
	var col: Color = d["color"]
	building_header(v, id)
	v.add_child(HSeparator.new())
	var future := UI.panel(col.darkened(0.82), col.darkened(0.4))
	v.add_child(future)
	var fv := UI.vbox(4)
	future.add_child(fv)
	fv.add_child(UI.label("Coming soon", 18, col.lightened(0.2)))
	fv.add_child(UI.wrap_label(d["future"], 15, UI.MUTED))
	fv.add_child(UI.wrap_label("This building's menu will go here. Its levels change how it looks, and will matter once it has a menu.", 13, Color(0.55, 0.58, 0.7)))
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(upgrade_button(id))
	var close := close_button()
	row.add_child(close)
	return close


func close_button() -> Button:
	var close := UI.button("Close", 17, Color("555c78"))
	close.name = "Close"
	close.custom_minimum_size = Vector2(150, 46)
	close.pressed.connect(_close_placeholder)
	return close


## The Upgrades list: every building with its level, next cost and Upgrade button.
func _build_upgrades(v: VBoxContainer) -> Control:
	v.add_child(UI.label("UPGRADES", 36, Color("e09a5a"), HORIZONTAL_ALIGNMENT_CENTER, 4))
	v.add_child(UI.wrap_label(Loc.t("Spend %s to raise a building's level (Lv %d at most). The Workshop's level sets its conversion rate and what it can craft; other buildings only change their look for now.") % [GameData.MATERIALS_NAME, GameData.BASE_MAX_LEVEL], 15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var have := UI.currency_chip(GameData.MATERIALS, Loc.t("You have %d %s") % [Meta.currency(GameData.MATERIALS), GameData.MATERIALS_NAME], 17)
	have.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(have)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for id in order:
		var d: Dictionary = GameData.BASE_BUILDINGS[id]
		var name_l := UI.label(d["name"], 18, d["color"].lightened(0.2))
		name_l.custom_minimum_size.x = 190
		name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(name_l)
		var lv_l := UI.label(Loc.t("Lv %d / %d") % [Meta.building_level(id), GameData.BASE_MAX_LEVEL], 16, UI.GOLD)
		lv_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(lv_l)
		grid.add_child(upgrade_button(id))
	var close := close_button()
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(close)
	return close


func _show_upgrades() -> void:
	last_id = ""
	_open_panel("upgrades")


func _close_placeholder() -> void:
	if modal == null:
		return
	modal.queue_free()
	modal = null
	modal_box = null
	var was := open_id
	open_id = ""
	if was == "upgrades":
		upgrades_button.grab_focus()
	elif buildings.has(last_id):
		buildings[last_id].grab_focus()


## Back / Esc: to the PC desktop.
func _back() -> void:
	main.show_pc("desktop")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if modal != null:
			_close_placeholder()
		else:
			_back()
	elif modal == null and get_viewport().gui_get_focus_owner() == null and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_accept")):
		# Nothing focused yet (mouse users never need it): the first key press picks a building.
		get_viewport().set_input_as_handled()
		buildings[order[middle()]].grab_focus()
