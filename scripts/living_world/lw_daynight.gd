extends RefCounted
# AWLAMY LIVING WORLD — DAY_NIGHT_SYSTEM
# وحدة الوقت والنهار/الليل. ملك طبقة الحياة؛ مش بتلمس تضاريس ولا مياه ولا مباني.
#
# المصدر: Sky3D (github.com/TokisanGames/Sky3D) — MIT — مثبّت في addons/sky_3d.
# الطريقة: Sky3D بياخد Environment بتاع اللعبة وبيحط شمسه وقمره وسماسته.
# شمس اللعبة القديمة (جروب "sun") بتتقفل بالطفي مش بالحذف (قاعدة ١: مفيش حذف).
#
# الوقت: دقيقة اللعبة = minutes_per_day دقيقة حقيقية (افتراضي ٢٠) — يعني يوم كامل في ٢٠ دقيقة.

const SKY3D_PATH := "res://addons/sky_3d/src/Sky3D.gd"
const SKY_SHADER := "res://addons/sky_3d/shaders/SkyMaterial.gdshader"
const COMPAT_SHADER := "res://addons/sky_3d/shaders/SkyMaterial-Compat.gdshader"

# القاهرة — إحداثيات المنطقة المصرية اللي اللعبة بتبني عليها.
const LAT_DEG := 30.0444
const LON_DEG := 31.2357
const UTC_OFFSET := 2.0

var W = null          # منسّق طبقة الحياة
var sky3d = null      # عقدة Sky3D
var env = null        # Environment بتاع اللعبة (نفس اللي main.gd عمله)
var _own_env = null    # البيئة اللي طبقتنا عملتها لو ملقيتش بيئة اللعبة (_unused بعد ما اللعبة تبني بتاعتها)
var old_sun = null    # شمس اللعبة القديمة — بتتقفل مش بتتشال
var old_sky_mat = null  # سما اللعبة القديمة — محفوظة كمرجع (قاعدة ١: مفيش حذف)
var old_sky_path := ""
var minutes_per_day := 20.0
var start_hour := 17.25
var frames_synced := 0
var _reported := false
var _last_report_ms := 0
# الليل بيزوّد الضباب شويّة (نسبة على أساس env.gd)، مش بيستبدله.
const NIGHT_FOG_BEGIN_MUL := 1.0
const NIGHT_FOG_END_MUL := 1.0

# ── HDRI (Poly Haven, CC0) — سما حقيقية بدل الإجرائية ────────────────
const ENVCFG = preload("res://scripts/env.gd")
const HDRI_DAY := "res://assets/sky/sky_day_kloofendal_48d_partly_cloudy_2k.hdr"
const HDRI_SUNSET := "res://assets/sky/sky_sunset_belfast_puresky_2k.hdr"
const HDRI_NIGHT := "res://assets/sky/sky_night_dikhololo_2k.hdr"
var hdri_active := false
var hdri_file := ""
# شمس واحدة بس — قايمة مقفولة مرة واحدة وبنتظبط كل تِك.
var _sun_list := []
var _sun_keep: DirectionalLight3D = null
var _sun_finalized := false


func _make_hdr_sky(env: Environment) -> void:
	# نهار / غروب / ليل — التبديل بمسار واحد بس.
	var _pick := "day"
	for _a in OS.get_cmdline_user_args():
		if String(_a).begins_with("--sky="):
			_pick = String(_a).substr(6)
	var _paths := {
		"day": "res://assets/sky/sky_day_kloofendal_48d_partly_cloudy_2k.hdr",
		"sunset": "res://assets/sky/sky_sunset_belfast_puresky_2k.hdr",
		"night": "res://assets/sky/sky_night_dikhololo_2k.hdr",
	}
	var _path: String = String(_paths.get(_pick, _paths["day"]))
	# ٢٩-١٠: load() بيرجع null لأن الـ.hdr مالوش .import. بنقراه من القرص زي خامات الأرض.
	var _tex = load(_path)
	if _tex == null:
		var _img := Image.new()
		var _err := _img.load(ProjectSettings.globalize_path(_path))
		if _err == OK and _img.get_width() > 0:
			# ٢٩-١٠: ٢٠٤٨×١٠٢٤ HDR = ذاكرة كبيرة على جهاز ٢ جيجا (الرن مات OOM).
			# سما ١٠٢٤×٥١٢ كفاية تمامًا للبانوراما.
			if _img.get_width() > 1024:
				_img.resize(1024, 512, Image.INTERPOLATE_BILINEAR)
			_tex = ImageTexture.create_from_image(_img)
			print("LW_HDRSKY from_disk=true w=", _img.get_width(), " h=", _img.get_height(), " fmt=", _img.get_format())
		else:
			print("LW_HDRSKY FAIL img_err=", _err, " path=", _path)
			return
	var _mat := PanoramaSkyMaterial.new()
	_mat.panorama = _tex
	_mat.energy_multiplier = 1.0
	_mat.sky_energy_multiplier = 1.0
	var _sky := Sky.new()
	_sky.sky_material = _mat
	env.sky = _sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	# الشمس القديمة كانت بتتقفل فوق في مسار Sky3D — هنا بنشغّلها بقوتها.
	if old_sun != null and is_instance_valid(old_sun) and old_sun is DirectionalLight3D:
		(old_sun as DirectionalLight3D).visible = true
		(old_sun as DirectionalLight3D).light_energy = _arg_num("--lwsun", 1.45)
	print("LW_HDRSKY pick=", _pick, " path=", _path, " loaded=", _tex != null,
		" amb_energy=", snappedf(env.ambient_light_energy, 0.01), " sky_contrib=", snappedf(env.ambient_light_sky_contribution, 0.01),
		" sun_energy=", snappedf((old_sun as DirectionalLight3D).light_energy, 0.01) if old_sun != null else -1.0)


func _init(host) -> void:
	W = host


