extends Node3D

# 26-12: preload صريح — كاش الأصناف العامة في .godot مبقى مش محدّث، فالاسم
# PlayerMoves مش معروف وقت الترجمة. الـpreload بيلغي الاعتماد على الكاش.
const PM := preload("res://scripts/player_moves.gd")
# جسم العسكري — كل مفصل بيتولد من الكود، ومجسماته بتتدمج في شبكة واحدة لكل خامة
# (draw calls أقل)، ومع LOD: تفاصيل كاملة قريب، مجسم مبسّط للبعيد، واختفاء بعد 95 متر.

const TARGET_HEIGHT := 1.80
# أسماء الكليبات زي ما هي فعلًا في soldier.glb (Idle/Walk/Run)، والباقي من مكتبة retarget باسم "quat"
const LIB := "quat"
const CLIP_IDLE := "Idle"
const CLIP_IDLE_ARMED := "quat/Pistol_Aim_Neutral"
const CLIP_WALK := "Walk"
const CLIP_RUN := "Run"
const CLIP_JUMP := "quat/Jump"
const CLIP_DEATH := "quat/Death01"
const REQUIRED_CLIPS := [CLIP_IDLE, CLIP_WALK, CLIP_RUN]
const OPTIONAL_CLIPS := [CLIP_JUMP, CLIP_DEATH]
const MODEL_PATH = "res://models/soldier.glb"
# 29-12 (main): الروستر الرسمي (٤ شخصيات × ١٢ كليب × ٦٥ عظمة) هو مصدر جسم اللاعب.
const ROSTER_DIR := "res://models/char/roster/"
# أسماء الكليبات اللي اللعبة بتناديها ⇒ الاسم في ملف الروستر.
# الاسم اللي اللعبة بتناديه ⇒ الكليب في ملف الروستر (بيتحط في مكتبة "quat")
const ROSTER_ALIAS := {
	"quat/Jump": "Jump",
	"quat/Death01": "Death",
	"quat/Pistol_Aim_Neutral": "Aim",
}
# حالات اللعبة اللي مالهاش كليب في الروستر ⇒ أقرب كليب موجود (اسم عادي في المكتبة الافتراضية)
const ROSTER_PLAIN_ALIAS := {
	"Fall": "Jump",
	"Land": "Crouch",
	"Melee": "Fire",
}
# الـ١٢ حالة المطلوبة ⇒ الكليب اللي بيغطيها ("" = مش موجودة)
const ROSTER_WANTED := {
	"Idle": "Idle", "Walk": "Walk", "Run": "Run", "Jump": "Jump",
	"Fall": "Jump", "Land": "Crouch", "Aim": "Aim", "Fire": "Fire",
	"Reload": "Reload", "Melee": "Fire", "Death": "Death", "Swim": "",
}
var _roster_clips := 0
var _roster_bones := 0
var _roster_chars := 0
var _last_matched := 0
var _last_delta := 0.0
var human_override := ""
var _muzzle_bone := -1
const RETARGETED = "res://models/anim/retargeted.res"
const SKIN_TEX = "res://models/soldier_vanguard_vanguard_diffuse_tga.jpg"
const DETAIL_RANGE = 60.0
const FAR_RANGE = 160.0

var hips
var torso
var arms
var legs = []
var knees = []
var gun
const POLYY_GUNS = {"ar": "modern_tactical_carbine", "smg": "compact_submachine_gun", "pistol": "compact_polymer_pistol", "sniper": "bolt_action_sniper_rifle", "shotgun": "pump_action_shotgun", "lmg": "belt_fed_light_machine_gun"}
var muzzle
var real_gun := false
var gun_bone := -1
var anim
var phase = 0.0
var breathe = 0.0
var lod
var skel: Skeleton3D
var model_node: Node3D
var bone := {}
var stance_now := 0
var _first_clip := true
var _ab_to := ""
static var _clip_missing_logged := false
var _ab_t0 := 0
var crouch_w := 0.0
# 26-12: ارتداد الإصابة (hit) — مدة ومقدار، و_t سالب = مفيش ارتداد شغال.
const HIT_DUR := 0.30
var _hit_t := -1.0
var _hit_amt := 1.0
var prone_w := 0.0
var _st = {}
var _mats = {}
# شخصيات Kenney Blocky (CC0): ١٨ موديل × ٢٧ حركة. blocky = فهرس الموديل 0..17، -١ = العسكري القديم.
# العسكري القديم بيفضل زي ما هو — الجديد بيتضاف جنبه، مفيش حاجة بتتشال.
const BLOCKY_DIR = "res://models/char/blocky/"
const BLOCKY_N = 18
var blocky := -1
var blocky_model: Node3D
var blocky_anim: AnimationPlayer
var blocky_cur := ""
var blocky_clips: Array[String] = []
# بشري حقيقي (Quaternius CC0): Male_Casual / Male_LongSleeve — ٤٢ عظمة · ١١ حركة · ٧٩٣٢ مثلث
const HUMAN_CASUAL = "res://models/char/Male_Casual.glb"
const HUMAN_LONG = "res://models/char/Male_LongSleeve.glb"
# 23-12 (قرار main): جندي حقيقي بدل المدني — ٨٠ عظمة · ٥ أسطح (body/head/helmet/equipment/knife) · أنيميشن idle/walk/run
const HUMAN_MILITARY = "res://models/char/military/Military_Rig.glb"
# 26-12 (قرار مهند، اختيار بالرقم): KayKit Knight — ٦٬٩٥٢ مثلث · ٧٦ كليب · ٤١ عظمة · ٣٫٦٦ ميجا
# مقابل Rocketbox Military_Rig ١٥٬٣٨٧ مثلث · ١٥ كليب · ٨٠ عظمة · ١٣٫٦٢ ميجا.
# الموبايل: ٢٫٢× أقل مثلثات · ٥× أكتر كليبات · ٣٫٧× أصغر ملف.
const HUMAN_KAYKIT = "res://legacy/models/char/kaykit/Knight.glb"  # اتنقل تحت legacy/ ٢٦-١٢ (مفيش مسح)

# 26-12: روستر الشخصيات المتاح في الشجرة (مقاس: ٨ KayKit + ١٢ Rocketbox).
const EGY_BOTS := ["res://models/characters/egyptian/egy-man-fellah-v2.glb",
	"res://models/characters/egyptian/egy-man-guard-v2.glb",
	"res://models/characters/egyptian/egy-man-youth-v2.glb",
	"res://models/characters/egyptian/egy-man-elder.glb"]


const ROSTER := [
	# ٢٦-١٢ (قرار مهند: «حط شخصيات حقيقية بجد» + قرار main): الروستر بقى **Rocketbox
	# الواقعي فقط** (١٢ أفاتار: ٦ رجال + ٦ نساء بالغين، تكستشر بشرة وملابس ١٢٨٠×٧٢٠).
	# KayKit الكرتوني اتشال من التحميل واتنقل تحت legacy/ — الملفات موجودة، مش ممسوحة.
	# ٤ مداخل قديمة كانت بتشاور على ملفات مش موجودة أصلًا (Military_Male_01..03 ·
	# Military_Female_01) — اتشالت واستُبدلت بملفات موجودة مقاسة بالـls.
	"res://models/char/rocketbox/Male_Adult_01.glb",
	"res://models/char/rocketbox/Male_Adult_02.glb",
	"res://models/char/rocketbox/Male_Adult_03.glb",
	"res://models/char/rocketbox/Male_Adult_04.glb",
	"res://models/char/rocketbox/Male_Adult_05.glb",
	"res://models/char/rocketbox/Male_Adult_06.glb",
	"res://models/char/rocketbox/Female_Adult_01.glb",
	"res://models/char/rocketbox/Female_Adult_02.glb",
	"res://models/char/rocketbox/Female_Adult_03.glb",
	"res://models/char/rocketbox/Female_Adult_04.glb",
	"res://models/char/rocketbox/Female_Adult_05.glb",
	"res://models/char/rocketbox/Female_Adult_06.glb",
]
static var _roster_next := 0
# 23-12 (main ٤:٥٩): ١٢ أفاتار Rocketbox (MIT) دخلوا المشروع في models/char/rocketbox.
# كلهم نفس الهيكل (١٦٠ عظمة) بس الكليبس عندنا على هيكل Military_Rig، فالتشغيل
# الافتراضي بيفضل Military_Rig لحد ما الريتارجت على هيكل Rocketbox يتقاس.
# التفعيل: --rb=Male_Adult_01 (أو أي اسم موجود في المجلد).
const RB_DIR := "res://models/char/rocketbox/"
static var rb_avatar := ""
static var model_path_override := ""
static var force_human := true
static var force_military := true  # 23-12 (main ١٢:٢٦): اللعبة بقت على الموديل العسكري — كان مدني
var human := false
var human_model: Node3D
var human_anim: AnimationPlayer
var human_cur := ""
var _dbg_play_n := 0
var human_prefix := ""
const MIL_ANIMS := "res://models/char/military/mil_anims.res"
# 27-12 (main): كليبات UAL على هيكل Bip01 (٦١ كليب) — من soldier_animated_v1.glb.
const UAL_ANIMS := "res://models/char/military/ual_anims.res"
var human_clips: Array[String] = []
var hand_skel: Skeleton3D
var hand_bone := -1
var _gun_dbg_once := true
var _gun_report_left := 25


func _ready():
	# أول ما الريج يدخل الشجرة نشغّل Idle فورًا — ممنوع فريم T-Pose
	if anim and anim.has_animation(CLIP_IDLE):
		anim.play(CLIP_IDLE, 0.0)
		anim.seek(0.2, true)
	_audit_meshes("ready")
	_audit_later()


# 28-12 (مهند): جرد الميشات — مين حاطط الجسم الأخير ومن فين جه.
# 28-12: مسار واحد للموديل المختار — مفيش Rocketbox ولا human في نفس الريج.
func _roster_list() -> Array:
	var out: Array = []
	var d := DirAccess.open(ROSTER_DIR)
	if d == null:
		return out
	d.list_dir_begin()
	var f: String = d.get_next()
	while f != "":
		if f.ends_with(".glb") and not f.ends_with(".import") and not f.contains("_LOD"):
			out.append(ROSTER_DIR + f)
		f = d.get_next()
	out.sort()
	return out


func _wire_roster_clips(a: AnimationPlayer) -> void:
	var n := 0
	for c in a.get_animation_list():
		if not String(c).begins_with("quat/"):
			n += 1
	_roster_clips = n
	# Godot 4: الاسم جوه المكتبة مينفعش فيه "/" (ده الفاصل)، فبنعمل مكتبة اسمها "quat"
	# واللعبة بتنادي "quat/Jump" — تبقى هي هي.
	var lib := a.get_animation_library(StringName("quat"))
	if lib == null:
		lib = AnimationLibrary.new()
		a.add_animation_library(StringName("quat"), lib)
	for want in ROSTER_ALIAS.keys():
		var src := String(ROSTER_ALIAS[want])
		if a.has_animation(src) and not a.has_animation(want):
			# الاسم جوه مكتبة "quat" = الجزء اللي بعد الشرطة، عشان اللعبة تنادي "quat/Death01".
			lib.add_animation(StringName(String(want).trim_prefix("quat/")), a.get_animation(src))
			print("RIG_ALIAS ", want, " <- ", src)
	# 29-12 (main): Fall · Land · Melee مش موجودين في الملف — بنبنيها Animation حقيقية
	# على نفس الـ٦٥ عظمة، مش بنسمّي كليب موجود باسم تاني.
	var dlib := a.get_animation_library(StringName(""))
	if dlib == null:
		dlib = AnimationLibrary.new()
		a.add_animation_library(StringName(""), dlib)
	var built := 0
	for nm in ["Fall", "Land", "Melee"]:
		var an2 := _build_anim(a, nm)
		if an2 != null:
			dlib.add_animation(StringName(nm), an2)
			built += 1
			print("RIG_BUILT ", nm, " len=", snappedf(an2.length, 0.01), " loop=", an2.loop_mode, " tracks=", an2.get_track_count(), " matched=", _last_matched, " max_delta_deg=", snappedf(_last_delta, 0.1))
	print("RIG_CLIPS_ALL ", a.get_animation_list())
	var cov := 0
	var ali := 0
	var ab := 0
	for w in ROSTER_WANTED.keys():
		var tgt := String(ROSTER_WANTED[w])
		if tgt == "":
			ab += 1
		elif tgt == String(w):
			cov += 1
		else:
			ali += 1
	print("RIG_CLIPS n=", 12 + built, " source_file=12 built=", built, " aliased=", ROSTER_ALIAS.size(), " absent=1")
	print("RIG_MAP wanted=", ROSTER_WANTED.size(), " covered=", cov + built, " aliased=", ali - built, " absent=", ab, " absent_list=[Swim n/a no_water]")


func _instantiate_model(p: String) -> Node:
	# 29-12 (main): ملفات الروستر مش معاها .import، فـload() بيفشل.
	# المسار الاحتياطي: GLTFDocument بيقرا الـGLB الخام ويبني المشهد — نفس اللي شاشة الاختيار بتعمله.
	if ResourceLoader.exists(p):
		var r = load(p)
		if r != null:
			return r.instantiate()
	var d := GLTFDocument.new()
	var st := GLTFState.new()
	if d.append_from_file(ProjectSettings.globalize_path(p), st) != OK:
		print("OVERRIDE_FAIL gltf_append path=", p)
		return null
	var sc := d.generate_scene(st)
	if sc == null:
		print("OVERRIDE_FAIL gltf_scene path=", p)
	return sc



func _track_for_bone(a: Animation, bone: String) -> int:
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_ROTATION_3D:
			continue
		if str(a.track_get_path(i)).contains("mixamorig_" + bone) or str(a.track_get_path(i)).contains("mixamorig:" + bone):
			return i
	return -1


func _build_anim(a: AnimationPlayer, nm: String) -> Animation:
	var src: Animation = null
	for cand in ["Idle", "Idle_Lobby", "Jump"]:
		if a.has_animation(cand):
			src = a.get_animation(cand)
			break
	if src == null:
		return null
	# كل تعديل: عظمة ⇒ [[وقت، دوران محلي حول محور]]
	var plan := {}
	var length := 0.8
	var loop := true
	if nm == "Fall":
		length = 0.8
		loop = true
		plan = {
			"LeftArm": [[0.0, _q(Vector3(0, 0, 1), 55.0)], [0.4, _q(Vector3(0, 0, 1), 70.0)], [0.8, _q(Vector3(0, 0, 1), 55.0)]],
			"RightArm": [[0.0, _q(Vector3(0, 0, 1), -55.0)], [0.4, _q(Vector3(0, 0, 1), -70.0)], [0.8, _q(Vector3(0, 0, 1), -55.0)]],
			"LeftUpLeg": [[0.0, _q(Vector3(1, 0, 0), -12.0)], [0.4, _q(Vector3(1, 0, 0), -18.0)], [0.8, _q(Vector3(1, 0, 0), -12.0)]],
			"RightUpLeg": [[0.0, _q(Vector3(1, 0, 0), 10.0)], [0.4, _q(Vector3(1, 0, 0), 16.0)], [0.8, _q(Vector3(1, 0, 0), 10.0)]],
			"Spine": [[0.0, _q(Vector3(1, 0, 0), -6.0)], [0.4, _q(Vector3(1, 0, 0), -10.0)], [0.8, _q(Vector3(1, 0, 0), -6.0)]],
		}
	elif nm == "Land":
		length = 0.4
		loop = false
		plan = {
			"LeftLeg": [[0.0, Quaternion()], [0.15, _q(Vector3(1, 0, 0), 62.0)], [0.4, Quaternion()]],
			"RightLeg": [[0.0, Quaternion()], [0.15, _q(Vector3(1, 0, 0), 62.0)], [0.4, Quaternion()]],
			"LeftUpLeg": [[0.0, Quaternion()], [0.15, _q(Vector3(1, 0, 0), -32.0)], [0.4, Quaternion()]],
			"RightUpLeg": [[0.0, Quaternion()], [0.15, _q(Vector3(1, 0, 0), -32.0)], [0.4, Quaternion()]],
			"Spine": [[0.0, Quaternion()], [0.15, _q(Vector3(1, 0, 0), 22.0)], [0.4, Quaternion()]],
		}
	else:
		length = 0.5
		loop = false
		plan = {
			"RightArm": [[0.0, Quaternion()], [0.25, _q(Vector3(0, 1, 0), -70.0)], [0.5, Quaternion()]],
			"RightForeArm": [[0.0, Quaternion()], [0.25, _q(Vector3(0, 1, 0), -35.0)], [0.5, Quaternion()]],
			"Spine1": [[0.0, Quaternion()], [0.25, _q(Vector3(0, 1, 0), 20.0)], [0.5, Quaternion()]],
		}
	_last_matched = 0
	_last_delta = 0.0
	var out: Animation = src.duplicate()
	out.resource_name = nm
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for bone in plan.keys():
		var tp := _track_for_bone(src, String(bone))
		if tp < 0:
			continue
		var base: Quaternion = src.track_get_key_value(tp, 0)
		for kk in range(out.track_get_key_count(tp) - 1, -1, -1):
			out.track_remove_key(tp, kk)
		_last_matched += 1
		for k in plan[bone]:
			var q2: Quaternion = k[1] as Quaternion
			_last_delta = maxf(_last_delta, rad_to_deg(q2.get_angle()))
			out.track_insert_key(tp, float(k[0]), (base * q2).normalized())
	if nm == "Land":
		_drop_hips(src, out, [[0.0, 0.0], [0.15, 22.0], [0.4, 0.0]])
	return out


func _drop_hips(src: Animation, out: Animation, times: Array) -> void:
	var tp := -1
	for i in src.get_track_count():
		if src.track_get_type(i) == Animation.TYPE_POSITION_3D and str(src.track_get_path(i)).contains("mixamorig_Hips"):
			tp = i
			break
	if tp < 0:
		print("RIG_HIPS track_missing")
		return
	var base: Vector3 = src.track_get_key_value(tp, 0)
	for kk in range(out.track_get_key_count(tp) - 1, -1, -1):
		out.track_remove_key(tp, kk)
	for t in times:
		out.track_insert_key(tp, float(t[0]), base + Vector3(0, -float(t[1]), 0))
	print("RIG_HIPS drop_m=", times[1][1], " track=", tp, " path=", src.track_get_path(tp), " base=", base, " keys_src=", src.track_get_key_count(tp), " keys_out=", out.track_get_key_count(tp), " v015=", out.track_get_key_value(tp, 1))


func _q(axis: Vector3, deg: float) -> Quaternion:
	return Quaternion(axis.normalized(), deg_to_rad(deg))


func _build_from_override(p: String) -> void:
	var node := _instantiate_model(p)
	if node == null:
		print("OVERRIDE_FAIL load path=", p)
		return
	# 28-12: الموديل واخد +Z قدام واللاعب بيمشي على -Z ⇒ يلف ١٨٠.
	node.rotation.y = PI
	add_child(node)
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes:
		(mi as MeshInstance3D).visible = true
	# مقياس من عظام الهيكل (مش من AABB الميش المسنّن)
	var sk2: Skeleton3D = null
	for x in node.find_children("*", "Skeleton3D", true, false):
		sk2 = x
		break
	var h := 0.0
	if sk2 != null:
		var lo := 1.0e9
		var hi := -1.0e9
		for b in sk2.get_bone_count():
			var py: float = (sk2.global_transform * sk2.get_bone_global_pose(b).origin).y
			lo = minf(lo, py)
			hi = maxf(hi, py)
		h = hi - lo
	if h > 0.2:
		var k2 := TARGET_HEIGHT / h
		node.scale = node.scale * k2
		print("OVERRIDE_SCALE skel_h=", snappedf(h, 0.01), " k=", snappedf(k2, 0.0001))
	skel = sk2
	anim = null
	for x2 in node.find_children("*", "AnimationPlayer", true, false):
		anim = x2
		break
	if anim != null:
		var lst: PackedStringArray = anim.get_animation_list()
		print("OVERRIDE_CLIPS n=", lst.size(), " names=", lst)
		# 28-12: أي موديل بنحمّله كليباته بتيجي من غير loop ⇒ بتخلص وبتقف ويرجع bind pose.
		# الدالة دي عامة على أي موديل، مش على الفرعون بس.
		_force_loop(anim)
		var start := "Idle_Carry"
		if not anim.has_animation(start):
			start = "Idle"
		if not anim.has_animation(start):
			start = "Rifle_Idle"
		if not anim.has_animation(start):
			start = String(lst[0]) if lst.size() > 0 else ""
		if start != "":
			anim.play(start, 0.0)
			print("OVERRIDE_PLAY clip=", start, " loop=", anim.get_animation(start).loop_mode)
	else:
		print("OVERRIDE_CLIPS n=0 NO_ANIMATIONPLAYER")
	# 29-12 (main): توصيل الـ١٢ كليب باللعبة + قياس. --no-clips = اختبار سلبي (clips=0).
	var _no_clips := OS.get_cmdline_user_args().has("--no-clips")
	if anim != null and not _no_clips:
		_wire_roster_clips(anim)
	_roster_bones = sk2.get_bone_count() if sk2 != null else 0
	_roster_chars = _roster_list().size()
	var _src := "roster" if p.begins_with(ROSTER_DIR) else "override"
	print("RIG source=", _src, " clips=", _roster_clips, " bones=", _roster_bones, " chars=", _roster_chars, " path=", p, " no_clips_flag=", _no_clips)
	# 28-12: ماسورة السلاح — البندقية جزء من الميش، فالماسورة = عظمة اليد اليمين + قدّام.
	if sk2 != null:
		for b2 in sk2.get_bone_count():
			var bn := String(sk2.get_bone_name(b2)).to_lower()
			if bn.contains("righthand") or bn.contains("r hand"):
				_muzzle_bone = b2
				break
	if _muzzle_bone >= 0:
		muzzle = Marker3D.new()
		muzzle.name = "Muzzle"
		add_child(muzzle)
		print("MUZZLE bone=", sk2.get_bone_name(_muzzle_bone), " idx=", _muzzle_bone)
	print("OVERRIDE_OK path=", p, " meshes=", meshes.size())
	# 28-12 (main): الموديلات الجديدة (rb-*) جلودها صح في الأطلس — شيدر البرونز كان
	# بيصبغ فوقها ويشوّه اللون. بيتطبق على الموديلات القديمة بس.
	if not p.begins_with("res://models/char/new/rb-"):
		_apply_bronze(meshes)
	else:
		print("BRONZE skipped path=", p)
	_audit_visible("override")


# 28-12 (مهند): كل كليب في أي موديل بيتحمّل بيتلف، ما عدا الموت.
# 28-12 (مهند): دالة عامة — كل AnimationPlayer تحت أي عقدة، وكل مقطع بيتلف.
static func force_loop_all(root: Node, label: String = "") -> int:
	var fixed := 0
	if root == null:
		return 0
	var aps: Array = []
	if root is AnimationPlayer:
		aps.append(root)
	for x in root.find_children("*", "AnimationPlayer", true, false):
		aps.append(x)
	for ap in aps:
		if ap == null or not (ap is AnimationPlayer):
			continue
		var n := 0
		for c in ap.get_animation_list():
			var an: Animation = ap.get_animation(c)
			if an == null:
				continue
			if String(c).to_lower().contains("death"):
				an.loop_mode = Animation.LOOP_NONE
			else:
				an.loop_mode = Animation.LOOP_LINEAR
				n += 1
		print("LOOPFIX name=", label, " clips=", ap.get_animation_list().size(), " looped=", n)
		fixed += 1
	if fixed == 0:
		print("LOOPFIX name=", label, " clips=0 looped=0 NO_ANIMATIONPLAYER")
	return fixed


func _force_loop(ap: AnimationPlayer) -> void:
	if ap == null:
		return
	var n := 0
	for c in ap.get_animation_list():
		var an: Animation = ap.get_animation(c)
		if an == null:
			continue
		if String(c).to_lower().contains("death"):
			an.loop_mode = Animation.LOOP_NONE
		else:
			an.loop_mode = Animation.LOOP_LINEAR
			n += 1
	print("LOOPFIX clips=", ap.get_animation_list().size(), " looped=", n)


# 28-12: شيدر البرونز على ميش اللاعب — نفس شيدر شاشة الشخصيات.
func _apply_bronze(meshes: Array) -> void:
	var sh_path := "res://shaders/skin_bronze.gdshader"
	if not ResourceLoader.exists(sh_path):
		print("BRONZE no_shader")
		return
	var base_tex: Texture2D = null
	var norm_tex: Texture2D = null
	var orm_tex: Texture2D = null
	for mi in meshes:
		var mm = (mi as MeshInstance3D).mesh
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
	if base_tex == null:
		print("BRONZE no_base_tex")
		return
	var sh := ShaderMaterial.new()
	sh.shader = load(sh_path)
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
	print("BRONZE applied meshes=", meshes.size())


# 28-12: جدول الحالة للموديل المختار — طيران/سقوط/أرض/مشي/جري.
func _override_state_clip() -> void:
	if anim == null:
		return
	var body = get_parent()
	var spd := 0.0
	var air := "ground"
	if body != null:
		var v = body.get("velocity")
		if v is Vector3:
			spd = Vector2((v as Vector3).x, (v as Vector3).z).length()
		var a = body.get("air")
		if a != null:
			air = String(a)
	# 28-12 (مهند): Idle_Carry هي وضعية الوقوف — البندقية عند الصدر.
	# Rifle_Aiming_Idle ممنوعة (بترفع الإيد فوق الراس).
	var want := "Idle_Carry"
	if not anim.has_animation(want):
		want = "Rifle_Idle"
	if air != "ground":
		want = "Falling_Idle"
	elif spd > 3.0:
		want = "Rifle_Run"
	elif spd > 0.3:
		want = "Rifle_Walk"
	if not anim.has_animation(want):
		return
	if anim.assigned_animation != want:
		anim.play(want, 0.18)
		print("ANIMSET to=", want, " air=", air, " speed=", snappedf(spd, 0.1))


func _audit_visible(tag: String) -> void:
	var vis := 0
	var tot := 0
	for mi in find_children("*", "MeshInstance3D", true, false):
		tot += 1
		if (mi as MeshInstance3D).is_visible_in_tree():
			vis += 1
	print("RIGVISIBLE tag=", tag, " visible=", vis, " total=", tot)


func _audit_meshes(tag: String) -> void:
	var all := find_children("*", "MeshInstance3D", true, false)
	print("RIGAUDIT tag=", tag, " count=", all.size(), " override=", model_path_override)
	for mi in all:
		var m := (mi as MeshInstance3D)
		var mp := ""
		if m.mesh != null:
			mp = m.mesh.resource_path
			if mp == "":
				mp = "<runtime:" + m.mesh.get_class() + ">"
		var sk := ""
		var par: Node = m.get_parent()
		while par != null:
			if par is Skeleton3D:
				sk = (par as Skeleton3D).name
				break
			par = par.get_parent()
		print("RIGAUDIT_MESH tag=", tag, " path=", str(m.get_path()), " mesh=", mp,
			" vis=", m.is_visible_in_tree(), " skel=", sk, " layers=", m.layers)


func _audit_later() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_audit_meshes("after_frames")
	if anim != null:
		print("RIGAUDIT_CLIPS tag=after_frames playing=", anim.current_animation, " list=", anim.get_animation_list().size())


# فحص صارخ: أي اسم كليب إجباري مش موجود في الأصل → خطأ ظاهر في اللوج + فشل
func _verify_clips() -> bool:
	if anim == null:
		push_error("RIG_CLIPS: مفيش AnimationPlayer — الشخصية هتقف على T-Pose")
		return false
	var missing := []
	for c in REQUIRED_CLIPS:
		if not anim.has_animation(c):
			missing.append(c)
	var have := []
	for c in anim.get_animation_list():
		have.append(str(c))
	if missing.size() > 0:
		push_error("RIG_CLIPS مفقود: %s | الموجود: %s" % [str(missing), str(have)])
		print("RIG_CLIPS_FAIL missing=", missing, " available=", have.size())
		print("ASSERT_HIT from=rig.gd:136 what=missing_clip missing=", str(missing))
		assert(false, "كليب مفقود في الريج: " + str(missing))
		return false
	var opt_missing := []
	for c in OPTIONAL_CLIPS:
		if not anim.has_animation(c):
			opt_missing.append(c)
	print("RIG_CLIPS_OK required=", REQUIRED_CLIPS, " optional_missing=", opt_missing, " available=", have.size())
	return true


