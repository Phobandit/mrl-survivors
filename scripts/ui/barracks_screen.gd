extends "res://scripts/ui/collection_base.gd"
## Barracks (a Haven building): every hero. The roster shows owned heroes first, then locked
## ones as silhouettes. A hero's details: effective stats, starting weapon, perk, relic totals
## and lifetime records. Clicking an owned hero, or "Choose", makes them the hero you take
## into runs (saved right away); the active hero wears a gold border.
##
## The Equipment tab (also opened with the Equipment button under a hero's details) shows
## the viewed hero's seven slots: helmet, necklace, body armor, gloves, boots and two rings.
## No items exist yet (relics are meant to become equipment), so every slot is empty.

const Portrait = preload("res://scripts/ui/hero_portrait.gd")
const SlotIcon = preload("res://scripts/ui/equip_slot_icon.gd")

var viewing_hero := ""
var viewing_slot := "helmet"
var choose_button: Button
var equip_button: Button


func _init() -> void:
	title = "BARRACKS"
	accent = GameData.BASE_BUILDINGS["barracks"]["color"]
	viewing_hero = Meta.selected_hero


func _tabs() -> Array:
	return ["heroes", "equipment"]


func _fill_grid(t: String) -> void:
	if t == "equipment":
		for slot in GameData.EQUIP_SLOTS:
			grid.add_child(_slot_card(slot))
		return
	for id in roster():
		grid.add_child(_hero_card(id))


func _viewing() -> String:
	return viewing_slot if tab == "equipment" else viewing_hero


func _set_viewing(id: String) -> void:
	if tab == "equipment":
		viewing_slot = id
	else:
		viewing_hero = id


func _fill_detail() -> void:
	if tab == "equipment":
		_equipment_detail(viewing_hero)
	else:
		_hero_detail(viewing_hero)


func _build_footer(box: VBoxContainer) -> void:
	var row := UI.hbox(10)
	box.add_child(row)
	choose_button = UI.button("", 22, Color("3a6fd8"))
	choose_button.custom_minimum_size = Vector2(0, 52)
	choose_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choose_button.pressed.connect(func(): choose(viewing_hero))
	row.add_child(choose_button)
	equip_button = UI.button("", 20, accent)
	equip_button.custom_minimum_size = Vector2(230, 52)
	equip_button.pressed.connect(func(): _set_tab("heroes" if tab == "equipment" else "equipment"))
	row.add_child(equip_button)


func _after_show() -> void:
	_update_active()


func _style_cards() -> void:
	if tab == "equipment":
		var owned := Meta.heroes.has(viewing_hero)
		for slot in cards:
			_style_rarity_card(cards[slot], accent, slot == viewing_slot, owned)
		return
	for id in cards:
		_style_rarity_card(cards[id], GameData.RARITY_COLORS[GameData.HEROES[id]["rarity"]], id == viewing_hero, Meta.heroes.has(id), id == Meta.selected_hero)


## Hero ids in roster order: owned first, then by rarity (highest first).
func roster() -> Array:
	var ids := GameData.HEROES.keys()
	ids.sort_custom(func(a, b):
		var oa := Meta.heroes.has(a)
		var ob := Meta.heroes.has(b)
		if oa != ob:
			return oa
		return GameData.HEROES[a]["rarity"] > GameData.HEROES[b]["rarity"])
	return ids


func _hero_card(id: String) -> Button:
	var h: Dictionary = GameData.HEROES[id]
	var rarity: int = h["rarity"]
	var owned := Meta.heroes.has(id)
	var col: Color = GameData.RARITY_COLORS[rarity]
	var b := _card_button(id, 152)
	b.tooltip_text = "" if owned else "Summon to unlock"
	var v := _card_box(b)
	var p := Portrait.new()
	p.color = h["color"]
	p.hero_id = id
	p.locked = not owned
	p.custom_minimum_size = Vector2(0, 76)
	v.add_child(p)
	v.add_child(UI.label(h["name"], 17, Color.WHITE if owned else Color(0.55, 0.55, 0.62), HORIZONTAL_ALIGNMENT_CENTER))
	var sub := "Rank %d" % (int(Meta.heroes[id]) - 1) if owned else "Locked"
	v.add_child(UI.label("%s  -  %s" % [GameData.RARITY_NAMES[rarity], sub], 13, col if owned else col.darkened(0.5), HORIZONTAL_ALIGNMENT_CENTER))
	if owned:
		b.pressed.connect(func(): choose(id))  # clicking an owned hero picks them
	return b


## Makes an owned hero the active one (saved right away).
func choose(id: String) -> void:
	if not Meta.heroes.has(id) or Meta.selected_hero == id:
		return
	Meta.select_hero(id)
	Sfx.play("sparkle")
	_show_detail()


func _update_active() -> void:
	subtitle_label.text = "Active hero:  %s" % GameData.HEROES[Meta.selected_hero]["name"]
	var name_v: String = GameData.HEROES[viewing_hero]["name"]
	if not Meta.heroes.has(viewing_hero):
		choose_button.text = "Locked  -  summon to unlock"
		choose_button.disabled = true
	elif viewing_hero == Meta.selected_hero:
		choose_button.text = "%s is your active hero" % name_v
		choose_button.disabled = true
	else:
		choose_button.text = "Choose %s" % name_v
		choose_button.disabled = false
	equip_button.text = "< Hero details" if tab == "equipment" else "Equipment"


