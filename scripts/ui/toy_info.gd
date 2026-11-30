extends RefCounted
## A toy's numbers for detail panels and tooltips (the toys are internally "relics": GameData.RELICS,
## Meta.relics). Moved out of the Armory's old Relics tab so the PC Collection app and the summon
## screens share one version.

const UI = preload("res://scripts/ui/ui.gd")


## "Doll", "Figure" or "Merch" for a toy id (its rarity's tier).
static func tier_name(id: String) -> String:
	return GameData.TOY_TIER_NAMES[int(GameData.RELICS[id]["rarity"])]


## Every bonus a toy gives at `copies` copies (its once-owned bonus plus copies x per copy).
static func total(id: String, copies: int) -> String:
	var rd: Dictionary = GameData.RELICS[id]
	var mods := {}
	GameData.add_mods(mods, rd["base"])
	GameData.add_mods(mods, rd["per"], copies)
	return GameData.describe_mods(mods)


## The Mystery Boxes that can hold this toy, with its rarity's odds in each:
## "Common 3%  Rare 8%  Legendary 35%"
static func drop_text(id: String) -> String:
	var rarity := int(GameData.RELICS[id]["rarity"])
	var odds: PackedStringArray = []
	for bid in GameData.BANNER_ORDER["relic"]:
		var bd: Dictionary = GameData.BANNERS[bid]
		odds.append("%s %d%%" % [GameData.BANNER_TIER_NAMES[bd["tier"]], roundi(float(bd["rates"][rarity]) * 100.0)])
	var text := "  ".join(odds)
	if rarity == 2:
		text += "  " + Loc.t("(and the Starlight Mystery Box)")
	return text


## [label, value] rows: per copy, once owned, current, next copy, at max, where it drops.
static func rows(id: String) -> Array:
	var rd: Dictionary = GameData.RELICS[id]
	var rarity := int(rd["rarity"])
	var copies := int(Meta.relics.get(id, 0))
	var base: Dictionary = rd["base"]
	var per: Dictionary = rd["per"]
	var out: Array = []
	out.append([Loc.t("Per copy"), GameData.describe_mods(per)])
	if not base.is_empty():
		out.append([Loc.t("Once owned"), GameData.describe_mods(base)])
	out.append([Loc.t("Current bonus"), total(id, copies) if copies > 0 else Loc.t("None")])
	if copies == 0:
		out.append([Loc.t("First copy"), total(id, 1)])
	elif copies < GameData.MAX_RELIC_COPIES:
		out.append([Loc.t("Next copy"), GameData.describe_mods(per)])
	else:
		out.append([Loc.t("Next copy"), Loc.t("Maxed: refunds %d crystals") % GameData.OVERFLOW_REFUND[rarity]])
	out.append([Loc.t("At %d copies") % GameData.MAX_RELIC_COPIES, total(id, GameData.MAX_RELIC_COPIES)])
	out.append([Loc.t("Found in"), drop_text(id)])
	return out


## The rows as a two-column grid (labels muted, values wrapped at value_width).
static func rows_grid(id: String, font_size: int = 15, value_width: float = 300.0) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 6)
	for row in rows(id):
		var key := UI.label(row[0], font_size, UI.MUTED)
		key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		g.add_child(key)
		var value := UI.wrap_label(row[1], font_size, Color.WHITE)
		value.custom_minimum_size.x = value_width
		g.add_child(value)
	return g
