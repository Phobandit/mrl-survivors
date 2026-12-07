extends RefCounted
const UI = preload("res://scripts/ui/ui.gd")
## The character sheet (feedback 76): a header with the numbers that matter most, then Offence,
## Defence and Utility. Every stat is always shown; hovering a row lists where its value comes from
## (base, hero rank, and each source of mods). Used by the in-run C screen and the pause menu's
## page; Start Run's hero details use the same build with the hero's starting mods.
##
## `sources` = [{"name": String, "mods": Dictionary}, ...]; their sum is what derived the stats.

const NAME_W := 138.0
const VAL_W := 64.0

## [group, label, value formatter key, mod keys feeding it, only for projectile weapons]
const ROWS := [
	["Offence", "Damage", "might", ["might_pct"], false],
	["Offence", "Damage per hit", "flat_damage", ["flat_damage"], false],
	["Offence", "Crit chance", "crit_chance", ["crit_chance"], false],
	["Offence", "Crit damage", "crit_damage", ["crit_damage"], false],
	["Offence", "Attack Speed", "attack_speed", ["attack_speed"], false],
	["Offence", "Area", "area", ["area_pct"], false],
	["Offence", "Area Damage", "area_damage", ["area_damage_pct"], false],
	["Offence", "Projectile speed", "proj_speed", ["proj_speed_pct"], false],
	["Offence", "Chain chance", "chain_chance", ["chain_chance"], true],
	["Offence", "Fork chance", "fork_chance", ["fork_chance"], true],
	["Offence", "Extra pierce", "proj_pierce", ["proj_pierce"], true],
	["Offence", "Extra projectiles", "proj_amount", ["proj_amount", "amount"], true],
	["Offence", "Burn chance", "burn_chance", ["dot_chance", "burn_chance"], false],
	["Offence", "Burn damage", "burn_damage", ["dot_damage_pct", "burn_damage_pct"], false],
	["Offence", "Poison chance", "poison_chance", ["dot_chance", "poison_chance"], false],
	["Offence", "Poison damage", "poison_damage", ["dot_damage_pct", "poison_damage_pct"], false],
	["Offence", "Bleed chance", "bleed_chance", ["dot_chance", "bleed_chance"], false],
	["Offence", "Bleed damage", "bleed_damage", ["dot_damage_pct", "bleed_damage_pct"], false],
	["Defence", "Max HP", "max_hp", ["max_hp_flat", "max_hp_pct"], false],
	["Defence", "Armor", "armor", ["armor"], false],
	["Defence", "Damage reduction", "damage_reduction", ["damage_reduction"], false],
	["Defence", "Block chance", "block_chance", ["block_chance"], false],
	["Defence", "Regen (flat)", "regen", ["regen"], false],
	["Defence", "Regen (% of max HP)", "regen_pct", ["regen_pct"], false],
	["Defence", "Healing Power", "heal_mult", ["heal_pct"], false],
	["Defence", "Dodge cooldown", "dodge_cd", ["dodge_cd_pct"], false],
	["Defence", "Dodge distance", "dodge_dist", ["dodge_dist_pct"], false],
	["Utility", "Move speed", "speed", ["speed_flat", "speed_pct"], false],
	["Utility", "Pickup radius", "magnet", ["magnet_flat", "magnet_pct"], false],
	["Utility", "XP gain", "xp", ["xp_pct"], false],
	["Utility", "Crystal gain", "crystal", ["crystal_pct"], false],
	["Utility", "Status duration", "status_dur", ["stun_pct"], false],
	["Utility", "Power-up duration", "powerup", ["powerup_pct"], false],
]

static var last_group := "Offence"
const GROUP_COLORS := {"Offence": Color("ff8a6b"), "Defence": Color("7fb4ff"), "Utility": Color("8fe3a0")}


## Healing a second: flat regen plus the percent share of max HP, times Healing Power.
static func heal_per_second(stats: Dictionary) -> float:
	return (float(stats["regen"]) + float(stats["regen_pct"]) * float(stats["max_hp"])) * float(stats["heal_mult"])


## Max HP divided by what gets through damage reduction (armor is a flat cut per hit, so it is not in this).
static func effective_hp(stats: Dictionary) -> float:
	return float(stats["max_hp"]) / maxf(0.05, 1.0 - float(stats["damage_reduction"]))


static func value_text(key: String, stats: Dictionary) -> String:
	var s := stats
	match key:
		"might": return "%+d%%" % roundi((float(s["might"]) - 1.0) * 100.0)
		"flat_damage": return "%+d" % roundi(float(s["flat_damage"]))
		"crit_chance": return "%d%%" % roundi(float(s["crit_chance"]) * 100.0)
		"crit_damage": return "x%.2f" % float(s["crit_damage"])
		"attack_speed": return "%+d%%" % roundi((1.0 / float(s["interval"]) - 1.0) * 100.0)
		"area", "proj_speed", "status_dur", "powerup", "area_damage":
			return "%d%%" % roundi(float(s[key]) * 100.0)
		"xp", "crystal", "heal_mult":  # stored as a multiplier: show the bonus
			return "%+d%%" % roundi((float(s[key]) - 1.0) * 100.0)
		"chain_chance", "fork_chance", "damage_reduction", "block_chance":
			return "%d%%" % roundi(float(s[key]) * 100.0)
		"proj_pierce", "proj_amount":
			return "+%d" % int(s[key])
		"burn_chance", "poison_chance", "bleed_chance":
			return "%+d%%" % roundi(float(s[key]) * 100.0)
		"burn_damage", "poison_damage", "bleed_damage":
			return "%d%%" % roundi(float(s[key]) * 100.0)
		"max_hp": return "%d" % roundi(float(s["max_hp"]))
		"armor": return "%.1f" % float(s["armor"])
		"regen": return "%.2f/s" % float(s["regen"])
		"regen_pct": return "%.2f%%/s" % (float(s["regen_pct"]) * 100.0)
		"dodge_cd": return "%.2fs" % float(s["dodge_cd"])
		"dodge_dist": return "%d" % roundi(float(s["dodge_dist"]))
		"speed": return "%d" % roundi(float(s["speed"]))
		"magnet": return "%d" % roundi(float(s["magnet"]))
	return ""


