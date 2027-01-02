extends Node3D
# 28-12 (مهند): شاشة اختيار الشخصية. عالم اللعبة نفسه (صحرا) + الفرعون في النص
# + شبكة شخصيات على الجنبين بصور حقيقية من نفس الموديلات، والمقفول بقفل واسمه.

const GOLD := Color("bc8a13")
const PANEL := Color(0.086, 0.094, 0.114, 0.88)
const GREY := Color(0.70, 0.72, 0.76)

# 28-12 (main): الترتيب مهم — فيه سقف على عدد الكروت، واللي بيتاخد الأول هو اللي بيظهر.
# الشخصيات المصرية (new/) بتيجي الأول، وبعدها العسكري والروستر والكواترنيوس.
# 29-12 (main): القابل للاختيار = مجلد الروستر بس. الباقي مكتبة.
# ٢٩-١٢ (main ٧:١٢): المصدر بقى models/characters/awlamy (نفس الهندسة + نرمال ماب + webp)
# وroster بديل لو ملف ناقص. مفيش مجلد اتشال.
const CHAR_PRIMARY := "res://models/characters/awlamy/"
const CHAR_FALLBACK := "res://models/char/roster/"
const SCAN_DIRS := [
	"res://models/characters/awlamy/",
	"res://models/char/roster/",
]
const LIBRARY_DIRS := [
	"res://models/char/new/",
	"res://models/char/military/",
	"res://models/char/rocketbox/",
	"res://models/char/quaternius/",
]
const SKIP := ["military_static", "military_walk", "soldier_anim", "soldier_mixamo_rigged", "army_soldier",
	"pharaoh_fixed", "firing_rifle", "rifle_idle", "rifle_run", "rifle_walk", "rb-pharaoh-rifle"]

var roster: Array = []      # {name, path, kind, locked, tex}
var _lod_skipped: Array = []
var sel := 0
var hero: Node3D = null
var hero_ap: AnimationPlayer = null
const SKIN_SHADER := preload("res://shaders/skin_bronze.gdshader")
const THUMB_YAW := 30.0
const SKIN_BASE := "res://models/anim/retargeted.res"
const SKIN_NORM := "res://models/anim/rifle_idle.res"

var cam: Camera3D = null
var ui: Control = null
var ui_scale := 1.0
var ui_w := 390.0
var hero_path := ""
var blob: Sprite3D
var sand_mi: MeshInstance3D
var hero_skel: Skeleton3D
var hero_head_bone := -1
var hero_base_yaw := 0.0
var hero_spin_start := 0.0
var _t := 0.0
var _last_face_sym := 0
var disc_mi: MeshInstance3D
var thumbs_done := 0
var _thumbs_abort := false   # ٢-١-٢٠٢٧: بنوقف حلقة الصور لو الشاشة اتقفلت/اتحررت
var cards: Array = []
var name_lbl: Label = null
var line_lbl: Label = null
var kind_lbl: Label = null
var desc_lbl: Label = null
var count_lbl: Label = null
var _ls: Dictionary = {}
var _ok_rect := Rect2(0, 0, 0, 0)
var _back_rect := Rect2(0, 0, 0, 0)


# 28-12 (مهند): الشاشة كانت مقطوعة عن المنيو وعن الماتش. بقت شاشة حقيقية في النص.
signal confirmed(path: String)
signal closed
var as_overlay := false


# ٢٩-١٢ (main ٠٧:١٥): نفس حل اللوبي — الفيوبورت كان (844,474) في نافذة ٩٦٠×٥٤٠.
# من الكود وقت التشغيل، و`project.godot` مش بنلمسه. الموبايل بيفضل على أساسه.
func _fix_viewport_scale() -> void:
	var w := get_window()
	if w == null:
		return
	if OS.has_feature("android") or OS.has_feature("ios"):
		print("CHVIEWPORT kept mobile base=", get_viewport().get_visible_rect().size, " win=", w.size)
		return
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	print("CHVIEWPORT native win=", w.size)


func _ready() -> void:
	_fix_viewport_scale()
	_build_world()
	_scan_roster()
	_build_ui()
	await get_tree().process_frame
	_select(0)
	_build_thumbs()
	# 28-12 (مهند): الاختيار لازم يوصل للريج في الماتش — بنكتبه في Settings،
	# و main.gd بيقراه في rig.rb_avatar وقت بناء اللاعب.
	if OS.get_cmdline_user_args().has("--shot"):
		_shot()
	if OS.get_cmdline_user_args().has("--autoconfirm"):
		await get_tree().create_timer(1.0).timeout
		_confirm_choice()


# ٢٩-١٢: لقطة كادر من الشاشة نفسها — مفيش أي أداة تصوير خارجية.
func _shot() -> void:
	for _f in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png("/workspace/shots/char_select.png")
		print("CHSHOT saved w=", img.get_width(), " h=", img.get_height(), " vp=", get_viewport().get_visible_rect().size)
	get_tree().quit()


const CONFIRM_RECT := Rect2(202, 800, 152, 42)
const BACK_RECT := Rect2(36, 800, 150, 42)


# 29-12 (main): الشخصية بتلف على المحور Y بس — حيّة من غير كليب Idle
# اللي كان بيلف الجسم عشوائي ويبوّظ اتجاه الوش.
func _process(delta: float) -> void:
	# ٣١-١٢ (main): مسار قياس للهارنس — بيلمس كارت حقيقي بإحداثياته الحقيقية
	# وبعدها زرار التأكيد، ويطبع النتيجة. مفيش أي تغيير في منطق الشاشة.
	if OS.get_cmdline_user_args().has("--charprobe"):
		_charprobe_tick(delta)
	if is_instance_valid(hero):
		# 29-12 (main): ميل ±٨° حوالين زاوية الوش — حيّة، ودايمًا قدّام اللاعب.
		_t += delta
		hero.rotation_degrees.y = hero_base_yaw + sin(_t * 0.9) * 8.0


var _cp_t := 0.0
var _cp_tapped := false
var _cp_confirmed := false
var _cp_reported := false


