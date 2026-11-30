extends VBoxContainer
## Royal Parlor > Rates & History: every open banner's odds, cost and 10x guarantee, and the
## summons made this session (parlor_window.gd history, newest first; not saved yet).

const PS = preload("res://scripts/ui/pc/parlor/parlor_style.gd")
const UI = preload("res://scripts/ui/ui.gd")

var win


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	add_child(PS.header(Loc.t("Rates & History"), Loc.t("The odds of every banner, and your recent summons")))
	var cols := UI.hbox(16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(cols)

	var rates := PS.panel(PS.CARD, PS.BORDER, 12, 14.0)
	rates.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(rates)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	var rv := UI.vbox(14)
	rates.add_child(rv)
	rv.add_child(grid)
	for h in ["Banner", "SSR", "SR", "R", "Cost"]:
		grid.add_child(UI.label(h, 12, PS.MUTED))
	for pool in GameData.banner_categories():
		for id in GameData.BANNER_ORDER[pool]:
			var b: Dictionary = GameData.BANNERS[id]
			grid.add_child(UI.label(b["name"], 13, PS.TEXT))
			for r in [2, 1, 0]:
				var pct := UI.label("%d%%" % roundi(float(b["rates"][r]) * 100.0), 13, GameData.RARITY_COLORS[r])
				pct.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				grid.add_child(pct)
			grid.add_child(UI.currency_chip(b["currency"], str(b["cost"]), 13))
	var note := UI.wrap_label(Loc.t("Every 10x summon guarantees its banner's best tier: SR or better on Common and Rare banners, an SSR on Legendary ones."), 12, PS.MUTED)
	note.custom_minimum_size.x = 400
	rv.add_child(note)

	var hist := PS.panel(PS.CARD, PS.BORDER, 12, 14.0)
	hist.custom_minimum_size.x = 320
	cols.add_child(hist)
	var hv := UI.vbox(6)
	hist.add_child(hv)
	hv.add_child(UI.label("Recent summons", 15, PS.TEXT))
	if win.get_script().history.is_empty():
		hv.add_child(UI.wrap_label("Nothing yet this session.", 13, PS.MUTED))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hv.add_child(scroll)
	var list := UI.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for e in win.get_script().history:
		var title := String(GameData.STARLIGHT[e["pool"]]["name"]) if e["banner"] == "starlight" else String(GameData.BANNERS[e["banner"]]["name"])
		var top := UI.hbox(6)
		list.add_child(top)
		var t := UI.label(title, 13, PS.TEXT)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		top.add_child(t)
		top.add_child(UI.label(e["time"], 12, PS.MUTED))
		var names := HFlowContainer.new()
		names.add_theme_constant_override("h_separation", 8)
		list.add_child(names)
		for r in e["results"]:
			if int(r["rarity"]) == 0 and e["results"].size() > 1:
				continue  # keep 10x entries short: SR and SSR only
			var n := UI.label(r["name"], 12, GameData.RARITY_COLORS[int(r["rarity"])])
			n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			names.add_child(n)
