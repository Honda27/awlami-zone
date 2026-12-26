shader_type spatial;
// قماش الأكمام والأيدي — يستخدمه tools/make_arms.gd عند بناء models/char/arms.res.
// لون مسطّح، خشونة عالية، لمعة شبه معدومة: يبان قماش مش معدن.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(0.34, 0.36, 0.31, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.94;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.12;

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
	SPECULAR = specular_amount;
}