func _charprobe_tick(delta: float) -> void:
	_cp_t += delta
	if not _cp_tapped and _cp_t > 2.0 and cards.size() > 0:
		_cp_tapped = true
		var idx: int = clampi(sel, 0, maxi(roster.size() - 1, 0))
		var ctr := Vector2.ZERO
		if idx < cards.size() and is_instance_valid(cards[idx]):
			ctr = (cards[idx] as Control).get_global_rect().get_center()
		print("CHARPROBE tap idx=", idx, " at=", ctr, " cards=", cards.size(),
			" thumbs=", thumbs_done, " roster=", roster.size())
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = ctr
		ev.pressed = true
		Input.parse_input_event(ev)
		var ev2 := InputEventScreenTouch.new()
		ev2.index = 0
		ev2.position = ctr
		ev2.pressed = false
		Input.parse_input_event(ev2)
	elif _cp_tapped and not _cp_confirmed and _cp_t > 6.0:
		_cp_confirmed = true
		var okc: Vector2 = _ok_rect.get_center()
		print("CHARPROBE confirm at=", okc, " rect=", _ok_rect)
		var c1 := InputEventScreenTouch.new()
		c1.index = 0
		c1.position = okc
		c1.pressed = true
		Input.parse_input_event(c1)
		var c2 := InputEventScreenTouch.new()
		c2.index = 0
		c2.position = okc
		c2.pressed = false
		Input.parse_input_event(c2)
	elif _cp_confirmed and not _cp_reported and _cp_t > 10.0:
		_cp_reported = true
		var scene_now := ""
		if get_tree() != null and get_tree().current_scene != null:
			scene_now = get_tree().current_scene.name
		print("CHARPROBE_RESULT thumbs=", thumbs_done, " roster=", roster.size(),
			" sel=", sel, " scene=", scene_now, " t=", snappedf(_cp_t, 0.1))
	elif _cp_confirmed and _cp_t > 45.0:
		var scene_now := ""
		if get_tree() != null and get_tree().current_scene != null:
			scene_now = get_tree().current_scene.name
		print("CHARPROBE_MATCH scene=", scene_now, " t=", snappedf(_cp_t, 0.1),
			" fps=", Engine.get_frames_per_second())
		get_tree().quit(0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var pt: Vector2 = (event as InputEventMouseButton).position
		if _ok_rect.has_point(pt):
			_confirm_choice()
		elif _back_rect.has_point(pt):
			_go_back()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		var pt2: Vector2 = (event as InputEventScreenTouch).position
		if _ok_rect.has_point(pt2):
			_confirm_choice()
		elif _back_rect.has_point(pt2):
			_go_back()


func _confirm_choice() -> void:
	if roster.is_empty():
		return
	var it: Dictionary = roster[sel]
	var p2 := String(it["path"])
	if p2 == "":
		print("CHARSELECT_CONFIRM locked name=", it["name"])
		return
	var id := p2.get_file().get_basename()
	Settings.character_id = id
	Settings.character_path = p2
	Settings.save_cfg()
	Engine.set_meta("awlamy_start_match", true)
	print("META_SET after=", Engine.get_meta("awlamy_start_match", false))
	print("CHARSELECT_CONFIRM id=", id, " path=", p2, " saved=", Settings.character_id, " start_match=true")
	if as_overlay:
		# ٢-١-٢٠٢٧ (main): الترتيب بقى نوقف الشغل ونفصل النود الأول، وبعدها نطلق الإشارة.
		# قبل كده كنا بنطلق الإشارة (وفيها start_match → reload_current_scene) وإحنا لسه جوه
		# النود، وبعدها queue_free على شجرة بتتحرر = get_tree() بترجع null وانهيار في VkThread.
		print("CHAR_APPLY begin id=", id, " ms=", Time.get_ticks_msec())
		set_process(false)
		_thumbs_abort = true
		queue_free()
		confirmed.emit(p2)
		print("CHAR_APPLY emit_done id=", id, " ms=", Time.get_ticks_msec())
	else:
		_go_back()


func _go_back() -> void:
	if as_overlay:
		closed.emit()
		queue_free()
		return
	# ٢-١-٢٠٢٧ (main): نفس قاعدة مسار «تأكيد» — وقف الشجرة القديمة قبل تبديل المشهد.
	Net.count_tree_scripts()
	Net.freeze_tree(get_tree().root)
	# ٢-١-٢٠٢٧ (main): فريم كامل بعد التجميد وقبل تبديل المشهد — نفس قاعدة مسار «تأكيد».
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://main.tscn")


func _build_world() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	# 29-12 (main): شاشة اختيار شخصية ليها خلفيتها هي — استوديو غامق مسطّح بدل عالم
	# اللعبة. مفيش سما ولا أفق ولا رملة بتتكسّر ورا الكروت.
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.055, 0.062, 0.075)
	print("BG type=backdrop color=", e.background_color)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.66, 0.72)
	e.ambient_light_energy = 0.55
	e.fog_enabled = false
	e.fog_light_color = Color("d8c39c")
	e.fog_density = 0.0016
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56, -32, 0)
	sun.light_color = Color("ffffff")
	sun.light_energy = 1.7
	sun.directional_shadow_max_distance = 40.0
	sun.shadow_enabled = true
	# 29-12 (main): الظل كان أسود حاد زي القص بالكتر — تنعيم + حياد.
	sun.shadow_blur = 4.5
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	sun.set("shadow_opacity", 0.42)
	add_child(sun)
	# رمل
	var sand := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
	sand.mesh = pm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("a98a5c")
	smat.roughness = 0.95
	var nt := NoiseTexture2D.new()
	var fnl := FastNoiseLite.new()
	fnl.frequency = 0.045
	fnl.fractal_octaves = 3
	nt.noise = fnl
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	smat.albedo_texture = nt
	smat.uv1_scale = Vector3(120, 120, 1)
	# 29-12 (main): الأرض كانت بتتكرر بشكل باين — تكسير التكرار بزيادة مقياس النويز.
	sand.material_override = smat
	add_child(sand)
	# 29-12 (main): الرملة اتشالت من الكادر (استوديو). الميش لسه موجود لو رجعنا ليها.
	sand.visible = false
	sand_mi = sand
	# صخور — صحرا، مش شجر
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228
	for i in 0:
		var r := MeshInstance3D.new()
		# 29-12: المكعبات كانت بتبان صناديق فاضية في الكادر. بقت حجر مبسّط (كرة قليلة الأوجه) بنفس الأماكن.
		var bm := SphereMesh.new()
		bm.radial_segments = 7
		bm.rings = 3
		var s := rng.randf_range(0.35, 1.0)
		bm.radius = s * 0.7
		bm.height = s * 1.05
		r.mesh = bm
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(11.0, 38.0)
		r.position = Vector3(cos(ang) * rad, s * 0.35, sin(ang) * rad)
		r.rotation_degrees = Vector3(0, rng.randf_range(0, 360), rng.randf_range(-6, 6))
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color("8d7150").lerp(Color("5a4832"), rng.randf())
		rm.roughness = 1.0
		r.material_override = rm
		add_child(r)
	# 29-12 (main): أرضية استوديو خفيفة تحت البطل بس — الظل مش بيبان على خلفية غامقة.
	var fg := GradientTexture2D.new()
	fg.fill = GradientTexture2D.FILL_RADIAL
	fg.fill_from = Vector2(0.5, 0.5)
	# 29-12 (main): التدرّج لازم يخلص قبل حرف الكواد — الحرف كان بيبان كخط مايل.
	fg.fill_to = Vector2(0.60, 0.5)
	fg.width = 256
	fg.height = 256
	var fgr := Gradient.new()
	fgr.set_color(0, Color(0.26, 0.28, 0.32, 0.85))
	fgr.set_color(1, Color(0.30, 0.32, 0.36, 0.0))
	fg.gradient = fgr
	var fl := Sprite3D.new()
	fl.texture = fg
	fl.pixel_size = 0.01
	fl.scale = Vector3(5.0, 5.0, 5.0)
	fl.position = Vector3(0, 0.0005, 0)
	fl.rotation_degrees = Vector3(-90, 0, 0)
	fl.shaded = false
	fl.transparent = true
	add_child(fl)
	# منصة صغيرة — مش بيدستال عملاق
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.05
	cyl.bottom_radius = 1.12
	cyl.height = 0.08
	disc.mesh = cyl
	disc.position = Vector3(0, 0.04, -0.35)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color("1c1f24")
	dmat.roughness = 0.85
	disc.material_override = dmat
	add_child(disc)
	# 29-12 (main): البيضاوي الرمادي ده هو اللي كان بيقرا كبقعة فاتحة — متشال من الكادر.
	disc.visible = false
	disc_mi = disc
	# 29-12 (main): بلوب ظل تلامس تحت الرجلين — إحساس إنه واقف على الأرض.
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0.36))
	gr.set_color(1, Color(0, 0, 0, 0.0))
	gt.gradient = gr
	blob = Sprite3D.new()
	blob.texture = gt
	blob.pixel_size = 0.01
	# 29-12 (main): الظل كان ٢٫٦ م عرض — أكبر من رجلينه بأضعاف. بقى ٠٫٧٥ م.
	blob.scale = Vector3(0.58, 0.58, 0.58)
	blob.position = Vector3(0, 0.012, 0)
	blob.rotation_degrees = Vector3(-90, 0, 0)
	blob.shaded = false
	blob.transparent = true
	add_child(blob)
	var shad := MeshInstance3D.new()
	var shm2 := CylinderMesh.new()
	shm2.top_radius = 1.02
	shm2.bottom_radius = 1.18
	shm2.height = 0.008
	shad.mesh = shm2
	shad.position = Vector3(0, 0.055, 0)
	var sg := Gradient.new()
	sg.set_color(0, Color(0, 0, 0, 0.60))
	sg.set_color(1, Color(0, 0, 0, 0.0))
	var sgt := GradientTexture2D.new()
	sgt.gradient = sg
	sgt.fill = GradientTexture2D.FILL_RADIAL
	sgt.fill_from = Vector2(0.5, 0.5)
	sgt.fill_to = Vector2(1.0, 0.5)
	sgt.width = 256
	sgt.height = 256
	var shmat := StandardMaterial3D.new()
	shmat.albedo_texture = sgt
	shmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shad.material_override = shmat
	# 29-12 (main): الحلقة دي كانت بتقرا كبقعة فاتحة حوالين الرجلين — متشالة من الكادر.
	shad.visible = false
	add_child(shad)
	# 28-12 (مهند): الجسم كان بيقرا بنفسجي من إضاءة السما الدافية. مفتاح أبيض محايد
	# على طبقة الشخصية بس (٢) + ملاية باردة، والبيئة تفضل دافية.
	var hk := OmniLight3D.new()
	hk.position = Vector3(1.1, 2.2, 2.4)
	hk.light_color = Color("ffffff")
	hk.light_energy = 3.4
	hk.omni_range = 8.0
	hk.light_cull_mask = 2
	add_child(hk)
	var hf := OmniLight3D.new()
	hf.position = Vector3(-1.8, 1.6, 1.9)
	hf.light_color = Color("dfe9ff")
	hf.light_energy = 1.4
	hf.omni_range = 7.0
	hf.light_cull_mask = 2
	add_child(hf)
	cam = Camera3D.new()
	cam.fov = 40.0
	# 29-12 (main): ربع الشاشة كان سما فاضية — الكاميرا بقت مايلة لتحت شوية.
	# 29-12 (main): كاميرا أعلى وبميل ١٥٫٥° لتحت — الأفق بيطلع فوق الهيدر فالسما تختفي.
	# 29-12 (main): الهيرو في نص المساحة الفاضية (شمال الكروت)، مش نص الشاشة.
	cam.position = Vector3(1.43, 2.25, 5.23)
	cam.look_at_from_position(cam.position, Vector3(1.43, 0.84, 0), Vector3.UP)
	cam.current = true
	add_child(cam)




