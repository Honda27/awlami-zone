extends SceneTree
# مشهد اختبار: لوحة الإعدادات متجاوبة — نافذة حقيقية + فيوبورتات بعرض تليفون

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var win: Vector2i = DisplayServer.window_get_size()
	var sp = load("res://scripts/settings_panel.gd").new()
	root.add_child(sp)
	await process_frame
	await process_frame
	await process_frame
	var vp: Vector2 = root.get_visible_rect().size
	var r: Rect2 = sp.panel.get_global_rect()
	print("PANEL_WINDOW win=", win, " viewport=", vp, " panel=", r, " fits=", (r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= vp.x and r.end.y <= vp.y))
	var img: Image = root.get_texture().get_image()
	img.save_png("/workspace/shots/panel_win_%dx%d.png" % [win.x, win.y])
	sp.queue_free()
	await process_frame
	for sz in [Vector2i(390, 844), Vector2i(412, 915)]:
		var sv := SubViewport.new()
		sv.size = sz
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(sv)
		var p2 = load("res://scripts/settings_panel.gd").new()
		sv.add_child(p2)
		await process_frame
		await process_frame
		await process_frame
		var rr: Rect2 = p2.panel.get_global_rect()
		print("PANEL_SUBVP size=", sz, " panel=", rr, " fits=", (rr.position.x >= 0.0 and rr.position.y >= 0.0 and rr.end.x <= float(sz.x) and rr.end.y <= float(sz.y)))
		var im2: Image = sv.get_texture().get_image()
		im2.save_png("/workspace/shots/panel_sub_%dx%d.png" % [sz.x, sz.y])
		p2.queue_free()
		sv.queue_free()
		await process_frame
	quit(0)
