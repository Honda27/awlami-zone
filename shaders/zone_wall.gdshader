shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// جدار المنطقة: أزرق شفاف، بيخفّ لصفر في الأعلى عشان حرفه ما يبانش كقوس في السما
uniform vec4 wall_color : source_color = vec4(0.20, 0.50, 1.0, 0.16);
uniform float near_end = 40.0;
uniform float near_start = 16.0;
uniform float wall_height = 260.0;
uniform float fade_from = 0.45;

varying float v_h;
varying vec3 v_wpos;

void vertex() {
	v_h = clamp(VERTEX.y / wall_height + 0.5, 0.0, 1.0);
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = wall_color.a * (1.0 - smoothstep(fade_from, 1.0, v_h));
	float d = distance(v_wpos.xz, CAMERA_POSITION_WORLD.xz);
	a *= 1.0 - smoothstep(near_start, near_end, d);
	ALBEDO = wall_color.rgb;
	ALPHA = a;
}
