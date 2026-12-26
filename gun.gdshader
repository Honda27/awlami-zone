shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 polymer : source_color = vec3(0.055, 0.055, 0.058);
uniform vec3 metal : source_color = vec3(0.32, 0.32, 0.33);
uniform vec3 worn : source_color = vec3(0.62, 0.62, 0.63);
uniform float metal_amount : hint_range(0.0, 1.0) = 0.35;
uniform float wear_amount : hint_range(0.0, 1.0) = 0.55;
uniform float grime : hint_range(0.0, 1.0) = 0.45;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0,0,0)), hash(i + vec3(1,0,0)), f.x),
	               mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x),
	               mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// إحداثيات ثلاثية المستوى عشان الخدوش تلف حول السلاح من غير UV
	vec3 p = VERTEX * 34.0;
	vec3 n = abs(NORMAL);
	vec3 w = n / max(n.x + n.y + n.z, 0.0001);
	float scratches = fbm(p * 2.0) * w.x + fbm(p.yzx * 2.0) * w.y + fbm(p.zxy * 2.0) * w.z;

	// حواف لامعة: قرب الحواف المعدن بيبان
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float wear = smoothstep(0.42, 0.78, scratches) * wear_amount + edge * wear_amount * 0.45;

	// بقع صدأ/شحم غامق
	float dirt = smoothstep(0.30, 0.85, fbm(p * 0.7)) * grime;

	vec3 base = mix(polymer, metal, metal_amount);
	base = mix(base, worn, clamp(wear, 0.0, 1.0));
	base *= (1.0 - dirt * 0.55);

	ALBEDO = base;
	METALLIC = clamp(metal_amount + wear * 0.35, 0.0, 1.0);
	ROUGHNESS = clamp(mix(0.72, 0.26, wear) + dirt * 0.25, 0.06, 1.0);
	SPECULAR = 0.5;
}
