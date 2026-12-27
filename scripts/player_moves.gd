extends Node
# 26-12 (استوديو اللعبة): قرفصاء وإصابة في الكود — من غير أي كليب جديد.
# ملف مستقل — مش بيلمس main.gd ولا main.tscn.
class_name PlayerMoves

const CROUCH_DROP := 0.35
const CROUCH_SPEED_MUL := 0.5
const AIM_LOWER := 0.25
const HIT_KICK_DEG := 6.0
const HIT_DECAY := 0.35

var crouched := false
var speed_mul := 1.0
var aim_offset_y := 0.0
var kick_deg := 0.0
var _decay := 0.0
var _peak := 0.0


func set_crouch(on: bool, body: Node3D) -> Dictionary:
	crouched = on
	speed_mul = CROUCH_SPEED_MUL if on else 1.0
	aim_offset_y = -AIM_LOWER if on else 0.0
	if body != null:
		body.position.y = body.position.y - CROUCH_DROP if on else body.position.y + CROUCH_DROP
	return {"crouched": crouched, "speed_mul": speed_mul, "aim_offset_y": aim_offset_y,
		"body_y": (body.position.y if body != null else -1.0)}


func apply_hit(strength: float = 1.0, body: Node3D = null) -> Dictionary:
	kick_deg = HIT_KICK_DEG * strength
	_peak = kick_deg
	_decay = HIT_DECAY
	if body != null:
		body.rotation.x = deg_to_rad(kick_deg)
	return {"kick_deg": kick_deg, "decay_s": HIT_DECAY}


func tick(delta: float, body: Node3D = null) -> void:
	if _decay <= 0.0:
		return
	_decay = maxf(0.0, _decay - delta)
	kick_deg = _peak * (_decay / HIT_DECAY)
	if body != null:
		body.rotation.x = deg_to_rad(kick_deg)


# 26-12: نسخة عظمية — بتشتغل على ريج اللاعب الحقيقي (soldier.glb · mixamorig:*)
const SPINE_BONE := "mixamorig_Spine1"
const HIPS_BONE := "mixamorig_Hips"
const KNEE_BONES := ["mixamorig_LeftLeg", "mixamorig_RightLeg"]
const CROUCH_HIPS_M := 0.28
const CROUCH_KNEE_DEG := 22.0


static func _find(sk: Skeleton3D, nm: String) -> int:
	if sk == null:
		return -1
	var i := sk.find_bone(nm)
	if i >= 0:
		return i
	var want := nm.to_lower().replace(":", "").replace("_", "")
	for b in sk.get_bone_count():
		var bn: String = sk.get_bone_name(b).to_lower().replace(":", "").replace("_", "")
		if bn == want:
			return b
	return -1


static func crouch_bones(sk: Skeleton3D, on: bool) -> Dictionary:
	var rep := {"hips": -1, "knees": 0, "drop_m": 0.0}
	if sk == null:
		return rep
	var hi := _find(sk, HIPS_BONE)
	rep["hips"] = hi
	if hi >= 0:
		var p: Vector3 = sk.get_bone_pose_position(hi)
		p.y += (-CROUCH_HIPS_M if on else CROUCH_HIPS_M)
		sk.set_bone_pose_position(hi, p)
		rep["drop_m"] = CROUCH_HIPS_M if on else -CROUCH_HIPS_M
	for kb in KNEE_BONES:
		var ki := _find(sk, kb)
		if ki >= 0:
			var q: Quaternion = sk.get_bone_pose_rotation(ki)
			var deg := deg_to_rad(-CROUCH_KNEE_DEG if on else CROUCH_KNEE_DEG)
			sk.set_bone_pose_rotation(ki, q * Quaternion(Vector3.RIGHT, deg))
			rep["knees"] = int(rep["knees"]) + 1
	return rep


