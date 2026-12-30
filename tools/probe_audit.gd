extends Node
# ٣٠-١٢ (main): الـawait على إشارة الرندر القديمة كان بيعلّق للأبد لو مفيش رندر فعلي.
# عدّاد فريمات بسقف زمني، وبيرجع false بصوت عالي بدل تعليق صامت.
func _wait_frames(n: int, cap_ms: int = 4000) -> bool:
	var t0 := Time.get_ticks_msec()
	var f0 := Engine.get_frames_drawn()
	while Engine.get_frames_drawn() - f0 < n:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > cap_ms:
			print("FRAME_WAIT_TIMEOUT want=", n, " got=", Engine.get_frames_drawn() - f0, " ms=", Time.get_ticks_msec() - t0)
			return false
	return true


# 26-12: قياس أوامر مهند 219 (فيزياء) · 263 (أول فريم) · 323 (بقع غامقة).
func _shot(p: String) -> void:
	await _wait_frames(1)
	get_viewport().get_texture().get_image().save_png(p)

func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	var t0 := Time.get_ticks_msec()
	Net.start_match()
	# استنى أول فريم مرسوم فعليًا بعد بدء الماتش
	var first_ms := -1
	for i in 90:
		await _wait_frames(1)
		if first_ms < 0 and RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME) > 5:
			first_ms = Time.get_ticks_msec() - t0
			break
	print("BOOT first_frame_ms=", first_ms)
	for i in 10:
		await get_tree().process_frame
	# 219: جرد الفيزياء
	var sb := 0; var cs := 0; var rb := 0; var cb := 0; var areas := 0
	for t in ["StaticBody3D","RigidBody3D","CharacterBody3D","CollisionShape3D","Area3D"]:
		var n2: int = get_tree().root.find_children("*", t, true, false).size()
		if t == "StaticBody3D": sb = n2
		elif t == "RigidBody3D": rb = n2
		elif t == "CharacterBody3D": cb = n2
		elif t == "CollisionShape3D": cs = n2
		else: areas = n2
	print("PHYS static=", sb, " rigid=", rb, " character=", cb, " shapes=", cs, " areas=", areas, " physics_ticks=", Engine.physics_ticks_per_second)
	# 323: كادر من كاميرا اللاعب + قياس البقع الغامقة
	await _shot("/workspace/shots/audit_frame.png")
	print("AUDIT draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " map=", OS.get_cmdline_user_args())
	get_tree().quit()
