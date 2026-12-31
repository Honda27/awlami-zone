extends RefCounted
# AWLAMY LIVING WORLD — NPC_LIFE_SYSTEM + ANIMAL_ECOSYSTEM (طيور) + VEHICLE_SYSTEM (مرور)
# سكان بيمشوا على الطرق، عربيات بتتحرك، وطيور بتلف فوق.
#
# المبدأ: MultiMesh لكل فئة — عدد كبير بأقل عدد نداءات رسم (draw calls).
# كل الكائنات ليها سلوك حقيقي في الكود: مسار، سرعة، هدف، والتفاف حول الأرض.
# الأرض بتتاخد من دالة بيدّيها صاحب العالم (height_at في اللعبة، مسطّحة في الاختبار)
# عشان الوحدة تشتغل جوه اللعبة وبرّاها بنفس الكود.

var W = null
var root: Node3D = null
var height_fn: Callable = Callable()
var road_fn: Callable = Callable()
var center := Vector3.ZERO

var civ_mm: MultiMeshInstance3D = null
var car_mm: MultiMeshInstance3D = null
var bird_mm: MultiMeshInstance3D = null

var _feetneg_done := false
var civ := []      # {pos, dir, speed, target, phase}
# ٢٩-١٢ (main): شبكة الشوارع — نقاط كل ~١٢ متر على الطرق من data/map_masaken_el_salam.json.
# التوزيع بقى على الشبكة مش على دايرة حوالين نقطة واحدة.
var road_pts: Array = []
var _w_cum := PackedFloat32Array()
var _w_total := 0.0
var town_pts: Array = []


# ٢٩-١٢ (main): الوزن = عدد المباني جوا ٤٠ متر من نقطة الشارع.
func build_weights() -> void:
	_w_cum = PackedFloat32Array()
	_w_total = 0.0
	town_pts = []
	var f := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
	if f == null or road_pts.is_empty():
		print("LIFE_WEIGHT fail=no_file_or_no_roads")
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	var cell := 40.0
	var buckets := {}
	var nb := 0
	for b in (data.get("buildings", []) as Array):
		var c: Variant = b.get("center")
		if not (c is Array):
			continue
		var ca: Array = c
		if ca.size() < 2:
			continue
		var k := int(floor(float(ca[0]) / cell)) * 100000 + int(floor(float(ca[1]) / cell))
		buckets[k] = int(buckets.get(k, 0)) + 1
		nb += 1
	var wt := PackedFloat32Array()
	wt.resize(road_pts.size())
	for i in road_pts.size():
		var p: Vector3 = road_pts[i]["pos"]
		var cx := int(floor(p.x / cell))
		var cz := int(floor(p.z / cell))
		var n := 0
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				n += int(buckets.get((cx + dx) * 100000 + (cz + dz), 0))
		# الوزن مربّع: شارع فيه ١٠ مباني حواليه بياخد ١٠٠× وزن شارع فيه ١ — التركيز في
		# البلدة بيزيد من غير ما نزوّد العدد الإجمالي.
		wt[i] = 0.25 + float(n) * float(n)
		_w_total += wt[i]
	_w_cum.resize(wt.size())
	var acc := 0.0
	for i in wt.size():
		acc += wt[i]
		_w_cum[i] = acc
	var idx: Array = []
	for i in wt.size():
		idx.append(i)
	idx.sort_custom(func(a, b): return wt[a] > wt[b])
	for i in idx:
		var p2: Vector3 = road_pts[i]["pos"]
		var okp := true
		for q in town_pts:
			if Vector2(p2.x - (q as Vector3).x, p2.z - (q as Vector3).z).length() < 150.0:
				okp = false
				break
		if okp:
			town_pts.append(p2)
			if town_pts.size() >= 3:
				break
	print("LIFE_WEIGHT buildings=", nb, " points=", wt.size(),
		" w_total=", snappedf(_w_total, 1.0), " town_pts=", town_pts.size())


func _pick_weighted() -> Array:
	if road_pts.is_empty() or _w_cum.is_empty():
		return []
	var t := _rng.randf() * _w_cum[_w_cum.size() - 1]
	var lo := 0
	var hi := _w_cum.size() - 1
	while lo < hi:
		var mid := int((lo + hi) / 2)
		if _w_cum[mid] < t:
			lo = mid + 1
		else:
			hi = mid
	var e: Dictionary = road_pts[lo]
	return [e["pos"], e["dir"]]


func set_road_points(pts: Array) -> void:
	road_pts = pts
	print("LIFE_ROADS points=", road_pts.size())


func _pick_road_point(focal: Vector3, rmax: float) -> Array:
	if road_pts.size() == 0:
		return []
	for _i in 60:
		var e: Dictionary = road_pts[_rng.randi_range(0, road_pts.size() - 1)]
		var p: Vector3 = e["pos"]
		if focal != Vector3.ZERO and Vector2(p.x - focal.x, p.z - focal.z).length() > rmax:
			continue
		return [p, e["dir"]]
	return []


func road_len_within(focal: Vector3, rmax: float, spacing: float) -> float:
	var n := 0
	for e in road_pts:
		var p: Vector3 = e["pos"]
		if Vector2(p.x - focal.x, p.z - focal.z).length() <= rmax:
			n += 1
	return float(n) * spacing
