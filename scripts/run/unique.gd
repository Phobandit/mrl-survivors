extends "res://scripts/run/enemy.gd"
## A unique enemy (enemy class "unique"): a named, hand-built mini boss configured by a GameData.UNIQUES
## entry. Today that is Sugah, the Impaler (Bounty Hunt: Sugah). It moves itself (custom_move) and cycles
## through telegraphed attacks, never the same one twice in a row, and fights harder below its enrage
## threshold. Unlike a stage boss it is not the run's objective: killing it just counts for its event.
##
## Attacks: lunge (a telegraphed charge that impales and pins you if it connects; enraged, it may chain a
## second one), volley (fans of thrown stakes), stakes (marked ground that is struck a moment later).

const Bullet = preload("res://scripts/run/enemy_bullet.gd")
const LUNGE_SPEED := 820.0
const LUNGE_TIME := 0.42
const LEASH := 1100.0  # if the hero gets this far away, it blinks closer

var def: Dictionary = {}
var state := "chase"  # "chase", "windup", "lunge", "stagger", "volley", "cast"
var state_t := 0.0
var attack_cd := 2.0
var dash_dir := Vector2.RIGHT
var face := Vector2.RIGHT
var hit_done := false  # this lunge has already connected
var chained := false   # this lunge is the second of a chain
var volleys_left := 0
var volley_t := 0.0
var enraged := false
var last_attack := ""
var attack_log := {}  # attack name -> times used (handy for tests/tuning)
var anim_t := 0.0


## `hp_k`: health as a multiple of a 30 HP base enemy, on the run's normal and modified-enemy curves.
func setup_unique(w, id: String, hp_k: float) -> void:
	world = w
	def = GameData.UNIQUES[id]
	type_id = id
	shape = "boss"
	unique = true
	unique_name = def["name"]
	custom_move = true
	knock_mult = 0.1
	max_hp = 30.0 * w._hp_mult() * hp_k * w.mod_hp_mult()
	hp = max_hp
	speed = def["speed"]
	damage = float(def["damage"]) * w.damage_scale()
	radius = def["radius"]
	color = def["color"]
	xp = int(def["xp"])
	attack_cd = 1.5


func indicator_color() -> Color:
	return color if not dead else Color(0, 0, 0, 0)


func _physics_process(delta: float) -> void:
	if dead:
		return
	anim_t += delta
	var to_p: Vector2 = world.player.position - position
	if frozen_t > 0.0 or stun_t > 0.0:  # frozen or stunned: it loses its turn
		queue_redraw()
		return
	if not enraged and hp < max_hp * float(def["enrage_at"]):
		enraged = true
		Sfx.play("boss_burst")
		world.spawn_effect("ring", position, color, radius * 4.0, 0.5)

	match state:
		"chase":
			face = to_p.normalized()
			position += face * speed * move_mult() * (1.3 if enraged else 1.0) * delta
			attack_cd -= delta
			if attack_cd <= 0.0:
				_start_attack(to_p)
		"windup":
			state_t -= delta
			if state_t <= 0.0:
				state = "lunge"
				state_t = LUNGE_TIME
				hit_done = false
		"lunge":
			position += dash_dir * LUNGE_SPEED * delta
			state_t -= delta
			_try_impale()
			if state_t <= 0.0 and state == "lunge":
				_after_lunge(to_p)
		"stagger":  # standing over the pinned hero for a moment
			state_t -= delta
			if state_t <= 0.0:
				_back_to_chase()
		"volley":
			face = to_p.normalized()
			position += face * speed * 0.3 * delta
			state_t -= delta
			volley_t -= delta
			if volley_t <= 0.0 and volleys_left > 0:
				volleys_left -= 1
				volley_t = 0.4 if enraged else 0.5
				_fire_volley(to_p)
			if state_t <= 0.0:
				_back_to_chase()
		"cast":
			state_t -= delta
			if state_t <= 0.0:
				_back_to_chase()

	if to_p.length() > LEASH:
		position = world.player.position - to_p.normalized() * 600.0
		world.spawn_effect("ring", position, color, radius * 2.0, 0.4)
	queue_redraw()


