extends Control
## "Select User", the first screen after boot: one card per save slot (save_slot_manager.gd).
## Pick a card, then Log In. Shut Down (bottom right) quits the game; Esc does nothing here,
## so it can't close the game by accident.

signal logged_in(slot: int)
signal shut_down

const UI = preload("res://scripts/ui/ui.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const Wallpaper = preload("res://scripts/ui/pc/pc_wallpaper.gd")
# Placeholder avatar colors, one per slot (swap for portraits later)
const AVATAR_COLORS := [Color("5f9de0"), Color("e3a845"), Color("6cc48a")]
const CARD_ACCENT := Color("8f74e8")

var selected := 0
var cards: Array[Button] = []
var login_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wall := Wallpaper.new()
	wall.dim = 0.35
	add_child(wall)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := UI.vbox(22)
	center.add_child(v)
	v.add_child(UI.label("Select User", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 4))

	var row := UI.hbox(24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var group := ButtonGroup.new()
	for i in SaveSlots.SLOT_COUNT:
		var card := _user_card(i, group)
		row.add_child(card)
		cards.append(card)

	login_button = UI.button("Log In", 20, CARD_ACCENT)
	login_button.custom_minimum_size = Vector2(220, 48)
	login_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	login_button.pressed.connect(log_in)
	v.add_child(login_button)

	var off_button := UI.button("Shut Down", 16, Color("8a3b3b"))
	off_button.custom_minimum_size = Vector2(150, 40)
	off_button.anchor_left = 1
	off_button.anchor_right = 1
	off_button.anchor_top = 1
	off_button.anchor_bottom = 1
	off_button.offset_left = -170
	off_button.offset_right = -20
	off_button.offset_top = -60
	off_button.offset_bottom = -20
	off_button.pressed.connect(func(): shut_down.emit())
	add_child(off_button)

	select(SaveSlots.last_slot)
	cards[selected].call_deferred("grab_focus")


## A user card: placeholder avatar (colored circle with a head-and-shoulders shape) and name.
## Clicking (or confirming) selects it; double-click logs straight in.
func _user_card(i: int, group: ButtonGroup) -> Button:
	var card := UI.button("", 18, CARD_ACCENT)
	card.toggle_mode = true
	card.button_group = group
	card.custom_minimum_size = Vector2(170, 200)
	card.add_theme_stylebox_override("normal", UI.style(Color(0.06, 0.07, 0.12, 0.7), Color(1, 1, 1, 0.12), 14, 2))
	card.add_theme_stylebox_override("pressed", UI.style(Color(0.2, 0.16, 0.38, 0.85), CARD_ACCENT.lightened(0.3), 14, 3))
	card.add_theme_stylebox_override("hover_pressed", UI.style(Color(0.24, 0.19, 0.44, 0.9), CARD_ACCENT.lightened(0.45), 14, 3))
	card.pressed.connect(func(): select(i))
	card.focus_entered.connect(func(): select(i))  # arrow keys / d-pad pick the user too
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			select(i)
			log_in())

	var v := UI.vbox(12)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	var avatar := Control.new()
	avatar.custom_minimum_size = Vector2(96, 96)
	avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = AVATAR_COLORS[i % AVATAR_COLORS.size()]
	avatar.draw.connect(func():
		var c := Vector2(48, 48)
		avatar.draw_circle(c, 48, col.darkened(0.25))
		avatar.draw_circle(c + Vector2(0, -10), 18, col.lightened(0.45))
		avatar.draw_colored_polygon(_shoulders(c + Vector2(0, 30), 30.0), col.lightened(0.45))
		avatar.draw_arc(c, 47, 0, TAU, 48, col.lightened(0.3), 2.0, true))
	v.add_child(avatar)
	var name_label := UI.label(SaveSlots.slot_name(i), 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(name_label)
	return card


## Top half of a disc (the shoulders under the avatar's head), clipped to the avatar circle.
func _shoulders(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 17:
		var a := PI + k * PI / 16.0
		pts.append(c + Vector2(cos(a) * r, sin(a) * r * 0.8))
	return pts


func select(i: int) -> void:
	selected = clampi(i, 0, cards.size() - 1)
	cards[selected].set_pressed_no_signal(true)


func log_in() -> void:
	logged_in.emit(selected)
