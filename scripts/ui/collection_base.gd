extends Control
## Shared layout for Haven's collection screens (Barracks: heroes; Armory: relics and
## weapons): a title bar with Back, an optional row of tabs, a card grid on the left and a
## scrolling detail panel on the right, with an optional footer under the detail. Hovering,
## focusing or clicking a card shows its details. Back (or Esc) returns to where the screen
## was opened from: Haven, or the run setup screen.
##
## A screen extends this file and overrides:
##   _tabs()             tab ids, in order (one tab = no tab row)
##   _tab_text(t)        a tab button's label
##   _fill_grid(t)       adds the cards for tab t (use _card_button / _card_box)
##   _fill_grid_header(t) optional controls above the grid for tab t (in grid_header)
##   _viewing() / _set_viewing(id)   which card's details are shown on the current tab
##   _style_cards()      highlights the cards
##   _fill_detail()      fills `detail` for the current tab
##   _build_footer(box)  optional controls under the detail panel
##   _after_show()       optional, runs after every detail refresh

const UI = preload("res://scripts/ui/ui.gd")
const Starfield = preload("res://scripts/ui/starfield.gd")

var main
var return_to := "town"   # "town" or "run_setup"
var tab := ""             # current tab ("" = the first)
var title := "COLLECTION"
var accent := Color("5f9de0")
var tab_buttons := {}
var cards := {}           # id -> Button, for the current tab
var grid: GridContainer
var grid_scroll: ScrollContainer
var grid_header: VBoxContainer  # above the grid; filled per tab by _fill_grid_header
var detail: VBoxContainer
var detail_scroll: ScrollContainer
var subtitle_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Starfield.new())
	if not tab in _tabs():
		tab = _tabs()[0]

	var m := UI.margin(20)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	var root := UI.vbox(12)
	m.add_child(root)

	var top := UI.hbox()
	root.add_child(top)
	var back := UI.button("< Back", 18, Color("555c78"))
	back.custom_minimum_size = Vector2(120, 44)
	back.pressed.connect(_back)
	top.add_child(back)
	var titles := UI.vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(titles)
	titles.add_child(UI.label(title, 34, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 5))
	subtitle_label = UI.label("", 15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	titles.add_child(subtitle_label)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 120
	top.add_child(spacer)

	if _tabs().size() > 1:
		var tabs := UI.hbox(10)
		root.add_child(tabs)
		for t in _tabs():
			var b := UI.button(_tab_text(t), 18, accent)
			b.custom_minimum_size = Vector2(210, 42)
			b.pressed.connect(func(): _set_tab(t))
			tabs.add_child(b)
			tab_buttons[t] = b

	var body := UI.hbox(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var grid_panel := UI.panel()
	body.add_child(grid_panel)
	var gv := UI.vbox(8)
	grid_panel.add_child(gv)
	grid_header = UI.vbox(6)
	gv.add_child(grid_header)
	grid_scroll = ScrollContainer.new()
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid_scroll.custom_minimum_size.x = 4 * 136 + 3 * 10 + 14
	gv.add_child(grid_scroll)
	grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid_scroll.add_child(grid)
	var dp := UI.panel()
	dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(dp)
	var dv := UI.vbox(10)
	dp.add_child(dv)
	# The detail scrolls: hero records and a weapon's upgrade path are taller than the screen.
	detail_scroll = ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(detail_scroll)
	detail = UI.vbox(8)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(detail)
	_build_footer(dv)

	_rebuild()
	if cards.has(_viewing()):
		cards[_viewing()].call_deferred("grab_focus")


# --- Overridden by each screen -------------------------------------------------------------

func _tabs() -> Array:
	return ["main"]


func _tab_text(t: String) -> String:
	return t.capitalize()


func _fill_grid(_t: String) -> void:
	pass


func _fill_grid_header(_t: String) -> void:
	pass


func _viewing() -> String:
	return ""


func _set_viewing(_id: String) -> void:
	pass


func _style_cards() -> void:
	pass


func _fill_detail() -> void:
	pass


func _build_footer(_box: VBoxContainer) -> void:
	pass


func _after_show() -> void:
	pass


# --- Shared -----------------------------------------------------------------------------------

func _set_tab(t: String) -> void:
	if t != tab and t in _tabs():
		tab = t
		_rebuild()


func _rebuild() -> void:
	for t in tab_buttons:
		var b: Button = tab_buttons[t]
		if t == tab:
			b.add_theme_stylebox_override("normal", UI.style(accent.darkened(0.25), Color.WHITE, 10, 2))
			b.add_theme_stylebox_override("hover", UI.style(accent.darkened(0.15), Color.WHITE, 10, 2))
		else:
			b.add_theme_stylebox_override("normal", UI.style(accent.darkened(0.7), accent.darkened(0.3), 10, 2))
			b.add_theme_stylebox_override("hover", UI.style(accent.darkened(0.45), accent.lightened(0.2), 10, 2))
	for c in grid_header.get_children():
		c.queue_free()
	_fill_grid_header(tab)
	grid_header.visible = true
	for c in grid.get_children():
		c.queue_free()
	cards.clear()
	_fill_grid(tab)
	grid_scroll.scroll_vertical = 0
	_show_detail()


## Shows a card's details (hover, focus or click).
func _view(id: String) -> void:
	if id == _viewing():
		return
	_set_viewing(id)
	_show_detail()


func _show_detail() -> void:
	for c in detail.get_children():
		c.queue_free()
	_fill_detail()
	detail_scroll.scroll_vertical = 0
	_after_show()
	_style_cards()


func _sorted_ids(defs: Dictionary) -> Array:
	var ids := defs.keys()
	ids.sort_custom(func(a, b): return defs[a]["rarity"] > defs[b]["rarity"])
	return ids


func _card_button(id: String, height: float) -> Button:
	var b := UI.button("", 16, Color.GRAY)
	b.custom_minimum_size = Vector2(136, height)
	var view := func(): _view(id)
	b.pressed.connect(view)
	b.mouse_entered.connect(view)
	b.focus_entered.connect(view)
	cards[id] = b
	return b


func _card_box(b: Button) -> VBoxContainer:
	var v := UI.vbox(2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 6
	v.offset_bottom = -6
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	return v


## Card styles shared by rarity-colored cards: viewed = white border, owned = tinted,
## not owned = dark. `gold` gives a card a gold border (the Barracks' active hero).
func _style_rarity_card(b: Button, col: Color, viewed: bool, owned: bool, gold: bool = false) -> void:
	if not owned:
		b.add_theme_stylebox_override("normal", UI.style(Color(0.09, 0.09, 0.12), Color.WHITE if viewed else Color(0.25, 0.25, 0.3), 10, 3 if viewed else 2))
		b.add_theme_stylebox_override("hover", UI.style(Color(0.13, 0.13, 0.17), Color(0.6, 0.6, 0.66), 10, 2))
	elif viewed:
		b.add_theme_stylebox_override("normal", UI.style(col.darkened(0.35), UI.GOLD if gold else Color.WHITE, 10, 3))
		b.add_theme_stylebox_override("hover", UI.style(col.darkened(0.3), UI.GOLD if gold else Color.WHITE, 10, 3))
	else:
		b.add_theme_stylebox_override("normal", UI.style(col.darkened(0.7), UI.GOLD if gold else col.darkened(0.2), 10, 3 if gold else 2))
		b.add_theme_stylebox_override("hover", UI.style(col.darkened(0.5), UI.GOLD if gold else col.lightened(0.2), 10, 3 if gold else 2))


func _back() -> void:
	if return_to == "run_setup":
		main.show_run_setup()
	else:
		main.show_town()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
