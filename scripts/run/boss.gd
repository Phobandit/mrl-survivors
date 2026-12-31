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
var art_sprite: Sprite2D  # the hand-made sprite, when the boss has one (see _draw_sprite)


func setup_boss(w, boss_def: Dictionary) -> void:
	world = w
	def = boss_def
	type_id = "boss"
	shape = "boss"
	is_boss = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # (for hand-made sprite art)
	custom_move = true
	knock_mult = 0.0
	max_hp = float(def["hp"])  # the final objective: its HP is hand-set and does not follow the health curves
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
	face_toward(to_p.x)
	if not enraged and hp < max_hp * float(def["enrage_at"]):
		enraged = true
		world.on_boss_enraged()

	match state:
		"chase":
			position += to_p.normalized() * speed * move_mult() * (1.35 if enraged else 1.0) * delta
			attack_cd -= delta
			if attack_cd <= 0.0 and frozen_t <= 0.0:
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
	# Shard fan wind-up: a tightening icy ring before the first volley
	if state == "fan" and fan_left > 0 and fan_t > 0.0:
		draw_arc(Vector2.ZERO, r + 8.0 + 30.0 * fan_t, 0.0, TAU, 40, Color(GameData.CHILL_COLOR, 0.8), 3.0)
	var tex := _sprite_tex()
	if tex != null:  # hand-made art (Test Lab's terminal skin), see _draw_sprite
		_draw_sprite(tex, r, pulse)
	else:
		if art_sprite != null:
			art_sprite.visible = false
		match def.get("look", "gloom"):
			"tyrant":
				_draw_tyrant(r, pulse)
			"rime":
				_draw_rime(r, pulse)
			_:
				_draw_gloom(r, pulse)
	_draw_status(r)


# --- Looks -------------------------------------------------------------------------------------
# Drawn in the heroes' style (creature_art.gd): dark plum outlines, two-tone cel shading with
# violet-leaning shadows, and glowing eyes. A hit flash turns every tone white for a moment.

## The boss's hand-made sprite (def "sprite"), or null to keep the vector look. Like the enemies' sprites it
## only shows in the terminal skin; a missing file falls back to the vector art.
func _sprite_tex() -> Texture2D:
	var path: String = def.get("sprite", "")
	if path == "" or not CreatureArt.skin_c or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


## A hand-made boss sprite: a soft glow in the boss's accent colour, a ground shadow, a slow hover, and
## the sprite mirrored to face the player. Hit flashes swap in a white copy through the material.
func _draw_sprite(tex: Texture2D, r: float, pulse: float) -> void:
	var acc := Color("ff3b3b") if enraged else _accent()
	var hover := Vector2(0, -sin(anim_t * 2.0) * r * 0.06)
	for i in 5:  # a soft glow behind her, built from stacked discs (a texture glow would turn blocky under the pixel filter)
		draw_circle(hover + Vector2(0, -r * 0.2), r * (1.9 - i * 0.28), Color(acc, (0.035 + 0.02 * pulse) * (1.0 + i * 0.2)))
	CreatureArt.soft_shadow(self, Vector2(0, r * 1.05), r * 0.95)
	var h: float = float(def.get("sprite_h", 2.9)) * r
	var s := h / tex.get_height()
	if art_sprite == null:  # (a child Sprite2D: it renders the art correctly where draw_texture_rect came out as a white box)
		art_sprite = Sprite2D.new()
		art_sprite.texture = tex
		art_sprite.centered = false
		art_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(art_sprite)
	art_sprite.visible = true
	art_sprite.scale = Vector2(s * (-1.0 if face_dir < 0.0 else 1.0), s)
	art_sprite.position = Vector2(tex.get_width() * s * (0.5 if face_dir < 0.0 else -0.5), r * 1.05 - h) + hover
	art_sprite.modulate = status_tint(Color.WHITE)
	art_sprite.material = CreatureArt._white_material() if flash > 0.0 else null


func _boss_pal(base: Color) -> Dictionary:
	return CreatureArt.white() if flash > 0.0 else CreatureArt.palette(status_tint(base))


