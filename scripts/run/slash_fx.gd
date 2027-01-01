extends Node2D
## Test Lab's anime slash (slash_fx.gdshader) on a square that follows whoever swung it.

const SHADER := preload("res://scripts/run/slash_fx.gdshader")
const DURATION := 0.36

var follow: Node2D
var reach := 90.0
var facing := 0.0
var arc := 2.4
var color := Color("d8434e")
var t := 0.0


func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("half_size", _half())
	mat.set_shader_parameter("reach", reach)
	mat.set_shader_parameter("facing", facing)
	mat.set_shader_parameter("arc", arc)
	mat.set_shader_parameter("sweep", 0.7)
	mat.set_shader_parameter("tint", Color(color, 1.0))
	material = mat


func _half() -> float:
	return ceilf(reach * 1.75) + 8.0


func _process(delta: float) -> void:
	t += delta
	if t >= DURATION:
		queue_free()
		return
	if is_instance_valid(follow):
		position = (follow.position + follow.hand()).round()
	(material as ShaderMaterial).set_shader_parameter("t", floorf(t * 20.0) / 20.0 / DURATION)  # held frames


func _draw() -> void:
	var h := _half()
	draw_rect(Rect2(-h, -h, h * 2.0, h * 2.0), Color.WHITE)
