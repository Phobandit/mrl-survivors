extends Node
## Localization check: switches to a language (default zh_CN), opens every screen, panel, tab and
## in-run menu, and prints each piece of visible text that still has English words in it (with
## the screen it was on), so missing translations are easy to find. Never touches the real save.
## Run: godot --path . res://tests/loc_check.tscn -- [lang <code>]
## Prints "LOCCHECK <screen>\t<text>" per miss and "LOCCHECK DONE: N untranslated" at the end.

const MainScript = preload("res://scripts/main.gd")
# Words that stay as they are in every language (keys, rarities, abbreviations, language names)
const ALLOWED := ["SSR", "SR", "Esc", "Shift", "Ctrl", "WASD", "F12", "DPS", "MRL", "Survivors", "Parley", "English", "Debug", "XP", "HP", "SMG", "EMP", "MIRV"]

var main
var misses := {}  # text -> screen


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var li := args.find("lang")
	var lang: String = args[li + 1] if li >= 0 and li + 1 < args.size() else "zh_CN"
	Meta.begin_test_sandbox()
	Loc.set_language(lang, false)
	main = MainScript.new()
	add_child(main)
	await _walk()
	var n := 0
	for text in misses:
		n += 1
		print("LOCCHECK %s\t%s" % [misses[text], text.c_escape()])
	# Switching back and forth restores the English data and translates it again
	Loc.set_language("en", false)
	var en_ok: bool = GameData.HEROES["wren"]["name"] == "Wren" and GameData.MATERIALS_NAME == "Materials" and GameData.MOD_LABELS["armor"][0] == "Armor" and GameData.EQUIP_SLOT_NAMES["body"] == "Body Armor"
	Loc.set_language(lang, false)
	var back_ok: bool = GameData.HEROES["wren"]["name"] == Loc.t("Wren") and GameData.HEROES["wren"]["name"] != "Wren"
	print("LOCCHECK SWITCH: back to English restores the data %s, and back again translates it %s" % [en_ok, back_ok])
	print("LOCCHECK DONE: %d untranslated" % n)
	get_tree().quit()


## A save with a bit of everything, so every screen shows its full text: all heroes, crystals,
## Workshop tools, and an item of each slot and rarity (a ring worn).
func _stock() -> void:
	for hid in GameData.HEROES:
		Meta.heroes[hid] = 1
	Meta.crystals = 5000
	Meta.tools = {"reroll": 2, "banish": 1}
	for slot in GameData.EQUIP_SLOTS:
		for rarity in 3:
			Meta.add_item(GameData.roll_equipment(slot, rarity))
	Meta.equipped["ring"] = Meta.gear.back()["uid"]


