extends Node3D
const DiagLog = preload("res://scripts/diag_log.gd")
const FusionCfg = preload("res://scripts/fusion_config.gd")
# ٣٠-١٢: سقف المستوى من المصدر الواحد — نفس اللي main.gd واللوبي بيقراه.
const XPRules = preload("res://scripts/xp_rules.gd")

const ZP = preload("res://scripts/zone_pick.gd")
# الشاشة الرئيسية — نفس مواد اللعبة: سما HDRI، أرض عشب PBR، شجر بلحاء وورق حقيقي،
# وجندي موديل بعظم وأنيميشن. مفيش أي شكل مؤقت.

const Rig = preload("res://scripts/rig.gd")
const SkyShade = preload("res://scripts/sky.gd")
const PerfProbe = preload("res://scripts/perf_probe.gd")
# ٢٦-١٢: كان NotoSansArabic (عربي فقط: مفيش لاتيني ولا · ولا ↓ ⇒ □ في «صناعة HONDA» و«OpenStreetMap»).
# IBMPlexSansArabic-Bold بيغطي العربي + اللاتيني + · (U+00B7) + ↓ (U+2193) — مقروء من cmap الملف.
const FONT_PATH = "res://fonts/IBMPlexSansArabic-Bold.ttf"

var hero
var _lobby_menu_overlay: Control = null
var hero_shadow
var _hero_pedestal
var cam
var cam_pivot
var t = 0.0
var fade
var font: Font
var busy = false
var leaf_mat
var bark_mat
# 24-12 (مراجع زون): حالة السبلاش — شريط تقدم حقيقي + سقف زمني + تخطي
var _play_dock: VBoxContainer = null
var _splash_layer: CanvasLayer = null
var _splash_fill: ColorRect = null
var _splash_pct: Label = null
var _splash_t0: int = 0
var _splash_done: bool = false
var _splash_bar_w: float = 520.0
const SPLASH_MIN_MS := 800


func _ready():
	# 24-12 (دمج دفعة ١): كادر المتجر لازم ١٠٨٠×١٩٢٠ — --win= كان بيتقرا في main بس
	for _wa in OS.get_cmdline_user_args():
		if _wa.begins_with("--win="):
			var _wh: PackedStringArray = _wa.substr(6).split("x")
			if _wh.size() == 2:
				get_window().size = Vector2i(int(_wh[0]), int(_wh[1]))
				print("WINSIZE menu win=", get_window().size)
	if OS.get_cmdline_user_args().has("--privtest"):
		_open_panel("priv")
		preload("res://scripts/bootlog.gd").q(get_tree(), "menu.gd:46")
		return
	print("MENU_READY start at ", Time.get_ticks_msec(), "ms")
	# 24-12 (main 9:09): السبلاش كان بيظهر بعد ٥٫٤ ثانية من بناء المنيو ⇒ شاشة سودة.
	# بقى أول حاجة في _ready، فأول فريم عليه حاجة متحركة بدل السواد.
	_make_font()
	_make_splash()
	# 26-12: السبلاش بيتبني قبل أي حاجة — بنصلّح خط ليبلاته فورًا (قبل ما يترسم أول فريم).
	print("FONT_FIX_SPLASH count=", fix_font_coverage(self))
	_splash_step("البداية", 0.03)
	if OS.get_cmdline_user_args().has("--menushot"):
		_menushot.call_deferred()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--panelshot="):
			_panelshot.call_deferred(a.substr(12))
		if a == "--buytest":
			_buytest.call_deferred()
		if a == "--chesttest":
			_chesttest.call_deferred()
		if a == "--missiontest":
			_missiontest.call_deferred()
		if a == "--csopen":
			_csopen.call_deferred()
	_audio_menu_start.call_deferred()
	Net.changed.connect(_audio_lobby_changed)
	_make_font()
	_make_splash()
	# 22-12: فلاج تشخيصي — الواجهة لوحدها على خلفية لون، عشان نصور أول شاشة على الرندر السوفتوير
	if OS.get_cmdline_user_args().has("--uionly"):
		_make_environment()
		_make_ui()
		return
	# 24-12 (مراجع زون): الواجهة بتتبني **قبل** المشهد ٣D — كانت بتتبني آخر حاجة،
	# فالقائمة كانت تظهر بعد ما الشجر والصخور والعشب يخلصوا (مقاس: SAFE_BOTTOM عند
	# 4.0ث والقائمة عند 17.4ث = 13.4ث فراغ على الشاشة بلا مؤشر).
	var _t_env0 := Time.get_ticks_msec()
	_make_environment()
	print("STEP environment=", Time.get_ticks_msec() - _t_env0, "ms at=", Time.get_ticks_msec())
	var _t_ui0 := Time.get_ticks_msec()
	_make_ui()
	print("STEP ui=", Time.get_ticks_msec() - _t_ui0, "ms at=", Time.get_ticks_msec())
	_splash_step("الواجهة", 0.15)
	await get_tree().process_frame
	var _t_g0 := Time.get_ticks_msec()
	_make_ground()
	_make_backdrop()
	print("STEP ground=", Time.get_ticks_msec() - _t_g0, "ms at=", Time.get_ticks_msec())
	_splash_step("الأرض", 0.30)
	await get_tree().process_frame
	# 22-12: فلاج تشخيصي للتصوير على الرندر السوفتوير — العشب والشجر بيخلّوا أول كادر ياخد دقايق.
	# الواجهة والمنصة والإضاءة زي ما هي.
	if not OS.get_cmdline_user_args().has("--lite"):
		_make_rocks()
		_splash_step("الصخور", 0.45)
		await get_tree().process_frame
		_make_grass()
		_splash_step("العشب", 0.62)
		await get_tree().process_frame
		_make_trees()
		_splash_step("الشجر", 0.82)
		await get_tree().process_frame
	_make_lights()
	_make_camera()
	_make_hero()
	_make_dust()
	_splash_step("جاهز", 1.0)
	_splash_finish()


# 26-12 (عيب مقاس على جهاز أندرويد): كل ليبل لازم خط بيغطي كل حروفه.
# NotoSansArabic مفيهاش لاتيني/%/· ، وkenney_future مفيهاش عربي ⇒ أي ليبل مختلط
# بيطلع □. الدالة دي بتمشي على كل Label وتصلّح الخط لو فيه حرف مش موجود.
func fix_font_coverage(root: Node) -> int:
	var plex: Font = load("res://fonts/IBMPlexSansArabic-Bold.ttf")
	if plex == null:
		return 0
	var fixed := 0
	for n in root.find_children("*", "Label", true, false) + root.find_children("*", "Button", true, false):
		var l := n as Control
		var ltxt: String = (l as Label).text if l is Label else ((l as Button).text if l is Button else "")
		if ltxt.strip_edges() == "":
			continue
		var f: Font = l.get_theme_font("font")
		if f == null:
			continue
		for i in ltxt.length():
			var cp := ltxt.unicode_at(i)
			if cp < 33:
				continue
			if (cp >= 0x200B and cp <= 0x200F) or (cp >= 0x2066 and cp <= 0x2069):
				continue
			if not f.has_char(cp):
				l.add_theme_font_override("font", plex)
				fixed += 1
				print("FONTFIX node=", l.name, " txt=", ltxt.substr(0, 30))
				break
	return fixed


func _make_font():
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)


# 28-12 (main): شاشة البداية — مش شاشة تحميل. عنوان + كاميرا بتقرب، ٢٫٥ ثانية وتختفي.
func _make_intro() -> void:
	if OS.get_cmdline_user_args().has("--nointro"):
		return
	var layer := CanvasLayer.new()
	layer.name = "Intro"
	layer.layer = 200
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.06, 1.0)
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	var box := VBoxContainer.new()
	box.anchor_right = 1.0
	box.anchor_bottom = 1.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	var title := Label.new()
	title.text = "أولامي زون"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font != null:
		title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.38))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "باتل رويال · الصحراء المصرية"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font != null:
		sub.add_theme_font_override("font", font)
	sub.add_theme_font_size_override("font_size", 26)
	sub.add_theme_color_override("font_color", Color(0.80, 0.84, 0.90))
	box.add_child(sub)
	var cred := Label.new()
	cred.text = "صناعة HONDA"
	cred.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font != null:
		cred.add_theme_font_override("font", font)
	cred.add_theme_font_size_override("font_size", 22)
	cred.add_theme_color_override("font_color", Color(0.62, 0.66, 0.72))
	box.add_child(cred)
	# ٢٩-١٢ (main ٠٢:٥٣): اتشال dolly الإنترو — كان بيزح الكاميرا لـ٠٫٨٦ من موضعها
	# بعد ٢٫٥ ثانية، يعني الكادر اللي بيتصوّر مش هو الكاميرا اللي اتظبطت.
	# 28-12: البانل الأسود بيفتح في النص التاني — البلدة تبان تحت العنوان (مش سواد سادة).
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(bg, "color:a", 0.0, 1.0)
	tw.tween_interval(0.1)
	tw.tween_property(box, "modulate:a", 0.0, 0.4)
	tw.tween_callback(layer.queue_free)
	print("INTRO shown ms=2500 hold_ms=1900 fade_ms=600 title=اولامي زون")


func _make_environment():
	var env = Environment.new()
	# 22-12: فلاج تشخيصي — شيدر السما الإجرائي (fbm 5 أوكتاف/بكسل) بيمنع تصوير القائمة على الرندر السوفتوير.
	# ده بيستبدل السما بلون ثابت وقت التصوير بس، والواجهة زي ما هي.
	if OS.get_cmdline_user_args().has("--plainbg"):
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.12, 0.16, 0.22)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.55, 0.60, 0.68)
		env.ambient_light_energy = 0.6
		return env
	SkyShade.make(env)
	if env.sky != null and env.sky.sky_material is ShaderMaterial:
		var sm = env.sky.sky_material as ShaderMaterial
		sm.set_shader_parameter("horizon_color", Color(0.50, 0.61, 0.76))
		sm.set_shader_parameter("top_color", Color(0.045, 0.10, 0.26))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.13
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.62, 0.70, 0.82)
	env.fog_light_energy = 0.9
	env.fog_density = 0.0055
	env.fog_depth_begin = 25.0
	env.fog_depth_end = 110.0
	env.fog_depth_curve = 1.0
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.85
	env.adjustment_contrast = 1.10
	env.adjustment_brightness = 1.0
	# ١-١-٢٧: SSAO مدعوم في Forward+ بس — على الموبايل كان بيطبع
	# "SSAO can only be enabled when using the Forward+ renderer" في كل تشغيل.
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = 1.6
		env.ssao_intensity = 2.2
	else:
		env.ssao_enabled = false
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.08
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _tex(path: String) -> Texture2D:
	# الاستيراد مش دايماً موجود على نسخة السكراتش — بنقرا الصورة وقت التشغيل.
	var t = load(path)
	if t is Texture2D:
		return t
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(path)) == OK:
		return ImageTexture.create_from_image(img)
	return null


func _make_ground():
	var plane = PlaneMesh.new()
	plane.size = Vector2(160, 160)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8
	# 26-12: شيدر menu_ground مش موجود في أي أرشيف — بديل StandardMaterial3D بنفس التكستشر.
	var m = StandardMaterial3D.new()
	# ٢٦-١٢ (طلب مهند: «تراب بجد»): PBR حقيقي CC0 بدل لون مسطح.
	# المصدر: polyhaven.com/a/dirt — dirt_diff_1k.jpg / dirt_nor_gl_1k.jpg / dirt_rough_1k.jpg
	# (ترخيص CC0، منقول من API الرسمي api.polyhaven.com/files/dirt).
	var _d := _tex("res://textures/pbr/dirt_diff_1k.jpg")
	var _dn := _tex("res://textures/pbr/dirt_nor_gl_1k.jpg")
	var _dr := _tex("res://textures/pbr/dirt_rough_1k.jpg")
	if _d != null:
		m.albedo_texture = _d
		m.uv1_scale = Vector3(40, 40, 1)
		if _dn != null:
			m.normal_enabled = true
			m.normal_texture = _dn
			m.normal_scale = 1.0
		if _dr != null:
			m.roughness_texture = _dr
			m.roughness = 1.0
	print("GROUND_PBR albedo=", _d != null, " normal=", _dn != null, " rough=", _dr != null, " src=polyhaven/dirt cc0 uv_scale=40")
	if _d == null:
		var _gc = load("res://textures/ground_color.jpg")
		if _gc != null:
			m.albedo_texture = _gc
			m.uv1_scale = Vector3(40, 40, 1)
	m.roughness = m.roughness if _dr != null else 0.95
	# ٢٨-١٢ (main ٩:١٢): قاعدة --egypt — أرض اللوبي تبقى رمل فاتح، مش تراب بني غامق.
	var _egy2: bool = not OS.get_cmdline_user_args().has("--caravanserai")
	if _egy2:
		m.albedo_color = Color(1.45, 1.36, 1.12)
		m.roughness = 1.0
	var mi = MeshInstance3D.new()
	mi.name = "LobbyGround"
	mi.mesh = plane
	mi.material_override = m
	mi.position = Vector3(0, -0.02, 0)
	add_child(mi)
	print("GROUND_MAT scene=menu name=LobbyGround albedo=", m.albedo_color,
		" tex=", (m.albedo_texture.resource_path if m.albedo_texture != null else "none"), " egypt=", _egy2)

	var platform = CylinderMesh.new()
	platform.top_radius = 2.20
	platform.bottom_radius = 2.30
	platform.height = 0.30
	platform.radial_segments = 48
	var pm = StandardMaterial3D.new()
	pm.albedo_color = Color(0.34, 0.31, 0.27)
	pm.roughness = 0.85
	var pmi = MeshInstance3D.new()
	pmi.mesh = platform
	pmi.material_override = pm
	pmi.position = Vector3(-1.15, 0.15, 0.35)
	# 28-12 (مهند): الفرعون على الأرض مش على بلوك — المنصة مش بتترسم.
	pmi.visible = false
	add_child(pmi)

	var cs1 = MeshInstance3D.new()
	var cq1 = PlaneMesh.new()
	cq1.size = Vector2(5.9, 5.9)
	cs1.mesh = cq1
	cs1.material_override = _blob_material(0.28)
	cs1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cs1.transform = Transform3D(Basis(Vector3.UP, 0.3), Vector3(-1.15, 0.015, 0.35))
	add_child(cs1)
	var cs2 = MeshInstance3D.new()
	var cq2 = PlaneMesh.new()
	cq2.size = Vector2(5.3, 5.3)
	cs2.mesh = cq2
	cs2.material_override = _blob_material(0.62)
	cs2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cs2.transform = Transform3D(Basis(Vector3.UP, 0.9), Vector3(-1.15, 0.02, 0.35))
	add_child(cs2)

	var top_disc = CylinderMesh.new()
	top_disc.top_radius = 2.20
	top_disc.bottom_radius = 2.20
	top_disc.height = 0.03
	top_disc.radial_segments = 64
	var tm = StandardMaterial3D.new()
	tm.albedo_color = Color(0.52, 0.47, 0.40)
	tm.roughness = 0.8
	var tmi = MeshInstance3D.new()
	tmi.mesh = top_disc
	tmi.material_override = tm
	tmi.position = Vector3(-1.15, 0.305, 0.35)
	tmi.visible = false
	add_child(tmi)

	var ring = TorusMesh.new()
	ring.inner_radius = 2.20
	ring.outer_radius = 2.345
	ring.rings = 48
	ring.ring_segments = 8
	var rm = StandardMaterial3D.new()
	rm.albedo_color = Color(0.851, 0.714, 0.290)
	rm.metallic = 0.62
	rm.roughness = 0.50
	rm.emission_enabled = true
	rm.emission = Color(0.851, 0.714, 0.290)
	rm.emission_energy_multiplier = 0.22
	var rmi = MeshInstance3D.new()
	rmi.mesh = ring
	rmi.material_override = rm
	rmi.position = Vector3(-1.15, 0.318, 0.35)
	rmi.scale = Vector3(1.0, 0.30, 1.0)
	rmi.visible = false
	add_child(rmi)


func _make_rocks():
	var ps = _scene_or_runtime("res://models/rock/moon_rock_01.scn")
	if ps == null:
		print("ROCK_MISSING res://models/rock/moon_rock_01_1k.gltf")
		return
	var inst = ps.instantiate()
	var src = null
	for c in inst.find_children("*", "MeshInstance3D", true, false):
		src = c
		break
	if src == null:
		return
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = src.mesh
	var mat = StandardMaterial3D.new()
	mat.albedo_texture = load("res://textures/rock.png")
	mat.roughness = 0.92
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	var mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var rng = RandomNumberGenerator.new()
	rng.seed = 991
	mm.instance_count = 18
	for i in 18:
		var ang = rng.randf() * TAU
		var dist = rng.randf_range(4.2, 26.0)
		var sc = rng.randf_range(0.35, 1.15)
		var basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(cos(ang) * dist, sc * 0.12, sin(ang) * dist - 2.0)))
	add_child(mmi)
	inst.queue_free()


func _make_grass():
	_grass_ring(Vector3(0, 0, -3.0), 3.3, 37.0, 16000, 0.8, 1.5, 7717, true, "res://textures/grass_card.png", Vector2(0.36, 0.32), 0.13)
	# خصلات قريبة من الكاميرا — دي اللي بتدي إحساس بالأرض تحت رجلك


func _load_tex(path: String) -> Texture2D:
	var t = load(path)
	if t != null:
		return t
	var img = Image.new()
	if img.load(path) == OK:
		return ImageTexture.create_from_image(img)
	return null


func _grass_ring(center: Vector3, r0: float, r1: float, count: int, smin: float, smax: float, seed_value: int, clear_path: bool, tex: String, card_size: Vector2, y_center: float):
	var card = PlaneMesh.new()
	card.size = card_size
	var m = StandardMaterial3D.new()
	m.albedo_texture = _load_tex(tex)
	if m.albedo_texture == null:
		m.albedo_texture = load("res://textures/grass_card.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = card
	mm.instance_count = count
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	var placed = 0
	for i in count:
		var ang = rng.randf() * TAU
		var dist = r0 + sqrt(rng.randf()) * (r1 - r0)
		var pos = Vector3(center.x + cos(ang) * dist, y_center, center.z + sin(ang) * dist)
		var keep = true
		if clear_path:
			if Vector2(pos.x + 1.15, pos.z - 0.35).length() < 3.4:
				keep = false
			var cx = -1.15 + sin((pos.z - 0.35) * 0.045) * 2.2
			if abs(pos.x - cx) < 1.5:
				keep = false
			if abs(pos.x + 1.15) < 4.5:
				keep = false
		if keep:
			var sc = rng.randf_range(smin, smax)
			var b = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc)
			mm.set_instance_transform(i, Transform3D(b, pos))
			var tint = Color(0.45, 0.55, 0.32).lerp(Color(0.30, 0.40, 0.22), rng.randf())
			mm.set_instance_color(i, tint)
			placed += 1
		else:
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -60.0, 0)))
	var mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# 28-12 (مهند): السعف مادة خضراء بسيطة (مش تكستشر ورق) — عشان النخلة تتقري من أول نظرة.
func _frond_material():
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(0.30, 0.46, 0.17)
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func _leaf_material():
	var m = StandardMaterial3D.new()
	# ٢٦-١٢: ورق PBR حقيقي CC0 — polyhaven.com/a/forest_leaves_02
	# ٢٦-١٢: ألوان forest_leaves_02 طلعت ورق خريفي بنّي (شكل الشجر بقى زيتوني ميت في الكادر).
	# رجعت ألوان الأوراق الخضراء، وخرطت عليها normal+roughness PBR للتفاصيل.
	var _ld := load("res://textures/pine_leaves.png")
	var _ln := _tex("res://textures/pbr/leaves_nor_gl_1k.jpg")
	var _lr := _tex("res://textures/pbr/leaves_rough_1k.jpg")
	if _ld != null:
		m.albedo_texture = _ld
		m.albedo_color = Color(0.70, 0.84, 0.52)
		if _ln != null:
			m.normal_enabled = true
			m.normal_texture = _ln
			m.normal_scale = 1.0
		if _lr != null:
			m.roughness_texture = _lr
	else:
		m.albedo_texture = load("res://textures/pine_leaves.png")
		m.albedo_color = Color(0.70, 0.84, 0.52)
	print("LEAF_PBR diff=", _ld != null, " normal=", _ln != null, " rough=", _lr != null, " src=polyhaven/forest_leaves_02 cc0")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.95
	m.vertex_color_use_as_albedo = true
	return m


func _bark_material():
	var m = StandardMaterial3D.new()
	# ٢٦-١٢ (طلب مهند: «شجر بجد»): لحاء PBR حقيقي CC0 — polyhaven.com/a/pine_bark
	var _d := _tex("res://textures/pbr/pinebark_diff_1k.jpg")
	var _n := _tex("res://textures/pbr/pinebark_nor_gl_1k.jpg")
	var _r := _tex("res://textures/pbr/pinebark_rough_1k.jpg")
	if _d != null:
		m.albedo_texture = _d
		if _n != null:
			m.normal_enabled = true
			m.normal_texture = _n
			m.normal_scale = 1.0
		if _r != null:
			m.roughness_texture = _r
	else:
		m.albedo_texture = load("res://textures/bark.png")
		m.albedo_color = Color(0.52, 0.45, 0.40)
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	print("BARK_PBR diff=", _d != null, " normal=", _n != null, " rough=", _r != null, " src=polyhaven/pine_bark cc0")
	return m


func _blob_material(a: float = 0.72) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_texture = load("res://textures/tree_blob.png")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0, 0, 0, a)
	m.no_depth_test = false
	return m


func _crown_mesh() -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng = RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 1100:
		var tt = float(i) / 1100.0
		var y = 0.64 + tt * 4.42
		var rad = lerp(6.4, 0.9, pow(tt, 0.55))
		var ang = rng.randf() * TAU
		var rr = rad * sqrt(rng.randf())
		var pos = Vector3(cos(ang) * rr, y, sin(ang) * rr)
		var size = rng.randf_range(0.55, 0.82)
		var quad = PlaneMesh.new()
		quad.size = Vector2(size, size)
		var rot = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.9, 0.9)) * Basis(Vector3.FORWARD, rng.randf_range(-0.6, 0.6))
		st.append_from(quad, 0, Transform3D(rot, pos))
	st.generate_normals()
	return st.commit()


