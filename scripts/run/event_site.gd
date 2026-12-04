extends Node2D
## One map event (GameData.EVENTS): its area on the ground, its task and progress.
## States: "idle" (waiting for you to arrive), "active" (task running, time limit ticking),
## then "done", "failed" or "expired" while it fades away. The EventDirector creates sites,
## updates them each frame and forwards enemy kills to them.

const NestScript = preload("res://scripts/run/nest.gd")

var world
var director
var type_id := ""
var def: Dictionary = {}
var color := Color.WHITE
var state := "idle"
var radius := 200.0
var goal := 1
var progress := 0.0      # in goal units (kills, champions, seconds, nests)
var time_left := 0.0
var idle_t := 0.0
var noticed := false
var t := 0.0
var fade := 1.0
var gone := false        # fully faded out: the director frees it
var members: Array = []  # champions / nests that belong to this event
var spawn_acc := 0.0
var wave_t := 1.5
var chest_pos := Vector2.ZERO
var player_inside := false


func setup(w, d, id: String, pos: Vector2) -> void:
	world = w
	director = d
	type_id = id
	def = GameData.EVENTS[id]
	color = def["color"]
	position = pos
	chest_pos = pos
	radius = float(def["radius"])
	time_left = float(def["time"])
	match id:
		"ritual":
			goal = int(def["kills"]) + int(world.time / 60.0 * float(def["kills_per_min"]))
		"champions", "nests":
			goal = int(def["count"])
		"beacon":
			goal = int(def["charge"])


func _ready() -> void:
	if type_id == "nests":
		_spawn_nests()


# --- Text for the HUD ----------------------------------------------------------------------

func title() -> String:
	return def["name"]


func task_text() -> String:
	return def["task"] % goal


func progress_ratio() -> float:
	return clampf(progress / maxf(1.0, float(goal)), 0.0, 1.0)


func progress_text() -> String:
	match type_id:
		"ritual":
			return Loc.t("%d / %d kills in the circle") % [int(progress), goal]
		"champions":
			return Loc.t("%d / %d champions slain") % [int(progress), goal]
		"beacon":
			return Loc.t("%d / %d seconds in the light%s") % [int(progress), goal, "" if player_inside else Loc.t("  -  get back in!")]
		"nests":
			return Loc.t("%d / %d nests destroyed") % [int(progress), goal]
	return ""


func is_live() -> bool:
	return state == "idle" or state == "active"


# --- Update -------------------------------------------------------------------------------

func update(delta: float) -> void:
	t += delta
	var d: float = world.player.position.distance_to(position)
	match state:
		"idle":
			idle_t += delta
			if d < radius + GameData.EVENT_START_PAD:
				_start()  # (shows the summary too, if you got here before seeing it)
			elif not noticed and d < GameData.EVENT_NOTICE_DIST + radius * 0.5:
				noticed = true
				world.hud.show_event_notice(self)
			elif idle_t > GameData.EVENT_IDLE_TIME and d > 900.0:
				finish("expired")
		"active":
			time_left -= delta
			player_inside = d < radius
			_tick_task(delta)
			if progress >= goal:
				_complete()
			elif time_left <= 0.0:
				finish("failed")
		_:
			fade -= delta / 1.2
			if fade <= 0.0:
				gone = true
	queue_redraw()


func _tick_task(delta: float) -> void:
	match type_id:
		"ritual":  # the ritual draws extra enemies toward the circle
			spawn_acc += float(def["spawn_rate"]) * delta
			while spawn_acc >= 1.0:
				spawn_acc -= 1.0
				_spawn_foe(position + Vector2.from_angle(randf() * TAU) * (radius + randf_range(200.0, 320.0)))
		"beacon":
			if player_inside:
				progress += delta
			wave_t -= delta
			if wave_t <= 0.0:
				wave_t = float(def["wave_every"])
				var n: int = int(def["wave_size"]) + int(world.time / 90.0)
				var off := randf() * TAU
				for i in n:
					_spawn_foe(position + Vector2.from_angle(off + TAU * i / n) * (float(def["radius"]) + 280.0))  # always outside the light


func _spawn_foe(pos: Vector2) -> void:
	if world.wave_count() >= world.MAX_ENEMIES + 40:
		return
	world.spawn_enemy(world._pick_type(), pos, false)


func _start() -> void:
	state = "active"
	if not noticed:
		noticed = true
		world.hud.show_event_notice(self)
	world.hud.show_banner(Loc.t("%s has begun!") % title(), "enemy_charge")
	world.spawn_effect("ring", position, color, radius, 0.5)
	if type_id == "champions":
		_spawn_champions()


func _spawn_champions() -> void:
	var types: Array = [world._pick_type(true)]
	while types.size() < goal:
		types.append(world._pick_type())
	for i in goal:
		var pos: Vector2 = position + Vector2.from_angle(TAU * i / goal + randf_range(-0.3, 0.3)) * (radius + 70.0)
		var e = world.spawn_enemy(types[i], pos, false)
		e.make_champion(float(def["hp_mult"]), float(def["damage_mult"]))
		e.event_site = self
		members.append(e)
		world.spawn_effect("ring", pos, color, 60.0, 0.4)


func _spawn_nests() -> void:
	for i in goal:
		var n = NestScript.new()
		n.setup_nest(world, self, float(def["nest_hp"]) * world._hp_mult(), float(def["spawn_every"]))
		n.position = position + Vector2.from_angle(TAU * i / goal + randf_range(-0.35, 0.35)) * radius * randf_range(0.45, 0.7)
		world.enemy_layer.add_child(n)
		world.enemies.append(n)
		members.append(n)


