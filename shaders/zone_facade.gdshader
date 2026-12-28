shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// 27-12 (main ٦:٠٨): واجهة المدينة. المادة القديمة كانت StandardMaterial3D
// بالـtriplanar، فالسقف كان بياخد نفس ستامب الشبابيك من فوق (عيب). هنا:
//   NORMAL.y > 0.8 ⇒ حصى/زفت بلون المبنى، والباقي شبابيك.
//   COLOR = لون المبنى (instance color من الـMultiMesh) — صفر مواد زيادة.
uniform sampler2D alb : source_color, filter_linear_mipmap, repeat_enable;
uniform float tile_scale = 0.4;
// ٢٨-١٢ (main ٤:١٥): الألبيو الفاتح كان بيغطي لون الحيطة. مكبّر لون بيضرب في الألبيو.
uniform vec3 tint_mul : source_color = vec3(1.0, 1.0, 1.0);
uniform vec4 roof_a : source_color = vec4(0.305, 0.300, 0.290, 1.0);
uniform vec4 roof_b : source_color = vec4(0.365, 0.360, 0.345, 1.0);
uniform float roof_noise = 1.1;

varying vec3 wp;
varying vec3 wn;
varying vec3 vcol;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR.rgb;
}

void fragment() {
	vec3 n = abs(normalize(wn));
	vec3 w = n / max(n.x + n.y + n.z, 0.0001);
	vec2 uvy = wp.xz * tile_scale;
	vec2 uvx = wp.zy * tile_scale;
	vec2 uvz = wp.xy * tile_scale;
	vec3 tex = texture(alb, uvx).rgb * w.x
		+ texture(alb, uvy).rgb * w.y
		+ texture(alb, uvz).rgb * w.z;
	// سقف: حصى بدرجات مختلفة + لون المبنى
	float up = smoothstep(0.80, 0.94, normalize(wn).y);
	float g = hash21(floor(wp.xz * roof_noise));
	float g2 = hash21(floor(wp.xz * roof_noise * 3.7));
	vec3 gravel = mix(roof_a.rgb, roof_b.rgb, g) * (0.975 + 0.055 * g2);
	vec3 col = mix(tex, gravel, up);
	ALBEDO = col * vcol * tint_mul;
	ROUGHNESS = mix(0.90, 0.97, up);
	SPECULAR = 0.35;
}