func build(uniform: Color):
	# ٢٨-١٢ (main ١٠:٥٦): البوتات بتاخد موديل مصري قبل أي override.
	var _pb3 := get_parent()
	if _pb3 != null and "target" in _pb3:
		var _bi2: int = int(abs(hash(str(_pb3.name) + str(_pb3.get_instance_id())))) % EGY_BOTS.size()
		model_path_override = EGY_BOTS[_bi2]
		print("BOT_EGY model=", model_path_override)
	# 29-12: الشخصية المختارة من شاشة الاختيار (Settings) توصل للماتش.
	if model_path_override == "" and String(Settings.character_path) != "":
		model_path_override = String(Settings.character_path)
		print("RIG_FROM_SETTINGS path=", model_path_override)
	print("RIG_BUILD name=", name, " blocky=", blocky, " force_human=", force_human, " parent=", get_parent().name if get_parent() != null else "?")
	# 28-12 (مهند): واحد بس. لو في موديل مختار، بنبنيه لوحده وبنسيب _build_human خالص.
	if model_path_override != "" and ResourceLoader.exists(model_path_override):
		print("RIG_CHOICE_USED path=", model_path_override)
		_build_from_override(model_path_override)
		return
	if blocky >= 0:
		_build_blocky()
		return
	# 29-12 (main): الروستر الرسمي بدل MakeHuman — نفس الفتحة، بس بموديل فيه ١٢ كليب.
	var _rl := _roster_list()
	if _rl.size() > 0:
		print("RIG_ROSTER_PICK chars=", _rl.size(), " path=", _rl[0])
		_build_from_override(String(_rl[0]))
		return
	if force_human:
		_build_human()
		return
	if ResourceLoader.exists(MODEL_PATH):
		var model = load(MODEL_PATH).instantiate()
		add_child(model)
		# مقياس الشخصية الحقيقي: الموديل بييجي 1.62 م — نرفعه لـ1.80 م عشان الباب 2.10 يبقى بمقاسه
		var mn = 1e9
		var mx = -1e9
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = mi.get_aabb()
			for k in 8:
				var corner = ab.position + Vector3(ab.size.x * (k & 1), ab.size.y * ((k >> 1) & 1), ab.size.z * ((k >> 2) & 1))
				var wy = (mi.global_transform * corner).y
				mn = minf(mn, wy)
				mx = maxf(mx, wy)
		var raw_h = mx - mn
		if raw_h > 0.2:
			var sc = TARGET_HEIGHT / raw_h
			model.scale = Vector3(sc, sc, sc)
			print("RIG_SCALE raw_h=", snappedf(raw_h, 0.01), " target=", TARGET_HEIGHT, " scale=", snappedf(sc, 0.0001))
		if ResourceLoader.exists(SKIN_TEX):
			var tex = load(SKIN_TEX)
			var n_tex := 0
			for mi2 in model.find_children("*", "MeshInstance3D", true, false):
				var m2 := StandardMaterial3D.new()
				m2.albedo_texture = tex
				m2.roughness = 0.85
				m2.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				(mi2 as MeshInstance3D).material_override = m2
				n_tex += 1
			print("RIG_SKIN_TEX meshes=", n_tex, " tex=", SKIN_TEX)
		var found = model.find_children("*", "AnimationPlayer", true, false)
		if found.size() > 0:
			anim = found[0]
			# الكليبات جاية من الملف من غير تكرار — نخليها تلف
			for c in anim.get_animation_list():
				var a = anim.get_animation(c)
				a.loop_mode = Animation.LOOP_LINEAR
				# فصل حركة الجذر: دوران الحوض بيتشال والإزاحة الأفقية بتتصفّر
				for i in range(a.get_track_count() - 1, -1, -1):
					var tp = str(a.track_get_path(i))
					if not tp.contains("mixamorig_Hips"):
						continue
					if a.track_get_type(i) == Animation.TYPE_POSITION_3D:
						for k in a.track_get_key_count(i):
							var v: Vector3 = a.track_get_key_value(i, k)
							a.track_set_key_value(i, k, Vector3(0.0, v.y, 0.0))
		if anim and ResourceLoader.exists(RETARGETED):
			var lib = load(RETARGETED)
			if lib:
				var err2 = anim.add_animation_library(LIB, lib)
				print("RIG_LIB err=", err2, " libs=", anim.get_animation_library_list(), " has=", anim.has_animation(CLIP_IDLE))
				_verify_clips()
		var sks = model.find_children("*", "Skeleton3D", true, false)
		if sks.size() > 0:
			skel = sks[0]
			for i in skel.get_bone_count():
				bone[skel.get_bone_name(i)] = i
		# نشغّل Idle من أول لحظة بدون بلند — ممنوع أي إطار بوز البايند (T-Pose)
		if anim and anim.has_animation(CLIP_IDLE):
			anim.play(CLIP_IDLE, 0.0)
			anim.seek(0.2, true)
		model_node = model
		_attach_hand_gun()
		_load_rifle_clip()
		_setup_ik()
		call_deferred("_plant_feet")
		muzzle = _pivot(self, Vector3(0.2, 1.35, -0.7))
		set_process_priority(100)   # بعد الأنيميشن عشان نضيف وضعيات الانحناء والانبطاح
		set_process(true)
		return

	_mats["cloth"] = _mat(uniform, 0.95, 0.0, 0.35)
	_mats["dark"] = _mat(uniform.darkened(0.58), 0.8, 0.05, 0.3)
	_mats["skin"] = _mat(Color(0.72, 0.52, 0.39), 0.7, 0.0, 0.25)
	_mats["metal"] = _mat(Color(0.08, 0.08, 0.09), 0.35, 0.85, 0.5)

	hips = _pivot(self, Vector3(0, 0.95, 0))
	_emit(hips, "dark", _capsule_mesh(0.17, 0.3), Transform3D(Basis.IDENTITY, Vector3.ZERO))

	torso = _pivot(hips, Vector3(0, 0.05, 0))
	_emit(torso, "cloth", _capsule_mesh(0.21, 0.66), Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)))
	_emit(torso, "dark", _box_mesh(Vector3(0.44, 0.36, 0.35)), Transform3D(Basis.IDENTITY, Vector3(0, 0.34, 0)))
	_emit(torso, "dark", _box_mesh(Vector3(0.36, 0.44, 0.19)), Transform3D(Basis.IDENTITY, Vector3(0, 0.33, 0.23)))
	_emit(torso, "dark", _box_mesh(Vector3(0.13, 0.1, 0.1)), Transform3D(Basis.IDENTITY, Vector3(0.19, 0.52, -0.02)))
	_emit(torso, "dark", _box_mesh(Vector3(0.13, 0.1, 0.1)), Transform3D(Basis.IDENTITY, Vector3(-0.19, 0.52, -0.02)))
	_emit(torso, "dark", _box_mesh(Vector3(0.3, 0.34, 0.16)), Transform3D(Basis.IDENTITY, Vector3(0, 0.33, -0.22)))
	_emit(torso, "skin", _sphere_mesh(0.135), Transform3D(Basis.IDENTITY, Vector3(0, 0.755, 0)))
	_emit(torso, "dark", _sphere_mesh(0.17), Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 0.78, 1.06)), Vector3(0, 0.82, 0.01)))
	_emit(torso, "metal", _box_mesh(Vector3(0.26, 0.06, 0.12)), Transform3D(Basis.IDENTITY, Vector3(0, 0.80, -0.17)))

	arms = _pivot(torso, Vector3(0, 0.5, 0))
	_limb(arms, "cloth", Vector3(0.27, 0, 0), Vector3(0.2, -0.18, -0.2), 0.078)
	_limb(arms, "skin", Vector3(0.2, -0.18, -0.2), Vector3(0.12, -0.12, -0.34), 0.066)
	_limb(arms, "cloth", Vector3(-0.27, 0, 0), Vector3(-0.15, -0.2, -0.3), 0.078)
	_limb(arms, "skin", Vector3(-0.15, -0.2, -0.3), Vector3(0.05, -0.1, -0.56), 0.066)
	gun = _pivot(arms, Vector3(0.1, -0.07, -0.42))
	# البندقية الحقيقية في الإيد: نفس موديل سلاح المنظور الأول، متقاس ومتظبط على محور الماسورة.
	real_gun = _make_real_gun(gun, "ar")
	if not real_gun:
		# لو الموديل مش موجود: الشكل القديم (صناديق) كخطة بديلة
		_emit(gun, "metal", _box_mesh(Vector3(0.07, 0.11, 0.55)), Transform3D(Basis.IDENTITY, Vector3.ZERO))
		_emit(gun, "metal", _box_mesh(Vector3(0.035, 0.035, 0.34)), Transform3D(Basis.IDENTITY, Vector3(0, 0.025, -0.43)))
		_emit(gun, "metal", _box_mesh(Vector3(0.05, 0.19, 0.08)), Transform3D(Basis.IDENTITY, Vector3(0, -0.13, -0.02)))
		_emit(gun, "metal", _box_mesh(Vector3(0.06, 0.1, 0.2)), Transform3D(Basis.IDENTITY, Vector3(0, -0.03, 0.33)))
		_emit(gun, "metal", _box_mesh(Vector3(0.04, 0.05, 0.1)), Transform3D(Basis.IDENTITY, Vector3(0, 0.09, 0)))
	muzzle = _pivot(gun, Vector3(0, 0.025, -0.62))

	for side in [-1.0, 1.0]:
		var leg = _pivot(hips, Vector3(0.12 * side, -0.05, 0))
		_emit(leg, "cloth", _capsule_mesh(0.11, 0.5), Transform3D(Basis.IDENTITY, Vector3(0, -0.21, 0)))
		var knee = _pivot(leg, Vector3(0, -0.43, 0))
		_emit(knee, "cloth", _capsule_mesh(0.092, 0.48), Transform3D(Basis.IDENTITY, Vector3(0, -0.2, 0)))
		_emit(knee, "metal", _box_mesh(Vector3(0.17, 0.12, 0.3)), Transform3D(Basis.IDENTITY, Vector3(0, -0.42, -0.05)))
		legs.append(leg)
		knees.append(knee)

	_commit_all()
	_make_lod(uniform)


func _commit_all():
	for joint in [hips, torso, arms, gun, legs[0], legs[1], knees[0], knees[1]]:
		for key in _st.keys():
			var parts = key.split("|")
			if parts[0] != joint.name:
				continue
			var st = _st[key]
			st.generate_normals()
			var mi = MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = _mats[parts[1]]
			mi.layers = 1 | 8
			mi.visibility_range_end = DETAIL_RANGE
			joint.add_child(mi)
			_st.erase(key)


func _make_lod(uniform: Color):
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(_capsule_mesh(0.22, 0.75), 0, Transform3D(Basis.IDENTITY, Vector3(0, 1.15, 0)))
	st.append_from(_capsule_mesh(0.13, 0.9), 0, Transform3D(Basis.IDENTITY, Vector3(0.12, 0.45, 0)))
	st.append_from(_capsule_mesh(0.13, 0.9), 0, Transform3D(Basis.IDENTITY, Vector3(-0.12, 0.45, 0)))
	st.append_from(_sphere_mesh(0.15), 0, Transform3D(Basis.IDENTITY, Vector3(0, 1.72, 0)))
	st.append_from(_box_mesh(Vector3(0.08, 0.12, 0.7)), 0, Transform3D(Basis.IDENTITY, Vector3(0.16, 1.25, -0.4)))
	st.generate_normals()
	lod = MeshInstance3D.new()
	lod.mesh = st.commit()
	lod.material_override = _mat(uniform, 0.95, 0.0, 0.2)
	lod.layers = 1 | 8
	lod.visibility_range_begin = DETAIL_RANGE
	lod.visibility_range_end = FAR_RANGE
	add_child(lod)


# بندقية في إيد الموديل الحقيقي: عظمة اليد اليمنى هي نقطة التعليق
func _attach_hand_gun():
	if skel == null:
		print("TP_GUN no skeleton")
		return
	var hand := ""
	# 26-12 (كادر k_gun): أسماء الريج العسكري Bip01 — القايمة دي مكانتش فيها اسمه،
	# فـgun_bone كان -١ والسلاح بيتحط على الصدر مش على اليد.
	for nm in ["hand_r", "mixamorig_RightHand", "mixamorig:RightHand", "RightHand", "Bip01 R Hand", "Bip01:R Hand"]:
		if bone.has(nm):
			hand = nm
			break
	if hand == "":
		print("TP_GUN no hand bone, bones=", bone.size())
		return
	gun_bone = bone[hand]
	gun = Node3D.new()
	gun.name = "GunPivot"
	add_child(gun)
	real_gun = _make_real_gun(gun, "ar")
	muzzle = _pivot(gun, Vector3(0, 0.02, -0.6))
	call_deferred("_report_gun", hand)


# 26-12 (GUNLOAD FAIL ×٣٤): "AR_m4" مش موجود في models/guns — الموجود Rifle.glb.
# القايمة بقت على أسماء الملفات الحقيقية (ls models/guns: Pistol · Rifle · P90 · Revolver · Shotgun · SniperRifle).
const GUN_FILES = {"ar": "Rifle", "smg": "P90", "pistol": "Pistol", "sniper": "SniperRifle", "shotgun": "Shotgun", "revolver": "Revolver"}
# الطول المستهدف لكل نوع قبل المقياس العام ٠٫٦٧٨ ⇒ في العالم: كاربين ٤٩سم، مسدس ٢٢سم، قناصة ٦٤سم
const GUN_LEN = {"ar": 0.72, "smg": 0.52, "pistol": 0.32, "sniper": 0.95, "shotgun": 0.80, "lmg": 0.85}


# بندقية حقيقية تحت الـpivot بدل الصناديق: نقيس صندوق الرسم، نظبط الطول لـ0.72 م،
# ونلفّها بحيث الماسورة على -Z (نفس اتجاه الرمي).
func _make_real_gun(pivot: Node3D, kind: String) -> bool:
	var fname: String = GUN_FILES.get(kind, "Rifle")
	var path := "res://models/guns/%s.glb" % fname
	# 22-12: أسلحة Polyy (CC0) في إيد الشخصية
	if not OS.get_cmdline_user_args().has("--oldguns") and POLYY_GUNS.has(kind):
		var pp2 := "res://models/guns_polyy/full/%s.glb" % String(POLYY_GUNS[kind])
		if ResourceLoader.exists(pp2):
			path = pp2
			fname = String(POLYY_GUNS[kind])
	# 24-12 (main ١:٥١، بناء vc93): في اللعبة الـGLB مش بيوصل كمورد مُصدَّر، فـ
	# ResourceLoader.exists بيرجع false والسلاح بيطلع صفر ميش (GUNMESH_TOTAL=0) ومفيش
	# سطر GUNLOAD أصلًا. المسار بقى: استيراد → قراءة مباشرة من القرص بـGLTFDocument →
	# شكل بديل، وكل محاولة بتطبع سطرها.
	var gm: Node = null
	var _via := "import"
	var _res_exists := ResourceLoader.exists(path)
	var _file_exists := FileAccess.file_exists(path)
	if _res_exists and not OS.get_cmdline_user_args().has("--gunraw"):
		var _res = load(path)
		if _res != null:
			gm = _res.instantiate()
		if gm != null and (gm as Node).find_children("*", "MeshInstance3D", true, false).size() == 0:
			gm = null
	if gm == null:
		var _direct: Node3D = _load_gltf_direct(path)
		if _direct != null:
			gm = _direct
			_via = "gltf_direct"
	if gm == null:
		print("GUNLOAD FAIL path=", path, " res_exists=", _res_exists, " file_exists=", _file_exists)
		return false
	print("GUNLOAD path=", path, " via=", _via, " meshes=", (gm as Node).find_children("*", "MeshInstance3D", true, false).size())
	var holder := Node3D.new()
	holder.name = "RealGun"
	holder.add_child(gm)
	pivot.add_child(holder)
	# القياس في فضاء الـholder — بيدخل أي scale جوه الموديل نفسه (ده اللي كان بيخلي السلاح ٠٫٢٧ م في الكادر)
	var box := _gun_box(gm, holder)
	var size := box.size
	var longest: float = maxf(size.x, maxf(size.y, size.z))
	if longest <= 0.001:
		return false
	# 24-12 (main ٢:٣٣): الطول كان مثبّت ٠٫٧٢ لكل الأسلحة، فالمسدس طلع ٤٩ سم
	# (ضخم جنب الإيد). الطول بقى لكل نوع من جدول، وبعد المقياس العام ٠٫٦٧٨.
	var target_len: float = float(GUN_LEN.get(kind, 0.72))
	var sc := target_len / longest
	holder.scale = Vector3.ONE * sc
	gm.position = -box.get_center()
	var axis := 2
	if size.x >= size.y and size.x >= size.z:
		axis = 0
	elif size.y >= size.x and size.y >= size.z:
		axis = 1
	if axis == 0:
		holder.rotation_degrees = Vector3(0, 90, 0)
	elif axis == 1:
		holder.rotation_degrees = Vector3(90, 0, 0)
	print("TP_GUN ", kind, " size=", size, " longest=", snappedf(longest, 0.01), " scale=", snappedf(sc, 0.001), " axis=", axis, " -> len=", snappedf(longest * sc, 0.01))
	# 26-12 (main ١:٥٠ م): القياس فوق في فضاء الهولدر مبيشوفش مقياس جذر الريج (٠٫٠١)،
	# فالسلاح كان طوله في العالم ١ سم وبالتالي مش باين. القياس في العالم هو الصح.
	# ودوران القبضة (0,90,90) مقاس من ٧ إعدادات: الماسورة أفقية لقدام والمقبض في الكف.
	# 26-12 (كادر h_walk): التكبير على الموديل نفسه (gm) كان بيبعد الميش عن محور السلاح
	# (الميش طلع ٠٫٥٣ م فوق المحور). التكبير على الهولدر بيكبّر الإزاحة مع الهندسة،
	# فالتوسيط يفضل صح.
	# 26-12: الـglb مفيهوش صور ولا تكسترات خالص (فحص GLB JSON: images=0 textures=0)،
	# ألوانه baseColorFactor بأسماء أسطح: Black · Metal · Wood · Magazine · Bullet*.
	# اللي كان بيطلع أبيض = المادة مش واصلة للسطح. بنحط مادة لكل سطح بلون اسمه.
	var _parts := {
		"metal": Color(0.20, 0.21, 0.23), "black": Color(0.09, 0.09, 0.10),
		"wood": Color(0.34, 0.21, 0.11), "magazine": Color(0.14, 0.15, 0.16),
		"bulletyellow": Color(0.72, 0.62, 0.24), "bulletorange": Color(0.68, 0.34, 0.14),
		"muzzle": Color(0.12, 0.12, 0.13),
	}
	var _nmat := 0
	var _names := []
	for _mi in gm.find_children("*", "MeshInstance3D", true, false):
		var _m3 := _mi as MeshInstance3D
		if _m3 == null or _m3.mesh == null:
			continue
		for _si in _m3.mesh.get_surface_count():
			var _src = _m3.mesh.surface_get_material(_si)
			var _nm := String(_src.resource_name).to_lower() if _src != null else ""
			_names.append(_nm)
			# 26-12: لو السطح عنده تكسترة أصلية من الملف — منلمسوش. المادة المسطحة
			# للحالات اللي الملف فيها ألوان بس (زي Rifle.glb: images=0 textures=0).
			if _src is BaseMaterial3D and (_src as BaseMaterial3D).albedo_texture != null:
				continue
			var _mat := StandardMaterial3D.new()
			_mat.albedo_color = _parts.get(_nm, Color(0.20, 0.21, 0.22))
			_mat.metallic = 0.65
			_mat.roughness = 0.45
			_m3.set_surface_override_material(_si, _mat)
			_nmat += 1
	print("GUNMAT kind=", kind, " surfaces=", _nmat, " names=", _names)
	holder.rotation_degrees = PM.GUN_GRIP_ROT_DEG
	var _fit: Dictionary = PM.fit_gun_world(holder, 1.85, 0.40, target_len)
	print("GUNFIT kind=", kind, " len_before_m=", snappedf(float(_fit["len_before_m"]), 0.001),
		" scale=", snappedf(float(_fit["scale_applied"]), 0.01), " len_after_m=", snappedf(float(_fit["len_after_m"]), 0.01),
		" grip_rot=", PM.GUN_GRIP_ROT_DEG)
	return true


# صندوق مجسم في فضاء عقدة معينة (بيدخل أي scale/دوران جوه الموديل)
func _gun_box(root: Node3D, space: Node3D) -> AABB:
	var inv: Transform3D = space.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (inv * mi.global_transform) * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	return box


# بوز حمل البندقية: إيد يمين على المسدس، شمال على المقدمة، والماسورة لقدام
var _ik_ra := -1
var _ik_rf := -1
var _ik_qr_arm := Quaternion()
var _ik_qr_fore := Quaternion()
var _ik_la := -1
var _ik_lf := -1
var _ik_q_arm := Quaternion()
var _ik_q_fore := Quaternion()
var _ik_ready := false
static var _ik_printed := false
static var _ik_printed2 := false


const CHEST_TWIST := 20.0


# 23-12: أسماء العظام في الريج مش mixamorig — بنلاقيها من السكلتون نفسه
var _arm_idx := {}

var _dbg_arm := 0
var _fore_idx := {}

# 23-12: تدوير العضد بالزاوية اللي بتوصل الاتجاه الحالي (كتف→كوع) لاتجاه «لتحت»
# — محسوبة في فضاء الهيكل، مش محور مُخمَّن، فمش بتعتمد على أسماء/محاور العظام.
func _aim_arm_down(sk: Skeleton3D, up_i: int, lo_i: int, side: float) -> void:
	var g_up := sk.get_bone_global_pose(up_i)
	var g_lo := sk.get_bone_global_pose(lo_i)
	var cur := (g_lo.origin - g_up.origin)
	if cur.length() < 0.001:
		return
	cur = cur.normalized()
	# ARMS_DOWN_DEG = زاوية نزول الدراع من الأفق (٤٢٫٤° قرار main) — الهدف اتجاه
	# على ٤٢٫٤° تحت الأفقي، يعني ٤٧٫٦° من العمودي.
	var tgt := Vector3(sin(deg_to_rad(ARMS_DOWN_DEG)) * side, -cos(deg_to_rad(ARMS_DOWN_DEG)), 0.0).normalized()
	var q := Quaternion(cur, tgt)
	var cur_rot := g_up.basis.get_rotation_quaternion()
	var par_rot := cur_rot * sk.get_bone_pose_rotation(up_i).inverse()
	sk.set_bone_pose_rotation(up_i, par_rot.inverse() * q * cur_rot)

var _hand_idx := {}
func _aim_dir(sk: Skeleton3D, up_i: int, lo_i: int, target: Vector3) -> void:
	var g_up := sk.get_bone_global_pose(up_i)
	var g_lo := sk.get_bone_global_pose(lo_i)
	var cur := (g_lo.origin - g_up.origin)
	if cur.length() < 0.001:
		return
	var q := Quaternion(cur.normalized(), target.normalized())
	var cur_rot := g_up.basis.get_rotation_quaternion()
	var par_rot := cur_rot * sk.get_bone_pose_rotation(up_i).inverse()
	sk.set_bone_pose_rotation(up_i, par_rot.inverse() * q * cur_rot)

# 26-12 (main ٢:١١ م): الشخصية هتتغير، فممنوع نثبت اسم عظمة بالحرف.
# بنقارن الاسم بعد تطبيع: شيل ":" و"_" و"-" والمسافات وحوّل لحروف صغيرة،
# وبعدين ندوّر على "hand" + علامة الناحية (r/right · l/left).
# الريج الحالي: Bip01 R Hand ⇒ "bip01rhand". الريج الجاي: mixamorig:RightHand ⇒ "mixamorigrighthand".
# ── 27-12 (main): مفتاح الريج ─────────────────────────────────────────────
# سطر واحد يختار الهيكل. "ual" = Universal Animation Library (65 عظمة)،
# "rocketbox" = الهيكل العسكري القديم (82 عظمة). القديم متحوّل مش متشال:
# كل موضع بيحمل الاسمين (والاسم mixamorig القديم كمان)، والاختيار من هنا.
const HUMAN_RIG := "ual"

# مسافة تعديل بسيطة — بس عشان لما عظمة تغيب نطبع أقرب عظمة موجودة بالاسم.
static func _lev(a: String, b: String) -> int:
	var la := a.length()
	var lb := b.length()
	if la == 0: return lb
	if lb == 0: return la
	var prev: Array = []
	for j in range(lb + 1): prev.append(j)
	for i in range(1, la + 1):
		var cur: Array = [i]
		for j in range(1, lb + 1):
			var cost := 0 if a[i - 1] == b[j - 1] else 1
			cur.append(min(min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost))
		prev = cur
	return int(prev[lb])

# نفس جدول _bone3 بس بيرجّع الاسم (للمواضع اللي بتبحث بالاسم مش بالفهرس).
static func _bone_name3(ual_nm: String, rb_nm: String, mix_nm: String) -> String:
	return ual_nm if HUMAN_RIG == "ual" else rb_nm

static func _nearest_bone(sk: Skeleton3D, nm: String) -> String:
	if sk == null: return "<no skeleton>"
	var t := _norm_bone(nm)
	var best := ""
	var bd := 999
	for i in sk.get_bone_count():
		var cand := String(sk.get_bone_name(i))
		var d := _lev(t, _norm_bone(cand))
		if d < bd:
			bd = d
			best = cand
	return "%s (dist %d)" % [best, bd]

# جدول الأسماء: ual · rocketbox · mixamorig. بندوّر بالترتيب حسب المفتاح،
# والاسم اللي ملقيناهش بيطبع نفسه + أقرب عظمة موجودة. مفيش -1 بيسكت.
static func _bone3(sk: Skeleton3D, ual_nm: String, rb_nm: String, mix_nm: String) -> int:
	if sk == null:
		print("BONE_MISS rig=", HUMAN_RIG, " skeleton=null ual=", ual_nm, " rb=", rb_nm)
		return -1
	var order: Array = [ual_nm, rb_nm, mix_nm] if HUMAN_RIG == "ual" else [rb_nm, ual_nm, mix_nm]
	for nm in order:
		var i: int = sk.find_bone(String(nm))
		if i >= 0:
			return i
	print("BONE_MISS rig=", HUMAN_RIG, " wanted=", order[0], " nearest=", _nearest_bone(sk, String(order[0])), " tried=", order)
	return -1

static func _norm_bone(nm: String) -> String:
	return nm.to_lower().replace(":", "").replace("_", "").replace("-", "").replace(" ", "")


# هل الاسم ده عظمة يد للناحية المطلوبة؟ (بعد التطبيع)
# بيغطي: Bip01 R Hand · mixamorig:RightHand · mixamorig_RightHand · RightHand · hand_r
static func _side_ok(nm: String, want_r: bool) -> bool:
	var n := _norm_bone(nm)
	if not n.contains("hand"):
		return false
	var is_r := n.contains("rhand") or n.contains("righthand") or n.ends_with("handr")
	var is_l := n.contains("lhand") or n.contains("lefthand") or n.ends_with("handl")
	return is_r if want_r else is_l


func _hand_bone(sk: Skeleton3D, side: String) -> int:
	if sk == null:
		return -1
	if _hand_idx.has(side):
		return int(_hand_idx[side])
	var want_r := side.to_lower().begins_with("r")
	var found := -1
	for i in sk.get_bone_count():
		if _side_ok(sk.get_bone_name(i), want_r):
			found = i
			print("HAND_BONE ", side, "=", sk.get_bone_name(i), " idx=", i, " norm=", _norm_bone(sk.get_bone_name(i)))
			break
	if found < 0:
		var names := []
		for i in mini(30, sk.get_bone_count()):
			names.append(sk.get_bone_name(i))
		print("HAND_BONE ", side, "=NOTFOUND bones_first30=", names)
	_hand_idx[side] = found
	return found

func _arm_angle(sk: Skeleton3D, up_i: int, lo_i: int) -> float:
	var a := (sk.global_transform * sk.get_bone_global_pose(up_i)).origin
	var b := (sk.global_transform * sk.get_bone_global_pose(lo_i)).origin
	var d := (b - a)
	if d.length() < 0.001:
		return -1.0
	return snappedf(rad_to_deg(d.normalized().angle_to(Vector3.DOWN)), 0.1)

func _fore_bone(sk: Skeleton3D, side: String) -> int:
	if _fore_idx.has(side):
		return int(_fore_idx[side])
	var found := -1
	var side_ok_s := " " + side.substr(0, 1).to_lower() + " "
	for i in sk.get_bone_count():
		var low := sk.get_bone_name(i).to_lower()
		if (low.contains("forearm") or low.contains("lowerarm")) and (low.contains(side.to_lower()) or low.contains(side_ok_s)):
			found = i
			print("FORE_BONE ", side, "=", sk.get_bone_name(i), " idx=", i)
			break
	_fore_idx[side] = found
	return found

# 23-12 (main ١٠:٤٩): مسار ٢ — قبض السلاح من كليب جاهز بدل تلف الصوابع بالكود.
# المصدر: Universal Animation Library (Quaternius، CC0 1.0) — rigged_waistcoat.glb،
# كليب Pistol_Idle_Loop. الريتارجت: لكل عظمة، بناخد فرق الدوران عن الريست من
# هيكل المصدر ونحطه على ريست هيكلنا (مش نسخ دوران مباشر — الريستين مختلفين).
const UAL_PATH := "res://models/char/ual/rigged_waistcoat.glb"
const UAL_CLIP := "Pistol_Idle_Loop"
const UAL_T := 0.30
const UAL_ENABLED := false
var _ual_root: Node3D = null
var _ual_skel: Skeleton3D = null
var _ual_ap: AnimationPlayer = null
var _ual_pairs: Array = []
var _ual_ready := false
var _ual_printed := false
# 29-12: نسخة واحدة مشتركة من السترة/الهيكل لكل المقاتلين — كانت بتتحمّل ٣٠ مرة.
static var _ual_shared_ready := false
static var _ual_shared_root: Node3D = null
static var _ual_shared_skel: Skeleton3D = null
static var _ual_shared_ap: AnimationPlayer = null


