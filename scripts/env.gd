extends Node3D

const SkyShade = preload("res://scripts/sky.gd")
# الإضاءة والجو — سما إجرائية، شمس بظل مضبوط، ضباب عمقي، وملء خلفي يفصل الشخصيات عن الخلفية.

# مصدر واحد للضباب — أي طبقة تانية تقرا من هنا وتعدّل نسبة، مش تكتب رقمها.
const FOG_BEGIN := 45.0
const FOG_END := 280.0
const FOG_COLOR := Color(0.72, 0.76, 0.80)
const FOG_CURVE := 1.2

var world_env
var sun
var fill
var char_fill


func build(_game):
	_make_sky()
	_make_sun()
	_make_fill()


func _make_sky():
	var env = Environment.new()
	SkyShade.make(env)
	# 23-12 (طلب main ١٠:٥١): السما الإجرائية (تدرّج + سحاب بعمق) هي الافتراضي، والبانوراما بقت اختيارية بـ--hdri
	# 26-12: السما إجرائية بالكامل (SkyShade). البانوراما اتشالت.
	if env.sky != null and env.sky.sky_material is ShaderMaterial:
		var sm = env.sky.sky_material as ShaderMaterial
		# نهار أزرق حقيقي بدل الوردي
		sm.set_shader_parameter("horizon_color", Color(0.60, 0.70, 0.82))
		sm.set_shader_parameter("top_color", Color(0.09, 0.20, 0.42))
		sm.set_shader_parameter("cloud_dark", Color(0.46, 0.52, 0.60))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	if not OS.get_cmdline_user_args().has("--oldlight"):
		env.ambient_light_sky_contribution = 0.95
		env.ambient_light_energy = 1.85
		env.tonemap_exposure = 1.45
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# 23-12: القيم دي هي اللي كانت شغّالة فعلاً (فرع النهار اللي فوق كان بيتلغى هنا).
	# سايبينها زي ما هي — التغيير المعتمد من main هو fills off + sun 3.0 بس.
	# ٢٨-١٢ (مهند): كل حاجة كانت بيضا مغسولة — الإضاءة المحيطة بقت من السما بمساهمة ٠٫٨٥
	# وطاقة ٠٫٣٨، مش لون أخضر ثابت بطاقة ٠٫٥٠.
	env.ambient_light_sky_contribution = 0.5
	env.ambient_light_color = Color(0.58, 0.65, 0.52)
	env.ambient_light_energy = 0.70
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# 23-12: فرع النهار اللي كان ميت بقى اختياري — بيغيّر السما لبنفسجي، فمش الافتراضي
	if OS.get_cmdline_user_args().has("--dayamb"):
		env.ambient_light_sky_contribution = 0.95
		env.ambient_light_energy = 1.85
		env.tonemap_exposure = 1.45
	# ٢٨-١٢ (main ٤:١٥): بقعة بيضا فوق في الكادر — فيلمِك بدل ACES + exposure ١٫٠
	# ٢٨-١٢ (مهند): ACES بدل فيلمِك — ده اللي بيقتل الغسيل ويرجّع التباين.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 2.5
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	# ٢٨-١٢ (main ٤:٢٠): ضباب رمل فاتح — المدينة تبقى جوّه المشهد مش ملزوقة على السما.
	# ٢٩-١٢ (قاعدة مهند: أقصى إعداد يعدّي البوابة): hd=0.05 + لون 0.60 ⇒ lum −0.3% بس.
	env.fog_light_color = Color(0.60, 0.56, 0.48)
	env.fog_light_energy = 1.0
	# 27-12 (main، طلب وكيل الخريطة): الضباب كان كثافة ثابتة 0.0042 ⇒ نفاذية e^(-0.0042·d):
	# ٥٠٠ م = 12.2% بس (الأرض نفسها كانت مغطّاة)، و٨٧٢٦ م = 1.1e-16 (الجبل مستحيل يبان).
	# بقى Fog DEPTH: بيبدأ من ٢٥٠ م ويخلص ١٤٠٠٠ م بمنحنى 1.6.
	#   ٥٠٠ م:   t=(500-250)/13750=0.0182 ⇒ t^1.6=0.0016 ⇒ ضباب 0.16% (نفاذية 99.8%)
	#   ٨٧٠٠ م: t=(8700-250)/13750=0.6145 ⇒ t^1.6=0.4586 ⇒ ضباب 45.9% (نفاذية 54.1%) = هالة مش حجب.
	# ٢٨-١٢ (مهند): ضباب صحراوي قريب — ٤٥ م بداية و٢٨٠ نهاية، ده اللي بيعمل عمق.
	env.fog_density = 0.0
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
	env.fog_depth_curve = FOG_CURVE
	env.fog_aerial_perspective = 0.0  # تجربة أداء
	env.fog_sky_affect = 0.02
	# ٢٩-١٢: ضباب بالارتفاع hd=0.05 (أقصى كثافة بتسيب الإضاءة زي ما هي).
	env.fog_height = 4.0
	env.fog_height_density = 0.05
	# السطرين القديمين (fog_height=0 · fog_height_density=0) كانوا بيلغوا الإعداد — اتشالوا.
	# على الموبايل: مفيش SSAO/SSIL/Glow — كلها بتكسر الـ٦٠ فريم على جهاز ٢ جيجا
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssao_power = 1.6
	env.ssil_radius = 6.0
	env.ssil_intensity = 0.8
	# ٢٩-١٢ (أمر مهند ٨:٣٤): Glow + Emission بأرقام محددة — intensity 0.3 وhdr_threshold 1.0.
	# قبل كده كان مقفول لأن 0.7 كانت بتحرق السما (ملاحظة ٢٤-١٢)؛ 0.3 أهدى.
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_strength = 1.1
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.6
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# ٢٩-١٢ (main ٨:٤٠): الضباب الحجمي مش مدعوم على gl_compatibility (توثيق جودت ٤.٤:
	# Forward+ بس)، فمفيش سطر volumetric_fog هنا خالص. الضباب اللي بيبان هو fog_mode DEPTH اللي فوق.
	env.sdfgi_enabled = false
	print("GFX renderer=", RenderingServer.get_current_rendering_method(),
		" tonemap=", env.tonemap_mode, " glow=", env.glow_enabled, " gi=", env.glow_intensity,
		" hdr=", env.glow_hdr_threshold, " fog=", env.fog_enabled, " fog_mode=", env.fog_mode)
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _make_sun():
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	# 22-12: عشان إعداد الجودة يلاقي الشمس ويطبق عليها
	sun.add_to_group("sun")
	# شمس الـHDRI متقاسة من الصورة نفسها: ارتفاع ٣٥° وعند منتصف البانوراما (u=0.495, v=0.306)
	# فالشمس بتيجي من نفس الناحية اللي في السما، والظل بيطابقها
	# ٢٨-١٢ (مهند): عصر — شمس واطية ٣٨° وظل مايل وطويل، مش شمس فوق الراس.
	sun.rotation_degrees = Vector3(-30.0, 42.0, 0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	# 23-12 (قرار main 5:01): قوة الظل كانت 5.5 درجة سطوع. fills off + sun 3.0 بتخلي فجوة الظل 14.4 وسط و11.1 كادر (x2.59 / x3.51).
	# 24-12: 3.0 كانت بتحرق السما (صبغة وردية من الـglow) — 2.2 أقرب لمعايير الموبايل.
	sun.light_energy = 2.10 if OS.get_cmdline_user_args().has("--oldlight") else 1.45  # ٢٨-١٢ (مهند): ١٫٥٤ ⇒ ١٫٤٥ مع ACES
	sun.light_angular_distance = 1.2
	# 23-12 (main ٥:١١): وضع لقطة سريع — الظلال بتقفل عشان التصيير على السوفتوير
	# يوصل لحفظ الصورة قبل سقف الـ١٢٠ ثانية. الصورة للدليل، مش للعرض.
	# 24-12 (main 7:46): ظل ٤٠٩٦ في project.godot سطر ٣٨. بنقيس ١٠٢٤ من غير ما نلمس الملف.
	if OS.get_cmdline_user_args().has("--shadow1024"):
		RenderingServer.directional_shadow_atlas_set_size(1024, false)
		print("SHADOWATLAS size=1024 (runtime, project.godot untouched)")
	else:
		print("SHADOWATLAS size=", ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096))
	sun.shadow_enabled = not OS.get_cmdline_user_args().has("--noshadow")
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# 27-12 (main): مسافة الظل — النص على الموبايل (بطارية + أداء)، والكامل على الديسكتوب.
	var _mobile := OS.has_feature("mobile")
	sun.directional_shadow_max_distance = 90.0 if OS.get_cmdline_user_args().has("--farshadow") else (45.0 if _mobile else 90.0)
	print("SHADOWCFG mobile=", _mobile, " max_distance=", sun.directional_shadow_max_distance, " mode=2SPLITS")
	sun.directional_shadow_split_1 = 0.35
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_fade_start = 0.72
	sun.shadow_blur = 2.5
	sun.shadow_opacity = 0.88
	add_child(sun)


