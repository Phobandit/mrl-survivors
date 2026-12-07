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
	var root := UI.vbox(8)
	panel.add_child(root)

	root.add_child(UI.label("DEBUG", 28, Color("ff8a3d"), HORIZONTAL_ALIGNMENT_CENTER, 4))
	root.add_child(UI.label("Add currency for testing. Changes save immediately.", 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	# Tabs keep the panel on screen; pages that have nothing to show here (run-only ones
	# outside a run) are dropped at the end.
	var tabs := TabContainer.new()
	root.add_child(tabs)
	var v: VBoxContainer = _page(tabs, "Currency")
	var items_page := _page(tabs, "Items")
	var run_page := _page(tabs, "Run")
	var weapons_page := _page(tabs, "Weapons")
	var tuning_page := _page(tabs, "Tuning")
	var health_page := _page(tabs, "Health")
	var tutorial_page := _page(tabs, "Tutorial")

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
	var all := UI.button("+10,000 Crystals and +100 of everything", 15, Color("8a5a2b"))
	all.pressed.connect(func():
		for id in GameData.CURRENCY_ORDER:
			_change(id, 10000 if id == "crystals" else 100))
	v.add_child(all)

	# In a run: map events and Event Chests, for testing them without waiting
	v = run_page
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

	# In a run: XP gem merging and the Hoarder Goblin, for testing without a long run
	if w != null and "xp_gems" in w and not w.boss_spawned:
		v.add_child(HSeparator.new())
		v.add_child(UI.label("XP gems and Hoarder Goblin (this run)", 18, GameData.GOBLIN_COLOR, HORIZONTAL_ALIGNMENT_CENTER))
		var gem_row := UI.hbox(10)
		gem_row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(gem_row)
		var cl := UI.button("Gem cluster off screen (60)", 14, GameData.GOBLIN_COLOR.darkened(0.55))
		cl.tooltip_text = "Drops 60 gems in one grid square about 2,000 px away and resets the goblin cooldown: a goblin appears within a couple of seconds."
		cl.pressed.connect(func():
			_debug_gem_cluster(w)
			main.close_debug_menu())
		gem_row.add_child(cl)
		var gb := UI.button("Spawn Hoarder Goblin", 14, GameData.GOBLIN_COLOR.darkened(0.55))
		gb.tooltip_text = "A goblin just off screen, ignoring the cooldown and the max."
		gb.pressed.connect(func():
			w.spawn_enemy(GameData.GOBLIN_ID, w.player.position + Vector2.from_angle(randf() * TAU) * (w._spawn_radius() + 300.0), false, w._hp_mult())
			main.close_debug_menu())
		gem_row.add_child(gb)
		var flood := UI.button("Flood 1,700 gems off screen", 14, Color("2d4a6b"))
		flood.tooltip_text = "Scatters 1,700 gems (1-3 XP each) around the map, over the 1,500 merge threshold, so offscreen merging starts."
		flood.pressed.connect(func():
			_debug_gem_flood(w)
			main.close_debug_menu())
		gem_row.add_child(flood)

	# Runs with enemy camps (both modes)
	if w != null and "camps" in w and w.camps != null:
		v.add_child(HSeparator.new())
		v.add_child(UI.label("Enemy camps", 18, GameData.WAR_CHEST_COLOR, HORIZONTAL_ALIGNMENT_CENTER))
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
		var cchest := UI.button("Drop a Warchief chest", 14, GameData.WAR_CHEST_COLOR.darkened(0.45))
		cchest.pressed.connect(func():
			w.spawn_pickup("camp_chest", w.player.position + Vector2(70, 0), 1)
			Sfx.play("chest")
			main.close_debug_menu())
		camp_row.add_child(cchest)

	# Weapon rewards (the menu closes first, so a reward's menu isn't unpaused)
	v = weapons_page
	if w != null and "weapon_reward_queue" in w:
		v.add_child(HSeparator.new())
		v.add_child(UI.label("Weapon rewards", 18, Color("6fa8ff"), HORIZONTAL_ALIGNMENT_CENTER))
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

	# Tuning: enemy health by minute, and each map enemy's base HP and spawn weight
	v = tuning_page
	if w != null and "debug_enemy_hp" in w:
		_build_tuning(v, w)

	# Health: the enemy-health curves, saved between runs (hp_curve.gd), so any screen can edit them
	_build_health(health_page)

	# The consumables used in runs
	v = items_page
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

	var ht := UI.button("Unlock all hero traits", 15, Color("5a3d8a"))
	ht.tooltip_text = "Unlocks every hero trait on this save, whatever its challenge says (they normally unlock from Quests > Challenges)."
	ht.pressed.connect(Meta.unlock_all_hero_traits)
	v.add_child(ht)
	var hn := UI.button("", 15, Color("5a3d8a"))
	hn.tooltip_text = "Runs start as on a fresh character: only the hero traits that need no challenge are active. Your unlocks are kept; this resets when the game closes."
	var hn_text := func(): hn.text = "Challenge hero traits in runs: OFF" if Meta.debug_no_hero_traits else "Challenge hero traits in runs: on"
	hn_text.call()
	hn.pressed.connect(func():
		Meta.debug_no_hero_traits = not Meta.debug_no_hero_traits
		hn_text.call())
	v.add_child(hn)

	v = tutorial_page
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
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

	for page in [run_page, weapons_page, tuning_page]:  # run-only pages, empty outside a run
		if page.get_child_count() == 0:
			var holder: Node = page.get_parent()
			tabs.remove_child(holder)
			holder.queue_free()

	var close := UI.button("Close", 16, Color("555c78"))
	close.custom_minimum_size.x = 160
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func(): main.close_debug_menu())
	root.add_child(close)
	_update_amounts()
	close.call_deferred("grab_focus")


## A tab page: a scrolling box named for the tab, sized so the panel always fits the screen.
func _page(tabs: TabContainer, title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(980, 380)
	tabs.add_child(sc)
	var box := UI.vbox(8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	return box


## F12 > Tuning (in a run): the world keeps these (World.debug_*), so they outlast closing the menu
## and apply to enemies spawned from then on. (Enemy health over time is on the Health tab.)
func _build_tuning(v: VBoxContainer, w) -> void:
	var packs: bool = w.pack_mode()
	v.add_child(UI.label("Spawning", 18, Color("ff8a3d")))
	var sp_note := UI.wrap_label(("Enemies arrive in packs here. Rate multiplies how many packs spawn each second. Map density multiplies every pack's size (the stage's own density times this: 1.5 turns a pack of 6 into 9). Spread is how far round its spot a pack lands. Each type's own pack size range is in the table below." if packs else "Rate multiplies how many enemies spawn each second (this mode has no packs).") + " Applies from now on, this run only.", 12, UI.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	sp_note.custom_minimum_size.x = 900
	v.add_child(sp_note)
	var sp := UI.hbox(10)
	v.add_child(sp)
	sp.add_child(UI.label("Packs per second x" if packs else "Spawn rate x", 14, UI.MUTED))
	var rate := _num_edit(str(w.debug_rate_mult), func(t: String):
		w.debug_rate_mult = clampf(float(t), 0.0, 10.0) if t.is_valid_float() else 1.0
		return str(w.debug_rate_mult))
	sp.add_child(rate)
	var dens: LineEdit = null
	var spr: LineEdit = null
	if packs:
		sp.add_child(UI.label("Map density x", 14, UI.MUTED))
		dens = _num_edit(str(w.debug_density), func(t: String):
			w.debug_density = clampf(float(t), 0.1, 10.0) if t.is_valid_float() else 1.0
			return str(w.debug_density))
		sp.add_child(dens)
		sp.add_child(UI.label("Spread (px)", 14, UI.MUTED))
		spr = _num_edit(str(w.debug_pack_spread), func(t: String):
			w.debug_pack_spread = clampf(float(t), 0.0, 400.0) if t.is_valid_float() else GameData.PACK_SPREAD
			return str(w.debug_pack_spread))
		sp.add_child(spr)
	var sp_reset := UI.button("Reset", 13, Color("6b3d3d"))
	sp_reset.pressed.connect(func():
		w.debug_rate_mult = 1.0
		w.debug_density = 1.0
		w.debug_pack_spread = GameData.PACK_SPREAD
		rate.text = "1.0"
		if dens != null:
			dens.text = "1.0"
			spr.text = str(GameData.PACK_SPREAD))
	sp.add_child(sp_reset)
	v.add_child(HSeparator.new())
	v.add_child(UI.label("Enemies on this map", 18, Color("ff8a3d")))
	v.add_child(UI.label("Base health and spawn weight replace the game's numbers (the weight is the share of spawns against the other types; 0 stops that type). Empty = default.", 12, UI.MUTED))
	var eg := GridContainer.new()
	eg.columns = 6 if packs else 5
	eg.add_theme_constant_override("h_separation", 12)
	eg.add_theme_constant_override("v_separation", 4)
	v.add_child(eg)
	for h in ["Enemy", "Base HP", "Spawn weight"] + (["Pack size"] if packs else []) + ["From", "Default HP / weight"]:
		eg.add_child(UI.label(h, 12, UI.MUTED))
	for id in w.stage["enemies"]:
		var d: Dictionary = GameData.ENEMIES[id]
		var nm := UI.label(String(id).capitalize().replace("_", " "), 14, d["color"])
		nm.custom_minimum_size.x = 150
		eg.add_child(nm)
		eg.add_child(_override_edit(w.debug_enemy_hp, id, float(d["hp"])))
		eg.add_child(_override_edit(w.debug_enemy_weight, id, float(d["weight"])))
		if packs:
			eg.add_child(_pack_edit(w.debug_enemy_pack, id, GameData.ENEMY_PACKS.get(id, [1, 1])))
		eg.add_child(UI.label("%d:%02d" % [int(d["from"]) / 60, int(d["from"]) % 60], 13, UI.MUTED))
		eg.add_child(UI.label("%s / %s" % [d["hp"], d["weight"]], 13, UI.MUTED))
	var clear := UI.button("Reset enemy overrides", 13, Color("6b3d3d"))
	clear.pressed.connect(func():
		w.debug_enemy_hp.clear()
		w.debug_enemy_weight.clear()
		w.debug_enemy_pack.clear()
		for ch in eg.get_children():
			if ch is LineEdit:
				ch.text = "")
	v.add_child(clear)


## F12 > Health: the two enemy-health curves as a draggable line graph (hp_curve.gd). Edits apply to
## enemies spawned from then on and are saved when you let go of a point, so they carry over to the
## next run and into the build.
func _build_health(v: VBoxContainer) -> void:
	var HpCurve = preload("res://scripts/run/hp_curve.gd")
	HpCurve.ensure_loaded()
	v.add_child(UI.label("Enemy health over the run", 18, Color("ff8a3d")))
	v.add_child(UI.wrap_label("Drag a point. Blue: every enemy's health multiplier. Orange: extra on top for elites, champions and Warchiefs (not the boss). Applies to enemies spawned from then on; saved when you let go (data/hp_curve.json).", 12, UI.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	var graph := Control.new()
	graph.set_script(preload("res://scripts/ui/hp_curve_graph.gd"))
	v.add_child(graph)
	var readout := UI.label("Hover a point to read it.", 14, UI.MUTED)
	v.add_child(readout)
	graph.hovered.connect(func(t: String): readout.text = t if t != "" else "Hover a point to read it.")
	var row := UI.hbox(10)
	v.add_child(row)
	var rn := UI.button("Reset blue to default", 13, Color("2d4a6b"))
	rn.pressed.connect(func():
		HpCurve.reset_normal()
		HpCurve.save()
		graph.queue_redraw())
	row.add_child(rn)
	var rm := UI.button("Reset orange to default", 13, Color("7a4a1f"))
	rm.pressed.connect(func():
		HpCurve.reset_modified()
		HpCurve.save()
		graph.queue_redraw())
	row.add_child(rm)


## A number box that commits on Enter or when it loses focus. `commit` takes the text and returns
## the text to show (so bad input snaps to something valid).
func _num_edit(text: String, commit: Callable) -> LineEdit:
	var ed := LineEdit.new()
	ed.text = text
	ed.custom_minimum_size = Vector2(80, 30)
	ed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var done := func(_t = ""):
		ed.text = commit.call(ed.text)
	ed.text_submitted.connect(done)
	ed.focus_exited.connect(done)
	return ed


## A box for one enemy type's pack size override: "6" or "6-10" (empty = the game's `default` range).
func _pack_edit(store: Dictionary, id: String, default: Array) -> LineEdit:
	var show := func(a: Array) -> String:
		return str(a[0]) if int(a[0]) == int(a[1]) else "%d-%d" % [a[0], a[1]]
	var ed := _num_edit("" if not store.has(id) else show.call(store[id]), func(t: String):
		var parts := t.strip_edges().split("-")
		var lo := parts[0].strip_edges()
		var hi := parts[parts.size() - 1].strip_edges()
		if lo.is_valid_int() and hi.is_valid_int() and int(lo) >= 1 and int(hi) >= int(lo) and [int(lo), int(hi)] != [int(default[0]), int(default[1])]:
			store[id] = [int(lo), int(hi)]
			return show.call(store[id])
		store.erase(id)
		return "")
	ed.placeholder_text = show.call(default)
	return ed


## A box for one enemy's override of `store[id]` (empty = the game's `default`).
func _override_edit(store: Dictionary, id: String, default: float) -> LineEdit:
	var ed := _num_edit("" if not store.has(id) else str(store[id]), func(t: String):
		if t.is_valid_float() and float(t) >= 0.0 and float(t) != default:
			store[id] = float(t)
			return str(float(t))
		store.erase(id)
		return "")
	ed.placeholder_text = str(default)
	return ed


## 60 gems in the middle of one GOBLIN_CLUSTER_CELL square, ~2,000 px from the hero (off screen).
func _debug_gem_cluster(w) -> void:
	var cs: float = GameData.GOBLIN_CLUSTER_CELL
	var at: Vector2 = w.player.position + Vector2.from_angle(randf() * TAU) * 2000.0
	var centre := Vector2(floorf(at.x / cs) + 0.5, floorf(at.y / cs) + 0.5) * cs
	for i in 60:
		if w.xp_gems >= w.MAX_XP_GEMS:
			break
		w.spawn_pickup("xp", centre + Vector2.from_angle(randf() * TAU) * randf_range(10.0, cs * 0.45), randi_range(1, 3))
	w.goblin_cd = 0.0
	w.goblin_check_t = 0.0


## Tops the floor up to 1,700 gems scattered 1,200-4,000 px from the hero.
func _debug_gem_flood(w) -> void:
	while w.xp_gems < 1700:
		w.spawn_pickup("xp", w.player.position + Vector2.from_angle(randf() * TAU) * randf_range(1200.0, 4000.0), randi_range(1, 3))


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
