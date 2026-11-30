extends PanelContainer
## Parley's sidebar: a server's channels (by category, unread channels in bright text with a
## dot) or the Direct Messages list (avatar, name, unread badge), with the user panel at the
## bottom. show_server() / show_dms() rebuild the list; thread_selected fires on a click.

signal thread_selected(thread_id: String)

const PT = preload("res://scripts/ui/pc/parley/parley_theme.gd")
const Avatar = preload("res://scripts/ui/pc/parley/parley_avatar.gd")
const Store = preload("res://scripts/ui/pc/parley/parley_store.gd")
const WIDTH := 240.0

var header: Label
var list: VBoxContainer
var rows := {}  # thread id -> row button


func _ready() -> void:
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", PT.box(PT.SIDEBAR))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	add_child(v)

	var head := PanelContainer.new()
	var hs := PT.box(PT.SIDEBAR, 0, 0)
	hs.content_margin_left = 16
	hs.border_color = Color(0, 0, 0, 0.35)
	hs.border_width_bottom = 1
	head.add_theme_stylebox_override("panel", hs)
	head.custom_minimum_size.y = 48
	v.add_child(head)
	header = PT.data_label("", 16, PT.HEADER)
	header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 8)
	m.add_theme_constant_override("margin_top", 8)
	scroll.add_child(m)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	m.add_child(list)

	v.add_child(_user_panel())


func _clear() -> void:
	for c in list.get_children():
		c.queue_free()
	rows.clear()


## A server's channels by category; selected_tid is highlighted.
func show_server(server: Dictionary, selected_tid: String) -> void:
	_clear()
	header.text = Store.text(server.get("name", ""))
	var store = Store.get_store()
	for cat in server.get("categories", []):
		var cl := PT.data_label(Store.text(cat.get("name", "")).to_upper(), 12, PT.MUTED)
		cl.custom_minimum_size.y = 28
		cl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		list.add_child(cl)
		for ch in cat.get("channels", []):
			var tid := Store.thread_id(server, ch)
			var unread: int = store.unread(tid)
			var b := PT.row_button(34)
			b.button_pressed = tid == selected_tid
			var h := PT.row_content(b, 6)
			var mark := PT.data_label("#", 20, PT.FAINT)
			mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			mark.size_flags_vertical = Control.SIZE_FILL
			h.add_child(mark)
			var bright := unread > 0 or tid == selected_tid
			var n := PT.data_label(Store.text(ch.get("name", "")), 15, PT.HEADER if bright else PT.MUTED)
			n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			n.size_flags_vertical = Control.SIZE_FILL
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.clip_text = true
			h.add_child(n)
			if unread > 0 and tid != selected_tid:
				h.add_child(PT.badge(unread))
			b.pressed.connect(func(): thread_selected.emit(tid))
			list.add_child(b)
			rows[tid] = b


## The Direct Messages list; selected_tid is highlighted.
func show_dms(selected_tid: String) -> void:
	_clear()
	header.text = Loc.t("Direct Messages")
	var store = Store.get_store()
	var title := PT.label("DIRECT MESSAGES", 12, PT.MUTED)
	title.custom_minimum_size.y = 28
	title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	list.add_child(title)
	for dm in store.dm_list():
		var tid: String = dm["id"]
		var p: Dictionary = store.profile(dm["with"])
		var unread: int = store.unread(tid)
		var b := PT.row_button(44)
		b.button_pressed = tid == selected_tid
		var h := PT.row_content(b, 12)
		var av := Avatar.new(p, 32.0, true)
		av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(av)
		var n := PT.data_label(p["name"], 15, PT.HEADER if unread > 0 or tid == selected_tid else PT.MUTED)
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.size_flags_vertical = Control.SIZE_FILL
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		h.add_child(n)
		if unread > 0 and tid != selected_tid:
			h.add_child(PT.badge(unread))
		b.pressed.connect(func(): thread_selected.emit(tid))
		list.add_child(b)
		rows[tid] = b


## The logged-in user, at the bottom: avatar with status, name and status text.
func _user_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var s := PT.box(PT.PANEL, 0, 8)
	p.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var me: Dictionary = Store.get_store().profile(Store.PLAYER)
	var av := Avatar.new(me, 32.0, true)
	av.ring = PT.PANEL
	h.add_child(av)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	v.add_child(PT.data_label(me["name"], 14, PT.HEADER))
	v.add_child(PT.label(PT.STATUS_NAMES[me["status"]], 12, PT.MUTED))
	return p