func build() -> void:
	var tree: SceneTree = W.get_tree()
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null:
		print("LW_DAYNIGHT FAIL no_tree")
		return
	var we: WorldEnvironment = _find_world_env(tree)
	var env_created := false
	if we == null or we.environment == null:
		# الماتش مابيعملش WorldEnvironment خالص (main.gd._make_environment معرّفة ومش بتتنادى).
		# فطبقة الحياة هي اللي بتنشئه — بنفس قيم اللعبة الموثقة (ضباب ٢٥٠–١٤٠٠٠، أمبيَنت ٠٫٥٥).
		we = WorldEnvironment.new()
		we.name = "LW_WorldEnvironment"
		var e := Environment.new()
		e.background_mode = Environment.BG_SKY
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.55, 0.65, 0.80)
		e.ambient_light_energy = 0.55
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_exposure = 1.0
		e.tonemap_white = 4.0
		e.fog_enabled = true
		e.fog_mode = Environment.FOG_MODE_DEPTH
		e.fog_light_color = ENVCFG.FOG_COLOR
		e.fog_light_energy = 1.0
		# ٢٩-١٢ (main): الضباب مصدره scripts/env.gd — الليل بيعدّل نسبة بس، مش بيستبدل الرقم.
		e.fog_depth_begin = ENVCFG.FOG_BEGIN * NIGHT_FOG_BEGIN_MUL
		e.fog_depth_end = ENVCFG.FOG_END * NIGHT_FOG_END_MUL
		e.fog_depth_curve = ENVCFG.FOG_CURVE
		e.fog_aerial_perspective = 0.40
		e.fog_sky_affect = 0.35
		e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		if OS.get_cmdline_user_args().has("--lwamb0"):
			e.ambient_light_energy = 0.0
			e.fog_enabled = false
			e.fog_aerial_perspective = 0.0
			print("LW_AB ambient_off=true")
		we.environment = e
		W.add_child(we)
		env_created = true
		_own_env = we
		print("LW_DAYNIGHT env_created=true (مفيش WorldEnvironment في المشهد)")
	env = we.environment
	# ── ٢٩-١٢ (main): sky_3d خرج من مسار التشغيل ───────────────────────────
	# ملفاته الأربعة مش مستوردة، و--headless --import بيموت عند ١١٢ ثانية.
	# الافتراضي بقى PanoramaSkyMaterial + الـ٣ HDRIs (assets/sky). الإضافة سايبة
	# في مكانها متقفلة مش متمسوحة، وبترجع بـ--lwsky3d.
	panorama_mode = not OS.get_cmdline_user_args().has("--lwsky3d")
	if panorama_mode:
		_build_panorama()
		return
	# Sky3D مابيستبدلش سما موجودة (شرطه: sky == null). عشان كده بنشيل سما اللعبة من
	# الـEnvironment ونسجّلها في أرشيف الوحدة (مفيش حذف — المرجع محفوظ ونرجعها لو العلم اتقفل).
	if env.sky != null and env.sky.sky_material != null:
		old_sky_mat = env.sky.sky_material
		old_sky_path = (old_sky_mat.resource_path if old_sky_mat is Resource else "")
	env.sky = null

	# شمس اللعبة القديمة: تقفيل بالطفي، ومحفوظة في السجل عشان نرجعها لو اتقفل العلم.
	var suns := tree.get_nodes_in_group("sun")
	if suns.size() > 0:
		old_sun = suns[0]
		if old_sun is DirectionalLight3D:
			(old_sun as DirectionalLight3D).light_energy = 0.0
			(old_sun as DirectionalLight3D).visible = false
	print("LW_DAYNIGHT old_sun_off n=", suns.size(), " old_sky_archived=", old_sky_mat != null, " old_sky_path=", old_sky_path)

	# ٢٩-١٠ (main ١٠:٠٨): السما من الـHDRIs مباشرة — صفر اعتماد على addons/sky_3d.
	# السبب: ملفاته الأربعة (MoonMap/Milkyway/StarField/noise) مش مستوردة، وpreload بيفشل.
	# sky_3d سايبة في مكانها (مفيش حذف) وبترجع بفلاج --sky3d.
	if not OS.get_cmdline_user_args().has("--sky3d"):
		_make_hdr_sky(env)
		return

	var script: Script = load(SKY3D_PATH)
	if script == null:
		print("LW_DAYNIGHT FAIL sky3d_script_missing path=", SKY3D_PATH)
		return
	sky3d = script.new()
	sky3d.name = "LW_Sky3D"
	sky3d.environment = env
	sky3d.game_time_enabled = true
	sky3d.editor_time_enabled = false
	sky3d.sky_enabled = true
	sky3d.sun_enabled = true
	sky3d.moon_enabled = true
	sky3d.stars_enabled = true
	sky3d.clouds_enabled = true
	sky3d.fog_enabled = false
	# ٢٩-١٢ (main): الشمس مالكها Sky3D — فبنضبط إعدادها هي، مش بنكتب فوق طاقتها كل تِك.
	# 1.45 = نفس طاقة شمس env.gd في اللعبة.
	sky3d.sun_energy = _arg_num("--lwsun", 1.45)
	# ٢٩-١٢ (main): Sky3D مالك ambient_light_sky_contribution وبترجّعها بـtween كل تِك.
	# بنكتب على المالك مش على النتيجة — وإلا الأمبيَنت المقفول بيتحرك تحت إيدنا.
	sky3d.sky_contribution = 0.0
	print("LW_ENVOWNER sky3d.sky_contribution=", snappedf(sky3d.sky_contribution, 0.01))
	print("LW_SUNENERGY sky3d.sun_energy=", snappedf(sky3d.sun_energy, 0.01))
	W.add_child(sky3d)

	# SkyDome بيبني مشاهده في _ready، وSky3D بيحط environment عليه بعد add_child —
	# فالمشهد ما بيتبنيش (نجوم/سحاب/غلاف جوي). بنظبط البيئة ونبني المشهد صراحةً.
	if sky3d.sky != null and not sky3d.sky.is_scene_built:
		sky3d.sky.environment = env
		sky3d.sky._build_scene()
	# نسيج النجوم والسحاب بيتظبط لما السيتتر يتنادى — والقيم الافتراضية مش بتستدعي نفسها،
	# فبنمرّرها للشيدر صراحةً عشان الليل يبقى فيه نجوم مش تدرّج فاضي.
	if sky3d.sky != null and sky3d.sky.sky_material != null:
		var sm_star := sky3d.sky.sky_material as ShaderMaterial
		var tex_star: Texture2D = load("res://addons/sky_3d/assets/thirdparty/textures/milkyway/StarField.jpg")
		var tex_map: Texture2D = load("res://addons/sky_3d/assets/thirdparty/textures/milkyway/Milkyway.jpg")
		var tex_noise: Texture2D = load("res://addons/sky_3d/assets/textures/noise.jpg")
		sm_star.set_shader_parameter("starfield_enabled", true)
		sm_star.set_shader_parameter("starmap_enabled", true)
		var gen_star := _make_star_texture(1024, 512)
		if gen_star != null:
			sm_star.set_shader_parameter("star_field_texture", gen_star)
			print("LW_STARS_TEX generated=", gen_star.get_width(), "x", gen_star.get_height())
		elif tex_star != null:
			sm_star.set_shader_parameter("star_field_texture", tex_star)
		if tex_map != null:
			sm_star.set_shader_parameter("starmap_texture", tex_map)
		if tex_noise != null:
			sm_star.set_shader_parameter("noise_tex", tex_noise)
		print("LW_DAYNIGHT stars tex_star=", tex_star != null, " tex_map=", tex_map != null, " tex_noise=", tex_noise != null)
	print("LW_DAYNIGHT dome_scene_built=", (sky3d.sky != null and sky3d.sky.is_scene_built))
	_configure_shadows()
	_enforce_sky_lights()
	_apply_hdri(sky3d.tod.current_time if sky3d.tod != null else start_hour)
	_finalize_sun()
	_make_star_dome()
	if hdri_active and star_dome != null:
		star_dome.visible = false
		print("LW_STARDOME hidden_for_hdri=true")
	if hdri_active and sky3d != null:
		var hid := 0
		for nn in sky3d.find_children("*", "MeshInstance3D", true, false):
			var mi9b := nn as MeshInstance3D
			if mi9b != null and mi9b.is_visible_in_tree():
				mi9b.visible = false
				hid += 1
		print("LW_SKYDOME_HIDE meshes_hidden=", hid)

	# إعدادات الوقت والموقع — بعد الدخول للشجرة عشان TimeOfDay يكون اتعمل.
	if sky3d.tod != null:
		sky3d.tod.minutes_per_day = minutes_per_day
		sky3d.tod.latitude = deg_to_rad(LAT_DEG)
		sky3d.tod.longitude = deg_to_rad(LON_DEG)
		sky3d.tod.utc = UTC_OFFSET
		var _args := OS.get_cmdline_user_args()
		var _h := _arg_num("--lwhour", -1.0)
		sky3d.tod.current_time = _h if _h >= 0.0 else (22.0 if _args.has("--lwnight") else (12.0 if _args.has("--lwday") else start_hour))
		sky3d.tod.resume()
	# Godot بيرسم بـgl_compatibility هنا، وشيدر Sky3D الرئيسي بيطلب quarter_res subpass
	# (Forward+/Mobile بس). SkyDome بيختار نسخة Compat لما مشهد السما يتبني؛ بنضمنها هنا
	# لو لسه ما اتبنتش، عشان السما متطلعش فاضية.
	if env.sky != null and env.sky.sky_material is ShaderMaterial:
		var sm0 := env.sky.sky_material as ShaderMaterial
		var method := RenderingServer.get_current_rendering_method()
		if method != "forward_plus":
			var compat: Shader = load(COMPAT_SHADER)
			print("LW_DAYNIGHT shader_before=", (sm0.shader.resource_path if sm0.shader != null else "null"))
			if compat != null:
				sm0.shader = compat
				print("LW_DAYNIGHT shader=compat path=", compat.resource_path)
	print("LW_DAYNIGHT method=", RenderingServer.get_current_rendering_method())
	var mat_ok := false
	if env.sky != null and env.sky.sky_material is ShaderMaterial:
		var sm := env.sky.sky_material as ShaderMaterial
		mat_ok = sm.shader != null and (String(sm.shader.resource_path) == SKY_SHADER or String(sm.shader.resource_path) == COMPAT_SHADER)
	print("LW_DAYNIGHT build sky3d=", sky3d != null, " tod=", sky3d.tod != null,
		" sun=", sky3d.sun != null, " moon=", sky3d.moon != null, " dome=", sky3d.sky != null,
		" sky_shader_ok=", mat_ok, " env_same=", we.environment == env,
		" minutes_per_day=", minutes_per_day, " start_hour=", start_hour)


