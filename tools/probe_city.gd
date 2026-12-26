extends Node
# 24-12: مسبار خفيف لكادر المدينة + draw_calls (بدون باقي أقسام probe.gd البطيئة).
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
	var pl = main.get("player")
	if pl != null:
		(pl as Node3D).global_position = Vector3(0.0, float(main.height_at(0.0, 0.0)) + 1.2, 0.0)
		if "yaw" in pl:
			pl.set("yaw", 0.0)
		if "pitch" in pl:
			pl.set("pitch", -0.10)
		if "air" in pl:
			pl.set("air", "ground")
		pl.set("velocity", Vector3.ZERO)
	for i in 10:
		await get_tree().process_frame
	# كاميرا حرة من فوق البلدة (اللاعب بيطلع جوّه مبنى لأن أقرب ٣٠٠ بقوا حوالين نقطة الصفر)
	var _cam := Camera3D.new()
	get_tree().current_scene.add_child(_cam)
	_cam.position = Vector3(0.0, 55.0, 85.0)
	_cam.look_at(Vector3(0.0, 8.0, 0.0), Vector3.UP)
	_cam.fov = 62.0
	_cam.current = true
	for i in 6:
		await get_tree().process_frame
	await _shot("/workspace/shots/city_air.png")
	print("P_DRAW_AIR calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	_cam.position = Vector3(0.0, 14.0, 40.0)
	_cam.look_at(Vector3(0.0, 6.0, 0.0), Vector3.UP)
	for i in 6:
		await get_tree().process_frame
	await _shot("/workspace/shots/city_street.png")
	if pl != null:
		_cam.current = false
	await _shot("/workspace/shots/city_frame.png")
	print("P_DRAW calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " objs=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	# كادر تاني: نلف اللاعب ١٨٠° نشوف الاتجاه التاني
	if pl != null and "yaw" in pl:
		pl.set("yaw", PI)
		for i in 6:
			await get_tree().process_frame
		await _shot("/workspace/shots/city_frame2.png")
		print("P_DRAW2 calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	# كادر البحيرة (طلب main): كاميرا حرة على الحوض نفسه
	var _w = main.get_node_or_null("World")
	if _w != null and _w.get("LAKE_CENTER") != null:
		var lc: Vector3 = _w.get("LAKE_CENTER")
		var wy: float = float(_w.get("LAKE_WATER_Y"))
		_cam.position = Vector3(lc.x + 14.0, wy + 9.0, lc.z + 34.0)
		_cam.look_at(Vector3(lc.x, wy, lc.z), Vector3.UP)
		_cam.current = true
		for i in 6:
			await get_tree().process_frame
		await _shot("/workspace/shots/lake_frame.png")
		_cam.position = Vector3(lc.x, wy + 55.0, lc.z + 55.0)
		_cam.look_at(Vector3(lc.x, wy, lc.z), Vector3.UP)
		for i in 4:
			await get_tree().process_frame
		await _shot("/workspace/shots/lake_air.png")
		print("LAKE_FRAME water_y=", snappedf(wy, 0.01), " center=", lc)
	var mm = main.find_child("ZoneMinimap", true, false)
	if mm != null:
		mm.set("full", true)
		mm.set("zoom", 1.53)
		mm.call("_layout")
		for i in 6:
			await get_tree().process_frame
		await _shot("/workspace/shots/city_full.png")
	get_tree().quit()
