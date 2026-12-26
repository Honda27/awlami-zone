shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// قاعدة المنصة: حجر/طوب ترابي دافي بلحامات رأسية وأفقية
uniform vec3 col_a : source_color = vec3(0.72, 0.55, 0.38);
uniform vec3 col_b : source_color = vec3(0.62, 0.47, 0.33);
uniform vec3 joint_col : source_color = vec3(0.30, 0.24, 0.18);
uniform vec2 center = vec2(-1.15, 0.35);
uniform float radius = 2.28;
uniform float panels = 26.0;
uniform float rows = 3.0;
uniform float height = 0.30;

varying vec3 wp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float ang = atan(wp.z - center.y, wp.x - center.x);
	float a = (ang / 6.2831853 + 0.5) * panels;
	float fa = fract(a);
	float arc = (6.2831853 / panels) * radius;
	float da = min(fa, 1.0 - fa) * arc;
	float row_h = height / rows;
	float ry = clamp(wp.y, 0.0, height) / row_h;
	float fr = fract(ry);
	float dy = min(fr, 1.0 - fr) * row_h;
	float edge = min(da, dy);
	float j = smoothstep(0.0, 0.010, edge);
	float v = hash(vec2(floor(a), floor(ry)));
	vec3 c = mix(col_a, col_b, v);
	c *= 0.95 + 0.10 * hash(floor(wp.xz * 26.0));
	ALBEDO = mix(joint_col, c, j);
	ROUGHNESS = 0.92;
	SPECULAR = 0.0;
}
