shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float grass_freq = 0.26;
uniform float dirt_freq = 0.34;
uniform float macro_freq = 0.028;

varying vec3 world_pos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.07;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 w = world_pos.xz;
	vec3 grass = texture(tex_grass, w * grass_freq).rgb;
	vec3 g2 = texture(tex_grass, w * grass_freq * 2.7 + vec2(0.37, 0.11)).rgb;
	grass = mix(grass, g2, 0.30);
	vec3 dirt = texture(tex_dirt, w * dirt_freq).rgb;
	dirt = mix(dirt, texture(tex_dirt, w * dirt_freq * 2.3 + vec2(0.21, 0.53)).rgb, 0.35);
	dirt *= vec3(0.86, 0.70, 0.52);
	float dl = dot(dirt, vec3(0.299, 0.587, 0.114));
	dirt = mix(vec3(dl), dirt, 0.72) * 0.90;

	// dirt path: starts at the platform (-1.15, 0.35) and wanders into the distance
	float wobble = (fbm(w * 0.02) - 0.5) * 3.4 + sin(w.y * 0.045) * 2.2;
	float cx = -1.15 + wobble;
	float d = abs(w.x - cx);
	float half_w = 1.75 + (fbm(w * 0.13) - 0.5) * 1.2;
	float path = 1.0 - smoothstep(half_w - 0.9, half_w + 0.7, d);
	path *= 1.0 - smoothstep(55.0, 95.0, length(w - vec2(-1.15, 0.35)));

	// wide dirt patches elsewhere, low contrast
	float m = fbm(w * macro_freq);
	float patches = smoothstep(0.46, 0.72, m) * 0.45;

	vec3 c = mix(grass, dirt, clamp(patches + path, 0.0, 1.0));
	c *= 0.90 + 0.20 * fbm(w * 0.09);
	ALBEDO = c;
	NORMAL_MAP = texture(tex_normal, w * grass_freq).rgb;
	NORMAL_MAP_DEPTH = mix(0.55, 0.30, path);
	ROUGHNESS = 0.95;
}
