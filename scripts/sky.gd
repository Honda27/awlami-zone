extends RefCounted
# سما بسحب متحركة — شيدر إجرائي بحت، بدون أي تكستشر خارجي.


# ٢٩-١٢ (main): الكادر day.png طلع سما فاضية من غير سحاب. السبب: fade = smoothstep(0.02, 0.22, dir.y)
# كان بيمحي السحاب في أول ١٢° فوق الأفق — ودي بالظبط المنطقة اللي بتبان لما الكاميرا بتبص لتحت في النزلة.
# اتظبط: fade من 0.005 لـ0.075، الغطاء 0.46→0.40، المقياس 2.2→1.7 (سحاب أكبر وأوضح).
const CODE = """
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.20, 0.42, 0.72);
uniform vec3 horizon_color : source_color = vec3(0.86, 0.80, 0.72);
uniform vec3 sun_color : source_color = vec3(1.0, 0.86, 0.62);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.97, 0.93);
uniform vec3 cloud_dark : source_color = vec3(0.62, 0.66, 0.74);
uniform float cloud_cover = 0.40;
uniform float cloud_height = 0.16;
uniform float cloud_scale = 1.7;
uniform float cloud_speed = 0.012;
uniform float sun_disk_size = 0.045;
uniform float sun_glow = 1.4;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise2(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(up, 0.55));
	float sun_dot = clamp(dot(dir, LIGHT0_DIRECTION), 0.0, 1.0);
	col += sun_color * pow(sun_dot, 12.0) * 0.35 * sun_glow;
	if (sun_dot > 1.0 - sun_disk_size) {
		col = mix(col, sun_color * 2.4, smoothstep(1.0 - sun_disk_size, 1.0, sun_dot));
	}
	if (dir.y > 0.02) {
		vec2 p = dir.xz / max(dir.y + cloud_height, 0.05);
		p = p * cloud_scale + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.35);
		float n = fbm(p);
		float n2 = fbm(p * 2.7 + vec2(11.0, 7.0));
		float d = smoothstep(cloud_cover, cloud_cover + 0.22, n * 0.75 + n2 * 0.35);
		float lit = clamp(pow(sun_dot, 3.0) * 1.6, 0.0, 1.0);
		vec3 cc = mix(cloud_dark, cloud_light, lit * 0.85 + n2 * 0.25);
		float fade = smoothstep(0.005, 0.075, dir.y);
		col = mix(col, cc, d * fade * 0.92);
	}
	COLOR = col;
}
"""


static func make(env: Environment):
	var sh = Shader.new()
	sh.code = CODE
	var mat = ShaderMaterial.new()
	mat.shader = sh
	var sky = Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	return mat
