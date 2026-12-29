extends Node
# شرط تشغيل: --delacct فقط. من غيره مفيش أي تنفيذ ولا أي مسح.
func _ready() -> void:
	# شرط تشغيل: --delacct أو --devid أو --csparse فقط.
	if OS.get_cmdline_user_args().has("--csshot"):
		call_deferred("_do_csshot")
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