func _make_trees():
	leaf_mat = _leaf_material()
	bark_mat = _bark_material()
	var crown = _crown_mesh()
	var blob_mat = _blob_material()
	var _frond_mat = _frond_material()
	var trunk = CylinderMesh.new()
	trunk.top_radius = 0.10
	trunk.bottom_radius = 0.30
	trunk.height = 7.8
	trunk.radial_segments = 8
	var rng = RandomNumberGenerator.new()
	rng.seed = 8080
	# 28-12 (مهند): نخيل وأكاسيا وشجيرات جافة بتوزيع عشوائي — مش صف صنوبر أوروبي.
	# ٢٠ شجرة: ١٢ نخلة + ٨ أكاسيا قصيرة، زوايا ومسافات عشوائية حوالين الساحة.
	for i in 9:
		# الكاميرا عند z=+9.6 وبتبص ناحية -Z. الشجر لازم يقع في المخروط اللي قدامها،
		# وإلا بيتولد كله ورا الكاميرا ومش بيبان (ده اللي حصل في الجولة الأولى).
		var ang = rng.randf_range(-0.42, 0.42)
		var dist = rng.randf_range(19.0, 44.0)
		var base = Vector3(-1.15 + sin(ang) * dist, 0, 9.6 - cos(ang) * dist)
		var s = rng.randf_range(0.75, 1.30)
		# 28-12 (مهند): الكراون الأخضر العريض ورا الفرعون كان بيتقري شجرة أوروبية.
		# الصحرا المصرية = نخل بس. كل الـ٩ نخلة، ومفيش تاج أخضر عريض.
		var is_palm: bool = true
		var tw = rng.randf_range(0.07, 0.09) if is_palm else rng.randf_range(0.10, 0.16)
		var bw = rng.randf_range(0.13, 0.18) if is_palm else rng.randf_range(0.22, 0.32)
		var th = rng.randf_range(6.4, 7.6) if is_palm else rng.randf_range(2.2, 3.0)
		var tk = CylinderMesh.new()
		tk.top_radius = tw
		tk.bottom_radius = bw
		tk.height = th
		tk.radial_segments = 9
		var lean = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.07))
		var rot = lean * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		if i < 4:
			print("TREE i=", i, " palm=", is_palm, " base=", base, " th=", snappedf(th, 0.01), " s=", snappedf(s, 0.01))
		var t1 = MeshInstance3D.new()
		t1.mesh = tk
		t1.material_override = bark_mat
		t1.transform = Transform3D(rot, base + Vector3(0, th * 0.5 * s, 0))
		add_child(t1)
		var top_y: float = th * s
		if is_palm:
			# سعف: ٩ كواد طويل مائل لتحت حوالين قمة الجذع
			for fi in 7:
				var fa: float = TAU * float(fi) / 9.0 + rng.randf_range(-0.18, 0.18)
				var fp := BoxMesh.new()
				fp.size = Vector3(2.3 * s, 0.05 * s, 0.34 * s)
				var fmi := MeshInstance3D.new()
				fmi.mesh = fp
				fmi.material_override = _frond_mat
				fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var fb := Basis(Vector3.UP, fa) * Basis(Vector3.RIGHT, -0.55)
				fmi.transform = Transform3D(fb, base + Vector3(0, top_y, 0) + Vector3(cos(fa), 0, sin(fa)) * 1.0 * s)
				add_child(fmi)
		else:
			var t2 = MeshInstance3D.new()
			t2.mesh = crown
			t2.material_override = leaf_mat
			t2.scale = Vector3(0.62, 0.14, 0.62)
			t2.transform = Transform3D(rot, base + Vector3(0, top_y * 0.92, 0))
			add_child(t2)
		var bq = PlaneMesh.new()
		bq.size = Vector2(11.0 * s, 8.6 * s)
		var bm = MeshInstance3D.new()
		bm.mesh = bq
		bm.material_override = blob_mat
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bm.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), base + Vector3(0, 0.035, 0))
		add_child(bm)
		var bq2 = PlaneMesh.new()
		bq2.size = Vector2(4.2 * s, 4.2 * s)
		var bm2 = MeshInstance3D.new()
		bm2.mesh = bq2
		bm2.material_override = _blob_material(0.55)
		bm2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bm2.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), base + Vector3(0, 0.03, 0))
		add_child(bm2)


func _make_lights():
	var key = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-34, 138, 0)
	key.light_color = Color(1.0, 0.90, 0.76)
	key.light_energy = 1.35
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 60.0
	add_child(key)
	var rim = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-16, -60, 0)
	rim.light_color = Color(0.55, 0.72, 1.0)
	rim.light_energy = 0.42
	rim.shadow_enabled = false
	add_child(rim)


func _is_portrait() -> bool:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	return vs.y > vs.x


func _make_hero():
	# 26-12 (عيب على الجهاز: «مفيش موديل في المنيو خالص»): الموديل القديم
	# (quaternius/animated_human.glb) مش بيتحمّل على الجهاز. بقى نفس موديل اللاعب
	# KayKit Knight — ٦٬٩٥٢ مثلث · ٧٦ كليب · بأنيميشن Idle جاهز.
	# ٢٦-١٢ (قرار مهند: «شخصيات حقيقية بجد»): الهيرو بقى Rocketbox واقعي (بشرة وملابس
	# بتكستشر ١٢٨٠×٧٢٠) بدل KayKit الكرتوني. الملف ٤٧٨ ك.ب بدل ٣٫٦ ميجا.
	# ٢٦-١٢: جرّبت Rocketbox Male_Adult_01 (٤٧٨ ك.ب) — طلع سيلويت أسود وبوضعية T مع
	# كليبات soldier_anim (الهيكل مش بياخدها). الجندي العسكري الواقعي عنده كليباته
	# الخاصة (١٥ كليب) وبيشتغل بالاسم — فهو هيرو المنيو.
	# 28-12 (main): الهيرو المرئي في المنيو كان Military_Rig (Bip01، ٨٠ عظمة، ١٥ كليب)
	# وده اللي كان بيظهر في وضع A — مش اللوبي. الفرعون المصحّح هو اللي أوزانه سليمة
	# (٥٢ عظمة، ١١ كليب جوّاه). البدائل بالترتيب لو الملف مش موجود.
	# 28-12 (مهند): اللي واقف في اللوبي لازم يكون نفس اللي بيلعب — rb-pharaoh-rifle.
	var path := "res://models/anim/UAL2_Standard.glb"
	if not ResourceLoader.exists(path):
		path = "res://models/anim/retargeted.res"
	if not ResourceLoader.exists(path):
		path = "res://assets/library/quaternius-characters/models__char__quaternius__Swat.glb"
	if not ResourceLoader.exists(path):
		path = "res://models/char/rocketbox/Male_Adult_05.glb"
	print("HERO_MENU_SRC path=", path)
	var ps: PackedScene = load(path)
	if ps == null:
		# الاستيراد مش دايماً شغال على الـmount ده — بنقرا الـglb وقت التشغيل.
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(path), st) == OK:
			var n3 := doc.generate_scene(st)
			if n3 != null:
				var packed := PackedScene.new()
				if packed.pack(n3) == OK:
					ps = packed
	if ps == null:
		print("HERO missing ", path)
		return
	var inst = ps.instantiate()
	# ٢٦-١٢ (main ١٠:١٤): الطول الحقيقي ١٫٨٤ م — مش نسبة من الشاشة.
	var _nh := 0.0
	for _mi in inst.find_children("*", "MeshInstance3D", true, false):
		var _ab: AABB = (_mi as MeshInstance3D).get_aabb()
		var _top: float = (_mi as Node3D).position.y + _ab.end.y
		_nh = maxf(_nh, _top)
	var _want_h := 1.34  # ٢٨-١٢ (main ٩:٢١): كان ١٫٨٤ — راسه تحت العنوان ورجليه مقطوعة
	var _sc := 0.42 if _nh <= 0.001 else (_want_h / _nh)
	inst.scale = Vector3(_sc, _sc, _sc)
	print("HERO_HEIGHT_M native=", snappedf(_nh, 0.001), " scale=", snappedf(_sc, 0.001), " height_m=", snappedf(_nh * _sc, 0.01))
	inst.position = Vector3(-1.15, 0.51, 1.25)
	inst.rotation.y = 0.21  # ٢٨-١٢ (main ٩:٢٥): ١٢° — والبندقية تحت مستوى الوش بالكاميرا
	# ٢٦-١٢ (عيب مهند: «دهبي بلا تكستشر»): كان فيه material_override دهبي على كل الميش
	# فطمس تكستشر الـglb. اتشال — الموديل بيرجع لمواده الأصلية. القياس تحت بيعدّ
	# الميش اللي مادته فيها تكستشر فعلي، ومش بيقول «متكستشر» إلا برقم.
	var nmesh := 0
	var ntex := 0
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		nmesh += 1
		var mm: Mesh = (mi as MeshInstance3D).mesh
		if mm != null:
			for si in mm.get_surface_count():
				var smat = mm.surface_get_material(si)
				if smat is BaseMaterial3D and (smat as BaseMaterial3D).albedo_texture != null:
					ntex += 1
					break
	add_child(inst)
	hero = inst
	inst.set_meta("src_glb", path)
	_hero_textures_and_gun(inst)
	# 26-12 (عيب على الجهاز: «الشخصية مش موجودة في المنيو خالص»): كانت مخفية في الوضع
	# الأفقي (٨٤٤×٣٩٠) بسطر _is_portrait(). بقت ظاهرة في الاتنين — في الأفقي أصغر
	# ومزحلقة للجنب عشان متغطيش الأزرار.
	var _portrait := _is_portrait()
	inst.visible = true
	if not _portrait:
		# ٢٦-١٢: على ٦٫٩ م من الكاميرا كان نص الجسم بس باين فوق الشريط السفلي
		# (الكادر أثبتها). المسافة بقت ٤٫٢ م ⇒ الجسم كامل جوه الكادر فوق الأزرار.
		# ٢٦-١٢: على ٤٫٢ م كان الراس بس فوق صف الأزرار (الكادر أثبتها). أبعد (٧٫٦ م)
		# وأكبر عشان الجسم كامل يقع فوق الأزرار — الحجم الظاهر = الارتفاع/المسافة.
		# ٢٦-١٢ (رفض مهند للكادر: «الراس والصدر بس فوق الأزرار»): الهيرو اتنقل
		# لعمود الشمال الفاضي (اللي كان مهدر) بدل النص. الأرقام محسوبة من زاوية
		# الكاميرا: مسافة ٥ م · إزاحة x = 0.74 × 1.515 × ٥ = ٥٫٦ م · الارتفاع لـ١٢٠ بكسل.
		# العمود الشمال الفاضي (طلب main): الشخصية على الأرض هناك، مش في النص.
		# على منصة ١٫٦ م: الرجلين بتبقى فوق صف الأزرار بدون ما نلمس الأزرار ولا الكاميرا.
		inst.position = Vector3(-1.15, 1.60, -1.4)
		# 27-12: ٢٫٩ × ١٫٨٤١ = ٥٫٣٤ م — الكاميرا كانت بتقطع الجسم.
		inst.scale = Vector3(1.0, 1.0, 1.0)
		inst.rotation.y = 0.0
	# 28-12 (main): القياس من الكادر نفسه — النسبة من ارتفاع الفيوبورت الفعلي مش من
	# مقاس الشاشة. المتصفح بيبني كانفس بمقاس مختلف عن النافذة، فالتقدير اليدوي بيغلط.
	# 28-12 (main): العمودي هو الأساس. العرضي بياخد نفس قيم العمودي في x/z
	# وبس pos.y بيتظبط على سطح البيدستال — من غير أي تجارب كاميرا.
	# ٢٩-١٢ (main ٠٢:٥٣): «وقف الحساب». البطل في نقطة ثابتة (origin)، والكاميرا ثابتة،
	# ومفيش _fit_hero_to_screen ولا dolly ولا scale — كل حساب كان محتاج قياس، وكل قياس
	# على ميش مربوط بيرجّع bind pose وبيغلط. الكاميرا الثابتة بتشيل المشكلة من الجذر.
	inst.scale = Vector3(1.0, 1.0, 1.0)
	# ٢٩-١٢ (main ٠٣:٠٥): الشاشة كانت مايلة شمال (تلتها اليمين فاضي) — البطل اتزح ٠٫٤٢ م
	# يمين ⇒ cx من ٠٫٥٤ لـ٠٫٦٠. الأرقام: العرض المرئي عند ٣٫٣٨ م = ٦٫٩٥ م،
	# و٠٫٠٦ من العرض = ٠٫٤١٧ م.
	inst.position = Vector3(0.390, 0.0, 0.0)
	inst.rotation.y = 0.0
	print("HERO_LAND fixed scale=1.0 pos=", inst.position)
	# 28-12 (مهند): الفرعون واقف على الأرض بظل — مش على بلوك عائم.
	if _hero_pedestal != null and is_instance_valid(_hero_pedestal):
		_hero_pedestal.visible = false
	var _fy := _hero_feet_y(inst)
	if _fy > -900.0:
		inst.position.y -= _fy
		print("HERO_GROUND feet_before=", snappedf(_fy, 0.01), " y_after=", snappedf(inst.position.y, 0.01))
	_hero_box_report.call_deferred(inst)
	print("HERO_NODE name=", inst.name, " scene=", inst.scene_file_path, " pos=", inst.global_position, " scale=", inst.scale.x, " visible=", inst.visible, " in_tree=", inst.is_inside_tree())
	print("HERO_MENU path=", path, " visible=", inst.visible, " portrait=", _portrait, " pos=", inst.position, " scale=", inst.scale.x)
	print("HERO textured=", ntex > 0, " meshes_textured=", ntex, "/", nmesh, " (مصدر: material.albedo_texture على سطح الميش)")
	var ap = null
	for a in inst.find_children("*", "AnimationPlayer", true, false):
		ap = a
		break
	if ap == null:
		# 26-12: ملف الشخصية مش جواه AnimationPlayer (Rocketbox بلا كليبات).
		# نبني المكتبة من ريج العسكري (٨٠ عظمة Bip01 بنفس الأسماء) ونشغّل Idle.
		var sdoc := GLTFDocument.new()
		var sst := GLTFState.new()
		var spath := "res://models/char/soldier_anim.glb"
		if sdoc.append_from_file(ProjectSettings.globalize_path(spath), sst) == OK:
			var sscn := sdoc.generate_scene(sst)
			if sscn != null:
				var lib := AnimationLibrary.new()
				for sa in sscn.find_children("*", "AnimationPlayer", true, false):
					var sap := sa as AnimationPlayer
					for nm2 in sap.get_animation_list():
						lib.add_animation(nm2, sap.get_animation(nm2).duplicate(true))
					break
				var nap := AnimationPlayer.new()
				inst.add_child(nap)
				nap.add_animation_library("", lib)
				var sk: Skeleton3D = null
				for x in inst.find_children("*", "Skeleton3D", true, false):
					sk = x
					break
				if sk != null:
					nap.root_node = nap.get_path_to(sk.get_parent())
				ap = nap
				print("HERO lib_clips=", lib.get_animation_list().size())
	# 27-12: مكتبة UAL الكاملة (٦١ كليب) — Military_Rig جواه ١٥ بس، والـ.res مش بيتحمّل خالص.
	if ap != null and ResourceLoader.exists("res://models/char/rocketbox/Male_Adult_06.glb"):
		var _ul_res: Resource = ResourceLoader.load("res://models/char/rocketbox/Female_Adult_01.glb")
		var ulib: AnimationLibrary = _ul_res as AnimationLibrary
		if ulib != null and not ap.has_animation_library("ual"):
			ap.add_animation_library("ual", ulib)
			print("HERO_UAL bound clips=", ap.get_animation_list().size())
	var anim_name := ""
	if ap != null:
		# 26-12: «أول كليب فيه idle» كان بيختار 2H_Melee_Idle (واقف بشوكة). الأولوية
		# للكليب المسمى Idle بالحرف، وبعده Unarmed_Idle، وبعدها أي idle.
		var _list: Array = (ap as AnimationPlayer).get_animation_list()
		# 28-12: --clip= من سطر الأوامر بيشغّل كليب معيّن (للفحص البصري).
		for _ca in OS.get_cmdline_user_args():
			if _ca.begins_with("--clip=") and _list.has(_ca.substr(7)):
				anim_name = _ca.substr(7)
				break
		for _want in ["Rifle_Idle", "Idle", "idle", "Idle_Loop", "Unarmed_Idle", "Standing_Idle", "2H_Melee_Idle"]:
			if _list.has(_want):
				anim_name = _want
				break
		if anim_name == "":
			# ٢٦-١٢: «أول كليب فيه idle» اختار Crouch_Idle_Loop (قرفصاء) — بنستثني القرفصاء والرقود.
			for nm in _list:
				var lnm := String(nm).to_lower()
				if lnm.contains("idle") and not lnm.contains("crouch") and not lnm.contains("prone") and not lnm.contains("down"):
					anim_name = String(nm)
					break
		print("HERO_CLIPS ", (ap as AnimationPlayer).get_animation_list())
		if anim_name != "":
			(ap as AnimationPlayer).play(anim_name)
			(ap as AnimationPlayer).get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	print("HERO spawned meshes=", nmesh, " anim=", anim_name, " ap=", ap != null)
	# ٢٦-١٢ (T-pose): قياس بالعظم والسكلتون — مش بالكادر.
	var apn := ap as AnimationPlayer
	if apn != null and anim_name != "":
		var skel: Skeleton3D = null
		for x in inst.find_children("*", "Skeleton3D", true, false):
			skel = x
			break
		var _sks := inst.find_children("*", "Skeleton3D", true, false)
		print("HERO_SKELS count=", _sks.size())
		for _sk1 in _sks:
			print("HERO_SKEL path=", inst.get_path_to(_sk1), " bones=", (_sk1 as Skeleton3D).get_bone_count())
		for _mi1 in inst.find_children("*", "MeshInstance3D", true, false):
			var _m := _mi1 as MeshInstance3D
			var _tgt := _m.get_node_or_null(_m.skeleton)
			print("HERO_MESH name=", _m.name, " skeleton_path=", _m.skeleton, " skin=", _m.skin != null,
				" target_is_skeleton=", (_tgt is Skeleton3D))
			# ٢٦-١٢ (سبب T-pose المقاس): مسار الميش كان ".." اللي بيوصل لـBip01 (عقدة عادية)
			# مش للـSkeleton3D، فالجلد مش بياخد وضعية العظام ⇒ الميش بيفضل على وضع التأسيس.
			# الهيكل بيتحرك فعلًا (اليد مشيت ٠٫٣٦ م/٠٫٥ ث) بس الميش مش متوصّل بيه.
			if skel != null and not (_tgt is Skeleton3D):
				_m.skeleton = _m.get_path_to(skel)
				print("HERO_MESH_FIX name=", _m.name, " new_path=", _m.skeleton,
					" resolves=", (_m.get_node_or_null(_m.skeleton) is Skeleton3D))
		var anim: Animation = apn.get_animation(anim_name)
		print("HERO_ANIM root_node=", apn.root_node, " tracks=", (anim.get_track_count() if anim != null else -1),
			" current=", apn.current_animation, " playing=", apn.is_playing())
		if anim != null:
			for ti in mini(2, anim.get_track_count()):
				print("HERO_TRACK[", ti, "] path=", anim.track_get_path(ti), " type=", anim.track_get_type(ti))
		var hb := -1
		if skel != null:
			for bi in skel.get_bone_count():
				var bn := String(skel.get_bone_name(bi)).to_lower()
				if bn.contains("hand") and bn.contains("r"):
					hb = bi
					break
			if hb < 0:
				hb = skel.get_bone_count() - 1
		var _p0 := Vector3.ZERO
		if skel != null and hb >= 0:
			_p0 = skel.get_bone_global_pose(hb).origin
		print("HERO_BONE name=", (skel.get_bone_name(hb) if skel != null and hb >= 0 else "nil"), " p0=", _p0)
		await get_tree().create_timer(0.5).timeout
		var _p1 := _p0
		if skel != null and hb >= 0:
			_p1 = skel.get_bone_global_pose(hb).origin
		print("HERO_ANIM_AFTER current=", apn.current_animation, " playing=", apn.is_playing(),
			" pos=", snappedf(apn.current_animation_position, 0.001), " p1=", _p1,
			" moved_m=", snappedf(_p0.distance_to(_p1), 0.0001))
		# ٢٦-١٢ (إثبات مش كادر): وضع العظام الحالي مقابل وضع التأسيس — الزاوية من الأفقي
		# لساعد اليد اليمين. T-pose = ٠° (الدراع أفقي). الوضع المتحرك لازم يبقى سالب.
		if skel != null and hb >= 0:
			var _sh := -1
			for bi in skel.get_bone_count():
				var bn2 := String(skel.get_bone_name(bi)).to_lower()
				if (bn2.contains("upperarm") or bn2.contains("arm")) and bn2.contains("r"):
					_sh = bi
					break
			if _sh >= 0:
				var _rest_h := skel.get_bone_global_rest(hb).origin
				var _rest_s := skel.get_bone_global_rest(_sh).origin
				var _now_h := skel.get_bone_global_pose(hb).origin
				var _now_s := skel.get_bone_global_pose(_sh).origin
				var _vr := _rest_h - _rest_s
				var _vn := _now_h - _now_s
				var _ar := rad_to_deg(atan2(_vr.y, Vector2(_vr.x, _vr.z).length()))
				var _an := rad_to_deg(atan2(_vn.y, Vector2(_vn.x, _vn.z).length()))
				print("HERO_ARM shoulder=", skel.get_bone_name(_sh), " hand=", skel.get_bone_name(hb),
					" rest_deg=", snappedf(_ar, 0.1), " pose_deg=", snappedf(_an, 0.1),
					" delta_deg=", snappedf(_an - _ar, 0.1), " len_rest=", snappedf(_vr.length(), 0.001),
					" len_pose=", snappedf(_vn.length(), 0.001))
				var _ua := skel.find_bone("Bip01 L UpperArm")
				var _fa := skel.find_bone("Bip01 L Forearm")
				if _ua >= 0 and _fa >= 0:
					var _u0: Vector3 = skel.get_bone_global_pose(_ua).origin
					var _u1: Vector3 = skel.get_bone_global_pose(_fa).origin
					var _ud := (_u1 - _u0).normalized()
					print("HERO_ARM2 upperarm_below_deg=", snappedf(-rad_to_deg(asin(clampf(_ud.y, -1.0, 1.0))), 0.1),
						" clip=", apn.current_animation)
	# 26-12: مكان الشخصية على الشاشة بالبكسل — عشان تتحط في كادر مقاس مش بالتخمين.
	var _cam := get_viewport().get_camera_3d()
	if _cam != null:
		var _sp := _cam.unproject_position((inst as Node3D).global_position + Vector3(0, 1.0, 0))
		print("HERO_VIS in_tree=", (inst as Node3D).is_visible_in_tree(), " meshes=", nmesh)
		var _feet: Vector2 = _cam.unproject_position((inst as Node3D).global_position)
		# ٢٦-١٢ (رقم تقديري اتشال): الطول بالبكسل جاي من قياس الفريم نفسه (بروب يخفي الهيرو
		# ويقيس الفرق) — مش من ثابت. السطر ده بيطبع اللي الكود عارفه: مقاس الهيرو ومكانه.
		print("HERO_SIZE scale=", snappedf(inst.scale.x, 0.01), " pos=", inst.position,
			" pedestal_top_y=1.60")
		print("HERO_FEET px=", _feet)
		print("HERO_SCREEN px=", _sp, " vp=", get_viewport().get_visible_rect().size, " cam_pos=", _cam.global_position, " cam_rot=", _cam.global_rotation_degrees)
	# ظل ناعم تحت الشخصية على المنصة
	var q = PlaneMesh.new()
	q.size = Vector2(0.9, 0.9)
	q.orientation = PlaneMesh.FACE_Y
	var sm := MeshInstance3D.new()
	sm.mesh = q
	var m2 := StandardMaterial3D.new()
	m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m2.albedo_texture = load("res://textures/tree_blob.png")
	m2.albedo_color = Color(0, 0, 0, 0.55)
	m2.cull_mode = BaseMaterial3D.CULL_DISABLED
	m2.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.material_override = m2
	sm.position = Vector3(0.0, 0.02, 0.0)
	add_child(sm)
	hero_shadow = sm
	# ٢٦-١٢: الهيرو واقف على منصة قصيرة (١٫٢ م) عشان الجسم كامل يبان فوق صف
	# الأزرار السفلي — الأرضية عند خط الأزرار بالظبط، فأي شخصية واقفة على الأرض
	# بتفقد رجليها. المنصة نفسها بتشرح الوضع (مش تعليق في الهوا).
	var ped := CylinderMesh.new()
	ped.top_radius = 0.80
	ped.bottom_radius = 0.92
	ped.height = 1.6
	ped.radial_segments = 32
	var pmi := MeshInstance3D.new()
	pmi.mesh = ped
	var pmat := StandardMaterial3D.new()
	var _pd := _tex("res://textures/pbr/dirt_diff_1k.jpg")
	if _pd != null:
		pmat.albedo_texture = _pd
		pmat.uv1_scale = Vector3(3, 3, 1)
	pmat.albedo_color = Color(0.62, 0.58, 0.52)
	pmat.roughness = 0.95
	pmi.material_override = pmat
	add_child(pmi)
	_hero_pedestal = pmi
	# 28-12 (مهند): الفرعون على الأرض مش على بلوك.
	pmi.visible = false
	pmi.position = Vector3(-1.15, 0.80, -1.4)
	print("HERO_PEDESTAL h=1.60 top_y=1.60 r=0.80")
	# ٢٦-١٢: الموديل الواقعي طلع سيلويت أسود في الكادر — ضوء بورتريه أمامي مخصص للهيرو.
	var hlight := OmniLight3D.new()
	hlight.light_energy = 3.2
	hlight.omni_range = 6.0
	hlight.light_color = Color(1.0, 0.96, 0.90)
	hlight.position = Vector3(0.0, 2.6, 1.8)
	add_child(hlight)
	print("HERO_LIGHT omni energy=3.2 range=6.0 pos=", hlight.position)
	# ٢٦-١٢: الظل كان بيتخفي في الوضع الأفقي (`_is_portrait()`) ⇒ «مفيش ظل تحت الشخصية».
	# بقى ظاهر في الاتنين، ومكانه بيتبع الشخصية.
	sm.visible = true


