extends Control
## "Select User", the first screen after boot: one card per save slot (save_slot_manager.gd),
## showing the user's name, or "New User" for an empty slot. Pick a card, then Log In. A user
## without a name (a new one, or a save from before names) is first asked for one: a name box
## (at most SaveSlots.NAME_MAX characters) with OK and Cancel. Delete User (bottom left) erases
## the selected user's save for good, after a confirmation that starts on Cancel. Shut Down
## (bottom right) quits the game; Esc does nothing here (or cancels a box), so it can't close the
## game by accident.

signal logged_in(slot: int, user_name: String)
signal shut_down

const UI = preload("res://scripts/ui/ui.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const Wallpaper = preload("res://scripts/ui/pc/pc_wallpaper.gd")
# Placeholder avatar colors, one per slot (swap for portraits later)
const AVATAR_COLORS := [Color("5f9de0"), Color("e3a845"), Color("6cc48a")]
const CARD_ACCENT := Color("8f74e8")

var selected := 0
var cards: Array[Button] = []
var card_row: HBoxContainer
var login_button: Button
var delete_button: Button
var delete_panel: Control = null  # the delete confirmation, while it's open
var delete_confirm: Button        # its Delete button
var name_panel: Control = null  # the name box, while it's open
var name_edit: LineEdit
var name_ok: Button
var name_count: Label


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

	card_row = UI.hbox(24)
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(card_row)
	_build_cards()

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

	# Delete User (bottom left): the selected user's save, after a confirmation
	delete_button = UI.button("Delete User", 16, Color("6b3333"))
	delete_button.custom_minimum_size = Vector2(150, 40)
	delete_button.anchor_top = 1
	delete_button.anchor_bottom = 1
	delete_button.offset_left = 20
	delete_button.offset_right = 170
	delete_button.offset_top = -60
	delete_button.offset_bottom = -20
	delete_button.pressed.connect(open_delete_box)
	add_child(delete_button)

	select(SaveSlots.last_slot())
	cards[selected].call_deferred("grab_focus")


## One card per user (rebuilt after a user is deleted).
func _build_cards() -> void:
	for c in card_row.get_children():
		c.queue_free()
	cards.clear()
	var group := ButtonGroup.new()
	for i in SaveSlots.SLOT_COUNT:
		var card := _user_card(i, group)
		card_row.add_child(card)
		cards.append(card)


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
	var is_new: bool = not Meta.slot_summary(i)["exists"]
	var name_label := UI.label(SaveSlots.slot_name(i), 18, UI.MUTED if is_new else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # a player's name (slot_name translates "New User" itself)
	name_label.clip_text = true
	name_label.custom_minimum_size.x = 150
	v.add_child(name_label)
	if is_new:  # an empty slot: a "+" on the avatar
		avatar.draw.connect(func():
			var font := avatar.get_theme_default_font()
			avatar.draw_circle(Vector2(76, 76), 15, CARD_ACCENT)
			avatar.draw_string(font, Vector2(68, 84), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE))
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
	if delete_button != null:  # only a user with a save can be deleted
		delete_button.disabled = not SaveSlots.has_save(selected)


## Logs the selected user in, or first asks a user without a name for one.
func log_in() -> void:
	if name_panel != null or delete_panel != null:
		return
	if SaveSlots.needs_name(selected):
		open_name_box()
	else:
		logged_in.emit(selected, "")


## A box over the dimmed screen (the name box, the delete confirmation): returns [the overlay,
## the box's content column].
func _modal(border: Color) -> Array:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var shade := ColorRect.new()  # blocks the cards behind it
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var box := UI.panel(Color(0.07, 0.07, 0.13, 0.98), border)
	box.custom_minimum_size.x = 420
	center.add_child(box)
	var v := UI.vbox(12)
	box.add_child(v)
	return [overlay, v]


# --- Delete User ------------------------------------------------------------------------

## "Delete <name>?": what is lost, Cancel (focused, so a stray Enter can't delete) and Delete.
func open_delete_box() -> void:
	if not SaveSlots.has_save(selected) or delete_panel != null or name_panel != null:
		return
	var m := _modal(Color("c25050"))
	delete_panel = m[0]
	var v: VBoxContainer = m[1]
	var title := UI.label(Loc.t("Delete %s?") % SaveSlots.slot_name(selected), 24, Color.WHITE)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # holds the user's name
	v.add_child(title)
	var what := UI.wrap_label("All of this user's progress is erased for good: heroes, toys, gear, currencies, Haven, records and chats. This can't be undone.", 15, Color("ffb3b3"))
	what.custom_minimum_size.x = 380
	v.add_child(what)
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	var cancel := UI.button("Cancel", 16, Color("555c78"))
	cancel.custom_minimum_size = Vector2(120, 40)
	cancel.pressed.connect(close_delete_box)
	row.add_child(cancel)
	delete_confirm = UI.button("Delete", 16, Color("8a3b3b"))
	delete_confirm.custom_minimum_size = Vector2(120, 40)
	delete_confirm.pressed.connect(confirm_delete)
	row.add_child(delete_confirm)
	cancel.call_deferred("grab_focus")


## Deletes the selected user's save; their card becomes "New User".
func confirm_delete() -> void:
	var i := selected
	close_delete_box()
	if SaveSlots.delete_user(i):
		Sfx.play("click")
	_build_cards()
	select(i)
	cards[i].call_deferred("grab_focus")


func close_delete_box() -> void:
	if delete_panel != null:
		delete_panel.queue_free()
		delete_panel = null
		cards[selected].grab_focus()


# --- Name box ---------------------------------------------------------------------------

func open_name_box() -> void:
	var m := _modal(CARD_ACCENT)
	name_panel = m[0]
	var v: VBoxContainer = m[1]
	v.add_child(UI.label("What's your name?", 24, Color.WHITE))
	var hint := UI.wrap_label(Loc.t("It shows on the desktop and in Parley. Up to %d characters.") % SaveSlots.NAME_MAX, 14, UI.MUTED)
	hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # translated above (it has a number in it)
	hint.custom_minimum_size.x = 380
	v.add_child(hint)
	name_edit = LineEdit.new()
	name_edit.max_length = SaveSlots.NAME_MAX
	name_edit.placeholder_text = Loc.t("Your name")
	name_edit.custom_minimum_size = Vector2(380, 44)
	name_edit.add_theme_font_size_override("font_size", 20)
	name_edit.text_changed.connect(func(_t: String): _update_name_box())
	name_edit.text_submitted.connect(func(_t: String): confirm_name())
	v.add_child(name_edit)
	name_count = UI.label("", 13, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	name_count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(name_count)
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	var cancel := UI.button("Cancel", 16, Color("555c78"))
	cancel.custom_minimum_size = Vector2(120, 40)
	cancel.pressed.connect(close_name_box)
	row.add_child(cancel)
	name_ok = UI.button("OK", 16, CARD_ACCENT)
	name_ok.custom_minimum_size = Vector2(120, 40)
	name_ok.pressed.connect(confirm_name)
	row.add_child(name_ok)
	_update_name_box()
	name_edit.call_deferred("grab_focus")


func _update_name_box() -> void:
	name_count.text = "%d / %d" % [name_edit.text.length(), SaveSlots.NAME_MAX]
	name_ok.disabled = SaveSlots.clean_name(name_edit.text) == ""


## OK (or Enter): logs in with the tidied name; an empty or blank name is refused.
func confirm_name() -> void:
	var n := SaveSlots.clean_name(name_edit.text)
	if n == "":
		return
	close_name_box()
	logged_in.emit(selected, n)


func close_name_box() -> void:
	if name_panel != null:
		name_panel.queue_free()
		name_panel = null
		cards[selected].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (name_panel != null or delete_panel != null):
		get_viewport().set_input_as_handled()
		close_name_box()
		close_delete_box()
