extends Node
# 26-12: هل الرجلين بيتنية في الخفض؟ قراءة زاوية الركبة فقط (بدون أي كتابة على السكلتون).
var rig = null
func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 22:
		await get_tree().process_frame
	main = get_tree().current_scene
	var p = main.get("player")
	rig = p.get("rig")
	var sk: Skeleton3D = rig.get("skel")
	var ap: AnimationPlayer = rig.get("anim")
	if ap != null and ap.get_current_animation() != "":
		var a: Animation = ap.get_animation(ap.get_current_animation())
		var tr := []
		if a != null:
			for t in a.get_track_count():
				var pth := a.track_get_path(t)
				if String(pth).contains("Thigh") or String(pth).contains("Calf") or String(pth).contains("Hips"):
					tr.append(String(pth))
		print("KNEE2 anim=", ap.get_current_animation(), " tracks=", a.get_track_count() if a else -1, " leg_tracks=", tr.size(), " sample=", tr.slice(0, 3))
	else:
		print("KNEE2 anim=", ap != null, " current=", ap.get_current_animation() if ap else "nil")
	# قياس الوقوف
	print("KNEE2 stand=", _knee(sk))
	rig.set("stance_now", 1)
	for i in 16:
		await get_tree().process_frame
	print("KNEE2 crouch=", _knee(sk), " crouch_w=", snappedf(float(rig.get("crouch_w")), 0.01))
	rig.set("stance_now", 0)
	for i in 10:
		await get_tree().process_frame
	print("KNEE2 back=", _knee(sk))
	get_tree().quit()

func _knee(sk: Skeleton3D) -> float:
	sk.force_update_all_bone_transforms()
	var th := sk.find_bone("Bip01 L Thigh")
	var cf := sk.find_bone("Bip01 L Calf")
	var ft := sk.find_bone("Bip01 L Foot")
	if th < 0 or cf < 0 or ft < 0:
		return -1.0
	var ph: Vector3 = sk.global_transform * sk.get_bone_global_pose(th).origin
	var pk: Vector3 = sk.global_transform * sk.get_bone_global_pose(cf).origin
	var pf: Vector3 = sk.global_transform * sk.get_bone_global_pose(ft).origin
	return snappedf(rad_to_deg((ph - pk).angle_to(pf - pk)), 0.1)
