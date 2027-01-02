extends RefCounted
# ============================================================================
# street_props — أجسام صلبة على مستوى الشارع من موديلات CC0 (main ٢٨-١٢ ١٤:١١).
# الحد الفاصل مع الاستوديو: هو بيعمل الديكال المسطّح والقماش في town_props.gd —
# الملف ده مالوش أي علاقة بيه.
# ٨ أنواع = ٨ MultiMesh = ٨ نداءات رسم. (pot وcrate-fruit محطوطين في المشروع بس
# مش بيتولّدوا عشان سقف الـ٨ نداءات — بيتفعّلوا لو حد تنازل عن نوع تاني.)
# الموديلات كلها CC0 من Poly Pizza، مقياس بالمتر، والأرضية عند y=0.
# ============================================================================
var H = null

const DIR := "res://models/street/"


func _init(host) -> void:
	H = host


# ٢٨-١٢ (main ١٩:٢٧): ١٣٦ صورة في الـ١٧ موديل، ٨٥ منها مكررة بنفس البايتات.
# بنشارك المتكرر — نفس البكسلات بالظبط، صفر تغيير في الشكل.
var _tex_shared: Dictionary = {}
var _tex_reused := 0


func _share_tex(t: Texture2D) -> Texture2D:
	if t == null:
		return null
	var img := t.get_image()
	if img == null:
		return t
	var key := "%dx%d:%s" % [img.get_width(), img.get_height(), str(hash(img.get_data()))]
	if _tex_shared.has(key):
		_tex_reused += 1
		return _tex_shared[key] as Texture2D
	_tex_shared[key] = t
	return t


func _share_material(m: Material) -> Material:
	if not (m is BaseMaterial3D):
		return m
	var bm := m as BaseMaterial3D
	var changed := false
	for prop in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture",
			"emission_texture", "ao_texture"]:
		var t = bm.get(prop)
		if t is Texture2D:
			var sh := _share_tex(t as Texture2D)
			if sh != t:
				bm.set(prop, sh)
				changed = true
	return bm if changed else m


func _glb_mesh(path: String) -> Array:
	# ٢٩-١٢: الحماية قبل `load` — الأصل الغايب بيسيب سطر لوج واحد بدل خطأ محرك.
	# الاسم بيفضل في الجدول (مفيش حذف)، بس مش بيتحمّل.
	# ٣٠-١٢ (build): الأصل في النسخة المصدّرة مورد مستورد مش ملف خام.
	if not ResourceLoader.exists(path):
		var _lp: String = path.get_basename() + "_lod.glb"
		if ResourceLoader.exists(_lp):
			path = _lp
		else:
			print("PROP absent=", path.get_file().get_basename())
			return []
	# ٢٨-١٢ (main ٢٠:٤٩): لو فيه نسخة LOD جنب الأصل، نستخدمها — الأصول التقيلة
	# (مظلة ٢٠ ألف مثلث) مش مكانها في الشارع.
	var _lod_p: String = path.get_basename() + "_lod.glb"
	if ResourceLoader.exists(_lod_p):
		path = _lod_p
	# ٢٨-١٢ (main ١٤:١٤): مفيش .import للملفات الجديدة، فبنقرا الـGLB وقت التشغيل
	# بـGLTFDocument بدل خط الاستيراد (بيشتغل على البيلد كمان).
	var inst: Node = null
	var ps = load(path)
	if ps != null:
		inst = ps.instantiate()
	if inst == null:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var abs_p: String = ProjectSettings.globalize_path(path)
		var err: int = doc.append_from_file(abs_p, st)
		if err != OK:
			return []
		inst = doc.generate_scene(st)
	if inst == null:
		return []
	var mis: Array = inst.find_children("*", "MeshInstance3D", true, false)
	var out: Array = []
	if mis.is_empty():
		inst.queue_free()
		return out
	if mis.size() == 1:
		var mi := mis[0] as MeshInstance3D
		if mi.mesh != null:
			out = [mi.mesh, _share_material(mi.get_active_material(0))]
		inst.queue_free()
		return out
	# ٢٩-١٢: الموديل اللي فيه أكتر من ميش (البرميل: حديدة + خشب + خشب) كان بيتاخد
	# أول ميش بس ⇒ برميل أسود من غير جسم خشب. بندمج كل الأسطح بموادها.
	var am := ArrayMesh.new()
	for _mi3 in mis:
		var _m3 := _mi3 as MeshInstance3D
		if _m3 == null or _m3.mesh == null:
			continue
		var _xf: Transform3D = _m3.transform
		for _s3 in _m3.mesh.get_surface_count():
			var _arr: Array = _m3.mesh.surface_get_arrays(_s3)
			var _vf: PackedVector3Array = _arr[Mesh.ARRAY_VERTEX]
			for _vi in _vf.size():
				_vf[_vi] = _xf * _vf[_vi]
			_arr[Mesh.ARRAY_VERTEX] = _vf
			if _arr[Mesh.ARRAY_NORMAL] != null:
				var _nf: PackedVector3Array = _arr[Mesh.ARRAY_NORMAL]
				for _ni in _nf.size():
					_nf[_ni] = (_xf.basis * _nf[_ni]).normalized()
				_arr[Mesh.ARRAY_NORMAL] = _nf
			var _mat: Material = _m3.get_active_material(_s3)
			if _mat == null:
				_mat = _m3.mesh.surface_get_material(_s3)
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arr)
			am.surface_set_material(am.get_surface_count() - 1, _share_material(_mat))
	if am.get_surface_count() == 0:
		inst.queue_free()
		return []
	out = [am, null]
	inst.queue_free()
	return out


