extends Node
# شرط تشغيل: --restest فقط. بيبني ملخص ماتش وهمي ويفتح شاشة النتيجة ويصوّرها.
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--restest"):
		return
	await get_tree().create_timer(9.0).timeout
	# شاشة افتتاح الماتش (سبلاش) كانت بتغطي النتيجة — بنخفي أي عقدة اسمها فيه splash/intro/logo
	var _hid := 0
	for _n in get_tree().current_scene.find_children("*", "Node", true, false):
		var _nm := str((_n as Node).name).to_lower()
		if _nm.contains("splash") or _nm.contains("intro") or _nm.contains("logo"):
			if _n is CanvasItem:
				(_n as CanvasItem).visible = false
				_hid += 1
				print("RESTEST hid=", (_n as Node).name)
	print("RESTEST splash_hidden=", _hid)
	var rows := [
		{"key": "place", "label": "الترتيب", "value": 3, "of": 32},
		{"key": "kills", "label": "قتلات", "value": 4, "of": 0},
		{"key": "alive", "label": "فضلوا", "value": 12, "of": 32},
		{"key": "seconds", "label": "المدة", "value": 412, "of": 0},
		{"key": "damage", "label": "ضرر", "value": 812, "of": 0},
		{"key": "distance", "label": "مسافة", "value": 1450, "of": 0},
		{"key": "loot", "label": "غنيمة", "value": 7, "of": 0},
		{"key": "rp", "label": "نقاط الرتبة في الماتش", "value": 120, "of": 0},
		{"key": "rp_total", "label": "إجمالي نقاط الرتبة", "value": 970, "of": 0},
		{"key": "challenges", "label": "تحديات خلصت", "value": 2, "of": 3},
		{"key": "level", "label": "المستوى", "value": 4, "of": 0},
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
