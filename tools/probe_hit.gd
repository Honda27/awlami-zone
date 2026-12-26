extends Node
# 26-12: قياس hit و crouch على ريج بوت حقيقي (اللاعب مش مبني في المسبار).
func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 30:
		await get_tree().process_frame
	var found = null
	for b in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		if b.get("rig") != null:
			found = b
			break
	print("HITTEST body=", found != null)
	if found == null:
		get_tree().quit(); return
	var rig = found.get("rig")
	print("HITTEST hit_method=", rig.has_method("hit"), " crouch_w0=", snappedf(float(rig.get("crouch_w")), 0.01))
	# crouch
	found.set("stance", 1)
	rig.set("stance_now", 1)
	for i in 15:
		await get_tree().process_frame
	print("HITTEST crouch_w_after=", snappedf(float(rig.get("crouch_w")), 0.01))
	rig.set("stance_now", 0)
	found.set("stance", 0)
	for i in 12:
		await get_tree().process_frame
	# hit
	var sk = rig.get("skel")
	var idx: int = -1
	if sk != null:
		for i in (sk as Skeleton3D).get_bone_count():
			if (sk as Skeleton3D).get_bone_name(i) == "mixamorig_Spine1" or (sk as Skeleton3D).get_bone_name(i) == "Bip01 Spine1":
				idx = i
				break
	var before: Quaternion = (sk as Skeleton3D).get_bone_pose_rotation(idx) if (sk != null and idx >= 0) else Quaternion()
	rig.call("hit", 1.0)
	var t0 := Time.get_ticks_msec()
	await get_tree().process_frame
	await get_tree().process_frame
	var peak: Quaternion = (sk as Skeleton3D).get_bone_pose_rotation(idx) if (sk != null and idx >= 0) else Quaternion()
	var peak_deg: float = rad_to_deg(before.angle_to(peak))
	var still := true
	for i in 40:
		await get_tree().process_frame
		if not bool(rig.call("hit_active")):
			still = false
			break
	print("HITTEST spine_idx=", idx, " peak_deg=", snappedf(peak_deg, 0.1), " ended_ms=", Time.get_ticks_msec() - t0, " still_active=", still)
	get_tree().quit()
