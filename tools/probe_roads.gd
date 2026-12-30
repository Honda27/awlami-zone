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


# 24-12 (طلب main): كادر عمودي بمقياس معروف لقياس عرض الشارع بالبكسل.
# الكاميرا متعامدة من فوق، تغطي ROAD_SPAN متر على عرض الشاشة.
const ROAD_SPAN := 120.0

func _shot(p: String) -> void:
	await _wait_frames(1)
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
	var vp := get_viewport()
	var vw: float = float(vp.get_visible_rect().size.x)
	var vh: float = float(vp.get_visible_rect().size.y)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ROAD_SPAN * (vh / vw)
	cam.near = 0.5
	cam.far = 900.0
	# فوق مركز البلدة، وبنلف الكاميرا ٣٥° عشان الشوارع تطلع أفقية/رأسية على الشاشة
	cam.position = Vector3(-47.18, 300.0, 42.28)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	cam.current = true
	var mm = main.find_child("ZoneMinimap", true, false)
	if mm != null:
		mm.visible = false
	var hud = main.get("hud")
	if hud != null and hud.get_parent() != null:
		(hud.get_parent() as CanvasLayer).visible = false
	for i in 6:
		await get_tree().process_frame
	await _shot("/workspace/shots/roads_top.png")
	var _t0 := Time.get_ticks_usec()
	for i in 6:
		await get_tree().process_frame
	var _ms: float = float(Time.get_ticks_usec() - _t0) / 6000.0
	print("ROADTOP_DRAW calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " frame_ms=", snappedf(_ms, 1.0), " args=", OS.get_cmdline_user_args())
	print("ROADTOP span_m=", ROAD_SPAN, " viewport=", vw, "x", vh, " m_per_px=", snappedf(ROAD_SPAN / vw, 0.0001))
	# نفس الكادر بعد لف ٣٥° عشان الشوارع تبقى أفقية
	cam.rotation_degrees = Vector3(-90.0, -35.0, 0.0)
	for i in 4:
		await get_tree().process_frame
	await _shot("/workspace/shots/roads_top35.png")
	# 24-12: البلاطة (StreetBase) بتغطي البلد كلها بنفس الأسفلت ⇒ الطريق مش مميز عن الأرض.
	# نخفيها عشان شرائح الطرق تبان على الحشيش ونقدر نقيس عرضها بالبكسل.
	var w = main.get_node_or_null("World")
	if w != null:
		var sb = w.get_node_or_null("StreetBase")
		if sb != null:
			(sb as Node3D).visible = false
			print("ROADTOP streetbase_hidden=true")
	for i in 4:
		await get_tree().process_frame
	await _shot("/workspace/shots/roads_noslab35.png")
	# نفس الكادر بدون لف كمان
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	for i in 3:
		await get_tree().process_frame
	await _shot("/workspace/shots/roads_noslab.png")
	get_tree().quit()
