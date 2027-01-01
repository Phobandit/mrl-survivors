extends CanvasLayer
## Test Lab's "Bot Run": the balance bot (tests/bot/bot_player.gd) plays one run while you watch,
## with the hero, stage, gear and toys picked on this user. Nothing from it is saved: saving is
## off while it plays, and the user is read back from disk when the run is left.

const Bot = preload("res://tests/bot/bot_player.gd")
const UI = preload("res://scripts/ui/ui.gd")
const MENU_DELAY := 1.2  # seconds a menu stays up before the bot picks, so you can read it

var main
var bot
var run                  # the World the bot is playing
var _was_no_save := false
var _was_no_tutorial := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	Meta.save_game()  # what's picked now (hero, stage) is kept; nothing after this is
	_was_no_save = Meta.no_save
	_was_no_tutorial = Meta.no_tutorial
	Meta.no_save = true
	Meta.no_tutorial = true

	var note := UI.label("BOT PLAYING  -  nothing from this run is saved", 15, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 4)
	note.position = Vector2(16, 12)  # the top left corner is free of HUD
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(note)

	main.start_run()
	run = main.current
	bot = Bot.new()
	bot.main = main
	bot.menu_delay = MENU_DELAY
	add_child(bot)
	bot.reset()


## The run was left (back to Start Run, the desktop, or another run): give the user back.
func _process(_delta: float) -> void:
	if main.current != run:
		queue_free()


func _exit_tree() -> void:
	if bot != null:
		bot.release()  # let go of the movement keys
	Meta.no_tutorial = _was_no_tutorial
	Meta.no_save = _was_no_save
	if not _was_no_save:  # (a sandboxed test has nothing on disk to read back)
		Meta.load_game()
