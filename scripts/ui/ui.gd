extends RefCounted
## Small helpers for building styled UI from code.

const GOLD := Color("ffd36b")
const MUTED := Color(0.68, 0.72, 0.85)

# The "c" skin (terminal look, art direction spike 2026-12-30): set by the HUD for runs whose mode has
# "ui_c" (Test Lab) and cleared when the HUD goes. The helpers below read it, so every screen built
# during such a run (level-up, pause, character sheet, results...) picks the look up.
static var skin := ""
const C_BG := Color(0.027, 0.039, 0.063, 0.94)
const C_MAGENTA := Color("ff3df2")
const C_CYAN := Color("00e5ff")
const C_DIM := Color("3a3f55")
const C_TEXT := Color("d9fbff")
const C_MUTED_TEXT := Color("a9b6c8")
const PIXEL_FONT_PATH := "res://assets/fonts/VT323-Regular.ttf"
const PIXEL_SCALE := 1.35        # VT323 is small for its size: scale it up
const PIXEL_MIN_SIZE := 20       # labels at least this big use it (headings, numbers, buttons)
static var _pixel_font: Font = null


static func c() -> bool:
	return skin == "c"


## VT323, with the default font behind it so Chinese and other missing glyphs still show.
static func pixel_font() -> Font:
	if _pixel_font == null:
		var f := FontVariation.new()
		f.base_font = load(PIXEL_FONT_PATH)
		var fb: Array[Font] = [ThemeDB.fallback_font]
		f.fallbacks = fb
		_pixel_font = f
	return _pixel_font


