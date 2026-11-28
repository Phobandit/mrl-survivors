extends SceneTree
## Checks every synthesized sound: length and peak level (peaks at 1.0 mean clipping).
## Run: godot --headless --path . --script res://tests/sfx_check.gd


func _initialize() -> void:
	await process_frame
	var sfx = root.get_node("Sfx")
	var names: Array = sfx.streams.keys()
	names.sort()
	var clipped := 0
	for n in names:
		var data: PackedByteArray = sfx.streams[n].data
		var peak := 0
		for i in range(0, data.size(), 2):
			peak = maxi(peak, absi(data.decode_s16(i)))
		var p := peak / 32767.0
		if p >= 0.999:
			clipped += 1
		print("%-12s %5.2fs  peak %.2f%s" % [n, data.size() / 2.0 / sfx.RATE, p, "  CLIPS" if p >= 0.999 else ""])
	print("SFX: %d sounds, %d clipping" % [names.size(), clipped])
	quit()
