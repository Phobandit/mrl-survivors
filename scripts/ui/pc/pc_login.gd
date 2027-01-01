extends Control
## "Select User", the first screen after boot: one card per save slot (save_slot_manager.gd),
## showing the user's name, or "New User" for an empty slot. Pick a card, then Log In. A user
## without a name (a new one, or a save from before names) is first asked for one: a name box
## (at most SaveSlots.NAME_MAX characters) with OK and Cancel. Delete User (bottom left) erases
## the selected user's save for good, after a confirmation that starts on Cancel. Shut Down
## (bottom right) quits the game; Bedroom beside it gets up from the desk; Esc does nothing here (or cancels a box), so it can't close the
## game by accident.

signal logged_in(slot: int, user_name: String)
signal shut_down
signal stand_up

const UI = preload("res://scripts/ui/ui.gd")
const SaveSlots = preload("res://scripts/ui/pc/save_slot_manager.gd")
const Wallpaper = preload("res://scripts/ui/pc/pc_wallpaper.gd")
const T = preload("res://scripts/ui/pc/pc_theme.gd")
const Scanlines = preload("res://scripts/ui/pc/pc_scanlines.gd")
# The look is Art's "L2. Window" (tools/stage_art/bedroom_boot_login.py), laid out at 1280x720.
const AVATAR_COLORS := [Color("5fbef0"), Color("f5b946"), Color("5feb91")]
const PICKED_FILL := Color("1e0e1e")
const AVATAR := ["....####....", "...######...", "...######...", "...######...", "....####....",
	"............", "..########..", ".##########.", "############", "############"]

