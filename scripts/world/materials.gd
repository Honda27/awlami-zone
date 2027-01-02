extends RefCounted
const TexL = preload("res://scripts/tex_load.gd")
# ============================================================================
# وحدة materials — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H`.
# ============================================================================
var H = null

# 27-12: كاش مواد — نفس المادة تُعاد بدل نسخة جديدة كل نداء.
# المفتاح كامل (نوع|مسار|مقياس|لون|خشونة) فأي اختلاف حقيقي بياخد مادة مختلفة.
# ماتكاشّش أي مادة بتتعدّل بعد الإنشاء (زي H.mats["wall"] تحت) — دي بتتعمل مباشرة.
static var _mat_cache := {}
static var mat_created := 0
static var mat_cached := 0


func _init(host) -> void:
	H = host


func tex_mat(path: String, scale_m: float, tint: Color, rough: float) -> StandardMaterial3D:
	var key := "t|%s|%.4f|%s|%.4f" % [path, scale_m, tint.to_html(), rough]
	var hit = _mat_cache.get(key)
	if hit != null:
		mat_cached += 1
		return hit
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(scale_m, scale_m, scale_m)
	mat_created += 1
	_mat_cache[key] = m
	return m


func material(color: Color, rough: float, grain: float, freq: float, rim := 0.0):
	var key := "m|%s|%.4f|%.4f|%.4f|%.4f" % [color.to_html(), rough, grain, freq, rim]
	var hit = _mat_cache.get(key)
	if hit != null:
		mat_cached += 1
		return hit
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if grain > 0.0:
		var n = FastNoiseLite.new()
		n.frequency = freq
		var ramp = Gradient.new()
		ramp.set_color(0, Color(1.0 - grain, 1.0 - grain, 1.0 - grain))
		ramp.set_color(1, Color.WHITE)
		var tex = NoiseTexture2D.new()
		tex.noise = n
		tex.seamless = true
		tex.color_ramp = ramp
		tex.width = 512
		tex.height = 512
		m.albedo_texture = tex
		var bump = NoiseTexture2D.new()
		bump.noise = n
		bump.seamless = true
		bump.as_normal_map = true
		bump.bump_strength = 3.0
		bump.width = 256
		bump.height = 256
		m.normal_enabled = true
		m.normal_texture = bump
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.25, 0.25, 0.25)
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.6
	mat_created += 1
	_mat_cache[key] = m
	return m


