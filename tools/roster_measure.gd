extends Node3D
# ٢٩-١٢: قياس موديلات الروستر من العُقدة بعد التحميل — ارتفاع العظام + عدد الكليبات.

func _ready() -> void:
	var d := DirAccess.open("res://models/char/roster")
	if d == null:
		print("ROSTER_MEAS no_dir")
		get_tree().quit()
		return
	for f in d.get_files():
		if not f.ends_with(".glb"):
			continue
		var ps := "res://models/char/roster/" + f
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var err := doc.append_from_file(ProjectSettings.globalize_path(ps), st)
		if err != OK:
			print("ROSTER_MEAS ", f, " load_fail=", err)
			continue
		var n: Node = doc.generate_scene(st)
		if n == null:
			print("ROSTER_MEAS ", f, " scene_null")
			continue
		add_child(n)
		await get_tree().process_frame
		var h := 0.0
		for x in n.find_children("*", "Skeleton3D", true, false):
			var s3 := x as Skeleton3D
			var lo := 1.0e9
			var hi := -1.0e9
			for b in s3.get_bone_count():
				var py: float = (s3.global_transform * s3.get_bone_global_pose(b).origin).y
				lo = minf(lo, py)
				hi = maxf(hi, py)
			h = hi - lo
			break
		var clips := 0
		for a in n.find_children("*", "AnimationPlayer", true, false):
			clips = (a as AnimationPlayer).get_animation_list().size()
			break
		var mn := 1.0e9
		var mx := -1e9
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m == null or m.mesh == null:
				continue
			var ab: AABB = m.get_aabb()
			for k in 8:
				var c := ab.position + Vector3(ab.size.x * float(k & 1), ab.size.y * float((k >> 1) & 1), ab.size.z * float((k >> 2) & 1))
				var wy: float = (m.global_transform * c).y
				mn = minf(mn, wy)
				mx = maxf(mx, wy)
		print("ROSTER_MEAS ", f, " bone_h_m=", snappedf(h, 0.001), " mesh_aabb_h_m=", snappedf(mx - mn, 0.001),
			" min_y=", snappedf(mn, 0.001), " clips=", clips)
		n.queue_free()
		await get_tree().process_frame
	print("ROSTER_MEAS done")
	get_tree().quit()
