extends RefCounted
## The Workshop's panel in Haven (opened by town_screen.gd). Two tabs:
##   Hopper - deposit crystals (+100 / +500 / All) or withdraw them. Each time a run ends the
##            Workshop turns some of them into Materials (Meta.process_workshop).
##   Craft  - build the tools used in runs (GameData.CONSUMABLES), then upgrade them for more
##            charges, with crystals and Materials.
## Plus the Workshop's Upgrade button. The town rebuilds this panel whenever progress changes
## (Meta.changed), so every number here is always current.

const UI = preload("res://scripts/ui/ui.gd")
const TAB_META := "workshop_tab"


## Fills `v` with the panel and returns the control that should take focus.
static func build(town, v: VBoxContainer) -> Control:
	var col: Color = GameData.BASE_BUILDINGS["workshop"]["color"]
	var tab: String = town.get_meta(TAB_META, "hopper")
	v.custom_minimum_size.x = 660
	town.building_header(v, "workshop", false)  # no blurb: the panel needs the room

	var tabs := UI.hbox(10)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(tabs)
	for t in [["hopper", "Hopper"], ["craft", "Craft"]]:
		var tb := UI.button(t[1], 17, col.darkened(0.1) if t[0] == tab else Color("444a60"))
		tb.name = "Tab_" + t[0]
		tb.custom_minimum_size = Vector2(160, 42)
		tb.pressed.connect(func():
			town.set_meta(TAB_META, t[0])
			town._rebuild_modal())
		tabs.add_child(tb)
	v.add_child(HSeparator.new())

	var focus: Control = _hopper_tab(v, col) if tab == "hopper" else _craft_tab(v, col)

	v.add_child(HSeparator.new())
	var next := _next_level_text()
	if next != "":
		v.add_child(UI.wrap_label(next, 14, Color("e8c48a"), HORIZONTAL_ALIGNMENT_CENTER))
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(town.upgrade_button("workshop"))
	var close: Button = town.close_button()
	row.add_child(close)
	return focus if focus != null else close


static func _hopper_tab(v: VBoxContainer, _col: Color) -> Control:
	var lv := Meta.building_level("workshop")
	var fx := Meta.building_effect("workshop")
	var hop := Meta.hopper()
	var per_run := Meta.workshop_conversion(hop, lv)
	var info := UI.vbox(4)
	v.add_child(info)
	info.add_child(UI.currency_chip("crystals", Loc.t("Hopper:  %s crystals") % _n(hop), 22))
	info.add_child(UI.label(Loc.t("Rate:  %d crystals each, up to %d crystals per run") % [fx["ratio"], fx["throughput"]], 16, Color.WHITE))
	if per_run["materials"] > 0:
		var runs := Meta.hopper_runs_left()
		info.add_child(UI.label(Loc.t("Next run end:  +%d %s  -  hopper empty in %d run%s") % [per_run["materials"], GameData.MATERIALS_NAME, runs, Loc.s(runs)], 16, GameData.CURRENCIES[GameData.MATERIALS]["color"]))
	elif hop > 0:
		info.add_child(UI.label(Loc.t("Too few crystals to make any %s (%d crystals each).") % [GameData.MATERIALS_NAME, fx["ratio"]], 16, UI.MUTED))
	else:
		info.add_child(UI.label(Loc.t("Empty: deposit crystals and they turn into %s as you play.") % GameData.MATERIALS_NAME, 16, UI.MUTED))
	info.add_child(UI.label(Loc.t("Made so far:  %s %s from %s crystals") % [_n(int(Meta.workshop["made"])), GameData.MATERIALS_NAME, _n(int(Meta.workshop["converted"]))], 13, Color(0.55, 0.58, 0.7)))

	var row := UI.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var first: Button = null
	for step in GameData.HOPPER_STEPS:
		var b := UI.button("+%d" % step, 16, Color("8a5a2b"))
		b.name = Loc.t("Deposit_%d") % step
		b.custom_minimum_size = Vector2(96, 44)
		b.disabled = Meta.crystals <= 0
		b.tooltip_text = Loc.t("Move %d crystals from your wallet into the hopper (or all you have, if less).") % step
		b.pressed.connect(func(): deposit(step))
		row.add_child(b)
		if first == null:
			first = b
	var all := UI.button("All", 16, Color("8a5a2b"))
	all.name = "Deposit_all"
	all.custom_minimum_size = Vector2(96, 44)
	all.disabled = Meta.crystals <= 0
	all.tooltip_text = "Move every crystal you have into the hopper."
	all.pressed.connect(func(): deposit(Meta.crystals))
	row.add_child(all)
	var out := UI.button("Withdraw", 16, Color("555c78"))
	out.name = "Withdraw"
	out.custom_minimum_size = Vector2(130, 44)
	out.disabled = hop <= 0
	out.tooltip_text = "Take every crystal back out of the hopper."
	out.pressed.connect(func():
		if Meta.hopper_withdraw() > 0:
			Sfx.play("click"))
	row.add_child(out)
	return first if not first.disabled else out


