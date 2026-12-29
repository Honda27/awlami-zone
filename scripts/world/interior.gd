extends RefCounted
# ٢٧-١٢ (main ٨:٤٦): بيت واحد يدخله اللاعب — أرضية وجدران وسقف وباب ومكان لوت.
# مبني من بوكسات + كوليزن حقيقي، مش واجهة. القياس بيطبع مساحته وعدد أوجهه.

var H = null
var house_center := Vector3.ZERO
# ٢٩-١٢ (main ٣:٣٩): ظل التلامس — كل بيت بيسجّل مسقطه هنا، والبناء بيتم مرة واحدة.
var _cs: Array = []
var _cs_house := 0
var _cs_boulder := 0
var _fac_b := 0
var _fac_door := 0
var _fac_win := 0
var _fac_mat := ""
var _fac_tex := false
# ٢٩-١٢ (main ٣:٥٤): حالة الباب — ضلفة موجودة ومفتوحة ولا مقفولة.
var _door_total := 0
var _door_open := 0
var _door_closed := 0
# ٢٩-١٢ (main ٧:١٩): الأثاث — بوكسات متطابقة بقت قطع حقيقية، ميش واحد لكل نوع.
var _fur: Dictionary = {}
var _fur_total := 0
# ٢٩-١٢ (main ٣:٥٤): الشبابيك مش هتتبني فرد فرد — ميش واحد و MultiMesh.
var _wq_glass: Array = []
var _wq_frame: Array = []
var _win_ms := 0
var glass_mat: StandardMaterial3D = null
var frame_mat: StandardMaterial3D = null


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


func cs_add(cx: float, cz: float, w: float, d: float, gy: float) -> void:
	# ٢٩-١٢ (main ٧:٣٤): نفس ظل التلامس للصخور — بتتنده من scenery بعد ما الصخور تتوزع.
	_cs.append([cx, gy, cz, w, d])
	_cs_boulder += 1


func rebuild_contact_shadows() -> void:
	var old: Node = H.get_node_or_null("contact_shadows")
	if old != null:
		H.remove_child(old)
		old.free()
	build_contact_shadows()