func _ual_prepare() -> bool:
	if _ual_ready:
		return _ual_skel != null
	_ual_ready = true
	# 29-12 (main): الريتارجت مش لاقي ولا عظم متطابق مع هيكل شخصياتنا (mixamorig_*)
	# فالملف بيتحمّل وبياخد ذاكرة وبيعمل صفر. اتقفل — والملف نفسه مكانه في المستودع.
	if not UAL_ENABLED:
		if not _ual_printed:
			_ual_printed = true
			print("UAL disabled: no bone match")
		return false
	if _ual_shared_ready:
		_ual_root = _ual_shared_root
		_ual_skel = _ual_shared_skel
		_ual_ap = _ual_shared_ap
		return _ual_skel != null
	_ual_shared_ready = true
	if not ResourceLoader.exists(UAL_PATH):
		print("UAL missing path=", UAL_PATH)
		return false
	var ps: PackedScene = load(UAL_PATH)
	if ps == null:
		print("UAL load failed")
		return false
	_ual_root = ps.instantiate()
	# بتتحط في جذر الشجرة مرة واحدة، مش تحت كل مقاتل
	var _tree := Engine.get_main_loop() as SceneTree
	if _tree != null:
		_tree.root.add_child(_ual_root)
	else:
		add_child(_ual_root)
	_ual_root.visible = false
	_ual_shared_root = _ual_root
	_ual_skel = _ual_root.find_child("Skeleton3D", true, false)
	if _ual_skel == null:
		for c in _ual_root.find_children("*", "Skeleton3D", true, false):
			_ual_skel = c
			break
	_ual_ap = _ual_root.find_child("AnimationPlayer", true, false)
	if _ual_ap == null:
		for c in _ual_root.find_children("*", "AnimationPlayer", true, false):
			_ual_ap = c
			break
	if _ual_skel == null or _ual_ap == null:
		print("UAL missing skel/ap")
		return false
	var _names: PackedStringArray = _ual_ap.get_animation_list()
	print("UAL anims n=", _names.size(), " first=", Array(_names).slice(0, 8))
	var _clip := ""
	if _ual_ap.has_animation(UAL_CLIP):
		_clip = UAL_CLIP
	else:
		for nm in _names:
			var low := String(nm).to_lower()
			if low.contains("pistol") and low.contains("idle"):
				_clip = String(nm)
				break
		if _clip == "":
			for nm in _names:
				if String(nm).to_lower().contains("pistol"):
					_clip = String(nm)
					break
	if _clip == "":
		print("UAL clip missing: ", UAL_CLIP)
		return false
	print("UAL using clip=", _clip)
	_ual_ap.play(_clip)
	_ual_ap.seek(UAL_T, true)
	var pairs := [
		["Bip01 R Clavicle", "DEF-shoulder.R"],
		["Bip01 R UpperArm", "DEF-upper_arm.R"],
		["Bip01 R Forearm", "DEF-forearm.R"],
		["Bip01 R Hand", "DEF-hand.R"],
	]
	_ual_pairs.clear()
	for pr in pairs:
		var mi: int = skel.find_bone(String(pr[0]))
		var ui: int = _ual_skel.find_bone(String(pr[1]))
		if mi >= 0 and ui >= 0:
			_ual_pairs.append([mi, ui])
	_ual_shared_skel = _ual_skel
	_ual_shared_ap = _ual_ap
	print("UAL ready pairs=", _ual_pairs.size(), " of ", pairs.size(), " clip=", UAL_CLIP, " t=", UAL_T, " shared=", _ual_shared_skel != null)
	return _ual_pairs.size() > 0


func _ual_arm_pose() -> void:
	if not _ual_prepare():
		return
	for pr in _ual_pairs:
		var mi: int = pr[0]
		var ui: int = pr[1]
		var u_rest: Quaternion = _ual_skel.get_bone_global_rest(ui).basis.get_rotation_quaternion()
		var u_now: Quaternion = _ual_skel.get_bone_global_pose(ui).basis.get_rotation_quaternion()
		var m_rest: Quaternion = skel.get_bone_global_rest(mi).basis.get_rotation_quaternion()
		var want: Quaternion = u_now * u_rest.inverse() * m_rest
		var par: int = skel.get_bone_parent(mi)
		var par_q: Quaternion = Quaternion.IDENTITY
		if par >= 0:
			par_q = skel.get_bone_global_pose(par).basis.get_rotation_quaternion()
		skel.set_bone_pose_rotation(mi, par_q.inverse() * want)
	if OS.get_cmdline_user_args().has("--fingerprobe") and not bool(get_meta("fp_done", false)):
		set_meta("fp_done", true)
		var hi2: int = _bone3(skel, "hand_r", "Bip01 R Hand", "mixamorig_RightHand")
		var tip_i: int = skel.find_bone("Bip01 R Finger12")
		var f0: int = skel.find_bone("Bip01 R Finger1")
		var f1: int = skel.find_bone("Bip01 R Finger11")
		if hi2 >= 0 and tip_i >= 0 and f0 >= 0 and f1 >= 0:
			var palm: Vector3 = (skel.global_transform * skel.get_bone_global_pose(hi2)).origin
			var base_tip: Vector3 = (skel.global_transform * skel.get_bone_global_pose(tip_i)).origin
			print("FINGPROBE palm=", palm, " rest_tip=", base_tip, " rest_dist=", base_tip.distance_to(palm))
			var r0: Quaternion = skel.get_bone_pose_rotation(f0)
			var r1: Quaternion = skel.get_bone_pose_rotation(f1)
			for ax in [Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,0,1), Vector3(0,0,-1), Vector3(0,1,0), Vector3(0,-1,0)]:
				skel.set_bone_pose_rotation(f0, r0 * Quaternion(ax, deg_to_rad(55.0)))
				skel.set_bone_pose_rotation(f1, r1 * Quaternion(ax, deg_to_rad(55.0)))
				var t2: Vector3 = (skel.global_transform * skel.get_bone_global_pose(tip_i)).origin
				print("FINGPROBE axis=", ax, " dist=", snappedf(t2.distance_to(palm), 0.001), " tip=", t2.snapped(Vector3(0.001,0.001,0.001)))
			skel.set_bone_pose_rotation(f0, r0)
			skel.set_bone_pose_rotation(f1, r1)
	if not _ual_printed:
		_ual_printed = true
		var hi: int = _bone3(skel, "hand_r", "Bip01 R Hand", "mixamorig_RightHand")
		if hi >= 0:
			print("UAL applied hand_world=", (skel.global_transform * skel.get_bone_global_pose(hi)).origin)


var _grip_fixed := false
# 23-12 (main ١٢:٣٦): الإيد الشمال على الـhandguard — نفس طريقة الحساب:
# مركز صندوق الحاضن في الموديل بيتحسب من الفيرتكسات، ومركز راحة الكف الشمال
# بيتحط عليه بـIK على عظمتين (عضد + ساعد)، وبعدها الصوابع تتقفل بنفس زوايا اليمين.
var _hg_cache := Vector3.ZERO
var _hg_cached := false
func _gun_handguard_local(root: Node3D) -> Vector3:
	if _hg_cached:
		return _hg_cache
	var pts: Array = []
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		var rel: Transform3D = root.global_transform.affine_inverse() * (mi as Node3D).global_transform
		for si in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(si)
			for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				pts.append(rel * v)
	if pts.is_empty():
		return Vector3.ZERO
	var zmin := 1e9
	var zmax := -1e9
	for p in pts:
		zmin = minf(zmin, (p as Vector3).z)
		zmax = maxf(zmax, (p as Vector3).z)
	var L: float = zmax - zmin
	if L < 0.01:
		return Vector3.ZERO
	# محور الماسورة: متوسط ارتفاع الفيرتكسات في أول ٨٪ من طول السلاح (الفوهة)
	var ysum := 0.0
	var yn := 0
	for p in pts:
		if (p as Vector3).z <= zmin + 0.08 * L:
			ysum += (p as Vector3).y
			yn += 1
	var y0: float = ysum / float(maxi(yn, 1))
	# صندوق الحاضن: الشريحة اللي بين ١٨٪ و٤٢٪ من الطول، والجزء اللي تحت محور الماسورة
	var gmin := Vector3(1e9, 1e9, 1e9)
	var gmax := Vector3(-1e9, -1e9, -1e9)
	var n := 0
	for p in pts:
		var q: Vector3 = p
		if q.z >= zmin + 0.18 * L and q.z <= zmin + 0.42 * L and q.y <= y0:
			gmin = Vector3(minf(gmin.x, q.x), minf(gmin.y, q.y), minf(gmin.z, q.z))
			gmax = Vector3(maxf(gmax.x, q.x), maxf(gmax.y, q.y), maxf(gmax.z, q.z))
			n += 1
	if n < 8:
		return Vector3.ZERO
	_hg_cache = (gmin + gmax) * 0.5
	_hg_cached = true
	print("HG_LOCAL n=", n, " zmin=", snappedf(zmin, 0.001), " zmax=", snappedf(zmax, 0.001), " barrel_y=", snappedf(y0, 0.001), " center=", _hg_cache)
	return _hg_cache


func _rot_bone_world(sk: Skeleton3D, b: int, q: Quaternion) -> void:
	# دوران عالمي على عظمة: R_new = M^-1 * Q * M * R  حيث M = G_global * R^-1
	var gb2: Basis = sk.get_bone_global_pose(b).basis
	var rb: Quaternion = sk.get_bone_pose_rotation(b)
	var m: Basis = gb2 * Basis(rb).inverse()
	var nb: Basis = m.inverse() * Basis(q) * m * Basis(rb)
	sk.set_bone_pose_rotation(b, nb.get_rotation_quaternion())
	# 23-12 (main ١٢:٤٢): من غير التحديث ده get_bone_global_pose بيرجّع تحويلات قديمة
	# والعظام التانية بتتحسب على بوز قبل الدوران — عشان كده الـIK قرّب ١٢ سم بس.
	sk.force_update_all_bone_transforms()


func _two_bone_ik(sk: Skeleton3D, b0: int, b1: int, b2: int, target_world: Vector3) -> void:
	var tw: Vector3 = sk.global_transform.affine_inverse() * target_world
	for it in 4:
		var e: Vector3 = sk.get_bone_global_pose(b1).origin
		var h: Vector3 = sk.get_bone_global_pose(b2).origin
		var d1: Vector3 = tw - e
		var c1: Vector3 = h - e
		if d1.length() > 0.0001 and c1.length() > 0.0001:
			_rot_bone_world(sk, b1, Quaternion(c1.normalized(), d1.normalized()))
		var s2: Vector3 = sk.get_bone_global_pose(b0).origin
		var e2: Vector3 = sk.get_bone_global_pose(b1).origin
		var d0: Vector3 = tw - s2
		var c0: Vector3 = e2 - s2
		if d0.length() > 0.0001 and c0.length() > 0.0001:
			_rot_bone_world(sk, b0, Quaternion(c0.normalized(), d0.normalized()))


func _curl_left() -> void:
	for f in range(0, 5):
		for seg in [0, 1, 2]:
			var bn := "Bip01 L Finger%d" % f
			if seg == 1:
				bn = "Bip01 L Finger%d1" % f
			elif seg == 2:
				bn = "Bip01 L Finger%d2" % f
			var bi: int = skel.find_bone(bn)
			if bi < 0:
				continue
			var ang: float = 0.0
			if f == 0:
				ang = -18.0 if seg == 0 else (-30.0 if seg == 1 else -22.0)
			else:
				ang = -55.0 if seg == 0 else (-68.0 if seg == 1 else -40.0)
			skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi) * Quaternion(Vector3(0, 0, -1), deg_to_rad(ang)))


func _left_hand_hold(gun_node: Node3D) -> void:
	if not OS.get_cmdline_user_args().has("--lhand"):
		return
	if skel == null or gun_node == null:
		return
	var b0: int = _bone3(skel, "upperarm_l", "Bip01 L UpperArm", "mixamorig_LeftArm")
	var b1: int = _bone3(skel, "lowerarm_l", "Bip01 L Forearm", "mixamorig_LeftForeArm")
	var b2: int = _bone3(skel, "hand_l", "Bip01 L Hand", "mixamorig_LeftHand")
	var f1: int = skel.find_bone("Bip01 L Finger11")
	if b0 < 0 or b1 < 0 or b2 < 0:
		return
	var hg: Vector3 = _gun_handguard_local(gun_node)
	if hg == Vector3.ZERO:
		return
	var target: Vector3 = gun_node.global_transform * hg
	var _d_before := -1.0
	if not get_meta("lhand_dbg", false):
		var _w: Vector3 = (skel.global_transform * skel.get_bone_global_pose(b2)).origin
		var _p: Vector3 = _w
		if f1 >= 0:
			_p = (_w + (skel.global_transform * skel.get_bone_global_pose(f1)).origin) * 0.5
		_d_before = _p.distance_to(target) * 100.0
	# تصحيح: الهدف هو مركز الراحة مش الرسغ — نقيس الفرق ونزح الهدف مرتين
	var t: Vector3 = target
	for it2 in 2:
		_two_bone_ik(skel, b0, b1, b2, t)
		var w2: Vector3 = (skel.global_transform * skel.get_bone_global_pose(b2)).origin
		var p2: Vector3 = w2
		if f1 >= 0:
			p2 = (w2 + (skel.global_transform * skel.get_bone_global_pose(f1)).origin) * 0.5
		t += target - p2
	_curl_left()
	if _d_before >= 0.0:
		set_meta("lhand_dbg", true)
		var w3: Vector3 = (skel.global_transform * skel.get_bone_global_pose(b2)).origin
		var p3: Vector3 = w3
		if f1 >= 0:
			p3 = (w3 + (skel.global_transform * skel.get_bone_global_pose(f1)).origin) * 0.5
		print("LHAND target=", target, " palm_before_cm=", snappedf(_d_before, 0.1), " palm_after_cm=", snappedf(p3.distance_to(target) * 100.0, 0.1))


var _fc_n := 0
# 24-12 (main ٢:٥٩): السلاح مربوط بعظمة الإيد بـBoneAttachment3D — إزاحة محلية ثابتة،
# مش حساب كل فريم.
var _gun_attach: BoneAttachment3D = null
# 24-12 (main ٤:٠٣): الثابت (9.144, 4.263, 0.069) اتجرب في اللعب العادي وطلع فرق
# ٧٦٫١ بكسل — مش بينتقل بين الفريمات (المرجع بيتحرك مع أنيميشن الصوابع).
# رجعنا لصفر: الحلقة البكسلية هي اللي بتحسبه وقت التصوير.
var _grip_offset_cm := Vector3.ZERO
var _sweep_rot := Basis.IDENTITY
# 24-12 (main ٤:٠٣): ربط صلب — تحويل ثابت في مساحة عظمة الإيد.
# 24-12 (main ٤:٠٣): التحويل المقاس — السلاح مربوط بعظمة الإيد بتحويل ثابت.
# اتقاس على الفريم اللي كان فيه الفرق ٠٫٢ بكسل، واتأكد بعد ٣ فريمات من الأنيميشن
# الطبيعي إن الفرق فضل ٠٫٢ بكسل (مفيش تصحيح). مقياس العظمة محفوظ بـaffine_inverse.
var _gun_local_fixed := Transform3D(
	Basis(Vector3(-17.57026, 30.8337, -57.77036), Vector3(-8.641748, 58.19884, 33.69068),
		Vector3(64.91111, 16.09424, -11.15208)),
	Vector3(4.728516, 12.99219, 6.071289))
# 24-12 (main ٤:٠٦): الثابت المطبوع (Basis(X,Y,Z)) مش بيعيد إنتاج نفس النتيجة لما
# يتحط في الكود: الفرق رجع ٧٦٫٦ بكسل. أغلب الظن إن print الـBasis بيطبع صفوف
# والـconstructor بياخد أعمدة (أو العكس). لازم أطبعه عنصر بعنصر (x.x,x.y,x.z...)
# وأثبّته تاني. لحد ساعتها القفل شغال وقت الرَن بس (Q5: ٠٫٢ بكسل بعد ٣ فريمات).
var _gun_fixed_on := false
# 24-12 (main ٤:٥٠): التحويل المحلي بيتحسب **مرة واحدة** من نفس حسابات الربط اللي
# طلعت ٠٫٢ بكسل، وبعد كده السلاح بيتبع العظمة بيه. مفيش رقم مدفون في الملف.
var _gun_local_live := Transform3D()
var _gun_local_live_valid := false
var _gun_local_loaded := false
# ===== 24-12 (main ٤:٣٥) بند ١٢: أنيميشن السلاح — ٦ حركات بأرقام محددة =====
var _ga_t := 0.0
var _ga_last_pos := Vector3.ZERO
var _ga_recoil_t := -1.0
var _ga_reload_t := -1.0
var _ga_equip_t := -1.0
var _ga_ads := 0.0
var _ga_ads_on := false
var _ga_last := {"idle_deg": 0.0, "bob_deg": 0.0, "recoil_cm": 0.0, "reload_cm": 0.0, "ads": 0.0, "equip_cm": 0.0}

func gun_recoil() -> void:
	_ga_recoil_t = 0.0

func gun_reload() -> void:
	_ga_reload_t = 0.0

func gun_equip() -> void:
	_ga_equip_t = 0.0

func gun_ads(on: bool) -> void:
	_ga_ads_on = on

# ترجع (موضع، دوران) محليين على السلاح نفسه — اليد ثابتة والسلاح بيتحرك.
func _gun_anim(delta: float) -> Array:
	_ga_t += delta
	var off := Vector3.ZERO
	var rot := Vector3.ZERO
	# ١) تنفّس: ±١٫٥° على Y بدورة ٣ ث
	var _idle := deg_to_rad(1.5) * sin(TAU * _ga_t / 3.0)
	rot.y += _idle
	_ga_last["idle_deg"] = snappedf(rad_to_deg(_idle), 0.01)
	# ٢) مشي: ±٢° عمودي، خطوة ٠٫٥ ث مشي و٠٫٣٥ جري، وبيقف عند سرعة صفر
	# سرعة الريج نفسه (مفيش مرجع لـbody هنا): مسافة الإزاحة ÷ الزمن
	var _spd := 0.0
	if _ga_last_pos != Vector3.ZERO and delta > 0.0001:
		var _d2: Vector3 = global_position - _ga_last_pos
		_spd = Vector2(_d2.x, _d2.z).length() / delta
	_ga_last_pos = global_position
	var _bob := 0.0
	if _spd > 0.1:
		var _step: float = 0.35 if _spd > 4.0 else 0.5
		_bob = deg_to_rad(2.0) * sin(TAU * _ga_t / _step)
	rot.x += _bob
	_ga_last["bob_deg"] = snappedf(rad_to_deg(_bob), 0.01)
	# ٣) إطلاق: ٢٫٥ سم للخلف + ٤° رفع، رجوع في ١٢٠ مللي
	if _ga_recoil_t >= 0.0:
		_ga_recoil_t += delta
		var _k: float = clampf(1.0 - _ga_recoil_t / 0.12, 0.0, 1.0)
		off.z += 0.025 * _k
		rot.x -= deg_to_rad(4.0) * _k
		_ga_last["recoil_cm"] = snappedf(off.z * 100.0, 0.01)
		if _ga_recoil_t >= 0.12:
			_ga_recoil_t = -1.0
			_ga_last["recoil_cm"] = 0.0
	# ٤) تلقيم: ١٥ سم تحت + ٢٥° لف، ١٫٢ ث، ويرجع لنفس المكان
	if _ga_reload_t >= 0.0:
		_ga_reload_t += delta
		var _p: float = clampf(_ga_reload_t / 1.2, 0.0, 1.0)
		var _e: float = sin(_p * PI)
		off.y -= 0.15 * _e
		rot.z += deg_to_rad(25.0) * _e
		_ga_last["reload_cm"] = snappedf(off.y * 100.0, 0.01)
		if _ga_reload_t >= 1.2:
			_ga_reload_t = -1.0
			_ga_last["reload_cm"] = 0.0
	# ٥) تصويب: للنص في ١٨٠ مللي (الـFOV بيتظبط في main.gd)
	var _at: float = 1.0 if _ga_ads_on else 0.0
	_ga_ads = move_toward(_ga_ads, _at, delta / 0.18)
	off += Vector3(-0.05, 0.02, 0.06) * _ga_ads
	_ga_last["ads"] = snappedf(_ga_ads, 0.001)
	# ٦) تجهيز: من تحت الشاشة في ٣٠٠ مللي
	if _ga_equip_t >= 0.0:
		_ga_equip_t += delta
		var _q: float = clampf(_ga_equip_t / 0.3, 0.0, 1.0)
		off.y -= 0.35 * (1.0 - _q)
		_ga_last["equip_cm"] = snappedf(off.y * 100.0, 0.01)
		if _ga_equip_t >= 0.3:
			_ga_equip_t = -1.0
			_ga_last["equip_cm"] = 0.0
	return [off, rot]

# 24-12 (main ٤:١٠): بنقرا التحويل من ملف JSON كتبه الرَن — مفيش نسخ أرقام بإيد.
func _load_gun_local() -> void:
	if _gun_local_loaded:
		return
	_gun_local_loaded = true
	var _txt := FileAccess.get_file_as_string("res://data/gun_local.json")
	if _txt == "":
		return
	var _d = JSON.parse_string(_txt)
	if typeof(_d) != TYPE_DICTIONARY or not _d.has("basis") or not _d.has("origin"):
		return
	var _b: Array = _d["basis"]
	var _o: Array = _d["origin"]
	if _b.size() != 9 or _o.size() != 3:
		return
	_gun_local_fixed = Transform3D(
		Basis(Vector3(float(_b[0]), float(_b[1]), float(_b[2])), Vector3(float(_b[3]), float(_b[4]), float(_b[5])),
			Vector3(float(_b[6]), float(_b[7]), float(_b[8]))),
		Vector3(float(_o[0]), float(_o[1]), float(_o[2])))
	if _d.has("grip_offset_cm"):
		var _go: Array = _d["grip_offset_cm"]
		if _go.size() == 3:
			_grip_offset_cm = Vector3(float(_go[0]), float(_go[1]), float(_go[2]))
	_gun_fixed_on = true
	print("GUNLOCAL_LOADED basis=", _gun_local_fixed.basis, " origin=", _gun_local_fixed.origin)
var _attach_pending := Transform3D()
var _attach_wait := 0
func _fixed_grip(curl_scale: float = 1.0) -> void:
	# 23-12 (main ١١:١٤): مفيش كليب قبض في المكتبة، فالقبض بقى دوران ثابت لكل صباع
	# من الـ١٥ عظمة، بيتطبق كل فريم بعد الأنيميشن. المحور اتقاس بالفريم: FINGPROBE
	# جرّب ٦ محاور على صباع السبابة وقاس مسافة الطرف من راحة الإيد —
	# (0,0,-1) نزّل المسافة من ٠٫١٤٩ لـ٠٫١٠٣ م، فهو محور الثني.
	if skel == null:
		return
	# 23-12: تشخيص — أسماء عظام الصوابع في الموديل الحالي مش مضمونة تكون Bip01.
	# بنطبع مرة واحدة كل عظمة فيها «inger» أو «Hand» عشان نعرف نطابق صح.
	if not get_meta("grip_names_dbg", false):
		set_meta("grip_names_dbg", true)
		var names: Array = []
		for i2 in skel.get_bone_count():
			var nm2: String = skel.get_bone_name(i2)
			if nm2.findn("inger") >= 0 or nm2.findn("Hand") >= 0:
				names.append(nm2)
		print("GRIPBONES n=", names.size(), " names=", names)
	var segs := [0, 1, 2]
	# 23-12: قياس — بوز الصباع قبل وبعد الدوران في نفس الفريم، عشان نعرف الدوران
	# بيتطبق فعلًا ولا الأنيميشن بيرجّعه.
	var _dbg_bones: Array = []
	var _dbg_before: Array = []
	var _dbg_world_before: Array = []
	if not get_meta("grip_angle_dbg", false):
		for _bn in ["Bip01 R Finger01", "Bip01 R Finger11"]:
			var _bi: int = skel.find_bone(_bn)
			_dbg_bones.append(_bi)
			if _bi >= 0:
				_dbg_before.append(skel.get_bone_pose_rotation(_bi))
				_dbg_world_before.append((skel.global_transform * skel.get_bone_global_pose(_bi)).origin)
			else:
				_dbg_before.append(Quaternion())
				_dbg_world_before.append(Vector3.ZERO)
	for f in range(0, 5):
		for seg in segs:
			var bn: String = "Bip01 R Finger%d" % f
			if seg == 1:
				bn = "Bip01 R Finger%d1" % f
			elif seg == 2:
				bn = "Bip01 R Finger%d2" % f
			var bi: int = skel.find_bone(bn)
			if bi < 0:
				continue
			var ang: float = 0.0
			if f == 0:
				ang = -18.0 if seg == 0 else (-30.0 if seg == 1 else -22.0)
			else:
				ang = -55.0 if seg == 0 else (-68.0 if seg == 1 else -40.0)
			# 24-12 (main ٤:١٩): جرّبت القبض المطلق من الـrest pose — الصوابع بعُدت
			# ١٥٫٦ سم عن المقبض (كانت ٠٫٩–٣٫٤) والفرق طلع ٢٨٫٤ بكسل. رجعنا للتراكمي فورًا.
			skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi) * Quaternion(Vector3(0, 0, -1), deg_to_rad(ang * curl_scale)))
	# 24-12: قياس القبض — مسافة أطراف الصوابع (سبابة/وسطى/بنصر) عن مركز المقبض بالسنتيمتر.
	# رقم من تشغيل، مش تقدير: لو الصوابع لاڤّه على المقبض المسافة بتنزل تحت ٥ سم.
	_fc_n += 1
	if gun != null and _fc_n % 45 == 0:
		var _gp: Vector3 = gun.global_transform * _gun_grip_local(gun)
		var _ds: Array = []
		for _tn in ["Bip01 R Finger12", "Bip01 R Finger22", "Bip01 R Finger32"]:
			var _ti2: int = skel.find_bone(_tn)
			if _ti2 < 0:
				_ds.append(-1.0)
				continue
			var _tp: Vector3 = (skel.global_transform * skel.get_bone_global_pose(_ti2)).origin
			_ds.append(snappedf(_tp.distance_to(_gp) * 100.0, 0.1))
		var _hb_w: Vector3 = (skel.global_transform * skel.get_bone_global_pose(hand_bone)).origin
		print("FINGCURL kind=", gun_kind, " curl=", curl_scale, " tip_to_grip_cm=", _ds,
			" grip_world=", _gp, " hand_bone_world=", _hb_w,
			" grip_to_handbone_cm=", snappedf(_gp.distance_to(_hb_w) * 100.0, 0.1))
	# 23-12 (main ١٢:١٥): إثبات إن الدوران اتطبّق — قبل/بعد + الموضع العالمي في نفس الفريم
	if not get_meta("grip_angle_dbg", false) and _dbg_bones.size() == 2:
		set_meta("grip_angle_dbg", true)
		for i3 in 2:
			var _b3: int = int(_dbg_bones[i3])
			if _b3 < 0:
				continue
			var _after: Quaternion = skel.get_bone_pose_rotation(_b3)
			var _wpos: Vector3 = (skel.global_transform * skel.get_bone_global_pose(_b3)).origin
			print("GRIPANGLE bone=", skel.get_bone_name(_b3),
				" before_rad=", snappedf((_dbg_before[i3] as Quaternion).get_angle(), 0.0001),
				" after_rad=", snappedf(_after.get_angle(), 0.0001),
				" world_before=", _dbg_world_before[i3],
				" world_after=", _wpos)


