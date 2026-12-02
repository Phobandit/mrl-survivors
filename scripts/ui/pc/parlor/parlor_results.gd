extends VBoxContainer
## Royal Parlor summon results: a card per result (rarity frame, NEW / rank / maxed state),
## revealed one by one, then the Starlight gained, Done (back to the tab) and Summon again.
## Hover a card for details (equipment affixes, toy effects).

const PS = preload("res://scripts/ui/pc/parlor/parlor_style.gd")
const UI = preload("res://scripts/ui/ui.gd")
const Portrait = preload("res://scripts/ui/hero_portrait.gd")
const RelicIcon = preload("res://scripts/ui/relic_icon.gd")
const EquipIcon = preload("res://scripts/ui/equipment_icon.gd")
const ToyInfo = preload("res://scripts/ui/toy_info.gd")
const REVEAL_STEP := 0.09

var win
var results: Array = []
var banner_id := ""
var pool := "hero"
var count := 1
var meter_before := 0
var cards: Array = []


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	var title: String = GameData.STARLIGHT[pool]["name"] if banner_id == "starlight" else GameData.BANNERS[banner_id]["name"]
	var tally := [0, 0, 0]
	for r in results:
		tally[int(r["rarity"])] += 1
	var parts: PackedStringArray = [(Loc.t("%dx opening") if pool == "relic" else Loc.t("%dx summon")) % results.size()]
	for i in [2, 1, 0]:
		if tally[i] > 0:
			parts.append("%d %s" % [tally[i], GameData.RARITY_NAMES[i]])
	# The usual page header, so the wallet stays in the top right while summoning
	var head := PS.header(title, "  ·  ".join(parts))
	add_child(head)
	head.get_child(0).get_child(1).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(center)
	var grid := GridContainer.new()
	grid.columns = mini(5, results.size())
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	center.add_child(grid)
	for i in results.size():
		var c := _card(results[i])
		grid.add_child(c)
		cards.append(c)
		_reveal(c, i * REVEAL_STEP, int(results[i]["rarity"]))

	var bar := UI.hbox(14)
	add_child(bar)
	if pool != "equipment":
		var after := Meta.starlight_value(pool)
		var meter := PS.starlight_bar(after, 320)
		if after != meter_before:
			meter.get_child(0).get_child(0).text = Loc.t("Starlight +%d") % (after - meter_before)
		bar.add_child(meter)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	var done := UI.button("Done", 16, Color("555c78"))
	done.custom_minimum_size = Vector2(150, 50)
	done.pressed.connect(func():
		win.show_tab(win.tab)
		Tutorial.notify("parlor_results_done"))
	Tutorial.tag(done, "parlor_done")
	bar.add_child(done)
	if banner_id != "starlight":
		var b: Dictionary = GameData.BANNERS[banner_id]
		var again := PS.pull_button(Loc.t(PS.pull_verb(pool) + " x%d again") % count, GameData.currency_text(b["currency"], int(b["cost"]) * count), Color("b0852b") if count == 10 else Color("3a6fd8"), 240)
		again.disabled = not Meta.can_pull(banner_id, count)
		again.pressed.connect(func(): win.summon(banner_id, count))
		bar.add_child(again)
		again.call_deferred("grab_focus")
	else:
		done.call_deferred("grab_focus")


