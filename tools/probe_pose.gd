extends SceneTree
var rig
var f := 0
var phase := 0

func _init(): pass

func _bones(tag: String):
	var g = rig.skel.global_transform
	var out = tag
	for b in ["mixamorig_Hips", "mixamorig_Head", "mixamorig_LeftFoot", "mixamorig_RightFoot"]:
		var i = rig.bone.get(b, -1)
		if i >= 0:
			out += " %s_Y=%.3f" % [b.replace("mixamorig_", ""), (g * rig.skel.get_bone_global_pose(i).origin).y]
	var mn := 1e9; var mx := -1e9
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree(): continue
		var ab: AABB = mi.get_aabb()
		for k in 8:
			var c = ab.position + Vector3(ab.size.x*(k&1), ab.size.y*((k>>1)&1), ab.size.z*((k>>2)&1))
			var wy = (mi.global_transform * c).y
			mn = minf(mn, wy); mx = maxf(mx, wy)
	print(out, " MESH_MIN=%.3f MESH_MAX=%.3f H=%.3f CLIP=%s" % [mn, mx, mx-mn, rig.anim.current_animation])

func _process(_d):
	f += 1
	if f == 1:
		var Rig = load("res://scripts/rig.gd")
		rig = Rig.new(); root.add_child(rig); rig.build(Color(0.45,0.55,0.4))
		return false
	if f == 25:
		_bones("FIXED_IDLE")
	if f == 26:
		# نجرب الكليب اللي كان بيقلب الجسم للمقارنة
		rig.anim.play("quat/Idle", 0.0); rig.anim.seek(0.3, true)
	if f == 50:
		_bones("QUAT_IDLE")
		quit()
	return false