static func hit_bone(sk: Skeleton3D, deg: float = 18.0) -> Dictionary:
	var rep := {"bone": -1, "deg": 0.0}
	if sk == null:
		return rep
	var si := _find(sk, SPINE_BONE)
	rep["bone"] = si
	if si >= 0:
		var q: Quaternion = sk.get_bone_pose_rotation(si)
		sk.set_bone_pose_rotation(si, q * Quaternion(Vector3.RIGHT, deg_to_rad(-deg)))
		rep["deg"] = deg
	return rep


# 26-12: وضع مسك السلاح — توجيه بالاتجاه مش زوايا أويلر.
# القياس اللي الملف ده مبني عليه (من tools/gun_fit.gd على soldier.glb):
#   العظمة +Y بتشاور على اتجاه العظمة. mixamorig_RightArm في الريست T-pose بيشاور على +X.
#   الدوران حول X بيلفّ العظمة حول نفسها ⇒ صفر تغيير (ده اللي كان بيخلي كل المحاولات ترجع 0).
#   الهدف المقاس: الزند ٦٤° عن الأفق · الإيد ٠٫٢٢ م تحت الكتف · ٠٫٣٣ م قدامه.
const AIM_UPPER_DIR := Vector3(0.22, -0.90, -0.38)
const AIM_FORE_DIR := Vector3(0.06, -0.05, -1.00)
# 26-12: الدراع الشمال بنفس الاتجاهات بس معكوسة على X — عظمتها ممدودة على -X في الريست.
# القياس بعد التطبيق: ٦٤٫٠° عن الأفق، زي اليمين بالظبط.
const AIM_UPPER_DIR_L := Vector3(-0.22, -0.90, -0.38)
const AIM_FORE_DIR_L := Vector3(-0.06, -0.05, -1.00)
# 26-12: دوران السلاح في القبضة. اتجرّب ٧ إعدادات وكل واحد اتصوّر واتفتح؛
# GY90Z90 هو الوحيد اللي الماسورة فيه أفقية لقدام والمقبض في الكف.
const GUN_GRIP_ROT_DEG := Vector3(0.0, 90.0, 90.0)


static func _aim_bone(sk: Skeleton3D, idx: int, target: Vector3) -> bool:
	if sk == null or idx < 0:
		return false
	var cur: Transform3D = sk.global_transform * sk.get_bone_global_pose(idx)
	var cur_dir: Vector3 = cur.basis.y.normalized()
	var want: Vector3 = target.normalized()
	if cur_dir.length() < 0.0001:
		return false
	var delta := Quaternion(cur_dir, want)
	var new_world: Quaternion = (delta * cur.basis.get_rotation_quaternion()).normalized()
	var pidx: int = sk.get_bone_parent(idx)
	var parent_rot := Quaternion.IDENTITY
	if pidx >= 0:
		parent_rot = (sk.global_transform * sk.get_bone_global_pose(pidx)).basis.get_rotation_quaternion()
	var rest_rot: Quaternion = sk.get_bone_rest(idx).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(idx, (rest_rot.inverse() * (parent_rot.inverse() * new_world)).normalized())
	return true


