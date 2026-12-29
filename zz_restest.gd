extends Node
# شرط تشغيل: --restest فقط. بيبني ملخص ماتش وهمي ويفتح شاشة النتيجة ويصوّرها.
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--restest"):
		return
	await get_tree().create_timer(5.0).timeout
	var rows := [
		{"key": "place", "label": "الترتيب", "value": 3, "of": 32},
		{"key": "kills", "label": "القتلات", "value": 4, "of": 0},
		{"key": "damage", "label": "الضرر", "value": 812, "of": 0},
		{"key": "distance", "label": "المسافة (م)", "value": 1450, "of": 0},
		{"key": "survive", "label": "الزمن (ث)", "value": 412, "of": 0},
		{"key": "loot", "label": "الغنيمة", "value": 7, "of": 0},
		{"key": "revives", "label": "إحياء زمايل", "value": 1, "of": 0},
		{"key": "coins", "label": "العملات", "value": 60, "of": 0},
	]
	var f := FileAccess.open("user://match_summary.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"match": {"mode": "فردي"}, "display": rows}))
	f.close()
	var m = get_tree().current_scene
	m.set("last_xp_gain", 120)
	# نضبط الرصيد على ٨٥٠ (صنايعي) وبعدها +١٢٠ ⇒ ٩٧٠ (أسطى) — تغيّر تير حقيقي
	var cur: int = SaveSystem.rank_points()
	if cur != 850:
		SaveSystem.add_rank_points(850 - cur, "restest_seed")
	m.set("rp_at_start", SaveSystem.rank_points())
	SaveSystem.add_rank_points(120, "restest")
	m.call("_show_results")
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/result.png")
	print("RESULTSHOT saved w=", img.get_width(), " h=", img.get_height())
	get_tree().quit()
