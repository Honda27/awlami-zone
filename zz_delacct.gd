extends Node
# شرط تشغيل: --delacct فقط. من غيره مفيش أي تنفيذ ولا أي مسح.
func _ready() -> void:
	# شرط تشغيل: --delacct أو --devid أو --csparse فقط.
	if OS.get_cmdline_user_args().has("--csshot"):
		call_deferred("_do_csshot")
		return
	if OS.get_cmdline_user_args().has("--maketexres"):
		call_deferred("_do_maketexres")
		return
	if OS.get_cmdline_user_args().has("--csparse"):
		await get_tree().process_frame
		var cs = load("res://scripts/char_select.gd")
		print("CSPARSE loaded=", cs != null, " parse_ok=", cs != null)
		var rf := FileAccess.file_exists("res://data/roster.json")
		print("CSPARSE roster_json=", rf)
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--devid"):
		await get_tree().process_frame
		print("DEVID exists=", FileAccess.file_exists("user://nakama.json"))
		get_tree().quit()
		return
	if not OS.get_cmdline_user_args().has("--delacct"):
		return
	await get_tree().process_frame
	var before := ""
	if FileAccess.file_exists("user://nakama.json"):
		var f := FileAccess.open("user://nakama.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			before = str(d.get("device_id", ""))
	# نزرع ملفات اللاعب اللي المفروض تتمسح
	for p in ["user://perf_report.txt", "user://bench_result.json", "user://match_summary.json"]:
		var w := FileAccess.open(p, FileAccess.WRITE)
		if w: w.store_string("x"); w.close()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
	var s2 := FileAccess.open("user://saves/slot_1.json", FileAccess.WRITE)
	if s2: s2.store_string("{}"); s2.close()
	var nk := FileAccess.open("user://nakama.json", FileAccess.WRITE)
	if nk: nk.store_string(JSON.stringify({"device_id": "dev-OLD-1234", "token": "t"})); nk.close()
	var cfg := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
	if cfg: cfg.store_string("volume=80"); cfg.close()
	print("DELACCT before_device=", before, " seeded=true")
	var ok = SaveSystem.delete_account()
	print("ACCOUNT_DELETE verify nakama=", FileAccess.file_exists("user://nakama.json"),
		" saves_dir=", DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://saves")),
		" settings=", FileAccess.file_exists("user://settings.cfg"),
		" perf=", FileAccess.file_exists("user://perf_report.txt"),
		" match_summary=", FileAccess.file_exists("user://match_summary.json"))
	print("DELACCT after_device_file=", FileAccess.file_exists("user://nakama.json"), " returned=", ok)
	get_tree().quit()


func _do_csshot() -> void:
	await get_tree().create_timer(1.0).timeout
	get_tree().change_scene_to_file("res://char_select.tscn")
	await get_tree().create_timer(5.0).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/charselect.png")
	print("CSSHOT saved w=", img.get_width(), " h=", img.get_height())
	get_tree().quit()


func _do_maketexres() -> void:
	# شرط تشغيل: --maketexres فقط. بيحوّل خامات الأرض من jpg لـ.res مرة واحدة
	# عشان load() يشتغل من الحزمة (res:// جوه الـAPK مش ملفات عادية).
	await get_tree().process_frame
	var dir := "res://assets/textures/ground/"
	var names := ["sand_albedo_1k", "sand_normal_1k", "sand_roughness_1k",
		"mud_albedo_1k", "mud_normal_1k", "mud_roughness_1k",
		"asphalt_albedo_1k", "asphalt_normal_1k", "asphalt_roughness_1k",
		"rock_albedo_1k", "rock_normal_1k", "rock_roughness_1k"]
	var ok := 0
	var fail := 0
	for n in names:
		var src: String = dir + str(n) + ".jpg"
		var dst: String = dir + str(n) + ".res"
		var abs := ProjectSettings.globalize_path(src)
		if not FileAccess.file_exists(abs):
			print("TEXRES missing=", src)
			fail += 1
			continue
		var im := Image.load_from_file(abs)
		if im == null:
			print("TEXRES load_fail=", src)
			fail += 1
			continue
		var tx := ImageTexture.create_from_image(im)
		var e := ResourceSaver.save(tx, dst)
		if e == OK:
			ok += 1
			print("TEXRES saved=", dst, " px=", im.get_width(), "x", im.get_height())
		else:
			print("TEXRES save_fail=", dst, " err=", e)
			fail += 1
	print("TEXRES total ok=", ok, " fail=", fail, " of=", names.size())
	get_tree().quit()
