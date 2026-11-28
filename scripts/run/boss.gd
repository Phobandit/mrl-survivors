extends "res://scripts/run/enemy.gd"
## A stage boss, configured by a GameData.BOSSES entry. It moves itself (custom_move) and
## cycles through its telegraphed attacks, never the same one twice in a row. Below its
## enrage threshold it moves faster, attacks more often and its attacks hit harder.
##
## Attacks: burst (bullet ring), dash (telegraphed charge), summon (minions),
## spiral (rotating bullet arms), meteors (marked impact zones), lava_dash (charge that
## leaves burning lava), shard_fan (aimed volleys of ice shards), icicles (lines of falling
## icicles crossing where you stand), frost_dash (charge that leaves chilling ice).
## Looks: "gloom" (The Gloomwarden), "tyrant" (The Ember Tyrant), "rime" (The Rime Sovereign).
## Bosses with "shot_chill" Chill you with every shot.

const Bullet = preload("res://scripts/run/enemy_bullet.gd")
const DASH_SPEED := 720.0
const DASH_TIME := 0.55
const LEASH := 1100.0  # if the player gets this far away, the boss blinks closer

var def: Dictionary = {}
var state := "chase"  # "chase", "windup", "dash", "cast", "spiral"
var state_t := 0.0
var attack_cd := 2.5
var dash_dir := Vector2.RIGHT
var lava_trail := false  # the current dash leaves lava behind (lava_dash)
var frost_trail := false  # the current dash leaves chilling ice behind (frost_dash)
var trail_t := 0.0
var fan_left := 0  # shard_fan volleys still to fire
var fan_t := 0.0
var spiral_angle := 0.0
var spiral_t := 0.0
var enraged := false
var last_attack := ""
var attack_log := {}  # attack name -> times used (handy for tests/tuning)
var anim_t := 0.0


func setup_boss(w, boss_def: Dictionary) -> void:
	world = w
	def = boss_def
	type_id = "boss"
	shape = "boss"
	is_boss = true
	custom_move = true
	knock_mult = 0.0
	max_hp = def["hp"]
	hp = max_hp
	speed = def["speed"]
	damage = def["damage"]
	radius = def["radius"]
	color = def["color"]
	xp = 0


func _accent() -> Color:
	match def["look"]:
		"tyrant":
			return Color("ff7a2e")
		"rime":
			return GameData.CHILL_COLOR
	return Color("b06cff")


func _physics_process(delta: float) -> void:
	if dead:
		return
	anim_t += delta
	var to_p: Vector2 = world.player.position - position
	if not enraged and hp < max_hp * float(def["enrage_at"]):
		enraged = true
		world.on_boss_enraged()

	match state:
		"chase":
			position += to_p.normalized() * speed * move_mult() * (1.35 if enraged else 1.0) * delta
			attack_cd -= delta
			if attack_cd <= 0.0:
				_start_attack(to_p)
		"windup":
			state_t -= delta
			if state_t <= 0.0:
				state = "dash"
				state_t = DASH_TIME
		"dash":
			position += dash_dir * DASH_SPEED * delta
			state_t -= delta
			if lava_trail or frost_trail:
				trail_t -= delta
				if trail_t <= 0.0:
					trail_t = 0.07
					if lava_trail:
						world.spawn_hazard(position, 34.0, 0.0, 0.0, float(def["lava_dps"]), 3.0 if enraged else 2.5)
					else:
						world.spawn_hazard(position, 40.0, 0.0, 0.0, 0.0, 4.5 if enraged else 3.5, GameData.CHILL_COLOR, float(def["frost_chill"]))
			if state_t <= 0.0:
				_back_to_chase()
		"fan":
			# Slowly creeps forward between volleys
			position += to_p.normalized() * speed * 0.3 * delta
			state_t -= delta
			fan_t -= delta
			if fan_t <= 0.0 and fan_left > 0:
				fan_left -= 1
				fan_t = 0.24 if enraged else 0.3
				_shard_fan(to_p)
			if state_t <= 0.0:
				_back_to_chase()
		"spiral":
			state_t -= delta
			spiral_t -= delta
			if spiral_t <= 0.0:
				spiral_t = 0.06
				_spiral_volley()
			if state_t <= 0.0:
				_back_to_chase()
		"cast":
			state_t -= delta
			if state_t <= 0.0:
				_back_to_chase()

	if to_p.length() > LEASH:
		position = world.player.position - to_p.normalized() * 600.0
		world.spawn_effect("ring", position, _accent(), radius * 2.0, 0.4)
	queue_redraw()


