extends Control
## The PC (Main.show_pc), where the game starts: disclaimer -> boot -> boot log -> Select User -> desktop, as one screen
## that swaps its own page. Desktop icons open other screens through Main (pc_apps.gd); those
## screens come back with Main.show_pc("desktop"), which skips the boot and login while a user
## is logged in. Log Off returns to Select User; Shut Down (desktop or Select User) quits.

const Disclaimer = preload("res://scripts/ui/pc/pc_disclaimer.gd")
const Boot = preload("res://scripts/ui/pc/pc_boot.gd")
const BootLog = preload("res://scripts/ui/pc/pc_boot_log.gd")
const Login = preload("res://scripts/ui/pc/pc_login.gd")
const Desktop = preload("res://scripts/ui/pc/pc_desktop.gd")
const Apps = preload("res://scripts/ui/pc/pc_apps.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
## Everything but the disclaimer is drawn on the bedroom's monitor (monitor_frame.gd), scaled onto
## it, so text stays at screen resolution.
const MonitorFrame = preload("res://scripts/ui/bedroom/monitor_frame.gd")

var main
var stage := "boot"  # where to start: "disclaimer", "boot", "login" or "desktop"
var page: Control = null  # the shown page (disclaimer, boot, boot log, login or desktop)
var frame: Control = null    # the bedroom and its monitor, behind and around the pages


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if stage == "desktop" and SaveSlots.is_logged_in():
		show_desktop()
	elif stage == "disclaimer":
		show_disclaimer()
	elif stage == "boot":
		show_boot()
	else:
		show_login()


func _set_page(node: Control) -> void:
	if page != null:
		page.queue_free()
	page = node
	if node.get_script() == Disclaimer:  # before the room: the whole screen
		add_child(node)
		return
	if frame == null:
		frame = MonitorFrame.new()
		add_child(frame)
	frame.content.add_child(node)


## The fan-project disclaimer (game start only), then the boot screen.
func show_disclaimer() -> void:
	var d := Disclaimer.new()
	d.finished.connect(func():
		if main != null:
			main.show_bedroom())
	_set_page(d)


func show_boot() -> void:
	var b := Boot.new()
	b.finished.connect(show_boot_log)
	_set_page(b)


func show_boot_log() -> void:
	var b := BootLog.new()
	b.finished.connect(show_login)
	_set_page(b)


func show_login() -> void:
	var l := Login.new()
	l.logged_in.connect(_on_logged_in)
	l.shut_down.connect(_on_shut_down)
	l.stand_up.connect(func():
		if main != null:
			main.show_bedroom("use"))
	if main != null:  # started up: sitting down again comes straight back here
		main.pc_booted = true
	_set_page(l)


## with_settings: reopen the Settings window (after a language change rebuilt the desktop).
func show_desktop(with_settings: bool = false) -> void:
	var d := Desktop.new()
	d.app_opened.connect(open_app)
	d.bedroom_requested.connect(func(): main.show_bedroom("use"))
	d.log_off.connect(_on_log_off)
	d.shut_down.connect(_on_shut_down)
	d.language_changed.connect(func(): show_desktop(true))
	d.debug_requested.connect(func():
		if main != null:
			main.open_debug_menu())
	_set_page(d)
	if with_settings:
		d.open_settings()


## Opens a desktop app: its window on the desktop ("window"), or its screen through
## Main.show_<screen>(Apps.RETURN_TO) ("screen").
func open_app(app: Dictionary) -> void:
	var window_path := String(app.get("window", ""))
	if window_path != "":
		if page != null and page.has_method("open_window") and ResourceLoader.exists(window_path):
			page.open_window(load(window_path))
		else:
			push_warning("PC app '%s': no window script at %s" % [app.get("id", "?"), window_path])
		return
	var method := "show_" + String(app.get("screen", ""))
	if main != null and main.has_method(method):
		main.call(method, Apps.RETURN_TO)
	else:
		push_warning("PC app '%s' has no Main.%s()" % [app.get("id", "?"), method])


## user_name: chosen on Select User for a new user ("" keeps the saved name).
func _on_logged_in(slot: int, user_name: String) -> void:
	SaveSlots.log_in(slot, user_name)
	show_desktop()


func _on_log_off() -> void:
	SaveSlots.log_off()
	show_login()


## Shut Down: closes the game.
func _on_shut_down() -> void:
	SaveSlots.log_off()
	if main != null:
		main.quit_game()
