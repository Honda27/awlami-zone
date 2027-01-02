extends Node
var rig = null
var player = null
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
	for i in 22:
		await get_tree().process_frame
	main = get_tree().current_scene
	player = main.get("player")
	rig = player.get("rig")
	player.set("first_person", false)
	player.set("cam_len_override", 4.2)
	if "weapon" in player:
		player.set("weapon", "pistol")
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
		if "air" in player:
			player.set("air", "ground")
		await get_tree().process_frame
	(player as Node3D).global_position = Vector3(midp.x, gy + 1.2, midp.y)
	player.set("yaw", atan2(-dir.x, -dir.y))
	player.set("pitch", -0.02)
	player.set("velocity", Vector3.ZERO)
	var mm = main.find_child("ZoneMinimap", true, false)
	if mm != null:
		mm.visible = false
	for i in 8:
		await get_tree().process_frame
	var g = rig.get("gun")
	var meshes: Array = g.find_children("*", "MeshInstance3D", true, false) if g != null else []
	var wb := AABB()
	var first := true
	for m in meshes:
		if (m as MeshInstance3D).mesh == null:
			continue
		var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		wb = b if first else wb.merge(b)
		first = false
	var glen: float = maxf(wb.size.x, maxf(wb.size.y, wb.size.z)) if not first else 0.0
	var _sk: Skeleton3D = rig.get("skel")
	var _hb: int = _sk.find_bone("Bip01 R Hand")
	var _palm: Vector3 = _sk.global_transform * _sk.get_bone_global_pose(_hb).origin
	print("GUNDIST palm_idx=", _hb, " palm_to_gun_center_m=", snappedf(wb.get_center().distance_to(_palm), 0.001), " palm_to_gun_min_m=", snappedf(_palm.distance_to(wb.get_center() - wb.size * 0.5), 0.001))
	print("GUNCHK weapon=", player.get("weapon") if "weapon" in player else "?", " gun=", g != null, " meshes=", meshes.size(), " world_len_m=", snappedf(glen, 0.001), " player_h=1.85 ratio=", snappedf(glen / 1.85, 0.01))
	# ماشي: سرعة لقدام
	if "velocity" in player:
		player.set("velocity", Vector3(-dir.x, 0.0, -dir.y) * 4.8)
	for i in 12:
		await get_tree().process_frame
	await _shot("/workspace/shots/h_walk.png")
	print("GUNCHK walk shot ok")
	# هل الجسم الأبيض هو السلاح؟ نخفيه ونصوّر نفس الفريم
	var gpos: Vector3 = (g as Node3D).global_position
	var m0 = meshes[0] if meshes.size() > 0 else null
	var head_i: int = (rig.get("skel") as Skeleton3D).find_bone("Bip01 Head")
	var head_p: Vector3 = (rig.get("skel") as Skeleton3D).global_transform * (rig.get("skel") as Skeleton3D).get_bone_global_pose(head_i).origin
	print("GUNPOS gun=", gpos, " player=", (player as Node3D).global_position, " head=", head_p, " d_chest=", snappedf(gpos.distance_to((player as Node3D).global_position + Vector3(0, 1.3, 0)), 0.01), " mesh_gpos=", (m0 as Node3D).global_position if m0 else "nil")
	var vg = player.get("view_gun")
	if vg != null:
		(vg as Node3D).visible = false
		print("GUNCHK view_gun hidden")
	(g as Node3D).visible = false
	for i in 4:
		await get_tree().process_frame
	await _shot("/workspace/shots/h_nogun.png")
	(g as Node3D).visible = true
	print("GUNCHK nogun shot ok")
	# تصويب
	if "aiming" in player:
		player.set("aiming", true)
	for i in 10:
		await get_tree().process_frame
	await _shot("/workspace/shots/h_aim.png")
	print("GUNCHK aim shot ok")
	get_tree().quit()
