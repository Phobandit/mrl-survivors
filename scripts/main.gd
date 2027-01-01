extends Node
## Root of the game: registers input actions and swaps between screens and runs. The game
## opens on the PC (disclaimer, boot, then Select User); its desktop is the hub every screen returns to.

const RunSetup = preload("res://scripts/ui/run_setup.gd")
const World = preload("res://scripts/run/world.gd")
const DebugMenu = preload("res://scripts/ui/debug_menu.gd")
const PcScreen = preload("res://scripts/ui/pc/pc_screen.gd")
const FeedbackNotes = preload("res://scripts/dev/feedback_notes.gd")
const BotRun = preload("res://scripts/dev/bot_run.gd")
const Bedroom = preload("res://scripts/ui/bedroom/bedroom_screen.gd")
const MonitorFrame = preload("res://scripts/ui/bedroom/monitor_frame.gd")

var current: Node
var run_frame: Control = null  # the bedroom monitor a Test Lab run is drawn on
var debug_menu: CanvasLayer = null
var feedback: CanvasLayer = null  # dev feedback notes (F5), debug builds only
var no_quit := false  # tests: quit_game() only emits quit_requested
var game_mode := "standard"  # GameData.GAME_MODES id: which program runs start from

var pc_booted := false  # the PC has been switched on this session: no boot screens again

signal quit_requested


# --- Debug panel (debug builds only: running from the editor or a debug export) -------------
# Opened from the PC desktop's Start menu (Debug); during a run, F12 opens it (the desktop
# can't be reached mid-run).

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12 and OS.is_debug_build() \
			and (debug_menu != null or (current != null and current.get_script() == World)):
		get_viewport().set_input_as_handled()
		if debug_menu == null:
			open_debug_menu()
		else:
			close_debug_menu()


func open_debug_menu() -> void:
	if debug_menu != null:
		return
	debug_menu = DebugMenu.new()
	debug_menu.main = self
	debug_menu.add_to_group("debug_menu")  # the tutorial lets input through while it's open
	add_child(debug_menu)


func close_debug_menu() -> void:
	if debug_menu == null:
		return
	debug_menu.restore_pause()
	debug_menu.queue_free()
	debug_menu = null
	# Screens that show currency redraw with the new amounts (a run is left as it is).
	if current and current.get_script() == PcScreen and current.page != null and current.page.get("window") != null \
			and current.page.window.has_method("refresh"):
		current.page.window.refresh()  # an open Royal Parlor shows the new amounts


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	if OS.is_debug_build():  # F5: write a feedback note on any screen (scripts/dev/feedback_notes.gd)
		feedback = FeedbackNotes.new()
		feedback.main = self
		# The last child of the root sees every key first (before the screens and the tutorial).
		get_tree().root.add_child.call_deferred(feedback)
	show_pc("disclaimer")


func _exit_tree() -> void:
	if feedback != null and is_instance_valid(feedback):
		feedback.flush()  # the game is closing: notes go to feedback/inbox.md
		feedback.queue_free()


func _swap(node: Node) -> void:
	get_tree().paused = false
	if current:
		current.queue_free()
	if run_frame != null:
		run_frame.queue_free()
		run_frame = null
	current = node
	node.set("main", self)
	# Main itself always processes (so F12 works even while paused); screens and runs pause.
	node.process_mode = Node.PROCESS_MODE_PAUSABLE
	if node is Node2D and node.get("game_mode") == "test":  # a Test Lab run: on the monitor, to try it there
		run_frame = MonitorFrame.new()
		add_child(run_frame)
		run_frame.host(node)
	else:
		add_child(node)


## The hub: the PC desktop (Select User when nobody is logged in). Screens' Back and the end of
## a run come here.
func show_menu() -> void:
	show_pc("desktop")


## Closes the game (PC Shut Down).
func quit_game() -> void:
	quit_requested.emit()
	if not no_quit:
		get_tree().quit()


## The PC (scripts/ui/pc/). stage: "disclaimer" (game start), "boot", "login", or "desktop" (coming back
## from a screen; falls back to Select User when nobody is logged in).
func show_pc(stage: String = "boot") -> void:
	var pc := PcScreen.new()
	pc.stage = stage
	_swap(pc)


## Pre-run screen (the PC desktop's MRL-Survivors icon): active hero, stage choice, Start Run.
## Opened from the desktop (return_to "pc") it is MRL-Survivors' standard mode; opened from
## anywhere else (the end of a run) it keeps the current game mode.
## Exit Program always returns to the desktop.
func show_run_setup(return_to: String = "") -> void:
	if return_to == "pc":
		game_mode = "standard"
	_swap(RunSetup.new())


## The Test Lab desktop app: the same pre-run screen and runs, in the "test" game mode
## (GameData.GAME_MODES), where new game modes get tried out.
func show_test_lab(_return_to: String = "") -> void:
	game_mode = "test"
	_swap(RunSetup.new())


func start_run() -> void:
	var w := World.new()
	w.game_mode = game_mode
	_swap(w)
	Tutorial.notify("run_started")


## The bedroom, the menu between runs: the game opens on it after the disclaimer. from "use"
## (leaving the PC) starts at the monitor and pulls back to the room.
func show_bedroom(from: String = "room") -> void:
	var room := Bedroom.new()
	room.from = from
	room.powered = pc_booted
	room.then = "" if from == "room" else "room"
	_swap(room)


## Sitting down at the PC: the first time it boots, then it is just on (at Select User until
## someone logs in).
func enter_pc() -> void:
	show_pc("desktop" if pc_booted else "boot")


## Test Lab's Bot Run button: a run the balance bot plays, to watch. Nothing from it is saved.
func start_bot_run() -> void:
	var bot_run := BotRun.new()
	bot_run.main = self
	add_child(bot_run)


func _setup_input() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_add_action("move_right", [KEY_D, KEY_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_add_action("move_up", [KEY_W, KEY_UP], JOY_AXIS_LEFT_Y, -1.0)
	_add_action("move_down", [KEY_S, KEY_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	if not InputMap.has_action("dodge"):
		InputMap.add_action("dodge")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_SPACE
		InputMap.action_add_event("dodge", key)
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_RIGHT_SHOULDER
		InputMap.action_add_event("dodge", pad)
	if not InputMap.has_action("map"):  # the map overlay (Test Lab runs: scripts/run/minimap.gd)
		InputMap.add_action("map")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_TAB
		InputMap.action_add_event("map", key)
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_BACK
		InputMap.action_add_event("map", pad)


func _add_action(action: String, keys: Array, axis: JoyAxis, axis_value: float) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.25)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	var joy := InputEventJoypadMotion.new()
	joy.axis = axis
	joy.axis_value = axis_value
	InputMap.action_add_event(action, joy)