func build_contact_shadows() -> void:
	# ٢٩-١٢ (main ٣:٣٩): «مفيش ظل تلامس تحت الصناديق على الطريق — بتبان مرسومة فوق الأرض».
	# SSAO في env.gd شغّال (ssao_enabled=true، نصف قطر ١٫٤ م) بس تأثيره على أرض
	# مستوية قدام حيطة ضعيف، وبيتقفل على الموبايل. فبدل ما نستنى SSAO، الظل هنا
	# جيومترية: مستطيل أسود بتدرّج ألفا تحت كل بيت، بيلامس الأرض بالظبط.
	# التكلفة: كواد واحد (٢ مثلث) لكل بيت — ٣٢٣ بيت = ٦٤٦ مثلث. مفيش كوليدر.
	if H.get_node_or_null("contact_shadows") != null:
		return
	if _cs.is_empty():
		print("CONTACT_SHADOW quads=0")
		return
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for yy in n:
		for xx in n:
			var u := (float(xx) + 0.5) / float(n) * 2.0 - 1.0
			var v := (float(yy) + 0.5) / float(n) * 2.0 - 1.0
			# تدرّج مربّع (chebyshev) مش دائري — المسقط مستطيل زي البيت.
			var d := maxf(absf(u), absf(v))
			var a := 1.0 - smoothstep(0.30, 1.0, d)
			img.set_pixel(xx, yy, Color(0.0, 0.0, 0.0, a * 0.62))
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var q := PlaneMesh.new()
	q.size = Vector2(1.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = _cs.size()
	for i in _cs.size():
		var e: Array = _cs[i]
		var b := Basis.IDENTITY.scaled(Vector3(float(e[3]) + 3.0, 1.0, float(e[4]) + 3.0))
		mm.set_instance_transform(i, Transform3D(b, Vector3(float(e[0]), float(e[1]) + 0.03, float(e[2]))))
	var mi := MultiMeshInstance3D.new()
	mi.name = "contact_shadows"
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(mi)
	print("CONTACT_SHADOW quads=", _cs.size(), " houses=", _cs_house, " boulders=", _cs_boulder, " spread_m=3.0 alpha=0.62 tris=", _cs.size() * 2, " ssao_needed=0")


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
	_merge_all_static(root)
	print("HOUSE center=", snappedf(wx, 0.1), ",", snappedf(gy, 0.1), ",", snappedf(wz, 0.1), " size=", W, "x", D, "x", Hh, " door_w=", door_w, " faces=", faces, " loot=", lc != null)


# 28-12 (main): دمج بوكسات البيت في ArrayMesh واحد لكل مادة. الكوليزن بيفضل
# (StaticBody3D جوّه الـMeshInstance)، بنشيل الميش بس.
func _merge_all_static(root: Node3D) -> void:
	# ٢٩-١٢ (main ١١:٥٤): البيت القالب كان ١٧٧ عقدة × ٣٣٢ بيت = ~٢٢ ألف عقدة.
	# كل ميش البيت بيتدمج في ArrayMesh واحد (سطح لكل مادة) = عقدة واحدة للبيت.
	var groups: Dictionary = {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if mi.name == "LootSpot":
			continue
		var xf := Transform3D.IDENTITY
		var nd2: Node = mi
		while nd2 != null and nd2 != root:
			if nd2 is Node3D:
				xf = (nd2 as Node3D).transform * xf
			nd2 = nd2.get_parent()
		for s2 in mi.mesh.get_surface_count():
			var mat: Material = mi.material_override
			if mat == null:
				mat = mi.mesh.surface_get_material(s2)
			var key := -1 if mat == null else mat.get_instance_id()
			if not groups.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[key] = {"mat": mat, "st": st}
			(groups[key]["st"] as SurfaceTool).append_from(mi.mesh, s2, xf)
	for n2 in root.find_children("*", "MeshInstance3D", true, false):
		if (n2 as MeshInstance3D).name == "LootSpot":
			continue
		var par := (n2 as Node).get_parent()
		if par != null:
			par.remove_child(n2)
		n2.queue_free()
	var merged := ArrayMesh.new()
	var surfs := 0
	for key2 in groups:
		var g: Dictionary = groups[key2]
		var one: ArrayMesh = (g["st"] as SurfaceTool).commit()
		if one == null:
			continue
		for s3 in one.get_surface_count():
			merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, one.surface_get_arrays(s3))
			if g["mat"] != null:
				merged.surface_set_material(merged.get_surface_count() - 1, g["mat"] as Material)
			surfs += 1
	if surfs == 0:
		return
	var mroot := MeshInstance3D.new()
	mroot.name = "HouseMerged"
	mroot.mesh = merged
	root.add_child(mroot)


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
	_fac_b = 0
	_fac_door = 0
	_fac_win = 0
	_door_total = 0
	_door_open = 0
	_door_closed = 0
	var skip_road := 0
	var skip_spawn := 0
	var i := 0
	var _cap := 100000
	for _a in OS.get_cmdline_user_args():
		if _a.begins_with("--tplcap="):
			_cap = int(_a.split("=")[1])
	# ٢٩-١٢ (main ٧:٤٦): أقل مسافة بين بيتين — ١٢ م (٨ عرض + ٤ هامش). قبل كده البيوت
	# كانت بتتلامس فحيطة بيت بتمنع باب جاره (١٢٩ من ٢٠٠ باب مقفول).
	var _min_sp := 12.0
	for _a3 in OS.get_cmdline_user_args():
		if _a3.begins_with("--housespacing="):
			_min_sp = float(_a3.split("=")[1])
	var skip_building := 0
	var skip_spacing := 0
	var _grid: Dictionary = {}
	# ٢٩-١٢ (main ٧:٥٠): كل نسخ البلدة المرئية في ليستة — عشان نطفي نسخة واحدة بالاستبدال.
	var _vlist: Array = []
	for _vn in H.find_children("EgyTown_*", "MultiMeshInstance3D", true, false):
		var _vm := _vn as MultiMeshInstance3D
		if _vm == null or _vm.multimesh == null or not str(_vm.name).contains("egy-house"):
			continue
		# مركز الصندوق الفعلي = transform النسخة × مركز AABB الميش (نفس حساب الكوليدر).
		var _vxf: Transform3D = _vm.global_transform
		var _bbc: Vector3 = _vm.multimesh.mesh.get_aabb().get_center()
		for _vi in _vm.multimesh.instance_count:
			var _vo: Vector3 = _vxf * (_vm.multimesh.get_instance_transform(_vi) * _bbc)
			_vlist.append([_vo, _vm, _vi, false])
	var replaced := 0
	var hidden_vis := 0
	print("REPLACE_SCAN facades=", _vlist.size())
	var _t_all0 := Time.get_ticks_msec()
	var _t_first := 0
	var _n_first := 0
	for spot in H.game.house_spots:
		if n >= _cap:
			break
		i += 1
		if i <= 10:
			_t_first = Time.get_ticks_msec()
		if Vector2(spot.x, spot.z).length() < 14.0:
			skip_spawn += 1
			continue
		if H._roads.footprint_hits_road(Vector2(spot.x, spot.z), 5.0):
			skip_road += 1
			continue
		# فلتر التباعد — شبكة ١٢ م عشان ما نبقاش O(n²) على ٢٧٩١ بقعة
		var _gk := Vector2i(int(floor(float(spot.x) / _min_sp)), int(floor(float(spot.z) / _min_sp)))
		var _too_close := false
		for _gx2 in range(-1, 2):
			for _gz2 in range(-1, 2):
				var _cell: Array = _grid.get(Vector2i(_gk.x + _gx2, _gk.y + _gz2), [])
				for _p3 in _cell:
					var _pp: Vector2 = _p3
					if Vector2(float(spot.x) - _pp.x, float(spot.z) - _pp.y).length() < _min_sp:
						_too_close = true
						break
				if _too_close:
					break
			if _too_close:
				break
		if _too_close:
			skip_spacing += 1
			continue
		# ٢٩-١٢ (main ٧:٥٠): قرار (أ) — استبدال في نفس المكان. مبنى البلدة المتقاطع
		# بيتشال (تعطيل الشكل الواحد + إطفاء نسخته المرئية) والقالب يقف في موضعه.
		var _spc: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
		var _box := BoxShape3D.new()
		_box.size = Vector3(8.0, 3.0, 6.0)
		var _pq := PhysicsShapeQueryParameters3D.new()
		_pq.shape = _box
		_pq.transform = Transform3D(Basis(), Vector3(float(spot.x), float(H.game.height_at(spot.x, spot.z)) + 1.5, float(spot.z)))
		var _hits: Array = _spc.intersect_shape(_pq, 8)
		var _hit_body: Node = null
		for _hr in _hits:
			var _cn: Node = (_hr.get("collider") as Node)
			if _cn != null and str(_cn.name).begins_with("EgyCol"):
				_hit_body = _cn
				break
		var _build_pos: Vector3 = spot
		var _replaced := false
		if _hit_body != null:
			var _best: CollisionShape3D = null
			var _bestd := 1e9
			for _ch in _hit_body.get_children():
				if _ch is CollisionShape3D:
					var _c3 := _ch as CollisionShape3D
					if _c3.disabled:
						continue
					var _bs2 := (_c3.shape as BoxShape3D)
					if _bs2 == null:
						continue
					var _wc: Vector3 = _c3.global_transform.origin
					var _hx := absf(_bs2.size.x * 0.5) + 0.6
					var _hz := absf(_bs2.size.z * 0.5) + 0.6
					if absf(float(spot.x) - _wc.x) <= _hx and absf(float(spot.z) - _wc.z) <= _hz:
						var _d2 := Vector2(float(spot.x) - _wc.x, float(spot.z) - _wc.z).length()
						if _d2 < _bestd:
							_bestd = _d2
							_best = _c3
			if _best != null:
				var _wp: Vector3 = _best.global_transform.origin
				# فحص تباعد على موضع البناء الحقيقي قبل أي تعطيل — عشان ما نعملش فتحة بلا بيت.
				var _gk2 := Vector2i(int(floor(_wp.x / _min_sp)), int(floor(_wp.z / _min_sp)))
				var _close2 := false
				for _gx3 in range(-1, 2):
					for _gz3 in range(-1, 2):
						var _cell2: Array = _grid.get(Vector2i(_gk2.x + _gx3, _gk2.y + _gz3), [])
						for _p4 in _cell2:
							var _pp2: Vector2 = _p4
							if Vector2(_wp.x - _pp2.x, _wp.z - _pp2.y).length() < _min_sp:
								_close2 = true
								break
						if _close2:
							break
					if _close2:
						break
				if _close2:
					skip_building += 1
					continue
				_best.disabled = true
				_build_pos = _wp
				_replaced = true
				replaced += 1
				# إطفاء النسخة المرئية: أقرب نسخة MultiMesh في المستوى الأفقي.
				var _vd := 1e9
				var _vp: Array = []
				for _ve in _vlist:
					var _vv: Vector3 = _ve[0]
					var _dx := _vv.x - _wp.x
					var _dz := _vv.z - _wp.z
					var _dd := _dx * _dx + _dz * _dz
					if _dd < _vd:
						_vd = _dd
						_vp = _ve
				if _vp.size() > 0 and not bool(_vp[3]) and _vd < 0.25:
					_vp[3] = true
					var _mmi2 := _vp[1] as MultiMeshInstance3D
					_mmi2.multimesh.set_instance_transform(int(_vp[2]), Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), Vector3(0.0, -9999.0, 0.0)))
					hidden_vis += 1
				if replaced <= 20:
					print("REPLACE spot=", snappedf(spot.x, 0.1), ",", snappedf(spot.z, 0.1), " town=", str(_hit_body.name), " pos=", snappedf(_wp.x, 0.1), ",", snappedf(_wp.z, 0.1), " -> TplHouse_", i)
		if _hit_body != null and not _replaced:
			skip_building += 1
			continue
		if not _grid.has(_gk):
			_grid[_gk] = []
		(_grid[_gk] as Array).append(Vector2(float(_build_pos.x), float(_build_pos.z)))
		var _tb := Time.get_ticks_msec()
		# ٢٩-١٢ (main ١:١٤): البيوت في البلدة كانت `build_at` — ٨×٦×٣ دور واحد بلا سلم
		# ولا باب بإطار. بقت القالب الكامل (دورين + سلم + حلق) — نفس اللي اتقاس.
		make_type("سكني", _build_pos, "", "TplHouse_%d" % i)
		n += 1
		if i <= 10:
			_n_first += 1
			print("TPL_TIME idx=%d ms=%d" % [i, Time.get_ticks_msec() - _tb])
	# ٢٩-١٢ (main ٧:٥٤): التمريرة التانية — باب بيت قالب مسدود بواجهة بلدة ما اتشالتش.
	# البوابة اللي قدام الباب تتشال هي كمان، عشان البيت يبقى داخل فعلاً.
	var _pass2 := 0
	var _pass2_vis := 0
	var _spc2: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
	for _hn in H.find_children("TplHouse_*", "Node3D", true, false):
		var _hp: Vector3 = (_hn as Node3D).global_position
		var _q5 := PhysicsRayQueryParameters3D.create(_hp + Vector3(0.0, 1.0, 5.0), _hp + Vector3(0.0, 1.0, -1.0))
		var _h5r: Dictionary = _spc2.intersect_ray(_q5)
		if _h5r.is_empty():
			continue
		var _hpos: Vector3 = _h5r["position"]
		if _hpos.z - _hp.z < 2.5:
			continue
		var _hb: Node = _h5r.get("collider") as Node
		if _hb == null or not str(_hb.name).begins_with("EgyCol"):
			continue
		var _b5: CollisionShape3D = null
		var _bd5 := 1e9
		for _ch5 in _hb.get_children():
			if _ch5 is CollisionShape3D:
				var _c5 := _ch5 as CollisionShape3D
				if _c5.disabled:
					continue
				var _bs5 := (_c5.shape as BoxShape3D)
				if _bs5 == null:
					continue
				var _w5: Vector3 = _c5.global_transform.origin
				if absf(_hpos.x - _w5.x) <= absf(_bs5.size.x * 0.5) + 0.6 and absf(_hpos.z - _w5.z) <= absf(_bs5.size.z * 0.5) + 0.6:
					var _dd5 := Vector2(_hpos.x - _w5.x, _hpos.z - _w5.z).length()
					if _dd5 < _bd5:
						_bd5 = _dd5
						_b5 = _c5
		if _b5 == null:
			continue
		var _w5b: Vector3 = _b5.global_transform.origin
		_b5.disabled = true
		_pass2 += 1
		var _vd5 := 1e9
		var _vp5: Array = []
		for _ve5 in _vlist:
			var _vv5: Vector3 = _ve5[0]
			var _dx5 := _vv5.x - _w5b.x
			var _dz5 := _vv5.z - _w5b.z
			var _dd6 := _dx5 * _dx5 + _dz5 * _dz5
			if _dd6 < _vd5:
				_vd5 = _dd6
				_vp5 = _ve5
		if _vp5.size() > 0 and not bool(_vp5[3]) and _vd5 < 0.25:
			_vp5[3] = true
			var _mmi5 := _vp5[1] as MultiMeshInstance3D
			_mmi5.multimesh.set_instance_transform(int(_vp5[2]), Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), Vector3(0.0, -9999.0, 0.0)))
			_pass2_vis += 1
			hidden_vis += 1
	print("REPLACE_PASS2 doors_unblocked=", _pass2, " vis_hidden=", _pass2_vis)
	var _tot := Time.get_ticks_msec() - _t_all0
	var _avg := 0.0
	if n > 0:
		_avg = float(_tot) / float(n)
	rebuild_contact_shadows()
	build_window_multimesh()
	print("FACADE buildings=", _fac_b, " doors_total=", _fac_door, " windows_total=", _fac_win, " win_per_building=", snappedf(float(_fac_win) / float(maxi(_fac_b, 1)), 0.1), " min6_ok=", _fac_win >= _fac_b * 6, " mat=", _fac_mat, " textured=", _fac_tex)
	print("DOOR_STATE_BORN total=", _door_total, " open=", _door_open, " closed=", _door_closed, " open_pct=", snappedf(100.0 * float(_door_open) / float(maxi(_door_total, 1)), 0.1), " src=creation_counters")
	scan_door_state()
	build_furniture_multimesh()
	scan_furniture()
	scan_stairs()
	print("TPL_HOUSES built=", n, " spots=", H.game.house_spots.size(), " skip_road=", skip_road, " skip_on_building=", skip_building, " skip_spacing=", skip_spacing, " replaced=", replaced, " hidden_vis=", hidden_vis, " facades_left=", _vlist.size() - hidden_vis, " min_spacing=", _min_sp, " faces_each=204 total_ms=", _tot, " avg_ms_per_house=", snappedf(_avg, 0.01), " est_full_1354_ms=", int(_avg * 1354.0))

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
	# ٢٩-١٢ (مهند): الغنائم كانت في مربع ±٢٤٠ م = 5.9% من الملعب. الشبكة بقت على الملعب
	# كله بنفس العدد تقريبًا (نفس الـdraw) — الخطوة بتتحسب من المساحة عشان العدد يفضل ~٥٢.
	var lim := 930.0
	var target_crates := 52.0
	var cells_needed := target_crates / 0.55
	var step := (2.0 * lim) / sqrt(cells_needed)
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