func _make_dust():
	var p = CPUParticles3D.new()
	p.amount = 80
	p.lifetime = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0
	p.direction = Vector3(0, 1, 0)
	p.spread = 40.0
	p.initial_velocity_min = 0.04
	p.initial_velocity_max = 0.18
	p.gravity = Vector3(0, 0.01, 0)
	p.scale_amount_min = 0.02
	p.scale_amount_max = 0.05
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.94, 0.82, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var quad = QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	quad.material = m
	p.mesh = quad
	p.position = Vector3(0, 1.6, 0)
	add_child(p)


func _glb_load(path: String) -> Node3D:
	# ١-١-٢٧: في الحزمة المصدّرة مفيش `.glb` خام — اللي بيتشحن هو المورد المستورد.
	# كان بيرجع null فيطبع LOBBY_BACKDROP missing للأربعة على الجهاز وهي موجودة في الشجرة.
	if ResourceLoader.exists(path):
		var _ps: Resource = load(path)
		if _ps is PackedScene:
			var _inst: Node = (_ps as PackedScene).instantiate()
			if _inst is Node3D:
				return _inst as Node3D
			if _inst != null:
				_inst.queue_free()
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(path), st) != OK:
		return null
	return doc.generate_scene(st) as Node3D


func _make_backdrop() -> void:
	# ٢٨-١٢ (main ٩:٢١): اللوبي كان رمل مسطح وسما. بلدة مصرية في الخلفية.
	var _dir := "res://models/buildings/egyptian/"
	var _picks := [["egy-house-02", Vector3(-9.5, 0.0, -17.0), 1.5],
		["arab-house-01", Vector3(-3.0, 0.0, -23.0), 1.7],
		["windcatcher", Vector3(4.0, 0.0, -19.0), 1.6],
		["minaret", Vector3(10.0, 0.0, -27.0), 2.1]]
	var _n := 0
	for _p in _picks:
		var _nd := _glb_load(_dir + String(_p[0]) + ".glb")
		if _nd == null:
			print("LOBBY_BACKDROP missing=", _p[0])
			continue
		_nd.scale = Vector3.ONE * float(_p[2])
		_nd.position = _p[1]
		_nd.rotation.y = randf_range(-0.5, 0.5)
		add_child(_nd)
		_n += 1
	print("LOBBY_BACKDROP n=", _n)


func _make_camera():
	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0, 1.05, 0)
	add_child(cam_pivot)
	cam = Camera3D.new()
	cam.fov = 60.0
	# ٢٩-١٢ (main ٠٢:٥٣): كاميرا لوبي **ثابتة** — مسافة وارتفاع وزاوية محسوبين مرة واحدة.
	# الأرقام من هندسة الإسقاط، مش من تجربة: البطل ٢٫٠٥٦ م عند scale=١، والهدف
	# ٣١٠ بكسل من ٥٤٠ (٠٫٥٧٤ من فوق ٩٠ لحد ٤٠٠).
	#   d = h / (2·tan(fov/2)·frac) = 2.056 / (1.1547 × 0.574) = 3.105 م
	#   pitch = −٦٫٢٣° عشان منتصف البطل (١٫٠٢٨ م) يقع على بكسل ٢٤٥.
	# cam_pivot عند y=1.05 ⇒ الإحداثي المحلي للكاميرا 0.15 عشان الارتفاع العالمي ١٫٢٠.
	cam.position = Vector3(0.0, 0.15, 3.380)
	cam.rotation_degrees = Vector3(-2.50, 0.0, 0.0)
	cam_pivot.add_child(cam)
	cam.current = true


# ٢٩-١٢: تقرير مستطيلات واجهة اللوبي — أرقام من الشجرة، مش تقدير من الكادر.
func _lobby_rect_report() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	print("LOBBY_VP vp=", get_viewport().get_visible_rect().size, " win=", get_window().size if get_window() != null else Vector2i.ZERO)
	for n in find_children("*", "Button", true, false):
		var b := n as Button
		if b == null or not b.is_visible_in_tree():
			continue
		if b.text == "" and b.name != "LobbyMenuBtn":
			continue
		var r: Rect2 = b.get_global_rect()
		if r.size.y <= 0.0:
			continue
		print("LOBBY_RECT btn=", b.text, " x=", snappedf(r.position.x, 1.0), " y=", snappedf(r.position.y, 1.0), " w=", snappedf(r.size.x, 1.0), " h=", snappedf(r.size.y, 1.0))
	for n in find_children("*", "PanelContainer", true, false):
		var pc := n as PanelContainer
		if pc == null or not pc.is_visible_in_tree():
			continue
		var r2: Rect2 = pc.get_global_rect()
		print("LOBBY_RECT panel x=", snappedf(r2.position.x, 1.0), " y=", snappedf(r2.position.y, 1.0), " w=", snappedf(r2.size.x, 1.0), " h=", snappedf(r2.size.y, 1.0))


# ٢٩-١٢ (main ٠٢:٥٦): الفيوبورت كان (844,474) في نافذة ٩٦٠×٥٤٠ — مش سترتش غلط، ده
# `stretch/mode=canvas_items` + `aspect=expand` والأساس ٨٤٤×٣٩٠. الحل من الكود وقت
# التشغيل، مش من `project.godot` (ممنوع نلمسه): على الديسكتوب بنلغي السترتش فيبقى
# الفيوبورت بمقاس النافذة بالظبط. على أندرويد/آي أو إس الأساس بيفضل زي ما هو.
func _fix_viewport_scale() -> void:
	var w := get_window()
	if w == null:
		return
	if OS.has_feature("android") or OS.has_feature("ios"):
		print("VIEWPORT kept mobile base=", get_viewport().get_visible_rect().size, " win=", w.size)
		return
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	print("VIEWPORT native mode=disabled win=", w.size)


# ٢٩-١٢ (main ٠٣:٠٠): «☰» ٤٤×٤٤ في الركن اليمين فوق، بيفتح الثمانية في لوحة فوق اللعبة.
# الأيقونة مرسومة بـ٣ مستطيلات مش حرف — الخط العربي مش مضمون فيه الرمز ☰.
func _make_lobby_menu(root: Control) -> void:
	var overlay := Control.new()
	overlay.name = "LobbyMenuOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	root.add_child(overlay)
	_lobby_menu_overlay = overlay
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box_style(Color(0.07, 0.09, 0.12, 0.97), Color(1.0, 0.86, 0.5, 0.8)))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(panel)
	var grid2 := GridContainer.new()
	grid2.columns = 2
	grid2.add_theme_constant_override("h_separation", 8)
	grid2.add_theme_constant_override("v_separation", 8)
	panel.add_child(grid2)
	for it in LOBBY_RAIL_ITEMS:
		var kind: String = it[1]
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(150, 44)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.text_direction = Control.TEXT_DIRECTION_RTL
		b.add_theme_font_size_override("font_size", 17)
		if font:
			b.add_theme_font_override("font", font)
		b.add_theme_color_override("font_color", Color(0.94, 0.95, 0.97))
		b.add_theme_stylebox_override("normal", _rail_style(Color(0.10, 0.13, 0.18, 0.92), Color(0.85, 0.72, 0.42, 0.55)))
		b.add_theme_stylebox_override("hover", _rail_style(Color(0.16, 0.20, 0.27, 0.96), Color(1.0, 0.86, 0.5, 1.0)))
		b.add_theme_stylebox_override("pressed", _rail_style(Color(0.06, 0.08, 0.11, 1.0), Color(1.0, 0.9, 0.6, 1.0)))
		b.pressed.connect(func():
			overlay.visible = false
			_open_panel(kind))
		grid2.add_child(b)
	overlay.gui_input.connect(func(e):
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			overlay.visible = false)
	var btn := Button.new()
	btn.name = "LobbyMenuBtn"
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.anchor_top = 0.0
	btn.anchor_bottom = 0.0
	btn.offset_left = -52.0
	btn.offset_right = -8.0
	btn.offset_top = 8.0
	btn.offset_bottom = 52.0
	btn.add_theme_stylebox_override("normal", _rail_style(Color(0.10, 0.13, 0.18, 0.92), Color(0.85, 0.72, 0.42, 0.7)))
	btn.add_theme_stylebox_override("hover", _rail_style(Color(0.18, 0.22, 0.30, 0.98), Color(1.0, 0.86, 0.5, 1.0)))
	btn.add_theme_stylebox_override("pressed", _rail_style(Color(0.06, 0.08, 0.11, 1.0), Color(1.0, 0.9, 0.6, 1.0)))
	root.add_child(btn)
	var bars := VBoxContainer.new()
	bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.alignment = BoxContainer.ALIGNMENT_CENTER
	bars.add_theme_constant_override("separation", 4)
	for _i in 3:
		var rr := ColorRect.new()
		rr.color = Color(1.0, 0.95, 0.75)
		rr.custom_minimum_size = Vector2(22, 3)
		rr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(rr)
	btn.add_child(bars)
	btn.pressed.connect(func(): overlay.visible = not overlay.visible)
	print("LOBBY_MENU btn=44x44 items=", LOBBY_RAIL_ITEMS.size(), " panel_cols=2")
	if OS.get_cmdline_user_args().has("--lobbymenu"):
		overlay.visible = true


