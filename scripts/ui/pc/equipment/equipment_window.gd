extends "res://scripts/ui/pc/pc_window.gd"
## Equipment (PC desktop app; feedback 2026-12-01): a Diablo 2 style paper doll of the six
## equipment slots around the active hero on the left, the owned items as a list in the middle,
## and the picked item's details on the right.
##   - Drag an item from the list onto its slot to wear it (only its own slot lights up and takes
##     it); drag a worn item off its slot back onto the list to take it off.
##   - Without dragging: click (or focus) an item to see it, then Equip / Unequip; double-click
##     an item to wear or take it off at once. Lock protects an item from Salvage; Salvage (for Scrap, a
##     placeholder currency) breaks an item down; Salvage all clears out every unlocked, unworn
##     item up to the rarity picked on its left (Up to R / SR / SSR, saved per user).
## Equipment is shared by every hero (Meta.equipped). This replaced the Haven Armory's Equipment tab.

const EquipIcon = preload("res://scripts/ui/equipment_icon.gd")
const Portrait = preload("res://scripts/ui/hero_portrait.gd")
const SIZE := Vector2(1180, 560)
const SOCKET := 70.0
const DOLL_W := 400.0
# Where each slot sits on the doll (top-left of its socket), Diablo 2 style around the hero.
const SOCKET_POS := {
	"helmet": Vector2(153, 4), "necklace": Vector2(282, 40), "body": Vector2(153, 150),
	"gloves": Vector2(24, 232), "ring": Vector2(282, 232), "boots": Vector2(153, 312),
}

var selected := ""          # str(uid) of the item being shown, or "slot:<slot>"
var hovered := ""           # previewed under the mouse (shown instead of selected)
var slot_filter := ""       # "" = every slot
var message := ""           # what the last action did
var dragging := {}          # the drag in progress (its data), so sockets can light up
var doll_box: Control
var list_box: VBoxContainer
var list_scroll: ScrollContainer
var filter_row: HBoxContainer
var count_label: Label
var detail: VBoxContainer
var bonus_label: Label
var sockets := {}           # slot -> Socket
var rows := {}              # str(uid) -> Row
var equip_button: Button
var lock_button: Button
var salvage_button: Button
var salvage_all_button: Button
var salvage_filter: OptionButton  # the highest rarity Salvage all takes (Meta.salvage_rarity)
var scrap_chip: HBoxContainer      # the Scrap salvaging has given (GameData.SALVAGE_CURRENCY)


func _init() -> void:
	title = "Equipment"
	content_margin = 0


