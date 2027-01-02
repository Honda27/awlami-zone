shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// أرضية أولامي زون — 4 طبقات (عشب · تراب · صخر · رمل) + تفصيلة قريبة (حصى) + ماكرو.
// أوزان الخلط بتتحسب لكل رأس مرة واحدة في GDScript وبتوصل في لون الرأس:
//   COLOR.r = عشب · COLOR.g = تراب · COLOR.b = صخر · الباقي رمل · COLOR.a = تفتيح/تعتيم ماكرو

uniform sampler2D grass_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_alb : source_color, filter_linear_mipmap, repeat_enable;

// ٢٩-١٢ (main ١٠:٢٩): ٤ uniform اتدمجوا في vec4 واحد — شيدر الأرض كان بيعدّي
// حد GL_MAX_FRAGMENT_UNIFORM_VECTORS على GLES3 فبيرجع لون فلات (البلاطة الغامقة).
uniform vec4 scale_w = vec4(0.24, 0.13, 0.085, 0.20);   // grass · dirt · rock · sand
#define scale_grass scale_w.x
#define scale_dirt  scale_w.y
#define scale_rock  scale_w.z
#define scale_sand  scale_w.w
uniform float scale_detail = 1.35;
// ٢٩-١٢ (main ٢:٥١): طبقة ماكرو — أكبر بلاطة عندنا كانت ١١٫٧٦ م (scale_rock 0.085)،
// فالرمل بيبان مسطّح من ١٨ م. طبقة على ٨٣ م بتدّي تباين على المدى الطويل.
uniform sampler2D macro_alb : source_color, filter_linear_mipmap, repeat_enable;
// ٣٠-١٢ (main ١٢:٥٧): التغطية = 1/scale_macro متر. 0.012 = ٨٣ م ⇒ التكسل ٨٫١ سم،
// وده نويز متلخبط مع detail_alb (٠٫٠٠٦ م/تكسل) = أرض «بلاستيك» من فوق.
// 0.004 = ٢٥٦ م ⇒ التكسل ٠٫٢٤٤ م = ٢٫٠ بكسل عند ٤٨ م ⇒ بقع ماكرو تبان،
// والقريب سايبه لـdetail_alb.
uniform float scale_macro = 0.004;
// ٣٠-١٢: كانت const — فالحراسة عليها كانت مستحيلة (set_shader_parameter على const
// مابيعملش حاجة). بقت uniform عشان تتقفل لو macro_alb مش مربوط (sampler فاضي = أبيض ⇒ ×1.323).
uniform float macro_blend = 0.95;
uniform vec3 tint_grass : source_color = vec3(0.42, 0.52, 0.30);
uniform vec3 tint_dirt : source_color = vec3(0.48, 0.45, 0.38);
uniform vec3 tint_rock : source_color = vec3(0.78, 0.78, 0.74);
uniform vec3 tint_sand : source_color = vec3(0.46, 0.44, 0.36);
// ٢٨-١٢ (main ٣:٢٢): تكستشر الرمل متوسطه (146,133,104) — غامق؛ محتاج مكسب.
uniform float sand_gain = 0.82;
const float force_sand = 0.0;
// ٢٩-١٢ (main ١:٠٥): قناع الشوارع — splat على التضاريس، صفر هندسة زيادة.
uniform sampler2D road_mask : filter_linear_mipmap, repeat_disable;
uniform vec4 road_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float road_on = 0.0;
const float road_strength = 1.0;
uniform sampler2D road_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform float road_scale = 0.5;
const float normal_strength = 1.0;
uniform float detail_amount : hint_range(0.0, 1.0) = 0.16;
uniform float macro_amount : hint_range(0.0, 1.0) = 0.55;
// ٣١-١٢ (main ٥:١٢): خشونة ومعدنية لكل طبقة (عشب · تراب · صخر · رمل) — بقت uniform مش const
// عشان تتظبط من الكود في رن من غير إعادة بناء، وتتقاس.
uniform vec4 rough_w = vec4(0.92, 0.88, 0.62, 0.80);
uniform vec4 metal_w = vec4(0.0, 0.0, 0.10, 0.04);
uniform float rough_var = 0.18;
uniform float spec_k = 0.30;
uniform float emit_k = 0.02;
const float debug_mag = 0.0;

