extends Node
# كادر شاشة النتيجة من غير ماتش — بيقرا user://match_summary.json الحقيقي. أداة مؤقتة.
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--resultshot"):
		return
	_run.call_deferred()

func _run() -> void:
	get_window().size = Vector2i(844, 390)
	for _i in 6:
		await get_tree().process_frame
	# اخفي المنيو — الشاشة الحقيقية بتيجي فوق الماتش مش فوق اللوبي.
	var menu := get_tree().root.get_node_or_null("Main/Menu")
	if menu != null:
		(menu as CanvasItem).visible = false
	var cl := CanvasLayer.new()
	cl.layer = 50
	get_tree().root.add_child(cl)
	var rs = load("res://scripts/results_screen.gd").new()
	cl.add_child(rs)
	rs.size = Vector2(get_viewport().get_visible_rect().size)
	rs.position = Vector2.ZERO
	for _i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png("/workspace/shots/results_844x390.png")
		print("RESULTSHOT saved ", img.get_width(), "x", img.get_height(), " rows=", rs.display.size())
	else:
		print("RESULTSHOT null")
	get_tree().quit()