func _start_attack(to_p: Vector2) -> void:
	var options: Array = def["attacks"].duplicate()
	options.erase(last_attack)  # never the same attack twice in a row
	var attack: String = options.pick_random()
	last_attack = attack
	attack_log[attack] = int(attack_log.get(attack, 0)) + 1
	match attack:
		"lunge":
			dash_dir = to_p.normalized()
			face = dash_dir
			chained = false
			Sfx.play("boss_charge")
			state = "windup"
			state_t = 0.55 if enraged else 0.8
		"volley":
			Sfx.play("enemy_windup")
			volleys_left = 4 if enraged else 3
			volley_t = 0.45  # a short wind-up before the first fan
			state = "volley"
			state_t = 0.45 + volleys_left * (0.4 if enraged else 0.5) + 0.2
		"stakes":
			Sfx.play("warning")
			_stakes()
			state = "cast"
			state_t = 0.9


func _back_to_chase() -> void:
	state = "chase"
	var intervals: Array = def["attack_interval"]
	attack_cd = intervals[1] if enraged else intervals[0]


## The lunge connects: a heavy hit and a long slow, as if pinned to the ground. Dodging through is safe.
func _try_impale() -> void:
	var p = world.player
	if hit_done or position.distance_to(p.position) > radius + p.radius + 8.0 or p.is_dodging():
		return
	hit_done = true
	p.take_damage(damage * 1.5)
	p.apply_chill(0.6, 1.4)
	Sfx.play("bash")
	world.spawn_effect("ring", p.position, color, 60.0, 0.3)
	world.spawn_effect("text", p.position + Vector2(0, -34), color.lightened(0.3), 0.0, 0.7, "Impaled!", 16)
	state = "stagger"
	state_t = 0.5


## The lunge ran its course without hitting: enraged, it may turn straight into a second one.
func _after_lunge(to_p: Vector2) -> void:
	if enraged and not chained and not hit_done and randf() < 0.6:
		chained = true
		dash_dir = (world.player.position - position).normalized()
		face = dash_dir
		Sfx.play("boss_charge")
		state = "windup"
		state_t = 0.4
	else:
		_back_to_chase()


func _shoot(dir: Vector2, spd: float) -> void:
	var b = Bullet.new()
	b.setup(world, position + dir * radius, dir * spd, float(def["bullet_damage"]) * world.damage_scale(), color)
	world.add_projectile(b)


## One volley: a fan of thrown stakes aimed at you (wider when enraged); each volley shifts its gaps.
func _fire_volley(to_p: Vector2) -> void:
	var n := 7 if enraged else 5
	var spread := 0.95 if enraged else 0.75
	var aim := to_p.angle() + (spread / (n - 1) * 0.5 if volleys_left % 2 == 1 else 0.0)
	for i in n:
		_shoot(Vector2.from_angle(aim - spread * 0.5 + spread * i / (n - 1)), 340.0)
	Sfx.play("enemy_throw")


## Stakes: marked ground round (and under) you that is struck a moment later, one after another.
func _stakes() -> void:
	var n := 8 if enraged else 5
	var p: Vector2 = world.player.position
	for i in n:
		var offset := Vector2.ZERO if i == 0 else Vector2.from_angle(randf() * TAU) * randf_range(70.0, 260.0)
		world.spawn_hazard(p + offset, 46.0, 0.95 + i * 0.1, damage * 1.1, 0.0, 0.0, color)


# --- Looks -------------------------------------------------------------------------------------

func _draw() -> void:
	var r := radius
	var pulse := 0.5 + 0.5 * sin(anim_t * 4.0)
	# Lunge telegraph: a widening danger lane in the charge direction
	if state == "windup":
		var lane := dash_dir * LUNGE_SPEED * LUNGE_TIME
		draw_line(Vector2.ZERO, lane, Color(color, 0.12 + 0.18 * pulse), r * 2.0)
		draw_line(Vector2.ZERO, lane, Color(color.lightened(0.3), 0.7), 2.0)
	# Volley wind-up: a tightening ring before the first fan
	if state == "volley" and volleys_left > 0 and volley_t > 0.0 and volleys_left == (4 if enraged else 3):
		draw_arc(Vector2.ZERO, r + 8.0 + 40.0 * volley_t, 0.0, TAU, 40, Color(color, 0.8), 3.0)
	_draw_impaler(r, pulse)  # (the only look so far: def["look"])
	_draw_status(r)
	_draw_plate(r)