var selected := 0
var cards: Array[Button] = []
var _names: Array[Label] = []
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
	wall.dim = 0.125  # the theme draws it at 0.8; this screen wants 0.7
	add_child(wall)

	var window := _block(Rect2(320, 132, 640, 428), T.box(T.BACK, T.INK))
	var bar_style := T.box(T.BAR, Color(0, 0, 0, 0))
	bar_style.border_color = T.INK
	bar_style.border_width_bottom = 2
	_block(Rect2(2, 2, 636, 44), bar_style, window)
	var title := UI.label("", 32)
	T.text(title, 32)
	title.text = "> " + Loc.t("Select User").to_upper()
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # translated above
	title.position = Vector2(18, 7)
	window.add_child(title)

	card_row = UI.hbox(24)
	card_row.position = Vector2(364, 214)
	card_row.size = Vector2(552, 196)
	add_child(card_row)
	_build_cards()

	login_button = UI.button("", 34)
	login_button.text = Loc.t("Log In").to_upper()
	login_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	T.button(login_button, 34, T.INK, T.INK, T.BACK)
	_place(login_button, Rect2(520, 444, 240, 50))
	login_button.pressed.connect(log_in)

	var strip := T.box(T.BACK, Color(0, 0, 0, 0))
	strip.border_color = T.INK
	strip.border_width_top = 2
	_block(Rect2(0, 652, 1280, 68), strip)
	var brand := UI.label("MRL-OS", 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	T.text(brand, 32, T.SOFT)
	brand.position = Vector2(540, 666)
	brand.size = Vector2(200, 36)
	add_child(brand)

	var room_button := UI.button("Bedroom", 28)
	T.button(room_button, 28, T.BAR)
	_place(room_button, Rect2(864, 662, 190, 42))
	room_button.pressed.connect(func(): stand_up.emit())

	var off_button := UI.button("Shut Down", 28)
	T.button(off_button, 28, T.BACK, Color("d2505a"), Color("ff8c96"))
	_place(off_button, Rect2(1070, 662, 190, 42))
	off_button.pressed.connect(func(): shut_down.emit())

	# Delete User (bottom left): the selected user's save, after a confirmation
	delete_button = UI.button("Delete User", 28)
	T.button(delete_button, 28, T.BACK, Color("783c46"), Color("d2828c"))
	delete_button.add_theme_stylebox_override("disabled", T.box(T.BACK, Color("40262c"), 6.0))
	delete_button.add_theme_color_override("font_disabled_color", Color("6e4a50"))
	_place(delete_button, Rect2(20, 662, 190, 42))
	delete_button.pressed.connect(open_delete_box)
	add_child(Scanlines.new())

	select(SaveSlots.last_slot())
	cards[selected].call_deferred("grab_focus")


func _place(node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.size = rect.size
	add_child(node)


func _block(rect: Rect2, style: StyleBoxFlat, parent: Control = null) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", style)
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else self).add_child(p)
	return p


## One card per user (rebuilt after a user is deleted).
func _build_cards() -> void:
	for c in card_row.get_children():
		c.queue_free()
	cards.clear()
	_names.clear()
	var group := ButtonGroup.new()
	for i in SaveSlots.SLOT_COUNT:
		var card := _user_card(i, group)
		card_row.add_child(card)
		cards.append(card)


## A user card: a pixel avatar and the name. Clicking (or confirming) selects it; double-click
## logs straight in.
func _user_card(i: int, group: ButtonGroup) -> Button:
	var card := UI.button("", 18)
	card.toggle_mode = true
	card.button_group = group
	card.custom_minimum_size = Vector2(168, 196)
	var picked := T.box(PICKED_FILL, T.ACCENT)
	picked.set_border_width_all(3)
	card.add_theme_stylebox_override("normal", T.box(T.BACK, T.LINE))
	card.add_theme_stylebox_override("hover", T.box(T.BAR, T.INK))
	card.add_theme_stylebox_override("pressed", picked)
	card.add_theme_stylebox_override("hover_pressed", picked)
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())  # focusing picks, so "pressed" shows it
	card.pressed.connect(func(): select(i))
	card.focus_entered.connect(func(): select(i))  # arrow keys / d-pad pick the user too
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			select(i)
			log_in())

	var is_new: bool = not Meta.slot_summary(i)["exists"]
	var col: Color = AVATAR_COLORS[i % AVATAR_COLORS.size()]
	var avatar := Control.new()
	avatar.position = Vector2(48, 36)
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.draw.connect(func():
		for y in AVATAR.size():
			for x in AVATAR[y].length():
				if AVATAR[y][x] == "#":
					avatar.draw_rect(Rect2(x * 6, y * 6, 6, 6), col)
		if is_new:  # an empty slot: a pixel "+"
			avatar.draw_rect(Rect2(60, 42, 25, 25), T.ACCENT)
			avatar.draw_rect(Rect2(70, 47, 5, 15), T.BACK)
			avatar.draw_rect(Rect2(65, 52, 15, 5), T.BACK))
	card.add_child(avatar)
	var name_label := UI.label(SaveSlots.slot_name(i), 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	T.text(name_label, 32)
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # a player's name (slot_name translates "New User" itself)
	name_label.clip_text = true
	name_label.position = Vector2(6, 138)
	name_label.size = Vector2(156, 40)
	card.add_child(name_label)
	_names.append(name_label)
	return card


func select(i: int) -> void:
	selected = clampi(i, 0, cards.size() - 1)
	cards[selected].set_pressed_no_signal(true)
	for k in _names.size():
		_names[k].add_theme_color_override("font_color", T.ACCENT if k == selected else T.INK)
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
	var box := UI.panel()
	box.add_theme_stylebox_override("panel", T.box(T.BACK, border, 18.0))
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
	var m := _modal(Color("d2505a"))
	delete_panel = m[0]
	var v: VBoxContainer = m[1]
	var title := UI.label(Loc.t("Delete %s?") % SaveSlots.slot_name(selected), 24, Color.WHITE)
	T.text(title, 32)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # holds the user's name
	v.add_child(title)
	var what := UI.wrap_label("All of this user's progress is erased for good: heroes, toys, gear, currencies, records and chats. This can't be undone.", 15, Color("ffb3b3"))
	what.custom_minimum_size.x = 380
	v.add_child(what)
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	var cancel := UI.button("Cancel", 28)
	T.button(cancel, 28)
	cancel.custom_minimum_size = Vector2(120, 40)
	cancel.pressed.connect(close_delete_box)
	row.add_child(cancel)
	delete_confirm = UI.button("Delete", 28)
	T.button(delete_confirm, 28, T.BACK, Color("d2505a"), Color("ff8c96"))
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
	var m := _modal(T.INK)
	name_panel = m[0]
	var v: VBoxContainer = m[1]
	var ask := UI.label("What's your name?", 32)
	T.text(ask, 32)
	v.add_child(ask)
	var hint := UI.wrap_label(Loc.t("It shows on the desktop and in Parley. Up to %d characters.") % SaveSlots.NAME_MAX, 14, UI.MUTED)
	hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # translated above (it has a number in it)
	hint.custom_minimum_size.x = 380
	v.add_child(hint)
	name_edit = LineEdit.new()
	name_edit.max_length = SaveSlots.NAME_MAX
	name_edit.placeholder_text = Loc.t("Your name")
	name_edit.custom_minimum_size = Vector2(380, 44)
	T.text(name_edit, 30)
	name_edit.add_theme_stylebox_override("normal", T.box(T.BACK, T.LINE))
	name_edit.add_theme_stylebox_override("focus", T.box(Color(0, 0, 0, 0), T.ACCENT))
	name_edit.text_changed.connect(func(_t: String): _update_name_box())
	name_edit.text_submitted.connect(func(_t: String): confirm_name())
	v.add_child(name_edit)
	name_count = UI.label("", 13, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	name_count.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(name_count)
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	var cancel := UI.button("Cancel", 28)
	T.button(cancel, 28)
	cancel.custom_minimum_size = Vector2(120, 40)
	cancel.pressed.connect(close_name_box)
	row.add_child(cancel)
	name_ok = UI.button("OK", 28)
	T.button(name_ok, 28, T.INK, T.INK, T.BACK)
	name_ok.add_theme_stylebox_override("disabled", T.box(T.BAR, T.LINE, 6.0))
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
