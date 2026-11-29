extends Node2D
## A single enemy. Movement and contact damage are driven by World for performance;
## this node holds stats, takes damage and draws itself.

var world
var type_id := ""
var hp := 10.0
var max_hp := 10.0
var speed := 60.0
var damage := 5.0
var radius := 10.0
var xp := 1
var color := Color.WHITE
var elite := false
var is_boss := false
var is_prop := false  # destructible object: takes hits and weapons aim at it, but never moves or attacks
var custom_move := false  # true = this enemy moves itself; World only handles contact damage
var knock_mult := 1.0
var dead := false
var knock := Vector2.ZERO
var flash := 0.0
# Status effects applied by weapon traits
var slow_t := 0.0
var slow_amount := 0.0
var dot_t := 0.0
var dot_dps := 0.0
var dot_tick := 0.5
var death_burst: Dictionary = {}  # {"damage", "radius", "color", "source"}: explode when killed
var dot_source = null   # weapon whose burn / poison is ticking (credited for its damage)
var dot_kind := ""      # "burn", "poison" or "bleed" while dot_t > 0 (relics boost each separately)
var dot_spread: Dictionary = {}  # {"weapon", "color", "strength"}: dying while it burns spreads it
var vuln_t := 0.0       # vulnerability: takes (1 + vuln_amount)x damage while active
var vuln_amount := 0.0
var stun_t := 0.0       # stunned: can't move or deal contact damage
var weaken_t := 0.0     # weakened (Tactical Grenades): deals (1 - weaken_amount)x damage
var weaken_amount := 0.0
var shape := "slime"    # which drawing to use (see GameData.ENEMIES)
var glow := false       # molten cracks (Emberfall enemies)
var frost := false      # icy sheen and pale eyes (Frostveil enemies)
# Combat ability (GameData.ENEMY_ABILITIES), driven by World through ability_tick()
const ShotScript = preload("res://scripts/run/enemy_bullet.gd")
var ability := ""
var ab: Dictionary = {}
var ab_cd := 0.0
var ab_state := ""      # "", "windup", "dash", "fade", "leap"
var ab_t := 0.0
var ab_dir := Vector2.RIGHT
var ab_from := Vector2.ZERO
var ab_to := Vector2.ZERO
var ab_vel := Vector2.ZERO  # movement while an ability is running (replaces walking)
var ab_trail_t := 0.0
var mini := false       # a small slime from a split: doesn't split again, drops no XP
var champion := false   # Champion Hunt event: a much tougher, faster-acting version
var event_site = null   # the map event this enemy belongs to (champions, nests)


func setup(w, id: String, hp_mult: float, is_elite: bool) -> void:
	world = w
	type_id = id
	elite = is_elite
	var d: Dictionary = GameData.ENEMIES[id]
	max_hp = float(d["hp"]) * hp_mult
	speed = d["speed"]
	damage = float(d["damage"]) * float(w.stage.get("damage_mult", 1.0))
	radius = d["radius"]
	xp = d["xp"]
	color = d["color"]
	shape = d.get("shape", "slime")
	glow = d.get("glow", false)
	frost = d.get("frost", false)
	ability = d.get("ability", "")
	if ability != "":
		ab = GameData.ENEMY_ABILITIES[ability]
		ab_cd = randf_range(1.0, float(ab.get("cooldown", 3.0)))  # stagger the first use
	if elite:
		max_hp *= 14.0
		radius *= 1.7
		damage *= 1.5
		speed *= 0.9
		xp *= 10
		knock_mult = 0.2
	hp = max_hp


## Turns this enemy into an event champion: bigger, much tougher, hits harder and uses its
## ability twice as often (with an elite's spread shots).
func make_champion(hp_k: float, dmg_k: float) -> void:
	champion = true
	# Even a champion bat must be a real fight: HP counts at least a 30 HP base enemy.
	max_hp = maxf(max_hp, 30.0 * world._hp_mult()) * hp_k
	hp = max_hp
	radius *= 1.55
	damage *= dmg_k
	speed *= 1.1
	knock_mult = 0.25
	xp *= 8
	ab_cd = randf_range(0.5, 1.5)
	queue_redraw()


