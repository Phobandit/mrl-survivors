extends CanvasLayer
## The tutorial (autoload "Tutorial"): walks a new player through the PC and the game with NPC
## chat messages and forced clicks. Each step either plays story messages (data/story/events.json)
## or points at one control: the screen is dimmed around it, a hint bubble explains what to do,
## and every other click and key is swallowed until the player uses that control.
##
## Screens tag the controls a step can point at, and report what happens; nothing else here
## knows about them:
##     Tutorial.tag(button, "start_run")         # a control steps can name as "target"
##     Tutorial.notify("run_started")            # something happened ("until" of a step)
## Story events can report back with a {"tutorial": "<event>"} step (story_director.gd).
##
## Progress is saved in Meta.tutorial as a checkpoint: a step the game can resume from on the
## next launch (chat messages and open windows don't survive a restart, so later steps fall
## back to the step that recreates them). A fresh save starts at the first step (Meta.reset);
## saves from before the tutorial, tests and sims (Meta.no_tutorial) skip it.
##
## Esc while a step is guiding the player asks whether to skip the current part (Yukiko's PC and
## first run, Abby's Royal Parlor, or Daisy's equipment), with a checkbox that turns every
## tutorial off for this user (Meta.tutorials_off, saved in their own save and reset with it;
## Settings can turn them back on). A skip still pays what the skipped part would have given
## (Abby's crystals, Daisy's free Body Armor).

