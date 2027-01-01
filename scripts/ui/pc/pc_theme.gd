extends RefCounted
## The desktop's look, "terminal T1" (TODO 153; Art's spec desktop_theme_t1.md): VT323, square
## 2 px borders, no shadows. Covers the desktop, its icons, the Start menu, the taskbar, window
## frames and notifications.

const INK := Color("a0e8f5")     # text, window borders
const ACCENT := Color("ff64b4")  # selection, close
const BACK := Color("060b12")    # panels
const SOFT := Color("70a8bc")    # secondary text
const LINE := Color("346476")    # inner borders
const BAR := Color("142a38")     # title bar fill
const APP_COLORS := {"survivors": Color("ff6eb4"), "parlor": Color("be96ff"), "collection": Color("f5a055"),
	"parley": Color("8796ff"), "equipment": Color("8cbef5"), "quests": Color("f5cd4b"),
	"glossary": Color("55d2e6"), "test_lab": Color("5feb91")}
const ICON_DIR := "res://assets/ui/pc/terminal/"
static var _font: Font = null


## VT323, with NotoSansSC behind it for Chinese.
static func font() -> Font:
	if _font == null:
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/VT323-Regular.ttf")
		var fallbacks: Array[Font] = [load("res://assets/fonts/NotoSansSC-Medium.otf")]
		f.fallbacks = fallbacks
		_font = f
	return _font


static func box(fill: Color, border: Color = Color(0, 0, 0, 0), margin: float = 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(2 if border.a > 0.0 else 0)
	s.set_content_margin_all(margin)
	return s


static func text(node: Control, size: int, color: Color = INK) -> void:
	node.add_theme_font_override("font", font())
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)


## A button: `fill` at rest, an accent block (dark text) under the pointer or focus.
static func button(b: Button, size: int, fill: Color = BACK, border: Color = LINE, color: Color = INK) -> void:
	text(b, size, color)
	b.add_theme_stylebox_override("normal", box(fill, border, 6.0))
	for state in ["hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, box(ACCENT, ACCENT, 6.0))
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, BACK)


## The app's pixel glyph (white on clear, tinted by the caller), or null.
static func glyph(app_id: String) -> Texture2D:
	var path := ICON_DIR + app_id + ".png"
	return load(path) if ResourceLoader.exists(path) else null
