shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// أرضية أولامي زون — 4 طبقات (عشب · تراب · صخر · رمل) + تفصيلة قريبة (حصى) + ماكرو.
// أوزان الخلط بتتحسب لكل رأس مرة واحدة في GDScript وبتوصل في لون الرأس:
//   COLOR.r = عشب · COLOR.g = تراب · COLOR.b = صخر · الباقي رمل · COLOR.a = تفتيح/تعتيم ماكرو

uniform sampler2D grass_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_alb : source_color, filter_linear_mipmap, repeat_enable;

uniform float scale_grass = 0.24;
uniform float scale_dirt = 0.13;
uniform float scale_rock = 0.085;
uniform float scale_sand = 0.20;
uniform float scale_detail = 1.35;
uniform vec3 tint_grass : source_color = vec3(0.80, 0.90, 0.62);
uniform vec3 tint_dirt : source_color = vec3(0.76, 0.72, 0.60);
uniform vec3 tint_rock : source_color = vec3(0.78, 0.78, 0.74);
uniform vec3 tint_sand : source_color = vec3(0.72, 0.70, 0.56);
uniform float normal_strength = 1.0;
uniform float detail_amount : hint_range(0.0, 1.0) = 0.16;
uniform float macro_amount : hint_range(0.0, 1.0) = 0.55;
uniform float debug_mag = 0.0;

varying vec3 wpos;
varying vec3 wnor;
varying vec4 wmix;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise2(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}


// كسر تكرار التكستشر: عيّنتين بنفس التكستشر — التانية مدوّرة ٣١° وبمقاس مختلف —
// والخلط بوزن من النويز. الشبكة المنتظمة بتختفي من غير ما نفقد التفصيلة.
vec3 tex_break(sampler2D t, vec2 uv, float s) {
	vec2 r = vec2(uv.x * 0.857 - uv.y * 0.515, uv.x * 0.515 + uv.y * 0.857);
	vec3 a = texture(t, uv * s).rgb;
	vec3 b = texture(t, r * s * 0.437).rgb;
	return mix(a, b, 0.60);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wmix = COLOR;
}

void fragment() {
	vec3 n = normalize(wnor);
	float w_grass = wmix.r;
	float w_dirt = wmix.g;
	float w_rock = wmix.b;
	float w_sand = max(0.0, 1.0 - w_grass - w_dirt - w_rock);

	vec2 uv_xz = wpos.xz;
	vec2 uv_xy = wpos.xy;

	float macro = vnoise2(wpos.xz * 0.011) * 0.6 + vnoise2(wpos.xz * 0.047) * 0.4;
	float macro_k = 1.0 + (macro - 0.5) * macro_amount;

	vec3 c_grass = tex_break(grass_alb, uv_xz, scale_grass) * tint_grass;
	vec3 c_dirt = tex_break(dirt_alb, uv_xz, scale_dirt) * tint_dirt;
	vec3 c_sand = tex_break(sand_alb, uv_xz, scale_sand) * tint_sand;

	float by = pow(abs(n.y), 3.0) + 1e-3;
	float bx = pow(abs(n.x), 3.0);
	float bz = pow(abs(n.z), 3.0);
	float bs = bx + by + bz;
	vec3 c_rock = (texture(rock_alb, uv_xz * scale_rock).rgb * by
		+ texture(rock_alb, uv_xy * scale_rock).rgb * bx
		+ texture(rock_alb, uv_xy * scale_rock).rgb * bz) / bs;
	c_rock *= tint_rock;

	vec3 albedo = c_grass * w_grass + c_dirt * w_dirt + c_rock * w_rock + c_sand * w_sand;

	vec3 det = texture(detail_alb, uv_xz * scale_detail).rgb;
	vec3 det2 = texture(detail_alb, uv_xz * scale_detail * 3.7).rgb;
	float det_mix = mix(0.5, 1.0, det.g) * mix(0.6, 1.0, det2.g);
	float cam_d = distance(wpos.xz, CAMERA_POSITION_WORLD.xz);
	float det_far = smoothstep(2.0, 16.0, cam_d);
	albedo *= mix(1.0, det_mix, detail_amount * det_far * (0.35 + 0.65 * (1.0 - w_grass * 0.5)));

	vec3 nrm_grass = texture(grass_nrm, uv_xz * scale_grass).rgb;
	vec3 nrm_dirt = texture(dirt_nrm, uv_xz * scale_dirt).rgb;
	vec3 nrm_rock = texture(rock_nrm, uv_xz * scale_rock).rgb;
	vec3 nrm_sand = texture(sand_nrm, uv_xz * scale_sand).rgb;
	vec3 nrm = nrm_grass * w_grass + nrm_dirt * w_dirt + nrm_rock * w_rock + nrm_sand * w_sand;

	albedo *= wmix.a * macro_k;
	albedo *= mix(0.94, 1.0, clamp(n.y, 0.0, 1.0));
	// تشبع أقل ودرجة أفتح: أرض ترابية مش صحراوية حمرا
	float lum = dot(albedo, vec3(0.299, 0.587, 0.114));
	albedo = mix(vec3(lum), albedo, 0.66) * 1.22;
	// درجة ترابية دافية: نقلل الأزرق ونرجّح الأخضر-البني
	albedo *= vec3(1.02, 1.00, 0.88);

	ALBEDO = mix(albedo, vec3(1.0, 0.0, 1.0), debug_mag);
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = mix(0.99, 0.86, w_rock);
	SPECULAR = 0.05;
	AO = mix(0.93, 1.0, clamp(n.y, 0.0, 1.0));
}
