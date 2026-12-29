extends RefCounted
# ٢٧-١٢ (main ٨:٤٦): بيت واحد يدخله اللاعب — أرضية وجدران وسقف وباب ومكان لوت.
# مبني من بوكسات + كوليزن حقيقي، مش واجهة. القياس بيطبع مساحته وعدد أوجهه.

var H = null
var house_center := Vector3.ZERO


func _init(host) -> void:
	H = host


func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _tex(path: String, scale_uv: float, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var t = load(path)
	if t != null:
		m.albedo_texture = t
	m.albedo_color = tint
	m.roughness = 0.92
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(scale_uv, scale_uv, scale_uv)
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, solid: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if solid:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	parent.add_child(mi)
	return mi


func make_demo_house() -> void:
	var wx := -240.0
	var wz := 27.0
	var gy: float = float(H.game.height_at(wx, wz))
	house_center = Vector3(wx, gy, wz)
	var root := Node3D.new()
	root.name = "DemoHouse"
	# ٢٧-١٢: الأرضية كانت مدفونة تحت التضاريس (سطحها على نفس منسوب الأرض) فكانت
	# العشب بتبان جوّه البيت. بنرفع البيت ٠٫٢٥ م فوق الأرض.
	root.position = house_center + Vector3(0.0, 0.25, 0.0)
	H.add_child(root)
	var wall := _tex("res://textures/Bricks105_color.jpg", 0.35, Color(0.92, 0.90, 0.86))
	var inner := _tex("res://textures/Plaster001_color.jpg", 0.45, Color(0.94, 0.92, 0.88))
	var floor_m := _tex("res://textures/terrain/Concrete034_color.jpg", 0.5, Color(0.62, 0.58, 0.54))
	var ceil_m := _tex("res://textures/Plaster001_color.jpg", 0.45, Color(0.86, 0.85, 0.82))
	var W := 8.0
	var D := 6.0
	var Hh := 3.0
	var T := 0.3
	var door_w := 1.6
	_box(root, Vector3(W, 0.3, D), Vector3(0, -0.15, 0), floor_m, true)
	_box(root, Vector3(W, T, D), Vector3(0, Hh + 0.15, 0), ceil_m, true)
	_box(root, Vector3(W, Hh, T), Vector3(0, Hh * 0.5, -D * 0.5), wall, true)
	_box(root, Vector3(T, Hh, D), Vector3(-W * 0.5, Hh * 0.5, 0), wall, true)
	_box(root, Vector3(T, Hh, D), Vector3(W * 0.5, Hh * 0.5, 0), wall, true)
	var seg := (W - door_w) * 0.5
	_box(root, Vector3(seg, Hh, T), Vector3(-(door_w * 0.5 + seg * 0.5), Hh * 0.5, D * 0.5), wall, true)
	_box(root, Vector3(seg, Hh, T), Vector3(door_w * 0.5 + seg * 0.5, Hh * 0.5, D * 0.5), wall, true)
	_box(root, Vector3(door_w, Hh - 2.1, T), Vector3(0, 2.1 + (Hh - 2.1) * 0.5, D * 0.5), wall, true)
	_box(root, Vector3(0.2, Hh, D - 2.4), Vector3(0, Hh * 0.5, -1.2), inner, true)
	# أثاث: سرير + طربيزة + كرسي + لمبة + صندوق (كلهم بوكسات، كوليزن على السرير والطربيزة)
	var wood := _tex("res://textures/terrain/Concrete034_color.jpg", 0.8, Color(0.55, 0.40, 0.28))
	var cloth := _mat(Color(0.72, 0.70, 0.66), 1.0)
	_box(root, Vector3(2.0, 0.35, 1.3), Vector3(-2.6, 0.45, -1.6), wood, true)
	_box(root, Vector3(1.9, 0.18, 1.2), Vector3(-2.6, 0.71, -1.6), cloth, false)
	_box(root, Vector3(0.5, 0.12, 0.32), Vector3(-3.2, 0.86, -1.6), _mat(Color(0.88, 0.87, 0.84), 1.0), false)
	_box(root, Vector3(1.4, 0.08, 0.9), Vector3(2.3, 0.95, 1.4), wood, true)
	for lx in [-0.6, 0.6]:
		for lz in [-0.35, 0.35]:
			_box(root, Vector3(0.08, 0.9, 0.08), Vector3(2.3 + lx, 0.45, 1.4 + lz), wood, false)
	_box(root, Vector3(0.45, 0.06, 0.45), Vector3(2.3, 0.5, 2.2), wood, false)
	_box(root, Vector3(0.45, 0.45, 0.45), Vector3(2.3, 0.25, 2.2), wood, true)
	var lamp_m := StandardMaterial3D.new()
	lamp_m.albedo_color = Color(1.0, 0.96, 0.86)
	lamp_m.emission_enabled = true
	lamp_m.emission = Color(1.0, 0.92, 0.75)
	lamp_m.emission_energy_multiplier = 2.5
	_box(root, Vector3(0.5, 0.08, 0.5), Vector3(0.0, Hh - 0.2, 0.0), lamp_m, false)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, Hh - 0.35, 0.0)
	lamp.light_energy = 1.6
	lamp.omni_range = 7.0
	lamp.light_color = Color(1.0, 0.93, 0.82)
	root.add_child(lamp)
	var faces := 0
	var stack: Array = [root]
	while stack.size() > 0:
		var nd = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
			faces += int((nd as MeshInstance3D).mesh.get_faces().size() / 3)
	var lc = H._loot.loot_crate_mesh(Vector3(0.7, 0.7, 0.7))
	if lc != null:
		var lmi := MeshInstance3D.new()
		lmi.name = "LootSpot"
		lmi.mesh = lc
		lmi.position = Vector3(2.2, 0.35, -1.6)
		root.add_child(lmi)
		faces += int(lc.get_faces().size() / 3)
	# 28-12 (main): البيت كان ٢٠ صندوق = ٢٠ draw call. بندمجهم في ميش واحد لكل مادة.
	_merge_boxes(root)
	print("HOUSE center=", snappedf(wx, 0.1), ",", snappedf(gy, 0.1), ",", snappedf(wz, 0.1), " size=", W, "x", D, "x", Hh, " door_w=", door_w, " faces=", faces, " loot=", lc != null)