## The whole sheet as one control. `title` is the hero's line ("Vixen - Level 9"); `projectile` shows
## the projectile-only rows.
static func build(title: String, hero: Dictionary, stats: Dictionary, sources: Array, projectile: bool, accent: Color = UI.GOLD) -> Control:
	var root := UI.vbox(8)
	root.add_child(UI.label(title, 22, accent, HORIZONTAL_ALIGNMENT_LEFT, 2))
	# Header: the numbers that matter most
	var head := GridContainer.new()
	head.columns = 5
	head.add_theme_constant_override("h_separation", 18)
	root.add_child(head)
	var big := [
		["Max HP", "%d" % roundi(float(stats["max_hp"])), "max_hp"],
		["Damage", value_text("might", stats), "might"],
		["Move speed", "%d" % roundi(float(stats["speed"])), "speed"],
		["Effective HP", "%d" % roundi(effective_hp(stats)), "damage_reduction"],
		["Healing/s", "%.1f" % heal_per_second(stats), "regen"],
	]
	for b in big:
		var cell := UI.vbox(0)
		cell.add_child(UI.label(b[0], 12, UI.MUTED))
		cell.add_child(UI.label(b[1], 22, Color.WHITE))
		head.add_child(cell)
	root.add_child(HSeparator.new())
	# One tab per group (remembered between openings)
	var groups := {}
	var tab_row := UI.hbox(6)
	root.add_child(tab_row)
	var tab_buttons := {}
	var show_group := func(which: String):
		last_group = which
		for g in groups:
			groups[g].visible = (g == which)
			tab_buttons[g].self_modulate = Color.WHITE if g == which else Color(0.55, 0.55, 0.65)
	for g in ["Offence", "Defence", "Utility"]:
		var tb := UI.button(g, 16, GROUP_COLORS[g].darkened(0.55))
		tb.custom_minimum_size = Vector2(130, 34)
		tb.pressed.connect(func(): show_group.call(g))
		tab_row.add_child(tb)
		tab_buttons[g] = tb
		var grid := GridContainer.new()
		grid.columns = 2  # two stats side by side
		grid.add_theme_constant_override("h_separation", 26)
		grid.add_theme_constant_override("v_separation", 3)
		root.add_child(grid)
		groups[g] = grid
	for r in ROWS:
		if r[4] and not projectile:
			continue
		groups[r[0]].add_child(_row(r, hero, stats, sources))
	show_group.call(last_group)
	return root


static func _row(r: Array, hero: Dictionary, stats: Dictionary, sources: Array) -> Control:
	var row := SheetRow.new()
	row.label_text = r[1]
	row.value = value_text(r[2], stats)
	row.keys = r[3]
	row.sources = sources
	row.hero = hero
	row.base_line = _base_line(r[2], hero)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.tooltip_text = " "
	row.add_theme_constant_override("separation", 8)
	var name := UI.label(r[1], 14, UI.MUTED)
	name.custom_minimum_size.x = NAME_W
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name)
	var val := UI.label(row.value, 14, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	val.custom_minimum_size.x = VAL_W
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(val)
	return row


static func _base_line(key: String, hero: Dictionary) -> String:
	match key:
		"max_hp": return Loc.t("Hero base: %d") % int(hero["hp"])
		"speed": return Loc.t("Hero base: %d") % int(hero["speed"])
		"crit_chance": return Loc.t("Base: %d%%") % roundi(GameData.BASE_CRIT_CHANCE * 100.0)
		"crit_damage": return Loc.t("Base: x%.2f") % GameData.BASE_CRIT_DAMAGE
		"dodge_cd": return Loc.t("Base: %.2fs") % GameData.DODGE_COOLDOWN
		"dodge_dist": return Loc.t("Base: %d") % roundi(GameData.DODGE_DISTANCE)
		"magnet": return Loc.t("Base: %d") % roundi(GameData.PLAYER_BASE_MAGNET)
	return ""


## One stat line; its tooltip lists the base and every source that touches the stat.
class SheetRow extends HBoxContainer:
	var label_text := ""
	var value := ""
	var keys: Array = []
	var sources: Array = []
	var hero: Dictionary = {}
	var base_line := ""

	func _make_custom_tooltip(_for_text: String) -> Object:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", UI.style(Color("14102a"), UI.GOLD, 8, 2, 10.0))
		var v := UI.vbox(3)
		box.add_child(v)
		v.add_child(UI.label("%s   %s" % [Loc.t(label_text), value], 16, UI.GOLD))
		if base_line != "":
			v.add_child(UI.label(base_line, 13, UI.MUTED))
		var any := false
		for src in sources:
			var part := {}
			for k in keys:
				if src["mods"].has(k) and not is_zero_approx(float(src["mods"][k])):
					part[k] = src["mods"][k]
			if part.is_empty():
				continue
			any = true
			var line := UI.wrap_label("%s:  %s" % [Loc.t(String(src["name"])), GameData.describe_mods(part)], 13, Color(0.85, 0.86, 0.92))
			line.custom_minimum_size.x = 300
			v.add_child(line)
		if not any and base_line == "":
			v.add_child(UI.label(Loc.t("Nothing adds to this yet."), 13, UI.MUTED))
		return box
