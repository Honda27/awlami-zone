extends Node
# 25-12 (طلب main): كادر من كاميرا اللاعب نفسها — الطريق من على الأرض.
func _shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)


func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 8:
		await get_tree().process_frame
	main = get_tree().current_scene
	var w = main.get_node_or_null("World")
	var pl = main.get("player")
	# نختار أطول طريق ونقف في نصه
	var best_len := 0.0
	var seg_a := Vector2.ZERO
	var seg_b := Vector2.ZERO
	if w != null and w.get("street_roads") != null:
		for e in (w.get("street_roads") as Array):
			var pts: Array = e[0]
			var L: float = 0.0
			for i in range(pts.size() - 1):
				L += (pts[i + 1] as Vector2).distance_to(pts[i] as Vector2)
			if L > best_len:
				best_len = L
				var mid: int = maxi(1, pts.size() / 2)
				seg_a = pts[mid - 1]
				seg_b = pts[mid]
	print("GROUND road_len_m=", snappedf(best_len, 1.0), " a=", seg_a, " b=", seg_b)
	if pl != null:
		var d: Vector2 = (seg_b - seg_a).normalized()
		var yaw: float = atan2(-d.x, -d.y)
		(pl as Node3D).global_position = Vector3(seg_a.x, float(main.height_at(seg_a.x, seg_a.y)) + 1.2, seg_a.y)
		if "yaw" in pl:
			pl.set("yaw", yaw)
		if "pitch" in pl:
			pl.set("pitch", -0.06)
		if "air" in pl:
			pl.set("air", "ground")
		pl.set("velocity", Vector3.ZERO)
		for i in 10:
			await get_tree().process_frame
		await _shot("/workspace/shots/ground_a.png")
		# نفس المكان ببصّ لتحت شوية — الحرف يبان
		if "pitch" in pl:
			pl.set("pitch", -0.30)
		for i in 6:
			await get_tree().process_frame
		await _shot("/workspace/shots/ground_b.png")
	# كاميرا حرة بارتفاع عين اللاعب فوق نص الطريق — ده اللي اللاعب هيشوفه بالظبط
	var cam := Camera3D.new()
	main.add_child(cam)
	var _mid: Vector2 = (seg_a + seg_b) * 0.5
	var _dir: Vector2 = (seg_b - seg_a).normalized()
	cam.position = Vector3(_mid.x, float(main.height_at(_mid.x, _mid.y)) + 1.65, _mid.y)
	cam.look_at(Vector3(_mid.x + _dir.x * 12.0, float(main.height_at(_mid.x + _dir.x * 12.0, _mid.y + _dir.y * 12.0)) + 0.9, _mid.y + _dir.y * 12.0), Vector3.UP)
	cam.fov = 72.0
	cam.current = true
	var mm2 = main.find_child("ZoneMinimap", true, false)
	if mm2 != null:
		mm2.visible = false
	for i in 8:
		await get_tree().process_frame
	await _shot("/workspace/shots/eye_road.png")
	print("EYE_ROAD mid=", _mid, " y=", snappedf(cam.position.y, 0.01))
	# نرجّع كاميرا اللاعب قبل قياس الأداء — الرقم المطلوب من كاميرا اللاعب
	var _pc = main.get("cam")
	if _pc == null:
		for c in main.get_children():
			if c is Camera3D and c != cam:
				_pc = c
				break
	if _pc != null:
		(_pc as Camera3D).current = true
	for i in 6:
		await get_tree().process_frame
	# أرقام الأداء من جوه اللعبة
	var t0 := Time.get_ticks_usec()
	for i in 10:
		await get_tree().process_frame
	var ms: float = float(Time.get_ticks_usec() - t0) / 10000.0
	var dc := []
	for i in 3:
		await get_tree().process_frame
		dc.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	print("PERF engine_fps=", Engine.get_frames_per_second(), " frame_ms_avg=", snappedf(ms, 1.0), " draw_calls_samples=", dc, " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " objs=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), " adapter=", RenderingServer.get_video_adapter_name())
	get_tree().quit()
