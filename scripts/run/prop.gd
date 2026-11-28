extends "res://scripts/run/enemy.gd"
## A destructible prop (crate, urn, crystal cluster). It lives in World's enemy list so
## every weapon can hit it, but it never moves, never hurts the player and weapons don't
## aim at it. When broken, World rolls its loot from GameData.PROPS.

func setup_prop(w, id: String, hp_mult: float) -> void:
	world = w
	type_id = id
	is_prop = true
	custom_move = true
	knock_mult = 0.0
	var d: Dictionary = GameData.PROPS[id]
	max_hp = float(d["hp"]) * hp_mult
	hp = max_hp
	radius = d["radius"]
	xp = 0
	damage = 0.0
	speed = 0.0


func _draw() -> void:
	var white := flash > 0.0
	var r := radius
	draw_set_transform(Vector2(0, r * 0.8), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, r * 1.05, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	match type_id:
		"crate":
			var wood := Color.WHITE if white else Color("9a6a3a")
			var rect := Rect2(-r, -r, r * 2.0, r * 2.0)
			draw_rect(rect, wood)
			draw_rect(rect, wood.darkened(0.45), false, 2.0)
			draw_line(Vector2(-r, -r), Vector2(r, r), wood.darkened(0.35), 2.5)
			draw_line(Vector2(-r, r * 0.33), Vector2(r, r * 0.33), wood.darkened(0.25), 1.5)
			draw_line(Vector2(-r, -r * 0.33), Vector2(r, -r * 0.33), wood.darkened(0.25), 1.5)
		"urn":
			var clay := Color.WHITE if white else Color("c0703f")
			draw_circle(Vector2(0, r * 0.15), r, clay)
			draw_rect(Rect2(-r * 0.45, -r * 1.15, r * 0.9, r * 0.6), clay.darkened(0.15))
			draw_rect(Rect2(-r * 0.6, -r * 1.25, r * 1.2, r * 0.22), clay.darkened(0.3))
			draw_arc(Vector2(0, r * 0.15), r * 0.65, 0.3, PI - 0.3, 12, Color("e8c07a"), 2.0)
		"cluster":
			var shard := Color.WHITE if white else Color("ff8ee6")
			for s in [[-r * 0.5, r * 0.7, 0.55], [r * 0.45, r * 0.8, 0.6], [0.0, r * 1.25, 0.75]]:
				var x: float = s[0]
				var h: float = s[1]
				var wdt: float = r * s[2] * 0.55
				var pts := PackedVector2Array([Vector2(x - wdt, r * 0.5), Vector2(x - wdt, r * 0.5 - h * 0.7), Vector2(x, r * 0.5 - h * 1.1), Vector2(x + wdt, r * 0.5 - h * 0.7), Vector2(x + wdt, r * 0.5)])
				draw_colored_polygon(pts, shard)
				draw_polyline(pts + PackedVector2Array([pts[0]]), shard.lightened(0.5), 1.5)
			draw_rect(Rect2(-r, r * 0.4, r * 2.0, r * 0.35), Color("4a4458"))
	if hp < max_hp:
		var w := r * 2.0
		draw_rect(Rect2(-w / 2.0, -r - 12.0, w, 4.0), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-w / 2.0, -r - 12.0, w * clampf(hp / max_hp, 0.0, 1.0), 4.0), Color("e8c07a"))