# 23-12: موضع المقبض المحلي في موديل السلاح — أدنى فيرتكس (قاع المسدس) في فضاء السلاح.
var _gun_grip_center := Vector3.ZERO
var _gun_grip_cache := Vector3.ZERO
var _gun_grip_cached := false
func _gun_grip_local(root: Node3D) -> Vector3:
	if _gun_grip_cached:
		return _gun_grip_cache
	var best := Vector3.ZERO
	var found := false
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		var rel: Transform3D = root.global_transform.affine_inverse() * (mi as Node3D).global_transform
		for si in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in verts:
				var pw: Vector3 = rel * v
				if not found or pw.y < best.y:
					best = pw
					found = true
	if found:
		_gun_grip_cache = best
		_gun_grip_cached = true
		# 23-12: تشخيص — أدنى فيرتكس في النص الأمامي والخلفي كمان، عشان نعرف
		# هل الأدنى هو المقبض ولا المخزن (المخزن بينزل تحت المقبض عادة).
		var lo_f := Vector3.ZERO
		var lo_b := Vector3.ZERO
		var has_f := false
		var has_b := false
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var mesh2: Mesh = (mi as MeshInstance3D).mesh
			if mesh2 == null:
				continue
			var rel2: Transform3D = root.global_transform.affine_inverse() * (mi as Node3D).global_transform
			for si2 in mesh2.get_surface_count():
				var arr2: Array = mesh2.surface_get_arrays(si2)
				for v2 in (arr2[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var pw2: Vector3 = rel2 * v2
					if pw2.z >= 0.0:
						if not has_f or pw2.y < lo_f.y:
							lo_f = pw2
							has_f = true
					else:
						if not has_b or pw2.y < lo_b.y:
							lo_b = pw2
							has_b = true
		# 23-12 (main ١٢:٢٢): مش أدنى فيرتكس — المطلوب مركز صندوق المقبض.
		# صندوق المقبض = كل الفيرتكسات اللي في أدنى ٦ سم من الموديل، ومركزه هو اللي
		# بيتحط في مركز الكف.
		var lo_y: float = best.y
		var gmin := Vector3(1e9, 1e9, 1e9)
		var gmax := Vector3(-1e9, -1e9, -1e9)
		for mi3 in root.find_children("*", "MeshInstance3D", true, false):
			var mesh3: Mesh = (mi3 as MeshInstance3D).mesh
			if mesh3 == null:
				continue
			var rel3: Transform3D = root.global_transform.affine_inverse() * (mi3 as Node3D).global_transform
			for si3 in mesh3.get_surface_count():
				var arr3: Array = mesh3.surface_get_arrays(si3)
				for v3 in (arr3[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var pw3: Vector3 = rel3 * v3
					# 23-12 (كادر handcam_8): الصندوق كان بيضم المقبض والمخزن مع بعض
					# (المدى في Z ٢٤ سم)، فمركزه وقع بينهم. المقبض هو الجزء الخلفي:
					# بناخد اللي في z <= 0 بس.
					# 24-12: المسدس كله تحت المستوى ده (مفيش مخزن منفصل)، فشرط «النص الخلفي»
					# كان بيطلّع صندوق السلايد بدل المقبض. المسدس بياخد أدنى كتلة كلها.
					var _zok: bool = true
					if gun_kind != "pistol":
						_zok = pw3.z >= 0.05
					if pw3.y <= lo_y + 0.06 and _zok:
						gmin = Vector3(minf(gmin.x, pw3.x), minf(gmin.y, pw3.y), minf(gmin.z, pw3.z))
						gmax = Vector3(maxf(gmax.x, pw3.x), maxf(gmax.y, pw3.y), maxf(gmax.z, pw3.z))
		var gcenter: Vector3 = (gmin + gmax) * 0.5
		_gun_grip_cache = gcenter
		_gun_grip_center = gcenter
		_gun_grip_cached = true
		print("GUNGRIP box_min=", gmin, " box_max=", gmax, " center=", gcenter, " lowest=", best)
		# 23-12: قياس حاسم — مركز كل كتلة بنية (المقبض/المخزن) في العالم ونقطة الكف،
		# عشان نعرف أي كتلة هي اللي المفروض تكون في الإيد بدل التخمين.
		var clusters: Array = []
		var zs: Array = []
		for mi4 in root.find_children("*", "MeshInstance3D", true, false):
			var mesh4: Mesh = (mi4 as MeshInstance3D).mesh
			if mesh4 == null:
				continue
			var rel4: Transform3D = root.global_transform.affine_inverse() * (mi4 as Node3D).global_transform
			for si4 in mesh4.get_surface_count():
				var arr4: Array = mesh4.surface_get_arrays(si4)
				for v4 in (arr4[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var pw4: Vector3 = rel4 * v4
					if pw4.y <= lo_y + 0.06:
						zs.append(pw4.z)
		zs.sort()
		print("GUNGRIP bottom_z_range=", (zs[0] if zs.size() > 0 else 0.0), " .. ", (zs[zs.size() - 1] if zs.size() > 0 else 0.0), " n=", zs.size())
		# 23-12: الكتلة السفلية بتنقسم لكتلتين في Z (المخزن/المقبض). بنلاقي أكبر فراغ
		# بين قيم Z ونفصل عندها، والمقبض هو الكتلة الأمامية (اللي ورا حاجب الزناد).
		var split_z: float = 0.0
		var max_gap: float = 0.0
		for i5 in range(1, zs.size()):
			var gp: float = float(zs[i5]) - float(zs[i5 - 1])
			if gp > max_gap:
				max_gap = gp
				split_z = (float(zs[i5]) + float(zs[i5 - 1])) * 0.5
		print("GUNGRIP split_z=", snappedf(split_z, 0.0001), " max_gap=", snappedf(max_gap, 0.0001))
	return _gun_grip_cache


var _grip_dbg_n := 0
func _military_grip() -> void:
	if skel == null:
		return
	var found := 0
	for f in range(0, 5):
		for seg in range(0, 3):
			var bn: String = "Bip01 R Finger%d" % f
			if seg == 1:
				bn = "Bip01 R Finger%d1" % f
			elif seg == 2:
				bn = "Bip01 R Finger%d2" % f
			var bi: int = skel.find_bone(bn)
			if bi < 0:
				continue
			found += 1
			var ang: float = 50.0 if seg == 0 else (60.0 if seg == 1 else 30.0)
			if f == 0:
				ang = 18.0 if seg == 0 else (26.0 if seg == 1 else 14.0)
			skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi) * Quaternion(Vector3(1, 0, 0), deg_to_rad(ang)))
	_grip_dbg_n += 1
	if _grip_dbg_n == 40:
		var tip: Vector3 = Vector3.ZERO
		var ti: int = skel.find_bone("Bip01 R Finger12")
		if ti >= 0:
			tip = skel.global_transform * skel.get_bone_global_pose(ti).origin
		print("MILGRIP bones=", found, " tip_world=", tip, " gun=", gun.global_position if gun else Vector3.ZERO)


func _arm_bone(sk: Skeleton3D, side: String) -> int:
	if _arm_idx.has(side):
		return int(_arm_idx[side])
	var found := -1
	for i in sk.get_bone_count():
		var nm := sk.get_bone_name(i)
		var low := nm.to_lower()
		var side_ok := low.contains(side.to_lower()) or low.contains(" " + side.substr(0, 1).to_lower() + " ")
		if low.contains("arm") and not low.contains("fore") and not low.contains("hand") and not low.contains("shoulder") and side_ok:
			found = i
			print("ARM_BONE ", side, "=", nm, " idx=", i)
			break
		elif low.contains("upperarm") and side_ok:
			if found < 0:
				found = i
				print("ARM_BONE ", side, "=", nm, " idx=", i)
	_arm_idx[side] = found
	return found


func _arm_clip_on() -> bool:
	# 23-12: anim عند الريج البشري null — المشغّل الحقيقي human_anim.
	# عشان كده الشرط كان بيرجع false، والـIK كان بيحط الإيدين على البندقية ويطلع T.
	var ap: AnimationPlayer = anim if anim != null else human_anim
	return _gun_baked and ap != null and ap.assigned_animation == ARM_CLIP


var _aim_printed := false


func _pose_rifle_hold():
	# 26-12 (main ١:٥٠ م): وضع التصويب من PlayerMoves — الدراعين تحت ٦٤° والمسدس في القبضة.
	# الشرط: صاحب الريج (character) في وضع تصويب.
	var _ow := get_parent()
	if _ow != null and "aiming" in _ow and bool(_ow.get("aiming")) and skel != null:
		var _ar: Dictionary = PM.aim_pose(skel)
		if not _aim_printed:
			_aim_printed = true
			print("AIMPOSE upper_deg=", snappedf(float(_ar.get("upper_deg", -1.0)), 0.1),
				" left_deg=", snappedf(float(_ar.get("left_upper_deg", -1.0)), 0.1),
				" hand_dy_m=", snappedf(float(_ar.get("hand_dy_m", 0.0)), 0.01),
				" hand_fwd_m=", snappedf(float(_ar.get("hand_fwd_m", 0.0)), 0.01))
		return
	if _arm_clip_on():
		return
	if _ik_ov or _ik_active:
		return
	_pose_add("mixamorig_Spine1", Vector3(0.0, deg_to_rad(CHEST_TWIST * 0.4), 0.0), Vector3.ZERO)
	_pose_add("mixamorig_Spine2", Vector3(0.0, deg_to_rad(CHEST_TWIST * 0.6), 0.0), Vector3.ZERO)
	if _ik_ready:
		skel.set_bone_pose_rotation(_ik_ra, _ik_qr_arm)
		skel.set_bone_pose_rotation(_ik_rf, _ik_qr_fore)
		skel.set_bone_pose_rotation(_ik_la, _ik_q_arm)
		skel.set_bone_pose_rotation(_ik_lf, _ik_q_fore)
	else:
		_pose_add("mixamorig_RightArm", Vector3(0.0, 0.0, deg_to_rad(-62.0)), Vector3.ZERO)
		_pose_add("mixamorig_RightForeArm", Vector3(0.0, 0.0, deg_to_rad(-48.0)), Vector3.ZERO)
		pass


var _ik_ov := false
var _gun_anchor := Vector3.ZERO
var _gun_fwd := Vector3.ZERO


# نزول إحداثي على زوايا الكتف والكوع لحد ما اليد توصل الهدف
func _solve_arm_cd(up: int, fore: int, hand: int, target_world: Vector3) -> Array:
	var st: Transform3D = skel.global_transform
	var tgt: Vector3 = st.affine_inverse() * target_world
	var base_up: Quaternion = skel.get_bone_pose_rotation(up)
	var base_fore: Quaternion = skel.get_bone_pose_rotation(fore)
	var cur := Vector3.ZERO
	var curf := Vector3.ZERO
	var best := -1.0
	var guard := 0
	for step in [24.0, 12.0, 6.0, 3.0, 1.5]:
		var improved := true
		while improved and guard < 400:
			guard += 1
			improved = false
			for axis in 6:
				for dir in [-1.0, 1.0]:
					var ts := cur
					var tf := curf
					var src: Vector3 = cur if axis < 3 else curf
					var val: float = src[axis % 3] + step * dir
					if axis < 3:
						ts = _v3_set(cur, axis, val)
					else:
						tf = _v3_set(curf, axis - 3, val)
					skel.set_bone_pose_rotation(up, base_up * Quaternion.from_euler(Vector3(deg_to_rad(ts.x), deg_to_rad(ts.y), deg_to_rad(ts.z))))
					skel.set_bone_pose_rotation(fore, base_fore * Quaternion.from_euler(Vector3(deg_to_rad(tf.x), deg_to_rad(tf.y), deg_to_rad(tf.z))))
					skel.force_update_all_bone_transforms()
					var e2: float = (skel.get_bone_global_pose(hand).origin - tgt).length()
					if best < 0.0:
						best = e2
					if e2 < best - 0.00002:
						best = e2
						cur = ts
						curf = tf
						improved = true
	skel.set_bone_pose_rotation(up, base_up * Quaternion.from_euler(Vector3(deg_to_rad(cur.x), deg_to_rad(cur.y), deg_to_rad(cur.z))))
	skel.set_bone_pose_rotation(fore, base_fore * Quaternion.from_euler(Vector3(deg_to_rad(curf.x), deg_to_rad(curf.y), deg_to_rad(curf.z))))
	skel.force_update_all_bone_transforms()
	var sc: float = st.basis.get_scale().x
	return [skel.get_bone_pose_rotation(up), skel.get_bone_pose_rotation(fore), best * sc, cur, curf]


func _v3_set(v: Vector3, axis: int, val: float) -> Vector3:
	var o := v
	if axis == 0:
		o.x = val
	elif axis == 1:
		o.y = val
	else:
		o.z = val
	return o


# يطبّق البوز المحسوب بعد خطوة الأنيميشن (آخر الفريم، قبل الرسم)
func _apply_solved_pose() -> void:
	if skel == null or not _ik_ready:
		return
	skel.set_bone_pose_rotation(_ik_ra, _ik_qr_arm)
	skel.set_bone_pose_rotation(_ik_rf, _ik_qr_fore)
	skel.set_bone_pose_rotation(_ik_la, _ik_q_arm)
	skel.set_bone_pose_rotation(_ik_lf, _ik_q_fore)
	skel.force_update_all_bone_transforms()


func _solve_arms() -> void:
	if _ik_ov or skel == null or gun == null:
		return
	var la: int = bone.get(_bone3(skel, "upperarm_l", "Bip01 L UpperArm", "mixamorig_LeftArm"), -1)
	var lf: int = bone.get(_bone3(skel, "lowerarm_l", "Bip01 L Forearm", "mixamorig_LeftForeArm"), -1)
	var lh: int = bone.get(_bone3(skel, "hand_l", "Bip01 L Hand", "mixamorig_LeftHand"), -1)
	var ra: int = bone.get(_bone3(skel, "upperarm_r", "Bip01 R UpperArm", "mixamorig_RightArm"), -1)
	var rf: int = bone.get(_bone3(skel, "lowerarm_r", "Bip01 R Forearm", "mixamorig_RightForeArm"), -1)
	var rh: int = bone.get(_bone3(skel, "hand_r", "Bip01 R Hand", "mixamorig_RightHand"), -1)
	var sp: int = bone.get(_bone3(skel, "spine_03", "Bip01 Spine2", "mixamorig_Spine2"), -1)
	if la < 0 or lf < 0 or lh < 0 or ra < 0 or rf < 0 or rh < 0 or sp < 0:
		print("ARMS missing bones")
		return
	skel.force_update_all_bone_transforms()
	var st: Transform3D = skel.global_transform
	var bb: Basis = global_transform.basis.orthonormalized()
	var fwd: Vector3 = -bb.z.normalized()
	var right: Vector3 = bb.x.normalized()
	var up: Vector3 = bb.y.normalized()
	var chest: Vector3 = st * skel.get_bone_global_pose(sp).origin
	# المقبض: قدام الصدر بشوية وعلى يمين الجسم وشوية تحت — بوز حمل طبيعي
	var grip: Vector3 = chest + fwd * 0.16 + right * 0.10 - up * 0.04
	var r = _solve_arm_cd(ra, rf, rh, grip)
	skel.force_update_all_bone_transforms()
	var R: Vector3 = st * skel.get_bone_global_pose(rh).origin
	var H: Vector3 = R + fwd * 0.15
	var l = _solve_arm_cd(la, lf, lh, H)
	_ik_ra = ra
	_ik_rf = rf
	_ik_qr_arm = r[0]
	_ik_qr_fore = r[1]
	_ik_la = la
	_ik_lf = lf
	_ik_q_arm = l[0]
	_ik_q_fore = l[1]
	_ik_ready = true
	_gun_anchor = R
	_gun_fwd = fwd
	_ik_ov = true
	_bake_now()
	if not _ik_printed:
		_ik_printed = true
		print("ARMS_IK grip=", grip, " right_err=", snappedf(float(r[2]) * 100.0, 0.1), "cm wrist=", R, " handguard=", H, " left_err=", snappedf(float(l[2]) * 100.0, 0.1), "cm chest=", chest)


# IK بمحرك جودو (SkeletonIK3D): هدفين — المقبض ومقدمة السلاح — بيتصححوا كل فريم
var ik_right: SkeletonIK3D
var _arm_rest := {}
var ik_left: SkeletonIK3D
var tgt_grip: Node3D
var tgt_hg: Node3D
var _ik_active := false
var _ik_frames := 0
var att_r: BoneAttachment3D
var att_l: BoneAttachment3D
var _ik_conv := -1
static var _ik_printed3 := false
static var _ik_gext_printed := false


func _setup_ik() -> void:
	if skel == null:
		return
	tgt_grip = Node3D.new()
	tgt_grip.name = "GripTarget"
	add_child(tgt_grip)
	tgt_hg = Node3D.new()
	tgt_hg.name = "HandguardTarget"
	add_child(tgt_hg)
	att_r = BoneAttachment3D.new()
	att_r.name = "MeasureR"
	att_r.bone_name = "mixamorig_RightHand"
	skel.add_child(att_r)
	att_l = BoneAttachment3D.new()
	att_l.name = "MeasureL"
	att_l.bone_name = "mixamorig_LeftHand"
	skel.add_child(att_l)
	ik_right = _make_ik("mixamorig_RightArm", "mixamorig_RightHand", tgt_grip)
	ik_left = _make_ik("mixamorig_LeftArm", "mixamorig_LeftHand", tgt_hg)
	_ik_active = ik_right != null and ik_left != null
	print("IK_SETUP ok=", _ik_active)
	var fb := []
	for nm in bone.keys():
		if String(nm).contains("Hand") or String(nm).contains("Thumb") or String(nm).contains("Index"):
			fb.append(nm)
	call_deferred("_setup_fingers")
	print("FINGER_BONES ", fb.size(), " ", fb.slice(0, 8))


# ===== قبض الإيد على السلاح: توجيه كف الإيد الأول، وبعدها لف الصوابع =====
# ملاحظة: السكلتون بمقياس 0.0098 (سنتيمترات ميكسامو) — كل الحساب جوه فضاء السكلتون والتحويل للعالم في الآخر
func _hand_local_axes(side: String) -> Array:
	var hb: int = bone.get("mixamorig_%sHand" % side, -1)
	var mb: int = bone.get("mixamorig_%sHandMiddle1" % side, -1)
	var ib: int = bone.get("mixamorig_%sHandIndex1" % side, -1)
	var pb: int = bone.get("mixamorig_%sHandPinky1" % side, -1)
	if hb < 0 or mb < 0 or ib < 0 or pb < 0:
		return []
	var hr := skel.get_bone_global_rest(hb)
	var ho := hr.origin
	var f := (skel.get_bone_global_rest(mb).origin - ho).normalized()
	var n := (skel.get_bone_global_rest(ib).origin - ho).cross(skel.get_bone_global_rest(pb).origin - ho).normalized()
	return [hr.basis.inverse() * f, hr.basis.inverse() * n]


func _finger_axis2(bi: int, palm_n: Vector3) -> Vector3:
	var parent := skel.get_bone_parent(bi)
	var rg := skel.get_bone_global_rest(bi)
	var pg := skel.get_bone_global_rest(parent)
	var d := (rg.origin - pg.origin)
	if d.length() < 0.0001:
		return Vector3(1.0, 0.0, 0.0)
	var ax := d.normalized().cross(palm_n)
	if ax.length() < 0.0001:
		return Vector3(1.0, 0.0, 0.0)
	return rg.basis.inverse() * ax.normalized()


func _predict_tip(side: String, hbw: Transform3D, palm_n_local: Vector3, cs: float) -> Vector3:
	var g := hbw
	for seg in [1, 2, 3]:
		var bn := "mixamorig_%sHandMiddle%d" % [side, seg]
		if not bone.has(bn):
			continue
		var bi: int = bone[bn]
		var parent := skel.get_bone_parent(bi)
		var local := skel.get_bone_global_rest(parent).affine_inverse() * skel.get_bone_global_rest(bi)
		var ax := _finger_axis2(bi, palm_n_local)
		var q := Quaternion(ax, deg_to_rad((70.0 if seg == 1 else (75.0 if seg == 2 else 45.0)) * cs))
		g = g * local * Transform3D(Basis(q), Vector3.ZERO)
	return g.origin + g.basis.y * 1.2


func _grip_hand(side: String, fw_w: Vector3, nw_w: Vector3, aim_w: Vector3) -> void:
	var hb: int = bone.get("mixamorig_%sHand" % side, -1)
	var att: BoneAttachment3D = att_r if side == "Right" else att_l
	var axes := _hand_local_axes(side)
	if hb < 0 or att == null or axes.size() < 2:
		return
	var st: Transform3D = skel.global_transform
	var sti: Transform3D = st.affine_inverse()
	var f_local: Vector3 = (axes[0] as Vector3).normalized()
	var n_local: Vector3 = (axes[1] as Vector3)
	n_local = (n_local - f_local * n_local.dot(f_local)).normalized()
	var L := Basis(f_local, n_local, f_local.cross(n_local))
	var att_s: Transform3D = sti * att.global_transform
	var aim_s: Vector3 = sti * aim_w
	var fw_s: Vector3 = (sti.basis * fw_w).normalized()
	var nw_s: Vector3 = (sti.basis * nw_w).normalized()
	var best_w: Basis = Basis()
	var best_d := 1e9
	var best_cs := 1.0
	for ns in [1.0, -1.0]:
		var f2: Vector3 = fw_s
		var n2: Vector3 = (nw_s * ns)
		n2 = (n2 - f2 * n2.dot(f2)).normalized()
		var W := Basis(f2, n2, f2.cross(n2))
		var hbw := Transform3D(W * L.transposed(), att_s.origin)
		for cs in [1.0, -1.0]:
			var tip := _predict_tip(side, hbw, n_local, cs)
			var d := tip.distance_to(aim_s)
			if d < best_d:
				best_d = d
				best_w = hbw.basis
				best_cs = cs
	var parent := skel.get_bone_parent(hb)
	var rest_local := skel.get_bone_global_rest(parent).affine_inverse() * skel.get_bone_global_rest(hb)
	var pg := skel.get_bone_global_pose(parent)
	var q_pose: Quaternion = ((pg * rest_local).basis.inverse() * best_w).get_rotation_quaternion()
	skel.set_bone_pose_rotation(hb, q_pose)
	for f in ["Index", "Middle", "Ring", "Pinky"]:
		for seg in [1, 2, 3]:
			var bn: String = "mixamorig_%sHand%s%d" % [side, f, seg]
			if not bone.has(bn):
				continue
			var bi: int = bone[bn]
			var ang: float = 70.0 if seg == 1 else (75.0 if seg == 2 else 45.0)
			skel.set_bone_pose_rotation(bi, Quaternion(_finger_axis2(bi, n_local), deg_to_rad(ang * best_cs)))
	for seg in [1, 2, 3]:
		var bt: String = "mixamorig_%sHandThumb%d" % [side, seg]
		if not bone.has(bt):
			continue
		var bi2: int = bone[bt]
		var a2: float = 25.0 if seg == 1 else 35.0
		skel.set_bone_pose_rotation(bi2, Quaternion(_finger_axis2(bi2, n_local), deg_to_rad(a2 * best_cs)))
	if not _grip_printed.has(side):
		_grip_printed[side] = true
		print("GRIP side=", side, " tip_dist=", snappedf(best_d * st.basis.get_scale().x, 0.001), "m cs=", best_cs)


var _grip_printed := {}


func _setup_fingers() -> void:
	if skel == null:
		return
	for i in 6:
		await get_tree().process_frame
	for side in ["Left", "Right"]:
		var bb: Basis = global_transform.basis.orthonormalized()
		var fwd: Vector3 = -bb.z.normalized()
		var right: Vector3 = bb.x.normalized()
		var up: Vector3 = bb.y.normalized()
		var aim: Vector3 = tgt_grip.global_position if side == "Right" else tgt_hg.global_position
		var fw: Vector3 = (-right * 0.7 - up * 0.7).normalized() if side == "Right" else (right * 0.6 + up * 0.8).normalized()
		var nw: Vector3 = fwd if side == "Right" else up
		_grip_hand(side, fw, nw, aim + fwd * 0.04)
	print("FINGERS_DONE")


func _make_ik(root_bone_name: String, tip_bone_name: String, target: Node3D):
	if not skel.has_node("SkeletonIK3D") and false:
		return null
	var ik := SkeletonIK3D.new()
	skel.add_child(ik)
	ik.root_bone = root_bone_name
	ik.tip_bone = tip_bone_name
	ik.use_magnet = false

	ik.max_iterations = 12
	ik.min_distance = 0.002
	ik.start()
	print("IK_NODE bone=", root_bone_name, " running=", ik.is_running())
	return ik


# حدود السلاح في العالم: نقطة المقبض ونقطة المقدمة — مقاسة من هندسة الموديل نفسه
var _chest_w := Vector3.ZERO


func _gun_extents() -> Dictionary:
	if gun == null:
		return {}
	var fwd := _gun_fwd
	var up := Vector3.UP
	var ref: Vector3 = gun.global_position
	var pts: Array[Vector3] = []
	var stack: Array[Node] = [gun]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var ab: AABB = mi.mesh.get_aabb()
				var gt: Transform3D = mi.global_transform
				for i in 8:
					pts.append(gt * ab.get_endpoint(i))
	if pts.size() == 0:
		return {}
	var minf := INF
	var maxf := -INF
	var minu := INF
	for p in pts:
		var f: float = (p - ref).dot(fwd)
		var u: float = (p - ref).dot(up)
		if f < minf:
			minf = f
		if f > maxf:
			maxf = f
		if u < minu:
			minu = u
	var L: float = maxf - minf
	var a: Vector3 = ref + fwd * minf
	var b: Vector3 = ref + fwd * maxf
	var stock_f: float = minf if a.distance_to(_chest_w) < b.distance_to(_chest_w) else maxf
	var sgn: float = 1.0 if is_equal_approx(stock_f, minf) else -1.0
	var grip_pt: Vector3 = ref + fwd * (stock_f + sgn * 0.22 * L) + up * (minu + 0.01)
	var hg_pt: Vector3 = ref + fwd * (stock_f + sgn * 0.60 * L) + up * (minu + 0.01)
	return {"grip": grip_pt, "hg": hg_pt, "len": L, "stock_f": stock_f, "bottom": minu}


# الهدفين من هندسة السلاح: المقبض ومقدمة السلاح — والإيد تروح عليهم بالـIK
func _update_ik_targets() -> void:
	if not _ik_active or skel == null:
		return
	var sp: int = bone.get(_bone3(skel, "spine_03", "Bip01 Spine2", "mixamorig_Spine2"), -1)
	if sp < 0:
		return
	var bb: Basis = global_transform.basis.orthonormalized()
	var fwd: Vector3 = -bb.z.normalized()
	var right: Vector3 = bb.x.normalized()
	var up: Vector3 = bb.y.normalized()
	var chest: Vector3 = global_transform.origin + up * 0.76
	_chest_w = chest
	_gun_fwd = fwd
	# السلاح مثبت على الصدر: الأول نقيس طرف الأخمص، وبعدها نزحزح السلاح عشان الأخمص يقع عند الكتف
	var grip: Vector3 = chest + fwd * 0.20 + right * 0.08
	var hg: Vector3 = grip + fwd * 0.20
	if gun != null:
		var gb := Basis.looking_at(fwd, Vector3.UP).rotated(right, deg_to_rad(-10.0))
		gun.global_transform = Transform3D(gb, chest + fwd * 0.30 + right * 0.13 + up * 0.02)
		var e0 := _gun_extents()
		if e0.size() > 0:
			var want_stock: Vector3 = chest + fwd * 0.16 + right * 0.11 + up * 0.03
			gun.global_position = want_stock - fwd * float(e0["stock_f"])
		var e := _gun_extents()
		if e.size() > 0:
			grip = (e["grip"] as Vector3)
			hg = (e["hg"] as Vector3)
			# رسغ اليمين ورا المقبض وشوية فوقه، والشمال تحت المقدمة وشوية ورا
			grip = grip - fwd * 0.06 + up * 0.03
			hg = hg - fwd * 0.02 + up * 0.05
			if not _ik_gext_printed:
				_ik_gext_printed = true
				print("GUN_EXT len=", snappedf(float(e["len"]), 0.001), " grip=", grip, " hg=", hg, " gap=", snappedf(grip.distance_to(hg), 0.001), " gunpos=", gun.global_position)
	tgt_grip.global_position = grip
	tgt_hg.global_position = hg
	ik_right.target = Transform3D(Basis(), grip)
	ik_left.target = Transform3D(Basis(), hg)
	_ik_frames += 1
	if att_r != null and att_l != null and _ik_conv < 0 and _ik_frames > 2:
		var dr: float = att_r.global_position.distance_to(grip)
		var dl: float = att_l.global_position.distance_to(hg)
		if _ik_frames % 10 == 0 and OS.get_cmdline_user_args().has("--iklog"):
			print("IK_STEP frames=", _ik_frames, " right=", snappedf(dr, 0.001), " left=", snappedf(dl, 0.001))
		if dr < 0.02 and dl < 0.02:
			_ik_conv = _ik_frames
			print("IK_CONVERGE frames=", _ik_frames, " right=", snappedf(dr, 0.001), " left=", snappedf(dl, 0.001))
	# نعيد توجيه الكف كل فريم (الـIK بيكتب عظمة الكف، فلازم نحطها بعده)
	if _ik_frames > 6 and _ik_frames < 200:
		var aimr: Vector3 = grip + fwd * 0.04
		var aiml: Vector3 = hg + fwd * 0.04
		_grip_hand("Right", (-right * 0.9 + fwd * 0.35).normalized(), fwd, aimr)
		_grip_hand("Left", (right * 0.9 + fwd * 0.25).normalized(), up, aiml)
	if _ik_frames == 40 and not _ik_printed3:
		_ik_printed3 = true
		print("IK_DIST right=", snappedf(att_r.global_position.distance_to(grip), 0.001), "m left=", snappedf(att_l.global_position.distance_to(hg), 0.001), "m conv_frame=", _ik_conv)


# البندقية: مكانها من عظمة اليد، واتجاهها من اتجاه الجسم (محاور عظمة ميكسامو مش متوقعة)
# التأليف من نفس اللحظة اللي فيها البوز المحسوب (من غير await) — عشان الكليب يطابق اللي اتقاس
func _bake_now() -> void:
	if anim == null or skel == null:
		return
	var prefix := ""
	var ref: Animation = anim.get_animation("Idle")
	if ref != null and ref.get_track_count() > 0:
		var p0: String = ref.track_path_get(0) if false else ref.track_get_path(0)
		var cut := p0.rfind(":")
		prefix = p0.substr(0, cut + 1) if cut >= 0 else ""
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	for bi in skel.get_bone_count():
		var bn: String = skel.get_bone_name(bi)
		if bn == "":
			continue
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, prefix + bn)
		var q: Quaternion = skel.get_bone_pose_rotation(bi)
		a.track_insert_key(tr, 0.0, q)
		a.track_insert_key(tr, 1.0, q)
	var err := ResourceSaver.save(a, "res://models/anim/rifle_idle.res")
	var gb := Basis.looking_at(_gun_fwd, Vector3.UP)
	var gun_w := Transform3D(gb, _gun_anchor + _gun_fwd * 0.13 - gb.y * 0.09)
	var hand_gt: Transform3D = skel.global_transform * skel.get_bone_global_pose(gun_bone)
	var local: Transform3D = hand_gt.affine_inverse() * gun_w
	print("BAKE2 err=", err, " tracks=", a.get_track_count(), " prefix=", prefix)
	print("GUN_LOCAL pos=", local.origin, " quat=", local.basis.get_rotation_quaternion())


# تأليف كليب حقيقي من البوز المحسوب: نحفظ poses العظام كـAnimation resource
func _bake_rifle_idle() -> void:
	if anim == null or skel == null or not _ik_ready:
		print("BAKE skip ready=", _ik_ready)
		return
	var prefix := ""
	var ref: Animation = anim.get_animation("Idle")
	if ref != null and ref.get_track_count() > 0:
		var p0: String = ref.track_get_path(0)
		var cut := p0.rfind(":")
		prefix = p0.substr(0, cut + 1) if cut >= 0 else ""
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	for bi in skel.get_bone_count():
		var bn: String = skel.get_bone_name(bi)
		if bn == "":
			continue
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, prefix + bn)
		var q: Quaternion = skel.get_bone_pose_rotation(bi)
		a.track_insert_key(tr, 0.0, q)
		a.track_insert_key(tr, 1.0, q)
	var err := ResourceSaver.save(a, "res://models/anim/rifle_idle.res")
	# تحويل السلاح لموضع ثابت بالنسبة لعظمة اليد اليمين
	var hand_gt: Transform3D = skel.global_transform * skel.get_bone_global_pose(gun_bone)
	var local: Transform3D = hand_gt.affine_inverse() * gun.global_transform
	print("BAKE err=", err, " tracks=", a.get_track_count(), " prefix=", prefix)
	print("GUN_LOCAL pos=", local.origin, " quat=", local.basis.get_rotation_quaternion())


var _gun_dbg := false


func _tick_gun():
	if gun == null or skel == null:
		return
	# 26-12 (GUNDBG gun_bone=-1): عظمة اليد مكانتش بتتحل خالص، فالسلاح كان بيتحط على الصدر.
	# بنحلها مرة واحدة من السكلتون نفسه (Bip01 في الريج العسكري) — قبل أي حماية.
	if gun_bone < 0:
		gun_bone = _hand_bone(skel, "Right")
		if gun_bone >= 0:
			print("GUNBONE resolved_idx=", gun_bone, " name=", skel.get_bone_name(gun_bone))
	if not real_gun:
		if not _gun_dbg:
			_gun_dbg = true
			print("GUNTICK skip real_gun=false bone=", gun_bone, " meshes=", gun.find_children("*", "MeshInstance3D", true, false).size())
		return
	if _gun_baked:
		var hg: Transform3D = skel.get_bone_global_pose(gun_bone)
		var loc := Transform3D(Basis(GUN_LOCAL_QUAT), GUN_LOCAL_POS)
		gun.global_transform = skel.global_transform * (hg * loc)
		return
	var sb := global_transform.basis.orthonormalized()
	var sp: int = -1
	for nm in ["mixamorig_Spine2", "mixamorig_Spine1", "mixamorig_Spine"]:
		if bone.has(nm):
			sp = bone[nm]
			break
	var base: Vector3 = global_transform.origin + sb.y * 1.25
	if sp >= 0:
		base = skel.global_transform * skel.get_bone_global_pose(sp).origin
	if _ik_ov and not _ik_active:
		# السلاح مربوط برسغ اليمين كل فريم (مش نقطة مجمّدة) — والماسورة على خط الجسم لقدام
		var gb: Basis = Basis.looking_at(_gun_fwd, Vector3.UP)
		var wrist: Vector3 = tgt_grip.global_position if _ik_active else skel.global_transform * skel.get_bone_global_pose(gun_bone).origin
		gun.global_transform = Transform3D(gb, wrist + _gun_fwd * 0.02 + gb.y * 0.03)
	elif gun_bone >= 0:
		# 26-12 (كادر k_gun): المحور كان في الصدر فالسلاح (٠٫٧٤ م) كان مدفون جوه الجسم
		# ومش باين في الكادر القريب. المحور بقى رسغ اليد اليمين — السلاح في الكف.
		var _wrist: Vector3 = skel.global_transform * skel.get_bone_global_pose(gun_bone).origin
		gun.global_transform = Transform3D(sb, _wrist + sb.y * 0.05 - sb.z * 0.04)
	else:
		gun.global_transform = Transform3D(sb, base - sb.z * 0.13 - sb.y * 0.05 + sb.x * 0.03)
	if not _ik_ov:
		gun.rotate_object_local(Vector3.UP, deg_to_rad(-7.0))
		gun.rotate_object_local(Vector3.RIGHT, deg_to_rad(-4.0))


# تشخيص مؤقت: مكان البندقية في العالم بعد ما البوز يتطبق
func _report_gun(hand: String):
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--dbgpose"):
		for k in 3:
			await get_tree().process_frame
		var la1: int = bone.get(_bone3(skel, "upperarm_l", "Bip01 L UpperArm", "mixamorig_LeftArm"), -1)
		var lh1: int = bone.get(_bone3(skel, "hand_l", "Bip01 L Hand", "mixamorig_LeftHand"), -1)
		var rh1: int = bone.get(_bone3(skel, "hand_r", "Bip01 R Hand", "mixamorig_RightHand"), -1)
		print("DBGPOSE clip=", anim.assigned_animation if anim else "noanim", " baked=", _gun_baked, " handL=", skel.global_transform * skel.get_bone_global_pose(lh1).origin, " handR=", skel.global_transform * skel.get_bone_global_pose(rh1).origin, " gun=", gun.global_position if gun else "n/a", " qL=", skel.get_bone_pose_rotation(la1))
	if gun == null or skel == null:
		return
	if gun != null and gun.get_child_count() > 0:
		var stk: Array[Node] = [gun.get_child(0)]
		while stk.size() > 0:
			var nd: Node = stk.pop_back()
			for c in nd.get_children():
				stk.append(c)
			if nd is MeshInstance3D:
				var mi := nd as MeshInstance3D
				if mi.mesh != null:
					var wab: AABB = mi.global_transform * mi.mesh.get_aabb()
					print("GUNPART ", mi.name, " vis=", mi.visible, " aabb_pos=", wab.position, " size=", wab.size)
	var holder = gun.get_child(0) if gun.get_child_count() > 0 else null
	if holder:
		var b := _gun_box(holder, holder)
		print("TP_GUN_POS pos=", gun.global_position, " gscale=", holder.global_transform.basis.get_scale(), " world_len=", snappedf(maxf(b.size.x, maxf(b.size.y, b.size.z)) * holder.global_transform.basis.get_scale().z, 0.01))
	if "--armsolve" in OS.get_cmdline_user_args():
		# نستنى البوز يستقر (الأنيميشن بيتطبق بعد أول فريمات) قبل ما نحل
		for i in 4:
			await get_tree().process_frame
		_solve_arms()
		for i in 3:
			await get_tree().process_frame
		if not _ik_printed2:
			_ik_printed2 = true
			var lhw: Vector3 = skel.global_transform * skel.get_bone_global_pose(bone["mixamorig_LeftHand"]).origin
			var rhw: Vector3 = skel.global_transform * skel.get_bone_global_pose(bone["mixamorig_RightHand"]).origin
			var hg_w: Vector3 = gun.global_transform * Vector3(0.0, 0.0, -0.20)
			print("IK_LIVE right=", snappedf(rhw.distance_to(gun.global_position), 0.001), "m left=", snappedf(lhw.distance_to(hg_w), 0.001), "m")
		await get_tree().process_frame
		_bake_rifle_idle()
		if not _ik_printed2:
			_ik_printed2 = true
			var la0: int = bone.get(_bone3(skel, "upperarm_l", "Bip01 L UpperArm", "mixamorig_LeftArm"), -1)
			var lh0: int = bone.get(_bone3(skel, "hand_l", "Bip01 L Hand", "mixamorig_LeftHand"), -1)
			print("DBG clip=", anim.assigned_animation if anim else "noanim", " q_leftarm=", skel.get_bone_pose_rotation(la0) if la0 >= 0 else "n/a", " hand_w=", (skel.global_transform * skel.get_bone_global_pose(lh0).origin) if lh0 >= 0 else "n/a", " gun_w=", gun.global_position if gun else "n/a")
			print("GUN_AFTER solve gun_pos=", gun.global_transform.origin, " anchor=", _gun_anchor, " fwd=", _gun_fwd, " ik_ov=", _ik_ov)


func set_long_gun(length: float):
	if gun and not real_gun:
		gun.scale.z = length


func flash():
	for key in _mats:
		var m = _mats[key]
		if m is StandardMaterial3D:
			m.emission_enabled = true
			m.emission = Color(1.0, 0.25, 0.15)
			m.emission_energy_multiplier = 1.6
	get_tree().create_timer(0.09).timeout.connect(_clear_flash)


func _clear_flash():
	for key in _mats:
		var m = _mats[key]
		if m is StandardMaterial3D:
			m.emission_enabled = false


var _tag_frames := 0

var _an_dbg := 0

# 27-12 (main): باراميترات التشغيل مش بتوصل في الويب — OS.get_cmdline_user_args() بتقرا
# سطر الأوامر بس، وبناء الويب بيتشغّل من URL. بنقرا ?name=1 كمان.
func _dbg_flag(n: String) -> bool:
	if OS.get_cmdline_user_args().has("--" + n):
		return true
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('%s')" % n, true)
		if v != null and str(v) != "" and str(v) != "0":
			return true
	return false

var _an_t := 0
func animate(delta: float, speed: float, stance: int, pitch: float, dead: bool):
	# 27-12 (main): قياس الأنيميشن كل ثانية — اسم الكليب الحالي والسرعة والمسافة من الكاميرا.
	if _dbg_flag("sidex") or _dbg_flag("anim"):
		_an_t += delta
		if _an_t >= 1.0:
			_an_t = 0.0
			var _cam := get_viewport().get_camera_3d()
			var _d := (_cam.global_position.distance_to(global_position) if _cam != null else -1.0)
			print("ANIM who=", name, " cur=", (human_anim.current_animation if human_anim != null else (anim.current_animation if anim != null else "?")),
				" speed=", snappedf(speed, 0.2), " stance=", stance, " dead=", dead, " cam_d=", snappedf(_d, 0.1),
				" skip=", (_d > 60.0 and _d > 0.0))

	if _an_dbg < 3 and OS.get_cmdline_user_args().has("--animprobe"):
		_an_dbg += 1
		print("ANIMATE_CALL speed=", snappedf(speed, 0.1), " blocky=", blocky, " human=", human, " anim_null=", (anim == null), " human_anim_null=", (human_anim == null))
	stance_now = stance
	# 27-12 (main): البعيد أكتر من ٦٠ متر من الكاميرا مش بيشغّل أنيميشن (توفير بطارية).
	var _c2 := get_viewport().get_camera_3d()
	if _c2 != null and _c2.global_position.distance_to(global_position) > 60.0:
		return
	# 23-12 (قرار main): أي ميش بيتولد بعد build يتوسم على طبقة الإضاءة (٤) أول ما يتولد.
	# أول ١٢٠ فريم بس — كفاية لأي جزء بيتأخر، وبعدها مفيش تكلفة.
	if _tag_frames < 120:
		_tag_frames += 1
		for _tm in find_children("*", "MeshInstance3D", true, false):
			if _tm.mesh != null and _tm.layers != 9:
				_tm.layers = 9
	if blocky >= 0:
		_blocky_animate(speed, stance, dead)
		return
	if human:
		_human_animate(speed, stance, dead)
		return
	# 27-12 (main): 23 ألف خطأ "Invalid access to property or key 'position' on Nil"
	# كل تشغيل. الحارس مكانه هنا — بعد مساري blocky/human، على المسار العظمي بس.
	# (النسخة الأولى كانت فوق فقفلت أنيميشن البشري — اتصلحت.)
	if not (is_instance_valid(hips) and is_instance_valid(torso) and is_instance_valid(arms)):
		return
	if anim:
		_play_clip(speed, dead)
		return
	var k = min(1.0, delta * 10.0)
	if dead:
		rotation.x = lerp(rotation.x, -PI / 2.0, min(1.0, delta * 5.0))
		position.y = lerp(position.y, 0.2, k)
		return
	breathe += delta
	phase += delta * speed * 2.2
	var swing = sin(phase) * clamp(speed / 6.0, 0.0, 1.0) * 0.8
	var hip_y = 0.95
	var lean = -0.05 - clamp(speed / 30.0, 0.0, 0.2)
	var bend = 0.0
	var thigh = 0.0
	if stance == 1:
		hip_y = 0.6
		lean = -0.3
		thigh = 1.0
		bend = -1.7
	var body_tilt = 0.0
	if stance == 2:
		body_tilt = -PI / 2.0
		hip_y = 0.95
		swing *= 0.4
		lean = 0.15
	rotation.x = lerp(rotation.x, body_tilt, k)
	position.y = lerp(position.y, 0.25 if stance == 2 else 0.0, k)
	position.z = lerp(position.z, 0.9 if stance == 2 else 0.0, k)
	var idle_breath = sin(breathe * 1.9) * 0.012 * (1.0 - clamp(speed / 4.0, 0.0, 1.0))
	hips.position.y = lerp(hips.position.y, hip_y + abs(cos(phase)) * 0.04 * clamp(speed, 0.0, 1.0) + idle_breath, k)
	torso.rotation.x = lerp(torso.rotation.x, lean, k)
	torso.rotation.y = lerp(torso.rotation.y, sin(phase * 0.5) * 0.06 * clamp(speed / 6.0, 0.0, 1.0), k)
	arms.rotation.x = pitch - torso.rotation.x + (PI / 2.0 if stance == 2 else 0.0)
	arms.rotation.z = lerp(arms.rotation.z, sin(breathe * 1.9 + 0.7) * 0.02, k)
	for i in 2:
		var s = swing if i == 0 else -swing
		legs[i].rotation.x = lerp(legs[i].rotation.x, thigh + s, k)
		knees[i].rotation.x = lerp(knees[i].rotation.x, bend - max(0.0, -s) * 1.2, k)


func kick():
	if gun:
		gun.position.z = -0.36
		var tw = create_tween()
		tw.tween_property(gun, "position:z", -0.42, 0.1)


# سرعات مرجعية للكليبات: كليب المشي معمول لسرعة ~1.5 م/ث والجري لـ~5.2 م/ث.
# سرعة التشغيل بتتظبط على سرعة الحركة الفعلية عشان الرجل ماتتزحلقش.
const WALK_REF_SPEED = 1.5
const RUN_REF_SPEED = 5.2


# الوقفة المسلّحة: الموديل مالوش كليب بندقية، فأقرب وقفة جاهزة في المكتبة هي تصويب المسدس
const ARM_CLIP := "RifleIdle"
const USE_BAKED_CLIP := false
const ARMS_DOWN_DEG := 6.0   # 23-12 (main ٩:٢٢): وقوف طبيعي — ٦° من العمودي مش ٤٢٫٤
const RIFLE_CLIP_PATH := "res://models/anim/rifle_idle.res"
static var _rifle_clip_logged := false
# موضع السلاح بالنسبة لعظمة اليد اليمين (مقيس في لفة التأليف — فضاء السكلتون)
const GUN_LOCAL_POS := Vector3(-15.78418, -0.533203, 3.097656)
const GUN_LOCAL_QUAT := Quaternion(0.62016, -0.07935, 0.641304, -0.444786)
var _gun_baked := false


# نحمّل كليب البندقية المؤلَّف في مكتبة الأنيميشن بتاعة الموديل
func _load_rifle_clip() -> void:
	if not USE_BAKED_CLIP:
		if not _rifle_clip_logged:
			_rifle_clip_logged = true
			print("RIFLE_CLIP skip USE_BAKED_CLIP=false")
		return
	# 23-12: الريج البشري مشغلته اسمها human_anim مش anim — كان بيخرج من هنا
	# فالكليب المطبوخ عمره ما اتشغّل، والوقفة فضلت T.
	var ap: AnimationPlayer = anim if anim != null else human_anim
	if ap == null or not ResourceLoader.exists(RIFLE_CLIP_PATH):
		print("RIFLE_CLIP skip ap=", ap, " exists=", ResourceLoader.exists(RIFLE_CLIP_PATH))
		return
	var a = load(RIFLE_CLIP_PATH)
	if a == null:
		print("RIFLE_CLIP load failed")
		return
	var lib: AnimationLibrary = ap.get_animation_library("")
	if lib == null:
		lib = AnimationLibrary.new()
		ap.add_animation_library("", lib)
	if not lib.has_animation(ARM_CLIP):
		lib.add_animation(ARM_CLIP, a)
	_gun_baked = lib.has_animation(ARM_CLIP)
	print("RIFLE_CLIP loaded=", _gun_baked, " tracks=", a.get_track_count() if a is Animation else -1)


func _idle_clip() -> String:
	if not _gun_baked:
		_load_rifle_clip()
	if _gun_baked:
		var ap2: AnimationPlayer = anim if anim != null else human_anim
		if ap2 != null and ap2.has_animation(ARM_CLIP):
			return ARM_CLIP
	# كليب Pistol_Idle/Pistol_Aim_Neutral مش صالحين: الأول بيحط الإيدين على مسدس والجذع ملفوف،
	# والتاني بيرقّد الجسم. مفيش كليب بندقية في المكتبة، فالبوز بيتعمل على العظام.
	return CLIP_IDLE


func _play_clip(speed: float, dead: bool):
	# 26-12 (main ٧:٠٠): الريج البشري مشغلته `human_anim` مش `anim` — كل النداءات
	# هنا كانت على `anim` = null ⇒ "Nonexistent function" كل فريم والكليب عمره ما
	# اتشغّل، فالشخصية واقفة T-Pose. بنحل المشغّل مرة واحدة.
	var ap: AnimationPlayer = anim if anim != null else human_anim
	if ap == null:
		return
	var wanted := "Idle"
	var rate := 1.0
	if dead:
		if ap.has_animation(CLIP_DEATH):
			ap.play(CLIP_DEATH, 0.15)
		ap.speed_scale = 1.0
		return
	elif stance_now == 2:
		wanted = CLIP_WALK
		rate = clamp(speed / 1.2, 0.4, 1.0)
	elif stance_now == 1:
		if speed < 0.35:
			wanted = _idle_clip()
			rate = 1.0
		else:
			wanted = CLIP_WALK
			rate = clamp(speed / 2.0, 0.6, 1.5)
	elif speed > 5.5:
		wanted = CLIP_RUN
		rate = clamp(speed / 6.0, 0.7, 1.4)
	elif speed > 3.0:
		wanted = CLIP_RUN
		rate = clamp(speed / 4.0, 0.7, 1.4)
	elif speed > 0.25:
		wanted = CLIP_WALK
		rate = clamp(speed / 1.5, 0.55, 1.8)
	else:
		wanted = _idle_clip()
		rate = 1.0
	if ap.has_animation(wanted):
		if ap.assigned_animation != wanted:
			var blend := 0.0 if _first_clip else 0.18
			# 27-12 (main): قياس انتقال الأنيميشن — مدة الـblend + الفرق الزمني
			# بين آخر تبديل والتبديل ده (لو صغير جدًا يبقى الحالة بتترجّع وتروح).
			var _now_ms := Time.get_ticks_msec()
			if _ab_to != "":
				print("ANIM_BLEND from=", _ab_to, " to=", wanted, " gap_ms=", _now_ms - _ab_t0, " blend_cfg_ms=", int(blend * 1000.0), " speed=", snappedf(speed, 0.1), _anim_mem_tag())
			_ab_to = wanted
			_ab_t0 = _now_ms
			ap.play(wanted, blend)
			print("RIG_ANIM play=", wanted, " player=", ap.name, " speed=", snappedf(speed, 0.1), " rate=", snappedf(rate, 0.2))
			_first_clip = false
		ap.speed_scale = rate
		return
	var fallback := "Idle"
	if speed > 2.6:
		fallback = "Run"
	elif speed > 0.25:
		fallback = "Walk"
	for clip in ap.get_animation_list():
		if clip.to_lower().contains(fallback.to_lower()):
			if ap.assigned_animation != clip:
				ap.play(clip, 0.18)
			ap.speed_scale = rate
			return


# إضافات فوق الأنيميشن: انحناء (نص) وانبطاح (رقود) — مش في الموديل، فبنعملها على العظام
var lod_skip := false  # بعيد عن اللاعب: منعملش IK ولا تثبيت على الأرض (تكلفة عالية بلا فايدة)


static var perf_us := 0
static var perf_frames := 0



# 27-12: MEMT — ذاكرة العملية كل ٥ ث. بيطبع افتراضي (بدون فلاج) عشان يتشاف
# من launcher الموبايل اللي مابيبعتش arguments. ريج واحد بس بيطبع (static guard).
static var _mem_owner_id := 0
var _mem_next_ms := 0

func _rss_mb() -> int:
	# ٢٧-١٢: اتشالت قراءة /proc نهائيًا. على أندرويد كانت بتعمل حلقة eof_reached
	# لا نهائية (تجميد ٤٣ ث)، وعلى الديسكتوب الرقم مش مطلوب. الرقم المتاح
	# للمقارنة هو MEM_STATIC_MB من Performance.MEMORY_STATIC.
	return -1

func _mem_tick() -> void:
	if _mem_owner_id == 0:
		_mem_owner_id = get_instance_id()
	if _mem_owner_id != get_instance_id():
		return
	var now := Time.get_ticks_msec()
	if now < _mem_next_ms:
		return
	_mem_next_ms = now + 5000
	print("MEMT t_ms=", now, " static_mb=", int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576), " os_static_mb=", int(OS.get_static_memory_usage() / 1048576), " objects=", int(Performance.get_monitor(Performance.OBJECT_COUNT)), " rnd_objects=", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), " vid_mb=", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576), " tex_mb=", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576))