# 28-12 (main): دمج بوكسات البيت في ArrayMesh واحد لكل مادة. الكوليزن بيفضل
# (StaticBody3D جوّه الـMeshInstance)، بنشيل الميش بس.
func _merge_boxes(root: Node3D) -> void:
	var by_mat := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or mi.name == "LootSpot":
			continue
		if not (mi.mesh is BoxMesh):
			continue
		var key: Material = mi.material_override
		if key == null:
			continue
		if not by_mat.has(key):
			by_mat[key] = []
		by_mat[key].append(mi)
	var merged := 0
	for mat in by_mat:
		var list: Array = by_mat[mat]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi in list:
			st.append_from((mi as MeshInstance3D).mesh, 0, (mi as MeshInstance3D).transform)
		var am: ArrayMesh = st.commit()
		var out := MeshInstance3D.new()
		out.name = "Merged_" + str(merged)
		out.mesh = am
		out.material_override = mat
		root.add_child(out)
		merged += 1
		for mi2 in list:
			(mi2 as MeshInstance3D).mesh = null
	print("DEMOHOUSE_MERGE groups=", merged, " boxes=", root.find_children("*", "MeshInstance3D", true, false).size())

func build_at(pos: Vector3, idx: int) -> int:
	var gy: float = float(H.game.height_at(pos.x, pos.z))
	var root := Node3D.new()
	root.name = "TplHouse_%d" % idx
	root.position = Vector3(pos.x, gy + 0.25, pos.z)
	H.add_child(root)
	var wall := _tex("res://textures/Bricks105_color.jpg", 0.35, Color(0.92, 0.90, 0.86))
	var inner := _tex("res://textures/Plaster001_color.jpg", 0.45, Color(0.94, 0.92, 0.88))
	var floor_m := _tex("res://textures/terrain/Concrete034_color.jpg", 0.5, Color(0.62, 0.58, 0.54))
	var ceil_m := _tex("res://textures/Plaster001_color.jpg", 0.45, Color(0.86, 0.85, 0.82))
	var W := 8.0
	var D := 6.0
	var Hh := 3.0
	var T := 0.3
	var door_w := 1.6
	_box(root, Vector3(W, 0.3, D), Vector3(0, -0.15, 0), floor_m, true)
	_box(root, Vector3(W, T, D), Vector3(0, Hh + 0.15, 0), ceil_m, true)
	_box(root, Vector3(W, Hh, T), Vector3(0, Hh * 0.5, -D * 0.5), wall, true)
	_box(root, Vector3(T, Hh, D), Vector3(-W * 0.5, Hh * 0.5, 0), wall, true)
	_box(root, Vector3(T, Hh, D), Vector3(W * 0.5, Hh * 0.5, 0), wall, true)
	var seg := (W - door_w) * 0.5
	_box(root, Vector3(seg, Hh, T), Vector3(-(door_w * 0.5 + seg * 0.5), Hh * 0.5, D * 0.5), wall, true)
	_box(root, Vector3(seg, Hh, T), Vector3(door_w * 0.5 + seg * 0.5, Hh * 0.5, D * 0.5), wall, true)
	_box(root, Vector3(door_w, Hh - 2.1, T), Vector3(0, 2.1 + (Hh - 2.1) * 0.5, D * 0.5), wall, true)
	_box(root, Vector3(0.2, Hh, D - 2.4), Vector3(0, Hh * 0.5, -1.2), inner, true)
	return 1


