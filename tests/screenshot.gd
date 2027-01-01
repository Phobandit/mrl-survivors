extends Node
## Captures a screenshot of a menu screen for layout checks, then quits.
## Usage: godot --path . res://tests/screenshot.tscn -- <screen> <out.png> [pull]
##   screen: menu (Select User) | pc <page> | collection | setup | settings | debug | (run modes)
##   owned: unlock sample heroes (heroes only)
## Saving goes to a private test folder (Meta.begin_test_sandbox), so this never changes real progress.

const MainScript = preload("res://scripts/main.gd")


## Plays the tutorial until it reaches step `want`: does what each step asks (Got it, the
## notification, the highlighted icon or button; the first run is abandoned at once).
func _play_tutorial_to(main, want: String) -> void:
	for guard in 600:
		await get_tree().process_frame
		var id: String = Tutorial.step_id()
		if id == want or id == "":
			break
		var t: Control = Tutorial._target
		if id == "eq_wait":  # Daisy waits for a run: as if one just ended
			Tutorial.notify("standard_run_ended")
			main.show_run_setup("pc")
			continue
		if id == "first_run":
			if main.current.has_method("abandon_run") and main.current.running:
				main.current.abandon_run()
				await get_tree().process_frame
				main.show_run_setup()
			continue
		if t == null:
			continue  # messages still arriving
		if Tutorial._bubble_ok.is_visible_in_tree():
			if Tutorial._bubble_ok.disabled:
				continue  # the messages are still arriving
			Tutorial._bubble_ok.pressed.emit()
		elif t.has_method("tutorial_activate"):
			t.tutorial_activate()
		elif t.has_method("open"):
			t.open()
		elif t is BaseButton:
			t.pressed.emit()
		for i in 4:
			await get_tree().process_frame
	await get_tree().create_timer(0.8).timeout  # messages land, the highlight settles


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var screen: String = args[0] if args.size() > 0 else "menu"
	var out: String = args[1] if args.size() > 1 else "user://screenshot.png"
	Meta.begin_test_sandbox()  # saves go to this process's own folder, never the real ones

	var main = MainScript.new()
	add_child(main)
	if "stocked" in args:  # some crystals and consumables
		Meta.crystals = 2400
		Meta.stock = {"reroll": 2, "banish": 1}
	if "traits_locked" in args:  # no hero traits earned yet (Start Run shows locks)
		Meta.hero_traits_unlocked = {}
	var lang_arg := args.find("lang")  # lang <code>: show the screen in that language (not saved)
	if lang_arg >= 0 and lang_arg + 1 < args.size():
		Loc.set_language(args[lang_arg + 1], false)
	var hero_arg := args.find("hero")  # hero <id>: play as this hero (run modes; sandboxed)
	if hero_arg >= 0 and hero_arg + 1 < args.size() and GameData.HEROES.has(args[hero_arg + 1]):
		Meta.heroes[args[hero_arg + 1]] = maxi(1, int(Meta.heroes.get(args[hero_arg + 1], 0)))
		Meta.selected_hero = args[hero_arg + 1]
	if "gear" in args:  # an inventory of rolled items, one worn in every slot but the ring (sandboxed)
		seed(7)
		for slot in GameData.EQUIP_SLOTS:
			for rarity in [0, 1, 2]:
				var it := Meta.add_item(GameData.roll_equipment(slot, rarity))
				if rarity == (2 if slot in ["necklace", "gloves"] else 1) and slot != "ring":
					Meta.equipped[slot] = it["uid"]
		for i in 14:
			Meta.add_item(GameData.roll_equipment(GameData.EQUIP_SLOTS.pick_random(), [0, 0, 0, 1, 1, 2].pick_random()))
		Meta.gear[2]["locked"] = true
		randomize()
	match screen:
		"collection":
			if "records" in args:  # sample records for the selected hero (sandboxed)
				Meta.hero_stats[Meta.selected_hero] = {"runs": 14, "wins": 3, "play_time": 4870.0, "kills": 9312, "best_kills": 1874, "elite_kills": 41, "boss_kills": 3, "best_level": 34, "best_time": 712.0, "crystals": 1960}
			main.show_pc("desktop")  # (weapons moved to the Glossary app: use `pc glossary`)
		"setup":  # setup [owned] [vixen] [records] [test_lab] [details [<hero id>]]: the pre-run screen
			if "owned" in args:  # preview with a few heroes unlocked (save is restored after)
				Meta.heroes["solenne"] = 2
				Meta.heroes["vesper"] = 1
				Meta.relics["whetstone"] = 2
			if "vixen" in args:
				Meta.heroes["vixen"] = 1
				Meta.selected_hero = "vixen"
			if "records" in args:  # sample records for the selected hero (sandboxed)
				Meta.hero_stats[Meta.selected_hero] = {"runs": 14, "wins": 3, "play_time": 4870.0, "kills": 9312, "best_kills": 1874, "elite_kills": 41, "boss_kills": 3, "best_level": 34, "best_time": 712.0, "crystals": 1960}
			if "test_lab" in args:  # the Test Lab app's pre-run screen
				main.show_test_lab("pc")
			else:
				main.show_run_setup()
			if "stage" in args:  # the stage page (after Next)
				await get_tree().process_frame
				main.current.show_stage_page()
			if "details" in args:  # the hero popup, on the active hero or the one named after it
				await get_tree().process_frame
				var di := args.find("details")
				main.current.show_details(args[di + 1] if di + 1 < args.size() and GameData.HEROES.has(args[di + 1]) else "")
			var tt := args.find("trait_tip")  # trait_tip <n>: the n-th hero trait's hover tooltip, drawn beside its card
			if tt >= 0 and tt + 1 < args.size():
				await get_tree().process_frame
				await get_tree().process_frame
				var tid: String = GameData.HERO_TRAITS[Meta.selected_hero][int(args[tt + 1])]["id"]
				var card = main.current.find_child("Trait_" + tid, true, false)
				var tip: Control = card._make_custom_tooltip("")
				main.current.add_child(tip)
				tip.position = card.global_position + Vector2(card.size.x + 8.0, 0.0)
		"tutorial":  # tutorial <step id>: the new-player tutorial played up to that step (tutorial.gd STEPS)
			var want: String = args[2] if args.size() > 2 else "parley_icon"
			Meta.no_tutorial = false
			Meta.crystals = 0
			load("res://scripts/story/story_director.gd").time_scale = 0.05
			load("res://scripts/ui/pc/save_slot_manager.gd").active_slot = 1  # shown as logged in, keeping the loaded save
			Meta.tutorials_off = false  # (this PC's setting; not saved)
			Tutorial.restart()
			if want.begins_with("eq_") or want.begins_with("daisy"):  # Daisy's part: start there
				Meta.tutorial = "daisy"
				Tutorial.reload()
			main.show_pc("desktop")
			await _play_tutorial_to(main, want)
		"feedback":  # F5's feedback note box over a run (nothing is saved)
			main.start_run()
			for i in 40:
				await get_tree().physics_frame
			main.feedback.out_dir = ProjectSettings.globalize_path("user://screenshot_feedback")  # never the project's inbox
			main.feedback.pending_path = "user://screenshot_feedback_pending.json"
			if "panel" in args:  # feedback panel [edit]: earlier notes in the side panel (one being edited)
				main.feedback.notes = [
					{"time": "2026-12-01 04:08:05", "screen": "PC - desktop - window: Royal Parlor - language en", "text": "The equipment summons tab shouldn't let players buy banners yet.", "shot": ""},
					{"time": "2026-12-01 04:12:47", "screen": "PC - desktop - language en", "text": "On the feedback menu, I want a side panel with this session's notes.", "shot": ""},
					{"time": "2026-12-01 05:13:25", "screen": "Run - Test Lab, Moonlit Meadow, 00:19, level 3 - level-up menu open - language en", "text": "Remove the directional markers for shrines.", "shot": ""},
				]
			main.feedback.open()
			main.feedback._text.text = "The level-up cards are hard to read on the bright stage.\nMaybe a darker card background?"
			if "edit" in args:  # (the draft above is kept while the note is edited)
				main.feedback.edit_note(1)
			await get_tree().process_frame
			if "save" in args:  # checks the note's screenshot is written (into user://, then removed)
				main.feedback.save_note()
				var shot: String = main.feedback.notes[-1]["shot"]
				var full: String = main.feedback.out_dir.path_join(shot)
				print("FEEDBACKSHOT: %s exists=%s size=%s" % [shot, FileAccess.file_exists(full), Image.load_from_file(full).get_size() if FileAccess.file_exists(full) else Vector2i.ZERO])
				DirAccess.remove_absolute(full)
				main.feedback.notes = []
				main.feedback.flushed = true
		"quests":  # quests [weekly|challenges]: the Quests app (a placeholder: "Coming Soon!")
			load("res://scripts/ui/pc/save_slot_manager.gd").active_slot = 1
			main.show_pc("desktop")
			await get_tree().process_frame
			main.current.page.open_window(load("res://scripts/ui/pc/quests/quests_window.gd"))
			for k in 4:
				await get_tree().process_frame
			for t in ["weekly", "challenges"]:
				if t in args:
					main.current.page.window.show_tab(t)
			await get_tree().process_frame
			print("QUESTWIN size %s" % main.current.page.window.size)
		"equipment":  # the Equipment app: a doll partly worn, a list of items (drag = a body armor being dragged)
			load("res://scripts/ui/pc/save_slot_manager.gd").active_slot = 1
			seed(7)
			Meta.gear.clear()
			Meta.equipped.clear()
			for slot in GameData.EQUIP_SLOTS:
				for r in [0, 1, 2]:
					if randf() < 0.75:
						Meta.add_item(GameData.roll_equipment(slot, r))
			for slot in ["helmet", "necklace", "gloves", "ring"]:
				for it in Meta.gear:
					if it["slot"] == slot:
						Meta.equip_item(int(it["uid"]))
						break
			main.show_pc("desktop")
			await get_tree().process_frame
			main.current.page.open_window(load("res://scripts/ui/pc/equipment/equipment_window.gd"))
			for k in 4:
				await get_tree().process_frame
			var win = main.current.page.window
			if "drag" in args:
				var body = Meta.gear.filter(func(i): return i["slot"] == "body")[0]
				win.select(str(body["uid"]))
				win.dragging = {"equip_uid": int(body["uid"]), "slot": "body"}
				win._style_sockets()
			await get_tree().process_frame
			if "measure" in args:
				print("EQWIN size %s content %s" % [win.size, win.content.size])
				for n in win.find_children("*", "Control", true, false):
					if n.size.y > 700 or n.get_combined_minimum_size().y > 700:
						print("  TALL %s (%s) size %s min %s" % [n.name, n.get_class(), n.size, n.get_combined_minimum_size()])
		"tutorial_skip":  # Esc during the tutorial: the skip prompt (all = "Turn off all tutorials" ticked)
			load("res://scripts/ui/pc/save_slot_manager.gd").active_slot = 1
			Meta.no_tutorial = false
			Meta.tutorial = "survivors"
			main.show_pc("desktop")
			await get_tree().process_frame
			Tutorial.reload()
			for i in 10:
				await get_tree().process_frame
			Tutorial.open_ask()
			if "all" in args:
				Tutorial._ask_all.button_pressed = true
			for i in 3:
				await get_tree().process_frame
		"settings":  # the PC Settings window (volume, language, records, controls, reset)
			load("res://scripts/ui/pc/save_slot_manager.gd").active_slot = 1  # shown as logged in, keeping the loaded save
			main.show_pc("desktop")
			await get_tree().process_frame
			main.current.page.open_settings()
		"pc":  # pc [disclaimer|boot|login|desktop|start|settings|parley|parley_dm|parley_empty]: the PC menu at that page (default login)
			var SaveSlots = load("res://scripts/ui/pc/save_slot_manager.gd")
			var page := "login"
			if "named" in args:  # sample users (in the sandbox): User 1 named, User 2 a pre-names save, User 3 new
				Meta.profile_name = "Mika"
				Meta.save_game()
				Meta.save_path = Meta.slot_path(1)
				Meta.profile_name = ""
				Meta.save_game()
				Meta.use_slot(0)
			if "delete_box" in args:  # Select User asking to confirm deleting User 1
				main.show_pc("login")
				await get_tree().process_frame
				main.current.page.select(0)
				main.current.page.open_delete_box()
			if "name_box" in args:  # Select User with the name box open on the new user, a name typed
				main.show_pc("login")
				await get_tree().process_frame
				var lp = main.current.page
				lp.select(2)
				lp.log_in()
				await get_tree().process_frame
				lp.name_edit.text = "Rin"
				lp.name_edit.caret_column = 3
				lp._update_name_box()
			for a in args:
				if a in ["disclaimer", "boot", "login", "desktop", "start", "settings", "parley", "parley_dm", "parley_empty", "parley_patch", "parley_mrls", "daisy", "daisy_chat", "parlor", "parlor_hero", "parlor_equipment", "parlor_shop", "parlor_consumables", "parlor_rates", "parlor_results", "parlor_star", "parlor_relic", "parlor_toy_results", "collection", "collection_dolls", "collection_figures", "collection_merch", "collection_detail", "glossary"]:
					page = a
			if page in ["desktop", "start", "settings", "parley", "parley_dm", "parley_empty", "parley_patch", "parley_mrls", "daisy", "daisy_chat", "parlor", "parlor_hero", "parlor_equipment", "parlor_shop", "parlor_consumables", "parlor_rates", "parlor_results", "parlor_star", "parlor_relic", "parlor_toy_results", "collection", "collection_dolls", "collection_figures", "collection_merch", "collection_detail", "glossary"]:
				SaveSlots.active_slot = 0 if "named" in args else 1  # shown as logged in, keeping the loaded save
				main.show_pc("desktop")
			elif not "name_box" in args and not "delete_box" in args:
				main.show_pc(page)
			if page == "disclaimer":  # held at the end, prompt shown
				var d = main.current.page
				d._t = d.prompt_time() + 0.5
				d._process(0.0)
				d.set_process(false)
			if page == "boot":
				main.current.page.set_process(false)  # hold the boot screen
				main.current.page._bar.value = 0.6
			await get_tree().process_frame
			if "tasks" in args:  # tasks: Quests and Parley open first, then minimized by the page's window (taskbar buttons)
				for app in load("res://scripts/ui/pc/pc_apps.gd").APPS:
					if app["id"] in ["quests", "parley"]:
						main.current.open_app(app)
				await get_tree().process_frame
				main.current.page.minimize_window(main.current.page.window)
			if page == "start":
				main.current.page.open_start_menu()
			if page == "settings":
				main.current.page.open_settings()
			if page in ["daisy", "daisy_chat"]:  # first Settings visit: Daisy's welcome arrives
				var Story = load("res://scripts/story/story_director.gd")
				Story.time_scale = 0.05
				main.current.page.open_settings()
				await get_tree().create_timer(0.6).timeout
				if page == "daisy_chat":
					main.current.page.window.close()
					main.current.page.open_conversation("dm_daisy")
			if page == "glossary":  # Glossary app: glossary [<weapon id> | status] [scrolled]
				for app in load("res://scripts/ui/pc/pc_apps.gd").APPS:
					if app["id"] == "glossary":
						main.current.open_app(app)
				await get_tree().process_frame
				var gw = main.current.page.window
				for a in args:
					if GameData.WEAPONS.has(a) or a == "status":
						gw._show(a)
				if "scrolled" in args:
					await get_tree().process_frame
					gw.detail_scroll.scroll_vertical = 100000
			if page.begins_with("collection"):  # Collection app: collection (dolls) / _dolls / _figures / _merch / _detail
				Meta.relics = {}  # a sample collection (sandboxed): most toys owned, a few missing, one maxed
				var k := 0
				for rid in GameData.RELICS:
					if k % 5 != 3:
						Meta.relics[rid] = [1, 3, 7, 12, 2][k % 5]
					k += 1
				Meta.relics["hourglass"] = GameData.MAX_RELIC_COPIES
				for app in load("res://scripts/ui/pc/pc_apps.gd").APPS:
					if app["id"] == "collection":
						main.current.open_app(app)
				await get_tree().process_frame
				var cw = main.current.page.window
				match page:
					"collection_figures":
						cw.show_case(1)
					"collection_merch":
						cw.show_case(0)
					"collection_detail":  # Ember Brazier's doll: a once-owned effect in the panel
						cw.show_case(2)
						await get_tree().process_frame
						cw.show_toy("ember_brazier")
			if page.begins_with("parlor"):  # Royal Parlor app: parlor (Featured) / _hero / _equipment / _shop / _rates / _results / _star
				for app in load("res://scripts/ui/pc/pc_apps.gd").APPS:
					if app["id"] == "parlor":
						main.current.open_app(app)
				await get_tree().process_frame
				var pa = main.current.page.window
				match page:
					"parlor_hero", "parlor_equipment", "parlor_shop", "parlor_consumables", "parlor_rates", "parlor_relic":
						if page == "parlor_rates":  # a couple of summons for the history list
							Meta.crystals += 1800
							pa.summon("hero_common", 10)
							Meta.tutorial = "done"  # (Equipment Banners open after the equipment tutorial)
							pa.summon("equip_common", 10)
						pa.show_tab(page.substr(7))
						if page == "parlor_consumables" and "buy" in args:  # the Buy popup open on an Echo Charm, 3 chosen
							await get_tree().process_frame
							pa.find_child("Buy_echo", true, false).pressed.emit()
							await get_tree().process_frame
							pa.find_child("Plus", true, false).pressed.emit()
							pa.find_child("Plus", true, false).pressed.emit()
					"parlor_toy_results":  # a 10x Legendary Mystery Box
						seed(5)
						Meta.tokens["gold_key"] = 12
						pa.summon("relic_legend", 10)
					"parlor_results":
						seed(11)
						Meta.tokens["gold_sigil"] = 12
						pa.summon("hero_legend", 10)
					"parlor_star":  # a full Starlight meter: the free summon is ready
						Meta.starlight["hero"] = GameData.STARLIGHT_MAX
						pa.show_tab("hero", "starlight")
			if page.begins_with("parley"):  # Parley open on #general, a DM, or the empty #off-topic
				for app in load("res://scripts/ui/pc/pc_apps.gd").APPS:
					if app["id"] == "parley":
						main.current.open_app(app)
				await get_tree().process_frame
				var pw = main.current.page.window
				if page == "parley_dm":
					pw.show_dms()
				elif page == "parley_empty":
					pw.open_thread("mrl_fanclub/off_topic")
				elif page == "parley_mrls":  # MRL Fanclub > #mrl-s (the newest messages)
					pw.open_thread("mrl_fanclub/mrl_s")
				elif page == "parley_patch":  # MRL Fanclub > #patch-notes (the bot's patch notes, the Mod group)
					pw.open_thread("mrl_fanclub/patch_notes")
		"debug":  # the debug panel over the PC desktop (Start > Debug), after pressing a few of its buttons
			load("res://scripts/ui/pc/save_slot_manager.gd").active_slot = 1  # shown as logged in, keeping the loaded save
			main.show_pc("desktop")
			await get_tree().process_frame
			main.current.page.debug_requested.emit()
			await get_tree().process_frame
			await get_tree().process_frame
			var d = main.debug_menu
			var before := Meta.currency("crystals")
			d._change("crystals", 1000)
			d._change("gold_sigil", 10)
			print("DEBUG: open=%s crystals %d -> %d, gold sigils=%d" % [d != null, before, Meta.currency("crystals"), Meta.currency("gold_sigil")])
		"vixen_run":  # Vixen Voss in a run, pistol maxed with Akimbo + Quickdraw, mid-fight
			Meta.heroes["vixen"] = 1
			Meta.selected_hero = "vixen"
			Meta.selected_stage = "meadow"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			var wp = w.player.weapons["pistol"]
			while wp.level < wp.max_level():
				w.player.apply_upgrade({"kind": "weapon", "id": "pistol"})
			for tier in GameData.trait_tiers("pistol"):  # (the third tier's second option)
				w.player.apply_upgrade({"kind": "add_trait", "id": "pistol", "trait": GameData.tier_choices("pistol", tier)[1 if tier == 2 else 0]["id"]})
			w.time = 200.0
			w.player.xp_next = 999999.0  # no level-up menu covering the shot
			Input.action_press("move_left")
			await get_tree().create_timer(2.5).timeout
			Input.action_release("move_left")
			get_tree().paused = true
		"guns":  # every new gun maxed with mixed traits, mid-fight (shield, shells, stuns); "lab" = Test Lab look
			Meta.selected_stage = "meadow"
			if "lab" in args:
				main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			var picks := {"shotgun": [1, 0, 1, 0, 1], "smg": [0, 1, 1, 0, 0], "rifle": [1, 0, 0, 1, 0],
				"launcher": [0, 1, 1, 0, 1], "riot_shield": [0, 0, 0, 1, 1]}
			if "axe" in args:  # guns axe: Great-Axe + Tactical Grenades
				picks = {"greataxe": [1, 0, 0, 1, 0], "grenade": [1, 1, 1, 0, 0]}
			elif "rapier" in args:  # guns rapier: Duelist's Rapier + Tactical Grenades
				picks = {"rapier": [1, 0, 0, 0, 1], "grenade": [0, 0, 0, 1, 1]}
			for wid in picks:
				if not w.player.weapons.has(wid):
					w.player.add_weapon(wid)
				var wp = w.player.weapons[wid]
				while wp.level < wp.max_level():
					w.player.apply_upgrade({"kind": "weapon", "id": wid})
				for tier in picks[wid].size():
					w.player.apply_upgrade({"kind": "add_trait", "id": wid, "trait": GameData.tier_choices(wid, tier)[picks[wid][tier]]["id"]})
			w.time = 240.0
			w.player.xp_next = 999999.0
			for k in 40:
				w.spawn_enemy(["skeleton", "bat", "brute"][k % 3], w.player.position + Vector2.from_angle(k * 0.7) * randf_range(140.0, 380.0), k == 5)
			Input.action_press("move_right")
			await get_tree().create_timer(2.2).timeout
			Input.action_release("move_right")
			get_tree().paused = true
		"dodge":  # mid-dash with afterimages, then Space pressed as a level-up opens (must be ignored)
			Meta.selected_stage = "meadow"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.xp_next = 999999.0
			for k in 14:
				w.spawn_enemy("skeleton", w.player.position + Vector2.from_angle(k * 0.45) * randf_range(90.0, 220.0), false)
			Input.action_press("move_right")
			await get_tree().create_timer(0.4).timeout
			var start_x: float = w.player.position.x
			var space := InputEventKey.new()
			space.physical_keycode = KEY_SPACE
			space.keycode = KEY_SPACE
			space.pressed = true
			Input.parse_input_event(space)
			await get_tree().create_timer(0.09).timeout
			Input.action_release("move_right")
			get_tree().paused = true
			print("DODGE: dodges=%d dodging=%s moved %.0f px, cooldown %.2f" % [w.player.dodges, w.player.is_dodging(), w.player.position.x - start_x, w.player.dodge_cd])
			# Release Space, then press it again the moment a level-up menu appears.
			var up := InputEventKey.new()
			up.physical_keycode = KEY_SPACE
			up.keycode = KEY_SPACE
			Input.parse_input_event(up)
			await get_tree().process_frame
			get_tree().paused = false
			w.hud.show_level_up(w.player.get_upgrade_options())
			get_tree().paused = true
			await get_tree().process_frame
			Input.parse_input_event(space)
			await get_tree().process_frame
			await get_tree().process_frame
			print("GUARD: menu still open after early Space = %s (mode=%s)" % [w.hud.mode == "level", w.hud.mode])
			w.hud._close_modal()
			w.hud.mode = ""
		"bosses":  # all three bosses side by side, frozen, zoomed in (one enraged: "enraged"; "skin" = Test Lab's terminal look, with hand-made art)
			Meta.selected_stage = "meadow"
			if "skin" in args:
				main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.xp_next = 999999.0
			for wp in w.player.weapons.values():
				wp.process_mode = Node.PROCESS_MODE_DISABLED
			w.camera.zoom = Vector2(1.7, 1.7)
			w.camera.position_smoothing_enabled = false
			w.camera.offset = Vector2(0, 500)
			w.hud.visible = false
			var center: Vector2 = w.player.position + w.camera.offset
			var x := -250.0
			for bid in GameData.BOSSES:
				var b = w.BossScript.new()
				b.setup_boss(w, GameData.BOSSES[bid])
				b.position = center + Vector2(x, 10)
				b.speed = 0.0
				b.attack_cd = 999.0
				b.enraged = "enraged" in args
				w.enemy_layer.add_child(b)
				x += 250.0
			await get_tree().create_timer(0.5).timeout
			get_tree().paused = true
		"park":  # park <out> [x y] [zoom]: Test Lab's park with the hero standing at x y, no HUD or weapons
			Meta.selected_stage = "meadow"
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.xp_next = 999999.0
			for wp in w.player.weapons.values():
				wp.process_mode = Node.PROCESS_MODE_DISABLED
			if args.size() > 3 and args[2].is_valid_float():
				w.player.position = Vector2(float(args[2]), float(args[3]))
			var zoom := float(args[4]) if args.size() > 4 and args[4].is_valid_float() else 1.0
			w.camera.zoom = Vector2(zoom, zoom)
			w.camera.position_smoothing_enabled = false
			w.hud.visible = false
			if "items" in args:  # every gem size, crystals and one shrine of each power-up around the hero
				var at: Vector2 = w.player.position
				var kinds := [["xp", 1], ["xp", 5], ["xp", 12], ["crystal", 1]]
				for k in kinds.size():
					for i in 6:
						w.spawn_pickup(kinds[k][0], at + Vector2(-260 + i * 26, 90 + k * 40), kinds[k][1])
				var ids: Array = GameData.POWERUPS.keys()
				for i in ids.size():
					w.spawn_shrine(at + Vector2(-250 + i * 100, -90), ids[i])
			if "props" in args:  # each breakable three times: whole, damaged and hit-flashing
				for i in 3:
					var ids: Array = ["crate", "urn", "cluster"]
					for j in 3:
						w.spawn_prop(ids[i], w.player.position + Vector2(-220 + i * 200 + j * 58, 90))
						var p = w.enemies.back()
						if j > 0:
							p.hp = p.max_hp * 0.5
						if j == 2:
							p.flash = 5.0
						p.queue_redraw()
			await get_tree().create_timer(0.6).timeout
			get_tree().paused = true
		"bestiary":  # bestiary [zoom]: every enemy type in a row, one elite, frozen, camera zoomed in
			Meta.selected_stage = "meadow"
			if "skin" in args:  # skin = Test Lab's terminal look (hand-made hero and enemy sprites)
				main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.xp_next = 999999.0
			for wp in w.player.weapons.values():
				wp.process_mode = Node.PROCESS_MODE_DISABLED
			var zoom := float(args[2]) if args.size() > 2 and args[2].is_valid_float() else 2.6
			w.camera.zoom = Vector2(zoom, zoom)
			w.camera.position_smoothing_enabled = false
			# The hero stays off screen, above, unless "hero <id>" asks to see one: then in the gap
			# between the last column and the elite
			w.camera.offset = Vector2(0, 400) if hero_arg < 0 else Vector2(-150, -75)
			w.hud.visible = false
			var pp: Vector2 = w.player.position + w.camera.offset
			var ids: Array = GameData.ENEMIES.keys()
			var per_row := 5
			for i in ids.size():
				@warning_ignore("integer_division")
				var row := i / per_row
				var e = w.spawn_enemy(ids[i], pp + Vector2(-210 + (i % per_row) * 75, -80 + row * 72), false)
				e.speed = 0.0
				e.ability = ""
			var el = w.spawn_enemy("brute", pp + Vector2(190, -10), true)
			el.speed = 0.0
			el.ability = ""
			await get_tree().create_timer(0.4).timeout
			get_tree().paused = true
		"abilities":  # one of each ability-user near the player, all caught mid-telegraph
			Meta.selected_stage = "meadow"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.xp_next = 999999.0
			for wp in w.player.weapons.values():  # hold fire so nothing dies before the shot
				wp.process_mode = Node.PROCESS_MODE_DISABLED
			var pp: Vector2 = w.player.position
			var cast := {"brute": Vector2(230, 40), "skeleton": Vector2(-260, -120), "ash_knight": Vector2(-60, 230),
				"bat": Vector2(-170, 40), "wraith": Vector2(330, -230), "imp": Vector2(120, -230), "magma_brute": Vector2(-300, 150)}
			for tid in cast:
				var e = w.spawn_enemy(tid, pp + cast[tid], tid == "brute")
				e.ab_cd = 0.0
			await get_tree().create_timer(0.3).timeout
			print("ABILITIES: %s" % str(w.ability_uses))
			get_tree().paused = true
		"propaim":  # each aiming weapon alone vs. 5 containers and no enemies: how many does it break?
			Meta.selected_stage = "meadow"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.xp_next = 999999.0
			w.boss_defeated = true      # stops enemy and prop spawning for a clean test...
			w.victory_timer = 99999.0   # ...without ending the run
			for e in w.enemies:
				if not e.is_prop:
					e.dead = true
					e.visible = false
			w.enemies_dirty = true
			# Priority check: an enemy 200 px away vs. a crate at 150 px (enemy wins) and 120 px (crate wins).
			w.spawn_enemy("skeleton", w.player.position + Vector2(200, 0), false)
			w.spawn_prop("crate", w.player.position + Vector2(-150, 0))
			await get_tree().physics_frame
			var pick1 = w.nearest_enemy(w.player.position, 400.0)
			var far_crate = w.enemies.filter(func(e): return e.is_prop and not e.dead and e.position.distance_to(w.player.position) < 160.0)[0]
			far_crate.position = w.player.position + Vector2(-120, 0)
			var pick2 = w.nearest_enemy(w.player.position, 400.0)
			print("PRIORITY: enemy@200 vs crate@150 -> %s; vs crate@120 -> %s" % ["prop" if pick1.is_prop else "enemy", "prop" if pick2.is_prop else "enemy"])
			for e in w.enemies:
				if not e.dead:
					e.dead = true
					e.visible = false
			w.enemies_dirty = true
			var results: PackedStringArray = []
			for wid in ["pistol", "shotgun", "smg", "rifle", "launcher", "riot_shield"]:
				for old in w.player.weapons.values():  # switch off (not free: its shots may still be flying)
					old.process_mode = Node.PROCESS_MODE_DISABLED
					old.visible = false
				w.player.add_weapon(wid)
				for e in w.enemies:  # clear leftovers from the last weapon
					if e.is_prop and not e.dead:
						e.dead = true
						e.visible = false
						w.prop_count -= 1
				w.enemies_dirty = true
				await get_tree().physics_frame
				var before: int = w.props_broken
				for k in 5:
					w.spawn_prop("urn" if k % 2 == 0 else "crate", w.player.position + Vector2.from_angle(k * TAU / 5.0) * 110.0)
				await get_tree().create_timer(4.0).timeout
				results.append("%s %d/5" % [wid, w.props_broken - before])
			print("PROPAIM: " + ", ".join(results))
			get_tree().paused = true
		"emberfall":  # Stage 2 at boss time: the Ember Tyrant calling meteors and leaving lava
			Meta.stages_cleared["meadow"] = 1
			Meta.selected_stage = "emberfall"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.time = GameData.RUN_LENGTH - 0.5
			await get_tree().create_timer(1.2).timeout
			w.boss.position = w.player.position + Vector2(260, -40)
			w.boss._meteors()
			for i in 6:
				w.spawn_hazard(w.player.position + Vector2(-220 + i * 30, 120 + i * 8), 34.0, 0.0, 0.0, 16.0, 3.0)
			await get_tree().create_timer(0.6).timeout
			get_tree().paused = true
		"frostveil", "frostveil_mobs":  # Stage 3: the Rime Sovereign's icicles + shard fan, or its foes
			Meta.stages_cleared["meadow"] = 1
			Meta.stages_cleared["emberfall"] = 1
			Meta.selected_stage = "frostveil"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.xp_next = 1e9
			w.events.next_t = 1e9
			if screen == "frostveil_mobs":
				w.time = 330.0
				var pp: Vector2 = w.player.position
				var i := 0
				for id in w.stage["enemies"]:
					w.spawn_enemy(id, pp + Vector2(-260 + i * 130, -150), false)
					w.spawn_enemy(id, pp + Vector2(-260 + i * 130, 170), i == 3)
					i += 1
				w.spawn_hazard(pp + Vector2(-90, 40), 40.0, 0.0, 0.0, 0.0, 5.0, GameData.CHILL_COLOR, 0.4)
				w.player.apply_chill(0.35, 5.0)
				await get_tree().create_timer(0.5).timeout
			else:
				w.time = GameData.RUN_LENGTH - 0.5
				await get_tree().create_timer(1.2).timeout
				w.boss.position = w.player.position + Vector2(280, -60)
				w.boss._icicles()
				w.boss._shard_fan(w.player.position - w.boss.position)
				for i in 6:
					w.spawn_hazard(w.player.position + Vector2(-240 + i * 30, 140 + i * 6), 40.0, 0.0, 0.0, 0.0, 3.5, GameData.CHILL_COLOR, 0.45)
				await get_tree().create_timer(0.55).timeout
			get_tree().paused = true
		"camp":  # camp <small|medium|large> [cleared]: a Test Lab camp just above the hero
			var sid: String = "small"
			for a in args:
				if GameData.CAMPS.has(a):
					sid = a
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.events.next_t = 1e9
			for e in w.enemies:
				e.visible = false
			var pp: Vector2 = w.player.position
			var guards_out: bool = "guards" in args or "alert" in args
			if guards_out:  # mid-run enemy types; no wave spawns, so only the guards show
				w.time = 330.0
				w.spawn_acc = -1e9
				w.next_swarm = 1e9
				w.next_elite = 1e9
			var c = w.camps.spawn_camp(sid, pp + Vector2(0, 16000))
			c.frozen = not guards_out  # an empty camp: just its walls and buildings
			w.player.position = c.position + Vector2(0, c.layout["half"].y + (GameData.CAMP_ALERT_PAD + 40.0 if guards_out else 40.0))
			if guards_out:
				for i in 90:  # they wake and stroll about
					await get_tree().physics_frame
				for e in c.guards:
					e.max_hp *= 50.0  # the hero's gun mustn't thin them out before the shot
					e.hp = e.max_hp
				if "alert" in args:
					c.guards[0].take_damage(1.0, Vector2.ZERO, false)
					for i in 50:
						await get_tree().physics_frame
			if "cleared" in args:
				c.state = "cleared"
				c.queue_redraw()
			var zoom: float = {"small": 0.78, "medium": 0.58, "large": 0.4}[sid]
			var ground_anchor := Node2D.new()  # the ground tiles follow the camp, not the hero, so the zoomed-out view is covered
			ground_anchor.position = c.position
			w.add_child(ground_anchor)
			for ch in w.get_children():
				if ch.get("chunks") != null:
					ch.target = ground_anchor
			w.camera.zoom = Vector2(zoom, zoom)
			for i in 30:
				await get_tree().physics_frame
				w.camera.offset = c.position - w.player.position + Vector2(0, 10)
			w.camera.reset_smoothing()
			for i in 10:
				await get_tree().physics_frame
			w.hud.banner_time = 0.0
			w.hud.banner.modulate.a = 0.0
			get_tree().paused = true
		"warchief":  # a Stronghold's Warchief up close, alerted, mid-attack (Test Lab)
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.events.next_t = 1e9
			w.time = 330.0
			w.spawn_acc = -1e9
			w.next_swarm = 1e9
			w.next_elite = 1e9
			for e in w.enemies:
				e.visible = false
			var c = w.camps.spawn_camp("large", w.player.position + Vector2(0, 16000))
			w.player.position = c.position + Vector2(0, c.layout["half"].y + 700.0)
			for i in 5:
				await get_tree().physics_frame
			var chief = null
			for g in c.guards:
				if "warchief" in g:
					chief = g
				else:
					g.position = c.position + Vector2(9000, 0)  # just the chief in frame (far off)
					g.visible = false
			chief.max_hp *= 20.0
			chief.hp = chief.max_hp * 0.62
			w.player.position = chief.position + Vector2(-60, 190)
			c.alert()
			for i in 20:
				await get_tree().physics_frame
			chief.position = w.player.position + Vector2(60, -150)
			chief.attack_cd = 99.0
			chief._start_attack(Vector2(-0.3, 1.0))  # whatever it rolls, shown at its wind-up
			chief.last_attack = ""
			if chief.state == "charge_windup":
				chief.state_t = 0.25
			w.camera.zoom = Vector2(1.6, 1.6)
			w.camera.offset = Vector2(30, -120)
			w.camera.reset_smoothing()
			for i in 12:
				await get_tree().physics_frame
			w.hud.banner_time = 0.0
			w.hud.banner.modulate.a = 0.0
			get_tree().paused = true
		"camp_chest":  # the Warchief chest window, event traits on offer (Test Lab)
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.events.next_t = 1e9
			w.player.add_weapon("launcher")
			w.charges["banish"] = 2
			w.charges["reroll"] = 1
			await get_tree().process_frame
			w.open_event_chest()
			await get_tree().process_frame
			await get_tree().process_frame
		"camp_loot":  # a Warchief chest and a Supply Cache on the ground, and a gun with an event trait (Test Lab)
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.events.next_t = 1e9
			for e in w.enemies:
				e.visible = false
			w.player.position += Vector2(0, 9000)
			w.player.weapons["pistol"].add_event_trait("ev_trick")
			var pp: Vector2 = w.player.position
			w.spawn_pickup("camp_chest", pp + Vector2(-90, -60), 1)
			w.spawn_pickup("cache", pp + Vector2(90, -60), 1)
			w.spawn_pickup("trait_chest", pp + Vector2(0, -120), 1)  # a Camp's Trait Chest
			w.camera.zoom = Vector2(2.2, 2.2)
			w.camera.offset = Vector2(0, -30)
			w.camera.reset_smoothing()
			for i in 30:
				await get_tree().physics_frame
			w.hud.banner_time = 0.0
			w.hud.banner.modulate.a = 0.0
			get_tree().paused = true
		"camp_hud", "camp_results":  # Test Lab: the camp arrows and an alert toast; or the results screen
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.events.next_t = 1e9
			w.time = 95.0
			for i in 40:
				await get_tree().physics_frame
			var near = null
			for c in w.camps.camps:
				if near == null or c.position.distance_to(w.player.position) < near.position.distance_to(w.player.position):
					near = c
			if screen == "camp_results":
				w.camps.clear_nearest()
				for p in w.pickups.filter(func(q): return q.kind == "chest"):
					w.pickups.erase(p)
					p.queue_free()
				await get_tree().physics_frame
				w.abandon_run()
				await get_tree().process_frame
			else:
				if near.state == "asleep":
					near._wake()
				near.alert()
				w.player.apply_powerup("berserk")  # a buff icon under the kills and crystals
				w.player.apply_powerup("insight")
				for i in 20:
					await get_tree().physics_frame
				get_tree().paused = true
		"map_overlay":  # Test Lab: Tab's map over a run (a camp cleared, one alerted, an event and a chest out)
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.time = 140.0
			for i in 30:
				await get_tree().physics_frame
			var by_dist: Array = w.camps.camps.duplicate()
			by_dist.sort_custom(func(a, b): return a.position.distance_to(w.player.position) < b.position.distance_to(w.player.position))
			w.camps.clear_nearest()
			for p in w.pickups.filter(func(q): return q.kind == "chest"):
				w.pickups.erase(p)
				p.queue_free()
			var al = by_dist[1]
			if al.state == "asleep":
				al._wake()
			al.alert()
			w.events.spawn_event("beacon", w.player.position + Vector2(2600, -900))
			w.spawn_pickup("event_chest", w.player.position + Vector2(-700, 500), 1)
			w.player.facing = Vector2(1, -0.4).normalized()
			for i in 20:
				await get_tree().physics_frame
			w.hud.banner_time = 0.0
			w.hud.banner.modulate.a = 0.0
			w.hud.minimap.set_open(true)
			await get_tree().process_frame
			get_tree().paused = true
		"dormant_site":  # Test Lab: the first planned event site as a faint landmark on the ground
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			var ds: Array = w.events.dormant_sites()
			if not ds.is_empty():
				w.player.position = ds[0].global_position + Vector2(0, 40)
				w.camera.reset_smoothing()
			for e in w.enemies:
				e.visible = false
			for i in 20:
				await get_tree().physics_frame
			w.hud.banner_time = 0.0
			w.hud.banner.modulate.a = 0.0
			get_tree().paused = true
		"pause_stats":  # Test Lab: the pause menu's Stats and traits page with an event trait taken
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.weapons["pistol"].add_event_trait("ev_trick")
			for i in 10:
				await get_tree().physics_frame
			w.hud.show_pause_stats()
			await get_tree().process_frame
		"character":  # Test Lab: the C screen (character sheet, equipment / traits tabs) with a few cards taken
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.weapons["pistol"].add_event_trait("ev_trick")
			w.player.generic_taken["vigor"] = 2
			w.player.generic_taken["remedy"] = 1
			GameData.add_mods(w.player.generic_mods, {"regen": 0.45, "heal_pct": 0.05, "might_pct": 0.06})
			w.player._recalc()
			for i in 10:
				await get_tree().physics_frame
			w.hud.show_character()
			w.hud.sheet_tab = "traits"
			w.hud.show_character()
			await get_tree().process_frame
		"weapon_stars":  # Test Lab: the HUD weapon icons with the event-trait stars (pistol 2 of 3)
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.weapons["pistol"].add_event_trait("ev_trick")
			w.player.weapons["pistol"].add_event_trait("ev_hair")
			for i in 20:
				await get_tree().physics_frame
			w.hud.banner_time = 0.0
			w.hud.banner.modulate.a = 0.0
			get_tree().paused = true
		"camp_map":  # the whole run's camp (and shrine) layout in the Test Lab, zoomed far out
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			for e in w.enemies:
				e.visible = false
			for s in w.shrines:
				s.scale = Vector2(6, 6)
			var counts := {}
			for c in w.camps.camps:
				counts[c.size_id] = int(counts.get(c.size_id, 0)) + 1
			print("CAMPMAP: ", counts)
			w.camera.zoom = Vector2(0.045, 0.045)
			w.camera.reset_smoothing()
			for i in 10:
				await get_tree().physics_frame
			w.hud.banner_time = 0.0
			w.hud.banner.modulate.a = 0.0
			get_tree().paused = true
		"shrine_map":  # the whole run's shrine layout, zoomed far out (shrines drawn larger to show)
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			for e in w.enemies:
				e.visible = false
			for s in w.shrines:
				s.scale = Vector2(5, 5)
			w.camera.zoom = Vector2(0.12, 0.12)
			w.camera.reset_smoothing()
			for i in 10:
				await get_tree().physics_frame
			w.hud.banner_time = 0.0
			w.hud.banner.modulate.a = 0.0
			get_tree().paused = true
		"shrine":  # shrine <power-up id> [used]: a close-up of one shrine just above the hero
			var sid: String = args[2] if args.size() > 2 and GameData.POWERUPS.has(args[2]) else "berserk"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			for s in w.shrines:  # the random start shrine
				s.queue_free()
			w.shrines.clear()
			for e in w.enemies:  # a clean backdrop
				e.visible = false
			var shrine = w.spawn_shrine(w.player.position + Vector2(0, -70), sid)
			w.camera.zoom = Vector2(2.4, 2.4)
			w.camera.offset = Vector2(0, -50)
			w.camera.reset_smoothing()
			for i in 40:
				await get_tree().physics_frame
			if "used" in args:
				shrine.use()
				shrine.update(0.5)
				w.player.apply_powerup(sid)  # its effect too (the shield bubble, a buff icon)
				for k in 5:
					await get_tree().physics_frame
			w.hud.banner_time = 0.0  # the run's opening banner would cover the shrine
			w.hud.banner.modulate.a = 0.0
			get_tree().paused = true
		"shrines", "powerups":  # a shrine of each kind nearby (the last one used), one of each far away (edge arrows)
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			for s in w.shrines:  # the random start shrine
				s.queue_free()
			w.shrines.clear()
			var pp: Vector2 = w.player.position
			var i := 0
			for id in GameData.POWERUPS:
				w.spawn_shrine(pp + Vector2.from_angle(i * TAU / GameData.POWERUPS.size() + 0.3) * 1100.0, id)
				w.spawn_shrine(pp + Vector2(-300 + i * 120, 230), id)
				i += 1
			w.shrines[-1].use()
			for s in w.shrines:
				s.update(0.6)
			w.spawn_pickup("chest", pp + Vector2(-250, 600), 1)
			for k in 3:
				w.spawn_prop(["crate", "urn", "cluster"][k], pp + Vector2(-260 + k * 70, -150))
			w.player.apply_powerup("berserk")
			w.player.apply_powerup("swift")
			w.player.apply_powerup("shield")
			w.player.apply_powerup("insight")
			w.player.buffs["swift"] = 4.2  # nearly out: red count, blinking ring
			w.player.buffs["berserk"] *= 0.55
			await get_tree().process_frame
			await get_tree().process_frame
			if "tip" in args:  # hovering the first buff icon shows its tooltip
				w.hud._show_tooltip(w.hud.buff_row.get_child(0))
				for k in 4:
					await get_tree().process_frame
			get_tree().paused = true
		"event":  # event <type> <far|notice|active|reward>: a map event at each step
			var type_id: String = "ritual"
			var phase: String = "notice"
			for a in args:
				if GameData.EVENTS.has(a):
					type_id = a
				if a in ["far", "notice", "active", "reward"]:
					phase = a
			Meta.selected_hero = "vixen"
			Meta.heroes["vixen"] = 1
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.events.next_t = 1e9
			w.player.xp_next = 1e9
			w.time = 150.0
			var pp: Vector2 = w.player.position
			match phase:
				"far":
					w.events.spawn_event(type_id, pp + Vector2(1100, -500))
					await get_tree().create_timer(0.3).timeout
				"notice":
					var s = w.events.spawn_event(type_id, pp + Vector2(0, -1))
					s.position = pp + Vector2(0, -(s.radius + GameData.EVENT_START_PAD + 60.0))
					await get_tree().create_timer(0.4).timeout
				"active":
					var s = w.events.spawn_event(type_id, pp + Vector2(40, -40))
					await get_tree().create_timer(2.5).timeout
					if type_id == "ritual":
						s.progress = 14
					if type_id == "champions":  # bring them into view for a close look
						for i in s.members.size():
							s.members[i].position = w.player.position + Vector2.from_angle(PI * 0.15 + i * TAU / 3.0) * 170.0
					w.player.hp = w.player.max_hp
				"reward":
					var sw = w.player.start_weapon()
					sw.add_event_trait("ev_trick")
					w.spawn_pickup("event_chest", pp + Vector2(4, 0), 1)
			await get_tree().create_timer(0.2).timeout
			if phase != "reward":
				get_tree().paused = true
		"sugah":  # sugah [lunge|volley|stakes]: Bounty Hunt: Most Wanted's unique (Sugah), mid-attack (Test Lab)
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.events.next_t = 1e9
			w.player.xp_next = 1e9
			w.time = 240.0
			var s = w.events.spawn_event("champions", w.player.position + Vector2(40, -40), "unique")
			await get_tree().create_timer(0.6).timeout
			var sg = s.champs[0]
			sg.position = w.player.position + Vector2(260, -30)
			sg.attack_cd = 99.0
			for e in w.enemies:
				if e != sg:
					e.visible = false
			var atk := "lunge" if "lunge" in args else ("volley" if "volley" in args else "stakes")
			sg.def = sg.def.duplicate()
			sg.def["attacks"] = [atk]
			sg.last_attack = ""
			sg._start_attack(w.player.position - sg.position)
			if atk == "lunge":
				await get_tree().create_timer(0.4).timeout
			elif atk == "volley":
				await get_tree().create_timer(1.1).timeout
			else:
				await get_tree().create_timer(0.3).timeout
			w.hud.banner_time = 0.0
			w.hud.banner.modulate.a = 0.0
			get_tree().paused = true
		"traits":  # a run with a spread of generic traits taken at every rarity (left-edge icons)
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			w.player.xp_next = 1e9
			var ids: Array = GameData.GENERIC_TRAITS.keys()
			var counts := [[3, 1, 2, 4, 1, 2, 1, 5, 2, 1, 3, 1], [1, 2, 0, 1, 0, 1, 2, 0, 1, 0, 0, 1], [0, 1, 0, 0, 2, 0, 0, 1, 0, 0, 0, 0], [0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0]]
			for tier in 4:
				for i in mini(ids.size(), counts[tier].size()):  # (traits added since the table was written are left out)
					for n in counts[tier][i]:
						w.player.apply_upgrade({"kind": "generic", "id": ids[i], "tier": tier})
			# Full weapon slots (2 ranged + 1 melee, with a few traits)
			for wid in ["rifle", "launcher", "riot_shield"]:
				if not w.player.weapons.has(wid) and w.player.has_slot_for(wid):
					w.player.add_weapon(wid)
			for wn in w.player.weapons.values():
				wn.level = 6
				wn.add_trait(GameData.tier_choices(wn.id, 0)[0]["id"])
				wn.add_trait(GameData.tier_choices(wn.id, 1)[1]["id"])
			w.player._recalc()
			await get_tree().create_timer(0.6).timeout
			# tip <legend|rare|weapon>: open that icon's hover tooltip
			var ti := args.find("tip")
			if ti >= 0 and ti + 1 < args.size():
				var hud = w.hud
				var icon: Control
				match args[ti + 1]:
					"legend":
						icon = hud.trait_box.get_child(0).get_child(1).get_child(0)
					"rare":  # Rare Toughness (Toughness was also taken at other rarities)
						icon = hud.trait_box.get_child(2).get_child(1).get_child(2)
					"weapon":  # the second held weapon
						icon = hud.weapon_row.get_child(1)
				if "hover" in args:  # a real mouse move over the icon (checks hover is wired up)
					var mm := InputEventMouseMotion.new()
					mm.position = icon.get_global_rect().get_center()
					mm.global_position = mm.position
					get_viewport().push_input(mm)
				else:
					hud._show_tooltip(icon)
				await get_tree().create_timer(0.3).timeout
				print("TOOLTIP visible=%s" % hud.tooltip.visible)
			get_tree().paused = true
		"weapon_reward":  # weapon_reward [new|level|bonus] [melee]: a Test Lab weapon reward pick (new weapons, or weapon levels)
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			if "level" in args:
				w.player.add_weapon("shotgun")
				w.player.weapons["shotgun"].level = 2
				if "melee" in args:
					w.player.add_weapon("greataxe")
			if "bonus" in args:  # every weapon maxed: the fallback bonus level-up
				for wp in w.player.weapons.values():
					wp.set_level(wp.max_level())
				w.queue_weapon_reward("level", "Camp")
			else:
				w.queue_weapon_reward("level" if "level" in args else "new", "Camp" if "level" in args else "Outpost")
		"debug_run":  # debug_run [tab name] [lab]: the debug panel over a run (lab = Test Lab), on a tab (default Tuning)
			if "lab" in args:
				main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			main.open_debug_menu()
			await get_tree().process_frame
			for tc in main.debug_menu.find_children("*", "TabContainer", true, false):
				var want_tab: String = args[2] if args.size() > 2 and args[2] != "lab" else "Tuning"
				for i in tc.get_tab_count():
					if tc.get_tab_title(i) == want_tab:
						tc.current_tab = i
		"pause":
			main.start_run()
			await get_tree().process_frame
			main.current.hud.show_pause()
		"levelup", "trait":  # [lab] [real]: lab = a Test Lab run; real = the cards the game would roll
			if "lab" in args:
				main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			var demo := "rifle" if not w.player.weapons.has("rifle") else "shotgun"
			w.player.add_weapon(demo)
			w.player.weapons[demo].level = 2
			w.player.weapons[demo].add_trait(GameData.tier_choices(demo, 0)[0]["id"])
			w.player.weapons[demo].level = 5
			var opts := [{"kind": "trait", "id": demo, "tier": 1}, {"kind": "generic", "id": "crit_chance", "tier": 1}, {"kind": "generic", "id": "toughness", "tier": 3}]
			if "milestone" in args:  # a Weapon Trait pick (a Trait Chest): one card per held weapon
				w.player.level = 6
				opts = w.player.get_trait_options()
			if "commons" in args:
				opts = [{"kind": "generic", "id": "might", "tier": 0}, {"kind": "generic", "id": "proj_speed", "tier": 2}, {"kind": "generic", "id": "insight", "tier": 1}]
			if "dot" in args:  # the burn / poison / bleed boons (Virulence, Agony)
				opts = [{"kind": "generic", "id": "virulence", "tier": 1}, {"kind": "generic", "id": "agony", "tier": 3}, {"kind": "generic", "id": "might", "tier": 0}]
			if "longdesc" in args:  # the longest descriptions: new guns, and Riot Shield's last trait fork
				opts = [{"kind": "weapon", "id": "riot_shield", "level": 1}, {"kind": "weapon", "id": "launcher", "level": 1}, {"kind": "weapon", "id": "rifle", "level": 1}]
				if screen == "trait":
					opts[0] = {"kind": "trait", "id": "riot_shield", "tier": 4}
			if "four" in args:  # Fourth Card (necklace unique): four real cards
				opts = w.player.get_upgrade_options(4)
			if "real" in args:
				opts = w.player.get_upgrade_options(3)
			w.offer = opts
			if screen == "trait":
				w.hud.show_trait_choice(opts[0], opts)
			elif "chest" in args:  # an Event Chest instead
				w.open_event_chest()
			else:
				w.hud.show_level_up(opts, false, "chest" if "milestone" in args else "")
		"skin":  # skin <out> <hud|levelup|pause|character|results> [dense] [lang <code>]: the terminal look (Test Lab "ui_c")
			main.game_mode = "test"
			main.start_run()
			await get_tree().process_frame
			var w = main.current
			var what: String = args[2] if args.size() > 2 else "hud"
			w.player.xp_next *= 50.0  # (no level-up pops up on its own while the crowd drops gems)
			if "dense" in args:  # a late-run crowd and a running event, to judge legibility
				w.time = 480.0
				w.events.spawn_event("ritual", w.player.position + Vector2(260, -120), "pulse")
				seed(11)
				for i in 160:
					var ids: Array = w.stage["enemies"]
					var e = w.spawn_enemy(ids[i % ids.size()], w.player.position + Vector2.from_angle(randf() * TAU) * randf_range(60.0, 640.0), i % 25 == 0)
				w.player.add_weapon("rifle")
				for i in 40:
					await get_tree().physics_frame
			w.player.xp = w.player.xp_next * 0.34
			match what:
				"levelup":
					w.offer = w.player.get_upgrade_options(3)
					w.hud.show_level_up(w.offer)
				"pause":
					w.hud.show_pause()
				"character":
					w.hud.show_character()
				"results":
					w.hud.show_end(false, 71)
				"map":  # the Tab map and its legend box
					w.hud.minimap.set_open(true)
				"facing":  # sprites walking left (top row) and right (bottom row); each pair should face its arrow
					w.hud.visible = false
					for wp in w.player.weapons.values():
						wp.process_mode = Node.PROCESS_MODE_DISABLED
					w.camera.zoom = Vector2(2.4, 2.4)
					var ids := ["slime", "brute", "skeleton", "bat", "wraith"]
					for row in 2:
						for i in ids.size():
							var e = w.spawn_enemy(ids[i], w.player.position + Vector2(-220 + i * 105, -95 if row == 0 else 85), false)
							e.speed = 0.0
							e.ability = ""
							e.face_toward(-100.0 if row == 0 else 100.0)
							e.queue_redraw()
		_:
			main.show_menu()
	await get_tree().process_frame
	var hpi := args.find("hp")  # hp <fraction> [shield]: run modes, the hero's health (health globe)
	if hpi >= 0 and hpi + 1 < args.size() and main.current != null and "player" in main.current:
		var pl = main.current.player
		pl.hp = pl.max_hp * float(args[hpi + 1])
		if "shield" in args:
			pl.shield = pl.max_hp * 0.2
		get_tree().paused = false
		await get_tree().create_timer(1.2).timeout  # the globe eases to the new level
		get_tree().paused = true
	await get_tree().create_timer(1.5).timeout  # let reveal animations finish
	var si := args.find("scroll_up")  # parley: scroll the chat up N pixels first
	if screen == "pc" and si >= 0 and main.current.page.window != null and "chat" in main.current.page.window:
		main.current.page.window.chat.scroll.scroll_vertical -= int(args[si + 1])
		await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	print("Saved %s (%dx%d)" % [out, img.get_width(), img.get_height()])
	Meta.end_test_sandbox()
	get_tree().quit()
