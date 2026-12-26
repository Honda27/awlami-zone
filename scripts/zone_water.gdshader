shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.016, 0.105, 0.20, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.10, 0.34, 0.42, 1.0);
uniform vec4 sky_color : source_color = vec4(0.42, 0.55, 0.66, 1.0);
uniform vec4 foam_color : source_color = vec4(0.88, 0.94, 0.97, 1.0);
uniform float wave_height = 0.07;
uniform float wave_speed = 0.55;
uniform float surface_alpha = 0.93;

void vertex() {
	float w = sin(VERTEX.x * 0.75 + TIME * wave_speed) * wave_height
		+ cos(VERTEX.z * 0.95 + TIME * wave_speed * 1.4) * wave_height * 0.8;
	VERTEX.y += w;
}

void fragment() {
	vec2 uv = UV;
	float ripple = sin(uv.x * 34.0 + TIME * 0.9) * 0.5 + cos(uv.y * 27.0 - TIME * 0.7) * 0.5;
	float ripple2 = sin((uv.x + uv.y) * 51.0 + TIME * 1.6);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, clamp(ripple * 0.35 + 0.5, 0.0, 1.0));
	col = mix(col, sky_color.rgb, fres * 0.45);
	vec2 d = min(uv, vec2(1.0) - uv);
	float edge = min(d.x, d.y);
	float foam = smoothstep(0.055, 0.0, edge) * (0.65 + 0.35 * ripple2);
	float sparkle = smoothstep(0.90, 1.0, ripple2) * 0.25;
	col = mix(col, foam_color.rgb, clamp(foam + sparkle, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = mix(0.10, 0.02, fres);
	METALLIC = 0.05;
	SPECULAR = 0.65;
	ALPHA = mix(surface_alpha, 1.0, fres);
}
