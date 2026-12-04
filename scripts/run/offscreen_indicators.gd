extends Control
## Arrows on the screen edge pointing at shrines (only in modes without the minimap), chests,
## tokens and the map event when out of view.
## Each arrow is colored like its item and shows a small dot of that color plus the distance.

const MARGIN := 34.0      # left / right inset
const TOP_MARGIN := 112.0  # keeps arrows below the timer and the top-right labels (version, map, kills, crystals)
const BOTTOM_MARGIN := 48.0  # ...and above the XP bar and level along the bottom

var world


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if world == null or world.player == null:
		return
	var to_screen := get_viewport().get_canvas_transform()
	var view := Rect2(Vector2.ZERO, size)
	# Arrows sit on an inset rectangle; its center is shifted down to clear the top HUD.
	var inner := Rect2(Vector2(MARGIN, TOP_MARGIN), size - Vector2(MARGIN * 2.0, TOP_MARGIN + BOTTOM_MARGIN))
	var center := inner.get_center()
	var half := inner.size / 2.0
	var font := ThemeDB.fallback_font
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 150.0)
	# The map event: a bigger marker with "!" and its name, so it reads apart from items.
	var sites: Array = world.events.live_sites() if world.events != null else []
	for site in sites:
		var sp: Vector2 = to_screen * site.global_position
		if not view.grow(-8.0).has_point(sp):
			var col: Color = site.color
			var dir := (sp - center).normalized()
			var tx := half.x / absf(dir.x) if absf(dir.x) > 0.0001 else INF
			var ty := half.y / absf(dir.y) if absf(dir.y) > 0.0001 else INF
			var pos := _clear_of_minimap(center + dir * minf(tx, ty), 26.0)
			var side := dir.orthogonal()
			var tip := pos + dir * 28.0
			var big := 1.0 + 0.12 * sin(Time.get_ticks_msec() / 180.0)
			draw_circle(pos, 21.0 * big, Color(0, 0, 0, 0.6))
			draw_arc(pos, 21.0 * big, 0.0, TAU, 32, col, 2.5)
			draw_circle(pos, 14.0, col)
			draw_rect(Rect2(pos + Vector2(-2.5, -9), Vector2(5, 11)), Color(0.08, 0.04, 0.1))
			draw_rect(Rect2(pos + Vector2(-2.5, 4), Vector2(5, 4)), Color(0.08, 0.04, 0.1))
			draw_colored_polygon(PackedVector2Array([tip, pos + dir * 14.0 + side * 12.0, pos + dir * 14.0 - side * 12.0]), col)
			var label := "%s  %dm" % [site.title(), roundi(site.global_position.distance_to(world.player.global_position) / 32.0)]
			var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var lp := pos - dir * 40.0 + Vector2(-lw / 2.0, 5.0)
			lp.x = clampf(lp.x, 6.0, size.x - lw - 6.0)
			draw_string_outline(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.85))
			draw_string(font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col.lightened(0.3))
	var ppos: Vector2 = world.player.global_position
	# (Camps get no edge arrows: the Test Lab's Tab map shows them, see minimap.gd.)
	# The nearest unused shrines: a diamond marker, so they read apart from the round item markers.
	# Only where there is no map: with the minimap (Test Lab) shrines are found on it instead.
	var unused: Array = world.shrines.filter(func(s): return not s.used) if not bool(world.mode.get("minimap", false)) else []
	unused.sort_custom(func(a, b): return a.global_position.distance_squared_to(ppos) < b.global_position.distance_squared_to(ppos))
	for s in unused.slice(0, GameData.SHRINE_ARROWS):
		_item_arrow(s, to_screen, view, center, half, font, pulse, true)
	# The Vault Elite: worth chasing, so it is always pointed at while it lives (feedback 58h)
	if world.vault_elite != null and is_instance_valid(world.vault_elite):
		_item_arrow(world.vault_elite, to_screen, view, center, half, font, pulse, false)
	for p in world.pickups:
		if p.kind == "xp" or p.kind == "crystal":
			continue  # never pointed at (and there can be thousands of gems)
		_item_arrow(p, to_screen, view, center, half, font, pulse, false)


## An edge marker that would land on the corner minimap (Test Lab) slides down below it.
func _clear_of_minimap(pos: Vector2, r: float) -> Vector2:
	var mc = world.hud.minimap_corner if world.hud != null else null
	if mc == null or not mc.visible:
		return pos
	var box: Rect2 = mc.get_global_rect().grow(r + 4.0)
	if box.has_point(pos):
		pos.y = box.end.y + 2.0
	return pos


func _item_arrow(p, to_screen: Transform2D, view: Rect2, center: Vector2, half: Vector2, font: Font, pulse: float, diamond: bool) -> void:
	var col: Color = p.indicator_color()
	if col.a <= 0.0:
		return
	var sp: Vector2 = to_screen * p.global_position
	if view.grow(-8.0).has_point(sp):
		return  # visible on screen already
	var dir := (sp - center).normalized()
	# Where the ray from the screen center leaves the inset rectangle.
	var tx := half.x / absf(dir.x) if absf(dir.x) > 0.0001 else INF
	var ty := half.y / absf(dir.y) if absf(dir.y) > 0.0001 else INF
	var pos := _clear_of_minimap(center + dir * minf(tx, ty), 20.0)
	var side := dir.orthogonal()
	var tip := pos + dir * 20.0
	draw_circle(pos, 15.0, Color(0, 0, 0, 0.55))
	if diamond:
		draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -11), pos + Vector2(9, 0), pos + Vector2(0, 11), pos + Vector2(-9, 0)]), Color(col, pulse))
	else:
		draw_circle(pos, 9.0, Color(col, pulse))
	draw_colored_polygon(PackedVector2Array([tip, pos + dir * 8.0 + side * 10.0, pos + dir * 8.0 - side * 10.0]), col)
	var meters := "%dm" % roundi(p.global_position.distance_to(world.player.global_position) / 32.0)
	var tw := font.get_string_size(meters, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var label_pos := pos - dir * 28.0 + Vector2(-tw / 2.0, 4.0)
	draw_string_outline(font, label_pos, meters, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.8))
	draw_string(font, label_pos, meters, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col.lightened(0.3))
