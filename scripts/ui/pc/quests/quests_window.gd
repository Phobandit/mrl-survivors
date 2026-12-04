extends "res://scripts/ui/pc/pc_window.gd"
## Quests (PC desktop app; feedback 2026-12-01): a gacha-style quest board with three tabs:
## Daily, Weekly and Challenges. PLACEHOLDER: no quests exist yet, so each tab shows its
## activity track (empty, with its reward chests) and a "Coming Soon!" card instead of a list.
## When quests are designed, fill TABS' lists and replace _coming_soon() with the quest rows.
## The Challenges tab already lists the hero challenges (GameData.HERO_CHALLENGES), each of which unlocks a hero trait.

const PS = preload("res://scripts/ui/pc/parlor/parlor_style.gd")
const SIZE := Vector2(940, 500)
const GOLD := Color("ffd36b")

# The tabs: name, page title, what it is, when it refreshes, how many reward chests its track
# has, and the placeholder line shown until quests exist.
const TABS := [
	{"id": "daily", "name": "Daily", "title": "Daily Quests", "glyph": "D", "desc": "Quick goals for today's runs", "reset": "Refreshes every day", "chests": 5,
		"soon": "Daily quests will appear here. Finish them in your runs to fill the Activity track and earn rewards."},
	{"id": "weekly", "name": "Weekly", "title": "Weekly Quests", "glyph": "W", "desc": "Bigger goals for the whole week", "reset": "Refreshes every Monday", "chests": 4,
		"soon": "Weekly quests will appear here. Finish them over the week to fill the Activity track and earn rewards."},
	{"id": "challenges", "name": "Challenges", "title": "Challenges", "glyph": "C", "desc": "One-time feats that never reset", "reset": "Never refreshes", "chests": 3,
		"soon": "Challenges will appear here. Each one is a feat you complete once, for a bigger reward."},
]

var tab := "daily"
var nav_buttons := {}   # tab id -> Button
var page: VBoxContainer


func _init() -> void:
	title = "Quests"
	content_margin = 0


func _build() -> void:
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	root.custom_minimum_size = SIZE
	content.add_child(root)
	# Left: the tab list
	var nav := PanelContainer.new()
	nav.add_theme_stylebox_override("panel", PS.box(PS.NAV, Color(0, 0, 0, 0), 0, 0, 12.0))
	nav.custom_minimum_size.x = 220
	root.add_child(nav)
	var nv := UI.vbox(6)
	nav.add_child(nv)
	nv.add_child(UI.label("Quest Board", 13, PS.FAINT))
	for t in TABS:
		var b := UI.button("", 15, PS.ACCENT)
		b.custom_minimum_size = Vector2(196, 52)
		b.focus_mode = Control.FOCUS_ALL
		var row := UI.hbox(10)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		var g := UI.label(t["glyph"], 15, PS.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		g.custom_minimum_size = Vector2(28, 28)
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		g.add_theme_stylebox_override("normal", PS.box(Color("2b2452"), Color(0, 0, 0, 0), 7, 0, 0.0))
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(g)
		var tv := UI.vbox(0)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tv)
		tv.add_child(UI.label(t["name"], 15, PS.TEXT))
		var sub := UI.label(t["reset"], 11, PS.FAINT)
		tv.add_child(sub)
		for l in tv.get_children():
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var id: String = t["id"]
		b.pressed.connect(func(): show_tab(id))
		nv.add_child(b)
		nav_buttons[id] = b
	# Right: the page
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", PS.box(PS.BG, Color(0, 0, 0, 0), 0, 0, 22.0))
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(right)
	page = UI.vbox(16)
	right.add_child(page)
	show_tab(tab)
	Tutorial.notify("quests_opened")


func show_tab(id: String) -> void:
	tab = id
	for t in nav_buttons:
		var on: bool = t == id
		var b: Button = nav_buttons[t]
		b.add_theme_stylebox_override("normal", PS.box(PS.SELECTED if on else Color(0, 0, 0, 0), PS.ACCENT if on else Color(0, 0, 0, 0), 10, 1 if on else 0, 0.0))
		b.add_theme_stylebox_override("hover", PS.box(PS.SELECTED if on else PS.CARD_HOVER, PS.ACCENT if on else Color(0, 0, 0, 0), 10, 1 if on else 0, 0.0))
	for c in page.get_children():
		c.queue_free()
	var t: Dictionary = TABS.filter(func(x): return x["id"] == id)[0]
	page.add_child(PS.header(t["title"], t["desc"], false))
	page.add_child(_track(t))
	page.add_child(_challenge_list() if id == "challenges" else _coming_soon(t))


