extends Node
var rig = null
func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 20:
		await get_tree().process_frame
	var p = main.get("player")
	rig = p.get("rig")
	var sk = rig.get("skel")
	print("KNEE skel=", sk != null, " bones=", sk.get_bone_count() if sk else 0)
	var th = sk.find_bone("Bip01 L Thigh"); var cf = sk.find_bone("Bip01 L Calf"); var ft = sk.find_bone("Bip01 L Foot")
	var ua = sk.find_bone("Bip01 L UpperArm"); var fa = sk.find_bone("Bip01 L Forearm")
	print("KNEE idx thigh=", th, " calf=", cf, " foot=", ft, " uarm=", ua, " farm=", fa)
	func_meas("rest", sk, th, cf, ft, ua, fa, Vector3.ZERO, Vector3.ZERO)
	for axis in [Vector3(1,0,0), Vector3(0,1,0), Vector3(0,0,1)]:
		func_meas("axis" + str(axis), sk, th, cf, ft, ua, fa, axis * deg_to_rad(46.0), -axis * deg_to_rad(72.0))
	get_tree().quit()

func func_meas(tag: String, sk, th: int, cf: int, ft: int, ua: int, fa: int, rth: Vector3, rcf: Vector3) -> void:
	for i in [th, cf, ft, ua, fa]:
		var rest: Transform3D = sk.get_bone_rest(i)
		sk.set_bone_pose_rotation(i, rest.basis.get_rotation_quaternion())
		sk.set_bone_pose_position(i, rest.origin)
	if rth != Vector3.ZERO:
		sk.set_bone_pose_rotation(th, sk.get_bone_pose_rotation(th) * Quaternion.from_euler(rth))
		sk.set_bone_pose_rotation(cf, sk.get_bone_pose_rotation(cf) * Quaternion.from_euler(rcf))
	var ph = sk.global_transform * sk.get_bone_global_pose(th).origin
	var pk = sk.global_transform * sk.get_bone_global_pose(cf).origin
	var pf = sk.global_transform * sk.get_bone_global_pose(ft).origin
	var knee = rad_to_deg((ph - pk).angle_to(pf - pk))
	var hu = sk.global_transform * sk.get_bone_global_pose(ua).origin
	var hf = sk.global_transform * sk.get_bone_global_pose(fa).origin
	print("KNEE ", tag, " knee_deg=", snappedf(knee, 0.1), " hip_y=", snappedf(ph.y, 0.01), " knee_y=", snappedf(pk.y, 0.01), " arm_dir=", (hf - hu).normalized().snapped(Vector3(0.01,0.01,0.01)))
