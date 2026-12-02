extends PanelContainer
## Parley's chat area: a header (#channel or the DM's user), the scrolling message list and the
## message bar (disabled for now). show_channel() / show_dm() render a thread's messages:
## a welcome block first, a divider before each new day, and consecutive messages from one
## author (same day, at most GROUP_MINUTES apart) grouped under a single avatar and name.

const PT = preload("res://scripts/ui/pc/parley/parley_theme.gd")
const Avatar = preload("res://scripts/ui/pc/parley/parley_avatar.gd")
const Store = preload("res://scripts/ui/pc/parley/parley_store.gd")
const GROUP_MINUTES := 7
const AVATAR := 40.0
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December"]

var header_row: HBoxContainer
var scroll: ScrollContainer
var list: VBoxContainer
var input: LineEdit


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override("panel", PT.box(PT.CHAT))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	add_child(v)

	var head := PanelContainer.new()
	var hs := PT.box(PT.CHAT, 0, 0)
	hs.content_margin_left = 16
	hs.border_color = Color(0, 0, 0, 0.35)
	hs.border_width_bottom = 1
	head.add_theme_stylebox_override("panel", hs)
	head.custom_minimum_size.y = 48
	v.add_child(head)
	header_row = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	head.add_child(header_row)

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	Tutorial.tag(scroll, "parley_messages")  # the tutorial lights up the messages to read
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(m)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.alignment = BoxContainer.ALIGNMENT_END
	m.add_child(list)

	var bar := MarginContainer.new()
	for side in ["left", "right"]:
		bar.add_theme_constant_override("margin_" + side, 16)
	bar.add_theme_constant_override("margin_bottom", 18)
	v.add_child(bar)
	input = LineEdit.new()
	input.editable = false  # mock-up: the player can't send yet
	input.custom_minimum_size.y = 44
	input.add_theme_font_size_override("font_size", 15)
	var ins := PT.box(PT.INPUT, 8, 0)
	ins.content_margin_left = 16
	input.add_theme_stylebox_override("normal", ins)
	input.add_theme_stylebox_override("read_only", ins)
	input.add_theme_color_override("font_placeholder_color", PT.FAINT)
	input.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
	input.tooltip_text = "Sending messages isn't available yet"
	bar.add_child(input)


func _set_header(title: String, glyph: String, p: Dictionary = {}) -> void:
	for c in header_row.get_children():
		c.queue_free()
	if not p.is_empty():
		var av := Avatar.new(p, 26.0, true)
		av.ring = PT.CHAT
		av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header_row.add_child(av)
	elif glyph != "":
		var g := PT.data_label(glyph, 22, PT.FAINT)
		g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		g.size_flags_vertical = Control.SIZE_FILL
		header_row.add_child(g)
	var t := PT.data_label(title, 16, PT.HEADER)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.size_flags_vertical = Control.SIZE_FILL
	header_row.add_child(t)


func show_channel(tid: String, channel_name: String) -> void:
	_set_header(channel_name, "#")
	input.placeholder_text = Loc.t("Message #%s") % channel_name
	var welcome := VBoxContainer.new()
	welcome.add_theme_constant_override("separation", 4)
	var circle := PT.data_label("#", 40, Color.WHITE)
	circle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	circle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	circle.custom_minimum_size = Vector2(68, 68)
	circle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	circle.add_theme_stylebox_override("normal", PT.box(PT.INPUT, 34))
	welcome.add_child(circle)
	welcome.add_child(PT.data_label(Loc.t("Welcome to #%s!") % channel_name, 26, PT.HEADER))
	welcome.add_child(PT.data_label(Loc.t("This is the start of the #%s channel.") % channel_name, 15, PT.MUTED))
	_render(tid, welcome)


func show_dm(tid: String, p: Dictionary) -> void:
	_set_header(p["name"], "", p)
	input.placeholder_text = Loc.t("Message @%s") % p["name"]
	var welcome := VBoxContainer.new()
	welcome.add_theme_constant_override("separation", 6)
	welcome.add_child(Avatar.new(p, 72.0))
	welcome.add_child(PT.data_label(p["name"], 26, PT.HEADER))
	var line := PT.data_label(Loc.t("This is the beginning of your direct message history with %s.") % p["name"], 15, PT.MUTED)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	welcome.add_child(line)
	_render(tid, welcome)


func _render(tid: String, welcome: Control) -> void:
	for c in list.get_children():
		c.queue_free()
	var pad := Control.new()
	pad.custom_minimum_size.y = 16
	list.add_child(pad)
	list.add_child(welcome)
	var store = Store.get_store()
	var prev := {}
	for msg in store.messages(tid):
		var t := _parse_time(String(msg.get("time", "")))
		var new_day: bool = prev.is_empty() or t["day"] != prev["t"]["day"]
		if new_day:
			list.add_child(_date_divider(t))
		var grouped: bool = not new_day and not prev.is_empty() and prev["author"] == msg.get("author", "") \
			and t["minutes"] - prev["t"]["minutes"] <= GROUP_MINUTES
		list.add_child(_message(msg, t, grouped))
		prev = {"author": msg.get("author", ""), "t": t}
	_scroll_to_end.call_deferred()


func _scroll_to_end() -> void:
	await get_tree().process_frame  # wait for the list to lay out
	if is_instance_valid(scroll):
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


