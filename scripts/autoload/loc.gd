extends Node
## Localization. Text is translated through Godot's TranslationServer, from locale/strings.csv
## (keys = the English text, one column per language; Godot imports it into .translation files).
##   - Labels, buttons and tooltips translate their text by themselves (auto-translate), so plain
##     English strings in the UI code need no changes: only a row in strings.csv.
##   - Text built in code goes through Loc.t() BEFORE formatting: Loc.t("Kills  %d") % n. The
##     translation keeps the same placeholders in the same order.
##   - Plural "s" endings use Loc.s(n), which is "" in languages without plurals.
##   - GameData's tables (names, descriptions, tasks...) are translated in place when the
##     language changes; the English originals are kept so switching back restores them.
## The language is a shared setting (Meta.language, settings.json): every user sees it, and it
## survives a progress reset.

signal language_changed

const LANGUAGES := [["en", "English"], ["zh_CN", "简体中文"]]
# Dictionary keys in GameData whose String values are player-facing text
const TEXT_KEYS := ["name", "desc", "title", "prefix", "suffix", "source", "plural", "future", "blurb",
	"task", "start_hint", "short", "unit"]
# GameData tables to translate (dictionaries walked recursively for TEXT_KEYS)
const TABLES := ["CURRENCIES", "BANNERS", "STARLIGHT", "HEROES", "EQUIPMENT_AFFIXES", "EQUIPMENT_UNIQUES",
	"RELICS", "WEAPONS", "CONSUMABLES", "EVENTS", "EVENT_TRAITS", "GENERIC_TRAITS",
	"PROPS", "POWERUPS", "BOSSES", "STAGES", "CAMPS", "WARCHIEFS", "CAMP_TRAITS", "HERO_TRAITS", "HERO_CHALLENGES"]
# GameData dictionaries / arrays whose every String value is text
const PLAIN_TABLES := ["EQUIP_SLOT_NAMES", "EQUIP_SLOT_NOUNS", "BANNER_TIER_NAMES", "GENERIC_TIER_NAMES",
	"TOY_TIER_NAMES", "TOY_TIER_PLURALS"]

var language := "en"
var _originals: Array = []  # [container, key or index, English text]


func _ready() -> void:
	_add_cjk_font()
	_collect()
	set_language(Meta.language, false)


## The game's default font has no Chinese characters, so the bundled Noto Sans SC (SIL Open
## Font License, see assets/fonts/NotoSansSC-LICENSE.txt) is added as its fallback: Chinese
## text then looks the same on every PC instead of depending on the system's fonts. English text
## still uses the default font, since a fallback is only used for characters it lacks.
const CJK_FONT_PATH := "res://assets/fonts/NotoSansSC-Medium.otf"
const CJK_EMBOLDEN := 0.45

func _add_cjk_font() -> void:
	var base: Font = ThemeDB.fallback_font
	var cjk = load(CJK_FONT_PATH) if ResourceLoader.exists(CJK_FONT_PATH) else null
	if base == null or cjk == null:
		return
	# Medium is a little lighter than the default font's semi-bold: thicken it slightly to match
	var cjk_font := FontVariation.new()
	cjk_font.base_font = cjk
	cjk_font.variation_embolden = CJK_EMBOLDEN
	var fallbacks: Array[Font] = base.fallbacks.duplicate()
	fallbacks.append(cjk_font)
	base.fallbacks = fallbacks


## Translates a piece of text (English in, current language out). Line endings are normalized first:
## a multi-line string literal in a CRLF checkout of a .gd file (git autocrlf on Windows) holds CR LF,
## but the translation keys use LF only.
func t(text: String) -> String:
	if text.contains("\r"):
		text = text.replace("\r\n", "\n")
	return String(TranslationServer.translate(text))


## "s" for English plurals, "" for 1 and in languages without plurals: "%d charge%s" % [n, Loc.s(n)].
func s(n) -> String:
	return "" if language.begins_with("zh") or int(n) == 1 else "s"


func is_cjk() -> bool:
	return language.begins_with("zh")


## Switches the language (saved unless save is false) and re-translates the game data.
func set_language(code: String, save: bool = true) -> void:
	var known := false
	for l in LANGUAGES:
		if l[0] == code:
			known = true
	language = code if known else "en"
	TranslationServer.set_locale(language)
	for o in _originals:
		o[0][o[1]] = t(o[2]) if language != "en" else o[2]
	if save:
		Meta.language = language
		Meta.save_settings()  # shared by every user
	language_changed.emit()


## Every translatable string held in GameData, for set_language (and the extraction tool).
func _collect() -> void:
	_originals.clear()
	for table in TABLES:
		_walk(GameData.get(table))
	for table in PLAIN_TABLES:
		var data = GameData.get(table)
		if data is Dictionary:
			for k in data:
				if data[k] is String:
					_originals.append([data, k, data[k]])
		elif data is Array:
			for i in data.size():
				if data[i] is String:
					_originals.append([data, i, data[i]])
	var labels: Dictionary = GameData.MOD_LABELS
	for k in labels:
		_originals.append([labels[k], 0, labels[k][0]])


func _walk(data) -> void:
	if data is Dictionary:
		for k in data:
			var v = data[k]
			if v is String and k in TEXT_KEYS:
				_originals.append([data, k, v])
			elif v is Dictionary or v is Array:
				_walk(v)
	elif data is Array:
		for v in data:
			if v is Dictionary or v is Array:
				_walk(v)


## All English strings from GameData (for tools/loc_extract.gd).
func data_strings() -> PackedStringArray:
	var out := PackedStringArray()
	for o in _originals:
		out.append(o[2])
	return out
