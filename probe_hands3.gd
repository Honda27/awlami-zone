extends SceneTree

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--m="):
			_test(a.substr(4))
	quit(0)

func _test(p: String) -> void:
	var rig = load("res://scripts/rig.gd").new()
	rig.model_path_override = p
	var own := Node3D.new()
	get_root().add_child(own)
	own.add_child(rig)
	rig.build(Color(1,1,1))
	var ap: AnimationPlayer = rig.anim
	var sks: Array = rig.find_children("*", "Skeleton3D", true, false)
	var skp := "null"
	if rig.skel != null:
		skp = str(rig.skel.get_path())
	var app := "null"
	var rn := "-"
	if ap != null:
		app = str(ap.get_path())
		rn = str(ap.root_node)
	print("P3 ", p.get_file(), " skels=", sks.size(), " rig_skel=", skp, " ap=", app, " root_node=", rn)
	if ap == null:
		return
	if not ap.has_animation("Idle"):
		print("   no Idle clip; clips=", ap.get_animation_list())
		return
	var a: Animation = ap.get_animation("Idle")
	var tpath := String(a.track_get_path(0))
	var nodep := tpath.substr(0, tpath.find(":"))
	var bone := tpath.substr(tpath.find(":") + 1)
	var base: Node = ap.get_node_or_null(NodePath(rn))
	var sk: Skeleton3D = null
	if base != null:
		sk = base.get_node_or_null(NodePath(nodep)) as Skeleton3D
	if sk == null:
		sk = ap.get_node_or_null(NodePath(nodep)) as Skeleton3D
	print("   track0 node=", nodep, " bone=", bone, " resolved=", (sk != null), " same_as_rig=", (sk == rig.skel))
	if sk == null:
		return
	var bi: int = sk.find_bone(bone)
	var q0: Quaternion = sk.get_bone_pose_rotation(bi)
	ap.stop()
	ap.play("Idle")
	ap.seek(0.0, true)
	var qa: Quaternion = sk.get_bone_pose_rotation(bi)
	ap.advance(0.96)
	var qb: Quaternion = sk.get_bone_pose_rotation(bi)
	print("   bone=", bone, " idx=", bi, " q_rest=", q0, " q_seek0=", qa, " q_after=", qb, " changed=", (qa != qb))
	print("   type0=", a.track_get_type(0), " keys0=", a.track_get_key_count(0), " len=", a.length)