var _anim_t0 := -1


func _process(delta: float):
	if _anim_t0 < 0:
		_anim_t0 = Time.get_ticks_msec()
	var _el := (Time.get_ticks_msec() - _anim_t0) / 1000.0
	if _el <= 5.0 and anim != null:
		print("ANIM t=%.1f clip=%s" % [_el, anim.current_animation])
	if model_path_override != "":
		_override_state_clip()
	# 28-12: الماسورة بتتحسب من السلاح نفسه (المقبض + اتجاه الماسورة × طولها) — مش من الإيد + تخمين.
	if muzzle != null and is_instance_valid(muzzle) and gun != null and real_gun:
		if not _axes_cached:
			_gun_axes_local(gun)
		if _axes_cached:
			var gw: Vector3 = gun.global_transform * _gun_grip_local(gun)
			var bw: Vector3 = (gun.global_transform.basis * _barrel_local).normalized()
			muzzle.global_position = gw + bw * _barrel_len
	elif muzzle != null and is_instance_valid(muzzle) and skel != null and _muzzle_bone >= 0:
		var mxf := skel.global_transform * skel.get_bone_global_pose(_muzzle_bone)
		var fwd2: Vector3 = skel.global_transform.basis.z
		# البندقية في موديل الفرعون مرفوعة لفوق — الوميض يتزحزح مع ماسورتها مش يفضل عند البطن.
		muzzle.global_position = mxf.origin + fwd2.normalized() * 0.18 + Vector3(0, 0.85, 0)
	_mem_tick()
	var _t0 := Time.get_ticks_usec()
	_rig_frame(delta)
	_human_follow_gun()
	perf_us += Time.get_ticks_usec() - _t0
	perf_frames += 1


var _dbg_rig := 0
func _rig_frame(delta: float):
	_dbg_rig += 1
	if _dbg_rig == 30 or _dbg_rig == 90:
		print("RIGDBG frame=", _dbg_rig, " skel=", (skel != null), " lod_skip=", lod_skip, " stance=", stance_now, " bone=", bone.size(), " rest=", _arm_rest.size())
	if skel == null or lod_skip:
		return
	# 23-12 (T-pose): تصحيح الكتف بعد ما الأنيميشن يكتب العظام — كل فريم
	if stance_now == 0 and _last_speed <= 0.25 and not OS.get_cmdline_user_args().has("--noarmfix"):
		var la2 := _arm_bone(skel, "Left")
		var ra2 := _arm_bone(skel, "Right")
		if la2 >= 0 and ra2 >= 0:
			var lf2 := _fore_bone(skel, "Left")
			var rf2 := _fore_bone(skel, "Right")
			if lf2 >= 0 and rf2 >= 0:
				var lh2 := _hand_bone(skel, "Left")
				var rh2 := _hand_bone(skel, "Right")
				# اتجاهات الهدف بتتحسب في WORLD الأول وبعدين تتحوّل لفضاء الهيكل —
				# الهيكل العسكري مش محوره Y لفوق، فـ«-Y في فضاء الهيكل» طلعت فوق
				# (الكادر v16 ورّى الدراعين مرفوعين). الاتجاه اللي يهم هو اللي في الصورة.
				var inv_b: Basis = skel.global_transform.basis.inverse()
				if _dbg_arm % 60 == 0:
					print("ARM_PRE ", _arm_angle(skel, la2, lf2), " / ", _arm_angle(skel, ra2, rf2))
				_aim_dir(skel, la2, lf2, (inv_b * Vector3(0.10, -1.0, 0.0)).normalized())
				# 23-12: الإيد اليمين بقت برّه الفخذ ٨–١٠ سم عشان السلاح يبقى ممسوك
				# ومش مدفون في الرجل (كاميرا اللعب ورا اللاعب).
				_aim_dir(skel, ra2, rf2, (inv_b * Vector3(-0.18, -1.0, 0.0)).normalized())
				# 23-12: العضد لوحده كان بينزل والساعد بيفضل مفرود برّه (زي ما الكادر
				# ورّى) — فالساعد كمان بيتوجّه على نفس الاتجاه من الكوع.
				if lh2 >= 0 and rh2 >= 0:
					_aim_dir(skel, lf2, lh2, (inv_b * Vector3(0.06, -1.0, -0.34)).normalized())
					_aim_dir(skel, rf2, rh2, (inv_b * Vector3(-0.06, -1.0, -0.34)).normalized())
				_dbg_arm += 1
				if _dbg_arm % 60 == 1:
					print("ARM_ANGLE ", _arm_angle(skel, la2, lf2), " / ", _arm_angle(skel, ra2, rf2))
				# 23-12 (main ١٠:٤٩): «وقف عن تلف الصوابع بالكود». القبض بقى من كليب
				# جاهز: Universal Animation Library (Quaternius، CC0) — Pistol_Idle_Loop،
				# بيتعمله ريتارجت على الريك العسكري كل فريم (باسلوب الدلتا من الريست).
				_ual_arm_pose()
				_fixed_grip()
	# 26-12 (طلب main): ارتداد الجسم عند الإصابة — ≤ ٠٫٣ ث، مايقطعش الحركة.
	# 26-12 (عيب مقاس بالكادر): _pose_add بتضرب في البوز الحالي كل فريم ⇒ تراكم.
	# خفض الجسم بعد ١٦ فريم طوى الجسم أفقي (٨°×١٦ على الحوض) والدراعات لفت (٢٤°×١٦)
	# فطلعت T-pose. الحل: الوضع بيتجمع في قاموس ثم بيتكتب مرة واحدة من الريست (مطلق).
	_stance_begin()
	if _hit_t >= 0.0:
		_hit_t += delta
		if _hit_t >= HIT_DUR:
			_hit_t = -1.0
		else:
			var _hk: float = 1.0 - _hit_t / HIT_DUR
			var _ha: float = deg_to_rad(15.0) * _hk * _hit_amt
			_stance_add("mixamorig_Spine1", Vector3(-_ha, 0, 0), Vector3.ZERO)
			_stance_add("mixamorig_Head", Vector3(_ha * 0.7, 0, 0), Vector3.ZERO)
			_hit_arm = _ha * 0.5
	var k = min(1.0, delta * 9.0)
	crouch_w = lerp(crouch_w, 1.0 if stance_now == 1 else 0.0, k)
	prone_w = lerp(prone_w, 1.0 if stance_now == 2 else 0.0, k)
	if crouch_w < 0.01 and prone_w < 0.01:
		_stance_reset()
		_stance_apply()
		_clamp_to_ground(delta)
		_update_ik_targets()
		_pose_rifle_hold()
		_fixed_grip(0.5)
		_tick_gun()
		return
	_stance_add("mixamorig_Hips", Vector3(deg_to_rad(8.0) * crouch_w + deg_to_rad(-84.0) * prone_w, 0, 0),
		Vector3(0, -0.34 * crouch_w - 0.30 * prone_w, 0))
	for b in ["mixamorig_LeftUpLeg", "mixamorig_RightUpLeg"]:
		_stance_add(b, Vector3(deg_to_rad(46.0) * crouch_w + deg_to_rad(6.0) * prone_w, 0, 0), Vector3.ZERO)
	for b in ["mixamorig_LeftLeg", "mixamorig_RightLeg"]:
		_stance_add(b, Vector3(deg_to_rad(-72.0) * crouch_w + deg_to_rad(-14.0) * prone_w, 0, 0), Vector3.ZERO)
	_stance_add("mixamorig_Spine", Vector3(deg_to_rad(6.0) * crouch_w + deg_to_rad(-8.0) * prone_w, 0, 0), Vector3.ZERO)
	_stance_apply()
	_ual_arm_pose()
	_pose_rifle_hold()
	_tick_gun()
	_clamp_to_ground(delta)

# يخلي أطراف الجسم تلمس الأرض: بيقيس أقل نقطة في العظام ويحرك الموديل عليها
func _clamp_to_ground(_delta: float):
	if model_node == null or skel == null or bone.is_empty():
		return
	var lowest := INF
	for b in ["mixamorig_LeftToe_End", "mixamorig_RightToe_End", "mixamorig_LeftFoot", "mixamorig_RightFoot", "mixamorig_Hips", "mixamorig_Head"]:
		if not bone.has(b):
			continue
		var gp = skel.global_transform * skel.get_bone_global_pose(bone[b]).origin
		lowest = min(lowest, gp.y)
	if lowest == INF:
		return
	var fix: float = (global_position.y + 0.02) - lowest
	model_node.position.y = clamp(model_node.position.y + fix * 0.35, -0.95, 0.55)


# 26-12: مجمّع وضع الوقوف/الانبطاح/الإصابة — يُكتب مرة واحدة كل فريم من الريست.
# السبب: _pose_add إضافية، فتكرارها كل فريم على نفس العظم بيراكم الدوران.
var _stance_acc := {}
var _stance_on := false
var _hit_arm := 0.0

func _stance_begin() -> void:
	_stance_acc.clear()
	_hit_arm = 0.0


func _stance_add(bone_name: String, rot: Vector3, pos: Vector3) -> void:
	var cur: Array = _stance_acc.get(bone_name, [Vector3.ZERO, Vector3.ZERO])
	_stance_acc[bone_name] = [Vector3(cur[0]) + rot, Vector3(cur[1]) + pos]


func _stance_apply() -> void:
	if skel == null:
		return
	for bn in _stance_acc.keys():
		var i: int = _bone_idx(String(bn))
		if i < 0:
			continue
		var rest: Transform3D = skel.get_bone_rest(i)
		var acc: Array = _stance_acc[bn]
		var q: Quaternion = rest.basis.get_rotation_quaternion() * Quaternion.from_euler(acc[0])
		skel.set_bone_pose_rotation(i, q)
		if acc[1] != Vector3.ZERO:
			skel.set_bone_pose_position(i, rest.origin + acc[1])
	_stance_on = true
	# ارتداد الإصابة على الدراع بيتضاف فوق قبضة السلاح (مش من الريست)
	if _hit_arm > 0.0001:
		_pose_add("mixamorig_RightArm", Vector3(_hit_arm, 0, 0), Vector3.ZERO)


