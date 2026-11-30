extends "res://scripts/ui/pc/pc_window.gd"
## Collection (PC desktop app): the player's toys in three glass display cases, one per tier
## (Dolls, Figures, Merch), switched with the tabs on top, Q / E, Page Up / Page Down or the
## controller's bumpers. Clicking or focusing a toy (arrow keys / d-pad) shows its details on
## the right: tier, copies, its bonuses per copy, now, next and at max, the once-owned effect and
## which Mystery Boxes hold it (toy_info.gd). Esc closes the window (the desktop handles it).

const Case = preload("res://scripts/ui/pc/collection/collection_case.gd")
const ToyInfo = preload("res://scripts/ui/toy_info.gd")
const ToyArt = preload("res://scripts/ui/toy_art.gd")
const SIZE := Vector2(1120, 570)
const CASE_TIERS := [2, 1, 0]  # tab order: Dolls, Figures, Merch
const CASE_ACCENT := Color("c9a15a")  # tab buttons (ACCENT is pc_window's)

var tier := 2
var selected := ""
var tab_buttons := {}  # tier -> Button
var case_view: Control = null
var case_host: Control
var detail: VBoxContainer


func _init() -> void:
	title = "Collection"
	content_margin = 0


func _build() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	root.custom_minimum_size = SIZE
	content.add_child(root)

	var bar := PanelContainer.new()
	var bs := UI.style(Color("17121c"), Color(0, 0, 0, 0), 0, 0, 8.0)
	bs.content_margin_left = 14
	bs.border_color = Color(1, 1, 1, 0.08)
	bs.border_width_bottom = 1
	bar.add_theme_stylebox_override("panel", bs)
	root.add_child(bar)
	var row := UI.hbox(8)
	bar.add_child(row)
	for t in CASE_TIERS:
		var b := UI.button("", 15, CASE_ACCENT)
		b.custom_minimum_size = Vector2(170, 38)
		b.focus_mode = Control.FOCUS_NONE  # arrows stay with the toys; Q / E switch cases
		b.pressed.connect(func(): show_case(t))
		row.add_child(b)
		tab_buttons[t] = b
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var hint := UI.label("Q / E: switch case", 13, UI.MUTED)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var room := PanelContainer.new()  # the wall behind the cases
	room.add_theme_stylebox_override("panel", UI.style(Color("2a2230"), Color(0, 0, 0, 0), 0, 0, 0.0))
	room.custom_minimum_size = Vector2(740, 0)
	body.add_child(room)
	case_host = Control.new()
	case_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.add_child(case_host)

	var side := PanelContainer.new()
	var ss := UI.style(Color("100d14"), Color(0, 0, 0, 0), 0, 0, 16.0)
	ss.border_color = Color(1, 1, 1, 0.08)
	ss.border_width_left = 1
	side.add_theme_stylebox_override("panel", ss)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(side)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	detail = UI.vbox(8)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(detail)
	show_case(2)


## Shows one tier's case (2 dolls, 1 figures, 0 merch) and selects its first toy.
func show_case(t: int) -> void:
	tier = t
	for k in tab_buttons:
		var b: Button = tab_buttons[k]
		var ids := _ids(k)
		var owned := ids.filter(func(i): return Meta.relics.has(i)).size()
		b.text = "%s   %d / %d" % [GameData.TOY_TIER_PLURALS[k], owned, ids.size()]
		var on: bool = k == t
		b.add_theme_stylebox_override("normal", UI.style(CASE_ACCENT.darkened(0.45) if on else CASE_ACCENT.darkened(0.8), Color.WHITE if on else CASE_ACCENT.darkened(0.4), 10, 2))
	if case_view != null:
		case_view.queue_free()
	case_view = Case.new()
	case_view.tier = t
	case_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	case_view.chosen.connect(show_toy)
	case_host.add_child(case_view)
	var ids := _ids(t)
	if not ids.is_empty():
		show_toy(ids[0])
		_focus_first.call_deferred()


func _focus_first() -> void:
	if case_view != null and not case_view.slots.is_empty() and is_inside_tree():
		case_view.slots[0].grab_focus()


func _ids(t: int) -> Array:
	var out: Array = []
	for id in GameData.RELICS:
		if int(GameData.RELICS[id]["rarity"]) == t:
			out.append(id)
	return out


## The detail panel for one toy.
func show_toy(id: String) -> void:
	if not GameData.RELICS.has(id):
		return
	selected = id
	for c in detail.get_children():
		c.queue_free()
	var rd: Dictionary = GameData.RELICS[id]
	var rarity := int(rd["rarity"])
	var col: Color = GameData.RARITY_COLORS[rarity]
	var copies := int(Meta.relics.get(id, 0))
	var head := UI.hbox(12)
	detail.add_child(head)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(84, 110)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.draw.connect(func(): ToyArt.draw_toy(pic, id, Rect2(Vector2.ZERO, pic.size), copies == 0))
	head.add_child(pic)
	var names := UI.vbox(2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(names)
	var n := UI.wrap_label(rd["name"] if copies > 0 else rd["name"], 20, col)
	n.custom_minimum_size.x = 230
	names.add_child(n)
	names.add_child(UI.label("%s  ·  %s" % [ToyInfo.tier_name(id), GameData.RARITY_NAMES[rarity]], 14, UI.MUTED))
	if copies > 0:
		var maxed := copies >= GameData.MAX_RELIC_COPIES
		names.add_child(UI.label(Loc.t("Owned  %d / %d copies") % [copies, GameData.MAX_RELIC_COPIES], 14, UI.GOLD if maxed else Color.WHITE))
	else:
		names.add_child(UI.label("Not owned yet", 14, Color("ff8a8a")))
	var desc := UI.wrap_label(rd["desc"], 13, Color(0.85, 0.87, 0.95))
	desc.custom_minimum_size.x = 330
	detail.add_child(desc)
	detail.add_child(HSeparator.new())
	detail.add_child(ToyInfo.rows_grid(id, 13, 210.0))
	detail.add_child(HSeparator.new())
	detail.add_child(UI.label("All toys combined (every hero)", 13, UI.GOLD))
	var total := Meta.get_relic_mods()
	var t := UI.wrap_label(GameData.describe_mods(total) if not total.is_empty() else Loc.t("None yet: open a Mystery Box in the Royal Parlor"), 12, Color.WHITE)
	t.custom_minimum_size.x = 330
	detail.add_child(t)


func _unhandled_input(event: InputEvent) -> void:
	var step := 0
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_E, KEY_PAGEDOWN]:
			step = 1
		elif event.keycode in [KEY_Q, KEY_PAGEUP]:
			step = -1
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step = 1
		elif event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			step = -1
	if step != 0:
		get_viewport().set_input_as_handled()
		var i := CASE_TIERS.find(tier)
		Sfx.play("click")
		show_case(CASE_TIERS[(i + step + CASE_TIERS.size()) % CASE_TIERS.size()])