## Called by the director for every enemy killed (while this site is live).
func on_enemy_killed(e) -> void:
	if not is_live():
		return
	match type_id:
		"ritual":
			if state == "active" and not e.is_prop and e.position.distance_to(position) <= radius + e.radius:
				progress += 1.0
				world.spawn_effect("ring", e.position, color, 14.0, 0.25)
		"champions", "nests":
			if e.event_site == self:
				progress += 1.0
				chest_pos = e.position if type_id == "champions" else position
	if progress >= goal:
		_complete()


func _complete() -> void:
	if not is_live():
		return
	state = "done"
	progress = goal
	world.spawn_pickup("event_chest", chest_pos, 1)
	world.hud.show_banner(Loc.t("%s complete!  An Event Chest appeared.") % title(), "trait")
	for i in 3:
		world.spawn_effect("ring", chest_pos, GameData.EVENT_TRAIT_COLOR, 60.0 + i * 50.0, 0.4 + i * 0.2)
	director.on_site_finished(self)


## Ends the event without a reward: "failed" (time ran out) or "expired" (never visited, or
## the boss arrived). Its champions and nests vanish.
func finish(reason: String) -> void:
	if not is_live():
		return
	var was_active := state == "active"
	state = reason
	for m in members:
		if is_instance_valid(m) and not m.dead:
			m.dead = true
			m.visible = false
			world.spawn_effect("ring", m.position, color, m.radius * 2.0, 0.35)
	world.enemies_dirty = true
	if reason == "failed" or was_active:
		world.hud.show_banner(Loc.t("%s failed.") % title(), "")
	director.on_site_finished(self)


# --- Drawing ------------------------------------------------------------------------------

func _draw() -> void:
	var a := fade
	var active := state == "active"
	var col := color
	# Ground area and its rim of rotating dashes
	draw_circle(Vector2.ZERO, radius, Color(col, (0.11 if active else 0.06) * a))
	var dashes := 24
	var spin := t * (0.6 if active else 0.2)
	for i in dashes:
		var a0 := spin + TAU * i / dashes
		draw_arc(Vector2.ZERO, radius, a0, a0 + TAU / dashes * 0.55, 6, Color(col, (0.85 if active else 0.5) * a), 3.0)
	if active or state == "done":  # progress around the rim
		draw_arc(Vector2.ZERO, radius + 7.0, -PI / 2.0, -PI / 2.0 + TAU * progress_ratio(), 64, Color(col.lightened(0.35), a), 5.0)

	match type_id:
		"ritual":
			var r := radius * 0.45
			var pts: Array = []
			for i in 5:
				pts.append(Vector2.from_angle(-PI / 2.0 + TAU * i / 5.0 - spin * 0.5) * r)
			for i in 5:  # pentagram
				draw_line(pts[i], pts[(i + 2) % 5], Color(col, 0.7 * a), 2.5)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(col, 0.6 * a), 2.0)
			for p in pts:  # candles
				draw_rect(Rect2(p + Vector2(-3, -8), Vector2(6, 10)), Color(0.9, 0.85, 0.75, a))
				draw_circle(p + Vector2(0, -11), 3.0 + sin(t * 9.0 + p.x) * 0.8, Color(1.0, 0.75, 0.3, a))
		"champions":
			draw_rect(Rect2(-34, -12, 68, 26), Color(0.25, 0.22, 0.22, a))
			draw_rect(Rect2(-40, 10, 80, 10), Color(0.32, 0.28, 0.27, a))
			draw_rect(Rect2(-34, -12, 68, 26), Color(col, 0.6 * a), false, 2.0)
			for i in goal:  # one mark per champion, struck through once slain
				var sx := (i - (goal - 1) / 2.0) * 20.0
				var slain := i < int(progress)
				draw_circle(Vector2(sx, 0), 6.0, Color(col if not slain else Color(0.4, 0.4, 0.4), a))
				if slain:
					draw_line(Vector2(sx - 6, -6), Vector2(sx + 6, 6), Color(0, 0, 0, a), 2.0)
		"beacon":
			var k := progress_ratio()
			if active or state == "done":  # pillar of light that grows as it charges
				var h := 80.0 + 260.0 * k
				draw_rect(Rect2(-14, -h, 28, h), Color(col, (0.12 + 0.25 * k) * a))
				draw_rect(Rect2(-5, -h, 10, h), Color(col.lightened(0.5), (0.2 + 0.4 * k) * a))
			draw_rect(Rect2(-20, -6, 40, 18), Color(0.3, 0.32, 0.36, a))
			draw_rect(Rect2(-26, 10, 52, 8), Color(0.38, 0.4, 0.44, a))
			draw_circle(Vector2(0, -12), 9.0 + 9.0 * k + sin(t * 8.0) * 1.5, Color(col.lightened(0.3), (0.5 + 0.5 * k) * a))
			draw_circle(Vector2(0, -12), 4.0 + 4.0 * k, Color(1, 1, 1, 0.8 * a))

	# Floating marker while it waits for you (once it runs, the HUD tracker shows the timer)
	if state == "idle":
		var y := -radius * 0.25 - 46.0 + sin(t * 3.0) * 5.0
		draw_circle(Vector2(0, y), 15.0, Color(0, 0, 0, 0.5 * a))
		draw_circle(Vector2(0, y), 12.0, Color(col, a))
		draw_rect(Rect2(-2, y - 7, 4, 9), Color(0.1, 0.05, 0.1, a))
		draw_rect(Rect2(-2, y + 4, 4, 3), Color(0.1, 0.05, 0.1, a))
		_label(def["name"], Vector2(0, y - 24.0), 18, col, a)


func _label(text: String, pos: Vector2, fsize: int, col: Color, a: float) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var p := pos + Vector2(-w / 2.0, 0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 4, Color(0, 0, 0, 0.85 * a))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(col.lightened(0.25), a))
