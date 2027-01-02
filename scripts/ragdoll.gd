# راجدول بنود المحرك نفسها: PhysicalBoneSimulator3D + PhysicalBone3D.
# مفيش فيزيا مكتوبة بإيد: المحرك هو اللي بيحل النقاط والتصادم، إحنا بس بنبني العظام من الـSkeleton3D
# وبنشغّل محاكاة المحرك بـphysical_bones_start_simulation().
extends RefCounted

const MIN_CAPSULE_RADIUS := 0.02
const MAX_CAPSULE_RADIUS := 0.14

# بيرجّع PhysicalBoneSimulator3D مربوط تحت الـSkeleton3D، وعظامه PhysicalBone3D لكل عظمة.
static func attach(skel: Skeleton3D, total_mass := 70.0) -> PhysicalBoneSimulator3D:
	var sim := PhysicalBoneSimulator3D.new()
	sim.name = "PhysicalBoneSimulator3D"
	skel.add_child(sim)
	var n := skel.get_bone_count()
	var bodies := 0
	var mass := clampf(total_mass / float(maxi(n - 1, 1)), 0.2, 12.0)
	for i in n:
		if skel.get_bone_parent(i) < 0:
			continue  # الجذر مالوش جسم: الراجدول بيقع بالجاذبية من الحوض
		var bone_name := skel.get_bone_name(i)
		var rest: Vector3 = skel.get_bone_global_rest(i).origin
		var prest: Vector3 = skel.get_bone_global_rest(skel.get_bone_parent(i)).origin
		var length := maxf(rest.distance_to(prest), 0.02)
		var b := PhysicalBone3D.new()
		b.name = "PB_" + String(bone_name)
		b.bone_name = bone_name
		b.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		b.mass = mass
		b.friction = 0.9
		b.can_sleep = true
		var cap := CapsuleShape3D.new()
		cap.radius = clampf(length * 0.25, MIN_CAPSULE_RADIUS, MAX_CAPSULE_RADIUS)
		cap.height = maxf(length, cap.radius * 2.05)
		var cs := CollisionShape3D.new()
		cs.name = "shape"
		cs.shape = cap
		b.add_child(cs)
		sim.add_child(b)
		bodies += 1
	return sim
