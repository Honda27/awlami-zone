extends Node
# ============================================================================
# بوابة world_golden — بتقيس أرقام بناء العالم من المشهد نفسه وتقارنها بمرجع محفوظ.
# الهدف (معيار مهند #3): أي تغيير في بناء العالم يطلع FAIL بالاسم والقيمتين.
# التشغيل: tests/run_world_golden.sh   (بعد كل وحدة تفكيك وقبل أي بناء)
# الفروق المسموحة: مفيش فرق مسموح من غير سبب مكتوب في tests/world_golden.expected
# ============================================================================
const EXPECTED_PATH := "res://tests/world_golden.expected"
var _vals := {}


func _tris_of_node(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var arr = mesh.surface_get_arrays(s)
			if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
				t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			elif arr.size() > 0 and arr[Mesh.ARRAY_VERTEX] != null:
				t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	for c in n.get_children():
		t += _tris_of_node(c)
	return t


func _find(name: String) -> Node:
	var w = get_tree().current_scene.get_node_or_null("World")
	if w == null:
		return null
	return w.find_child(name, true, false)


func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	# استنى بناء العالم (البلدة + المباني) — بحد أقصى ٤٠ فريم
	for i in 40:
		await get_tree().process_frame
		if _find("StreetBase") != null and _find("Curbs") != null:
			break
	# شرائح التضاريس بتتضاف على World مباشرة (TerrainBody للتصادم بس) — فبنجمع ميشات
	# أسماؤها TerrainChunk* تحت World.
	# شرائح التضاريس مالهاش اسم — بنعرفها بمادتها: mats["ground"].
	var _w = get_tree().current_scene.get_node_or_null("World")
	var tt := 0
	if _w != null:
		var gm = (_w.get("mats") as Dictionary).get("ground", null)
		for n2 in _w.find_children("*", "MeshInstance3D", true, false):
			var m2 := n2 as MeshInstance3D
			if gm != null and m2.material_override == gm:
				tt += _tris_of_node(m2)
	_vals["terrain_tris"] = tt if tt > 0 else -1
	var curbs = _find("Curbs")
	_vals["curbs_tris"] = _tris_of_node(curbs) if curbs != null else -1
	var sb = _find("StreetBase")
	_vals["streetbase_cells"] = int(_tris_of_node(sb) / 2) if sb != null else -1
	var sw = _find("Sidewalks")
	_vals["sidewalk_segments"] = int(_tris_of_node(sw) / 2) if sw != null else -1
	var cl = _find("CenterLines")
	_vals["centerline_segments"] = int(_tris_of_node(cl) / 2) if cl != null else -1
	# أرقام من ملف الخريطة بقواعد الكود نفسه
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_masaken_el_salam.json"))
	if j != null:
		var hist := {}
		for r in (j["roads"] as Array):
			var wm: float = float(r.get("width_m", 6.0))
			var dw: float = wm
			if wm < 3.2:
				dw = 3.2
			elif wm <= 8.0:
				dw = wm
			elif wm <= 10.0:
				dw = 7.0
			else:
				dw = 8.0
			hist[dw] = int(hist.get(dw, 0)) + 1
		var keys: Array = hist.keys()
		keys.sort()
		var hs := ""
		for k in keys:
			hs += ("%s:%d " % [str(k), int(hist[k])])
		_vals["road_widths"] = hs.strip_edges()
		var sc := 0.1328
		var cx := 151.82
		var cy := 250.01
		var lc := Vector2(-104.6, 18.5)
		var cut := 0
		for r2 in (j["roads"] as Array):
			var pts: Array = r2["pts"]
			for i2 in range(pts.size() - 1):
				var a := Vector2((float(pts[i2][0]) - cx) * sc, (float(pts[i2][1]) - cy) * sc)
				var b := Vector2((float(pts[i2 + 1][0]) - cx) * sc, (float(pts[i2 + 1][1]) - cy) * sc)
				var ab := b - a
				var t: float = clampf((lc - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
				if (a + ab * t).distance_to(lc) < 30.0 + 2.0:
					cut += 1
		_vals["roads_lake_cut"] = cut
	# المقارنة
	var exp := {}
	for line in FileAccess.get_file_as_string(EXPECTED_PATH).split("\n"):
		var s := line.strip_edges()
		if s == "" or s.begins_with("#"):
			continue
		var parts := s.split("=", true, 1)
		if parts.size() == 2:
			exp[parts[0].strip_edges()] = parts[1].strip_edges()
	var fails := 0
	for k in exp.keys():
		var got: String = str(_vals.get(k, "<missing>"))
		if got != exp[k]:
			print("GOLDEN FAIL ", k, " expected=", exp[k], " got=", got)
			fails += 1
		else:
			print("GOLDEN PASS ", k, "=", got)
	print("GOLDEN RESULT fails=", fails, " of=", exp.size())
	get_tree().quit(1 if fails > 0 else 0)
