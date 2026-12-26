extends Node
# 26-12: تكلفة الشخصيات مقاسة — كام draw call وكام مثلث بيدفعهم ٣٣ CharacterBody3D.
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
	var dc0 := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var pr0 := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	# جرد: كل Skeleton3D = شخصية مركّبة
	var skels = get_tree().root.find_children("*", "Skeleton3D", true, false)
	var bodies = get_tree().root.find_children("*", "CharacterBody3D", true, false)
	print("CHAR skels=", skels.size(), " bodies=", bodies.size())
	# نخفي ميشات الشخصيات كلها
	var hidden := 0
	for sk in skels:
		var p = (sk as Node).get_parent()
		while p != null and not (p is MeshInstance3D or (p is Node3D and p.name.to_lower().contains("rig"))):
			p = p.get_parent()
		for mi in (sk as Node).find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).visible:
				(mi as MeshInstance3D).visible = false
				hidden += 1
	for b in bodies:
		for mi in (b as Node).find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).visible:
				(mi as MeshInstance3D).visible = false
				hidden += 1
	for i in 6:
		await get_tree().process_frame
	var dc1 := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var pr1 := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("CHARC0ST meshes_hidden=", hidden, " draw_calls_with=", dc0, " without=", dc1, " delta=", dc0 - dc1,
		" prims_with=", pr0, " without=", pr1, " delta=", pr0 - pr1)
	await _shot("/workspace/shots/char_none.png")
	get_tree().quit()
