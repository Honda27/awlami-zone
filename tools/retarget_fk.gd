extends SceneTree
# إعادة استهداف حقيقية بالـFK: نحسب الدوران العالمي (armature space) للمصدر كل لحظة،
# نطلع منه الفرق عن وضعه الساكن، ونطبّقه على وضع الهدف الساكن، ونحوّله لمحلي بسلسلة الآباء.
const SRC := "res://models/char/Male_Casual.glb"
const DST := "res://models/char/rocketbox/Female_Adult_04.glb"
const OUT := "res://models/char/rocketbox/Female_Adult_05.glb"
const FPS := 30.0
const YAW_CORR := Quaternion(Vector3.UP, PI)
const MAP := {
	"Hips": "Bip01 Pelvis",
	"Abdomen": "Bip01 Spine",
	"Torso": "Bip01 Spine1",
	"Neck": "Bip01 Neck",
	"Head": "Bip01 Head",
	"Shoulder.L": "Bip01 L Clavicle",
	"UpperArm.L": "Bip01 L UpperArm",
	"LowerArm.L": "Bip01 L Forearm",
	"Palm.L": "Bip01 L Hand",
	"Shoulder.R": "Bip01 R Clavicle",
	"UpperArm.R": "Bip01 R UpperArm",
	"LowerArm.R": "Bip01 R Forearm",
	"Palm.R": "Bip01 R Hand",
	"UpperLeg.L": "Bip01 L Thigh",
	"LowerLeg.L": "Bip01 L Calf",
	"Foot.L": "Bip01 L Foot",
	"UpperLeg.R": "Bip01 R Thigh",
	"LowerLeg.R": "Bip01 R Calf",
	"Foot.R": "Bip01 R Foot",
}
const CLIPS := {"Man_Walk": "mil_walk", "Man_Run": "mil_run", "Man_Death": "mil_death"}

var s_sk: Skeleton3D
var d_sk: Skeleton3D
var s_track := {}   # bone name -> track index
var s_parent := []
var s_rest := []
var d_rest := []
var d_parent := []

func _init() -> void:
	var s_inst = load(SRC).instantiate()
	root.add_child(s_inst)
	s_sk = s_inst.find_children("*", "Skeleton3D", true, false)[0]
	var s_ap: AnimationPlayer = s_inst.find_children("*", "AnimationPlayer", true, false)[0]
	var d_inst = load(DST).instantiate()
	root.add_child(d_inst)
	d_sk = d_inst.find_children("*", "Skeleton3D", true, false)[0]
	for b in s_sk.get_bone_count():
		s_parent.append(s_sk.get_bone_parent(b))
		s_rest.append(s_sk.get_bone_rest(b).basis.get_rotation_quaternion())
	for b in d_sk.get_bone_count():
		d_parent.append(d_sk.get_bone_parent(b))
		d_rest.append(d_sk.get_bone_rest(b).basis.get_rotation_quaternion())
	var lib := AnimationLibrary.new()
	for src_name in CLIPS.keys():
		var full: String = "HumanArmature|" + src_name
		if not s_ap.has_animation(full):
			print("MISS ", full)
			continue
		var sa: Animation = s_ap.get_animation(full)
		s_track.clear()
		for ti in sa.get_track_count():
			if sa.track_get_type(ti) == Animation.TYPE_ROTATION_3D:
				s_track[str(sa.track_get_path(ti)).get_slice(":", 1)] = ti
		var na := Animation.new()
		na.length = sa.length
		na.loop_mode = Animation.LOOP_LINEAR if src_name != "Man_Death" else Animation.LOOP_NONE
		# مسارات الهدف
		var dtr := {}
		for bn in MAP.keys():
			var t2 := na.add_track(Animation.TYPE_ROTATION_3D)
			na.track_set_path(t2, NodePath("Bip01/Skeleton3D:" + MAP[bn]))
			na.track_set_interpolation_type(t2, Animation.INTERPOLATION_LINEAR)
			dtr[bn] = t2
		# عيّنات زمنية
		var n := int(ceil(sa.length * FPS))
		for f in n + 1:
			var t: float = minf(float(f) / FPS, sa.length)
			var s_world := _src_world(sa, t)
			var memo := {}
			for bn in MAP.keys():
				var b: int = _d_idx(MAP[bn])
				var target: Quaternion = _target(bn, s_world, memo)
				var pworld: Quaternion = _parent_target(d_parent[b], s_world, memo)
				var local: Quaternion = (pworld.inverse() * target).normalized()
				na.rotation_track_insert_key(dtr[bn], t, local)
		lib.add_animation(CLIPS[src_name], na)
		print("FK ", src_name, " -> ", CLIPS[src_name], " tracks=", na.get_track_count(), " keys=", n + 1, " len=", snappedf(na.length, 0.01))
	# وضع الوقوف من المشي عند لحظة مرور القدمين
	var wk: Animation = lib.get_animation("mil_walk")
	var st := Animation.new()
	st.length = 1.0
	st.loop_mode = Animation.LOOP_LINEAR
	for ti in wk.get_track_count():
		var nt := st.add_track(Animation.TYPE_ROTATION_3D)
		st.track_set_path(nt, wk.track_get_path(ti))
		st.rotation_track_insert_key(nt, 0.0, _q_at(wk, ti, 0.30))
	lib.add_animation("mil_stand", st)
	var err := ResourceSaver.save(lib, OUT)
	print("SAVE ", OUT, " err=", err, " clips=", lib.get_animation_list())

