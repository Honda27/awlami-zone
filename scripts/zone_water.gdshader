shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;  // AB vc252c: مفيش ALPHA ⇒ معتم

uniform vec4 deep_color : source_color = vec4(0.010, 0.055, 0.105, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.028, 0.120, 0.150, 1.0);
uniform vec4 sky_color : source_color = vec4(0.42, 0.55, 0.66, 1.0);
uniform vec4 foam_color : source_color = vec4(0.82, 0.90, 0.94, 1.0);
uniform float wave_height = 0.05;
uniform float wave_speed = 0.55;
uniform float surface_alpha = 0.97;

// 27-12 (main ٠٤:٢٠): UV.x = نسبة نصف القطر (٠ المركز · ١ الحافة) — الميش بقى دائري
// بحافة متعرّجة، فالعمق والرغوة بقوا على المسافة من الشاطئ مش على حواف مربع.
void vertex() {
	float w = sin(VERTEX.x * 0.75 + TIME * wave_speed) * wave_height
		+ cos(VERTEX.z * 0.95 + TIME * wave_speed * 1.4) * wave_height * 0.8;
	// الحافة نفسها ساكنة — الماء بيدخل تحت الأرض من غير ما يبان بيتموّج فوقها.
	VERTEX.y += w * (1.0 - clamp(UV.x, 0.0, 1.0));
}

void fragment() {
	float t = clamp(UV.x, 0.0, 1.0);
	float ripple = sin(UV.y * 71.0 + TIME * 0.9) * 0.5 + cos(t * 19.0 - TIME * 0.7) * 0.5;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.35, 1.0, t));
	col += ripple * 0.010;
	col = mix(col, sky_color.rgb, fres * 0.20);
	// رغوة رقيقة عند الشاطئ بس — مفيش شرايط جوه الماء.
	float foam = smoothstep(0.975, 0.998, t) * (0.55 + 0.45 * ripple);
	col = mix(col, foam_color.rgb, clamp(foam, 0.0, 1.0) * 0.45);
	ALBEDO = col;
	ROUGHNESS = mix(0.06, 0.015, fres);
	METALLIC = 0.0;
	SPECULAR = 0.75;
	// AB vc252c: ALPHA اتشال — المادة بقت معتمة (كانت 0.97 = pass شفافية كامل).
}
