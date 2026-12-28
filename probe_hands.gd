extends SceneTree

func _dist(sk: Skeleton3D) -> String:
	var out := ""
	for pair in [["mixamorig:LeftHand","mixamorig:RightHand"],["mixamorig_LeftHand","mixamorig_RightHand"],["Bip01 L Hand","Bip01 R Hand"]]:
		var a: int = sk.find_bone(pair[0])
		var b: int = sk.find_bone(pair[1])
		if a >= 0 and b >= 0:
			var pa: Vector3 = sk.get_bone_global_pose(a).origin
			var pb: Vector3 = sk.get_bone_global_pose(b).origin
			out += "%s=%.3f " % [pair[0], pa.distance_to(pb)]
	return out if out != "" else "no_hand_bones"

func _init() -> void:
	var models: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--m="):
			models.append(a.substr(4))
	for m in models:
		_test(String(m))
	quit(0)

func _test(p: String) -> void:
	var rig = load("res://scripts/rig.gd").new()
	rig.model_path_override = p
	var own := Node3D.new()
	get_root().add_child(own)
	own.add_child(rig)
	rig.build(Color(1,1,1))
	var ap: AnimationPlayer = rig.anim
	var hap: AnimationPlayer = rig.human_anim
	var sk: Skeleton3D = rig.skel
	print("PROBE model=", p, " anim_null=", (ap == null), " human_anim_null=", (hap == null), " skel_null=", (sk == null))
	if ap != null:
		print("  AP path=", ap.get_path(), " clips=", ap.get_animation_list(), " libs=", ap.get_animation_library_list())
		var first: String = ap.get_animation_list()[0] if ap.get_animation_list().size() > 0 else ""
		if first != "":
			var a: Animation = ap.get_animation(first)
			var bad := 0
			for i in a.get_track_count():
				var np: NodePath = a.track_get_path(i)
				var target: Node = ap.get_node_or_null(np)
				if target == null:
					bad += 1
			print("  TRACKS clip=", first, " n=", a.get_track_count(), " unresolved=", bad)
			print("  TRACK0 path=", a.track_get_path(0) if a.get_track_count() > 0 else "-")
	if sk != null:
		print("  BONES n=", sk.get_bone_count(), " rest_dist=", _dist(sk))
		if ap != null:
			for clip in ["Idle", "Walk", "Run"]:
				if ap.has_animation(clip):
					ap.stop()
					ap.play(clip)
					ap.advance(1.0)
					if sk.has_method("force_update_all_bone_transforms"):
						sk.force_update_all_bone_transforms()
					print("  CLIP ", clip, " t=1 dist=", _dist(sk), " assigned=", ap.assigned_animation, " playing=", ap.is_playing())
					ap.advance(4.0)
					if sk.has_method("force_update_all_bone_transforms"):
						sk.force_update_all_bone_transforms()
					print("  CLIP ", clip, " t=5 dist=", _dist(sk))