func _fit_shadow(n: Node) -> void:
	if blob == null:
		return
	var lo := 1.0e9
	var hi := -1.0e9
	for skx in n.find_children("*", "Skeleton3D", true, false):
		var sk: Skeleton3D = skx
		for b in sk.get_bone_count():
			var bn := sk.get_bone_name(b).to_lower()
			if bn.contains("foot") or bn.contains("toe"):
				var px: float = (sk.global_transform * sk.get_bone_global_pose(b).origin).x
				lo = minf(lo, px)
				hi = maxf(hi, px)
		break
	if hi - lo < 0.05:
		lo = -0.15
		hi = 0.15
	var span := hi - lo
	var s := (span * 1.45) / 1.28
	blob.scale = Vector3(s, s, s)
	blob.position = Vector3((lo + hi) * 0.5, 0.012, 0)
	print("SHADOW_WORLD foot_span_m=%.3f blob_w_m=%.3f ratio=%.2f" % [span, span * 1.45, 1.45])


func _report_geometry() -> void:
	if cam == null or hero == null or not is_instance_valid(hero):
		return
	var vh := float(get_viewport().get_visible_rect().size.y)
	var blob_c: Vector2 = cam.unproject_position(blob.global_position + Vector3(-0.375, 0, 0))
	var blob_r: Vector2 = cam.unproject_position(blob.global_position + Vector3(0.375, 0, 0))
	var feet_l := Vector2.ZERO
	var feet_r := Vector2.ZERO
	var found := false
	for mi in hero.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).get_aabb()
		var g: Transform3D = (mi as MeshInstance3D).global_transform
		var p_l: Vector3 = g * Vector3(ab.position.x, ab.position.y, ab.position.z)
		var p_r: Vector3 = g * Vector3(ab.end.x, ab.position.y, ab.position.z)
		feet_l = cam.unproject_position(p_l)
		feet_r = cam.unproject_position(p_r)
		found = true
		break
	var sh_w := absf(blob_r.x - blob_c.x)
	var sh_top: float = cam.unproject_position(blob.global_position + Vector3(0, 0, -0.375)).y
	var sh_bot: float = cam.unproject_position(blob.global_position + Vector3(0, 0, 0.375)).y
	print("SHADOW size_px=(%d,%d) foot_span_px=(%d,0) ratio=%.2f" % [int(sh_w), int(absf(sh_bot - sh_top)), int(absf(feet_r.x - feet_l.x)), sh_w / maxf(1.0, absf(feet_r.x - feet_l.x))])
	var plate_top := 626.0 * ui_scale
	print("HERO_PLATE top=%d shadow_top=%d gap_px=%d" % [int(plate_top), int(sh_top), int(plate_top - sh_bot)])


func _skipped(base: String) -> bool:
	for s in SKIP:
		if base.to_lower().contains(String(s).to_lower()):
			return true
	return false


# 29-12 (main): الشاشة بتوري شخصياتنا بس، من data/roster.json.
# مكتبة الأصول (rocketbox · quaternius · new · military) بتفضل في المشروع
# للـNPC والأعداء، بس مش قابلة للاختيار.
func _scan_roster() -> void:
	var lib := 0
	for d in LIBRARY_DIRS:
		var dl := DirAccess.open(d)
		if dl == null:
			continue
		dl.list_dir_begin()
		var lf: String = dl.get_next()
		while lf != "":
			# ٣٠-١٢ (build): النسخة المصدّرة فيها `.glb.import` بس — من غير ده العدد صفر.
			var _ln := lf.trim_suffix(".import")
			if _ln.ends_with(".glb") and not _skipped(_ln.get_basename()):
				lib += 1
			lf = dl.get_next()
	print("LIBRARY_ONLY n=", lib, " (not selectable)")
	var jp := "res://data/roster.json"
	if FileAccess.file_exists(jp):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(jp))
		var arr: Array = []
		if parsed is Array:
			arr = parsed
		elif parsed is Dictionary:
			for k in ["characters", "roster", "items", "list"]:
				if parsed.has(k) and parsed[k] is Array:
					arr = parsed[k]
					break
		for e in arr:
			if not (e is Dictionary):
				continue
			# ٢٩-١٢ (main ٠٧:١٧): `String(null)` بيرمي SCRIPT ERROR ويوقّف الشاشة كلها
			# (AVAIL_COUNT 0 of 0). كل حقل بيتقرا بفحص نوعه الأول.
			var pth := ""
			for k in ["path", "file", "glb", "model"]:
				var v = e.get(k)
				if v != null and typeof(v) == TYPE_STRING:
					pth = str(v)
					break
			if pth != "" and not pth.begins_with("res://"):
				pth = "res://" + pth.trim_prefix("/")
			var nm := ""
			for k in ["name_ar", "name", "title", "display"]:
				var v2 = e.get(k)
				if v2 != null and typeof(v2) == TYPE_STRING:
					nm = str(v2)
					break
			var kd := "شخصية"
			for k in ["role", "kind"]:
				var v3 = e.get(k)
				if v3 != null and typeof(v3) == TYPE_STRING and str(v3).strip_edges() != "":
					kd = str(v3)
					break
			var _rp := _resolve_char(pth)
			if _rp == "":
				print("ROSTER_MISS ", pth)
				continue
			pth = _rp
			roster.append({"name": nm if nm != "" else _pretty(pth.get_file().get_basename()),
				"path": pth, "kind": kd, "locked": false, "tex": null,
				"n": (int(e.get("n", roster.size() + 1)) if typeof(e.get("n")) == TYPE_FLOAT or typeof(e.get("n")) == TYPE_INT else roster.size() + 1),
				"line": (str(e.get("line")) if typeof(e.get("line")) == TYPE_STRING else ""),
				"accent": (str(e.get("accent")) if typeof(e.get("accent")) == TYPE_STRING else "")})
		print("ROSTER_SRC data/roster.json n=", roster.size())
	if roster.is_empty():
		print("ROSTER_SRC dir scan (no data/roster.json)")
		var _seen := {}
		for d in SCAN_DIRS:
			var da := DirAccess.open(d)
			if da == null:
				continue
			da.list_dir_begin()
			var f: String = da.get_next()
			while f != "":
				var _f2 := f.trim_suffix(".import")
				if _f2.ends_with(".glb") and not _skipped(_f2.get_basename()) and not _seen.has(_f2):
					# ٢٩-١٢ (main ٠٧:١٧): استبعاد **LOD1 وLOD2 بالاسم الصريح** بس.
					# الفلتر القديم كان بيستبعد أي حاجة فيها "lod" — يعني LOD0 كمان،
					# والموديلات المرقّاة كانت هتختفي من الشاشة.
					var low := _f2.to_lower()
					if low.contains("lod1") or low.contains("lod2"):
						_lod_skipped.append(_f2)
					else:
						_seen[_f2] = true
						roster.append({"name": _pretty(_f2.get_basename()), "path": _resolve_char(d + _f2), "kind": "شخصية", "locked": false, "tex": null})
				f = da.get_next()
	var _nm: Array = []
	for _r in roster:
		_nm.append(String(_r["name"]))
	print("ROSTER_FILTER kept=", roster.size(), " skipped_lod=", _lod_skipped.size(), " names=", _lod_skipped)
	print("ROSTER n=", roster.size(), " playable=", roster.filter(func(x): return String(x["path"]) != "").size(), " names=", _nm)