func _s_idx(bone_name: String) -> int:
	for b in s_sk.get_bone_count():
		if s_sk.get_bone_name(b) == bone_name:
			return b
	return -1

func _d_idx(bone_name: String) -> int:
	return d_sk.find_bone(bone_name)

func _topo_order() -> Array:
	# ترتيب الآباء قبل الأبناء حسب سلسلة الهدف
	var out := []
	var remaining := MAP.keys()
	while remaining.size() > 0:
		var progressed := false
		for bn in remaining.duplicate():
			var b: int = _d_idx(MAP[bn])
			var p: int = d_parent[b]
			var pname := d_sk.get_bone_name(p) if p >= 0 else ""
			var p_mapped := MAP.values().has(pname)
			if p < 0 or not p_mapped or out.has(_d_name_by_bone(p)):
				out.append(bn)
				remaining.erase(bn)
				progressed = true
		if not progressed:
			out.append_array(remaining)
			break
	return out

func _d_name_by_bone(p: int) -> String:
	var nm := d_sk.get_bone_name(p)
	for k in MAP.keys():
		if MAP[k] == nm:
			return k
	return ""

func _src_rest_world(b: int) -> Quaternion:
	return s_sk.get_bone_global_rest(b).basis.get_rotation_quaternion().normalized()

func _d_rest_world(b: int) -> Quaternion:
	return d_sk.get_bone_global_rest(b).basis.get_rotation_quaternion().normalized()

func _src_world(a: Animation, t: float) -> Dictionary:
	var memo := {}
	_src_world_rec(a, t, memo, -1)
	return memo

func _src_world_rec(a: Animation, t: float, memo: Dictionary, _unused: int) -> void:
	for b in s_sk.get_bone_count():
		_src_bone_world(a, t, memo, b)

func _src_bone_world(a: Animation, t: float, memo: Dictionary, b: int) -> Quaternion:
	if memo.has(b):
		return memo[b]
	var local: Quaternion = s_rest[b]
	var bn := s_sk.get_bone_name(b)
	if s_track.has(bn):
		local = _q_at(a, s_track[bn], t)
	var p: int = s_parent[b]
	var world: Quaternion = local
	if p >= 0:
		world = _src_bone_world(a, t, memo, p) * local
	world = world.normalized()
	memo[b] = world
	return world

