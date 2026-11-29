extends "res://scripts/ui/collection_base.gd"
## Armory (a Haven building): relics, weapons and equipment, in three tabs.
##   Relics: an icon per relic and its numbers (per copy, current, next copy, at max, odds).
##   Weapons: each gun's stats, full upgrade path and event traits.
##   Equipment: the six worn slots around the active hero, the inventory (filter by slot and
##   rarity), an item's affixes compared with what is worn, Equip / Lock / Salvage.

const RelicIcon = preload("res://scripts/ui/relic_icon.gd")
const WeaponIcon = preload("res://scripts/ui/weapon_icon.gd")
const EquipIcon = preload("res://scripts/ui/equipment_icon.gd")
const Portrait = preload("res://scripts/ui/hero_portrait.gd")
const STAT_NAMES := {"damage": "Damage", "count": "", "interval": "Attack interval", "pierce": "Pierce", "radius": "Radius",
	"speed": "Speed", "length": "Length", "width": "Width", "duration": "Duration", "stun": "Stun"}

var viewing_relic := ""
var viewing_weapon := ""


func _init() -> void:
	title = "ARMORY"
	accent = GameData.BASE_BUILDINGS["armory"]["color"]
	viewing_relic = _sorted_ids(GameData.RELICS)[0]
	viewing_weapon = _weapon_ids()[0]


func _ready() -> void:
	super()


func _tabs() -> Array:
	return ["relics", "weapons", "equipment"] if GameData.RELICS_ENABLED else ["weapons", "equipment"]


func _tab_text(t: String) -> String:
	if t == "relics":
		return Loc.t("Relics   %d / %d") % [Meta.relics.size(), GameData.RELICS.size()]
	if t == "equipment":
		return Loc.t("Equipment   %d") % Meta.gear.size()
	return Loc.t("Weapons   %d") % GameData.WEAPONS.size()


func _fill_grid(t: String) -> void:
	if t == "relics":
		for id in _sorted_ids(GameData.RELICS):
			grid.add_child(_relic_card(id))
	elif t == "equipment":
		var ids := _item_uids()
		if not viewing_item.begins_with("slot:") and Meta.find_item(int(viewing_item)).is_empty():
			viewing_item = ids[0] if not ids.is_empty() else ""
		for uid in ids:
			grid.add_child(_item_card(uid))
	else:
		for id in _weapon_ids():
			grid.add_child(_weapon_card(id))


func _viewing() -> String:
	if tab == "equipment":
		return viewing_item
	return viewing_weapon if tab == "weapons" else viewing_relic


func _set_viewing(id: String) -> void:
	if tab == "equipment":
		viewing_item = id
		last_message = ""
		for c in grid_header.get_children():  # the doll shows which slot is viewed
			c.queue_free()
		_fill_grid_header(tab)
	elif tab == "weapons":
		viewing_weapon = id
	else:
		viewing_relic = id


func _fill_detail() -> void:
	if tab == "equipment":
		_item_detail()
	elif tab == "weapons":
		_weapon_detail(viewing_weapon)
	else:
		_relic_detail(viewing_relic)


func _style_cards() -> void:
	for id in cards:
		var b: Button = cards[id]
		if tab == "equipment":
			_style_item_card(id, b)
		elif tab == "weapons":
			var col: Color = WeaponIcon.color_of(id)
			if id == viewing_weapon:
				b.add_theme_stylebox_override("normal", UI.style(col.darkened(0.55), Color.WHITE, 10, 3))
				b.add_theme_stylebox_override("hover", UI.style(col.darkened(0.5), Color.WHITE, 10, 3))
			else:
				b.add_theme_stylebox_override("normal", UI.style(col.darkened(0.82), col.darkened(0.4), 10, 2))
				b.add_theme_stylebox_override("hover", UI.style(col.darkened(0.7), col.lightened(0.1), 10, 2))
		else:
			_style_rarity_card(b, GameData.RARITY_COLORS[GameData.RELICS[id]["rarity"]], id == viewing_relic, Meta.relics.has(id))


# --- Cards -------------------------------------------------------------------------------

## Weapons in data order.
func _weapon_ids() -> Array:
	return GameData.WEAPONS.keys()


func _starter_heroes(wid: String) -> Array:
	var names: Array = []
	for hid in GameData.HEROES:
		if GameData.HEROES[hid]["weapon"] == wid:
			names.append(GameData.HEROES[hid]["name"])
	return names


