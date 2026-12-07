extends "res://scripts/ui/pc/pc_window.gd"
## Glossary (PC desktop app): reference pages for the game's rules. Two sections: Weapons (each gun's stats, full upgrade path, traits, event traits and your lifetime
## records with it) and Status effects (every effect and how elites and bosses take it, from
## GameData.STATUSES). The nav list's first button opens the status page, then one per weapon.

const PS = preload("res://scripts/ui/pc/parlor/parlor_style.gd")
const WeaponIcon = preload("res://scripts/ui/weapon_icon.gd")
const SIZE := Vector2(1040, 520)
const STAT_NAMES := {"damage": "Damage", "count": "", "interval": "Attack interval", "pierce": "Pierce", "radius": "Radius",
	"speed": "Speed", "length": "Length", "width": "Width", "duration": "Duration", "stun": "Stun"}

var viewing_weapon := ""
var nav_buttons := {}   # weapon id -> Button
var detail: VBoxContainer
var detail_scroll: ScrollContainer


func _init() -> void:
	title = "Glossary"
	content_margin = 0
	viewing_weapon = GameData.WEAPONS.keys()[0]


func _build() -> void:
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	root.custom_minimum_size = SIZE
	content.add_child(root)
	# Left: the weapon list
	var nav := PanelContainer.new()
	nav.add_theme_stylebox_override("panel", PS.box(PS.NAV, Color(0, 0, 0, 0), 0, 0, 10.0))
	nav.custom_minimum_size.x = 230
	root.add_child(nav)
	var nv := UI.vbox(6)
	nav.add_child(nv)
	nv.add_child(UI.label(Loc.t("Rules"), 13, PS.FAINT))
	nv.add_child(_status_button())
	nv.add_child(UI.label(Loc.t("Weapons   %d") % GameData.WEAPONS.size(), 13, PS.FAINT))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nv.add_child(sc)
	var list := UI.vbox(4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	for id in GameData.WEAPONS:
		list.add_child(_nav_button(id))
	# Right: the detail
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", PS.box(PS.BG, Color(0, 0, 0, 0), 0, 0, 18.0))
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(right)
	detail_scroll = ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(detail_scroll)
	detail = UI.vbox(8)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(detail)
	_show(viewing_weapon)


func _status_button() -> Button:
	var b := UI.button(Loc.t("Status effects"), 15, Color.GRAY)
	b.custom_minimum_size = Vector2(0, 40)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func(): _show("status"))
	nav_buttons["status"] = b
	return b


