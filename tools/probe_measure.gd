extends SceneTree
# قياس حي: طول الجسم الفعلي (AABB عالمي) + ارتفاع عظمة الرأس + حركة عظمة بين فريمين
var rig
var f := 0
var r3 := Vector3.ZERO
var r60 := Vector3.ZERO

func _init():
	pass

func _measure(tag: String):
	var mn := 1e9
	var mx := -1e9
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var ab: AABB = mi.get_aabb()
		for k in 8:
			var c = ab.position + Vector3(ab.size.x * (k & 1), ab.size.y * ((k >> 1) & 1), ab.size.z * ((k >> 2) & 1))
			var wy = (mi.global_transform * c).y
			mn = minf(mn, wy); mx = maxf(mx, wy)
	var head_y := -999.0
	if rig.skel:
		var hi = rig.bone.get("mixamorig_Head", -1)
		if hi >= 0:
			head_y = (rig.skel.global_transform * rig.skel.get_bone_global_pose(hi).origin).y
	print(tag, "_BODY_H=", snappedf(mx - mn, 0.001), " MIN_Y=", snappedf(mn, 0.001), " MAX_Y=", snappedf(mx, 0.001),
		" HEAD_Y=", snappedf(head_y, 0.001), " ANIM=", rig.anim.current_animation, " POS=", snappedf(rig.anim.current_animation_position, 0.01))

func _process(_d):
	f += 1
	if f == 1:
		var Rig = load("res://scripts/rig.gd")
		rig = Rig.new()
		root.add_child(rig)
		rig.build(Color(0.45, 0.55, 0.4))
		return false
	if f < 3:
		return false
	if f == 30:
		_measure("F30")
		var hi = rig.bone.get("mixamorig_Head", 0)
		r3 = rig.skel.get_bone_pose_rotation(hi).get_euler()
	if f == 60:
		var hi = rig.bone.get("mixamorig_Head", 0)
		r60 = rig.skel.get_bone_pose_rotation(hi).get_euler()
		_measure("F60")
		print("HEAD_ROT_F30=", r3, " HEAD_ROT_F60=", r60, " MOVED=", (r60 - r3).length() > 0.0001)
		print("HAS_IDLE=", rig.anim.has_animation(rig.CLIP_IDLE), " HAS_WALK=", rig.anim.has_animation(rig.CLIP_WALK), " HAS_RUN=", rig.anim.has_animation(rig.CLIP_RUN), " HAS_JUMP=", rig.anim.has_animation(rig.CLIP_JUMP), " HAS_DEATH=", rig.anim.has_animation(rig.CLIP_DEATH))
		quit()
	return false