## The Gloomwarden: a crowned, hooded phantom king in a tattered cloak, holding a scepter, with
## eyes burning in the dark of its hood (violet, then red once enraged).
func _draw_gloom(r: float, pulse: float) -> void:
	var pal := _boss_pal(color)
	var o := CreatureArt.ow(r) * 1.1
	var lit := flash <= 0.0
	var eye := Color("ff3b3b") if enraged else Color("d9a6ff")
	var hover := Vector2(0, -sin(anim_t * 2.0) * r * 0.05)
	CreatureArt.glow(self, hover, r * 2.3, eye, 0.18 + 0.08 * pulse)
	CreatureArt.soft_shadow(self, Vector2(0, r * 1.05), r * 0.95)
	# The cloak: a hood rising to a point, shoulders, and a tattered hem that sways
	var cloak := PackedVector2Array([hover + Vector2(0, -r * 1.3), hover + Vector2(r * 0.62, -r * 0.95), hover + Vector2(r * 0.98, -r * 0.3)])
	var hem := 9
	for i in hem + 1:
		var x := r * 1.12 - r * 2.24 * i / hem
		var sway := sin(anim_t * 3.0 + i) * r * 0.05
		cloak.append(hover + Vector2(x + sway, r * (1.05 if i % 2 == 0 else 0.72)))
	cloak.append(hover + Vector2(-r * 0.98, -r * 0.3))
	cloak.append(hover + Vector2(-r * 0.62, -r * 0.95))
	CreatureArt.shape(self, cloak, pal["base"], pal["outline"], o)
	# Cel shading: the right side of the cloak falls into shadow, a lit fold on the left
	var shade := PackedVector2Array([hover + Vector2(r * 0.1, -r * 1.2), hover + Vector2(r * 0.62, -r * 0.95), hover + Vector2(r * 0.98, -r * 0.3),
		hover + Vector2(r * 1.05, r * 0.95), hover + Vector2(r * 0.35, r * 0.95), hover + Vector2(r * 0.3, r * 0.1)])
	draw_colored_polygon(shade, pal["shade"])
	draw_line(hover + Vector2(-r * 0.55, -r * 0.6), hover + Vector2(-r * 0.75, r * 0.7), pal["light"], o * 1.2, true)
	# Gold trim and a gem clasp at the collar
	var gold := Color("ffd36b") if lit else Color.WHITE
	draw_polyline(PackedVector2Array([hover + Vector2(-r * 0.7, r * 0.05), hover + Vector2(0, r * 0.25), hover + Vector2(r * 0.7, r * 0.05)]), CreatureArt.OUTLINE, o * 2.6, true)
	draw_polyline(PackedVector2Array([hover + Vector2(-r * 0.7, r * 0.05), hover + Vector2(0, r * 0.25), hover + Vector2(r * 0.7, r * 0.05)]), gold, o * 1.0, true)
	CreatureArt.ball(self, hover + Vector2(0, r * 0.27), r * 0.11, CreatureArt.palette(eye) if lit else pal, o * 0.7)
	# The hollow of the hood, and the eyes in it
	draw_set_transform(hover + Vector2(0, -r * 0.42), 0.0, Vector2(1.0, 0.78))
	draw_circle(Vector2.ZERO, r * 0.5, pal["outline"])
	if lit:
		draw_circle(Vector2(0, r * 0.15), r * 0.36, Color(eye, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if lit:
		for sx in [-1.0, 1.0]:
			CreatureArt.glow_eye(self, hover + Vector2(sx * r * 0.2, -r * 0.42), r * (0.09 + 0.015 * pulse), eye)
	# Crown on the hood
	var top := -r * 1.0
	var crown := PackedVector2Array([hover + Vector2(-r * 0.5, top), hover + Vector2(-r * 0.58, top - r * 0.42), hover + Vector2(-r * 0.3, top - r * 0.2),
		hover + Vector2(0, top - r * 0.55), hover + Vector2(r * 0.3, top - r * 0.2), hover + Vector2(r * 0.58, top - r * 0.42), hover + Vector2(r * 0.5, top)])
	CreatureArt.shape(self, crown, gold, CreatureArt.OUTLINE, o)
	draw_colored_polygon(PackedVector2Array([hover + Vector2(r * 0.05, top), hover + Vector2(r * 0.3, top - r * 0.2), hover + Vector2(r * 0.58, top - r * 0.42), hover + Vector2(r * 0.5, top)]), gold.darkened(0.2))
	if lit:
		draw_circle(hover + Vector2(0, top - r * 0.12), r * 0.08, eye)
	# Scepter, held off to the right (in front of the cloak; the hand grips it)
	var grip := hover + Vector2(r * 1.02, r * 0.18)
	draw_line(grip + Vector2(r * 0.12, r * 0.75), grip + Vector2(-r * 0.1, -r * 0.85), CreatureArt.OUTLINE, o * 3.4, true)
	draw_line(grip + Vector2(r * 0.12, r * 0.75), grip + Vector2(-r * 0.1, -r * 0.85), Color("c9a24a") if lit else Color.WHITE, o * 1.4, true)
	var orb := grip + Vector2(-r * 0.12, -r * 0.98)
	if lit:
		CreatureArt.glow(self, orb, r * 0.6, eye, 0.5 + 0.2 * pulse)
	draw_circle(orb, r * 0.17 + o, CreatureArt.OUTLINE)
	draw_circle(orb, r * 0.17, eye if lit else Color.WHITE)
	draw_circle(orb + Vector2(-r * 0.05, -r * 0.05), r * 0.06, Color(1, 1, 1, 0.85))
	# Pale ghostly hands
	var hand := CreatureArt.white() if not lit else CreatureArt.palette(Color("cdbde6"))
	CreatureArt.ball(self, grip, r * 0.17, hand, o * 0.8)
	CreatureArt.ball(self, hover + Vector2(-r * 1.0, r * 0.25 + sin(anim_t * 2.5) * r * 0.06), r * 0.17, hand, o * 0.8)
	# Motes of gloom drifting around it
	if lit:
		for i in 4:
			var a := anim_t * 0.9 + TAU * i / 4.0
			var mp := hover + Vector2(cos(a) * r * 1.45, sin(a) * r * 0.6 - r * 0.2)
			CreatureArt.glow(self, mp, r * 0.22, eye, 0.5)
			draw_circle(mp, r * 0.04, eye.lightened(0.5))


## The Ember Tyrant: a hulking rock brute split by molten cracks, with great curved horns, stone
## fists, a grin full of fire and embers rising off it (hotter and brighter once enraged).
func _draw_tyrant(r: float, pulse: float) -> void:
	var pal := _boss_pal(color)
	var o := CreatureArt.ow(r) * 1.1
	var lit := flash <= 0.0
	var heat := Color("ffcf5a") if enraged else Color("ff7a2e")
	var stomp := Vector2(0, -absf(sin(anim_t * 2.4)) * r * 0.04)
	CreatureArt.glow(self, stomp, r * 2.4, Color(1.0, 0.4, 0.1), 0.2 + (0.1 if enraged else 0.0) + 0.06 * pulse)
	CreatureArt.soft_shadow(self, Vector2(0, r * 0.95), r * 1.05)
	# Horns: dark, curving out and up, with glowing tips
	var horn_pal := CreatureArt.white() if not lit else CreatureArt.palette(Color("3a2620"))
	for sx in [-1.0, 1.0]:
		var horn := PackedVector2Array([stomp + Vector2(sx * r * 0.35, -r * 0.7), stomp + Vector2(sx * r * 0.95, -r * 0.95), stomp + Vector2(sx * r * 1.25, -r * 1.55),
			stomp + Vector2(sx * r * 1.0, -r * 1.2), stomp + Vector2(sx * r * 0.65, -r * 1.05), stomp + Vector2(sx * r * 0.2, -r * 0.92)])
		CreatureArt.shape(self, horn, horn_pal["base"], CreatureArt.OUTLINE, o)
		draw_line(stomp + Vector2(sx * r * 0.5, -r * 0.92), stomp + Vector2(sx * r * 1.0, -r * 1.15), horn_pal["light"], o, true)
		var tip := PackedVector2Array([stomp + Vector2(sx * r * 1.25, -r * 1.55), stomp + Vector2(sx * r * 1.12, -r * 1.28), stomp + Vector2(sx * r * 1.02, -r * 1.24)])
		draw_colored_polygon(tip, heat if lit else Color.WHITE)
	# Stone fists either side
	for sx in [-1.0, 1.0]:
		CreatureArt.ball(self, stomp + Vector2(sx * r * 1.05, r * 0.4), r * 0.36, pal, o)
		if lit:
			draw_line(stomp + Vector2(sx * r * 0.92, r * 0.28), stomp + Vector2(sx * r * 1.12, r * 0.55), heat, o * 0.8, true)
	# The rock body: a jagged, faceted boulder, lit on the upper left
	var body := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		body.append(stomp + Vector2.from_angle(a) * r * (1.06 if i % 2 == 0 else 0.93))
	CreatureArt.shape(self, body, pal["base"], pal["outline"], o)
	draw_colored_polygon(PackedVector2Array([body[14], body[15], body[0], body[1], body[2], body[3], body[4], body[5], body[6], stomp + Vector2(-r * 0.1, r * 0.2)]), pal["shade"])
	draw_colored_polygon(PackedVector2Array([body[9], body[10], body[11], stomp + Vector2(-r * 0.35, -r * 0.35)]), pal["light"])
	# Molten cracks, glowing
	if lit:
		var w := maxf(2.5, r * 0.07) * (1.0 + 0.3 * pulse)
		for line in [[Vector2(-0.8, 0.1), Vector2(-0.45, 0.38), Vector2(-0.15, 0.22), Vector2(0.0, 0.62)],
				[Vector2(0.85, -0.05), Vector2(0.5, 0.25), Vector2(0.35, 0.68)], [Vector2(-0.3, -0.78), Vector2(-0.1, -0.52), Vector2(-0.22, -0.4)]]:
			var pts := PackedVector2Array()
			for p in line:
				pts.append(stomp + p * r)
			draw_polyline(pts, Color(1.0, 0.45, 0.1, 0.35), w * 2.8, true)
			draw_polyline(pts, heat, w, true)
	# Heavy brow, burning eyes, and a grin full of fire
	for sx in [-1.0, 1.0]:
		draw_line(stomp + Vector2(sx * r * 0.62, -r * 0.42), stomp + Vector2(sx * r * 0.1, -r * 0.22), CreatureArt.OUTLINE, o * 2.2, true)
		if lit:
			CreatureArt.glow_eye(self, stomp + Vector2(sx * r * 0.32, -r * 0.13), r * (0.1 + 0.02 * pulse), Color("fff1a8"))
	var mouth := PackedVector2Array()
	for i in 9:
		var x := -r * 0.42 + r * 0.84 * i / 8.0
		mouth.append(stomp + Vector2(x, r * (0.18 if i % 2 == 0 else 0.26)))
	for i in 9:
		var x := r * 0.42 - r * 0.84 * i / 8.0
		mouth.append(stomp + Vector2(x, r * (0.4 - 0.06 * absf(x / r))))
	CreatureArt.shape(self, mouth, heat if lit else Color.WHITE, CreatureArt.OUTLINE, o * 0.8)
	# Embers rising off it
	if lit:
		for i in 6:
			var k := fmod(anim_t * 0.6 + i / 6.0, 1.0)
			var ep := stomp + Vector2(sin(i * 2.3 + anim_t) * r * 0.9, r * 0.3 - k * r * 1.9)
			draw_circle(ep, r * 0.035 * (1.0 - k) + 1.0, Color(heat.lightened(0.3), 1.0 - k))


## The Rime Sovereign: a faceted ice monarch with a snowy mantle, a crown of icicles and shards
## of ice orbiting it (more of them, spinning faster, once it is enraged).
func _draw_rime(r: float, pulse: float) -> void:
	var pal := _boss_pal(color)
	var o := CreatureArt.ow(r) * 1.1
	var lit := flash <= 0.0
	var glow_c: Color = GameData.CHILL_COLOR
	var hover := Vector2(0, -sin(anim_t * 1.6) * r * 0.04)
	CreatureArt.glow(self, hover, r * 2.4, glow_c, 0.2 + (0.1 if enraged else 0.0) + 0.06 * pulse)
	CreatureArt.soft_shadow(self, Vector2(0, r * 1.0), r)
	var ice_light := Color("e8fbff") if lit else Color.WHITE
	# Orbiting shards (the ones behind it first, so the body covers them)
	var shards := 5 if enraged else 3
	for behind in [true, false]:
		for i in shards:
			var a := anim_t * (1.6 if enraged else 1.0) + TAU * i / shards
			if (sin(a) < 0.0) != behind:
				continue
			var c := hover + Vector2(cos(a) * r * 1.5, sin(a) * r * 0.55)
			var d := Vector2.from_angle(a * 0.5 + PI * 0.5)
			var s := d.orthogonal()
			var k := 1.0 if not behind else 0.8
			CreatureArt.shape(self, PackedVector2Array([c + d * r * 0.26 * k, c + s * r * 0.1 * k, c - d * r * 0.18 * k, c - s * r * 0.1 * k]), Color(glow_c.lightened(0.3), 0.95) if lit else Color.WHITE, CreatureArt.OUTLINE, o * 0.7)
		if behind:
			# Crown of icicles
			for i in 7:
				var x := (i - 3) * r * 0.24
				var h := r * (0.95 if i == 3 else 0.7 if absi(i - 3) == 1 else 0.5)
				CreatureArt.shape(self, PackedVector2Array([hover + Vector2(x - r * 0.12, -r * 0.68), hover + Vector2(x, -r * 0.68 - h), hover + Vector2(x + r * 0.12, -r * 0.68)]), ice_light if i % 2 == 1 else (glow_c if lit else Color.WHITE), CreatureArt.OUTLINE, o * 0.8)
			# Faceted crystal body, lit on the upper left
			var body := PackedVector2Array()
			for i in 10:
				body.append(hover + Vector2.from_angle(TAU * i / 10.0 - PI * 0.5) * r * (1.04 if i % 2 == 0 else 0.96))
			CreatureArt.shape(self, body, pal["base"], pal["outline"], o)
			var core := hover + Vector2(0, -r * 0.1)
			for i in 10:
				var j := (i + 1) % 10
				var tone: Color = pal["light"] if i in [6, 7, 8] else (pal["shade"] if i in [1, 2, 3, 4] else pal["base"])
				draw_colored_polygon(PackedVector2Array([core, body[i], body[j]]), tone)
			if lit:
				for i in 10:
					draw_line(core, body[i], Color(1, 1, 1, 0.3), 1.2, true)
			# Snow mantle across the chest, icicle-jagged at the bottom
			var collar := PackedVector2Array([hover + Vector2(-r * 1.02, r * 0.08), hover + Vector2(r * 1.02, r * 0.08)])
			for i in 9:
				var x := r * 0.92 - r * 1.84 * i / 8.0
				collar.append(hover + Vector2(x, r * (0.42 if i % 2 == 0 else 0.64)))
			CreatureArt.shape(self, collar, Color("eef7fb") if lit else Color.WHITE, CreatureArt.OUTLINE, o)
			draw_colored_polygon(PackedVector2Array([hover + Vector2(r * 0.15, r * 0.08), hover + Vector2(r * 1.02, r * 0.08), hover + Vector2(r * 0.92, r * 0.42), hover + Vector2(r * 0.25, r * 0.5)]), Color("c9dfee") if lit else Color.WHITE)
			# Eyes: dark diamond sockets with a cold glow, white-hot once enraged
			var eye := Color.WHITE if enraged else glow_c.lightened(0.25)
			for sx in [-1.0, 1.0]:
				var ep := hover + Vector2(sx * r * 0.3, -r * 0.24)
				draw_colored_polygon(PackedVector2Array([ep + Vector2(-r * 0.21, r * 0.02), ep + Vector2(0, -r * 0.12), ep + Vector2(r * 0.21, r * 0.02), ep + Vector2(0, r * 0.11)]), CreatureArt.OUTLINE)
				if lit:
					CreatureArt.glow_eye(self, ep, r * (0.08 + 0.02 * pulse), eye)
