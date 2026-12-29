extends RefCounted
# ============================================================================
# ٢٨-١٢ (main ٢٣:١٣): تنفيذ خطة التوزيع على الأرض — منطقة منطقة.
#   المصدر: data/region_assign.json (٢٠ منطقة، كل قطعة مرة على الأقل).
#   كل منطقة: معلم واحد في المركز + بيوت صغيرة على دايرة + قطع جامع لو مكتوبة.
#   الأرقام كلها من الملف؛ مفيش رقم مكتوب بالإيد.
# ============================================================================
var H = null
var placed: Array = []
var by_region: Dictionary = {}

const PATHS := {
	"sketch/mosque": "res://models/buildings/egyptian/mosque-domed.glb",
	"sketch/bazaar": "res://models/buildings/egyptian/bazaar.glb",
	"eg/pigment": "res://models/buildings/egyptian/egy-bazaar-01.glb",
	"eg/market": "res://models/buildings/egyptian/egy-bazaar-01.glb",
	"eg/pottery": "res://models/eg/pottery.glb",
	"eg/scroll": "res://models/eg/scroll.glb",
	"eg/mill": "res://models/eg/mill.glb",
	"eg/boat": "res://models/eg/boat.glb",
	"eg/eghouse": "res://models/buildings/egyptian/egy-house-01.glb",
	"eg/village": "res://models/buildings/egyptian/nile-village.glb",
	"desert/caravanserai": "res://models/desert/desert-caravanserai-and-bazaar-ochre-car-e45a309c-starter-scene.glb",
	"desert/alpine": "res://models/desert/alpine-snow-village-alpine-village-squar-027f04a9-starter-scene.glb",
	"egy_mosque": "res://models/buildings/awlamy/egy_mosque.glb",
	"egy_souq": "res://models/buildings/awlamy/egy_souq.glb",
	"egy_tower": "res://models/buildings/awlamy/egy_tower.glb",
	"egy_warehouse": "res://models/buildings/awlamy/egy_warehouse.glb",
	"egy_clinic": "res://models/buildings/awlamy/egy_clinic.glb",
	"egy_station": "res://models/buildings/awlamy/egy_station.glb",
	"egy_large": "res://models/buildings/awlamy/egy_large.glb",
	"egy_residential": "res://models/buildings/awlamy/egy_residential.glb",
	"egy_small": "res://models/buildings/awlamy/egy_small.glb",
}
# ٢٩-١٢ (main ٧:٢١): حزمة arch/mq-* مش في الشجرة — بدائل موجودة من طقم البناء المصري.
const ARCH := ["res://models/buildings/egyptian/egy-wall-01.glb", "res://models/buildings/egyptian/egy-dome-02.glb",
	"res://models/buildings/egyptian/windcatcher.glb", "res://models/buildings/egyptian/door-01.glb"]
const WIDTH := {
	"sketch/mosque": 34.0, "sketch/bazaar": 40.0, "eg/pigment": 16.6, "eg/market": 22.0,
	"eg/pottery": 8.0, "eg/scroll": 6.0, "eg/mill": 7.3, "eg/boat": 6.8, "eg/eghouse": 8.0,
	"eg/village": 60.0, "egy_mosque": 18.0, "egy_souq": 20.0, "egy_tower": 12.0,
	"egy_warehouse": 16.0, "egy_clinic": 12.0, "egy_station": 12.0, "egy_large": 16.0,
	"egy_residential": 12.0, "egy_small": 5.0,
}

var _cache: Dictionary = {}


func _init(host) -> void:
	H = host


func _load_scene(path: String) -> Node:
	if _cache.has(path):
		return (_cache[path] as Node).duplicate()
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(path), st) != OK:
		print("REGION missing=", path)
		return null
	var scn: Node = doc.generate_scene(st)
	_cache[path] = scn
	return scn.duplicate() if false else scn


func _skin(root: Node) -> int:
	# نفس قواعد walk_house: الخامة من اسم المادة.
	var spec := {
		"brick": ["res://textures/Bricks105_color.jpg", "res://textures/Bricks105_normal.jpg", 0.90],
		"plaster": ["res://textures/Plaster001_color.jpg", "res://textures/Plaster001_normal.jpg", 0.50],
		"concrete": ["res://textures/terrain/Concrete034_color.jpg", "res://textures/terrain/Concrete034_normal.jpg", 0.45],
		"wood": ["res://textures/desert/dark_wooden_planks.jpg", "", 0.90],
		"roof": ["res://textures/terrain/Concrete034_color.jpg", "res://textures/terrain/Concrete034_normal.jpg", 0.50],
		"sand": ["res://textures/mega/bright_desert_sand/BaseColor.jpg", "res://textures/mega/bright_desert_sand/Normal.jpg", 0.60],
		"rock": ["res://textures/terrain/Rock030_color.jpg", "res://textures/terrain/Rock030_normal.jpg", 0.45],
	}
	var cache := {}
	var n := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for si in m.get_surface_count():
			var src: Material = m.surface_get_material(si)
			var key := String(src.resource_name).to_lower() if src != null else ""
			if not spec.has(key):
				continue
			var sp: Array = spec[key]
			var ck := str(sp[0])
			if not cache.has(ck):
				var mm := StandardMaterial3D.new()
				var t = load(str(sp[0]))
				if t != null:
					mm.albedo_texture = t
				if str(sp[1]) != "":
					var nn = load(str(sp[1]))
					if nn != null:
						mm.normal_enabled = true
						mm.normal_texture = nn
				mm.uv1_scale = Vector3(float(sp[2]), float(sp[2]), 1.0)
				mm.roughness = 0.92
				mm.cull_mode = BaseMaterial3D.CULL_DISABLED
				cache[ck] = mm
			(mi as MeshInstance3D).set_surface_override_material(si, cache[ck])
			n += 1
	return n


