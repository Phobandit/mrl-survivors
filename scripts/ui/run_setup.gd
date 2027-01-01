extends Control
## Pre-run screen (the PC desktop's MRL-Survivors icon), in two steps: the hero page shows the active hero, his or her
## hero traits and the consumables you own (used up in runs); Next opens the stage page, where you pick the
## stage and press Start Run (Back or Esc returns to the hero page). Heroes are chosen right here: the
## < > buttons, Left/Right, A/D or a gamepad's D-pad / LB / RB flip through owned heroes, and the
## roster strip picks one directly. "Details" and "Records" (or a locked hero's token) opens a popup
## that browses every hero, owned or locked, with a Choose button. Every run ends back here.
## Start Run sits bottom right; Exit Program (bottom left) or Esc closes the program and returns
## to the PC desktop.

const UI = preload("res://scripts/ui/ui.gd")
const CharacterSheet = preload("res://scripts/ui/character_sheet.gd")
const Starfield = preload("res://scripts/ui/starfield.gd")
const Portrait = preload("res://scripts/ui/hero_portrait.gd")

var main
var start_button: Button  # Start Run (on the stage page)
var bot_button: Button    # Bot Run, beside it (Test Lab only)
var next_button: Button   # Next (on the hero page): goes to the stage page
var back_button: Button   # Back (on the stage page): returns to the hero page
var hero_body: Control    # the hero page: hero, traits and consumables
var stage_page: Control   # the stage page: pick the stage, then Start Run
var stage_hero_label: Label
var exit_button: Button
var room_button: Button  # Bedroom, beside Exit Program (Test Lab only)
var stage_buttons := {}  # stage id -> Button
var tools_row: VBoxContainer
var hero_holder: HBoxContainer
var traits_holder: VBoxContainer  # the selected hero's hero traits, left of the hero panel
var roster_row: HBoxContainer
var details_overlay: Control
var details_page := "details"  # "details" or "records": what the popup shows
var details_id := ""  # hero shown in the details popup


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

	# Body: the hero and stage choice on the left, the consumables in a column on the right
	var body := UI.hbox(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	hero_body = body
	var left := UI.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(center)
	center.add_child(_hero_stage())  # hero traits | hero | consumables, mirrored round the hero

	# The stage page (shown by Next): big stage cards, then Start Run
	stage_page = UI.vbox(14)
	stage_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_page.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_page.visible = false
	root.add_child(stage_page)
	stage_page.add_child(UI.label("Choose a stage", 30, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 4))
	stage_hero_label = UI.label("", 15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	stage_page.add_child(stage_hero_label)
	var stages := UI.hbox(20)
	stages.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_page.add_child(stages)
	for sid in GameData.STAGE_ORDER:
		var sb := _stage_button(sid)
		stage_buttons[sid] = sb
		stages.add_child(sb)
	_style_stages()
	var bottom_gap := Control.new()  # keeps the cards clear of Start Run
	bottom_gap.custom_minimum_size.y = 64
	stage_page.add_child(bottom_gap)
	# Start Run: bottom right, level with Exit Program, so the hero stage gets the height.
	start_button = UI.button("Start Run", 26, Color("3a6fd8"))
	start_button.anchor_left = 1
	start_button.anchor_right = 1
	start_button.anchor_top = 1
	start_button.anchor_bottom = 1
	start_button.offset_left = -300
	start_button.offset_right = -20
	start_button.offset_top = -76
	start_button.offset_bottom = -20
	start_button.pressed.connect(func(): main.start_run())
	start_button.visible = false
	add_child(start_button)
	Tutorial.tag(start_button, "start_run")
	if main.game_mode == "test":  # watch the balance bot play instead
		bot_button = UI.button("Bot Run", 22, Color("7a4fb5"))
		bot_button.tooltip_text = "Watch the bot play this hero and stage. Nothing from the run is saved."
		bot_button.anchor_left = 1
		bot_button.anchor_right = 1
		bot_button.anchor_top = 1
		bot_button.anchor_bottom = 1
		bot_button.offset_left = -500
		bot_button.offset_right = -316
		bot_button.offset_top = -76
		bot_button.offset_bottom = -20
		bot_button.pressed.connect(func(): main.start_bot_run())
		bot_button.visible = false
		add_child(bot_button)
	# Next: the hero page's way forward, in the same corner (the tutorial's "Start Run" step
	# points at whichever of the two is showing)
	next_button = UI.button("Next", 26, Color("3a6fd8"))
	next_button.anchor_left = 1
	next_button.anchor_right = 1
	next_button.anchor_top = 1
	next_button.anchor_bottom = 1
	next_button.offset_left = -300
	next_button.offset_right = -20
	next_button.offset_top = -76
	next_button.offset_bottom = -20
	next_button.pressed.connect(show_stage_page)
	add_child(next_button)
	next_button.call_deferred("grab_focus")
	Tutorial.tag(next_button, "start_run")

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
	if main.game_mode == "test":  # the bedroom menu prototype
		room_button = UI.button("Bedroom", 16, Color("b0468a"))
		room_button.custom_minimum_size = Vector2(150, 44)
		room_button.anchor_top = 1
		room_button.anchor_bottom = 1
		room_button.offset_left = 200
		room_button.offset_right = 350
		room_button.offset_top = -64
		room_button.offset_bottom = -20
		room_button.pressed.connect(func(): main.show_bedroom())
		add_child(room_button)
	back_button = UI.button("Back", 16, Color("555c78"))
	back_button.custom_minimum_size = Vector2(170, 44)
	back_button.anchor_top = 1
	back_button.anchor_bottom = 1
	back_button.offset_left = 20
	back_button.offset_right = 190
	back_button.offset_top = -64
	back_button.offset_bottom = -20
	back_button.pressed.connect(show_hero_page)
	back_button.visible = false
	add_child(back_button)
	Tutorial.notify("run_setup_shown")


## The stage page: the hero is set, now the stage and Start Run.
func show_stage_page() -> void:
	if stage_page.visible:
		return
	hero_body.visible = false
	stage_page.visible = true
	next_button.visible = false
	exit_button.visible = false
	if room_button != null:
		room_button.visible = false
	start_button.visible = true
	if bot_button != null:
		bot_button.visible = true
	back_button.visible = true
	stage_hero_label.text = Loc.t("Playing as %s") % GameData.HEROES[Meta.selected_hero]["name"]
	_style_stages()
	var pick: Button = stage_buttons.get(Meta.selected_stage, start_button)
	pick.call_deferred("grab_focus")


## Back to the hero page.
func show_hero_page() -> void:
	if not stage_page.visible:
		return
	hero_body.visible = true
	stage_page.visible = false
	next_button.visible = true
	exit_button.visible = true
	if room_button != null:
		room_button.visible = true
	start_button.visible = false
	if bot_button != null:
		bot_button.visible = false
	back_button.visible = false
	next_button.call_deferred("grab_focus")


## The hero stage: arrows (or Left/Right, A/D) flip through your owned heroes around the big
## animated portrait; a roster strip underneath picks one directly. Locked heroes sit in the
## strip as silhouettes. The pick is saved right away.
func _hero_stage() -> Control:
	var box := UI.vbox(6)
	var hero_row := UI.hbox(16)
	hero_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(hero_row)
	traits_holder = UI.vbox(6)
	traits_holder.custom_minimum_size.x = 210
	traits_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero_row.add_child(traits_holder)
	hero_holder = UI.hbox(32)  # (wide gap: the portrait overhangs its panel's edge)
	hero_holder.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_row.add_child(hero_holder)
	var side := UI.vbox(8)  # mirrors the hero traits column on the other side of the hero panel
	side.custom_minimum_size.x = 210
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero_row.add_child(side)
	Tutorial.tag(side, "consumables_column")
	var tools_title := UI.label("Consumables", 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	tools_title.tooltip_text = "Used up when you use them; buy more in the Royal Parlor's Consumables tab."
	side.add_child(tools_title)
	tools_row = UI.vbox(10)
	side.add_child(tools_row)
	_build_tools()
	if not Meta.consumables_open():  # a new menu item to discover: hidden until the challenge is done (the column keeps its width)
		tools_title.visible = false
		tools_row.visible = false
	roster_row = UI.hbox(8)
	roster_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(roster_row)
	_refresh_hero()
	return box


func _owned_order() -> Array:
	var ids := GameData.hero_ids()
	ids.sort_custom(func(a, b):
		var oa := Meta.heroes.has(a)
		var ob := Meta.heroes.has(b)
		if oa != ob:
			return oa
		return GameData.HEROES[a]["rarity"] > GameData.HEROES[b]["rarity"])
	return ids


func _refresh_hero() -> void:
	for c in hero_holder.get_children():
		hero_holder.remove_child(c)
		c.queue_free()
	for c in roster_row.get_children():
		roster_row.remove_child(c)
		c.queue_free()
	var multiple := _owned_order().filter(func(i): return Meta.heroes.has(i)).size() > 1
	var left := _arrow_button("<", -1)
	left.disabled = not multiple
	hero_holder.add_child(left)
	hero_holder.add_child(_hero_panel())
	var right := _arrow_button(">", 1)
	right.disabled = not multiple
	hero_holder.add_child(right)
	for id in _owned_order():
		roster_row.add_child(_roster_token(id))
	_refresh_traits()


## The selected hero's hero traits: slot, name, and a lock icon (with the challenge that opens
## it) on the ones not earned yet. The full text is in each tooltip.
func _refresh_traits() -> void:
	for c in traits_holder.get_children():
		traits_holder.remove_child(c)
		c.queue_free()
	traits_holder.add_child(UI.label("Hero traits", 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var id := Meta.selected_hero
	var list: Array = GameData.HERO_TRAITS.get(id, [])
	if list.is_empty():
		traits_holder.add_child(UI.label("None yet", 13, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		return
	for t in list:
		var open: bool = Meta.hero_trait_unlocked(id, t["id"])
		var col := Color("b98cf0")
		var card := TraitCard.new()
		card.name = "Trait_" + String(t["id"])
		card.add_theme_stylebox_override("panel", UI.style(col.darkened(0.8) if open else Color(0.1, 0.1, 0.13), col.darkened(0.3) if open else Color(0.25, 0.27, 0.35), 10, 2, 8.0))
		card.custom_minimum_size.x = 200
		var tip := "%s
%s" % [t["name"], t["desc"]]
		var ch := String(t["challenge"])
		var sub := ""
		if not open and ch != "":
			var pr: Array = Meta.challenge_progress(ch)
			sub = "%s  (%d / %d)" % [GameData.HERO_CHALLENGES[ch]["title"], pr[0], pr[1]]
			tip += "

" + Loc.t("Locked: ") + sub
		card.tooltip_text = tip  # (the fallback text; TraitCard draws the real tooltip)
		card.trait_name = String(t["name"])
		card.slot = String(t["slot"]).capitalize()
		card.desc = String(t["desc"])
		card.locked_text = "" if open else sub
		card.accent = col
		card.is_open = open
		var h := UI.hbox(8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE  # hover reaches the card, which owns the tooltip
		card.add_child(h)
		var text := UI.vbox(0)
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(text)
		text.add_child(UI.label(t["name"], 14, col.lightened(0.25) if open else Color(0.55, 0.55, 0.62)))
		text.add_child(UI.label(String(t["slot"]).capitalize(), 11, UI.GOLD if open else UI.MUTED))
		if sub != "":
			var sl := UI.wrap_label(sub, 10, UI.MUTED)
			sl.custom_minimum_size.x = 140
			text.add_child(sl)
		if not open:
			var lock := LockIcon.new()
			lock.custom_minimum_size = Vector2(20, 24)
			lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(lock)
		traits_holder.add_child(card)


## A hero trait card whose hover tooltip is a small styled popup (name, slot, wrapped
## description, and the challenge that unlocks it) instead of one long line of plain text.
class TraitCard extends PanelContainer:
	var trait_name := ""
	var slot := ""
	var desc := ""
	var locked_text := ""
	var accent := Color("b98cf0")
	var is_open := true

	func _make_custom_tooltip(_for_text: String) -> Object:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", UI.style(Color("14102a"), accent, 8, 2, 10.0))
		var v := UI.vbox(4)
		box.add_child(v)
		v.add_child(UI.label(trait_name, 16, accent.lightened(0.25)))
		v.add_child(UI.label(slot, 12, UI.GOLD))
		var d := UI.wrap_label(desc, 13, Color(0.85, 0.86, 0.92))
		d.custom_minimum_size.x = 280
		v.add_child(d)
		if not is_open and locked_text != "":
			var l := UI.wrap_label(Loc.t("Locked: ") + locked_text, 12, UI.MUTED)
			l.custom_minimum_size.x = 280
			v.add_child(l)
		return box


## A small padlock, drawn: a body with a keyhole and a shackle.
class LockIcon extends Control:
	func _draw() -> void:
		var c := Color(0.75, 0.78, 0.9)
		var w := size.x
		var h := size.y
		draw_arc(Vector2(w * 0.5, h * 0.4), w * 0.28, PI, TAU, 12, c, 2.5)
		draw_line(Vector2(w * 0.22, h * 0.4), Vector2(w * 0.22, h * 0.5), c, 2.5)
		draw_line(Vector2(w * 0.78, h * 0.4), Vector2(w * 0.78, h * 0.5), c, 2.5)
		draw_rect(Rect2(w * 0.1, h * 0.48, w * 0.8, h * 0.46), c)
		draw_circle(Vector2(w * 0.5, h * 0.68), w * 0.1, Color(0.15, 0.16, 0.22))


## -1 / +1 when `event` steps the hero, else 0: A/D, a gamepad's LB/RB, and Left/Right or the
## D-pad (ui_left / ui_right), except that those stay keyboard navigation while a stage button
## has focus, so the stages can still be picked without a mouse.
func _hero_step(event: InputEvent) -> int:
	if stage_page != null and stage_page.visible:  # the stage page: Left/Right only move focus
		return 0
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:  # typing (the debug menu, F5 notes) is not a hero key
		return 0
	if main != null and main.debug_menu != null:  # the debug panel is on top
		return 0
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_A, KEY_D]:
		return -1 if event.keycode == KEY_A else 1
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		return -1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		if details_overlay == null and focus != null and stage_buttons.values().has(focus):
			return 0
		return -1 if event.is_action_pressed("ui_left") else 1
	return 0


func _arrow_button(text: String, dir: int) -> Button:
	var b := UI.button(text, 40, UI.GOLD)
	b.custom_minimum_size = Vector2(60, 120)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): cycle_hero(dir))
	return b


## Steps to the next/previous owned hero (wraps around).
func cycle_hero(dir: int) -> void:
	var owned := _owned_order().filter(func(i): return Meta.heroes.has(i))
	if owned.size() < 2:
		return
	var i := owned.find(Meta.selected_hero)
	pick_hero(owned[posmod(i + dir, owned.size())])


func pick_hero(id: String) -> void:
	if not Meta.heroes.has(id) or Meta.selected_hero == id:
		return
	Meta.select_hero(id)
	Sfx.play("sparkle")
	_refresh_hero()


## One small hero token in the roster strip: rarity border, gold when active, silhouette if locked.
func _roster_token(id: String) -> Button:
	var h: Dictionary = GameData.HEROES[id]
	var owned := Meta.heroes.has(id)
	var active: bool = id == Meta.selected_hero
	var col: Color = GameData.RARITY_COLORS[h["rarity"]]
	var b := Button.new()
	b.custom_minimum_size = Vector2(70, 76)
	b.focus_mode = Control.FOCUS_NONE
	var bg := col.darkened(0.78) if owned else Color(0.08, 0.08, 0.11)
	var border: Color = UI.GOLD if active else (col.darkened(0.2) if owned else Color(0.25, 0.27, 0.35))
	b.add_theme_stylebox_override("normal", UI.style(bg, border, 10, 4 if active else 2))
	b.add_theme_stylebox_override("hover", UI.style(bg.lightened(0.12), UI.GOLD if active else col.lightened(0.3), 10, 4 if active else 2))
	b.add_theme_stylebox_override("pressed", UI.style(bg.darkened(0.3), border, 10, 2))
	b.tooltip_text = ("%s  -  %s" % [h["name"], h["title"]]) if owned else Loc.t("Locked  -  click to see this hero")
	var p := Portrait.new()
	p.color = h["color"]
	p.hero_id = id
	p.locked = not owned
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 4
	p.offset_right = -4
	p.offset_top = 4
	p.offset_bottom = -18
	b.add_child(p)
	var n := UI.label(h["name"] if owned else "?", 12, Color.WHITE if owned else Color(0.55, 0.55, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	n.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	n.offset_top = -20
	n.offset_bottom = -2
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(n)
	b.pressed.connect(func():
		if owned:
			pick_hero(id)
		else:
			show_details(id))  # a locked hero: preview its kit
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


## The active hero: portrait, name, rank, effective stats, weapon and perk.
func _hero_panel() -> Control:
	var id := Meta.selected_hero
	var h: Dictionary = GameData.HEROES[id]
	var rarity: int = h["rarity"]
	var col: Color = GameData.RARITY_COLORS[rarity]
	var s := Meta.get_hero_stats(id)
	var copies: int = Meta.heroes.get(id, 1)
	var panel := UI.panel(Color(0.07, 0.08, 0.13, 0.96), col.darkened(0.2))
	panel.custom_minimum_size.x = 580
	var row := UI.hbox(20)
	panel.add_child(row)
	var p := Portrait.new()
	p.color = h["color"]
	p.hero_id = id
	p.animate = true
	p.custom_minimum_size = Vector2(130, 130)
	row.add_child(p)
	var v := UI.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	v.add_child(UI.label(h["name"], 34, col, HORIZONTAL_ALIGNMENT_LEFT, 4))
	v.add_child(UI.label(Loc.t("%s   -   %s   -   Rank %d / %d") % [h["title"], GameData.RARITY_NAMES[rarity], copies - 1, GameData.MAX_COPIES - 1], 16, UI.GOLD))
	v.add_child(UI.label(Loc.t("Max HP %d     Move speed %d     Damage %+d%%") % [roundi(s["max_hp"]), roundi(s["speed"]), roundi((s["might"] - 1.0) * 100.0)], 17, Color.WHITE))
	var w: Dictionary = GameData.WEAPONS[h["weapon"]]
	var wl := UI.wrap_label(Loc.t("Starting weapon:  %s  -  %s") % [w["name"], w["desc"]], 15, Color(0.88, 0.9, 0.97))
	wl.custom_minimum_size.x = 400
	v.add_child(wl)
	v.add_child(UI.wrap_label(Loc.t("Perk:  %s") % GameData.describe_mods(h["perk"]), 15, Color("9fe8a0")))
	var btns := UI.hbox(10)
	v.add_child(btns)
	for page in ["details", "records"]:
		var more := UI.button("Details" if page == "details" else "Records", 16, col)
		more.custom_minimum_size = Vector2(140, 34)
		more.pressed.connect(func(): show_details("", page))
		btns.add_child(more)
	return panel


## Popup over the screen: a hero's full stats, gear totals and lifetime records (the active hero
## by default). < > (or Left/Right, A/D, D-pad, LB/RB) browse every hero, owned or locked, the
## and Choose makes an owned one the active hero.
func show_details(id: String = "", page: String = "") -> void:
	if page == "":  # browsing / choosing keeps the page you are on
		page = details_page if details_overlay != null and is_instance_valid(details_overlay) else "details"
	details_page = page
	if details_overlay != null and is_instance_valid(details_overlay):
		details_overlay.queue_free()
	if id == "" or not GameData.HEROES.has(id):
		id = Meta.selected_hero
	details_id = id
	var h: Dictionary = GameData.HEROES[id]
	var col: Color = GameData.RARITY_COLORS[h["rarity"]]
	var owned := Meta.heroes.has(id)
	var copies: int = Meta.heroes.get(id, 0)
	details_overlay = Control.new()
	details_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(details_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	details_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	details_overlay.add_child(center)
	var panel := UI.panel(Color(0.07, 0.08, 0.13, 0.98), col)
	panel.custom_minimum_size = Vector2(700, 0)  # wide, so the text lines wrap less
	center.add_child(panel)
	var d := UI.vbox(5)
	panel.add_child(d)
	var head := UI.hbox(16)
	d.add_child(head)
	head.add_child(_browse_button("<", -1, col))
	var p := Portrait.new()
	p.color = h["color"]
	p.hero_id = id
	p.locked = not owned
	p.animate = owned
	p.custom_minimum_size = Vector2(84, 84)
	head.add_child(p)
	var names := UI.vbox(2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(UI.label(h["name"], 32, col, HORIZONTAL_ALIGNMENT_LEFT, 4))
	names.add_child(UI.label("%s   -   %s" % [h["title"], GameData.RARITY_NAMES[h["rarity"]]], 16, UI.MUTED))
	if owned:
		names.add_child(UI.label(Loc.t("Rank %d / %d   (%d copies)") % [copies - 1, GameData.MAX_COPIES - 1, copies], 15, UI.GOLD))
	else:
		names.add_child(UI.label("Not owned  -  summon to unlock", 15, Color("ff8a8a")))
	head.add_child(_browse_button(">", 1, col))
	d.add_child(HSeparator.new())
	if page == "details":
		var rank: float = maxi(0, copies - 1) * GameData.HERO_RANK_BONUS
		var srcs: Array = []
		if rank > 0.0:
			srcs.append({"name": "Hero rank", "mods": {"might_pct": rank, "max_hp_pct": rank}})
		srcs.append({"name": "Hero perk", "mods": h["perk"]})
		srcs.append({"name": "Equipment", "mods": Meta.get_equipment_mods()})
		if GameData.RELICS_ENABLED:
			srcs.append({"name": "Toys", "mods": Meta.get_relic_mods()})
		var sheet_stats := GameData.derive_stats(h, Meta.get_start_mods(id), rank)
		var proj: bool = bool(GameData.WEAPONS[h["weapon"]].get("projectile", false))
		var sheet := CharacterSheet.build(Loc.t("Starting stats"), h, sheet_stats, srcs, proj, col)
		sheet.custom_minimum_size.x = 510
		var sheet_scroll := ScrollContainer.new()
		sheet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sheet_scroll.custom_minimum_size = Vector2(560, 360)
		sheet_scroll.add_child(sheet)
		d.add_child(sheet_scroll)
		var w: Dictionary = GameData.WEAPONS[h["weapon"]]
		d.add_child(UI.wrap_label(Loc.t("Starting weapon:  %s  -  %s") % [w["name"], w["desc"]], 14, Color.WHITE))
		d.add_child(UI.wrap_label(Loc.t("Perk:  %s") % GameData.describe_mods(h["perk"]), 14, Color("9fe8a0")))
		d.add_child(UI.wrap_label(Loc.t("Hover a stat to see where it comes from. Equipment is shared by every hero; change it in the Equipment app."), 12, UI.MUTED))
	else:
		d.add_child(UI.label("Records", 20, UI.GOLD))
		var r := Meta.get_hero_record(id)
		var runs := int(r["runs"])
		if runs == 0:
			d.add_child(UI.label(Loc.t("No runs yet with %s.") % h["name"] if owned else "Unlock this hero to start tracking records.", 15, UI.MUTED))
		else:
			var wins := int(r["wins"])
			var g := GridContainer.new()
			g.columns = 4
			g.add_theme_constant_override("h_separation", 22)
			g.add_theme_constant_override("v_separation", 1)
			d.add_child(g)
			for row in [
				["Runs played", str(runs)],
				["Victories", "%d  (%d%%)" % [wins, roundi(100.0 * wins / runs)]],
				["Play time", _fmt_duration(float(r["play_time"]))],
				["Longest run", UI.fmt_time(float(r["best_time"]))],
				["Highest kills", str(int(r["best_kills"]))],
				["Total kills", str(int(r["kills"]))],
				["Elite kills", str(int(r["elite_kills"]))],
				["Boss kills", str(int(r["boss_kills"]))],
				["Highest level", str(int(r["best_level"]))],
				["Crystals earned", str(int(r["crystals"]))],
			]:
				g.add_child(UI.label(row[0], 15, UI.MUTED))
				g.add_child(UI.label(row[1], 15, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT))
	var buttons := UI.hbox(12)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	d.add_child(buttons)
	var choose := UI.button("", 18, col.darkened(0.2))
	choose.name = "Choose"
	choose.custom_minimum_size = Vector2(280, 42)
	if not owned:
		choose.text = "Locked  -  summon to unlock"
		choose.disabled = true
	elif id == Meta.selected_hero:
		choose.text = Loc.t("%s is your active hero") % h["name"]
		choose.disabled = true
	else:
		choose.text = Loc.t("Choose %s") % h["name"]
	choose.pressed.connect(func():
		pick_hero(id)
		show_details(id))
	buttons.add_child(choose)
	var close := UI.button("Close", 18, Color("5f9de0"))
	close.name = "Close"
	close.custom_minimum_size = Vector2(160, 42)
	close.pressed.connect(close_details)
	buttons.add_child(close)
	var flip := UI.button("Records" if page == "details" else "Details", 18, col.darkened(0.2))
	flip.name = "Flip"
	flip.custom_minimum_size = Vector2(160, 42)
	flip.pressed.connect(func(): show_details(id, "records" if page == "details" else "details"))
	buttons.add_child(flip)
	buttons.move_child(flip, 1)
	(close if choose.disabled else choose).call_deferred("grab_focus")
	d.add_child(UI.label("< >  A / D  LB / RB: other heroes      Esc: close", 12, Color(0.5, 0.53, 0.65), HORIZONTAL_ALIGNMENT_CENTER))


func _browse_button(text: String, dir: int, col: Color) -> Button:
	var b := UI.button(text, 26, col.darkened(0.3))
	b.custom_minimum_size = Vector2(44, 80)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): browse_details(dir))
	return b


## Shows the next / previous hero in the popup: every hero, owned first, as in the roster strip.
func browse_details(dir: int) -> void:
	var ids := _owned_order()
	show_details(ids[posmod(ids.find(details_id) + dir, ids.size())])


func close_details() -> void:
	if details_overlay != null and is_instance_valid(details_overlay):
		details_overlay.queue_free()
	details_overlay = null
	details_id = ""
	details_page = "details"
	if next_button != null and next_button.visible:
		next_button.call_deferred("grab_focus")


func _fmt_duration(seconds: float) -> String:
	var t := int(seconds)
	@warning_ignore("integer_division")
	var hrs := t / 3600
	@warning_ignore("integer_division")
	var mins := (t % 3600) / 60
	if hrs > 0:
		return "%dh %02dm" % [hrs, mins]
	return "%dm %02ds" % [mins, t % 60]


## A stage choice: number, name, and either its boss or what unlocks it.
func _stage_button(sid: String) -> Button:
	var s: Dictionary = GameData.STAGES[sid]
	var unlocked := Meta.is_stage_unlocked(sid)
	var b := UI.button("", 16, s["accent"])
	b.custom_minimum_size = Vector2(330, 150)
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
	v.add_child(UI.label(sub, 13, UI.MUTED))
	var dl := UI.wrap_label(s["desc"], 13, Color(0.82, 0.86, 0.96) if unlocked else UI.MUTED)
	dl.custom_minimum_size.x = 300
	v.add_child(dl)
	b.tooltip_text = s["desc"]
	b.pressed.connect(func():
		Meta.select_stage(sid)
		_style_stages())
	return b


## One card per consumable: how many you own, or where to buy them.
func _build_tools() -> void:
	for id in GameData.CONSUMABLE_ORDER:
		var c: Dictionary = GameData.CONSUMABLES[id]
		var n := Meta.consumable_count(id)
		var col: Color = c["color"]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UI.style(col.darkened(0.8) if n > 0 else Color(0.1, 0.1, 0.13), col.darkened(0.3) if n > 0 else Color(0.25, 0.27, 0.35), 10, 2, 8.0))
		card.tooltip_text = Loc.t("%s: %s
Buy more in the Royal Parlor's Consumables tab.") % [c["name"], c["desc"]]
		card.custom_minimum_size.x = 210
		tools_row.add_child(card)
		var text := UI.vbox(0)
		card.add_child(text)
		text.add_child(UI.label(c["name"], 15, col.lightened(0.25) if n > 0 else Color(0.55, 0.55, 0.62)))
		var lim: int = int(GameData.CONSUMABLE_RUN_LIMIT.get(id, 0))
		var sub := (Loc.t("Bringing %d of %d  (max %d)") % [Meta.consumable_brought(id), n, lim]) if n > 0 else Loc.t("None (Royal Parlor Consumables)")
		text.add_child(UI.label(sub, 12, UI.GOLD if n > 0 else UI.MUTED))

func _style_stages() -> void:
	for sid in stage_buttons:
		var b: Button = stage_buttons[sid]
		var col: Color = GameData.STAGES[sid]["accent"]
		var on: bool = sid == Meta.selected_stage
		b.add_theme_stylebox_override("normal", UI.style(col.darkened(0.45) if on else col.darkened(0.75), Color.WHITE if on else col.darkened(0.3), 10, 3 if on else 2))
		b.add_theme_stylebox_override("hover", UI.style(col.darkened(0.35) if on else col.darkened(0.55), Color.WHITE if on else col.lightened(0.2), 10, 3 if on else 2))


## Hero keys go before the GUI: otherwise Left/Right only move keyboard focus off Start Run.
func _input(event: InputEvent) -> void:
	var step := _hero_step(event)
	if step == 0:
		return
	get_viewport().set_input_as_handled()
	if details_overlay != null:
		browse_details(step)
	else:
		cycle_hero(step)


func _unhandled_input(event: InputEvent) -> void:
	if details_overlay != null:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close_details()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if stage_page.visible:  # Esc backs out of the stage page first
			show_hero_page()
		else:
			exit_program()


## Closes MRL-Survivors: back to the PC desktop.
func exit_program() -> void:
	main.show_pc("desktop")