## A terminal-look box: square corners, a 2 px border and a hard cyan edge on the left when `bright`.
static func c_style(bright: bool, margin: float = 12.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = C_BG
	s.border_color = C_MAGENTA if bright else C_DIM
	s.set_border_width_all(2)
	s.set_corner_radius_all(0)
	s.set_content_margin_all(margin)
	if bright:
		s.shadow_color = C_CYAN
		s.shadow_offset = Vector2(-3, 0)
		s.shadow_size = 1
	return s


static func style(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 10, border_width: int = 0, content_margin: float = 12.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(content_margin)
	if c():
		s.set_corner_radius_all(0)
		if border.a > 0.0 and border_width > 0:
			s.border_color = C_DIM
	return s


static func label(text: String, font_size: int = 18, color: Color = Color.WHITE, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	if c():
		if font_size >= PIXEL_MIN_SIZE:
			l.add_theme_font_override("font", pixel_font())
			l.add_theme_font_size_override("font_size", roundi(font_size * PIXEL_SCALE))
		if color.is_equal_approx(GOLD):
			color = C_CYAN
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l


static func wrap_label(text: String, font_size: int = 16, color: Color = MUTED, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(text, font_size, color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, font_size: int = 20, accent: Color = Color("3a6fd8")) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	if c():
		b.add_theme_font_override("font", pixel_font())
		b.add_theme_font_size_override("font_size", roundi(font_size * PIXEL_SCALE))
		b.add_theme_stylebox_override("normal", c_style(false, 8.0))
		b.add_theme_stylebox_override("hover", c_style(true, 8.0))
		b.add_theme_stylebox_override("pressed", c_style(true, 8.0))
		b.add_theme_stylebox_override("focus", c_style(true, 8.0))
		b.add_theme_stylebox_override("disabled", c_style(false, 8.0))
		b.add_theme_color_override("font_color", C_MUTED_TEXT)
		b.add_theme_color_override("font_hover_color", C_TEXT)
		b.add_theme_color_override("font_pressed_color", C_TEXT)
		b.add_theme_color_override("font_focus_color", C_TEXT)
		b.add_theme_color_override("font_disabled_color", Color(0.4, 0.42, 0.5))
		b.custom_minimum_size = Vector2(0, 48)
		b.mouse_entered.connect(func():
			if not b.disabled:
				Sfx.play("hover"))
		b.pressed.connect(func(): Sfx.play("click"))
		return b
	b.add_theme_stylebox_override("normal", style(accent.darkened(0.5), accent.darkened(0.1), 10, 2))
	b.add_theme_stylebox_override("hover", style(accent.darkened(0.25), accent.lightened(0.3), 10, 2))
	b.add_theme_stylebox_override("pressed", style(accent.darkened(0.65), accent, 10, 2))
	b.add_theme_stylebox_override("focus", style(Color(0, 0, 0, 0), Color(1, 1, 1, 0.85), 10, 2))
	b.add_theme_stylebox_override("disabled", style(Color(0.13, 0.13, 0.16), Color(0.28, 0.28, 0.33), 10, 2))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.45, 0.5))
	b.custom_minimum_size = Vector2(0, 48)
	b.mouse_entered.connect(func():
		if not b.disabled:
			Sfx.play("hover"))
	b.pressed.connect(func(): Sfx.play("click"))
	return b


static func panel(bg: Color = Color(0.07, 0.08, 0.13, 0.96), border: Color = Color(0.28, 0.33, 0.5)) -> PanelContainer:
	var p := PanelContainer.new()
	if c():
		p.add_theme_stylebox_override("panel", c_style(true, 18.0))
		return p
	p.add_theme_stylebox_override("panel", style(bg, border, 14, 2, 18.0))
	return p


static func vbox(separation: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func hbox(separation: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


static func margin(all: int) -> MarginContainer:
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, all)
	return m


## A currency icon followed by text (an amount, a cost...), tinted in the currency's color.
static func currency_chip(id: String, text: String, font_size: int = 17) -> HBoxContainer:
	var h := hbox(5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := preload("res://scripts/ui/currency_icon.gd").new()
	icon.currency = id
	icon.custom_minimum_size = Vector2(font_size + 4, font_size + 4)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)
	h.add_child(label(text, font_size, GameData.CURRENCIES[id]["color"]))
	return h


## Every currency the player holds, in a row: crystals, sigils, keys, then any `extra` ones.
static func wallet(font_size: int = 17, extra: Array = []) -> HBoxContainer:
	var h := hbox(16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id in GameData.CURRENCY_ORDER + extra:
		var chip := currency_chip(id, str(Meta.currency(id)), font_size)
		chip.tooltip_text = "%s - %s" % [GameData.CURRENCIES[id]["plural"], GameData.CURRENCIES[id]["source"]]
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(chip)
	return h


## "Master Volume" slider row, wired to Meta.volume. Plays a preview tick as it moves.
static func volume_row() -> HBoxContainer:
	var row := hbox(14)
	var name_label := label("Master Volume", 18)
	name_label.custom_minimum_size.x = 150
	row.add_child(name_label)

	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = roundf(Meta.volume * 100.0)
	slider.custom_minimum_size = Vector2(240, 32)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := style(Color(0.13, 0.15, 0.22), Color(0.3, 0.35, 0.5), 4, 1, 0.0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	slider.add_theme_stylebox_override("slider", track)
	var fill := style(C_CYAN if c() else Color("4fa8ff"), Color(0, 0, 0, 0), 4, 0, 0.0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", style(C_MAGENTA if c() else Color("7cc0ff"), Color(0, 0, 0, 0), 4, 0, 0.0))
	row.add_child(slider)

	var value_label := label("", 18, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	value_label.custom_minimum_size.x = 56
	row.add_child(value_label)
	var show := func(v: float): value_label.text = "Off" if v <= 0.0 else "%d%%" % roundi(v)
	show.call(slider.value)
	slider.value_changed.connect(func(v: float):
		Meta.set_volume(v / 100.0)
		show.call(v)
		Sfx.play("click"))
	return row


## Language buttons, one per Loc.LANGUAGES entry, the current one highlighted. Each name is
## written in its own language (never translated), so you can always find your way back.
## Picking another language switches (and saves) it, then calls on_changed (screens rebuild
## there, since text built in code doesn't re-translate by itself).
static func language_row(on_changed: Callable, button_width: float = 170.0) -> HBoxContainer:
	var langs := hbox(12)
	for l in Loc.LANGUAGES:
		var on: bool = Loc.language == l[0]
		var b := button(l[1], 18, Color("3a6fd8") if on else Color("444a60"))
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.name = "Lang_" + l[0]
		b.custom_minimum_size = Vector2(button_width, 44)
		if on:
			b.add_theme_stylebox_override("normal", style(Color("3a6fd8").darkened(0.2), Color.WHITE, 10, 2))
		b.pressed.connect(func():
			if Loc.language != l[0]:
				Loc.set_language(l[0])
				Sfx.play("click")
				on_changed.call())
		langs.add_child(b)
	return langs


static func fmt_time(t: float) -> String:
	var s := int(t)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [s / 60, s % 60]
