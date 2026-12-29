extends SceneTree
# مشهد اختبار: زرار HUD فوق خلفية غامقة وفاتحة — قياس الفرق في الإضاءة

class P:
	extends Control
	var mode := "after"
	func _draw() -> void:
		var dark := Rect2(0, 0, 420, 300)
		var light := Rect2(420, 0, 420, 300)
		draw_rect(dark, Color(0.06, 0.07, 0.08))
		draw_rect(light, Color(0.53, 0.71, 0.91))  # سما
		for pair in [[Vector2(210, 150), dark], [Vector2(630, 150), light]]:
			var c: Vector2 = pair[0]
			var r := 90.0
			if mode == "after":
				var fc := Color(0.46, 0.50, 0.56, 0.90)
				for a in OS.get_cmdline_user_args():
					if String(a).begins_with("--fill="):
						var parts := String(a).substr(7).split(",")
						fc = Color(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]))
				draw_circle(c, r, fc)
			else:
				draw_circle(c, r, Color(0, 0, 0, 0.46))
			draw_arc(c, r, 0, TAU, 64, Color(1, 1, 1, 0.40), 4.0)
			var f := ThemeDB.fallback_font
			draw_string(f, c - Vector2(22, -14), "نار", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1))

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	for m in ["before", "after"]:
		var pv = P.new()
		pv.mode = m
		pv.size = Vector2(840, 300)
		root.add_child(pv)
		await process_frame
		await process_frame
		var img: Image = root.get_texture().get_image()
		img.save_png("/workspace/shots/btnbg_%s.png" % m)
		print("BTNBG saved=", m)
		pv.queue_free()
		await process_frame
	quit(0)
