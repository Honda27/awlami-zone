# dump_pck.gd — يفتح pck منشور ويطبع كل ملف بحجمه + التكرار الحقيقي جوه الحزمة.
# التشغيل:  godot --headless --path <project> --script gate/dump_pck.gd -- <path/to/game.pck>
# المخرج: سطر واحد PCK_REPORT {json} + قايمة الملفات الأكبر.
extends SceneTree
# 31-12 (owner): تحذير مقاس — لو اشتغلت على مشروع اللعبة نفسه، res:// = مشروع ∪ pck،
# فالرقم بيبقى رقم الشجرة مش رقم الحزمة. اتأكدت: --path . طلّع files=11625 وفيه .git 1.36GB،
# و--path على مشروع فاضي طلّع files=4 (٣ ملفات الحزمة + project.godot).
# التشغيل الصح:  godot --headless --path <مشروع فاضي> --script gate/dump_pck.gd -- game.pck
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("PCK_REPORT {\"error\":\"no_pck_arg\"}")
		quit(2)
		return
	var pck_path: String = args[0]
	if not FileAccess.file_exists(pck_path):
		print("PCK_REPORT {\"error\":\"pck_not_found\",\"path\":\"%s\"}" % pck_path)
		quit(2)
		return

	if FileAccess.file_exists("res://main.tscn") or FileAccess.file_exists("res://project.godot") and DirAccess.dir_exists_absolute("res://scripts"):
		print("PCK_WARN res:// is the game project, not the pack — the numbers below are the TREE, not the PCK. Use --path on an empty project.")
	var ok := ProjectSettings.load_resource_pack(pck_path, false)
	if not ok:
		print("PCK_REPORT {\"error\":\"load_failed\"}")
		quit(2)
		return

	var files := []
	var total := 0
	var by_size := {}
	var stack: Array[String] = ["res://"]
	while not stack.is_empty():
		var dir_path: String = stack.pop_back()
		var d := DirAccess.open(dir_path)
		if d == null:
			continue
		d.list_dir_begin()
		var name := d.get_next()
		while name != "":
			if name == "." or name == "..":
				name = d.get_next()
				continue
			var full := dir_path.path_join(name)
			if d.current_is_dir():
				stack.append(full)
			else:
				var f := FileAccess.open(full, FileAccess.READ)
				var size := 0
				if f != null:
					size = f.get_length()
					f.close()
				files.append({"path": full, "size": size})
				total += size
				if not by_size.has(size):
					by_size[size] = []
				by_size[size].append(full)
			name = d.get_next()
		d.list_dir_end()

	var dup_bytes := 0
	var dup_groups := 0
	for s in by_size.keys():
		var arr: Array = by_size[s]
		if arr.size() > 1:
			dup_groups += 1
			dup_bytes += s * (arr.size() - 1)

	files.sort_custom(func(a, b): return a["size"] > b["size"])
	var top := []
	for i in range(min(20, files.size())):
		top.append(files[i])

	var report := {
		"pck": pck_path,
		"files": files.size(),
		"total_bytes": total,
		"same_size_groups": dup_groups,
		"same_size_dup_bytes": dup_bytes,
		"same_size_dup_pct": (float(dup_bytes) / float(total) * 100.0) if total > 0 else 0.0,
		"top20": top
	}
	print("PCK_REPORT ", JSON.stringify(report))
	quit(0)
