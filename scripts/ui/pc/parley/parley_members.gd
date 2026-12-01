extends PanelContainer
## Parley's member list (server view): members grouped into Mod (profiles.json "mod", shown in
## pink), Online (online / idle / do not disturb) and Offline, each with avatar, status dot and
## name in their color.

const PT = preload("res://scripts/ui/pc/parley/parley_theme.gd")
const Avatar = preload("res://scripts/ui/pc/parley/parley_avatar.gd")
const Store = preload("res://scripts/ui/pc/parley/parley_store.gd")
const WIDTH := 220.0

var list: VBoxContainer


func _ready() -> void:
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", PT.box(PT.SIDEBAR))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 8)
	m.add_theme_constant_override("margin_top", 8)
	scroll.add_child(m)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	m.add_child(list)


func show_server(server: Dictionary) -> void:
	for c in list.get_children():
		c.queue_free()
	var store = Store.get_store()
	var mods: Array = []
	var online: Array = []
	var offline: Array = []
	for id in server.get("members", []):
		var p: Dictionary = store.profile(String(id))
		if p.get("mod", false):
			mods.append(p)
		else:
			(offline if p["status"] == "offline" else online).append(p)
	_group(Loc.t("Mod — %d") % mods.size(), mods, false)
	_group(Loc.t("Online — %d") % online.size(), online, false)
	_group(Loc.t("Offline — %d") % offline.size(), offline, true)


func _group(title: String, members: Array, faded: bool) -> void:
	if members.is_empty():
		return
	var t := PT.data_label(title.to_upper(), 12, PT.MUTED)
	t.custom_minimum_size.y = 32
	t.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	list.add_child(t)
	for p in members:
		var b := PT.row_button(42)
		b.toggle_mode = false
		b.tooltip_text = PT.STATUS_NAMES.get(p["status"], "")
		var h := PT.row_content(b, 12)
		var av := Avatar.new(p, 32.0, true)
		av.dim = faded
		av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(av)
		var n := PT.data_label(p["name"], 15, Color(p["color"], 0.45) if faded else p["color"])
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.size_flags_vertical = Control.SIZE_FILL
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		h.add_child(n)
		list.add_child(b)
