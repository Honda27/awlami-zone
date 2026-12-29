extends Node
# أداة قياس تراكب مؤقتة — بتشال بعد القياس. بتقيس أزرار بس، وبتتجاهل الأب وابنه.
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--ovl"):
		return
	_run.call_deferred()

func _run() -> void:
	for _i in 25:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var btns: Array = []
	for n in get_tree().root.find_children("*", "Button", true, false):
		var b := n as Button
		if b == null or not b.is_visible_in_tree():
			continue
		var r := b.get_global_rect()
		if r.size.x < 8.0 or r.size.y < 8.0:
			continue
		btns.append([b, r])
	var pairs := 0
	var worst := 0.0
	for i in btns.size():
		for j in range(i + 1, btns.size()):
			var a: Button = btns[i][0]
			var b2: Button = btns[j][0]
			if a.is_ancestor_of(b2) or b2.is_ancestor_of(a):
				continue
			var ra: Rect2 = btns[i][1]
			var rb: Rect2 = btns[j][1]
			if ra.intersects(rb):
				var it := ra.intersection(rb)
				var area: float = it.size.x * it.size.y
				if area > 6.0:
					pairs += 1
					worst = maxf(worst, area)
					print("OVERLAP_PAIR a=", a.name, " b=", b2.name, " px=", snappedf(area, 1.0))
	var win := get_window().size
	print("OVERLAP total=", pairs, " buttons=", btns.size(), " worst_px=", snappedf(worst, 1.0), " win=", win)
	# هل أي زر خارج الكادر؟
	var out := 0
	for e in btns:
		var r2: Rect2 = e[1]
		if r2.position.x < -1.0 or r2.position.y < -1.0 or r2.end.x > float(win.x) + 1.0 or r2.end.y > float(win.y) + 1.0:
			out += 1
			print("OVERLAP_OUT name=", (e[0] as Button).name, " rect=", r2)
	print("OVERLAP outside=", out)
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/lobby_ovl_%dx%d.png" % [win.x, win.y])
	print("OVERLAP saved ", win)
	get_tree().quit()
