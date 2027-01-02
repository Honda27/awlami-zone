extends Node
func _shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)
func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	load("res://scripts/zone_pick.gd").map_key = "forest"
	Net.start_match()
	for i in 24:
		await get_tree().process_frame
	main = get_tree().current_scene
	var p = main.get("player")
	var w = main.get_node_or_null("World")
	var seg_a := Vector2.ZERO
	var seg_b := Vector2.ZERO
	var best := 0.0
	if w != null and w.get("street_roads") != null:
		for e in (w.get("street_roads") as Array):
			var pts: Array = e[0]
			var L := 0.0
			for i in range(pts.size() - 1):
				L += (pts[i + 1] as Vector2).distance_to(pts[i] as Vector2)
			if L > best:
				best = L
				var mid: int = maxi(1, pts.size() / 2)
				seg_a = pts[mid - 1]
				seg_b = pts[mid]
	var dir: Vector2 = (seg_b - seg_a).normalized()
	var midp: Vector2 = (seg_a + seg_b) * 0.5
	var gy: float = float(main.height_at(midp.x, midp.y))
	for i in 10:
		if "air" in p:
			p.set("air", "ground")
		await get_tree().process_frame
	(p as Node3D).global_position = Vector3(midp.x, gy + 1.2, midp.y)
	p.set("yaw", atan2(-dir.x, -dir.y))
	p.set("pitch", -0.02)
	p.set("velocity", Vector3.ZERO)
	p.set("first_person", false)
	p.set("cam_len_override", 6.0)
	var mm = main.find_child("ZoneMinimap", true, false)
	if mm != null:
		mm.visible = false
	for i in 12:
		await get_tree().process_frame
	print("CITY3 pos=", (p as Node3D).global_position, " draw=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	await _shot("/workspace/shots/c_street.png")
	# كادر عالي مائل فوق نفس النقطة
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.global_position = Vector3(midp.x, gy + 90.0, midp.y + 70.0)
	cam.look_at(Vector3(midp.x, gy, midp.y), Vector3.UP)
	cam.fov = 62.0
	cam.current = true
	for i in 6:
		await get_tree().process_frame
	print("CITY3 air draw=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	await _shot("/workspace/shots/c_air.png")
	get_tree().quit()
