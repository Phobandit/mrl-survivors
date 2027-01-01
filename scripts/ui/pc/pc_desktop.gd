extends Control
## The PC desktop: wallpaper, the icon grid (built from pc_apps.gd) and a taskbar with the
## Start button, the logged-in user and a clock. The Start menu holds Settings (a desktop
## window, pc_settings.gd), Log Off and Shut Down. Esc (or controller Back) closes an open
## window, else opens and closes the Start menu. New Parley messages (story events) pop up as
## a notification in the bottom-right corner (pc_toast.gd); clicking it opens the chat.
## Debug builds add Debug to the Start menu (the developer panel, debug_menu.gd).

signal app_opened(app: Dictionary)
signal log_off
signal shut_down
signal language_changed  # from the Settings window: pc_screen rebuilds the desktop
signal debug_requested   # Start > Debug (debug builds): pc_screen opens Main's debug panel
signal bedroom_requested # the taskbar's Bedroom button: get up from the PC

const UI = preload("res://scripts/ui/ui.gd")
const T = preload("res://scripts/ui/pc/pc_theme.gd")
const Scanlines = preload("res://scripts/ui/pc/pc_scanlines.gd")
const Settings = preload("res://scripts/ui/pc/pc_settings.gd")
const Apps = preload("res://scripts/ui/pc/pc_apps.gd")
const Icon = preload("res://scripts/ui/pc/pc_icon.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const Wallpaper = preload("res://scripts/ui/pc/pc_wallpaper.gd")
const Toast = preload("res://scripts/ui/pc/pc_toast.gd")
const ParleyStore = preload("res://scripts/ui/pc/parley/parley_store.gd")
const ParleyWindow = preload("res://scripts/ui/pc/parley/parley_window.gd")
const PT = preload("res://scripts/ui/pc/parley/parley_theme.gd")
const StoryDirector = preload("res://scripts/story/story_director.gd")
const TASKBAR_HEIGHT := 48.0
const ACCENT := Color("8f74e8")

var icons: Array = []
var start_button: Button
var start_menu: PanelContainer
var start_menu_first: Button  # focused when the Start menu opens
var window: PanelContainer = null  # the desktop window on screen (pc_window.gd), if any
var open_windows: Array = []       # every open window, shown or minimized (a taskbar button each)
var task_row: HBoxContainer        # the taskbar buttons of the open windows
var toast  # pc_toast.gd: chat notifications, bottom right
var clock_label: Label
var _clock_text := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Wallpaper.new())
	# Clicking empty desktop closes the Start menu and clears the icon selection
	var backdrop := Control.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			close_start_menu()
			var f := get_viewport().gui_get_focus_owner()
			if f != null:
				f.release_focus())
	add_child(backdrop)

	# Icons flow top to bottom, then into the next column, like a desktop
	var grid := VFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 8)
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.offset_left = 8
	grid.offset_top = 16
	grid.offset_right = -16
	grid.offset_bottom = -TASKBAR_HEIGHT - 16
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grid)
	for app in Apps.APPS:
		var icon := Icon.new()
		icon.app = app
		icon.opened.connect(func(a: Dictionary): app_opened.emit(a))
		Tutorial.tag(icon, "app:" + String(app["id"]))
		grid.add_child(icon)
		icons.append(icon)

	_build_taskbar()
	_build_start_menu()
	toast = Toast.new()
	toast.bottom_gap = TASKBAR_HEIGHT
	toast.clicked.connect(open_conversation)
	add_child(toast)
	add_child(Scanlines.new())
	ParleyStore.get_store().message_posted.connect(_on_message_posted)
	if not icons.is_empty():
		icons[0].call_deferred("grab_focus")
	add_to_group("pc_desktop")
	Tutorial.notify.call_deferred("desktop_shown")


func _exit_tree() -> void:
	var store = ParleyStore.get_store()
	if store.message_posted.is_connected(_on_message_posted):
		store.message_posted.disconnect(_on_message_posted)


## A chat message arrived: notify, unless Parley is open on that conversation already.
func _on_message_posted(tid: String) -> void:
	if window != null and window.get_script() == ParleyWindow and window.thread == tid:
		return
	if show_thread_notification(tid, true):
		Sfx.play("message")