func _start_attack(to_p: Vector2) -> void:
	var options: Array = def["attacks"].duplicate()
	options.erase(last_attack)  # never the same attack twice in a row
	var attack: String = options.pick_random()
	last_attack = attack
	attack_log[attack] = int(attack_log.get(attack, 0)) + 1
	lava_trail = false
	frost_trail = false
	match attack:
		"burst":
			Sfx.play("boss_burst")
			_burst()
			state = "cast"
			state_t = 0.6
		"dash", "lava_dash", "frost_dash":
			dash_dir = to_p.normalized()
			lava_trail = attack == "lava_dash"
			frost_trail = attack == "frost_dash"
			Sfx.play("boss_charge")
			state = "windup"
			state_t = 0.6 if enraged else 0.85
		"summon":
			Sfx.play("warning")
			_summon()
			state = "cast"
			state_t = 0.8
		"spiral":
			Sfx.play("boss_burst")
			spiral_angle = randf() * TAU
			state = "spiral"
			state_t = 1.8 if enraged else 1.5
		"meteors":
			Sfx.play("warning")
			_meteors()
			state = "cast"
			state_t = 0.9
		"shard_fan":
			Sfx.play("enemy_windup")
			fan_left = 4 if enraged else 3
			fan_t = 0.35  # short wind-up before the first volley
			state = "fan"
			state_t = 0.35 + fan_left * (0.24 if enraged else 0.3) + 0.2
		"icicles":
			Sfx.play("warning")
			_icicles()
			state = "cast"
			state_t = 0.9


func _back_to_chase() -> void:
	state = "chase"
	lava_trail = false
	frost_trail = false
	var intervals: Array = def["attack_interval"]
	attack_cd = intervals[1] if enraged else intervals[0]


func _shoot(dir: Vector2, spd: float, col: Color) -> void:
	var b = Bullet.new()
	b.setup(world, position + dir * radius, dir * spd, float(def["bullet_damage"]), def.get("bullet_color", col))
	if def.has("shot_chill"):
		b.chill = Vector2(float(def["shot_chill"][0]), float(def["shot_chill"][1]))
	world.add_projectile(b)


func _burst() -> void:
	var rings := 2 if enraged else 1
	var n := 22 if enraged else 16
	var offset := randf() * TAU
	for ring in rings:
		for i in n:
			_shoot(Vector2.from_angle(offset + TAU * (i + ring * 0.5) / n), 210.0 - ring * 70.0, Color("c77dff"))
	world.spawn_effect("ring", position, def.get("bullet_color", Color("c77dff")), radius * 2.4, 0.4)


## One step of the spiral: 2 arms (3 enraged) of fireballs, rotating each step.
func _spiral_volley() -> void:
	var arms := 3 if enraged else 2
	for i in arms:
		_shoot(Vector2.from_angle(spiral_angle + TAU * i / arms), 190.0, Color("ff8a3d"))
	spiral_angle += 0.33


## One shard_fan volley: a fan of fast ice shards aimed at you (wider when enraged).
## Volleys alternate their offset so the gaps between shards shift each time.
func _shard_fan(to_p: Vector2) -> void:
	var n := 9 if enraged else 7
	var spread := 1.1 if enraged else 0.9
	var aim := to_p.angle() + (spread / (n - 1) * 0.5 if fan_left % 2 == 1 else 0.0)
	for i in n:
		_shoot(Vector2.from_angle(aim - spread * 0.5 + spread * i / (n - 1)), 300.0, GameData.CHILL_COLOR)
	Sfx.play("enemy_throw")


## Icicles: 3 lines (4 enraged) of marked icicle strikes crossing where you stand, at a
## random angle. Each line falls from the center outward, so stepping off the lines is safe.
func _icicles() -> void:
	var lines := 4 if enraged else 3
	var p: Vector2 = world.player.position
	var base := randf() * PI
	var step := 72.0
	world.spawn_hazard(p, 40.0, 1.0, float(def["icicle_damage"]), 0.0, 0.0, GameData.CHILL_COLOR, 0.4)
	for l in lines:
		var d := Vector2.from_angle(base + PI * l / lines)
		for k in range(1, 6):
			for sgn in [-1.0, 1.0]:
				world.spawn_hazard(p + d * step * k * sgn, 40.0, 1.0 + k * 0.09, float(def["icicle_damage"]), 0.0, 0.0, GameData.CHILL_COLOR, 0.4)


## Meteors: marked circles around the player that strike after a short warning.
func _meteors() -> void:
	var n := 8 if enraged else 5
	var p: Vector2 = world.player.position
	for i in n:
		var offset := Vector2.ZERO if i == 0 else Vector2.from_angle(randf() * TAU) * randf_range(60.0, 220.0)
		world.spawn_hazard(p + offset, 62.0, 1.1 + i * 0.12, float(def["meteor_damage"]))


