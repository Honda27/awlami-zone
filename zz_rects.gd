extends Node
# جرد مستطيلات الليبلات بالنص — أداة مؤقتة (بتشتغل بـ--rects فقط).
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--rects"):
		return
	_run.call_deferred()

func _run() -> void:
	var w := 844
	var h := 390
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--win="):
			var p: PackedStringArray = String(a).substr(6).split("x")
			if p.size() == 2:
				w = int(p[0]); h = int(p[1])
	get_window().size = Vector2i(w, h)
	for _i in 30:
		await get_tree().process_frame
	print("RECTS win=", w, "x", h)
	for n in get_tree().root.find_children("*", "Label", true, false):
		var l := n as Label
		if l == null or not l.is_visible_in_tree():
			continue
		var r := l.get_global_rect()
		print("RECT text=\"", l.text.substr(0, 28), "\" x=", snappedf(r.position.x, 1.0), " y=", snappedf(r.position.y, 1.0), " w=", snappedf(r.size.x, 1.0), " h=", snappedf(r.size.y, 1.0))
	get_tree().quit()