func _find_world_env(tree: SceneTree) -> WorldEnvironment:
	var root: Window = tree.root
	for n in root.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we != null and we.environment != null:
			return we
	return null


# Godot بيبني LIGHT0 (اللي شيدر السما بيقرا منه) من أول ضوء اتجاهي شغّال.
# بالليل Sky3D بيخلي طاقة الشمس ٠٫٠٠ فمش بيدخل، والقمر هو اللي بيبقى LIGHT0 —
# وساعتها السما بترسم نهار (٧٦٪ من بكسلاتها لمعانها فوق ١٢٠ الساعة ١٠ بالليل).
# الحل: الشمس تفضل LIGHT0 بطاقة صغيرة جدًا غير مرئية، والقمر يبقى إضاءة مشهد بس.
func _enforce_sky_lights() -> void:
	if sky3d == null:
		return
	# نسختنا من شيدر السما: نفس الأصل بمعامل ليل مصحّح (النجوم ما كانتش بتظهر بالليل).
	var want := load("res://scripts/living_world/shaders/lw_sky_compat.gdshader") as Shader
	if want == null:
		return
	if hdri_active:
		if sky3d.sun != null and sky3d.sun is DirectionalLight3D:
			(sky3d.sun as DirectionalLight3D).sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		if sky3d.moon != null and sky3d.moon is DirectionalLight3D:
			(sky3d.moon as DirectionalLight3D).sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		return
	if env != null and env.sky != null and env.sky.sky_material is ShaderMaterial:
		var em := env.sky.sky_material as ShaderMaterial
		if em.shader != want:
			em.shader = want
			print("LW_SKY_SHADER env=true")
		if sky3d.sky != null and sky3d.sky.sky_material is ShaderMaterial:
			var dm := sky3d.sky.sky_material as ShaderMaterial
			if dm != em:
				var copied := 0
				for u in want.get_shader_uniform_list():
					var nm2: String = u.get("name", "")
					if nm2 == "":
						continue
					var val = dm.get_shader_parameter(nm2)
					if val != null:
						em.set_shader_parameter(nm2, val)
						copied += 1
				if frames_synced < 2:
					frames_synced += 1
					print("LW_SKY_SYNC params=", copied, " star_tex=", (em.get_shader_parameter("star_field_texture") != null))
	if env != null:
		var is_day_now: bool = sky3d.is_day() if sky3d != null else true
		if sky3d.sky != null and not is_day_now and sky3d.sky_contribution > 0.09:
			sky3d.sky_contribution = 0.08
			print("LW_SKY_CONTRIB night=0.08")
		var want_exp := 1.0 if is_day_now else 0.11
		if absf(env.tonemap_exposure - want_exp) > 0.01:
			env.tonemap_exposure = want_exp
			print("LW_NIGHT_EXPOSURE=", want_exp)
		if env.ambient_light_source != Environment.AMBIENT_SOURCE_COLOR:
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			print("LW_AMB_SRC forced=COLOR")
		var want_amb := 0.55 if is_day_now else 0.06
		if OS.get_cmdline_user_args().has("--lwblackout"):
			want_amb = 0.0
			if sky3d.sky != null:
				sky3d.sky.moon_light_energy = 0.0
			if sky3d.sun != null:
				(sky3d.sun as DirectionalLight3D).light_energy = 0.0
		if absf(env.ambient_light_energy - want_amb) > 0.01:
			env.ambient_light_energy = want_amb
			print("LW_AMBIENT day=", is_day_now, " energy=", want_amb)
	if sky3d.sky != null and sky3d.sky.sky_material != null:
		var sml := sky3d.sky.sky_material as ShaderMaterial
		if sml.shader != want:
			sml.shader = want
			print("LW_SKY_SHADER dome=true")
	if sky3d.sun != null and sky3d.sun is DirectionalLight3D:
		var sl := sky3d.sun as DirectionalLight3D
		sl.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
		if sl.light_energy < 0.001:
			sl.light_energy = 0.001
	if sky3d.moon != null and sky3d.moon is DirectionalLight3D:
		var ml := sky3d.moon as DirectionalLight3D
		ml.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		if ml.light_energy > 0.12:
			ml.light_energy = 0.12
			print("LW_MOON_DIM energy=0.12")