## Sugah, the Impaler: a broad-shouldered brute in a long plum coat with spiked pauldrons, a pink mohawk and a
## scarred, gold-toothed grin, both fists round a stake of stitched human flesh as long as he is tall. The stake points
## where he is looking (and glows hotter when enraged).
func _draw_impaler(r: float, pulse: float) -> void:
	var lit := flash <= 0.0
	var coat := CreatureArt.white() if not lit else CreatureArt.palette(status_tint(Color("3b2547")))
	var skin := CreatureArt.white() if not lit else CreatureArt.palette(status_tint(Color("d9a58d")))
	var o := CreatureArt.ow(r) * 1.1
	var hot := color if lit else Color.WHITE
	var eye := Color("fff1a8") if enraged else Color("ff9fbd")
	var bob := Vector2(0, -absf(sin(anim_t * 4.0)) * r * 0.05)
	CreatureArt.glow(self, bob, r * 2.2, color, 0.16 + (0.1 if enraged else 0.0) + 0.06 * pulse)
	CreatureArt.soft_shadow(self, Vector2(0, r * 1.0), r * 1.05)
	# Long coat: broad at the shoulders, tapering to a jagged hem
	var body := PackedVector2Array([bob + Vector2(-r * 1.05, -r * 0.5), bob + Vector2(-r * 0.5, -r * 0.7), bob + Vector2(r * 0.5, -r * 0.7), bob + Vector2(r * 1.05, -r * 0.5), bob + Vector2(r * 0.9, r * 0.2)])
	for i in 6:
		body.append(bob + Vector2(r * 0.85 - r * 1.7 * i / 5.0, r * (1.05 if i % 2 == 0 else 0.75)))
	body.append(bob + Vector2(-r * 0.9, r * 0.2))
	CreatureArt.shape(self, body, coat["base"], coat["outline"], o)
	draw_colored_polygon(PackedVector2Array([bob + Vector2(r * 0.15, -r * 0.7), bob + Vector2(r * 0.5, -r * 0.7), bob + Vector2(r * 1.05, -r * 0.5), bob + Vector2(r * 0.9, r * 0.2), bob + Vector2(r * 0.85, r * 1.0), bob + Vector2(r * 0.25, r * 0.8)]), coat["shade"])
	# Pink lapels meeting at a dark chest, and a belt
	draw_line(bob + Vector2(-r * 0.4, -r * 0.68), bob + Vector2(-r * 0.12, r * 0.55), hot, o * 1.6, true)
	draw_line(bob + Vector2(r * 0.4, -r * 0.68), bob + Vector2(r * 0.12, r * 0.55), hot, o * 1.6, true)
	draw_line(bob + Vector2(-r * 0.78, r * 0.38), bob + Vector2(r * 0.78, r * 0.38), CreatureArt.OUTLINE, o * 2.2, true)
	CreatureArt.ball(self, bob + Vector2(0, r * 0.38), r * 0.1, CreatureArt.palette(Color("ffd36b")) if lit else coat, o * 0.6)
	# Spiked pauldrons
	for sx in [-1.0, 1.0]:
		var pc := bob + Vector2(sx * r * 1.0, -r * 0.5)
		for k in 3:
			var ang: float = -PI / 2.0 + (k - 1) * 0.75 + (0.35 * sx)
			var dir := Vector2.from_angle(ang)
			CreatureArt.shape(self, PackedVector2Array([pc + dir * r * 0.5, pc + dir.orthogonal() * r * 0.12, pc - dir.orthogonal() * r * 0.12]), hot, CreatureArt.OUTLINE, o * 0.7)
		CreatureArt.ball(self, pc, r * 0.3, coat, o)
	# Head: heavy brow, a pink mohawk swept back, a scar, glowing eyes and a gold-toothed grin
	var hc := bob + Vector2(0, -r * 0.98)
	for i in 5:
		var k := (i - 2) * 0.2
		var base_pt := hc + Vector2(k * r * 0.9, -r * 0.3)
		CreatureArt.shape(self, PackedVector2Array([base_pt + Vector2(-r * 0.13, 0), base_pt + Vector2(k * r * 0.6, -r * (0.75 - absf(k) * 0.9)), base_pt + Vector2(r * 0.13, 0)]), hot, CreatureArt.OUTLINE, o * 0.8)
	CreatureArt.ball(self, hc, r * 0.42, skin, o)
	draw_colored_polygon(PackedVector2Array([hc + Vector2(0, -r * 0.4), hc + Vector2(r * 0.4, -r * 0.1), hc + Vector2(r * 0.3, r * 0.3), hc + Vector2(0, r * 0.4)]), skin["shade"])
	for sx in [-1.0, 1.0]:
		draw_line(hc + Vector2(sx * r * 0.34, -r * 0.2), hc + Vector2(sx * r * 0.06, -r * 0.08), CreatureArt.OUTLINE, o * 2.0, true)  # angry brow
		if lit:
			CreatureArt.glow_eye(self, hc + Vector2(sx * r * 0.18, -r * 0.03), r * (0.07 + 0.012 * pulse), eye)
	draw_line(hc + Vector2(r * 0.22, -r * 0.3), hc + Vector2(r * 0.34, r * 0.12), Color("a64d5c") if lit else Color.WHITE, 2.0, true)  # scar
	var mouth := hc + Vector2(0, r * 0.2)
	draw_line(mouth + Vector2(-r * 0.2, 0), mouth + Vector2(r * 0.2, -r * 0.04), CreatureArt.OUTLINE, o * 1.6, true)
	if lit:
		draw_rect(Rect2(mouth + Vector2(r * 0.04, -r * 0.03), Vector2(r * 0.07, r * 0.1)), Color("ffd36b"))
		draw_rect(Rect2(mouth + Vector2(-r * 0.1, -r * 0.02), Vector2(r * 0.06, r * 0.08)), Color.WHITE)
	# The stake, held in front in both fists: a long shaft of stitched-together human flesh, sharpened to a
	# bone-pale point that drips blood
	var d := face if face != Vector2.ZERO else Vector2.RIGHT
	var sd := d.orthogonal()
	var tip := bob + d * r * 2.8
	var butt := bob - d * r * 0.9
	draw_line(butt, tip, CreatureArt.OUTLINE, o * 3.8, true)
	var segs := 7
	var tones := [Color("c98d7c"), Color("b5705f"), Color("d9a08c"), Color("a85f55")]
	for i in segs:
		var p0 := butt.lerp(tip, float(i) / segs)
		var p1 := butt.lerp(tip, float(i + 1) / segs)
		draw_line(p0, p1, tones[(i * 3) % 4] if lit else Color.WHITE, o * 2.3, true)
		if lit and i > 0:  # a crude black stitch across each seam, with a vein trailing off it
			var sm := butt.lerp(tip, float(i) / segs)
			draw_line(sm - sd * o * 1.3, sm + sd * o * 1.3, Color("2a1418"), 1.5)
			draw_line(sm, sm + d * r * 0.25 + sd * o * 0.5, Color("8a2432"), 1.0)
	draw_line(butt + sd * o * 0.6, tip + sd * o * 0.6, Color("e6b7a5", 0.55) if lit else Color.WHITE, 1.2, true)  # a wet sheen along one side
	CreatureArt.shape(self, PackedVector2Array([tip + d * r * 0.6, tip + sd * r * 0.17, tip - sd * r * 0.17]), Color("e9ddc8") if lit else Color.WHITE, CreatureArt.OUTLINE, o * 0.8)
	if lit:
		draw_colored_polygon(PackedVector2Array([tip + d * r * 0.3, tip + sd * r * 0.12, tip - sd * r * 0.12]), Color("9b1c2c"))  # blood on the point
		CreatureArt.glow(self, tip + d * r * 0.4, r * 0.5, Color("c0283f"), 0.3 + 0.2 * pulse)
		var drip := fmod(anim_t * 1.3, 1.0)  # a drop falls off it now and then
		draw_circle(tip + d * r * 0.2 + Vector2(0, drip * r * 0.7), maxf(1.5, r * 0.05) * (1.0 - drip * 0.5), Color("9b1c2c", 1.0 - drip))
	CreatureArt.ball(self, bob + d * r * 0.55 + Vector2(0, r * 0.25), r * 0.22, skin, o * 0.8)
	CreatureArt.ball(self, bob + d * r * 1.25 + Vector2(0, r * 0.25), r * 0.2, skin, o * 0.8)


## The name plate and a long health bar over his head.
func _draw_plate(r: float) -> void:
	var w := r * 3.0
	var by := -r * 1.9 - 10.0
	draw_rect(Rect2(-w / 2.0 - 1.5, by - 1.5, w + 3.0, 10.0), CreatureArt.OUTLINE)
	draw_rect(Rect2(-w / 2.0, by, w * clampf(hp / max_hp, 0.0, 1.0), 7.0), color)
	var font := ThemeDB.fallback_font
	var tw := font.get_string_size(unique_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var p := Vector2(-tw / 2.0, by - 8.0)
	draw_string_outline(font, p, unique_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.9))
	draw_string(font, p, unique_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color.lightened(0.35))
