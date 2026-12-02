extends RefCounted
## The Royal Parlor app's look (PC desktop version, layout "A: storefront"): palette and the
## small building blocks its pages share. Summoning itself is Meta's (pull, open_starlight...).

const UI = preload("res://scripts/ui/ui.gd")

const BG := Color("0f1220")          # page background
const NAV := Color("141729")         # tab list
const CARD := Color("171a2b")
const CARD_HOVER := Color("1e2235")
const BORDER := Color("2c3250")
const TEXT := Color("eef0fa")
const MUTED := Color("aab1cc")
const FAINT := Color("7d84a3")
const ACCENT := Color("8f74e8")
const ACCENT_SOFT := Color("b79cff")
const SELECTED := Color("2b2452")
const FEATURE := Color("2a1d4f")      # featured banner panel
const FEATURE_BORDER := Color("5b47a8")
const RED := Color("f23f43")


static func box(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 12, width: int = 0, margin: float = 0.0) -> StyleBoxFlat:
	var s := UI.style(bg, border, radius, width, margin)
	return s


static func panel(bg: Color = CARD, border: Color = BORDER, radius: int = 12, margin: float = 14.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, radius, 1, margin))
	return p


## A small colored tag: "LEGENDARY", "HERO BANNER", "NEW"...
static func tag(text: String, bg: Color, fg: Color, size: int = 11) -> Label:
	var l := UI.label(text, size, fg)
	var s := box(bg, Color(0, 0, 0, 0), 6, 0, 0.0)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	l.add_theme_stylebox_override("normal", s)
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


## The three rarity odds of a banner as colored chips: "SSR 35%" "SR 55%" "R 10%".
static func rate_chips(rates: Array) -> HBoxContainer:
	var h := UI.hbox(6)
	for r in [2, 1, 0]:
		var col: Color = GameData.RARITY_COLORS[r]
		h.add_child(tag("%s %d%%" % [GameData.RARITY_NAMES[r], roundi(float(rates[r]) * 100.0)], col.darkened(0.78), col, 12))
	return h


## A page header: title and subtitle on the left, the wallet on the right (unless show_wallet is false).
static func header(title: String, subtitle: String, show_wallet: bool = true) -> HBoxContainer:
	var h := UI.hbox(12)
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UI.label(title, 22, TEXT))
	if subtitle != "":
		v.add_child(UI.label(subtitle, 13, MUTED))
	if show_wallet:
		var w := UI.wallet(14)
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(w)
	return h


## A Starlight meter row: label, "value / max", bar.
static func starlight_bar(value: float, width: float = 360.0) -> VBoxContainer:
	var v := UI.vbox(4)
	v.custom_minimum_size.x = width
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var top := UI.hbox(8)
	v.add_child(top)
	var caption := UI.label("Starlight", 12, Color("c8c1ea"))
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(caption)
	var full := value >= GameData.STARLIGHT_MAX
	top.add_child(UI.label(Loc.t("FULL") if full else "%d / %d" % [roundi(value), GameData.STARLIGHT_MAX], 12, GameData.STARLIGHT_COLOR if full else Color("c8c1ea")))
	var bar := ProgressBar.new()
	bar.max_value = GameData.STARLIGHT_MAX
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.add_theme_stylebox_override("background", box(Color("191433"), Color(0, 0, 0, 0), 4))
	bar.add_theme_stylebox_override("fill", box(GameData.STARLIGHT_COLOR if full else ACCENT_SOFT, Color(0, 0, 0, 0), 4))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	return v


## A summon button: "Summon x10" with its cost below. accent: blue for x1, gold for x10.
static func pull_button(title: String, cost: String, accent: Color, width: float = 210.0) -> Button:
	var b := UI.button("", 15, accent)
	b.custom_minimum_size = Vector2(width, 50)
	var v := UI.vbox(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	v.add_child(UI.label(title, 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(cost, 12, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	return b


## The text shown when a 10x summon has a guarantee ("At least one SSR in every 10x summon").
static func guarantee_text(b: Dictionary) -> String:
	if b["pool"] == "relic":  # Mystery Boxes speak in toy tiers
		return Loc.t("At least one doll in every 10x opening") if int(b["guarantee10"]) == 2 else Loc.t("At least one figure or doll in every 10x opening")
	return Loc.t("At least one %s in every 10x summon") % ("SSR" if int(b["guarantee10"]) == 2 else Loc.t("SR or better"))


# Translation keys built from pull_verb() (listed so the string extractor finds them)
const VERB_KEYS := ["Summon x1", "Summon x10", "Summon x%d again", "Open x1", "Open x10", "Open x%d again"]


## The verb on a banner's buttons: "Summon", or "Open" for Mystery Boxes.
static func pull_verb(pool: String) -> String:
	return "Open" if pool == "relic" else "Summon"


static func pool_name(pool: String) -> String:
	return {"hero": Loc.t("HERO BANNER"), "relic": Loc.t("MYSTERY BOX"), "equipment": Loc.t("EQUIPMENT BANNER")}.get(pool, "")