# بيرجّع الوضع الحقيقي بعد التطبيق — مش بيقول «اتعمل» قبل ما يقيس.
static func aim_pose(sk: Skeleton3D) -> Dictionary:
	var rep := {"upper": -1, "fore": -1, "hand": -1, "upper_deg": 0.0, "hand_dy_m": 0.0, "hand_fwd_m": 0.0}
	if sk == null:
		return rep
	var ua := _find(sk, "mixamorig_RightArm")
	var fa := _find(sk, "mixamorig_RightForeArm")
	var hb := _find(sk, "mixamorig_RightHand")
	if ua < 0:
		ua = _find(sk, "Bip01 R UpperArm")
	if fa < 0:
		fa = _find(sk, "Bip01 R Forearm")
	if hb < 0:
		hb = _find(sk, "Bip01 R Hand")
	rep["upper"] = ua
	rep["fore"] = fa
	rep["hand"] = hb
	_aim_bone(sk, ua, AIM_UPPER_DIR)
	_aim_bone(sk, fa, AIM_FORE_DIR)
	# 26-12: الدراع الشمال — كانت لسه مفرودة أفقي (T-pose) في الكادر.
	var la := _find(sk, "mixamorig_LeftArm")
	var lf := _find(sk, "mixamorig_LeftForeArm")
	if la < 0:
		la = _find(sk, "Bip01 L UpperArm")
	if lf < 0:
		lf = _find(sk, "Bip01 L Forearm")
	_aim_bone(sk, la, AIM_UPPER_DIR_L)
	_aim_bone(sk, lf, AIM_FORE_DIR_L)
	rep["left_upper"] = la
	rep["left_fore"] = lf
	# من غير التحديث الإجباري القراءة بترجع قيم قديمة — قياس على وضع مش مطبّق.
	sk.force_update_all_bone_transforms()
	if ua < 0 or fa < 0 or hb < 0:
		return rep
	var sh_p: Vector3 = sk.global_transform * sk.get_bone_global_pose(ua).origin
	var el_p: Vector3 = sk.global_transform * sk.get_bone_global_pose(fa).origin
	var hd_p: Vector3 = sk.global_transform * sk.get_bone_global_pose(hb).origin
	var up_vec: Vector3 = el_p - sh_p
	rep["upper_deg"] = rad_to_deg(atan2(absf(up_vec.y), Vector2(up_vec.x, up_vec.z).length()))
	rep["hand_dy_m"] = sh_p.y - hd_p.y
	rep["hand_fwd_m"] = sh_p.z - hd_p.z
	# 26-12: زاوية الدراع الشمال لازم تبقى قريبة من ٦٤° بتاعة اليمين.
	if la >= 0 and lf >= 0:
		var lsh: Vector3 = sk.global_transform * sk.get_bone_global_pose(la).origin
		var lel: Vector3 = sk.global_transform * sk.get_bone_global_pose(lf).origin
		var lv: Vector3 = lel - lsh
		rep["left_upper_deg"] = rad_to_deg(atan2(absf(lv.y), Vector2(lv.x, lv.z).length()))
	else:
		rep["left_upper_deg"] = -1.0
	return rep


# 26-12: مقياس السلاح الصح = على الحجم في العالم بعد التركيب.
# عيب مقاس: ريج soldier.glb جذره بمقياس ٠٫٠١ (السنتيمتر)، فأي سلاح بيتحط تحت عظمة
# بيتصغّر ١٠٠ مرة ويختفي. القياس في البروب: len_before_fix=0.01 م.
static func fit_gun_world(gun: Node3D, player_height: float = 1.85, ratio: float = 0.40, want_len: float = 0.0) -> Dictionary:
	# 27-12 (main): كل سلاح كان بيتظبط على 0.40 × 1.85 = ٠٫٧٤ م مهما كان نوعه —
	# فالمسدس طلع ٧٤ سم زي البندقية. want_len بيدّي الطول الحقيقي لكل نوع من GUN_LEN.
	var rep := {"len_before_m": 0.0, "scale_applied": 1.0, "len_after_m": 0.0}
	if gun == null:
		return rep
	var wb := AABB()
	var wf := true
	for mi in gun.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3 == null or m3.mesh == null:
			continue
		var box: AABB = m3.global_transform * m3.get_aabb()
		wb = box if wf else wb.merge(box)
		wf = false
	if wf:
		return rep
	var want: float = (want_len if want_len > 0.0 else player_height * ratio)
	var cur_len: float = maxf(wb.size.x, maxf(wb.size.y, wb.size.z))
	rep["len_before_m"] = cur_len
	if cur_len <= 0.000001:
		return rep
	var f: float = want / cur_len
	gun.scale = gun.scale * f
	rep["scale_applied"] = f
	rep["len_after_m"] = cur_len * f
	return rep
