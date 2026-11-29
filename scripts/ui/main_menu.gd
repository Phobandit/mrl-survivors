extends Control
## Title screen: shows crystals and the selected hero, and routes to a run or to Haven.

const UI = preload("res://scripts/ui/ui.gd")
const Starfield = preload("res://scripts/ui/starfield.gd")
const TITLE_LOGO: Texture2D = preload("res://assets/ui/title_logo.png")
const TITLE_CHARACTER: Texture2D = preload("res://assets/ui/title_character.png")
const CHARACTER_SCALE := 2.0  # whole numbers keep the pixel art even
const CHARACTER_GAP := 250.0  # distance from screen center to the character's left edge

var main
var reset_armed := false
var reset_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Starfield.new())
	_add_title_character()

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := UI.vbox(8)
	v.custom_minimum_size.x = 420
	center.add_child(v)

	# Pixel-art logo: scaled 2x with nearest filtering so it stays crisp.
	var logo := TextureRect.new()
	logo.texture = TITLE_LOGO
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = TITLE_LOGO.get_size() * 2.0
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(logo)
	v.add_child(UI.label("Survive the night. Summon legends.", 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var hero: Dictionary = GameData.HEROES[Meta.selected_hero]
	var rarity: int = hero["rarity"]
	var copies: int = Meta.heroes.get(Meta.selected_hero, 1)
	var card := UI.panel()
	v.add_child(card)
	var cv := UI.vbox(4)
	card.add_child(cv)
	cv.add_child(UI.label(Loc.t("Hero:  %s  [%s]") % [hero["name"], GameData.RARITY_NAMES[rarity]], 22, GameData.RARITY_COLORS[rarity], HORIZONTAL_ALIGNMENT_CENTER))
	cv.add_child(UI.label(Loc.t("%s   -   Rank %d / %d") % [hero["title"], copies - 1, GameData.MAX_COPIES - 1], 15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var wallet := UI.wallet(17)
	wallet.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_child(wallet)

	var start := UI.button("Start Run", 24, Color("3a6fd8"))
	start.custom_minimum_size.y = 52
	start.pressed.connect(func(): main.show_run_setup())
	v.add_child(start)
	var town := UI.button(GameData.BASE_NAME, 22, Color("c0733a"))
	town.tooltip_text = Loc.t("Your home base: summon in The Royal Parlor, heroes in the Barracks, %s in the Armory") % (Loc.t("relics, weapons and equipment") if GameData.RELICS_ENABLED else Loc.t("weapons and equipment"))
	town.pressed.connect(func(): main.show_town())
	v.add_child(town)
	var row := UI.hbox(12)
	v.add_child(row)
	var settings := UI.button("Settings", 20, Color("3d6b5c"))
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.pressed.connect(func(): main.show_settings())
	row.add_child(settings)
	var quit := UI.button("Quit", 20, Color("555c78"))
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(func(): get_tree().quit())
	row.add_child(quit)
	# Reset sits small at the end of this row (two clicks to confirm) to keep the menu short.
	reset_button = UI.button("Reset save", 14, Color("553333"))
	reset_button.custom_minimum_size.x = 112
	reset_button.pressed.connect(_on_reset)
	row.add_child(reset_button)

	var stats := Loc.t("Runs %d    Best time %s    Best kills %d") % [Meta.runs, UI.fmt_time(Meta.best_time), Meta.best_kills]
	v.add_child(UI.label(stats, 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var hint := Loc.t("Move: WASD / arrows / left stick     Dodge: Space     Pause: Esc")
	if OS.is_debug_build():
		hint += Loc.t("     Debug: F12")
	v.add_child(UI.label(hint, 13, Color(0.5, 0.53, 0.65), HORIZONTAL_ALIGNMENT_CENTER))
	start.call_deferred("grab_focus")


## Character art to the right of the menu, facing it, with a gentle idle bob.
func _add_title_character() -> void:
	var size := TITLE_CHARACTER.get_size() * CHARACTER_SCALE
	var art := TextureRect.new()
	art.texture = TITLE_CHARACTER
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Anchored to the screen center so it stays beside the menu at any window width.
	art.anchor_left = 0.5
	art.anchor_right = 0.5
	art.anchor_top = 0.5
	art.anchor_bottom = 0.5
	art.offset_left = CHARACTER_GAP
	art.offset_right = CHARACTER_GAP + size.x
	art.offset_top = -size.y / 2.0
	art.offset_bottom = size.y / 2.0
	add_child(art)

	# Gentle idle bob: up 6 px, back down, forever. Each step must take time, or a looping
	# tween finishes instantly and Godot reports an infinite loop.
	var bob := art.create_tween().set_loops()
	bob.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(art, "position:y", -6.0, 1.4).as_relative()
	bob.tween_property(art, "position:y", 6.0, 1.4).as_relative()


func _on_reset() -> void:
	if not reset_armed:
		reset_armed = true
		reset_button.text = "Erase all?"
		reset_button.tooltip_text = "Click again to erase ALL progress"
		return
	Meta.reset()
	main.show_menu()
