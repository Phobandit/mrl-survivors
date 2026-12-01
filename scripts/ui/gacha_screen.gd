extends Control
## Summon screen, opened from The Royal Parlor in Haven (Back and Esc return there): Heroes,
## Toys (Mystery Boxes) and Equipment categories, each with Common / Rare / Legendary banners. Equipment has
## no Starlight meter (every item is its own roll); a full inventory blocks equipment summons.
## Higher banners cost rarer currency and lean toward SR and SSR results. Pity is per banner.

const UI = preload("res://scripts/ui/ui.gd")
const Starfield = preload("res://scripts/ui/starfield.gd")
const Portrait = preload("res://scripts/ui/hero_portrait.gd")
const RelicIcon = preload("res://scripts/ui/relic_icon.gd")
const EquipIcon = preload("res://scripts/ui/equipment_icon.gd")
const TAB_COLOR := Color("7a4fc0")

var main
var return_to := "town"  # "town" (Haven) or "pc" (the PC desktop): where Back and Esc go
var category := "hero"
var banner_id := "hero_common"
var wallet_slot: HBoxContainer
var tab_buttons := {}
var banner_list: VBoxContainer
var banner_buttons := {}
var info: VBoxContainer
var results: GridContainer
var hint: Label
var pull1: Button
var pull10: Button
# Starlight meter card (per category)
var star_card: Button
var star_bar: ProgressBar
var star_bar_label: Label
var star_status: Label
var star_pulsing := false
var pulse_t := 0.0
# Floating toy details shown beside a hovered / focused toy result card
var tooltip: PanelContainer
var tooltip_card: Control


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
	back.custom_minimum_size = Vector2(120, 44)
	back.pressed.connect(_back)
	top.add_child(back)
	var titles := UI.vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(titles)
	titles.add_child(UI.label("THE ROYAL PARLOR", 34, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 5))
	titles.add_child(UI.label("Summon heroes and equipment, and open Mystery Boxes" if GameData.RELICS_ENABLED else "Summon heroes and equipment", 15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	wallet_slot = UI.hbox()
	wallet_slot.alignment = BoxContainer.ALIGNMENT_END
	top.add_child(wallet_slot)

	var tabs := UI.hbox(10)
	root.add_child(tabs)
	for c in [["hero", "Hero Banners"], ["relic", "Mystery Boxes"], ["equipment", "Equipment Banners"]]:
		if not c[0] in GameData.banner_categories():
			continue
		var b := UI.button(c[1], 18, TAB_COLOR)
		b.custom_minimum_size = Vector2(230, 42)
		b.pressed.connect(func(): _select_category(c[0]))
		tabs.add_child(b)
		tab_buttons[c[0]] = b

	var body := UI.hbox(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	banner_list = UI.vbox(10)
	banner_list.custom_minimum_size.x = 300
	body.add_child(banner_list)

	var panel := UI.panel(Color(0.05, 0.06, 0.1, 0.92))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(panel)
	var rv := UI.vbox(8)
	panel.add_child(rv)
	info = UI.vbox(4)
	rv.add_child(info)
	rv.add_child(HSeparator.new())
	var rc := CenterContainer.new()
	rc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(rc)
	var stack := UI.vbox()
	rc.add_child(stack)
	hint = UI.label("", 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	stack.add_child(hint)
	results = GridContainer.new()
	results.columns = 5
	results.add_theme_constant_override("h_separation", 10)
	results.add_theme_constant_override("v_separation", 10)
	stack.add_child(results)
	var buttons := UI.hbox(20)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_child(buttons)
	pull1 = UI.button("", 19, Color("3a6fd8"))
	pull1.custom_minimum_size = Vector2(290, 50)
	pull1.pressed.connect(func(): _do_pull(1))
	buttons.add_child(pull1)
	pull10 = UI.button("", 19, Color("b0852b"))
	pull10.custom_minimum_size = Vector2(290, 50)
	pull10.pressed.connect(func(): _do_pull(10))
	buttons.add_child(pull10)

	tooltip = PanelContainer.new()
	tooltip.top_level = true
	tooltip.z_index = 100
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.visible = false
	add_child(tooltip)

	_select_category("hero")
	pull10.call_deferred("grab_focus")


# --- Category and banner selection -----------------------------------------------------------

func _select_category(c: String) -> void:
	category = c
	for k in tab_buttons:
		var b: Button = tab_buttons[k]
		var on: bool = k == c
		b.add_theme_stylebox_override("normal", UI.style(TAB_COLOR.darkened(0.1) if on else TAB_COLOR.darkened(0.6), Color.WHITE if on else TAB_COLOR.darkened(0.2), 10, 2))
		b.add_theme_stylebox_override("hover", UI.style(TAB_COLOR if on else TAB_COLOR.darkened(0.35), Color.WHITE if on else TAB_COLOR.lightened(0.2), 10, 2))
	for child in banner_list.get_children():
		child.queue_free()
	banner_buttons.clear()
	for id in GameData.BANNER_ORDER[c]:
		var card := _banner_card(id)
		banner_list.add_child(card)
		banner_buttons[id] = card
	if c == "equipment":  # no Starlight meter for equipment: the inventory instead
		star_card = null
		star_pulsing = false
		var inv := UI.panel(Color(0.08, 0.09, 0.14, 0.9))
		inv.custom_minimum_size = Vector2(300, 0)
		var iv := UI.vbox(4)
		inv.add_child(iv)
		iv.add_child(UI.label("Inventory", 18, Color.WHITE))
		var inv_label := UI.label("", 14, UI.MUTED)
		inv_label.name = "InvLabel"
		iv.add_child(inv_label)
		iv.add_child(UI.wrap_label("No Starlight meter: items don't max out. Salvage spares in the Equipment app.", 12, Color(0.6, 0.62, 0.72)))
		banner_list.add_child(inv)
	else:
		star_card = _starlight_card()
		banner_list.add_child(star_card)
		_show_meter(Meta.starlight_value(category))  # again, now on screen, so a full meter can pulse
	_select_banner(GameData.BANNER_ORDER[c][0])


func _rates_text(b: Dictionary) -> String:
	var r: Array = b["rates"]
	return Loc.t("SSR %s   SR %s   R %s") % [_pct(r[2]), _pct(r[1]), _pct(r[0])]


func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


func _banner_card(id: String) -> Button:
	var b: Dictionary = GameData.BANNERS[id]
	var tier: int = b["tier"]
	var accent: Color = GameData.BANNER_TIER_COLORS[tier]
	var btn := UI.button("", 16, accent)
	btn.custom_minimum_size = Vector2(300, 112)
	btn.pressed.connect(func(): _select_banner(id))
	var v := UI.vbox(3)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_right = -16
	v.offset_top = 9
	v.offset_bottom = -9
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)
	v.add_child(UI.label(b["name"], 19, Color.WHITE))
	v.add_child(UI.label(_rates_text(b), 14, Color(0.85, 0.87, 0.95)))
	var cur: String = b["currency"]
	v.add_child(UI.currency_chip(cur, Loc.t("%s per summon") % GameData.currency_text(cur, b["cost"]), 14))
	v.add_child(UI.label(Loc.t("You have %d") % Meta.currency(cur), 13, UI.MUTED))
	return btn


## The Starlight meter: a gold bar that maxed duplicates fill; when full it opens a free SSR summon.
func _starlight_card() -> Button:
	var gold: Color = GameData.STARLIGHT_COLOR
	var btn := UI.button("", 16, gold)
	btn.custom_minimum_size = Vector2(300, 128)
	btn.pressed.connect(func(): _select_banner("starlight"))
	var v := UI.vbox(5)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_right = -16
	v.offset_top = 10
	v.offset_bottom = -10
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)
	v.add_child(UI.label(GameData.STARLIGHT[category]["name"], 19, gold.lightened(0.3)))
	star_bar = ProgressBar.new()
	star_bar.max_value = GameData.STARLIGHT_MAX
	star_bar.show_percentage = false
	star_bar.custom_minimum_size = Vector2(0, 22)
	star_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_bar.add_theme_stylebox_override("background", UI.style(Color(0.05, 0.05, 0.09), gold.darkened(0.4), 8, 1, 0.0))
	star_bar.add_theme_stylebox_override("fill", UI.style(gold, Color(1, 1, 1, 0.6), 8, 1, 0.0))
	v.add_child(star_bar)
	star_bar_label = UI.label("", 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4)
	star_bar_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	star_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	star_bar.add_child(star_bar_label)
	star_status = UI.label("", 13, UI.MUTED)
	v.add_child(star_status)
	var f: Array = GameData.STARLIGHT_FILL
	v.add_child(UI.label(Loc.t("Maxed duplicates fill it:  R +%d  SR +%d  SSR +%d") % [f[0], f[1], f[2]], 12, Color(0.75, 0.72, 0.6)))
	star_card = btn
	_show_meter(Meta.starlight_value(category))
	return btn


## Draws the meter at `value` (used live while it animates) and its status line.
func _show_meter(value: float) -> void:
	star_bar.value = value
	var full := value >= GameData.STARLIGHT_MAX
	star_bar_label.text = "FULL" if full else "%d / %d" % [roundi(value), GameData.STARLIGHT_MAX]
	var pool := Meta.starlight_pool(category)
	if full and not pool.is_empty():
		star_status.text = "Ready! Open for a free SSR"
		star_status.add_theme_color_override("font_color", UI.GOLD)
	elif full:
		star_status.text = "Full: every SSR maxed, waiting for new ones"
		star_status.add_theme_color_override("font_color", UI.MUTED)
	else:
		star_status.text = Loc.t("%d more to fill") % (GameData.STARLIGHT_MAX - roundi(value))
		star_status.add_theme_color_override("font_color", UI.MUTED)
	# A full, openable meter pulses so it can't be missed (animated in _process).
	star_pulsing = full and not pool.is_empty()
	if not star_pulsing:
		star_card.modulate = Color.WHITE


func _process(delta: float) -> void:
	pulse_t += delta
	if tooltip and tooltip.visible:
		_place_tooltip()
	if star_pulsing and star_card != null and is_instance_valid(star_card):
		star_card.modulate = Color.WHITE.lerp(Color(1.35, 1.25, 1.0), 0.5 + 0.5 * sin(pulse_t * 5.0))


## Fills the meter from `from` to its current value after the result cards have flipped.
func _animate_meter(from: int, delay: float) -> void:
	if star_card == null:
		return
	var to := Meta.starlight_value(category)
	_show_meter(from)
	if to == from:
		return
	var tw := star_bar.create_tween()
	tw.tween_interval(delay)
	tw.tween_method(func(v: float): _show_meter(v), float(from), float(to), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if to >= GameData.STARLIGHT_MAX:
		tw.tween_callback(func(): Sfx.play("level_up"))


func _select_banner(id: String) -> void:
	banner_id = id
	if star_card != null and is_instance_valid(star_card):
		star_card.add_theme_stylebox_override("normal", UI.style(GameData.STARLIGHT_COLOR.darkened(0.45 if id == "starlight" else 0.72), Color.WHITE if id == "starlight" else GameData.STARLIGHT_COLOR.darkened(0.2), 10, 3 if id == "starlight" else 2))
	for k in banner_buttons:
		var btn: Button = banner_buttons[k]
		var accent: Color = GameData.BANNER_TIER_COLORS[GameData.BANNERS[k]["tier"]]
		var on: bool = k == id
		btn.add_theme_stylebox_override("normal", UI.style(accent.darkened(0.3) if on else accent.darkened(0.65), Color.WHITE if on else accent.darkened(0.1), 10, 3 if on else 2))
		btn.add_theme_stylebox_override("hover", UI.style(accent.darkened(0.2) if on else accent.darkened(0.45), Color.WHITE if on else accent.lightened(0.25), 10, 3 if on else 2))
	_hide_tooltip()
	for c in results.get_children():
		c.queue_free()
	hint.visible = true
	hint.text = "The stars await your offering."
	_refresh()


func _refresh() -> void:
	for c in wallet_slot.get_children():
		c.queue_free()
	wallet_slot.add_child(UI.wallet(16))
	for k in banner_buttons:  # keep "You have N" current on the banner cards
		var card: Button = banner_buttons[k]
		var lbl: Label = card.get_child(0).get_child(3)
		lbl.text = Loc.t("You have %d") % Meta.currency(GameData.BANNERS[k]["currency"])
	for c in info.get_children():
		c.queue_free()
	if banner_id == "starlight":
		_refresh_starlight()
		return
	pull10.visible = true

	var b: Dictionary = GameData.BANNERS[banner_id]
	var tier: int = b["tier"]
	var cur: String = b["currency"]
	info.add_child(UI.label(b["name"], 26, GameData.BANNER_TIER_COLORS[tier].lightened(0.25), HORIZONTAL_ALIGNMENT_LEFT, 4))
	info.add_child(UI.wrap_label(b["desc"], 14, Color(0.85, 0.87, 0.95)))
	var rates := UI.hbox(18)
	info.add_child(rates)
	for r in [2, 1, 0]:
		rates.add_child(UI.label("%s %s" % [GameData.RARITY_NAMES[r], _pct(b["rates"][r])], 17, GameData.RARITY_COLORS[r]))
	var g: int = b["guarantee10"]
	if b["pool"] == "equipment":
		_refresh_equipment_info(b, g)
	else:
		_refresh_collection_info(b, g)
	pull1.text = Loc.t("Summon x1   -   %s") % GameData.currency_text(cur, b["cost"])
	pull10.text = Loc.t("Summon x10   -   %s") % GameData.currency_text(cur, b["cost10"])
	pull1.disabled = not Meta.can_pull(banner_id, 1)
	pull10.disabled = not Meta.can_pull(banner_id, 10)
	if b["pool"] == "equipment" and not Meta.equipment_summons_open():
		hint.visible = true
		hint.text = "Locked: Equipment Banners open once Daisy's equipment tutorial is done (or skipped)."
	elif Meta.pull_blocked(banner_id, 1) or Meta.pull_blocked(banner_id, 10):
		hint.visible = true
		hint.text = Loc.t("Your inventory is full (%d / %d). Salvage items in the Equipment app to make room.") % [Meta.gear.size(), GameData.EQUIP_INVENTORY_CAP] if Meta.pull_blocked(banner_id, 1) else "Not enough room for 10 items: salvage some in the Equipment app."


func _refresh_equipment_info(_b: Dictionary, g: int) -> void:
	info.add_child(UI.label(Loc.t("10x summon: at least one %s.    Each item's slot is random; its affixes are rolled.") % ("SSR" if g == 2 else Loc.t("SR or better")), 13, UI.GOLD))
	info.add_child(UI.label("R: 2 affixes   SR: 3 affixes   SSR: 4 affixes, plus a unique effect on rings and necklaces", 13, UI.MUTED))
	for ch in banner_list.get_children():
		var lbl = ch.find_child("InvLabel", true, false)
		if lbl != null:
			lbl.text = Loc.t("%d / %d items") % [Meta.gear.size(), GameData.EQUIP_INVENTORY_CAP]
			lbl.add_theme_color_override("font_color", Color("ff8a8a") if Meta.inventory_full() else UI.MUTED)


func _refresh_collection_info(b: Dictionary, g: int) -> void:
	info.add_child(UI.label(Loc.t("10x summon: at least one %s.    Maxed duplicates fill the Starlight meter (%d / %d).") % [
		"SSR" if g == 2 else Loc.t("SR or better"), Meta.starlight_value(category), GameData.STARLIGHT_MAX], 13, UI.GOLD))
	var defs: Dictionary = GameData.HEROES if b["pool"] == "hero" else GameData.RELICS
	var ssr_names: PackedStringArray = []
	for id in defs:
		if defs[id]["rarity"] == 2:
			ssr_names.append(defs[id]["name"])
	info.add_child(UI.label(Loc.t("SSR %s:  %s") % [Loc.t("heroes") if b["pool"] == "hero" else Loc.t("dolls"), ", ".join(ssr_names)], 13, UI.MUTED))


## Right panel for the Starlight banner: the meter, what it can give, one free summon.
func _refresh_starlight() -> void:
	var s: Dictionary = GameData.STARLIGHT[category]
	var defs: Dictionary = GameData.HEROES if category == "hero" else GameData.RELICS
	var store: Dictionary = Meta.heroes if category == "hero" else Meta.relics
	var plural := Loc.t("heroes") if category == "hero" else Loc.t("dolls")
	info.add_child(UI.label(s["name"], 26, GameData.STARLIGHT_COLOR, HORIZONTAL_ALIGNMENT_LEFT, 4))
	info.add_child(UI.wrap_label(s["desc"], 14, Color(0.85, 0.87, 0.95)))
	info.add_child(UI.label("SSR 100%", 17, GameData.RARITY_COLORS[2]))
	var value := Meta.starlight_value(category)
	info.add_child(UI.label(Loc.t("Meter %d / %d.   Copies of items you've already maxed fill it; opening it empties it.") % [value, GameData.STARLIGHT_MAX], 13, UI.GOLD))
	var options: PackedStringArray = []
	for id in defs:
		if defs[id]["rarity"] == 2:
			var copies := int(store.get(id, 0))
			if copies >= GameData.max_copies(category):
				options.append(Loc.t("%s (maxed)") % defs[id]["name"])
			elif copies == 0:
				options.append(Loc.t("%s (new)") % defs[id]["name"])
			else:
				options.append("%s (%d/%d)" % [defs[id]["name"], copies, GameData.max_copies(category)])
	info.add_child(UI.label(Loc.t("Possible SSR %s:  %s") % [plural, ", ".join(options)], 13, UI.MUTED))
	if Meta.starlight_pool(category).is_empty():
		info.add_child(UI.label(Loc.t("Every SSR %s is maxed. The meter keeps its charge for new SSR %s.") % [plural, plural], 13, Color("ff8a8a")))
	pull10.visible = false
	pull1.text = "Open Starlight Summon   -   Free"
	pull1.disabled = not Meta.can_open_starlight(category)
	if not hint.visible:
		return
	hint.text = "Fill the meter to open." if value < GameData.STARLIGHT_MAX else "The stars are aligned."


# --- Summoning -----------------------------------------------------------------------------

func _do_pull(n: int) -> void:
	var meter_before := Meta.starlight_value(category)
	var res: Array
	if banner_id == "starlight":
		var one := Meta.open_starlight(category)
		res = [] if one.is_empty() else [one]
	else:
		res = Meta.pull(banner_id, n)
	if res.is_empty():
		return
	hint.visible = false
	Sfx.play("summon")
	_hide_tooltip()
	for c in results.get_children():
		c.queue_free()
	for i in res.size():
		var card := _make_card(res[i])
		results.add_child(card)
		_animate_card(card, i * 0.09, res[i]["rarity"])
	_refresh()
	_animate_meter(meter_before, 0.45 + res.size() * 0.09)


func _make_card(r: Dictionary) -> Control:
	var rarity: int = r["rarity"]
	var col: Color = GameData.RARITY_COLORS[rarity]
	if r["kind"] == "equipment":
		return _make_item_card(r["item"], col)
	var is_hero: bool = r["kind"] == "hero"
	var def: Dictionary = GameData.HEROES[r["id"]] if is_hero else GameData.RELICS[r["id"]]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.style(col.darkened(0.78), col, 10, 3 if rarity == 2 else 2, 6.0))
	card.custom_minimum_size = Vector2(124, 138)
	var v := UI.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	v.add_child(UI.label(GameData.RARITY_NAMES[rarity], 17, col, HORIZONTAL_ALIGNMENT_CENTER, 4))
	var pic
	if is_hero:
		pic = Portrait.new()
		pic.color = def["color"]
		pic.hero_id = r["id"]
	else:
		pic = RelicIcon.new()
		pic.relic_id = r["id"]
	pic.custom_minimum_size = Vector2(0, 44)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)
	if not is_hero:  # toy cards show their details on hover or keyboard focus
		var rid: String = r["id"]
		card.focus_mode = Control.FOCUS_ALL
		card.mouse_entered.connect(func(): _show_relic_tooltip(card, rid))
		card.mouse_exited.connect(_hide_tooltip.bind(card))
		card.focus_entered.connect(func(): _show_relic_tooltip(card, rid))
		card.focus_exited.connect(_hide_tooltip.bind(card))
	var name_label := UI.wrap_label(def["name"], 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	name_label.custom_minimum_size.x = 110
	v.add_child(name_label)
	var status := ""
	var status_col := UI.MUTED
	if r["refund"] > 0:
		status = Loc.t("Maxed  +%d") % r["refund"]
		status_col = Color("ff8ee6")
	elif r["is_new"]:
		status = "NEW!"
		status_col = UI.GOLD
	else:
		status = Loc.t("Copy %d/%d") % [r["copies"], GameData.max_copies(r["kind"])]
		status_col = Color("9fe8a0")
	v.add_child(UI.label(status, 13, status_col, HORIZONTAL_ALIGNMENT_CENTER))
	if int(r.get("fill", 0)) > 0:
		v.add_child(UI.label(Loc.t("+%d Starlight") % r["fill"], 12, GameData.STARLIGHT_COLOR, HORIZONTAL_ALIGNMENT_CENTER))
	return card


# --- Toy tooltip -------------------------------------------------------------------------

const TOOLTIP_W := 340.0


## Fills the floating tooltip with a toy's details and shows it beside `card`.
func _show_relic_tooltip(card: Control, id: String) -> void:
	var rd: Dictionary = GameData.RELICS[id]
	var rarity: int = rd["rarity"]
	var col: Color = GameData.RARITY_COLORS[rarity]
	var copies: int = Meta.relics.get(id, 0)
	var max_c := GameData.MAX_RELIC_COPIES
	for c in tooltip.get_children():
		c.queue_free()
	tooltip.add_theme_stylebox_override("panel", UI.style(Color(0.04, 0.05, 0.09, 0.97), col, 10, 2, 12.0))
	tooltip.custom_minimum_size.x = TOOLTIP_W

	var v := UI.vbox(6)
	tooltip.add_child(v)
	var head := UI.hbox(10)
	v.add_child(head)
	var icon := RelicIcon.new()
	icon.relic_id = id
	icon.custom_minimum_size = Vector2(52, 52)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(icon)
	var names := UI.vbox(0)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(names)
	names.add_child(UI.label(rd["name"], 20, col, HORIZONTAL_ALIGNMENT_LEFT, 3))
	names.add_child(UI.label(Loc.t("%s (%s)   -   Owned %d / %d") % [GameData.TOY_TIER_NAMES[rarity], GameData.RARITY_NAMES[rarity], copies, max_c], 13, UI.GOLD))
	v.add_child(UI.wrap_label(rd["desc"], 13, Color(0.85, 0.87, 0.95)))
	v.add_child(HSeparator.new())

	var base: Dictionary = rd["base"]
	var per: Dictionary = rd["per"]
	var rows: Array = [["Per copy", GameData.describe_mods(per)]]
	if not base.is_empty():
		rows.append(["Once owned", GameData.describe_mods(base)])
	rows.append(["Current bonus", _relic_total(id, copies) if copies > 0 else "None"])
	if copies >= max_c:
		rows.append(["Next copy", Loc.t("Maxed: refunds %d crystals") % GameData.OVERFLOW_REFUND[rarity]])
	rows.append([Loc.t("At %d copies") % max_c, _relic_total(id, max_c)])
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 4)
	v.add_child(g)
	for row in rows:
		var key := UI.label(row[0], 13, UI.MUTED)
		key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		g.add_child(key)
		var value := UI.wrap_label(row[1], 13, Color.WHITE)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(value)

	if is_instance_valid(tooltip_card):
		tooltip_card.self_modulate = Color.WHITE
	tooltip_card = card
	card.self_modulate = Color(1.5, 1.5, 1.5)  # brighten the highlighted card's frame
	tooltip.visible = true
	tooltip.modulate.a = 0.0  # placed (and faded in) next frame, once the wrapped text has its height
	_place_tooltip()


## Hides the tooltip; with `card`, only if it is showing that card (so a late exit can't hide a newer one).
func _hide_tooltip(card: Control = null) -> void:
	if card != null and card != tooltip_card:
		return
	if is_instance_valid(tooltip_card):
		tooltip_card.self_modulate = Color.WHITE
	tooltip_card = null
	if tooltip:
		tooltip.visible = false


## Keeps the tooltip beside its card: right of it, or left when there's no room, inside the screen.
func _place_tooltip() -> void:
	if not tooltip.visible:
		return
	if not is_instance_valid(tooltip_card) or not tooltip_card.is_visible_in_tree():
		_hide_tooltip()
		return
	tooltip.reset_size()
	var screen := get_viewport_rect().size
	var r := tooltip_card.get_global_rect()
	var sz := tooltip.size
	var pos := Vector2(r.end.x + 10, r.position.y)
	if pos.x + sz.x > screen.x - 8:
		pos.x = r.position.x - 10 - sz.x
	pos.x = clampf(pos.x, 8, maxf(8, screen.x - sz.x - 8))
	pos.y = clampf(pos.y, 8, maxf(8, screen.y - sz.y - 8))
	tooltip.position = pos
	tooltip.modulate.a = minf(1.0, tooltip.modulate.a + 0.34)


func _relic_total(id: String, copies: int) -> String:
	var rd: Dictionary = GameData.RELICS[id]
	var mods := {}
	GameData.add_mods(mods, rd["base"])
	GameData.add_mods(mods, rd["per"], copies)
	return GameData.describe_mods(mods)


func _animate_card(card: Control, delay: float, rarity: int) -> void:
	card.modulate = Color(1, 1, 1, 0)
	card.pivot_offset = card.custom_minimum_size / 2.0
	card.scale = Vector2(0.5, 0.5)
	var tw := card.create_tween()
	tw.tween_interval(delay + 0.35)  # let the summon swell play first
	tw.tween_callback(Sfx.play.bind(["reveal_r", "reveal_sr", "reveal_ssr"][rarity]))
	tw.tween_property(card, "modulate", Color(1, 1, 1, 1), 0.2)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if rarity == 2:
		tw.tween_property(card, "modulate", Color(1.8, 1.6, 1.0, 1), 0.15)
		tw.tween_property(card, "modulate", Color(1, 1, 1, 1), 0.35)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()


## Back / Esc: to the PC desktop when opened from it, else to Haven.
func _back() -> void:
	if return_to == "pc":
		main.show_pc("desktop")
	else:
		main.show_town()


## An equipment result: the item icon, its name, slot and rarity. Hover / focus shows its affixes.
func _make_item_card(it: Dictionary, col: Color) -> Control:
	var rarity := int(it["rarity"])
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.style(col.darkened(0.78), col, 10, 3 if rarity == 2 else 2, 6.0))
	card.custom_minimum_size = Vector2(124, 138)
	var v := UI.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	v.add_child(UI.label(GameData.RARITY_NAMES[rarity], 17, col, HORIZONTAL_ALIGNMENT_CENTER, 4))
	var pic := EquipIcon.new()
	pic.show_item(it)
	pic.custom_minimum_size = Vector2(0, 44)
	v.add_child(pic)
	var name_label := UI.wrap_label(GameData.equipment_name(it), 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	name_label.custom_minimum_size.x = 110
	v.add_child(name_label)
	v.add_child(UI.label(GameData.EQUIP_SLOT_NAMES[it["slot"]], 12, Color("9fe8a0"), HORIZONTAL_ALIGNMENT_CENTER))
	card.focus_mode = Control.FOCUS_ALL
	card.mouse_entered.connect(func(): _show_item_tooltip(card, it))
	card.mouse_exited.connect(_hide_tooltip.bind(card))
	card.focus_entered.connect(func(): _show_item_tooltip(card, it))
	card.focus_exited.connect(_hide_tooltip.bind(card))
	return card


func _show_item_tooltip(card: Control, it: Dictionary) -> void:
	var col: Color = GameData.RARITY_COLORS[int(it["rarity"])]
	for c in tooltip.get_children():
		c.queue_free()
	tooltip.add_theme_stylebox_override("panel", UI.style(Color(0.04, 0.05, 0.09, 0.97), col, 10, 2, 12.0))
	tooltip.custom_minimum_size.x = TOOLTIP_W
	var v := UI.vbox(5)
	tooltip.add_child(v)
	v.add_child(UI.label(GameData.equipment_name(it), 20, col, HORIZONTAL_ALIGNMENT_LEFT, 3))
	v.add_child(UI.label("%s %s" % [GameData.RARITY_NAMES[int(it["rarity"])], GameData.EQUIP_SLOT_NAMES[it["slot"]].to_lower()], 13, UI.GOLD))
	for aid in GameData.affixes_by_strength(it):
		v.add_child(UI.label(GameData.describe_affix(aid, float(it["affixes"][aid])), 14, Color.WHITE))
	if String(it["unique"]) != "":
		var u: Dictionary = GameData.EQUIPMENT_UNIQUES[it["unique"]]
		v.add_child(UI.label(Loc.t("Unique: %s") % u["name"], 14, Color("ffe08a")))
		v.add_child(UI.wrap_label(u["desc"], 12, Color(0.9, 0.88, 0.75)))
	if is_instance_valid(tooltip_card):
		tooltip_card.self_modulate = Color.WHITE
	tooltip_card = card
	card.self_modulate = Color(1.5, 1.5, 1.5)
	tooltip.visible = true
	tooltip.modulate.a = 0.0
	_place_tooltip()
