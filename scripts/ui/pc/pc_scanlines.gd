extends Control
## Every third pixel row a little darker, over the whole desktop (theme T1).

var darkness := 0.14  # set before it enters the tree

const CODE := "shader_type canvas_item;
uniform float darkness;
void fragment() {
	COLOR = vec4(0.0, 0.0, 0.0, mod(floor(FRAGCOORD.y), 3.0) < 1.0 ? darkness : 0.0);
}"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = CODE
	material = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("darkness", darkness)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
