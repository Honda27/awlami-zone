extends CanvasLayer
# ٢٩-١٢: Motion Blur بديل — مفيش في المحرك (PR مفتوح)، فبشيدر بوست-بروسيس على ColorRect.
# بيشتغل بس لما السرعة تعدي العتبة، عشان على الموبايل ميكلفش حاجة وقت الوقوف.

@export var threshold_speed := 8.0
@export var strength := 0.55
@export var max_blur := 0.02

var _rect: ColorRect
var _mat: ShaderMaterial
var _target: Node3D
var _last_pos := Vector3.ZERO
var _speed := 0.0

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 0.1) = 0.0;
uniform vec2 dir = vec2(1.0, 0.0);
void fragment() {
	if (blur_amount <= 0.0001) {
		COLOR = texture(screen_tex, SCREEN_UV);
	} else {
		vec3 acc = vec3(0.0);
		float wsum = 0.0;
		for (int i = -3; i <= 3; i++) {
			float w = 1.0 - abs(float(i)) / 4.0;
			acc += texture(screen_tex, SCREEN_UV + dir * blur_amount * float(i)).rgb * w;
			wsum += w;
		}
		COLOR = vec4(acc / wsum, 1.0);
	}
}
"""


func _ready() -> void:
	layer = 100
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	var sh := Shader.new(); sh.code = SHADER
	_mat.shader = sh
	_rect.material = _mat
	add_child(_rect)
	print("MBLUR on threshold=", threshold_speed, " strength=", strength)


func track(node: Node3D) -> void:
	_target = node
	if node != null:
		_last_pos = node.global_position


func _process(dt: float) -> void:
	if _target == null or dt <= 0.0:
		return
	var p := _target.global_position
	_speed = (p - _last_pos).length() / dt
	_last_pos = p
	var amt := 0.0
	if _speed > threshold_speed:
		amt = clampf((_speed - threshold_speed) / 40.0, 0.0, 1.0) * max_blur * strength
	var cur: float = float(_mat.get_shader_parameter("blur_amount") or 0.0)
	if absf(cur - amt) > 0.00005:
		_mat.set_shader_parameter("blur_amount", amt)
