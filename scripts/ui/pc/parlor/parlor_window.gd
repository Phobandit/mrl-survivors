extends "res://scripts/ui/pc/pc_window.gd"
## The Royal Parlor as a PC desktop app (a pc_window): a tab list on the left (TABS) and the
## open tab's page on the right. Summons go through Meta exactly as the old summon screen did
## (gacha_screen.gd): same banners, odds, guarantees, Starlight and saving. A summon shows the
## results page (parlor_results.gd); Done returns to the tab.
##
## Pages are separate scripts (parlor_*.gd), each a Control built from `win` (this window).
## Add a tab = an entry in TABS plus a case in _make_page().

const PS = preload("res://scripts/ui/pc/parlor/parlor_style.gd")
const FeaturedPage = preload("res://scripts/ui/pc/parlor/parlor_featured.gd")
const SummonPage = preload("res://scripts/ui/pc/parlor/parlor_summon.gd")
const ResultsPage = preload("res://scripts/ui/pc/parlor/parlor_results.gd")
const ShopPage = preload("res://scripts/ui/pc/parlor/parlor_shop.gd")
const ConsumablesPage = preload("res://scripts/ui/pc/parlor/parlor_consumables.gd")
const RatesPage =preload("res://scripts/ui/pc/parlor/parlor_rates.gd")
const SIZE := Vector2(1120, 570)  # fits above the taskbar at 1280 x 720
const HISTORY_MAX := 50

# Tab list, top to bottom. "pool": a summon tab for that banner category. "divider": a line above.
const TABS := [
	{"id": "featured", "name": "Featured", "glyph": "*"},
	{"id": "hero", "name": "Hero Summons", "glyph": "H", "pool": "hero"},
	{"id": "equipment", "name": "Equipment Summons", "glyph": "E", "pool": "equipment"},
	{"id": "relic", "name": "Mystery Boxes", "glyph": "M", "pool": "relic"},
	{"id": "shop", "name": "Shop", "glyph": "$", "divider": true},
	{"id": "consumables", "name": "Consumables", "glyph": "C"},
	{"id": "rates", "name": "Rates & History", "glyph": "%", "divider": true},
]

## Summons made this session, newest first (Rates & History): {"time", "banner", "results"}.
## Not saved yet.
static var history: Array = []

var tab := "featured"
var banner_choice := {}  # summon tab id -> selected banner id (or "starlight")
var nav: VBoxContainer
var nav_buttons := {}
var host: MarginContainer
var page: Control = null


func _init() -> void:
	title = "Royal Parlor"
	content_margin = 0


func _build() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.custom_minimum_size = SIZE
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)

	var nav_bg := PanelContainer.new()
	var ns := PS.box(PS.NAV, Color(0, 0, 0, 0), 0, 0, 10.0)
	ns.content_margin_top = 14
	ns.border_color = Color("262b45")
	ns.border_width_right = 1
	nav_bg.add_theme_stylebox_override("panel", ns)
	nav_bg.custom_minimum_size.x = 232
	h.add_child(nav_bg)
	nav = UI.vbox(4)
	nav_bg.add_child(nav)

	var main_bg := PanelContainer.new()
	main_bg.add_theme_stylebox_override("panel", PS.box(PS.BG, Color(0, 0, 0, 0), 0))
	main_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(main_bg)
	host = UI.margin(18)
	host.add_theme_constant_override("margin_left", 22)
	host.add_theme_constant_override("margin_right", 22)
	main_bg.add_child(host)
	show_tab("featured")
	Tutorial.notify("parlor_opened")


## Opens a tab (optionally with one of its banners selected).
func show_tab(id: String, banner_id: String = "") -> void:
	if not _tab_enabled(id):
		return
	tab = id
	if banner_id != "":
		banner_choice[id] = banner_id
	_set_page(_make_page(id))
	_build_nav()
	Tutorial.notify("parlor_tab:" + id)


func _make_page(id: String) -> Control:
	var p: Control
	match id:
		"featured":
			p = FeaturedPage.new()
		"shop":  # taller than the window: it scrolls
			var shop := ShopPage.new()
			shop.set("win", self)
			shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var scroll := ScrollContainer.new()
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			scroll.add_child(shop)
			p = scroll
		"consumables":
			p = ConsumablesPage.new()
		"rates":
			p = RatesPage.new()
		_:
			p = SummonPage.new()
			p.pool = String(_tab(id).get("pool", "hero"))
	p.set("win", self)
	return p


func _set_page(p: Control) -> void:
	if page != null:
		page.queue_free()
	page = p
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.add_child(p)


## Rebuilds the current tab's page (after a summon changes amounts).
func refresh() -> void:
	show_tab(tab)


func _tab(id: String) -> Dictionary:
	for t in TABS:
		if t["id"] == id:
			return t
	return {}


func _tab_enabled(id: String) -> bool:
	var t := _tab(id)
	if t.is_empty():
		return false
	if id == "consumables" and not Meta.consumables_open():
		return false  # opens with the "Pick 100 level-up cards" challenge
	return not t.has("pool") or t["pool"] in GameData.banner_categories()


