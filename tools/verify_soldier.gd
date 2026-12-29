extends SceneTree
func _init():
	var ps: PackedScene = load(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "res://assets/library/quaternius-characters/models__char__quaternius__Worker.glb")
	if ps == null:
		print("VERIFY load_fail"); quit(); return
	var n: Node = ps.instantiate()
	var sk: Skeleton3D = null
	for c in n.find_children("*", "Skeleton3D", true, false):
		sk = c; break
	var ap: AnimationPlayer = null
	for c in n.find_children("*", "AnimationPlayer", true, false):
		ap = c; break
	print("VERIFY bones=", (sk.get_bone_count() if sk else -1))
	if ap == null:
		print("VERIFY no_animation_player"); quit(); return
	var names := ap.get_animation_list()
	print("VERIFY clips=", names.size(), " ", names)
	var bad := 0
	for nm in names:
		var a := ap.get_animation(nm)
		var tracks := a.get_track_count()
		var unres := 0
		for i in tracks:
			if a.track_get_path(i).get_subname_count() == 0: unres += 1
		if nm == names[0]:
			print("VERIFY first_clip=", nm, " tracks=", tracks, " len=", snappedf(a.length,0.001))
		if tracks == 0: bad += 1
	print("VERIFY clips_with_zero_tracks=", bad)
	quit()