func _ready() -> void:
	set_process(false)


## All player damage lands here. Rolls the player's crit chance unless can_crit is false
## (damage-over-time ticks don't crit).
func take_damage(amount: float, kb: Vector2 = Vector2.ZERO, can_crit: bool = true) -> void:
	if dead:
		return
	var crit := false
	if can_crit and world.player != null and randf() < float(world.player.stats["crit_chance"]):
		amount *= float(world.player.stats["crit_damage"])
		crit = true
	if vuln_t > 0.0:
		amount *= 1.0 + vuln_amount
	var dealt := minf(amount, maxf(hp, 0.0))
	world.damage_dealt += dealt
	hp -= amount
	flash = 0.08
	Sfx.play("crit" if crit else "hit")
	knock += kb * knock_mult
	world.spawn_damage_number(position, amount, crit)
	set_process(true)
	queue_redraw()
	if hp <= 0.0:
		dead = true
		visible = false
	var src = world.dmg_source
	if src != null and is_instance_valid(src):
		src.credit(dealt, amount, self)
	if crit and not dead and src != null and is_instance_valid(src) and src.has_method("on_crit"):
		src.on_crit(self, amount)  # Searing Rounds (ring unique)
	if dead:
		world.on_enemy_killed(self)
	elif dot_t > 0.0 and dot_kind == "poison" and hp < max_hp * GameData.POISON_CLOUD_HP:
		world.maybe_poison_cloud(self)  # Plague Censer: a wandering cloud bursts out of it


func apply_slow(amount: float, duration: float) -> void:
	if dead or world.status_blocked:
		return
	if is_boss:
		amount *= 0.5
	var was_slowed := slow_t > 0.0
	slow_amount = maxf(slow_amount if was_slowed else 0.0, amount)
	slow_t = maxf(slow_t, duration)
	if not was_slowed:
		queue_redraw()


## Damage over time: "burn", "poison" or "bleed" (dot_kind). One slot: the stronger effect
## takes it over (its kind and source), and the longer time left is kept.
func apply_dot(dps: float, duration: float, kind: String = "burn") -> void:
	if dead or world.status_blocked:
		return
	var was_burning := dot_t > 0.0
	if not was_burning or dps >= dot_dps:
		dot_source = world.dmg_source
		if dot_kind != kind:
			queue_redraw()  # the tint follows the kind
		dot_kind = kind
	dot_dps = maxf(dot_dps if was_burning else 0.0, dps)
	dot_t = maxf(dot_t, duration)
	if not was_burning:
		queue_redraw()


func apply_vuln(amount: float, duration: float) -> void:
	if dead or world.status_blocked:
		return
	var was := vuln_t > 0.0
	vuln_amount = maxf(vuln_amount if was else 0.0, amount)
	vuln_t = maxf(vuln_t, duration)
	if not was:
		queue_redraw()


## Weaken: the enemy's touch and shots deal less damage. Bosses shrug off half of it.
func apply_weaken(amount: float, duration: float) -> void:
	if dead or is_prop or world.status_blocked:
		return
	if is_boss:
		amount *= 0.5
	var was := weaken_t > 0.0
	weaken_amount = minf(0.8, maxf(weaken_amount if was else 0.0, amount))
	weaken_t = maxf(weaken_t, duration)
	if not was:
		queue_redraw()


func is_weakened() -> bool:
	return weaken_t > 0.0


## Damage this enemy deals right now (contact and shots), after Weaken.
func hit_damage() -> float:
	return damage * (1.0 - weaken_amount if weaken_t > 0.0 else 1.0)


