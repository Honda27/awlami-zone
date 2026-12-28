extends RefCounted
class_name RegionNames
## أسماء المناطق — بتقرا data/zone_region_names.json.
## بتقبل تلات أشكال وبتختار اللي الملف بيقوله:
##   ١) {"regions":[{"name":"...","rect":[x,y,w,h]} , ...]}
##   ٢) {"regions":[{"name":"...","center":[x,y],"radius":r} , ...]}
##   ٣) {"desert":["..."],"forest":["..."],"snow":["..."]} أو قايمة أسماء مباشرة
##      — بتتوزّع على شبكة خلية لكل اسم.

static var names: Array[String] = []
static var biomes: Array[String] = []
static var cells: Array[Rect2] = []
static var grid := Vector2i(12, 9)
static var world_size := Vector2(400, 400)
static var source_path := ""


static func load_file(path: String, world := Vector2(400, 400)) -> bool:
	names.clear()
	biomes.clear()
	cells.clear()
	world_size = world
	source_path = path
	if not FileAccess.file_exists(path):
		return false
	var txt := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(txt)
	if data == null:
		return false

	var regions: Array = []
	if data is Dictionary and data.has("regions"):
		regions = data["regions"]
	elif data is Array and data.size() > 0 and data[0] is Dictionary and data[0].has("name"):
		regions = data

	if regions.size() > 0:
		for r in regions:
			if not (r is Dictionary) or not r.has("name"):
				continue
			var nm := String(r["name"])
			var rect := Rect2()
			if r.has("rect"):
				var a: Array = r["rect"]
				rect = Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
			elif r.has("center"):
				var c: Array = r["center"]
				var rad := float(r.get("radius", 20.0))
				rect = Rect2(float(c[0]) - rad, float(c[1]) - rad, rad * 2.0, rad * 2.0)
			else:
				continue
			names.append(nm)
			cells.append(rect)
			biomes.append(String(r.get("biome", "")))
		return names.size() > 0

	var flat: Array = []
	if data is Dictionary:
		for key in ["desert", "forest", "snow"]:
			if data.has(key) and data[key] is Array:
				for nm in data[key]:
					flat.append(String(nm))
					biomes.append(key)
		if flat.is_empty():
			for key in data.keys():
				if data[key] is Array:
					for nm in data[key]:
						flat.append(String(nm))
						biomes.append(String(key))
	elif data is Array:
		for nm in data:
			flat.append(String(nm))
			biomes.append("")
	if flat.is_empty():
		return false
	names.assign(flat)
	_build_grid(flat.size())
	return true


static func _build_grid(n: int) -> void:
	# أقرب شبكة بتقسم العدد بالظبط (١٠٨ = ١٢×٩) عشان مفيش خلايا فاضية
	var cols := int(ceil(sqrt(float(n))))
	while cols < n and n % cols != 0:
		cols += 1
	if cols > n:
		cols = n
	var rows := int(ceil(float(n) / float(cols)))
	grid = Vector2i(cols, rows)
	var cw := world_size.x / float(cols)
	var ch := world_size.y / float(rows)
	cells.clear()
	for i in n:
		var cx := i % cols
		var cy := i / cols
		cells.append(Rect2(cx * cw, cy * ch, cw, ch))


static func index_at(pos: Vector2) -> int:
	for i in cells.size():
		if cells[i].has_point(pos):
			return i
	return -1


static func name_at(pos: Vector2) -> String:
	var i := index_at(pos)
	if i >= 0 and i < names.size():
		return names[i]
	# خلية فاضية (آخر صف ناقص) أو موضع بره الأرض — أقرب منطقة
	var best := -1
	var bd := INF
	for k in min(cells.size(), names.size()):
		var d := cells[k].get_center().distance_squared_to(pos)
		if d < bd:
			bd = d
			best = k
	return names[best] if best >= 0 else ""


static func count() -> int:
	return names.size()