const UI = preload("res://scripts/ui/ui.gd")
const StoryDirector = preload("res://scripts/story/story_director.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const PcSettingsScript = preload("res://scripts/ui/pc/pc_settings.gd")
const PAD := 8.0           # space between the highlighted control and the cut-out's edge
const DIM := Color(0.01, 0.01, 0.04, 0.72)
const RING := Color("ffd36b")
const GROUP := "tutorial_target"

## The steps, in order. Keys:
##   id          unique name; checkpoint: the step a later launch resumes from
##   story       story event (trigger name) played when the step starts on the PC desktop
##   target      tag of the control to use (see tag()); hint: the bubble's text; who: the NPC
##               the bubble speaks for (profiles.json id)
##   ok          the bubble has a "Got it" button that finishes the step (an info step)
##   wait_story  with ok: Got it stays disabled until the step's story has finished (its last
##               step reports {"tutorial": "story_done"}), so every message is in before
##               the player acknowledges them
##   until       the notify() event that finishes the step ("story_done": its story finished)
##   block       while the step waits on the desktop with no target, swallow input anyway
##   skip_if     a condition (see _skippable) under which the step is passed over, e.g. the free
##               armor was already claimed
##   unlock_equipment  opens Equipment Banners and the free armor deal when the step starts
##   drag        mouse releases pass anywhere (the target is dragged onto another control)
##   drop        with drag: the tag of where it goes, also left undimmed (with a green ring)
const STEPS := [
	{"id": "yukiko", "story": "tutorial_yukiko", "until": "story_done", "block": true, "checkpoint": "yukiko"},
	{"id": "parley_icon", "target": "app:parley", "who": "yukiko", "ok": true, "checkpoint": "yukiko",
		"hint": "This is Parley, the chat app. Double-click it any time to open your chats."},
	{"id": "yukiko_toast", "target": "toast:dm_yukiko", "who": "yukiko", "until": "dm_opened:dm_yukiko", "checkpoint": "yukiko",
		"hint": "Even quicker: click Yukiko's notification to jump straight to her message."},
	{"id": "yukiko_read", "story": "tutorial_yukiko_dm", "target": "parley_messages", "who": "yukiko", "ok": true, "wait_story": true,
		"checkpoint": "survivors", "hint": "Read Yukiko's messages, then press Got it."},
	{"id": "yukiko_close", "target": "window_close", "who": "yukiko", "until": "window_closed", "checkpoint": "survivors",
		"hint": "Now close Parley with the X button."},
	{"id": "survivors", "target": "app:survivors", "who": "yukiko", "until": "run_setup_shown", "checkpoint": "survivors",
		"hint": "Double-click MRL-Survivors to open the game."},
	{"id": "start_run", "target": "start_run", "who": "yukiko", "until": "run_started", "checkpoint": "survivors",
		"hint": "Press Next, pick a stage, then press Start Run. Survive as long as you can!"},
	{"id": "first_run", "until": "run_ended", "checkpoint": "survivors"},
	{"id": "exit_program", "target": "exit_program", "who": "yukiko", "until": "desktop_shown", "checkpoint": "abby",
		"hint": "Someone messaged you on the PC. Go back to the desktop."},
	{"id": "abby", "story": "tutorial_abby", "until": "story_done", "block": true, "checkpoint": "abby"},
	{"id": "abby_toast", "target": "toast:dm_abby", "who": "abby", "until": "dm_opened:dm_abby", "checkpoint": "abby",
		"hint": "Abby sent you a message. Click the notification to read it."},
	{"id": "abby_read", "story": "tutorial_abby_dm", "target": "parley_messages", "who": "abby", "ok": true, "wait_story": true,
		"checkpoint": "parlor", "hint": "Read Abby's messages, then press Got it."},
	{"id": "abby_close", "target": "window_close", "who": "abby", "until": "window_closed", "checkpoint": "parlor",
		"hint": "Now close Parley."},
	{"id": "parlor", "target": "app:parlor", "who": "abby", "until": "parlor_opened", "checkpoint": "parlor",
		"hint": "Double-click Royal Parlor to open the store."},
	{"id": "box_tab", "target": "parlor_tab:relic", "who": "abby", "until": "parlor_tab:relic", "checkpoint": "parlor",
		"hint": "Open the Mystery Boxes tab."},
	{"id": "box_x10", "target": "pull:relic_common:10", "who": "abby", "until": "summon:relic_common:10", "checkpoint": "parlor",
		"hint": "Open the Common Mystery Box x10 with Abby's crystals."},
	{"id": "box_done", "target": "parlor_done", "who": "abby", "until": "parlor_results_done", "checkpoint": "eq_wait",
		"hint": "Your first toys! Press Done to finish."},
	# Daisy's equipment part: after one more MRL-Survivors run (not a Test Lab one).
	{"id": "eq_wait", "story": "tutorial_done", "until": "standard_run_ended", "checkpoint": "eq_wait"},
	{"id": "eq_exit", "target": "exit_program", "who": "daisy", "until": "desktop_shown", "checkpoint": "daisy",
		"hint": "Daisy messaged you on the PC. Go back to the desktop."},
	{"id": "daisy", "story": "tutorial_daisy_equip", "until": "story_done", "block": true, "checkpoint": "daisy"},
	{"id": "daisy_toast", "target": "toast:dm_daisy", "who": "daisy", "until": "dm_opened:dm_daisy", "checkpoint": "daisy",
		"hint": "Daisy sent you a message. Click the notification to read it."},
	{"id": "daisy_read", "story": "tutorial_daisy_equip_dm", "target": "parley_messages", "who": "daisy", "ok": true, "wait_story": true,
		"checkpoint": "eq_parlor", "hint": "Read Daisy's messages, then press Got it."},
	{"id": "daisy_close", "target": "window_close", "who": "daisy", "until": "window_closed", "checkpoint": "eq_parlor",
		"hint": "Now close Parley."},
	{"id": "eq_parlor", "target": "app:parlor", "who": "daisy", "until": "parlor_opened", "checkpoint": "eq_parlor", "unlock_equipment": true,
		"hint": "Double-click Royal Parlor to open the store."},
	{"id": "eq_banner", "target": "parlor_tab:equipment", "who": "daisy", "until": "parlor_tab:equipment", "checkpoint": "eq_parlor",
		"hint": "Open the Equipment Summons tab."},
	{"id": "eq_banner_info", "target": "parlor_banner_detail", "who": "daisy", "ok": true, "checkpoint": "eq_parlor",
		"hint": "Equipment Banners open when this tutorial is done. They give gear with rolled stats that every hero can wear."},
	{"id": "eq_shop", "target": "parlor_tab:shop", "who": "daisy", "until": "parlor_tab:shop", "checkpoint": "eq_parlor", "offer_armor": true,
		"hint": "Until then, your first piece is on me. Open the Shop tab."},
	{"id": "eq_deal", "target": "deal:free_armor", "who": "daisy", "until": "deal_claimed:free_armor", "checkpoint": "eq_parlor", "skip_if": "deal_claimed",
		"hint": "Claim the free Body Armor in Daily Deals."},
	{"id": "eq_close", "target": "window_close", "who": "daisy", "until": "window_closed", "checkpoint": "eq_app",
		"hint": "Got it! Now close The Royal Parlor."},
	{"id": "eq_app", "target": "app:equipment", "who": "daisy", "until": "equipment_opened", "checkpoint": "eq_app",
		"hint": "Double-click Equipment to manage your gear."},
	{"id": "eq_drag", "target": "equip_free_armor", "who": "daisy", "until": "item_equipped", "checkpoint": "eq_app", "drag": true, "drop": "equip_slot:body", "skip_if": "armor_worn",
		"hint": "Drag your new armor onto the Body Armor slot (or double-click it)."},
	{"id": "eq_done", "target": "equip_slot:body", "who": "daisy", "ok": true, "checkpoint": "q_wait",
		"hint": "Now you're wearing it! Equipment works for every hero, and the Equipment Banners are open now."},
	# Daisy's Quests part (feedback 88, 100): it starts by itself, either when the player opens the Quests app
	# or after QUESTS_TUTORIAL_SECONDS of play, whichever comes first (the entry picks which messages arrive).
	{"id": "q_wait", "side": "quests", "until": ["quests_opened", "quests_time"], "skip_if": "quests_seen", "checkpoint": "q_wait"},
	{"id": "q_exit", "side": "quests", "target": "exit_program", "who": "daisy", "until": "desktop_shown", "checkpoint": "q_daisy", "skip_if": "on_desktop",
		"hint": "Daisy messaged you on the PC. Go back to the desktop."},
	{"id": "q_daisy", "side": "quests", "story": "tutorial_daisy_quests", "story_alt": {"quests_opened": "tutorial_daisy_quests_early"}, "until": "story_done", "block": true, "checkpoint": "q_daisy"},
	{"id": "q_toast", "side": "quests", "target": "toast:dm_daisy", "who": "daisy", "until": "dm_opened:dm_daisy", "checkpoint": "q_daisy",
		"hint": "Daisy sent you a message. Click the notification to read it."},
	{"id": "q_read", "side": "quests", "story": "tutorial_daisy_quests_dm", "target": "parley_messages", "who": "daisy", "ok": true, "wait_story": true,
		"checkpoint": "q_app", "hint": "Read Daisy's messages, then press Got it."},
	{"id": "q_close", "side": "quests", "target": "window_close", "who": "daisy", "until": "window_closed", "checkpoint": "q_app",
		"hint": "Now close Parley."},
	{"id": "q_app", "side": "quests", "target": "app:quests", "who": "daisy", "until": "quests_opened", "skip_if": "quests_window", "checkpoint": "q_app",
		"hint": "Double-click Quests to open the quest board."},
	{"id": "q_info", "side": "quests", "target": "quests_track", "who": "daisy", "ok": true, "checkpoint": "c_wait",
		"hint": "Daily and weekly quests pay crystals, and every quest you claim fills this Activity track. Fill it for a chest of Gold banner currency. The Challenges tab holds one-time goals."},
	# Daisy's consumables part: it starts when the "Pick 100 level-up cards" challenge unlocks them.
	{"id": "c_wait", "side": "cons", "until": "consumables_unlocked", "skip_if": "consumables_unlocked", "checkpoint": "c_wait"},
	{"id": "c_exit", "side": "cons", "target": "exit_program", "who": "daisy", "until": "desktop_shown", "checkpoint": "c_daisy", "skip_if": "on_desktop",
		"hint": "Daisy messaged you on the PC. Go back to the desktop."},
	{"id": "c_daisy", "side": "cons", "story": "tutorial_daisy_cons", "until": "story_done", "block": true, "checkpoint": "c_daisy"},
	{"id": "c_toast", "side": "cons", "target": "toast:dm_daisy", "who": "daisy", "until": "dm_opened:dm_daisy", "checkpoint": "c_daisy",
		"hint": "Daisy sent you a message. Click the notification to read it."},
	{"id": "c_read", "side": "cons", "story": "tutorial_daisy_cons_dm", "target": "parley_messages", "who": "daisy", "ok": true, "wait_story": true,
		"checkpoint": "c_survivors", "hint": "Read Daisy's messages, then press Got it."},
	{"id": "c_close", "side": "cons", "target": "window_close", "who": "daisy", "until": "window_closed", "checkpoint": "c_survivors",
		"hint": "Now close Parley."},
	{"id": "c_survivors", "side": "cons", "target": "app:survivors", "who": "daisy", "until": "run_setup_shown", "checkpoint": "c_survivors",
		"hint": "Double-click MRL-Survivors to see your new consumables."},
	{"id": "c_column", "side": "cons", "target": "consumables_column", "who": "daisy", "ok": true, "checkpoint": "done",
		"hint": "Here they are! The Consumables column shows how many you will bring into a run. Buy more in the Royal Parlor's Consumables tab."},
]

## The tutorial's parts, for the Esc prompt: each runs from its "first" step to the next part's.
## "gifts" = story events whose currency a skip still pays (StoryDirector.give_now); "armor": a
## skip still gives Daisy's free Body Armor (Meta.claim_free_armor).
const PARTS := [
	{"first": "yukiko", "text": "Skip Yukiko's tutorial about the PC and your first run?", "gifts": []},
	{"first": "abby", "text": "Skip Abby's tutorial about The Royal Parlor? You still get her 1000 crystals.", "gifts": ["tutorial_abby"]},
	{"first": "eq_wait", "text": "Skip Daisy's tutorial about equipment? You still get her free Body Armor.", "gifts": [], "armor": true},
	{"first": "q_wait", "text": "Skip Daisy's tutorial about the Quests app?", "gifts": []},
	{"first": "c_wait", "text": "Skip Daisy's tutorial about consumables? You still get her starter pack.", "gifts": ["tutorial_daisy_cons"]},
]

signal step_changed(id: String)  # "" when the tutorial is over

var index := -1           # current step in STEPS, -1 when the tutorial isn't running
var _entry := ""          # the "until" event that ended the last waiting step (picks a story_alt)
var _story_started := ""  # the step whose story already played this session
var _story_finished := ""  # the step whose story has finished (wait_story steps)
var _target: Control = null
var _hole := Rect2()
var _drop_hole := Rect2()  # a drag step's destination, also lit
var _time := 0.0
var _overlay: Control
var _bubble: PanelContainer
var _bubble_text: Label
var _bubble_name: Label
var _bubble_ok: Button
var _bubble_for := ""     # the step the bubble was built for
var _ask: Control         # the Esc prompt: skip this part? (with "turn off all tutorials")
var _ask_text: Label
var _ask_all: CheckBox
var _ask_keep: Button
var _ask_skip: Button
var _ask_panel: PanelContainer


func _ready() -> void:
	layer = 90  # above every screen; Main's debug panel sits higher
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks are filtered in _input instead
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_build_bubble()
	_build_ask()
	_resume.call_deferred()  # after Meta has loaded the save


## Starts (or continues) the tutorial from the saved checkpoint.
func _resume() -> void:
	close_ask()
	if Meta.tutorials_off and not Meta.no_tutorial and _find(Meta.tutorial) >= 0 and SaveSlots.active_slot >= 0:
		# This user turned tutorials off: the rest never shows (and still gives what it would
		# have given).
		var from := _find(Meta.tutorial)
		if Meta.tutorial_return != "":
			from = mini(from, _find(Meta.tutorial_return))
		for i in range(part_index_of(from), PARTS.size()):
			_pay_part(i)
		index = 0
		_finish(true)
		return
	index = _find(Meta.tutorial)
	_story_started = ""
	_story_finished = ""
	if index >= 0:
		_enter_step()
		if index < 0:
			return
	_start_story()  # already on the desktop (a save reset from Settings)
	_refresh_view()
	_interrupt("")


## Picks up the logged-in user's own progress (save_slot_manager.gd log_in).
func reload() -> void:
	_resume()


## Starts over from the first step (Meta.reset: a fresh save).
func restart() -> void:
	Meta.tutorial = STEPS[0]["id"]
	_resume()


## Debug panel: Daisy's equipment part again, from her first message (as if a run just ended).
## Locks Equipment Banners and the free armor deal again and turns tutorials on.
func replay_equipment() -> void:
	Meta.tutorials_off = false
	for g in Meta.grants.duplicate():
		if g in ["equipment_unlocked", Meta.FREE_ARMOR_GRANT, Meta.FREE_ARMOR_OFFER] or String(g).begins_with("free_armor_uid:"):
			Meta.grants.erase(g)
	Meta.tutorial = "daisy"
	Meta.save_game()
	_resume()


## Ends the tutorial for this save (debug panel).
func skip() -> void:
	_finish()


## The PARTS index the current step belongs to.
func part_index() -> int:
	var p := 0
	for i in PARTS.size():
		if index >= _find(PARTS[i]["first"]):
			p = i
	return p


## The PARTS index step `step_index` belongs to.
func part_index_of(step_index: int) -> int:
	var p := 0
	for i in PARTS.size():
		if step_index >= _find(PARTS[i]["first"]):
			p = i
	return p


## What a skipped part still gives: its story gifts (once per save) and Daisy's armor.
func _pay_part(i: int) -> void:
	for ev in PARTS[i]["gifts"]:
		StoryDirector.give_now(ev)
	if bool(PARTS[i].get("armor", false)):
		Meta.claim_free_armor(true)


## The PARTS index that starts at step `first`.
func part_of(first: String) -> int:
	for i in PARTS.size():
		if PARTS[i]["first"] == first:
			return i
	return -1


## Skips the current part (the Esc prompt's Skip); with all_off, every tutorial is turned off
## for good and this one ends here. Messages of the skipped part still arriving are cancelled;
## its gifts (and, when everything ends, every later part's) are paid now.
func skip_part(all_off: bool = false) -> void:
	if not is_active():
		return
	close_ask()
	if all_off:
		Meta.tutorials_off = true  # (this user's; saved with their save below)
	StoryDirector.reset()
	var p := part_index()
	var last := PARTS.size() - 1 if all_off else p
	for i in range(p, last + 1):
		_pay_part(i)
	var side := String(STEPS[index].get("side", ""))
	if not all_off and side != "" and Meta.tutorial_return != "":  # a side part that interrupted another: back to it
		_side_finished(side)
		return
	if side != "" and not side in Meta.side_done:
		Meta.side_done.append(side)
	if all_off or p >= PARTS.size() - 1:
		_finish(true)
		return
	index = _find(PARTS[p + 1]["first"])
	_enter_step()  # (a part already played as a side part is passed over)
	if index < 0:
		return
	if p + 1 == part_of("eq_wait"):
		SaveSlots.set_flag("event:tutorial_done")  # Abby was skipped: no "cute haul" message
	Meta.tutorial = String(STEPS[index]["checkpoint"])
	Meta.save_game()
	_story_started = ""
	_story_finished = ""
	_target = null
	_start_story()
	_refresh_view()
	step_changed.emit(step_id())


func is_active() -> bool:
	return index >= 0 and not Meta.no_tutorial and not Meta.tutorials_off


func step_id() -> String:
	return String(STEPS[index]["id"]) if is_active() else ""


## True while the current step points at the control tagged `id` (screens use this, e.g. the
## desktop notification stays up instead of fading).
func is_target(id: String) -> bool:
	return is_active() and String(STEPS[index].get("target", "")) == id


## True while a chat notification for thread `tid` must stay up: its step, or the one just
## before it (the messages are still arriving, or the Parley icon is being explained).
func keeps_notification(tid: String) -> bool:
	if not is_active():
		return false
	for i in [index, index + 1]:
		if i < STEPS.size() and String(STEPS[i].get("target", "")) == "toast:" + tid:
			return true
	return false


## Marks a control as something a step can point at.
static func tag(c: Control, id: String) -> void:
	c.set_meta("tutorial_id", id)
	c.add_to_group(GROUP)


## Screens report what happened; the step waiting for it is finished.
func notify(event: String) -> void:
	if event == "quests_opened" and not Meta.quests_seen:
		Meta.quests_seen = true  # remembered: if Daisy's Quests part is still ahead, it starts as soon as it is reached
		Meta.save_game()
	if not is_active():
		return
	if _interrupt(event):
		return
	if event == "desktop_shown":
		_start_story()
	if event == "story_done" and bool(STEPS[index].get("wait_story", false)):
		_story_finished = step_id()  # every message is in: Got it can be pressed
		_bubble_ok.disabled = false
		if _bubble.visible:
			_bubble_ok.grab_focus()
	var until = STEPS[index].get("until", "")
	if (until is Array and event in until) or (until is String and until == event):
		if until is Array:
			_entry = event  # which way the step was reached picks its messages (story_alt)
		_advance()


func _advance() -> void:
	var side := String(STEPS[index].get("side", ""))
	index += 1
	if side != "" and (index >= STEPS.size() or String(STEPS[index].get("side", "")) != side):
		if _side_finished(side):
			return
	if index >= STEPS.size():
		_finish()
		return
	_enter_step()
	if index < 0:
		return
	Meta.tutorial = String(STEPS[index]["checkpoint"])
	Meta.save_game()
	_start_story()
	_refresh_view()
	step_changed.emit(step_id())
	_interrupt("")


## The Quests and consumables parts are side parts: they start whenever their trigger happens, even
## while an earlier part is waiting (eq_wait / q_wait / c_wait), and then go back to where they were.
const SIDE_STARTS := {"quests": "q_exit", "cons": "c_exit"}
const SIDE_TRIGGERS := {"quests": ["quests_opened", "quests_time"], "cons": ["consumables_unlocked"]}
const WAIT_STEPS := ["eq_wait", "q_wait", "c_wait"]


## True if `event` (or a trigger already waiting) starts a side part from a waiting step.
func _interrupt(event: String) -> bool:
	if Meta.tutorial_return != "" or not step_id() in WAIT_STEPS:
		return false
	for side in SIDE_STARTS:
		if side in Meta.side_done or STEPS[index].get("side", "") == side:
			continue  # (its own waiting step reacts to the event by itself)
		var hit: bool = event in SIDE_TRIGGERS[side]
		if event == "" and side == "quests":
			hit = Meta.quests_seen or Meta.play_seconds >= GameData.QUESTS_TUTORIAL_SECONDS
		if event == "" and side == "cons":
			hit = Meta.consumables_unlocked
		if not hit:
			continue
		Meta.tutorial_return = step_id()
		_entry = event if event != "" else ("quests_opened" if Meta.quests_seen else "quests_time")
		index = _find(SIDE_STARTS[side])
		_enter_step()
		if index < 0:
			return true
		Meta.tutorial = String(STEPS[index]["checkpoint"])
		Meta.save_game()
		_story_started = ""
		_story_finished = ""
		_target = null
		_start_story()
		_refresh_view()
		step_changed.emit(step_id())
		return true
	return false


## A side part ended (played or skipped): remember it, and go back to the step it interrupted.
func _side_finished(side: String) -> bool:
	if not side in Meta.side_done:
		Meta.side_done.append(side)
	if Meta.tutorial_return == "":
		return false
	var back := _find(Meta.tutorial_return)
	Meta.tutorial_return = ""
	index = back
	_story_started = ""
	_story_finished = ""
	_target = null
	_enter_step()
	if index >= 0:
		Meta.tutorial = String(STEPS[index]["checkpoint"])
		Meta.save_game()
		_start_story()
		_refresh_view()
		step_changed.emit(step_id())
		_interrupt("")  # (another side part may be waiting too)
	return true


## Passes over steps whose skip_if holds, then applies the step's side effects (unlock_equipment).
## May finish the tutorial (index -1).
func _enter_step() -> void:
	while index < STEPS.size() and _skippable(STEPS[index]):
		index += 1
	if index >= STEPS.size():
		_finish()
		return
	if bool(STEPS[index].get("unlock_equipment", false)):
		Meta.unlock_equipment()
	if bool(STEPS[index].get("offer_armor", false)):
		Meta.offer_free_armor()  # the Daily Deals card appears now


func _skippable(step: Dictionary) -> bool:
	if String(step.get("side", "")) in Meta.side_done:
		return true  # this side part (Quests, consumables) was already played or skipped
	match String(step.get("skip_if", "")):
		"deal_claimed":  # (or it can't be claimed: a full inventory must not strand the player)
			return Meta.free_armor_claimed() or Meta.inventory_full()
		"armor_worn":  # worn already, or gone (salvaged)
			var uid := Meta.free_armor_uid()
			return uid <= 0 or Meta.is_equipped(uid)
		"on_desktop":  # already on the PC desktop: nothing to go back to
			return _desktop() != null
		"consumables_unlocked":
			return Meta.consumables_unlocked
		"quests_window":  # the Quests window is already open (opened early): nothing to open
			var d := _desktop()
			return d != null and d.window != null and String(d.window.get_script().resource_path).ends_with("quests_window.gd")
		"quests_seen":  # the Quests app was opened (or the play time passed) before this part: no waiting
			if Meta.quests_seen:
				_entry = "quests_opened"
			elif Meta.play_seconds >= GameData.QUESTS_TUTORIAL_SECONDS:
				_entry = "quests_time"
			return Meta.quests_seen or Meta.play_seconds >= GameData.QUESTS_TUTORIAL_SECONDS
	return false


## The tutorial is over (or skipped). Abby's "cute haul" message plays when Daisy's part starts
## (eq_wait's story), so nothing is sent here.
func _finish(_skipped: bool = false) -> void:
	index = -1
	Meta.tutorial_return = ""
	Meta.tutorial = "done"
	Meta.save_game()
	_target = null
	close_ask()
	_refresh_view()
	step_changed.emit("")


func _find(id: String) -> int:
	for i in STEPS.size():
		if STEPS[i]["id"] == id:
			return i
	return -1


## Plays the step's story messages once per session, when the PC desktop is up.
func _start_story() -> void:
	if not is_active() or _story_started == step_id():
		return
	var story := String(STEPS[index].get("story", ""))
	var alt: Dictionary = STEPS[index].get("story_alt", {})
	if alt.has(_entry):
		story = String(alt[_entry])
	if story == "" or _desktop() == null:
		return
	_story_started = step_id()
	StoryDirector.trigger(story)


func _desktop() -> Node:
	return get_tree().get_first_node_in_group("pc_desktop")


# --- Following the target --------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if SaveSlots.active_slot >= 0 and not Meta.no_tutorial:  # play time with a user logged in (Daisy's Quests part)
		Meta.play_seconds += delta
		if is_active() and step_id() in WAIT_STEPS and not "quests" in Meta.side_done and Meta.play_seconds >= GameData.QUESTS_TUTORIAL_SECONDS:
			notify("quests_time")
	if not is_active():
		if _overlay.visible:
			_refresh_view()
		return
	var step: Dictionary = STEPS[index]
	if step.get("until", "") == "quests_opened" and step_id() == "q_app" and _skippable({"skip_if": "quests_window"}):
		notify("quests_opened")  # the window is already open (it opened before this step): nothing more to open
		if not is_active():
			return
		step = STEPS[index]
	_target = _find_target(String(step.get("target", "")))
	if _target == null and String(step.get("target", "")).begins_with("toast:"):
		var d := _desktop()
		if d != null and d.has_method("show_thread_notification"):
			d.show_thread_notification(String(step["target"]).substr(6))  # a faded or lost notification comes back
	_hole = _target.get_global_rect().grow(PAD) if _target != null else Rect2()
	var drop := _find_target(String(step.get("drop", ""))) if _target != null else null
	_drop_hole = drop.get_global_rect().grow(PAD) if drop != null else Rect2()
	_refresh_view()
	_overlay.queue_redraw()


func _find_target(id: String) -> Control:
	if id == "":
		return null
	for n in get_tree().get_nodes_in_group(GROUP):
		var c := n as Control
		if c != null and String(c.get_meta("tutorial_id", "")) == id and c.is_visible_in_tree() \
				and c.modulate.a > 0.5 and not (c is BaseButton and c.disabled):
			return c
	return null


## Blocking: a target is on screen, or a "block" step waits on the desktop.
func _blocking() -> bool:
	if not is_active() or get_tree().get_first_node_in_group("debug_menu") != null \
			or get_tree().get_first_node_in_group("dev_overlay") != null:  # (the F5 feedback box)
		return false
	if _target != null:
		return true
	return bool(STEPS[index].get("block", false)) and _desktop() != null


func _refresh_view() -> void:
	var on := _blocking()
	_overlay.visible = on
	var show_bubble := on and _target != null and String(STEPS[index].get("hint", "")) != ""
	if show_bubble and _bubble_for != step_id():
		_fill_bubble(STEPS[index])
	_bubble.visible = show_bubble
	if show_bubble:
		_place_bubble()
		if _ask.visible:
			pass  # the Esc prompt keeps the focus
		elif bool(STEPS[index].get("ok", false)):
			if get_viewport().gui_get_focus_owner() != _bubble_ok:
				_bubble_ok.grab_focus()
		elif _target.focus_mode != Control.FOCUS_NONE and get_viewport().gui_get_focus_owner() != _target:
			_target.grab_focus()


func _draw_overlay() -> void:
	var full := get_viewport().get_visible_rect()
	if _hole.size == Vector2.ZERO:
		_overlay.draw_rect(full, Color(DIM, DIM.a * 0.35))  # waiting for a message: a light dim
		return
	var holes: Array[Rect2] = [_hole]
	if _drop_hole.size != Vector2.ZERO:
		holes.append(_drop_hole)
	# Dim everything but the holes: cut the screen into a grid along the holes' edges and fill
	# the cells outside them.
	var xs := [0.0, full.size.x]
	var ys := [0.0, full.size.y]
	for h in holes:
		xs.append_array([clampf(h.position.x, 0, full.size.x), clampf(h.end.x, 0, full.size.x)])
		ys.append_array([clampf(h.position.y, 0, full.size.y), clampf(h.end.y, 0, full.size.y)])
	xs.sort()
	ys.sort()
	for i in xs.size() - 1:
		for j in ys.size() - 1:
			var cell := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			if cell.size.x <= 0.0 or cell.size.y <= 0.0:
				continue
			if not holes.any(func(h: Rect2): return h.encloses(cell)):
				_overlay.draw_rect(cell, DIM)
	var pulse := 0.55 + 0.45 * sin(_time * 5.0)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color(RING, pulse)
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(10)
	_overlay.draw_style_box(ring, _hole.grow(2.0 + pulse * 3.0))
	if holes.size() > 1:
		var ring2 := ring.duplicate() as StyleBoxFlat
		ring2.border_color = Color(Color("7ee08a"), 1.0 - pulse * 0.6)  # pulses against the first
		_overlay.draw_style_box(ring2, _drop_hole.grow(2.0 + (1.0 - pulse) * 3.0))


# --- Hint bubble -----------------------------------------------------------------------

func _build_bubble() -> void:
	_bubble = UI.panel(Color(0.08, 0.07, 0.14, 0.98), RING.darkened(0.15))
	_bubble.custom_minimum_size.x = 320
	_bubble.visible = false
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE  # never covers the target: only Got it takes clicks
	add_child(_bubble)
	var v := UI.vbox(6)
	_bubble.add_child(v)
	_bubble_name = UI.label("", 14, RING)
	_bubble_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(_bubble_name)
	_bubble_text = UI.wrap_label("", 16, Color.WHITE)
	_bubble_text.custom_minimum_size.x = 296
	v.add_child(_bubble_text)
	_bubble_ok = UI.button("Got it", 15, Color("3a6fd8"))
	_bubble_ok.custom_minimum_size = Vector2(110, 36)
	_bubble_ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	_bubble_ok.pressed.connect(func():
		Sfx.play("click")
		_advance())
	v.add_child(_bubble_ok)


func _fill_bubble(step: Dictionary) -> void:
	_bubble_for = String(step["id"])
	var store = load("res://scripts/ui/pc/parley/parley_store.gd").get_store()
	var who: Dictionary = store.profile(String(step.get("who", "")))
	_bubble_name.text = String(who.get("name", ""))
	_bubble_name.add_theme_color_override("font_color", who.get("color", RING))
	_bubble_text.text = Loc.t(String(step["hint"]))
	_bubble_ok.visible = bool(step.get("ok", false))
	_bubble_ok.disabled = bool(step.get("wait_story", false)) and _story_finished != String(step["id"])
	_bubble.reset_size()


## Next to the target: below it when there's room, else above; kept on screen.
func _place_bubble() -> void:
	var screen := get_viewport().get_visible_rect().size
	var s := _bubble.get_combined_minimum_size().max(_bubble.size)
	var pos := Vector2(_hole.get_center().x - s.x / 2.0, _hole.end.y + 14.0)
	if pos.y + s.y > screen.y - 8.0:
		pos.y = _hole.position.y - s.y - 14.0
	if pos.y < 8.0:  # a tall target (a window): beside it instead
		pos = Vector2(_hole.end.x + 14.0, _hole.position.y)
		if pos.x + s.x > screen.x - 8.0:
			pos.x = _hole.position.x - s.x - 14.0
	_bubble.position = pos.clamp(Vector2(8, 8), screen - s - Vector2(8, 8))


# --- Esc prompt: skip this part? ---------------------------------------------------------

func _build_ask() -> void:
	_ask = Control.new()
	_ask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ask.visible = false
	add_child(_ask)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # nothing under the prompt takes clicks
	_ask.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ask.add_child(center)
	var panel := UI.panel(Color(0.08, 0.07, 0.14, 0.98), RING.darkened(0.15))
	panel.custom_minimum_size.x = 440
	center.add_child(panel)
	_ask_panel = panel
	var v := UI.vbox(12)
	panel.add_child(v)
	v.add_child(UI.label("Skip tutorial?", 24, RING, HORIZONTAL_ALIGNMENT_CENTER, 3))
	_ask_text = UI.wrap_label("", 16, Color.WHITE)
	_ask_text.custom_minimum_size.x = 410
	_ask_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_ask_text)
	_ask_all = CheckBox.new()
	_ask_all.text = "Turn off all tutorials"
	_ask_all.add_theme_font_size_override("font_size", 16)
	_ask_all.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Drawn boxes with a bright border, so an unchecked one still reads as a checkbox (as in Settings)
	for nm in ["unchecked", "unchecked_disabled"]:
		_ask_all.add_theme_icon_override(nm, PcSettingsScript._box_icon(false))
	for nm in ["checked", "checked_disabled"]:
		_ask_all.add_theme_icon_override(nm, PcSettingsScript._box_icon(true))
	_ask_all.tooltip_text = "Skips the rest of the tutorial and every tutorial after it. You can turn them back on in Settings."
	v.add_child(_ask_all)
	var note := UI.label("You can turn them back on in Settings.", 13, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(note)
	var row := UI.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_ask_keep = UI.button("Keep going", 16, Color("3a6fd8"))
	_ask_keep.custom_minimum_size = Vector2(150, 40)
	_ask_keep.pressed.connect(func():
		Sfx.play("click")
		close_ask())
	row.add_child(_ask_keep)
	_ask_skip = UI.button("Skip", 16, Color("8a3b3b"))
	_ask_skip.custom_minimum_size = Vector2(150, 40)
	_ask_skip.pressed.connect(func():
		Sfx.play("click")
		skip_part(_ask_all.button_pressed))
	row.add_child(_ask_skip)
	_ask_all.toggled.connect(func(on: bool): _ask_skip.text = Loc.t("Skip all") if on else Loc.t("Skip"))


## Esc during a guided step: asks whether to skip the current part.
func open_ask() -> void:
	if not is_active() or _ask.visible:
		return
	_ask_text.text = Loc.t(String(PARTS[part_index()]["text"]))
	_ask_all.button_pressed = false
	_ask_skip.text = Loc.t("Skip")
	_ask.visible = true
	_ask_keep.grab_focus()


func close_ask() -> void:
	if _ask == null or not _ask.visible:
		return
	_ask.visible = false
	var f := get_viewport().gui_get_focus_owner()
	if f != null and _ask.is_ancestor_of(f):
		f.release_focus()
	_refresh_view()


func is_asking() -> bool:
	return _ask != null and _ask.visible


# --- Input filter ----------------------------------------------------------------------

## Whether a mouse button event may reach the game right now: anything while nothing blocks;
## otherwise the wheel (reading the chat), clicks on the highlighted control (not on info
## steps) and on the bubble's Got it.
func lets_click(event: InputEventMouseButton) -> bool:
	if is_asking():  # only the prompt's own controls (the dim behind it stops the rest)
		return event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] or _ask_panel.get_global_rect().has_point(event.position)
	if not _blocking():
		return true
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return true
	var p: Vector2 = event.position
	if bool(STEPS[index].get("drag", false)) and not event.pressed:
		return true  # a drag picked up on the target is dropped wherever the player lets go
	var info := bool(STEPS[index].get("ok", false))
	return (_hole.has_point(p) and not info) or (_bubble_ok.is_visible_in_tree() and _bubble_ok.get_global_rect().has_point(p))