## One message: avatar, colored name and time, then the text. Grouped messages are just
## the text, lined up under the first message's text.
func _message(msg: Dictionary, t: Dictionary, grouped: bool) -> Control:
	var p: Dictionary = Store.get_store().profile(String(msg.get("author", "")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 2)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if grouped:
		var gap := Control.new()
		gap.custom_minimum_size.x = AVATAR
		row.add_child(gap)
	else:
		var top := Control.new()
		top.custom_minimum_size.y = 14  # space between groups
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 0)
		wrap.add_child(top)
		wrap.add_child(row)
		row.add_child(Avatar.new(p, AVATAR))
		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 8)
		var n := PT.data_label(p["name"], 15, p["color"])
		name_row.add_child(n)
		var tl := PT.data_label(_fmt_stamp(t), 12, PT.MUTED)
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tl.size_flags_vertical = Control.SIZE_FILL
		name_row.add_child(tl)
		body.add_child(name_row)
	var raw := Store.text(msg.get("text", ""))
	var text: Control
	var marked := _mark_mentions(raw)
	if marked != "":
		var rt := RichTextLabel.new()
		rt.bbcode_enabled = true
		rt.fit_content = true
		rt.scroll_active = false
		rt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rt.add_theme_font_size_override("normal_font_size", 15)
		rt.add_theme_color_override("default_color", PT.TEXT)
		rt.text = marked
		text = rt
	else:
		var l := PT.data_label(raw, 15, PT.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text = l
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.custom_minimum_size.x = 120
	body.add_child(text)
	row.add_child(body)
	return row if grouped else row.get_parent()


## BBCode for a message with its "@name" pings (any member's name, longest match first) in
## MENTION blue, or "" when it pings nobody (then a plain Label is used).
func _mark_mentions(s: String) -> String:
	if not "@" in s:
		return ""
	var store = Store.get_store()
	var names: Array = [store.profile(Store.PLAYER)["name"]]
	for id in store.profiles:
		names.append(store.profile(id)["name"])
	names = names.filter(func(n): return String(n) != "")
	names.sort_custom(func(a, b): return String(a).length() > String(b).length())
	var out := ""
	var found := false
	var i := 0
	while i < s.length():
		var hit := ""
		if s[i] == "@":
			for n in names:
				if s.substr(i + 1, String(n).length()).to_lower() == String(n).to_lower():
					hit = String(n)
					break
		if hit != "":
			found = true
			out += "[color=#%s]@%s[/color]" % [PT.MENTION.to_html(false), hit.replace("[", "[lb]")]
			i += hit.length() + 1
		else:
			out += s[i].replace("[", "[lb]")
			i += 1
	return out if found else ""


func _date_divider(t: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.custom_minimum_size.y = 36
	var l := ColorRect.new()
	l.color = PT.DIVIDER
	l.custom_minimum_size.y = 1
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var d := PT.data_label(_fmt_date(t), 12, PT.MUTED)
	d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	d.size_flags_vertical = Control.SIZE_FILL
	h.add_child(d)
	var r := l.duplicate()
	h.add_child(r)
	return h


## "2026-11-28T21:02" (seconds optional) -> {y, m, d, hh, mm, day (sortable), minutes (since
## 1970, for grouping)}. A missing or malformed time counts as 1970-01-01 00:00.
static func _parse_time(s: String) -> Dictionary:
	var dt := {"year": 1970, "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0}
	var parts := s.strip_edges().replace(" ", "T").split("T")
	var date := parts[0].split("-") if parts.size() > 0 else PackedStringArray()
	if date.size() == 3 and date[0].is_valid_int() and date[1].is_valid_int() and date[2].is_valid_int():
		dt["year"] = date[0].to_int()
		dt["month"] = clampi(date[1].to_int(), 1, 12)
		dt["day"] = clampi(date[2].to_int(), 1, 31)
		var clock := parts[1].split(":") if parts.size() > 1 else PackedStringArray()
		if clock.size() >= 2:
			dt["hour"] = clampi(clock[0].to_int(), 0, 23)
			dt["minute"] = clampi(clock[1].to_int(), 0, 59)
	elif s != "":
		push_warning("Parley: bad message time '%s' (use YYYY-MM-DDTHH:MM)" % s)
	var unix := Time.get_unix_time_from_datetime_dict(dt)
	return {"y": dt["year"], "m": dt["month"], "d": dt["day"], "hh": dt["hour"], "mm": dt["minute"],
		"day": "%04d-%02d-%02d" % [dt["year"], dt["month"], dt["day"]], "minutes": int(unix / 60)}


## Message time: "11/28/2026 9:02 PM" (English) / "2026/11/28 21:02" (Chinese)
static func _fmt_stamp(t: Dictionary) -> String:
	if Loc.is_cjk():
		return "%d/%02d/%02d %02d:%02d" % [t["y"], t["m"], t["d"], t["hh"], t["mm"]]
	var h12: int = t["hh"] % 12
	return "%d/%d/%d %d:%02d %s" % [t["m"], t["d"], t["y"], 12 if h12 == 0 else h12, t["mm"], "PM" if t["hh"] >= 12 else "AM"]


## Divider date: "November 28, 2026" / "2026年11月28日"
static func _fmt_date(t: Dictionary) -> String:
	if Loc.is_cjk():
		return "%d年%d月%d日" % [t["y"], t["m"], t["d"]]
	return "%s %d, %d" % [MONTHS[t["m"] - 1], t["d"], t["y"]]
