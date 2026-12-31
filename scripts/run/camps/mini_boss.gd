extends "res://scripts/run/enemy.gd"
## A Stronghold's Warchief (GameData.WARCHIEFS / WARCHIEF): tougher than an elite, clearly
## weaker than the stage boss. It moves itself (custom_move), stays in its camp's yard until the
## camp is alerted, leashes home with it, and cycles three telegraphed attacks (never the same
## twice in a row): Ground Slam (a marked ring around it), War Volley (an aimed fan, a full ring
## below half HP) and Charge (a short lane charge). Walls block it like any guard. Drops a Camp
## Chest (paid by camp.gd).

const Bullet = preload("res://scripts/run/enemy_bullet.gd")

var chief: Dictionary = {}    # WARCHIEFS entry for this stage
var title_name := ""
var trim := Color.WHITE
var state := "chase"          # chase, slam, volley, charge_windup, charge
var state_t := 0.0
var attack_cd := 2.0
var last_attack := ""
var dash_dir := Vector2.RIGHT
var anim_t := 0.0
var enraged := false
var attack_log := {}          # attack -> times used (tests)
var warchief := true


func setup_warchief(w, stage_id: String) -> void:
	world = w
	chief = GameData.WARCHIEFS.get(stage_id, GameData.WARCHIEFS["meadow"])
	var k: Dictionary = GameData.WARCHIEF
	title_name = chief["name"]
	trim = chief["trim"]
	type_id = chief["base"]          # drawn with that brute's baked art, scaled up
	var base: Dictionary = GameData.ENEMIES[type_id]
	shape = base.get("shape", "brute")
	glow = base.get("glow", false)
	frost = base.get("frost", false)
	color = base["color"]
	var strongest: Dictionary = GameData.ENEMIES[w._pick_type(true)]
	var hp_total: float = maxf(float(strongest["hp"]) * float(k["hp_k"]), float(k["hp_min"])) * w._hp_mult() * w.mod_hp_mult()
	max_hp = minf(hp_total, float(w.boss_def["hp"]) * float(k["hp_cap"]))
	hp = max_hp
	damage = float(strongest["damage"]) * w.damage_scale() * float(k["damage_k"])
	speed = float(k["speed"])
	radius = float(k["radius"])
	xp = 60
	custom_move = true
	knock_mult = 0.1
	attack_cd = randf_range(1.2, 2.0)


func apply_stun(duration: float) -> void:
	super.apply_stun(duration * 0.5)  # shrugs off half (on top of nothing else: it isn't an elite)


func _physics_process(delta: float) -> void:
	if dead:
		return
	anim_t += delta  # (World ticks its stun, slow and burns like any enemy's)
	var k: Dictionary = GameData.WARCHIEF
	var ppos: Vector2 = world.player.position
	var to_p := ppos - position
	if not enraged and hp < max_hp * 0.5:
		enraged = true
		world.spawn_effect("ring", position, trim, radius * 3.0, 0.5)
	var calm: bool = camp != null and camp.state != "alert"
	if calm and state == "chase":
		var target: Vector2 = camp.position + home
		var goal: Vector2 = world.camps.steer(position, target) if world.camps != null else target
		var to_g := goal - position
		if to_g.length() > 6.0:
			face_toward(to_g.x * 10.0)
			_step(to_g.normalized() * speed * (1.1 if camp.state == "returning" else 0.3) * move_mult() * delta)
		queue_redraw()
		return
	face_toward(dash_dir.x * 100.0 if state.begins_with("charge") else to_p.x)  # it moves itself, so it turns itself
	match state:
		"chase":
			var goal: Vector2 = world.camps.steer(position, ppos) if world.camps != null else ppos
			_step((goal - position).normalized() * speed * (1.25 if enraged else 1.0) * move_mult() * delta)
			attack_cd -= delta
			if attack_cd <= 0.0 and to_p.length() < 560.0 and stun_t <= 0.0 and frozen_t <= 0.0:
				_start_attack(to_p)
		"slam", "volley":
			state_t -= delta
			if state_t <= 0.0:
				_back_to_chase()
		"charge_windup":
			state_t -= delta
			if state_t <= 0.0:
				state = "charge"
				state_t = float(k["charge_time"])
				Sfx.play("enemy_dash")
		"charge":
			_step(dash_dir * float(k["charge_speed"]) * delta)
			state_t -= delta
			if state_t <= 0.0:
				_back_to_chase()
	queue_redraw()


## Moves by motion; camp walls and buildings stop it like any guard.
func _step(motion: Vector2) -> void:
	position += motion + knock * get_physics_process_delta_time()
	knock *= 0.85
	if world.obstacles != null:
		position = world.obstacles.resolve(position, radius)
	if world.park != null:
		position = world.park.resolve(position, radius)