func _make_ui():
	_fix_viewport_scale()
	var layer = CanvasLayer.new()
	add_child(layer)
	var root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var grad = Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.72))
	grad.set_color(1, Color(0, 0, 0, 0.0))
	var gt = GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var scrim = TextureRect.new()
	scrim.texture = gt
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.anchor_left = 0.0
	scrim.anchor_right = 1.0
	scrim.anchor_top = 0.0
	scrim.anchor_bottom = 0.34
	scrim.offset_left = 0
	scrim.offset_right = 0
	scrim.offset_top = 0
	scrim.offset_bottom = 0
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scrim)

	var title = Label.new()
	title.text = "أولامي زون"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.75))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("shadow_outline_size", 6)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 2
	title.offset_bottom = 46
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if font:
		title.add_theme_font_override("font", font)
	root.add_child(title)

	var sub = Label.new()
	sub.text = "صناعة HONDA"
	# ٢٦-١٢: الليبل ده بيتعمل من غير خط خالص (بيرث خط الثيم اللاتيني) ⇒ «صناعة» كانت □.
	# خط صريح من FONT_PATH (IBMPlex: عربي + لاتيني).
	var _subf: Font = load(FONT_PATH)
	if _subf != null:
		sub.add_theme_font_override("font", _subf)
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.82))
	sub.add_theme_constant_override("outline_size", 3)
	sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	sub.add_theme_constant_override("shadow_offset_x", 0)
	sub.add_theme_constant_override("shadow_offset_y", 2)
	# 23-12: «BY HONDA» كان فوق حروف العنوان — بقى ختم صغير في الركن
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# ٢٤-١٢ (main ١٠:٥٦): «صناعة HONDA» كان في الركن العلوي فوق الشمال وباين خارج التنسيق.
	# بقى ختم صغير أسفل شمال، بعيد عن العنوان وعن شريط الفريق.
	# 28-12 (مهند): كان متراكب مع سطر التراخيص تحت. بقى تحت العنوان على الشمال.
	sub.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	sub.offset_left = 12
	sub.offset_right = 170
	# ٢٩-١٢ (main ٠٦:٢٣): كان ٥٠–٧٠ وبيعض «الفريق ١/١» على ٨٤٤×٣٩٠.
	# بقى ٢٢–٤٠: تحت سطر OpenStreetMap (٦–١٨) وفوق شريط الفريق (٤٨+).
	sub.offset_top = 22
	sub.offset_bottom = 40
	root.add_child(sub)

	# 22-12: إسناد إلزامي — بيانات الخرائط من OpenStreetMap (ODbL). سطر صغير مش تقيل.
	var osm := Label.new()
	osm.text = "بيانات الخرائط © مساهمو OpenStreetMap · ODbL"
	osm.add_theme_font_size_override("font_size", 10)
	osm.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.55))
	# ٢٩-١٢ (main ٠٣:٠٥): كانت تحت شمال ومقطوعة — الدوك بيغطيها على ٣٩٠ (الدوك ٣١٤،
	# والنص ٣٧٠..٣٨٦). بقت في الركن الشمال فوق، جنب «صناعة HONDA».
	osm.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	osm.offset_left = 10
	osm.offset_top = 6
	osm.offset_right = 270
	osm.offset_bottom = 26
	var _osmf: Font = load(FONT_PATH)
	if _osmf != null:
		osm.add_theme_font_override("font", _osmf)
	root.add_child(osm)

	# 22-12: سطر واحد يقول اللعبة إيه لأول واحد يفتحها
	var desc = Label.new()
	# ٢٩-١٢: حجم الماتش (match_players) مش السقف التقني (players_cap).
	var _mp_lb := 30
	var _mf := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if _mf != null:
		var _mj = JSON.parse_string(_mf.get_as_text())
		_mf.close()
		if _mj is Dictionary and (_mj as Dictionary).has("match_players"):
			_mp_lb = int(_mj["match_players"])
	desc.text = "باتل رويال | " + _ar_digits(str(_mp_lb)) + " لاعب | آخر واحد واقف يفوز"
	desc.add_theme_font_size_override("font_size", 18)
	desc.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	desc.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	desc.add_theme_constant_override("outline_size", 3)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	desc.offset_top = 50
	desc.offset_bottom = 70
	if font:
		desc.add_theme_font_override("font", font)
	root.add_child(desc)

	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	# 23-12 (كادر ١١:٤٩): الحاوية كانت بعرض ٤٢٠ على شاشة ٣٩٠ ومثبتة عند y=172،
	# فكل الواجهة كانت مزنوقة فوق وبره الشاشة ٣٠ بكسل. بقت نسبية: ٦٪ هامش وتمركز عند ٣٦٪.
	# 27-12: زرار ابدأ تحت شمال زي ببجي (٣٪–١٨٪ عرضًا، ٧٩٪–٩٠٪ طولًا).
	box.anchor_left = 0.02
	box.anchor_right = 0.40
	# ٢٤-١٢ (main ١٠:٥٦): العامود كان يبدأ عند ٢٠٪ (٧٨px) وسطر «باتل رويال…» عند ٨٠–١٠٨px،
	# فشريط الأوضاع وسطر الخريطة كانوا مرسومين فوقه. بقى يبدأ تحت السطر عند ٢٨.٥٪.
	# ٢٩-١٢ (قرار main): صف الأنماط بقى تحت الشريط مباشرة في العمود الشمال.
	# ٢٩-١٢ (عيب مقيس): كان مربوط بنسبة من فوق (0.5696) والشريط والأزرار مربوطين
	# بإزاحات من تحت ⇒ لما الفيوبورت بقى ٥٤٠ وقف صف الأنماط تحت الشريط بـ٢٤ بكسل.
	# بقى زي جيرانه: مرساة تحت + إزاحة ثابتة ⇒ الترتيب ثابت على أي ارتفاع.
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = 0
	box.offset_right = 0
	box.offset_top = -230.0
	box.offset_bottom = -186.0
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_END
	box.add_theme_constant_override("separation", 4)
	box.custom_minimum_size = Vector2(0, 0)
	box.add_theme_constant_override("separation", 6)
	root.add_child(box)
	_measure_safe_bottom.call_deferred(box)
	_make_lobby_rail(root)
	_make_mode_bar(box)
	_make_squad_panel(root)


	# حقل إدخال واضح: عنوان صغير جوّاه فوق، سطح غاطس أغمق من الأزرار،
	# حد رفيع فاتح، وخط ذهبي تحته. مستحيل يتلخبط مع زرار.
	var ip = LineEdit.new()
	ip.placeholder_text = "عنوان الغرفة"
	ip.custom_minimum_size = Vector2(0, 52)
	ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip.add_theme_font_size_override("font_size", 18)
	if font:
		ip.add_theme_font_override("font", font)
	ip.add_theme_color_override("font_color", Color(0.91, 0.886, 0.84))
	ip.add_theme_color_override("font_placeholder_color", Color(0.541, 0.514, 0.471))
	ip.add_theme_color_override("caret_color", Color(1.0, 0.82, 0.4))
	ip.add_theme_color_override("selection_color", Color(1.0, 0.82, 0.4, 0.35))
	ip.text_direction = Control.TEXT_DIRECTION_AUTO
	ip.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ip.add_theme_stylebox_override("normal", _field_style(Color(0.85, 0.70, 0.36, 0.60)))
	ip.add_theme_stylebox_override("focus", _field_style(Color(1.0, 0.82, 0.40, 0.98)))
	ip.add_theme_stylebox_override("read_only", _field_style(Color(0.85, 0.70, 0.36, 0.35)))

	var ph = Label.new()
	ph.text = "اكتب العنوان هنا"
	ph.add_theme_font_size_override("font_size", 22)
	ph.add_theme_color_override("font_color", Color(0.541, 0.514, 0.471))
	ph.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font:
		ph.add_theme_font_override("font", font)
	ph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ph.offset_left = 18
	ph.offset_right = -18
	ph.offset_top = 0
	ph.offset_bottom = 0
	ph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ip.add_child(ph)
	ip.text_changed.connect(func(t): ph.visible = t.strip_edges() == "")


	var uline = ColorRect.new()
	uline.color = Color(1.0, 0.78, 0.34, 0.85)
	uline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	uline.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	uline.offset_left = 16
	uline.offset_right = -16
	uline.offset_top = -9
	uline.offset_bottom = -6
	ip.add_child(uline)
	ip.focus_entered.connect(func(): uline.color = Color(1.0, 0.9, 0.6, 1.0))
	ip.focus_exited.connect(func(): uline.color = Color(1.0, 0.78, 0.34, 0.85))
	var adv = VBoxContainer.new()
	adv.add_theme_constant_override("separation", 10)
	adv.visible = false
	adv.add_child(ip)

	# ===== ٢٤-١٢ (بندان ١٤ و٣٥): اسم الخريطة + اختيار منطقة الهبوط =====
	ZP.ensure_loaded()
	for _pa2 in OS.get_cmdline_user_args():
		if _pa2.begins_with("--pick="):
			ZP.chosen = int(_pa2.substr(7))
			ZP.save()
			print("PICKTEST set=", ZP.chosen, " name=", ZP.chosen_name())
	# ٢٤-١٢ (main ١٠:٥٦): كانوا ٣ سطور منفصلة بخط ٢٦px (٣×٥٦px) فوق شبكة المواقع،
	# فالعامود كله بيتصغّر لـ٣٢٪ والكلام يتداخل. بقى سطر واحد ٢٠px.
	var hdrlab = Label.new()
	hdrlab.text = "الخريطة: " + ZP.map_ar + "  |  منطقة الهبوط: " + ZP.chosen_name()
	hdrlab.add_theme_font_size_override("font_size", 12)
	hdrlab.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62))
	hdrlab.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hdrlab.add_theme_constant_override("outline_size", 3)
	hdrlab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font:
		hdrlab.add_theme_font_override("font", font)
	# 28-12 (مهند): سطر الخريطة كان متراكب مع شريط الأوضاع في العمود الضيق.
	# بقى شريط بعرض الشاشة فوق أزرار المناطق بالظبط.
	# خلفية داكنة تحت السطر — على الرمل الفاتح الخط الذهبي بيغرق.
	var hdr_chip := PanelContainer.new()
	hdr_chip.add_theme_stylebox_override("panel", _box_style(Color(0.07, 0.09, 0.12, 0.92), Color(1.0, 0.86, 0.5, 0.6)))
	hdr_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_chip.add_child(hdrlab)
	hdrlab.add_theme_constant_override("outline_size", 0)
	root.add_child(hdr_chip)
	# ٢٩-١٢ (قرار main ٠٢:٥٤): الشريط اتنقل للعمود الشمال — النص يتفضّى للبطل.
	# الترتيب: الشريط فوق، بعده الأنماط، بعدهم أزرار الخريطة.
	hdr_chip.anchor_left = 0.02
	hdr_chip.anchor_right = 0.40
	hdr_chip.anchor_top = 1.0
	hdr_chip.anchor_bottom = 1.0
	hdr_chip.offset_left = 0.0
	hdr_chip.offset_right = 0.0
	hdr_chip.offset_top = -277.0
	hdr_chip.offset_bottom = -238.0

	var grid = GridContainer.new()
	# ٢٤-١٢: ٣ أعمدة × ٢ صفوف بدل ٢×٣ — يوفر ~٥٠px من ارتفاع العامود
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 24-12 (main ١٢:٥٤): العمود أطول من 390 ارتفاع بـ138px. سطر المواقع خرج من العمود
	# وبقى شريط سفلي بعرض الشاشة — تحرير ~78px بدون أي تصغير، والعمود يدخل 1.0.
	add_child(grid)
	grid.anchor_left = 0.02
	grid.anchor_right = 0.40
	grid.anchor_top = 1.0
	grid.anchor_bottom = 1.0
	grid.offset_left = 0.0
	grid.offset_right = 0.0
	# 28-12 (مهند): المناطق فوق زرار البدء مش تحته.
	grid.offset_top = -178.0
	grid.offset_bottom = -84.0
	var site_btns: Array = []
	for si in ZP.SITES.size():
		var idx: int = si
		var sb = Button.new()
		sb.text = ZP.SITES[si]
		sb.custom_minimum_size = Vector2(0, 44)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		sb.add_theme_font_size_override("font_size", 13)
		sb.clip_text = true
		if font:
			sb.add_theme_font_override("font", font)
		sb.pressed.connect(func():
			ZP.chosen = idx
			ZP.save()
			hdrlab.text = "الخريطة: " + ZP.map_ar + "  |  منطقة الهبوط: " + ZP.chosen_name()
			for k2 in site_btns.size():
				var bb: Button = site_btns[k2]
				var on: bool = k2 == ZP.chosen
				bb.add_theme_stylebox_override("normal", _box_style(Color(0.42, 0.34, 0.10, 0.96) if on else Color(0.18, 0.21, 0.27, 0.92), Color(1, 0.86, 0.5, 1.0) if on else Color(0.75, 0.80, 0.90, 0.55)))
				bb.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72) if on else Color(0.88, 0.91, 0.96))
		)
		var on0: bool = si == ZP.chosen
		sb.add_theme_stylebox_override("normal", _box_style(Color(0.42, 0.34, 0.10, 0.96) if on0 else Color(0.18, 0.21, 0.27, 0.92), Color(1, 0.86, 0.5, 1.0) if on0 else Color(0.75, 0.80, 0.90, 0.55)))
		sb.add_theme_stylebox_override("hover", _box_style(Color(0.52, 0.42, 0.14, 0.98), Color(1, 0.9, 0.55, 1.0)))
		sb.add_theme_stylebox_override("pressed", _box_style(Color(0.36, 0.29, 0.09, 1.0), Color(1, 0.8, 0.4, 1.0)))
		sb.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72) if on0 else Color(0.88, 0.91, 0.96))
		grid.add_child(sb)
		site_btns.append(sb)
	print("LOBBY sites=", ZP.SITES.size(), " default=", ZP.chosen_name(), " map=", ZP.map_ar)
	_make_lobby_menu(root)
	_lobby_rect_report.call_deferred()


	# 23-12 (main ١١:٤٠): زرار «افتح أوضة لأصحابك» كان بينادي Net.open("host")،
	# بيفتح سيرفر ENet ويطبع «السيرفر شغال على بورت 24545»، والقائمة بتختفي والشاشة
	# تبقى سودا فاضية لآخر الجلسة — مفيش كود أوضة ولا شاشة انتظار ولا زرار رجوع.
	# القرار: الزرار بيتشال، ومكانه لافتة «قريب» مش قابلة للضغط لحد ما الأوضة تتعمل.
	var actions = [
		["ابدأ المباراة", func(): _goto_char_select(), true],
	]
	for a in actions:
		var b = Button.new()
		b.text = a[0]
		b.custom_minimum_size = Vector2(0, 64 if a[2] else 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 30 if a[2] else 20)
		if font:
			b.add_theme_font_override("font", font)
		b.add_theme_color_override("font_color", Color(0.09, 0.08, 0.05) if a[2] else Color(0.92, 0.94, 0.97))
		var pk: String = "Grey"
		var tn: Color = Color(1.0, 0.86, 0.55, 1.0) if a[2] else Color(0.72, 0.80, 0.92, 1.0)
		b.add_theme_stylebox_override("normal", _kenney_box(pk, "button_rectangle_depth_flat", tn))
		b.add_theme_stylebox_override("hover", _kenney_box(pk, "button_rectangle_depth_gradient", tn * 1.08))
		b.add_theme_stylebox_override("pressed", _kenney_box(pk, "button_rectangle_depth_border", tn * 0.82))
		# 24-12 (مراجع زون): فيدباك لمس فوري — الزرار بيصغر ٤٪ في ٦٠ms ويرجع في ١٠٠ms،
		# وقفل اللمس المكرر أثناء التنفيذ (كان الضغط بيستجيب في 2.0ث بلا أي إحساس).
		b.button_down.connect(func():
			b.pivot_offset = b.size * 0.5
			var tw := create_tween()
			tw.tween_property(b, "scale", Vector2(0.96, 0.96), 0.06)
		)
		b.button_up.connect(func():
			var tw := create_tween()
			tw.tween_property(b, "scale", Vector2.ONE, 0.10)
		)
		b.pressed.connect(_on_press.bind(a[1]))
		# 28-12 (مهند): الزرار الأساسي في اللعبة = أكبر حاجة في الشاشة وفي نصها تحت.
		# عرض ٨٠٪ (١٠٪–٩٠٪) وارتفاع ٦٤ بكسل، وعلى ١٢ بكسل من تحت.
		if _play_dock == null:
			_play_dock = VBoxContainer.new()
			_play_dock.anchor_left = 0.10
			_play_dock.anchor_right = 0.90
			_play_dock.anchor_top = 1.0
			_play_dock.anchor_bottom = 1.0
			_play_dock.offset_left = 0.0
			_play_dock.offset_right = 0.0
			_play_dock.offset_top = -76.0
			_play_dock.offset_bottom = -12.0
			root.add_child(_play_dock)
		_play_dock.add_child(b)

	var soon := Label.new()
	# ٢٤-١٢ (قرار مهند): على armv7 بنسيب اللعبة شغالة بالبوتات، وبنقول للمستخدم إن الجماعي محتاج جهاز أحدث.
	soon.text = "غرفة الأصدقاء — قريباً" if FusionCfg.supported() else FusionCfg.unsupported_notice()
	soon.custom_minimum_size = Vector2(0, 34)
	soon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	soon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	soon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	soon.add_theme_font_size_override("font_size", 18)
	if font:
		soon.add_theme_font_override("font", font)
	soon.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94, 1.0))
	# 24-12 (main ١:٢٧): اللافتة كانت نص سايب على الخلفية فبتبان كأنها سطر باهت فوق
	# الزر. بقت شيب بخلفية وحدود وفاصل ١٦ وحدة قبلها وبعدها — قاطعة على أي مقاس.
	var soon_chip := PanelContainer.new()
	soon_chip.add_theme_stylebox_override("panel", _box_style(Color(0.10, 0.13, 0.18, 0.92), Color(0.65, 0.80, 1.0, 0.55)))
	soon_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	soon_chip.add_child(soon)
	# 24-12: اللافتة مخفية — مكانها في سطر الرأس، وتوفير ~٣٤px من ارتفاع العمود
	soon_chip.visible = true
	var gap_a := Control.new()
	gap_a.custom_minimum_size = Vector2(0, 3)
	gap_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap_b := Control.new()
	gap_b.custom_minimum_size = Vector2(0, 3)
	gap_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(gap_a)
	box.add_child(soon_chip)
	soon_chip.visible = false
	box.add_child(gap_b)

	var joinb = Button.new()
	joinb.text = "انضم إلى غرفة بعنوان"
	joinb.custom_minimum_size = Vector2(0, 44)
	joinb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	joinb.alignment = HORIZONTAL_ALIGNMENT_CENTER
	joinb.add_theme_font_size_override("font_size", 24)
	if font:
		joinb.add_theme_font_override("font", font)
	joinb.add_theme_color_override("font_color", Color(0.92, 0.94, 0.97))
	joinb.add_theme_stylebox_override("normal", _box_style(Color(0.20, 0.24, 0.31, 0.94), Color(1, 0.86, 0.5, 0.88)))
	joinb.add_theme_stylebox_override("hover", _box_style(Color(0.27, 0.32, 0.40, 0.97), Color(1, 0.9, 0.55, 1.0)))
	# 22-12: العنوان الافتراضي من الملف اللي على النت، ولو مش جاهز بنستنى الإشارة
	if NetConfig.server_url() != "":
		ip.text = NetConfig.server_url()
	NetConfig.resolved.connect(func():
		if ip.text.strip_edges() == "":
			ip.text = NetConfig.server_url()
	)
	joinb.pressed.connect(func(): Net.open("client", ip.text))
	adv.add_child(joinb)

	var advbtn = Button.new()
	advbtn.text = "إعدادات متقدمة ↓"
	advbtn.custom_minimum_size = Vector2(420, 32)
	advbtn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	advbtn.add_theme_font_size_override("font_size", 20)
	if font:
		advbtn.add_theme_font_override("font", font)
	advbtn.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92))
	advbtn.add_theme_stylebox_override("normal", _box_style(Color(0.16, 0.20, 0.26, 0.85), Color(0.65, 0.80, 1.0, 0.55)))
	advbtn.add_theme_stylebox_override("hover", _box_style(Color(0.22, 0.28, 0.36, 0.95), Color(0.75, 0.88, 1.0, 1.0)))
	advbtn.pressed.connect(func():
		adv.visible = not adv.visible
		advbtn.text = "إعدادات متقدمة ▴" if adv.visible else "إعدادات متقدمة ↓")
	# 24-12 (main ١:٠٦): الزر خرج من العمود (كان بيمنع الشريط السفلي يدخل) وبقى في العمود الشمال
	add_child(advbtn)
	# ٢٩-١٢ (main ٠٣:٠٠): خرج من العمود الشمال خالص — بقى في الشريط العلوي يمين،
	# جنب «☰»، بارتفاع ٤٤. على ٣٩٠ كان بيتراكب مع الشريط وصف الأنماط (٦ و٢١ بكسل).
	advbtn.anchor_left = 1.0
	advbtn.anchor_right = 1.0
	advbtn.anchor_top = 0.0
	advbtn.anchor_bottom = 0.0
	advbtn.offset_left = -224.0
	advbtn.offset_right = -64.0
	# ٢٩-١٢: النص بيفرض عرض ١٨٩ مش ١٦٠، والزرار كان بيتمدّد لليمين فوق «☰» ١٣ بكسل.
	# بقى بيتمدّد لليسار من حرفه اليمين ⇒ الفاصل ١٢ بكسل ثابت.
	advbtn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	advbtn.offset_top = 8.0
	advbtn.offset_bottom = 52.0
	advbtn.custom_minimum_size = Vector2(160, 44)

	var fpsb = Button.new()
	fpsb.custom_minimum_size = Vector2(240, 40)
	# 24-12: عدّاد الإطارات تشخيصي — مخفي من القائمة (يتفتح من الإعدادات المتقدمة)
	fpsb.visible = false
	fpsb.text = "عرض الإطارات: " + ("مفعّل" if (Engine.has_meta("show_fps") and bool(Engine.get_meta("show_fps"))) else "مقفول")
	fpsb.alignment = HORIZONTAL_ALIGNMENT_CENTER
	fpsb.add_theme_font_size_override("font_size", 18)
	if font:
		fpsb.add_theme_font_override("font", font)
	fpsb.add_theme_color_override("font_color", Color(0.94, 0.95, 0.97))
	fpsb.add_theme_stylebox_override("normal", _box_style(Color(0.16, 0.20, 0.26, 0.94), Color(0.65, 0.80, 1.0, 0.75)))
	fpsb.add_theme_stylebox_override("hover", _box_style(Color(0.22, 0.28, 0.36, 0.97), Color(0.75, 0.88, 1.0, 1.0)))
	fpsb.add_theme_stylebox_override("pressed", _box_style(Color(0.12, 0.16, 0.22, 1.0), Color(0.65, 0.80, 1.0, 1.0)))
	fpsb.pressed.connect(func():
		Sfx.flat("ui/toggle")
		var now_on := not (Engine.has_meta("show_fps") and bool(Engine.get_meta("show_fps")))
		Engine.set_meta("show_fps", now_on)
		fpsb.text = "عرض الإطارات: " + ("مفتوح" if now_on else "مقفول"))
	fpsb.custom_minimum_size = Vector2(420, 44)
	adv.add_child(fpsb)

	# ===== بند ٦ + ٤ (قايمة هوندا): اختيارات حقيقية في اللعب =====
	# كل صف = قايمة من `Settings` نفسها (مصدر واحد للحقيقة)، والدوس بيلفّ على
	# الاختيارات المتاحة فعلًا وبيكتب الاختيار على القرص فورًا.
	var rows := [
		["الخريطة", "map_id", Settings.MAPS],
		["السلاح", "weapon_id", Settings.WEAPONS],
		["سكن السلاح", "weapon_skin", Settings.WEAPON_SKINS],
		["شكل الطائرة", "plane_skin", Settings.PLANE_SKINS],
		["شكل الباراشوت", "chute_skin", Settings.CHUTE_SKINS],
		["الشخصية", "character_id", Settings.CHARACTERS],
	]
	for row in rows:
		var rtitle: String = row[0]
		var key: String = row[1]
		var opts: Array = row[2]
		var b2 = Button.new()
		b2.custom_minimum_size = Vector2(420, 44)
		b2.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b2.add_theme_font_size_override("font_size", 17)
		if font:
			b2.add_theme_font_override("font", font)
		b2.add_theme_color_override("font_color", Color(0.94, 0.95, 0.97))
		b2.add_theme_stylebox_override("normal", _box_style(Color(0.16, 0.20, 0.26, 0.94), Color(0.65, 0.80, 1.0, 0.75)))
		b2.add_theme_stylebox_override("hover", _box_style(Color(0.22, 0.28, 0.36, 0.97), Color(0.75, 0.88, 1.0, 1.0)))
		b2.add_theme_stylebox_override("pressed", _box_style(Color(0.12, 0.16, 0.22, 1.0), Color(0.65, 0.80, 1.0, 1.0)))
		var label_of := func(v: String) -> String:
			return v
		b2.text = "%s: %s (%d خيار)" % [rtitle, label_of.call(str(Settings.get(key))), opts.size()]
		b2.pressed.connect(func():
			var cur: String = str(Settings.get(key))
			var idx: int = opts.find(cur)
			idx = (idx + 1) % opts.size()
			Settings.set(key, str(opts[idx]))
			Settings.save_cfg()
			b2.text = "%s: %s (%d خيار)" % [rtitle, str(Settings.get(key)), opts.size()]
			print("SETTINGS_PICK ", key, "=", Settings.get(key)))
		adv.add_child(b2)
	box.add_child(adv)

	var info = Label.new()
	info.text = Net.status
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92))
	if font:
		info.add_theme_font_override("font", font)
	box.add_child(info)
	Net.changed.connect(func(): info.text = Net.status)

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	var tw = create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.7)


# 23-12 (main ١١:٤٨): Kenney UI كان ١٨٧٨ ملف على الديسك وصفر مرجع من الكود.
# دي أول وصلة حقيقية: أزرار الواجهة بقت StyleBoxTexture من باك Kenney نفسه.
const KENNEY_UI := "res://assets/ui/kenney_ui/PNG/"
var _kenney_cache := {}

func _kenney_box(pack: String, file: String, tint: Color) -> StyleBoxTexture:
	var key := pack + "/" + file
	var tex: Texture2D = _kenney_cache.get(key)
	if tex == null:
		var rp := KENNEY_UI + pack + "/Default/" + file + ".png"
		tex = load(rp)
		if tex == null:
			# 23-12: ملفات kenney_ui اتنسخت من غير أي .import (صفر ملف استيراد)،
			# فـload() بترجع null واللوحة مش بتترسم. القراءة المباشرة مش محتاجة استيراد.
			var img := Image.load_from_file(rp)
			if img != null:
				tex = ImageTexture.create_from_image(img)
		_kenney_cache[key] = tex
	var sb = StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 10
	sb.texture_margin_right = 10
	sb.texture_margin_top = 10
	sb.texture_margin_bottom = 10
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	sb.modulate_color = tint
	return sb


func _field_style(border: Color) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.02, 0.03, 0.045, 0.94)
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(8)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 40
	s.content_margin_bottom = 6
	return s



# قياس المنطقة الآمنة: آخر عنصر لازم يبعد 48 بكسل شاشة عن حد الشاشة (شريط إيماءات أندرويد)
func _measure_safe_bottom(box: Control) -> void:
	# 22-12: كانت بتتنادى قبل ما العقدة تدخل الشجرة فـget_tree() بيرجع null وبيطبع خطأ كل تشغيل
	if not is_inside_tree():
		await tree_entered
	await get_tree().process_frame
	for c3 in box.get_children():
		var cc3 := c3 as Control
		if cc3 != null:
			cc3.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	await get_tree().process_frame
	await get_tree().process_frame
	# 24-12 (main ١:٢٧): على الشاشات القصيرة (٨٤٤×٣٩٠) العمود أطول من الشاشة،
	# فآخر عنصر (زر «إعدادات متقدمة») كان بيطلع بره الكادر. بقى فيه ملاءمة محسوبة:
	# لو ارتفاع العمود أكبر من المساحة المتاحة بنصغّره بنسبة k حوالين حرفه العلوي.
	var vp := get_viewport().get_visible_rect().size
	if vp.y > 0.0:
		# 24-12: الملاءمة كانت بتتحسب قبل ما آخر عنصر (إعدادات متقدمة) يتضاف،
		# فما كانتش بتشتغل والكادر بيفضل -403 بكسل. بقت ٣ تمريرات والقياس في كل واحدة.
		for _it in 3:
			await get_tree().process_frame
			var _r: Rect2 = box.get_global_rect()
			var _avail: float = vp.y - _r.position.y - 20.0
			if _r.size.y > _avail and _avail > 60.0:
				var k: float = _avail / _r.size.y
				box.pivot_offset = Vector2(box.size.x * 0.5, 0.0)
				box.scale = Vector2(box.scale.x * k, box.scale.y * k)
				print("MENU_FIT iter=%d content_h=%.1f avail=%.1f k=%.3f" % [_it, _r.size.y, _avail, k])
	var win := get_window().size
	if win.y <= 0:
		return
	var sc := float(win.y) / 720.0
	var need: float = 48.0 / maxf(sc, 0.01)
	var bottom: float = box.get_global_rect().end.y
	var limit: float = 720.0 - need
	var gap: float = (720.0 - bottom) * sc
	print("SAFE_BOTTOM bottom=%.1f limit=%.1f gap_px=%.1f need_px=48.0 ok=%s" % [bottom, limit, gap, str(gap >= 47.5)])
	for c2 in box.get_children():
		var cc := c2 as Control
		if cc != null:
			print("  CHILD ", cc.get_class(), " h=%.1f min=%.1f vis=%s" % [cc.size.y, cc.custom_minimum_size.y, str(cc.visible)])


func _box_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(3)
	s.set_corner_radius_all(14)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


func _host_start():
	if Net.mode == "host":
		Net.start_match()


func _audio_menu_start() -> void:
	Sfx.enter_scene("menu")
	Sfx.score("menu")
	Sfx.flat("stingers/menu", -2.0)
	_audio_lobby_changed()


func _audio_lobby_changed() -> void:
	if not Net.started and Net.mode in ["host", "client"]:
		Sfx.enter_scene("lobby")
		Sfx.score("lobby")


