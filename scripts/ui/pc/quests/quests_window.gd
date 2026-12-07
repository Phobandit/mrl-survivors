extends "res://scripts/ui/pc/pc_window.gd"
## Quests (PC desktop app; feedback 2026-12-01, 100): a gacha-style quest board with three tabs: Daily,
## Weekly and Challenges. Daily and Weekly show three quests each (QuestBook rolls them from
## GameData.QUESTS) and the one shared Activity track: claimed quests fill it and it ends in a chest.
## Challenges list the one-time feats: the consumables unlock, then the hero challenges
## (GameData.HERO_CHALLENGES), each of which unlocks a hero trait.

const QuestBook = preload("res://scripts/quests/quest_book.gd")
const PS = preload("res://scripts/ui/pc/parlor/parlor_style.gd")
const SIZE := Vector2(940, 500)
const GOLD := Color("ffd36b")

# The tabs: name, page title, what it is and when it refreshes.
const TABS := [
	{"id": "daily", "name": "Daily", "title": "Daily Quests", "glyph": "D", "desc": "Quick goals for today's runs", "reset": "Refreshes every day"},
	{"id": "weekly", "name": "Weekly", "title": "Weekly Quests", "glyph": "W", "desc": "Bigger goals for the whole week", "reset": "Refreshes every Monday"},
	{"id": "challenges", "name": "Challenges", "title": "Challenges", "glyph": "C", "desc": "One-time feats that never reset", "reset": "Never refreshes"},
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
	QuestBook.refresh()
	page.add_child(PS.header(t["title"], t["desc"], false))
	if id == "challenges":
		page.add_child(_challenge_list())
		return
	page.add_child(_track())
	page.add_child(_quest_list(id))
	page.add_child(UI.label(_reset_text(id), 12, PS.FAINT))


## "Refreshes in 5h 12m" / "in 3d 4h".
func _reset_text(id: String) -> String:
	var secs := int(QuestBook.seconds_to_next_day() if id == "daily" else QuestBook.seconds_to_next_week())
	var d := secs / 86400
	var h := (secs % 86400) / 3600
	var m := (secs % 3600) / 60
	var left := Loc.t("%dd %dh") % [d, h] if d > 0 else Loc.t("%dh %dm") % [h, m]
	return Loc.t("Refreshes in %s") % left


## The Activity track, shared by Daily and Weekly: this week's points toward the chest.
func _track() -> PanelContainer:
	var p := PS.panel(PS.CARD, PS.BORDER, 12, 14.0)
	Tutorial.tag(p, "quests_track")
	var v := UI.vbox(8)
	p.add_child(v)
	var top := UI.hbox(8)
	v.add_child(top)
	var pts := int(Meta.quests["points"])
	var cap := UI.label(Loc.t("Activity   %d / %d") % [mini(pts, GameData.QUEST_ACTIVITY_MAX), GameData.QUEST_ACTIVITY_MAX], 14, PS.TEXT)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(cap)
	top.add_child(UI.label(Loc.t("The chest resets every Monday"), 12, PS.FAINT))
	var row := UI.hbox(12)
	v.add_child(row)
	var bar := ProgressBar.new()
	bar.max_value = GameData.QUEST_ACTIVITY_MAX
	bar.value = pts
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", PS.box(Color("191433"), Color(0, 0, 0, 0), 6))
	bar.add_theme_stylebox_override("fill", PS.box(GOLD, Color(0, 0, 0, 0), 6))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var chest := Chest.new()
	chest.custom_minimum_size = Vector2(40, 32)
	chest.state = 2 if Meta.quests["chest"] else (1 if QuestBook.chest_ready() else 0)
	var items: PackedStringArray = []
	for id in GameData.QUEST_CHEST:
		items.append(GameData.currency_text(id, int(GameData.QUEST_CHEST[id])))
	chest.tooltip_text = Loc.t("Activity chest: %s") % ", ".join(items)
	row.add_child(chest)
	var claim := UI.button(Loc.t("Opened") if Meta.quests["chest"] else Loc.t("Open chest"), 14, PS.ACCENT)
	claim.custom_minimum_size = Vector2(110, 32)
	claim.disabled = not QuestBook.chest_ready()
	claim.pressed.connect(func():
		if QuestBook.claim_chest():
			Sfx.play("sparkle")
		show_tab(tab))
	row.add_child(claim)
	return p


## One tab's quests: title, progress, the reward and a Claim button.
func _quest_list(id: String) -> Control:
	var list := UI.vbox(8)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var quests: Array = Meta.quests[id]
	for i in quests.size():
		var e: Dictionary = quests[i]
		var def: Dictionary = GameData.QUESTS[e["id"]]
		var done := QuestBook.is_done(e)
		var card := PS.panel(PS.CARD, GOLD if done and not e["claimed"] else PS.BORDER, 12, 12.0)
		list.add_child(card)
		var row := UI.hbox(14)
		card.add_child(row)
		var left := UI.vbox(3)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		left.add_child(UI.label(QuestBook.title_of(e["id"]), 15, PS.TEXT))
		left.add_child(UI.label(_reward_text(id, e), 12, PS.MUTED))
		var mid := UI.vbox(4)
		mid.custom_minimum_size.x = 200
		mid.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(mid)
		mid.add_child(_bar(int(e["progress"]), int(def["target"]), done))
		mid.add_child(UI.label("%d / %d" % [e["progress"], def["target"]], 12, GOLD if done else PS.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
		var claim := UI.button(Loc.t("Claimed") if e["claimed"] else Loc.t("Claim"), 14, Color("3fae5f") if done and not e["claimed"] else PS.ACCENT)
		claim.custom_minimum_size = Vector2(96, 34)
		claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		claim.disabled = e["claimed"] or not done
		claim.pressed.connect(func():
			if QuestBook.claim(id, i):
				Sfx.play("sparkle")
			show_tab(tab))
		row.add_child(claim)
	return list


func _reward_text(cadence: String, e: Dictionary) -> String:
	if cadence == "daily":
		return Loc.t("Reward: %s, +%d activity") % [GameData.currency_text("crystals", GameData.QUEST_DAILY_CRYSTALS), GameData.QUEST_DAILY_POINTS]
	return Loc.t("Reward: %s and %s, +%d activity") % [GameData.currency_text("crystals", GameData.QUEST_WEEKLY_CRYSTALS), GameData.currency_text(e["token"], int(e["amount"])), GameData.QUEST_WEEKLY_POINTS]


func _bar(value: int, target: int, done: bool) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = target
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size.y = 10
	bar.add_theme_stylebox_override("background", PS.box(Color("191433"), Color(0, 0, 0, 0), 5))
	bar.add_theme_stylebox_override("fill", PS.box(GOLD if done else PS.ACCENT, Color(0, 0, 0, 0), 5))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


## The Challenges tab: one row per hero challenge (GameData.HERO_CHALLENGES), each unlocking a hero
## trait. Progress is the lifetime counter on that hero (Meta.challenge_progress).
func _challenge_list() -> Control:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := UI.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for qid in Meta.quests["challenges"]:  # the quest-system challenges first (the consumables unlock)
		list.add_child(_challenge_card(qid))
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


## A quest-system challenge: its title, progress, what it unlocks and gives, and a Claim button for its items.
func _challenge_card(qid: String) -> Control:
	var def: Dictionary = GameData.QUESTS[qid]
	var e: Dictionary = Meta.quests["challenges"][qid]
	var done := QuestBook.is_done(e)
	var card := PS.panel(PS.CARD, GOLD if done and not e["claimed"] else PS.BORDER, 12, 12.0)
	var row := UI.hbox(14)
	card.add_child(row)
	var left := UI.vbox(3)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	left.add_child(UI.label(QuestBook.title_of(qid), 15, PS.TEXT))
	if def.get("unlocks", "") == "consumables":
		left.add_child(UI.label(Loc.t("Unlocks consumables: Reroll, Banish and Echo"), 12, GOLD if done else PS.MUTED))
	var items: PackedStringArray = []
	for cid in def.get("items", {}):
		items.append("%s x%d" % [GameData.CONSUMABLES[cid]["short"], int(def["items"][cid])])
	if not items.is_empty():
		left.add_child(UI.label(Loc.t("Reward: %s") % ", ".join(items), 12, PS.FAINT))
	var mid := UI.vbox(4)
	mid.custom_minimum_size.x = 200
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(mid)
	mid.add_child(_bar(int(e["progress"]), int(def["target"]), done))
	mid.add_child(UI.label("%d / %d" % [e["progress"], def["target"]], 12, GOLD if done else PS.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
	if not items.is_empty():
		var claim := UI.button(Loc.t("Claimed") if e["claimed"] else Loc.t("Claim"), 14, Color("3fae5f") if done and not e["claimed"] else PS.ACCENT)
		claim.custom_minimum_size = Vector2(96, 34)
		claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		claim.disabled = e["claimed"] or not done
		claim.pressed.connect(func():
			if QuestBook.claim_challenge(qid):
				Sfx.play("sparkle")
			show_tab(tab))
		row.add_child(claim)
	return card


# --- Drawn bits ---------------------------------------------------------------------------------

## The Activity chest: shut and grey, shining gold when it can be opened, open once claimed.
class Chest extends Control:
	var state := 0  # 0 shut, 1 ready, 2 opened

	func _draw() -> void:
		var r := Rect2(Vector2(2, 8), size - Vector2(4, 9))
		var wood := Color("c9922e") if state == 1 else (Color("8a7a5a") if state == 2 else Color("6b5a7a"))
		if state == 1:
			draw_circle(size / 2.0, size.x * 0.62, Color(1.0, 0.82, 0.3, 0.18))
		draw_rect(r, wood.darkened(0.2))
		draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * (0.2 if state == 2 else 0.42))), wood)
		draw_rect(r, Color(0, 0, 0, 0.6), false, 1.5)
		draw_rect(Rect2(r.get_center() - Vector2(3, 3), Vector2(6, 7)), Color("a99bb8") if state != 1 else Color("fff0b0"))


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