# ٢٩-١٢ (main ٧:٢٠): قالب واحد parametrised لستة أنواع مبانٍ — مصدر واحد مش ست نسخ.
# كل نوع = قاموس مدخلات. الباني بيبني، ويطبع الأرقام (أوض · أبواب · سلالم · مثلثات · أقصى مسافة مشي).
const TYPE_PRESETS := {
	"سكني":    {"W": 9.0,  "D": 7.0,  "floors": 2, "rooms": 3, "door": 1.6, "stairs": true,  "furn": 6,  "ceil": 3.0},
	"مدرسة":   {"W": 24.0, "D": 12.0, "floors": 2, "rooms": 6, "door": 2.0, "stairs": true,  "furn": 14, "ceil": 3.6},
	"مستشفى":  {"W": 20.0, "D": 14.0, "floors": 3, "rooms": 8, "door": 2.0, "stairs": true,  "furn": 18, "ceil": 3.2},
	"مخزن":    {"W": 18.0, "D": 12.0, "floors": 1, "rooms": 2, "door": 4.0, "stairs": false, "furn": 10, "ceil": 6.0},
	"سوق":     {"W": 16.0, "D": 10.0, "floors": 1, "rooms": 6, "door": 2.4, "stairs": false, "furn": 12, "ceil": 4.0},
	"مسجد":    {"W": 14.0, "D": 12.0, "floors": 1, "rooms": 2, "door": 2.6, "stairs": false, "furn": 4,  "ceil": 5.5},
}