## The tab list: icon, name, and a badge ("Free" when a Starlight summon is ready, "Soon" for
## a category that's switched off).
func _build_nav() -> void:
	for c in nav.get_children():
		c.queue_free()
	nav_buttons.clear()
	for t in TABS:
		if t.get("divider", false):
			var line := ColorRect.new()
			line.color = Color("262b45")
			line.custom_minimum_size.y = 1
			var lm := MarginContainer.new()
			lm.add_theme_constant_override("margin_top", 6)
			lm.add_theme_constant_override("margin_bottom", 6)
			lm.add_child(line)
			nav.add_child(lm)
		var id: String = t["id"]
		if id == "consumables" and not Meta.consumables_open():
			continue  # hidden, not just greyed
		var on := id == tab
		var enabled := _tab_enabled(id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 42)
		b.focus_mode = Control.FOCUS_ALL
		b.disabled = not enabled
		b.add_theme_stylebox_override("normal", _tab_box(on, false))
		b.add_theme_stylebox_override("hover", _tab_box(on, true))
		b.add_theme_stylebox_override("pressed", _tab_box(true, true))
		b.add_theme_stylebox_override("disabled", _tab_box(false, false))
		b.add_theme_stylebox_override("focus", PS.box(Color(0, 0, 0, 0), Color(1, 1, 1, 0.6), 9, 1))
		b.pressed.connect(func():
			Sfx.play("click")
			show_tab(id))
		b.mouse_entered.connect(func():
			if enabled:
				Sfx.play("hover"))
		var row := UI.hbox(10)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8
		row.offset_right = -8
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		var icon := UI.label(t["glyph"], 14, Color.WHITE if on else (PS.ACCENT_SOFT if enabled else PS.FAINT), HORIZONTAL_ALIGNMENT_CENTER)
		icon.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.custom_minimum_size = Vector2(30, 30)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.add_theme_stylebox_override("normal", PS.box(PS.ACCENT if on else PS.CARD_HOVER, Color(0, 0, 0, 0), 8))
		row.add_child(icon)
		var caption := UI.label(t["name"], 14, Color.WHITE if on else (Color("c9cee3") if enabled else PS.FAINT))
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		caption.clip_text = true
		row.add_child(caption)
		var badge := _tab_badge(t, enabled)
		if badge != null:
			row.add_child(badge)
		nav.add_child(b)
		nav_buttons[id] = b
		Tutorial.tag(b, "parlor_tab:" + id)


func _tab_box(on: bool, hover: bool) -> StyleBoxFlat:
	var s := PS.box(PS.SELECTED if on else (PS.CARD_HOVER if hover else Color(0, 0, 0, 0)), Color(0, 0, 0, 0), 9)
	if on:
		s.border_color = PS.ACCENT_SOFT
		s.border_width_left = 3
	return s


func _tab_badge(t: Dictionary, enabled: bool) -> Control:
	if not enabled:
		return PS.tag(Loc.t("Soon"), PS.BORDER, PS.MUTED)
	if t.has("pool") and t["pool"] != "equipment" and Meta.can_open_starlight(t["pool"]):
		return PS.tag(Loc.t("Free"), PS.ACCENT_SOFT, Color("1a1033"))
	return null


# --- Summoning (shared by the Featured and summon pages) ---------------------------------

