extends Control
## The map (game modes with "minimap": Test Lab). Tab (or the controller's Back button) toggles a
## see-through overlay over the play area, Diablo 2 style, centered on the hero: camps drawn as
## their palisades and buildings in their size's color (ashen with a tick once cleared, a skull
## over Strongholds), unused shrines, the map event, chests and other loot worth fetching, the
## boss once it's out, and the hero as an arrow. Things beyond the map's edge show as pips on it.
## The run keeps going underneath; the HUD's menus close it.
##
## Fog: camps, the map event and the boss always show; shrines and loot only once you have been
## near them. Ground within REVEAL of the hero is marked explored as you move (in EXPLORE_CELL
## squares, tracked even while the map is closed), and the explored ground is drawn lighter.
##
## The same script also draws the corner minimap (corner = true): a small square in the top
## right, closer in (CORNER_SCALE), shown whenever the Tab map is closed (feedback 2026-12-01).
## It shares the overlay's explored ground (source) and clips whatever runs past its edge.

const UI = preload("res://scripts/ui/ui.gd")
const OUTLINE := Color("1d1326")
const SCALE := 0.038            # screen px per world px: the camps' whole placement area fits
const BG := Color(0.02, 0.03, 0.06, 0.42)
const EDGE := 26.0              # inset for pips of things beyond the map
const EXPLORE_CELL := 400.0     # explored ground is tracked in squares this big (px)
const REVEAL := 1000.0          # ...within this distance of the hero (about a screen)
const EXPLORED := Color(0.55, 0.62, 0.75, 0.10)  # tint over explored ground
const CORNER_SIZE := 200.0      # the corner minimap's side (px)
const CORNER_SCALE := 0.06      # ...and its scale: about 3,300 px of ground across
const CORNER_MARGIN := 14.0
const CORNER_TOP := 50.0         # the corner map's top: under the version and map name (hud.gd)

var world
var open := false
var t := 0.0
var explored := {}      # Vector2i (EXPLORE_CELL) -> true
var explore_t := 0.0
var corner := false     # the small always-on corner map instead of the Tab overlay
var source = null        # corner map: the overlay whose explored ground it shows
var map_scale := SCALE
var edge := EDGE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if corner:
		map_scale = CORNER_SCALE
		edge = 7.0
		clip_contents = true  # camps half off the square are cut at its edge
		set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		offset_left = -CORNER_MARGIN - CORNER_SIZE
		offset_right = -CORNER_MARGIN
		offset_top = CORNER_TOP
		offset_bottom = CORNER_TOP + CORNER_SIZE
		visible = true
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func toggle() -> void:
	set_open(not open)


func set_open(on: bool) -> void:
	open = on
	visible = on
	if on:
		queue_redraw()


func _input(event: InputEvent) -> void:
	if corner or not event.is_action_pressed("map") or event.is_echo():
		return
	if world == null or world.hud == null or world.hud.mode != "" or not world.running:
		return  # menus (level-up, pause, chests, results) come first
	get_viewport().set_input_as_handled()
	toggle()


func _process(delta: float) -> void:
	t += delta
	if corner:  # shown whenever the big map is closed
		visible = source == null or not source.open
		if visible:
			queue_redraw()
		return
	explore_t -= delta
	if explore_t <= 0.0 and world != null and world.player != null:
		explore_t = 0.2
		reveal(world.player.global_position)
	if open:
		if world.hud.mode != "":
			set_open(false)  # a menu opened over it
			return
		queue_redraw()


## Marks the ground within REVEAL of pos as explored.
func reveal(pos: Vector2) -> void:
	var r := ceili(REVEAL / EXPLORE_CELL)
	var c := Vector2i(floori(pos.x / EXPLORE_CELL), floori(pos.y / EXPLORE_CELL))
	for x in range(c.x - r, c.x + r + 1):
		for y in range(c.y - r, c.y + r + 1):
			var k := Vector2i(x, y)
			if not explored.has(k) and (Vector2(k) + Vector2(0.5, 0.5)).distance_to(pos / EXPLORE_CELL) * EXPLORE_CELL <= REVEAL + EXPLORE_CELL * 0.5:
				explored[k] = true