## Stuns: the enemy stops and can't hurt you by touch. Elites shrug off half, bosses 75%.
func apply_stun(duration: float) -> void:
	if dead or is_prop or world.status_blocked:
		return
	if world.player != null:  # Stun Duration (helmets): before the elite / boss reduction
		duration *= float(world.player.stats.get("stun", 1.0))
	if is_boss:
		duration *= 0.25
	elif elite or champion:
		duration *= 0.5
	var was := stun_t > 0.0
	stun_t = maxf(stun_t, duration)
	if not was:
		queue_redraw()


func is_stunned() -> bool:
	return stun_t > 0.0


## Contact damage is off while stunned, mid-leap (in the air) or faded out mid-blink.
func can_touch() -> bool:
	return stun_t <= 0.0 and ab_state != "leap" and ab_state != "fade"


# --- Abilities ------------------------------------------------------------------------

## Called by World each frame before moving this enemy. Returns true while an ability is
## controlling movement; World then moves the enemy by ab_vel instead of walking it.
func ability_tick(delta: float, to_p: Vector2, d: float) -> bool:
	if ab.is_empty() or ab["kind"] == "split":
		return false
	if stun_t > 0.0:
		if ab_state != "":
			_end_ability()  # a stun interrupts it
		return false
	ab_vel = Vector2.ZERO
	match ab_state:
		"":
			ab_cd -= delta
			if ab_cd > 0.0:
				return false
			var r: Array = ab["range"]
			if d < float(r[0]) or d > float(r[1]):
				ab_cd = 0.4  # out of range: check again shortly
				return false
			_begin(to_p)
			return true
		"windup":
			ab_t -= delta
			queue_redraw()
			if ab_t <= 0.0:
				_release(to_p)
			return true
		"dash":
			ab_t -= delta
			ab_vel = ab_dir * float(ab["speed"])
			if ab.has("lava_dps"):
				ab_trail_t -= delta
				if ab_trail_t <= 0.0:
					ab_trail_t = 0.08
					world.spawn_hazard(position, radius * 1.3, 0.0, 0.0, damage * float(ab["lava_dps"]), float(ab["lava_time"]))
			elif ab.has("frost_trail"):
				ab_trail_t -= delta
				if ab_trail_t <= 0.0:
					ab_trail_t = 0.08
					world.spawn_hazard(position, radius * 1.4, 0.0, 0.0, 0.0, float(ab["trail_time"]), GameData.CHILL_COLOR, float(ab["frost_trail"]))
			if ab_t <= 0.0:
				_end_ability()
			return true
		"fade":
			ab_t -= delta
			modulate.a = clampf(ab_t / float(ab["windup"]), 0.0, 1.0)
			if ab_t <= 0.0:
				_blink_arrive()
			return true
		"leap":
			ab_t -= delta
			var k := clampf(1.0 - ab_t / float(ab["time"]), 0.0, 1.0)
			position = ab_from.lerp(ab_to, k)
			scale = Vector2.ONE * (1.0 + 0.45 * sin(k * PI))  # rises and falls
			if ab_t <= 0.0:
				_end_ability()
			return true
	return false


func _begin(to_p: Vector2) -> void:
	world.ability_uses[ability] = int(world.ability_uses.get(ability, 0)) + 1
	ab_dir = to_p.normalized() if to_p != Vector2.ZERO else Vector2.RIGHT
	match ab["kind"]:
		"dash", "shoot":
			ab_state = "windup"
			ab_t = float(ab["windup"])
			Sfx.play("enemy_charge" if ab.get("lane", false) else "enemy_windup")
		"blink":
			ab_state = "fade"
			ab_t = float(ab["windup"])
			Sfx.play("blink")
		"leap":
			ab_state = "windup"
			ab_t = float(ab["windup"])
			ab_to = world.player.position
			# The landing spot is marked right away and strikes as the leap lands.
			world.spawn_hazard(ab_to, float(ab["radius"]) * (1.4 if elite or champion else 1.0), ab_t + float(ab["time"]), damage * float(ab["damage"]), 0.0, 0.0, ab["color"])
			Sfx.play("enemy_windup")
	queue_redraw()