static func deposit(amount: int) -> int:
	var n := Meta.hopper_deposit(amount)
	if n > 0:
		Sfx.play("pickup")
	return n


static func _craft_tab(v: VBoxContainer, _col: Color) -> Control:
	v.add_child(UI.wrap_label(Loc.t("Build a tool once and keep it. Every run starts with all its charges (used on level-ups and Event Chests), and they refill when the run ends. Upgrades add charges, up to %d.") % GameData.TOOL_MAX_CHARGES, 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var cards := UI.hbox(10)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(cards)
	var first: Button = null
	for id in GameData.CONSUMABLE_ORDER:
		var c: Dictionary = GameData.CONSUMABLES[id]
		var unlocked := Meta.is_consumable_unlocked(id)
		var n := Meta.tool_charges(id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UI.style(c["color"].darkened(0.82) if unlocked else Color(0.1, 0.1, 0.13), c["color"].darkened(0.3) if n > 0 else (c["color"].darkened(0.6) if unlocked else Color(0.25, 0.25, 0.3)), 10, 2, 10.0))
		card.custom_minimum_size.x = 206
		cards.add_child(card)
		var text := UI.vbox(4)
		card.add_child(text)
		text.add_child(UI.label(c["name"], 18, c["color"].lightened(0.25) if unlocked else Color(0.55, 0.55, 0.62), HORIZONTAL_ALIGNMENT_CENTER))
		# Charges: a pip per charge slot, filled for the ones you have
		var pips := UI.hbox(6)
		pips.alignment = BoxContainer.ALIGNMENT_CENTER
		text.add_child(pips)
		for i in GameData.TOOL_MAX_CHARGES:
			var pip := Panel.new()
			pip.custom_minimum_size = Vector2(16, 16)
			pip.add_theme_stylebox_override("panel", UI.style(c["color"] if i < n else Color(0.08, 0.08, 0.11), c["color"].lightened(0.2) if i < n else Color(0.3, 0.3, 0.36), 8, 2, 0.0))
			pips.add_child(pip)
		var status := "Not built" if n <= 0 else Loc.t("%d / %d charges per run") % [n, GameData.TOOL_MAX_CHARGES]
		text.add_child(UI.label(status, 14, UI.GOLD if n > 0 else UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		var d := UI.wrap_label(c["desc"], 13, Color(0.85, 0.87, 0.95) if unlocked else Color(0.5, 0.5, 0.58), HORIZONTAL_ALIGNMENT_CENTER)
		d.custom_minimum_size = Vector2(186, 88)  # same height on every card, so the buttons line up
		text.add_child(d)
		var next := Meta.tool_next_cost(id)
		var cost := UI.hbox(12)
		cost.alignment = BoxContainer.ALIGNMENT_CENTER
		cost.custom_minimum_size.y = 26
		text.add_child(cost)
		for cur in next:
			cost.add_child(UI.currency_chip(cur, str(next[cur]), 15))
		var b: Button
		if not unlocked:
			b = UI.button(Loc.t("Workshop Lv %d") % int(c["unlock"]), 14, Color("444a60"))
			b.disabled = true
			b.tooltip_text = Loc.t("Upgrade the Workshop to level %d to build this.") % int(c["unlock"])
		elif next.is_empty():
			b = UI.button("Fully upgraded", 14, Color("444a60"))
			b.disabled = true
		else:
			b = UI.button("Build" if n <= 0 else "Upgrade  (+1 charge)", 16 if n <= 0 else 14, c["color"].darkened(0.2))
			b.disabled = not Meta.can_craft(id)
			if b.disabled:
				b.tooltip_text = Loc.t("Not enough crystals or %s.") % GameData.MATERIALS_NAME
		b.name = "Craft_" + id
		b.custom_minimum_size = Vector2(170, 42)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func():
			if Meta.craft(id):
				Sfx.play("sparkle"))
		text.add_child(b)
		if first == null and not b.disabled:
			first = b
	return first

## What the next Workshop level would change, or "" at max level.
static func _next_level_text() -> String:
	var lv := Meta.building_level("workshop")
	if lv >= GameData.BASE_MAX_LEVEL:
		return Loc.t("Fully upgraded: up to %d crystals per run, %d crystals per %s.") % [GameData.WORKSHOP_THROUGHPUT[lv - 1], GameData.WORKSHOP_RATIO[lv - 1], GameData.MATERIALS_NAME]
	var parts: PackedStringArray = [Loc.t("Level %d: up to %d crystals per run at %d crystals each") % [lv + 1, GameData.WORKSHOP_THROUGHPUT[lv], GameData.WORKSHOP_RATIO[lv]]]
	for id in GameData.CONSUMABLE_ORDER:
		if int(GameData.CONSUMABLES[id]["unlock"]) == lv + 1:
			parts.append(Loc.t("lets you build the %s") % GameData.CONSUMABLES[id]["name"])
	return Loc.t(", ").join(parts) + Loc.t(".")


static func _n(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out