## Shows a conversation's latest message as a notification. Without `again`, a notification
## already up for that conversation is left alone (the tutorial calls this to bring one back).
func show_thread_notification(tid: String, again: bool = false) -> bool:
	if not again and toast.visible and toast.thread_id == tid:
		return false
	var store = ParleyStore.get_store()
	var msgs: Array = store.messages(tid)
	if msgs.is_empty():
		return false
	var msg: Dictionary = msgs.back()
	toast.show_message(tid, store.profile(String(msg.get("author", ""))), ParleyStore.text(msg.get("text", "")), PT.APP_NAME)
	return true


## Opens Parley on a conversation (clicking a notification).
func open_conversation(tid: String) -> void:
	if toast.thread_id == tid:
		toast.dismiss()
	open_window(ParleyWindow)
	if window != null and window.get_script() == ParleyWindow:
		window.open_thread(tid)
	Tutorial.notify("dm_opened:" + tid)


func _build_taskbar() -> void:
	var bar := PanelContainer.new()
	var bar_style := T.box(T.BACK, Color(0, 0, 0, 0), 6.0)
	bar_style.border_color = T.INK
	bar_style.border_width_top = 2
	bar.add_theme_stylebox_override("panel", bar_style)
	bar.anchor_left = 0
	bar.anchor_right = 1
	bar.anchor_top = 1
	bar.anchor_bottom = 1
	bar.offset_top = -TASKBAR_HEIGHT
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(bar)
	var row := UI.hbox(12)
	bar.add_child(row)
	start_button = UI.button("Start", 16)
	T.button(start_button, 28, T.INK, T.INK, T.BACK)
	start_button.custom_minimum_size = Vector2(96, 36)
	start_button.pressed.connect(toggle_start_menu)
	row.add_child(start_button)
	var room := UI.button("Bedroom", 16, Color("b0468a"))
	T.button(room, 26, T.BAR)
	room.custom_minimum_size = Vector2(120, 36)
	room.pressed.connect(func(): bedroom_requested.emit())
	row.add_child(room)
	var user := UI.label(SaveSlots.display_name(), 15)
	T.text(user, 24, T.SOFT)
	user.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # the player's name
	user.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(user)
	task_row = UI.hbox(6)  # a button per open window: click to show it, or minimize the shown one
	task_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(task_row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	clock_label = UI.label("", 13, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	T.text(clock_label, 20)
	clock_label.add_theme_constant_override("line_spacing", -6)
	clock_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clock_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	row.add_child(clock_label)
	_update_clock()


func _build_start_menu() -> void:
	start_menu = UI.panel()
	start_menu.add_theme_stylebox_override("panel", T.box(T.BACK, T.INK, 8.0))
	start_menu.anchor_top = 1
	start_menu.anchor_bottom = 1
	start_menu.offset_left = 8
	start_menu.offset_bottom = -TASKBAR_HEIGHT - 6
	start_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	start_menu.custom_minimum_size.x = 296
	start_menu.visible = false
	add_child(start_menu)
	var v := UI.vbox(8)
	start_menu.add_child(v)
	var who := UI.label(SaveSlots.display_name(), 18)
	T.text(who, 30)
	who.add_theme_stylebox_override("normal", T.box(T.BAR, Color(0, 0, 0, 0), 8.0))
	who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # the player's name
	v.add_child(who)
	v.add_child(HSeparator.new())
	var settings := UI.button("Settings", 16, Color("3d6b5c"))
	T.button(settings, 30, T.BACK, T.BACK)
	settings.alignment = HORIZONTAL_ALIGNMENT_LEFT
	settings.custom_minimum_size.y = 40
	settings.pressed.connect(open_settings)
	v.add_child(settings)
	start_menu_first = settings
	if OS.is_debug_build():  # developer panel (debug_menu.gd): editor runs and debug exports only
		var dbg := UI.button("Debug", 16, Color("ff8a3d"))
		T.button(dbg, 30, T.BACK, T.BACK)
		dbg.alignment = HORIZONTAL_ALIGNMENT_LEFT
		dbg.custom_minimum_size.y = 40
		dbg.pressed.connect(func():
			start_menu.visible = false
			debug_requested.emit())
		v.add_child(dbg)
	var off := UI.button("Log Off", 16, Color("555c78"))
	T.button(off, 30, T.BACK, T.BACK)
	off.alignment = HORIZONTAL_ALIGNMENT_LEFT
	off.custom_minimum_size.y = 40
	off.pressed.connect(func(): log_off.emit())
	v.add_child(off)
	var down := UI.button("Shut Down", 16, Color("8a3b3b"))
	T.button(down, 30, T.BACK, T.BACK)
	down.alignment = HORIZONTAL_ALIGNMENT_LEFT
	down.custom_minimum_size.y = 40
	down.pressed.connect(func(): shut_down.emit())
	v.add_child(down)


func open_start_menu() -> void:
	start_menu.visible = true
	start_menu_first.grab_focus()


## Opens the Settings window (story trigger "pc_settings_opened").
func open_settings() -> void:
	open_window(Settings)
	StoryDirector.trigger("pc_settings_opened")


## Opens a desktop window (a pc_window.gd script). One window shows at a time: opening another
## minimizes the one on screen to the taskbar; opening one that is already open (shown or
## minimized) brings it back as it was.
func open_window(script: Script) -> void:
	start_menu.visible = false
	for ow in open_windows:
		if ow.get_script() == script:
			restore_window(ow)
			return
	if window != null:
		minimize_window(window)
	var w = script.new()
	window = w
	open_windows.append(w)
	w.closed.connect(func():
		open_windows.erase(w)
		if window == w:
			window = null
			start_button.grab_focus()
		_refresh_tasks()
		Tutorial.notify("window_closed"))
	w.minimize_requested.connect(func(): minimize_window(w))
	if w.has_signal("language_changed"):
		w.language_changed.connect(func(): language_changed.emit())
	add_child(w)
	move_child(toast, -1)  # notifications stay on top
	_refresh_tasks()


## Hides a window to its taskbar button (its state is kept).
func minimize_window(w) -> void:
	if not is_instance_valid(w) or not w in open_windows:
		return
	w.visible = false
	if window == w:
		window = null
		start_button.grab_focus()
	_refresh_tasks()
	Tutorial.notify("window_minimized")


## Shows a minimized window again (the one on screen, if another, is minimized).
func restore_window(w) -> void:
	if not is_instance_valid(w) or not w in open_windows:
		return
	if window != null and window != w:
		minimize_window(window)
	w.visible = true
	window = w
	move_child(w, -1)
	move_child(toast, -1)
	_refresh_tasks()


func _refresh_tasks() -> void:
	if task_row == null:
		return
	for c in task_row.get_children():
		task_row.remove_child(c)
		c.queue_free()
	for w in open_windows:
		var on: bool = w == window
		var app := _app_of(w)
		var b := UI.button("" if not app.is_empty() else String(w.title), 13)
		T.button(b, 24, T.BAR, T.INK if on else T.LINE)
		b.custom_minimum_size = Vector2(44 if not app.is_empty() else 120, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = String(w.title)
		if not app.is_empty():  # the app's desktop icon, half size, centered on the button
			var ic = Icon.new()
			ic.app = app
			ic.compact = true
			ic.scale = Vector2(0.5, 0.5)
			ic.position = Vector2(6, 2) - Vector2(20, 8) * 0.5
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(ic)
		b.pressed.connect(func():
			if window == w:
				minimize_window(w)
			else:
				restore_window(w))
		task_row.add_child(b)


## The pc_apps.gd entry whose window script this window is ({} for windows with no icon, e.g. Settings).
func _app_of(w) -> Dictionary:
	var path: String = w.get_script().resource_path
	for a in Apps.APPS:
		if a.get("window", "") == path:
			return a
	return {}


func close_start_menu() -> void:
	if start_menu.visible:
		start_menu.visible = false
		start_button.grab_focus()


func toggle_start_menu() -> void:
	if start_menu.visible:
		close_start_menu()
	else:
		open_start_menu()


func _process(_delta: float) -> void:
	_update_clock()


func _update_clock() -> void:
	var d := Time.get_datetime_dict_from_system()
	var text := "%02d:%02d\n%04d-%02d-%02d" % [d["hour"], d["minute"], d["year"], d["month"], d["day"]]
	if text != _clock_text:
		_clock_text = text
		clock_label.text = text


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if window != null:  # Esc closes an open window first
			window.close()
		else:
			toggle_start_menu()
