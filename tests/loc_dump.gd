extends Node
## Localization helper: prints every translatable string held in GameData (one per line,
## prefixed "LOCDATA\t"), for tools/loc_extract.ps1 to merge with the strings found in the code.
## Run: godot --headless --path . res://tests/loc_dump.tscn


func _ready() -> void:
	var seen := {}
	for s in Loc.data_strings():
		if s != "" and not seen.has(s):
			seen[s] = true
			print("LOCDATA\t" + s.c_escape())
	get_tree().quit()
