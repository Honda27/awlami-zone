extends RefCounted
const BuildTag = preload("res://scripts/build_tag.gd")
# 27-12 (main): لوج الجلسة على القرص — عشان الجهاز اللي مقفش عادي يورينا آخر لوج بنفسه.
const PATH := "user://last_run.log"
const PREV := "user://prev_run.log"
static var _f: FileAccess = null

static func boot() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists("last_run.log"):
		if d.file_exists("prev_run.log"):
			d.remove("prev_run.log")
		d.rename("last_run.log", "prev_run.log")
	_f = FileAccess.open(PATH, FileAccess.WRITE)
	w("BOOT build=" + str(BuildTag.TAG))

static func w(msg: String) -> void:
	if _f == null:
		return
	_f.store_line("[%d] %s" % [Time.get_ticks_msec(), msg])
	_f.flush()

static func clean() -> void:
	if _f != null:
		_f.store_line("CLEAN_EXIT")
		_f.flush()
		_f.close()
		_f = null

static func prev_unclean() -> String:
	if not FileAccess.file_exists(PREV):
		return ""
	var txt := FileAccess.get_file_as_string(PREV)
	if txt.contains("CLEAN_EXIT"):
		return ""
	return txt
