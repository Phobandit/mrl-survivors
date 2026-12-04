extends VBoxContainer
## Royal Parlor > Consumables: Reroll Token, Banish Seal and Echo Charm, bought from a popup (amount, then Buy) for
## crystals (GameData.CONSUMABLES "price", Meta.buy_consumable). They were part of the Shop tab
## until feedback item 53 gave them a tab of their own; the Shop keeps Daily Deals and the Exchange.

const PS = preload("res://scripts/ui/pc/parlor/parlor_style.gd")
const UI = preload("res://scripts/ui/ui.gd")

var win


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(PS.header(Loc.t("Consumables"), Loc.t("Used up in runs on level-up cards and chests")))
	var cons := HBoxContainer.new()
	cons.add_theme_constant_override("separation", 12)
	add_child(cons)
	for id in GameData.CONSUMABLE_ORDER:
		cons.add_child(_consumable(id))


## A consumable for sale: its mark, name, what it does, how many you own and a Buy button (which
## opens the buy popup).
func _consumable(id: String) -> PanelContainer:
	var c: Dictionary = GameData.CONSUMABLES[id]
	var col: Color = c["color"]
	var p := PS.panel(PS.CARD, col.darkened(0.35), 12, 10.0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.tooltip_text = "%s\n%s" % [c["name"], c["desc"]]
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
	b.pressed.connect(func(): _open_buy(id))  # the purchase is made from the popup
	row.add_child(b)
	return p


# --- The buy popup ----------------------------------------------------------------------------

var popup: CanvasLayer = null


## A popup over the screen for one consumable: - / + and -10 / +10 buttons and a typed amount
## (kept between 1 and what the crystals pay for, up to the stock cap), the total price, and the
## Buy button that makes the purchase.
func _open_buy(id: String) -> void:
	_close_popup()
	var c: Dictionary = GameData.CONSUMABLES[id]
	var col: Color = c["color"]
	var price := int(c["price"])
	var most: int = Meta.max_buyable_consumable(id)
	if most < 1:
		return
	var qty := [1]

	popup = CanvasLayer.new()
	popup.name = "BuyPopup"
	popup.layer = 60
	add_child(popup)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup.add_child(shade)  # (stops clicks on what is behind it)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup.add_child(center)
	var panel := PS.panel(PS.CARD, col.darkened(0.2), 14, 18.0)
	center.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)
	v.add_child(UI.label(Loc.t("Buy %s") % c["name"], 20, PS.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var d := UI.wrap_label(c["desc"], 12, PS.MUTED)
	d.custom_minimum_size.x = 340
	v.add_child(d)
	var owned_l := UI.label("", 13, PS.FAINT, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(owned_l)

	var amount_row := UI.hbox(6)
	amount_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(amount_row)
	var buttons := {}
	for spec in [["Minus10", "-10", -10], ["Minus", "-", -1]]:
		var sb := UI.button(spec[1], 14, PS.ACCENT.darkened(0.2))
		sb.name = spec[0]
		sb.custom_minimum_size = Vector2(46, 36)
		amount_row.add_child(sb)
		buttons[spec[0]] = [sb, spec[2]]
	var edit := LineEdit.new()
	edit.name = "Amount"
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.custom_minimum_size = Vector2(64, 36)
	edit.max_length = 2
	edit.text = "1"
	amount_row.add_child(edit)
	for spec in [["Plus", "+", 1], ["Plus10", "+10", 10]]:
		var sb := UI.button(spec[1], 14, PS.ACCENT.darkened(0.2))
		sb.name = spec[0]
		sb.custom_minimum_size = Vector2(46, 36)
		amount_row.add_child(sb)
		buttons[spec[0]] = [sb, spec[2]]

	var total_row := UI.hbox(8)
	total_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(total_row)
	total_row.add_child(UI.label(Loc.t("Total"), 14, PS.MUTED))
	var total_box := UI.hbox(0)
	total_row.add_child(total_box)

	var action_row := UI.hbox(10)
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(action_row)
	var cancel := UI.button(Loc.t("Cancel"), 14, Color("555c78"))
	cancel.name = "Cancel"
	cancel.custom_minimum_size = Vector2(110, 38)
	cancel.pressed.connect(_close_popup)
	action_row.add_child(cancel)
	var confirm := UI.button(Loc.t("Buy"), 15, PS.ACCENT)
	confirm.name = "Confirm"
	confirm.custom_minimum_size = Vector2(130, 38)
	action_row.add_child(confirm)

	var apply := func(n: int, set_text: bool):
		qty[0] = clampi(n, 1, most)
		if set_text:
			edit.text = str(qty[0])
			edit.caret_column = edit.text.length()
		for k in buttons:
			var delta: int = buttons[k][1]
			buttons[k][0].disabled = (delta < 0 and qty[0] <= 1) or (delta > 0 and qty[0] >= most)
		owned_l.text = Loc.t("Owned %d  ->  %d") % [Meta.consumable_count(id), Meta.consumable_count(id) + qty[0]]
		for ch in total_box.get_children():
			ch.queue_free()
		total_box.add_child(UI.currency_chip("crystals", str(price * qty[0]), 15))
	apply.call(1, false)
	for k in buttons:
		var delta: int = buttons[k][1]
		buttons[k][0].pressed.connect(func(): apply.call(qty[0] + delta, true))
	edit.text_changed.connect(func(t: String):
		var digits := ""  # numbers only
		for ch in t:
			if ch >= "0" and ch <= "9":
				digits += ch
		if digits != t:
			edit.text = digits
			edit.caret_column = digits.length()
		if digits != "":  # an empty box is left alone while typing; it snaps back on leaving
			apply.call(int(digits), int(digits) != qty[0] or str(qty[0]) != digits))
	edit.focus_exited.connect(func(): apply.call(qty[0], true))
	edit.text_submitted.connect(func(_t): apply.call(qty[0], true))
	confirm.pressed.connect(func():
		if Meta.buy_consumable(id, qty[0]):
			Sfx.play("pickup")
			_close_popup()
			if win != null:
				win.refresh())
	confirm.call_deferred("grab_focus")


func _close_popup() -> void:
	if popup != null:
		popup.queue_free()
		popup = null


func _unhandled_key_input(event: InputEvent) -> void:
	if popup != null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_popup()
