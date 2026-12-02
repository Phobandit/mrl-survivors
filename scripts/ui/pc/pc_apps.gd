extends RefCounted
## The PC desktop's icons, in grid order. Adding an icon = adding an entry:
##   "id"     unique key
##   "name"   caption under the icon (English; translated through locale/strings.csv)
##   "icon"   res:// path of the icon image (drawn on a tile in "color"), or "" for a
##            placeholder tile showing "glyph" (a drawn mark, see pc_icon.gd) or else the
##            name's first letter
##   "color"  tile color
## and what it opens, one of:
##   "window" a pc_window.gd script, opened as a window on the desktop (closing it shows the
##            desktop again)
##   "screen" a full screen: Main.show_<screen>(RETURN_TO). That show_ function must take a
##            return_to argument, and the screen must go back to the desktop
##            (Main.show_pc("desktop")) when it is RETURN_TO. See run_setup.gd.

const RETURN_TO := "pc"

const APPS := [
	{"id": "survivors", "name": "MRL-Survivors", "icon": "res://icon.png", "color": Color("2a1d3a"),
		"screen": "run_setup"},
	{"id": "parlor", "name": "Royal Parlor", "icon": "", "glyph": "shop", "color": Color("a77bf0"),
		"window": "res://scripts/ui/pc/parlor/parlor_window.gd"},
	{"id": "collection", "name": "Collection", "icon": "", "glyph": "case", "color": Color("8a5a34"),
		"window": "res://scripts/ui/pc/collection/collection_window.gd"},
	{"id": "parley", "name": "Parley", "icon": "", "glyph": "chat", "color": Color("6c6ff2"),
		"window": "res://scripts/ui/pc/parley/parley_window.gd"},
	{"id": "equipment", "name": "Equipment", "icon": "", "glyph": "armor", "color": Color("4a5f86"),
		"window": "res://scripts/ui/pc/equipment/equipment_window.gd"},
	{"id": "quests", "name": "Quests", "icon": "", "glyph": "scroll", "color": Color("8a6a2a"),
		"window": "res://scripts/ui/pc/quests/quests_window.gd"},
	{"id": "glossary", "name": "Glossary", "icon": "", "glyph": "book", "color": Color("3a7a8f"),
		"window": "res://scripts/ui/pc/glossary/glossary_window.gd"},
	{"id": "test_lab", "name": "Test Lab", "icon": "", "glyph": "flask", "color": Color("2f8f6a"),
		"screen": "test_lab"},
]