## One result card.
func _card(r: Dictionary) -> PanelContainer:
	var rarity := int(r["rarity"])
	var col: Color = GameData.RARITY_COLORS[rarity]
	var card: PanelContainer = ToyCard.new() if r["kind"] == "relic" else PanelContainer.new()
	var s := PS.box(PS.CARD, col, 12, 3 if rarity == 2 else 2, 8.0)
	if rarity == 2:
		s.shadow_color = Color(col, 0.45)
		s.shadow_size = 12
	elif rarity == 1:
		s.shadow_color = Color(col, 0.25)
		s.shadow_size = 6
	card.add_theme_stylebox_override("panel", s)
	card.custom_minimum_size = Vector2(152, 160)  # 5 across fit beside the tab list
	card.focus_mode = Control.FOCUS_ALL
	var v := UI.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	var top := UI.hbox(4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	if bool(r.get("is_new", false)) and r["kind"] != "equipment":
		top.add_child(PS.tag(Loc.t("NEW"), PS.RED, Color.WHITE, 10))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	var rl := UI.label(GameData.RARITY_NAMES[rarity], 13, col)
	rl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	top.add_child(rl)

	var pic: Control
	match String(r["kind"]):
		"hero":
			pic = Portrait.new()
			pic.hero_id = r["id"]
			pic.color = GameData.HEROES[r["id"]]["color"]
		"relic":
			pic = RelicIcon.new()
			pic.relic_id = r["id"]
			card.tooltip_text = GameData.RELICS[r["id"]]["name"]  # non-empty: ToyCard draws the real tooltip
			card.set("toy_id", r["id"])
		_:
			pic = EquipIcon.new()
			pic.show_item(r["item"])
			card.tooltip_text = _item_tooltip(r["item"])
	pic.custom_minimum_size = Vector2(0, 92 if r["kind"] == "relic" else 76)  # toys need room for their art
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)
	# Toy names run long ("Chronelle, the Clockwork Maiden"): up to two lines, then "..."
	var n := UI.wrap_label(win.result_name(r), 13, PS.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.max_lines_visible = 2
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.custom_minimum_size.x = 134
	v.add_child(n)
	var status := _status(r)
	v.add_child(UI.label(status[0], 12, status[1], HORIZONTAL_ALIGNMENT_CENTER))
	return card


## [text, color] under a card: new, copy count, maxed refund, Starlight gained, or the slot.
func _status(r: Dictionary) -> Array:
	if r["kind"] == "equipment":
		return [GameData.EQUIP_SLOT_NAMES[r["item"]["slot"]], Color("9fe8a0")]
	if int(r.get("refund", 0)) > 0:
		var t := Loc.t("Maxed  +%d") % r["refund"]
		if int(r.get("fill", 0)) > 0:
			t += "  ·  " + Loc.t("+%d Starlight") % r["fill"]
		return [t, Color("ff8ee6")]
	if bool(r.get("is_new", false)):
		return [Loc.t("New!"), Color("ffb4b4")]
	return [Loc.t("Copy %d/%d") % [r["copies"], GameData.max_copies(r["kind"])], PS.MUTED]


func _item_tooltip(it: Dictionary) -> String:
	var lines: PackedStringArray = [GameData.equipment_name(it)]
	for aid in GameData.affixes_by_strength(it):
		lines.append(GameData.describe_affix(aid, float(it["affixes"][aid])))
	if String(it["unique"]) != "":
		var u: Dictionary = GameData.EQUIPMENT_UNIQUES[it["unique"]]
		lines.append(Loc.t("Unique: %s") % u["name"])
		lines.append(u["desc"])
	return "\n".join(lines)


## Flips a card in after `delay`: fade and pop, with its rarity's reveal sound; SSR flashes.
func _reveal(card: Control, delay: float, rarity: int) -> void:
	card.modulate = Color(1, 1, 1, 0)
	card.pivot_offset = card.custom_minimum_size / 2.0
	card.scale = Vector2(0.6, 0.6)
	var tw := card.create_tween()
	tw.tween_interval(delay + 0.3)
	tw.tween_callback(Sfx.play.bind(["reveal_r", "reveal_sr", "reveal_ssr"][rarity]))
	tw.tween_property(card, "modulate", Color(1, 1, 1, 1), 0.2)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if rarity == 2:
		tw.tween_property(card, "modulate", Color(1.7, 1.55, 1.0, 1), 0.15)
		tw.tween_property(card, "modulate", Color(1, 1, 1, 1), 0.35)


## A toy's result card: hovering it shows the toy's numbers (the Collection app's rows).
class ToyCard extends PanelContainer:
	var toy_id := ""

	func _make_custom_tooltip(_for_text: String) -> Object:
		var rd: Dictionary = GameData.RELICS[toy_id]
		var rarity := int(rd["rarity"])
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", PS.box(Color("14102a"), GameData.RARITY_COLORS[rarity], 8, 2, 10.0))
		var v := UI.vbox(4)
		box.add_child(v)
		v.add_child(UI.label(rd["name"], 16, GameData.RARITY_COLORS[rarity]))
		v.add_child(UI.label("%s  ·  %s" % [ToyInfo.tier_name(toy_id), GameData.RARITY_NAMES[rarity]], 12, UI.MUTED))
		var d := UI.wrap_label(rd["desc"], 12, PS.MUTED)
		d.custom_minimum_size.x = 260
		v.add_child(d)
		v.add_child(ToyInfo.rows_grid(toy_id, 12, 190.0))
		return box
