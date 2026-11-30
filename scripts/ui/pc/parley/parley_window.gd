extends "res://scripts/ui/pc/pc_window.gd"
## Parley: a chat app on the PC desktop (a pc_window). Left to right: the server rail (Direct
## Messages home, then servers), the sidebar (channels or DMs, user panel), the chat, and the
## member list (servers only). Everything shown comes from parley_store.gd (data/parley/*.json).
## Opening a channel or DM marks it read for the logged-in user; new messages posted to the
## store while the window is open show up at once.

const PT = preload("res://scripts/ui/pc/parley/parley_theme.gd")
const Store = preload("res://scripts/ui/pc/parley/parley_store.gd")
const Rail = preload("res://scripts/ui/pc/parley/parley_rail.gd")
const Sidebar = preload("res://scripts/ui/pc/parley/parley_sidebar.gd")
const Chat = preload("res://scripts/ui/pc/parley/parley_chat.gd")
const Members = preload("res://scripts/ui/pc/parley/parley_members.gd")
const SIZE := Vector2(1120, 570)  # fits above the taskbar at 1280 x 720

var store
var view := "server"  # "server" or "dm"
var server_index := 0
var thread := ""      # open thread id
var last_channel := {}  # server id -> last opened channel thread id
var home_icon
var server_icons: Array = []
var sidebar
var chat
var members


func _init() -> void:
	title = PT.APP_NAME
	content_margin = 0


func _build() -> void:
	store = Store.get_store()
	store.message_posted.connect(_on_message_posted)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.custom_minimum_size = SIZE
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(h)

	var rail_bg := PanelContainer.new()
	var rs := PT.box(PT.RAIL, 0, 0)
	rs.content_margin_top = 8
	rail_bg.add_theme_stylebox_override("panel", rs)
	h.add_child(rail_bg)
	var rail := VBoxContainer.new()
	rail.add_theme_constant_override("separation", 0)
	rail_bg.add_child(rail)
	home_icon = Rail.new()
	home_icon.glyph = "home"
	home_icon.label_text = Loc.t("Direct Messages")
	home_icon.color = PT.ACCENT
	home_icon.pressed.connect(show_dms)
	rail.add_child(home_icon)
	var sep := ColorRect.new()
	sep.color = PT.DIVIDER
	sep.custom_minimum_size = Vector2(32, 2)
	sep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sep_box := MarginContainer.new()
	sep_box.add_theme_constant_override("margin_top", 4)
	sep_box.add_theme_constant_override("margin_bottom", 4)
	sep_box.add_child(sep)
	rail.add_child(sep_box)
	for i in store.servers.size():
		var s: Dictionary = store.servers[i]
		var icon = Rail.new()
		icon.label_text = Store.text(s.get("name", ""))
		icon.initials = _initials(icon.label_text)
		icon.color = Color(String(s.get("color", "#5865f2")))
		icon.pressed.connect(func(): show_server(i))
		rail.add_child(icon)
		server_icons.append(icon)

	sidebar = Sidebar.new()
	sidebar.thread_selected.connect(open_thread)
	h.add_child(sidebar)
	chat = Chat.new()
	h.add_child(chat)
	members = Members.new()
	h.add_child(members)

	if store.servers.is_empty():
		show_dms()
	else:
		show_server(0)


func _exit_tree() -> void:
	if store != null and store.message_posted.is_connected(_on_message_posted):
		store.message_posted.disconnect(_on_message_posted)


func show_server(i: int) -> void:
	view = "server"
	server_index = clampi(i, 0, store.servers.size() - 1)
	var s: Dictionary = store.servers[server_index]
	members.visible = true
	members.show_server(s)
	var tid: String = last_channel.get(s.get("id", ""), _first_channel(s))
	open_thread(tid)


func show_dms() -> void:
	view = "dm"
	members.visible = false
	# The first unread conversation, else the first one
	var tid := ""
	for dm in store.dm_list():
		var id: String = dm["id"]
		if tid == "" or (store.unread(id) > 0 and store.unread(tid) == 0):
			tid = id
	if thread != "" and store.has_thread(thread) and store.thread_info(thread)["server"] == "":
		tid = thread  # back to the DM that was open
	open_thread(tid)


## Opens a channel or DM (switching to the server or DM view it belongs to): shows its
## messages and marks it read.
func open_thread(tid: String) -> void:
	var th: Dictionary = store.thread_info(tid)
	if not th.is_empty():
		if th["server"] == "" and view != "dm":
			view = "dm"
			members.visible = false
		elif th["server"] != "" and view != "server":
			for i in store.servers.size():
				if store.servers[i].get("id", "") == th["server"]:
					server_index = i
			view = "server"
			members.visible = true
			members.show_server(store.servers[server_index])
	thread = tid
	if not th.is_empty():
		store.mark_read(tid)
		if th["server"] != "":
			last_channel[th["server"]] = tid
			chat.show_channel(tid, Store.text(th["name"]))
		else:
			chat.show_dm(tid, store.profile(String(th["with"])))
	_refresh_lists()


func _refresh_lists() -> void:
	if view == "server" and not store.servers.is_empty():
		sidebar.show_server(store.servers[server_index], thread)
	else:
		sidebar.show_dms(thread)
	home_icon.selected = view == "dm"
	home_icon.badge_count = store.dm_unread()
	for i in server_icons.size():
		server_icons[i].selected = view == "server" and i == server_index
		server_icons[i].unread = store.server_unread(store.servers[i])


func _on_message_posted(tid: String) -> void:
	if tid == thread:
		open_thread(tid)  # redraw and keep it read
	else:
		_refresh_lists()


func _first_channel(s: Dictionary) -> String:
	for cat in s.get("categories", []):
		for ch in cat.get("channels", []):
			if not ch.get("messages", []).is_empty() and String(ch.get("id", "")) == "general":
				return Store.thread_id(s, ch)
	for cat in s.get("categories", []):
		for ch in cat.get("channels", []):
			return Store.thread_id(s, ch)
	return ""


static func _initials(n: String) -> String:
	var parts := n.strip_edges().split(" ", false)
	if parts.is_empty():
		return "?"
	if parts[0].unicode_at(0) >= 0x2E80:  # CJK: first two characters
		return n.strip_edges().substr(0, 2)
	var s := ""
	for p in parts.slice(0, 3):
		s += p.substr(0, 1)
	return s.to_upper()