func _build() -> void:
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	root.custom_minimum_size = SIZE
	content.add_child(root)

	# Left: the paper doll and the total bonuses
	var left := _pane(Color("120f1c"), DOLL_W)
	root.add_child(left)
	var lv := UI.vbox(6)
	left.add_child(lv)
	doll_box = Control.new()
	doll_box.custom_minimum_size = Vector2(DOLL_W - 24, 400)
	lv.add_child(doll_box)
	var bscroll := ScrollContainer.new()  # the bonuses can run long: they scroll in a fixed box
	bscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bscroll.custom_minimum_size = Vector2(DOLL_W - 24, 84)
	lv.add_child(bscroll)
	bonus_label = UI.wrap_label("", 12, Color("9fe8a0"))
	bonus_label.custom_minimum_size.x = DOLL_W - 40
	bscroll.add_child(bonus_label)
	var hint := UI.wrap_label("Drag an item onto its slot to wear it; drag it back to the list to take it off.", 11, UI.MUTED)
	hint.custom_minimum_size.x = DOLL_W - 28
	lv.add_child(hint)

	# Middle: filters and the item list (a drop target for worn items)
	var mid := _pane(Color("0d0c15"), 400.0)
	root.add_child(mid)
	var mv := UI.vbox(6)
	mid.add_child(mv)
	filter_row = UI.hbox(4)
	mv.add_child(filter_row)
	var crow := UI.hbox(6)
	mv.add_child(crow)
	count_label = UI.label("", 12, UI.MUTED)
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crow.add_child(count_label)
	scrap_chip = UI.hbox(4)
	crow.add_child(scrap_chip)
	# Salvage all, with the rarity it goes up to picked on its left
	var srow := UI.hbox(6)
	mv.add_child(srow)
	salvage_filter = OptionButton.new()
	for r in 3:
		salvage_filter.add_item(["Up to R", "Up to SR", "Up to SSR"][r], r)
	salvage_filter.add_theme_font_size_override("font_size", 11)
	salvage_filter.custom_minimum_size = Vector2(96, 26)
	salvage_filter.focus_mode = Control.FOCUS_NONE
	salvage_filter.tooltip_text = "Which rarities Salvage all takes: this one and every rarity below it. Locked and worn items are always kept."
	salvage_filter.select(Meta.salvage_rarity)
	salvage_filter.item_selected.connect(set_salvage_rarity)
	srow.add_child(salvage_filter)
	salvage_all_button = UI.button("", 11, Color("7a4a3a"))
	salvage_all_button.custom_minimum_size = Vector2(0, 26)
	salvage_all_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	salvage_all_button.focus_mode = Control.FOCUS_NONE
	salvage_all_button.pressed.connect(salvage_all)
	srow.add_child(salvage_all_button)
	var drop := ListDrop.new()
	drop.win = self
	drop.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drop.add_theme_stylebox_override("panel", UI.style(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0), 8, 0, 0.0))
	mv.add_child(drop)
	list_scroll = ScrollContainer.new()
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.custom_minimum_size = Vector2(372, 400)
	drop.add_child(list_scroll)
	list_box = UI.vbox(4)
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(list_box)

	# Right: details and actions
	var right := _pane(Color("100e18"), SIZE.x - DOLL_W - 400.0)
	root.add_child(right)
	var rv := UI.vbox(8)
	right.add_child(rv)
	var dscroll := ScrollContainer.new()
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dscroll.custom_minimum_size = Vector2(0, 420)
	rv.add_child(dscroll)
	detail = UI.vbox(6)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.add_child(detail)
	var buttons := UI.hbox(6)
	rv.add_child(buttons)
	equip_button = UI.button("Equip", 15, Color("3a9d5a"))
	lock_button = UI.button("Lock", 15, Color("6a6f88"))
	salvage_button = UI.button("Salvage", 15, Color("a05a40"))
	for b in [equip_button, lock_button, salvage_button]:
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(b)
	equip_button.pressed.connect(toggle_equip)
	lock_button.pressed.connect(toggle_lock)
	salvage_button.pressed.connect(salvage_selected)
	Tutorial.tag(equip_button, "equip_button")

	Tutorial.notify("equipment_opened")  # (Daisy's tutorial moves on to dragging the free armor)
	var first := _uids()
	selected = first[0] if not first.is_empty() else "slot:helmet"
	var gift := str(Meta.free_armor_uid())
	var guided := Tutorial.is_target("equip_free_armor") and gift in first
	if guided:
		selected = gift  # show the free armor the tutorial asks to drag
	refresh()
	_fit.call_deferred()
	if guided:
		(func(): list_scroll.ensure_control_visible(rows[gift])).call_deferred()


## Once laid out: shrink to the content (a first layout pass can over-size the window) and center.
func _fit() -> void:
	reset_size()
	_center()


func _pane(bg: Color, w: float) -> PanelContainer:
	var p := PanelContainer.new()
	var s := UI.style(bg, Color(1, 1, 1, 0.06), 0, 0, 12.0)
	s.border_width_right = 1
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size.x = w
	return p


# --- Data -----------------------------------------------------------------------------------------

## Items shown with the current filter: worn first, then by rarity, slot and newest.
func _uids() -> Array:
	var items: Array = Meta.gear.filter(func(it): return slot_filter == "" or it["slot"] == slot_filter)
	items.sort_custom(func(a, b):
		var ea := Meta.is_equipped(int(a["uid"]))
		var eb := Meta.is_equipped(int(b["uid"]))
		if ea != eb:
			return ea
		if int(a["rarity"]) != int(b["rarity"]):
			return int(a["rarity"]) > int(b["rarity"])
		var sa := GameData.EQUIP_SLOTS.find(a["slot"])
		var sb := GameData.EQUIP_SLOTS.find(b["slot"])
		return sa < sb if sa != sb else int(a["uid"]) > int(b["uid"]))
	return items.map(func(it): return str(it["uid"]))