## The activity track: points from finished quests fill it and open its chests (all empty
## for now, so it shows at 0 with every chest shut).
func _track(t: Dictionary) -> PanelContainer:
	var p := PS.panel(PS.CARD, PS.BORDER, 12, 14.0)
	var v := UI.vbox(10)
	p.add_child(v)
	var top := UI.hbox(8)
	v.add_child(top)
	var cap := UI.label("Activity", 14, PS.TEXT)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(cap)
	top.add_child(UI.label(t["reset"], 12, PS.FAINT))
	var bar := ProgressBar.new()
	bar.max_value = 100
	bar.value = 0
	bar.show_percentage = false
	bar.custom_minimum_size.y = 10
	bar.add_theme_stylebox_override("background", PS.box(Color("191433"), Color(0, 0, 0, 0), 5))
	bar.add_theme_stylebox_override("fill", PS.box(GOLD, Color(0, 0, 0, 0), 5))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	var chests := HBoxContainer.new()
	chests.alignment = BoxContainer.ALIGNMENT_END
	chests.add_theme_constant_override("separation", 0)
	v.add_child(chests)
	var n: int = t["chests"]
	for i in n:
		var cell := UI.vbox(2)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chests.add_child(cell)
		var chest := Chest.new()
		chest.custom_minimum_size = Vector2(34, 28)
		chest.size_flags_horizontal = Control.SIZE_SHRINK_END
		chest.tooltip_text = Loc.t("Reward chest (coming soon)")
		cell.add_child(chest)
		var pts := UI.label(str(roundi(100.0 * (i + 1) / n)), 11, PS.FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
		cell.add_child(pts)
	return p


## The Challenges tab: one row per hero challenge (GameData.HERO_CHALLENGES), each unlocking a hero
## trait. Progress is the lifetime counter on that hero (Meta.challenge_progress).
func _challenge_list() -> Control:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := UI.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for cid in GameData.HERO_CHALLENGES:
		var c: Dictionary = GameData.HERO_CHALLENGES[cid]
		var trait_def: Dictionary = {}
		for th in GameData.HERO_TRAITS.get(c["hero"], []):
			if th["challenge"] == cid:
				trait_def = th
		var done: bool = not trait_def.is_empty() and Meta.hero_trait_unlocked(c["hero"], trait_def["id"])
		var pr: Array = Meta.challenge_progress(cid)
		var card := PS.panel(PS.CARD, GOLD if done else PS.BORDER, 12, 12.0)
		list.add_child(card)
		var row := UI.hbox(14)
		card.add_child(row)
		var left := UI.vbox(3)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		left.add_child(UI.label(c["title"], 15, PS.TEXT))
		if not trait_def.is_empty():
			left.add_child(UI.label(Loc.t("Unlocks %s (%s)") % [trait_def["name"], Loc.t(String(trait_def["slot"]).capitalize())], 12, GOLD if done else PS.MUTED))
			var d := UI.wrap_label(trait_def["desc"], 12, PS.FAINT)
			d.custom_minimum_size.x = 420
			left.add_child(d)
		var right := UI.vbox(4)
		right.custom_minimum_size.x = 200
		right.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(right)
		var bar := ProgressBar.new()
		bar.max_value = pr[1]
		bar.value = pr[0]
		bar.show_percentage = false
		bar.custom_minimum_size.y = 10
		bar.add_theme_stylebox_override("background", PS.box(Color("191433"), Color(0, 0, 0, 0), 5))
		bar.add_theme_stylebox_override("fill", PS.box(GOLD if done else PS.ACCENT, Color(0, 0, 0, 0), 5))
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right.add_child(bar)
		right.add_child(UI.label(Loc.t("UNLOCKED") if done else "%d / %d" % [pr[0], pr[1]], 12, GOLD if done else PS.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
	return scroll


func _coming_soon(t: Dictionary) -> PanelContainer:
	var p := PS.panel(Color("1a1530"), PS.FEATURE_BORDER, 14, 26.0)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var scroll := ScrollGlyph.new()
	scroll.custom_minimum_size = Vector2(64, 64)
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(scroll)
	v.add_child(UI.label("Coming Soon!", 30, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 4))
	var line := UI.wrap_label(t["soon"], 14, PS.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	line.custom_minimum_size.x = 520
	v.add_child(line)
	return p


# --- Drawn bits ---------------------------------------------------------------------------------

## A shut reward chest, greyed out until quests exist.
class Chest extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2(2, 8), size - Vector2(4, 9))
		var wood := Color("6b5a7a")
		draw_rect(r, wood.darkened(0.2))
		draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.42)), wood)
		draw_rect(r, Color(0, 0, 0, 0.6), false, 1.5)
		draw_rect(Rect2(r.get_center() - Vector2(3, 3), Vector2(6, 7)), Color("a99bb8"))


## The Quests mark: a rolled parchment with a check mark (also the desktop icon's glyph).
class ScrollGlyph extends Control:
	func _draw() -> void:
		draw_scroll(self, size / 2.0, minf(size.x, size.y) / 64.0)

	static func draw_scroll(ci: CanvasItem, c: Vector2, k: float) -> void:
		var paper := Color("f3e2b8")
		var edge := Color("b8862f")
		ci.draw_rect(Rect2(c + Vector2(-16, -20) * k, Vector2(32, 40) * k), paper)
		ci.draw_rect(Rect2(c + Vector2(-20, -24) * k, Vector2(40, 7) * k), edge)  # top roll
		ci.draw_rect(Rect2(c + Vector2(-20, 17) * k, Vector2(40, 7) * k), edge)   # bottom roll
		for i in 3:  # lines of writing
			ci.draw_line(c + Vector2(-10, -11 + i * 7) * k, c + Vector2(10, -11 + i * 7) * k, Color(0.45, 0.33, 0.18, 0.55), 2.0 * k)
		ci.draw_polyline(PackedVector2Array([c + Vector2(-6, 9) * k, c + Vector2(-1, 14) * k, c + Vector2(9, 3) * k]), Color("3fae5f"), 3.5 * k)