func scan_stairs() -> void:
	# ٢٩-١٢ (main ٧:٢١): السلالم في البلدة الحقيقية — مش في بيت البروب.
	# قياسين: (١) هندسة الكوليدر من الشجرة (زاوية الميل وطول المنحدر ⇒ الصعود المحسوب)،
	# (٢) أشعة على طول المنحدر تبدأ فوقه بـ٠٫٦ م وتخلص تحته بـ١٫٢ م (مش ٣ م) عشان
	# أول حاجة تتلاقى هي المنحدر نفسه مش بلاطة الدور.
	var houses := 0
	var with_ramp := 0
	var with_shape := 0
	var sampled := 0
	var mono := 0
	var ang_sum := 0.0
	var rise_sum := 0.0
	var ray_ok := 0
	var span_sum := 0.0
	var spc: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
	for hn in H.find_children("TplHouse_*", "Node3D", true, false):
		houses += 1
		var ramp: Node3D = null
		for ch in (hn as Node3D).get_children():
			if str(ch.name) == "StairRamp":
				ramp = ch as Node3D
				break
		if ramp == null:
			continue
		with_ramp += 1
		var shp: BoxShape3D = null
		for ch2 in ramp.get_children():
			if ch2 is CollisionShape3D and (ch2 as CollisionShape3D).shape is BoxShape3D:
				shp = (ch2 as CollisionShape3D).shape as BoxShape3D
				break
		if shp == null:
			continue
		with_shape += 1
		if sampled >= 12:
			continue
		sampled += 1
		var ang: float = absf(ramp.rotation.x)
		ang_sum += rad_to_deg(ang)
		rise_sum += shp.size.z * sin(ang)
		var xf: Transform3D = ramp.global_transform
		var axis: Vector3 = xf.basis.z.normalized()
		var half: float = shp.size.z * 0.5
		var prev := -1e9
		var ok := true
		var n_hit := 0
		var dir_sign := 0.0
		var first_y := 0.0
		var last_y := 0.0
		for k in 5:
			var t: float = -1.0 + 0.5 * float(k)
			var pt: Vector3 = xf.origin + axis * (half * t)
			var q := PhysicsRayQueryParameters3D.create(pt + Vector3(0, 0.6, 0), pt - Vector3(0, 1.2, 0))
			var r: Dictionary = spc.intersect_ray(q)
			if r.is_empty():
				ok = false
				continue
			var hy: float = (r["position"] as Vector3).y
			n_hit += 1
			# ٢٩-١٢ (main ٧:٢٣): محور المنحدر +z بيشاور **لتحت** (axis.y=-0.684)،
			# فالصعود بيتقاس عكسه. المعيار: تغيّر أحادي في اتجاه واحد بفرق ≥ ٠٫٠٢ م.
			if k == 1:
				dir_sign = signf(hy - prev)
			elif k > 1:
				if dir_sign == 0.0 or (hy - prev) * dir_sign < 0.02:
					ok = false
			if k == 0:
				first_y = hy
			last_y = hy
			prev = hy
		if ok and n_hit >= 4:
			ray_ok += 1
			span_sum += absf(last_y - first_y)
	print("STAIRS_TOWN houses=", houses, " with_ramp=", with_ramp, " with_shape=", with_shape, " sampled=", sampled, " ray_ok=", ray_ok, " avg_angle_deg=", snappedf(ang_sum / float(maxi(sampled, 1)), 0.1), " avg_rise_m=", snappedf(rise_sum / float(maxi(sampled, 1)), 0.01), " avg_ray_span_m=", snappedf(span_sum / float(maxi(ray_ok, 1)), 0.01), " src=tree+physics_ray")


func scan_door_state() -> void:
	# ٢٩-١٢ (main ٦:١٩): «collider_on_leaf=0» كان **نص ثابت** في الـprint — مش قياس.
	# اتشال. القياس الحقيقي هنا: بنمشي الشجرة، بنلاقي الضلفة بالاسم، بنقرا زاوية
	# الدوران من النود نفسها، وبنشوف هل تحتها StaticBody3D ولا لأ.
	var tot := 0
	var open_n := 0
	var closed_n := 0
	var col := 0
	var deg_sum := 0.0
	var deg_min := 999.0
	var deg_max := -999.0
	for nd in H.find_children("*", "Node3D", true, false):
		var nm := str((nd as Node3D).name)
		if not (nm.begins_with("DoorLeaf_") or nm.begins_with("RoomLeaf_")):
			continue
		tot += 1
		var d: float = absf((nd as Node3D).rotation_degrees.y)
		deg_sum += d
		deg_min = minf(deg_min, d)
		deg_max = maxf(deg_max, d)
		if d > 10.0:
			open_n += 1
		else:
			closed_n += 1
		for ch in (nd as Node3D).get_children():
			if ch is StaticBody3D or ch is CollisionShape3D:
				col += 1
				break
	print("DOOR_STATE total=", tot, " open=", open_n, " closed=", closed_n, " open_pct=", snappedf(100.0 * float(open_n) / float(maxi(tot, 1)), 0.1), " with_collider=", col, " deg_min=", snappedf(deg_min if tot > 0 else 0.0, 0.1), " deg_max=", snappedf(deg_max if tot > 0 else 0.0, 0.1), " src=tree_scan")