func _relic_card(id: String) -> Button:
	var r: Dictionary = GameData.RELICS[id]
	var copies: int = Meta.relics.get(id, 0)
	var col: Color = GameData.RARITY_COLORS[r["rarity"]]
	var b := _card_button(id, 150)
	var v := _card_box(b)
	var icon := RelicIcon.new()
	icon.relic_id = id
	icon.locked = copies == 0
	icon.custom_minimum_size = Vector2(0, 70)
	v.add_child(icon)
	var name_label := UI.wrap_label(r["name"], 15, Color.WHITE if copies > 0 else Color(0.55, 0.55, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	name_label.custom_minimum_size.x = 120
	v.add_child(name_label)
	v.add_child(UI.label("x%d" % copies if copies > 0 else "Locked", 13, col if copies > 0 else col.darkened(0.5), HORIZONTAL_ALIGNMENT_CENTER))
	return b


func _weapon_card(id: String) -> Button:
	var w: Dictionary = GameData.WEAPONS[id]
	var b := _card_button(id, 150)
	var v := _card_box(b)
	var icon := WeaponIcon.new()
	icon.weapon_id = id
	icon.custom_minimum_size = Vector2(0, 70)
	v.add_child(icon)
	var name_label := UI.wrap_label(w["name"], 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	name_label.custom_minimum_size.x = 120
	v.add_child(name_label)
	var n := _starter_heroes(id).size()
	v.add_child(UI.label(Loc.t("%d starter hero%s") % [n, "" if Loc.is_cjk() or n == 1 else "es"] if n > 0 else Loc.t("Level-up only"), 13, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	return b


# --- Detail panel --------------------------------------------------------------------------

func _relic_detail(id: String) -> void:
	var rd: Dictionary = GameData.RELICS[id]
	var rarity: int = rd["rarity"]
	var col: Color = GameData.RARITY_COLORS[rarity]
	var copies: int = Meta.relics.get(id, 0)

	var head := UI.hbox(16)
	detail.add_child(head)
	var icon := RelicIcon.new()
	icon.relic_id = id
	icon.locked = copies == 0
	icon.custom_minimum_size = Vector2(104, 104)
	head.add_child(icon)
	var names := UI.vbox(2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(UI.label(rd["name"], 34, col, HORIZONTAL_ALIGNMENT_LEFT, 4))
	names.add_child(UI.label(Loc.t("%s relic") % GameData.RARITY_NAMES[rarity], 17, UI.MUTED))
	if copies > 0:
		names.add_child(UI.label(Loc.t("Owned  %d / %d copies") % [copies, GameData.MAX_RELIC_COPIES], 16, UI.GOLD))
	else:
		names.add_child(UI.label("Not owned  -  summon to unlock", 16, Color("ff8a8a")))
	detail.add_child(UI.wrap_label(rd["desc"], 15, Color(0.85, 0.87, 0.95)))
	detail.add_child(HSeparator.new())

	var base: Dictionary = rd["base"]
	var per: Dictionary = rd["per"]
	var rows: Array = []
	rows.append(["Per copy", GameData.describe_mods(per)])
	if not base.is_empty():
		rows.append(["Once owned", GameData.describe_mods(base)])
	rows.append(["Current bonus", _relic_total(id, copies) if copies > 0 else "None"])
	if copies == 0:
		rows.append(["First copy", _relic_total(id, 1)])
	elif copies < GameData.MAX_RELIC_COPIES:
		rows.append(["Next copy", GameData.describe_mods(per)])
	else:
		rows.append(["Next copy", Loc.t("Maxed: refunds %d crystals") % GameData.OVERFLOW_REFUND[rarity]])
	rows.append([Loc.t("At %d copies") % GameData.MAX_RELIC_COPIES, _relic_total(id, GameData.MAX_RELIC_COPIES)])
	var odds: PackedStringArray = []
	for bid in GameData.BANNER_ORDER["relic"]:
		var bd: Dictionary = GameData.BANNERS[bid]
		odds.append("%s %d%%" % [GameData.BANNER_TIER_NAMES[bd["tier"]], roundi(float(bd["rates"][rarity]) * 100.0)])
	rows.append([Loc.t("%s odds by banner") % GameData.RARITY_NAMES[rarity], "  ".join(odds)])
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 6)
	for row in rows:
		g.add_child(UI.label(row[0], 15, UI.MUTED))
		var value := UI.wrap_label(row[1], 15, Color.WHITE)
		value.custom_minimum_size.x = 300
		g.add_child(value)
	detail.add_child(g)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(spacer)
	detail.add_child(HSeparator.new())
	detail.add_child(UI.label("All relics combined (every hero)", 15, UI.GOLD))
	var total := Meta.get_relic_mods()
	detail.add_child(UI.wrap_label(GameData.describe_mods(total) if not total.is_empty() else "None yet - summon relics!", 14, Color.WHITE))


func _weapon_detail(id: String) -> void:
	var w: Dictionary = GameData.WEAPONS[id]
	var col: Color = WeaponIcon.color_of(id)

	var head := UI.hbox(16)
	detail.add_child(head)
	var icon := WeaponIcon.new()
	icon.weapon_id = id
	icon.custom_minimum_size = Vector2(96, 96)
	head.add_child(icon)
	var names := UI.vbox(2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(UI.label(w["name"], 32, col, HORIZONTAL_ALIGNMENT_LEFT, 4))
	var starters := _starter_heroes(id)
	names.add_child(UI.label(Loc.t("Starting weapon of ") + ", ".join(starters) if not starters.is_empty() else Loc.t("No hero starts with it"), 15, UI.MUTED))
	names.add_child(UI.label("Melee weapon: fits the melee slot (one per run)" if GameData.is_melee(id) else "Ranged weapon: fits either of the two ranged slots", 15, Color("9fe8a0")))
	detail.add_child(UI.wrap_label(w["desc"], 16, Color(0.88, 0.9, 0.97)))

	for lv in [1, GameData.WEAPON_MAX_LEVEL]:
		var row := UI.hbox(12)
		detail.add_child(row)
		var lvl := UI.label(Loc.t("Level %d") % lv, 15, UI.MUTED)
		lvl.custom_minimum_size.x = 70
		row.add_child(lvl)
		var stats_label := UI.wrap_label(_describe_stats(id, GameData.weapon_stats(id, lv)), 15, Color.WHITE)
		stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(stats_label)

	detail.add_child(HSeparator.new())
	_weapon_records(id, col)

	detail.add_child(HSeparator.new())
	detail.add_child(UI.label("Upgrade path", 20, UI.GOLD))
	detail.add_child(UI.wrap_label("Every 3rd level is a weapon trait: pick one of the three, for the rest of the run.", 13, UI.MUTED))
	for lv in range(2, GameData.WEAPON_MAX_LEVEL + 1):
		if GameData.is_trait_level(lv):
			detail.add_child(_trait_fork(id, lv, col))
		else:
			var row := UI.hbox(12)
			var lvl := UI.label(Loc.t("Lv %d") % lv, 14, UI.MUTED)
			lvl.custom_minimum_size.x = 52
			row.add_child(lvl)
			row.add_child(UI.label(GameData.describe_step(id, GameData.step_for_level(id, lv)), 14, Color.WHITE))
			detail.add_child(row)

	var evs: Array = GameData.EVENT_TRAITS.get(id, [])
	if evs.is_empty():
		return
	detail.add_child(HSeparator.new())
	detail.add_child(UI.label("Event traits", 20, GameData.EVENT_TRAIT_COLOR))
	detail.add_child(UI.wrap_label("Clearing a map event awards a chest with an event trait for one of the guns you carry; while you have this gun, it can hold one of these. They stack with the normal traits.", 13, UI.MUTED))
	var pair: HBoxContainer = null
	for i in evs.size():
		if i % 2 == 0:
			pair = UI.hbox(8)
			detail.add_child(pair)
		var t: Dictionary = evs[i]
		var pnl := PanelContainer.new()
		pnl.add_theme_stylebox_override("panel", UI.style(GameData.EVENT_TRAIT_COLOR.darkened(0.85), GameData.EVENT_TRAIT_COLOR.darkened(0.35), 8, 1, 8.0))
		pnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(pnl)
		var v := UI.vbox(2)
		pnl.add_child(v)
		v.add_child(UI.label(t["name"], 15, GameData.EVENT_TRAIT_COLOR.lightened(0.2)))
		var d := UI.wrap_label(t["desc"], 13, Color(0.82, 0.84, 0.92))
		d.custom_minimum_size.x = 150
		v.add_child(d)


## Lifetime records for a weapon, from every run that carried it (Meta.weapon_stats).
func _weapon_records(id: String, col: Color) -> void:
	detail.add_child(UI.label("Your records", 20, UI.GOLD))
	var r := Meta.get_weapon_record(id)
	if int(r["runs"]) == 0:
		detail.add_child(UI.wrap_label("Not used in a run yet. Its kills, damage, best hit and favourite traits will be tracked here.", 14, UI.MUTED))
		return
	var time: float = r["play_time"]
	var rows := [
		["Runs", Loc.t("%d  (%d won)") % [r["runs"], r["wins"]]],
		["Time used", _duration(time)],
		["Kills", Loc.t("%s  (%d elite, %d boss)") % [_big(r["kills"]), r["elite_kills"], r["boss_kills"]]],
		["Damage", _big(r["damage"])],
		["Average DPS", _big(float(r["damage"]) / time) if time > 0.0 else "-"],
		["Highest hit", _big(r["best_hit"])],
		["Best run", Loc.t("%s kills, %s damage") % [_big(r["best_run_kills"]), _big(r["best_run_damage"])]],
		["Max level", Loc.t("Reached %d time%s") % [r["maxed"], Loc.s(r["maxed"])]],
	]
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 5)
	detail.add_child(g)
	for row in rows:
		g.add_child(UI.label(row[0], 14, UI.MUTED))
		var v := UI.label(row[1], 14, Color.WHITE)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(v)

	# Favourite traits: the most-picked ones (normal and event traits), most first.
	var picks: Dictionary = r["traits"]
	var known: Array = []
	for tid in picks:
		var name := _trait_name(id, tid)
		if name != "":
			known.append([name, int(picks[tid]), tid.begins_with("ev_")])
	if known.is_empty():
		return
	known.sort_custom(func(a, b): return a[1] > b[1] if a[1] != b[1] else a[0] < b[0])
	var line := UI.hbox(8)
	detail.add_child(line)
	var lbl := UI.label("Favourite traits", 14, UI.MUTED)
	lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(lbl)
	var parts: PackedStringArray = []
	for k in mini(6, known.size()):
		parts.append("%s x%d" % [known[k][0], known[k][1]])
	var v := UI.wrap_label(",  ".join(parts), 14, col.lightened(0.35))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(v)


## A trait's display name (normal or event trait), or "" when it no longer exists.
func _trait_name(wid: String, tid: String) -> String:
	var t := GameData.find_trait(wid, tid)
	if not t.is_empty():
		return t["name"]
	for et in GameData.EVENT_TRAITS.get(wid, []):
		if et["id"] == tid:
			return et["name"]
	return ""


## 1234 -> "1,234"; 45678 -> "45.7k"; 2345678 -> "2.35M".
func _big(v) -> String:
	var x := float(v)
	if x >= 1000000.0:
		return "%.2fM" % (x / 1000000.0)
	if x >= 10000.0:
		return "%.1fk" % (x / 1000.0)
	var n := roundi(x)
	@warning_ignore("integer_division")
	return "%d,%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


func _duration(t: float) -> String:
	var s := int(t)
	@warning_ignore("integer_division")
	var h := s / 3600
	@warning_ignore("integer_division")
	var m := (s % 3600) / 60
	if h > 0:
		return "%dh %02dm" % [h, m]
	return "%dm %02ds" % [m, s % 60]


## One trait level: its options side by side.
func _trait_fork(id: String, lv: int, col: Color) -> Control:
	var row := UI.hbox(6)
	var lvl := UI.label(Loc.t("Lv %d") % lv, 14, UI.GOLD)
	lvl.custom_minimum_size.x = 44
	lvl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lvl)
	var choices: Array = GameData.trait_choices(id, lv)
	for i in choices.size():
		var t: Dictionary = choices[i]
		var pnl := PanelContainer.new()
		pnl.add_theme_stylebox_override("panel", UI.style(col.darkened(0.85), col.darkened(0.45), 8, 1, 8.0))
		pnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pnl)
		var v := UI.vbox(2)
		pnl.add_child(v)
		v.add_child(UI.label(t["name"], 15, col.lightened(0.25)))
		var d := UI.wrap_label(t["desc"], 13, Color(0.82, 0.84, 0.92))
		d.custom_minimum_size.x = 128
		v.add_child(d)
	return row


func _describe_stats(id: String, s: Dictionary) -> String:
	var unit: String = GameData.WEAPONS[id]["unit"]
	var parts: PackedStringArray = []
	for key in s:
		var v = s[key]
		match key:
			"count":
				parts.append(Loc.t("%d %s%s") % [v, unit, Loc.s(v)])
			"interval":
				parts.append(Loc.t("%.2fs between attacks") % v)
			"duration", "stun":
				parts.append(Loc.t("%.1fs " + key) % v)
			_:
				parts.append("%s %s" % [GameData._num(float(v)), Loc.t(STAT_NAMES.get(key, key)) if Loc.is_cjk() else STAT_NAMES.get(key, key).to_lower()])
	return ", ".join(parts)


# --- Equipment -------------------------------------------------------------------------------
# Above the grid: the active hero's portrait with the six worn slots around it, and filters.
# The grid is the inventory (ids are item uids as strings; "slot:<slot>" is a worn slot).
# The detail shows an item's affixes, its unique effect and a green / red comparison with
# what is worn in its slot. The footer: Equip / Unequip, Lock, Salvage, Salvage all unlocked R.

var viewing_item := ""        # str(uid), or "slot:<slot>" for an empty worn slot
var slot_filter := ""         # "" = every slot
var rarity_filter := -1       # -1 = every rarity
var equip_button: Button
var lock_button: Button
var salvage_button: Button
var salvage_r_button: Button
var gear_footer: Control
var last_message := ""        # shown under the detail (e.g. what Salvage gave)


## Inventory uids shown with the current filters: worn first, then by rarity, slot and newest.
func _item_uids() -> Array:
	var out: Array = []
	for it in Meta.gear:
		if (slot_filter == "" or it["slot"] == slot_filter) and (rarity_filter < 0 or int(it["rarity"]) == rarity_filter):
			out.append(it)
	out.sort_custom(func(a, b):
		var ea := Meta.is_equipped(int(a["uid"]))
		var eb := Meta.is_equipped(int(b["uid"]))
		if ea != eb:
			return ea
		if int(a["rarity"]) != int(b["rarity"]):
			return int(a["rarity"]) > int(b["rarity"])
		var sa := GameData.EQUIP_SLOTS.find(a["slot"])
		var sb := GameData.EQUIP_SLOTS.find(b["slot"])
		return sa < sb if sa != sb else int(a["uid"]) > int(b["uid"]))
	return out.map(func(it): return str(it["uid"]))


## The item record being viewed ({} for an empty slot or nothing).
func viewed_item() -> Dictionary:
	if viewing_item == "" or viewing_item.begins_with("slot:"):
		return {}
	return Meta.find_item(int(viewing_item))


func _fill_grid_header(t: String) -> void:
	if t != "equipment":
		grid_header.visible = false
		return
	# The paper doll: three slots either side of the active hero.
	var doll := UI.hbox(8)
	doll.alignment = BoxContainer.ALIGNMENT_CENTER
	grid_header.add_child(doll)
	var left := UI.vbox(4)
	var right := UI.vbox(4)
	doll.add_child(left)
	var mid := UI.vbox(2)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	var portrait := Portrait.new()
	var h: Dictionary = GameData.HEROES[Meta.selected_hero]
	portrait.color = h["color"]
	portrait.hero_id = Meta.selected_hero
	portrait.custom_minimum_size = Vector2(120, 112)
	mid.add_child(portrait)
	mid.add_child(UI.label(h["name"], 14, GameData.RARITY_COLORS[h["rarity"]], HORIZONTAL_ALIGNMENT_CENTER))
	doll.add_child(mid)
	doll.add_child(right)
	for i in GameData.EQUIP_SLOTS.size():
		var slot: String = GameData.EQUIP_SLOTS[i]
		(left if i < 3 else right).add_child(_doll_slot(slot))
	# Filters
	var f1 := UI.hbox(4)
	grid_header.add_child(f1)
	for sl in [""] + GameData.EQUIP_SLOTS:
		f1.add_child(_filter_chip("All slots" if sl == "" else GameData.EQUIP_SLOT_NAMES[sl], sl == slot_filter, func(): set_filter(sl if sl != "" else "all_slots")))
	var f2 := UI.hbox(4)
	grid_header.add_child(f2)
	for r in [-1, 0, 1, 2]:
		f2.add_child(_filter_chip("All rarities" if r < 0 else GameData.RARITY_NAMES[r], r == rarity_filter, func(): set_filter(["all_rarities", "R", "SR", "SSR"][r + 1])))
	f2.add_child(UI.label(Loc.t("   %d / %d items") % [Meta.gear.size(), GameData.EQUIP_INVENTORY_CAP], 13, Color("ff8a8a") if Meta.inventory_full() else UI.MUTED))


func _doll_slot(slot: String) -> Button:
	var it := Meta.equipped_item(slot)
	var id := str(it["uid"]) if not it.is_empty() else "slot:" + slot
	var b := UI.button("", 12, Color.GRAY)
	b.custom_minimum_size = Vector2(196, 36)
	var view := func(): _view(id)
	b.pressed.connect(view)
	b.mouse_entered.connect(view)
	b.focus_entered.connect(view)
	var row := UI.hbox(6)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var icon := EquipIcon.new()
	icon.show_item(it, slot)
	icon.custom_minimum_size = Vector2(32, 32)
	row.add_child(icon)
	var nm := GameData.equipment_name(it) if not it.is_empty() else Loc.t("Empty %s") % GameData.EQUIP_SLOT_NAMES[slot].to_lower()
	var lab := UI.label(nm, 12, GameData.RARITY_COLORS[int(it["rarity"])].lightened(0.2) if not it.is_empty() else UI.MUTED)
	lab.clip_text = true
	lab.custom_minimum_size.x = 150
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lab)
	var col: Color = GameData.RARITY_COLORS[int(it["rarity"])] if not it.is_empty() else Color(0.3, 0.32, 0.4)
	var viewed := viewing_item == id
	b.add_theme_stylebox_override("normal", UI.style(col.darkened(0.75), Color.WHITE if viewed else col.darkened(0.2), 8, 2))
	b.add_theme_stylebox_override("hover", UI.style(col.darkened(0.6), col.lightened(0.2), 8, 2))
	return b


func _filter_chip(text: String, on: bool, action: Callable) -> Button:
	var b := UI.button(text, 12, accent)
	b.custom_minimum_size = Vector2(0, 26)
	b.add_theme_stylebox_override("normal", UI.style(accent.darkened(0.25) if on else accent.darkened(0.75), Color.WHITE if on else accent.darkened(0.3), 6, 1))
	b.pressed.connect(action)
	return b


## Filters: a slot id, "R" / "SR" / "SSR", "all_slots", "all_rarities" or "all".
func set_filter(f: String) -> void:
	if f in GameData.EQUIP_SLOTS:
		slot_filter = f
	elif f in GameData.RARITY_NAMES:
		rarity_filter = GameData.RARITY_NAMES.find(f)
	elif f == "all_slots":
		slot_filter = ""
	elif f == "all_rarities":
		rarity_filter = -1
	else:
		slot_filter = ""
		rarity_filter = -1
	_refresh_equipment()


func _item_card(uid: String) -> Button:
	var it := Meta.find_item(int(uid))
	var rarity := int(it["rarity"])
	var col: Color = GameData.RARITY_COLORS[rarity]
	var b := _card_button(uid, 128)
	var v := _card_box(b)
	var icon := EquipIcon.new()
	icon.show_item(it)
	icon.custom_minimum_size = Vector2(0, 50)
	v.add_child(icon)
	var nm := UI.wrap_label(GameData.equipment_name(it), 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	nm.custom_minimum_size.x = 124
	v.add_child(nm)
	var tags: PackedStringArray = ["%s %s" % [GameData.RARITY_NAMES[rarity], GameData.EQUIP_SLOT_NAMES[it["slot"]]]]
	if Meta.is_equipped(int(uid)):
		tags.append(Loc.t("Worn"))
	if bool(it["locked"]):
		tags.append("Locked")
	v.add_child(UI.label("  ".join(tags), 11, col, HORIZONTAL_ALIGNMENT_CENTER))
	return b


func _style_item_card(uid: String, b: Button) -> void:
	var it := Meta.find_item(int(uid))
	if it.is_empty():
		return
	_style_rarity_card(b, GameData.RARITY_COLORS[int(it["rarity"])], uid == viewing_item, true, Meta.is_equipped(int(uid)))


## One "stat: value" row, with an optional colored difference after it.
func _mod_row(text: String, diff: String, good: bool) -> Control:
	var row := UI.hbox(10)
	var col := Color.WHITE if diff == "" else (Color("7ee08a") if good else Color("ff7a7a"))
	row.add_child(UI.label(text, 15, col))
	if diff != "":
		row.add_child(UI.label(diff, 14, Color("7ee08a") if good else Color("ff7a7a")))
	return row


func _item_detail() -> void:
	var it := viewed_item()
	if it.is_empty():
		_empty_slot_detail(viewing_item.trim_prefix("slot:") if viewing_item.begins_with("slot:") else "")
		return
	var rarity := int(it["rarity"])
	var col: Color = GameData.RARITY_COLORS[rarity]
	var uid := int(it["uid"])
	var head := UI.hbox(16)
	detail.add_child(head)
	var icon := EquipIcon.new()
	icon.show_item(it)
	icon.custom_minimum_size = Vector2(96, 96)
	head.add_child(icon)
	var names := UI.vbox(2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(UI.label(GameData.equipment_name(it), 28, col, HORIZONTAL_ALIGNMENT_LEFT, 4))
	names.add_child(UI.label("%s %s" % [GameData.RARITY_NAMES[rarity], GameData.EQUIP_SLOT_NAMES[it["slot"]].to_lower()], 16, UI.MUTED))
	var state: PackedStringArray = []
	state.append("Worn (applies to every hero)" if Meta.is_equipped(uid) else "In the inventory")
	if bool(it["locked"]):
		state.append("Locked")
	names.add_child(UI.label("   -   ".join(state), 15, UI.GOLD))
	detail.add_child(HSeparator.new())

	# Affixes, then the unique effect
	detail.add_child(UI.label("Affixes", 19, UI.GOLD))
	for aid in GameData.affixes_by_strength(it):
		detail.add_child(_mod_row(GameData.describe_affix(aid, float(it["affixes"][aid])), "", true))
	if GameData.EQUIP_SLOTS.has(it["slot"]) and it["slot"] == "ring":
		detail.add_child(UI.wrap_label("Ring stats only affect weapons that fire projectiles (pistol, shotgun, SMG, rifle).", 12, UI.MUTED))
	if String(it["unique"]) != "":
		var u: Dictionary = GameData.EQUIPMENT_UNIQUES[it["unique"]]
		detail.add_child(UI.label(Loc.t("Unique:  %s") % u["name"], 17, Color("ffe08a")))
		detail.add_child(UI.wrap_label(u["desc"], 14, Color(0.9, 0.88, 0.75)))

	# Comparison with what is worn in that slot
	detail.add_child(HSeparator.new())
	var worn := Meta.equipped_item(it["slot"])
	if not worn.is_empty() and int(worn["uid"]) == uid:
		detail.add_child(UI.wrap_label(Loc.t("This is the %s you are wearing.") % GameData.EQUIP_SLOT_NAMES[it["slot"]].to_lower(), 14, UI.MUTED))
	else:
		var other := GameData.equipment_mods(worn) if not worn.is_empty() else {}
		var mine := GameData.equipment_mods(it)
		detail.add_child(UI.label(Loc.t("Compared with %s") % (GameData.equipment_name(worn) if not worn.is_empty() else Loc.t("an empty slot")), 17, Color(0.85, 0.87, 0.95)))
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
			var on_off: bool = info.size() > 2 and info[2]
			if on_off:
				label = (Loc.t("Gain: ") if d > 0.0 else Loc.t("Lose: ")) + str(info[0])
			var good := d > 0.0
			if k == "dodge_cd_pct":
				good = d < 0.0  # less dodge cooldown is better
			detail.add_child(_mod_row(label, "(better)" if good else "(worse)", good))
		if not any:
			detail.add_child(UI.label("No difference.", 14, UI.MUTED))
	if last_message != "":
		detail.add_child(UI.label(last_message, 14, Color("ff8ee6")))


func _empty_slot_detail(slot: String) -> void:
	if slot == "":
		detail.add_child(UI.label("No equipment yet.", 20, UI.GOLD))
		detail.add_child(UI.wrap_label("Summon equipment on the Equipment Banners in The Royal Parlor. Items are shared by every hero: whatever you wear here applies to whichever hero you take into a run.", 15, UI.MUTED))
	else:
		var n := Meta.gear.filter(func(i): return i["slot"] == slot).size()
		detail.add_child(UI.label(Loc.t("Empty %s slot") % GameData.EQUIP_SLOT_NAMES[slot].to_lower(), 24, UI.GOLD))
		detail.add_child(UI.wrap_label(Loc.t("You own %d %s item%s. Pick one in the inventory and press Equip.") % [n, GameData.EQUIP_SLOT_NAMES[slot].to_lower(), Loc.s(n)], 15, UI.MUTED))
	var bonus := GameData.describe_mods(Meta.get_equipment_mods())
	detail.add_child(HSeparator.new())
	detail.add_child(UI.wrap_label(Loc.t("Equipment bonuses:  %s") % (bonus if bonus != "" else "none"), 15, Color("9fe8a0")))
	if last_message != "":
		detail.add_child(UI.label(last_message, 14, Color("ff8ee6")))


func _build_footer(box: VBoxContainer) -> void:
	var v := UI.vbox(6)
	gear_footer = v
	box.add_child(v)
	var row := UI.hbox(8)
	v.add_child(row)
	equip_button = UI.button("", 18, Color("3a9d5a"))
	lock_button = UI.button("", 18, Color("6a6f88"))
	salvage_button = UI.button("", 18, Color("a05a40"))
	for b in [equip_button, lock_button, salvage_button]:
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	equip_button.pressed.connect(equip_viewed)
	lock_button.pressed.connect(toggle_lock)
	salvage_button.pressed.connect(salvage_viewed)
	salvage_r_button = UI.button("", 15, Color("7a4a3a"))
	salvage_r_button.custom_minimum_size = Vector2(0, 34)
	salvage_r_button.pressed.connect(salvage_all_r)
	v.add_child(salvage_r_button)


func _after_show() -> void:
	subtitle_label.text = Loc.t("%s   -   %d crystals") % [Loc.t("Relics, weapons and equipment") if GameData.RELICS_ENABLED else Loc.t("Weapons and equipment"), Meta.crystals]
	if tab_buttons.has("equipment"):
		tab_buttons["equipment"].text = _tab_text("equipment")
	gear_footer.visible = tab == "equipment"
	if tab != "equipment":
		return
	var it := viewed_item()
	var have := not it.is_empty()
	var uid := int(it["uid"]) if have else 0
	equip_button.disabled = not have and not viewing_item.begins_with("slot:")
	if have and Meta.is_equipped(uid):
		equip_button.text = "Unequip"
	elif have:
		equip_button.text = "Equip"
	else:
		equip_button.text = "Equip"
		equip_button.disabled = true
	lock_button.disabled = not have
	lock_button.text = ("Unlock" if have and bool(it["locked"]) else "Lock")
	salvage_button.disabled = not have or not Meta.can_salvage(uid)
	if have and bool(it["locked"]):
		salvage_button.text = "Salvage (locked)"
	elif have and Meta.is_equipped(uid):
		salvage_button.text = "Salvage (worn)"
	else:
		salvage_button.text = Loc.t("Salvage  +%d crystals") % (GameData.EQUIP_SALVAGE[int(it["rarity"])] if have else 0)
	var rs := Meta.gear.filter(func(i): return int(i["rarity"]) == 0 and Meta.can_salvage(int(i["uid"])))
	salvage_r_button.text = Loc.t("Salvage all unlocked R  (%d items, +%d crystals)") % [rs.size(), rs.size() * GameData.EQUIP_SALVAGE[0]]
	salvage_r_button.disabled = rs.is_empty()


## Equips the viewed item, or takes it off if it is worn.
func equip_viewed() -> bool:
	var it := viewed_item()
	if tab != "equipment" or it.is_empty():
		return false
	var uid := int(it["uid"])
	if Meta.is_equipped(uid):
		Meta.unequip_slot(it["slot"])
	else:
		Meta.equip_item(uid)
		Sfx.play("sparkle")
	last_message = ""
	_refresh_equipment()
	return true


func toggle_lock() -> bool:
	var it := viewed_item()
	if tab != "equipment" or it.is_empty():
		return false
	Meta.set_item_locked(int(it["uid"]), not bool(it["locked"]))
	last_message = ""
	_refresh_equipment()
	return true


## Salvages the viewed item (not locked, not worn). Returns the crystals it gave.
func salvage_viewed() -> int:
	var it := viewed_item()
	if tab != "equipment" or it.is_empty():
		return 0
	var refund := Meta.salvage_item(int(it["uid"]))
	if refund > 0:
		Sfx.play("chest")
		last_message = Loc.t("Salvaged for %d crystals.") % refund
		var ids := _item_uids()
		viewing_item = ids[0] if not ids.is_empty() else ""
	_refresh_equipment()
	return refund


func salvage_all_r() -> Array:
	var res := Meta.salvage_all_unlocked_r()
	if res[0] > 0:
		Sfx.play("chest")
		last_message = Loc.t("Salvaged %d R items for %d crystals.") % res
		if viewed_item().is_empty() and not viewing_item.begins_with("slot:"):
			var ids := _item_uids()
			viewing_item = ids[0] if not ids.is_empty() else ""
	_refresh_equipment()
	return res


## Rebuilds the doll, filters and inventory, keeping the scroll position and the viewed item.
func _refresh_equipment() -> void:
	var scroll := grid_scroll.scroll_vertical
	for c in grid_header.get_children():
		c.queue_free()
	_fill_grid_header(tab)
	for c in grid.get_children():
		c.queue_free()
	cards.clear()
	_fill_grid(tab)
	_show_detail()
	grid_scroll.set_deferred("scroll_vertical", scroll)

func _relic_total(id: String, copies: int) -> String:
	var rd: Dictionary = GameData.RELICS[id]
	var mods := {}
	GameData.add_mods(mods, rd["base"])
	GameData.add_mods(mods, rd["per"], copies)
	return GameData.describe_mods(mods)