func make_materials():
	var _mt0 := Time.get_ticks_usec()
	var tm = ShaderMaterial.new()
	tm.shader = load("res://shaders/terrain.gdshader")
	if not OS.get_cmdline_user_args().has("--oldtex"):
		# خامة عشب حقيقية (ambientCG Grass004 CC0): ١K + نرمال
		tm.set_shader_parameter("grass_alb", TexL.tex("res://textures/terrain/Grass004_color.jpg"))
		tm.set_shader_parameter("grass_nrm", TexL.tex("res://textures/terrain/Grass004_normal.jpg"))
		# 24-12: الأرض كانت ورقة خضرا فلات — تفاصيل أدق وتلوين أقل إشباعًا.
		tm.set_shader_parameter("scale_grass", 0.50)
		print("REALTEX grass=", TexL.tex("res://textures/terrain/Grass004_color.jpg") != null, " ms=", snappedf((Time.get_ticks_usec() - _mt0) / 1000.0, 0.1))
	else:
		tm.set_shader_parameter("grass_alb", TexL.tex("res://textures/terrain/ph_ground_diff.jpg"))
		tm.set_shader_parameter("grass_nrm", TexL.tex("res://textures/terrain/ph_ground_nor.jpg"))
	# 23-12 (main طلب ١٫٠–٢٫٠، والكادر أثبت العكس): في الشيدر UV = wpos.xz * s،
	# يعني مقاس البلاطة = ١/s متر. s=1.0 ⇒ بلاطة ١ م ⇒ تكرار أوضح. 0.30 ⇒ ٣٫٣ م.
	# 27-12 (main): 0.9 ⇒ بلاطة ١٫١ م للتفصيلة القريبة.
	# ٢٨-١٢ (مهند): الرمل كان لون واحد فاتح مفيش فيه ولا خط. تفصيلة أدق + بقع ماكرو
	# أكبر ⇒ الأرض بتتكسر بصريًا والشوارع بقت تبان.
	tm.set_shader_parameter("scale_detail", 2.05)
	tm.set_shader_parameter("detail_amount", 0.66)
	# 24-12: البقع الغامقة كانت من مزج التربة/الصخر (macro) مش من الظل — قِسنا بإطفاء كل الظلال وفضلت.
	tm.set_shader_parameter("macro_amount", 0.34)
	tm.set_shader_parameter("force_sand", 1.0 if OS.get_cmdline_user_args().has("--egypt") else 0.0)
	tm.set_shader_parameter("tint_grass", Color(0.86, 0.94, 0.74))
	# ٢٨-١٢ (main ٨:٤١): الرمل جوه البلدة طلع رمادي (193,190,181) — تنت رمل أدفأ.
	# ٣٠-١٢: اتجرب (0.46,0.41,0.31) ورجعنا عنه بنفس اليوم. السبب: `NADIR` على
	# الكادر المرسوم طلع (232,209,161) — وده رمل دافي صح بعد الإضاءة. الحساب اللي
	# قال إن الأرض أبيض كان **قبل الإضاءة**، والرقم بعد الإضاءة هو اللي بيحكم.
	# التنين الغامق كان هينزل الأرض لـ~160 = رمل غامق مش موجود في الطبيعة.
	# فالتنت سايب زي ما هو، والمشكلة كانت في مقياس الماكرو مش في اللون.
	tm.set_shader_parameter("tint_sand", Color(0.95, 0.94, 0.93))
	# 27-12: التراب والصخر كانوا على بلاطة ٧٫٧ م و١١٫٨ م ⇒ «عجينة». بقوا ٢٫٨٦ م و٢٫٠ م.
	tm.set_shader_parameter("dirt_alb", TexL.tex("res://textures/terrain/Ground037_color.jpg"))
	tm.set_shader_parameter("rock_alb", TexL.tex("res://textures/terrain/Rock030_color.jpg"))
	tm.set_shader_parameter("sand_alb", TexL.tex("res://textures/terrain/Gravel023_color.jpg"))
	tm.set_shader_parameter("dirt_nrm", TexL.tex("res://textures/terrain/Ground037_normal.jpg"))
	tm.set_shader_parameter("rock_nrm", TexL.tex("res://textures/terrain/Rock030_normal.jpg"))
	tm.set_shader_parameter("sand_nrm", TexL.tex("res://textures/terrain/Ground037_normal.jpg"))
	tm.set_shader_parameter("detail_alb", TexL.tex("res://textures/terrain/Gravel023_color.jpg"))
	# ٣٠-١٢ (build): `macro_alb` و`road_alb` مكانوش مربوطين خالص في مسار اللعبة —
	# مربوطين بس في مسار الكوادر (kit_assets). sampler مش مربوط بيرجّع أبيض في جودت،
	# فـ`road_c = أبيض × 1.80` ⇒ الأرض بتقفل أبيض. بنربطهم هنا بنفس مسارات مسار الكوادر.
	tm.set_shader_parameter("macro_alb", TexL.tex("res://textures/terrain/Ground037_color.jpg"))
	tm.set_shader_parameter("road_alb", TexL.tex("res://textures/terrain/Asphalt012_color.jpg"))
	# ٣٠-١٢ (main): الطبقة مقفولة **لأن أصلها مش موجود** — لو macro_alb رجع null
	# (تكستشر مش مستورد/مش موجود)، sampler فاضي بيرجّع أبيض في جودت ⇒ _ml=1 ⇒
	# albedo *= 1.323 على الأرض كلها. الحراسة على macro_blend نفسها (مش macro_amount،
	# وده كان الـuniform الغلط)، والـuniform ده بقى قابل للضبط في الشيدر.
	if tm.get_shader_parameter("macro_alb") == null:
		tm.set_shader_parameter("macro_blend", 0.0)
	print("GROUND_UNIFORMS macro_alb=", ("ok" if tm.get_shader_parameter("macro_alb") != null else "null"),
		" sand_alb=", ("ok" if tm.get_shader_parameter("sand_alb") != null else "null"),
		" macro_blend=", tm.get_shader_parameter("macro_blend"),
		" sand_gain=", tm.get_shader_parameter("sand_gain"),
		" tint_sand=", tm.get_shader_parameter("tint_sand"),
		" macro_amount=", tm.get_shader_parameter("macro_amount"))
	# ٣٠-١٢: التلاتة دول ماكروهات في الشيدر (`#define scale_dirt scale_w.y` …)، مش
	# uniforms — فالسطور دي مابتعملش حاجة. اللي بيحكم فعلًا هو `scale_w` من
	# scenery.gd:559 (0.16 · 0.12 · 0.085 · 0.16). مسيبة زي ما هي (مفيش مسح).
	tm.set_shader_parameter("scale_dirt", 0.35)
	tm.set_shader_parameter("scale_rock", 0.50)
	tm.set_shader_parameter("scale_sand", 0.50)
	# ٣٠-١٢ (main): آخر ١٢ تحميل = اللي السطح ده اتربط بيهم، بالطريقة اللي اتحمّلوا بيها.
	TexL.dump_last(12)
	print("GROUND_PBR albedo=", TexL.tex("res://textures/terrain/Grass004_color.jpg") != null,
		" dirt=", TexL.tex("res://textures/terrain/Ground037_color.jpg") != null,
		" rock=", TexL.tex("res://textures/terrain/Rock030_color.jpg") != null,
		" tile_grass_m=", snappedf(1.0 / 0.50, 0.01), " tile_dirt_m=", snappedf(1.0 / 0.35, 0.01),
		" tile_rock_m=", snappedf(1.0 / 0.50, 0.01), " detail=", snappedf(0.55, 0.01),
		" src=ambientCG/polyhaven cc0")
	H.mats["ground"] = tm
	# 23-12 (main ١١:٢٧): تلوينات البيوت كانت ٠٫١٠–٠٫٣٥ ⇒ التكستشر × ٠٫١ = سيلويت أسود.
	# دي نفس غلطة الشجر القريب: tint بيضرب الإضاءة في رقم صغير جدًا.
	var concrete = StandardMaterial3D.new()
	concrete.albedo_texture = TexL.tex("res://textures/terrain/Concrete034_color.jpg")
	concrete.normal_enabled = true
	concrete.normal_texture = TexL.tex("res://textures/terrain/Concrete034_normal.jpg")
	concrete.uv1_triplanar = true
	concrete.uv1_world_triplanar = true
	concrete.uv1_scale = Vector3(0.28, 0.28, 0.28)
	concrete.roughness = 0.88
	H.mats["concrete"] = concrete
	var trim = StandardMaterial3D.new()
	trim.albedo_color = Color(0.86, 0.85, 0.82)
	trim.roughness = 0.7
	H.mats["trim"] = trim
	var door = StandardMaterial3D.new()
	door.albedo_texture = TexL.tex("res://textures/bark.png")
	door.albedo_color = Color(0.42, 0.28, 0.18)
	door.roughness = 0.75
	door.uv1_scale = Vector3(0.8, 0.8, 0.8)
	H.mats["door"] = door
	H.mats["wall"] = tex_mat("res://textures/wall_plaster.png", 0.52, Color(0.82, 0.79, 0.74), 0.94)
	H.mats["wall_b"] = tex_mat("res://textures/wall_brick.png", 0.62, Color(0.66, 0.60, 0.55), 0.94)
	H.mats["roof"] = tex_mat("res://textures/roof_concrete.png", 0.32, Color(0.62, 0.62, 0.61), 0.90)
	H.mats["roof_tile"] = tex_mat("res://textures/roof_tile.png", 0.46, Color(0.55, 0.44, 0.38), 0.86)
	H.mats["metal"] = tex_mat("res://textures/metal_sheet.png", 0.34, Color(0.60, 0.61, 0.63), 0.42)
	H.mats["wall_c"] = tex_mat("res://textures/wall_plaster.png", 0.52, Color(0.72, 0.66, 0.58), 0.94)
	H.mats["plinth"] = tex_mat("res://textures/roof_concrete.png", 0.34, Color(0.58, 0.56, 0.52), 0.96)
	# خامات حيطان حقيقية (ambientCG Plaster001 + Bricks105 · CC0)
	if not OS.get_cmdline_user_args().has("--oldtex"):
		var pl = TexL.tex("res://textures/Plaster001_color.jpg")
		var br = TexL.tex("res://textures/Bricks105_color.jpg")
		var pln = TexL.tex("res://textures/Plaster001_normal.jpg")
		var brn = TexL.tex("res://textures/Bricks105_normal.jpg")
		if pl != null:
			H.mats["wall"].albedo_texture = pl
			H.mats["wall"].normal_enabled = pln != null
			if pln != null:
				H.mats["wall"].normal_texture = pln
			H.mats["wall"].uv1_scale = Vector3(0.42, 0.42, 0.42)
		if br != null:
			H.mats["wall_b"].albedo_texture = br
			H.mats["wall_b"].normal_enabled = brn != null
			if brn != null:
				H.mats["wall_b"].normal_texture = brn
			H.mats["wall_b"].uv1_scale = Vector3(0.38, 0.38, 0.38)
		print("REALWALL plaster=", pl != null, " bricks=", br != null, " ms=", snappedf((Time.get_ticks_usec() - _mt0) / 1000.0, 0.1))
	# ٢٩-١٢ (main ٠٠:٤٤): خامات Poly Haven 1k (CC0) — مقياس حقيقي بالمتر، مش تكرار عشوائي.
	# ٤٫٠ م للحيطان والأرض · ٢٫٠ م للتفاصيل. اتطفّي بـ--oldtex للمقارنة (كادر قبل/بعد).
	if not OS.get_cmdline_user_args().has("--oldtex"):
		_ph(H.mats["wall"], "damaged_plaster", 4.0)
		_ph(H.mats["wall_b"], "painted_plaster_wall", 4.0)
		_ph(H.mats["wall_c"], "grey_plaster", 4.0)
		_ph(H.mats["plinth"], "brushed_concrete", 2.0)
		H.mats["asphalt"] = tex_mat("res://assets/textures/polyhaven/asphalt_02/Diffuse_1k.jpg", 2.0, Color(1, 1, 1), 0.92)
		H.mats["brick_pave"] = tex_mat("res://assets/textures/polyhaven/brick_pavement_02/Diffuse_1k.jpg", 2.0, Color(1, 1, 1), 0.9)
		H.mats["sand"] = tex_mat("res://assets/textures/polyhaven/coast_sand_01/Diffuse_1k.jpg", 4.0, Color(1, 1, 1), 0.98)
		H.mats["metal_plate"] = tex_mat("res://assets/textures/polyhaven/metal_plate/Diffuse_1k.jpg", 2.0, Color(1, 1, 1), 0.45)
		H.mats["plank"] = tex_mat("res://assets/textures/polyhaven/brown_planks_07/Diffuse_1k.jpg", 2.0, Color(1, 1, 1), 0.9)
		print("PH_TEX wall=damaged_plaster wall_b=painted_plaster_wall wall_c=grey_plaster plinth=brushed_concrete scale_wall=4.0 scale_detail=2.0")
	print("WALLTEX path=", H.mats["wall"].albedo_texture.resource_path if H.mats["wall"].albedo_texture != null else "NULL", " tex=", H.mats["wall"].albedo_texture, " brick=", H.mats["wall_b"].albedo_texture)
	if OS.get_cmdline_user_args().has("--flatwall"):
		H.mats["wall"] = material(Color(0.105, 0.101, 0.091), 0.94, 0.0, 0.05)
		H.mats["wall_b"] = H.mats["wall"]
		print("FLATWALL on")
	H.mats["bark"] = StandardMaterial3D.new()
	H.mats["bark"].albedo_texture = TexL.tex("res://textures/bark.png")
	H.mats["bark"].roughness = 1.0
	H.mats["bark"].uv1_triplanar = true
	H.mats["bark"].uv1_scale = Vector3(0.5, 0.5, 0.5)
	H.mats["leaf"] = StandardMaterial3D.new()
	H.mats["leaf"].albedo_texture = TexL.tex("res://textures/pine_leaves.png")
	H.mats["leaf"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	H.mats["leaf"].alpha_scissor_threshold = 0.45
	H.mats["leaf"].cull_mode = BaseMaterial3D.CULL_DISABLED
	H.mats["leaf"].roughness = 0.95
	H.mats["leaf"].vertex_color_use_as_albedo = true
	H.mats["leaf"].backlight_enabled = true
	H.mats["leaf"].backlight = Color(0.119, 0.161, 0.077)
	# ٢٨-١٢ (مهند): سطح الصخرة كان أملس فبيبان كيس. PBR حقيقي: ألبدو + نورمال من نفس
	# الحجر (Rock030) وتكرار أعلى، وخشونة كاملة — النورمال هو اللي بيعمل الحواف.
	H.mats["rock"] = StandardMaterial3D.new()
	H.mats["rock"].albedo_texture = TexL.tex("res://textures/terrain/Rock030_color.jpg")
	H.mats["rock"].normal_enabled = true
	H.mats["rock"].normal_texture = TexL.tex("res://textures/terrain/Rock030_normal.jpg")
	H.mats["rock"].normal_scale = 1.8
	H.mats["rock"].roughness = 1.0
	H.mats["rock"].specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	H.mats["rock"].metallic = 0.0
	H.mats["rock"].uv1_triplanar = true
	H.mats["rock"].uv1_scale = Vector3(0.55, 0.55, 0.55)
	H.mats["rock"].vertex_color_use_as_albedo = true
	print("MAT_COUNT created=", mat_created, " cached=", mat_cached, " unique=", _mat_cache.size(), " mats=", H.mats.size())


# ---------- الأرض ----------

# ٢٩-١٢: يربط خامة Poly Haven (Diffuse + Normal) على مادة موجودة، بمقياس بالمتر.
func _ph(m: BaseMaterial3D, name: String, scale_m: float) -> void:
	if m == null:
		return
	var d := TexL.tex("res://assets/textures/polyhaven/%s/Diffuse_1k.jpg" % name)
	if d == null:
		return
	m.albedo_texture = d
	var n := TexL.tex("res://assets/textures/polyhaven/%s/nor_gl_1k.jpg" % name)
	m.normal_enabled = n != null
	if n != null:
		m.normal_texture = n
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(scale_m, scale_m, scale_m)