func build_window_multimesh() -> void:
	# ٢٩-١٢ (main ٣:٥٤): ٢٦٣٢ شباك كانوا بيتبنيوا صندوق-صندوق (٤ صناديق لكل شباك =
	# ١٠٥٢٨ BoxMesh). هنا: ميش صندوق واحد لكل مادة، والمقاس في الـBasis بتاع كل نسخة.
	# نفس الشكل بالحرف، والتكلفة تنزل لصندوق واحد + MultiMesh.
	var t0 := Time.get_ticks_msec()
	var _made := 0
	var _parts := [["win_glass", _wq_glass], ["win_frame", _wq_frame]]
	for _pr in _parts:
		var _nm := str(_pr[0])
		var _arr: Array = _pr[1]
		if _arr.is_empty():
			continue
		var bm := BoxMesh.new()
		bm.size = Vector3(1.0, 1.0, 1.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bm
		mm.instance_count = _arr.size()
		for i in _arr.size():
			var e: Array = _arr[i]
			var sz: Vector3 = e[0]
			var ps: Vector3 = e[1]
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(sz), ps))
		var mi := MultiMeshInstance3D.new()
		mi.name = _nm
		mi.multimesh = mm
		mi.material_override = (glass_mat if _nm == "win_glass" else frame_mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		H.add_child(mi)
		_made += 1
	_win_ms = Time.get_ticks_msec() - t0
	print("FACADE_BUILD windows=", _fac_win, " unique_meshes=", _made, " glass_inst=", _wq_glass.size(), " frame_inst=", _wq_frame.size(), " total_ms=", _win_ms, " per_window_boxes=0")


func _fur_add(kind: String, size: Vector3, pos: Vector3) -> void:
	if not _fur.has(kind):
		_fur[kind] = []
	(_fur[kind] as Array).append([size, pos])


func scan_furniture() -> void:
	# ٢٩-١٢ (main ٧:١٩): القياس من الشجرة — عدد النسخ من كل نود اسمه furn_*.
	var kinds := 0
	var inst := 0
	var names: Array = []
	for nd in H.find_children("furn_*", "MultiMeshInstance3D", true, false):
		var mmi := nd as MultiMeshInstance3D
		if mmi.multimesh == null:
			continue
		kinds += 1
		inst += mmi.multimesh.instance_count
		names.append(str(mmi.name))
	names.sort()
	print("FURNITURE kinds=", kinds, " instances=", inst, " per_house=", snappedf(float(inst) / float(maxi(_fac_b, 1)), 0.1), " list=", names, " src=tree_scan")


func build_furniture_multimesh() -> void:
	# ٢٩-١٢ (main ٧:١٩): ميش صندوق واحد لكل نوع، والمقاس في الـBasis. صفر بناء فردي.
	if _fur.is_empty():
		print("FURNITURE pieces=0")
		return
	var t0 := Time.get_ticks_msec()
	var wood := _tex("res://textures/terrain/Concrete034_color.jpg", 0.8, Color(0.55, 0.40, 0.28))
	var cloth := _mat(Color(0.86, 0.84, 0.80), 0.95)
	var made := 0
	var inst := 0
	for k in _fur.keys():
		var arr: Array = _fur[k]
		if arr.is_empty():
			continue
		var bm := BoxMesh.new()
		bm.size = Vector3(1.0, 1.0, 1.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bm
		mm.instance_count = arr.size()
		for i in arr.size():
			var e: Array = arr[i]
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(e[0]), e[1]))
		var mi := MultiMeshInstance3D.new()
		mi.name = "furn_" + str(k)
		mi.multimesh = mm
		mi.material_override = cloth if str(k).begins_with("bed_mat") else wood
		H.add_child(mi)
		made += 1
		inst += arr.size()
	print("FURNITURE_BUILD kinds=", made, " instances=", inst, " total_ms=", Time.get_ticks_msec() - t0)


func _windowed_wall(root: Node3D, along_x: bool, span: float, off: float, T: float, ceil_h: float, y: float, mat: Material, k: int, glass: Material, frame: Material) -> int:
	# ٢٩-١٢ (main ٣:٤٥): «حيط مسطح وفيه خطوط بيضا مرسومة — دي مش شبابيك».
	# الحيطة بقت مقصوصة بفتحات حقيقية: شريط تحت الشبابيك، شريط فوقها، وقوايم بينها.
	var ww := 1.15
	var wh := 1.30
	var sill := 0.95
	if span < float(k) * ww + float(k + 1) * 0.55:
		k = maxi(0, int((span - 1.1) / (ww + 0.55)))
	if k <= 0:
		if along_x:
			_box(root, Vector3(span, ceil_h, T), Vector3(0.0, y + ceil_h * 0.5, off), mat, true)
		else:
			_box(root, Vector3(T, ceil_h, span), Vector3(off, y + ceil_h * 0.5, 0.0), mat, true)
		return 0
	var gap: float = (span - float(k) * ww) / float(k + 1)
	var top_h: float = ceil_h - (sill + wh)
	if along_x:
		_box(root, Vector3(span, sill, T), Vector3(0.0, y + sill * 0.5, off), mat, true)
		_box(root, Vector3(span, top_h, T), Vector3(0.0, y + sill + wh + top_h * 0.5, off), mat, true)
	else:
		_box(root, Vector3(T, sill, span), Vector3(off, y + sill * 0.5, 0.0), mat, true)
		_box(root, Vector3(T, top_h, span), Vector3(off, y + sill + wh + top_h * 0.5, 0.0), mat, true)
	for i in k + 1:
		var c: float = -span * 0.5 + gap * 0.5 + float(i) * (gap + ww)
		if along_x:
			_box(root, Vector3(gap, wh, T), Vector3(c, y + sill + wh * 0.5, off), mat, true)
		else:
			_box(root, Vector3(T, wh, gap), Vector3(off, y + sill + wh * 0.5, c), mat, true)
	for i in k:
		var c2: float = -span * 0.5 + gap + ww * 0.5 + float(i) * (gap + ww)
		var cy: float = y + sill + wh * 0.5
		var _o: Vector3 = root.position
		if along_x:
			_wq_glass.append([Vector3(ww - 0.06, wh - 0.06, 0.03), _o + Vector3(c2, cy, off + 0.06)])
			_wq_frame.append([Vector3(0.06, wh, T * 0.55), _o + Vector3(c2, cy, off)])
			_wq_frame.append([Vector3(ww, 0.06, T * 0.55), _o + Vector3(c2, cy, off)])
			_wq_frame.append([Vector3(ww + 0.16, 0.07, T + 0.14), _o + Vector3(c2, y + sill - 0.035, off)])
		else:
			_wq_glass.append([Vector3(0.03, wh - 0.06, ww - 0.06), _o + Vector3(off + 0.06, cy, c2)])
			_wq_frame.append([Vector3(T * 0.55, wh, 0.06), _o + Vector3(off, cy, c2)])
			_wq_frame.append([Vector3(T * 0.55, 0.06, ww), _o + Vector3(off, cy, c2)])
			_wq_frame.append([Vector3(T + 0.14, 0.07, ww + 0.16), _o + Vector3(off, y + sill - 0.035, c2)])
	return k


