extends Node
## Root of the game: registers input actions and swaps between menu screens and runs.

const MainMenu = preload("res://scripts/ui/main_menu.gd")
const GachaScreen = preload("res://scripts/ui/gacha_screen.gd")
const RunSetup = preload("res://scripts/ui/run_setup.gd")
const BarracksScreen = preload("res://scripts/ui/barracks_screen.gd")
const ArmoryScreen = preload("res://scripts/ui/armory_screen.gd")
const SettingsScreen = preload("res://scripts/ui/settings_screen.gd")
const TownScreen = preload("res://scripts/ui/town_screen.gd")
const World = preload("res://scripts/run/world.gd")
const DebugMenu = preload("res://scripts/ui/debug_menu.gd")

var current: Node
var debug_menu: CanvasLayer = null


# --- Debug panel (F12, debug builds only: running from the editor or a debug export) ---------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12 and OS.is_debug_build():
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
	add_child(debug_menu)


func close_debug_menu() -> void:
	if debug_menu == null:
		return
	debug_menu.restore_pause()
	debug_menu.queue_free()
	debug_menu = null
	# Screens that show currency redraw with the new amounts (a run is left as it is).
	if current and current.get_script() == MainMenu:
		show_menu()
	elif current and current.get_script() == GachaScreen:
		current._refresh()
	elif current and current.get_script() == TownScreen:
		show_town()  # building levels may have changed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	show_menu()


func _swap(node: Node) -> void:
	get_tree().paused = false
	if current:
		current.queue_free()
	current = node
	node.set("main", self)
	# Main itself always processes (so F12 works even while paused); screens and runs pause.
	node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(node)


func show_menu() -> void:
	_swap(MainMenu.new())


func show_gacha() -> void:
	_swap(GachaScreen.new())


func show_settings() -> void:
	_swap(SettingsScreen.new())


func show_town() -> void:
	_swap(TownScreen.new())


## Pre-run screen: active hero, stage choice, Start Run.
func show_run_setup() -> void:
	_swap(RunSetup.new())


## Barracks: every hero. return_to: "town" (from Haven) or "run_setup" (from Change hero).
func show_barracks(return_to: String = "town") -> void:
	var b := BarracksScreen.new()
	b.return_to = return_to
	_swap(b)


## Armory: relics, weapons and equipment. tab: "relics", "weapons" or "equipment"; empty opens
## the first tab (Weapons while relics are off).
func show_armory(tab: String = "") -> void:
	var a := ArmoryScreen.new()
	if tab == "" or (tab == "relics" and not GameData.RELICS_ENABLED):
		tab = "relics" if GameData.RELICS_ENABLED else "weapons"
	a.tab = tab
	_swap(a)


func start_run() -> void:
	_swap(World.new())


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
