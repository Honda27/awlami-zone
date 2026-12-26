shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.20, 0.22, 0.15);
uniform vec3 dirt_color : source_color = vec3(0.12, 0.11, 0.09);
uniform float dirt_amount : hint_range(0.0, 1.0) = 0.55;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.23));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x),
	               mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x),
	               mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 p = VERTEX * 210.0;
	float weave = sin(p.x) * sin(p.y) * sin(p.z);
	float grain = vnoise(VERTEX * 90.0);
	float big = vnoise(VERTEX * 12.0);
	float dirt = smoothstep(0.42, 0.85, big) * dirt_amount;

	vec3 c = base_color;
	c *= 0.90 + weave * 0.05 + (grain - 0.5) * 0.12;
	c = mix(c, dirt_color, dirt);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	c += vec3(0.05, 0.055, 0.045) * rim;

	ALBEDO = c;
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
	SPECULAR = 0.15;
}