func _on_press(action: Callable):
	if busy:
		return
	Sfx.flat("ui/tap")
	busy = true
	# 24-12 (مراجع زون): التلاشي كان ٠.٣ث وبعده فراغ لحد ما شاشة التحميل تظهر
	# (مقاس في vc97: ٢٬٢٤٤ms من اللمسة لظهور التحميل، واللاعب مش شايف حاجة).
	# بقى ٠.١٥ث + نص «بنحمّل الماتش…» فورًا، فالفيدباك أول ١٥٠ms مش ٢.٢ ثانية.
	var tw = create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.15)
	tw.tween_callback(func():
		var lbl := Label.new()
		lbl.text = "جارٍ تحميل المباراة…"
		lbl.add_theme_font_size_override("font_size", 26)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.93, 0.75))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		lbl.offset_left = -200
		lbl.offset_right = 200
		lbl.offset_top = -18
		lbl.offset_bottom = 18
		if font:
			lbl.add_theme_font_override("font", font)
		add_child(lbl)
	)
	tw.tween_callback(action)
	# 27-12: القفل `busy` مكانش بيتفك ولا مرة، والفيد كان بيوصل ١ (شاشة سودة كاملة).
	# لو الإجراء رجع من غير ما يغيّر المشهد (Net.start_match بترجع فورًا لو started أو العميل)،
	# القائمة كانت بتقفل للأبد من غير أي رسالة. بنفك القفل ونرجّع الشفافية لو لسه في الشجرة.
	tw.tween_interval(0.8)
	tw.tween_callback(func():
		busy = false
		if is_inside_tree() and fade != null:
			var tw2 := create_tween()
			tw2.tween_property(fade, "color:a", 0.0, 0.2)
	)


# 28-12 (مهند): «ابدأ المباراة» كانت بتروح على الماتش مباشرة — شاشة الاختيار كانت مقطوعة.
# 28-12 (مهند): الترتيب الصح: منيو ← اختيار الشخصية ← ماتش.
func _goto_char_select() -> void:
	if ResourceLoader.exists("res://char_select.tscn"):
		print("MENU_GOTO char_select")
		get_tree().change_scene_to_file("res://char_select.tscn")
	else:
		print("MENU_GOTO char_select missing — بنكمل على الماتش")
		Net.start_match()


func _open_char_select() -> void:
	var ps: PackedScene = load("res://char_select.tscn")
	var cs: Node = null
	if ps != null:
		cs = ps.instantiate()
	if cs == null:
		print("CHARSELECT_OPEN failed — بنكمل على الماتش")
		Net.start_match()
		return
	cs.set("as_overlay", true)
	if cs.has_signal("confirmed"):
		cs.connect("confirmed", func(_p): Net.start_match())
	if cs.has_signal("closed"):
		cs.connect("closed", func(): print("CHARSELECT_CLOSED"))
	add_child(cs)
	print("CHARSELECT_OPEN overlay=true parent=", name)


func _csopen() -> void:
	await get_tree().create_timer(2.0).timeout
	_goto_char_select()


# 23-12: كادر الواجهة — بيصوّر الشاشة الرئيسية ويخرج.
func _panelshot(kind: String) -> void:
	# 24-12 (main ٤:٢٨): كادر اللوحة لازم يكون بورتريه ٣٩٠×٨٤٤ زي اللعبة — الكادر
	# اللي كان بيطلع ٨٤٤×٣٩٠ (لاندسكيب) هو اللي كان بيقطّع آخر صف، مش اللوحة.
	get_window().size = Vector2i(390, 844)
	await get_tree().process_frame
	print("WINSIZE panelshot=", get_window().size, " viewport=", get_viewport().get_visible_rect().size)
	for i in 25:
		await get_tree().process_frame
	_open_panel(kind)
	for i in 12:
		await get_tree().process_frame
	await _drawn_frame()
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/panel_" + kind + ".png")
	print("PANELSHOT saved kind=", kind, " ", img.get_size())
	preload("res://scripts/bootlog.gd").q(get_tree(), "menu.gd:1470")


# 23-12: اختبار شراء حقيقي — بيدوس زر «شراء» بنفس مسار الضغط، ويصوّر قبل/بعد
func _buytest() -> void:
	for i in 25:
		await get_tree().process_frame
	_open_panel("store")
	for i in 12:
		await get_tree().process_frame
	await _drawn_frame()
	var before := get_viewport().get_texture().get_image()
	before.save_png("/workspace/shots/buy_before.png")
	print("BUYTEST before saved points=", int(_read_progress()["points"]))
	var target: Button = null
	for n in _panel_layer.get_children():
		for c in n.get_children():
			target = _find_buy(c)
			if target != null:
				break
	if target == null:
		print("BUYTEST no buy button found")
		preload("res://scripts/bootlog.gd").q(get_tree(), "menu.gd:1492")
		return
	target.emit_signal("pressed")
	for i in 10:
		await get_tree().process_frame
	await _drawn_frame()
	var after := get_viewport().get_texture().get_image()
	after.save_png("/workspace/shots/buy_after.png")
	print("BUYTEST after saved points=", int(_read_progress()["points"]), " owned=", _owned_chars())
	preload("res://scripts/bootlog.gd").q(get_tree(), "menu.gd:1501")


# 23-12: اختبار فتح الصندوق من نفس زر الضغط
func _chesttest() -> void:
	for i in 25:
		await get_tree().process_frame
	_open_panel("store")
	for i in 12:
		await get_tree().process_frame
	var b := _find_buy(_panel_layer, "افتح")
	if b == null:
		print("CHESTTEST no open button")
		preload("res://scripts/bootlog.gd").q(get_tree(), "menu.gd:1514")
		return
	_force_char = true
	print("CHESTTEST label=", _chest_label(), " points=", int(_read_progress()["points"]))
	b.emit_signal("pressed")
	for i in 10:
		await get_tree().process_frame
	await _drawn_frame()
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/chest_after.png")
	print("CHESTTEST after label=", _chest_label(), " points=", int(_read_progress()["points"]), " owned=", _owned_chars())
	preload("res://scripts/bootlog.gd").q(get_tree(), "menu.gd:1525")


# 23-12 (بند ٩٥): استلام مكافأة المهمة من نفس مسار الضغط
func _missiontest() -> void:
	for i in 25:
		await get_tree().process_frame
	_open_panel("missions")
	for i in 12:
		await get_tree().process_frame
	print("MISSIONTEST before points=", int(_read_progress()["points"]))
	for round_i in 4:
		var b := _find_buy(_panel_layer, "استلم")
		if b == null:
			print("MISSIONTEST no more claim buttons round=", round_i)
			break
		b.emit_signal("pressed")
		for i in 8:
			await get_tree().process_frame
	for i in 10:
		await get_tree().process_frame
	await _drawn_frame()
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/mission_after.png")
	print("MISSIONTEST after points=", int(_read_progress()["points"]))
	preload("res://scripts/bootlog.gd").q(get_tree(), "menu.gd:1550")


func _find_buy(n: Node, txt: String = "شراء") -> Button:
	if n is Button and n.text == txt:
		return n
	for c in n.get_children():
		var r := _find_buy(c, txt)
		if r != null:
			return r
	return null


func _menushot() -> void:
	# 24-12 (main ٤:٣٣): القائمة بورتريه ٣٩٠×٨٤٤ — زي كل مسارات التصوير.
	var _sz := Vector2i(390, 844)
	for _a in OS.get_cmdline_user_args():
		if _a.begins_with("--shotsize="):
			var _p2: PackedStringArray = _a.substr(11).split("x")
			if _p2.size() == 2:
				_sz = Vector2i(int(_p2[0]), int(_p2[1]))
	get_window().size = _sz
	await get_tree().process_frame
	print("WINSIZE menushot=", get_window().size, " viewport=", get_viewport().get_visible_rect().size)
	for i in 40:
		await get_tree().process_frame
	await _drawn_frame()
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/menu_%dx%d.png" % [_sz.x, _sz.y])
	print("MENUSHOT saved ", img.get_size())
	preload("res://scripts/bootlog.gd").q(get_tree(), "menu.gd:1574")


# 28-12: ترانسفورم السلاح المحلي على عظمة mixamorig_RightHand (من الاستوديو).
const GUN_LOCAL := Transform3D(
	Basis(Vector3(-1.599808, 3.267912, -1.522607),
		Vector3(3.27351, 2.014645, 0.884471),
		Vector3(1.510531, -0.904938, -3.529353)),
	Vector3(-0.03328, 0.121811, 0.412185))

var _hero_skel: Skeleton3D = null
var _hero_hand := -1
var _hero_gun: Node3D = null
var _hero_gun_scale := 1.0
var _gun_diag := 0

func _process(delta):
	# 28-12: السلاح على وضع عظمة الإيد اليمين كل فريم (نفس طريقة اللوبي).
	# 28-12: السلاح مربوط كـchild لعظمة الإيد بترانسفورم محلي ثابت — مش بيتحسب كل فريم.
	t += delta
	# ٢٩-١٢ (main ٠٢:٥٣): الكاميرا ثابتة — كان فيه دوران ±٠٫١٢ راديان + إزاحة ٠٫١٠
	# (≈٥٫٧° للجنب) وتموّج ٢ سم، وده كان بيزحّ البطل من النص كل فريم.
	if cam_pivot:
		cam_pivot.rotation.y = 0.0
		cam_pivot.position.y = 1.05
	if hero != null:
		# ٢٦-١٢ (سبب «الشخصية مش موجودة في المنيو» المقاس): اللوب كان بيخلي
		# `hero.visible = _is_portrait()` ⇒ في الأفقي (٨٤٤×٣٩٠) كانت بتتخفي بعد البناء
		# رغم إن سطر البناء بيقول visible=true. بقت ظاهرة في الاتنين، والظل تحتها.
		if not hero.visible:
			hero.visible = true
		if hero_shadow != null:
			hero_shadow.visible = true
			hero_shadow.position = Vector3(hero.position.x, 0.02, hero.position.z)
	if hero and hero.has_method("animate"):
		hero.animate(delta, 0.0, 0, 0.0, false)

# 22-12: شاشة البداية — الاسم بلون اللوجو + ختم «awlamy H.Ps» + «By» + رقم النسخة.
# تظهر مرة واحدة في الجلسة (static) ومش مع كل تنقل.
static var _splash_shown := false
const GAME_VERSION := "3.25.1"
const GAME_CODE := 101

func _splash_shot() -> void:
	get_window().size = Vector2i(390, 844)
	for _i in 3:
		await get_tree().process_frame
	await _drawn_frame()
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/splash.png")
	print("SPLASH saved ", img.get_size(), " ver=", GAME_VERSION, " code=", GAME_CODE)


# 24-12 (مراجع زون): خطوة بناء خلصت — الشريط والنسبة بيتحركوا بالرقم الحقيقي.
func _splash_step(label: String, frac: float) -> void:
	if _splash_fill != null and is_instance_valid(_splash_fill):
		_splash_fill.size = Vector2(maxf(0.0, (_splash_bar_w - 10.0) * clampf(frac, 0.0, 1.0)), 24.0)
	if _splash_pct != null and is_instance_valid(_splash_pct):
		_splash_pct.text = "%d%% | %s" % [int(round(frac * 100.0)), label]
	print("SPLASH pct=", int(round(frac * 100.0)), " step=", label, " at=", Time.get_ticks_msec() - _splash_t0, "ms")


# 24-12 (مراجع زون): السبلاش بيتقفل بعد أقل مدة مقاسة (800ms) أو باللمس.
func _splash_finish() -> void:
	if _splash_done:
		return
	var elapsed := Time.get_ticks_msec() - _splash_t0
	if elapsed < SPLASH_MIN_MS:
		await get_tree().create_timer(float(SPLASH_MIN_MS - elapsed) / 1000.0).timeout
	# 24-12 (main 9:09): «شاشة شبه فاضية» بعد السبلاش — السبب إن السبلاش كان بيتشال
	# قبل ما أول فريم من المشهد يرسم. بنستنى فريمين مرسومين فعليًا قبل الشيل.
	var _th := Time.get_ticks_msec()
	# 28-12: في الـheadless مفيش فريمات بتترسم، فـframe_post_draw ما بيوصلش أبدًا —
	# السبلاش ما بيتشالش والتحميل بيقف. بنستنى فريم عادي في الحالة دي.
	await _drawn_frame()
	await _drawn_frame()
	print("SPLASH waited_for_first_frames=", Time.get_ticks_msec() - _th, "ms")
	_splash_done = true
	# 26-12: قبل ما السبلاش يتشال، نصلّح خط أي ليبل فيه حرف مش موجود في خطه.
	var _ff := fix_font_coverage(self)
	print("FONT_FIX count=", _ff)
	if _splash_layer != null and is_instance_valid(_splash_layer):
		_splash_layer.queue_free()
	_splash_layer = null
	print("SPLASH hidden at ", Time.get_ticks_msec() - _splash_t0, "ms")
	# 28-12 (main): شاشة البداية بعد ما شريط التحميل يختفي — مش فوقه.
	_make_intro.call_deferred()
	# 24-12 (دمج دفعة ١): بدء تلقائي مقفول على --asm بس — المسار العادي بيفضل يستنى «ابدأ المباراة»
	var _auto := OS.get_cmdline_user_args().has("--asm")
	# 27-12 (main): تشخيص — ?autostart=1 في رابط الويب يعدّي المنيو. للتشخيص بس.
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var _q := str(JavaScriptBridge.eval("location.search", true))
		if _q.contains("autostart=1"):
			_auto = true
	if _auto:
		DiagLog.on = true
		print("AUTOSTART on asm=", OS.get_cmdline_user_args().has("--asm"), " url=", OS.has_feature("web"))
		Net.start_match()


func _make_splash():
	print("SPLASH make at ", Time.get_ticks_msec(), "ms since process start")
	if _splash_shown:
		return
	_splash_shown = true
	_splash_t0 = Time.get_ticks_msec()
	var layer := CanvasLayer.new()
	layer.name = "Splash"
	layer.layer = 60
	add_child(layer)
	_splash_layer = layer
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.04, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	var col := Color(1.0, 0.93, 0.75)

	# 24-12 (مراجع زون): كل عناصر السبلاش جوه VBox ممتد على الشاشة كلها ومتوسّط
	# رأسيًا. قبل كده كانت مثبتة بإزاحات ثابتة من فوق (١١٨–٢٩٦ من ٣٩٠ بكسل)، فعلى
	# شاشة ٣٩٠×٨٤٤ النص كله بيتكدّس في السُبع العلوي و٧٠٪ من الشاشة أسود فاضي.
	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 8)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	# 24-12 (مراجع زون): المقاسات بقت نسبية لعرض الشاشة. على ٣٩٠ عرض كان العنوان
	# ٥٤px بيتقصّ من اليمين والشريط ٥٢٠px بيخرج بره الشاشة (مقاس في اختبار ٣٩٠×٨٤٤).
	var vw: float = float(get_viewport().get_visible_rect().size.x)
	var k: float = clampf(vw / 844.0, 0.55, 1.0)
	# الاسم الرسمي زي ما هو في المتجر (package/name = "Awlamy Zone")
	var name_lbl := Label.new()
	name_lbl.text = "Awlamy Zone"
	name_lbl.add_theme_font_size_override("font_size", int(round(62.0 * k)))
	name_lbl.add_theme_color_override("font_color", col)
	name_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	name_lbl.add_theme_constant_override("shadow_offset_y", 4)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(name_lbl)

	# الاسم العربي تحته — هوية مش عنوان
	var ar_lbl := Label.new()
	ar_lbl.text = "أولامي زون"
	ar_lbl.add_theme_font_size_override("font_size", int(round(34.0 * k)))
	ar_lbl.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))
	ar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font:
		ar_lbl.add_theme_font_override("font", font)
	center.add_child(ar_lbl)

	# الختم
	var seal := Label.new()
	seal.text = "awlamy H.Ps"
	seal.add_theme_font_size_override("font_size", int(round(26.0 * k)))
	seal.add_theme_color_override("font_color", col)
	seal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(seal)

	var by := Label.new()
	by.text = "By HONDA"
	by.add_theme_font_size_override("font_size", int(round(26.0 * k)))
	by.add_theme_color_override("font_color", Color(0.88, 0.86, 0.78))
	by.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(by)

	# 24-12 (مراجع زون): شريط تقدم حقيقي + نسبة، جوه نفس الـVBox المتوسّط
	# (قبل كده كان مثبت بـ-104/-70 من تحت ويركب على نص «By HONDA»).
	var bar := Control.new()
	var bar_w: float = minf(520.0 * k, vw * 0.78)
	bar.custom_minimum_size = Vector2(bar_w, 34)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(bar)
	var track := ColorRect.new()
	track.color = Color(0.14, 0.18, 0.22, 1.0)
	track.position = Vector2.ZERO
	track.size = Vector2(bar_w, 34)
	_splash_bar_w = bar_w
	bar.add_child(track)
	_splash_fill = ColorRect.new()
	_splash_fill.color = Color(0.30, 0.78, 0.45, 1.0)
	_splash_fill.position = Vector2(5, 5)
	_splash_fill.size = Vector2(0, 24)
	track.add_child(_splash_fill)
	_splash_pct = Label.new()
	_splash_pct.text = "0%"
	_splash_pct.add_theme_font_size_override("font_size", 28)
	_splash_pct.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	_splash_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 26-12 (عيب مقاس على جهاز): NotoSansArabic مفيهاش «%» ولا «·» ولا حروف لاتينية
	# (١٬١٦١ جليف عربي بس) ⇒ «%d%% · جاهز» طلعت □ ١٠٠□. الخط اللي بيغطي الاتنين:
	var _ui_font: Font = load("res://fonts/IBMPlexSansArabic-Bold.ttf")
	if _ui_font != null:
		_splash_pct.add_theme_font_override("font", _ui_font)
	elif font:
		_splash_pct.add_theme_font_override("font", font)
	center.add_child(_splash_pct)

	# التخطي: أي لمسة على الخلفية بتقفل السبلاش فورًا
	bg.gui_input.connect(func(ev):
		if ev is InputEventScreenTouch and ev.pressed:
			_splash_finish()
		elif ev is InputEventMouseButton and ev.pressed:
			_splash_finish()
	)

	var ver := Label.new()
	ver.text = "v%s | %d" % [GAME_VERSION, GAME_CODE]
	ver.add_theme_font_size_override("font_size", 11)
	ver.add_theme_color_override("font_color", Color(0.75, 0.74, 0.68))
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -120
	ver.offset_top = -28
	ver.offset_right = -12
	ver.offset_bottom = -8
	layer.add_child(ver)

	# 24-12 (main ٥:٢٤): كادر السبلاش — رقم الإصدار بيظهر هنا بس (٢٫٥ ثانية) فمحتاج
	# حفظ فوري بعد الرسم بدل آخر الرن.
	if OS.get_cmdline_user_args().has("--splashshot"):
		_splash_shot.call_deferred()

	# شبكة أمان: لو حصل أي عطل في مسار البناء، السبلاش يتقفل بعد ٦ ثواني بالكتير.
	var t := Timer.new()
	t.wait_time = 6.0
	t.one_shot = true
	t.autostart = true
	t.timeout.connect(func() -> void: _splash_finish())
	layer.add_child(t)


# ===== 23-12 (بنود ٢٠-٢٢ + اللوبي): شريط يمين زي مرجع PUBG Mobile،
# كل زر بيفتح لوحة بمحتوى حقيقي مقروء من الحفظ. المراجع متشاف عليها كادر كادر.
var _panel_layer: CanvasLayer = null
const PROGRESS_PATH := "user://awlami_points.json"


func _read_progress() -> Dictionary:
	var d := {"points": 0, "chests": 0, "level": 1, "xp": 0, "matches": 0, "wins": 0, "total_kills": 0}
	var f := FileAccess.open(PROGRESS_PATH, FileAccess.READ)
	if f != null:
		var raw = JSON.parse_string(f.get_as_text())
		f.close()
		if raw is Dictionary:
			for k in d.keys():
				d[k] = int(raw.get(k, d[k]))
	return d


# ===== 23-12 (بند ١٠ الاقتصاد): ملكية بتتحفظ، وشراء بيخصم فعلًا ويطبع قبل/بعد
const OWNED_PATH := "user://awlami_owned.json"


func _owned_chars() -> Array:
	var out := []
	var f := FileAccess.open(OWNED_PATH, FileAccess.READ)
	if f != null:
		var raw = JSON.parse_string(f.get_as_text())
		f.close()
		if raw is Array:
			for x in raw:
				out.append(str(x))
	return out


func _save_owned(list: Array) -> void:
	var f := FileAccess.open(OWNED_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(list))
		f.close()


