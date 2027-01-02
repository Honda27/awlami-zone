extends SceneTree
# ٢٨-١٢: كادر اللوبي لوحده — من غير تحميل العالم (العالم بيقتل الرام على ٩٦٠×٥٤٠).
var vp: SubViewport
var lobby: Control
var frames := 0
var size_arg := Vector2i(960, 540)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--shotsize="):
			var q: PackedStringArray = String(a).substr(11).split("x")
			if q.size() == 2:
				size_arg = Vector2i(int(q[0]), int(q[1]))
	vp = SubViewport.new()
	vp.size = size_arg
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)
	lobby = (load("res://scripts/lobby_flat.gd") as GDScript).new()
	vp.add_child(lobby)
	lobby.size = Vector2(size_arg)
	print("LOBBYSHOT size=", size_arg)


func _process(_d: float) -> bool:
	frames += 1
	if frames == 40:
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		if img != null:
			img.save_png("/workspace/shots/lobby.png")
			print("LOBBYSHOT path=/workspace/shots/lobby.png size=", img.get_size())
		return true
	return false
