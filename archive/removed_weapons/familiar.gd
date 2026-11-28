extends "res://scripts/run/weapons/weapon.gd"
## Spirit Familiar: spirits hover around you and dart at nearby enemies, then return.
## Traits: pack/giant, chill/leech, chain/explode, guard/hunt, possess/wisp.

const COLOR := Color("9ff0ff")
const POSSESSED_COLOR := Color("b8ff9c")
const MAX_SPIRITS := 30

var spirits: Array = []  # {pos, target, cd, state: idle|dash|hover|return, bounces, temp (-1 = permanent)}
var clock := 0.0
var hit_count := 0
var wisp_t := 5.0


func _desired_count() -> int:
	if has("giant"):
		return 1
	return count() + (2 if has("pack") else 0)


func _spirit_damage() -> float:
	if has("giant"):
		return dmg() * count() * 1.2
	return dmg() * (0.7 if has("pack") else 1.0)


func _range() -> float:
	if has("guard"):
		return 170.0
	return 700.0 if has("hunt") else 350.0


func _attack_cd() -> float:
	return cooldown() * (0.5 if has("guard") else 1.0)


func _new_spirit(pos: Vector2, temp: float) -> Dictionary:
	return {"pos": pos, "target": null, "cd": randf() * 0.4, "state": "idle", "bounces": 0, "temp": temp}


func _sync_count() -> void:
	var permanent := 0
	for s in spirits:
		if s["temp"] < 0.0:
			permanent += 1
	var want := _desired_count()
	while permanent < want:
		spirits.append(_new_spirit(player.position, -1.0))
		permanent += 1
	while permanent > want:
		for i in spirits.size():
			if spirits[i]["temp"] < 0.0:
				spirits.remove_at(i)
				break
		permanent -= 1


func _physics_process(delta: float) -> void:
	clock += delta
	_sync_count()
	var speed := float(stats["speed"]) * float(player.stats["proj_speed"])
	var n := spirits.size()
	for i in range(n - 1, -1, -1):
		var s: Dictionary = spirits[i]
		if s["temp"] >= 0.0:
			s["temp"] -= delta
			if s["temp"] <= 0.0:
				spirits.remove_at(i)
				continue
		s["cd"] -= delta
		match s["state"]:
			"idle":
				var home: Vector2 = player.position + Vector2.from_angle(clock * 1.5 + i * TAU / maxi(1, n)) * 42.0
				s["pos"] = s["pos"].lerp(home, minf(1.0, 8.0 * delta))
				if s["cd"] <= 0.0:
					var from: Vector2 = player.position if has("guard") else s["pos"]
					var target = world.nearest_enemy(from, _range())
					if target != null:
						s["target"] = target
						s["state"] = "dash"
						s["bounces"] = 2 if has("chain") else 0
			"dash":
				var target = s["target"]
				if target == null or not is_instance_valid(target) or target.dead:
					s["state"] = "return"
					continue
				var to: Vector2 = target.position - s["pos"]
				if to.length() <= speed * delta + target.radius:
					_spirit_hit(s, target)
				else:
					s["pos"] += to.normalized() * speed * delta
			"hover":
				# Linger where it struck; chain into the next nearby enemy instead of flying home.
				if s["cd"] <= 0.0:
					var from: Vector2 = player.position if has("guard") else s["pos"]
					var target = world.nearest_enemy(from, _range() if has("guard") else 250.0)
					if target != null:
						s["target"] = target
						s["state"] = "dash"
						s["bounces"] = 2 if has("chain") else 0
					else:
						s["state"] = "return"
				elif s["pos"].distance_to(player.position) > _range() + 100.0:
					s["state"] = "return"
			"return":
				var back: Vector2 = player.position - s["pos"]
				if back.length() < 45.0:
					s["state"] = "idle"
				else:
					s["pos"] += back.normalized() * speed * delta
	if has("wisp"):
		wisp_t -= delta
		if wisp_t <= 0.0:
			wisp_t = 5.0
			for i in 8:
				var p = spawn_projectile(player.position, Vector2.from_angle(TAU * i / 8.0) * 300.0, dmg() * 0.8, 1, 2.5, 6.0 * area(), COLOR, 0)
				p.homing = 6.0
	queue_redraw()


func _spirit_hit(s: Dictionary, e) -> void:
	var amount := _spirit_damage()
	if has("hunt") and (e.elite or e.is_boss):
		amount *= 1.4
	Sfx.play("spirit")
	deal(e, amount, (e.position - s["pos"]).normalized() * 150.0)
	if has("giant") or has("explode"):
		var r := 50.0 * area() * (1.4 if has("giant") else 1.0)
		world.spawn_effect("ring", e.position, COLOR, r, 0.25)
		aoe(e.position, r, amount * 0.5)
	s["cd"] = _attack_cd()
	if s["bounces"] > 0:
		s["bounces"] -= 1
		for other in enemies_near(e.position, 200.0):
			if other != e:
				s["target"] = other
				return
	s["state"] = "hover"


func deal(e, amount: float, kb: Vector2 = Vector2.ZERO) -> void:
	e.take_damage(amount, kb)
	if has("chill"):
		e.apply_slow(0.5, 1.5)
	if has("leech"):
		hit_count += 1
		if hit_count % 10 == 0:
			player.heal(3.0)
	if has("possess") and e.dead and spirits.size() < MAX_SPIRITS:
		spirits.append(_new_spirit(e.position, 5.0))


func _draw() -> void:
	var size := 8.0 * (2.2 if has("giant") else 1.0)
	for s in spirits:
		var local: Vector2 = s["pos"] - player.position
		var temp: bool = s["temp"] >= 0.0
		var col := POSSESSED_COLOR if temp else COLOR
		var r := size * (0.75 if temp else 1.0)
		var bob := sin(clock * 6.0 + local.x * 0.05) * 2.0
		local.y += bob
		draw_circle(local, r * 1.9, Color(col, 0.18))
		draw_colored_polygon(PackedVector2Array([local + Vector2(-r * 0.8, 0), local + Vector2(r * 0.8, 0), local + Vector2(0, r * 1.9)]), Color(col, 0.6))
		draw_circle(local, r, col)
		draw_circle(local + Vector2(-r * 0.35, -r * 0.15), r * 0.18, Color(0.1, 0.15, 0.25))
		draw_circle(local + Vector2(r * 0.35, -r * 0.15), r * 0.18, Color(0.1, 0.15, 0.25))
