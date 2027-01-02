extends Node
# 26-12: كام نداء من الـ٢٤٦ بتاع الشخصيات بيروح للظل؟
func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 20:
		await get_tree().process_frame
	var dc0 := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var bodies = get_tree().root.find_children("*", "CharacterBody3D", true, false)
	var n := 0
	for b in bodies:
		for mi in (b as Node).find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n += 1
	for i in 6:
		await get_tree().process_frame
	var dc1 := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("CHSHADOW meshes=", n, " before=", dc0, " after=", dc1, " saved=", dc0 - dc1)
	# نخفي البعيد: كل جسم أبعد من ٦٠ م عن الكاميرا
	var cam: Camera3D = get_viewport().get_camera_3d()
	var hidden := 0
	if cam != null:
		for b in bodies:
			var d: float = (b as Node3D).global_position.distance_to(cam.global_position)
			if d > 60.0:
				(b as Node3D).visible = false
				hidden += 1
	for i in 6:
		await get_tree().process_frame
	var dc2 := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("CHFAR hidden=", hidden, " of=", bodies.size(), " after_hide=", dc2, " saved_vs_base=", dc0 - dc2)
	get_tree().quit()