func _start_attack(to_p: Vector2) -> void:
	var k: Dictionary = GameData.WARCHIEF
	var options := ["slam", "volley", "charge"]
	options.erase(last_attack)
	var attack: String = options.pick_random()
	last_attack = attack
	attack_log[attack] = int(attack_log.get(attack, 0)) + 1
	match attack:
		"slam":  # the ring is marked at once and strikes as the wind-up ends
			state = "slam"
			state_t = float(k["slam_windup"]) + 0.2
			world.spawn_hazard(position, float(k["slam_radius"]), float(k["slam_windup"]), damage * float(k["slam_k"]), 0.0, 0.0, trim)
			Sfx.play("enemy_windup")
		"volley":
			state = "volley"
			state_t = 0.5
			var aim := to_p.normalized()
			var dmg := hit_damage() * float(k["bullet_k"])
			if enraged:
				var off := randf() * TAU
				for i in 12:
					_shoot(Vector2.from_angle(off + TAU * i / 12.0), dmg)
			else:
				for i in 5:
					_shoot(aim.rotated((i - 2) * 0.18), dmg)
			Sfx.play("enemy_throw")
		"charge":
			state = "charge_windup"
			state_t = float(k["charge_windup"])
			dash_dir = to_p.normalized()
			Sfx.play("enemy_charge")


func _shoot(dir: Vector2, dmg: float) -> void:
	var b = Bullet.new()
	b.setup(world, position + dir * radius, dir * float(GameData.WARCHIEF["volley_speed"]), dmg, trim)
	b.radius = 8.0
	world.add_projectile(b)


func _back_to_chase() -> void:
	state = "chase"
	var iv: Array = GameData.WARCHIEF["attack_interval"]
	attack_cd = float(iv[1] if enraged else iv[0]) * randf_range(0.85, 1.15)


func can_touch() -> bool:
	return stun_t <= 0.0 and frozen_t <= 0.0


func _draw() -> void:
	var r := radius
	if state == "charge_windup":  # danger lane
		var lane := dash_dir * float(GameData.WARCHIEF["charge_speed"]) * float(GameData.WARCHIEF["charge_time"])
		var k := 1.0 - state_t / float(GameData.WARCHIEF["charge_windup"])
		draw_line(Vector2.ZERO, lane, Color(trim, 0.12 + 0.25 * k), r * 2.0)
		draw_line(Vector2.ZERO, lane, Color(trim.lightened(0.3), 0.8), 2.5)
	# A war banner on a pole behind it
	var sway := sin(anim_t * 3.0) * 3.0
	draw_line(Vector2(r * 0.55, r * 0.4), Vector2(r * 0.7, -r * 2.1), CreatureArt.OUTLINE, 5.0)
	draw_line(Vector2(r * 0.55, r * 0.4), Vector2(r * 0.7, -r * 2.1), Color("6b4a2e"), 3.0)
	var flag := PackedVector2Array([Vector2(r * 0.7, -r * 2.1), Vector2(r * 1.55 + sway, -r * 1.9), Vector2(r * 1.25 + sway, -r * 1.6), Vector2(r * 1.55 + sway, -r * 1.3), Vector2(r * 0.7, -r * 1.35)])
	CreatureArt.shape(self, flag, trim.darkened(0.2), CreatureArt.OUTLINE, 2.0)
	# Its ground ring, like an elite's but in its trim color, and doubled
	draw_set_transform(Vector2(0, r * 0.9), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, r * 1.8, Color(trim, 0.16))
	draw_arc(Vector2.ZERO, r * 1.8, 0.0, TAU, 48, Color(trim, 0.9), 3.5)
	draw_arc(Vector2.ZERO, r * 2.1, 0.0, TAU, 48, Color(trim, 0.45), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	super._draw()
	# War helm: a dark iron cap with a crest (vector art only: it sits wrong on the hand-made sprites)
	var top := -r * 1.05
	if CreatureArt.sprite_override(type_id) == null:
		CreatureArt.shape(self, PackedVector2Array([Vector2(-r * 0.62, top + r * 0.32), Vector2(-r * 0.5, top - r * 0.12), Vector2(0, top - r * 0.3), Vector2(r * 0.5, top - r * 0.12), Vector2(r * 0.62, top + r * 0.32)]), Color("4a4652"), CreatureArt.OUTLINE, 2.0)
		CreatureArt.shape(self, PackedVector2Array([Vector2(-r * 0.08, top - r * 0.25), Vector2(0, top - r * 0.75), Vector2(r * 0.08, top - r * 0.25)]), trim, CreatureArt.OUTLINE, 1.5)
	# Name plate and HP bar
	var w := r * 3.4
	var by := minf(-r * 2.35 - 6.0, art_top - 12.0)
	draw_rect(Rect2(-w / 2.0 - 2.0, by - 2.0, w + 4.0, 10.0), CreatureArt.OUTLINE)
	draw_rect(Rect2(-w / 2.0, by, w * clampf(hp / max_hp, 0.0, 1.0), 6.0), trim if not enraged else Color("ff5a4a"))
	var font := ThemeDB.fallback_font
	var label := title_name
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string_outline(font, Vector2(-tw / 2.0, by - 6.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(-tw / 2.0, by - 6.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, trim.lightened(0.35))
