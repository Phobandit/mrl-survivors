extends "res://scripts/ui/collection_base.gd"
## Barracks (a Haven building): every hero. The roster shows owned heroes first, then locked
## ones as silhouettes. A hero's details: effective stats (rank, perk, toys and the equipment
## worn), starting weapon, perk, toy and equipment totals and lifetime records. Clicking an
## owned hero, or "Choose", makes them the hero you take into runs (saved right away); the
## active hero wears a gold border. Equipment is account-wide and managed in the PC Equipment app.

const Portrait = preload("res://scripts/ui/hero_portrait.gd")

var viewing_hero := ""
var choose_button: Button


func _init() -> void:
	title = "BARRACKS"
	accent = GameData.BASE_BUILDINGS["barracks"]["color"]
	viewing_hero = Meta.selected_hero


func _fill_grid(_t: String) -> void:
	for id in roster():
		grid.add_child(_hero_card(id))


func _viewing() -> String:
	return viewing_hero


func _set_viewing(id: String) -> void:
	viewing_hero = id


func _fill_detail() -> void:
	_hero_detail(viewing_hero)


func _build_footer(box: VBoxContainer) -> void:
	choose_button = UI.button("", 22, Color("3a6fd8"))
	choose_button.custom_minimum_size = Vector2(0, 52)
	choose_button.pressed.connect(func(): choose(viewing_hero))
	box.add_child(choose_button)


func _after_show() -> void:
	_update_active()


func _style_cards() -> void:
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
	var sub := Loc.t("Rank %d") % (int(Meta.heroes[id]) - 1) if owned else Loc.t("Locked")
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
	subtitle_label.text = Loc.t("Active hero:  %s") % GameData.HEROES[Meta.selected_hero]["name"]
	var name_v: String = GameData.HEROES[viewing_hero]["name"]
	if not Meta.heroes.has(viewing_hero):
		choose_button.text = "Locked  -  summon to unlock"
		choose_button.disabled = true
	elif viewing_hero == Meta.selected_hero:
		choose_button.text = Loc.t("%s is your active hero") % name_v
		choose_button.disabled = true
	else:
		choose_button.text = Loc.t("Choose %s") % name_v
		choose_button.disabled = false


func _filled_slots() -> int:
	var n := 0
	for slot in GameData.EQUIP_SLOTS:
		if not Meta.equipped_item(slot).is_empty():
			n += 1
	return n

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
		names.add_child(UI.label(Loc.t("Rank %d / %d   (%d copies)") % [copies - 1, GameData.MAX_COPIES - 1, copies], 16, UI.GOLD))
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
	detail.add_child(UI.wrap_label(Loc.t("Starting weapon:  %s  -  %s") % [w["name"], w["desc"]], 15, Color.WHITE))
	detail.add_child(UI.wrap_label(Loc.t("Perk:  %s") % GameData.describe_mods(h["perk"]), 15, Color("9fe8a0")))
	if GameData.RELICS_ENABLED:
		var relic_text := GameData.describe_mods(Meta.get_relic_mods())
		detail.add_child(UI.wrap_label(Loc.t("Toys:  %s") % (relic_text if relic_text != "" else Loc.t("none yet")), 14))
	var gear_text := GameData.describe_mods(Meta.get_equipment_mods())
	detail.add_child(UI.wrap_label(Loc.t("Equipment (%d / %d slots, shared by every hero; change it in the Equipment app):  %s") % [_filled_slots(), GameData.EQUIP_SLOTS.size(), gear_text if gear_text != "" else Loc.t("none")], 14))
	detail.add_child(UI.wrap_label("Stats include rank, perk, toy and equipment bonuses." if GameData.RELICS_ENABLED else "Stats include rank, perk and equipment bonuses.", 13, Color(0.5, 0.53, 0.65)))

	detail.add_child(HSeparator.new())
	detail.add_child(UI.label("Records", 20, UI.GOLD))
	var r := Meta.get_hero_record(id)
	if int(r["runs"]) == 0:
		detail.add_child(UI.label(Loc.t("No runs yet with %s.") % h["name"] if owned else "Unlock this hero to start tracking records.", 15, UI.MUTED))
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