func _q_at(a: Animation, tr: int, t: float) -> Quaternion:
	var n := a.track_get_key_count(tr)
	if n == 0:
		return Quaternion.IDENTITY
	if n == 1:
		return a.track_get_key_value(tr, 0)
	if t <= a.track_get_key_time(tr, 0):
		return a.track_get_key_value(tr, 0)
	for k in range(1, n):
		var tk: float = a.track_get_key_time(tr, k)
		if t <= tk:
			var ta: float = a.track_get_key_time(tr, k - 1)
			var f: float = (t - ta) / maxf(tk - ta, 0.00001)
			return (a.track_get_key_value(tr, k - 1) as Quaternion).slerp(a.track_get_key_value(tr, k), f).normalized()
	return a.track_get_key_value(tr, n - 1)

func _align(db: int, sb: int) -> Quaternion:
	var dd := _rest_dir(d_sk, db)
	var sd := _rest_dir(s_sk, sb)
	if dd.length() < 0.001 or sd.length() < 0.001:
		return Quaternion.IDENTITY
	return Quaternion(dd, sd).normalized()

func _rest_dir(sk: Skeleton3D, b: int) -> Vector3:
	var c := -1
	for i in sk.get_bone_count():
		if sk.get_bone_parent(i) == b:
			c = i
			break
	if c < 0:
		return Vector3.ZERO
	var rb := sk.get_bone_rest(b)
	var rc := sk.get_bone_rest(c)
	var off: Vector3 = rb.basis.inverse() * (rc.origin - rb.origin)
	if off.length() < 0.0001:
		return Vector3.ZERO
	return (sk.get_bone_global_rest(b).basis * off).normalized()

func _is_arm(bn: String) -> bool:
	return bn.begins_with("Shoulder") or bn.begins_with("UpperArm") or bn.begins_with("LowerArm") or bn.begins_with("Palm")

func _name_of_bone(p: int) -> String:
	if p < 0:
		return ""
	var nm := d_sk.get_bone_name(p)
	for k in MAP.keys():
		if MAP[k] == nm:
			return k
	return ""

func _parent_target(p: int, s_world: Dictionary, memo: Dictionary) -> Quaternion:
	if p < 0:
		return Quaternion.IDENTITY
	var nm := _name_of_bone(p)
	if nm == "":
		return _d_rest_world(p)
	return _target(nm, s_world, memo)

func _target(bn: String, s_world: Dictionary, memo: Dictionary) -> Quaternion:
	if memo.has(bn):
		return memo[bn]
	var b: int = _d_idx(MAP[bn])
	var sb: int = _s_idx(bn)
	var target: Quaternion
	if _is_arm(bn) and bn.ends_with(".R"):
		# اليمين معكوس الإطار: بناخد الشمال ونعمله مرآة على محور X (q -> x,-y,-z,w)
		var ql: Quaternion = _target(bn.replace(".R", ".L"), s_world, memo)
		target = Quaternion(ql.x, -ql.y, -ql.z, ql.w).normalized()
		memo[bn] = target
		return target
	if _is_arm(bn) and not bn.begins_with("Shoulder"):
		# 23-12 (تجربة B): الشمال كان بياخد دوران عالمي كأنه محلي ⇒ الدراع بتطلع بره.
		# بنستخدم نفس معادلة الـrest بتاعة باقي الجسم، واليمين تفضل مرآة منه.
		var dl: Quaternion = s_world[sb] * _src_rest_world(sb).inverse()
		dl = YAW_CORR * dl * YAW_CORR.inverse()
		target = (dl * _d_rest_world(b)).normalized()
	else:
		var dw: Quaternion = s_world[sb] * _src_rest_world(sb).inverse()
		dw = YAW_CORR * dw * YAW_CORR.inverse()
		target = (dw * _d_rest_world(b)).normalized()
	memo[bn] = target
	return target
