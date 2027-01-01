extends RefCounted
## Test Lab's anime look: materials for anime_fx.gdshader, and the two-layer projectile sprites.

const SHADER := preload("res://scripts/run/anime_fx.gdshader")
const RING := 0
const BOOM := 1
const SPARK := 2
const LINE := 3
const ZONE := 4
const CRACK := 5
const HIT := 6
const SMOKE := 7
const TOXIC := 8
const FIRE := 9
const ICE := 10
const WARN := 11

# shape id (projectile.gd) -> [tint layer, core layer, the projectile radius they were drawn for]
const SHOTS := {
	0: [preload("res://assets/weapons/shots/orb_tint.png"), preload("res://assets/weapons/shots/orb_core.png"), 6.0],
	1: [preload("res://assets/weapons/shots/shard_tint.png"), preload("res://assets/weapons/shots/shard_core.png"), 5.0],
	2: [preload("res://assets/weapons/shots/ball_tint.png"), preload("res://assets/weapons/shots/ball_core.png"), 7.0],
	3: [preload("res://assets/weapons/shots/flask_tint.png"), preload("res://assets/weapons/shots/flask_core.png"), 7.0],
	4: [preload("res://assets/weapons/shots/crescent_tint.png"), preload("res://assets/weapons/shots/crescent_core.png"), 24.0],
	5: [preload("res://assets/weapons/shots/bullet_tint.png"), preload("res://assets/weapons/shots/bullet_core.png"), 4.0],
	6: [preload("res://assets/weapons/shots/shell_tint.png"), preload("res://assets/weapons/shots/shell_core.png"), 7.0],
}


static func material(mode: int, color: Color, radius: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("mode", mode)
	mat.set_shader_parameter("tint", Color(color, 1.0))
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("seed", randf() * 6.28)
	return mat


## Draws a projectile flying along +x in the node's own coordinates, centred on its hit circle.
static func draw_shot(ci: CanvasItem, shape: int, radius: float, color: Color) -> void:
	var s: Array = SHOTS.get(shape, SHOTS[0])
	var tex: Texture2D = s[0]
	var k := maxf(0.75, snappedf(radius / float(s[2]), 0.25))  # whole-ish steps keep the pixels even
	var size := tex.get_size() * k
	var head := minf(size.x / 2.0, 9.0 * k)
	if shape in [0, 1, 5]:
		size.x *= 1.8  # smeared along the flight
		head *= 1.8
	var rect := Rect2(Vector2(head - size.x, -size.y / 2.0), size)
	if shape == 2 or shape == 3:
		rect.position.x = -size.x / 2.0
	ci.draw_texture_rect(tex, rect, false, color)
	ci.draw_texture_rect(s[1], rect, false)
