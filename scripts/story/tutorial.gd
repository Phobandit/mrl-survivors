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

const UI = preload("res://scripts/ui/ui.gd")
const StoryDirector = preload("res://scripts/story/story_director.gd")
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
		"hint": "Press Start Run. Survive as long as you can!"},
	{"id": "first_run", "until": "run_ended", "checkpoint": "survivors"},
	{"id": "exit_program", "target": "exit_program", "who": "yukiko", "until": "desktop_shown", "checkpoint": "abby",
		"hint": "Someone messaged you on the PC. Press Exit Program to go back to the desktop."},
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
	{"id": "box_done", "target": "parlor_done", "who": "abby", "until": "parlor_results_done", "checkpoint": "done",
		"hint": "Your first toys! Press Done to finish."},
]

signal step_changed(id: String)  # "" when the tutorial is over

var index := -1           # current step in STEPS, -1 when the tutorial isn't running
var _story_started := ""  # the step whose story already played this session
var _story_finished := ""  # the step whose story has finished (wait_story steps)
var _target: Control = null
var _hole := Rect2()
var _time := 0.0
var _overlay: Control
var _bubble: PanelContainer
var _bubble_text: Label
var _bubble_name: Label
var _bubble_ok: Button
var _bubble_for := ""     # the step the bubble was built for


func _ready() -> void:
	layer = 90  # above every screen; Main's debug panel sits higher
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks are filtered in _input instead
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_build_bubble()
	_resume.call_deferred()  # after Meta has loaded the save


## Starts (or continues) the tutorial from the saved checkpoint.
func _resume() -> void:
	index = _find(Meta.tutorial)
	_story_started = ""
	_story_finished = ""
	_start_story()  # already on the desktop (a save reset from Settings)
	_refresh_view()


## Picks up the logged-in user's own progress (save_slot_manager.gd log_in).
func reload() -> void:
	_resume()


## Starts over from the first step (Meta.reset: a fresh save).
func restart() -> void:
	Meta.tutorial = STEPS[0]["id"]
	_resume()


## Ends the tutorial for this save (debug panel).
func skip() -> void:
	_finish()


func is_active() -> bool:
	return index >= 0 and not Meta.no_tutorial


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
	if not is_active():
		return
	if event == "desktop_shown":
		_start_story()
	if event == "story_done" and bool(STEPS[index].get("wait_story", false)):
		_story_finished = step_id()  # every message is in: Got it can be pressed
		_bubble_ok.disabled = false
		if _bubble.visible:
			_bubble_ok.grab_focus()
	if String(STEPS[index].get("until", "")) == event:
		_advance()


func _advance() -> void:
	index += 1
	if index >= STEPS.size():
		_finish()
		return
	Meta.tutorial = String(STEPS[index]["checkpoint"])
	Meta.save_game()
	_start_story()
	_refresh_view()
	step_changed.emit(step_id())


func _finish() -> void:
	var was_running := index >= 0
	index = -1
	Meta.tutorial = "done"
	Meta.save_game()
	_target = null
	_refresh_view()
	step_changed.emit("")
	if was_running and not Meta.no_tutorial:
		StoryDirector.trigger("tutorial_done")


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
	if story == "" or _desktop() == null:
		return
	_story_started = step_id()
	StoryDirector.trigger(story)


func _desktop() -> Node:
	return get_tree().get_first_node_in_group("pc_desktop")


# --- Following the target --------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if not is_active():
		if _overlay.visible:
			_refresh_view()
		return
	var step: Dictionary = STEPS[index]
	_target = _find_target(String(step.get("target", "")))
	if _target == null and String(step.get("target", "")).begins_with("toast:"):
		var d := _desktop()
		if d != null and d.has_method("show_thread_notification"):
			d.show_thread_notification(String(step["target"]).substr(6))  # a faded or lost notification comes back
	_hole = _target.get_global_rect().grow(PAD) if _target != null else Rect2()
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
	if not is_active() or get_tree().get_first_node_in_group("debug_menu") != null:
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
		if bool(STEPS[index].get("ok", false)):
			if get_viewport().gui_get_focus_owner() != _bubble_ok:
				_bubble_ok.grab_focus()
		elif _target.focus_mode != Control.FOCUS_NONE and get_viewport().gui_get_focus_owner() != _target:
			_target.grab_focus()


func _draw_overlay() -> void:
	var full := get_viewport().get_visible_rect()
	if _hole.size == Vector2.ZERO:
		_overlay.draw_rect(full, Color(DIM, DIM.a * 0.35))  # waiting for a message: a light dim
		return
	var h := _hole
	_overlay.draw_rect(Rect2(0, 0, full.size.x, h.position.y), DIM)
	_overlay.draw_rect(Rect2(0, h.end.y, full.size.x, full.size.y - h.end.y), DIM)
	_overlay.draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), DIM)
	_overlay.draw_rect(Rect2(h.end.x, h.position.y, full.size.x - h.end.x, h.size.y), DIM)
	var pulse := 0.55 + 0.45 * sin(_time * 5.0)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color(RING, pulse)
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(10)
	_overlay.draw_style_box(ring, h.grow(2.0 + pulse * 3.0))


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


# --- Input filter ----------------------------------------------------------------------

## Whether a mouse button event may reach the game right now: anything while nothing blocks;
## otherwise the wheel (reading the chat), clicks on the highlighted control (not on info
## steps) and on the bubble's Got it.
func lets_click(event: InputEventMouseButton) -> bool:
	if not _blocking():
		return true
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return true
	var p: Vector2 = event.position
	var info := bool(STEPS[index].get("ok", false))
	return (_hole.has_point(p) and not info) or (_bubble_ok.is_visible_in_tree() and _bubble_ok.get_global_rect().has_point(p))


func _input(event: InputEvent) -> void:
	if not _blocking():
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
