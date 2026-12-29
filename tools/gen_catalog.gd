extends SceneTree
# ٢٩-١٢ (main ٨:١٨): كتالوج مولّد آليًا — كل مبانٍ ومركبات في الشجرة، بأرقامها.
# مفيش رقم مكتوب بالإيد: العدد = اللي الشجرة فيه وقت التشغيل.
const DIRS_BUILD := ["res://models/buildings", "res://models/city", "res://addons-unused/models-buildings", "res://addons-unused/dels/city"]
const DIRS_VEH := ["res://models/plane", "res://models/sal", "res://addons-unused/vehicles"]

func _scan(dirs: Array) -> Array:
	var out: Array = []
	for d in dirs:
		if not DirAccess.dir_exists_absolute(d):
			continue
		for p in _walk(d):
			if not p.ends_with(".glb"):
				continue
			var tris := -1
			var doc := GLTFDocument.new(); var st := GLTFState.new()
			if doc.append_from_file(ProjectSettings.globalize_path(p), st) == OK:
				var scn: Node = doc.generate_scene(st)
				if scn != null:
					tris = 0
					for mi in scn.find_children("*", "MeshInstance3D", true, false):
						var mm = (mi as MeshInstance3D).mesh
						if mm != null:
							for s in mm.get_surface_count():
								var arr = mm.surface_get_arrays(s)
								if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
									tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
					scn.free()
			out.append({"path": p, "name": p.get_file().get_basename(), "dir": d, "tris": tris, "bytes": _size(p)})
	return out

func _walk(d: String) -> Array:
	var out: Array = []
	var da := DirAccess.open(d)
	if da == null:
		return out
	da.list_dir_begin()
	var f := da.get_next()
	while f != "":
		var full := d.path_join(f)
		if da.current_is_dir():
			out += _walk(full)
		elif not f.ends_with(".import"):
			out.append(full)
		f = da.get_next()
	return out

func _size(p: String) -> int:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null: return 0
	var n := f.get_length()
	f.close()
	return n

func _init() -> void:
	var b := _scan(DIRS_BUILD)
	var v := _scan(DIRS_VEH)
	var data := {"generated": Time.get_datetime_string_from_system(), "buildings": b, "vehicles": v,
		"buildings_count": b.size(), "vehicles_count": v.size()}
	var fh := FileAccess.open("res://data/building_catalog.json", FileAccess.WRITE)
	fh.store_string(JSON.stringify(data, "  "))
	fh.close()
	print("CATALOG buildings=", b.size(), " vehicles=", v.size(), " -> data/building_catalog.json")
	var cb := {}
	for e in b:
		cb[e["dir"]] = cb.get(e["dir"], 0) + 1
	for k in cb:
		print("CATALOG_DIR buildings ", k, " = ", cb[k])
	var cv := {}
	for e in v:
		cv[e["dir"]] = cv.get(e["dir"], 0) + 1
	for k in cv:
		print("CATALOG_DIR vehicles ", k, " = ", cv[k])
	quit()