## Whether you have been near pos (shrines and loot only show on the map once you have).
func is_explored(pos: Vector2) -> bool:
	if source != null:
		return source.is_explored(pos)
	return explored.has(Vector2i(floori(pos.x / EXPLORE_CELL), floori(pos.y / EXPLORE_CELL)))


## World position -> screen position on the map (the hero at the center).
func to_map(p: Vector2) -> Vector2:
	return size / 2.0 + (p - world.player.global_position) * map_scale


func _inside(p: Vector2) -> bool:
	return Rect2(Vector2(edge, edge), size - Vector2(edge, edge) * 2.0).has_point(p)


## A point beyond the map's edge, pulled in onto it (for edge pips).
func _clamp_edge(p: Vector2) -> Vector2:
	var c := size / 2.0
	var half := size / 2.0 - Vector2(edge, edge)
	var d := p - c
	var k := minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
	return c + d * minf(1.0, k)


func _draw() -> void:
	if world == null or world.player == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BG if not corner else Color(0.02, 0.03, 0.06, 0.6))
	# Explored ground: a lighter tint, square by square
	var cell_px := EXPLORE_CELL * map_scale
	for k in (source.explored if source != null else explored):
		var p := to_map(Vector2(k) * EXPLORE_CELL)
		if p.x > -cell_px and p.y > -cell_px and p.x < size.x and p.y < size.y:
			draw_rect(Rect2(p, Vector2(cell_px, cell_px)), EXPLORED)
	var font := ThemeDB.fallback_font
	var pulse := 0.6 + 0.4 * sin(t * 4.0)
	# Camps: palisade runs and buildings, in the size's color
	if world.camps != null:
		for c in world.camps.camps:
			_draw_camp(c, font, pulse)
	# Unused shrines: small diamonds in their power-up's color
	for s in world.shrines:
		if s.used or not is_explored(s.global_position):
			continue
		var col: Color = GameData.POWERUPS[s.pid]["color"]
		var p := to_map(s.global_position)
		if _inside(p):
			_diamond(p, 5.0, col)
		else:
			_pip(_clamp_edge(p), col, 3.0)
	# The map event
	var event_sites: Array = world.events.live_sites() if world.events != null else []
	for site in event_sites:
		for gp in site.points():  # (Two Beacons has a marker for each)
			var p := to_map(gp)
			if _inside(p):
				draw_circle(p, maxf(6.0, site.radius * map_scale), Color(site.color, 0.25))
				draw_arc(p, maxf(6.0, site.radius * map_scale), 0.0, TAU, 24, site.color, 2.0)
				_text(font, "!", p + Vector2(0, 5), 14, site.color)
			else:
				_pip(_clamp_edge(p), site.color, 5.0)
	# Planned events that haven't woken yet: a faint ring and "?", with the vague window on the big map
	var dormant: Array = world.events.dormant_sites() if world.events != null else []
	for site in dormant:
		if not is_explored(site.global_position):  # (feedback 72 trial: only sites on explored ground; drop this line to show all)
			continue
		var p := to_map(site.global_position)
		var rr := maxf(6.0, site.radius * map_scale)
		if _inside(p):
			draw_arc(p, rr, 0.0, TAU, 24, Color(site.color, 0.55), 1.5)
			_text(font, "?", p + Vector2(0, 5), 14, Color(site.color, 0.8))
			if not corner:
				var wt: String = site.window_text()
				var tw := font.get_string_size(wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				var wc := Color(site.color.lightened(0.3), 0.9)
				_text(font, wt, p + Vector2(6, rr + 14.0), 12, wc)
				site.draw_hourglass(self, p + Vector2(6.0 - tw / 2.0 - 6.0, rr + 9.0), 10.0, wc)
		else:
			_pip(_clamp_edge(p), Color(site.color, 0.6), 3.5)
	# Loot worth walking to (not gems or crystals)
	for pk in world.pickups:
		if pk.kind == "xp" or pk.kind == "crystal" or pk.kind == "heal":
			continue
		var col: Color = pk.indicator_color()
		if col.a <= 0.0 or not is_explored(pk.global_position):
			continue
		var p := to_map(pk.global_position)
		if _inside(p):
			draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), OUTLINE)
			draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5, 5)), col)
		else:
			_pip(_clamp_edge(p), col, 3.0)
	# Hoarder Goblins: always shown (they are worth hunting), a gold coin-bag marker
	for g in world.enemies:
		if g.is_goblin and not g.dead:
			var p := to_map(g.global_position)
			var gp := p if _inside(p) else _clamp_edge(p)
			draw_circle(gp, 5.5 + pulse, OUTLINE)
			draw_circle(gp, 4.0 + pulse * 0.6, GameData.GOBLIN_COLOR)
			_text(font, "$", gp + Vector2(0, 4), 10, OUTLINE)
	# The Vault Guardian: always shown, a gold chest marker
		var ve = world.vault_elite
		if ve != null and is_instance_valid(ve) and not ve.dead:
			var vp := to_map(ve.global_position)
			var vq := vp if _inside(vp) else _clamp_edge(vp)
			draw_rect(Rect2(vq - Vector2(6.5, 5.5), Vector2(13, 11)), OUTLINE)
			draw_rect(Rect2(vq - Vector2(5, 4), Vector2(10, 8)), GameData.VAULT_COLOR.lightened(0.1 * pulse))
			draw_rect(Rect2(vq + Vector2(-5, 0), Vector2(10, 1.5)), OUTLINE)
		# The boss
	if world.boss != null and is_instance_valid(world.boss) and not world.boss.dead:
		var p := to_map(world.boss.global_position)
		var bp := p if _inside(p) else _clamp_edge(p)
		draw_circle(bp, 7.0 + 2.0 * pulse, Color("ff3b3b"))
		draw_arc(bp, 9.0 + 2.0 * pulse, 0.0, TAU, 20, OUTLINE, 2.0)
	# The hero: an arrow the way they face
	var c0 := size / 2.0
	var f: Vector2 = world.player.facing if world.player.facing != Vector2.ZERO else Vector2.UP
	var side := f.orthogonal()
	var arrow := PackedVector2Array([c0 + f * 9.0, c0 - f * 6.0 + side * 6.0, c0 - f * 3.0, c0 - f * 6.0 - side * 6.0])
	draw_colored_polygon(arrow, Color.WHITE)
	arrow.append(arrow[0])
	draw_polyline(arrow, OUTLINE, 1.5)
	if corner:  # a frame, and how to open the big map
		var frame := StyleBoxFlat.new()
		frame.draw_center = false
		frame.border_color = Color(0.55, 0.62, 0.8, 0.7)
		frame.set_border_width_all(2)
		frame.set_corner_radius_all(6)
		if UI.c():
			frame.border_color = UI.C_MAGENTA
			frame.set_corner_radius_all(0)
		draw_style_box(frame, Rect2(Vector2.ZERO, size))
		if UI.c():
			draw_rect(Rect2(-3.0, 0.0, 3.0, size.y), UI.C_CYAN)
		draw_string_outline(font, Vector2(7, size.y - 7), "TAB", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(7, size.y - 7), "TAB", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.6))
		return
	# What the colors mean, and how to close it
	_legend(font)