func _item(id: String) -> Dictionary:
	if id == "" or id.begins_with("slot:"):
		return {}
	return Meta.find_item(int(id))


func shown_id() -> String:
	return hovered if hovered != "" else selected


# --- Actions --------------------------------------------------------------------------------------

## Wears item uid in its slot (whatever was there goes back to the list).
func equip(uid: int) -> bool:
	var it := Meta.find_item(uid)
	if it.is_empty() or Meta.is_equipped(uid):
		return false
	Meta.equip_item(uid)
	Sfx.play("sparkle")
	selected = str(uid)
	message = Loc.t("Now wearing %s.") % GameData.equipment_name(it)
	refresh()
	Tutorial.notify("item_equipped")
	return true


## Takes off whatever is worn in slot.
func unequip(slot: String) -> bool:
	var it := Meta.equipped_item(slot)
	if it.is_empty():
		return false
	Meta.unequip_slot(slot)
	Sfx.play("click")
	selected = str(it["uid"])
	message = Loc.t("Took off %s.") % GameData.equipment_name(it)
	refresh()
	return true


## The Equip / Unequip button, and double-clicking: wears the shown item or takes it off.
func toggle_equip() -> bool:
	var it := _item(selected)
	if it.is_empty():
		return false
	if Meta.is_equipped(int(it["uid"])):
		return unequip(it["slot"])
	return equip(int(it["uid"]))


func toggle_lock() -> bool:
	var it := _item(selected)
	if it.is_empty():
		return false
	Meta.set_item_locked(int(it["uid"]), not bool(it["locked"]))
	message = ""
	refresh()
	return true


## Salvages the selected item (never a locked or worn one). Returns the Scrap it gave.
func salvage_selected() -> int:
	var it := _item(selected)
	if it.is_empty():
		return 0
	var refund := Meta.salvage_item(int(it["uid"]))
	if refund > 0:
		Sfx.play("chest")
		message = Loc.t("Salvaged for %d Scrap.") % refund
		var ids := _uids()
		selected = ids[0] if not ids.is_empty() else "slot:helmet"
	refresh()
	return refund


## Salvages every unlocked, unworn item up to the filter's rarity. Returns [items, Scrap].
func salvage_all() -> Array:
	var res := Meta.salvage_all_unlocked(Meta.salvage_rarity)
	if res[0] > 0:
		Sfx.play("chest")
		message = Loc.t("Salvaged %d items for %d Scrap.") % res
		if _item(selected).is_empty() and not selected.begins_with("slot:"):
			var ids := _uids()
			selected = ids[0] if not ids.is_empty() else "slot:helmet"
	refresh()
	return res


## The Salvage all filter: salvage items of this rarity and below (0 R, 1 SR, 2 SSR). Saved.
func set_salvage_rarity(r: int) -> void:
	Meta.salvage_rarity = clampi(r, 0, 2)
	Meta.save_game()
	if salvage_filter.selected != Meta.salvage_rarity:
		salvage_filter.select(Meta.salvage_rarity)
	_fill_filters()


func select(id: String) -> void:
	selected = id
	hovered = ""
	message = ""
	_fill_detail()
	_style_rows()
	_style_sockets()


func set_filter(slot: String) -> void:
	slot_filter = slot
	refresh()


# --- Building -------------------------------------------------------------------------------------

## Rebuilds the doll, the list and the details (keeps the list's scroll position).
func refresh() -> void:
	var scroll := list_scroll.scroll_vertical
	_fill_doll()
	_fill_filters()
	_fill_list()
	_fill_detail()
	list_scroll.set_deferred("scroll_vertical", scroll)