func _save_progress(d: Dictionary) -> void:
	var f := FileAccess.open(PROGRESS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
		f.close()


# ===== 23-12 (بند ١٠٠ الصندوق): صندوق مجاني كل ٤ ساعات، المكافأة بتتحفظ وبتطبع
const CHEST_PATH := "user://awlami_chest.json"
const CHEST_COOLDOWN := 8 * 3600   # ٢٩-١٢ (main ٩:١٥): المتفق ٨ ساعات — كان ٤
var _force_char := false


# 23-12 (بند ١٠٢ الندرة): كل شخصية ليها درجة، وبتظهر مع المكافأة
func _rarity_of(cid: String) -> String:
	var i := Settings.CHARACTERS.find(cid)
	if i < 0:
		return "عادي"
	if i >= 10:
		return "أسطوري"
	if i >= 6:
		return "نادر"
	return "عادي"


# ===== 23-12 (بنود ٩٢‑٩٦): مهام يومية بتتصفّر كل يوم، والمكافأة بتتستلم مرة واحدة
const MISSIONS_PATH := "user://awlami_missions.json"


func _today_str() -> String:
	return str(Time.get_datetime_string_from_system()).substr(0, 10)


func _missions_state() -> Dictionary:
	var d := {"day": _today_str(), "claimed": []}
	var f := FileAccess.open(MISSIONS_PATH, FileAccess.READ)
	if f != null:
		var raw = JSON.parse_string(f.get_as_text())
		f.close()
		if raw is Dictionary:
			if str(raw.get("day", "")) == _today_str():
				d["claimed"] = raw.get("claimed", [])
			else:
				print("MISSIONS daily_reset from=", str(raw.get("day", "")), " to=", _today_str())
				var fw := FileAccess.open(MISSIONS_PATH, FileAccess.WRITE)
				if fw != null:
					fw.store_string(JSON.stringify({"day": _today_str(), "claimed": []}))
					fw.close()
					print("MISSIONS daily_reset saved claimed=[]")
	return d


func _week_str() -> String:
	var t := Time.get_datetime_dict_from_system()
	return str(t["year"]) + "-W" + str(int(Time.get_unix_time_from_system() / 604800))


func _missions_state_key(kind: String) -> Dictionary:
	# ٢٩-١٢: كان بيرجّع نفس الحالة اليومية للفرعين ⇒ مهام الأسبوع والموسم بتتقبض كل يوم.
	# دلوقتي كل نوع له مفتاحه: يومي · أسبوعي (ISO week) · موسمي (رقم الموسم).
	var key := "day"
	var stamp := _today_str()
	if kind == "week":
		key = "week"
		stamp = _week_str()
	elif kind == "season":
		key = "season"
		stamp = _season_str()
	return _missions_state_for(key, stamp)


func _season_str() -> String:
	var _f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if _f != null:
		var _d = JSON.parse_string(_f.get_as_text())
		_f.close()
		if _d is Dictionary and (_d as Dictionary).has("season"):
			var sn = ((_d as Dictionary)["season"] as Dictionary).get("number", 1)
			return "S" + str(sn)
	return "S1"


func _mission_defs_from_data(kills: int, matches_n: int, wins_n: int) -> Array:
	# بيرجّع [id, label, progress, target, reward] من data/zone_challenges.json
	var out: Array = []
	var f := FileAccess.open("res://data/zone_challenges.json", FileAccess.READ)
	if f == null:
		print("CHAL source=missing")
		return out
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if not (d is Dictionary):
		print("CHAL source=parse_fail")
		return out
	var vals := {"kills": kills, "matches": matches_n, "wins": wins_n,
		"placement": 0, "survive_seconds": 0, "distance_m": 0, "top5": 0}
	var daily: Dictionary = (d as Dictionary).get("daily", {})
	var coins_per: int = int(daily.get("coins", 40))
	var pool: Array = daily.get("pool", [])
	var take: int = mini(int(daily.get("count", 3)), pool.size())
	for i in take:
		var mrow: Dictionary = pool[i]
		var metric := str(mrow.get("metric", ""))
		var target := int(mrow.get("target", 1))
		var have: int = int(vals.get(metric, 0))
		out.append([str(mrow.get("id", "d%d" % i)), str(mrow.get("text", metric)), mini(have, target), target, coins_per])
	var weekly: Dictionary = (d as Dictionary).get("weekly", {})
	var wcoins: int = int(weekly.get("coins_per", 100))
	for wrow in (weekly.get("pool", []) as Array):
		var wm := str((wrow as Dictionary).get("metric", ""))
		var wt := int((wrow as Dictionary).get("target", 1))
		out.append([str((wrow as Dictionary).get("id", "w")), str((wrow as Dictionary).get("text", wm)),
			mini(int(vals.get(wm, 0)), wt), wt, int((wrow as Dictionary).get("coins", wcoins))])
	var wm2: Dictionary = weekly.get("mission", {})
	if not wm2.is_empty():
		var mm := str(wm2.get("metric", "matches"))
		var mt := int(wm2.get("target", 1))
		out.append([str(wm2.get("id", "weekly_mission")), str(wm2.get("text", mm)),
			mini(int(vals.get(mm, 0)), mt), mt, int(wm2.get("coins", 400))])
	print("CHAL source=data count=", out.size(), " ids=", out.map(func(x): return x[0]))
	return out


func _missions_base() -> Dictionary:
	# ٢٩-١٢: خط أساس للعدّادات — التقدّم من أول الفترة مش مدى الحياة.
	var pr := _read_progress()
	return {"kills": int(pr["total_kills"]), "matches": int(pr["matches"]), "wins": int(pr["wins"])}


func _missions_state_for(key: String, stamp: String) -> Dictionary:
	var path := "user://awlami_missions_" + key + ".json"
	var d := {"key": key, "stamp": stamp, "claimed": [], "base": _missions_base()}
	var f := FileAccess.open(path, FileAccess.READ)
	if f != null:
		var raw = JSON.parse_string(f.get_as_text())
		f.close()
		if raw is Dictionary and str(raw.get("stamp", "")) == stamp:
			d["claimed"] = (raw as Dictionary).get("claimed", [])
			if (raw as Dictionary).has("base"):
				d["base"] = (raw as Dictionary)["base"]
		else:
			var fw := FileAccess.open(path, FileAccess.WRITE)
			if fw != null:
				fw.store_string(JSON.stringify(d))
				fw.close()
				print("MISSIONS reset key=", key, " from=", (str(raw.get("stamp", "")) if raw is Dictionary else "?"), " to=", stamp)
	else:
		var fw2 := FileAccess.open(path, FileAccess.WRITE)
		if fw2 != null:
			fw2.store_string(JSON.stringify(d))
			fw2.close()
	print("MISSIONS key=", key, " claimed=", (d["claimed"] as Array).size(), " stamp=", stamp)
	return d


func _claim_mission(mid: String, rew: int) -> void:
	# ٢٩-١٢: كان بينده _missions_state() اليومية للكل ⇒ الأسبوعي والموسمي بيتقفلوا كل يوم.
	# النوع من بادئة المعرّف، والمفتاح من نفس دالة الفترات.
	var kind := "day"
	if mid.begins_with("wk_") or mid.begins_with("weekly"):
		kind = "week"
	elif mid.begins_with("season"):
		kind = "season"
	var stamp := _today_str()
	if kind == "week":
		stamp = _week_str()
	elif kind == "season":
		stamp = _season_str()
	var st := _missions_state_for(kind, stamp)
	var cl: Array = st["claimed"]
	if mid in cl:
		print("MISSION already claimed=", mid, " key=", kind)
		return
	cl.append(mid)
	st["claimed"] = cl
	var path := "user://awlami_missions_" + kind + ".json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(st))
		f.close()
	# ٢٩-١٢: المكافأة في المحفظة (coins) — نقاط الرتبة ما بتزيدش من المهام.
	var _after := SaveSystem.add_coins(rew, "mission")
	print("MISSION claim id=", mid, " reward=", rew, " coins_after=", _after, " claimed=", cl)
	_open_panel("missions")


func _chest_state() -> Dictionary:
	var d := {"last_open": 0, "log": []}
	var f := FileAccess.open(CHEST_PATH, FileAccess.READ)
	if f != null:
		var raw = JSON.parse_string(f.get_as_text())
		f.close()
		if raw is Dictionary:
			d["last_open"] = int(raw.get("last_open", 0))
			var lg = raw.get("log", [])
			if lg is Array:
				d["log"] = lg
	return d


func _chest_label() -> String:
	var left := CHEST_COOLDOWN - (int(Time.get_unix_time_from_system()) - int(_chest_state()["last_open"]))
	if left <= 0:
		return "جاهز — اضغط للفتح"
	var h := left / 3600
	var m := (left % 3600) / 60
	return "بعد " + str(h) + " س " + str(m) + " د"


func _open_chest() -> void:
	# ٢٩-١٢: صوت فتح الصندوق — كان صامت (السكربت مابيندهش أي صوت خالص).
	Sfx.play("crate_open", global_position if is_inside_tree() else Vector3.ZERO)
	var st := _chest_state()
	var now := int(Time.get_unix_time_from_system())
	var pr0 := _read_progress()
	var bank := int(pr0.get("chests", 0))
	if now - int(st["last_open"]) < CHEST_COOLDOWN:
		if bank <= 0:
			print("CHEST locked left=", CHEST_COOLDOWN - (now - int(st["last_open"])), " bank=0")
			return
		pr0["chests"] = bank - 1
		_save_progress(pr0)
		print("CHEST from_bank left=", bank - 1)
	var pr := _read_progress()
	var before := int(pr["points"])
	var own := _owned_chars()
	# مكافأة: ٤٠٪ شخصية مش مملوكة، غير كده نقاط ١٠٠‑٢٥٠
	# بند ١٠٣: المكرر ما بيروحش هدر — بيتحول نقاط حسب ندرته
	var pool := []
	for c in Settings.CHARACTERS:
		if c != "Male_Adult_01":
			pool.append(c)
	var got := ""
	var kind := ""
	var reward_txt := ""
	if pool.size() > 0 and (_force_char or randi() % 100 < 40):
		got = str(pool[randi() % pool.size()])
		var rar0 := _rarity_of(got)
		if got in own:
			var conv := 60
			if rar0 == "أسطوري":
				conv = 400
			elif rar0 == "نادر":
				conv = 150
			pr["points"] = before + conv
			kind = "dup"
			reward_txt = _char_display(got) + " مكرر | +" + str(conv) + " نقطة"
			print("CHEST open reward=dup:", got, " rarity=", rar0, " converted=", conv, " balance=", before, "->", before + conv)
		else:
			own.append(got)
			_save_owned(own)
			pr["points"] = before
			kind = "char"
			reward_txt = _char_display(got) + " | " + rar0
			print("CHEST open reward=char:", got, " rarity=", rar0, " balance=", before, "->", before, " owned=", own.size())
	else:
		var roll := randi() % 100
		# ٢٩-١٢ (main ٩:١٥): القيم المتفق عليها ٥٨/١٤٠/٢٣٠ — كانت ١٠٠/٢٥٠/٤٠٠.
		var pts := 58
		var rar := "عادي"
		if roll >= 92:
			pts = 230
			rar = "أسطوري"
		elif roll >= 70:
			pts = 140
			rar = "نادر"
		# ٢٩-١٢: مكافأة الصندوق في المحفظة (coins) — مش نقاط رتبة.
		var _ca := SaveSystem.add_coins(pts, "chest")
		kind = "points"
		reward_txt = str(pts) + " عملة | " + rar
		print("CHEST open reward=coins:", pts, " rarity=", rar, " coins_after=", _ca)
	_save_progress(pr)
	var st2 := _chest_state()
	var log_list: Array = st2.get("log", [])
	log_list.push_front(str(Time.get_datetime_string_from_system()).substr(11, 5) + " | " + reward_txt)
	while log_list.size() > 5:
		log_list.pop_back()
	var f := FileAccess.open(CHEST_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"last_open": now, "log": log_list}))
		f.close()
	print("CHEST log=", log_list)
	_open_panel("store", true)


func _buy_char(cid: String, price: int) -> void:
	# ٢٩-١٢: الشراء بيخصم من المحفظة (coins) — مش من نقاط الرتبة.
	var before := SaveSystem.coins()
	var own := _owned_chars()
	if cid in own:
		print("BUY skip owned=", cid)
		return
	if before < price:
		print("BUY_FAIL cid=", cid, " price=", price, " balance=", before, " short=", price - before)
		return
	# ٢٩-١٢: الخصم من المحفظة. rank_points (pr["points"]) ما بتتلمسش.
	if not SaveSystem.spend_coins(price, "store:" + cid):
		return
	own.append(cid)
	_save_owned(own)
	print("BUY ok cid=", cid, " price=", price, " balance=", before, "->", before - price, " owned=", own.size())
	_open_panel("store")


const LEGACY_RANK_NAMES := ["برونزي", "فضي", "ذهبي", "بلاتيني", "ماسي", "نخبة", "سيد", "أسطورة"]  # legacy — ميتقراش


func _rank_name(level: int) -> String:
	# ٢٩-١٢: السلم الرسمي من data/zone_modes.json (ladder)
	var names: Array = ["تلميذ", "صنايعي", "أسطى", "معلّم", "باشا", "باشا أول", "أسطورة الحتة"]
	var _f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	var _d = null  # ٢٩-١٢: التصريح بره البلوك — كان مستخدم بعد قفله (parse error)
	if _f != null:
		_d = JSON.parse_string(_f.get_as_text())
		if _d is Dictionary and _d.has("ladder") and (_d["ladder"] as Array).size() > 0:
			names = []
			for _row in _d["ladder"]:
				names.append(str((_row as Dictionary).get("name", "")))
	# ٣٠-١٢: سقف المستوى من المصدر الواحد (zone_season.json عبر scripts/xp_rules.gd).
	# قبل كده: كان بيقرا max_level من zone_modes.json، والمفتاح ده مش موجود فيها خالص،
	# فالسقف كان بيثبت على ٢١ — والسلم (٧ أسماء) بيتحسب على ٢١ بدل ١٠٠.
	var _maxlvl: int = XPRules.max_level()
	var span := maxi(1, int(ceil(float(_maxlvl) / maxf(1.0, float(names.size())))))
	var idx := clampi((level - 1) / span, 0, names.size() - 1)
	return str(names[idx]) + " " + str(clampi(((level - 1) % span) + 1, 1, span))


func _rail_style(bg: Color, border: Color) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_top = 1
	st.content_margin_bottom = 1
	st.content_margin_left = 6
	st.content_margin_right = 6
	return st


# ٢٩-١٢ (قرار main ٠٣:٠٠): العمود اليمين اتشال من الشكل العام — ٨ × ٣٦ + فواصل = ٣١٦
# بكسل طولًا في شاشة ٣٩٠، وده اللي كان بيقطع «الخصوصية». بقى زرار «☰» واحد بيفتح
# نفس الثمانية في لوحة. الكود القديم باقي تحت (مش بيتبني) كمرجع.
const LOBBY_RAIL_ITEMS := [
	["البريد", "mail"], ["الإعدادات", "settings"], ["الرتبة", "rank"],
	["المتجر", "store"], ["المهام", "missions"], ["الأصدقاء", "friends"],
	["التراخيص", "lic"], ["الخصوصية", "priv"],
]