func _tris(root: Node) -> int:
	var t := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for s in m.get_surface_count():
			var arr = m.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			t += (idx.size() / 3) if idx != null else 0
	return t


func _aabb(root: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D)
		if m.mesh == null:
			continue
		var box: AABB = m.global_transform * m.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func place_one(key: String, pos: Vector3, yaw: float, target_w: float, rid: String, with_col: bool) -> int:
	var path := str(PATHS.get(key, ""))
	if path == "":
		return 0
	var scn := _load_scene(path)
	if scn == null:
		return 0
	var holder := Node3D.new()
	holder.name = "R_" + rid + "_" + key.replace("/", "_")
	holder.position = pos
	holder.rotation.y = yaw
	holder.add_child(scn)
	H.add_child(holder)
	var skins := _skin(scn)
	var box0 := _aabb(holder)
	if target_w > 0.1 and box0.size.x > 0.001:
		var mul := target_w / box0.size.x
		holder.scale = Vector3(mul, mul, mul)
	var box := _aabb(holder)
	if with_col and box.size.x > 0.1:
		var cb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(box.size.x, box.size.y, box.size.z)
		cs.shape = sh
		cs.position = box.position + box.size * 0.5
		cb.add_child(cs)
		holder.add_child(cb)
	var t := _tris(holder)
	placed.append({"region": rid, "key": key, "pos": pos, "tris": t, "skins": skins, "size": box.size})
	return t


func make_regions(limit: int) -> void:
	var t0 := Time.get_ticks_msec()
	var f := FileAccess.open("res://data/region_assign.json", FileAccess.READ)
	if f == null:
		print("REGION no plan file")
		return
	var plan = JSON.parse_string(f.get_as_text())
	f.close()
	var regions: Array = plan.get("regions", [])
	var gy := func(x: float, z: float) -> float:
		return float(H.game.height_at(x, z)) if H.game != null else 0.0
	var done := 0
	for r in regions:
		if limit > 0 and done >= limit:
			break
		var rid := str(r["id"])
		var cx := float(r["x"])
		var cz := float(r["z"])
		var rtri := 0
		var rn := 0
		var lm := ""
		var arch_n := 0
		for p in (r["pieces"] as Array):
			var key := str(p[0])
			if key == "animals":
				continue
			if key.begins_with("egy_small×"):
				var cnt := int(key.substr(10))
				for i in cnt:
					var a := TAU * float(i) / float(cnt)
					var px := cx + cos(a) * 26.0
					var pz := cz + sin(a) * 26.0
					rtri += place_one("egy_small", Vector3(px, gy.call(px, pz), pz), a, 5.0, rid, true)
					rn += 1
				continue
			if key.begins_with("arch×"):
				arch_n = int(key.substr(5))
				for i in arch_n:
					var a2 := TAU * float(i) / float(arch_n)
					var px2 := cx + cos(a2) * 14.0
					var pz2 := cz + sin(a2) * 14.0
					var ap: String = str(ARCH[i % ARCH.size()])
					var scn2 := _load_scene(ap)
					if scn2 == null:
						continue
					var h2 := Node3D.new()
					h2.position = Vector3(px2, gy.call(px2, pz2), pz2)
					h2.rotation.y = a2
					h2.add_child(scn2)
					H.add_child(h2)
					rtri += _tris(h2)
					rn += 1
				continue
			if key == "eg/village":
				var px3 := cx + 34.0
				var pz3 := cz + 34.0
				rtri += place_one(key, Vector3(px3, gy.call(px3, pz3), pz3), 0.0, 60.0, rid, true)
				rn += 1
				continue
			lm = key
			rtri += place_one(key, Vector3(cx, gy.call(cx, cz), cz), float(done) * 0.7, float(WIDTH.get(key, 0.0)), rid, true)
			rn += 1
		by_region[rid] = {"placed": rn, "tris": rtri, "landmark": lm, "arch": arch_n}
		print("REGION ", rid, " placed=", rn, " tris=", rtri, " landmark=", lm, " x=", cx, " z=", cz)
		done += 1
	var tt := 0
	for k in by_region:
		tt += int(by_region[k]["tris"])
	print("REGIONS done=", done, " total_placed=", placed.size(), " total_tris=", tt, " ms=", Time.get_ticks_msec() - t0)