const AR_NAMES := {"awlamy_nour": "نور", "awlamy_hassan": "حسان", "awlamy_aqab": "عقاب", "awlamy_durriya": "درية"}
const EGY_NAMES_M := ["سالم", "خالد", "رامي", "طه", "عمر", "زياد", "مصطفى", "كريم", "أيمن", "شريف", "بلال", "نادر"]
const EGY_NAMES_F := ["مريم", "سلمى", "هدى", "نادية", "ياسمين", "دعاء", "أمينة", "شيماء", "رنا", "لمياء", "سماح", "غادة"]
const AR_WORDS := {
	"rb": "", "egyptian": "مصري", "arab": "عربي", "woman": "امرأة", "man": "رجل",
	"galabeya": "بالجلباب", "abaya": "بالعباية", "keffiyeh": "بالكوفية", "rifle": "بالبندقية",
	"male": "رجل", "female": "امرأة", "military": "عسكري", "rig": "", "animated": "متحرك",
	"human": "بشري", "suit": "بدلة", "spacesuit": "بدلة فضاء", "swat": "سوات", "worker": "عامل",
	"adventurer": "مغامر", "farmer": "فلاح", "casual": "كاجوال", "hoodie": "هودي", "punk": "بانك",
	"king": "ملك", "beach": "شاطئ", "adult": "", "soldier": "جندي", "pilot": "طيار",
	"mechanic": "ميكانيكي", "hiker": "متسلق", "explorer": "مستكشف", "jungle": "أدغال",
	"cyberpunk": "سايبربانك", "business": "بزنس", "pharaoh": "فرعون", "smooth": "أملس",
}

# 29-12 (main): الرقم من بيانات الأنماط، ومفيش اختراع. لو الملف مش موجود → «—».
func _population_text() -> String:
	for pth in ["res://data/zone_modes.json", "res://data/zone_modes/zone_modes.json"]:
		if not FileAccess.file_exists(pth):
			continue
		var f := FileAccess.open(pth, FileAccess.READ)
		if f == null:
			continue
		var txt := f.get_as_text()
		f.close()
		var parsed = JSON.parse_string(txt)
		if parsed is Dictionary:
			for k in ["population", "players_real"]:
				if parsed.has(k):
					return "%s لاعب" % str(parsed[k])
			for k in parsed.keys():
				var v = parsed[k]
				if v is Dictionary:
					if v.has("players_real"):
						return "%s لاعب" % str(v["players_real"])
					if v.has("population"):
						return "%s لاعب" % str(v["population"])
	return "—"


func _pretty(b: String) -> String:
	var key2 := b.to_lower().replace("-", "_")
	# 29-12 (main): الأسماء الرقمية اللي جاية من اسم الملف بتتحول لاسم مصري ثابت.
	if b.contains("Adult") or b.contains("adult"):
		var num := 0
		for ch in b:
			if ch >= "0" and ch <= "9":
				num = num * 10 + int(ch)
		if num <= 0:
			num = 1
		var female2 := b.to_lower().begins_with("female") or b.to_lower().contains("woman")
		var pool: Array = EGY_NAMES_F if female2 else EGY_NAMES_M
		return String(pool[(num - 1) % pool.size()])
	if AR_NAMES.has(key2):
		return AR_NAMES[key2]
	if true:
		var parts: Array = b.replace("_", " ").replace("-", " ").split(" ", false)
		var out: Array = []
		for w in parts:
			var lw := String(w).to_lower()
			if AR_WORDS.has(lw):
				if String(AR_WORDS[lw]) != "":
					out.append(String(AR_WORDS[lw]))
			else:
				out.append(String(w))
		if out.size() > 0:
			return " ".join(out)
	var t := b.replace("_", " ").replace("-", " ")
	if t.begins_with("Male "):
		t = "رجل " + t.substr(5)
	elif t.begins_with("Female "):
		t = "امرأة " + t.substr(7)
	return t