func _draw_camp(c, font: Font, pulse: float) -> void:
	var cleared: bool = c.is_cleared()
	var col: Color = Color(0.55, 0.55, 0.58) if cleared else c.color
	var center := to_map(c.global_position)
	var r: float = c.radius() * map_scale
	if not Rect2(Vector2(-r, -r), size + Vector2(r, r) * 2.0).has_point(center):
		_pip(_clamp_edge(center), col, 5.0 if c.size_id == "large" else 3.5)
		return
	var outer: Rect2 = c.layout["outer"]
	draw_rect(Rect2(center + outer.position * map_scale, outer.size * map_scale), Color(col, 0.12))
	for wl in c.layout["walls"]:
		var wr: Rect2 = wl["rect"]
		draw_rect(Rect2(center + wr.position * map_scale, (wr.size * map_scale).max(Vector2(2, 2))), col)
	for g in c.layout.get("inner_gates", []):
		if int(g["level"]) > c.open_level and not cleared:
			var gr: Rect2 = g["rect"]
			draw_rect(Rect2(center + gr.position * map_scale, (gr.size * map_scale).max(Vector2(2, 2))), Color("ffd36b"))
	for b in c.layout["buildings"]:
		var br: Rect2 = b["rect"]
		draw_rect(Rect2(center + br.position * map_scale, (br.size * map_scale).max(Vector2(1.5, 1.5))), Color(col, 0.55))
	if cleared:  # a tick
		draw_polyline(PackedVector2Array([center + Vector2(-5, 0), center + Vector2(-1, 4), center + Vector2(6, -5)]), Color(0.7, 0.9, 0.7), 2.0)
	elif c.size_id == "large":  # the Warchief's skull, pulsing while it lives
		var s := center + Vector2(0, -r * 0.55 - 10.0)
		draw_circle(s, 7.0 + pulse, col)
		draw_rect(Rect2(s + Vector2(-4, 4), Vector2(8, 5)), col)
		draw_circle(s + Vector2(-2.6, -1), 2.0, OUTLINE)
		draw_circle(s + Vector2(2.6, -1), 2.0, OUTLINE)
	if c.state == "alert" or c.state == "returning":  # the guards are out after you
		draw_arc(center, r * 0.75 + 3.0 * pulse, 0.0, TAU, 28, Color("ff5a4a", 0.8), 2.0)