func _frames(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame


func _scan(where: String) -> void:
	await _frames()
	_scan_node(get_tree().root, where)


func _scan_node(n: Node, where: String) -> void:
	if n is CanvasItem and not n.is_visible_in_tree():
		return
	if n is Label or n is Button:
		_check(n, n.text, where)
	if n is Control and n.tooltip_text != "":
		_check(n, n.tooltip_text, where + " (tooltip)")
	for c in n.get_children():
		_scan_node(c, where)


func _check(n: Node, text: String, where: String) -> void:
	var shown := text
	if n.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED:
		shown = Loc.t(text)
	var plain := shown
	for w in ALLOWED:
		plain = plain.replace(w, "")
	var re := RegEx.create_from_string("[A-Za-z]{3,}")
	if re.search(plain) != null and not misses.has(shown):
		misses[shown] = where


func _walk() -> void:
	main.show_pc("login")
	await _scan("select user")
	preload("res://scripts/ui/pc/save_slot_manager.gd").log_in(0, "测试员")  # a name the check won't mistake for untranslated English
	_stock()  # after logging in, which loads that user's own (sandboxed, fresh) save
	main.show_pc("desktop")
	await _frames()
	main.current.page.open_start_menu()
	await _scan("desktop + start menu")
	main.current.page.open_settings()
	await _scan("pc settings")
	for app in preload("res://scripts/ui/pc/pc_apps.gd").APPS:  # Collection: every case and a detail
		if app["id"] == "collection":
			main.current.open_app(app)
	await _frames()
	for t in [2, 1, 0]:
		main.current.page.window.show_case(t)
		await _scan("collection case %d" % t)
	main.current.page.window.close()
	# Equipment: empty, then with items (one worn, one selected), then a filter with nothing in it.
	# (The loaded save's items are put back afterwards.)
	var gear_before: Array = Meta.gear.duplicate(true)
	var worn_before: Dictionary = Meta.equipped.duplicate()
	Meta.gear.clear()
	Meta.equipped.clear()
	for app in preload("res://scripts/ui/pc/pc_apps.gd").APPS:
		if app["id"] == "equipment":
			main.current.open_app(app)
	await _frames(3)
	await _scan("equipment (empty)")
	main.current.page.window.close()
	for slot in ["body", "ring"]:
		Meta.add_item(GameData.roll_equipment(slot, 2))
	Meta.equip_item(int(Meta.gear[0]["uid"]))
	for app in preload("res://scripts/ui/pc/pc_apps.gd").APPS:
		if app["id"] == "equipment":
			main.current.open_app(app)
	await _frames(3)
	var ew = main.current.page.window
	ew.select(str(Meta.gear[1]["uid"]))
	await _scan("equipment (items)")
	ew.toggle_equip()
	ew.set_filter("boots")
	await _scan("equipment (filter, message)")
	ew.close()
	Meta.gear = gear_before
	Meta.equipped = worn_before
	# Quests: each tab (a "Coming Soon!" placeholder for now)
	for app in preload("res://scripts/ui/pc/pc_apps.gd").APPS:
		if app["id"] == "quests":
			main.current.open_app(app)
	await _frames(3)
	var qw = main.current.page.window
	for t in ["daily", "weekly", "challenges"]:
		qw.show_tab(t)
		await _scan("quests (%s)" % t)
	qw.close()
	main.show_run_setup()
	await _scan("run setup")
	main.show_barracks()
	await _scan("barracks")
	main.show_armory()
	await _frames()
	await _scan("armory weapons")
	main.show_gacha()
	await _frames()
	for cat in GameData.banner_categories():
		main.current._select_category(cat)
		for bid in GameData.BANNER_ORDER[cat]:
			main.current._select_banner(bid)
			await _scan("summon " + bid)
	main.current._select_category("equipment")
	main.current._do_pull(10)
	await _scan("summon results")
	main.show_town()
	await _scan("haven")
	var town = main.current
	for bid in GameData.BASE_BUILDINGS:
		if GameData.BASE_BUILDINGS[bid]["screen"] != "":
			continue
		town.buildings[bid]._activate()
		await _scan("haven " + bid)
		if bid == "workshop":
			town.set_meta("workshop_tab", "craft")
			town._rebuild_modal()
			await _scan("haven workshop craft")
		town._close_placeholder()
	town._show_upgrades()
	await _scan("haven upgrades")
	town._close_placeholder()
	# A run: the HUD, a level-up offer, a weapon trait choice, pause, an event, the end screen
	main.start_run()
	await _frames(5)
	var w = main.current
	w.player.xp_next = 999999.0
	await _scan("run hud")
	w.request_level_up()
	await _scan("level up")
	if w.hud.option_actions.size() > 0:
		w.hud.option_actions[0].call()
	await _frames()
	var wid: String = w.player.weapons.keys()[0]
	w.player.weapons[wid].level = 2
	w.offer = [{"kind": "trait", "id": wid, "tier": 0}]
	w.hud.show_level_up(w.offer, true)
	await _frames()
	if w.hud.option_actions.size() > 0:
		w.hud.option_actions[0].call()
	await _scan("trait choice")
	w.hud._close_modal()
	w.hud.mode = ""
	get_tree().paused = false
	var site = w.events.spawn_event("ritual", w.player.position + Vector2(300, 0))
	await _frames(3)
	w.player.position = site.position
	await _scan("event")
	w.open_event_chest()
	await _scan("event chest")
	w.claim_event_reward()
	await _frames()
	w.hud.show_pause()
	await _scan("pause")
	w.hud._close_modal()
	w.abandon_run()
	await _scan("run end")
	# A Test Lab run: enemy camps, a Camp Chest and the results line
	get_tree().paused = false
	main.game_mode = "test"
	main.start_run()
	await _frames(5)
	w = main.current
	w.player.xp_next = 999999.0
	w.open_camp_chest()
	await _scan("camp chest")
	w.claim_event_reward()
	await _frames()
	w.abandon_run()
	await _scan("test lab run end")
	main.game_mode = "standard"