func _tab_text(t: String) -> String:
	return "Equipment" if t == "equipment" else "Heroes"


func _slot_card(slot: String) -> Button:
	var item := Meta.equipped(viewing_hero, slot)
	var b := _card_button(slot, 152)
	var v := _card_box(b)
	var icon := SlotIcon.new()
	icon.slot = slot
	icon.item_id = item
	icon.locked = not Meta.heroes.has(viewing_hero)
	icon.custom_minimum_size = Vector2(0, 76)
	v.add_child(icon)
	v.add_child(UI.label(GameData.EQUIP_SLOT_INFO[slot]["name"], 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	var sub: String = GameData.EQUIPMENT[item]["name"] if item != "" else "Empty"
	v.add_child(UI.label(sub, 13, UI.GOLD if item != "" else UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	return b


## One picker row: the item's icon, name, level and bonus, and an Equip button.
func _pick_row(hero_id: String, item_id: String, here: bool) -> Control:
	var def: Dictionary = GameData.EQUIPMENT[item_id]
	var lv := Meta.item_level(item_id)
	var row := UI.hbox(10)
	var icon := SlotIcon.new()
	icon.item_id = item_id
	icon.custom_minimum_size = Vector2(44, 44)
	row.add_child(icon)
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(UI.label("%s   Lv %d" % [def["name"], lv], 15, GameData.RARITY_COLORS[def["rarity"]].lightened(0.2)))
	var note := GameData.describe_mods(GameData.item_mods(item_id, lv))
	var holder := Meta.item_holder(item_id)
	if holder.size() == 2 and not here:
		note += "   (worn by %s)" % GameData.HEROES[holder[0]]["name"]
	v.add_child(UI.wrap_label(note, 13, Color(0.8, 0.83, 0.92)))
	var b := UI.button("Equipped" if here else "Equip", 15, accent)
	b.custom_minimum_size = Vector2(104, 36)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = here
	b.pressed.connect(func(): equip(item_id))
	row.add_child(b)
	return row


## Puts an item in the viewed slot of the viewed hero (moving it off another hero if needed).
func equip(item_id: String) -> bool:
	if tab != "equipment" or not Meta.equip(viewing_hero, viewing_slot, item_id):
		return false
	Sfx.play("sparkle")
	_refresh_slots()
	return true


func unequip(slot: String) -> void:
	Meta.unequip(viewing_hero, slot)
	_refresh_slots()


## Rebuilds the slot cards (their item lines) and the detail, keeping the viewed slot.
func _refresh_slots() -> void:
	for c in grid.get_children():
		c.queue_free()
	cards.clear()
	_fill_grid(tab)
	_show_detail()
	if cards.has(viewing_slot):
		cards[viewing_slot].call_deferred("grab_focus")


func _filled_slots(id: String) -> int:
	var n := 0
	for slot in GameData.EQUIP_SLOTS:
		if Meta.equipped(id, slot) != "":
			n += 1
	return n


func _equipment_detail(id: String) -> void:
	var h: Dictionary = GameData.HEROES[id]
	var col: Color = GameData.RARITY_COLORS[h["rarity"]]
	var owned := Meta.heroes.has(id)
	var head := UI.hbox(16)
	detail.add_child(head)
	var p := Portrait.new()
	p.color = h["color"]
	p.hero_id = id
	p.locked = not owned
	p.custom_minimum_size = Vector2(84, 84)
	head.add_child(p)
	var names := UI.vbox(2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(names)
	names.add_child(UI.label("%s's equipment" % h["name"], 30, col, HORIZONTAL_ALIGNMENT_LEFT, 4))
	var filled := _filled_slots(id)
	names.add_child(UI.label("%d / %d slots filled" % [filled, GameData.EQUIP_SLOTS.size()], 16, UI.MUTED))
	if not owned:
		names.add_child(UI.label("Not owned  -  summon to unlock", 16, Color("ff8a8a")))

	detail.add_child(HSeparator.new())
	var info: Dictionary = GameData.EQUIP_SLOT_INFO[viewing_slot]
	var row := UI.hbox(16)
	detail.add_child(row)
	var icon := SlotIcon.new()
	icon.slot = viewing_slot
	var item := Meta.equipped(id, viewing_slot)
	icon.item_id = item
	icon.locked = not owned
	icon.custom_minimum_size = Vector2(96, 96)
	row.add_child(icon)
	var sv := UI.vbox(4)
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sv)
	sv.add_child(UI.label(info["name"], 26, Color.WHITE))
	if item != "":
		var def: Dictionary = GameData.EQUIPMENT[item]
		sv.add_child(UI.label("%s   Lv %d" % [def["name"], Meta.item_level(item)], 18, GameData.RARITY_COLORS[def["rarity"]]))
		sv.add_child(UI.wrap_label(GameData.describe_mods(GameData.item_mods(item, Meta.item_level(item))), 15, Color("9fe8a0")))
	else:
		sv.add_child(UI.label("Empty", 18, UI.MUTED))

	# The picker: every owned item that fits this slot. Picking one worn by another hero moves it.
	if owned:
		var fits: Array = []
		for iid in GameData.EQUIPMENT:
			if Meta.items.has(iid) and GameData.EQUIPMENT[iid]["slot"] == info["type"]:
				fits.append(iid)
		detail.add_child(UI.label("Choose an item", 18, UI.GOLD))
		if fits.is_empty():
			detail.add_child(UI.wrap_label("You don't own any %s equipment yet." % str(info["name"]).to_lower(), 14, UI.MUTED))
		for iid in fits:
			detail.add_child(_pick_row(id, iid, iid == item))
		if item != "":
			var off := UI.button("Unequip %s" % GameData.EQUIPMENT[item]["name"], 16, Color("8a4b4b"))
			off.custom_minimum_size = Vector2(0, 36)
			off.pressed.connect(func(): unequip(viewing_slot))
			detail.add_child(off)

	detail.add_child(HSeparator.new())
	var bonus := GameData.describe_mods(Meta.get_equipment_mods(id))
	detail.add_child(UI.wrap_label("Equipment bonuses:  %s" % (bonus if bonus != "" else "none"), 15))
	detail.add_child(UI.wrap_label("Equipment belongs to one hero: each hero has their own helmet, necklace, body armor, gloves, boots and two rings. Pick a hero on the Heroes tab to see theirs.", 13, Color(0.5, 0.53, 0.65)))


func _hero_detail(id: String) -> void:
	var h: Dictionary = GameData.HEROES[id]
	var rarity: int = h["rarity"]
	var col: Color = GameData.RARITY_COLORS[rarity]
	var owned := Meta.heroes.has(id)
	var copies: int = Meta.heroes.get(id, 0)

	var head := UI.hbox(16)
	detail.add_child(head)
	var p := Portrait.new()
	p.color = h["color"]
	p.hero_id = id
	p.locked = not owned
	p.animate = owned
	p.custom_minimum_size = Vector2(116, 116)
	head.add_child(p)
	var names := UI.vbox(2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(names)
	names.add_child(UI.label(h["name"], 36, col, HORIZONTAL_ALIGNMENT_LEFT, 4))
	names.add_child(UI.label("%s   -   %s" % [h["title"], GameData.RARITY_NAMES[rarity]], 17, UI.MUTED))
	if owned:
		names.add_child(UI.label("Rank %d / %d   (%d copies)" % [copies - 1, GameData.MAX_COPIES - 1, copies], 16, UI.GOLD))
	else:
		names.add_child(UI.label("Not owned  -  summon to unlock", 16, Color("ff8a8a")))

	detail.add_child(HSeparator.new())
	var s := Meta.get_hero_stats(id)
	var stat_row := UI.hbox(26)
	detail.add_child(stat_row)
	for pair in [["Max HP", "%d" % roundi(s["max_hp"])], ["Move speed", "%d" % roundi(s["speed"])], ["Damage", "%+d%%" % roundi((s["might"] - 1.0) * 100.0)]]:
		var cell := UI.vbox(0)
		stat_row.add_child(cell)
		cell.add_child(UI.label(pair[0], 14, UI.MUTED))
		cell.add_child(UI.label(pair[1], 22, Color.WHITE))
	var w: Dictionary = GameData.WEAPONS[h["weapon"]]
	detail.add_child(UI.wrap_label("Starting weapon:  %s  -  %s" % [w["name"], w["desc"]], 15, Color.WHITE))
	detail.add_child(UI.wrap_label("Perk:  %s" % GameData.describe_mods(h["perk"]), 15, Color("9fe8a0")))
	var relic_text := GameData.describe_mods(Meta.get_relic_mods())
	detail.add_child(UI.wrap_label("Relics:  %s" % (relic_text if relic_text != "" else "none yet"), 14))
	var filled := _filled_slots(id)
	detail.add_child(UI.wrap_label("Equipment:  %d / %d slots filled  (see the Equipment tab)" % [filled, GameData.EQUIP_SLOTS.size()], 14))
	detail.add_child(UI.wrap_label("Stats include rank, perk, relic and equipment bonuses.", 13, Color(0.5, 0.53, 0.65)))

	detail.add_child(HSeparator.new())
	detail.add_child(UI.label("Records", 20, UI.GOLD))
	var r := Meta.get_hero_record(id)
	if int(r["runs"]) == 0:
		detail.add_child(UI.label("No runs yet with %s." % h["name"] if owned else "Unlock this hero to start tracking records.", 15, UI.MUTED))
		return
	var runs := int(r["runs"])
	var wins := int(r["wins"])
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 5)
	detail.add_child(g)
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


func _fmt_duration(seconds: float) -> String:
	var s := int(seconds)
	@warning_ignore("integer_division")
	var h := s / 3600
	@warning_ignore("integer_division")
	var m := (s % 3600) / 60
	if h > 0:
		return "%dh %02dm" % [h, m]
	return "%dm %02ds" % [m, s % 60]
