extends SceneTree
# مشهد اختبار: زرار حذف الحساب في لوحة الإعدادات الحقيقية

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	# حساب موجود قبل الحذف
	var f := FileAccess.open("user://nakama.json", FileAccess.WRITE)
	f.store_string('{"user_id":"probe"}')
	f.close()
	f = FileAccess.open("user://settings.cfg", FileAccess.WRITE)
	f.store_string("[settings]\nvolume=70\n")
	f.close()
	var sp = load("res://scripts/settings_panel.gd").new()
	root.add_child(sp)
	await process_frame
	await process_frame
	await process_frame
	var vp: Vector2 = root.get_visible_rect().size
	var b: Button = sp.panel.get_node_or_null("del_btn")
	print("DELETE_BTN found=", b != null, " viewport=", vp)
	if b != null:
		var r: Rect2 = b.get_global_rect()
		var on := r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= vp.x and r.end.y <= vp.y
		print("DELETE_BTN rect=", r, " fully_on_screen=", on, " visible_in_tree=", b.is_visible_in_tree(), " text=", b.text)
		print("DELETE_PANEL rect=", sp.panel.get_global_rect(), " panel_size=", sp.panel.size)
	var img: Image = root.get_texture().get_image()
	img.save_png("/workspace/shots/settings_delete_%dx%d.png" % [int(vp.x), int(vp.y)])
	print("SHOT settings_delete size=", img.get_size())
	await process_frame
	sp._ask_delete()
	await process_frame
	sp._ask_delete()
	await process_frame
	await process_frame
	print("DELETE_AFTER nakama_exists=", FileAccess.file_exists("user://nakama.json"), " settings_exists=", FileAccess.file_exists("user://settings.cfg"))
	quit(0)
