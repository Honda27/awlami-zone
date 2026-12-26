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
	Net.start_match()
	for i in 20:
		await get_tree().process_frame
	main = get_tree().current_scene
	var player = main.get("player")
	var rig = player.get("rig")
	player.set("first_person", false)
	player.set("cam_len_override", 4.2)
	if "weapon" in player:
		player.set("weapon", "pistol")
	var w = main.get_node_or_null("World")
	var seg_a := Vector2.ZERO; var seg_b := Vector2.ZERO; var best := 0.0
	if w != null and w.get("street_roads") != null:
		for e in (w.get("street_roads") as Array):
			var pts: Array = e[0]; var L := 0.0
			for i in range(pts.size() - 1):
				L += (pts[i + 1] as Vector2).distance_to(pts[i] as Vector2)
			if L > best:
				best = L; var mid: int = maxi(1, pts.size() / 2); seg_a = pts[mid - 1]; seg_b = pts[mid]
	var dir: Vector2 = (seg_b - seg_a).normalized()
	var midp: Vector2 = (seg_a + seg_b) * 0.5
	var gy: float = float(main.height_at(midp.x, midp.y))
	for i in 10:
		if "air" in player:
			player.set("air", "ground")
		await get_tree().process_frame
	(player as Node3D).global_position = Vector3(midp.x, gy + 1.2, midp.y)
	player.set("yaw", atan2(-dir.x, -dir.y))
	player.set("velocity", Vector3.ZERO)
	var mm = main.find_child("ZoneMinimap", true, false)
	if mm != null:
		mm.visible = false
	for i in 8:
		await get_tree().process_frame
	var cam := Camera3D.new()
	main.add_child(cam)
	var right := Vector3(dir.y, 0, -dir.x).normalized()
	var chest: Vector3 = (player as Node3D).global_position + Vector3(0, 1.25, 0)
	cam.global_position = chest - right * 1.35 + Vector3(0, 0.25, 0) - Vector3(dir.x, 0, dir.y) * 0.35
	cam.look_at(chest + Vector3(0, 0.05, 0), Vector3.UP)
	cam.fov = 55.0
	cam.current = true
	for i in 6:
		await get_tree().process_frame
	print("GUNDBG gun_bone=", rig.get("gun_bone"), " ik_ov=", rig.get("_ik_ov"), " ik_active=", rig.get("_ik_active"), " baked=", rig.get("_gun_baked"), " gunpos=", (rig.get("gun") as Node3D).global_position, " hand=", (rig.get("skel") as Skeleton3D).global_transform * (rig.get("skel") as Skeleton3D).get_bone_global_pose(int(rig.get("gun_bone"))).origin if int(rig.get("gun_bone")) >= 0 else Vector3.ZERO)
	await _shot("/workspace/shots/k_gun.png")
	var g = rig.get("gun")
	if g != null:
		(g as Node3D).visible = false
	for i in 3:
		await get_tree().process_frame
	await _shot("/workspace/shots/k_nogun.png")
	print("GUN2 done")
	get_tree().quit()