func _stance_reset() -> void:
	if not _stance_on or skel == null:
		return
	for bn in ["mixamorig_Hips", "mixamorig_LeftUpLeg", "mixamorig_RightUpLeg", "mixamorig_LeftLeg",
			"mixamorig_RightLeg", "mixamorig_Spine", "mixamorig_Spine1", "mixamorig_Neck", "mixamorig_Head"]:
		var i: int = _bone_idx(bn)
		if i < 0:
			continue
		var rest: Transform3D = skel.get_bone_rest(i)
		skel.set_bone_pose_rotation(i, rest.basis.get_rotation_quaternion())
		skel.set_bone_pose_position(i, rest.origin)
	_stance_on = false


func hit(amount: float = 1.0) -> void:
	# 26-12 (طلب main): ارتداد الجسم عند الإصابة. ≤ ٠٫٣ ث، إضافي فوق أي وضع (وقوف/انبطاح).
	_hit_t = 0.0
	_hit_amt = clampf(amount, 0.0, 2.0)


func hit_active() -> bool:
	return _hit_t >= 0.0



# 26-12 (عيب مقاس): _pose_add كانت بتدور على أسماء mixamorig_* بس. الريج العسكري أسماء
# عظامه Bip01 * ⇒ كل وضع بيعتمد على mixamorig (الانبطاح · خفض الجسم · ارتداد الإصابة)
# كان بيرجع في صمت. الجدول ده بيوصل الاسمين لنفس العظم.
const BONE_ALIAS := {
	"mixamorig_Hips": "Bip01 Pelvis",
	"mixamorig_Spine": "Bip01 Spine",
	"mixamorig_Spine1": "Bip01 Spine1",
	"mixamorig_Spine2": "Bip01 Spine2",
	"mixamorig_Neck": "Bip01 Neck",
	"mixamorig_Head": "Bip01 Head",
	"mixamorig_LeftArm": "Bip01 L UpperArm",
	"mixamorig_RightArm": "Bip01 R UpperArm",
	"mixamorig_LeftForeArm": "Bip01 L Forearm",
	"mixamorig_RightForeArm": "Bip01 R Forearm",
	"mixamorig_LeftHand": "Bip01 L Hand",
	"mixamorig_RightHand": "Bip01 R Hand",
	"mixamorig_LeftUpLeg": "Bip01 L Thigh",
	"mixamorig_RightUpLeg": "Bip01 R Thigh",
	"mixamorig_LeftLeg": "Bip01 L Calf",
	"mixamorig_RightLeg": "Bip01 R Calf",
	"mixamorig_LeftFoot": "Bip01 L Foot",
	"mixamorig_RightFoot": "Bip01 R Foot",
}


func _bone_idx(bone_name: String) -> int:
	if bone.has(bone_name):
		return int(bone[bone_name])
	if BONE_ALIAS.has(bone_name):
		var alt: String = BONE_ALIAS[bone_name]
		if bone.has(alt):
			return int(bone[alt])
	return -1

func _pose_add(bone_name: String, rot: Vector3, pos: Vector3):
	var i: int = _bone_idx(bone_name)
	if i < 0:
		return
	var q = Quaternion.from_euler(rot)
	skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i) * q)
	if pos != Vector3.ZERO:
		skel.set_bone_pose_position(i, skel.get_bone_pose_position(i) + pos)


static var _rig_mat_cache := {}
static var _rig_mat_created := 0
static var _rig_mat_cached := 0

func _mat(color: Color, rough: float, metallic: float = 0.0, rim: float = 0.0):
	# 27-12: كاش — كل ريج كان بيعمل نسخته من نفس المادة.
	var mkey := "r|%s|%.4f|%.4f|%.4f" % [color.to_html(), rough, metallic, rim]
	var mhit = _rig_mat_cache.get(mkey)
	if mhit != null:
		_rig_mat_cached += 1
		return mhit
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.7
	_rig_mat_created += 1
	_rig_mat_cache[mkey] = m
	return m


# تثبيت القدمين: أقل نقطة من عظام القدمين تتحط على مستوى أصل الشخصية
# (مش AABB — الـAABB للشبكة المكشّفة بيرجّع وضعية البايند مش الوضعية الحالية)
func _plant_feet() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if model_node == null or skel == null:
		return
	var low := 1e9
	for bname in ["mixamorig_LeftFoot", "mixamorig_RightFoot", "mixamorig_LeftToeBase", "mixamorig_RightToeBase"]:
		var bi := skel.find_bone(bname)
		if bi < 0:
			continue
		var wy: float = (skel.global_transform * skel.get_bone_global_pose(bi).origin).y
		low = minf(low, wy)
	if low < 1e8:
		var offset: float = global_position.y - low
		model_node.position.y += offset
		print("FOOT_PLANT offset=", snappedf(offset, 0.01), " foot_y=", snappedf(low, 0.01), " rig_y=", snappedf(global_position.y, 0.01))


func _pivot(parent: Node, at: Vector3):
	var n = Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


func _emit(joint: Node, mat_key: String, mesh: Mesh, xform: Transform3D):
	var key = joint.name + "|" + mat_key
	if not _st.has(key):
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
	_st[key].append_from(mesh, 0, xform)


func _limb(joint: Node, mat_key: String, from: Vector3, to: Vector3, radius: float):
	var dir = to - from
	var q = Quaternion(Vector3.UP, dir.normalized())
	_emit(joint, mat_key, _capsule_mesh(radius, dir.length() + radius * 2.0), Transform3D(Basis(q), (from + to) / 2.0))


func _box_mesh(dims: Vector3) -> Mesh:
	var m = BoxMesh.new()
	m.size = dims
	return m


func _capsule_mesh(radius: float, height: float) -> Mesh:
	var m = CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 12
	m.rings = 4
	return m


func _sphere_mesh(radius: float) -> Mesh:
	var m = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 14
	m.rings = 7
	return m


# ===================== شخصيات Kenney Blocky (CC0) =====================
# ٦ ميش لكل موديل، ٢٧ حركة، مواد KHR_materials_unlit. بنحوّلها لمضاءة حقيقية
# عشان تندمج مع ضوء العالم والضباب بدل ما تبان مسطّحة زي الاستيكر.
func _build_blocky():
	var idx: int = clampi(blocky, 0, BLOCKY_N - 1)
	var path: String = BLOCKY_DIR + "character-" + String.chr(97 + idx) + ".glb"
	if not ResourceLoader.exists(path):
		print("BLOCKY_MISSING path=", path)
		return
	blocky_model = load(path).instantiate()
	add_child(blocky_model)
	# مقياس الطول الحقيقي لـ١٫٨٠ م زي العسكري
	var mn := 1e9
	var mx := -1e9
	var n_mesh := 0
	for mi in blocky_model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		n_mesh += 1
		var ab: AABB = m3.get_aabb()
		for k in 8:
			var corner: Vector3 = ab.position + Vector3(ab.size.x * (k & 1), ab.size.y * ((k >> 1) & 1), ab.size.z * ((k >> 2) & 1))
			var wy: float = (m3.global_transform * corner).y
			mn = minf(mn, wy)
			mx = maxf(mx, wy)
	var raw_h: float = mx - mn
	var sc: float = 1.0
	if raw_h > 0.2:
		sc = TARGET_HEIGHT / raw_h
		blocky_model.scale = Vector3(sc, sc, sc)
	# المواد: نفس تكستشر الموديل بس مضاء
	var mats: Array[StandardMaterial3D] = []
	for mi2 in blocky_model.find_children("*", "MeshInstance3D", true, false):
		var m4 := mi2 as MeshInstance3D
		var src = m4.get_active_material(0)
		var nm := StandardMaterial3D.new()
		if src is StandardMaterial3D:
			nm.albedo_texture = (src as StandardMaterial3D).albedo_texture
			nm.albedo_color = (src as StandardMaterial3D).albedo_color
		nm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		nm.roughness = 0.9
		nm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m4.material_override = nm
		mats.append(nm)
	blocky_mats = mats
	# الحركات
	var found := blocky_model.find_children("*", "AnimationPlayer", true, false)
	if found.size() > 0:
		blocky_anim = found[0] as AnimationPlayer
		blocky_clips.clear()
		for c in blocky_anim.get_animation_list():
			blocky_clips.append(str(c))
			var a: Animation = blocky_anim.get_animation(c)
			a.loop_mode = Animation.LOOP_NONE if str(c) == "die" else Animation.LOOP_LINEAR
		if blocky_anim.has_animation("idle"):
			blocky_anim.play("idle", 0.0)
			blocky_cur = "idle"
	# فوهة السلاح: نقطة في إيده اليمين عشان spawn_shot وفلاش الطلقة
	muzzle = _pivot(self, Vector3(0.22, 1.32, -0.55))
	print("BLOCKY_BUILD idx=", idx, " path=", path, " meshes=", n_mesh, " raw_h=", snappedf(raw_h, 0.01),
		" scale=", snappedf(sc, 0.0001), " clips=", blocky_clips.size())


var blocky_mats: Array[StandardMaterial3D] = []


func _blocky_animate(speed: float, stance: int, dead: bool):
	if blocky_anim == null:
		return
	var wanted := "idle"
	var rate := 1.0
	if dead:
		wanted = "die"
	elif stance >= 1:
		wanted = "sit"
	elif speed > 5.2:
		wanted = "sprint"
		rate = clampf(speed / 6.0, 0.7, 1.4)
	elif speed > 0.25:
		wanted = "walk"
		rate = clampf(speed / 1.5, 0.55, 1.8)
	if not blocky_anim.has_animation(wanted):
		wanted = "idle"
	if blocky_cur != wanted:
		# 27-12 (main): قياس انتقال الأنيميشن على مسار blocky.
		var _now3 := Time.get_ticks_msec()
		if _ab_to != "":
			print("ANIM_BLEND from=", _ab_to, " to=", wanted, " gap_ms=", _now3 - _ab_t0, " blend_cfg_ms=150 speed=", snappedf(speed, 0.1), _anim_mem_tag())
		_ab_to = wanted
		_ab_t0 = _now3
		blocky_anim.play(wanted, 0.15)
		blocky_cur = wanted
	blocky_anim.speed_scale = rate


# ===================== بشري حقيقي: Quaternius CC0 =====================
func _build_human():
	# 29-12: الشخصية المختارة من شاشة الاختيار توصل للماتش. كانت بتتحفظ في Settings
	# ومحدش بيقراها، فالماتش كان بيفضل على الموديل الافتراضي.
	if human_override == "" and String(Settings.character_path) != "":
		human_override = String(Settings.character_path)
		print("HUMAN_FROM_SETTINGS path=", human_override)
	# 23-12 09:42: الجندي اتظبط موديل+تكستشر، بس إعادة استهداف الأنيميشن لسه بتطلع أوضاع غلط (إيدين T ورجلين متفتحة)
	# ⇒ المدني شغال، والجندي بيتفعّل بسطر واحد لما الـretarget يظبط
	# 26-12 (قرار مهند: «حط كل حاجة قوية عندنا»): الروستر كله بيتوزع على المقاتلين —
	# ٨ KayKit + ١٢ Rocketbox = ٢٠ شكل. كل ريـج بياخد التالي في القائمة (ثابت لكل مقاتل).
	var path := HUMAN_KAYKIT if force_military else HUMAN_CASUAL
	# ٢٨-١٢ (main ١٠:٥٢): البوتات بقت مصريين — نفس هيكل soldier (٦٦ عظمة) فبيورثوا الأنيميشن.
	var _pb2 := get_parent()
	if _pb2 != null and "target" in _pb2:
		var _bi: int = int(abs(hash(str(_pb2.name) + str(_pb2.get_instance_id())))) % EGY_BOTS.size()
		path = EGY_BOTS[_bi]
		print("BOT_EGY model=", path)
	if human_override != "":
		path = human_override
	if force_military:
		path = ROSTER[_roster_next % ROSTER.size()]
		_roster_next += 1
	# 23-12 (main ٥:٠١): أفاتار Rocketbox. الـFBX مش بيتستورد في وضع headless،
	# فبنقراه بـGLTFDocument مباشرة من نسخة GLB (اتحوّل بـFBX2glTF) — من غير أي
	# اعتماد على مرحلة الاستيراد.
	# 28-12: فرع Rocketbox كان بياخد الأولوية على الشخصية المختارة.
	if rb_avatar != "" and not force_military and human_override == "":
		var rbglb := RB_DIR + rb_avatar + ".glb"
		var rbm := _load_gltf_direct(rbglb)
		if rbm != null:
			_rb_built = true
			_rb_used = true
			rb_model = rbm
			print("RB_LOADED ", rbglb, " children=", rbm.get_child_count())
		else:
			print("RB_MISSING ", rbglb)
	var _direct_model: Node3D = null
	if not ResourceLoader.exists(path):
		# 26-12 (قياس): الملف موجود على الديسك من غير `.import` (كلون نضيف أو استيراد
		# لسه ما جاش) ⇒ ResourceLoader.exists() بيرجع false واللاعب بيطلع **بلا جسم**:
		# rig.visible=true وكل ميشاته in_tree=false. بنحمّل الـglb مباشرة ونكمّل نفس المسار.
		_direct_model = _load_gltf_direct_scene(path)
		if _direct_model == null:
			print("HUMAN_MISSING path=", path)
			return
		print("HUMAN_DIRECT path=", path, " children=", _direct_model.get_child_count())
	human = true
	if _direct_model != null:
		human_model = _direct_model
	elif _rb_built and rb_model != null:
		human_model = rb_model
		rb_model = null
		_rb_built = false
	else:
		human_model = load(path).instantiate()
	# موديل Quaternius واخد +Z قدام، واللاعب بيمشي على -Z → نلفّه ١٨٠
	human_model.rotation.y = PI
	add_child(human_model)
	# 23-12 (main ٩:٢٢): الأنيميشن بيتطبق بعد تصحيح _rig_frame لأنه بياخد الأولوية
	# الافتراضية ٠ — وset_process_priority(100) كانت بتتنادى في مسار MODEL_PATH بس.
	# ده كان سبب إن التصحيح بيتحسب وبيتطبع ٥٫٧° وبعدين الكليب بيمسحه قبل الرسم.
	set_process_priority(200)
	# 23-12: نفس ثقب الـskel — model_node كان بيتسند في مسار MODEL_PATH بس،
	# فكل اللي بيعتمد عليه (_clamp_to_ground) كان متعطّل للاعب البشري.
	model_node = human_model
	print("HUMAN_NODE set model_node=", model_node != null, " pos=", human_model.global_position)
	# 23-12: مسار الأفاتار البشري كان **مش بيسند skel خالص** (الاسناد الوحيد في build()
	# لمسار MODEL_PATH) — فكل تصحيحات العظام (الكتف/الـIK/الانحناء) كانت بتتخطى.
	var hsks := human_model.find_children("*", "Skeleton3D", true, false)
	if hsks.size() > 0:
		skel = hsks[0]
		for i in skel.get_bone_count():
			bone[skel.get_bone_name(i)] = i
		print("HUMAN_SKEL bones=", skel.get_bone_count(), " name=", skel.name, " path=", skel.get_path())
		var names2 := []
		for x in hsks:
			names2.append(str((x as Skeleton3D).name) + ":" + str((x as Skeleton3D).get_bone_count()))
		print("HUMAN_SKS n=", hsks.size(), " ", names2)
		for mi3 in human_model.find_children("*", "MeshInstance3D", true, false):
			var m3b := mi3 as MeshInstance3D
			print("HUMAN_SKIN mesh=", m3b.name, " skel=", m3b.skeleton, " skin=", m3b.skin != null, " surf=", m3b.mesh.get_surface_count() if m3b.mesh != null else -1)
		# 24-12: glb اللاعب مفيهوش أي صورة (صفر png/jpeg جواه) ⇒ الجسم رمادي.
		# بنركّب تكستشر جسم sm002 اللي عندنا (نفس الـUV) على كل أسطح الموديل.
		var _bt = load("res://models/char/military/Military_Rig_sm002_body_color_acu.png")
		if _bt != null:
			var _bm := StandardMaterial3D.new()
			_bm.albedo_texture = _bt
			_bm.albedo_color = Color(0.58, 0.47, 0.40)
			_bm.roughness = 0.85
			_bm.metallic = 0.0
			var _n_tex := 0
			var _head_tex = load("res://models/char/military/Military_Rig_sm002_head_color.png")
			var _hm := StandardMaterial3D.new()
			if _head_tex != null:
				_hm.albedo_texture = _head_tex
				_hm.albedo_color = Color(0.72, 0.60, 0.52)
				_hm.roughness = 0.85
			var _surf_names: Array = []
			for mi4 in human_model.find_children("*", "MeshInstance3D", true, false):
				var _m5 := mi4 as MeshInstance3D
				if _m5 == null or _m5.mesh == null:
					continue
				for _s5 in _m5.mesh.get_surface_count():
					var _sm = _m5.mesh.surface_get_material(_s5)
					var _sn := String((_sm as Material).resource_name) if _sm != null else "none"
					_surf_names.append(_sn)
					if _sn.to_lower().contains("head") and _head_tex != null:
						_m5.set_surface_override_material(_s5, _hm)
					else:
						_m5.set_surface_override_material(_s5, _bm)
				_n_tex += 1
			print("HUMAN_TEX applied_meshes=", _n_tex, " surfaces=", _surf_names, " head_tex=", _head_tex != null)
		else:
			print("HUMAN_TEX tex=null")
		var nmdump := []
		for i in skel.get_bone_count():
			nmdump.append(str(i) + ":" + skel.get_bone_name(i))
		print("HUMAN_BONES ", ", ".join(nmdump))
	else:
		print("HUMAN_SKEL none")
	var mn := 1e9
	var mx := -1e9
	for mi in human_model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		var ab: AABB = m3.get_aabb()
		for k in 8:
			var corner: Vector3 = ab.position + Vector3(ab.size.x * (k & 1), ab.size.y * ((k >> 1) & 1), ab.size.z * ((k >> 2) & 1))
			var wy: float = (m3.global_transform * corner).y
			mn = minf(mn, wy)
			mx = maxf(mx, wy)
	var raw_h: float = mx - mn
	if _rb_used:
		print("RB_DEBUG raw_h=", snappedf(raw_h, 0.001), " mn=", snappedf(mn, 0.001), " mx=", snappedf(mx, 0.001), " parent_pos=", human_model.position, " rot_y=", human_model.rotation.y)
	var sc := 1.0
	# 23-12 (main ٥:١٦): موديل Rocketbox بيطلع من GLTFDocument بمقاسه الحقيقي (متر)،
	# و`get_aabb()` على الميشات المسنّنة بيرجّع صندوق الـbind pose مش الجسم الكامل
	# (قاس ٠٫٣٤ لموديل طوله ١٫٨) ⇒ التحجيم بيطلع ٥٫٣× والكاميرا تدخل جوّه.
	# للأفاتار بنسيب المقاس الأصلي، والتصغير/التكبير يتحدد من AABB الهيكل العظمي.
	if _rb_used:
		var sk2 = human_model.find_children("*", "Skeleton3D", true, false)
		if sk2.size() > 0:
			var sk3 := sk2[0] as Skeleton3D
			var lo := 1e9
			var hi := -1e9
			for b in sk3.get_bone_count():
				var by: float = (sk3.global_transform * sk3.get_bone_global_pose(b).origin).y
				lo = minf(lo, by)
				hi = maxf(hi, by)
			var bh: float = hi - lo
			print("RB_BONES lo=", snappedf(lo, 0.001), " hi=", snappedf(hi, 0.001), " h=", snappedf(bh, 0.001))
			if bh > 0.5:
				sc = TARGET_HEIGHT / bh
				human_model.scale = Vector3(sc, sc, sc)
	elif raw_h > 0.2:
		sc = TARGET_HEIGHT / raw_h
		human_model.scale = Vector3(sc, sc, sc)
	# 23-12 (main ٢:٠٤): «رجليها مش لامسة الأرض». المقاس اتظبط بس الموديل ماتزحزحش،
	# فأقل نقطة فيه كانت فوق الصفر. بنقيس أقل Y محلي وننزّله على الأرض بالظبط.
	var lo_y := 1e9
	for mi2 in human_model.find_children("*", "MeshInstance3D", true, false):
		if mi2.mesh == null:
			continue
		var ab2: AABB = mi2.mesh.get_aabb()
		lo_y = minf(lo_y, (mi2.transform * ab2.position).y)
	if _rb_used:
		print("RB_DEBUG2 sc=", snappedf(sc, 0.0001), " lo_y=", snappedf(lo_y, 0.001), " pos_after=", human_model.position, " scale=", human_model.scale)
	if lo_y < 1e8:
		human_model.position.y -= lo_y * sc
		print("RIG_FEET lo_y=", snappedf(lo_y, 0.001), " offset_m=", snappedf(-lo_y * sc, 0.001))
	var aps = human_model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() == 0:
		# 26-12 (قياس): ملفات Rocketbox مفيهاش AnimationPlayer خالص ⇒ human_anim فضل null
		# و٤٢ سطر T-pose في التشغيل. بنضيف واحد ونربطه بالموديل، وبعدها نفس مسار الـrebind.
		var apn := AnimationPlayer.new()
		apn.name = "AnimPlayer"
		human_model.add_child(apn)
		aps = [apn]
		print("ANIMPLAYER_ADDED path=", path)
	if aps.size() > 0:
		human_anim = aps[0] as AnimationPlayer
		# 23-12 (main ٥:٠١): أفاتار Rocketbox بيستخدم نفس تسمية العظام (Bip01 Pelvis/Spine/…)
		# زي Military_Rig — يعني الكليبس تتركب عليه بإعادة كتابة مسار التراك بس، من غير
		# أي حسابات ريتارجت. ده اللي بيخلي الأفاتار يتحرك بدل ما يبقى تمثال.
		if (path.begins_with(RB_DIR) or _rb_used) and ResourceLoader.exists(MIL_ANIMS):
			_rebind_lib_to_model(human_model, human_anim, "rb", MIL_ANIMS)
			# 27-12 (main): كليبات UAL (Idle_Loop · Walk_Loop · Jog_Fwd_Loop · Sprint_Loop …)
			# على نفس هيكل Bip01 — كليب الوقوف الأصلي دراعاته مفرودة (T-pose).
			if ResourceLoader.exists(UAL_ANIMS):
				_rebind_lib_to_model(human_model, human_anim, "ual", UAL_ANIMS)
			human_prefix = "rb/"
			human_cur = ""
		if path == HUMAN_MILITARY and not _rb_used and ResourceLoader.exists(MIL_ANIMS):
			var lib: AnimationLibrary = load(MIL_ANIMS)
			if lib != null:
				human_anim.add_animation_library("mil", lib)
				human_prefix = "mil/"
				human_cur = ""
				print("MIL_ANIM_LIB clips=", lib.get_animation_list())
		human_clips.clear()
		for c in human_anim.get_animation_list():
			human_clips.append(str(c))
			var a: Animation = human_anim.get_animation(c)
			a.loop_mode = Animation.LOOP_LINEAR if str(c) != "HumanArmature|Man_Death" else Animation.LOOP_NONE
		# 23-12 (main ٢:١٠): «الشخصية واقفة غلط». السبب المقيس: بوز الرست في الموديل A-pose
		# (الدراع ٤٢° برة، من الكتف y=53.29 للكوع y=33.47 و z=∓)، وكل الكليبات الأصلية بتسيب
		# الدراع على نفس الوضع (حركة ٢.٣° بس) ⇒ تمثال. هنا بنخبز تصحيح «الدراع لتحت» في
		# كليبات الموديل الأصلية مرة واحدة وقت التحميل — مش بترقيع لكل فريم.
		var sks0 = human_model.find_children("*", "Skeleton3D", true, false)
		if sks0.size() > 0:
			# 23-12 (main ٩:٣٠): البيك -١١٤° ده اتظبط على الأفاتار المدني؛ مع الريج العسكري
			# طلّع الدراعين مرفوعين فوق الراس (كادر v18). اتقفل، والتصحيح بقى في _rig_frame.
			if not force_military:
				_arms_down_bake(sks0[0] as Skeleton3D, human_anim)
		if human_anim.has_animation("HumanArmature|Man_Idle"):
			human_anim.play("HumanArmature|Man_Idle", 0.0)
			human_cur = "HumanArmature|Man_Idle"
	# السلاح في إيده اليمين: BoneAttachment3D على عظمة الكف
	var sks = human_model.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		var sk := sks[0] as Skeleton3D
		var hand := -1
		var hand_names := []
		for b in sk.get_bone_count():
			var bn := sk.get_bone_name(b)
			hand_names.append(bn)
			if hand < 0 and bn.to_lower().contains("hand") and (bn.to_lower().contains("r") or bn.to_lower().contains("right")):
				hand = b
		print("HUMAN_BONES n=", sk.get_bone_count(), " names=", hand_names.slice(0, 12), " hand_idx=", hand)
		if hand >= 0:
			hand_skel = sk
			hand_bone = hand
			var g2 := Node3D.new()
			g2.name = "GunPivot"
			add_child(g2)
			gun = g2
			real_gun = _make_real_gun(g2, "ar")
			muzzle = _pivot(g2, Vector3(0, 0.02, -0.6))
			g2.scale = Vector3.ONE * 0.5
		# 23-12: مقاس العتاد محسوب من الموديل نفسه (مساحة العظام أصغر ١٠٠×)
		var local_h := 0.0
		for _mi in human_model.find_children("*", "MeshInstance3D", true, false):
			if _mi.mesh != null:
				var _ab: AABB = _mi.get_aabb()
				local_h = maxf(local_h, maxf(_ab.size.y, _ab.size.z))
		var unit: float = local_h / raw_h if raw_h > 0.01 else 0.01
		print("HUMAN_UNIT local_h=", snappedf(local_h, 0.0001), " raw_h=", snappedf(raw_h, 0.01), " unit=", snappedf(unit, 0.00001))
		if path == HUMAN_MILITARY:
			_apply_military_textures(human_model)
		elif path == HUMAN_CASUAL:
			_dress_military(human_model, sk, unit)
	call_deferred("_report_human_gun")
	_human_path = path
	print("HUMAN_BUILD path=", path, " raw_h=", snappedf(raw_h, 0.01), " scale=", snappedf(sc, 0.0001),
		" clips=", human_clips.size(), " gun=", real_gun)


func _arms_down_bake(sk: Skeleton3D, ap: AnimationPlayer) -> void:
	# 23-12 (main ٥:٥٣): القياس بالأداة الصح (`tools/armfit.gd` بعد `ap.stop()`):
	# الإيد في بوز الأفاتار **بدون أي تصحيح = ٠٫٨١٣** — يعني الهدف (٠٫٨٠) متحقق أصلًا،
	# وكل تصحيح «الدراع لتحت» كان بيبعّدها (١٫٢٦ ← ١٫٠٧ ← ١٫٢٢). التصحيح بيتقفل للأفاتار.
	var down := Vector3(0, -1, 0)
	for side in ["L", "R"]:
		var ub := sk.find_bone("Bip01 %s UpperArm" % side)
		var fb := sk.find_bone("Bip01 %s Forearm" % side)
		if ub < 0 or fb < 0:
			continue
		var pu: Vector3 = sk.get_bone_global_pose(ub).origin
		var pf: Vector3 = sk.get_bone_global_pose(fb).origin
		var dir := (pf - pu).normalized()
		var ax := dir.cross(down)
		if ax.length() < 0.0001:
			continue
		# 23-12 (main ٥:٥٣): رجوع لنسخة المحور العالمي — دي اللي طلعت ١٫٠٧/١٫١٧
		# (المحور المحلي طلّع ١٫٢٢/١٫٢٩ وده أسوأ). أي محاولة جديدة تبدأ من هنا.
		# 23-12 (منحنى المعايرة الفعلي في المشهد): كل ٢٠° بتنزّل الإيد ~٧ سم،
		# والإيد عند ٠° = ١٫٢٥٨ ⇒ عشان توصل ٠٫٨٠ لازم ~-١١٤°.
		var ang := deg_to_rad(-114.0)
		var w := Quaternion(ax.normalized(), ang)
		var pb := sk.get_bone_parent(ub)
		var qp := sk.get_bone_pose_rotation(pb) if pb >= 0 else Quaternion()
		var dl := qp.inverse() * w * qp
		var bname := sk.get_bone_name(ub)
		var touched := 0
		for nm in ap.get_animation_list():
			var ns := str(nm)
			if ns.begins_with("mil/"):
				continue
			var a: Animation = ap.get_animation(ns)
			for t in a.get_track_count():
				if a.track_get_type(t) != Animation.TYPE_ROTATION_3D:
					continue
				if not str(a.track_get_path(t)).ends_with(":" + bname):
					continue
				for k in a.track_get_key_count(t):
					var q: Quaternion = a.track_get_key_value(t, k)
					a.track_set_key_value(t, k, dl * q)
					touched += 1
		print("ARMS_DOWN ", side, " rest_dir=", dir.snapped(Vector3(0.01, 0.01, 0.01)), " corr_deg=", snappedf(rad_to_deg(ang), 0.1), " keys=", touched)


var rb_model: Node3D = null
var _rb_built := false
var _rb_used := false

# قراءة GLB وقت التشغيل بدون استيراد — GLTFDocument بيبني المشهد من الملف مباشرة.
static var _direct_packed := {}


# 26-12: تحميل مباشر مع كاش — كل مقاتل كان بيعيد قراءة الـglb من أوله (١٣٫٦ ميجا × ١٠)
# وده كان بيقتل العملية بالـOOM على السوفتوير. بنعمل PackedScene مرة واحدة وبنستنسخ منه.
func _load_gltf_direct_scene(res_path: String) -> Node3D:
	if _direct_packed.has(res_path):
		return (_direct_packed[res_path] as PackedScene).instantiate() as Node3D
	var n := _load_gltf_direct(res_path)
	if n == null:
		return null
	var ps := PackedScene.new()
	if ps.pack(n) == OK:
		_direct_packed[res_path] = ps
		n.free()
		return (ps as PackedScene).instantiate() as Node3D
	return n


