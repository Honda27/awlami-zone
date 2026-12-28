extends SceneTree

func _init() -> void:
	var models: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--m="):
			models.append(a.substr(4))
	for m in models:
		_test(String(m))
	quit(0)

func _names(sk: Skeleton3D, n: int) -> Array:
	var o: Array = []
	for i in min(n, sk.get_bone_count()):
		o.append(sk.get_bone_name(i))
	return o

func _test(p: String) -> void:
	var rig = load("res://scripts/rig.gd").new()
	rig.model_path_override = p
	var own := Node3D.new()
	get_root().add_child(own)
	own.add_child(rig)
	rig.build(Color(1,1,1))
	var ap: AnimationPlayer = rig.anim
	var sk: Skeleton3D = rig.skel
	if ap == null or sk == null:
		print("P2 model=", p, " anim_null=", ap == null, " skel_null=", sk == null)
		return
	var lh: int = sk.find_bone("mixamorig_LeftHand")
	var rh: int = sk.find_bone("mixamorig_RightHand")
	if lh < 0: lh = sk.find_bone("Bip01 L Hand")
	if rh < 0: rh = sk.find_bone("Bip01 R Hand")
	var hd := 0.0
	if lh >= 0 and rh >= 0:
		hd = sk.get_bone_global_pose(lh).origin.distance_to(sk.get_bone_global_pose(rh).origin)
	var lo := 1e9
	var hi := -1e9
	for b in sk.get_bone_count():
		var y: float = sk.get_bone_global_pose(b).origin.y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	var hgt: float = hi - lo
	print("P2 model=", p.get_file(), " bones=", sk.get_bone_count(), " height=%.3f hands=%.3f ratio=%.2f" % [hgt, hd, (hd / hgt if hgt > 0.01 else -1.0)])
	print("   bones0_10=", _names(sk, 10))
	for clip in ["Idle"]:
		if not ap.has_animation(clip):
			print("   NO_CLIP ", clip)
			continue
		var a: Animation = ap.get_animation(clip)
		var nres := 0
		var nbone := 0
		var nbad := 0
		for i in a.get_track_count():
			var s := String(a.track_get_path(i))
			var ci := s.find(":")
			var nodep := s.substr(0, ci)
			var prop := s.substr(ci + 1)
			var nd: Node = ap.get_node_or_null(NodePath(nodep))
			if nd == null and ap.get_parent() != null:
				nd = ap.get_parent().get_node_or_null(NodePath(nodep))
			if nd == null:
				nbad += 1
				continue
			nres += 1
			if nd is Skeleton3D and (nd as Skeleton3D).find_bone(prop) >= 0:
				nbone += 1
		print("   clip=", clip, " len=%.2f" % a.length, " tracks=", a.get_track_count(), " node_resolved=", nres, " node_missing=", nbad, " bone_ok=", nbone)
		for i in min(4, a.get_track_count()):
			print("     t", i, " ", a.track_get_path(i))
	ap.stop()
	ap.play("Idle")
	ap.advance(1.0)
	if sk.has_method("force_update_all_bone_transforms"):
		sk.force_update_all_bone_transforms()
	var hd1 := 0.0
	if lh >= 0 and rh >= 0:
		hd1 = sk.get_bone_global_pose(lh).origin.distance_to(sk.get_bone_global_pose(rh).origin)
	print("   after_advance_1s hands=%.3f ratio=%.2f" % [hd1, (hd1 / hgt if hgt > 0.01 else -1.0)])
