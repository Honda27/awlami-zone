extends SceneTree
# tools/import_check.gd — عدّاد الأصول اللي Godot استوردها فعلاً بعد خطوة import.

var _lib := 0

func _initialize() -> void:
	var n := 0
	var dir := DirAccess.open("res://.godot/imported")
	if dir == null:
		print("IMPORT_CHECK missing .godot/imported (import step did not run)")
	else:
		for f in dir.get_files():
			if f.ends_with(".md5"):
				n += 1
	_walk("res://assets/library")
	print("IMPORTED_ASSETS n=%d" % n)
	print("LIBRARY_FILES n=%d" % _lib)
	quit(0)

func _walk(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		_lib += 1
	for sub in d.get_directories():
		_walk(path + "/" + sub)