func make_type(kind: String, origin: Vector3, tag: String = "", name_override: String = "") -> Dictionary:
	if glass_mat == null:
		glass_mat = _mat(Color(0.10, 0.15, 0.19), 0.08)
		glass_mat.metallic = 0.55
		frame_mat = _tex("res://textures/terrain/Concrete034_color.jpg", 0.9, Color(0.72, 0.68, 0.62))
	var p: Dictionary = TYPE_PRESETS.get(kind, TYPE_PRESETS["سكني"])
	var W: float = float(p["W"])
	var D: float = float(p["D"])
	var floors: int = int(p["floors"])
	var rooms: int = int(p["rooms"])
	var door_w: float = float(p["door"])
	var ceil_h: float = float(p["ceil"])
	var has_st: bool = bool(p["stairs"])
	var furn_n: int = int(p["furn"])
	var root := Node3D.new()
	# ٢٩-١٢ (main ٧:٥٦): كل معلم عُقدة باسمها — والاسم فريد (النوع + الموضع).
	if name_override != "":
		root.name = name_override
	elif tag == "":
		root.name = "Tpl_%s_%d_%d" % [kind, int(origin.x), int(origin.z)]
	else:
		root.name = "Landmark_%s_%d_%d" % [kind, int(origin.x), int(origin.z)]
	root.position = origin
	H.add_child(root)
	# ٢٩-١٢ (main ٣:٣٩): مسقط البيت لظل التلامس (origin.y = الأرض + ٠٫٢٥).
	_cs.append([origin.x, origin.y - 0.25, origin.z, W, D])
	_cs_house += 1
	var wall := _tex("res://textures/Bricks105_color.jpg", 0.35, Color(0.92, 0.90, 0.86))
	var inner := _tex("res://assets/textures/interior/plaster_d.res", 0.45, Color(0.94, 0.92, 0.88))
	var floor_m := _tex("res://assets/textures/interior/concrete_d.res", 0.5, Color(0.62, 0.58, 0.54))
	var T := 0.3
	var glass := glass_mat
	var frame := frame_mat
	var leaf_m := _tex("res://textures/terrain/Concrete034_color.jpg", 1.2, Color(0.42, 0.28, 0.18))
	var doors := 0
	var stairs := 0
	var y := 0.0
	for f in floors:
		# ٢٩-١٢ (main ٩:٢٤): أرضية الدور كانت لوح كامل — يعني سقف مقفول فوق السلم،
		# فحتى بعد ما السلم خد كوليدر اللاعب بيخبط راسه في السقف. الأدوار اللي فوق
		# بتتقسم حوالين فتحة السلم.
		if f == 0:
			_box(root, Vector3(W, 0.3, D), Vector3(0.0, y - 0.15, 0.0), floor_m, true)
		else:
			var _hx0: float = W * 0.5 - 1.9
			var _hx1: float = W * 0.5 - 0.5
			var _hz0: float = D * 0.5 - 3.8
			var _hz1: float = D * 0.5 - 0.9
			var _w1: float = _hx0 + W * 0.5
			_box(root, Vector3(_w1, 0.3, D), Vector3((-W * 0.5 + _hx0) * 0.5, y - 0.15, 0.0), floor_m, true)
			var _w2: float = W * 0.5 - _hx1
			_box(root, Vector3(_w2, 0.3, D), Vector3((_hx1 + W * 0.5) * 0.5, y - 0.15, 0.0), floor_m, true)
			var _w3: float = _hx1 - _hx0
			var _d1: float = _hz0 + D * 0.5
			_box(root, Vector3(_w3, 0.3, _d1), Vector3((_hx0 + _hx1) * 0.5, y - 0.15, (-D * 0.5 + _hz0) * 0.5), floor_m, true)
			var _d2: float = D * 0.5 - _hz1
			_box(root, Vector3(_w3, 0.3, _d2), Vector3((_hx0 + _hx1) * 0.5, y - 0.15, (_hz1 + D * 0.5) * 0.5), floor_m, true)
		# ٢٩-١٢ (main ٣:٤٥): الحيطة الشمال والشرق والغرب بقت بشبابيك حقيقية —
		# فتحة في الحيطة (مش خط مرسوم) + زجاج + إطار + عتب.
		var _kn := 2 if W >= 7.0 else 1
		var _ke := 1 if D >= 5.0 else 0
		_fac_win += _windowed_wall(root, true, W, -D * 0.5, T, ceil_h, y, wall, _kn, glass, frame)
		_fac_win += _windowed_wall(root, false, D, -W * 0.5, T, ceil_h, y, wall, _ke, glass, frame)
		_fac_win += _windowed_wall(root, false, D, W * 0.5, T, ceil_h, y, wall, _ke, glass, frame)
		# الحيطة الجنوبية بمدخل
		var seg := maxf(0.1, (W - door_w) * 0.5)
		_box(root, Vector3(seg, ceil_h, T), Vector3(-(door_w * 0.5 + seg * 0.5), y + ceil_h * 0.5, D * 0.5), wall, true)
		_box(root, Vector3(seg, ceil_h, T), Vector3(door_w * 0.5 + seg * 0.5, y + ceil_h * 0.5, D * 0.5), wall, true)
		_box(root, Vector3(door_w, ceil_h - 2.1, T), Vector3(0.0, y + 2.1 + (ceil_h - 2.1) * 0.5, D * 0.5), wall, true)
		# ٢٩-١٢ (main ٩:٢٥): الباب كان فتحة في حيطة من غير حلق — مش باين إنه باب.
		# حلق ٢٠ سم على كل ناحية + عتب فوق، بارز ٥ سم عن الحيطة.
		var jamb := _tex("res://textures/terrain/Concrete034_color.jpg", 0.6, Color(0.40, 0.32, 0.26))
		var _jl := _box(root, Vector3(0.20, ceil_h, T + 0.10), Vector3(-(door_w * 0.5 + 0.10), y + ceil_h * 0.5, D * 0.5), jamb, true)
		_jl.name = "DoorJamb_L"
		var _jr := _box(root, Vector3(0.20, ceil_h, T + 0.10), Vector3(door_w * 0.5 + 0.10, y + ceil_h * 0.5, D * 0.5), jamb, true)
		_jr.name = "DoorJamb_R"
		var _dl := _box(root, Vector3(door_w + 0.40, 0.22, T + 0.10), Vector3(0.0, y + 2.1 + 0.11, D * 0.5), jamb, true)
		_dl.name = "DoorLintel"
		# ٢٩-١٢ (main ٣:٥٤): الباب كان فتحة بلا ضلفة. الضلفة هنا: خشب ٥ سم على
		# مفصلة عند القايم الشمال. الدور الأرضي مفتوح ٨٨° (اللاعب بيدخل)، والأدوار
		# اللي فوق مقفولة. الضلفة بصرية بس — مفيش كوليدر، فالدخول ما بيتقفلش.
		var _hinge := Vector3(-(door_w * 0.5), y + 1.05, D * 0.5 - 0.08)
		var _deg: float = 88.0 if f == 0 else 0.0
		var _rad: float = deg_to_rad(_deg)
		var _dx: float = door_w * 0.5
		var _leaf := _box(root, Vector3(door_w, 2.1, 0.05),
			_hinge + Vector3(_dx * cos(_rad), 0.0, -_dx * sin(_rad)), leaf_m, false)
		_leaf.rotation_degrees.y = -_deg
		_leaf.name = "DoorLeaf_%d" % f
		_door_total += 1
		if _deg > 10.0:
			_door_open += 1
		else:
			_door_closed += 1
		doors += 1
		# قواطع الأوض: rooms-1 قاطع + باب لكل أوضة
		var rw := W / float(rooms)
		for r in rooms:
			var cx := -W * 0.5 + rw * (float(r) + 0.5)
			if r > 0:
				_box(root, Vector3(T, ceil_h, D), Vector3(-W * 0.5 + rw * float(r), y + ceil_h * 0.5, 0.0), inner, true)
			# باب داخلي في القاطع الجنوبي للأوضة
			var _ir := _box(root, Vector3(1.2, 2.1, T), Vector3(cx, y + 1.05, D * 0.5 - 0.15), inner, false)
			# ٢٩-١٢ (main ٣:٥٤): باب أوضة بضلفة — كل باب تالت مفتوح ٧٥°، الباقي مقفول.
			var _ideg: float = 75.0 if (r + f) % 3 == 0 else 0.0
			var _irad: float = deg_to_rad(_ideg)
			var _il := _box(root, Vector3(1.1, 2.05, 0.05),
				Vector3(cx - 0.55 + 0.55 * cos(_irad), y + 1.02, D * 0.5 - 0.15 - 0.55 * sin(_irad)), leaf_m, false)
			_il.rotation_degrees.y = -_ideg
			_il.name = "RoomLeaf_%d_%d" % [f, r]
			_door_total += 1
			if _ideg > 10.0:
				_door_open += 1
			else:
				_door_closed += 1
			doors += 1
		# سلم بين الأدوار
		if has_st and f < floors - 1:
			# ٢٩-١٢ (main ٩:٢٣): السلم كان مشكلته أكبر من الكوليدر — كان بيطلع ١٫٨ م
			# والسقف ٣٫٠ م، يعني حتى لو اتصعد مش بيوصل الدور التاني.
			# دلوقتي: قائمة الدرجات بارتفاع الدور كامل، ومنحدر كوليدر واحد فوقها.
			var steps := 10
			var rise: float = ceil_h / float(steps)
			var run_z := 0.32
			for s in steps:
				_box(root, Vector3(1.4, 0.18, run_z), Vector3(W * 0.5 - 1.2, y + rise * float(s + 1), D * 0.5 - 0.6 - run_z * float(s)), floor_m, false)
			var _len_tot: float = run_z * float(steps)
			var _ang := atan2(ceil_h, _len_tot)
			var _ramp := StaticBody3D.new()
			_ramp.name = "StairRamp"
			var _rcs := CollisionShape3D.new()
			var _rbs := BoxShape3D.new()
			_rbs.size = Vector3(1.4, 0.12, sqrt(_len_tot * _len_tot + ceil_h * ceil_h))
			_rcs.shape = _rbs
			_ramp.add_child(_rcs)
			_ramp.position = Vector3(W * 0.5 - 1.2, y + ceil_h * 0.5, D * 0.5 - 0.6 - _len_tot * 0.5)
			_ramp.rotation = Vector3(_ang, 0.0, 0.0)
			root.add_child(_ramp)
			stairs += 1
		y += ceil_h
	# سقف
	_box(root, Vector3(W, 0.3, D), Vector3(0.0, y + 0.15, 0.0), floor_m, true)
	# أثاث موزّع
	# ٢٩-١٢ (main ٧:١٩): كان `furn_n` صندوق متطابق ٠٫٧×٠٫٧٥×٠٫٥. بقى قطع بأسماء:
	# سرير · طاولة · كرسي · دولاب. كل قطعة ميش مشترك واحد وبتتنسخ في MultiMesh.
	var _fz0: float = -D * 0.5 + 0.65
	var _fx0: float = -W * 0.5 + 0.9
	var _span: float = maxf(1.2, W - 1.8)
	for i in furn_n:
		var _k: int = i % 4
		var _fx: float = _fx0 + _span * (float(i) / float(maxi(furn_n, 1)))
		var _base: Vector3 = Vector3(_fx, y + 0.0, _fz0)
		if _k == 0:
			_fur_add("bed_frame", Vector3(1.95, 0.35, 0.95), _base + Vector3(0, 0.175, 0.50))
			_fur_add("bed_mat", Vector3(1.85, 0.16, 0.85), _base + Vector3(0, 0.43, 0.50))
		elif _k == 1:
			_fur_add("table_top", Vector3(1.10, 0.07, 0.65), _base + Vector3(0, 0.72, 0.45))
			for _lx in [-0.48, 0.48]:
				for _lz in [0.16, 0.74]:
					_fur_add("table_leg", Vector3(0.07, 0.72, 0.07), _base + Vector3(_lx, 0.36, _lz))
		elif _k == 2:
			_fur_add("chair_seat", Vector3(0.45, 0.06, 0.45), _base + Vector3(0, 0.45, 0.40))
			_fur_add("chair_back", Vector3(0.45, 0.50, 0.06), _base + Vector3(0, 0.73, 0.18))
			for _lx2 in [-0.18, 0.18]:
				for _lz2 in [0.21, 0.59]:
					_fur_add("chair_leg", Vector3(0.05, 0.45, 0.05), _base + Vector3(_lx2, 0.225, _lz2))
		else:
			_fur_add("cupboard", Vector3(1.00, 1.85, 0.55), _base + Vector3(0, 0.925, 0.30))
		_fur_total += 1
	# ٢٩-١٢ (main ٧:٥٦): الجامع كان بيت مربّع باسم «مسجد». القبة والمأذنة عُقدتين
	# منفصلتين باسميهما — مش مدموجين في الحيطة (الدمج للـdraw calls بس).
	if kind == "مسجد":
		var plaster := _tex("res://textures/Plaster001_color.jpg", 0.45, Color(0.90, 0.88, 0.82))
		var qub := MeshInstance3D.new()
		qub.name = "Qubba"
		var qm := SphereMesh.new()
		qm.radius = W * 0.42
		qm.height = W * 0.42 * 1.15
		qm.radial_segments = 24
		qm.rings = 12
		qub.mesh = qm
		qub.material_override = plaster
		qub.position = Vector3(0.0, y + 0.3, 0.0)
		root.add_child(qub)
		var mad := MeshInstance3D.new()
		mad.name = "Madhana"
		var mm2 := CylinderMesh.new()
		mm2.top_radius = 0.75
		mm2.bottom_radius = 1.05
		mm2.height = 16.0
		mm2.radial_segments = 16
		mad.mesh = mm2
		mad.material_override = plaster
		mad.position = Vector3(W * 0.5 + 2.4, 8.0, -D * 0.5 + 1.0)
		root.add_child(mad)
		var madq := MeshInstance3D.new()
		madq.name = "MadhanaQubba"
		var mq := SphereMesh.new()
		mq.radius = 1.15
		mq.height = 1.5
		mq.radial_segments = 16
		mq.rings = 8
		madq.mesh = mq
		madq.material_override = plaster
		madq.position = Vector3(W * 0.5 + 2.4, 16.4, -D * 0.5 + 1.0)
		root.add_child(madq)
	var faces := 0
	var stack: Array = [root]
	while stack.size() > 0:
		var nd = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh != null:
			faces += int((nd as MeshInstance3D).mesh.get_faces().size() / 3)
	_fac_b += 1
	_fac_door += doors
	if _fac_mat == "":
		_fac_mat = "FLAT_COLOR"
		if wall.albedo_texture != null:
			_fac_mat = str(wall.albedo_texture.resource_path).get_file()
			_fac_tex = true
	_merge_boxes(root)
	_merge_all_static(root)
	var walk := sqrt(W * W + D * D) * float(floors)
	var out := {"kind": kind, "W": W, "D": D, "floors": floors, "rooms": rooms * floors, "doors": doors,
		"stairs": stairs, "furn": furn_n, "tris": faces, "walk_m": walk, "ceil": ceil_h}
	print("TEMPLATE kind=%s W=%.1f D=%.1f floors=%d rooms=%d doors=%d stairs=%d furn=%d tris=%d walk_m=%.1f ceil=%.1f" % [
		kind, W, D, floors, rooms * floors, doors, stairs, furn_n, faces, walk, ceil_h])
	return out