func _release(to_p: Vector2) -> void:
	match ab["kind"]:
		"dash":
			ab_state = "dash"
			ab_t = float(ab["time"])
			ab_trail_t = 0.0
			Sfx.play("swoop" if not ab.get("lane", false) else "enemy_dash")
		"shoot":
			var aim := to_p.normalized() if to_p != Vector2.ZERO else ab_dir
			if elite or champion:  # elites and champions throw a spread of 3
				for a in [-0.25, 0.0, 0.25]:
					_ab_shoot(aim.rotated(a), float(ab["speed"]), float(ab["damage"]))
			else:
				_ab_shoot(aim, float(ab["speed"]), float(ab["damage"]))
			Sfx.play("enemy_throw")
			_end_ability()
		"leap":
			ab_state = "leap"
			ab_t = float(ab["time"])
			ab_from = position
			Sfx.play("whoosh")


func _ab_shoot(dir: Vector2, spd: float, dmg_mult: float) -> void:
	if world.enemy_bullets.size() >= GameData.ENEMY_SHOT_CAP:
		return
	var b = ShotScript.new()
	b.setup(world, position + dir * radius, dir * spd, hit_damage() * dmg_mult, ab["color"])
	b.radius = 7.0 if elite or champion else 5.0
	if ab.has("chill"):
		b.chill = Vector2(float(ab["chill"][0]), float(ab["chill"][1]))
	world.add_projectile(b)


func _blink_arrive() -> void:
	var near: Array = ab["near"]
	world.spawn_effect("ring", position, ab["color"], radius * 2.0, 0.3)
	position = world.player.position + Vector2.from_angle(randf() * TAU) * randf_range(float(near[0]), float(near[1]))
	world.spawn_effect("ring", position, ab["color"], radius * 2.5, 0.35)
	if ab.has("burst"):
		var n: int = int(ab["burst"]) + (4 if elite or champion else 0)
		var off := randf() * TAU
		for i in n:
			_ab_shoot(Vector2.from_angle(off + TAU * i / n), float(ab["speed"]), float(ab["damage"]))
		Sfx.play("enemy_throw")
	_end_ability()


func _end_ability() -> void:
	ab_state = ""
	ab_cd = float(ab.get("cooldown", 3.0)) * (0.5 if champion else 0.7 if elite else 1.0) * randf_range(0.85, 1.15)
	modulate.a = 1.0
	scale = Vector2.ONE
	queue_redraw()


func move_mult() -> float:
	if stun_t > 0.0:
		return 0.0
	return 1.0 - slow_amount if slow_t > 0.0 else 1.0


## Called by World every physics frame.
func status_tick(delta: float) -> void:
	if stun_t > 0.0:
		stun_t -= delta
		if stun_t <= 0.0:
			queue_redraw()
	if vuln_t > 0.0:
		vuln_t -= delta
		if vuln_t <= 0.0:
			queue_redraw()
	if weaken_t > 0.0:
		weaken_t -= delta
		if weaken_t <= 0.0:
			weaken_amount = 0.0
			queue_redraw()
	if slow_t > 0.0:
		slow_t -= delta
		if slow_t <= 0.0:
			queue_redraw()
	if dot_t > 0.0:
		dot_t -= delta
		dot_tick -= delta
		if dot_tick <= 0.0:
			dot_tick = 0.5
			var prev = world.dmg_source
			world.dmg_source = dot_source if is_instance_valid(dot_source) else null
			take_damage(dot_dps * 0.5, Vector2.ZERO, false)
			if dot_kind == "burn" and world.player != null and randf() < float(world.player.stats["burn_spread"]):
				world.burn_spread_tick(self)  # Ember Brazier: the flames leap to a neighbour
			world.dmg_source = prev
		if dot_t <= 0.0 and not dead:
			dot_dps = 0.0
			dot_spread = {}
			dot_kind = ""
			queue_redraw()


