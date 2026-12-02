extends CanvasLayer
## Developer debug panel (debug builds only; opened from the PC desktop's Start menu, or F12
## during a run): add or clear any currency (Ingots too), add consumables and add equipment.
## Changes save immediately. Works on any screen, including mid-run (the game stays paused
## while it is open).

const UI = preload("res://scripts/ui/ui.gd")
const CRYSTAL_STEPS := [100, 1000, 10000]
const TOKEN_STEPS := [1, 10, 100]

var main
var amount_labels := {}  # currency id -> Label
var stock_label: Label = null  # consumables owned
var gear_label: Label = null   # equipment inventory size
var was_paused := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	was_paused = get_tree().paused
	get_tree().paused = true

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.65)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := UI.panel(Color(0.08, 0.06, 0.06, 0.97), Color("ff8a3d"))
	center.add_child(panel)
	var v := UI.vbox(8)
	panel.add_child(v)

	v.add_child(UI.label("DEBUG", 28, Color("ff8a3d"), HORIZONTAL_ALIGNMENT_CENTER, 4))
	v.add_child(UI.label("Add currency for testing. Changes save immediately.", 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var grid := GridContainer.new()
	grid.columns = 12  # two currencies per row
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	for id in GameData.CURRENCY_ORDER:
		var chip := UI.currency_chip(id, GameData.CURRENCIES[id]["plural"], 15)
		chip.custom_minimum_size.x = 150
		grid.add_child(chip)
		var amount := UI.label("", 17, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		amount.custom_minimum_size.x = 56
		amount_labels[id] = amount
		grid.add_child(amount)
		for step in (CRYSTAL_STEPS if id == "crystals" else TOKEN_STEPS):
			var b := UI.button("+%s" % _short(step), 13, Color("3d6b5c"))
			b.custom_minimum_size = Vector2(62, 32)
			b.pressed.connect(func(): _change(id, step))
			grid.add_child(b)
		var clear := UI.button("Set 0", 13, Color("6b3d3d"))
		clear.custom_minimum_size = Vector2(62, 32)
		clear.pressed.connect(func(): _change(id, -Meta.currency(id)))
		grid.add_child(clear)

	# In a run: map events and Event Chests, for testing them without waiting
	var w = main.current if main != null else null
	if w != null and "events" in w and w.events != null and not w.boss_spawned:
		v.add_child(HSeparator.new())
		v.add_child(UI.label("Map events (this run)", 18, GameData.EVENT_TRAIT_COLOR, HORIZONTAL_ALIGNMENT_CENTER))
		var ev_row := UI.hbox(10)
		ev_row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(ev_row)
		for id in GameData.EVENTS:
			var eb := UI.button(Loc.t("Spawn ") + GameData.EVENTS[id]["name"], 14, GameData.EVENTS[id]["color"].darkened(0.45))
			eb.pressed.connect(func(): _spawn_event(w, id))
			ev_row.add_child(eb)
		var chest := UI.button("Drop an Event Chest", 14, GameData.EVENT_TRAIT_COLOR.darkened(0.45))
		chest.pressed.connect(func():
			w.spawn_pickup("event_chest", w.player.position + Vector2(70, 0), 1)
			Sfx.play("chest")
			main.close_debug_menu())
		ev_row.add_child(chest)
		var shrine_row := UI.hbox(10)  # a shrine of each kind, a short walk ahead
		shrine_row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(shrine_row)
		for id in GameData.POWERUPS:
			var sb := UI.button(GameData.POWERUPS[id]["shrine"], 14, GameData.POWERUPS[id]["color"].darkened(0.55))
			sb.pressed.connect(func():
				w.spawn_shrine(w.player.position + w.player.facing * 200.0, id)
				main.close_debug_menu())
			shrine_row.add_child(sb)

	# Runs with enemy camps (both modes)
	if w != null and "camps" in w and w.camps != null:
		v.add_child(HSeparator.new())
		v.add_child(UI.label("Enemy camps", 18, GameData.CAMP_TRAIT_COLOR, HORIZONTAL_ALIGNMENT_CENTER))
		var camp_row := UI.hbox(10)
		camp_row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(camp_row)
		for sid in GameData.CAMP_ORDER:
			var cb := UI.button(Loc.t("Spawn ") + GameData.CAMPS[sid]["name"], 14, GameData.CAMPS[sid]["color"].darkened(0.5))
			cb.pressed.connect(func():
				w.camps.debug_spawn(sid)
				main.close_debug_menu())
			camp_row.add_child(cb)
		var clear_b := UI.button("Clear nearest camp", 14, Color("6b3d3d"))
		clear_b.pressed.connect(func():
			w.camps.clear_nearest()
			main.close_debug_menu())
		camp_row.add_child(clear_b)
		var cchest := UI.button("Drop a Camp Chest", 14, GameData.CAMP_TRAIT_COLOR.darkened(0.45))
		cchest.pressed.connect(func():
			w.spawn_pickup("camp_chest", w.player.position + Vector2(70, 0), 1)
			Sfx.play("chest")
			main.close_debug_menu())
		camp_row.add_child(cchest)

	# Test Lab runs: weapon rewards (the menu closes first, so a reward's menu isn't unpaused)
	if w != null and "weapon_reward_queue" in w and w.lab_rewards():
		v.add_child(HSeparator.new())
		v.add_child(UI.label("Weapon rewards (Test Lab)", 18, Color("6fa8ff"), HORIZONTAL_ALIGNMENT_CENTER))
		var wr_row := UI.hbox(10)
		wr_row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(wr_row)
		for spec in [["Reward: new weapon", "new"], ["Reward: weapon level", "level"]]:
			var rb := UI.button(spec[0], 14, Color("2f5aa8"))
			rb.pressed.connect(func():
				main.close_debug_menu()
				w.grant_weapon_reward(spec[1]))
			wr_row.add_child(rb)
		var two := UI.button("Two level-up chests", 14, Color("8a6a1f"))
		two.pressed.connect(func():
			main.close_debug_menu()
			w.grant_level_up_chests(2))
		wr_row.add_child(two)
		var maxall := UI.button("Max all weapons", 14, Color("2f7a4a"))
		maxall.pressed.connect(func():
			for wp in w.player.weapons.values():
				wp.set_level(wp.max_level())
			main.close_debug_menu())
		wr_row.add_child(maxall)
		for wid in w.player.weapons:  # set a weapon's level
			var lv_row := UI.hbox(6)
			lv_row.alignment = BoxContainer.ALIGNMENT_CENTER
			v.add_child(lv_row)
			lv_row.add_child(UI.label("%s  level" % GameData.WEAPONS[wid]["name"], 14, UI.MUTED))
			for lv in range(1, w.player.weapons[wid].max_level() + 1):
				var lb := UI.button(str(lv), 14, Color("3a4a6a"))
				lb.custom_minimum_size = Vector2(36, 30)
				lb.pressed.connect(func():
					w.player.weapons[wid].set_level(lv)
					main.close_debug_menu())
				lv_row.add_child(lb)

	# The consumables used in runs
	var ws_row := UI.hbox(12)
	ws_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(ws_row)
	var cons := UI.button("+5 of every consumable", 15, Color("5a4a8a"))
	cons.pressed.connect(func():
		for cid in GameData.CONSUMABLE_ORDER:
			Meta.stock[cid] = mini(Meta.consumable_count(cid) + 5, GameData.CONSUMABLE_MAX_STOCK)
		Meta.save_game()
		Meta.changed.emit()
		Sfx.play("sparkle")
		_update_amounts())
	ws_row.add_child(cons)
	stock_label = UI.label("", 14, UI.MUTED)
	stock_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ws_row.add_child(stock_label)

	# Equipment: items and Ingots for testing the Equipment app and the Equipment Banners
	var eq_row := UI.hbox(12)
	eq_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(eq_row)
	var rnd := UI.button("+10 random items", 15, Color("3a6a8a"))
	rnd.pressed.connect(func(): add_random_items(10))
	eq_row.add_child(rnd)
	var ssr := UI.button("+1 SSR of each slot", 15, GameData.RARITY_COLORS[2].darkened(0.5))
	ssr.pressed.connect(add_ssr_each_slot)
	eq_row.add_child(ssr)
	var ingots := UI.button("+10 of each Ingot", 15, Color("6a6f88"))
	ingots.pressed.connect(func():
		Meta.add_currency("silver_ingot", 10)
		_change("gold_ingot", 10))
	eq_row.add_child(ingots)
	gear_label = UI.label("", 14, UI.MUTED)
	gear_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eq_row.add_child(gear_label)

	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var all := UI.button("+10,000 Crystals and +100 of everything", 15, Color("8a5a2b"))
	all.pressed.connect(func():
		for id in GameData.CURRENCY_ORDER:
			_change(id, 10000 if id == "crystals" else 100))
	row.add_child(all)
	# The new-player tutorial (scripts/story/tutorial.gd): replay it from the start on this
	# save (back on the desktop), or end it
	var tut := UI.button("Restart tutorial", 15, Color("3d6b8a"))
	tut.tooltip_text = "Plays the new-player tutorial again from Yukiko's first message (keeps this save's progress)."
	tut.pressed.connect(func():
		Tutorial.restart()
		main.close_debug_menu()
		main.show_pc("desktop"))
	row.add_child(tut)
	var eq := UI.button("Equipment tutorial", 15, Color("4a5f86"))
	eq.tooltip_text = "Plays Daisy's equipment tutorial from her first message (as if a run just ended). Takes back the free armor offer and turns tutorials on for this user."
	eq.pressed.connect(func():
		Tutorial.replay_equipment()
		main.close_debug_menu()
		main.show_pc("desktop"))
	row.add_child(eq)
	var skip := UI.button("Skip tutorial", 15, Color("555c78"))
	skip.disabled = not Tutorial.is_active()
	skip.pressed.connect(func():
		Tutorial.skip()
		skip.disabled = true)
	row.add_child(skip)
	var close := UI.button("Close", 16, Color("555c78"))
	close.custom_minimum_size.x = 160
	close.pressed.connect(func(): main.close_debug_menu())
	row.add_child(close)
	_update_amounts()
	close.call_deferred("grab_focus")


## Replaces the current map event with a new one of this type, a short walk away.
func _spawn_event(w, id: String) -> void:
	var live = w.events.live_site()
	if live != null:
		live.finish("expired")
	w.events.spawn_event(id, w.player.position + w.player.facing * 480.0)
	main.close_debug_menu()


## Adds up to n rolled items (random slot and rarity, at banner-like odds), within the
## inventory cap. Returns how many were added.
func add_random_items(n: int) -> int:
	var added := 0
	for i in n:
		if Meta.inventory_full():
			break
		var roll := randf()
		var rarity := 2 if roll < 0.1 else (1 if roll < 0.4 else 0)
		Meta.add_item(GameData.roll_equipment(GameData.EQUIP_SLOTS.pick_random(), rarity))
		added += 1
	_saved_gear()
	return added


## One SSR item for every slot (rings and necklaces with a unique effect), within the cap.
func add_ssr_each_slot() -> int:
	var added := 0
	for slot in GameData.EQUIP_SLOTS:
		if Meta.inventory_full():
			break
		Meta.add_item(GameData.roll_equipment(slot, 2))
		added += 1
	_saved_gear()
	return added


func _saved_gear() -> void:
	Meta.save_game()
	Meta.changed.emit()
	Sfx.play("sparkle")
	_update_amounts()


func _short(n: int) -> String:
	@warning_ignore("integer_division")
	return "%dk" % (n / 1000) if n >= 1000 else str(n)


func _change(id: String, amount: int) -> void:
	Meta.add_currency(id, amount)
	Meta.save_game()
	Meta.changed.emit()
	Sfx.play("sparkle" if amount > 0 else "click")
	_update_amounts()


func _update_amounts() -> void:
	for id in amount_labels:
		amount_labels[id].text = str(Meta.currency(id))
	if gear_label != null:
		gear_label.text = Loc.t("Items %d / %d") % [Meta.gear.size(), GameData.EQUIP_INVENTORY_CAP]
	if stock_label != null:
		stock_label.text = Loc.t("Owned: ") + "  ".join(GameData.CONSUMABLE_ORDER.map(func(c): return "%s %d" % [GameData.CONSUMABLES[c]["short"], Meta.consumable_count(c)]))


## Restores the pause state the game had before the panel opened.
func restore_pause() -> void:
	get_tree().paused = was_paused


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		main.close_debug_menu()
