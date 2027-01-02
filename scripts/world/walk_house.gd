extends RefCounted
# ============================================================================
# ٢٨-١٢ (main ٢١:٢٣): مبانٍ بتدخل — من الأربعة الجاهزين، مش بيوت صندوقية.
#   صغير ٥×٥ (٤٤٤ مثلث) · متوسط ٨×٦ دورين (١٬٠٤٤) · مخزن ١٠×٧ (٨٤٠) · عمارة ١٦×١٢ (٤٬٣٢٠)
# الفتحات بتتقرأ من `data/openings.json` لما تكون موجودة — مش تخمين.
# ============================================================================
var H = null
var placed: Array = []
var _openings: Dictionary = {}

func _init(host) -> void:
	H = host


func _load_boxes(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		print("WALKHOUSE no_boxes_json=", path)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _load_openings(asset: String = "") -> void:
	# ٢٩-١٢: الملفات بقت ملف لكل أصل (openings_<asset>.json) — مش ملف واحد.
	# الاسم من مسار الموديل: egy_small.glb → small
	var key := asset.get_file().get_basename()
	if key.begins_with("egy_"):
		key = key.substr(4)
	var paths: Array = []
	if key != "":
		paths.append("res://data/openings_" + key + ".json")
	paths.append("res://data/openings.json")
	for p in paths:
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		var d = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(d) == TYPE_DICTIONARY:
			_openings = d
			print("OPENINGS loaded=", String(p).get_file(), " asset=", key)
			return
	print("OPENINGS none asset=", key)


func _full_xform(node: Node3D, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


# بيحفر صندوق فتحة من ميش الكوليدرز (مثلثات مركزها جوّه الصندوق).
func _carve(src: Mesh, box: AABB) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for si in src.get_surface_count():
		var arr = src.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		var n: int = (idx.size() / 3) if idx != null else (v.size() / 3)
		for t in n:
			var a: Vector3 = v[idx[t * 3]] if idx != null else v[t * 3]
			var b: Vector3 = v[idx[t * 3 + 1]] if idx != null else v[t * 3 + 1]
			var c: Vector3 = v[idx[t * 3 + 2]] if idx != null else v[t * 3 + 2]
			if box.has_point((a + b + c) / 3.0):
				continue
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	return st.commit()



# ٢٨-١٢ (main ٢٢:٢٥): المباني كانت لون واحد. بنكسوها بخامات حقيقية من الريبو:
# الجدران طوب/جص · الأسطح خرسانة/حصى — التصنيف من متوسط النورمال لكل سيرفس
# (اللي نورماله لفوق = سطح)، مش من رقم السيرفس.
func _mat(tex_path: String, nrm_path: String, sc: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var t = load(tex_path)
	if t != null:
		m.albedo_texture = t
	if nrm_path != "":
		var n = load(nrm_path)
		if n != null:
			m.normal_enabled = true
			m.normal_texture = n
	m.uv1_scale = Vector3(sc, sc, 1.0)
	m.roughness = 0.92
	# ٢٨-١٢: أسطح ظاهرة سما من فوقها (وش مقلوب) — نقفل الـculling بدل ما نعدّل ميش المستورد.
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


var _skin_reported := false


func _skin(holder: Node, kind: int) -> int:
	# ٢٨-١٢ (main ٢٢:٥٩): «المباني رمادية فاضية» — الخامة بتتختار من **اسم المادة**
	# اللي جوه الـglb (brick/plaster/concrete/wood/roof/sand/rock/metal)، مش من رقم ولا نورمال.
	var spec := {
		"brick": ["res://textures/Bricks105_color.jpg", "res://textures/Bricks105_normal.jpg", 0.90],
		"plaster": ["res://textures/Plaster001_color.jpg", "res://textures/Plaster001_normal.jpg", 0.50],
		"concrete": ["res://textures/terrain/Concrete034_color.jpg", "res://textures/terrain/Concrete034_normal.jpg", 0.45],
		"wood": ["res://textures/desert/dark_wooden_planks.jpg", "", 0.90],
		"roof": ["res://textures/terrain/Concrete034_color.jpg", "res://textures/terrain/Concrete034_normal.jpg", 0.50],
		"sand": ["res://textures/mega/bright_desert_sand/BaseColor.jpg", "res://textures/mega/bright_desert_sand/Normal.jpg", 0.60],
		"rock": ["res://textures/terrain/Rock030_color.jpg", "res://textures/terrain/Rock030_normal.jpg", 0.45],
		"sheetmetal": ["res://textures/metal_sheet.png", "", 0.80],
		"metal": ["res://textures/metal_sheet.png", "", 0.80],
	}
	var fallback := [
		["res://textures/Bricks105_color.jpg", "res://textures/Bricks105_normal.jpg", 0.60],
		["res://textures/Plaster001_color.jpg", "res://textures/Plaster001_normal.jpg", 0.50],
		["res://textures/terrain/Concrete034_color.jpg", "res://textures/terrain/Concrete034_normal.jpg", 0.45],
	]
	# ٢٩-١٢ (main ٠٢:٢٦): تقرير كل خريطة في الجدول — ملف موجود؟ بيتحمّل؟ (مش محتاج استيراد)
	if not _skin_reported:
		_skin_reported = true
		var _missing := 0
		var _mc := 0
		for _k in spec.keys():
			var _e: Array = spec[_k]
			var _p := String(_e[0])
			var _pn := String(_e[1])
			var _ex := FileAccess.file_exists(_p)
			var _ld := false
			if _ex:
				var _r = load(_p)
				_ld = _r != null
			if not _ex:
				_missing += 1
			_mc += 1
			print("SKIN_MAP material=", _k, " path=", _p, " exists=", ("yes" if _ex else "no"), " loaded=", ("yes" if _ld else "no"))
			if _pn != "":
				var _exn := FileAccess.file_exists(_pn)
				if not _exn:
					_missing += 1
				_mc += 1
				print("SKIN_MAP material=", _k, "_normal path=", _pn, " exists=", ("yes" if _exn else "no"))
		print("SKIN_TOTAL materials=", _mc, " missing_files=", _missing)
	var cache: Dictionary = {}
	var n := 0
	var by_name := 0
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for si in m.get_surface_count():
			var src: Material = m.surface_get_material(si)
			var mname := String(src.resource_name) if src != null else ""
			var key := mname.to_lower()
			var sp: Array
			if spec.has(key):
				sp = spec[key]
				by_name += 1
			else:
				sp = fallback[kind % fallback.size()]
			var ck := str(sp[0]) + "|" + str(sp[2])
			if not cache.has(ck):
				cache[ck] = _mat(str(sp[0]), str(sp[1]), float(sp[2]))
			(mi as MeshInstance3D).set_surface_override_material(si, cache[ck])
			n += 1
	print("WALKHOUSE skin kind=", kind, " surfaces=", n, " by_material_name=", by_name)
	return n


func _place(house_path: String, coll_json: String, pos: Vector3, yaw: float, _unused: bool) -> bool:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(house_path), st) != OK:
		print("WALKHOUSE missing=", house_path)
		return false
	var scn: Node = doc.generate_scene(st)
	var holder := Node3D.new()
	holder.name = "WalkHouse" + str(placed.size())
	holder.position = pos
	holder.rotation.y = yaw
	holder.add_child(scn)
	var skinned := _skin(scn, placed.size())
	H.add_child(holder)
	var tris := 0
	for mi in scn.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null: continue
		for s in m.get_surface_count():
			var arr = m.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			tris += (idx.size() / 3) if idx != null else 0
	# ٢٨-١٢ (main ٢١:٢٤): التصادم من `colliders.json` بالأرقام — مش من ميش.
	# صندوق = BoxShape3D بإحداثياته. مفيش استيراد، مفيش hull، مفيش دمج.
	var cbody := StaticBody3D.new()
	cbody.name = holder.name + "_col"
	cbody.position = pos
	cbody.rotation.y = yaw
	var shapes := 0
	var cj: Dictionary = _load_boxes(coll_json)
	for b in (cj.get("boxes", []) as Array):
		var bb: Array = b["box"]
		var sz := Vector3(bb[1] - bb[0], bb[3] - bb[2], bb[5] - bb[4])
		if sz.x <= 0.001 or sz.y <= 0.001 or sz.z <= 0.001:
			continue
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		cs.position = Vector3(bb[0] + sz.x * 0.5, bb[2] + sz.y * 0.5, bb[4] + sz.z * 0.5)
		cbody.add_child(cs)
		shapes += 1
	H.add_child(cbody)
	placed.append({"file": house_path.get_file(), "pos": pos, "tris": tris, "shapes": shapes})
	return true


func make_walk_house() -> void:
	var t0 := Time.get_ticks_msec()
	_load_openings()
	var gy := func(x: float, z: float) -> float:
		return float(H.game.height_at(x, z)) if H.game != null else 0.0
	# حول الساحة ٢ (٣٧٨٫٢ ، −٧٣٫٨) — ٦ بيوت صغيرة + ٣ متوسطة + مخزن + عمارة.
	var plan := [
		["res://models/buildings/awlamy/egy_small.glb", "res://data/colliders_small.json", Vector3(392, 0, -86), 0.0, true],
		["res://models/buildings/awlamy/egy_small.glb", "res://data/colliders_small.json", Vector3(392, 0, -74), PI * 0.5, true],
		["res://models/buildings/awlamy/egy_small.glb", "res://data/colliders_small.json", Vector3(392, 0, -62), PI, true],
		["res://models/buildings/awlamy/egy_small.glb", "res://data/colliders_small.json", Vector3(364, 0, -86), 0.0, true],
		["res://models/buildings/awlamy/egy_small.glb", "res://data/colliders_small.json", Vector3(364, 0, -62), PI, true],
		["res://models/buildings/awlamy/egy_residential.glb", "res://data/colliders_residential.json", Vector3(352, 0, -86), 0.0, false],
		["res://models/buildings/awlamy/egy_large.glb", "res://data/colliders_large.json", Vector3(352, 0, -62), PI, false],
		["res://models/buildings/awlamy/egy_warehouse.glb", "res://data/colliders_warehouse.json", Vector3(378, 0, -95), 0.0, false],
		["res://models/buildings/awlamy/egy_tower.glb", "res://data/colliders_tower.json", Vector3(400, 0, -74), -PI * 0.5, false],
		["res://models/buildings/awlamy/egy_souq.glb", "res://data/colliders_souq.json", Vector3(378, 0, -50), 0.0, false],
		["res://models/buildings/awlamy/egy_clinic.glb", "res://data/colliders_clinic.json", Vector3(364, 0, -50), 0.0, false],
		["res://models/buildings/awlamy/egy_station.glb", "res://data/colliders_station.json", Vector3(352, 0, -74), -PI * 0.5, false],
		["res://models/buildings/awlamy/egy_mosque.glb", "res://data/colliders_mosque.json", Vector3(392, 0, -50), PI, false],
	]
	for p in plan:
		_load_openings(String(p[0]))
		var pos: Vector3 = p[2]
		pos.y = gy.call(pos.x, pos.z)
		_place(p[0], p[1], pos, p[3], p[4])
	var total_tris := 0
	var total_shapes := 0
	for b in placed:
		total_tris += int(b["tris"])
		total_shapes += int(b["shapes"])
	print("WALKHOUSE placed=", placed.size(), " total_tris=", total_tris, " collider_shapes=", total_shapes,
		" openings_json=", (_openings.get("asset", "none") if not _openings.is_empty() else "none"),
		" ms=", Time.get_ticks_msec() - t0)
	for b in placed:
		print("WALKHOUSE ", b["file"], " pos=", b["pos"], " tris=", b["tris"], " shapes=", b["shapes"])


func open_doors() -> void:
	pass