func _input(event: InputEvent) -> void:
	# The F5 feedback box and the debug panel come first: the Esc prompt used to swallow every key
	# typed into the box while it was up (feedback 92)
	if get_tree().get_first_node_in_group("dev_overlay") != null or get_tree().get_first_node_in_group("debug_menu") != null:
		return
	if is_asking():
		# The prompt is modal: Esc again means Keep going; menu keys move between its controls
		# and press them; every other key is swallowed. Mouse clicks reach it (the dim behind it
		# stops them anywhere else).
		if event is InputEventMouseMotion:
			return
		if event is InputEventMouseButton:
			if not lets_click(event):
				get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_cancel") and not event.is_echo():
			get_viewport().set_input_as_handled()
			close_ask()
			return
		for a in ["ui_accept", "ui_left", "ui_right", "ui_up", "ui_down", "ui_focus_next", "ui_focus_prev"]:
			if event.is_action(a):
				return
		get_viewport().set_input_as_handled()
		return
	if not _blocking():
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		open_ask()
		return
	if event is InputEventMouseMotion:
		return  # hover stays live
	if event is InputEventMouseButton:
		if not lets_click(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode == KEY_F12 and OS.is_debug_build():
		return  # the debug panel stays reachable
	# Keys and controller: only "accept" on the highlighted control (or the bubble's button).
	# Press and release both pass: buttons fire on the release.
	if event.is_action("ui_accept") and _target != null:
		var focus := get_viewport().gui_get_focus_owner()
		var info := bool(STEPS[index].get("ok", false))
		if focus != null and ((not info and (focus == _target or _target.is_ancestor_of(focus))) or focus == _bubble_ok):
			return
		if event.is_pressed() and not info and _target.focus_mode == Control.FOCUS_NONE and _target.has_method("tutorial_activate"):
			get_viewport().set_input_as_handled()
			_target.tutorial_activate()  # e.g. the notification, which can't take focus
			return
	get_viewport().set_input_as_handled()