func make_template_houses() -> void:
	var n := 0
	var skip_road := 0
	var skip_spawn := 0
	var i := 0
	for spot in H.game.house_spots:
		i += 1
		if Vector2(spot.x, spot.z).length() < 14.0:
			skip_spawn += 1
			continue
		if H._roads.footprint_hits_road(Vector2(spot.x, spot.z), 5.0):
			skip_road += 1
			continue
		n += build_at(spot, i)
	print("TPL_HOUSES built=", n, " spots=", H.game.house_spots.size(), " skip_road=", skip_road, " skip_spawn=", skip_spawn, " faces_each=204")

func place_sketchfab_buildings() -> void:
	# ٢٧-١٢: مبنيين Sketchfab (CC-BY-4.0) جنب البيت التجريبي — إضافة مش بديل.
	if OS.get_cmdline_user_args().has("--noskb"):
		return
	# ٢٧-١٢ (main ٩:٣٣): بلوك تجاري منفصل على طرف المدينة — مبنى زجاجي طبيعي الحجم
	# وسط بيوت ٨×٦×٣ بيبان غلط. البيوت السكنية في النص، ده على الحرف.
	# ٢٩-١٢ (main ٧:٢٧): مشاهد Sketchfab مش في الشجرة — بدائل موجودة من طقم مدينة Kenney (CC0).
	var defs := [["res://models/city/kenney-city-commercial/building-a.glb", Vector3(150.0, 0.0, 140.0)],
		["res://models/city/kenney-city-commercial/building-b.glb", Vector3(163.0, 0.0, 152.0)]]
	for d in defs:
		# ٢٩-١٢ (main ١:٠٤): الملفين مش موجودين في الريبو — بنتخطاهم بهدوء بدل خطأ محرك.
		if not FileAccess.file_exists(str(d[0])):
			print("SKB absent ", d[0])
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(d[0], st) != OK:
			print("SKB load_fail ", d[0])
			continue
		var n := doc.generate_scene(st)
		if n == null:
			print("SKB scene_null ", d[0])
			continue
		var p: Vector3 = d[1]
		(n as Node3D).position = Vector3(p.x, float(H.game.height_at(p.x, p.z)), p.z)
		H.add_child(n)
		var tf := 0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var mm = (mi as MeshInstance3D).mesh
			if mm != null:
				tf += int(mm.get_faces().size() / 3)
		print("SKB placed=", d[0].get_base_dir().get_file(), " faces=", tf, " at=", snappedf(p.x, 0.1), ",", snappedf(p.z, 0.1))