var cars := []     # {pos, dir, speed, target}
var birds := []    # {ang, radius, alt, speed, phase}
var civ_count := 0
# طبقة الشخصيات الحقيقية: نماذج المشروع المرخّصة بأنيميشن مشي (أقرب للمراقب).
var hero_nodes := []
var hero_paths := [
	"res://models/anim/UAL2_Standard.glb",
	"res://models/anim/retargeted.res",
]
# ١-١٢: كلips الحركة (Walk/Run) في الموديلين دول مشدودة لريج تاني — بتكسّر المجسم.
# Idle سليم ١٠٠٪، فالحركة المكانية بكودنا والوضعية Idle لحد ما الريتارجت يتصلح.
var hero_walk_clips := ["Idle"]
var hero_count := 0
var animals := []
var animal_count := 0
# Quaternius Ultimate Animated Animals (CC0) — ١٢–١٣ أنيميشن لكل حيوان
# ارتفاع الكتف الحقيقي بالأمتار لكل حيوان (المصدر: قياسات الأنواع)
const ANIMAL_TARGET_H := {
	"res://models/living/animals/Cow.gltf": 1.4,
	"res://models/living/animals/Donkey.gltf": 1.2,
	"res://models/living/animals/Husky.gltf": 0.6,
	"res://models/living/animals/ShibaInu.gltf": 0.55,
	"res://models/living/animals/camel_1024.gltf": 2.15,
	"res://models/living/animals/camel_2048.gltf": 2.15,
	"res://models/living/animals/cat_carve.glb": 0.69,
}
const ANIMAL_PATHS := [
	"res://models/living/animals/camel_1024.gltf",
	"res://models/living/animals/cat_carve.glb",
	"res://models/living/animals/Husky.gltf",
	"res://models/living/animals/ShibaInu.gltf",
	"res://models/living/animals/Donkey.gltf",
	"res://models/living/animals/Cow.gltf",
]
var _camel_path := "res://models/living/animals/camel_2048.gltf" if OS.get_cmdline_user_args().has("--lwcamel2048") else "res://models/living/animals/camel_1024.gltf"
var hero_fail := 0
var car_count := 0
var bird_count := 0
var _rng := RandomNumberGenerator.new()
var _last_report_ms := 0
var _walked_m := 0.0


func _init(host) -> void:
	W = host


func build(host_node: Node3D, height_callable: Callable, road_callable: Callable, n_civ: int, n_car: int, n_bird: int) -> void:
	root = Node3D.new()
	root.name = "LW_Life"
	host_node.add_child(root)
	height_fn = height_callable
	road_fn = road_callable
	_rng.seed = 424242
	center = Vector3.ZERO
	civ_mm = _make_multimesh("LW_Civilians", _human_mesh(), n_civ, Color(0.86, 0.78, 0.62))
	car_mm = _make_multimesh("LW_Traffic", _car_mesh(), n_car, Color(0.75, 0.30, 0.22))
	bird_mm = _make_multimesh("LW_Birds", _bird_mesh(), n_bird, Color(0.22, 0.22, 0.26))
	_spawn_civilians(n_civ)
	_spawn_cars(n_car)
	_spawn_birds(n_bird)
	var _nh := 10
	if OS.get_cmdline_user_args().has("--lwlight"):
		_nh = 2

	var _na := 8
	if OS.get_cmdline_user_args().has("--lwlight"):
		_na = 3
	# ٢٩-١٢ (main ١٠:٤٧): الأبطال (١٠ مشاهد glTF ≈ ١٢٠ عقدة) يتولّدوا بعد أول فريم —
	# البناء ميستناهمش. مفيش تقليل: العدد زي ما هو، التوقيت اتأجل.
	_defer_spawn(_nh, _na)

	print("LW_LIFE build civ=", civ_count, " cars=", car_count, " birds=", bird_count,
		" heroes=", hero_count, " hero_fail=", hero_fail,
		" height_fn=", height_fn.is_valid(), " road_fn=", road_fn.is_valid())


# شخصيات حقيقية: نماذج المشروع نفسها (مسجّلة في ASSET-LICENSES) بأنيميشن المشي.
func _defer_spawn(nh: int, na: int) -> void:
	# RefCounted — مفيش get_tree() هنا؛ بنستنى فريمين من شجرة المضيف.
	var tr := root.get_tree()
	if tr == null:
		_spawn_heroes(nh)
		_spawn_animals(na)
		return
	await tr.process_frame
	await tr.process_frame
	var t0 := Time.get_ticks_msec()
	_spawn_heroes(nh)
	_spawn_animals(na)
	print("LW_DEFER heroes=", nh, " animals=", na, " ms=", Time.get_ticks_msec() - t0)


