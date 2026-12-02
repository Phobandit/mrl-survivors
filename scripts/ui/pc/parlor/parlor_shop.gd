extends VBoxContainer
## Royal Parlor > Shop: Daily Deals, Consumables and the crystal Exchange.
## Consumables (Reroll Token, Banish Seal, Echo Charm) are on sale: one at a time for crystals
## (GameData.CONSUMABLES "price", Meta.buy_consumable). Daily Deals and the Exchange are still a
## MOCK-UP: prices, limits and the daily reset aren't designed, so those offers show "Coming soon".
## Fill in DEALS / EXCHANGE ("cost" in crystals, "limit") and hook them up when that's decided.

const PS = preload("res://scripts/ui/pc/parlor/parlor_style.gd")
const UI = preload("res://scripts/ui/ui.gd")

# Daily Deals: what each offer gives ({currency: amount}); "cost" null = not priced yet.
const DEALS := [
	{"name": "Daily gift", "gives": {"crystals": 0}, "cost": null, "free": true},
	{"name": "Silver Sigil", "gives": {"silver_sigil": 1}, "cost": null},
	{"name": "Silver Ingot", "gives": {"silver_ingot": 1}, "cost": null},
	{"name": "Gold Sigil", "gives": {"gold_sigil": 1}, "cost": null},
]
# Exchange: crystals for banner currency, any time; "limit" = per week, null = not decided.
const EXCHANGE := [
	{"gives": "silver_sigil", "cost": null, "limit": null},
	{"gives": "silver_ingot", "cost": null, "limit": null},
	{"gives": "gold_sigil", "cost": null, "limit": null},
]

var win


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(PS.header(Loc.t("Daily Deals"), Loc.t("New offers every day (coming soon)")))
	var deals := GridContainer.new()
	var gift := Meta.free_armor_shown()  # only once Daisy's equipment tutorial brings the player here
	deals.columns = DEALS.size() + (1 if gift else 0)
	deals.add_theme_constant_override("h_separation", 12)
	add_child(deals)
	if gift:
		deals.add_child(_free_armor())
	for d in DEALS:
		deals.add_child(_deal(d))

	var cons_head := UI.vbox(0)
	add_child(cons_head)
	cons_head.add_child(UI.label("Consumables", 17, PS.TEXT))
	cons_head.add_child(UI.label("Used up in runs on level-up cards and chests", 13, PS.MUTED))
	var cons := HBoxContainer.new()
	cons.add_theme_constant_override("separation", 12)
	add_child(cons)
	for id in GameData.CONSUMABLE_ORDER:
		cons.add_child(_consumable(id))

	var ex_head := UI.vbox(0)
	add_child(ex_head)
	ex_head.add_child(UI.label("Exchange", 17, PS.TEXT))
	ex_head.add_child(UI.label("Trade crystals for banner currency, any time", 13, PS.MUTED))
	for x in EXCHANGE:
		add_child(_trade(x))


