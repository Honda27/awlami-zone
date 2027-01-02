extends SkeletonModifier3D
# ٢٩-١٢: تثبيت القدمين على الأرض — SkeletonModifier3D (المسار المدعوم في ٤.٤؛ SkeletonIK3D مهجور).
# كل الحساب في العالم (متر)، والكتابة في الهيكل بعد تحويل واحد — عشان مقياس الهيكل (سنتيمتر/سكيل)
# ميبوّظش الاتجاهات. لو الرجل مش قادرة توصل الأرض، الحوض بينزل بالفرق (زي اللي بيعمله أي foot IK).
# ريج ميكسامو بس (mixamorig_*) — ريج Male_Casual مكسور.

@export var foot_bones: PackedStringArray = ["mixamorig_LeftFoot", "mixamorig_RightFoot"]
@export var hips_bone := "mixamorig_Hips"
@export var foot_clearance := 0.0
@export var max_reach_ratio := 0.995
@export var hips_drop := true
@export var enabled := true

var solved := 0
var dropped := 0.0
var skipped := 0


func _process_modification() -> void:
	if not enabled:
		return
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return
	var xf: Transform3D = skel.global_transform
	var inv: Transform3D = xf.affine_inverse()
	var plans: Array = []
	var need_drop := 0.0
	for nm in foot_bones:
		var fi: int = skel.find_bone(nm)
		if fi < 0:
			continue
		var ki: int = skel.get_bone_parent(fi)
		var hi: int = skel.get_bone_parent(ki) if ki >= 0 else -1
		if hi < 0:
			continue
		var ankle_w: Vector3 = xf * skel.get_bone_global_pose(fi).origin
		var ground: Variant = _ray_ground(ankle_w)
		if ground == null:
			skipped += 1
			continue
		var target_w: Vector3 = (ground as Vector3) + Vector3.UP * foot_clearance
		var knee_w: Vector3 = xf * skel.get_bone_global_pose(ki).origin
		var hip_w: Vector3 = xf * skel.get_bone_global_pose(hi).origin
		var l1: float = (knee_w - hip_w).length()
		var l2: float = (ankle_w - knee_w).length()
		if l1 <= 0.0001 or l2 <= 0.0001:
			skipped += 1
			continue
		var reach: float = (l1 + l2) * max_reach_ratio
		var d: float = (target_w - hip_w).length()
		if hips_drop and d > reach:
			need_drop = maxf(need_drop, d - reach)
		plans.append({"fi": fi, "ki": ki, "hi": hi, "target": target_w, "l1": l1, "l2": l2})
	if plans.is_empty():
		return
	if need_drop > 0.0005:
		var hips: int = skel.find_bone(hips_bone)
		if hips >= 0:
			var hp: Transform3D = skel.get_bone_global_pose(hips)
			var par: int = skel.get_bone_parent(hips)
			var g_par: Transform3D = skel.get_bone_global_pose(par) if par >= 0 else Transform3D.IDENTITY
			var down_in_skel: Vector3 = inv.basis * (Vector3.DOWN * need_drop)
			skel.set_bone_pose(hips, g_par.affine_inverse() * Transform3D(hp.basis, hp.origin + down_in_skel))
			dropped = need_drop
	for p in plans:
		_solve(skel, xf, inv, p)


func _solve(skel: Skeleton3D, xf: Transform3D, inv: Transform3D, p: Dictionary) -> void:
	var fi: int = p["fi"]; var ki: int = p["ki"]; var hi: int = p["hi"]
	var target: Vector3 = p["target"]
	var l1: float = p["l1"]; var l2: float = p["l2"]
	var hip_w: Vector3 = xf * skel.get_bone_global_pose(hi).origin
	var knee_w: Vector3 = xf * skel.get_bone_global_pose(ki).origin
	var ankle_w: Vector3 = xf * skel.get_bone_global_pose(fi).origin
	var reach: float = (l1 + l2) * max_reach_ratio
	var d: float = clampf((target - hip_w).length(), absf(l1 - l2) + 0.0005, reach)
	var fwd: Vector3 = (target - hip_w).normalized()
	var pole: Vector3 = (knee_w - hip_w) - fwd * (knee_w - hip_w).dot(fwd)
	if pole.length_squared() < 1e-8:
		pole = fwd.cross(Vector3.RIGHT)
		if pole.length_squared() < 1e-8:
			pole = fwd.cross(Vector3.UP)
	pole = pole.normalized()
	var alpha: float = acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var hip_dir: Vector3 = (fwd * cos(alpha) + pole * sin(alpha)).normalized()
	var knee_new: Vector3 = hip_w + hip_dir * l1
	var ankle_new: Vector3 = hip_w + fwd * d
	var q_hip: Quaternion = Quaternion((knee_w - hip_w).normalized(), hip_dir)
	var q_knee: Quaternion = Quaternion((ankle_w - knee_w).normalized(), (ankle_new - knee_new).normalized())
	var w_hip: Transform3D = xf * skel.get_bone_global_pose(hi)
	var w_knee: Transform3D = xf * skel.get_bone_global_pose(ki)
	var w_foot: Transform3D = xf * skel.get_bone_global_pose(fi)
	var hip_new := Transform3D(Basis(q_hip) * w_hip.basis, hip_w)
	var knee_new_xf := Transform3D(Basis(q_hip * q_knee) * w_knee.basis, knee_new)
	var foot_new := Transform3D(Basis(q_hip * q_knee) * w_foot.basis, ankle_new)
	var par_hi: int = skel.get_bone_parent(hi)
	var s_par_hip: Transform3D = inv * (xf * skel.get_bone_global_pose(par_hi)) if par_hi >= 0 else Transform3D.IDENTITY
	var s_hip: Transform3D = inv * hip_new
	var s_knee: Transform3D = inv * knee_new_xf
	var s_foot: Transform3D = inv * foot_new
	skel.set_bone_pose(hi, s_par_hip.affine_inverse() * s_hip)
	skel.set_bone_pose(ki, s_hip.affine_inverse() * s_knee)
	skel.set_bone_pose(fi, s_knee.affine_inverse() * s_foot)
	solved += 1


func _ray_ground(from_world: Vector3) -> Variant:
	var space := get_viewport().world_3d.direct_space_state if is_inside_tree() else null
	if space == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(from_world + Vector3.UP * 0.05, from_world + Vector3.DOWN * 3.0)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return null
	return hit["position"]


func foot_heights() -> Dictionary:
	var out := {}
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return out
	for nm in foot_bones:
		var fi: int = skel.find_bone(nm)
		if fi < 0:
			continue
		var w: Vector3 = skel.global_transform * skel.get_bone_global_pose(fi).origin
		var g: Variant = _ray_ground(w)
		out[nm] = (-1.0 if g == null else w.y - (g as Vector3).y)
	return out
