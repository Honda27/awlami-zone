extends RefCounted
# ============================================================================
# ٢٨-١٢ (main ٢١:٤٥): مبانٍ حقيقية من Sketchfab — مش بلوكات.
#   الجامع+المدرسة (626,692 مثلث · 867 ميش ← مدموج ١٢ سيرفس)
#   الخان+البازار (576,540 مثلث · 306 ميش ← مدموج ٩ سيرفس)
#   بيت التاجر (208,519) · المكتبة (277,639)
# التركيب مش هندسة: كل مبنى = ملف + مكان + زاوية، والكوليزن صندوق واحد
# من الـAABB المقاس، مش من الميش.
# ============================================================================
var H = null
var placed: Array = []


func _init(host) -> void:
	H = host


func _aabb_of(root: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D)
		if m.mesh == null:
			continue
		var box: AABB = m.global_transform * m.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out


func _place(path: String, pos: Vector3, yaw: float, with_col: bool, target_w: float = 0.0) -> bool:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(path), st) != OK:
		print("SKETCH missing=", path)
		return false
	var scn: Node = doc.generate_scene(st)
	var holder := Node3D.new()
	holder.name = "Sketch" + str(placed.size())
	holder.position = pos
	holder.rotation.y = yaw
	holder.add_child(scn)
	H.add_child(holder)
	var tris := 0
	var surfaces := 0
	var meshes := 0
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		meshes += 1
		surfaces += m.get_surface_count()
		for s in m.get_surface_count():
			var arr = m.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			tris += (idx.size() / 3) if idx != null else 0
	var box0 := _aabb_of(holder)
	if target_w > 0.1 and box0.size.x > 0.001:
		var mul: float = target_w / box0.size.x
		holder.scale = Vector3(mul, mul, mul)
	var box := _aabb_of(holder)
	if with_col and box.size.x > 0.1 and box.size.z > 0.1:
		var cbody := StaticBody3D.new()
		cbody.name = holder.name + "_col"
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(box.size.x, box.size.y, box.size.z)
		cs.shape = sh
		cs.position = box.position + box.size * 0.5
		cbody.add_child(cs)
		holder.add_child(cbody)
	placed.append({"file": path.get_file(), "pos": pos, "tris": tris, "meshes": meshes, "surfaces": surfaces,
		"size": box.size, "top": box.position.y + box.size.y})
	return true


func make_sketch_houses() -> void:
	var t0 := Time.get_ticks_msec()
	var gy := func(x: float, z: float) -> float:
		return float(H.game.height_at(x, z)) if H.game != null else 0.0
	# ٢٨-١٢ (main ٢١:٤٧): الشارع الرئيسي محور z=−74 من x=352 لـ400 (٤٨ م).
	# الجامع في آخر الشارع شرق، والبازار خلف المخزن شمال، وبيت التاجر والمكتبة
	# على صف الشارع الجنوبي.
	var plan := [
		["res://models/buildings/egyptian/mosque-domed.glb", Vector3(430, 0, -74), -PI * 0.5, true],
		["res://models/buildings/egyptian/bazaar.glb", Vector3(378, 0, -122), 0.0, true],
		["res://models/buildings/egyptian/arab-house-01.glb", Vector3(336, 0, -62), 0.0, true],
		["res://models/buildings/egyptian/arab-villa.glb", Vector3(336, 0, -86), 0.0, true],
		# ٢٨-١٢ (main ٢٢:٤٦): قطع حقيقية — قرية مودولار + سوق فاكهة + فخار + ورق بردي.
		["res://models/buildings/egyptian/nile-village.glb", Vector3(300, 0, -74), 0.0, true, 60.0],
		# ٢٨-١٢ (main ٢٢:٤٨): الشارع الرئيسي — مخزن الأصباغ وسوق الفاكهة في النص،
		# الفخار والبردي والبيت والطاحونة على الجنب، الورشة عند المية.
		["res://models/buildings/egyptian/egy-bazaar-01.glb", Vector3(378, 0, -40), PI, true, 16.6],
		["res://models/buildings/egyptian/bazaar.glb", Vector3(378, 0, -112), 0.0, true, 22.0],
		["res://models/eg/pottery.glb", Vector3(348, 0, -40), PI, true, 8.0],
		["res://models/eg/scroll.glb", Vector3(360, 0, -40), PI, true, 6.0],
		["res://models/buildings/egyptian/egy-house-02.glb", Vector3(392, 0, -40), PI, true, 8.0],
		["res://models/eg/mill.glb", Vector3(404, 0, -40), PI, true, 7.3],
		["res://models/eg/boat.glb", Vector3(420, 0, -112), 0.0, true, 6.8],
	]
	# ٢٨-١٢ (main ٢١:٥٢): `--sketchmin` = الجامع والخان بس (الجهاز ٢ جيجا رام).
	if OS.get_cmdline_user_args().has("--sketchmin"):
		plan = plan.slice(0, 2)
	# ٢٨-١٢ (main ٢٢:٥٢): `--sketchlite` = الجامع + مخزن الأصباغ + سوق الفاكهة (٦٨٦ ألف مثلث).
	if OS.get_cmdline_user_args().has("--sketchpigment"):
		var keep3: Array = []
		for e in plan:
			if str(e[0]).contains("pigment"):
				keep3.append(e)
		plan = keep3
	if OS.get_cmdline_user_args().has("--sketchlite"):
		var keep2: Array = []
		for e in plan:
			var fn := str(e[0])
			if fn.contains("sk_mosque") or fn.contains("pigment") or fn.contains("market"):
				keep2.append(e)
		plan = keep2
	for p in plan:
		var pos: Vector3 = p[1]
		pos.y = gy.call(pos.x, pos.z)
		_place(p[0], pos, p[2], p[3], float(p[4]) if p.size() > 4 else 0.0)
	var tt := 0
	var ts := 0
	for b in placed:
		tt += int(b["tris"])
		ts += int(b["surfaces"])
	print("SKETCH placed=", placed.size(), " total_tris=", tt, " total_surfaces=", ts, " ms=", Time.get_ticks_msec() - t0)
	for b in placed:
		print("SKETCH ", b["file"], " pos=", b["pos"], " tris=", b["tris"], " meshes=", b["meshes"],
			" surfaces=", b["surfaces"], " size=", b["size"], " top=", b["top"])