func _spawn_heroes(n: int) -> void:
	for i in n:
		var path: String = hero_paths[i % hero_paths.size()]
		var node: Node3D = _load_gltf_fixed(path)
		if node == null:
			hero_fail += 1
			continue
		root.add_child(node)
		if OS.get_cmdline_user_args().has("--lwdump"):
			_dump_mats(node, path.get_file())
		var p := _pick_point(10.0, 45.0, true)
		node.global_position = p
		var ap := _find_anim(node)
		if OS.get_cmdline_user_args().has("--lwdump") and ap != null:
			var names := []
			for a in ap.get_animation_list():
				names.append(a)
			print("LW_HERO_ANIMS path=", path.get_file(), " clips=", names)
			var tr := 0
			for ch in node.find_children("*", "", true, false):
				if tr < 8:
					print("LW_HERO_TREE ", node.get_path_to(ch), " class=", ch.get_class())
				tr += 1
			print("LW_HERO_TREE total=", tr, " has_Bip01=", node.has_node("Bip01"), " has_Bip01_Skel=", node.has_node("Bip01/Skeleton3D"), " has_Skel=", node.has_node("Skeleton3D"))
			print("LW_ANIM_ROOT ap=", ap.name, " root_node=", ap.root_node, " path_to_ap=", node.get_path_to(ap))
			if ap.has_animation("Walk"):
				var wa: Animation = ap.get_animation("Walk")
				print("LW_ANIM_ROOT tracks=", wa.get_track_count(), " t0=", (wa.track_get_path(0) if wa.get_track_count() > 0 else "none"), " t1=", (wa.track_get_path(1) if wa.get_track_count() > 1 else "none"))
		if ap != null and OS.get_cmdline_user_args().has("--lwnoanim"):
			ap.stop()
		elif ap != null:
			var forced := ""
			for a6 in OS.get_cmdline_user_args():
				if a6.begins_with("--lwclip="):
					forced = a6.substr(9)
			if forced != "":
				hero_walk_clips = [forced]
			for clip in hero_walk_clips:
				if ap.has_animation(clip):
					var cn := _clean_clip(ap, clip)
					ap.get_animation(cn).loop_mode = Animation.LOOP_LINEAR
					ap.play(cn)
					ap.speed_scale = _rng.randf_range(0.9, 1.2)
					break
		hero_nodes.append({"node": node, "target": _pick_point(10.0, 60.0, true),
			"speed": _rng.randf_range(0.9, 1.5)})
		hero_count += 1


# نفس مسار القائمة: الموديل المستورد بيفقد مادته (HERO_TEXCHECK missing)، فبنعيد بناء
# المشهد من الـGLB نفسه بـGLTFDocument — المادة بترجع كاملة. ده اللي بيخلي الميش يبان.
func _load_gltf_fixed(path: String) -> Node3D:
	# ١-١-٢٧: في الحزمة المصدّرة مفيش `.glb` خام — الملفين UAL1/UAL2 مستثنيين في
	# exclude_filter، فـ`append_from_file` كان بيطبع ERROR في كل تشغيل على الجهاز:
	#   Can't open file at path "models/anim/UAL2_Standard.glb"
	# بنسأل الأول: الخام موجود؟ لو لأ، بنروح على المورد المستورد من غير ما نلمس GLTFDocument.
	if FileAccess.file_exists(path):
		var abs_path := ProjectSettings.globalize_path(path)
		var d := GLTFDocument.new()
		var st := GLTFState.new()
		if d.append_from_file(abs_path, st) == OK:
			var n: Node3D = d.generate_scene(st)
			if n != null:
				_fix_skin_paths(n)
				return n
	if ResourceLoader.exists(path):
		var ps: PackedScene = load(path)
		if ps != null:
			return ps.instantiate()
	print("LW_NPC skip path=", path, " raw=", FileAccess.file_exists(path), " res=", ResourceLoader.exists(path))
	return null


# نفس إصلاح القائمة (HERO_MESH_FIX): ميشات بتيجي بـskin=false وskeleton_path فاضي فمش بتترسم.
func _fix_skin_paths(root_node: Node3D) -> void:
	var skels: Array = root_node.find_children("*", "Skeleton3D", true, false)
	if skels.size() == 0:
		return
	var sk: Skeleton3D = skels[0]
	var fixed := 0
	for m in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if String(mi.skeleton) == "":
			mi.skeleton = mi.get_path_to(sk)
			fixed += 1
	print("LW_SKINFIX meshes_fixed=", fixed, " bones=", sk.get_bone_count())


# أنيميشن المشي/الجري في الموديلات دي فيه تراكات position/scale على عضم غير الجذر
# بقيم مقياس مختلف، فبتشد رأس الكتف/الإيد لبره والمجسم بيطلع مسنّن. بنشيل التراكات دي
# ونسيب الدوران (rotation) بس — المشي بيبقى دوران عضم والحركة المكانية كودنا.
func _clean_clip(ap: AnimationPlayer, clip: String) -> String:
	if ap == null or not ap.has_animation(clip):
		return clip
	var src: Animation = ap.get_animation(clip)
	var a2: Animation = src.duplicate(true) as Animation
	var removed := 0
	for i in range(a2.get_track_count() - 1, -1, -1):
		var tp := a2.track_get_type(i)
		var pth := String(a2.track_get_path(i))
		if tp == Animation.TYPE_POSITION_3D or tp == Animation.TYPE_SCALE_3D:
			var is_root := pth.to_lower().contains("hips") or pth.to_lower().contains("root")
			if not is_root:
				a2.remove_track(i)
				removed += 1
	var nm2 := clip + "_LW"
	a2.resource_name = nm2
	var lib: AnimationLibrary = ap.get_animation_library("")
	if lib == null:
		lib = AnimationLibrary.new()
		ap.add_animation_library("", lib)
	lib.add_animation(nm2, a2)
	print("LW_CLIP_FIX clip=", clip, " removed=", removed, " left=", a2.get_track_count())
	return nm2


