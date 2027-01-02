extends SceneTree
## تحقق من gloot بعد نقله لـaddons/gloot: كل سكربت ومشهد بيتحمّل، والحقيبة بتشتغل.
func _initialize() -> void:
	var files: Array[String] = []
	_scan("res://addons/gloot", files)
	var ok := 0
	var bad: Array[String] = []
	for p in files:
		if load(p) == null:
			bad.append(p)
		else:
			ok += 1
	var inv_script = load("res://addons/gloot/core/inventory.gd")
	var item_script = load("res://addons/gloot/core/inventory_item.gd")
	var items := -1
	var added := false
	if inv_script != null and item_script != null:
		var inv = inv_script.new()
		var item = item_script.new(null, "potion")
		added = inv.add_item(item)
		items = inv.get_item_count()
	print("GLOOT resources=%d loaded=%d failed=%d inventory_items=%d added=%s" % [files.size(), ok, bad.size(), items, str(added)])
	for b in bad:
		print("GLOOT fail ", b)
	quit(0 if bad.is_empty() and items == 1 else 1)


func _scan(dir_path: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	for fn in d.get_files():
		if fn.ends_with(".gd") or fn.ends_with(".tscn"):
			out.append(dir_path + "/" + fn)
	for sub in d.get_directories():
		_scan(dir_path + "/" + sub, out)