func _rss_mb() -> int:
	# ٢٨-١٢ (main ١٩:٢٢): VmRSS من النواة — العدّاد الرسمي للمشروع.
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1
	var out := -1
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmRSS:"):
			for part in l.split(" ", false):
				if part.is_valid_int():
					out = int(part) / 1024
					break
			break
	f.close()
	return out


func make_street_props() -> void:
	var t0 := Time.get_ticks_msec()
	var _rss0 := _rss_mb()
	print("MEM phase=street_props_start mb=", _rss0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# ٢٨-١٢ (main ١٩:٤٦): منع تراكب البروب — شبكة ٢ م، وكل بروب بيتشيّك على جيرانه.
	var _grid: Dictionary = {}
	var _plist: Array = []

	# name · file · weight · (اختياري) مسطّح على الأرض
	var kinds: Array = [
		{"n": "crate", "f": "street-crate", "w": 1.0},
		{"n": "barrel", "f": "street-barrel", "w": 0.8},
		{"n": "jar", "f": "street-jar", "w": 1.3},
		{"n": "sack", "f": "street-sack", "w": 0.9},
		{"n": "bench", "f": "street-bench", "w": 0.5},
		{"n": "rug", "f": "street-rug", "w": 0.35, "flat": true},
		{"n": "cart", "f": "street-cart2", "w": 0.16},
		{"n": "hay", "f": "street-hay", "w": 0.4},
		# ٢٨-١٢ (main ١٨:١٦): دفعة Neo City — نسخ LOD خفيفة ولافتات فاضية (بدون كتابة).
		{"n": "crates_a", "f": "prop_crates_a", "w": 0.55},
		{"n": "crates_b", "f": "prop_crates_b", "w": 0.45},
		{"n": "boxes", "f": "prop_boxes", "w": 0.45},
		{"n": "containers", "f": "prop_containers", "w": 0.30},
		{"n": "umbrella", "f": "prop_umbrella", "w": 0.22, "wall_only": true},
		{"n": "cart_lod", "f": "prop_cart_lod", "w": 0.10},
		{"n": "ac_unit", "f": "prop_ac_unit_lod", "w": 0.35},
		{"n": "neon_a", "f": "prop_neon_a_blank", "w": 0.18, "wall_only": true},
		{"n": "neon_c", "f": "prop_neon_c_blank", "w": 0.18, "wall_only": true},
	]
	var buckets: Array = []
	var mats: Array = []
	var names: Array = []
	for _k in kinds:
		var _g: Array = _glb_mesh(DIR + str(_k["f"]) + ".glb")
		if _g.is_empty():
			print("STREET_PROP missing=", _k["f"])
			buckets.append([])
			mats.append(null)
			names.append(str(_k["n"]))
			continue
		buckets.append([])
		mats.append(_g[1])
		names.append(str(_k["n"]))
		(_k as Dictionary)["mesh"] = _g[0]
		# ٢٨-١٢ (main ١٩:٤٨): إزاحة رأسية من AABB الميش نفسه — بعض الموديلات
		# هندستها تحت أو فوق نقطة الأصل، فكانت بتغرق أو تطير.
		(_k as Dictionary)["miny"] = ((_g[0] as Mesh).get_aabb().position.y if _g[0] != null else 0.0)

	# ٢٩-١٢ (main): التلاتة دول مش أرض — اللافتتين min_y ٠٫٤٠/٠٫٣٠ والمظلة على واجهة محل.
	# على الأرض بيبقوا طايرين ومقلوبين، فبيتشالوا من التوزيع الأرضي لحد ما نوع تركيب الحيطة يتعمل.
	var _wall_only := 0
	for _kw in kinds:
		if bool((_kw as Dictionary).get("wall_only", false)):
			_wall_only += 1
	print("PROP skipped wall_only=", _wall_only)
	var spots := 0
	for _hs in (H.game.house_spots as Array):
		if rng.randf() > 0.92:
			continue
		var _hv: Vector3 = _hs as Vector3
		var _ang: float = rng.randf() * TAU
		# البيت عرضه ٥٫٨–٧٫٤ م ⇒ أي نقطة أقرب من نصف عرضه جوّه الحيطة. بنمشي لبرّه.
		var _px: float = 0.0
		var _pz: float = 0.0
		var _ok := false
		# ٢٨-١٢ (main ١٤:٢٦): من ٢٫٥ لـ٦ م — أقرب لحرف الطريق عشان تبان في الكادر.
		var _d: float = 2.5
		while _d <= 6.0:
			_px = _hv.x + cos(_ang) * _d
			_pz = _hv.z + sin(_ang) * _d
			if not H.game._near_house(Vector3(_px, 0.0, _pz), 2.2):
				_ok = true
				break
			_d += 0.25
		if not _ok:
			continue
		var _pile: int = rng.randi_range(2, 4)
		for _pi in _pile:
			var _kx: float = _px + rng.randf_range(-1.1, 1.1)
			var _kz: float = _pz + rng.randf_range(-1.1, 1.1)
			if H.game._near_house(Vector3(_kx, 0.0, _kz), 2.0):
				continue
			var _tot := 0.0
			for _kk in kinds:
				_tot += float(_kk["w"])
			var _r: float = rng.randf() * _tot
			var _pick := 0
			for _ki in kinds.size():
				_r -= float(kinds[_ki]["w"])
				if _r <= 0.0:
					_pick = _ki
					break
			if bool((kinds[_pick] as Dictionary).get("wall_only", false)):
				continue
			if (kinds[_pick] as Dictionary).get("mesh", null) == null:
				continue
			var _mesh: Mesh = (kinds[_pick] as Dictionary)["mesh"]
			var _sz3: Vector3 = _mesh.get_aabb().size
			var _sc: float = rng.randf_range(0.92, 1.12)
			var _miny: float = float((kinds[_pick] as Dictionary).get("miny", 0.0))
			var _y: float = float(H.game.height_at(_kx, _kz)) - _miny * _sc
			var _flat: bool = bool((kinds[_pick] as Dictionary).get("flat", false))
			if _flat:
				_sc = rng.randf_range(0.95, 1.1)
				_y += 0.012
			var _xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(_sc, _sc, _sc)),
				Vector3(_kx, _y, _kz))
			var _rad: float = maxf(_sz3.x, _sz3.z) * 0.5 * _sc * 1.18
			# ٢٩-١٢: الخلية كانت ٢ م والفصح ±١ خلية، ونصف قطر السجادة ١٫٥ م
			# ⇒ الجار على ٣ م كان بيتفوّت والبروب بيتداخل (min_edge_gap = -1.17 م).
			# ٦ م = أكبر من (أكبر نصف قطر × ٢) بفرق أمان.
			var _gc := Vector2i(int(floor(_kx / 6.0)), int(floor(_kz / 6.0)))
			var _hit := false
			for _dx in range(-1, 2):
				for _dz in range(-1, 2):
					var _gk := Vector2i(_gc.x + _dx, _gc.y + _dz)
					if not _grid.has(_gk):
						continue
					for _pi2 in (_grid[_gk] as Array):
						var _e2: Array = _plist[int(_pi2)] as Array
						var _p2: Vector3 = _e2[0] as Vector3
						if Vector2(_p2.x - _kx, _p2.z - _kz).length() < (_rad + float(_e2[1])):
							_hit = true
							break
					if _hit:
						break
				if _hit:
					break
			if _hit:
				continue
			_plist.append([Vector3(_kx, _y, _kz), _rad, str((kinds[_pick] as Dictionary)["n"])])
			if not _grid.has(_gc):
				_grid[_gc] = []
			(_grid[_gc] as Array).append(_plist.size() - 1)
			(buckets[_pick] as Array).append(_xf)
			spots += 1

	# ٢٩-١٢: قياس التقارب — أقرب مسافة بين مركزين، وكام زوج أقل من ٠٫٥ م، وأقل فراغ بين الحدود.
	var _mind := 1.0e9
	var _pairs05 := 0
	var _mingap := 1.0e9
	for _a in range(_plist.size()):
		var _pa: Array = _plist[_a]
		for _b in range(_a + 1, _plist.size()):
			var _pb: Array = _plist[_b]
			var _dd: float = Vector2((_pa[0] as Vector3).x - (_pb[0] as Vector3).x, (_pa[0] as Vector3).z - (_pb[0] as Vector3).z).length()
			if _dd < _mind:
				_mind = _dd
			if _dd < 0.5:
				_pairs05 += 1
			var _gap: float = _dd - float(_pa[1]) - float(_pb[1])
			if _gap < _mingap:
				_mingap = _gap
	var _cnt := ""
	for _kj in kinds.size():
		var _bk: Array = buckets[_kj]
		if not _bk.is_empty():
			_cnt += "%s=%d " % [names[_kj], _bk.size()]
	print("PROP_KINDS ", _cnt)
	# ٢٩-١٢ (main): أقرب ٥ بروب للاعب + الكثافة لكل ١٠٠ م²
	var _pp2 = H.game.player
	if _pp2 != null:
		var _near: Array = []
		for _e in _plist:
			var _p3: Vector3 = (_e as Array)[0]
			_near.append([Vector2(_p3.x - _pp2.global_position.x, _p3.z - _pp2.global_position.z).length(),
				str((_e as Array)[2]), _p3])
		_near.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		for _j2 in mini(5, _near.size()):
			var _n2: Array = _near[_j2]
			var _pv: Vector3 = _n2[2]
			print("PROP_NEAR #", _j2 + 1, " kind=", _n2[1], " d_m=", snappedf(float(_n2[0]), 0.01),
				" at=", snappedf(_pv.x, 0.1), ",", snappedf(_pv.z, 0.1))
	var _area_m2: float = pow(H.game.HALF * 2.0, 2)
	print("PROP_DENSITY n=", _plist.size(), " map_km2=", snappedf(_area_m2 / 1000000.0, 2),
		" per_100m2=", snappedf(float(_plist.size()) / (_area_m2 / 100.0), 0.001))
	print("PROP_SPACING n=", _plist.size(), " min_center_m=", snappedf(_mind, 0.01),
		" pairs_lt_050=", _pairs05, " min_edge_gap_m=", snappedf(_mingap, 0.01))
	print("MEM phase=street_props_after_meshes mb=", _rss_mb(), " drss=", _rss_mb() - _rss0,
		" kinds=", kinds.size(), " spots=", spots)
	var draws := 0
	var total := 0
	for _ki2 in kinds.size():
		var _arr: Array = buckets[_ki2]
		var _mesh2 = (kinds[_ki2] as Dictionary).get("mesh", null)
		if _mesh2 == null or _arr.is_empty():
			continue
		var _mm := MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_3D
		_mm.mesh = _mesh2 as Mesh
		_mm.instance_count = _arr.size()
		var _min_y := 9999.0
		var _max_y := -9999.0
		for _i in _arr.size():
			var _t: Transform3D = _arr[_i] as Transform3D
			_mm.set_instance_transform(_i, _t)
			var _gy: float = float(H.game.height_at(_t.origin.x, _t.origin.z))
			var _dy: float = _t.origin.y - _gy
			_min_y = minf(_min_y, _dy)
			_max_y = maxf(_max_y, _dy)
		var _mi := MultiMeshInstance3D.new()
		_mi.name = "street_prop_" + str(names[_ki2])
		_mi.multimesh = _mm
		if mats[_ki2] != null:
			_mi.material_override = mats[_ki2] as Material
		# ٢٨-١٢ (main ٢٠:٥٤): بروبس الشارع مش محتاجة باس ظل.
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(_mi)
		draws += 1
		total += _arr.size()
		var _sz: Vector3 = (_mesh2 as Mesh).get_aabb().size
		print("STREET_PROP kind=", names[_ki2], " n=", _arr.size(), " size_m=", _sz,
			" base_min_y=", snappedf(_min_y, 0.001), " base_max_y=", snappedf(_max_y, 0.001))
	# ٢٨-١٢ (main ١٩:٤٤): قياس التراكب — بروب×بروب وبروب×أرض. أرقام مش تقدير.
	var _ovl := 0
	var _aabb_only := 0
	var _cells: Dictionary = {}
	var _box: Array = []
	var _box_pos: Array = []
	var _idx2: Array = []
	for _ki3 in kinds.size():
		var _m3 = (kinds[_ki3] as Dictionary).get("mesh", null)
		if _m3 == null:
			continue
		var _ab: AABB = (_m3 as Mesh).get_aabb()
		for _t3 in buckets[_ki3]:
			var _xf3: Transform3D = _t3 as Transform3D
			var _w3: AABB = _xf3 * _ab
			_idx2.append(_ki3)
			_box.append(_w3)
			_box_pos.append(_xf3.origin)
			var _cx3: int = int(floor(_w3.get_center().x / 4.0))
			var _cz3: int = int(floor(_w3.get_center().z / 4.0))
			var _k3 := Vector2i(_cx3, _cz3)
			if not _cells.has(_k3):
				_cells[_k3] = []
			(_cells[_k3] as Array).append(_box.size() - 1)
	for _k4 in _cells.keys():
		var _lst: Array = _cells[_k4]
		for _p4 in range(_lst.size()):
			for _q4 in range(_p4 + 1, _lst.size()):
				var _a4: AABB = _box[int(_lst[_p4])] as AABB
				var _b4: AABB = _box[int(_lst[_q4])] as AABB
				if _a4.intersects(_b4):
					# ٢٨-١٢ (main ١٩:٥١): الـAABB بيتقاطع لأشكال مش مربعة. الحكم النهائي
					# مسافة بين كرتين محيطيتين بالميش الحقيقي — مش الصندوق.
					var _ra: float = (_a4.size.x + _a4.size.y + _a4.size.z) / 6.0
					var _rb: float = (_b4.size.x + _b4.size.y + _b4.size.z) / 6.0
					var _d4: float = (_a4.get_center() - _b4.get_center()).length()
					if _d4 < (_ra + _rb) * 0.95:
						_ovl += 1
					_aabb_only += 1
	var _below := 0
	var _above := 0
	for _n5 in _box.size():
		var _bb5: AABB = _box[_n5] as AABB
		var _pp5: Vector3 = _box_pos[_n5] as Vector3
		var _gy5: float = float(H.game.height_at(_pp5.x, _pp5.z))
		if _bb5.position.y < _gy5 - 0.05:
			_below += 1
		elif _bb5.position.y > _gy5 + 0.35:
			_above += 1
	print("PROP_OVERLAP shape_pairs=", _ovl, " aabb_pairs=", _aabb_only, " props=", _box.size(),
		" sunk=", _below, " floating=", _above)
	print("STREET_PROPS total=", total, " draws=", draws, " candidates=", spots,
		" ms=", Time.get_ticks_msec() - t0)
	print("MEM phase=street_props_end mb=", _rss_mb(), " drss=", _rss_mb() - _rss0,
		" tex_cache=", _tex_shared.size(), " tex_reused=", _tex_reused)