func _fill_doll() -> void:
	for c in doll_box.get_children():
		c.queue_free()
	sockets.clear()
	# The active hero, faint, behind the slots
	var h: Dictionary = GameData.HEROES[Meta.selected_hero]
	var p := Portrait.new()
	p.color = h["color"]
	p.hero_id = Meta.selected_hero
	p.modulate = Color(1, 1, 1, 0.35)
	p.position = Vector2(DOLL_W / 2.0 - 12.0 - 100.0, 52)
	p.size = Vector2(200, 200)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doll_box.add_child(p)
	var name_label := UI.label(h["name"], 14, GameData.RARITY_COLORS[h["rarity"]], HORIZONTAL_ALIGNMENT_CENTER, 3)
	name_label.position = Vector2(0, 262)
	name_label.size = Vector2(DOLL_W - 24, 20)
	doll_box.add_child(name_label)
	for slot in GameData.EQUIP_SLOTS:
		var s := Socket.new()
		s.win = self
		s.slot = slot
		s.position = SOCKET_POS[slot]
		s.size = Vector2(SOCKET, SOCKET)
		s.custom_minimum_size = Vector2(SOCKET, SOCKET)
		doll_box.add_child(s)
		s.build()
		sockets[slot] = s
		var cap := UI.label(GameData.EQUIP_SLOT_NAMES[slot], 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		cap.position = SOCKET_POS[slot] + Vector2(-20, SOCKET + 1)
		cap.size = Vector2(SOCKET + 40, 16)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		doll_box.add_child(cap)
	var bonus := GameData.describe_mods(Meta.get_equipment_mods())
	bonus_label.text = Loc.t("Equipment bonuses:  %s") % (bonus if bonus != "" else Loc.t("none"))
	_style_sockets()


func _fill_filters() -> void:
	for c in filter_row.get_children():
		c.queue_free()
	for sl in [""] + GameData.EQUIP_SLOTS:
		var on: bool = sl == slot_filter
		var b := UI.button("All" if sl == "" else GameData.EQUIP_SLOT_NAMES[sl], 11, ACCENT)
		b.custom_minimum_size = Vector2(0, 26)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", UI.style(ACCENT.darkened(0.25) if on else ACCENT.darkened(0.75), Color.WHITE if on else ACCENT.darkened(0.3), 6, 1))
		b.pressed.connect(func(): set_filter(sl))
		filter_row.add_child(b)
	count_label.text = Loc.t("%d / %d items") % [Meta.gear.size(), GameData.EQUIP_INVENTORY_CAP]
	count_label.add_theme_color_override("font_color", Color("ff8a8a") if Meta.inventory_full() else UI.MUTED)
	for c in scrap_chip.get_children():
		c.queue_free()
	var chip := UI.currency_chip(GameData.SALVAGE_CURRENCY, str(Meta.currency(GameData.SALVAGE_CURRENCY)), 12)
	chip.tooltip_text = Loc.t("Scrap: what salvaging gives. What it buys comes later.")
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	scrap_chip.add_child(chip)
	var rs: Array = Meta.salvage_all_targets(Meta.salvage_rarity)
	var gain := 0
	for i in rs:
		gain += int(GameData.EQUIP_SALVAGE[int(i["rarity"])])
	salvage_all_button.text = Loc.t("Salvage all unlocked  (%d items, +%d Scrap)") % [rs.size(), gain]
	salvage_all_button.disabled = rs.is_empty()


func _fill_list() -> void:
	for c in list_box.get_children():
		c.queue_free()
	rows.clear()
	var ids := _uids()
	if ids.is_empty():
		list_box.add_child(UI.wrap_label("No equipment yet. Summon some on the Equipment Banners in The Royal Parlor." if Meta.gear.is_empty() else "Nothing for this slot.", 14, UI.MUTED))
	for id in ids:
		var r := Row.new()
		r.win = self
		r.uid = int(id)
		list_box.add_child(r)
		r.build()
		rows[id] = r
	_style_rows()


func _style_rows() -> void:
	for id in rows:
		rows[id].restyle(id == selected)


func _style_sockets() -> void:
	for slot in sockets:
		sockets[slot].restyle()


func _fill_detail() -> void:
	for c in detail.get_children():
		c.queue_free()
	var id := shown_id()
	var it := _item(id)
	if it.is_empty():
		var slot: String = id.trim_prefix("slot:") if id.begins_with("slot:") else "helmet"
		var n := Meta.gear.filter(func(i): return i["slot"] == slot).size()
		detail.add_child(UI.label(Loc.t("Empty %s slot") % GameData.EQUIP_SLOT_NAMES[slot].to_lower(), 20, UI.GOLD))
		detail.add_child(UI.wrap_label(Loc.t("You own %d %s item%s. Drag one onto the slot to wear it.") % [n, GameData.EQUIP_SLOT_NAMES[slot].to_lower(), Loc.s(n)], 14, UI.MUTED))
	else:
		_item_detail(it)
	if message != "":
		detail.add_child(UI.wrap_label(message, 13, Color("ff8ee6")))
	_update_buttons()


func _item_detail(it: Dictionary) -> void:
	var rarity := int(it["rarity"])
	var col: Color = GameData.RARITY_COLORS[rarity]
	var uid := int(it["uid"])
	var head := UI.hbox(10)
	detail.add_child(head)
	var icon := EquipIcon.new()
	icon.show_item(it)
	icon.custom_minimum_size = Vector2(64, 64)
	head.add_child(icon)
	var names := UI.vbox(2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	var nm := UI.wrap_label(GameData.equipment_name(it), 18, col)
	nm.custom_minimum_size.x = 250
	names.add_child(nm)
	names.add_child(UI.label("%s %s" % [GameData.RARITY_NAMES[rarity], GameData.EQUIP_SLOT_NAMES[it["slot"]].to_lower()], 13, UI.MUTED))
	var state: PackedStringArray = ["Worn (applies to every hero)" if Meta.is_equipped(uid) else "In the inventory"]
	if bool(it["locked"]):
		state.append("Locked")
	names.add_child(UI.label("   -   ".join(state), 12, UI.GOLD))
	detail.add_child(HSeparator.new())
	detail.add_child(UI.label("Affixes", 15, UI.GOLD))
	for aid in GameData.affixes_by_strength(it):
		detail.add_child(UI.wrap_label(GameData.describe_affix(aid, float(it["affixes"][aid])), 13, Color.WHITE))
	if it["slot"] == "ring":
		detail.add_child(UI.wrap_label("Ring stats only affect weapons that fire projectiles (pistol, shotgun, SMG, rifle).", 11, UI.MUTED))
	if String(it["unique"]) != "":
		var u: Dictionary = GameData.EQUIPMENT_UNIQUES[it["unique"]]
		detail.add_child(UI.label(Loc.t("Unique:  %s") % u["name"], 14, Color("ffe08a")))
		detail.add_child(UI.wrap_label(u["desc"], 12, Color(0.9, 0.88, 0.75)))
	# Against what is worn in that slot
	detail.add_child(HSeparator.new())
	var worn := Meta.equipped_item(it["slot"])
	if not worn.is_empty() and int(worn["uid"]) == uid:
		detail.add_child(UI.wrap_label(Loc.t("This is the %s you are wearing.") % GameData.EQUIP_SLOT_NAMES[it["slot"]].to_lower(), 12, UI.MUTED))
		return
	var other := GameData.equipment_mods(worn) if not worn.is_empty() else {}
	var mine := GameData.equipment_mods(it)
	detail.add_child(UI.wrap_label(Loc.t("Compared with %s") % (GameData.equipment_name(worn) if not worn.is_empty() else Loc.t("an empty slot")), 13, Color(0.85, 0.87, 0.95)))
	var keys: Array = mine.keys()
	for k in other:
		if not k in keys:
			keys.append(k)
	var any := false
	for k in keys:
		var d := float(mine.get(k, 0.0)) - float(other.get(k, 0.0))
		if is_zero_approx(d):
			continue
		any = true
		var label: String = GameData.describe_mods({k: d})
		var info: Array = GameData.MOD_LABELS.get(k, [k, false])
		if info.size() > 2 and info[2]:
			label = (Loc.t("Gain: ") if d > 0.0 else Loc.t("Lose: ")) + str(info[0])
		var good := d > 0.0 if k != "dodge_cd_pct" else d < 0.0
		detail.add_child(UI.label(label, 13, Color("7ee08a") if good else Color("ff7a7a")))
	if not any:
		detail.add_child(UI.label("No difference.", 12, UI.MUTED))


func _update_buttons() -> void:
	var it := _item(selected)
	var have := not it.is_empty()
	var uid := int(it["uid"]) if have else 0
	equip_button.disabled = not have
	equip_button.text = "Unequip" if have and Meta.is_equipped(uid) else "Equip"
	lock_button.disabled = not have
	lock_button.text = "Unlock" if have and bool(it["locked"]) else "Lock"
	salvage_button.disabled = not have or not Meta.can_salvage(uid)
	salvage_button.text = Loc.t("Salvage  +%d Scrap") % GameData.EQUIP_SALVAGE[int(it["rarity"])] if have and Meta.can_salvage(uid) else "Salvage"


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		var d = get_viewport().gui_get_drag_data()
		dragging = d if d is Dictionary and d.has("equip_uid") else {}
		if sockets.size() > 0:
			_style_sockets()
	elif what == NOTIFICATION_DRAG_END:
		dragging = {}
		if sockets.size() > 0:
			_style_sockets()


## The item a drag carries, as a preview under the pointer.
func drag_preview(it: Dictionary) -> Control:
	var icon := EquipIcon.new()
	icon.show_item(it)
	icon.size = Vector2(56, 56)
	icon.position = Vector2(-28, -28)
	var holder := Control.new()
	holder.add_child(icon)
	return holder


# --- One slot on the doll: shows what is worn, takes drops of items for this slot ----------------

class Socket extends Button:
	const UI = preload("res://scripts/ui/ui.gd")
	var win
	var slot := ""
	var item_icon

	func build() -> void:
		text = ""
		focus_mode = Control.FOCUS_ALL
		item_icon = win.EquipIcon.new()
		item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		item_icon.offset_left = 8
		item_icon.offset_top = 8
		item_icon.offset_right = -8
		item_icon.offset_bottom = -8
		add_child(item_icon)
		item_icon.show_item(Meta.equipped_item(slot), slot)
		var worn := Meta.equipped_item(slot)
		tooltip_text = GameData.equipment_name(worn) if not worn.is_empty() else Loc.t("Empty %s") % GameData.EQUIP_SLOT_NAMES[slot].to_lower()
		pressed.connect(func(): win.select(str(worn["uid"]) if not worn.is_empty() else "slot:" + slot))
		mouse_entered.connect(func():
			win.hovered = str(worn["uid"]) if not worn.is_empty() else "slot:" + slot
			win._fill_detail())
		mouse_exited.connect(func():
			win.hovered = ""
			win._fill_detail())
		gui_input.connect(func(e):
			if e is InputEventMouseButton and e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
				win.unequip(slot))
		Tutorial.tag(self, "equip_slot:" + slot)

	## Lights up while an item for this slot is being dragged; rarity frame otherwise.
	func restyle() -> void:
		var worn := Meta.equipped_item(slot)
		var col: Color = GameData.RARITY_COLORS[int(worn["rarity"])] if not worn.is_empty() else Color(0.35, 0.38, 0.5)
		var id: String = str(worn["uid"]) if not worn.is_empty() else "slot:" + slot
		var target: bool = not win.dragging.is_empty() and String(win.dragging.get("slot", "")) == slot and not win.dragging.has("from_slot")
		var border := Color("7ee08a") if target else (Color.WHITE if id == win.selected else col.darkened(0.1))
		var bg := col.darkened(0.82)
		if target:
			bg = Color("7ee08a").darkened(0.7)
		elif not win.dragging.is_empty():
			bg = bg.darkened(0.4)  # the slots it can't go in dim
		add_theme_stylebox_override("normal", UI.style(bg, border, 12, 3 if target or id == win.selected else 2, 4.0))
		add_theme_stylebox_override("hover", UI.style(bg.lightened(0.08), col.lightened(0.3), 12, 2, 4.0))
		add_theme_stylebox_override("pressed", UI.style(bg, Color.WHITE, 12, 3, 4.0))
		add_theme_stylebox_override("focus", UI.style(Color(0, 0, 0, 0), Color.WHITE, 12, 2, 4.0))

	func _get_drag_data(_at: Vector2):
		var worn := Meta.equipped_item(slot)
		if worn.is_empty():
			return null
		set_drag_preview(win.drag_preview(worn))
		return {"equip_uid": int(worn["uid"]), "slot": slot, "from_slot": slot}

	func _can_drop_data(_at: Vector2, data) -> bool:
		return data is Dictionary and data.has("equip_uid") and not data.has("from_slot") and String(data.get("slot", "")) == slot

	func _drop_data(_at: Vector2, data) -> void:
		win.equip(int(data["equip_uid"]))


# --- One item in the list: click to see it, drag it onto its slot, double-click to wear it ------

class Row extends Button:
	const UI = preload("res://scripts/ui/ui.gd")
	var win
	var uid := 0

	func build() -> void:
		var it: Dictionary = Meta.find_item(uid)
		text = ""
		custom_minimum_size = Vector2(360, 48)
		focus_mode = Control.FOCUS_ALL
		var row := UI.hbox(8)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 6
		row.offset_right = -6
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		var ic = win.EquipIcon.new()
		ic.show_item(it)
		ic.custom_minimum_size = Vector2(40, 40)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
		var v := UI.vbox(0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(v)
		var rarity := int(it["rarity"])
		var nm := UI.label(GameData.equipment_name(it), 14, GameData.RARITY_COLORS[rarity].lightened(0.2))
		nm.clip_text = true
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nm)
		var tags: PackedStringArray = ["%s %s" % [GameData.RARITY_NAMES[rarity], GameData.EQUIP_SLOT_NAMES[it["slot"]]]]
		if Meta.is_equipped(uid):
			tags.append(Loc.t("Worn"))
		if bool(it["locked"]):
			tags.append(Loc.t("Locked"))
		var sub := UI.label("   ".join(tags), 11, UI.MUTED)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sub)
		pressed.connect(func(): win.select(str(uid)))
		focus_entered.connect(func(): win.select(str(uid)))
		mouse_entered.connect(func():
			win.hovered = str(uid)
			win._fill_detail())
		mouse_exited.connect(func():
			win.hovered = ""
			win._fill_detail())
		gui_input.connect(func(e):
			if e is InputEventMouseButton and e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
				win.select(str(uid))
				win.toggle_equip())
		# (the free armor from Daily Deals is what Daisy's tutorial asks to drag)
		Tutorial.tag(self, "equip_free_armor" if uid == Meta.free_armor_uid() else "equip_item:%d" % uid)

	func restyle(on: bool) -> void:
		var it: Dictionary = Meta.find_item(uid)
		if it.is_empty():
			return
		var col: Color = GameData.RARITY_COLORS[int(it["rarity"])]
		var worn := Meta.is_equipped(uid)
		var bg := col.darkened(0.78) if worn else Color(0.09, 0.09, 0.14)
		add_theme_stylebox_override("normal", UI.style(bg, Color.WHITE if on else (col.darkened(0.2) if worn else Color(1, 1, 1, 0.08)), 8, 2 if on else 1, 4.0))
		add_theme_stylebox_override("hover", UI.style(bg.lightened(0.06), col.lightened(0.2), 8, 1, 4.0))
		add_theme_stylebox_override("pressed", UI.style(bg, Color.WHITE, 8, 2, 4.0))
		add_theme_stylebox_override("focus", UI.style(Color(0, 0, 0, 0), Color(1, 1, 1, 0.7), 8, 1, 4.0))

	func _get_drag_data(_at: Vector2):
		var it: Dictionary = Meta.find_item(uid)
		if it.is_empty() or Meta.is_equipped(uid):
			return null  # a worn item is taken off by dragging it from its slot
		set_drag_preview(win.drag_preview(it))
		return {"equip_uid": uid, "slot": it["slot"]}


# --- The list as a drop target: a worn item dragged here comes off -------------------------------

class ListDrop extends PanelContainer:
	var win

	func _can_drop_data(_at: Vector2, data) -> bool:
		return data is Dictionary and data.has("from_slot")

	func _drop_data(_at: Vector2, data) -> void:
		win.unequip(String(data["from_slot"]))