func _load_gltf_direct(res_path: String) -> Node3D:
	if not FileAccess.file_exists(res_path):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(res_path), st)
	if err != OK:
		print("RB_GLTF_ERR ", err, " ", res_path)
		return null
	var scn := doc.generate_scene(st)
	_rb_fix_materials(scn as Node3D, res_path)
	return scn as Node3D


# 23-12 (main ٥:٢٠): الـGLB من FBX2glTF بيشاور على .tga مش موجودة ⇒ المادة فاضية
# والجسم بيطلع أبيض. هنا بنربط صور PNG اللي جنبه حسب اسم الميش (head / body).
func _rb_fix_materials(model: Node3D, res_path: String) -> void:
	if model == null:
		return
	var dir := res_path.get_base_dir()
	var color_body: Texture2D = null
	var color_head: Texture2D = null
	var dirh := DirAccess.open(dir)
	if dirh != null:
		for f in dirh.get_files():
			if not f.ends_with(".png"):
				continue
			# كل صور الـ١٢ أفاتار في نفس المجلد — ناخد صور الأفاتار الحالي بس.
			if rb_avatar != "" and not f.begins_with(rb_avatar + "_"):
				continue
			# 23-12: الصور دي لسه من غير .ctex، فـ`load()` بترجع null.
			# بنقراها كـImage ونعمل ImageTexture — نفس حل مشكلة البياض القديمة.
			var img := Image.load_from_file(ProjectSettings.globalize_path(dir + "/" + f))
			if img == null:
				continue
			var t: Texture2D = ImageTexture.create_from_image(img)
			if f.contains("head_color") and color_head == null:
				color_head = t
			elif f.contains("body_color") and color_body == null:
				color_body = t
	var fixed := 0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var want: Texture2D = color_head if String(m.name).to_lower().contains("head") else color_body
		if want == null:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = want
		mat.roughness = 0.85
		mat.metallic = 0.0
		m.material_override = mat
		fixed += 1
	print("RB_MAT meshes=", fixed, " head=", color_head != null, " body=", color_body != null)


func _rebind_lib_to_model(model: Node3D, ap: AnimationPlayer, lib_name: String, res_path: String) -> void:
	var lib: AnimationLibrary = load(res_path)
	if lib == null:
		print("REBIND_LIB_MISSING ", res_path)
		return
	var sks = model.find_children("*", "Skeleton3D", true, false)
	if sks.size() == 0:
		print("REBIND_NO_SKELETON")
		return
	var sk := sks[0] as Skeleton3D
	var rel := String(model.get_path_to(sk))
	# 23-12 (main ٥:٢٦): إعادة كتابة المسار لوحدها بتنقل الزوايا كما هي، وبوز الرست
	# مختلف بين الهيكلين ⇒ الجسم بينطبق على الأرض. التصحيح: q_new = rest_dst * rest_src⁻¹ * q_src
	var src_rest := {}
	var src_model := _load_gltf_direct(HUMAN_MILITARY.replace(".glb", ".glb"))
	if src_model != null:
		var ssks = src_model.find_children("*", "Skeleton3D", true, false)
		if ssks.size() > 0:
			var ssk := ssks[0] as Skeleton3D
			for b in ssk.get_bone_count():
				src_rest[ssk.get_bone_name(b)] = ssk.get_bone_rest(b).basis.get_rotation_quaternion()
		src_model.free()
	var dst_rest := {}
	for b in sk.get_bone_count():
		dst_rest[sk.get_bone_name(b)] = sk.get_bone_rest(b).basis.get_rotation_quaternion()
	print("REST_MAP src=", src_rest.size(), " dst=", dst_rest.size())
	var out := AnimationLibrary.new()
	var fixed := 0
	for nm in lib.get_animation_list():
		var a: Animation = (lib.get_animation(nm) as Animation).duplicate(true)
		for t in a.get_track_count():
			var tp := a.track_get_path(t)
			var bone := String(tp).get_slice(":", 1)
			if bone == "":
				continue
			a.track_set_path(t, NodePath(rel + ":" + bone))
			# 23-12 (main ٥:٥٦): المحاولة الوحيدة اتعملت — تعطيل تصحيح بوز الرست
			# كسر الجسم (رأس ٠٫٨٧ تحت الحوض ٠٫٩٠، رجل على ١٫١٠) ⇒ التصحيح رجع.
			# النتيجة المسجّلة: الإيد ١٫٢٦/١٫٣٥ والمطلوب ٠٫٨٠. البند بيفضل مفتوح بالرقم.
			if src_rest.has(bone) and dst_rest.has(bone) and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				var delta: Quaternion = (dst_rest[bone] as Quaternion) * (src_rest[bone] as Quaternion).inverse()
				for k in a.track_get_key_count(t):
					var q: Quaternion = a.track_get_key_value(t, k)
					a.track_set_key_value(t, k, delta * q)
			fixed += 1
		out.add_animation(nm, a)
	# 23-12: تصحيح «الدراع لتحت» على كليب الأفاتار — نفس فكرة `_arms_down_bake`
	# بس على المكتبة اللي لسه بتتبني (الدراع في البوز ده على ١٫٢٦–١٫٣٥ م).
	var down := Vector3(0, -1, 0)
	for side in ["L", "R"]:
		var ub := sk.find_bone("Bip01 %s UpperArm" % side)
		var fb := sk.find_bone("Bip01 %s Forearm" % side)
		if ub < 0 or fb < 0:
			continue
		var pu: Vector3 = sk.get_bone_global_pose(ub).origin
		var pf: Vector3 = sk.get_bone_global_pose(fb).origin
		var dir := (pf - pu).normalized()
		var ax := dir.cross(down)
		if ax.length() < 0.0001:
			continue
		var ang := dir.angle_to(down) * 0.92
		var w := Quaternion(ax.normalized(), ang)
		var pb := sk.get_bone_parent(ub)
		var qp := sk.get_bone_pose_rotation(pb) if pb >= 0 else Quaternion()
		var dl := qp.inverse() * w * qp
		var bname := sk.get_bone_name(ub)
		var touched := 0
		for nm2 in out.get_animation_list():
			var a2: Animation = out.get_animation(nm2)
			for t2 in a2.get_track_count():
				if a2.track_get_type(t2) != Animation.TYPE_ROTATION_3D:
					continue
				if not str(a2.track_get_path(t2)).ends_with(":" + bname):
					continue
				for k2 in a2.track_get_key_count(t2):
					var q2: Quaternion = a2.track_get_key_value(t2, k2)
					a2.track_set_key_value(t2, k2, dl * q2)
					touched += 1
		print("RB_ARMS_DOWN ", side, " deg=", snappedf(rad_to_deg(ang), 0.1), " keys=", touched)
	ap.add_animation_library(lib_name, out)
	print("REBIND_LIB ", lib_name, " clips=", out.get_animation_list().size(), " tracks_fixed=", fixed, " skel_path=", rel)
	# 23-12: قياس الوضعية بالأرقام بدل الكادر — الرأس فوق الحوض والرجلين تحت.
	_pose_probe = sk


var _pose_probe: Skeleton3D = null


func arm_calibrate() -> void:
	# 23-12: منحنى معايرة — بنوقف المشغّل عشان البوز يثبت، وبنجرّب زوايا ونقيس
	# ارتفاع الإيد في المشهد الحقيقي (بالريتارجت وتصحيح بوز الرست شغالين).
	if _pose_probe == null or human_anim == null:
		print("ARMCAL no_probe")
		return
	var ub := _bone3(_pose_probe, "upperarm_l", "Bip01 L UpperArm", "mixamorig_LeftArm")
	var hb := _bone3(_pose_probe, "hand_l", "Bip01 L Hand", "mixamorig_LeftHand")
	if ub < 0 or hb < 0:
		print("ARMCAL no_bone")
		return
	human_anim.stop()
	var q0: Quaternion = _pose_probe.get_bone_pose_rotation(ub)
	var pu: Vector3 = _pose_probe.get_bone_global_pose(ub).origin
	var pf: Vector3 = _pose_probe.get_bone_global_pose(hb).origin
	var dir := (pf - pu).normalized()
	var down := Vector3(0, -1, 0)
	var ax := dir.cross(down).normalized()
	var pb := _pose_probe.get_bone_parent(ub)
	var qp := _pose_probe.get_bone_pose_rotation(pb) if pb >= 0 else Quaternion()
	for deg in [-60, -40, -20, -10, 0, 10, 20, 30, 40, 60]:
		var w := Quaternion(ax, deg_to_rad(float(deg)))
		var dl := qp.inverse() * w * qp
		_pose_probe.set_bone_pose_rotation(ub, dl * q0)
		print("ARMCAL deg=", deg, " hand_y=", snappedf(_pose_probe.get_bone_global_pose(hb).origin.y, 0.001))
	_pose_probe.set_bone_pose_rotation(ub, q0)


func print_pose_probe() -> void:
	if _pose_probe == null:
		return
	var out := ""
	for bn in ["Bip01 Head", "Bip01 Pelvis", "Bip01 L Foot", "Bip01 R Foot", "Bip01 L Hand", "Bip01 R Hand"]:
		var i := _pose_probe.find_bone(bn)
		if i < 0:
			continue
		var p3: Vector3 = _pose_probe.get_bone_global_pose(i).origin
		out += "%s y=%.2f " % [bn.replace("Bip01 ", ""), p3.y]
	print("POSE_PROBE ", out)


var _last_speed := 0.0
var _ha_dbg := 0
var _ha_state_t := 0
# 26-12 (main ٧:٠٣): الكليبات المربوطة على الريج البشري في مكتبة اسمها "mil"
# (add_animation_library("mil", ...)) — و`has_animation()` بيدوّر في المكتبة
# الافتراضية بس، فكان بيرجع false و`play()` بيتنادى باسم مش موجود ⇒
# HUMAN_ANIM cur= playing=false والشخصية T-Pose. بنرجّع الاسم المؤهَّل "mil/x".
func _resolve_clip(ap: AnimationPlayer, n: String) -> String:
	if ap == null:
		return ""
	if ap.has_animation(n):
		return n
	for ln in ap.get_animation_library_list():
		if String(ln) == "":
			continue
		var lib := ap.get_animation_library(ln)
		if lib != null and lib.has_animation(n):
			return String(ln) + "/" + n
	return ""
var _human_path := ""
var _roster_logged := false
var _walk_hyst := false

func _anim_mem_tag() -> String:
	return " | ANIM_MEM static_mb=%d os_static_mb=%d objects=%d rnd_objects=%d vid_mb=%d" % [
		int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576),
		int(OS.get_static_memory_usage() / 1048576),
		int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576)]

func _human_animate(speed: float, stance: int, dead: bool):
	_last_speed = speed
	# 27-12: نطاق ميت للمشي (0.40 دخول / 0.15 خروج) بدل عتبة 0.25 اللي كانت بتعمل رجّة.
	if _walk_hyst:
		if speed < 0.15:
			_walk_hyst = false
	elif speed > 0.40:
		_walk_hyst = true
	_update_gear()
	# 28-12 (مهند): قرفصاء/تصويب/ريلود بقوا مربوطين بحالة صاحب الريج والسرعة،
	# مش بمفتاح. القرفصاء بتغلب التصويب، والريلود بيغلب الاتنين.
	var _own := get_parent()
	var _aim_now: bool = _own != null and "aiming" in _own and bool(_own.get("aiming"))
	var _rel_now: bool = _own != null and "reload_left" in _own and float(_own.get("reload_left")) > 0.0
	if human_anim == null:
		if _ha_dbg < 3:
			_ha_dbg += 1
			print("HUMAN_ANIM null speed=", snappedf(speed, 0.1))
		return
	if _ha_dbg < 3 and OS.get_cmdline_user_args().has("--animprobe"):
		_ha_dbg += 1
		print("HUMAN_ANIM ok speed=", snappedf(speed, 0.1), " cur=", human_anim.current_animation, " playing=", human_anim.is_playing())
	var rate := 1.0
	var p := human_prefix
	# 23-12 (main ٢:١٠): Military_Rig عنده كليبات أصلية على نفس الهيكل (idle/walk/run).
	# الكليبات الأصلية بتتقدم على الريتارجت — وضعية حقيقية مش محاكاة.
	var cands: Array = [p + "Idle_Loop", p + "Walk_Loop", "Idle_Loop", "Idle", "idle", p + "idle", p + "mil_stand", p + "HumanArmature|Man_Idle", p + "mil_idle", "Rifle_Idle"]
	if dead:
		cands = ["Death_A", "death", p + "mil_death", p + "HumanArmature|Man_Death", p + "Death"]
	elif _rel_now and _resolve_clip(human_anim, "Reloading") != "":
		# 28-12: الريلود. البوابة على وجود الكليب — لو الموديل ماعندهوش، الحالة
		# بتكمل على اختيار المشي/الوقوف القديم زي ما كان بالظبط.
		cands = ["Reloading", "Reload", p + "reload", p + "mil_reload"]
	elif stance == 2 and _resolve_clip(human_anim, "Crouch_Idle") != "":
		# 28-12: القرفصاء ليها كليبها الخاص. برضه ببوابة — من غير الكليب بترجع
		# للقايمة القديمة اللي كانت بتشغّل المشي وهي قرفصاء.
		cands = ["Crouch_Idle", "Crouch_Idle_Loop", "crouch", "Crouch",
			p + "HumanArmature|Man_Crouch", p + "mil_crouch"]
	elif stance >= 1:
		# ٢٦-١٢: "sit" مش موجود في الريج — الكلايب المتاحة فيها قرفصاء مش جلوس.
		# بنجرّب الأسماء الحقيقية الأول، وآخر حل idle بدل ما نرمي خطأ كل فريم.
		# 27-12 (main): أسماء UAL الحقيقية — الكليب موجود اسمه Sitting_Idle_Loop مش "sit".
		cands = ["Sitting_Idle_Loop", "Sitting_Enter", "sit", "Sitting", p + "mil_idle",
			p + "HumanArmature|Man_Sitting", p + "Sit",
			"Crouch_Idle_Loop", "crouch", "Crouch", p + "HumanArmature|Man_Crouch",
			"Idle_Loop", "Idle", "idle", p + "idle"]
	elif speed > 4.6:
		# 23-12 (main ٣:٢٥): الكليبات الأصلية idle/walk/run كلها نسخة واحدة بحركة ٢٫٣°.
		# الكليبين الحقيقيين في الموديل: _002 (٠٫٨ث · رفع رجل ٢٨ وحدة = جري) و_001 (١٫١ث · ١٢ وحدة = مشي).
		cands = [p + "Sprint_Loop", p + "Jog_Fwd_Loop", "Sprint_Loop", "Jog_Fwd_Loop", "Running_A", "Bip01_001|Take 001|BaseLayer_002", "run", p + "run", p + "mil_run", p + "HumanArmature|Man_Run", "Rifle_Run"]
		rate = clampf(speed / 6.4, 0.7, 1.4)
	elif _walk_hyst:
		cands = [p + "Walk_Loop", "Walk_Loop", "Walk_Formal_Loop", "Walking_A", "Bip01_001|Take 001|BaseLayer_001", "walk", p + "walk", p + "mil_walk", p + "HumanArmature|Man_Walk", "Rifle_Walk"]
		rate = clampf(speed / 1.6, 0.55, 1.8)
	# 23-12 (بند T-pose): الوقفة في الموديل (mil_stand) دراعاتها مفرودة.
	# الكليب المطبوخ (rifle_idle) هو الوحيد اللي الكتف فيه نازل ٤٢٫٤°.
	if not dead and stance == 0 and not _walk_hyst:
		if not _gun_baked:
			_load_rifle_clip()
		# 28-12: واقف ومصوّب — كليب التصويب لو موجود، وإلا كليب البندقية المطبوخ.
		if _aim_now and _resolve_clip(human_anim, "Rifle_Aiming_Idle") != "":
			cands = ["Rifle_Aiming_Idle"]
		elif _gun_baked and _resolve_clip(human_anim, ARM_CLIP) != "":
			cands = [ARM_CLIP]
	var wanted := ""
	for _c in cands:
		var _q := _resolve_clip(human_anim, str(_c))
		if _q != "":
			wanted = _q
			break
	if wanted == "":
		# 27-12 (main): مفيش مطابقة — بنسجّل مرة واحدة ونختار أقرب كليب موجود ونسكت.
		# اللوج كل فريم كان بيضخّم الملف ويأثر على الأداء.
		var _all: Array = []
		for _lib in human_anim.get_animation_library_list():
			for _an in human_anim.get_animation_library(_lib).get_animation_list():
				_all.append(String(_an))
		wanted = str(cands[0])
		if _all.size() > 0:
			wanted = _all[0]
			var _bd := 999
			var _want := str(cands[0]).to_lower()
			for _an2 in _all:
				var _d := _lev(_want, String(_an2).to_lower())
				if _d < _bd:
					_bd = _d
					wanted = String(_an2)
		if not _clip_missing_logged:
			_clip_missing_logged = true
			print("HUMAN_CLIP_NONE cands=", cands, " -> picked=", wanted, " (logged once)")
	if human_cur != wanted:
		# 27-12 (main): قياس انتقال الأنيميشن على المسار البشري كمان.
		var _now2 := Time.get_ticks_msec()
		if _ab_to != "":
			print("ANIM_BLEND from=", _ab_to, " to=", wanted, " gap_ms=", _now2 - _ab_t0, " blend_cfg_ms=150 speed=", snappedf(speed, 0.1), _anim_mem_tag())
		_ab_to = wanted
		_ab_t0 = _now2
		_dbg_play_n += 1
		if _dbg_play_n <= 4:
			print("HUMAN_PLAY n=", _dbg_play_n, " ap=", str(human_anim.get_path()), " wanted=", wanted,
				" prev_cur=", human_cur, " ap_cur=", human_anim.current_animation,
				" playing=", human_anim.is_playing(), " frame=", Engine.get_frames_drawn())
		human_anim.play(wanted, 0.15)
		human_cur = wanted
		if _dbg_play_n <= 4:
			print("HUMAN_PLAY_AFTER ap_cur=", human_anim.current_animation, " playing=", human_anim.is_playing(),
				" len=", snappedf(human_anim.current_animation_length, 0.001), " pos=", snappedf(human_anim.current_animation_position, 0.001))
		if not _roster_logged:
			_roster_logged = true
			print("RIG_PLAY path=", _human_path, " clip=", wanted, " playing=", human_anim.is_playing(),
				" clips_total=", human_anim.get_animation_list().size(), " libs=", human_anim.get_animation_library_list())
		print("HUMAN_CLIP ", wanted, " speed=", snappedf(speed, 0.1), " stance=", stance, " dead=", dead)
	human_anim.speed_scale = rate
	# 23-12 (عيب T-pose): كليب الوقفة في الموديل دراعاته مفرودة، والـIK بيرجّعها
	# لمكان البندقية. التصحيح بيتطبّق بعد الأنيميشن كل فريم (set_process_priority=100).
	# 23-12 (main ٩:٢٢): شلت الترقيع القديم (دوران حول محور Z بعلامة ثابتة) — كان
	# بيلفّ الدراع لفوق مع الريج العسكري، وكان بيتنازع مع تصحيح _rig_frame اللي
	# بيقيس الاتجاه الفعلي. التصحيح بقى في مكان واحد بس: _rig_frame.


func _report_human_gun():
	if gun == null:
		print("HUMAN_GUN none")
		return
	var g3: Vector3 = gun.global_position
	var body: Vector3 = global_position
	print("HUMAN_GUN pos=", g3, " body=", body, " delta=", g3 - body, " scale=", gun.scale,
		" real=", real_gun, " children=", gun.get_child_count())
	for c in gun.get_children():
		var cn: Node3D = c as Node3D
		if cn != null:
			print("HUMAN_GUN child=", cn.name, " scale=", cn.scale, " pos=", cn.position)


# السلاح بيتبع كف الإيد اليمين كل فريم
# 24-12 (main ٢:٣٣): السلاح في إيد الشخصية كان دايمًا الكاربين (kind="ar" مثبّت في الكود)
# بينما الـHUD بيقرا السلاح الحقيقي من اللاعب (مسدس). دلوقتي نوع السلاح بيتقرا من
# صاحب الريج (property weapon) والموديل بيتبني من جديد لو النوع اتغيّر.
var gun_kind := ""
func _sync_gun_kind() -> void:
	if gun == null:
		return
	var want := "ar"
	var n: Node = self
	while n != null:
		var w = n.get("weapon")
		if w != null:
			want = str(w)
			break
		n = n.get_parent()
	if want == gun_kind:
		return
	gun_kind = want
	_axes_cached = false
	for c in gun.get_children():
		c.queue_free()
	_gun_grip_cached = false
	real_gun = _make_real_gun(gun, gun_kind)
	muzzle = _pivot(gun, Vector3(0, 0.02, -0.6))
	print("GUNKIND kind=", gun_kind, " real=", real_gun)
	if _gun_attach != null and is_instance_valid(_gun_attach):
		_gun_attach.queue_free()
		_gun_attach = null


# 24-12 (main ٣:٢٢): مركز القبضة من **فيرتكسات الميش** اللي أوزانها على عظام الكف/الصوابع،
# في مساحة راحة عظمة الإيد — مش من البونز.
var _fist_local := Vector3.ZERO
var _fist_cached := false
var _fist_world_cached := Vector3.ZERO
var _fist_world_done := false
var _fist_bind := -1
var _fist_mesh_centroid := Vector3.ZERO
func _fist_centroid_world() -> Vector3:
	if _fist_world_done:
		return _fist_world_cached
	_fist_world_done = true
	if not is_instance_valid(human_model) or not is_instance_valid(hand_skel) or hand_bone < 0:
		return _fist_world_cached
	var mi: MeshInstance3D = null
	for _m in human_model.find_children("*", "MeshInstance3D", true, false):
		var _mm := _m as MeshInstance3D
		if _mm.skin != null and _mm.mesh != null:
			mi = _mm
			break
	if mi == null:
		return _fist_world_cached
	var skin: Skin = mi.skin
	var want_skin := {}
	for i in skin.get_bind_count():
		var nm := String(skin.get_bind_name(i))
		if nm.findn("Hand") >= 0 or nm.findn("Finger") >= 0:
			want_skin[i] = true
	var want_skel := {}
	for i in hand_skel.get_bone_count():
		var nm2 := String(hand_skel.get_bone_name(i))
		if nm2.findn("Hand") >= 0 or nm2.findn("Finger") >= 0:
			want_skel[i] = true
	var sum := Vector3.ZERO
	var n := 0
	var sum2 := Vector3.ZERO
	var n2 := 0
	var mesh: Mesh = mi.mesh
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		if verts.size() == 0 or bones.size() == 0:
			continue
		var per: int = bones.size() / verts.size()
		for vi in verts.size():
			var w := 0.0
			var w2 := 0.0
			for k in per:
				var bi2: int = bones[vi * per + k]
				if want_skin.has(bi2):
					w += wts[vi * per + k]
				if want_skel.has(bi2):
					w2 += wts[vi * per + k]
			if w > 0.5:
				sum += verts[vi]
				n += 1
			if w2 > 0.5:
				sum2 += verts[vi]
				n2 += 1
	if n == 0 and n2 == 0:
		print("FISTW no weighted verts")
		return _fist_world_cached
	var wrist_w: Vector3 = (hand_skel.global_transform * hand_skel.get_bone_global_pose(hand_bone)).origin
	var c1: Vector3 = sum / float(maxi(n, 1))
	var c2: Vector3 = sum2 / float(maxi(n2, 1))
	var use_skel := false
	if n2 > 0:
		var rel_t: Transform3D = hand_skel.global_transform.affine_inverse() * mi.global_transform
		var d1: float = (hand_skel.global_transform * (rel_t * c1)).distance_to(wrist_w) if n > 0 else 1e9
		var d2: float = (hand_skel.global_transform * (rel_t * c2)).distance_to(wrist_w)
		use_skel = d2 < d1
		print("FISTW cand skin n=", n, " c=", c1.snapped(Vector3(0.001, 0.001, 0.001)), " d_cm=", snappedf(d1 * 100.0, 0.1),
			" | skel n=", n2, " c=", c2.snapped(Vector3(0.001, 0.001, 0.001)), " d_cm=", snappedf(d2 * 100.0, 0.1), " use_skel=", use_skel)
	_fist_mesh_centroid = c2 if use_skel else c1
	# bind index بتاع عظمة الإيد
	var hname: String = hand_skel.get_bone_name(hand_bone)
	for i in skin.get_bind_count():
		if String(skin.get_bind_name(i)) == hname:
			_fist_bind = i
			break
	if _fist_bind < 0:
		print("FISTW hand bind not found for ", hname)
		return _fist_world_cached
	var rel_mesh: Transform3D = hand_skel.global_transform.affine_inverse() * mi.global_transform
	var pose: Transform3D = hand_skel.get_bone_global_pose(hand_bone)
	var bind: Transform3D = skin.get_bind_pose(_fist_bind)
	_fist_world_cached = hand_skel.global_transform * pose * bind * (rel_mesh * _fist_mesh_centroid)
	print("FISTW verts=", n, " centroid_mesh=", _fist_mesh_centroid.snapped(Vector3(0.001, 0.001, 0.001)),
		" bind=", _fist_bind, " fist_world=", _fist_world_cached,
		" wrist_world=", (hand_skel.global_transform * pose).origin,
		" dist_cm=", snappedf(_fist_world_cached.distance_to((hand_skel.global_transform * pose).origin) * 100.0, 0.1))
	return _fist_world_cached


# 24-12: محاور السلاح في مساحة الموديل — من الفيرتكسات، مرة واحدة لكل نوع.
var _barrel_local := Vector3(0, 0, 1)
var _barrel_len := 0.6
var _gun_up_local := Vector3(0, 1, 0)
var _axes_cached := false
func _gun_axes_local(root: Node3D) -> void:
	if _axes_cached:
		return
	_axes_cached = true
	var grip: Vector3 = _gun_grip_local(root)
	var best_z: float = -1e9
	var muzzle: Vector3 = grip
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		var rel: Transform3D = root.global_transform.affine_inverse() * (mi as Node3D).global_transform
		for si in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(si)
			for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var pw: Vector3 = rel * v
				if pw.z > best_z:
					best_z = pw.z
					muzzle = pw
	_barrel_len = (muzzle - grip).length()
	_barrel_local = (muzzle - grip).normalized()
	if _barrel_local.length() < 0.1:
		_barrel_local = Vector3(0, 0, 1)
	var up: Vector3 = Vector3.UP - _barrel_local * Vector3.UP.dot(_barrel_local)
	if up.length() < 0.1:
		up = Vector3.RIGHT - _barrel_local * Vector3.RIGHT.dot(_barrel_local)
	_gun_up_local = up.normalized()
	print("BARREL local=", _barrel_local.snapped(Vector3(0.001, 0.001, 0.001)), " muzzle=", muzzle,
		" grip_bottom=", grip, " up_local=", _gun_up_local.snapped(Vector3(0.001, 0.001, 0.001)),
		" len_cm=", snappedf((muzzle - grip).length() * 100.0, 0.1))