func _make_fill():
	fill = DirectionalLight3D.new()
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-14, 145, 0)
	fill.light_color = Color(0.88, 0.90, 0.84)
	# 23-12: ضوء التعبئة كان بيمسح الظل — بيتطفي في الوضع الجديد
	# 24-12 (main ٧:٠٢): شيل الـfill بالكامل خلّى الظل أغمق والتفاصيل تقل. بقى ٠٫١٨.
	var _no_fill: bool = OS.get_cmdline_user_args().has("--nofill")
	fill.light_energy = 0.0 if _no_fill else (0.30 if OS.get_cmdline_user_args().has("--oldlight") else 0.18)
	fill.shadow_enabled = false
	add_child(fill)
	# 22-12: ضوء تعبئة على الشخصيات — بيمشي مع الكاميرا عشان الشخصية متبانش ملزوقة في المشهد
	char_fill = DirectionalLight3D.new()
	char_fill.name = "CharFill"
	char_fill.light_color = Color(1.0, 0.97, 0.92)
	# 24-12: الشخصية كانت بتغيب في الظل — char_fill بقى ٠٫٢٥ بدل صفر.
	char_fill.light_energy = 0.0 if _no_fill else (0.55 if OS.get_cmdline_user_args().has("--oldlight") else 0.25)
	char_fill.shadow_enabled = false
	add_child(char_fill)


func _process(_delta):
	# 22-12: ضوء الشخصيات يتبع اتجاه الكاميرا (بدون ظل) — يوازن الضل الغامق
	var cam := get_viewport().get_camera_3d()
	if char_fill != null and cam != null:
		char_fill.global_transform.basis = cam.global_transform.basis
