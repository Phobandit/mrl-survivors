extends Node
## Equipment app test (PC desktop). Never touches the real save (test sandbox).
## Run: godot --headless --path . res://tests/equipment_test.tscn
## Drag and drop is driven through the same calls Godot makes (the drop targets' _can_drop_data /
## _drop_data with the data a drag would carry), since headless Godot does no mouse dragging.

const MainScript = preload("res://scripts/main.gd")
const Apps = preload("res://scripts/ui/pc/pc_apps.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const EquipWindow = preload("res://scripts/ui/pc/equipment/equipment_window.gd")

var main
var failures: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Meta.begin_test_sandbox()
	Meta.reset()
	main = MainScript.new()
	main.no_quit = true
	add_child(main)
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _item(slot: String, rarity: int) -> int:
	return int(Meta.add_item(GameData.roll_equipment(slot, rarity))["uid"])


func _run() -> void:
	SaveSlots.log_in(0, "Tester")
	Meta.gear.clear()
	Meta.equipped.clear()
	var body_r := _item("body", 0)
	var body_ssr := _item("body", 2)
	var helm := _item("helmet", 1)
	var ring := _item("ring", 0)
	Meta.save_game()
	main.show_pc("desktop")
	await _frames(3)
	var app: Dictionary = {}
	for a in Apps.APPS:
		if a["id"] == "equipment":
			app = a
	_check(not app.is_empty() and app.get("glyph") == "armor", "the desktop has an Equipment app")
	main.current.open_app(app)
	await _frames(4)
	var w = main.current.page.window
	_check(w != null and w.get_script() == EquipWindow, "its icon opens the Equipment window")
	if w == null or w.get_script() != EquipWindow:
		_finish()
		return
	_check(w.sockets.size() == 6 and w.rows.size() == 4, "a slot for each of the 6 equipment slots, a row per item (%d)" % w.rows.size())
	var vp: Vector2 = main.current.page.size
	_check(w.size.x <= vp.x and w.size.y <= vp.y, "the window fits the desktop (%s in %s)" % [w.size, vp])

	# Drag an item from the list onto its slot: only its own slot takes it.
	var data := {"equip_uid": body_r, "slot": "body"}
	_check(w.sockets["body"]._can_drop_data(Vector2.ZERO, data) and not w.sockets["helmet"]._can_drop_data(Vector2.ZERO, data), "a body armor can only be dropped on the body slot")
	w.sockets["body"]._drop_data(Vector2.ZERO, data)
	await _frames(2)
	_check(Meta.is_equipped(body_r) and Meta.equipped_item("body")["uid"] == body_r, "dropping it on the slot wears it")
	_check(w.sockets["body"].item_icon.rarity == 0, "the slot shows the worn item")
	# A better one dropped on the same slot replaces it.
	w.sockets["body"]._drop_data(Vector2.ZERO, {"equip_uid": body_ssr, "slot": "body"})
	await _frames(2)
	_check(Meta.is_equipped(body_ssr) and not Meta.is_equipped(body_r), "dropping another body armor swaps it in")
	# Drag the worn one off its slot back onto the list: it comes off.
	var off := {"equip_uid": body_ssr, "slot": "body", "from_slot": "body"}
	var drop = w.list_scroll.get_parent()
	_check(drop._can_drop_data(Vector2.ZERO, off) and not w.sockets["body"]._can_drop_data(Vector2.ZERO, off), "a worn item dragged off its slot drops on the list (not back on a slot)")
	drop._drop_data(Vector2.ZERO, off)
	await _frames(2)
	_check(Meta.equipped_item("body").is_empty(), "dropping it on the list takes it off")
	_check(not drop._can_drop_data(Vector2.ZERO, {"equip_uid": helm, "slot": "helmet"}), "an unworn item dropped on the list does nothing")

	# Click and buttons, and double-click
	w.select(str(helm))
	w.toggle_equip()
	await _frames(2)
	_check(Meta.is_equipped(helm) and w.equip_button.text == "Unequip", "Equip wears the selected item (button turns to Unequip)")
	w.toggle_equip()
	await _frames(2)
	_check(not Meta.is_equipped(helm), "Unequip takes it off")
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.double_click = true
	w.rows[str(ring)].gui_input.emit(ev)
	await _frames(2)
	_check(Meta.is_equipped(ring), "double-clicking an item wears it")
	w = main.current.page.window
	w.sockets["ring"].gui_input.emit(ev)
	await _frames(2)
	_check(not Meta.is_equipped(ring), "double-clicking a worn slot takes it off")

	# Lock and salvage
	w = main.current.page.window
	w.select(str(body_r))
	w.toggle_lock()
	await _frames(1)
	_check(bool(Meta.find_item(body_r)["locked"]) and w.salvage_button.disabled and w.salvage_selected() == 0, "a locked item can't be salvaged")
	w.toggle_lock()
	var before := Meta.currency(GameData.SALVAGE_CURRENCY)
	var crystals_before := Meta.crystals
	var got: int = w.salvage_selected()
	await _frames(2)
	_check(got == GameData.EQUIP_SALVAGE[0] and Meta.currency(GameData.SALVAGE_CURRENCY) == before + got and Meta.crystals == crystals_before and Meta.find_item(body_r).is_empty(), "Salvage breaks it down for Scrap (not crystals)")
	_check(w.rows.size() == 3, "the list drops the salvaged item")

	# Salvage all unlocked R: spare R items go, locked and worn ones stay
	var r1 := _item("gloves", 0)
	var r2 := _item("boots", 0)
	var r_locked := _item("boots", 0)
	Meta.set_item_locked(r_locked, true)
	Meta.equip_item(ring)
	w.refresh()
	await _frames(1)
	var c0 := Meta.currency(GameData.SALVAGE_CURRENCY)
	w.set_salvage_rarity(0)
	var res: Array = w.salvage_all()
	await _frames(2)
	_check(res == [2, 2 * GameData.EQUIP_SALVAGE[0]] and Meta.currency(GameData.SALVAGE_CURRENCY) == c0 + res[1] and Meta.find_item(r1).is_empty() and Meta.find_item(r2).is_empty()
		and not Meta.find_item(r_locked).is_empty() and not Meta.find_item(ring).is_empty(), "Salvage all (Up to R) skips locked and worn items (%s)" % str(res))
	_check(w.salvage_all_button.disabled, "...and greys out once there's nothing left to salvage")
	Meta.unequip_slot("ring")
	Meta.set_item_locked(r_locked, false)
	Meta.salvage_item(r_locked)
	w.refresh()
	await _frames(1)
	# Filter
	w.set_filter("helmet")
	await _frames(2)
	_check(w.rows.size() == 1 and w.rows.has(str(helm)), "the Helmet filter shows only helmets")
	w.set_filter("")
	await _frames(2)

	# Salvage all's rarity filter: that rarity and below, never locked or worn items
	Meta.set_item_locked(helm, true)  # (kept for the checks below)
	var sr_spare := _item("boots", 1)
	var ssr_spare := _item("gloves", 2)
	w.set_salvage_rarity(1)
	await _frames(1)
	_check(w.salvage_filter.selected == 1 and w.salvage_all_button.text.contains("+40 "), "Up to SR: the button counts the R ring and the spare SR boots (%s)" % w.salvage_all_button.text)
	var s0 := Meta.currency(GameData.SALVAGE_CURRENCY)
	var res2: Array = w.salvage_all()
	await _frames(2)
	_check(res2 == [2, 40] and Meta.currency(GameData.SALVAGE_CURRENCY) == s0 + 40 and Meta.find_item(ring).is_empty() and Meta.find_item(sr_spare).is_empty()
		and not Meta.find_item(ssr_spare).is_empty() and not Meta.find_item(body_ssr).is_empty() and not Meta.find_item(helm).is_empty(), "Salvage all (Up to SR) takes R and SR, keeps SSR and the locked SR helmet (%s)" % str(res2))
	w.set_salvage_rarity(2)
	await _frames(1)
	_check(w.salvage_all_button.text.contains("2") and w.salvage_all_button.text.contains("+200 "), "Up to SSR: both SSR items would go (%s)" % w.salvage_all_button.text)
	Meta.set_item_locked(helm, false)
	w.refresh()
	await _frames(1)

	# Saved, and the bonuses line follows what is worn
	w.sockets["helmet"]._drop_data(Vector2.ZERO, {"equip_uid": helm, "slot": "helmet"})
	await _frames(2)
	Meta.use_slot(0)  # reload from the file
	_check(int(Meta.equipped.get("helmet", 0)) == helm, "what you wear is saved")
	_check(Meta.salvage_rarity == 2 and Meta.currency(GameData.SALVAGE_CURRENCY) > 0, "the salvage filter and the Scrap are saved")
	_check(w.bonus_label.text.begins_with(Loc.t("Equipment bonuses:  %s").split("%")[0]) and not w.bonus_label.text.ends_with(Loc.t("none")), "the bonuses line lists what the worn items give")
	await _minimize()
	_finish()


## Minimize (feedback 30): a window hides to a taskbar button and comes back as it was; opening
## another app minimizes the one on screen; the taskbar button toggles; X closes it for good.
func _minimize() -> void:
	main.show_pc("desktop")
	await _frames(3)
	var desk = main.current.page
	var eq_app: Dictionary = Apps.APPS.filter(func(a): return a["id"] == "equipment")[0]
	var q_app: Dictionary = Apps.APPS.filter(func(a): return a["id"] == "quests")[0]
	main.current.open_app(eq_app)
	await _frames(3)
	var w = desk.window
	w.set_filter("ring")
	await _frames(1)
	w.minimize_button.pressed.emit()
	await _frames(2)
	_check(desk.window == null and not w.visible and is_instance_valid(w) and desk.open_windows == [w] and desk.task_row.get_child_count() == 1,
		"the minimize button hides the window to a taskbar button (still open)")
	main.current.open_app(q_app)
	await _frames(3)
	var q = desk.window
	_check(q != null and q != w and desk.open_windows.size() == 2 and desk.task_row.get_child_count() == 2, "another app opens beside it, both on the taskbar")
	desk.task_row.get_child(0).pressed.emit()  # the Equipment button
	await _frames(2)
	_check(desk.window == w and w.visible and not q.visible and w.slot_filter == "ring", "its taskbar button brings it back as it was (and minimizes the other)")
	desk.task_row.get_child(0).pressed.emit()  # the shown one's button minimizes it
	await _frames(2)
	_check(desk.window == null and not w.visible, "clicking the shown window's taskbar button minimizes it")
	main.current.open_app(eq_app)  # its icon brings back the open one too (no second copy)
	await _frames(2)
	_check(desk.window == w and w.visible and desk.open_windows.size() == 2, "its desktop icon restores the open window instead of opening another")
	w.close()
	await _frames(2)
	_check(desk.open_windows == [q] and desk.task_row.get_child_count() == 1 and desk.window == null, "X closes it and its taskbar button goes")


func _finish() -> void:
	print("EQUIPMENT TEST RESULT: %s" % ("PASS" if failures.is_empty() else "FAIL (%d)" % failures.size()))
	for f in failures:
		print("  - " + f)
	Meta.end_test_sandbox()
	get_tree().quit()
