extends VBoxContainer
## Royal Parlor > Featured: one banner shown large with hero art (FEATURED), and a row of
## other banners below; clicking one opens its summon tab with it selected.

const PS = preload("res://scripts/ui/pc/parlor/parlor_style.gd")
const UI = preload("res://scripts/ui/ui.gd")

## What the Featured tab shows. "banner": a GameData.BANNERS id; "art": a hero id whose art
## stands beside it; "more": banners in the row below (ones whose category is off are skipped).
const FEATURED := {
	"banner": "hero_legend",
	"art": "vixen",
	"more": ["hero_common", "hero_rare", "equip_legend", "equip_common"],
}
const MORE_COUNT := 3

var win


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	add_child(PS.header(Loc.t("Featured"), Loc.t("The spotlight banner, and quick links to the others")))

	var feat := PanelContainer.new()
	var fs := PS.box(PS.FEATURE, PS.FEATURE_BORDER, 14, 1, 0.0)
	feat.add_theme_stylebox_override("panel", fs)
	feat.custom_minimum_size.y = 312
	feat.clip_contents = true
	add_child(feat)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	feat.add_child(row)
	var m := UI.margin(22)
	m.add_theme_constant_override("margin_left", 26)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(m)
	m.add_child(win.banner_detail(FEATURED["banner"], GameData.BANNERS[FEATURED["banner"]]["pool"]))
	row.add_child(_art(String(FEATURED["art"])))

	var more_head := UI.hbox(8)
	add_child(more_head)
	var t := UI.label("Always available", 15, PS.TEXT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	more_head.add_child(t)
	var grid := GridContainer.new()
	grid.columns = MORE_COUNT
	grid.add_theme_constant_override("h_separation", 12)
	add_child(grid)
	var shown := 0
	for id in FEATURED["more"]:
		if shown >= MORE_COUNT or not GameData.BANNERS[id]["pool"] in GameData.banner_categories():
			continue
		grid.add_child(_banner_tile(id))
		shown += 1


## The featured hero standing on a soft disc, at the panel's right.
func _art(hero_id: String) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(340, 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hd: Dictionary = GameData.HEROES.get(hero_id, {})
	var col: Color = hd.get("color", PS.ACCENT)
	box.draw.connect(func():
		box.draw_circle(Vector2(box.size.x * 0.5, box.size.y * 0.5), 140, Color(col.darkened(0.55), 0.85))
		box.draw_circle(Vector2(box.size.x * 0.5, box.size.y * 0.5), 100, Color(col.darkened(0.4), 0.5)))
	var tex := GameData.hero_sprite(hero_id)
	if tex != null:
		var art := TextureRect.new()
		art.texture = tex
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_top = -8
		art.offset_bottom = 8
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(art)
	else:
		var p := preload("res://scripts/ui/hero_portrait.gd").new()
		p.hero_id = hero_id
		p.color = col
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		p.offset_top = 40
		p.offset_bottom = -20
		box.add_child(p)
	return box


## A small banner card: tier tile, name, odds, cost. Opens its summon tab.
func _banner_tile(id: String) -> Button:
	var b: Dictionary = GameData.BANNERS[id]
	var tier := int(b["tier"])
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 76)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal", PS.box(PS.CARD, PS.BORDER, 12, 1))
	btn.add_theme_stylebox_override("hover", PS.box(PS.CARD_HOVER, PS.ACCENT, 12, 1))
	btn.add_theme_stylebox_override("pressed", PS.box(PS.SELECTED, PS.ACCENT, 12, 1))
	btn.add_theme_stylebox_override("focus", PS.box(Color(0, 0, 0, 0), Color(1, 1, 1, 0.7), 12, 1))
	btn.pressed.connect(func():
		Sfx.play("click")
		win.show_tab(String(b["pool"]), id))
	btn.mouse_entered.connect(func(): Sfx.play("hover"))
	var h := UI.hbox(12)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -12
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(h)
	var tile := UI.label(GameData.RARITY_NAMES[tier], 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	tile.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tile.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tile.custom_minimum_size = Vector2(44, 44)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override("normal", PS.box(GameData.BANNER_TIER_COLORS[tier], Color(0, 0, 0, 0), 10))
	h.add_child(tile)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	# Short name ("Legendary Equipment"): the full "... Banner" name doesn't fit a third of the row
	var short := {"hero": "%s Hero", "equipment": "%s Equipment", "relic": "%s Mystery Box"}
	var n := UI.label(Loc.t(short[b["pool"]]) % GameData.BANNER_TIER_NAMES[tier], 13, PS.TEXT)
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	btn.tooltip_text = b["name"]  # the full name on hover
	n.clip_text = true
	v.add_child(n)
	var r: Array = b["rates"]
	var odds := UI.label("SSR %d%% · SR %d%%" % [roundi(r[2] * 100), roundi(r[1] * 100)], 12, PS.MUTED)
	odds.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(odds)
	var cost := UI.currency_chip(b["currency"], str(b["cost"]), 13)
	cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(cost)
	return btn