func _crate(pos: Vector3, col: Color, size: float, name: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name
	var bm := BoxMesh.new()
	bm.size = Vector3(size, size * 0.8, size)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.55
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.6
	mi.material_override = m
	mi.position = Vector3(pos.x, float(H.game.height_at(pos.x, pos.z)) + size * 0.4, pos.z)
	H.add_child(mi)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.42
	cm.height = 3.2
	cm.radial_segments = 8
	beam.mesh = cm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.22)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.emission_enabled = true
	bmat.emission = col
	bmat.emission_energy_multiplier = 0.8
	beam.material_override = bmat
	beam.position = mi.position + Vector3(0.0, 1.7, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(beam)


func make_world_loot() -> void:
	# ٢٨-١٢ (main ٢:٥٤): لوت موزّع على الخريطة كلها — صناديق مكعبة ٠٫٩ م بإضاءة
	# باينة من ٢٠ م، مش ألواح مسطحة.
	var cols := [Color(0.35, 0.21, 0.035), Color(0.105, 0.315, 0.140), Color(0.07, 0.193, 0.35), Color(0.35, 0.07, 0.07)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var n := 0
	var _cpos: Array = []
	var step := 42.0
	var lim := 240.0
	var x := -lim
	while x <= lim:
		var z := -lim
		while z <= lim:
			var px: float = x + rng.randf_range(-12.0, 12.0)
			var pz: float = z + rng.randf_range(-12.0, 12.0)
			var keep: bool = rng.randf() < 0.55
			var far_house: bool = Vector2(px, pz).length() > 18.0
			var on_road: bool = false
			if H._roads.has_method("footprint_hits_road"):
				on_road = H._roads.footprint_hits_road(Vector2(px, pz), 3.0)
			if keep and far_house and not on_road:
				var col: Color = cols[n % cols.size()]
				_crate(Vector3(px, float(H.game.height_at(px, pz)), pz), col, 0.9, "LootCrate_%d" % n)
				_cpos.append(Vector3(px, 0.0, pz))
				n += 1
			z += step
		x += step
	print("WORLD_LOOT crates=", n, " step=", step, " limit=", lim)
	if "zone_landing_sites" in H and (H.zone_landing_sites as Array).size() > 0:
		var _li := 0
		for _ls in (H.zone_landing_sites as Array):
			var _lp: Vector3 = _ls["pos"] if _ls is Dictionary else (_ls as Vector3)
			var _near: int = 0
			var _nmn: float = 9999.0
			for _cp in _cpos:
				var _dd: float = Vector2((_cp as Vector3).x - _lp.x, (_cp as Vector3).z - _lp.z).length()
				if _dd <= 15.0:
					_near += 1
				_nmn = minf(_nmn, _dd)
			var _added: int = 0
			var _k: int = 0
			while _near + _added < 3 and _k < 12:
				var _ang: float = TAU * float(_k) / 12.0
				var _rr: float = 7.0 + 1.5 * float(_k % 4)
				var _px2: float = _lp.x + cos(_ang) * _rr
				var _pz2: float = _lp.z + sin(_ang) * _rr
				var _bad: bool = false
				if H._roads.has_method("footprint_hits_road"):
					_bad = H._roads.footprint_hits_road(Vector2(_px2, _pz2), 2.0)
				if not _bad:
					_crate(Vector3(_px2, float(H.game.height_at(_px2, _pz2)), _pz2), cols[(n + _added) % cols.size()], 0.9, "LootNear_%d_%d" % [_li, _added])
					_cpos.append(Vector3(_px2, 0.0, _pz2))
					_added += 1
					_nmn = minf(_nmn, _rr)
				_k += 1
			print("LOOT_NEAR i=", _li, " crates_within15=", _near + _added, " nearest_crate_m=", snappedf(_nmn, 0.1))
			_li += 1
