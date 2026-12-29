extends SkeletonModifier3D
# ٢٩-١٢: تثبيت القدمين على الأرض — قرار مهند ٨:٤٠: المسار المدعوم في ٤.٤ هو SkeletonModifier3D
# (SkeletonIK3D مهجور)، والقياس بـraycast تحت القدم مش من get_bone_global_pose.
# الطريقة: two-bone analytic IK (hip → knee → ankle) في فضاء الهيكل، والهدف نقطة الأرض تحت القدم.
# بيتطبق على ريج ميكسامو بس (الأسماء mixamorig_*) — ريج Male_Casual مكسور ومينفعش عليه.

@export var foot_bones: PackedStringArray = ["mixamorig_LeftFoot", "mixamorig_RightFoot"]
@export var foot_clearance := 0.0     # ارتفاع القدم المطلوب عن الأرض (متر)
@export var max_reach_ratio := 0.995  # نسبة أقصى امتداد للرجل قبل ما نستسلم
@export var enabled := true

var solved := 0
var skipped := 0


func _process_modification() -> void:
	if not enabled:
		return
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return
	for nm in foot_bones:
		var fi: int = skel.find_bone(nm)
		if fi < 0:
			continue
		_solve_leg(skel, fi)


func _solve_leg(skel: Skeleton3D, fi: int) -> void:
	var ki: int = skel.get_bone_parent(fi)
	if ki < 0:
		return
	var hi: int = skel.get_bone_parent(ki)
	if hi < 0:
		return
	var xf: Transform3D = skel.global_transform
	var inv: Transform3D = xf.affine_inverse()
	var ankle_w: Vector3 = xf * skel.get_bone_global_pose(fi).origin
	var ground: Variant = _ray_ground(ankle_w)
	if ground == null:
		skipped += 1
		return
	var target: Vector3 = (ground as Vector3) + Vector3.UP * foot_clearance
	var hip: Vector3 = skel.get_bone_global_pose(hi).origin
	var knee: Vector3 = skel.get_bone_global_pose(ki).origin
	var ankle: Vector3 = skel.get_bone_global_pose(fi).origin
	var tgt: Vector3 = inv * target
	var l1: float = (knee - hip).length()
	var l2: float = (ankle - knee).length()
	if l1 <= 0.0001 or l2 <= 0.0001:
		skipped += 1
		return
	var reach: float = (l1 + l2) * max_reach_ratio
	var d: float = clampf((tgt - hip).length(), absf(l1 - l2) + 0.0001, reach)
	var fwd: Vector3 = (tgt - hip).normalized()
	var pole: Vector3 = (knee - hip) - fwd * (knee - hip).dot(fwd)
	if pole.length_squared() < 1e-8:
		pole = fwd.cross(Vector3.RIGHT)
		if pole.length_squared() < 1e-8:
			pole = fwd.cross(Vector3.UP)
	pole = pole.normalized()
	var ca: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var alpha: float = acos(ca)
	var hip_dir: Vector3 = (fwd * cos(alpha) + pole * sin(alpha)).normalized()
	var knee_new: Vector3 = hip + hip_dir * l1
	var ankle_new: Vector3 = hip + fwd * d
	# الدورانات: من الاتجاه الحالي للاتجاه المطلوب، وبعدها نكتب poses محلية
	var q_hip: Quaternion = Quaternion((knee - hip).normalized(), hip_dir)
	var q_knee: Quaternion = Quaternion((ankle - knee).normalized(), (ankle_new - knee_new).normalized())
	var g_hip: Transform3D = skel.get_bone_global_pose(hi)
	var g_knee: Transform3D = skel.get_bone_global_pose(ki)
	var g_foot: Transform3D = skel.get_bone_global_pose(fi)
	var hip_new := Transform3D(Basis(q_hip) * g_hip.basis, g_hip.origin)
	var knee_new_xf := Transform3D(Basis(q_hip * q_knee) * g_knee.basis, knee_new)
	var foot_new := Transform3D(Basis(q_hip * q_knee) * g_foot.basis, ankle_new)
	var hip_parent: int = skel.get_bone_parent(hi)
	var g_parent: Transform3D = skel.get_bone_global_pose(hip_parent) if hip_parent >= 0 else Transform3D.IDENTITY
	skel.set_bone_pose(hi, g_parent.affine_inverse() * hip_new)
	skel.set_bone_pose(ki, hip_new.affine_inverse() * knee_new_xf)
	skel.set_bone_pose(fi, knee_new_xf.affine_inverse() * foot_new)
	solved += 1
	if solved <= 2:
		print("FIKDBG hip=%s knee=%s ankle=%s tgt=%s d=%.4f l1=%.4f l2=%.4f ankle_new_y=%.4f pose_after=%.4f rest_vs_pose=%s" % [
			str(hip), str(knee), str(ankle), str(tgt), d, l1, l2, ankle_new.y,
			skel.get_bone_global_pose(fi).origin.y,
			str(skel.get_bone_pose(fi).origin != skel.get_bone_rest(fi).origin)])


func _ray_ground(from_world: Vector3) -> Variant:
	var space := get_viewport().world_3d.direct_space_state if is_inside_tree() else null
	if space == null:
		return null
	var q := PhysicsRayQueryParameters3D.create(from_world + Vector3.UP * 0.05, from_world + Vector3.DOWN * 3.0)
	q.exclude = [get_skeleton().get_parent()] if get_skeleton() != null else []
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
