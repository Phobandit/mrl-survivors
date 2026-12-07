extends VBoxContainer
## Royal Parlor > Hero Summons / Equipment Summons / Mystery Boxes (toys): the category's banners as a row of cards
## (plus the Starlight summon for heroes and toys), and the selected banner's detail with
## its summon buttons. What each banner offers is listed on the right.

const PS = preload("res://scripts/ui/pc/parlor/parlor_style.gd")
const UI = preload("res://scripts/ui/ui.gd")
const TITLES := {"hero": "Hero Summons", "equipment": "Equipment Summons", "relic": "Mystery Boxes"}
const SUBTITLES := {"hero": "Summon heroes; copies rank them up", "equipment": "Summon gear with rolled stats, shared by every hero", "relic": "Open boxes of anime toys; every copy adds to its bonus"}

var win
var pool := "hero"


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	add_child(PS.header(Loc.t(TITLES[pool]), Loc.t(SUBTITLES[pool])))
	var selected: String = win.banner_choice.get(pool, GameData.BANNER_ORDER[pool][0])
	if selected == "starlight" and pool == "equipment":
		selected = GameData.BANNER_ORDER[pool][0]

	var cards := UI.hbox(10)
	add_child(cards)
	for id in GameData.BANNER_ORDER[pool]:
		cards.add_child(_card(id, selected))
	if pool != "equipment":
		cards.add_child(_card("starlight", selected))

	var detail := PanelContainer.new()
	detail.add_theme_stylebox_override("panel", PS.box(PS.FEATURE, PS.FEATURE_BORDER, 14, 1, 22.0))
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(detail)
	var row := UI.hbox(24)
	detail.add_child(row)
	var info = win.banner_detail(selected, pool)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	row.add_child(_pool_info(selected))


## A banner card in the row: tier color strip, name, cost. The selected one is outlined.
func _card(id: String, selected: String) -> Button:
	var on := id == selected
	var is_star := id == "starlight"
	var accent: Color = GameData.STARLIGHT_COLOR if is_star else GameData.BANNER_TIER_COLORS[int(GameData.BANNERS[id]["tier"])]
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 84)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal", PS.box(PS.SELECTED if on else PS.CARD, PS.ACCENT_SOFT if on else PS.BORDER, 12, 2 if on else 1))
	btn.add_theme_stylebox_override("hover", PS.box(PS.SELECTED if on else PS.CARD_HOVER, PS.ACCENT_SOFT, 12, 2 if on else 1))
	btn.add_theme_stylebox_override("pressed", PS.box(PS.SELECTED, PS.ACCENT_SOFT, 12, 2))
	btn.add_theme_stylebox_override("focus", PS.box(Color(0, 0, 0, 0), Color(1, 1, 1, 0.7), 12, 1))
	btn.pressed.connect(func():
		Sfx.play("click")
		win.show_tab(pool, id))
	btn.mouse_entered.connect(func(): Sfx.play("hover"))
	var v := UI.vbox(4)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_right = -12
	v.offset_top = 10
	v.offset_bottom = -10
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)
	var strip := ColorRect.new()
	strip.color = accent
	strip.custom_minimum_size = Vector2(36, 4)
	strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(strip)
	if is_star:
		var top := UI.hbox(6)
		v.add_child(top)
		var n := UI.label(Loc.t("Starlight"), 14, GameData.STARLIGHT_COLOR)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(n)
		if Meta.can_open_starlight(pool):
			top.add_child(PS.tag(Loc.t("Ready"), GameData.STARLIGHT_COLOR, Color("2a1d00")))
		v.add_child(UI.label("%d / %d" % [Meta.starlight_value(pool), GameData.STARLIGHT_MAX], 12, PS.MUTED))
		return btn
	var b: Dictionary = GameData.BANNERS[id]
	var name_label := UI.label(GameData.BANNER_TIER_NAMES[int(b["tier"])], 14, PS.TEXT)
	v.add_child(name_label)
	v.add_child(UI.currency_chip(b["currency"], Loc.t("%d · you have %d") % [b["cost"], Meta.currency(b["currency"])], 12))
	return btn


## Right column: what this banner can give.
func _pool_info(banner_id: String) -> VBoxContainer:
	var v := UI.vbox(6)
	v.custom_minimum_size.x = 250
	if pool == "equipment":
		v.add_child(UI.label("What you can get", 14, PS.TEXT))
		var slots: PackedStringArray = []
		for s in GameData.EQUIP_SLOTS:
			slots.append(GameData.EQUIP_SLOT_NAMES[s])
		v.add_child(_wrap(Loc.t("Slots: %s. Each item's slot is random; its affixes are rolled.") % ", ".join(slots)))
		v.add_child(_wrap("R: 2 affixes   SR: 3 affixes   SSR: 4 affixes, plus a unique effect on rings and necklaces"))
		v.add_child(_wrap("No Starlight meter: items don't max out. Salvage spares in the Equipment app."))
		return v
	var defs: Dictionary = GameData.HEROES if pool == "hero" else GameData.RELICS
	var owned: Dictionary = Meta.heroes if pool == "hero" else Meta.relics
	v.add_child(UI.label(Loc.t("SSR %s") % (Loc.t("heroes") if pool == "hero" else Loc.t("dolls")), 14, GameData.RARITY_COLORS[2]))
	for id in defs:
		if int(defs[id]["rarity"]) != 2 or bool(defs[id].get("disabled", false)):
			continue
		var copies := int(owned.get(id, 0))
		var state := Loc.t("new") if copies == 0 else ("%d/%d" % [copies, GameData.max_copies(pool)])
		var line := UI.hbox(6)
		var n := UI.label(defs[id]["name"], 13, PS.TEXT)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(n)
		line.add_child(UI.label(state, 12, UI.GOLD if copies == 0 else PS.MUTED))
		v.add_child(line)
	var f: Array = GameData.STARLIGHT_FILL
	v.add_child(_wrap(Loc.t("Maxed duplicates fill the Starlight meter:  R +%d  SR +%d  SSR +%d") % [f[0], f[1], f[2]]))
	return v


func _wrap(text: String) -> Label:
	var l := UI.wrap_label(text, 12, PS.MUTED)
	l.custom_minimum_size.x = 250
	return l