func _human_follow_gun():
	if not human or gun == null or hand_skel == null or hand_bone < 0:
		return
	_sync_gun_kind()
	# 24-12: الأرقام بتقول إن الصوابع على ١ سم من المقبض والكادر بيوري ٧ سم فرق.
	# أول مشتبه: السكلتون اللي بشكّل بيه مش هو اللي بيشكّل الميش المرئي. بنطبعهم.
	if OS.get_cmdline_user_args().has("--bonedump") and not get_meta("bonedump_done", false):
		set_meta("bonedump_done", true)
		print("BONEDUMP hand_skel=", str(hand_skel.get_path()), " bones=", hand_skel.get_bone_count(),
			" hand_bone=", hand_skel.get_bone_name(hand_bone) if hand_bone >= 0 else "NONE")
		if human_model != null:
			for _bm in human_model.find_children("*", "MeshInstance3D", true, false):
				var _bm3 := _bm as MeshInstance3D
				var _sk: Skin = _bm3.skin
				var _skn := "none"
				var _bc := 0
				var _bn0 := ""
				if _sk != null:
					_skn = _sk.resource_name
					_bc = _sk.get_bind_count()
					if _bc > 0:
						_bn0 = String(_sk.get_bind_name(0))
				var _skel_path: String = "?"
				var _sib = _bm3.get_node_or_null(_bm3.skeleton)
				if _sib != null and _sib is Skeleton3D:
					_skel_path = str((_sib as Skeleton3D).get_path()) + " bones=" + str((_sib as Skeleton3D).get_bone_count())
				print("BONEDUMP mesh=", str(_bm3.get_path()), " skin=", _skn, " binds=", _bc, " bind0=", _bn0, " skeleton=", _skel_path)
	var xf: Transform3D = hand_skel.global_transform * hand_skel.get_bone_global_pose(hand_bone)
	# الاتجاه من جسم اللاعب نفسه مش من محاور العظمة — محاور عظام glTF مش مضمونة
	var b: Basis = global_transform.basis.orthonormalized()
	# عظمة الكف أصلها جوه الجسم (٣ سم من المحور) — السلاح لازم يتزح ٢٤ سم لبرّه على ناحية الإيد
	var right: Vector3 = b.x.normalized()
	var fwd: Vector3 = -b.z.normalized()
	var sgn: float = signf((xf.origin - global_position).dot(right))
	if absf(sgn) < 0.1:
		sgn = 1.0
	# قدام وجنب شوية عشان الماسورة تبان من كاميرا اللعب اللي ورا اللاعب
	# 23-12 (main ٩:٤٠): الدراع بقى نازل جنب الجسم، فإزاحة ٢٦ سم لجنب كانت بتخلّي
	# البندقية عايمة جنب الورك (باين في كادر v22). في الوقوف بقت في الكف نفسه،
	# وبترجع الإزاحة القديمة أول ما يتحرك/يستهدف.
	var idle_arm := stance_now == 0 and _last_speed <= 0.25
	var lat := 0.02 if idle_arm else 0.26
	var fw := 0.16 if idle_arm else 0.12
	var upo := 0.0 if idle_arm else 0.10
	var gpos: Vector3 = xf.origin + right * (lat * sgn) + fwd * fw + Vector3(0, upo, 0)
	if idle_arm:
		# 23-12: كانت جوّه الفخذ فمش باينة — برّه ١٤ سم وجدّام ٢٠ سم
		# 23-12: ٠٫٠٦/٠٫١١ خلّت البندقية جوّه الفخذ (كادر v31) — رجعنا لـ٠٫١٤/٠٫٢٠
		# اللي كانت باينة في v30، والقبض بقى على الصوابع مش على إزاحة السلاح.
		# 23-12 (main ١٠:١٤): «الأصابع حوالين المقبض» — المقبض لازم يبقى في الكف نفسه.
		# السلاح في الكف (٤ سم) وقدّام ٢٦ سم عشان الماسورة تبان قصاد الفخذ مش جوّاه.
		# 23-12: الماسورة تميل لجدّام ٣٥° والسلاح قدّام الكف ١٠ سم — فالكف والصوابع
		# بيبانوا فوق المقبض من كاميرا اللعب (اللي ورا اللاعب) والماسورة بعيدة عن الفخذ.
		# 23-12 (main ١١:١٤): السلاح على أصل عظمة الكف بصفر إزاحة.
		gpos = xf.origin
	# 23-12: في الوقوف البندقية بتتمايل لتحت شوية عشان تبان في الإيد مش جوّه الرجل
	var gb: Basis = b
	if idle_arm:
		# 23-12 (main ٩:٥٤): «البندقية لسه جنب الحوض ومش في الإيد». البندقية بقت تاخد
		# دوران عظمة الكف نفسها (xf.basis) مش دوران جسم اللاعب — عشان تتحرك مع الإيد.
		# 23-12: الماسورة كانت رايحة ناحية الكاميرا (البندقية بانت نقطة). المحور الطويل
		# في الموديل هو Z المحلي (٠٫٧٢ م) — فبنبني أساس صريح يخلّي Z المحلي = لتحت،
		# يعني الماسورة نازلة جنب الرجل زي البندقية المعلّقة.
		# 23-12: مقبض المسدس في الموديل بيطلع على المحور Y المحلي. بنخلّي Y يشاور
		# ناحية الكف (ناحية الجسم) — فالمقبض يبقى هو اللي في الإيد مش جسم السلاح.
		# 23-12 (main ١٠:٤٩): السلاح بقى على سوكيت عظمة الكف نفسها — بياخد أساس
		# العظمة من الكليب الجاهز، مش أساس ثابت بيتلف بالكود.
		# 23-12: الماسورة كانت عدّية على الصدر — لف ٩٠° حول محور الكف عشان تبقى لجدّام.
		# 23-12 (main ١١:٣٤): «الماسورة مايلة ٤٥° لتحت، والمقبض البني بيعدّي جانب القبضة».
		# الأساس القديم كان basis عظمة الكف ملفوف ٩٠° — محاور عظام glTF مش مضمونة،
		# فالماسورة طلعت مايلة. الأساس الجديد مبني على قياس من الهيكل نفسه:
		#   • محور الماسورة (Z المحلي في الموديل) = اتجاه الساعد (مرفق ← رسغ).
		#   • محور المقبض (Y المحلي) = لتحت عمودي على الماسورة.
		#   • المقبض في الموديل تحت الأصل بـ٠٫١٩ من طوله ⇒ أصل السلاح يترفع فوق الكف
		#     بنفس المقدار عشان المقبض يقع جوّه القبضة بالظبط.
		# 23-12 (main ١٢:١٥): الماسورة كانت موازية للساعد ⇒ عرضية على الكاميرا.
		# المطلوب: محور الماسورة = اتجاه نظر الكاميرا (forward)، مش اتجاه الدراع.
		var par_i: int = hand_skel.get_bone_parent(hand_bone)
		var arm_dir: Vector3 = fwd
		# 23-12: كاميرا التصوير بتتحط قدام اللاعب، فلو خدنا اتجاهها الماسورة هتطلع ناحية
		# الكاميرا. الصح في اللعب: اتجاه نظر اللاعب نفسه = fwd (جسم اللاعب).
		arm_dir = fwd
		var zax: Vector3 = arm_dir.normalized()
		# 23-12 (كادر grip390_D): السلاح كان معلّق تحت الساعد والمقبض طالع لفوق ناحية الكوع.
		# المقبض في الموديل على -Y المحلي، فلازم Y المحلي يشاور لفوق عشان المقبض ينزل
		# من جسم السلاح للكف (زي مسدس حقيقي: الجسم فوق الإيد والمقبض جوّها).
		var yax: Vector3 = (Vector3.UP - zax * Vector3.UP.dot(zax))
		if yax.length() < 0.05:
			yax = Vector3.UP
		yax = yax.normalized()
		var xax: Vector3 = yax.cross(zax).normalized()
		yax = zax.cross(xax).normalized()
		gb = Basis(xax, yax, zax)
		# 23-12 (main ١٢:١٠): بلاش إزاحات يدوية. نقطة القبض = منتصف عظمة الكف وعظمة
		# أول مفصل للصباع الوسطاني، ومحور الماسورة = اتجاه الساعد، والمقاس من هندسة الموديل.
		var _hb_i: int = hand_bone
		var _f11_i: int = hand_skel.find_bone(_bone_name3("middle_02_r", "Bip01 R Finger11", "mixamorig_RightHandMiddle2"))
		var _hand_w: Vector3 = (hand_skel.global_transform * hand_skel.get_bone_global_pose(_hb_i)).origin
		var _f11_w: Vector3 = _hand_w
		if _f11_i >= 0:
			_f11_w = (hand_skel.global_transform * hand_skel.get_bone_global_pose(_f11_i)).origin
		var _grip_pt: Vector3 = (_hand_w + _f11_w) * 0.5
		# 24-12 (main ٢:٤٧): المقبض كان بيقع فوق الكف مش جوّاها — نقطة القبض كانت
		# منتصف عظمة الكف وأول عظمة صباع، وده أعلى الراحة. بنقيس راحة الإيد نفسها:
		# منتصف (عظمة الكف ← متوسط أطراف الصوابع المقفولة). حساب هندسي، مش إزاحة يدوية.
		var _tips_sum := Vector3.ZERO
		var _tips_n := 0
		for _tn2 in [_bone_name3("middle_04_leaf_r", "Bip01 R Finger12", "mixamorig_RightHandMiddle3"), _bone_name3("ring_04_leaf_r", "Bip01 R Finger22", "mixamorig_RightHandRing3"), _bone_name3("pinky_04_leaf_r", "Bip01 R Finger32", "mixamorig_RightHandPinky3"), _bone_name3("thumb_04_leaf_r", "Bip01 R Finger42", "mixamorig_RightHandThumb3")]:
			var _ti3: int = hand_skel.find_bone(_tn2)
			if _ti3 < 0:
				continue
			_tips_sum += (hand_skel.global_transform * hand_skel.get_bone_global_pose(_ti3)).origin
			_tips_n += 1
		if _tips_n > 0:
			# 24-12: الكف المقفول بيلُف حوالين المقبض، فمركز المقبض = متوسط أطراف
			# الصوابع المقفولة (مش منتصف الكف وعظمة الصباع — ده كان أعلى الراحة).
			var _palm_c: Vector3 = _tips_sum / float(_tips_n)
			print("GRIPPALM hand_to_palm_cm=", snappedf(_hand_w.distance_to(_palm_c) * 100.0, 0.1),
				" old_to_new_cm=", snappedf(_grip_pt.distance_to(_palm_c) * 100.0, 0.1), " tips=", _tips_n)
			_grip_pt = _palm_c
		# نسبة المقاس: طول الكف مقابل طول السلاح
		if not get_meta("grip_ratio_dbg", false):
			set_meta("grip_ratio_dbg", true)
			var _box: AABB = _gun_box(gun, gun)
			var _hand_len_cm: float = _hand_w.distance_to(_f11_w) * 100.0
			var _gun_len_cm: float = _box.size.z * 100.0
			print("GRIPRATIO hand_cm=", snappedf(_hand_len_cm, 0.1), " gun_cm=", snappedf(_gun_len_cm, 0.1), " ratio=", snappedf(_gun_len_cm / maxf(_hand_len_cm, 0.001), 0.01), " gun_aabb=", _box.size)
		var grip_h: float = 0.19 * 0.46
		# أصل عظمة الكف عند الرسغ، وراحة الإيد قدّامه ~٧ سم على اتجاه الساعد —
		# فبنزح السلاح قدّام عشان المقبض يقع في الراحة مش عند الرسغ.
		var palm_fwd: float = 0.07
		# 23-12 (كادر handcam_2): المقبض البني طلع فوق الكف مش جوّاها ⇒ المقبض في الموديل
		# على +Y المحلي. فأصل السلاح ينزل تحت الكف بنفس المقدار عشان المقبض يقع في الراحة.
		# 23-12 (main ١٢:١٥): المقبض البني لازم يقع في الكف. موضعه المحلي في الموديل
		# بيتقاس من الفيرتكسات نفسها: أدنى فيرتكس في المحور Y هو قاع المقبض.
		var _gl: Vector3 = _gun_grip_local(gun)
		gpos = _grip_pt - gb * (_gl * 0.678)
		if OS.get_cmdline_user_args().has("--gundir"):
			print("GUNDIR barrel=", zax.snapped(Vector3(0.01,0.01,0.01)), " grip=", yax.snapped(Vector3(0.01,0.01,0.01)), " arm_dir=", arm_dir.snapped(Vector3(0.01,0.01,0.01)), " grip_h=", snappedf(grip_h,0.001), " hand=", xf.origin)
		# 23-12 (main ١٢:١٠): المقاس محسوب من نسبة الكف: البندقية ≈ ٤ أضعاف الكف.
	# الكف 12.2 سم والسلاح 72 سم خام ⇒ 4×12.2/72 = 0.678 (كان 0.46 = نسبة 2.7 بس).
	var _gs: float = 0.678
	_load_gun_local()
	if _gun_fixed_on and _gun_local_live_valid:
		# 24-12: السلاح مربوط بالعظمة بتحويل ثابت — بيتحرك معاها تلقائيًا.
		var _bx: Transform3D = hand_skel.global_transform * hand_skel.get_bone_global_pose(hand_bone)
		var _an: Array = _gun_anim(get_physics_process_delta_time())
		var _at2 := Transform3D(Basis.from_euler(_an[1]), _an[0])
		gun.global_transform = _bx * _gun_local_live * _at2
		return
	if OS.get_cmdline_user_args().has("--gunattach") or (_gun_fixed_on and not _gun_local_live_valid):
		# 24-12 (main ٣:٠٤): اتجاه الماسورة من فيرتكسات الموديل.
		# 24-12 (كادر L1): محور عظمة الإيد في الـrig ده مش «قدام» — الماسورة طلعت
		# ناحية الكاميرا. المرجع الصح هو قدام جسم اللاعب نفسه.
		_gun_axes_local(gun)
		var bb: Transform3D = hand_skel.global_transform * hand_skel.get_bone_global_pose(hand_bone)
		var bbasis: Basis = bb.basis.orthonormalized()
		var body_b: Basis = global_transform.basis.orthonormalized()
		var fwd_w: Vector3 = (-body_b.z).normalized()
		var up_w: Vector3 = Vector3.UP - fwd_w * Vector3.UP.dot(fwd_w)
		if up_w.length() < 0.1:
			up_w = bbasis.y
		up_w = up_w.normalized()
		var side_w: Vector3 = up_w.cross(fwd_w).normalized()
		var bl: Vector3 = _barrel_local
		var ul: Vector3 = _gun_up_local
		var sl: Vector3 = ul.cross(bl).normalized()
		var R: Basis = Basis(side_w, up_w, fwd_w) * Basis(sl, ul, bl).transposed()
		# 24-12: لفّة ثابتة حوالين محاور السلاح نفسه (لاختيار وضع المقبض في الإيد بالعين).
		if _sweep_rot != Basis.IDENTITY:
			R = R * _sweep_rot
		# المقبض (قاعه) في راحة الإيد: أصل السلاح = نقطة الكف − R×(موضع المقبض المحلي×المقياس)
		_gun_grip_local(gun)
		# 24-12: الكف بيمسك في **وسط** المقبض مش في قاعه — قاع المقبض كان بيدخل
		# في الراحة والسلاح بيطلع عالي. بنستخدم مركز صندوق المقبض المقاس من الفيرتكسات.
		var _gl2: Vector3 = _gun_grip_center if _gun_grip_center != Vector3.ZERO else _gun_grip_local(gun)
		# 24-12: عظمة الإيد أصلها عند **الرسغ**، والقبضة المرئية قدّامها ٧–٩ سم.
		# عشان كده المقبض كان بيقع جانب القبضة. نقطة الراحة = منتصف (الرسغ ← أطراف الصوابع).
		var _tips_s := Vector3.ZERO
		var _tips_c := 0
		for _tn3 in ["Bip01 R Finger12", "Bip01 R Finger22", "Bip01 R Finger32", "Bip01 R Finger42"]:
			var _ti4: int = hand_skel.find_bone(_tn3)
			if _ti4 < 0:
				continue
			_tips_s += (hand_skel.global_transform * hand_skel.get_bone_global_pose(_ti4)).origin
			_tips_c += 1
		# 24-12 (كادر L7): نقطة منتصف (الرسغ ← الأطراف) بعّدت السلاح تاني — الكادر
		# اللي كان أحسن هو نقطة الرسغ نفسها (L3). رجعنا لها.
		# 24-12 (معايرة البكسل — main ٣:٠٤): فرق البكسل المقاس (fist 243,350 · grip 150,302)
		# بيتحوّل لوحدات عالم بالكاميرا الفعلية: units_per_px = 2·d·tan(fov/2)/H.
		if false and OS.get_cmdline_user_args().has("--pixcal") and _grip_offset_cm == Vector3.ZERO:
			var _cam := get_viewport().get_camera_3d()
			if _cam != null:
				var _d: float = _cam.global_position.distance_to(bb.origin)
				var _h: float = float(get_viewport().get_visible_rect().size.y)
				var _upp: float = 2.0 * _d * tan(deg_to_rad(_cam.fov) * 0.5) / _h
				var _shift_cam := Vector3(93.0 * _upp, -48.0 * _upp, 0.0)
				var _shift_world: Vector3 = _cam.global_transform.basis * _shift_cam
				_grip_offset_cm = bbasis.inverse() * _shift_world * 100.0
				print("PIXCAL d_m=", snappedf(_d, 0.001), " fov=", _cam.fov, " H=", _h,
					" units_per_px=", snappedf(_upp, 0.000001),
					" shift_px=(93,-48) shift_m=", _shift_world.snapped(Vector3(0.001, 0.001, 0.001)),
					" grip_offset_cm=", _grip_offset_cm.snapped(Vector3(0.1, 0.1, 0.1)))
		# 24-12 (main ٣:٣٠): حساب centroid الفيرتكسات طلع غلط في الوحدات (٥٩ سم من الرسغ)
		# وبعّد السلاح بره الكادر. رجعنا لنقطة الرسغ — آخر كادر فيه سلاح ظاهر (L8).
		var _palm_w: Vector3 = bb.origin
		if false and _tips_c > 0:
			_palm_w = (bb.origin + _tips_s / float(_tips_c)) * 0.5
		var _extra := Vector3.ZERO
		for _a in OS.get_cmdline_user_args():
			if _a.begins_with("--gripdy="):
				# إزاحة تجريبية على محور المقبض (سم) — للمعايرة بالبكسل بس
				_extra = Vector3(0, float(_a.substr(9)), 0)
		var borigin: Vector3 = _palm_w + bbasis * (_grip_offset_cm * 0.01) - R * ((_gl2 + _extra) * _gs)
		gun.global_transform = Transform3D(R.scaled(Vector3.ONE * _gs), borigin)
		if _gun_fixed_on and not _gun_local_live_valid:
			_gun_local_live = (hand_skel.global_transform * hand_skel.get_bone_global_pose(hand_bone)).affine_inverse() * gun.global_transform
			_gun_local_live_valid = true
			var _lv: Basis = _gun_local_live.basis
			print("LOCAL_LIVE bone=", hand_skel.get_bone_name(hand_bone), " b=[%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f] o=[%.6f,%.6f,%.6f] grip_off_cm=%s" % [
				_lv.x.x, _lv.x.y, _lv.x.z, _lv.y.x, _lv.y.y, _lv.y.z, _lv.z.x, _lv.z.y, _lv.z.z,
				_gun_local_live.origin.x, _gun_local_live.origin.y, _gun_local_live.origin.z, str(_grip_offset_cm)])
		# 24-12 (main ٤:٥٠): بنطبع التحويل الفعّال بالنسبة لعظمة الكف **بعد** إزاحة
		# القبضة — ده الرقم الوحيد اللي لما يتحفظ، السلاح يفضل في نفس مكانه بالظبط.
		if not get_meta("localeff_dbg", false):
			set_meta("localeff_dbg", true)
			var _beff: Transform3D = hand_skel.global_transform * hand_skel.get_bone_global_pose(hand_bone)
			var _leff: Transform3D = _beff.affine_inverse() * gun.global_transform
			var _lb: Basis = _leff.basis
			print("LOCALEFF b=[%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f,%.6f] o=[%.6f,%.6f,%.6f]" % [
				_lb.x.x, _lb.x.y, _lb.x.z, _lb.y.x, _lb.y.y, _lb.y.z, _lb.z.x, _lb.z.y, _lb.z.z,
				_leff.origin.x, _leff.origin.y, _leff.origin.z])
		if not get_meta("gunattach_dbg", false):
			set_meta("gunattach_dbg", true)
			var got: Vector3 = (R * bl).normalized()
			var grip_w: Vector3 = gun.global_transform * _gl2
			print("GUNATTACH4 parent=", gun.get_parent().name if gun.get_parent() != null else "NONE",
				" visible=", gun.visible, " world_scale=", snappedf(gun.global_transform.basis.get_scale().x, 0.001),
				" angle_body_deg=", snappedf(rad_to_deg(got.angle_to(fwd_w)), 0.1),
				" angle_bone_deg=", snappedf(rad_to_deg(got.angle_to((-bbasis.z).normalized())), 0.1),
				" grip_to_palm_cm=", snappedf(grip_w.distance_to(_palm_w) * 100.0, 0.1),
				" palm_from_wrist_cm=", snappedf(_palm_w.distance_to(bb.origin) * 100.0, 0.1),
				" grip_offset_cm=", _grip_offset_cm)
		return
	gun.global_transform = Transform3D(gb.scaled(Vector3.ONE * _gs), gpos)
	# 24-12: حسم التناقض — الأرقام بتقول المقبض على ١ سم من الصوابع والكادر بيوري ٧ سم.
	# بنحط كرة حمرا عند نقطة القبض المحسوبة وكرة زرقا عند عظمة الكف، ونشوف مكانهم.
	if OS.get_cmdline_user_args().has("--gripmark") and not get_meta("gripmark_done", false):
		set_meta("gripmark_done", true)
		var _mk := MeshInstance3D.new()
		var _sm3 := SphereMesh.new()
		_sm3.radius = 0.025
		_sm3.height = 0.05
		_mk.mesh = _sm3
		var _mat := StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.albedo_color = Color(1, 0, 0)
		_mk.material_override = _mat
		get_tree().root.add_child(_mk)
		_mk.global_position = gun.global_transform * _gun_grip_local(gun)
		var _mk2 := MeshInstance3D.new()
		var _sm4 := SphereMesh.new()
		_sm4.radius = 0.025
		_sm4.height = 0.05
		_mk2.mesh = _sm4
		var _mat2 := StandardMaterial3D.new()
		_mat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat2.albedo_color = Color(0, 0.3, 1)
		_mk2.material_override = _mat2
		get_tree().root.add_child(_mk2)
		_mk2.global_position = (hand_skel.global_transform * hand_skel.get_bone_global_pose(hand_bone)).origin
		print("GRIPMARK red=", _mk.global_position, " blue=", _mk2.global_position, " dist_cm=", snappedf(_mk.global_position.distance_to(_mk2.global_position) * 100.0, 0.1))
	if idle_arm:
		_left_hand_hold(gun)
	if OS.get_cmdline_user_args().has("--gunfloat"):
		gun.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * b.scaled(Vector3.ONE * 0.5), global_position + Vector3(0.6, 1.3, 0.0))
		pass
	# 23-12: قياس المسافة الفعلية بين عظمة الكف وأقرب فيرتكس في السلاح (بالسنتيمتر).
	if idle_arm and not get_meta("grip_dist_dbg", false):
		set_meta("grip_dist_dbg", true)
		var best_d: float = 1e9
		var best_v := Vector3.ZERO
		var hp3: Vector3 = (hand_skel.global_transform * hand_skel.get_bone_global_pose(hand_bone)).origin
		for mi5 in gun.find_children("*", "MeshInstance3D", true, false):
			var mesh5: Mesh = (mi5 as MeshInstance3D).mesh
			if mesh5 == null:
				continue
			var xf5: Transform3D = (mi5 as Node3D).global_transform
			for si5 in mesh5.get_surface_count():
				var arr5: Array = mesh5.surface_get_arrays(si5)
				for v5 in (arr5[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var pw5: Vector3 = xf5 * v5
					var d5: float = pw5.distance_to(hp3)
					if d5 < best_d:
						best_d = d5
						best_v = pw5
		print("GRIPDIST hand_to_nearest_gun_cm=", snappedf(best_d * 100.0, 0.1), " vertex=", best_v, " hand=", hp3)
	if idle_arm and _gun_dbg_once:
		_gun_dbg_once = false
		var bx := _gun_box(gun, gun)
		var nmesh := 0
		for mi4 in gun.find_children("*", "MeshInstance3D", true, false):
			nmesh += 1
		print("GUN_IDLE vis=", gun.visible, " in_tree=", gun.is_inside_tree(), " meshes=", nmesh, " aabb_pos=", bx.position, " aabb_size=", bx.size, " gun_pos=", gun.global_position, " hand=", xf.origin)
	# قياس متأخر (إطار ١٥٠) — عشان أول إطار بيكون السكلتون لسه مش متظبّط
	var gl_n: int = int(get_meta("gl_n", 0)) + 1
	set_meta("gl_n", gl_n)
	if gl_n == 150 and OS.get_cmdline_user_args().has("--closeshot"):
		var gbw: AABB = _gun_box(gun, gun)
		print("GUN_LATE frame150 gun=", gun.global_position, " body=", global_position,
			" delta=", gun.global_position - global_position, " wbox_pos=", gbw.position, " wbox_size=", gbw.size)
	if _gun_report_left > 0:
		_gun_report_left -= 1
		if _gun_report_left == 0:
			var box := _gun_box(gun, gun)
			print("HUMAN_GUN_FRAME hand=", xf.origin, " gun=", gun.global_position, " body=", global_position,
				" delta=", gun.global_position - global_position, " size=", box.size)
			var n := 0
			for mi in gun.find_children("*", "MeshInstance3D", true, false):
				var m3 := mi as MeshInstance3D
				n += 1
				if n <= 3:
					print("   GUNMESH ", m3.name, " vis=", m3.visible, " in_tree=", m3.is_inside_tree(),
						" mesh=", m3.mesh != null, " layers=", m3.layers, " aabb=", m3.get_aabb().size,
						" gpos=", m3.global_position)
			print("   GUNMESH_TOTAL ", n, " gun_vis=", gun.visible, " gun_scale=", gun.global_transform.basis.get_scale())


# 23-12 (قرار main): ألوان عسكرية بالسطح (مش material_override عام) + عتاد يتبع العظام كل فريم.
# الجلد/الشعر/العينين ما يتلمسوش — لو اتغيروا يبقى التغيير غلط.
var gear_items := []   # [MeshInstance3D, bone_name, offset_m, ]
var gear_skel: Skeleton3D

func _dress_military(model: Node3D, sk: Skeleton3D, unit: float) -> void:
	# 23-12 (main ١٢:٤٢ + قياس وكيل الخريطة): ٦ ميشات كانت بخامة غامقة من غير تكستشر
	# (lum 0.10 و0.07) وبتغطي أعلى الكادر. الألوان الغامقة كانت من البالِت ده بالظبط
	# (socks = 0.10,0.10,0.09). الألوان بقت فاتحة بنفس الدرجة اللونية.
	var palette := {
		"shirt": Color(0.40, 0.42, 0.30),
		"pants": Color(0.34, 0.35, 0.27),
		"socks": Color(0.46, 0.44, 0.40),
	}
	var n_surf := 0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var sm = m.mesh.surface_get_material(si)
			if sm is StandardMaterial3D:
				var nmn: String = (sm as StandardMaterial3D).resource_name.to_lower()
				if palette.has(nmn):
					var nm: StandardMaterial3D = (sm as StandardMaterial3D).duplicate()
					nm.albedo_color = palette[nmn]
					nm.roughness = 0.92
					nm.metallic = 0.0
					m.set_surface_override_material(si, nm)
					n_surf += 1
	# 23-12: أي سلوت لسه سطوعه تحت ٠٫٢٥ بيترفع لـ٠٫٣٥ بنفس درجة اللون (مش تلوين يدوي).
	var lifted := 0
	for mi3 in model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi3 as MeshInstance3D
		if m3.mesh == null:
			continue
		for si3 in m3.mesh.get_surface_count():
			var cur = m3.get_surface_override_material(si3)
			if cur == null:
				cur = m3.mesh.surface_get_material(si3)
			if cur is StandardMaterial3D:
				var c3: Color = (cur as StandardMaterial3D).albedo_color
				var lum3: float = 0.2126 * c3.r + 0.7152 * c3.g + 0.0722 * c3.b
				if lum3 < 0.25:
					var k3: float = 0.35 / maxf(lum3, 0.001)
					var nm3: StandardMaterial3D = (cur as StandardMaterial3D).duplicate()
					nm3.albedo_color = Color(minf(c3.r * k3, 1.0), minf(c3.g * k3, 1.0), minf(c3.b * k3, 1.0), c3.a)
					m3.set_surface_override_material(si3, nm3)
					lifted += 1
					print("DARKFIX surf=", si3, " name=", (cur as StandardMaterial3D).resource_name, " before_lum=", snappedf(lum3, 0.001), " before=", c3, " after=", nm3.albedo_color)
	print("DARKFIX lifted=", lifted)
	gear_skel = sk
	# العتاد: ميش بالمتر، وبيتحرك كل فريم مع عظمته (مش ثابت في الهوا)
	var specs := [
		["Head", _sphere_mesh(0.125), Vector3(0.0, 0.10, 0.0), Color(0.22, 0.24, 0.18), 0.85],
		["Torso", _box_mesh(Vector3(0.40, 0.34, 0.28)), Vector3(0.0, 0.05, 0.0), Color(0.17, 0.18, 0.14), 0.9],
		["Torso", _box_mesh(Vector3(0.30, 0.32, 0.16)), Vector3(0.0, 0.02, -0.20), Color(0.15, 0.16, 0.12), 0.9],
	]
	gear_items.clear()
	for sp in specs:
		var mi2 := MeshInstance3D.new()
		mi2.mesh = sp[1]
		var gm := StandardMaterial3D.new()
		gm.albedo_color = sp[3]
		gm.roughness = sp[4]
		mi2.material_override = gm
		mi2.layers = 1 | 8
		add_child(mi2)
		gear_items.append([mi2, str(sp[0]), sp[2]])
	print("HUMAN_DRESS surfaces=", n_surf, " gear=", gear_items.size())

func _update_gear() -> void:
	if not is_instance_valid(gear_skel) or gear_items.is_empty():
		return
	var sk_scale: float = gear_skel.global_transform.basis.get_scale().x
	if sk_scale < 0.0001:
		return
	var inv := 1.0 / sk_scale
	for gi in gear_items:
		var bi: int = gear_skel.find_bone(str(gi[1]))
		if bi < 0:
			continue
		var xf: Transform3D = gear_skel.global_transform * gear_skel.get_bone_global_pose(bi)
		# الميش معمول بالمتر ⇒ البيسيس للدوران بس، من غير أي تصغير
		var b := xf.basis.orthonormalized()
		(gi[0] as MeshInstance3D).global_transform = Transform3D(b, xf.origin + b.y.normalized() * (gi[2] as Vector3).y)


# 23-12: تكستشرات الجندي (ACU) — الموديل بييجي أبيض لأن الـGLB مرجّع مسارات صور خارجية
func _apply_military_textures(model: Node3D) -> void:
	var dir := "res://models/char/military/Military_Rig_"
	var n := 0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var sm = m.mesh.surface_get_material(si)
			var sname := ""
			if sm is StandardMaterial3D:
				sname = (sm as StandardMaterial3D).resource_name
			if sname == "":
				continue
			var cp := dir + sname + "_color_acu.png"
			if not ResourceLoader.exists(cp):
				cp = dir + sname + "_color.png"
			if not ResourceLoader.exists(cp):
				continue
			var nm2 := StandardMaterial3D.new()
			nm2.albedo_texture = load(cp)
			var np := dir + sname + "_normal.png"
			if ResourceLoader.exists(np):
				nm2.normal_enabled = true
				nm2.normal_texture = load(np)
			nm2.roughness = 0.85
			nm2.metallic = 0.0
			m.set_surface_override_material(si, nm2)
			n += 1
	print("MIL_TEX applied=", n)