func tick(_delta: float) -> void:
	if panorama_mode:
		_adopt_game_env()
		_tick_panorama(_delta)
		return
	if sky3d == null:
		return
	_adopt_game_env()
	_enforce_sky_lights()
	_finalize_sun()
	_update_star_dome()
	if not _reported:
		_reported = true
		_report("first")
	var now := Time.get_ticks_msec()
	if now - _last_report_ms >= 5000:
		_last_report_ms = now
		_report("tick")


func _adopt_game_env() -> void:
	# ٢٩-١٢ (main): بيئة واحدة بس. لو اللعبة بنت WorldEnvironment بعدنا، بنسيب بيئتها
	# هي اللي شغالة وبنقفل بتاعتنا — متقفلة، مش متمسوحة (زي hud.gd).
	if _own_env == null or not is_instance_valid(_own_env) or _own_env.environment == null:
		return
	var tree: SceneTree = W.get_tree()
	if tree == null:
		return
	for n in tree.root.find_children("*", "WorldEnvironment", true, false):
		var we2 := n as WorldEnvironment
		if we2 == null or we2 == _own_env or we2.environment == null:
			continue
		env = we2.environment
		_own_env.environment = null   # _unused — متقفل، مش متمسوح (WorldEnvironment مش Node3D، مفيش visible)
		print("LW_ENVOWNER adopted=", String(we2.get_path()), " own_env_hidden=true")
		if panorama_mode:
			_pan_apply_env()
		break