func _make_lobby_rail(root: Control) -> void:
	var rail := VBoxContainer.new()
	rail.anchor_left = 1.0
	rail.anchor_right = 1.0
	# ٢٩-١٢: العمود كان بينتهي عند ٤١١ و«ابدأ المباراة» بيبدأ ٣٩٨ ⇒ «الخصوصية» مقطوعة.
	# اترفع لـ٧٤ ⇒ ٧٤+٣١٦ = ٣٩٠، فاضل ٨ بكسل قبل الدوك.
	rail.anchor_top = 0.157
	rail.anchor_bottom = 0.157
	rail.offset_left = -150
	rail.offset_right = -6
	rail.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	rail.grow_vertical = Control.GROW_DIRECTION_END
	rail.add_theme_constant_override("separation", 4)
	root.add_child(rail)
	var items := LOBBY_RAIL_ITEMS
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(144, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# 23-12: واجهة عربية — النص على اليمين مش الشمال
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.text_direction = Control.TEXT_DIRECTION_RTL
		b.add_theme_font_size_override("font_size", 17)
		if font:
			b.add_theme_font_override("font", font)
		b.add_theme_color_override("font_color", Color(0.94, 0.95, 0.97))
		b.add_theme_stylebox_override("normal", _rail_style(Color(0.10, 0.13, 0.18, 0.86), Color(0.85, 0.72, 0.42, 0.55)))
		b.add_theme_stylebox_override("hover", _rail_style(Color(0.16, 0.20, 0.27, 0.96), Color(1.0, 0.86, 0.5, 1.0)))
		b.add_theme_stylebox_override("pressed", _rail_style(Color(0.06, 0.08, 0.11, 1.0), Color(1.0, 0.9, 0.6, 1.0)))
		b.pressed.connect(_open_panel.bind(it[1]))
		rail.add_child(b)
	rail.visible = false


func _char_display(id: String) -> String:
	# 23-12 (main ٦:٥٥): أسماء ملفات إنجليزي ممنوعة في واجهة عربية — بنعرض اسم عربي
	# والـid بيفضل هو المفتاح في الكود والحفظ.
	var names := {
		"Male_Adult_01": "آدم", "Male_Adult_02": "عمر", "Male_Adult_03": "يوسف",
		"Male_Adult_04": "كريم", "Male_Adult_05": "زياد", "Male_Adult_06": "حمزة",
		"Female_Adult_01": "سلمى", "Female_Adult_02": "نور", "Female_Adult_03": "مريم",
		"Female_Adult_04": "ليلى", "Female_Adult_05": "هدى", "Female_Adult_06": "ريم",
	}
	return str(names.get(id, id))


# 23-12: أرقام عربية-هندية في اللوحات — الواجهة كلها عربية والأرقام كانت لاتينية
func _ar_digits(t: String) -> String:
	var out := ""
	for ch in t:
		var i := "0123456789".find(ch)
		out += ("٠١٢٣٤٥٦٧٨٩"[i] if i >= 0 else ch)
	return out


func _panel_rows(kind: String) -> Array:
	var pr := _read_progress()
	var rows := []
	match kind:
		"rank":
			rows.append(["الرتبة", _rank_name(int(pr["level"]))])
			rows.append(["المستوى", str(pr["level"])])
			rows.append(["نقاط الخبرة", str(pr["xp"])])
			rows.append(["المباريات", str(pr["matches"])])
			rows.append(["انتصارات", str(pr["wins"])])
			rows.append(["إجمالي القتلات", str(pr["total_kills"])])
			# 24-12 (D-04): سلم الرتب كامل — الحالية مضوّية والباقي رمادي، بدل ٦٠٪ فراغ.
			var _rn := ["برونزي", "فضي", "ذهبي", "بلاتيني", "ماسي", "نخبة", "سيد", "أسطورة"]
			var _lvl := int(pr["level"])
			var _cur := clampi((_lvl - 1) / 3, 0, _rn.size() - 1)
			rows.append([" ", " "])
			for _i in _rn.size():
				if _i > 0 and _i % 3 == 0:
					rows.append([" ", " "])
				rows.append([_rn[_i] + " \u2066" + str(_i * 3 + 1) + "–" + str(_i * 3 + 3) + "\u2069",
					"← إنت هنا" if _i == _cur else "مغلقة"])
		"mail":
			rows.append(["صندوق البريد", "فارغ — لا توجد رسائل"])
		"store":
			rows.append(["رصيدك", str(pr["points"]) + " نقطة"])
			rows.append(["الصندوق المجاني", _chest_label(), "chest"])
			rows.append(["محتوى الصندوق", "شخصية (٤٠٪) أو ١٠٠‑٤٠٠ نقطة | المكرر يتحوّل لنقاط"])
			rows.append(["سجلات المباريات", str(pr.get("chests", 0)) + " صندوق"])
			for l in _chest_state().get("log", []).slice(0, 2):
				rows.append(["آخر فتح", str(l)])
			var own := _owned_chars()
			for c in Settings.CHARACTERS:
				var price := 0 if c == "Male_Adult_01" else 1200
				var got: bool = price == 0 or (c in own)
				rows.append([_char_display(c), "مملوك" if got else str(price) + " نقطة", "" if got else "char:" + c])
		"missions":
			# ٢٩-١٢: التقدّم من أول الفترة (الحالي − خط الأساس)، مش عدّاد مدى الحياة.
			var _st_d := _missions_state_key("day")
			var _b := (_st_d.get("base", {}) as Dictionary)
			var kills: int = maxi(0, int(pr["total_kills"]) - int(_b.get("kills", 0)))
			var m: int = maxi(0, int(pr["matches"]) - int(_b.get("matches", 0)))
			var w: int = maxi(0, int(pr["wins"]) - int(_b.get("wins", 0)))
			var cl: Array = _st_d["claimed"]
			# ٢٩-١٢: المهام من data/zone_challenges.json — مش ٦ مكتوبين في الكود.
			# قبل كده كان فيه نسختين (كود + داتا) بمعرّفات مختلفة، والشاشة بتقرا الكود بس.
			var defs: Array = _mission_defs_from_data(kills, m, w)
			var _done_n := 0
			var _rew_sum := 0
			for _d0 in defs:
				_rew_sum += int(_d0[4])
				if int(_d0[2]) >= int(_d0[3]):
					_done_n += 1
			for d in defs:
				var done: bool = int(d[2]) >= int(d[3])
				var got: bool = str(d[0]) in cl
				var tail := ""
				if got:
					tail = "مستلمة"
				elif done:
					tail = "جاهزة"
				# 24-12 (كادر panel_missions): الرقمين كانوا بيتقلبوا حوالين «·» والحالة.
				# عزل LTR حوالين «المُنجَز / الهدف» بس، والحالة تفضل عربي بره العزل.
				rows.append([str(d[1]), "\u2066%d / %d\u2069" % [int(d[2]), int(d[3])] + ("  |  " + tail if tail != "" else ""),
					"" if (got or not done) else "claim:" + str(d[0]) + ":" + str(d[4])])
			# 24-12 (main 8:25): المكافآت مقسومة عشان الرقم الكبير يبقى قابل للتحقق من اللي فوقه.
			var _d_day := int(defs[0][4]) + int(defs[1][4]) + int(defs[2][4])
			var _d_week := int(defs[3][4]) + int(defs[4][4])
			var _d_season := int(defs[5][4])
			rows.append(["ملخص الأسبوع", str(_done_n) + " من " + str(defs.size()) + " خلصت"])
			rows.append(["مكافأة اليوم", str(_d_day) + " نقطة"])
			rows.append(["مكافأة الأسبوع", str(_d_week) + " نقطة"])
			rows.append(["مكافأة الموسم", str(_d_season) + " نقطة"])
			rows.append(["إجمالي المكافآت", str(_rew_sum) + " نقطة"])
			rows.append(["المكافأة الكاملة", "جاهزة للاستلام" if _done_n >= defs.size() else "تستلمها لما تخلص " + str(defs.size())])
		"friends":
			rows.append(["قائمة الأصدقاء", "فارغة — أرسل رمز الغرفة إلى زميلك"])
			var addr := NetConfig.server_url()
			rows.append(["رمز الغرفة", addr if addr != "" else "لسه بيجهّز…"])
		"lic":
			# 24-12 (D-03، أمر main 8:15): كل الأصول المسجّلة في ASSETS-LICENSES.md بالحرف
			# (١٥ أصل) + المكتبات اللي كانت ظاهرة قبل كده. الاسم = owner/repo زي الملف،
			# والقيمة = الترخيص بس — مفيش روابط طويلة تتقسم في نص الكلمة (D-02).
			rows.append(["Touhid-HZ/shooter-asset-library", "CC0 1.0"])
			rows.append(["iamnbutler/world-kit", "MIT + CC0 1.0"])
			rows.append(["microsoft/Microsoft-Rocketbox", "MIT"])
			rows.append(["microsoft/Microsoft-Rocketbox | Military_Male_01", "MIT"])
			rows.append(["2365836149-sketch/sfxbrew", "MIT"])
			rows.append(["mikolajdobrucki/ikonate", "MIT"])
			rows.append(["malcolmriley/unused-textures", "CC-BY-4.0"])
			rows.append(["cayden970207/nb3-pixel-character-craft", "CC0-1.0 + MIT"])
			rows.append(["dunkerbunker/PixelAdventureProject", "MIT"])
			rows.append(["erikbuck/MazeVenture", "BSD-3-Clause"])
			rows.append(["Polyy.AI — Low-Poly Guns Pack", "CC0 1.0"])
			rows.append(["Kenney — UI Pack 2.0", "CC0 1.0"])
			rows.append(["ambientCG — Asphalt014 | Concrete034 | PavingStones131", "CC0 1.0"])
			rows.append(["Poly Haven — HDRIs (3 EXR)", "CC0"])
			rows.append(["Godot Engine", "MIT"])
			rows.append(["Terrain3D", "MIT"])
			rows.append(["limboai", "MIT"])
			rows.append(["OpenStreetMap", "ODbL"])
			# ٢٩-١٢ (main ٧:٤٨): ODbL بتلزم نص النسبة نفسه مش الاسم بس.
			rows.append(["بيانات الخريطة © مساهمو OpenStreetMap", "ODbL 1.0"])
			rows.append(["Map data © OpenStreetMap contributors", "ODbL 1.0"])
			rows.append(["creativecommons.org/licenses/by/4.0", ""])
			rows.append(["Gunshot Sounds | Vincent Sevedge (Tabasco)", "CC BY 3.0 | قص وتعديل مستوى الصوت"])
			rows.append(["Another Piano Song | Yael Atletl Bueno Rojas (810)", "CC BY 3.0 | قص وحلقة"])
			rows.append(["creativecommons.org/licenses/by/3.0", ""])
		"priv":
			rows.append(["بنحفظ إيه", "إعداداتك وتقدّمك على جهازك بس"])
			rows.append(["السيرفر", "معرّف جهاز عشوائي للدخول — من غير اسمك ولا إيميلك"])
			rows.append(["إعلانات", "لا يوجد"])
			rows.append(["تتبّع", "مفيش"])
			rows.append(["مسح البيانات", "حذف اللعبة يمسح كل شيء"])
		_:
			rows.append(["—", "—"])
	return rows


const PRIVACY_URL := "https://awlami.pages.dev/privacy/"


func _open_panel(kind: String, silent: bool = false) -> void:
	# ٢٩-١٢ (main ١٢:٥٥): فتح الصندوق بينده نفس الدالة — وصوت التنقّل كان بيتحسب مع صوت الصندوق.
	if not silent:
		Sfx.flat("ui/tab_switch" if _panel_layer != null else "ui/open")
	# 27-12: كل زرار يطبع اسمه وعدد صفوفه — الفرق بين الشاشات يبقى برقم.
	print("PANEL kind=", kind, " rows=", _panel_rows(kind).size())
	# 27-12: كل زرار يطبع اسمه وعدد صفوفه — الفرق بين الشاشات يبقى برقم.
	print("PANEL kind=", kind, " rows=", _panel_rows(kind).size())
	# 24-12 (دمج دفعة ١): زرار «الخصوصية» بيفتح الصفحة الحقيقية على المتصفح (HTTP 200 متحقق)
	if kind == "priv":
		var _ok := OS.shell_open(PRIVACY_URL)
		print("PRIVLINK url=", PRIVACY_URL, " shell_open_err=", _ok)
		return
	if kind == "settings":
		var sp = load("res://scripts/settings_panel.gd").new()
		add_child(sp)
		return
	if _panel_layer != null:
		_panel_layer.queue_free()
		_panel_layer = null
	_panel_layer = CanvasLayer.new()
	_panel_layer.layer = 300
	add_child(_panel_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_layer.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 24
	box.offset_right = -24
	box.offset_top = 14
	box.offset_bottom = -14
	box.add_theme_constant_override("separation", 8)
	_panel_layer.add_child(box)
	var titles := {"rank": "الرتبة والتقدم", "store": "المتجر", "missions": "المهام", "friends": "الأصدقاء",
		"lic": "التراخيص", "priv": "الخصوصية", "mail": "البريد"}
	var t := Label.new()
	t.text = str(titles.get(kind, kind))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 24-12 (main ٤:٣٠): كانفس ٨٤٤ بيتصغّر لـ٣٩٠ (×٠٫٤٦٢) — الخط ٣٠ كان بيطلع ١٤ بكسل حقيقي.
	t.add_theme_font_size_override("font_size", 48)
	t.add_theme_color_override("font_color", Color(1.0, 0.93, 0.75))
	if font:
		t.add_theme_font_override("font", font)
	box.add_child(t)
	# 23-12 (main ٦:٥٧): الصف الأخير كان بيتقطع على حد التمرير — حاوية بتغطية
	# تلاشي في الآخر، فالصف اللي تحت بيبان كإنه بيكمّل بدل ما يبان مقصوص.
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.clip_contents = true
	box.add_child(holder)
	var sc := ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	holder.add_child(sc)
	var fade := TextureRect.new()
	var fg := Gradient.new()
	fg.set_color(0, Color(0.02, 0.03, 0.05, 0.0))
	fg.set_color(1, Color(0.02, 0.03, 0.05, 1.0))
	var ft := GradientTexture2D.new()
	ft.gradient = fg
	ft.fill_from = Vector2(0, 0)
	ft.fill_to = Vector2(0, 1)
	fade.texture = ft
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	fade.offset_top = -34
	fade.offset_bottom = 0
	holder.add_child(fade)
	var lm := MarginContainer.new()
	lm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lm.add_theme_constant_override("margin_right", 26)
	sc.add_child(lm)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	lm.add_child(list)
	for r in _panel_rows(kind):
		# 24-12 (D-02/D-03): شاشة التراخيص بسطر واحد لكل أصل (اسم + ترخيص) بدل عمودين،
		# عشان الأسماء الطويلة تلفّ طبيعي والترخيص يفضل مقروء من غير أي قص في نص كلمة.
		if kind == "lic":
			var rt := RichTextLabel.new()
			rt.bbcode_enabled = true
			rt.fit_content = true
			rt.scroll_active = false
			rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rt.add_theme_font_size_override("normal_font_size", 28)
			if font:
				rt.add_theme_font_override("normal_font", font)
			var _nm := str(r[0])
			var _lc := str(r[1])
			rt.text = ("\u2066" + _nm + "\u2069") + ("   [color=#ffdb80]" + _lc + "[/color]" if _lc != "" else "")
			list.add_child(rt)
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var a := Label.new()
		a.text = str(r[0])
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.add_theme_font_size_override("font_size", 36)
		a.add_theme_color_override("font_color", Color(0.86, 0.9, 0.95))
		if font:
			a.add_theme_font_override("font", font)
		var b2 := Label.new()
		var raw := str(r[1])
		# 24-12 (كادر panel_lic): «CC0» كانت بتطلع «CC·» لأن _ar_digits كانت بتحوّل
		# الصفر اللاتيني لصفر عربي (نقطة). والقيم المختلطة (لاتيني + عربي) كانت
		# حروفها بتتراكب. الحل: القيم اللي فيها حروف لاتينية ما تتغيّرش أرقامها،
		# وتتحاط في عزل LTR كامل (U+2066 … U+2069).
		var _has_lat := false
		for _ci in raw.length():
			var _ch := raw[_ci]
			if (_ch >= "A" and _ch <= "Z") or (_ch >= "a" and _ch <= "z"):
				_has_lat = true
				break
		if _has_lat:
			b2.text = "\u2066" + raw + "\u2069"
		elif kind == "rank" or kind == "missions":
			# 24-12 (main 8:31): أرقام لاتينية في الرتب والمهام — العربي الصغير بيتقري غلط.
			b2.text = raw
		elif raw.begins_with("\u2066"):
			# 24-12 (main 8:26): الأرقام اللي متعزلة LTR خلاص بتفضل لاتينية —
			# «٥» العربية بتتقري «٠» على الشاشة (شكوى main على «٥ / ٥»).
			b2.text = raw
		else:
			b2.text = _ar_digits(raw)
		# 24-12 (main ٤:٣٢): القيم الطويلة (روابط الترخيص) كانت بتطلع بره الشاشة بعد
		# ما كبّرنا الخط — بقت تتلفّ وتتقاسم عرض الصف مع الاسم.
		# 24-12 (D-02): الروابط كانت بتتقسم في نص الكلمة (AUTOWRAP_ARBITRARY).
		# في شاشة التراخيص بنلفّ على حدود الكلمة/الشرطة وبخط أصغر.
		if kind == "lic":
			# الاسم الطويل يلفّ هو، والقيمة تاخد عرض ثابت عشان ماتتسحقش حرف حرف.
			b2.add_theme_font_size_override("font_size", 30)
			b2.autowrap_mode = TextServer.AUTOWRAP_OFF
			b2.size_flags_horizontal = Control.SIZE_SHRINK_END
			b2.custom_minimum_size = Vector2(190, 0)
			a.add_theme_font_size_override("font_size", 30)
			a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			# 24-12 (D-04): عمود القيمة كان بيتسحق حرف حرف لما الاسم يطول — عرض أدنى ثابت.
			b2.add_theme_font_size_override("font_size", 38)
			b2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b2.custom_minimum_size = Vector2(200, 0)
			a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.size_flags_stretch_ratio = 1.3
		# 24-12 (D-04): الرتب المقفولة رمادي مش دهبي — الحالية بس هي المضوّية.
		b2.add_theme_color_override("font_color", Color(0.58, 0.61, 0.66) if str(r[1]) == "مغلق" else Color(1.0, 0.86, 0.5))
		if font:
			b2.add_theme_font_override("font", font)
		row.add_child(a)
		row.add_child(b2)
		if r.size() > 2 and str(r[2]) != "":
			var act := str(r[2])
			var buy := Button.new()
			buy.text = "افتح" if act == "chest" else "شراء"
			buy.custom_minimum_size = Vector2(170, 62)
			buy.add_theme_font_size_override("font_size", 32)
			if font:
				buy.add_theme_font_override("font", font)
			buy.add_theme_stylebox_override("normal", _rail_style(Color(0.13, 0.42, 0.22, 0.95), Color(0.55, 1.0, 0.62, 0.9)))
			var pr2 := 1200
			if act.begins_with("claim:"):
				buy.text = "استلم"
				var parts := act.split(":")
				var mid := str(parts[1])
				var rew := int(parts[2])
				buy.pressed.connect(func(): _claim_mission(mid, rew))
			elif act == "chest":
				buy.pressed.connect(func(): _open_chest())
			else:
				var cid := act.substr(5)
				buy.pressed.connect(func(): _buy_char(cid, pr2))
			row.add_child(buy)
		list.add_child(row)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 22)
	list.add_child(pad)
	# 23-12 (بند ٢٦): دعوة صاحبك — نسخ كود الأوضة، والانضمام بكود حد بعته لك
	if kind == "friends":
		var rowc := HBoxContainer.new()
		rowc.add_theme_constant_override("separation", 8)
		var copyb := Button.new()
		copyb.text = "انسخ رمز الغرفة"
		copyb.custom_minimum_size = Vector2(0, 40)
		copyb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copyb.add_theme_font_size_override("font_size", 18)
		if font:
			copyb.add_theme_font_override("font", font)
		copyb.add_theme_stylebox_override("normal", _rail_style(Color(0.16, 0.20, 0.26, 0.95), Color(0.85, 0.72, 0.42, 0.8)))
		copyb.pressed.connect(func():
			var a := NetConfig.server_url()
			if a != "":
				DisplayServer.clipboard_set(a)
				print("INVITE copied=", a))
		var codein := LineEdit.new()
		codein.placeholder_text = "الصق الكود هنا"
		codein.custom_minimum_size = Vector2(0, 40)
		codein.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		codein.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		codein.add_theme_font_size_override("font_size", 18)
		if font:
			codein.add_theme_font_override("font", font)
		var joinb2 := Button.new()
		joinb2.text = "انضم"
		joinb2.custom_minimum_size = Vector2(0, 40)
		joinb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		joinb2.add_theme_font_size_override("font_size", 18)
		if font:
			joinb2.add_theme_font_override("font", font)
		joinb2.add_theme_stylebox_override("normal", _rail_style(Color(0.13, 0.42, 0.22, 0.95), Color(0.55, 1.0, 0.62, 0.9)))
		joinb2.pressed.connect(func():
			var c := codein.text.strip_edges()
			if c != "":
				print("INVITE join code=", c)
				Net.open("client", c))
		rowc.add_child(copyb)
		rowc.add_child(codein)
		rowc.add_child(joinb2)
		box.add_child(rowc)
	var back := Button.new()
	back.text = "رجوع"
	back.custom_minimum_size = Vector2(0, 48)
	back.add_theme_font_size_override("font_size", 40)
	if font:
		back.add_theme_font_override("font", font)
	back.add_theme_stylebox_override("normal", _box_style(Color(0.16, 0.20, 0.26, 0.95), Color(1.0, 0.86, 0.5, 0.9)))
	back.pressed.connect(func():
		if _panel_layer != null:
			Sfx.flat("ui/close")
			_panel_layer.queue_free()
			_panel_layer = null)
	box.add_child(back)
	print("LOBBY panel open kind=", kind, " rows=", _panel_rows(kind).size())

# ===== 23-12 (بند ٢٥): اختيار الوضع في اللوبي — سولو/دوز/سكواد، بيتحفظ =====
func _make_mode_bar(root: Control) -> void:
	# 23-12: الشريط جوّه العمود نفسه (مش عايم فوق العنوان) عشان مفيش تراكب على ٣٩٠
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.custom_minimum_size = Vector2(0, 44)
	root.add_child(hb)
	root.move_child(hb, 0)
	# 24-12 (main ٤:٢٠): «مفيش إنجليزي جوّه العربي» — الإنجليزي المتعرّب بيتغيّر لعربي.
	var modes := [["فردي", "solo"], ["ثنائي", "duo"], ["فرقة", "squad"]]
	var label := Label.new()
	label.custom_minimum_size = Vector2(52, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	if font:
		label.add_theme_font_override("font", font)
	var refresh := func():
		for i in hb.get_child_count():
			var c = hb.get_child(i)
			if c is Button:
				var on: bool = c.get_meta("mode") == Settings.mode
				c.add_theme_stylebox_override("normal", _rail_style(
					Color(0.55, 0.42, 0.12, 0.95) if on else Color(0.10, 0.13, 0.18, 0.86),
					Color(1.0, 0.86, 0.5, 1.0) if on else Color(0.85, 0.72, 0.42, 0.45)))
		var n := "١" if Settings.mode == "solo" else ("٢" if Settings.mode == "duo" else "٤")
		label.text = n + " / " + n
		label.visible = false
	for m in modes:
		var b := Button.new()
		b.text = m[0]
		b.set_meta("mode", m[1])
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 16)
		if font:
			b.add_theme_font_override("font", font)
		b.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
		b.pressed.connect(func():
			if Settings.mode != m[1]:
				Sfx.flat("ui/select")
			Settings.mode = m[1]
			Settings.save_cfg()
			print("LOBBY mode=", Settings.mode)
			refresh.call()
			_refresh_squad())
		hb.add_child(b)
	refresh.call()

# ===== 23-12 (بند ٢٣ + ٢٤): قائمة الفريق في اللوبي — ١/٤ بأسماء، وزرار جاهز =====
var _ready_state := false
var _squad_head: Label = null
var _ready_btn: Button = null


func _squad_size() -> int:
	return 1 if Settings.mode == "solo" else (2 if Settings.mode == "duo" else 4)


func _make_squad_panel(root: Control) -> void:
	var col := VBoxContainer.new()
	col.anchor_left = 0.0
	col.anchor_right = 0.0
	# ٢٩-١٢: اترفع (٠٫٢٠ ← ٠٫٠٩) عشان الشريط يبدأ تحته على ٣٩٠ (كان بينتهي ١٩٣ والشريط ١٤٣).
	col.anchor_top = 0.09
	col.anchor_bottom = 0.09
	col.offset_left = 6
	col.offset_right = 184
	col.grow_vertical = Control.GROW_DIRECTION_END
	col.add_theme_constant_override("separation", 4)
	root.add_child(col)
	_squad_head = Label.new()
	_squad_head.add_theme_font_size_override("font_size", 22)
	_squad_head.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	_squad_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if font:
		_squad_head.add_theme_font_override("font", font)
	col.add_child(_squad_head)
	_ready_btn = Button.new()
	_ready_btn.custom_minimum_size = Vector2(182, 40)
	_ready_btn.add_theme_font_size_override("font_size", 15)
	_ready_btn.text_direction = Control.TEXT_DIRECTION_RTL
	_ready_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font:
		_ready_btn.add_theme_font_override("font", font)
	_ready_btn.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	_ready_btn.pressed.connect(func():
		_ready_state = not _ready_state
		print("LOBBY ready=", _ready_state)
		_refresh_squad())
	col.add_child(_ready_btn)
	_refresh_squad()


func _refresh_squad() -> void:
	if _squad_head == null:
		return
	var n := _squad_size()
	_squad_head.text = "الفريق ١/%d" % n
	# الصفوف بتتبني من جديد كل مرة الوضع بيتغيّر
	for c in _squad_head.get_parent().get_children():
		if c.has_meta("slot"):
			c.queue_free()
	var pr := _read_progress()
	var names := ["أنت | " + _rank_name(int(pr["level"])), "بوت | رفيق", "بوت | سند", "بوت | ظل"]
	for i in n:
		var row := PanelContainer.new()
		row.set_meta("slot", true)
		row.custom_minimum_size = Vector2(182, 40)
		row.add_theme_stylebox_override("panel", _rail_style(
			Color(0.10, 0.13, 0.18, 0.90) if i == 0 else Color(0.08, 0.10, 0.14, 0.80),
			Color(1.0, 0.86, 0.5, 0.95) if i == 0 else Color(0.7, 0.75, 0.85, 0.45)))
		var lb := Label.new()
		lb.text = names[i]
		lb.add_theme_font_size_override("font_size", 22)
		lb.add_theme_color_override("font_color", Color(0.93, 0.95, 0.98))
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if font:
			lb.add_theme_font_override("font", font)
		row.add_child(lb)
		_squad_head.get_parent().add_child(row)
		_squad_head.get_parent().move_child(row, _squad_head.get_index() + 1 + i)
	# 28-12 (مهند): في الفردي مفيش حد تجهّزله — الزرار كان بيبان صندوق فاضي.
	if _ready_btn != null:
		_ready_btn.visible = n > 1
	_ready_btn.text = "جاهز ✓" if _ready_state else "جاهز"
	_ready_btn.add_theme_stylebox_override("normal", _rail_style(
		Color(0.13, 0.42, 0.22, 0.95) if _ready_state else Color(0.16, 0.20, 0.26, 0.95),
		Color(0.45, 0.95, 0.55, 1.0) if _ready_state else Color(0.85, 0.72, 0.42, 0.6)))

# ٢٦-١٢ (main ١٠:١٤): الاستيراد مش شغال لكل الملفات على الشجرة (moon_rock .import valid=false
# ومفيش .scn) — فبنقرا الـglTF/glb وقت التشغيل بنفس مسار GLTFDocument.
func _scene_or_runtime(path: String) -> PackedScene:
	var ps: PackedScene = load(path)
	if ps != null:
		return ps
	# ٢٩-١٢: GLTFDocument كان بياخد أي مسار — ولما الملف يبقى .scn (مورد جودت ثنائي)
	# كان بيحاول يقراه كـglTF ويطبع «Expected 'true', 'false', or 'null', got 'RSRC'».
	# المسار الاحتياطي ده للـglTF بس.
	var ext := path.get_extension().to_lower()
	if ext != "glb" and ext != "gltf":
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var gp := path
	if not gp.begins_with("res://"):
		gp = "res://" + gp
	var abs_path := ProjectSettings.globalize_path(gp)
	if abs_path == "" or not FileAccess.file_exists(abs_path):
		return null
	if doc.append_from_file(abs_path, st) != OK:
		return null
	var n3 := doc.generate_scene(st)
	if n3 == null:
		return null
	var packed := PackedScene.new()
	if packed.pack(n3) != OK:
		return null
	print("RUNTIME_SCENE path=", path)
	return packed



# 28-12 (مهند): «الفرعون بنفسجي في المنيو» + «مفيش سلاح في إيده».
# البنفسجي = مادة بتشاور على تكسترة مش موجودة: المشهد المستورد ناقص الصور.
# بنعيد قراءة الـglb نفسه وقت التشغيل (GLTFDocument بيجيب الصور جوّاه) وبناخد
# مواد الأسطح منه. والسلاح بيتربط بعظمة الإيد اليمين بـBoneAttachment3D.
# ١-١-٢٧: عدد مواد glTF اللي بتعلن baseColorTexture جوه الملف نفسه.
# -1 = مقدرتش أقرا الملف (مش glb/gltf أو مش موجود) — ساعتها مفيش حكم.
func _glb_declared_textures(path: String) -> int:
	if path == "":
		return -1
	var gp := path if path.begins_with("res://") else "res://" + path
	var abs_path := ProjectSettings.globalize_path(gp)
	if not FileAccess.file_exists(abs_path):
		return -1
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return -1
	f.seek(12)
	var clen := f.get_32()
	f.get_32()  # نوع الشانك (JSON = 0x4E4F534A)
	if clen <= 0 or clen > 33554432:
		f.close()
		return -1
	var js := f.get_buffer(clen).get_string_from_utf8()
	f.close()
	var parsed = JSON.parse_string(js)
	if typeof(parsed) != TYPE_DICTIONARY:
		return -1
	var n := 0
	for mm in (parsed as Dictionary).get("materials", []):
		var pbr = (mm as Dictionary).get("pbrMetallicRoughness", {})
		if pbr is Dictionary and (pbr as Dictionary).has("baseColorTexture"):
			n += 1
	return n


func _hero_textures_and_gun(inst: Node3D) -> void:
	var src := String(inst.get_meta("src_glb", ""))
	var sk: Skeleton3D = null
	for x in inst.find_children("*", "Skeleton3D", true, false):
		sk = x
		break
	# ١-١-٢٧ (main): العدّاد القديم كان بيعدّ «مادة بلون بدون تكستشر» على إنها ناقصة،
	# فبيخفّي موديلات سليمة (UAL2: مادتين بلون صريح. فارس: ١٠ من ١٢ بلون).
	# الناقص الحقيقي = مادة بتعلن baseColorTexture في الملف ومحصلتش. بنقرا الملف ونقارن.
	var total := 0
	var textured := 0
	var flat := 0
	var notmat := 0
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			total += 1
			var mat = m.get_surface_override_material(si)
			if mat == null:
				mat = m.mesh.surface_get_material(si)
			if not (mat is BaseMaterial3D):
				notmat += 1
			elif (mat as BaseMaterial3D).albedo_texture != null:
				textured += 1
			else:
				flat += 1
	var declared := _glb_declared_textures(src)
	var missing := 0
	if declared > 0:
		missing = maxi(declared - textured, 0)
	print("HERO_TEXCHECK declared=", declared, " textured=", textured, " flat=", flat, " notmat=", notmat, " total=", total, " missing=", missing, " src=", src)
	if missing > 0 and src != "":
		var d := GLTFDocument.new()
		var st := GLTFState.new()
		if d.append_from_file(ProjectSettings.globalize_path(src), st) == OK:
			var ref := d.generate_scene(st)
			if ref != null:
				var fixed := 0
				var ref_meshes := ref.find_children("*", "MeshInstance3D", true, false)
				var my_meshes := inst.find_children("*", "MeshInstance3D", true, false)
				for i in mini(ref_meshes.size(), my_meshes.size()):
					var rm := ref_meshes[i] as MeshInstance3D
					var mm := my_meshes[i] as MeshInstance3D
					if rm == null or mm == null or rm.mesh == null:
						continue
					for si2 in rm.mesh.get_surface_count():
						var rmat = rm.mesh.surface_get_material(si2)
						if rmat != null:
							mm.set_surface_override_material(si2, rmat)
							fixed += 1
				print("HERO_TEXFIX applied=", fixed)
				ref.free()
	if sk == null:
		print("HERO_GUN no_skeleton")
		return
	var hb := -1
	for b in sk.get_bone_count():
		var bn := sk.get_bone_name(b).to_lower()
		# ٣١-١٢: ريج اللوبي إسمه wrist.R وريج الهيرو في المنيو إسمه hand_r (UE style) —
		# ولا واحد منهم كان داخل في الفلتر القديم، فالسلاح ماكانش بيركب في الحالتين.
		if bn.contains("righthand") or bn.contains("right_hand") or bn.ends_with("r_hand") or bn == "wrist.r" or bn == "hand_r":
			hb = b
			break
	if hb < 0:
		print("HERO_GUN no_hand_bone")
		return
	# 28-12 (vc283: HERO_GUN gun_missing): المسار الواحد مش موجود في كل بيلد.
	# بنجرّب كذا مسار، ولو مفيش ولا واحد بنبني بندقية من بريميتيفز — السلاح
	# عمره ما يختفي مهما كان محتوى البيلد.
	var gun: Node3D = null
	var gk := 1.0
	for _gp in ["res://assets/library/quaternius-guns/models__guns__quaternius__SciFiModularGuns__Barrel_Pistol_2.glb",
			"res://assets/library/weapons-polyy/modern_tactical_carbine.glb",
			"res://assets/library/weapons-polyy/compact_submachine_gun.glb",
			"res://assets/library/weapons-polyy/pump_action_shotgun.glb",
			"res://assets/library/quaternius-guns/models__guns__quaternius__SciFiModularGuns__Barrel_Single.glb"]:
		# 28-12: في الحزمة المصدّرة الملف الخام مش موجود، بس remap الـ.import موجود —
		# فبنفحص ResourceLoader كمان، مش FileAccess لوحده.
		if not (ResourceLoader.exists(_gp) or FileAccess.file_exists(_gp)):
			continue
		var gscene: PackedScene = load(_gp)
		if gscene == null:
			var gd := GLTFDocument.new()
			var gs := GLTFState.new()
			if gd.append_from_file(ProjectSettings.globalize_path(_gp), gs) != OK:
				continue
			var gnode := gd.generate_scene(gs)
			if gnode == null:
				continue
			var packed := PackedScene.new()
			packed.pack(gnode)
			gscene = packed
		if gscene == null:
			continue
		var g: Node3D = gscene.instantiate()
		if g == null:
			continue
		var glen := 0.0
		for gmi in g.find_children("*", "MeshInstance3D", true, false):
			var g2 := gmi as MeshInstance3D
			if g2 != null and g2.mesh != null:
				var ga: AABB = g2.mesh.get_aabb()
				glen = maxf(glen, maxf(ga.size.x, maxf(ga.size.y, ga.size.z)))
		gk = 1.0 if glen <= 0.001 else (0.78 / glen)
		g.scale = Vector3(gk, gk, gk)
		gun = g
		print("HERO_GUN src=", _gp, " native_len=", snappedf(glen, 0.001), " scale=", snappedf(gk, 0.001))
		break
	if gun == null:
		gun = _fallback_rifle()
		gk = 1.0
		print("HERO_GUN src=procedural (مفيش ملف سلاح في البيلد)")
	# 28-12 (مهند): الربط النهائي — BoneAttachment3D تحت الـSkeleton3D على عظمة
	# الإيد اليمين، والسلاح ابنه بترانسفورم محلي ثابت. بيتبع الإيد تلقائيًا.
	var mount := BoneAttachment3D.new()
	mount.name = "GunMount"
	mount.bone_name = sk.get_bone_name(hb)
	sk.add_child(mount)
	mount.add_child(gun)
	gun.transform = GUN_LOCAL
	_hero_skel = sk
	_hero_hand = hb
	_hero_gun = gun
	_hero_gun_scale = 1.0
	print("HERO_GUN bone=", sk.get_bone_name(hb), " node=", gun.name, " in_scene=", gun.is_inside_tree())
	# 28-12: السلاح بيتركّب على العظمة بس مكانه ممكن يقع جوّه الجسم — بنقيس.
	var _hp: Vector3 = gun.global_position
	var _gp2: Vector3 = gun.global_position
	var _gvis: bool = gun.visible
	for _g3 in gun.find_children("*", "MeshInstance3D", true, false):
		if (_g3 as MeshInstance3D).mesh != null:
			var _a3: AABB = (_g3 as Node3D).global_transform * (_g3 as MeshInstance3D).mesh.get_aabb()
			print("HERO_GUN_POS hand=", _hp.snapped(Vector3(0.01,0.01,0.01)), " gun=", _gp2.snapped(Vector3(0.01,0.01,0.01)),
				" aabb_center=", (_a3.position + _a3.size * 0.5).snapped(Vector3(0.01,0.01,0.01)),
				" size=", _a3.size.snapped(Vector3(0.01,0.01,0.01)), " visible=", _gvis)
			break



# 28-12: بندقية من بريميتيفز — موجودة في أي بيلد حتى لو ملفات السلاح مش متضمّنة.
func _fallback_rifle() -> Node3D:
	var root := Node3D.new()
	root.name = "HeroRifle"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.10, 0.10, 0.11)
	mat.metallic = 0.65
	mat.roughness = 0.38
	var parts := [
		[Vector3(0.055, 0.085, 0.50), Vector3(0.0, 0.0, 0.0)],
		[Vector3(0.032, 0.032, 0.32), Vector3(0.0, 0.012, -0.40)],
		[Vector3(0.048, 0.10, 0.20), Vector3(0.0, -0.02, 0.30)],
		[Vector3(0.042, 0.15, 0.06), Vector3(0.0, -0.11, -0.02)],
		[Vector3(0.038, 0.11, 0.05), Vector3(0.0, -0.09, 0.13)],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[0]
		mi.mesh = bm
		mi.material_override = mat
		mi.position = p[1]
		root.add_child(mi)
	return root


# 28-12 (main): القياس من عظام الهيكل نفسه — مش من get_aabb() (بيرجّع صندوق
# الـbind pose ومش بيتبع الـscale ولا الكليب). الراس والقدم بالإسقاط على الكاميرا،
# والفرق بالبكسل ÷ ارتفاع الفيوبورت = النسبة الحقيقية. حلقة تصحّح نفسها.
func _hero_bone_frac(inst: Node3D, cam: Camera3D) -> float:
	var sk: Skeleton3D = null
	for x in inst.find_children("*", "Skeleton3D", true, false):
		sk = x
		break
	if sk == null:
		return -1.0
	var hi := -1
	for nm in ["mixamorig_Head", "Head", "head"]:
		hi = sk.find_bone(nm)
		if hi >= 0:
			break
	if hi < 0:
		for bi in sk.get_bone_count():
			if String(sk.get_bone_name(bi)).to_lower().contains("head"):
				hi = bi
				break
	var fi := -1
	for nm in ["mixamorig_LeftFoot", "LeftFoot", "mixamorig_RightFoot", "RightFoot", "foot"]:
		fi = sk.find_bone(nm)
		if fi >= 0:
			break
	if fi < 0:
		for bi in sk.get_bone_count():
			if String(sk.get_bone_name(bi)).to_lower().contains("foot"):
				fi = bi
				break
	if hi < 0 or fi < 0:
		return -1.0
	var hp: Vector3 = sk.global_transform * sk.get_bone_global_pose(hi).origin
	var fp: Vector3 = sk.global_transform * sk.get_bone_global_pose(fi).origin
	var a: Vector2 = cam.unproject_position(hp)
	var b: Vector2 = cam.unproject_position(fp)
	var vh: float = maxf(get_viewport().get_visible_rect().size.y, 1.0)
	_last_foot_frac = b.y / vh
	return absf(b.y - a.y) / vh


var _last_foot_frac := 0.0


# 28-12 (مهند): القياس كان بيحصل قبل ما النافذة تاخد مقاسها (٣٩٠×٨٤٤)،
# فالنسبة بتطلع صح في اللوج وغلط على الشاشة. بنعيد القياس بعد فريمين.
func _hero_refit(inst: Node3D) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(inst):
		return
	# 0.42 على العظام = ~٠٫٥٥ من الشاشة على الميش (العظمة بتقيس من الرقبة، والحِتة فوقها
	# هي التاج — قياسها لوحده بيكبّر الجسم).
	_fit_hero_to_screen(inst, 0.42, 0.80)
	var fy := _hero_feet_y(inst)
	if fy > -900.0:
		inst.position.y -= fy
	var cam2: Camera3D = get_viewport().get_camera_3d()
	print("HERO_REFIT frac=", snappedf(_hero_bone_frac(inst, cam2), 0.001), " foot=", snappedf(_last_foot_frac, 0.001),
		" pos=", inst.position, " scale=", snappedf(inst.scale.x, 0.001), " vp=", get_viewport().get_visible_rect().size)


# ٢٩-١٢ (main ٠٢:٥٣): HERO_BOX من **العظام** مش من get_aabb() — الـAABB على ميش
# مربوط بيرجّع bind pose وبيعطي إطار مش موجود في الكادر. العظام بتتبع الكليب والـscale.
func _hero_box_report(inst: Node3D) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(inst):
		return
	var cam3: Camera3D = get_viewport().get_camera_3d()
	if cam3 == null:
		print("HERO_BOX no_camera")
		return
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	var lo_y := 1e9
	var hi_y := -1e9
	var nb := 0
	for _n in inst.find_children("*", "Skeleton3D", true, false):
		var sk := _n as Skeleton3D
		if sk == null:
			continue
		for bi in sk.get_bone_count():
			var bp: Vector3 = sk.global_transform * sk.get_bone_global_pose(bi).origin
			lo_y = minf(lo_y, bp.y)
			hi_y = maxf(hi_y, bp.y)
			var sp: Vector2 = cam3.unproject_position(bp)
			mn = Vector2(minf(mn.x, sp.x), minf(mn.y, sp.y))
			mx = Vector2(maxf(mx.x, sp.x), maxf(mx.y, sp.y))
			nb += 1
	var vh: float = maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var vw: float = maxf(get_viewport().get_visible_rect().size.x, 1.0)
	print("HERO_BOX src=bones bones=", nb,
		" left=", snappedf(mn.x, 1.0), " right=", snappedf(mx.x, 1.0),
		" top=", snappedf(mn.y, 1.0), " bottom=", snappedf(mx.y, 1.0),
		" frac_h=", snappedf((mx.y - mn.y) / vh, 0.001),
		" cx_frac=", snappedf(((mn.x + mx.x) * 0.5) / vw, 0.001),
		" bones_y=", snappedf(lo_y, 0.01), "..", snappedf(hi_y, 0.01),
		" vp=", get_viewport().get_visible_rect().size,
		" cam=", cam3.global_position, " pitch=", snappedf(cam3.global_rotation_degrees.x, 0.01))


func _hero_feet_y(inst: Node3D) -> float:
	var best := 1e9
	var found := false
	for sk in inst.find_children("*", "Skeleton3D", true, false):
		var s := sk as Skeleton3D
		if s == null:
			continue
		for i in s.get_bone_count():
			var p: Vector3 = (s.global_transform * s.get_bone_global_pose(i)).origin
			best = minf(best, p.y)
			found = true
	if not found:
		return -1000.0
	return best


func _fit_hero_to_screen(inst: Node3D, target_frac: float, foot_target: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		print("HERO_FIT no_camera")
		return
	# ٢٩-١٢ (main ٠٢:٢٩): ممنوع لمس scale. البطل بيتكبّر ٣٫٩× كان بيعمل موديل ٦+ متر
	# وبيمنع الإقلاع. الضبط بقى بحركة الكاميرا (dolly) على المحور بينها وبين البطل.
	var _start_scale: Vector3 = inst.scale
	for pass_i in range(1, 5):
		var frac: float = _hero_bone_frac(inst, cam)
		if frac < 0.0:
			print("HERO_FIT no_bones")
			return
		var k: float = 1.0
		if frac > 0.005:
			k = target_frac / frac
		print("HERO_FIT pass=", pass_i, " frac=", snappedf(frac, 0.001), " k=", snappedf(k, 0.001), " scale=", snappedf(inst.scale.y, 0.001), " foot_frac=", snappedf(_last_foot_frac, 0.001))
		if absf(frac - target_frac) <= target_frac * 0.03 or pass_i == 4:
			break
		# ٢٩-١٢ (main ٠٢:٥٠): لا scale ولا كاميرا — بنحرّك **موضع** البطل على محور
		# الكاميرا/البطل لحد ما النسبة توصل الهدف. الحجم الظاهر = الارتفاع/المسافة.
		var to_h: Vector3 = inst.global_position - cam.global_position
		var d0: float = to_h.length()
		if d0 < 0.2:
			break
		var want: float = d0 / clampf(k, 0.25, 4.0)
		inst.global_position = cam.global_position + to_h.normalized() * want
	# الوقفة: القدمان عند ٠٫٩٠ من ارتفاع الشاشة — بنحرك Y لحد ما توصل.
	for step_i in range(1, 5):
		_hero_bone_frac(inst, cam)
		var d: float = foot_target - _last_foot_frac
		print("HERO_FOOT step=", step_i, " foot_frac=", snappedf(_last_foot_frac, 0.001), " d=", snappedf(d, 0.001))
		if absf(d) <= 0.02:
			break
		# نحوّل فرق النسبة لمتر: ارتفاع الجسم الحقيقي ÷ نسبته = متر/نسبة
		var body_m: float = 2.056 * inst.scale.y
		var frac_now: float = _hero_bone_frac(inst, cam)
		var m_per_frac: float = body_m / maxf(frac_now, 0.01)
		inst.position.y -= d * m_per_frac
	# ٢٩-١٢ (main ٠٢:٥٢): تثبيت البطل في الإطار بحساب، مش بالتجربة:
	# الحجم الظاهر = الارتفاع / (2·tan(fov/2)·المسافة) ⇒ المسافة من النسبة المطلوبة.
	var _hm := 2.056
	var _want := 0.60
	var _half := tan(deg_to_rad(cam.fov * 0.5))
	var _dist: float = _hm / (2.0 * _half * _want)
	var _fwd: Vector3 = -cam.global_transform.basis.z
	var _right: Vector3 = cam.global_transform.basis.x
	inst.global_position = cam.global_position + _fwd * _dist - _right * (_dist * 0.22) - Vector3(0.0, 0.32, 0.0)
	# HERO_BOX — حدود البطل على الشاشة (إسقاط زوايا AABB)
	var _cam_u := cam
	var _mn := Vector2(1e9, 1e9)
	var _mx := Vector2(-1e9, -1e9)
	for _mi in inst.find_children("*", "MeshInstance3D", true, false):
		var _m: Mesh = (_mi as MeshInstance3D).mesh
		if _m == null:
			continue
		var _a: AABB = (_mi as MeshInstance3D).global_transform * _m.get_aabb()
		for _c in 8:
			var _pt: Vector3 = _a.position + Vector3(_a.size.x * float(_c & 1), _a.size.y * float((_c >> 1) & 1), _a.size.z * float((_c >> 2) & 1))
			var _sp: Vector2 = _cam_u.unproject_position(_pt)
			_mn = Vector2(minf(_mn.x, _sp.x), minf(_mn.y, _sp.y))
			_mx = Vector2(maxf(_mx.x, _sp.x), maxf(_mx.y, _sp.y))
	print("HERO_BOX left=", snappedf(_mn.x, 1.0), " right=", snappedf(_mx.x, 1.0), " top=", snappedf(_mn.y, 1.0), " bottom=", snappedf(_mx.y, 1.0), " frac_h=", snappedf((_mx.y - _mn.y) / maxf(get_viewport().get_visible_rect().size.y, 1.0), 0.001))
	# ٢٩-١٢: تقرير الإصلاح — scale لازم يفضل ١٫٠
	var _h_m: float = 2.056 * inst.scale.y  # ٢٫٠٥٦ م مقيسة من rb-pharaoh-rifle.glb عند scale=1
	var _win: Vector2i = get_window().size if get_window() != null else Vector2i.ZERO
	print("HERO_FIX scale=", snappedf(inst.scale.y, 0.001), " height_m=", snappedf(_h_m, 0.01),
		" frac_of_screen=", snappedf(_hero_bone_frac(inst, cam), 0.001),
		" window=", _win, " viewport=", Vector2i(get_viewport().get_visible_rect().size),
		" start_scale=", snappedf(_start_scale.y, 0.001))

# 28-12 (main): في العرضي الموديل مبيتحركش رأسيًا — القدمان على سطح البيدستال
# (1.60) واللي بيتحرك هو الكاميرا. حلقة: بُعد الكاميرا لضبط frac، وبعدها ارتفاعها
# لحد ما الراس تبقى تحت التايتل والقدمان فوق صف الأزرار.
func _fit_landscape(inst: Node3D) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		print("HERO_LAND no_camera")
		return
	var f0: float = _hero_bone_frac(inst, cam)
	if f0 < 0.0:
		print("HERO_LAND no_bones")
		return
	# ١) القدمان على سطح البيدستال — تعديل واحد، وبعدها الموضع العالمي ثابت.
	var foot_y: float = _hero_foot_world_y(inst)
	inst.position.y += (1.60 - foot_y)
	print("HERO_LAND feet_on_pedestal dy=", snappedf(1.60 - foot_y, 0.01), " pos_y=", snappedf(inst.position.y, 0.01))
	# ٢) الحجم ببُعد الكاميرا. الحجم الظاهر ∝ 1/البُعد، فالبُعد الجديد = البُعد × frac/الهدف.
	for pass_i in range(1, 5):
		var frac: float = _hero_bone_frac(inst, cam)
		if frac < 0.001:
			break
		var dist: float = (inst.global_position - cam.global_position).dot(-cam.global_transform.basis.z)
		var want: float = dist * (frac / 0.585)
		print("HERO_LAND pass=", pass_i, " frac=", snappedf(frac, 0.001), " dist=", snappedf(dist, 0.01), " want=", snappedf(want, 0.01))
		if absf(frac - 0.585) <= 0.03:
			break
		cam.position += cam.global_transform.basis.z * (want - dist)
	# ٣) الارتفاع: القدمان فوق صف الأزرار (هدف ٠٫٨٠ من ارتفاع الشاشة).
	for pass_i in range(1, 5):
		_hero_bone_frac(inst, cam)
		var d: float = 0.80 - _last_foot_frac
		var dist2: float = (inst.global_position - cam.global_position).dot(-cam.global_transform.basis.z)
		var vis_h: float = 2.0 * maxf(dist2, 0.1) * tan(deg_to_rad(cam.fov * 0.5))
		print("HERO_LAND foot step=", pass_i, " foot_frac=", snappedf(_last_foot_frac, 0.001), " d=", snappedf(d, 0.001), " vis_h=", snappedf(vis_h, 0.01))
		if absf(d) <= 0.03:
			break
		# القدمان تحت؟ ننزّل الكاميرا (الحسم: نزول الكاميرا بيرفع الجسم في الكادر).
		cam.position.y += d * vis_h * 0.5
	print("HERO_LAND final frac=", snappedf(_hero_bone_frac(inst, cam), 0.001), " foot_frac=", snappedf(_last_foot_frac, 0.001), " head=", snappedf(_hero_head_px(inst, cam), 0.001))


func _hero_foot_world_y(inst: Node3D) -> float:
	var sk: Skeleton3D = null
	for x in inst.find_children("*", "Skeleton3D", true, false):
		sk = x
		break
	if sk == null:
		return inst.global_position.y
	for bi in sk.get_bone_count():
		var nm := String(sk.get_bone_name(bi)).to_lower()
		if nm.contains("leftfoot") or nm.contains("rightfoot"):
			return (sk.global_transform * sk.get_bone_global_pose(bi).origin).y
	return inst.global_position.y


func _hero_head_px(inst: Node3D, cam: Camera3D) -> float:
	var sk: Skeleton3D = null
	for x in inst.find_children("*", "Skeleton3D", true, false):
		sk = x
		break
	if sk == null:
		return 1.0
	for bi in sk.get_bone_count():
		if String(sk.get_bone_name(bi)).to_lower().contains("head"):
			var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(bi).origin
			return cam.unproject_position(p).y / maxf(get_viewport().get_visible_rect().size.y, 1.0)
	return 1.0


# 28-12: فريم مرسوم فعليًا لو فيه شاشة، وفريم عادي في الـheadless.
# من غيرها أي await على frame_post_draw بيقف للأبد في الـheadless (مفيش رسم = مفيش إشارة)
# والتحميل كله بيتجمّد عند ٣-٤٪ معالج — السبلاش ما بيتشالش واللعبة ما بتوصلش للمباراة.
func _drawn_frame() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