func _nav_button(id: String) -> Button:
	var b := UI.button("", 15, Color.GRAY)
	b.custom_minimum_size = Vector2(0, 46)
	b.focus_mode = Control.FOCUS_ALL
	var row := UI.hbox(10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var icon := WeaponIcon.new()
	icon.weapon_id = id
	icon.custom_minimum_size = Vector2(34, 34)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var n := UI.label(GameData.WEAPONS[id]["name"], 15, PS.TEXT)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(n)
	b.pressed.connect(func(): _show(id))
	nav_buttons[id] = b
	return b


func _show(id: String) -> void:
	viewing_weapon = id
	for wid in nav_buttons:
		var b: Button = nav_buttons[wid]
		var on: bool = wid == id
		b.add_theme_stylebox_override("normal", PS.box(PS.SELECTED if on else Color(0, 0, 0, 0), PS.ACCENT if on else Color(0, 0, 0, 0), 10, 1 if on else 0, 0.0))
		b.add_theme_stylebox_override("hover", PS.box(PS.SELECTED if on else PS.CARD_HOVER, PS.ACCENT if on else Color(0, 0, 0, 0), 10, 1 if on else 0, 0.0))
	for c in detail.get_children():
		c.queue_free()
	if id == "status":
		_status_detail()
	else:
		_weapon_detail(id)
	detail_scroll.scroll_vertical = 0


# --- Status effects page (GameData.STATUSES) -----------------------------------------------------

func _status_detail() -> void:
	detail.add_child(UI.label(Loc.t("Status effects"), 32, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 4))
	detail.add_child(UI.wrap_label(Loc.t("Every effect your weapons can put on enemies. Timed effects last longer with the Status Duration stat (Chill is a meter, so it doesn't). Elites and bosses take some of them differently: it is listed under each."), 15, Color(0.88, 0.9, 0.97)))
	for kind in GameData.STATUS_KINDS:
		detail.add_child(HSeparator.new())
		detail.add_child(UI.label(Loc.t(kind), 20, UI.GOLD))
		for id in GameData.STATUSES:
			var st: Dictionary = GameData.STATUSES[id]
			if st["kind"] == kind:
				detail.add_child(_status_card(id, st))


func _status_card(id: String, st: Dictionary) -> PanelContainer:
	var col: Color = st["color"]
	var card := PS.panel(PS.CARD, col.darkened(0.35), 10, 10.0)
	var v := UI.vbox(3)
	card.add_child(v)
	v.add_child(UI.label(Loc.t(st["name"]), 18, col.lightened(0.25)))
	var text: String = Loc.t(st["desc"])
	if st.has("args"):
		text = text % st["args"]
	v.add_child(UI.wrap_label(text, 14, Color(0.9, 0.92, 0.98)))
	var parts: PackedStringArray = []
	for who in ["elite", "boss"]:
		var row: Dictionary = st["resist"].get(who, {})
		var bits: PackedStringArray = []
		if row.has("time"):
			bits.append(Loc.t("lasts %d%% as long") % roundi(float(row["time"]) * 100.0))
		if row.has("power"):
			bits.append(Loc.t("is %d%% as strong") % roundi(float(row["power"]) * 100.0))
		if row.has("meter"):
			bits.append(Loc.t("needs %d%% of the meter") % roundi(float(row["meter"]) * 100.0))
		if not bits.is_empty():
			parts.append((Loc.t("Elites and champions: ") if who == "elite" else Loc.t("Bosses: ")) + Loc.t(", ").join(bits))
	if not parts.is_empty():
		v.add_child(UI.wrap_label("    ".join(parts), 13, PS.MUTED))
	var leaders: Array = GameData.weapons_leading(id)
	if not leaders.is_empty():
		var names: PackedStringArray = []
		for n in leaders:
			names.append(Loc.t(n))
		v.add_child(UI.wrap_label(Loc.t("Led by: ") + Loc.t(", ").join(names), 13, Color("9fe8a0")))
	return card


# --- Weapon page ---------------------------------------------------

func _starter_heroes(wid: String) -> Array:
	var names: Array = []
	for hid in GameData.hero_ids():
		if GameData.HEROES[hid]["weapon"] == wid:
			names.append(GameData.HEROES[hid]["name"])
	return names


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

	var max_lv := GameData.WEAPON_MAX_LEVEL
	for lv in [1, max_lv]:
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
	detail.add_child(UI.wrap_label("Weapon levels come from elites, not level-ups: an elite's chest offers a weapon level. Outposts can give a new weapon, and Garrisons give weapon traits.", 13, UI.MUTED))
	for lv in range(2, max_lv + 1):
		var row := UI.hbox(12)
		var lvl := UI.label(Loc.t("Lv %d") % lv, 14, UI.MUTED)
		lvl.custom_minimum_size.x = 52
		row.add_child(lvl)
		row.add_child(UI.label(GameData.describe_step(id, GameData.step_for_level(id, lv)), 14, Color.WHITE))
		detail.add_child(row)
	detail.add_child(UI.label("Weapon traits", 20, UI.GOLD))
	detail.add_child(UI.wrap_label(Loc.t("Traits come in tiers, taken in order: pick one of the three, for the rest of the run. Level-ups never give traits: a cleared Garrison leaves a Trait Chest with a Weapon Trait pick."), 13, UI.MUTED))
	for tier in GameData.trait_tiers(id):
		detail.add_child(_trait_fork(id, tier, col))
		var pk := GameData.tier_package(id, tier)
		if not pk.is_empty():  # weapon rewards: every trait of the tier also carries these stats
			var pk_row := UI.hbox(6)
			var pad := Control.new()
			pad.custom_minimum_size.x = 52
			pk_row.add_child(pad)
			pk_row.add_child(UI.label(Loc.t("Any pick also gives:  %s") % GameData.describe_step(id, pk), 13, Color("9fe8a0")))
			detail.add_child(pk_row)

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


## One trait tier: its options side by side.
func _trait_fork(id: String, tier: int, col: Color) -> Control:
	var row := UI.hbox(6)
	var lvl := UI.label(Loc.t("Tier %d") % (tier + 1), 14, UI.GOLD)
	lvl.custom_minimum_size.x = 52
	lvl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lvl)
	var choices: Array = GameData.tier_choices(id, tier)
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
			"pierce":  # stored as enemies hit; shown as enemies passed through (none: not shown)
				if int(v) > 1:
					parts.append("%d %s" % [int(v) - 1, Loc.t("Pierce") if Loc.is_cjk() else "pierce"])
			_:
				parts.append("%s %s" % [GameData._num(float(v)), Loc.t(STAT_NAMES.get(key, key)) if Loc.is_cjk() else STAT_NAMES.get(key, key).to_lower()])
	return ", ".join(parts)