func _arg_num(key: String, dflt: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return float(a.substr(key.length() + 1))
	return dflt


func _hdri_for_hour(h: float) -> String:
	var args := OS.get_cmdline_user_args()
	if args.has("--lwhdri-night"):
		return HDRI_NIGHT
	if args.has("--lwhdri-sunset"):
		return HDRI_SUNSET
	if args.has("--lwhdri-day"):
		return HDRI_DAY
	if h >= 5.5 and h < 17.0:
		return HDRI_DAY
	if h >= 17.0 and h < 19.5:
		return HDRI_SUNSET
	return HDRI_NIGHT


# سما HDRI حقيقية: بتدي الإضاءة المحيطة والانعكاسات. مابتديش ظل — الظل على الشمس الوحيدة.
func _apply_hdri(hour: float) -> void:
	if not OS.get_cmdline_user_args().has("--lwhdri"):
		return
	var path := _hdri_for_hour(hour)
	var abs_path := ProjectSettings.globalize_path(path)
	var img := Image.new()
	var err := img.load(abs_path)
	if err != OK or img.is_empty():
		print("LW_HDRI FAIL path=", path, " err=", err)
		return
	if img.get_format() != Image.FORMAT_RGBF and img.get_format() != Image.FORMAT_RGBAF:
		img.convert(Image.FORMAT_RGBF)
	var tex := ImageTexture.create_from_image(img)
	if tex == null:
		img.convert(Image.FORMAT_RGBAH)
		tex = ImageTexture.create_from_image(img)
	var sky := Sky.new()
	var pm := PanoramaSkyMaterial.new()
	pm.panorama = tex
	pm.filter = true
	sky.sky_material = pm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 1.0
	# gl_compatibility مابيقراش الأمبيَنت من السما (بيرجع صفر) — كل سطح في ظل يبقى أسود.
	# فالأمبيَنت لون سما ثابت، والـHDRI فاضلة للخلفية والانعكاسات.
	if OS.get_cmdline_user_args().has("--lwambsky"):
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 1.0
		env.ambient_light_energy = _arg_num("--lwamb", 1.4)
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.62, 0.68, 0.78)
		env.ambient_light_sky_contribution = 0.5
		env.ambient_light_energy = _arg_num("--lwamb", 0.70)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 2.5
	env.tonemap_exposure = _arg_num("--lwexp", 1.25)
	# ٢٩-١٢ (main): --lum=<white>,<exposure>,<ambient> — تجربة ٣ قيم في رنّة واحدة.
	# ملاحظة: الافتراضي بيتحط قبل البلوك ده، وإلا كان بيكتب فوق القيمة المطلوبة فورًا.
	for la in OS.get_cmdline_user_args():
		if la.begins_with("--lum="):
			var parts := la.substr(6).split(",")
			if parts.size() >= 1 and parts[0].strip_edges() != "":
				env.tonemap_white = float(parts[0])
			if parts.size() >= 2 and parts[1].strip_edges() != "":
				env.tonemap_exposure = float(parts[1])
			if parts.size() >= 3 and parts[2].strip_edges() != "":
				env.ambient_light_energy = float(parts[2])
			print("LW_LUM_OVERRIDE white=", env.tonemap_white, " exposure=", env.tonemap_exposure,
				" ambient=", env.ambient_light_energy, " raw=", la.substr(6))
	env.ssao_enabled = false
	print("LW_AMBCFG src=", env.ambient_light_source, " sky_contrib=", env.ambient_light_sky_contribution,
		" energy=", env.ambient_light_energy, " refl=", env.reflected_light_source,
		" tonemap=", env.tonemap_mode, " exp=", env.tonemap_exposure, " ssao=", env.ssao_enabled)
	if OS.get_cmdline_user_args().has("--lwambcolor"):
		# في gl_compatibility الأمبيَنت من السما مش بيشتغل، فأي سطح في ظل بيطلع أسود.
		# بنجرّب أمبيَنت لون ثابت بلون سما.
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.62, 0.68, 0.78)
		env.ambient_light_energy = _arg_num("--lwamb", 0.55)
		env.ambient_light_sky_contribution = 0.0
		print("LW_AMBTEST source=COLOR color=", env.ambient_light_color, " energy=", env.ambient_light_energy)
	print("LW_LUM_FINAL white=", env.tonemap_white, " exposure=", env.tonemap_exposure,
		" ambient=", env.ambient_light_energy, " src=", env.ambient_light_source,
		" sky_contrib=", env.ambient_light_sky_contribution)
	hdri_active = true
	hdri_file = path.get_file()
	# السما بقت HDRI — لازم نشيل سحاب/قبة Sky3D الهندسية وإلا بتترسم كشرايح جوّه الكادر.
	if sky3d != null:
		sky3d.clouds_enabled = false
		sky3d.stars_enabled = false
		if sky3d.sky != null and sky3d.sky is Node3D:
			(sky3d.sky as Node3D).visible = false
		if sky3d.has_method("set") :
			sky3d.set("sky_enabled", false)
		if star_dome != null:
			star_dome.visible = false
		print("LW_HDRI sky3d_dome_hidden=true clouds=false stars=false")
	print("LW_HDRI file=", hdri_file, " w=", img.get_width(), " h=", img.get_height(),
		" fmt=", img.get_format(), " exp=", env.tonemap_exposure, " amb=", env.ambient_light_energy)


# شمس واحدة بس: Sky3D بيعمل شمس، وenv.gd بيعمل شمس تانية — الاتنين كانوا شغالين،
# فالظل كان بيتكتب على واحدة والإضاءة جاية من التانية، والأرض كانت محروقة من الضوء المضاعف.
func _finalize_sun() -> void:
	var tree: SceneTree = W.get_tree()
	if tree == null:
		return
	if not _sun_finalized:
		_sun_finalized = true
		_sun_list = tree.root.find_children("*", "DirectionalLight3D", true, false)
		_sun_keep = null
		# ٢٩-١٢: شمس اللعبة هي scripts/env.gd ("Sun" في مجموعة "sun"، دوران ثابت -38/42
		# اللي مهند طلبه). شمس Sky3D بتتحرك مع الوقت وإعدادات ظلها مختلفة — فبنفضّلها.
		for n0 in _sun_list:
			if (n0 as Node).is_in_group("sun"):
				_sun_keep = n0 as DirectionalLight3D
				break
		if _sun_keep == null and sky3d != null and sky3d.sun is DirectionalLight3D:
			_sun_keep = sky3d.sun as DirectionalLight3D
		if _sun_keep == null and _sun_list.size() > 0:
			_sun_keep = _sun_list[0] as DirectionalLight3D
		if sky3d != null and _sun_keep != null and sky3d.sun == _sun_keep:
			pass
		elif sky3d != null:
			sky3d.sun_enabled = false
		var off := 0
		for n in _sun_list:
			var dl := n as DirectionalLight3D
			if dl == null or dl == _sun_keep:
				continue
			dl.light_energy = 0.0
			dl.shadow_enabled = false
			dl.visible = false
			off += 1
		print("LW_SUNLIST total=", _sun_list.size(), " kept=", (_sun_keep.name if _sun_keep != null else "NONE"), " off=", off)
	if _sun_keep == null:
		return
	var day := true
	if sky3d != null:
		day = sky3d.is_day()
	# ٢٩-١٢ (main): الشمس لها مالك واحد — Sky3D. الطبقة مش بتكتب energy خالص.
	# الخناقة على الرقم هي اللي كانت بتخلي الشمس صفر؛ بنسيبها لصاحبها ونصلّح إعداداته.
	pass
	if OS.get_cmdline_user_args().has("--lwshadow"):
		# للقياس بس: زاوية شمس env.gd بالظبط (-38, 42, 0) بدل ما Sky3D تحرّكها لـ٢°.
		# في اللعب العادي دورة النهار والليل بتفضل حية — مفيش تثبيت من غير الفلاج.
		_sun_keep.rotation_degrees = Vector3(-38.0, 42.0, 0.0)
		_sun_keep.light_energy = _arg_num("--lwsun", 1.35)
		_sun_keep.shadow_enabled = true
		print("SUNSET pinned energy=", snappedf(_sun_keep.light_energy, 0.01), " rot=", _sun_keep.rotation_degrees.snapped(Vector3(0.1, 0.1, 0.1)), " shadow=", _sun_keep.shadow_enabled, " visible=", _sun_keep.visible, " day=", day)
	# ٢٩-١٢: إعدادات الظل ملك scripts/env.gd (2 splits, 90 m, split 0.35, bias 0.04).
	# طبقة الحياة كانت بتستبدلها بـ4 splits/140 m/bias 0.08 — وده كان بيقتل الظل. مش بنلمسها.
	_sun_keep.shadow_enabled = not OS.get_cmdline_user_args().has("--noshadow")
	# ١-١٢: الخط الأسود المسنن على حروف الأسطح = shadow acne. bias أعلى + normal_bias أعلى.
	# شمس اللعبة (env.gd) مش موجودة في مسار --miniworld، فبنطبق إعدادات ظلها هنا حرفيًا:
	# 2 splits · 90 m · split1 0.35 · blend · bias 0.04 · normal_bias 1.0
	_sun_keep.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun_keep.directional_shadow_max_distance = 90.0
	_sun_keep.directional_shadow_split_1 = 0.35
	_sun_keep.directional_shadow_blend_splits = true
	_sun_keep.shadow_bias = 0.04
	_sun_keep.shadow_normal_bias = 1.0
	if OS.get_cmdline_user_args().has("--lwshadowtune"):
		_sun_keep.shadow_bias = _arg_num("--lwbias", _sun_keep.shadow_bias)
		_sun_keep.shadow_normal_bias = _arg_num("--lwnbias", _sun_keep.shadow_normal_bias)
		_sun_keep.directional_shadow_mode = int(_arg_num("--lwshadowmode", float(_sun_keep.directional_shadow_mode)))
		_sun_keep.directional_shadow_max_distance = _arg_num("--lwshdist", _sun_keep.directional_shadow_max_distance)
		print("LW_SHADOWTUNE mode=", _sun_keep.directional_shadow_mode, " max_distance=", snappedf(_sun_keep.directional_shadow_max_distance, 1.0), " bias=", snappedf(_sun_keep.shadow_bias, 0.001), " nbias=", snappedf(_sun_keep.shadow_normal_bias, 0.01))
	else:
		print("LW_SHADOWTUNE untouched mode=", _sun_keep.directional_shadow_mode, " max_distance=", snappedf(_sun_keep.directional_shadow_max_distance, 1.0), " bias=", snappedf(_sun_keep.shadow_bias, 0.001), " nbias=", snappedf(_sun_keep.shadow_normal_bias, 0.01))
	_sun_keep.shadow_blur = 2.0
	_sun_keep.shadow_opacity = 1.0
	_sun_keep.directional_shadow_fade_start = 0.85


