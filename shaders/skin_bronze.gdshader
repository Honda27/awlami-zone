shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D norm_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_normal = true;
uniform bool use_orm = true;
uniform vec3 skin_lit : source_color = vec3(0.80, 0.61, 0.34);
uniform vec3 skin_dark : source_color = vec3(0.26, 0.17, 0.10);
uniform float mask_lo = 0.05;
uniform float mask_hi = 0.20;
// 28-12 (وكيل الأصول): ألوان قابلة للتغيير من غير ملف جديد — نفس الموديل دهبي/فضي/أسود.
uniform vec4 skin_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 cloth_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float skin_gain : hint_range(0.2, 5.0) = 1.0;

void fragment() {
	vec4 t = texture(base_tex, UV);
	vec3 c = t.rgb;
	float blue_dom = c.b - max(c.r, c.g);
	float m = smoothstep(mask_lo, mask_hi, blue_dom);
	float lum = clamp(dot(c, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
	vec3 bronze = mix(skin_dark, skin_lit, lum);
	// التصبغ: نفس سطوع البكسل × لون الواجهة، والهدوم بلونها.
	bronze = clamp(lum * skin_gain, 0.0, 1.0) * skin_tint.rgb;
	ALBEDO = mix(c, bronze, m) * cloth_tint.rgb;
	if (use_orm) {
		vec4 o = texture(orm_tex, UV);
		ROUGHNESS = clamp(o.g, 0.25, 1.0);
		METALLIC = o.b;
		AO = o.r;
		AO_LIGHT_AFFECT = 0.0;
	} else {
		ROUGHNESS = mix(0.80, 0.62, m);
		METALLIC = 0.0;
		ALBEDO *= 0.78;
	}
	if (use_normal) {
		NORMAL_MAP = texture(norm_tex, UV).rgb;
	}
}