## A banner's detail block: tags, name, description, odds, guarantee, Starlight and the summon
## buttons. banner_id "starlight" = the category's free Starlight summon.
func banner_detail(banner_id: String, pool: String) -> VBoxContainer:
	var v := UI.vbox(8)
	if banner_id == "starlight":
		var s: Dictionary = GameData.STARLIGHT[pool]
		var tags := UI.hbox(6)
		tags.add_child(PS.tag(Loc.t("FREE SSR"), GameData.STARLIGHT_COLOR, Color("2a1d00")))
		tags.add_child(PS.tag(PS.pool_name(pool), Color("3b2f6e"), Color("e2dafc")))
		v.add_child(tags)
		v.add_child(UI.label(s["name"], 28, PS.TEXT))
		var d := UI.wrap_label(s["desc"], 14, Color("d6d0f0"))
		d.custom_minimum_size.x = 380
		v.add_child(d)
		v.add_child(PS.tag("SSR 100%", GameData.RARITY_COLORS[2].darkened(0.78), GameData.RARITY_COLORS[2], 12))
		if Meta.starlight_pool(pool).is_empty():
			v.add_child(UI.label(Loc.t("Every SSR is maxed: the meter keeps its charge for new ones."), 13, Color("ff8a8a")))
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(spacer)
		v.add_child(PS.starlight_bar(Meta.starlight_value(pool)))
		var open := PS.pull_button(Loc.t("Open Starlight Summon"), Loc.t("Free"), GameData.STARLIGHT_COLOR.darkened(0.2), 260)
		open.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		open.disabled = not Meta.can_open_starlight(pool)
		open.pressed.connect(func(): summon("starlight", 1, pool))
		v.add_child(open)
		return v
	var b: Dictionary = GameData.BANNERS[banner_id]
	var tier := int(b["tier"])
	var tags2 := UI.hbox(6)
	var tier_col: Color = GameData.BANNER_TIER_COLORS[tier]
	tags2.add_child(PS.tag(GameData.BANNER_TIER_NAMES[tier].to_upper(), tier_col.lightened(0.15), Color.WHITE))
	tags2.add_child(PS.tag(PS.pool_name(b["pool"]), Color("3b2f6e"), Color("e2dafc")))
	v.add_child(tags2)
	v.add_child(UI.label(b["name"], 28, PS.TEXT))
	var desc := UI.wrap_label(b["desc"], 14, Color("d6d0f0"))
	desc.custom_minimum_size.x = 380
	v.add_child(desc)
	v.add_child(PS.rate_chips(b["rates"]))
	v.add_child(UI.label(PS.guarantee_text(b), 13, UI.GOLD))
	if b["pool"] == "equipment":
		var inv := UI.label(Loc.t("%d / %d items") % [Meta.gear.size(), GameData.EQUIP_INVENTORY_CAP], 13, Color("ff8a8a") if Meta.inventory_full() else PS.MUTED)
		v.add_child(inv)
	var spacer2 := Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer2)
	if b["pool"] != "equipment":
		v.add_child(PS.starlight_bar(Meta.starlight_value(b["pool"])))
	var buttons := UI.hbox(10)
	v.add_child(buttons)
	var cur: String = b["currency"]
	var verb := PS.pull_verb(b["pool"])
	var p1 := PS.pull_button(Loc.t(verb + " x1"), GameData.currency_text(cur, b["cost"]), Color("3a6fd8"))
	p1.disabled = not Meta.can_pull(banner_id, 1)
	p1.pressed.connect(func(): summon(banner_id, 1))
	Tutorial.tag(p1, "pull:%s:1" % banner_id)
	buttons.add_child(p1)
	var p10 := PS.pull_button(Loc.t(verb + " x10"), GameData.currency_text(cur, int(b["cost"]) * 10), Color("b0852b"))
	p10.disabled = not Meta.can_pull(banner_id, 10)
	p10.pressed.connect(func(): summon(banner_id, 10))
	Tutorial.tag(p10, "pull:%s:10" % banner_id)
	buttons.add_child(p10)
	if b["pool"] == "equipment":
		Tutorial.tag(v, "parlor_banner_detail")  # the equipment tutorial points at it
	if b["pool"] == "equipment" and not Meta.equipment_summons_open():
		var lock := UI.wrap_label("Locked: Equipment Banners open once Daisy's equipment tutorial is done (or skipped).", 15, Color("ffb86b"))
		lock.custom_minimum_size.x = 420
		v.add_child(lock)
	elif Meta.pull_blocked(banner_id, 1) or Meta.pull_blocked(banner_id, 10):
		v.add_child(UI.label("Inventory full: salvage items in the Equipment app to make room.", 12, Color("ff8a8a")))
	elif p1.disabled:
		v.add_child(UI.label(Loc.t("Not enough %s") % GameData.CURRENCIES[cur]["plural"], 12, PS.MUTED))
	return v


## Summons on a banner (or opens the Starlight summon for `pool`) and shows the results.
func summon(banner_id: String, count: int, pool: String = "") -> void:
	var b_pool: String = pool if banner_id == "starlight" else String(GameData.BANNERS[banner_id]["pool"])
	var meter_before := Meta.starlight_value(b_pool) if b_pool != "equipment" else 0
	var res: Array
	if banner_id == "starlight":
		var one := Meta.open_starlight(b_pool)
		res = [] if one.is_empty() else [one]
	else:
		res = Meta.pull(banner_id, count)
	if res.is_empty():
		return
	Sfx.play("summon")
	_record(banner_id, b_pool, res)
	var r := ResultsPage.new()
	r.win = self
	r.results = res
	r.banner_id = banner_id
	r.pool = b_pool
	r.count = count
	r.meter_before = meter_before
	_set_page(r)
	_build_nav()
	Tutorial.notify("summon:%s:%d" % [banner_id, count])


func _record(banner_id: String, pool: String, res: Array) -> void:
	var t := Time.get_time_dict_from_system()
	var entry := {"time": "%02d:%02d" % [t["hour"], t["minute"]], "banner": banner_id, "pool": pool, "results": []}
	for r in res:
		entry["results"].append({"rarity": int(r["rarity"]), "name": result_name(r)})
	history.push_front(entry)
	if history.size() > HISTORY_MAX:
		history.resize(HISTORY_MAX)


## A summon result's display name (hero, toy or rolled item).
static func result_name(r: Dictionary) -> String:
	match String(r.get("kind", "")):
		"hero":
			return String(GameData.HEROES[r["id"]]["name"])
		"relic":
			return String(GameData.RELICS[r["id"]]["name"])
		"equipment":
			return GameData.equipment_name(r["item"])
	return "?"