func sun_report() -> String:
	if _sun_keep == null:
		return "SUN count=0"
	var on := 0
	for n in _sun_list:
		var dl := n as DirectionalLight3D
		if dl != null and dl.light_energy > 0.001 and dl.visible:
			on += 1
	return "SUN count=%d name=%s shadow_enabled=%s max_distance=%.1f mode=%d energy=%.2f" % [
		on, _sun_keep.name, str(_sun_keep.shadow_enabled), _sun_keep.directional_shadow_max_distance,
		_sun_keep.directional_shadow_mode, _sun_keep.light_energy]


func _report(tag: String) -> void:
	var hour := -1.0
	if sky3d != null and sky3d.tod != null:
		hour = sky3d.tod.current_time
	var sun_e := -1.0
	var moon_e := -1.0
	if sky3d != null and sky3d.sun != null:
		sun_e = (sky3d.sun as DirectionalLight3D).light_energy
	if sky3d != null and sky3d.moon != null:
		moon_e = (sky3d.moon as DirectionalLight3D).light_energy
	var amb := -1.0
	if env != null:
		amb = env.ambient_light_energy
	print("LW_TIME tag=", tag, " hour=", snappedf(hour, 0.01), " sun_e=", snappedf(sun_e, 0.01),
		" moon_e=", snappedf(moon_e, 0.01), " ambient=", snappedf(amb, 0.01),
		" is_day=", (sky3d != null and sky3d.is_day()))


# للسجلات والاختبار: تثبيت الوقت فورًا (الساعة بالكسور، 17.5 = 5:30 م).
func set_hour(h: float) -> void:
	if panorama_mode:
		_hour = clampf(h, 0.0, 23.99)
		_apply_panorama_sky(_hdri_for_hour(_hour))
		_tick_panorama(0.0)
		return
	if sky3d != null and sky3d.tod != null:
		sky3d.tod.current_time = clampf(h, 0.0, 23.99)
		_report("set_hour")


# الشمس والقمر في Sky3D بيتولدوا في _ready بتاعه — يعني بعد add_child.
# من غير ظل الشمس على الأرض الشارع بيبان مسطّح، فبنفعّل الظل صراحةً على الاتنين.
func _configure_shadows() -> void:
	for pair in [["sun", sky3d.sun], ["moon", sky3d.moon]]:
		var nm: String = pair[0]
		var l = pair[1]
		if l == null or not (l is DirectionalLight3D):
			continue
		var dl := l as DirectionalLight3D
		dl.shadow_enabled = true
		dl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		dl.directional_shadow_max_distance = 180.0
		dl.directional_shadow_split_1 = 0.10
		dl.directional_shadow_split_2 = 0.25
		dl.directional_shadow_split_3 = 0.55
		dl.shadow_bias = 0.03
		dl.shadow_normal_bias = 1.0
		dl.shadow_blur = 1.0
		print("LW_SHADOW light=", nm, " on=", dl.shadow_enabled, " max_dist=", dl.directional_shadow_max_distance)