func _summon() -> void:
	var n := 10 if enraged else 6
	for i in n:
		var pos := position + Vector2.from_angle(TAU * i / n) * (radius + 50.0)
		world.spawn_enemy(world._pick_type(), pos, false)
		world.spawn_effect("ring", pos, _accent(), 24.0, 0.35)


func _draw() -> void:
	var r := radius
	var pulse := 0.5 + 0.5 * sin(anim_t * 4.0)
	# Charge telegraph: a widening danger lane in the charge direction.
	if state == "windup":
		var lane := dash_dir * DASH_SPEED * DASH_TIME
		var lane_col := Color(1.0, 0.45, 0.1) if lava_trail else Color(0.55, 0.85, 1.0) if frost_trail else Color(1.0, 0.2, 0.2)
		draw_line(Vector2.ZERO, lane, Color(lane_col, 0.12 + 0.18 * pulse), r * 2.0)
		draw_line(Vector2.ZERO, lane, Color(lane_col.lightened(0.3), 0.6), 2.0)
	draw_set_transform(Vector2(0, r * 0.85), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Shard fan wind-up: a tightening icy ring before the first volley
	if state == "fan" and fan_left > 0 and fan_t > 0.0:
		draw_arc(Vector2.ZERO, r + 8.0 + 30.0 * fan_t, 0.0, TAU, 40, Color(GameData.CHILL_COLOR, 0.8), 3.0)
	match def.get("look", "gloom"):
		"tyrant":
			_draw_tyrant(r, pulse)
		"rime":
			_draw_rime(r, pulse)
		_:
			_draw_gloom(r, pulse)


func _draw_gloom(r: float, pulse: float) -> void:
	var body := status_tint(Color.WHITE if flash > 0.0 else color)
	var eye := Color("ff3b3b") if enraged else Color("d9a6ff")
	draw_circle(Vector2.ZERO, r * (1.25 + 0.08 * pulse), Color(eye, 0.10))
	# Tattered cloak
	var cloak := PackedVector2Array()
	for i in 12:
		var a := PI * 0.05 + PI * 0.9 * i / 11.0
		var rr := r * (1.15 if i % 2 == 0 else 0.95)
		cloak.append(Vector2.from_angle(a) * rr)
	cloak.append(Vector2(-r, 0))
	cloak.append(Vector2(r, 0))
	draw_colored_polygon(cloak, body.darkened(0.35))
	draw_circle(Vector2.ZERO, r, body)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, body.darkened(0.55), 3.0)
	# Crown
	var gold := Color("ffd36b")
	for i in 5:
		var x := (i - 2) * r * 0.32
		var h := r * (0.55 if i == 2 else 0.4)
		draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.14, -r * 0.78), Vector2(x, -r * 0.78 - h), Vector2(x + r * 0.14, -r * 0.78)]), gold)
	draw_rect(Rect2(-r * 0.78, -r * 0.86, r * 1.56, r * 0.14), gold)
	for sx in [-1.0, 1.0]:
		var ep := Vector2(sx * r * 0.32, -r * 0.12)
		draw_circle(ep, r * 0.2, Color(eye, 0.3))
		draw_circle(ep, r * 0.11, eye)


## The Ember Tyrant: a hulking rock body split by molten cracks, with curved horns and a
## burning core that flares when it is enraged.
func _draw_tyrant(r: float, pulse: float) -> void:
	var rock := status_tint(Color.WHITE if flash > 0.0 else color)
	var heat := Color("ffcf5a") if enraged else Color("ff7a2e")
	draw_circle(Vector2.ZERO, r * (1.3 + 0.1 * pulse), Color(1.0, 0.4, 0.1, 0.10 + (0.08 if enraged else 0.0)))
	# Horns
	for sx in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(sx * r * 0.45, -r * 0.6), Vector2(sx * r * 1.15, -r * 1.25), Vector2(sx * r * 0.95, -r * 0.55)]), Color("2a1a14"))
		draw_colored_polygon(PackedVector2Array([Vector2(sx * r * 1.15, -r * 1.25), Vector2(sx * r * 1.02, -r * 1.0), Vector2(sx * r * 1.07, -r * 0.9)]), heat)
	# Rock body with jagged shoulders
	var body := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		body.append(Vector2.from_angle(a) * r * (1.06 if i % 2 == 0 else 0.94))
	draw_colored_polygon(body, rock)
	draw_polyline(body + PackedVector2Array([body[0]]), rock.darkened(0.5), 3.0)
	# Molten cracks
	if flash <= 0.0:
		var w := 3.0 + 1.5 * pulse
		draw_polyline(PackedVector2Array([Vector2(-r * 0.8, r * 0.1), Vector2(-r * 0.45, r * 0.35), Vector2(-r * 0.15, r * 0.2), Vector2(0, r * 0.6)]), heat, w)
		draw_polyline(PackedVector2Array([Vector2(r * 0.85, -r * 0.05), Vector2(r * 0.5, r * 0.25), Vector2(r * 0.35, r * 0.65)]), heat, w)
		draw_polyline(PackedVector2Array([Vector2(-r * 0.3, -r * 0.75), Vector2(-r * 0.1, -r * 0.5)]), heat, w * 0.8)
	# Core and eyes
	draw_circle(Vector2(0, r * 0.15), r * (0.18 + 0.04 * pulse), Color(heat, 0.8))
	for sx in [-1.0, 1.0]:
		var ep := Vector2(sx * r * 0.3, -r * 0.2)
		draw_circle(ep, r * 0.17, Color(heat, 0.35))
		draw_circle(ep, r * 0.09, Color("fff1a8"))


