extends "res://scripts/ui/collection_base.gd"
## Armory (a Haven building): relics and weapons, in two tabs.
##   Relics: an icon per relic and its numbers (per copy, current, next copy, at max, odds).
##   Weapons: each gun's stats, full upgrade path and event traits.

const RelicIcon = preload("res://scripts/ui/relic_icon.gd")
const WeaponIcon = preload("res://scripts/ui/weapon_icon.gd")
const STAT_NAMES := {"damage": "Damage", "count": "", "cooldown": "Cooldown", "pierce": "Pierce", "radius": "Radius",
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
	subtitle_label.text = "Relics and weapons"


func _tabs() -> Array:
	return ["relics", "weapons"]


func _tab_text(t: String) -> String:
	if t == "relics":
		return "Relics   %d / %d" % [Meta.relics.size(), GameData.RELICS.size()]
	return "Weapons   %d" % GameData.WEAPONS.size()


func _fill_grid(t: String) -> void:
	if t == "relics":
		for id in _sorted_ids(GameData.RELICS):
			grid.add_child(_relic_card(id))
	else:
		for id in _weapon_ids():
			grid.add_child(_weapon_card(id))


func _viewing() -> String:
	return viewing_weapon if tab == "weapons" else viewing_relic


func _set_viewing(id: String) -> void:
	if tab == "weapons":
		viewing_weapon = id
	else:
		viewing_relic = id


func _fill_detail() -> void:
	if tab == "weapons":
		_weapon_detail(viewing_weapon)
	else:
		_relic_detail(viewing_relic)


func _style_cards() -> void:
	for id in cards:
		var b: Button = cards[id]
		if tab == "weapons":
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
	v.add_child(UI.label("%d starter hero%s" % [n, "" if n == 1 else "es"] if n > 0 else "Level-up only", 13, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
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
	names.add_child(UI.label("%s relic" % GameData.RARITY_NAMES[rarity], 17, UI.MUTED))
	if copies > 0:
		names.add_child(UI.label("Owned  %d / %d copies" % [copies, GameData.MAX_RELIC_COPIES], 16, UI.GOLD))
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
		rows.append(["Next copy", "Maxed: refunds %d crystals" % GameData.OVERFLOW_REFUND[rarity]])
	rows.append(["At %d copies" % GameData.MAX_RELIC_COPIES, _relic_total(id, GameData.MAX_RELIC_COPIES)])
	var odds: PackedStringArray = []
	for bid in GameData.BANNER_ORDER["relic"]:
		var bd: Dictionary = GameData.BANNERS[bid]
		odds.append("%s %d%%" % [GameData.BANNER_TIER_NAMES[bd["tier"]], roundi(float(bd["rates"][rarity]) * 100.0)])
	rows.append(["%s odds by banner" % GameData.RARITY_NAMES[rarity], "  ".join(odds)])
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
	names.add_child(UI.label("Starting weapon of " + ", ".join(starters) if not starters.is_empty() else "No hero starts with it", 15, UI.MUTED))
	names.add_child(UI.label("Melee weapon: fits the melee slot (one per run)" if GameData.is_melee(id) else "Ranged weapon: fits either of the two ranged slots", 15, Color("9fe8a0")))
	detail.add_child(UI.wrap_label(w["desc"], 16, Color(0.88, 0.9, 0.97)))

	for lv in [1, GameData.WEAPON_MAX_LEVEL]:
		var row := UI.hbox(12)
		detail.add_child(row)
		var lvl := UI.label("Level %d" % lv, 15, UI.MUTED)
		lvl.custom_minimum_size.x = 70
		row.add_child(lvl)
		var stats_label := UI.wrap_label(_describe_stats(id, GameData.weapon_stats(id, lv)), 15, Color.WHITE)
		stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(stats_label)

	detail.add_child(HSeparator.new())
	_weapon_records(id, col)

	detail.add_child(HSeparator.new())
	detail.add_child(UI.label("Upgrade path", 20, UI.GOLD))
	detail.add_child(UI.wrap_label("Every 3rd level is a weapon trait: pick one of the two, for the rest of the run.", 13, UI.MUTED))
	for lv in range(2, GameData.WEAPON_MAX_LEVEL + 1):
		if GameData.is_trait_level(lv):
			detail.add_child(_trait_fork(id, lv, col))
		else:
			var row := UI.hbox(12)
			var lvl := UI.label("Lv %d" % lv, 14, UI.MUTED)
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
		["Runs", "%d  (%d won)" % [r["runs"], r["wins"]]],
		["Time used", _duration(time)],
		["Kills", "%s  (%d elite, %d boss)" % [_big(r["kills"]), r["elite_kills"], r["boss_kills"]]],
		["Damage", _big(r["damage"])],
		["Average DPS", _big(float(r["damage"]) / time) if time > 0.0 else "-"],
		["Highest hit", _big(r["best_hit"])],
		["Best run", "%s kills, %s damage" % [_big(r["best_run_kills"]), _big(r["best_run_damage"])]],
		["Max level", "Reached %d time%s" % [r["maxed"], "" if int(r["maxed"]) == 1 else "s"]],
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


## One trait level: the two options side by side.
func _trait_fork(id: String, lv: int, col: Color) -> Control:
	var row := UI.hbox(8)
	var lvl := UI.label("Lv %d" % lv, 14, UI.GOLD)
	lvl.custom_minimum_size.x = 52
	lvl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lvl)
	var choices: Array = GameData.trait_choices(id, lv)
	for i in choices.size():
		if i > 0:
			var orl := UI.label("or", 13, UI.MUTED)
			orl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(orl)
		var t: Dictionary = choices[i]
		var pnl := PanelContainer.new()
		pnl.add_theme_stylebox_override("panel", UI.style(col.darkened(0.85), col.darkened(0.45), 8, 1, 8.0))
		pnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pnl)
		var v := UI.vbox(2)
		pnl.add_child(v)
		v.add_child(UI.label(t["name"], 15, col.lightened(0.25)))
		var d := UI.wrap_label(t["desc"], 13, Color(0.82, 0.84, 0.92))
		d.custom_minimum_size.x = 150
		v.add_child(d)
	return row


func _describe_stats(id: String, s: Dictionary) -> String:
	var unit: String = GameData.WEAPONS[id]["unit"]
	var parts: PackedStringArray = []
	for key in s:
		var v = s[key]
		match key:
			"count":
				parts.append("%d %s%s" % [v, unit, "s" if int(v) != 1 else ""])
			"cooldown":
				parts.append("%.2fs cooldown" % v)
			"duration", "stun":
				parts.append("%.1fs %s" % [v, key])
			_:
				parts.append("%s %s" % [GameData._num(float(v)), STAT_NAMES.get(key, key).to_lower()])
	return ", ".join(parts)


func _relic_total(id: String, copies: int) -> String:
	var rd: Dictionary = GameData.RELICS[id]
	var mods := {}
	GameData.add_mods(mods, rd["base"])
	GameData.add_mods(mods, rd["per"], copies)
	return GameData.describe_mods(mods)