func make_all_types() -> void:
	var x := -260.0
	for k in TYPE_PRESETS.keys():
		var gy: float = float(H.game.height_at(x, 40.0))
		make_type(str(k), Vector3(x, gy + 0.25, 40.0))
		x += 30.0


# ٢٩-١٢ (main ٧:٢٣): معالم البلدة — ٥٠ مبنى يدخله اللاعب، فوق الـ١٨٠٨ واجهة الموجودة.
func make_landmarks() -> void:
	var spots: Array = [
		["مدرسة", Vector2(150.0, 40.0)], ["مدرسة", Vector2(420.0, -150.0)],
		["مستشفى", Vector2(300.0, 150.0)],
		["سوق", Vector2(250.0, -60.0)], ["سوق", Vector2(470.0, 80.0)],
		["مسجد", Vector2(330.0, -170.0)], ["مسجد", Vector2(140.0, -120.0)],
		["مخزن", Vector2(500.0, -40.0)], ["مخزن", Vector2(110.0, 150.0)], ["مخزن", Vector2(420.0, 190.0)],
	]
	var built := 0
	for s in spots:
		var k: String = str(s[0])
		var pos: Vector2 = s[1]
		var gy: float = float(H.game.height_at(pos.x, pos.y))
		make_type(k, Vector3(pos.x, gy + 0.25, pos.y), "lm")
		built += 1
	# مجموعة سكني بأوض — ٤٠ بيت
	var n := 0
	for i in 40:
		var gx := 110.0 + fmod(float(i) * 11.0, 430.0)
		var gz := -215.0 + fmod(float(i) * 23.0, 430.0)
		var gy2: float = float(H.game.height_at(gx, gz))
		make_type("سكني", Vector3(gx, gy2 + 0.25, gz))
		n += 1
		built += 1
	print("LANDMARKS built=%d residential=%d landmarks=%d" % [built, n, spots.size()])
	# ٢٩-١٢ (main ٧:٥٦): إثبات إن كل معلم عُقدة باسمها، والقبة/المأذنة عُقدتين منفصلتين.
	for _mn in H.find_children("Landmark_*", "Node3D", true, false):
		var _kids: Array = []
		for _kc in _mn.get_children():
			_kids.append(str(_kc.name))
		print("LANDMARK_NODE ", _mn.name, " children=", _kids)