func rig_report() -> void:
	var ours: Node3D = _load_gltf_fixed(hero_paths[1])
	var ual: Node3D = _load_gltf_fixed("res://models/anim/rifle_idle.res")
	for pair in [["OURS", ours], ["UAL1", ual]]:
		var tag: String = pair[0]
		var nd: Node3D = pair[1]
		if nd == null:
			print("LW_RIG ", tag, " load=FAIL")
			continue
		var skels: Array = nd.find_children("*", "Skeleton3D", true, false)
		if skels.size() == 0:
			print("LW_RIG ", tag, " skeleton=NONE")
			continue
		var sk: Skeleton3D = skels[0]
		var nm: Array = []
		for bi in mini(8, sk.get_bone_count()):
			nm.append(sk.get_bone_name(bi))
		print("LW_RIG ", tag, " bones=", sk.get_bone_count(), " first8=", nm, " skel_path=", nd.get_path_to(sk))
		var aps: Array = nd.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			var ap: AnimationPlayer = aps[0]
			var cl: Array = []
			for a in ap.get_animation_list():
				cl.append(a)
			print("LW_RIG ", tag, " clips=", cl.size(), " names=", cl.slice(0, 8), " root_node=", ap.root_node)
			if ap.get_animation_list().size() > 0:
				var a0: Animation = ap.get_animation(ap.get_animation_list()[0])
				if a0.get_track_count() > 0:
					print("LW_RIG ", tag, " track0=", a0.track_get_path(0))


func _dump_mats(root_node: Node3D, tag: String) -> void:
	for m in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var mat = mi.mesh.surface_get_material(si)
			if mi.get_surface_override_material(si) != null:
				mat = mi.get_surface_override_material(si)
			if mi.material_override != null:
				mat = mi.material_override
			if mat is BaseMaterial3D:
				var bm := mat as BaseMaterial3D
				var at = bm.albedo_texture
				var nt = bm.normal_texture
				print("LW_MATDUMP ", tag, " node=", mi.name, " surf=", si,
					" mat=", bm.resource_name, " albedo=", (at.resource_path if at != null else "NULL"),
					" normal=", (nt.resource_path if nt != null else "NULL"),
					" color=", bm.albedo_color)
			else:
				print("LW_MATDUMP ", tag, " node=", mi.name, " surf=", si, " mat_type=", (mat.get_class() if mat != null else "NULL"))


func _spawn_animals(n: int) -> void:
	for i in n:
		var path: String = ANIMAL_PATHS[i % ANIMAL_PATHS.size()]
		if i == 0:
			path = _camel_path
		var node: Node3D = _load_gltf_fixed(path)
		if node == null:
			continue
		root.add_child(node)
		var p := _pick_point(6.0, 40.0, false)
		node.global_position = p
		# قياس الحجم الحقيقي أول رقم: ارتفاع الميش الأصلي ← معامل التحجيم لارتفاع الكتف
		var native_h := _mesh_height(node)
		var target_h: float = float(ANIMAL_TARGET_H.get(path, 1.0))
		var sc := 1.0
		if native_h > 0.01:
			sc = target_h / native_h
			node.scale = Vector3(sc, sc, sc)
		print("LW_ANIMAL_SIZE path=", path.get_file(), " native_h=", snappedf(native_h, 0.001),
			" target_h=", target_h, " scale=", snappedf(sc, 0.001))
		var ap := _find_anim(node)
		if ap != null:
			for clip in ["Walk", "walk", "Gallop", "Trot"]:
				if ap.has_animation(clip):
					ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
					ap.play(clip)
					ap.speed_scale = _rng.randf_range(0.8, 1.3)
					break
		animals.append({"node": node, "target": _pick_point(6.0, 45.0, false),
			"speed": _rng.randf_range(0.7, 1.8)})
		animal_count += 1


func _update_animals(delta: float) -> void:
	for a in animals:
		var node: Node3D = a["node"]
		if not is_instance_valid(node):
			continue
		var pos := node.global_position
		var tgt: Vector3 = a["target"]
		var to := tgt - pos
		to.y = 0.0
		if to.length() < 1.5:
			a["target"] = _pick_point(6.0, 45.0, false)
			continue
		var dir := to.normalized()
		pos += dir * float(a["speed"]) * delta
		pos.y = _ground(pos.x, pos.z)
		node.global_position = pos
		node.rotation.y = atan2(dir.x, dir.z)


func _mesh_height(n: Node3D) -> float:
	var total := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var ab: AABB = mi.mesh.get_aabb()
		if first:
			total = ab
			first = false
		else:
			total = total.merge(ab)
	if first:
		return 0.0
	return total.size.y


