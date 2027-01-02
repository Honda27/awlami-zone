shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base_col : source_color = vec3(0.46, 0.44, 0.39);
uniform vec3 joint_col : source_color = vec3(0.20, 0.18, 0.15);
uniform float tile = 0.56;
uniform float joint = 0.015;
uniform float seed = 3.0;

varying vec3 wp;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = wp.xz / tile;
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * tile;
	float j = smoothstep(0.0, joint, edge);
	float v = hash(cell + seed);
	vec3 c = base_col * (0.90 + 0.16 * v);
	c *= mix(vec3(1.0), vec3(1.05, 1.0, 0.93), v);
	float grain = 0.94 + 0.12 * hash(floor(wp.xz * 40.0));
	c *= grain;
	c = mix(joint_col, c, j);
	ALBEDO = c;
	ROUGHNESS = 0.96;
	SPECULAR = 0.0;
}