func status_tint(c: Color) -> Color:
	if flash > 0.0:
		return c
	if stun_t > 0.0:
		return c.lerp(Color("ffe066"), 0.4)
	if slow_t > 0.0:
		return c.lerp(Color("9fdcff"), 0.45)
	if dot_t > 0.0:
		return c.lerp(GameData.DOT_COLORS.get(dot_kind, Color("ff6a3d")), 0.35)
	if vuln_t > 0.0:
		return c.lerp(Color("c58cff"), 0.4)
	if weaken_t > 0.0:
		return c.lerp(Color("9aa86a"), 0.45)
	return c


func _process(delta: float) -> void:
	flash -= delta
	if flash <= 0.0:
		set_process(false)
		queue_redraw()


func _draw() -> void:
	var c := status_tint(Color.WHITE if flash > 0.0 else color)
	var dark := color.darkened(0.5)
	var r := radius
	# Ability telegraphs: a danger lane before a charge, a tightening ring before other moves
	if ab_state == "windup":
		var k := 1.0 - ab_t / maxf(float(ab["windup"]), 0.01)
		var tc: Color = ab["color"]
		if ab.get("lane", false):
			var lane := ab_dir * float(ab["speed"]) * float(ab["time"])
			draw_line(Vector2.ZERO, lane, Color(tc, 0.12 + 0.22 * k), r * 2.0)
			draw_line(Vector2.ZERO, lane, Color(tc.lightened(0.3), 0.75), 2.0)
		else:
			draw_arc(Vector2.ZERO, r + 4.0 + 10.0 * (1.0 - k), 0.0, TAU, 24, Color(tc, 0.35 + 0.6 * k), 2.5)
	# Shadow
	draw_set_transform(Vector2(0, r * 0.85), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	match shape:
		"bat":
			var wing := PackedVector2Array([Vector2(-r * 0.3, -r * 0.2), Vector2(-r * 2.1, -r * 0.9), Vector2(-r * 1.5, r * 0.5)])
			draw_colored_polygon(wing, c.darkened(0.25))
			var wing_r := PackedVector2Array([Vector2(r * 0.3, -r * 0.2), Vector2(r * 1.5, r * 0.5), Vector2(r * 2.1, -r * 0.9)])
			draw_colored_polygon(wing_r, c.darkened(0.25))
		"brute":
			draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.7, -r * 0.5), Vector2(-r * 0.9, -r * 1.4), Vector2(-r * 0.3, -r * 0.8)]), Color("efe3c8"))
			draw_colored_polygon(PackedVector2Array([Vector2(r * 0.7, -r * 0.5), Vector2(r * 0.3, -r * 0.8), Vector2(r * 0.9, -r * 1.4)]), Color("efe3c8"))
		"wraith":
			draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.8, 0), Vector2(r * 0.8, 0), Vector2(r * 0.3, r * 1.8), Vector2(0, r * 1.2), Vector2(-r * 0.4, r * 1.9)]), Color(c, 0.7))

	draw_circle(Vector2.ZERO, r, c)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, dark, 2.0)
	if glow and flash <= 0.0:  # molten cracks
		var hot := Color("ffcf5a")
		draw_polyline(PackedVector2Array([Vector2(-r * 0.7, r * 0.2), Vector2(-r * 0.3, r * 0.45), Vector2(0, r * 0.25), Vector2(r * 0.35, r * 0.55)]), hot, maxf(1.5, r * 0.1))
		draw_polyline(PackedVector2Array([Vector2(r * 0.55, -r * 0.55), Vector2(r * 0.3, -r * 0.35)]), hot, maxf(1.2, r * 0.08))
	if frost and flash <= 0.0:  # icy sheen and a few frost crystals on top
		draw_arc(Vector2.ZERO, r * 0.72, PI * 1.1, PI * 1.55, 10, Color(1, 1, 1, 0.55), maxf(1.5, r * 0.12))
		for k in 3:
			var cp := Vector2((k - 1) * r * 0.42, -r * (0.95 if k == 1 else 0.82))
			var s := maxf(2.0, r * (0.22 if k == 1 else 0.16))
			draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -s * 1.6), cp + Vector2(s * 0.5, 0), cp + Vector2(-s * 0.5, 0)]), Color("e8fbff"))

	# Eyes
	if shape == "skeleton":
		draw_circle(Vector2(-r * 0.35, -r * 0.1), r * 0.25, Color(0.1, 0.08, 0.1))
		draw_circle(Vector2(r * 0.35, -r * 0.1), r * 0.25, Color(0.1, 0.08, 0.1))
		draw_rect(Rect2(-r * 0.3, r * 0.35, r * 0.6, r * 0.12), Color(0.2, 0.18, 0.18))
		if type_id == "ash_knight":  # glowing visor slit instead of a jaw
			draw_rect(Rect2(-r * 0.55, -r * 0.2, r * 1.1, r * 0.18), Color("ff7a3d"))
		elif frost:  # cold blue sparks in the sockets
			draw_circle(Vector2(-r * 0.35, -r * 0.1), r * 0.1, GameData.CHILL_COLOR)
			draw_circle(Vector2(r * 0.35, -r * 0.1), r * 0.1, GameData.CHILL_COLOR)
	else:
		var eye := Color("ff3b3b") if shape in ["brute", "wraith"] else Color.WHITE
		if glow or type_id in ["imp", "flame_wraith"]:
			eye = Color("fff1a8")
		elif frost:
			eye = Color("2a6fa8")  # deep blue, so the eyes read against pale ice bodies
		draw_circle(Vector2(-r * 0.32, -r * 0.15), r * 0.18, eye)
		draw_circle(Vector2(r * 0.32, -r * 0.15), r * 0.18, eye)
		if eye == Color.WHITE:
			draw_circle(Vector2(-r * 0.32, -r * 0.1), r * 0.08, Color.BLACK)
			draw_circle(Vector2(r * 0.32, -r * 0.1), r * 0.08, Color.BLACK)

	if stun_t > 0.0:  # dizzy stars over the head
		for i in 3:
			var sp := Vector2((i - 1) * r * 0.6, -r - 6.0 - (4.0 if i == 1 else 0.0))
			var s := maxf(2.5, r * 0.22)
			draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -s), sp + Vector2(s * 0.3, -s * 0.3), sp + Vector2(s, 0), sp + Vector2(s * 0.3, s * 0.3), sp + Vector2(0, s), sp + Vector2(-s * 0.3, s * 0.3), sp + Vector2(-s, 0), sp + Vector2(-s * 0.3, -s * 0.3)]), Color("ffe066"))
	if elite:
		draw_arc(Vector2.ZERO, r + 5.0, 0.0, TAU, 40, Color("ffd36b"), 3.0)
		var w := r * 2.2
		draw_rect(Rect2(-w / 2.0, -r - 14.0, w, 5.0), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w / 2.0, -r - 14.0, w * clampf(hp / max_hp, 0.0, 1.0), 5.0), Color("ffd36b"))
	if champion:
		var cc: Color = GameData.EVENTS["champions"]["color"]
		# Spiked aura ring and a crown, plus a health bar
		draw_arc(Vector2.ZERO, r + 6.0, 0.0, TAU, 40, Color(cc, 0.9), 3.0)
		for i in 8:
			var a := TAU * i / 8.0
			draw_line(Vector2.from_angle(a) * (r + 7.0), Vector2.from_angle(a) * (r + 13.0), cc, 2.5)
		var top := -r - 8.0
		draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.5, top), Vector2(-r * 0.55, top - r * 0.45), Vector2(-r * 0.25, top - r * 0.2),
			Vector2(0, top - r * 0.6), Vector2(r * 0.25, top - r * 0.2), Vector2(r * 0.55, top - r * 0.45), Vector2(r * 0.5, top)]), cc)
		var w := r * 2.4
		var by := -r - 22.0 - r * 0.6
		draw_rect(Rect2(-w / 2.0, by, w, 5.0), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w / 2.0, by, w * clampf(hp / max_hp, 0.0, 1.0), 5.0), cc)
