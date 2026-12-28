extends SceneTree

func _init() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 0)
	root.add_child(cam)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 3, 0.4)
	col.shape = box
	body.add_child(col)
	body.position = Vector3(0, 1.5, -5)
	root.add_child(body)
	var srcs: Array = []
	for i in 20:
		var s = load("res://scripts/spatial_audio.gd").new()
		s.position = Vector3(randf_range(-4, 4), 1.2, randf_range(-14, -6))
		root.add_child(s)
		srcs.append(s)
	await process_frame
	await physics_frame
	var t0 := Time.get_ticks_usec()
	var calls := 0
	for k in 60:
		for s in srcs:
			s._physics_process(1.0 / 60.0)
			calls += 1
	var us := float(Time.get_ticks_usec() - t0)
	print("RAY_COST sources=20 calls=%d total_us=%.0f per_call_us=%.2f per_frame_us=%.0f buses=%d" % [calls, us, us / float(calls), us / 60.0, AudioServer.bus_count])
	print("RAY_SAMPLE occ=%d cutoff=%.0f db=%.1f" % [int(srcs[0].occluded), float(srcs[0].cutoff_hz), float(srcs[0].volume_db)])
	quit(0)