## The Rime Sovereign: a faceted ice monarch with a snowy mantle, a crown of icicles and
## shards of ice orbiting it (more of them, spinning faster, once it is enraged).
func _draw_rime(r: float, pulse: float) -> void:
	var ice := status_tint(Color.WHITE if flash > 0.0 else color)
	var glow_c: Color = GameData.CHILL_COLOR
	draw_circle(Vector2.ZERO, r * (1.35 + 0.1 * pulse), Color(glow_c, 0.10 + (0.08 if enraged else 0.0)))
	# Orbiting shards (behind the body on the far side would need sorting; keep them outside)
	var shards := 5 if enraged else 3
	for i in shards:
		var a := anim_t * (1.6 if enraged else 1.0) + TAU * i / shards
		var c := Vector2.from_angle(a) * r * 1.45
		var d := Vector2.from_angle(a + PI * 0.5)
		var s := d.orthogonal()
		draw_colored_polygon(PackedVector2Array([c + d * 12.0, c + s * 5.0, c - d * 9.0, c - s * 5.0]), Color(glow_c.lightened(0.3), 0.9))
	# Crown of icicles
	for i in 7:
		var x := (i - 3) * r * 0.24
		var h := r * (0.95 if i == 3 else 0.7 if absi(i - 3) == 1 else 0.5)
		draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.11, -r * 0.7), Vector2(x, -r * 0.7 - h), Vector2(x + r * 0.11, -r * 0.7)]), Color("e8fbff") if i % 2 == 1 else glow_c)
	# Faceted crystal body
	var body := PackedVector2Array()
	for i in 10:
		body.append(Vector2.from_angle(TAU * i / 10.0 - PI * 0.5) * r * (1.04 if i % 2 == 0 else 0.96))
	draw_colored_polygon(body, ice)
	if flash <= 0.0:
		for i in 10:  # facet lines from the core to each corner, lighter on the upper left
			var lit := 0.55 if i in [7, 8, 9] else 0.18
			draw_line(Vector2(0, -r * 0.1), body[i], Color(1, 1, 1, lit), 1.5)
		draw_colored_polygon(PackedVector2Array([body[7], body[8], body[9], Vector2(0, -r * 0.1)]), Color(1, 1, 1, 0.18))
	draw_polyline(body + PackedVector2Array([body[0]]), ice.darkened(0.45), 3.0)
	# Snow collar across the chest: a straight top edge and an icicle-jagged lower edge
	var collar := PackedVector2Array([Vector2(-r * 0.98, r * 0.12), Vector2(r * 0.98, r * 0.12)])
	for i in 9:
		var x := r * 0.9 - r * 1.8 * i / 8.0
		collar.append(Vector2(x, r * (0.42 if i % 2 == 0 else 0.62)))
	draw_colored_polygon(collar, Color("eef7fb") if flash <= 0.0 else Color.WHITE)
	draw_line(Vector2(-r * 0.98, r * 0.12), Vector2(r * 0.98, r * 0.12), Color(0.6, 0.8, 0.92), 2.0)
	# Eyes: dark sockets with a cold blue core, flaring white when enraged
	var eye := Color.WHITE if enraged else glow_c.lightened(0.25)
	for sx in [-1.0, 1.0]:
		var ep := Vector2(sx * r * 0.3, -r * 0.22)
		draw_colored_polygon(PackedVector2Array([ep + Vector2(-r * 0.2, r * 0.02), ep + Vector2(0, -r * 0.11), ep + Vector2(r * 0.2, r * 0.02), ep + Vector2(0, r * 0.1)]), Color("10283d"))
		draw_circle(ep, r * (0.1 + 0.03 * pulse), Color(eye, 0.35))
		draw_colored_polygon(PackedVector2Array([ep + Vector2(-r * 0.11, 0), ep + Vector2(0, -r * 0.05), ep + Vector2(r * 0.11, 0), ep + Vector2(0, r * 0.05)]), eye)