func _build_ui() -> void:
	# ٢٩-١٢ (main ٠٦:٥٣): الشاشة أفقية — ٤ كروت على مستوى واحد، كل كارت فيه صورة
	# الشخصية واسمها ورقمها وحالتها، والمختار بإطار دهبي واضح.
	# التخطيط بالبكسل الحقيقي مش على كانفس ٨٤٤ وهمي: الكانفس القديم كان بيصغّر
	# كل حاجة لـ٠٫٤٦ على شاشة ٣٩٠، فالكروت كانت بتطلع ٩٤ بكسل.
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	layer.add_child(ui)
	var vw := float(get_viewport().get_visible_rect().size.x)
	var vh := float(get_viewport().get_visible_rect().size.y)
	ui_scale = 1.0
	ui_w = vw
	ui.size = Vector2(vw, vh)
	var hh := clampf(vh * 0.12, 40.0, 64.0)
	var bh := clampf(vh * 0.24, 76.0, 120.0)  # ٢٩-١٢: ٠.١٧ خلّت الاسم والدور والتعريف يركبوا فوق بعض
	_ls = {"vw": vw, "vh": vh, "hh": hh, "bh": bh,
		"y0": hh + 8.0, "y1": vh - bh - 8.0}
	# هيدر
	_panel(ui, Rect2(0, 0, vw, hh), Color(0.063, 0.071, 0.086, 0.94))
	_line(ui, Vector2(0, hh), Vector2(vw, hh), Color(GOLD.r, GOLD.g, GOLD.b, 0.75), 2)
	var tsz := int(clampf(hh * 0.52, 18.0, 30.0))
	_lbl(ui, Rect2(0, 0, vw, hh), "اختيار الشخصية", tsz, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var cnt := _lbl(ui, Rect2(vw - 320, 0, 304, hh), "الشخصيات المتاحة: " + _ar2(roster.size()), int(tsz * 0.62), Color(0.92, 0.95, 1.0), HORIZONTAL_ALIGNMENT_RIGHT)
	cnt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	cnt.add_theme_constant_override("outline_size", 3)
	# شريط سفلي: رجوع (شمال) · الاسم (وسط) · تأكيد (يمين)
	var by := vh - bh
	_panel(ui, Rect2(0, by, vw, bh), Color(0.105, 0.115, 0.145, 0.97))
	_line(ui, Vector2(0, by), Vector2(vw, by), Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 2)
	var bsz := int(clampf(bh * 0.34, 16.0, 26.0))
	var bw := clampf(vw * 0.20, 120.0, 220.0)
	# ٢٩-١٢ (main ٦:٢٠): الزرار كان ٦٤ بكسل = ٣٤٫٧ نقطة (الحد ٤٨). بقى ٨٨ بكسل = ٤٧٫٧ نقطة على ٣٩٠.
	var bhh := clampf(bh * 0.62, 90.0, 100.0)
	print("CS_BTN h_px=", bhh, " h_pt=", snappedf(bhh * 390.0 / 720.0, 0.1), " prev_px=64 prev_pt=34.7")
	var byy := by + (bh - bhh) * 0.5
	_ok_rect = Rect2(vw - 16.0 - bw, byy, bw, bhh)
	_panel(ui, _ok_rect, GOLD)
	_lbl(ui, _ok_rect, "تأكيد", bsz, Color(0.06, 0.05, 0.03), HORIZONTAL_ALIGNMENT_CENTER)
	_back_rect = Rect2(16.0, byy, bw, bhh)
	_panel(ui, _back_rect, Color(0.15, 0.16, 0.19, 0.95))
	_lbl(ui, _back_rect, "رجوع", int(bsz * 0.9), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var nmw := vw - 2.0 * (bw + 32.0)
	# ٢٩-١٢ (main ٠٧:١٨): الاسم + الدور + سطر التعريف في الشريط السفلي.
	# ٢٩-١٢: كل ليبل واخد مستطيل أطول من خطه — الأول كان «نور» فوق «استطلاع» بالظبط.
	name_lbl = _lbl(ui, Rect2(bw + 32.0, by + bh * 0.02, nmw, bh * 0.30), "—", int(clampf(bh * 0.30, 14.0, 22.0)), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	kind_lbl = _lbl(ui, Rect2(bw + 32.0, by + bh * 0.34, nmw, bh * 0.24), "", int(clampf(bh * 0.20, 11.0, 15.0)), Color(0.89, 0.76, 0.44), HORIZONTAL_ALIGNMENT_CENTER)
	# ٢٩-١٢ (استوديو): سطر التعريف كان واقف في آخر ٤px من الشريط بلا هامش. الارتفاع ٠.٣٤→٠.٢٦
	# بيسيب ~١٤٪ هامش تحت (≈٨px على ٣٩٠).
	line_lbl = _lbl(ui, Rect2(bw + 32.0, by + bh * 0.56, nmw, bh * 0.40), "", int(clampf(bh * 0.13, 9.0, 11.0)), Color(0.80, 0.84, 0.90), HORIZONTAL_ALIGNMENT_CENTER)
	line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_build_cards("build_ui")


func _ar2(n: int) -> String:
	var d := ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
	var s2 := ""
	var v := absi(n)
	if v == 0:
		return d[0]
	while v > 0:
		s2 = d[v % 10] + s2
		v = int(v / 10)
	return ("-" if n < 0 else "") + s2

func _panel(parent: Control, r: Rect2, col: Color) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func _line(parent: Control, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var l := Line2D.new()
	l.points = PackedVector2Array([a, b])
	l.width = w
	l.default_color = col
	parent.add_child(l)


# 29-12 (main): عدد الشخصيات المتاحة فعلًا = اللي ليها ملف ومسموحة.
func _avail_text() -> String:
	var n := 0
	for it in roster:
		if String(it["path"]) != "" and not bool(it["locked"]):
			n += 1
	print("AVAIL_COUNT ", n, " of ", roster.size())
	var ar := "٠١٢٣٤٥٦٧٨٩"
	var s2 := ""
	for ch in str(n):
		s2 += ar[int(ch)]
	return "الشخصيات المتاحة: " + s2


func _lbl(parent: Control, r: Rect2, txt: String, sz: int, col: Color, align: int) -> Label:
	var l := Label.new()
	l.position = r.position
	l.size = r.size
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	# ٢٩-١٢: الملف ده مش موجود في المشروع — بنستخدم IBM Plex Arabic Bold الموجود.
	var fnt: Font = load("res://fonts/IBMPlexSansArabic-Bold.ttf")
	if fnt == null:
		fnt = load("res://fonts/NotoSansArabic-Regular.ttf")
	if fnt != null:
		l.add_theme_font_override("font", fnt)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


# 29-12 (main): تقدير وجود وش — بكسلات بلون بشرة في النص العلوي من الصورة.
func _skin_score(img: Image) -> int:
	if img == null:
		return 0
	var w := img.get_width()
	var h := img.get_height()
	var n := 0
	for y in range(int(h * 0.05), int(h * 0.45)):
		for x in range(int(w * 0.2), int(w * 0.8)):
			var c := img.get_pixel(x, y)
			if c.r > 0.25 and c.r < 0.95 and c.r > c.g + 0.04 and c.g > c.b - 0.02 and c.a > 0.5:
				n += 1
	return n


# 29-12 (main): نفس اختبار بكسلات الوش اللي في الكروت، بس على البطل — رقم مش تخمين.
func _mat_report(tag: String, n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for si in m.get_surface_count():
			var mat := m.surface_get_material(si) as StandardMaterial3D
			if mat == null:
				print(tag, " mesh=", mi.name, " surf=", si, " mat=null")
				continue
			var tex := ""
			if mat.albedo_texture != null:
				tex = mat.albedo_texture.resource_path
				if tex == "":
					tex = "<embedded %dx%d>" % [mat.albedo_texture.get_width(), mat.albedo_texture.get_height()]
			print(tag, " mesh=", mi.name, " surf=", si, " albedo=", mat.albedo_color, " tex=", tex)


func _face_score(img: Image) -> int:
	# 29-12 (main): مش بس عدد بكسلات البشرة — الوش القدام بيسيب بشرة متساوية على
	# يمين وشمال محور الراس. البروفايل بيسيب كل البشرة على ناحية، فالنتيجة بتقل.
	if img == null:
		return 0
	var w := img.get_width()
	var h := img.get_height()
	var pts: Array[Vector2i] = []
	# 29-12 (main): النطاق ده راس بس (١٠٪–٢٤٪ من ارتفاع الصورة) — القميص الرملي
	# والهودي الكريمي بيعدّوا فلتر البشرة، وكانوا هما اللي بيحرّكوا النتيجة.
	for y in range(int(h * 0.10), int(h * 0.24)):
		for x in range(int(w * 0.30), int(w * 0.70)):
			var c := img.get_pixel(x, y)
			if c.r > 0.25 and c.r < 0.95 and c.r > c.g + 0.04 and c.g > c.b - 0.02 and c.a > 0.5:
				pts.append(Vector2i(x, y))
	if pts.is_empty():
		return 0
	var x0 := w
	var x1 := -1
	for pt in pts:
		x0 = mini(x0, pt.x)
		x1 = maxi(x1, pt.x)
	var mid := (x0 + x1) / 2
	var left := 0
	var right := 0
	for pt in pts:
		if pt.x < mid:
			left += 1
		else:
			right += 1
	_last_face_sym = mini(left, right)
	return left + right


func _alpha_bbox(img: Image) -> Rect2i:
	if img == null:
		return Rect2i()
	var w := img.get_width()
	var h := img.get_height()
	var x0 := w
	var y0 := h
	var x1 := -1
	var y1 := -1
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.16:
				if x < x0: x0 = x
				if x > x1: x1 = x
				if y < y0: y0 = y
				if y > y1: y1 = y
	if x1 < 0:
		return Rect2i(0, 0, w, h)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


func _head_crop(img: Image) -> Rect2:
	var bb := _alpha_bbox(img)
	var w := img.get_width()
	var h := img.get_height()
	var fh := float(bb.size.y)
	var ch := int(fh * 0.46)
	var cw := int(float(ch) * 1.02)
	var cx := bb.position.x + bb.size.x / 2
	var rx := clampi(int(cx - cw / 2), 0, maxi(0, w - cw))
	var ry := clampi(bb.position.y - int(fh * 0.02), 0, maxi(0, h - ch))
	print("HEAD_CROP ", bb, " -> ", Rect2(rx, ry, cw, ch))
	return Rect2(rx, ry, cw, ch)


func _skin_box(img: Image, cx: int, cy: int, r: int) -> int:
	if img == null:
		return 0
	var n := 0
	var w := img.get_width()
	var h := img.get_height()
	for y in range(max(0, cy - r), min(h, cy + r)):
		for x in range(max(0, cx - r), min(w, cx + r)):
			var c := img.get_pixel(x, y)
			if c.r > 0.25 and c.r < 0.95 and c.r > c.g + 0.04 and c.g > c.b - 0.02 and c.a > 0.5:
				n += 1
	return n


# 29-12 (main): بدل تخمين زاوية، بنقيس لفّة الراس من عظمة الراس نفسها
# وبنلف الجسم بعكسها، فيبقى الوش على الكاميرا في نفس اللحظة.
# 29-12 (main): الأول بنجرّب ٤ زوايا للجسم كله ونعدّ بكسلات الوش في كل واحدة
# (والرمل والمنصة مخفيين عشان لونهم الرملي ميتحسبش جلد)، وبعدها التتبّع بيمشي
# من الزاوية الرابحة — مش من صفر.
func _pick_hero_angle() -> void:
	if hero == null:
		return
	var sk: Skeleton3D = null
	for x in hero.find_children("*", "Skeleton3D", true, false):
		sk = x
		break
	if sk == null:
		print("HERO_PICK no skeleton")
		return
	for b in sk.get_bone_count():
		var bn2 := sk.get_bone_name(b).to_lower()
		if hero_head_bone < 0 and (bn2.contains("hips") or bn2.contains("pelvis") or bn2.contains("root")):
			hero_head_bone = b
	if hero_head_bone < 0:
		for b in sk.get_bone_count():
			if sk.get_bone_name(b).to_lower().contains("head"):
				hero_head_bone = b
				break
	hero_skel = sk
	if hero_head_bone < 0:
		print("HERO_PICK no head bone")
		return
	var was_sand := sand_mi != null and sand_mi.visible
	var was_disc := disc_mi != null and disc_mi.visible
	var was_blob := blob != null and blob.visible
	if sand_mi != null:
		sand_mi.visible = false
	if disc_mi != null:
		disc_mi.visible = false
	if blob != null:
		blob.visible = false
	var best := -1
	var best_base := 0.0
	var scores: Array = []
	for ang in [0.0, 90.0, 180.0, 270.0]:
		if not is_instance_valid(hero) or not is_instance_valid(hero_skel):
			return
		hero.rotation_degrees = Vector3(0, ang, 0)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var sc := _skin_band(img)
		scores.append(int(sc))
		if sc > best:
			best = sc
			best_base = ang
	if sand_mi != null:
		sand_mi.visible = was_sand
	if disc_mi != null:
		disc_mi.visible = was_disc
	if blob != null:
		blob.visible = was_blob
	hero_base_yaw = best_base
	hero.rotation_degrees = Vector3(0, best_base, 0)
	print("HERO_PICK base=", best_base, " scores=", scores, " head=", hero_skel.get_bone_name(hero_head_bone))
	_track_hero_facing()


func _track_hero_facing() -> void:
	if not is_instance_valid(hero) or not is_instance_valid(hero_skel) or hero_head_bone < 0:
		return
	var hb: Basis = hero_skel.global_transform.basis * hero_skel.get_bone_global_pose(hero_head_bone).basis
	var fwd: Vector3 = hb.z
	var yaw_deg := rad_to_deg(atan2(fwd.x, fwd.z))
	hero.rotation_degrees = Vector3(0, hero_base_yaw - yaw_deg, 0)


# فلتر جلد صارم في مربع حوالين الراس.
func _skin_strict(img: Image, cx: int, cy: int, r: int) -> int:
	if img == null:
		return 0
	var n := 0
	var w := img.get_width()
	var h := img.get_height()
	for y in range(max(0, cy - r), min(h, cy + r)):
		for x in range(max(0, cx - r), min(w, cx + r)):
			var c := img.get_pixel(x, y)
			if c.r > 0.22 and c.r < 0.74 and (c.r - c.g) > 0.09 and (c.g - c.b) > -0.02 and c.a > 0.5:
				n += 1
	return n


# فلتر جلد صارم: بيستثني الرمل (فاتح) والسما (فاتح جدًا).
# الشريط الأوسط بس — الكروت واللوحة بره النطاق.
func _skin_band(img: Image) -> int:
	if img == null:
		return 0
	var n := 0
	var w := img.get_width()
	var h := img.get_height()
	for y in range(int(h * 0.20), int(h * 0.70)):
		for x in range(int(w * 0.38), int(w * 0.62)):
			var c := img.get_pixel(x, y)
			if c.r > 0.22 and c.r < 0.74 and (c.r - c.g) > 0.09 and (c.g - c.b) > -0.02 and c.a > 0.5:
				n += 1
	return n


func _build_cards(why: String = "unknown") -> void:
	for c in cards:
		if is_instance_valid(c):
			c.queue_free()
	cards.clear()
	if _ls.is_empty() or roster.is_empty():
		return
	var vw: float = _ls["vw"]
	var y0: float = _ls["y0"]
	var y1: float = _ls["y1"]
	var margin := 16.0
	var gap := 12.0
	var cw := (vw - 2.0 * margin - gap * float(roster.size() - 1)) / float(maxi(roster.size(), 1))
	var chh := y1 - y0
	# ٢٩-١٢: ستارة معتمة ورا صف الكروت — الفراغ بين الكروت كان بيوري المشهد ٣D.
	var strip := ColorRect.new()
	strip.color = Color(0.055, 0.062, 0.075, 1.0)
	strip.position = Vector2(0, y0 - 8.0)
	strip.size = Vector2(vw, (y1 - y0) + 16.0)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(strip)
	ui.move_child(strip, 0)
	for i in roster.size():
		var x := margin + float(i) * (cw + gap)
		cards.append(_make_card(x, y0, i, cw, chh))
	print("CARDS n=", roster.size(), " why=", why, " cw=", snappedf(cw, 0.1), " ch=", snappedf(chh, 0.1),
		" y0=", snappedf(y0, 0.1), " y1=", snappedf(y1, 0.1), " vp=", Vector2(vw, _ls["vh"]))


func _make_card(x: float, y: float, i: int, cw: float, ch: float) -> Control:
	var it: Dictionary = roster[i]
	var is_sel := i == sel
	var c := Control.new()
	c.position = Vector2(x, y)
	c.size = Vector2(cw, ch)
	c.clip_contents = true
	ui.add_child(c)
	var bg := StyleBoxFlat.new()
	# ٢٩-١٢ (main ٠٧:١٥): الشبح اللي كان ورا درية مش موديل قديم في الـSubViewport —
	# ده **بطل المشهد الرئيسي** اللي كان بيبان من ورا الكارت لأن خلفيته كانت شفافة ٠٫٩٢.
	# الخلفية بقت معتمة ١٫٠.
	bg.bg_color = Color(0.24, 0.18, 0.06, 1.0) if is_sel else Color(0.11, 0.12, 0.14, 1.0)
	var bw2 := 4 if is_sel else 1
	bg.border_width_left = bw2
	bg.border_width_top = bw2
	bg.border_width_right = bw2
	bg.border_width_bottom = bw2
	bg.border_color = GOLD if is_sel else Color(0.27, 0.29, 0.33)
	bg.set_corner_radius_all(8)
	var p := Panel.new()
	p.size = Vector2(cw, ch)
	p.add_theme_stylebox_override("panel", bg)
	c.add_child(p)
	# الصورة: أعلى ٦٢٪ من الكارت. لو الصورة اتولّدت بنستخدمها، ولو لأ سيلويت دهبي.
	var ih := ch * 0.62
	var shot = it.get("tex")
	if shot != null:
		var tr := TextureRect.new()
		# الترتيب مهم: expand_mode الأول. لو اتظبط بعد الحجم، الحجم بيتثبّت على
		# مقاس التكستشر (٣٦٠×٣٤٠) والصورة بتطلع أكبر من الكارت.
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = shot
		tr.position = Vector2(0, 0)
		tr.size = Vector2(cw, ih)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(tr)
	else:
		var sil := Color(0.74, 0.58, 0.22, 0.95) if not bool(it["locked"]) else Color(0.35, 0.37, 0.41, 1.0)
		var head := Panel.new()
		head.position = Vector2(cw * 0.42, ih * 0.10)
		head.size = Vector2(cw * 0.16, cw * 0.16)
		var hs := StyleBoxFlat.new()
		hs.bg_color = sil
		hs.set_corner_radius_all(int(cw * 0.08))
		head.add_theme_stylebox_override("panel", hs)
		c.add_child(head)
		var body := Panel.new()
		body.position = Vector2(cw * 0.36, ih * 0.10 + cw * 0.18)
		body.size = Vector2(cw * 0.28, ih * 0.45)
		var bs := StyleBoxFlat.new()
		bs.bg_color = sil
		bs.set_corner_radius_all(int(cw * 0.05))
		body.add_theme_stylebox_override("panel", bs)
		c.add_child(body)
	_line(c, Vector2(0, ih), Vector2(cw, ih), Color(GOLD.r, GOLD.g, GOLD.b, 0.55 if is_sel else 0.25), 1)
	# الاسم
	_lbl(c, Rect2(0, ih + 2.0, cw, ch * 0.16), String(it["name"]), int(clampf(ch * 0.085, 14.0, 26.0)),
		Color(1.0, 0.95, 0.75) if is_sel else Color(0.94, 0.96, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	# الرقم + الحالة
	# ٢٩-١٢ (main): «رقم ١ · متاحة» — رقم الخانة مش معلومة للاعب، و«متاحة» لكل الأربعة
	# فمش بتميّز حاجة. اللي بيفيد اللاعب: الدور. و«مقفولة» بتظهر بس لما تكون مقفولة فعلًا.
	var _sub := "مغلقة" if bool(it["locked"]) else str(it.get("role", it.get("kind", "")))
	if _sub == "":
		_sub = "متاحة"
	var sub_col := Color(1.0, 0.86, 0.45) if is_sel else Color(0.72, 0.76, 0.84)
	_lbl(c, Rect2(6, ih + ch * 0.18, cw - 12, ch * 0.12), _sub, int(clampf(ch * 0.055, 11.0, 16.0)), sub_col, HORIZONTAL_ALIGNMENT_CENTER)
	# لمس الكارت
	var hit := Button.new()
	hit.flat = true
	hit.position = Vector2.ZERO
	hit.size = Vector2(cw, ch)
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	var empty := StyleBoxEmpty.new()
	hit.add_theme_stylebox_override("normal", empty)
	hit.add_theme_stylebox_override("hover", empty)
	hit.add_theme_stylebox_override("pressed", empty)
	hit.pressed.connect(func():
		print("CARD_PRESS idx=", i, " t_ms=", Time.get_ticks_msec())
		_select(i))
	c.add_child(hit)
	return c

func _select(i: int) -> void:
	if roster.is_empty():
		return
	sel = clampi(i, 0, roster.size() - 1)
	var it: Dictionary = roster[sel]
	if name_lbl != null:
		name_lbl.text = String(it["name"])
	if kind_lbl != null:
		kind_lbl.text = String(it["kind"])
	if line_lbl != null:
		line_lbl.text = String(it.get("line", ""))
	if hero != null and is_instance_valid(hero):
		hero.queue_free()
		hero = null

		hero_ap = null
	if String(it["path"]) == "" or not _char_exists(String(it["path"])):
		print("HERO_LOAD_SKIP path=", String(it["path"]))
		return
	var n := _load_char_scene(String(it["path"]))
	if n == null:
		print("HERO_LOAD_FAIL path=", String(it["path"]))
		return
	hero = n
	_mat_report("HERO_MAT", n)
	# 29-12: الموديل بييجي واجهته على -Z، فبيلف ١٨٠ عشان الوش يبان للكاميرا.
	# 29-12 (main): ٣/٤ ناحية الكاميرا بدل واجهة صريحة.
	var fd: float = THUMB_YAW
	n.rotation_degrees = Vector3(0, fd, 0)
	print("HERO_ANGLE deg=", fd, " facing=0")
	_report_geometry()
	add_child(hero)
	# مقاس ١٫٨٤ م من عظام الهيكل (مش من AABB الميش المسنّن)
	var sk: Skeleton3D = null
	for x in hero.find_children("*", "Skeleton3D", true, false):
		sk = x
		break
	var h := 0.0
	if sk != null:
		var lo := 1.0e9
		var hi := -1.0e9
		for b in sk.get_bone_count():
			var py: float = (sk.global_transform * sk.get_bone_global_pose(b).origin).y
			lo = minf(lo, py)
			hi = maxf(hi, py)
		h = hi - lo
	if h > 0.2:
		var k := 1.84 / h
		hero.scale = hero.scale * k
	hero.position = Vector3(0, 0.08, 0)
	hero_path = String(it["path"])
	print("HERO_SRC path=", hero_path)
	for mi0 in hero.find_children("*", "MeshInstance3D", true, false):
		(mi0 as MeshInstance3D).layers = 2
		# 29-12 (main): ظل الشمس بيتشال عن البطل — البلوب هو اللي بيرسم التلامس.
		(mi0 as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if blob != null:
		blob.position = Vector3(hero.position.x, 0.095, hero.position.z)
	if String(it["path"]).findn("pharaoh") >= 0 and not String(it["path"]).begins_with("res://models/anim/UAL1_Standard.glb"):
		_apply_bronze_skin(hero)
	# 29-12: السطر ده كان بيصفّر اللفة الـ١٨٠ ويرجّع ضهر الشخصية للكاميرا.
	# 28-12 (main): كل مقطع في الموديل بيتلف — مش اللي بنشغّله بس.
	preload("res://scripts/rig.gd").force_loop_all(hero, String(it["name"]))
	for x in hero.find_children("*", "AnimationPlayer", true, false):
		hero_ap = x
		break
	if hero_ap != null:
		for an in ["Rifle_Idle", "Idle", "Idle_Loop", "ual/Idle_Loop"]:
			if hero_ap.has_animation(an):
				hero_ap.play(an)
				hero_ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
				hero_ap.play(an)
				# 29-12 (main): كليب الـIdle بيلف الجسم مع الوقت، فالبطل كان بيقف
				# بضهره في لحظات. بنثبّته على نفس فريم الكروت (٠٫٣ ث) فالوضع ثابت.
				hero_ap.seek(0.3, true)
				hero_ap.pause()
				break
	hero.rotation_degrees = Vector3(0, _facing_for(hero_path), 0)
	_fit_shadow(n)
	hero_base_yaw = fd
	hero_spin_start = fd
	_build_cards("select")


# 28-12: جلد الفرعون نفسه أزرق في تكستشر الموديل (Image_0، البكسل (56,58,107)).
# الشيدر ده بيعيد تلوين البكسلات الزرقاء بس لبرونز بنفس السطوع، والدهبي/الأبيض/الأحمر زي ما هما.
# 29-12: اتجاه الوش مش واحد في كل الباكيتات — موديلاتنا بتتولد واجهتها +Z.
# ٢٩-١٢ (main ٧:١٢): أي مسار شخصية يتحوّل للمصدر الأساسي لو الملف موجود، وإلا يرجع للبديل.
# ٣١-١٢ (main): في النسخة المصدّرة مفيش `.glb` خام — فيه `.glb.import` بس.
# `FileAccess.file_exists("res://x.glb")` بيرجع false، و`GLTFDocument.append_from_file`
# مش بيلاقي الملف الخام. ده سبب `CHARSELECT thumbs=0 roster=5` بالحرف.
# الحل: نسأل محرّك الموارد (ResourceLoader) اللي بيشوف المورد المستورد،
# والرجوع لـGLTFDocument في الشجرة بس لما الخام يكون موجود.
func _char_exists(p: String) -> bool:
	if p == "":
		return false
	if ResourceLoader.exists(p):
		return true
	return FileAccess.file_exists(p)


func _load_char_scene(p: String) -> Node:
	if p == "":
		return null
	if ResourceLoader.exists(p):
		var ps = load(p)
		if ps is PackedScene:
			var inst: Node = (ps as PackedScene).instantiate()
			if inst != null:
				print("CHAR_LOAD src=packed path=", p)
				return inst
	var d := GLTFDocument.new()
	var st := GLTFState.new()
	if d.append_from_file(ProjectSettings.globalize_path(p), st) == OK:
		var n := d.generate_scene(st)
		if n != null:
			print("CHAR_LOAD src=gltf path=", p)
			return n
	print("CHAR_LOAD src=none path=", p)
	return null


func _resolve_char(p: String) -> String:
	if p == "":
		return ""
	var alt := p
	if p.begins_with(CHAR_FALLBACK):
		alt = CHAR_PRIMARY + p.substr(CHAR_FALLBACK.length())
	elif p.begins_with(CHAR_PRIMARY):
		alt = p
	if _char_exists(alt):
		return alt
	if _char_exists(p):
		return p
	return ""


func _facing_for(path: String) -> float:
	# 29-12: roster/ و new/ واجهتهم +Z؛ rocketbox/ و quaternius/ و military/ واجهتهم -Z.
	if path.begins_with("res://models/char/roster/") or path.begins_with("res://models/characters/awlamy/") or path.begins_with("res://models/char/new/"):
		return 0.0
	return 180.0


func _apply_bronze_skin(n: Node) -> void:
	var base_tex: Texture2D = null
	var norm_tex: Texture2D = null
	var orm_tex: Texture2D = null
	var meshes := n.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes:
		var mm := (mi as MeshInstance3D).mesh
		if mm == null or mm.get_surface_count() == 0:
			continue
		var mat := mm.surface_get_material(0) as StandardMaterial3D
		if mat == null:
			continue
		if base_tex == null:
			base_tex = mat.albedo_texture
		if norm_tex == null:
			norm_tex = mat.normal_texture
		if orm_tex == null:
			orm_tex = mat.metallic_texture
			if orm_tex == null:
				orm_tex = mat.roughness_texture
	if base_tex == null:
		print("SKIN_SHADER skipped: no base texture")
		return
	var sh := ShaderMaterial.new()
	sh.shader = SKIN_SHADER
	sh.set_shader_parameter("base_tex", base_tex)
	if norm_tex != null:
		sh.set_shader_parameter("norm_tex", norm_tex)
	else:
		sh.set_shader_parameter("use_normal", false)
	if orm_tex != null:
		sh.set_shader_parameter("orm_tex", orm_tex)
	else:
		sh.set_shader_parameter("use_orm", false)
	for mi in meshes:
		(mi as MeshInstance3D).material_override = sh
	print("SKIN_SHADER applied meshes=%d base=%s norm=%s orm=%s" % [meshes.size(), base_tex != null, norm_tex != null, orm_tex != null])


# ---------- صور حقيقية لكل شخصية ----------
func _build_thumbs() -> void:
	var vp := SubViewport.new()
	# ٣١-١٢: مقاس الصور كان ٣٦٠×٣٤٠ ثابت — بيتكبّر مع الكادر فبيطلع مش مطابق لكارت الشخصية.
	# بقى محسوب من عرض الكارت الفعلي (×٢ للوضوح)، وبنفس نسبة ٣٦٠:٣٤٠.
	# نفس حساب _build_cards بالحرف: هامش 16 وجاب 12 على عدد الشخصيات.
	var _vw: float = float(_ls.get("vw", 844.0))
	var _n: int = maxi(roster.size(), 1)
	var _cw: float = (_vw - 32.0 - 12.0 * float(_n - 1)) / float(_n)
	var _tw: float = maxf(_cw, 96.0)
	var _th: float = _tw * 340.0 / 360.0
	vp.size = Vector2i(int(_tw * 2.0), int(_th * 2.0))
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)
	var c := Camera3D.new()
	c.fov = 32.0
	vp.add_child(c)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.78)
	env.ambient_light_energy = 1.1
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-18, -35, 0)
	sun.light_energy = 1.6
	vp.add_child(sun)
	for i in roster.size():
		# ٢-١-٢٠٢٧: الشاشة ممكن تتحرر وإحنا لسه في الحلقة (ضغط «تأكيد» أثناء بناء الصور).
		if _thumbs_abort or not is_inside_tree():
			if is_instance_valid(vp):
				vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			print("CHARSELECT thumbs_abort i=", i)
			return
		var it: Dictionary = roster[i]
		if bool(it["locked"]) or String(it["path"]) == "" or not _char_exists(String(it["path"])):
			print("THUMB_SKIP i=", i, " name=", it["name"], " locked=", int(bool(it["locked"])),
				" path=", String(it["path"]), " exists=", int(_char_exists(String(it["path"]))))
			continue
		var n := _load_char_scene(String(it["path"]))
		if n == null:
			print("THUMB_LOAD_FAIL i=", i, " path=", String(it["path"]))
			continue
		print("THUMB_SRC i=", i, " name=", it["name"], " path=", String(it["path"]))
		_mat_report("THUMB_MAT i=%d" % i, n)
		vp.add_child(n)
		# 29-12 (main): الكارت لازم يبان في وضع الوقوف مش bind pose. بنشغّل Idle_Lobby
		# ونقدّم الكليب لوسطه قبل التصوير.
		for apx in n.find_children("*", "AnimationPlayer", true, false):
			var ap: AnimationPlayer = apx
			var pick := ""
			var lst: PackedStringArray = ap.get_animation_list()
			# 29-12: Idle_Lobby جذره ملفوف ١٨٠ عن Idle، فالكارت كان بيبان ضهر.
			for want in ["Idle", "Idle_Loop", "Rifle_Idle", "Idle_Lobby"]:
				if lst.has(want):
					pick = want
					break
			if pick == "":
				for a in lst:
					if a.to_lower().contains("idle"):
						pick = a
						break
			if pick == "" and lst.size() > 0:
				pick = lst[0]
			if pick != "":
				var an: Animation = ap.get_animation(pick)
				an.loop_mode = Animation.LOOP_LINEAR
				ap.root_node = ap.get_path_to(n)
				ap.play(pick)
				ap.seek(minf(0.3, an.length * 0.15), true)
			break
		var sk: Skeleton3D = null
		for x in n.find_children("*", "Skeleton3D", true, false):
			sk = x
			break
		var h := 0.0
		if sk != null:
			var lo := 1.0e9
			var hi := -1.0e9
			for b in sk.get_bone_count():
				var py: float = (sk.global_transform * sk.get_bone_global_pose(b).origin).y
				lo = minf(lo, py)
				hi = maxf(hi, py)
			h = hi - lo
		if h < 0.2:
			h = 1.8
		var k := 1.8 / h
		n.scale = n.scale * k
		# 29-12 (main): الكارت زيه زي البطل — ٣/٤ ناحية الكاميرا.
		n.rotation_degrees = Vector3(0, _facing_for(String(it["path"])) - 32.0, 0)
		# 29-12: الكاميرا كانت قريبة أوي فالوش بيتقطع — الصورة كانت بتبان تورس بس.
		# ٢٩-١٢ (main): ٤.٢٥ كانت بتسيب فراغ كبير حوالين الشخصية في الكارت. ٣.٦٠ يكبّرها
		# من غير ما تقص الوش (٤.٢٥ كانت الحد اللي بعد ما الوش اتقطع).
		c.position = Vector3(0, 1.02, 3.60)
		c.look_at_from_position(c.position, Vector3(0, 0.95, 0), Vector3.UP)
		# 29-12 (main): ورقة الزوايا (١٢ زاوية × ٤ موديلات) بتوري إن الأربعة بيبصّوا
		# للاعب عند نفس الزاوية +30°. عند 0° تلاتة منهم بيبانوا ضهر أو بروفايل.
		var best_deg := THUMB_YAW
		n.rotation_degrees = Vector3(0, best_deg, 0)
		await RenderingServer.frame_post_draw
		if _thumbs_abort or not is_inside_tree():
			if is_instance_valid(vp):
				vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			print("CHARSELECT thumbs_abort i=", i)
			return
		await RenderingServer.frame_post_draw
		if _thumbs_abort or not is_inside_tree():
			if is_instance_valid(vp):
				vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			print("CHARSELECT thumbs_abort i=", i)
			return
		print("THUMB_KIDS i=", i, " vp_children=", vp.get_child_count())
		var best_img: Image = vp.get_texture().get_image()
		print("THUMB_ANGLE i=", i, " name=", it["name"], " deg=", best_deg, " facing=0")
		roster[i]["face_deg"] = best_deg
		if best_img != null:
			roster[i]["tex"] = ImageTexture.create_from_image(best_img)
			roster[i]["crop"] = _head_crop(best_img)
			thumbs_done += 1
		vp.remove_child(n)
		# ٢-١-٢٠٢٧ (main): `free()` فوري على موديل جوه SubViewport بـUPDATE_ALWAYS بيحرر
		# موارد وخيط الرسم لسه شايفها = SIGSEGV في VkThread. الفصل بيحصل فورًا (الشبح مش
		# بيرجع لأن النود مش ابن الـviewport)، والتحرير مؤجّل، وفريم زيادة قبل الصورة اللي بعدها.
		n.queue_free()
		await RenderingServer.frame_post_draw
		if thumbs_done % 4 == 0:
			_build_cards("thumbs_mid")
	print("CHARSELECT thumbs=", thumbs_done, " roster=", roster.size())
	_select(sel)
	_build_cards("thumbs_end")