func _find_anim(n: Node) -> AnimationPlayer:
	var stack: Array = [n]
	while stack.size() > 0:
		var c: Node = stack.pop_back()
		if c is AnimationPlayer:
			return c as AnimationPlayer
		for ch in c.get_children():
			stack.append(ch)
	return null


func _update_heroes(delta: float) -> void:
	for h in hero_nodes:
		var node: Node3D = h["node"]
		if not is_instance_valid(node):
			continue
		var pos := node.global_position
		var tgt: Vector3 = h["target"]
		var to := tgt - pos
		to.y = 0.0
		if to.length() < 2.5:
			h["target"] = _pick_point(10.0, 60.0, true)
			continue
		var dir := to.normalized()
		pos += dir * float(h["speed"]) * delta
		pos.y = _ground(pos.x, pos.z)
		node.global_position = pos
		node.rotation.y = atan2(dir.x, dir.z)


func _make_multimesh(nm: String, mesh: Mesh, count: int, col: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = maxi(count, 1)
	mm.mesh = mesh
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = col
	mat.roughness = 0.85
	mmi.material_override = mat
	root.add_child(mmi)
	return mmi


# ---- ميشات بسيطة نصنعها بنفسنا (مش أصول خارجية) ----
func _human_mesh() -> Mesh:
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.7
	cap.radial_segments = 8
	cap.rings = 3
	return cap


func _car_mesh() -> Mesh:
	var b := BoxMesh.new()
	b.size = Vector3(1.9, 1.25, 4.3)
	return b


func _bird_mesh() -> Mesh:
	var p := PrismMesh.new()
	p.size = Vector3(1.1, 0.18, 0.4)
	return p


func _ground(x: float, z: float) -> float:
	if height_fn.is_valid():
		return float(height_fn.call(x, z))
	return 0.0


func _pick_point(rmin: float, rmax: float, want_road: bool) -> Vector3:
	for _i in 24:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(rmin, rmax)
		var p := center + Vector3(cos(a) * r, 0.0, sin(a) * r)
		p.y = _ground(p.x, p.z)
		if not want_road or not road_fn.is_valid() or bool(road_fn.call(p)):
			return p
	return center


# ٢٩-١٢ (main): البلدة فاضية حوالين اللاعب — ٠ ساكن في ٥٠ م. الأغلبية بقت حوالين
# نقطة التركيز (شارع/ساحة اللعب)، والباقي موزّع زي الأول عشان البلد ما تفضاش برّه.
func _spawn_civilians(n: int, focal: Vector3 = Vector3.ZERO) -> void:
	# ٢٩-١٢ (main): توزيع مرجّح بالمباني على كل الشوارع — مش تكديس حوالى نقطة.
	civ.clear()
	civ_count = 0
	for i in n:
		var rp := _pick_weighted()
		var p: Vector3
		var t: Vector3
		if rp.size() == 2:
			p = rp[0]
			t = p + (rp[1] as Vector3) * 12.0
		else:
			p = _pick_point(10.0, 48.0, true)
			t = _pick_point(10.0, 48.0, true)
		civ.append({
			"pos": p, "target": t, "speed": _rng.randf_range(0.9, 1.7),
			"phase": _rng.randf() * TAU,
		})
		civ_count += 1


func _spawn_cars(n: int, focal: Vector3 = Vector3.ZERO) -> void:
	cars.clear()
	car_count = 0
	for i in n:
		var rp := _pick_weighted()
		var p: Vector3
		var t: Vector3
		if rp.size() == 2:
			p = rp[0]
			t = p + (rp[1] as Vector3) * 40.0
		else:
			p = _pick_point(15.0, 55.0, true)
			t = _pick_point(15.0, 55.0, true)
		cars.append({"pos": p, "target": t, "speed": _rng.randf_range(6.0, 12.0)})
		car_count += 1


# ٢٩-١٢: طبقة الحياة = طيور قريبة (١٤–٣٤ م) قدام اللاعب.
# scripts/world/scenery.gd:1338 = طيور بعيدة (٤٦–٧٤ م) للخلفية — ملك الخريطة.
# الاتنين مقصودين (عمق)، والأسماء مختلفة عشان محدش يقرا رقم واحد ويحسبه الاتنين.
func _spawn_birds(n: int) -> void:
	birds.clear()
	for i in n:
		birds.append({
			"ang": _rng.randf() * TAU,
			"radius": _rng.randf_range(35.0, 95.0),
			"alt": _rng.randf_range(14.0, 34.0),
			"speed": _rng.randf_range(0.12, 0.3),
			"phase": _rng.randf() * TAU,
		})
		bird_count += 1


func tick(delta: float, t: float) -> void:
	if root == null:
		return
	_update_civilians(delta, t)
	_update_cars(delta)
	_update_birds(delta, t)
	_update_heroes(delta)
	_update_animals(delta)
	_update_residents(delta)
	var now := Time.get_ticks_msec()
	if now - _last_report_ms >= 5000:
		_last_report_ms = now
		_report("tick")


func _update_civilians(delta: float, t: float) -> void:
	var mm := civ_mm.multimesh
	for i in civ.size():
		var c: Dictionary = civ[i]
		var pos: Vector3 = c["pos"]
		var tgt: Vector3 = c["target"]
		var to := tgt - pos
		to.y = 0.0
		if to.length() < 2.0:
			c["target"] = _pick_point(8.0, 120.0, true)
			to = (c["target"] as Vector3) - pos
			to.y = 0.0
		if to.length() > 0.01:
			var dir := to.normalized()
			var step: float = float(c["speed"]) * delta
			pos += dir * step
			_walked_m += step
			pos.y = _ground(pos.x, pos.z)
			c["pos"] = pos
			var bob: float = sin(t * 7.0 + float(c["phase"])) * 0.05
			var basis := Basis(Vector3.UP, atan2(dir.x, dir.z))
			mm.set_instance_transform(i, Transform3D(basis, pos + Vector3(0.0, 0.9 + bob, 0.0)))
			mm.set_instance_color(i, Color(0.86, 0.78, 0.62).lerp(Color(0.55, 0.42, 0.30), float(i % 5) / 5.0))


func _update_cars(delta: float) -> void:
	var mm := car_mm.multimesh
	for i in cars.size():
		var c: Dictionary = cars[i]
		var pos: Vector3 = c["pos"]
		var tgt: Vector3 = c["target"]
		var to := tgt - pos
		to.y = 0.0
		if to.length() < 4.0:
			c["target"] = _pick_point(20.0, 140.0, true)
			to = (c["target"] as Vector3) - pos
			to.y = 0.0
		if to.length() > 0.01:
			var dir := to.normalized()
			pos += dir * float(c["speed"]) * delta
			pos.y = _ground(pos.x, pos.z)
			c["pos"] = pos
			var basis := Basis(Vector3.UP, atan2(dir.x, dir.z))
			mm.set_instance_transform(i, Transform3D(basis, pos + Vector3(0.0, 0.7, 0.0)))
			mm.set_instance_color(i, Color(0.75, 0.30, 0.22).lerp(Color(0.30, 0.42, 0.55), float(i % 4) / 4.0))


func _update_birds(delta: float, t: float) -> void:
	var mm := bird_mm.multimesh
	for i in birds.size():
		var b: Dictionary = birds[i]
		b["ang"] = float(b["ang"]) + float(b["speed"]) * delta
		var a: float = b["ang"]
		var r: float = b["radius"]
		var pos := center + Vector3(cos(a) * r, float(b["alt"]) + sin(t * 0.8 + float(b["phase"])) * 1.5, sin(a) * r)
		var dir := Vector3(-sin(a), 0.0, cos(a))
		var basis := Basis(Vector3.UP, atan2(dir.x, dir.z))
		mm.set_instance_transform(i, Transform3D(basis, pos))


func _report(tag: String) -> void:
	var avg_speed := 0.0
	for c in civ:
		avg_speed += float(c["speed"])
	if civ.size() > 0:
		avg_speed /= float(civ.size())
	print("LW_LIFE tag=", tag, " civ=", civ_count, " cars=", car_count, " birds=", bird_count,
		" avg_walk_mps=", snappedf(avg_speed, 0.01), " walked_m=", snappedf(_walked_m, 0.1),
		" draw_sets=3 heroes=", hero_count, " animals=", animal_count)


func status() -> Dictionary:
	return {"civ": civ_count, "cars": car_count, "birds": bird_count, "walked_m": _walked_m}


# ═══════════════════════════════════════════════════════════════════════════
# ٢٩-١٢ (main): ٩ سكان حقيقيين (موديلات GLB) على ٩ شوارع مقاسة من
# data/map_masaken_el_salam.json — مش MultiMesh إجرائي.
# ٣ أزياء (King/Spacesuit/Beach) اتشالوا: قرار main إنهم skins للماتش مش سكان.
# الموديل بيتقرا بـGLTFDocument من الملف مباشرة (مش محتاج .godot/imported).
# ═══════════════════════════════════════════════════════════════════════════
const RESIDENT_PLAN := [
	{"model": "res://models/char/quaternius/animated_human.glb", "street": "شارع نهضة مصر"},
	{"model": "res://models/char/quaternius/Casual_2.glb", "street": "شارع الايمان"},
	{"model": "res://models/char/quaternius/Punk.glb", "street": "شارع مدرسه الحديدى"},
	{"model": "res://models/char/quaternius/Worker.glb", "street": "شارع الحديد و النادى"},
	{"model": "res://models/char/quaternius/Casual_Hoodie.glb", "street": "شارع مدرسه بن خلدون"},
	{"model": "res://models/char/quaternius/Farmer.glb", "street": "شارع الصباح"},
	{"model": "res://models/char/quaternius/Adventurer.glb", "street": "شارع اسوان"},
	{"model": "res://models/char/quaternius/Swat.glb", "street": "شارع الشهيد النقيب علي معوض"},
	{"model": "res://models/char/quaternius/Suit.glb", "street": "شارع مساكن ناصر"},
]
var residents: Array = []
var _res_root: Node3D = null
var _street_roads: Array = []
var _town_center := Vector2.ZERO
var _res_from_street := 0
var _res_skipped := 0


# ٢٩-١٢ (main): الموضع بيتحدد من اسم الشارع وقت البناء — مفيش إحداثيات مكتوبة.
func _street_point(street: String) -> Dictionary:
	if _street_roads.is_empty():
		var _path := "res://data/map_masaken_el_salam.json"
		var f := FileAccess.open(_path, FileAccess.READ)
		if f == null:
			print("STREET_INDEX fail=open")
			return {}
		var data = JSON.parse_string(f.get_as_text())
		f.close()
		if data == null or not (data is Dictionary):
			print("STREET_INDEX fail=parse")
			return {}
		for r in (data.get("roads", []) as Array):
			var nm: Variant = r.get("name", "")
			if not (nm is String):
				continue
			var n: String = nm
			if n == "":
				continue
			var pts: Array = r.get("pts", [])
			if pts.size() < 3:
				continue
			var w := 6.0
			var wv: Variant = r.get("width_m", 0.0)
			if wv is float or wv is int:
				w = float(wv)
			_street_roads.append({"name": n, "pts": pts, "w": w})
		var mnx := INF
		var mxx := -INF
		var mnz := INF
		var mxz := -INF
		for r4 in _street_roads:
			for p4 in (r4["pts"] as Array):
				mnx = minf(mnx, float(p4[0]))
				mxx = maxf(mxx, float(p4[0]))
				mnz = minf(mnz, float(p4[1]))
				mxz = maxf(mxz, float(p4[1]))
		_town_center = Vector2((mnx + mxx) * 0.5, (mnz + mxz) * 0.5)
		print("STREET_INDEX roads_named=", _street_roads.size(),
			" town_center=", _town_center.snapped(Vector2(0.1, 0.1)),
			" extent_x=", snappedf(mxx - mnx, 0.1), " extent_z=", snappedf(mxz - mnz, 0.1))
	# ٢٩-١٢ (main): أقرب طريق بالاسم ده لمركز البلدة — مش أطول طريق.
	# المركز = وسط مدى كل نقاط الطرق في نفس الملف، مش إحداثي مكتوب.
	var best: Dictionary = {}
	var best_d := INF
	for r3 in _street_roads:
		var nm3: String = r3["name"]
		if nm3 != street:
			continue
		var pts3: Array = r3["pts"]
		if pts3.size() < 3:
			continue
		var mi := int(pts3.size() / 2)
		var d3 := Vector2(float(pts3[mi][0]) - _town_center.x, float(pts3[mi][1]) - _town_center.y).length()
		if d3 < best_d:
			best_d = d3
			best = r3
	if best.is_empty():
		return {}
	var pts2: Array = best["pts"]
	var i := int(pts2.size() / 2)
	var a: Array = pts2[i - 1]
	var b: Array = pts2[i + 1]
	var cx := float(pts2[i][0])
	var cz := float(pts2[i][1])
	var dx := float(b[0]) - float(a[0])
	var dz := float(b[1]) - float(a[1])
	var dl := sqrt(dx * dx + dz * dz)
	if dl < 0.001:
		dx = 1.0
		dz = 0.0
		dl = 1.0
	dx /= dl
	dz /= dl
	var w2: float = best["w"]
	if w2 <= 0.0:
		w2 = 6.0
	var off := w2 * 0.5 + 1.2
	var sx := cx + dz * off
	var sz := cz - dx * off
	var sy := 0.0
	if height_fn.is_valid():
		sy = float(height_fn.call(sx, sz))
	return {"x": sx, "y": sy, "z": sz, "dx": dx, "dz": dz, "w": w2, "road_pts": pts2.size()}


func place_residents() -> void:
	if _res_root == null:
		_res_root = Node3D.new()
		_res_root.name = "LW_Residents"
		W.add_child(_res_root)
	for e in RESIDENT_PLAN:
		var path: String = String(e["model"])
		if not FileAccess.file_exists(path):
			print("RESIDENT MISSING file=", path)
			continue
		var scn: Node3D = _load_gltf_fixed(path)
		if scn == null:
			print("RESIDENT FAIL load=", path)
			continue
		var holder := Node3D.new()
		holder.name = "Res_" + path.get_file().get_basename()
		holder.add_child(scn)
		# القياس لازم يشمل الترانسفورم المطبوخ في الـGLB: موديلات Quaternius جذرها
		# بمقياس ~٤٠٠ والـAABB المحلي ٤٫٥ مم. من غير كده المقياس بيطلع ٣٩٥ والشخصية ٧٢٠ متر.
		var box := AABB()
		var first := true
		for mi in holder.find_children("*", "MeshInstance3D", true, false):
			var mm := mi as MeshInstance3D
			if mm == null or mm.mesh == null:
				continue
			var xf := Transform3D.IDENTITY
			var nn: Node = mm
			while nn != null and nn != holder:
				if nn is Node3D:
					xf = (nn as Node3D).transform * xf
				nn = nn.get_parent()
			var b: AABB = xf * mm.get_aabb()
			box = b if first else box.merge(b)
			first = false
		var sc := 1.0
		if not first and box.size.y > 0.0001:
			sc = 1.8 / box.size.y
		var stv: Variant = e["street"]
		var st: String = stv
		var sp := _street_point(st)
		if sp.is_empty():
			print("RESIDENT skip name=", st, " reason=street_missing")
			_res_skipped += 1
			continue
		var gx := float(sp["x"])
		var gz := float(sp["z"])
		var gy := float(sp["y"])
		_res_from_street += 1
		holder.scale = Vector3(sc, sc, sc)
		holder.position = Vector3(gx, gy - box.position.y * sc, gz)
		_res_root.add_child(holder)
		# ٢٩-١٢ (main ١١:٢٤): القياس القديم كان (gy - box.position.y*sc) + box.position.y*sc
		# = بيلغي نفسه وبيرجع ground_y — فحص مستحيل يفشل. القياس بقى أدنى نقطة فعلية
		# في الفضاء العالمي من AABB كل شبكة تحت الـholder.
		var feet := _world_min_y(holder)
		residents.append({"node": holder, "street": String(e["street"]),
			"anchor": Vector3(gx, gy, gz), "pos": Vector3(gx, gy, gz),
			"dir": Vector3(float(sp["dx"]), 0.0, float(sp["dz"])).normalized(),
			"t": _rng.randf(), "speed": _rng.randf_range(0.85, 1.15),
			"holder_dy": box.position.y * sc})
		print("RESIDENT name=", holder.name, " street=", st, " road_pts=", int(sp["road_pts"]),
			" width_m=", snappedf(float(sp["w"]), 0.1),
			" x=", snappedf(gx, 0.1), " y=", snappedf(gy, 0.1), " z=", snappedf(gz, 0.1),
			" scale=", snappedf(sc, 0.001), " h_m=", snappedf(box.size.y * sc, 0.01),
			" ground_y=", snappedf(gy, 0.01), " holder_y=", snappedf(gy - box.position.y * sc, 0.01),
			" world_feet_y=", snappedf(feet, 0.01), " feet_err=", snappedf(feet - gy, 0.01),
			" feet_ok=", (absf(feet - gy) <= 0.05))
		# اختبار سلبي (شرط التشغيل: --feetneg): نرفع الـholder ٥ م ونعيد القياس.
		# الفحص لازم يقول FAIL — ولو قال OK يبقى الفحص نفسه مكسور.
		if not _feetneg_done and OS.get_cmdline_user_args().has("--feetneg"):
			_feetneg_done = true
			var lift := 5.0
			holder.position.y += lift
			var feet_up := _world_min_y(holder)
			var old_expr := (gy - box.position.y * sc) + box.position.y * sc
			print("FEET_NEG lift_m=", snappedf(lift, 0.01),
				" feet_before=", snappedf(feet, 0.01), " feet_after=", snappedf(feet_up, 0.01),
				" delta=", snappedf(feet_up - feet, 0.01),
				" new_check=", ("FAIL" if absf(feet_up - gy) > 0.05 else "OK"),
				" old_check=", ("FAIL" if absf(old_expr - gy) > 0.05 else "OK"),
				" expected=new:FAIL old:OK")
			holder.position.y -= lift
	print("RESIDENTS total=", RESIDENT_PLAN.size(), " resolved=", residents.size(),
		" from_street=", _res_from_street, " hardcoded=0", " skipped=", _res_skipped)


# أدنى نقطة في الفضاء العالمي لكل الشبكات تحت الجذر — القياس اللي بيشهد على وقوف الشخصية.
func _world_min_y(root: Node3D) -> float:
	var lo := INF
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		if mm == null or mm.mesh == null:
			continue
		var gt := mm.global_transform
		var b: AABB = mm.get_aabb()
		for i in 8:
			var corner := b.position + Vector3(
				b.size.x * float(i & 1), b.size.y * float((i >> 1) & 1), b.size.z * float((i >> 2) & 1))
			lo = minf(lo, (gt * corner).y)
	return lo if lo != INF else NAN


# ٢٩-١٢ (main): الـ٩ سكان بيمشوا على مسارهم — ذهاب وعودة ٦ متر على محور شارعهم.
# الاتجاه من data/map_masaken_el_salam.json (في lw_world)، والرجلين بتتبع الأرض كل فريم.
func _update_residents(delta: float) -> void:
	if residents.size() == 0:
		return
	for r in residents:
		var d: Vector3 = r.get("dir", Vector3.ZERO)
		if d == Vector3.ZERO:
			continue
		var t: float = float(r["t"]) + delta * float(r["speed"]) / 6.0
		r["t"] = t
		var a: Vector3 = r["anchor"]
		var off := sin(t * TAU) * 6.0
		var p := a + d * off
		if height_fn.is_valid():
			p.y = float(height_fn.call(p.x, p.z))
		var node: Node3D = r["node"]
		if node != null and is_instance_valid(node):
			node.global_position = Vector3(p.x, p.y - float(r.get("holder_dy", 0.0)), p.z)
			node.rotation.y = atan2(d.x, d.z) if cos(t * TAU) >= 0.0 else atan2(-d.x, -d.z)
		r["pos"] = p


func residents_moving() -> int:
	var n := 0
	for r in residents:
		if r.get("dir", Vector3.ZERO) != Vector3.ZERO:
			n += 1
	return n
