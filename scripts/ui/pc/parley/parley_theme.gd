extends RefCounted
## Parley's look: a dark chat-app palette and shared helpers. APP_NAME is the one place the
## app's name lives (the desktop icon caption is in pc_apps.gd).

const APP_NAME := "Parley"

const RAIL := Color("1e1f22")
const SIDEBAR := Color("2b2d31")
const CHAT := Color("313338")
const PANEL := Color("232428")          # user panel under the sidebar
const INPUT := Color("383a40")
const ROW_HOVER := Color("35373c")
const ROW_SELECTED := Color("404249")
const DIVIDER := Color("3f4147")
const TEXT := Color("dbdee1")
const HEADER := Color("f2f3f5")
const MUTED := Color("949ba4")
const FAINT := Color("6d6f78")
const ACCENT := Color("6c6ff2")         # blurple-like accent
const MENTION := Color("6fa8ff")        # an @name ping inside a message
const UNREAD := Color("f23f43")         # unread badges
const MOD_COLOR := Color("ff6fb5")      # every mod's name (profiles.json "mod"); pink is kept for mods
const STATUS := {"online": Color("23a55a"), "idle": Color("f0b232"), "dnd": Color("f23f43"), "offline": Color("80848e")}
const STATUS_NAMES := {"online": "Online", "idle": "Idle", "dnd": "Do Not Disturb", "offline": "Offline"}


static func box(bg: Color, radius: int = 0, margin: float = 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


static func label(text: String, font_size: int = 15, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Text from the data files (never through the translation table: it may hold any language).
static func data_label(text: String, font_size: int = 15, color: Color = TEXT) -> Label:
	var l := label(text, font_size, color)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


## A clickable sidebar / member row: flat, highlighted on hover and when selected.
static func row_button(height: float = 42.0) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("normal", box(Color(0, 0, 0, 0), 4))
	b.add_theme_stylebox_override("hover", box(ROW_HOVER, 4))
	b.add_theme_stylebox_override("pressed", box(ROW_SELECTED, 4))
	b.add_theme_stylebox_override("hover_pressed", box(ROW_SELECTED, 4))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), 4))
	b.toggle_mode = true
	b.mouse_entered.connect(func(): Sfx.play("hover"))
	return b


## Fills a container's area with a row laid out inside a button (children ignore the mouse).
static func row_content(b: Button, separation: int = 10) -> HBoxContainer:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 8)
	m.add_theme_constant_override("margin_right", 8)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	return h


## A red pill with a count (unread badges).
static func badge(n: int) -> Label:
	var l := label(str(n) if n < 100 else "99+", 12, Color.WHITE)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var s := box(UNREAD, 9)
	s.content_margin_left = 5
	s.content_margin_right = 5
	l.add_theme_stylebox_override("normal", s)
	l.custom_minimum_size = Vector2(18, 18)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