# خريطة نجوم مولّدة: نجوم بحجم ١–٢ بكسل وسطوع متغيّر + شريط درب التبانة الخافت.
func _make_star_texture(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color(0.0, 0.0, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for i in 2400:
		var x := rng.randi_range(0, w - 1)
		var y := rng.randi_range(0, h - 1)
		var b := rng.randf_range(0.35, 1.0)
		img.set_pixel(x, y, Color(b, b, minf(1.0, b * 1.06)))
		if rng.randf() < 0.12:
			for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				img.set_pixel(clampi(x + d.x, 0, w - 1), clampi(y + d.y, 0, h - 1), Color(b * 0.55, b * 0.55, b * 0.6))
	for i in 9000:
		var bx := rng.randi_range(0, w - 1)
		var band := int(h * 0.5 + sin(float(bx) / float(w) * TAU) * float(h) * 0.13 + rng.randfn(0.0, float(h) * 0.05))
		var v := rng.randf_range(0.04, 0.13)
		img.set_pixel(bx, clampi(band, 0, h - 1), Color(v, v, v * 1.1))
	return ImageTexture.create_from_image(img)


# قبة نجوم خاصة بينا — Sky3D بيضيف النجوم قبل معامل نفاذية الجو فبتختفي.
var star_dome: MultiMeshInstance3D = null
var star_mat: StandardMaterial3D = null


func _make_star_dome() -> void:
	if star_dome != null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 777001
	var quad := QuadMesh.new()
	quad.size = Vector2(11.0, 11.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = true
	mat.disable_receive_shadows = true
	mat.disable_fog = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _make_star_sprite(32)
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	var count := 2500
	mm.instance_count = count
	var r := 1500.0
	for i in count:
		var y := rng.randf_range(0.03, 1.0)
		var ang := rng.randf() * TAU
		var rad := sqrt(maxf(0.0, 1.0 - y * y))
		var dir := Vector3(cos(ang) * rad, y, sin(ang) * rad).normalized()
		var b := rng.randf_range(0.45, 1.0)
		mm.set_instance_transform(i, Transform3D(Basis(), dir * r))
		mm.set_instance_color(i, Color(b, b, minf(1.0, b * 1.08)))
	star_dome = MultiMeshInstance3D.new()
	star_dome.name = "LW_StarField"
	(star_dome as MultiMeshInstance3D).multimesh = mm
	star_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star_dome.extra_cull_margin = 16384.0
	star_dome.visible = false
	if W != null:
		W.add_child(star_dome)
	print("LW_STAR_FIELD built count=", count, " radius=", r)


func _update_star_dome() -> void:
	if hdri_active and star_dome != null and star_dome.visible:
		star_dome.visible = false
	if star_dome == null:
		return
	var is_day_now: bool = sky3d.is_day() if sky3d != null else true
	var sun_alt := 0.0
	if sky3d != null and sky3d.sky != null:
		sun_alt = sky3d.sky.sun_altitude
	var want_vis := (not is_day_now) and sun_alt < deg_to_rad(-4.0)
	if star_dome.visible != want_vis:
		star_dome.visible = want_vis
		print("LW_STAR_FIELD visible=", want_vis)
	var cam: Camera3D = null
	if W != null and W.is_inside_tree():
		cam = W.get_viewport().get_camera_3d()
	if cam != null:
		star_dome.global_position = cam.global_position


func _make_star_sprite(size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := float(size - 1) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(float(x) - c, float(y) - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


# ═══════════════════════════════════════════════════════════════════════════
# مسار البانوراما — الافتراضي. صفر اعتماد على addons/sky_3d.
# ٢٩-١٢ (main): sky_3d ملفاته الأربعة مش مستوردة في .godot/imported،
# و--headless --import بيموت عند ١١٢ ثانية. القرار: PanoramaSkyMaterial +
# الـ٣ HDRIs اللي في assets/sky، والنهار/الغروب/الليل بيتغيّروا بضبط mat.panorama.
# الـHDR بيتقرا بـImage.load من الملف مباشرة — مش محتاج .godot/imported خالص.
# ═══════════════════════════════════════════════════════════════════════════
var panorama_mode := false
var _hdri_now := ""
var _pan_mat: PanoramaSkyMaterial = null
var _pan_sky: Sky = null
var _pan_tex_cache := {}
var _hour := 17.25
var _pan_last_report := 0


func _load_hdri_tex(path: String) -> Texture2D:
	if _pan_tex_cache.has(path):
		return _pan_tex_cache[path]
	var abs_path := ProjectSettings.globalize_path(path)
	var img := Image.new()
	var err := img.load(abs_path)
	if err != OK or img.is_empty():
		print("LW_PAN FAIL load path=", path, " err=", err)
		return null
	if img.get_format() != Image.FORMAT_RGBF and img.get_format() != Image.FORMAT_RGBAF:
		img.convert(Image.FORMAT_RGBF)
	var tex := ImageTexture.create_from_image(img)
	if tex == null:
		img.convert(Image.FORMAT_RGBAH)
		tex = ImageTexture.create_from_image(img)
	_pan_tex_cache[path] = tex
	print("LW_PAN tex=", path.get_file(), " w=", img.get_width(), " h=", img.get_height(),
		"fmt=", img.get_format(), " source=Image.load")
	return tex


# بيحط إعدادات البانوراما على env الحالي (بيتنادى من build ومن _adopt_game_env).
func _pan_apply_env() -> void:
	if env == null or _pan_sky == null:
		return
	env.sky = _pan_sky
	env.background_mode = Environment.BG_SKY
	env.background_energy_multiplier = 1.0
	# gl_compatibility مابيقراش الأمبيَنت من السما (بيرجع صفر) — أمبيَنت لون ثابت مقفول من main.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.68, 0.78)
	env.ambient_light_sky_contribution = 0.5
	env.ambient_light_energy = _arg_num("--lwamb", 0.70)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 2.5
	env.tonemap_exposure = _arg_num("--lwexp", 1.25)
	# ٢٩-١٢ (main): --lum=<white>,<exposure>,<ambient> — ٣ قيم في رنّة واحدة للمعايرة.
	for la in OS.get_cmdline_user_args():
		if la.begins_with("--lum="):
			var parts := la.substr(6).split(",")
			if parts.size() >= 1 and parts[0].strip_edges() != "":
				env.tonemap_white = float(parts[0])
			if parts.size() >= 2 and parts[1].strip_edges() != "":
				env.tonemap_exposure = float(parts[1])
			if parts.size() >= 3 and parts[2].strip_edges() != "":
				env.ambient_light_energy = float(parts[2])
			print("LW_LUM_OVERRIDE white=", env.tonemap_white, " exposure=", env.tonemap_exposure,
				" ambient=", env.ambient_light_energy, " raw=", la.substr(6))
	env.ssao_enabled = false
	print("LW_LUM_FINAL white=", env.tonemap_white, " exposure=", env.tonemap_exposure,
		" ambient=", env.ambient_light_energy, " src=", env.ambient_light_source,
		" sky_contrib=", env.ambient_light_sky_contribution)


func _build_panorama() -> void:
	if env == null:
		print("LW_DAYNIGHT FAIL panorama_no_env")
		return
	# سما اللعبة القديمة بتتأرشف (مفيش حذف) والبانوراما بتاخد مكانها.
	if env.sky != null and env.sky.sky_material != null:
		old_sky_mat = env.sky.sky_material
		old_sky_path = (old_sky_mat.resource_path if old_sky_mat is Resource else "")
	_hour = _arg_num("--lwhour", -1.0)
	if _hour < 0.0:
		var _a := OS.get_cmdline_user_args()
		_hour = 22.0 if _a.has("--lwnight") else (12.0 if _a.has("--lwday") else start_hour)
	_pan_mat = PanoramaSkyMaterial.new()
	_pan_mat.filter = true
	_pan_sky = Sky.new()
	_pan_sky.sky_material = _pan_mat
	_pan_sky.radiance_size = Sky.RADIANCE_SIZE_256
	_pan_apply_env()
	_apply_panorama_sky(_hdri_for_hour(_hour))
	_finalize_sun()
	if _sun_keep != null:
		# البانوراما فيها شمسها مطبوخة في الصورة — الضوء الاتجاهي يضوي المشهد بس
		# وميرسمش شمس تانية في السما (كان بيطلع شمسين).
		_sun_keep.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		_sun_keep.shadow_enabled = not OS.get_cmdline_user_args().has("--noshadow")
	print("LW_DAYNIGHT build panorama=true sky3d=OFF hdri=", hdri_file,
		" hour=", snappedf(_hour, 0.01),
		" amb_src=", env.ambient_light_source,
		" amb_color=", env.ambient_light_color,
		" amb_e=", snappedf(env.ambient_light_energy, 0.01),
		" exp=", snappedf(env.tonemap_exposure, 0.01),
		" sun=", (_sun_keep.name if _sun_keep != null else "NONE"),
		" sun_e=", snappedf(_sun_keep.light_energy if _sun_keep != null else -1.0, 0.01),
		" old_sky_archived=", old_sky_mat != null, " minutes_per_day=", minutes_per_day)
	if _sun_keep != null:
		print("LW_SUNKEEP name=", _sun_keep.name, " rot=", _sun_keep.rotation_degrees.snapped(Vector3(0.1, 0.1, 0.1)),
			" shadow=", _sun_keep.shadow_enabled, " max_dist=", snappedf(_sun_keep.directional_shadow_max_distance, 1.0),
			" sky_mode=LIGHT_ONLY")


func _apply_panorama_sky(path: String) -> void:
	if path == _hdri_now:
		return
	var tex := _load_hdri_tex(path)
	if tex == null:
		return
	_pan_mat.panorama = tex
	_hdri_now = path
	hdri_active = true
	hdri_file = path.get_file()
	print("LW_PAN swap=", hdri_file, " hour=", snappedf(_hour, 0.01))


func _tick_panorama(delta: float) -> void:
	if _pan_mat == null or env == null:
		return
	_hour = fmod(_hour + delta * (24.0 / maxf(1.0, minutes_per_day * 60.0)), 24.0)
	_apply_panorama_sky(_hdri_for_hour(_hour))
	# شمس اللعبة (scripts/env.gd) بتتعمل بعد طبقة الحياة في مسار الماتش — فبنعيد
	# البحث لحد ما تظهر، وإلا الطاقة تفضل مش متظبطة (كانت بتطلع -1 / 1.45 ثابتة).
	if _sun_keep == null or not is_instance_valid(_sun_keep):
		_sun_finalized = false
		_finalize_sun()
		if _sun_keep != null:
			_sun_keep.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
			print("LW_SUNKEEP late_adopt name=", _sun_keep.name,
				" rot=", _sun_keep.rotation_degrees.snapped(Vector3(0.1, 0.1, 0.1)),
				" energy_before=", snappedf(_sun_keep.light_energy, 0.01))
	# الشمس: الدوران ملك scripts/env.gd (-38/42 اللي مهند طلبه) — الطاقة بس هي اللي
	# بتتحرك مع الوقت. مفيش تحريك دوران هنا.
	var want := _arg_num("--lwsun", 1.45)
	if _sun_keep != null:
		var e := 0.0
		if _hour >= 6.5 and _hour <= 18.5:
			e = want
		elif _hour > 5.5 and _hour < 6.5:
			e = want * smoothstep(5.5, 6.5, _hour)
		elif _hour > 18.5 and _hour < 19.5:
			e = want * (1.0 - smoothstep(18.5, 19.5, _hour))
		if absf(_sun_keep.light_energy - e) > 0.01:
			_sun_keep.light_energy = e
	var amb_day := _arg_num("--lwamb", 0.70)
	var amb := amb_day
	if _hour < 5.5 or _hour > 19.5:
		amb = amb_day * 0.38
	elif _hour < 6.5:
		amb = lerpf(amb_day * 0.38, amb_day, smoothstep(5.5, 6.5, _hour))
	elif _hour > 18.5:
		amb = lerpf(amb_day, amb_day * 0.38, smoothstep(18.5, 19.5, _hour))
	# ٢٩-١٢ (main): الطقس بيضاعف الأمبيَنت — ومش بنكتب فوق رقمه (كان بيحط ٠٫٣٨ وبعدها بنرجّعه).
	if W != null and W.get("wx") != null and (W.wx as Object).has_method("ambient_mul_now"):
		amb *= float(W.wx.ambient_mul_now())
	if absf(env.ambient_light_energy - amb) > 0.005:
		env.ambient_light_energy = amb
	var now := Time.get_ticks_msec()
	if now - _pan_last_report >= 5000:
		_pan_last_report = now
		print("LW_TIME tag=tick hour=", snappedf(_hour, 0.01), " hdri=", hdri_file,
			" sun_e=", snappedf(_sun_keep.light_energy if _sun_keep != null else -1.0, 0.01),
			" ambient=", snappedf(env.ambient_light_energy, 0.01),
			" exp=", snappedf(env.tonemap_exposure, 0.01), " is_day=", is_day(),
			" sun_name=", (String(_sun_keep.name) if _sun_keep != null else "NONE"))


func is_day() -> bool:
	if not panorama_mode:
		return sky3d != null and sky3d.is_day()
	return _hour >= 6.0 and _hour < 18.0


func get_hour() -> float:
	if not panorama_mode:
		return (sky3d.tod.current_time if sky3d != null and sky3d.tod != null else -1.0)
	return _hour