## The one real offer so far: a one-time free R body armor (Meta.claim_free_armor). It appears
## when the equipment tutorial walks the player here to claim it, and stays (as Claimed) after.
func _free_armor() -> PanelContainer:
	var green := Color("3fbf7f")
	var claimed := Meta.free_armor_claimed()
	var p := PS.panel(PS.CARD, green if not claimed else PS.BORDER, 12, 12.0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(8)
	p.add_child(v)
	var art := PanelContainer.new()
	art.add_theme_stylebox_override("panel", PS.box(PS.BG, Color(0, 0, 0, 0), 10))
	art.custom_minimum_size.y = 56
	v.add_child(art)
	var icon := preload("res://scripts/ui/equipment_icon.gd").new()
	icon.slot = "body"
	icon.rarity = 0
	icon.custom_minimum_size = Vector2(44, 44)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.add_child(icon)
	v.add_child(UI.label("Free Body Armor", 14, PS.TEXT))
	v.add_child(UI.label("One-time gift · R rarity", 12, PS.MUTED))
	var b := UI.button("Claim", 13, green)
	b.custom_minimum_size.y = 36
	if claimed:
		b.text = "Claimed"
		b.disabled = true
	elif Meta.inventory_full():
		b.text = "Inventory full"
		b.disabled = true
	b.pressed.connect(func():
		var it := Meta.claim_free_armor()
		if it.is_empty():
			return
		Sfx.play("chest")
		if win != null:
			win.refresh()
		Tutorial.notify("deal_claimed:free_armor"))
	Tutorial.tag(b, "deal:free_armor")
	v.add_child(b)
	return p


## A consumable for sale: its mark, name, what it does, how many you own and a Buy button.
func _consumable(id: String) -> PanelContainer:
	var c: Dictionary = GameData.CONSUMABLES[id]
	var col: Color = c["color"]
	var p := PS.panel(PS.CARD, col.darkened(0.35), 12, 10.0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.tooltip_text = "%s
%s" % [c["name"], c["desc"]]
	var h := UI.hbox(10)
	p.add_child(h)
	var mark := PanelContainer.new()
	mark.add_theme_stylebox_override("panel", PS.box(col.darkened(0.6), col, 22, 2))
	mark.custom_minimum_size = Vector2(44, 44)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.add_child(UI.label(String(c["short"]).left(1), 20, col.lightened(0.4), HORIZONTAL_ALIGNMENT_CENTER))
	h.add_child(mark)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UI.label(c["name"], 14, PS.TEXT))
	var d := UI.wrap_label(c["desc"], 11, PS.MUTED)
	d.custom_minimum_size.x = 150
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL  # pushes the price row to the card's bottom, so the rows line up
	v.add_child(d)
	var row := UI.hbox(8)
	v.add_child(row)
	var owned := UI.label(Loc.t("Owned %d") % Meta.consumable_count(id), 12, PS.FAINT)
	owned.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	owned.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(owned)
	row.add_child(UI.currency_chip("crystals", str(int(c["price"])), 13))
	var full := Meta.consumable_count(id) >= GameData.CONSUMABLE_MAX_STOCK
	var b := UI.button(Loc.t("Max owned") if full else Loc.t("Buy"), 13, PS.ACCENT)
	b.name = "Buy_" + id
	b.custom_minimum_size = Vector2(72, 32)
	b.disabled = not Meta.can_buy_consumable(id)
	if b.disabled and not full:
		b.tooltip_text = "Not enough crystals."
	b.pressed.connect(func():
		if Meta.buy_consumable(id):
			Sfx.play("pickup")
			if win != null:
				win.refresh())
	row.add_child(b)
	return p


func _deal(d: Dictionary) -> PanelContainer:
	var free := bool(d.get("free", false))
	var p := PS.panel(PS.CARD, Color("3fbf7f") if free else PS.BORDER, 12, 12.0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(8)
	p.add_child(v)
	var art := PanelContainer.new()
	art.add_theme_stylebox_override("panel", PS.box(PS.BG, Color(0, 0, 0, 0), 10))
	art.custom_minimum_size.y = 56
	v.add_child(art)
	var cur: String = d["gives"].keys()[0]
	var icon := preload("res://scripts/ui/currency_icon.gd").new()
	icon.currency = cur
	icon.custom_minimum_size = Vector2(34, 34)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.add_child(icon)
	v.add_child(UI.label(d["name"], 14, PS.TEXT))
	v.add_child(UI.label(Loc.t("Free · 1 per day") if free else Loc.t("Price not set yet"), 12, PS.MUTED))
	var buy := UI.button("Coming soon", 13, Color("3fbf7f") if free else PS.ACCENT)
	buy.custom_minimum_size.y = 36
	buy.disabled = true  # mock-up: nothing on sale yet
	v.add_child(buy)
	return p


func _trade(x: Dictionary) -> PanelContainer:
	var p := PS.panel(PS.CARD, PS.BORDER, 10, 5.0)
	var h := UI.hbox(14)
	p.add_child(h)
	var from := UI.currency_chip("crystals", Loc.t("? Crystals"), 14)
	from.custom_minimum_size.x = 170
	h.add_child(from)
	h.add_child(UI.label("->", 14, PS.FAINT))
	var to := UI.currency_chip(x["gives"], "1 " + String(GameData.CURRENCIES[x["gives"]]["name"]), 14)
	to.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(to)
	var limit := UI.label(Loc.t("Limit not set"), 12, PS.MUTED)
	limit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(limit)
	var b := UI.button("Coming soon", 13, PS.ACCENT)
	b.custom_minimum_size = Vector2(140, 34)
	b.disabled = true
	h.add_child(b)
	return p
