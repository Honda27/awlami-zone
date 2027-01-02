extends Node
# 26-12 (طلب main): كوادر إثبات بالعين — hit · crouch · الشارع. بكاميرا اللاعب نفسها.
const SPAN := 120.0
var rig = null
var player = null

func _shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)

func _freeze() -> void:
	Engine.time_scale = 0.0
	for i in 3:
		await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 24:
		await get_tree().process_frame
	main = get_tree().current_scene
	player = main.get("player")
	rig = player.get("rig") if player != null else null
	print("FRAMES player=", player != null, " rig=", rig != null)
	if player == null or rig == null:
		get_tree().quit(); return
	player.set("first_person", false)
	player.set("cam_len_override", 4.2)
	# نقف في نص أطول طريق بمواجهة الطريق
	var w = main.get_node_or_null("World")
	var seg_a := Vector2.ZERO
	var seg_b := Vector2.ZERO
	var best := 0.0
	var best_w := 0.0
	if w != null and w.get("street_roads") != null:
		for e in (w.get("street_roads") as Array):
			var pts: Array = e[0]
			var L := 0.0
			for i in range(pts.size() - 1):
				L += (pts[i + 1] as Vector2).distance_to(pts[i] as Vector2)
			if L > best:
				best = L
				best_w = float(e[1]) if (e as Array).size() > 1 else -1.0
				var mid: int = maxi(1, pts.size() / 2)
				seg_a = pts[mid - 1]
				seg_b = pts[mid]
	var dir: Vector2 = (seg_b - seg_a).normalized()
	var midp: Vector2 = (seg_a + seg_b) * 0.5
	print("FRAMES road_len=", snappedf(best, 0.1), " road_w_m=", best_w, " mid=", midp)
	var gy: float = float(main.height_at(midp.x, midp.y))
	if "air" in player:
		player.set("air", "ground")
	if "dead" in player:
		player.set("dead", false)
	(player as Node3D).global_position = Vector3(midp.x, gy + 1.2, midp.y)
	if "yaw" in player:
		player.set("yaw", atan2(-dir.x, -dir.y))
	if "pitch" in player:
		player.set("pitch", -0.02)
	if "velocity" in player:
		player.set("velocity", Vector3.ZERO)
	var mm = main.find_child("ZoneMinimap", true, false)
	if mm != null:
		mm.visible = false
	for i in 14:
		if "air" in player:
			player.set("air", "ground")
		await get_tree().process_frame
	(player as Node3D).global_position = Vector3(midp.x, gy + 1.2, midp.y)
	if "velocity" in player:
		player.set("velocity", Vector3.ZERO)
	for i in 6:
		await get_tree().process_frame
	print("FRAMES player_pos=", (player as Node3D).global_position, " cam_pos=", (player.get("cam") as Camera3D).global_position if player.get("cam") != null else "nil")
	# (٠) واقف
	await _shot("/workspace/shots/g_stand.png")
	print("FRAMES stand ok")
	# (١) hit في نص الإصابة (وزن ١٫٠)
	rig.call("hit", 1.0)
	await _freeze()
	print("FRAMES hit_t=", snappedf(float(rig.get("_hit_t")), 0.01), " active=", rig.call("hit_active"))
	await _shot("/workspace/shots/g_hit.png")
	Engine.time_scale = 1.0
	for i in 6:
		await get_tree().process_frame
	print("FRAMES hit ok")
	# (٢) crouch
	rig.set("stance_now", 1)
	if "stance" in player:
		player.set("stance", 1)
	for i in 16:
		await get_tree().process_frame
	await _freeze()
	print("FRAMES crouch_w=", snappedf(float(rig.get("crouch_w")), 0.01), " stance=", rig.get("stance_now"), " cam_h=", snappedf((player.get("cam") as Camera3D).global_position.y, 0.01))
	await _shot("/workspace/shots/g_crouch.png")
	Engine.time_scale = 1.0
	for i in 4:
		await get_tree().process_frame
	print("FRAMES crouch ok")
	rig.set("stance_now", 0)
	if "stance" in player:
		player.set("stance", 0)
	for i in 12:
		await get_tree().process_frame
	print("FRAMES cam_h_stand=", snappedf((player.get("cam") as Camera3D).global_position.y, 0.01))
	# (٣) كادر الشارع = كاميرا اللاعب نفسها (نفس اللي اللاعب شايفه)
	await _shot("/workspace/shots/g_street.png")
	print("FRAMES street ok")
	# (٤) كادر عمودي بمقياس معروف + إحداثيات بكسلات الطريق
	var ocam := Camera3D.new()
	main.add_child(ocam)
	ocam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var vp: Vector2 = get_viewport().get_visible_rect().size
	ocam.size = SPAN * (vp.y / vp.x)
	ocam.global_position = Vector3(midp.x, 300.0, midp.y)
	ocam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	ocam.current = true
	for i in 6:
		await get_tree().process_frame
	await _shot("/workspace/shots/g_roadtop.png")
	var pa: Vector2 = ocam.unproject_position(Vector3(seg_a.x, gy, seg_a.y))
	var pb: Vector2 = ocam.unproject_position(Vector3(seg_b.x, gy, seg_b.y))
	print("FRAMES roadtop span_m=", SPAN, " vp=", vp, " a_px=", pa, " b_px=", pb)
	get_tree().quit()
