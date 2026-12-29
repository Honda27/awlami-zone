extends Node
# قياس التراكب الواسع: كل Control، وتصنيف: متداخل (أب/ابن) ولا متقاطع حقيقي — أداة مؤقتة.
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--ovl2"):
		return
	_run.call_deferred()

func _run() -> void:
	# headless بيدي ٦٤×٦٤ — بنفرض مقاس الشاشة الحقيقي قبل القياس
	get_window().size = Vector2i(960, 540)
	for _i in 40:
		await get_tree().process_frame
	# headless: مفيش frame_post_draw
	var win := get_viewport().get_visible_rect().size
	var items: Array = []
	for n in get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		if r.size.x < 8.0 or r.size.y < 8.0:
			continue
		items.append([c, r])
	var nested := 0
	var layer := 0
	var same_parent := 0
	var real := 0
	var worst := 0.0
	var worst_a := ""
	var worst_b := ""
	var rows: Array = []
	for i in items.size():
		for j in range(i + 1, items.size()):
			var a: Control = items[i][0]
			var b: Control = items[j][0]
			var ra: Rect2 = items[i][1]
			var rb: Rect2 = items[j][1]
			if not ra.intersects(rb):
				continue
			var it := ra.intersection(rb)
			var area: float = it.size.x * it.size.y
			if area <= 6.0:
				continue
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				nested += 1
				continue
			# طبقة خلفية/تغطية بتاخد الشاشة كلها — مش تراكب عيب
			var scr: float = win.x * win.y
			if ra.get_area() >= scr * 0.8 or rb.get_area() >= scr * 0.8:
				layer += 1
				continue
			if a.get_parent() == b.get_parent():
				same_parent += 1
				print("OVL2 SP px=", snappedf(area,1.0), " parent=", String(a.get_parent().name), " a=", String(a.name), "(", a.get_class(), ") b=", String(b.name), "(", b.get_class(), ")")
			real += 1
			rows.append([area, String(a.name), a.get_class(), String(b.name), b.get_class()])
			if area > worst:
				worst = area
				worst_a = String(a.name) + "(" + a.get_class() + ")"
				worst_b = String(b.name) + "(" + b.get_class() + ")"
	rows.sort_custom(func(x, y): return x[0] > y[0])
	print("OVL2 controls=", items.size(), " nested=", nested, " layer=", layer, " same_parent=", same_parent, " real=", real, " win=", win)
	print("OVL2 worst_px=", snappedf(worst, 1.0), " pct_of_screen=", snappedf(worst / maxf(1.0, win.x * win.y) * 100.0, 1.0), " a=", worst_a, " b=", worst_b)
	var k := 0
	for row in rows:
		k += 1
		if k > 12:
			break
		print("OVL2 row n=", k, " px=", snappedf(row[0], 1.0), " a=", row[1], "(", row[2], ") b=", row[3], "(", row[4], ")")
	get_tree().quit()