varying vec3 wpos;
varying vec3 wnor;
varying vec4 wmix;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise2(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}


// كسر تكرار التكستشر: عيّنتين بنفس التكستشر — التانية مدوّرة ٣١° وبمقاس مختلف —
// والخلط بوزن من النويز. الشبكة المنتظمة بتختفي من غير ما نفقد التفصيلة.
vec3 tex_break(sampler2D t, vec2 uv, float s) {
	vec2 r = vec2(uv.x * 0.857 - uv.y * 0.515, uv.x * 0.515 + uv.y * 0.857);
	vec3 a = texture(t, uv * s).rgb;
	vec3 b = texture(t, r * s * 0.437).rgb;
	// 27-12 (main): أوكتاف تالت بمقاس ولفّة مختلفين — التكرار المنتظم بيبان أقل.
	vec2 r2 = vec2(uv.x * 0.454 + uv.y * 0.891, -uv.x * 0.891 + uv.y * 0.454);
	vec3 c = texture(t, r2 * s * 0.173).rgb;
	return mix(mix(a, b, 0.52), c, 0.30);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wmix = COLOR;
}

void fragment() {
	vec3 n = normalize(wnor);
	float w_grass = wmix.r;
	float w_dirt = wmix.g;
	float w_rock = wmix.b;
	float w_sand = max(0.0, 1.0 - w_grass - w_dirt - w_rock);

	// 27-12 (main): بقع تراب/رمل من النويز + صخر على الميل — عشان الأرض ما تبقاش لون واحد
	// حتى لو أوزان الرؤوس كلها عشب. الوزن النهائي بيتطبّع لـ١.
	// 27-12 (main): حد الرمل/العشب كان خط مائل حاد. دِثر بالنويز على الوزن ⇒ تداخل عضوي.
	float _dith = (vnoise2(wpos.xz * 0.75) - 0.5) * 0.5 + (vnoise2(wpos.xz * 2.30) - 0.5) * 0.25;
	w_grass = clamp(w_grass + _dith, 0.0, 1.0);
	w_dirt = clamp(w_dirt - _dith * 0.6, 0.0, 1.0);
	w_sand = max(0.0, 1.0 - w_grass - w_dirt - w_rock);

	// 27-12 (main): البقع كانت ٢٢–٧٧ م ⇒ مش باينة في كادر قريب. بقت ٩–١٤ م.
	float _n_dirt = vnoise2(wpos.xz * 0.105) * 0.65 + vnoise2(wpos.xz * 0.070) * 0.35;
	float _n_sand = vnoise2(wpos.xz * 0.075 + 31.7);
	float _slope = 1.0 - clamp(n.y, 0.0, 1.0);
	w_dirt = max(w_dirt, smoothstep(0.52, 0.78, _n_dirt) * 0.65);
	w_sand = max(w_sand, smoothstep(0.60, 0.88, _n_sand) * 0.55);
	w_rock = max(w_rock, smoothstep(0.22, 0.55, _slope));
	// egypt town: force 100% sand (shader noise re-added dirt after vertex weights)
	if (force_sand > 0.5) {
		w_grass = 0.0;
		w_dirt = 0.0;
		w_rock = 0.0;
		w_sand = 1.0;
	}
	float _wsum = max(1e-3, w_grass + w_dirt + w_rock + w_sand);
	w_grass /= _wsum; w_dirt /= _wsum; w_rock /= _wsum; w_sand /= _wsum;

	vec2 uv_xz = wpos.xz;
	vec2 uv_xy = wpos.xy;

	float macro = vnoise2(wpos.xz * 0.011) * 0.6 + vnoise2(wpos.xz * 0.047) * 0.4;
	float macro_k = 1.0 + (macro - 0.5) * macro_amount;

	vec3 c_grass = tex_break(grass_alb, uv_xz, scale_grass) * tint_grass;
	vec3 c_dirt = tex_break(dirt_alb, uv_xz, scale_dirt) * tint_dirt;
	vec3 c_sand = tex_break(sand_alb, uv_xz, scale_sand) * tint_sand * sand_gain;

	float by = pow(abs(n.y), 3.0) + 1e-3;
	float bx = pow(abs(n.x), 3.0);
	float bz = pow(abs(n.z), 3.0);
	float bs = bx + by + bz;
	vec3 c_rock = (texture(rock_alb, uv_xz * scale_rock).rgb * by
		+ texture(rock_alb, uv_xy * scale_rock).rgb * bx
		+ texture(rock_alb, uv_xy * scale_rock).rgb * bz) / bs;
	c_rock *= tint_rock;

	vec3 albedo = c_grass * w_grass + c_dirt * w_dirt + c_rock * w_rock + c_sand * w_sand;

	vec3 det = texture(detail_alb, uv_xz * scale_detail).rgb;
	vec3 det2 = texture(detail_alb, uv_xz * scale_detail * 3.7).rgb;
	vec3 det3 = texture(detail_alb, uv_xz * scale_detail * 9.3).rgb;
	float det_mix = mix(0.5, 1.0, det.g) * mix(0.6, 1.0, det2.g) * mix(0.75, 1.0, det3.g);
	float cam_d = distance(wpos.xz, CAMERA_POSITION_WORLD.xz);
	// 27-12 (main): كانت مقلوبة — تحت ٢ م مفيش تفصيلة خالص، فالكادر القريب كان لون مسطح.
	// دلوقتي التفصيلة أقوى حاجة قريب وبتخِف مع البعد.
	// ٢٩-١٢ (main ٣:٣٧): التلاشي بالمسافة من الكاميرا على مدى ١٤→٤٥ م بيرسم **حلقة
	// متحدة المركز** حوالين الكاميرا — دي الحلقات اللي بتظهر على الأرض المستوية.
	// المدى بقى ٢٥→١٧٠ م، والمسافة نفسها متموّجة بخامة منخفضة التردد ⇒ مفيش حلقة.
	float cam_dn = cam_d * (0.75 + 0.5 * texture(detail_alb, wpos.xz * 0.012).r);
	float det_far = 1.0 - smoothstep(25.0, 170.0, cam_dn);
	// ٢٩-١٢ (main ٣:٥٧): التفصيلة كانت بتتشال بالكامل بعد ٤٥ م ⇒ الطريق البعيد لون فلات.
	// دلوقتي ليها أرضية ٠٫٣٥: بتضعف مع البعد، مبتختفيش.
	float det_amt = detail_amount * mix(0.35, 1.0, det_far) * (0.35 + 0.65 * (1.0 - w_grass * 0.5));
	albedo *= mix(1.0, det_mix, det_amt);

	vec3 nrm_grass = texture(grass_nrm, uv_xz * scale_grass).rgb;
	vec3 nrm_dirt = texture(dirt_nrm, uv_xz * scale_dirt).rgb;
	vec3 nrm_rock = texture(rock_nrm, uv_xz * scale_rock).rgb;
	vec3 nrm_sand = texture(sand_nrm, uv_xz * scale_sand).rgb;
	vec3 nrm = nrm_grass * w_grass + nrm_dirt * w_dirt + nrm_rock * w_rock + nrm_sand * w_sand;

	albedo *= wmix.a * macro_k;
	albedo *= mix(0.94, 1.0, clamp(n.y, 0.0, 1.0));
	// تشبع أقل ودرجة أفتح: أرض ترابية مش صحراوية حمرا
	float lum = dot(albedo, vec3(0.299, 0.587, 0.114));
	// ٢٩-١٢ (main ٣:٥٧): ×١٫١٨ كان بيرفع كل حاجة ١٨٪ ويخلي البعيد باهت.
	albedo = mix(vec3(lum), albedo, 0.55);
	// درجة ترابية دافية: نقلل الأزرق ونرجّح الأخضر-البني
	albedo *= vec3(1.00, 0.995, 0.97);

	// الشوارع: نقرا القناع بإحداثيات العالم، ونمكس أسفلت غامق دافي مكان الشارع
	if (road_on > 0.5) {
		vec2 ruv = (wpos.xz - road_rect.xy) / road_rect.zw;
		if (ruv.x > 0.0 && ruv.x < 1.0 && ruv.y > 0.0 && ruv.y < 1.0) {
			float rm = texture(road_mask, ruv).r;
			float road_k = smoothstep(0.18, 0.30, rm) * road_strength;
			float curb_k = smoothstep(0.10, 0.17, rm) * (1.0 - road_k);
			vec3 rtex = texture(road_alb, wpos.xz * road_scale).rgb;
			// ٢٩-١٢ (main ٣:٤٥): «الطريق لوح رمادي فلات بلا خامة». السبب هنا بالحرف:
			// كان mix(vec3(rlum), rtex, 0.12) — يعني ٨٨٪ من الخامة متمسوحة ومتبدلة
			// بمتوسط رمادي، وبعدها ×١٫٤٥ وأرضية ٠٫٣٤ ⇒ أفتح من الرمل.
			// دلوقتي: الخامة نفسها (٨٥٪) + تغميق ٢٢٪ + أرضية ٠٫٠٤٥ (أسود بلا تفصيلة بس).
			vec3 road_c = rtex * 1.80;
			road_c *= mix(0.90, 1.06, det2.g);
			road_c = max(road_c, vec3(0.045));
			// ٣٠-١٢ (main ٩:١٠): لو road_alb ناقص، texture() بترجع أبيض ⇒ 1.80 = أبيض ٢٥٥.
			// سقف صلب: الطريق عمره ما يبقى أفتح من ٠٫٥٥ مهما كانت التكستشر.
			road_c = min(road_c, vec3(0.55));
			albedo = mix(albedo, road_c, road_k);
			albedo = mix(albedo, vec3(0.40, 0.36, 0.30), curb_k);
		}
	}
	vec3 _mc = texture(macro_alb, wpos.xz * scale_macro).rgb;
	float _ml = dot(_mc, vec3(0.299, 0.587, 0.114));
	// ٣٠-١٢ (main، فيديو مهند): طبقة الماكرو تكسلها ٢٤ سم وتغطي ٨٣–٢٥٠ متر — من على
	// الأرض بتتحوّل خطوط أفقية طويلة. بتتطبق بس على البعيد: بتدخل تدريجيًا من ٦٠ لـ٢٠٠ م.
	albedo *= mix(1.0, 0.72 + 0.62 * _ml, macro_blend * smoothstep(60.0, 200.0, cam_dn));
	// ٣٠-١٢: سقف أمان للألبيدو — الأرض مش ممكن تطلع ٢٥٥,٢٥٥,٢٥٥ من أي تركيبة طبقات.
	albedo = min(albedo, vec3(0.92));
	ALBEDO = mix(albedo, vec3(1.0, 0.0, 1.0), debug_mag);
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = normal_strength;
	// ٣١-١٢ (main ٥:١٢): خشونة ٠٫٩٩ = مفيش لمعة خالص على أي سطح، وspecular ٠٫٠٥ = سطح غير فيزيائي.
	// القيم بقت لكل طبقة، ومحزومة في vec4 زي scale_w عشان حد GL_MAX_FRAGMENT_UNIFORM_VECTORS.
	float rough = dot(rough_w, vec4(w_grass, w_dirt, w_rock, w_sand));
	// تنويع خشونة بالتفصيلة: السطح الواحد بيلمع في بقع ومطفي في بقع — ده اللي بيمنع «بلاستيك».
	rough = clamp(rough + (det_mix - 0.75) * rough_var, 0.05, 1.0);
	ROUGHNESS = rough;
	METALLIC = dot(metal_w, vec4(w_grass, w_dirt, w_rock, w_sand));
	SPECULAR = spec_k;
	// انبعاث خفيف جدًا على الصخر بس — تحت hdr_threshold (١٫٦) فمش بيشغّل glow.
	EMISSION = albedo * emit_k * w_rock;
	AO = mix(0.93, 1.0, clamp(n.y, 0.0, 1.0));
}