func _diamond(p: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.8, 0), p + Vector2(0, s), p + Vector2(-s * 0.8, 0)])
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, OUTLINE, 1.2)


func _pip(p: Vector2, col: Color, r: float) -> void:
	draw_circle(p, r + 1.5, OUTLINE)
	draw_circle(p, r, col)


func _text(font: Font, s: String, p: Vector2, fs: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, p - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85))
	draw_string(font, p - Vector2(w / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _legend(font: Font) -> void:
	var items: Array = []
	for sid in GameData.CAMP_ORDER:
		items.append([GameData.CAMPS[sid]["name"], GameData.CAMPS[sid]["color"], "camp"])
	items.append([Loc.t("Cleared"), Color(0.55, 0.55, 0.58), "camp"])
	items.append([Loc.t("Shrine"), Color("c79bff"), "shrine"])
	items.append([Loc.t("Chest"), Color("ffd36b"), "loot"])
	items.append([Loc.t("Explored"), Color(0.75, 0.8, 0.9), "fog"])
	# A compact box where the corner minimap sits while the map is closed: title, then two columns
	var rows := ceili(items.size() / 2.0)
	var box := Rect2(size.x - CORNER_MARGIN - CORNER_SIZE, CORNER_TOP, CORNER_SIZE, 36.0 + rows * 22.0 + 6.0)
	var frame := StyleBoxFlat.new()  # dark, so map marks under it don't muddle the text
	frame.bg_color = Color(0.02, 0.02, 0.05, 0.85)
	frame.border_color = Color(0.55, 0.62, 0.8, 0.7)
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(6)
	if UI.c():
		frame.border_color = UI.C_MAGENTA
		frame.set_corner_radius_all(0)
	draw_style_box(frame, box)
	if UI.c():
		draw_rect(Rect2(box.position.x - 3.0, box.position.y, 3.0, box.size.y), UI.C_CYAN)
	_text(font, Loc.t("MAP   -   Tab to close"), Vector2(box.get_center().x, box.position.y + 22.0), 14, Color(1, 1, 1, 0.75))
	for i in items.size():
		var it: Array = items[i]
		var x := box.position.x + 10.0 + (i % 2) * (CORNER_SIZE / 2.0 - 4.0)
		var y := box.position.y + 48.0 + floorf(i / 2.0) * 22.0
		var col: Color = it[1]
		match it[2]:
			"camp":
				draw_rect(Rect2(Vector2(x, y - 8), Vector2(12, 8)), Color(col, 0.25))
				draw_rect(Rect2(Vector2(x, y - 8), Vector2(12, 8)), col, false, 2.0)
			"shrine":
				_diamond(Vector2(x + 6, y - 4), 5.0, col)
			"loot":
				draw_rect(Rect2(Vector2(x + 3, y - 7), Vector2(6, 6)), col)
			"fog":
				draw_rect(Rect2(Vector2(x, y - 9), Vector2(12, 10)), Color(EXPLORED, 0.35))
		var label: String = it[0]
		draw_string_outline(font, Vector2(x + 18, y + 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(x + 18, y + 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.85))
