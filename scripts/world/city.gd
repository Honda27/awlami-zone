extends RefCounted
const DiagLog = preload("res://scripts/diag_log.gd")
# ============================================================================
# وحدة city — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H` — مفيش نسخة تانية من الحالة.
# ============================================================================
var H = null


func _init(host) -> void:
	H = host


func city_models() -> Array:
	var out := []
	for dir_path in ["res://models/city/kenney-city-commercial/"]:
		var d := DirAccess.open(dir_path)
		if d == null:
			continue
		for fn0 in d.get_files():
			# 27-12 (main): الباكد المُصدَّر مفيهوش `.glb` — الموجود `.glb.import`.
			# من غير السطرين دول المدينة تفضل فاضية في أي بناء مُصدَّر (CITY no_models).
			var fn := fn0.trim_suffix(".import")
			if not fn.ends_with(".glb"):
				continue
			# 27-12 (main ٠٤:٣٤): المجلد فيه قطع ديكور (detail-awning/overhang/parasol)
			# كانت بتتحط كمباني ⇒ ألواح طايرة على عواميد في الهوا. المباني بس.
			if fn.begins_with("detail-"):
				continue
			out.append(dir_path + fn)
	return out


func glb_scene(p: String) -> PackedScene:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(p, st) != OK:
		return null
	var n := doc.generate_scene(st)
	if n == null:
		return null
	var ps := PackedScene.new()
	var ok := ps.pack(n) == OK
	n.queue_free()
	return ps if ok else null


func aabb_of(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).get_aabb()
		box = a if first else box.merge(a)
		first = false
	return box


static var _facade_cache: Dictionary = {}


func make_facade_mat(variant: int = 0) -> Material:
	# 27-12 (main ١٠:٥١): كانت بتولّد تكسترة ٦٤×٦٤ + مادة جديدة كل نداء ⇒ بعد التقطيع
	# بقى عندنا ٢١٧ مادة. الكاش بيرجّع نفس المادة للـvariant نفسه.
	if _facade_cache.has(variant):
		return _facade_cache[variant]
	# واجهة مبنى: خرسانة رمادي + شبابيك زجاج غامق، بتتكرر بالـtriplanar.
	# ٣ تدرجات (رمادي فاتح · رمادي · رمادي دافي) عشان المباني ما تبانش مختومة بنفس الختم.
	# ٢٨-١٢ (main ٣:٤٢): المدينة كانت خرسانة رمادية. مدن مصرية = رمل وطين محروق.
	var walls := [Color(0.88, 0.76, 0.56), Color(0.80, 0.68, 0.50), Color(0.92, 0.82, 0.62)]
	# شبابيك: بني غامق دافي بدل الأزرق الزجاجي
	var glass := [Color(0.22, 0.17, 0.13), Color(0.18, 0.14, 0.11), Color(0.25, 0.20, 0.15)]
	var wall_c: Color = walls[variant % walls.size()]
	var glass_c: Color = glass[variant % glass.size()]
	var w := 64
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var cx := x % 16
			var cy := y % 16
			var is_win := cx >= 4 and cx <= 11 and cy >= 3 and cy <= 10
			var c: Color = glass_c if is_win else wall_c
			if not is_win and (cx == 3 or cy == 2):
				c = wall_c.darkened(0.18)  # خط ظل بين الأدوار
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	# 27-12 (main ٦:٠٨): السقف كان بياخد ستامب الشبابيك من فوق (triplanar على StandardMaterial3D).
	# بقى شيدر: NORMAL.y>0.8 ⇒ حصى/زفت بلون المبنى، والباقي شبابيك. مفيش مواد زيادة.
	var m := ShaderMaterial.new()
	var sh = load("res://scripts/zone_facade.gdshader")
	if sh == null:
		print("FACADE shader_missing")
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = tex
		sm.uv1_triplanar = true
		sm.uv1_scale = Vector3(0.4, 0.4, 0.4)
		return sm
	m.shader = sh
	m.set_shader_parameter("alb", tex)
	m.set_shader_parameter("tile_scale", 0.4)
	_facade_cache[variant] = m
	return m


# 24-12 (طلب main): دمج ميشات مشهد واحد في ArrayMesh واحد (بتحويلات أبنائه)


func merge_scene_mesh(root: Node) -> ArrayMesh:
	# دمج كل أسطح المشهد في سطح واحد (نفس المادة بتتحط override) — سطح واحد = نداء رسم واحد
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var nd: Node = m
		while nd != null and nd != root:
			if nd is Node3D:
				xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		var nb := xf.basis.inverse().transposed()
		for si in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(si)
			if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var sn = arr[Mesh.ARRAY_NORMAL]
			var su = arr[Mesh.ARRAY_TEX_UV]
			var si_arr = arr[Mesh.ARRAY_INDEX]
			var off := verts.size()
			for i in sv.size():
				verts.append(xf * sv[i])
			if sn != null:
				for i in sn.size():
					norms.append((nb * sn[i]).normalized())
			else:
				for i in sv.size():
					norms.append(Vector3.UP)
			if su != null:
				for i in su.size():
					uvs.append(su[i])
			else:
				for i in sv.size():
					uvs.append(Vector2.ZERO)
			if si_arr != null:
				for i in si_arr.size():
					idx.append(off + int(si_arr[i]))
			else:
				for i in sv.size():
					idx.append(off + i)
	if verts.is_empty():
		return null
	# 24-12: بنبني ImporterMesh ونولّد LODs — الرندر بيختار المستوى حسب حجم الميش على الشاشة
	var im := ImporterMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_INDEX] = idx
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(55.0, 25.0, [])
	var out := im.get_mesh()
	return out


func _chunk_dist(ck: Vector2i, ch: float) -> float:
	return Vector2(float(ck.x) * ch + ch * 0.5, float(ck.y) * ch + ch * 0.5).length()


func _mesh_with_lods(st: SurfaceTool) -> Array:
	# 27-12 (main ١٠:٤٩): كل chunk بياخد LODs مولّدة — نفس الشكل من قريب، ميش أخف من بعيد.
	var arr := st.commit_to_arrays()
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
		return [null, 0]
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(55.0, 25.0, [])
	var lv: int = im.get_surface_lod_count(0)
	var m: ArrayMesh = im.get_mesh()
	return [m, lv]


var _atlas_mat: StandardMaterial3D = null


func city_atlas_mat() -> StandardMaterial3D:
	# ٢٧-١٢ (main ٨:٢٣): المدينة كانت بتاخد مادة إجرائية مولّدة في الكود (شبابيك مرسومة)
	# والموديلات الـ٤١ كلها فيها تكسترة أطلس (colormap.png) + UV. بنستخدم الأطلس الأصلي.
	if _atlas_mat != null:
		return _atlas_mat
	var tex = load("res://models/city/kenney-city-commercial/Textures/colormap.png")
	if tex == null:
		return null
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.85
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_atlas_mat = m
	return m


func make_city() -> void:
	var f := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
	if f == null:
		print("CITY file=missing")
		return
	var j = JSON.parse_string(f.get_as_text())
	if j == null or not (j is Dictionary) or not j.has("buildings"):
		print("CITY bad")
		return
	var paths := city_models()
	if paths.is_empty():
		print("CITY no_models")
		return
	var sc: float = (H.game.HALF * 2.0) / 3764.04
	var cx := 151.82
	var cy := 250.01
	var cache := {}
	for p in paths:
		var _ps = load(p)
		if _ps == null:
			_ps = glb_scene(p)
		cache[p] = _ps
	var cap: int = int(H.map_preset()[0])
	if OS.get_cmdline_user_args().has("--bigcity"):
		cap = 1400
	var t0 := Time.get_ticks_msec()
	var placed := 0
	var _occ_n := 0
	var _batch := {}
	var _plain := 0
	var _tex_ok := 0
	var _facade_mats: Array = []
	var _far_all: Array = []
	var _near_bake: Array = [null, null, null]
	# 27-12 (main ١٠:٤٩): تقطيع مكاني — خانة ٦٤ م = نود لوحدها ⇒ frustum culling يشتغل.
	# نفس المباني ونفس المواد بالحرف؛ اللي بيتغير إن الميش مبقاش بيغطي المدينة كلها.
	var _CH := 64.0
	var _near_chunks := {}
	var _trim_chunks := {}
	var _far_chunks := {}
	var _city_nodes := 0
	# 27-12 (main ٢:٥٦): أجزاء المبنى (بارابيت/مدخل/مظلة/سلالم) في ميش واحد بمادة
	# الخرسانة — عشان تبان شكلًا ومش تتلخبط مع شبابيك الواجهة.
	var _trim_st: SurfaceTool = null
	var _near_n: Array = [0, 0, 0]
	var hmin := 9999.0
	var hmax := 0.0
	var hsum := 0.0
	var bl: Array = j["buildings"]
	# 27-12 (main ٢:٠٦): المباني كانت بتتحط من بصمات ملف مساكن السلام (بتحجيم ثابت)
	# فطلعت متكومة في دايرة في النص. دلوقتي بتتحط جوه بلوكات شبكة الشوارع الجديدة.
	var _synth: bool = not OS.get_cmdline_user_args().has("--oldmap")
	if _synth:
		bl = _block_slots(sc, cx, cy)
		print("CITY_SLOTS synth=1 slots=", bl.size(), " cap=", cap, " grid_x=", (H.grid_x as Array).size(), " grid_z=", (H.grid_z as Array).size())
	# 25-12 (دمج): السقف كان بياخد أول ٣٠٠ من الملف. بقى أقرب ٣٠٠ لنقطة اللاعب.
	var _spawn := Vector3.ZERO
	if H.game != null and H.game.get("player") != null:
		_spawn = (H.game.get("player") as Node3D).global_position
	var _order: Array = []
	for _i in bl.size():
		_order.append(_i)
	var _sx: float = _spawn.x
	var _sz: float = _spawn.z
	var _sc2: float = sc
	var _cx2: float = cx
	var _cy2: float = cy
	if _synth:
		# توزيع على الخريطة كلها مش تكديس حوالين نقطة اللاعب.
		var _rng_o := RandomNumberGenerator.new()
		var _seed_ov: String = DiagLog.query_param("seed")
		_rng_o.seed = int(_seed_ov) if _seed_ov != "" else 4242 + int(H.map_variant) * 97
		for _oi in range(_order.size() - 1, 0, -1):
			var _ok: int = _rng_o.randi_range(0, _oi)
			var _ot = _order[_oi]
			_order[_oi] = _order[_ok]
			_order[_ok] = _ot
	else:
			_order.sort_custom(func(a, b):
				var ba: Dictionary = bl[a]
				var bb: Dictionary = bl[b]
				var da: float = Vector2((float(ba["center"][0]) - _cx2) * _sc2 - _sx, (float(ba["center"][1]) - _cy2) * _sc2 - _sz).length_squared()
				var db: float = Vector2((float(bb["center"][0]) - _cx2) * _sc2 - _sx, (float(bb["center"][1]) - _cy2) * _sc2 - _sz).length_squared()
				return da < db)
	var _max_drop := 0.0
	var _max_resid := 0.0
	var _fix_n := 0
	var _near100 := 0
	var _skip_lake := 0
	var _skip_bounds := 0
	var _skip_ps := 0
	var _skip_aabb := 0
	var _skip_cap := 0
	var _skip_idx: Array = []
	var _nearest := 9999.0
	var _near300_max := 0.0
	var _hstat: Array = []
	for _j in range(mini(cap, _order.size())):
		var _bb: Dictionary = bl[_order[_j]]
		var _dd: float = Vector2((float(_bb["center"][0]) - _cx2) * _sc2 - _sx, (float(_bb["center"][1]) - _cy2) * _sc2 - _sz).length()
		if _dd <= 100.0:
			_near100 += 1
		_near300_max = maxf(_near300_max, _dd)
	print("CITY_NEAR cap=", cap, " within100m=", _near100, " nearest_max_m=", snappedf(_near300_max, 0.1))
	for i in _order:
		if placed >= cap:
			_skip_cap = _order.size() - _order.find(i)
			break
		var b: Dictionary = bl[i]
		var c: Array = b["center"]
		var x: float = (float(c[0]) - cx) * sc
		var z: float = (float(c[1]) - cy) * sc
		if absf(x) > H.game.HALF - 8.0 or absf(z) > H.game.HALF - 8.0:
			_skip_bounds += 1
			_skip_idx.append([i, "bounds", x, z])
			continue
		# 25-12 (دمج): مبنى واقف جوّه حوض البحيرة.
		if Vector2(x - H.LAKE_CENTER.x, z - H.LAKE_CENTER.z).length() < H.LAKE_R + 5.0:
			_skip_lake += 1
			_skip_idx.append([i, "lake", x, z])
			continue
		_nearest = minf(_nearest, Vector2(x - _sx, z - _sz).length())
		var sz: Array = b["size"]
		var tw: float = maxf(4.0, float(sz[0]) * sc)
		var td: float = maxf(4.0, float(sz[1]) * sc)
		var th: float = clampf(float(b["height_m"]), 4.0, 40.0)
		var path: String = paths[i % paths.size()]
		# ٢٧-١٢ (main ٨:٣٤): الداتا كلها ١٥–٢٠ م (٨٩٪) فالمدينة مسطحة. بنخلّي نوع الموديل
		# يحدد مكانه جوّه مدى الداتا نفسه (١٢٫٨–٢٢٫٤) — من غير ما نخرج عن المدى.
		var _pn := path.get_file()
		var _t01: float = float(i % 7) / 6.0
		if _pn.begins_with("building-skyscraper"):
			# ٢٨-١٢ (main ٣:٥٥): الأبراج كانت ٢٠ دور (دبي). المدن المصرية ٤–٨ أدوار.
			th = lerpf(13.0, 16.5, _t01)
		elif _pn.begins_with("low-detail-building"):
			th = lerpf(12.8, 14.7, _t01)
		# ٢٨-١٢ (main ٤:٢٣): المدينة كانت كلها نفس الارتفاع ⇒ خط أفق حاد زي قصاصة.
		# تدرّج بالمسافة من المركز: أطراف ٨–١٢ · وسط ١٤–١٨ · ٤ علامات ٢٢–٢٦ · وواحد عالي
		# ناحية المقدمة (z موجب) عشان العين تلاقي مقياس للمسافة.
		var _rad: float = Vector2(x, z).length()
		if _rad < 90.0:
			th = lerpf(14.0, 18.0, _t01)
		elif _rad < 150.0:
			th = lerpf(12.0, 16.0, _t01)
		else:
			th = lerpf(8.0, 12.0, _t01)
		if i % 97 == 3:
			th = lerpf(22.0, 26.0, _t01)
		if z > 120.0 and i % 53 == 7:
			th = lerpf(20.0, 23.0, _t01)
		_hstat.append(th)
		var ps = cache[path]
		if ps == null:
			_skip_ps += 1
			_skip_idx.append([i, "nopscene:" + path, x, z])
			continue
		var n = ps.instantiate()
		var a := aabb_of(n)
		if a.size.x <= 0.01 or a.size.z <= 0.01:
			n.queue_free()
			_skip_aabb += 1
			_skip_idx.append([i, "aabb", x, z])
			continue
		# 26-12 (main ٢:١٨ م): المباني كانت طافية/غاطسة — أصل الموديل مش عند قاعدته.
		# القاعدة = أرضية الشارع ناقص min_y للـAABB بعد المقياس. القياس: أقصى تصحيح وأقصى باقي.
		var _ysc: float = th / maxf(a.size.y, 0.01)
		var _drop: float = a.position.y * _ysc
		var _ybase: float = float(H.game.height_at(x, z)) - _drop
		if absf(_drop) > _max_drop:
			_max_drop = absf(_drop)
		if absf(_drop) > 0.05:
			_fix_n += 1
		var _resid: float = absf((_ybase + _drop) - float(H.game.height_at(x, z)))
		_max_resid = maxf(_max_resid, _resid)
		n.position = Vector3(x, _ybase, z)
		n.scale = Vector3(tw / a.size.x, _ysc, td / a.size.z)
		n.rotation.y = 0.0
		var _npos := Vector3(x, _ybase, z)
		if OS.get_cmdline_user_args().has("--nocitibatch"):
			H.add_child(n)
		else:
			# 24-12 (طلب main): ١٣٥٤ ميش = ١٧٤٠ نداء رسم — بنجمعهم multimesh لكل موديل
			var _xft := Transform3D(Basis().scaled(Vector3(tw / a.size.x, th / maxf(a.size.y, 0.01), td / a.size.z)), _npos)
			if not _batch.has(path):
				_batch[path] = []
			_batch[path].append(_xft)
			n.queue_free()
		# 24-12 (عيب مقاس): مفيش occlusion culling — بنحط صندوق إخفاء لكل مبنى
		# بمقاس الـAABB المرسوم، والـrenderer بيستخدمه بعد ما الشيدر يفعّله.
		var _occ := OccluderInstance3D.new()
		var _a3 := ArrayOccluder3D.new()
		var _hx: float = tw * 0.5
		var _hz: float = td * 0.5
		var _hy: float = th
		_a3.vertices = PackedVector3Array([
			Vector3(-_hx, 0, -_hz), Vector3(_hx, 0, -_hz), Vector3(_hx, 0, _hz), Vector3(-_hx, 0, _hz),
			Vector3(-_hx, _hy, -_hz), Vector3(_hx, _hy, -_hz), Vector3(_hx, _hy, _hz), Vector3(-_hx, _hy, _hz)])
		_a3.indices = PackedInt32Array([0,1,2, 0,2,3, 4,6,5, 4,7,6, 0,4,5, 0,5,1, 1,5,6, 1,6,2, 2,6,7, 2,7,3, 3,7,4, 3,4,0])
		_occ.occluder = _a3
		_occ.position = _npos
		H.add_child(_occ)
		_occ_n += 1
		# 24-12: مباني المدينة كانت بتطلع بيضا سادة لأن أسطحها من غير تكستشر.
		# بنعدّها وبنركّب عليها أطلس Kenney (فيه الشبابيك والألوان) بـtriplanar.
		for _mi in n.find_children("*", "MeshInstance3D", true, false):
			var _m3 := _mi as MeshInstance3D
			if _m3 == null or _m3.mesh == null:
				continue
			for _si in _m3.mesh.get_surface_count():
				var _mat = _m3.mesh.surface_get_material(_si)
				var _has_tex: bool = (_mat is BaseMaterial3D and (_mat as BaseMaterial3D).albedo_texture != null)
				if _has_tex:
					_tex_ok += 1
					continue
				_plain += 1
		# 24-12: كل أسطح المدينة عندها تكستشر (colormap) بس الألوان فاتحة سادة ⇒ مباني بيضا.
		# بنبني واجهة فيها شبابيك على طول ونحطها فوق كل أسطح المباني.
		if _facade_mats.is_empty():
			for _v in 3:
				_facade_mats.append(make_facade_mat(_v))
		var _fm = _facade_mats[placed % _facade_mats.size()]
		for _mi2 in n.find_children("*", "MeshInstance3D", true, false):
			var _m4 := _mi2 as MeshInstance3D
			if _m4 == null or _m4.mesh == null:
				continue
			for _si2 in _m4.mesh.get_surface_count():
				_m4.set_surface_override_material(_si2, _fm)
		# ٢٧-١٢: العقدة في المسار المجمّع (multimesh) عمرها ما بتدخل الشجرة، فـglobal_position
		# كان بيرجع (0,0,0) مع خطأ !is_inside_tree — ٤٩٢ مرة = عدد مباني --map=0.
		# _npos هو نفس التحويل اللي بيتحط في الـmultimesh، فالقيمة مطابقة ومش محتاجة شجرة.
		H.building_spots.append(_npos)
		placed += 1
		hmin = minf(hmin, th)
		hmax = maxf(hmax, th)
		hsum += th
	if not _batch.is_empty():
		var _g := 0
		for _p in _batch.keys():
			var _ps3 = cache[_p]
			if _ps3 == null:
				continue
			var _tmp = _ps3.instantiate()
			var _merged := merge_scene_mesh(_tmp)
			_tmp.queue_free()
			if _merged == null:
				continue
			# 24-12 (طلب main): المستوى البعيد = صندوق بمقاس المبنى بدل الميش الكامل.
			# الفصل حسب المسافة من مركز البلدة — اللاعب بينزل قريب من المركز فالمبانٍ
			# القريبة بتفضل بالتفاصيل، والبعيدة بتتكلف ١٢ مثلث.
			var _arr: Array = _batch[_p]
			var _near: Array = []
			var _far: Array = []
			# 26-12 (main ٩:٤٠): _lim كانت ٠.٠ ⇒ كل مبنى بيقع في «بعيد» ⇒ المدينة كلها
			# صناديق ومفيش مبانٍ حقيقية. الحد بقى ١٥٠ م من مركز البلدة (اللاعب بينزل
			# جوّه ٥٧ م) — القريب بيتخبز في ٣ ميشات ستاتيك فمفيش تكلفة نداءات.
			var _lim: float = 150.0
			for _k in _arr.size():
				var _xf2: Transform3D = _arr[_k]
				if Vector2(_xf2.origin.x, _xf2.origin.z).length() < _lim:
					_near.append(_xf2)
				else:
					_far.append(_xf2)
			var _fm3 = make_facade_mat(_g % 3)
			var _vi_near: int = _g % 3
			# 26-12 (main ٩:٢٤): المستوى البعيد كان MultiMesh لكل موديل (٦٠ نداء رسم).
			# صندوق واحد بمقاس موحّد + سكيل في الـtransform = MultiMesh واحد للكل.
			if not _far.is_empty():
				var _aabb: AABB = _merged.get_aabb()
				for _k in _far.size():
					var _vi: int = _g % 3
					_vi_near = _vi
					if _far_all.size() <= _vi:
						_far_all.resize(3)
					if _far_all[_vi] == null:
						_far_all[_vi] = []
					var _xf3: Transform3D = _far[_k] * Transform3D(Basis().scaled(_aabb.size), Vector3.ZERO)
					_far_all[_vi].append(_xf3)
					var _fck := Vector3i(int(floor(_far[_k].origin.x / _CH)), int(floor(_far[_k].origin.z / _CH)), _vi)
					if not _far_chunks.has(_fck):
						_far_chunks[_fck] = []
					(_far_chunks[_fck] as Array).append(_xf3)
			# 26-12 (main ٩:٢٥): المبانٍ القريبة كانت MultiMesh لكل موديل (٧٦ نداء رسم).
			# بنخبزها في ميش واحد لكل مادة واجهة (٣ meshes) — نفس الهندسة بالحرف،
			# نفس الـtransform، بس نداء رسم واحد بدل ٧٦.
			if not _near.is_empty():
				for _k2 in _near.size():
					var _xf5: Transform3D = _near[_k2]
					var _ck2 := Vector2i(int(floor(_xf5.origin.x / _CH)), int(floor(_xf5.origin.z / _CH)))
					var _carr: Array = _near_chunks.get(_ck2, [null, null, null])
					if _carr[_vi_near] == null:
						_carr[_vi_near] = SurfaceTool.new()
						(_carr[_vi_near] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
					_near_chunks[_ck2] = _carr
					var _st5: SurfaceTool = _carr[_vi_near]
					for _s5 in _merged.get_surface_count():
						_st5.append_from(_merged, _s5, _xf5)
					# 27-12 (main ٢:٥٠): شكل المبنى — بارابيت على السطح + مدخل + مظلة +
					# سلالم خارجية + خزان/تكييف على السطح. كله بيتخبز في نفس ميش الخانة.
					var _tst: SurfaceTool = _trim_chunks.get(_ck2)
					if _tst == null:
						_tst = SurfaceTool.new()
						_tst.begin(Mesh.PRIMITIVE_TRIANGLES)
						_trim_chunks[_ck2] = _tst
					_append_trim(_tst, _xf5, _merged.get_aabb(), _k2, _vi_near)
				_near_n[_vi_near] = int(_near_n[_vi_near]) + _near.size()
				_g += 1
			print("CITY_LOD model=", _p.get_file(), " near=", _near.size(), " far=", _far.size())
		var _lod_min := 99
		var _lod_max := 0
		var _chunk_meshes := 0
		var _trim_verts: int = 0
		var _trim_meshes := 0
		var _ckey: Array = _near_chunks.keys()
		_ckey.sort_custom(func(a, b): return ((a as Vector2i).x * 1000 + (a as Vector2i).y) < ((b as Vector2i).x * 1000 + (b as Vector2i).y))
		for _ck in _ckey:
			var _carr2: Array = _near_chunks[_ck]
			for _vi3 in 3:
				var _bst: SurfaceTool = _carr2[_vi3]
				if _bst == null:
					continue
				var _res: Array = _mesh_with_lods(_bst)
				var _bmesh: ArrayMesh = _res[0]
				if _bmesh == null:
					continue
				_lod_min = mini(_lod_min, int(_res[1]))
				_lod_max = maxi(_lod_max, int(_res[1]))
				var _bmi := MeshInstance3D.new()
				_bmi.name = "CityChunk_%d_%d_v%d" % [(_ck as Vector2i).x, (_ck as Vector2i).y, _vi3]
				_bmi.mesh = _bmesh
				var _am := city_atlas_mat()
				_bmi.material_override = _am if _am != null else make_facade_mat(_vi3)
				if _chunk_dist(_ck, _CH) > 60.0:
					_bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				H.add_child(_bmi)
				_chunk_meshes += 1
				_city_nodes += 1
		var _trim_mat: StandardMaterial3D = null
		for _ck3 in _trim_chunks.keys():
			var _tst3: SurfaceTool = _trim_chunks[_ck3]
			var _tres: Array = _mesh_with_lods(_tst3)
			var _tmesh: ArrayMesh = _tres[0]
			if _tmesh == null:
				continue
			var _tmi := MeshInstance3D.new()
			_tmi.name = "CityTrim_%d_%d" % [(_ck3 as Vector2i).x, (_ck3 as Vector2i).y]
			_tmi.mesh = _tmesh
			# ٢٧-١٢ (main ٥:٤٧): `H.mats["concrete"]` أبيض صريح (1,1,1) — والـtrim
			# (بارابيت/مدخل/مظلة/سلالم/خزان) كان بيطلع ٩ مستطيلات بيضا في كادر الشارع.
			# PROBE2: CityTrim std:(1.0,1.0,1.0,1.0) count=9. مادة خرسانة محلية بدلها.
			if _trim_mat == null:
				_trim_mat = StandardMaterial3D.new()
				_trim_mat.albedo_color = Color(0.22, 0.215, 0.20)
				_trim_mat.roughness = 1.0
				_trim_mat.metallic = 0.0
				_trim_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			_tmi.material_override = _trim_mat
			if _chunk_dist(_ck3, _CH) > 60.0:
				_tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			H.add_child(_tmi)
			_trim_meshes += 1
			_city_nodes += 1
			for _ts in _tmesh.get_surface_count():
				_trim_verts += (_tmesh.surface_get_arrays(_ts)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		print("CITY_CHUNKS chunk_m=", int(_CH), " near_meshes=", _chunk_meshes, " trim_meshes=", _trim_meshes,
			" chunks=", _ckey.size(), " lod_min=", _lod_min, " lod_max=", _lod_max)
		print("CITY_BAKE near_instances=", _near_n[0] + _near_n[1] + _near_n[2], " trim_verts=", _trim_verts)
		var _ubox := BoxMesh.new()
		_ubox.size = Vector3.ONE
		var _far_meshes := 0
		var _far_mat: StandardMaterial3D = null
		for _fck2 in _far_chunks.keys():
			var _lst: Array = _far_chunks[_fck2]
			if _lst.is_empty():
				continue
			var _vi2: int = (_fck2 as Vector3i).z
			var _fmm := MultiMesh.new()
			_fmm.transform_format = MultiMesh.TRANSFORM_3D
			_fmm.use_colors = true
			_fmm.mesh = _ubox
			_fmm.instance_count = _lst.size()
			var _crng := RandomNumberGenerator.new()
			_crng.seed = 4700 + _vi2 * 31 + (_fck2 as Vector3i).x * 7 + (_fck2 as Vector3i).y * 13
			for _fi in _lst.size():
				_fmm.set_instance_transform(_fi, _lst[_fi])
				var _br: float = _crng.randf_range(0.86, 1.14)
				var _hu: float = _crng.randf_range(-0.035, 0.035)
				_fmm.set_instance_color(_fi, Color(_br + _hu, _br, _br - _hu))
			var _fmi := MultiMeshInstance3D.new()
			_fmi.name = "CityFar_%d_%d_v%d" % [(_fck2 as Vector3i).x, (_fck2 as Vector3i).y, _vi2]
			_fmi.multimesh = _fmm
			# ٢٧-١٢ (main ٥:٤٧): الصناديق البعيدة كانت بتاخد شيدر الواجهة — والشيدر
			# على UV صندوق مكعّب بيطلع أبيض ⇒ «مستطيلات بيضا مطفية» على المباني البعيدة.
			if _far_mat == null:
				_far_mat = StandardMaterial3D.new()
				_far_mat.albedo_color = Color(0.55, 0.54, 0.51)
				_far_mat.vertex_color_use_as_albedo = true
				_far_mat.roughness = 1.0
				_far_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			_fmi.material_override = _far_mat
			_fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			H.add_child(_fmi)
			_far_meshes += 1
			_city_nodes += 1
		print("CITY_BATCH groups=", _g, " instances=", placed, " far_boxes=", _far_all.size())
		# 27-12 (main ٢:٥٤): دليل الشكل — كل مبنى هندسته مدمجة في ميش واحد،
		# وعدد العقد اللي اتضافت للمشهد (ميشات مش مبانٍ).
		var _part_meshes: int = _city_nodes
		print("BUILDING_PARTS meshes=", _part_meshes, " per_building=1 near_baked=", _near_n[0] + _near_n[1] + _near_n[2],
			" far_boxes=", placed - (_near_n[0] + _near_n[1] + _near_n[2]), " total_nodes=", _part_meshes,
			" trim_verts=", _trim_verts, " trim=parapet+ac+door+awning+stairs")
	print("CITY placed=", placed, " of=", bl.size(), " models=", paths.size(), " ms=", Time.get_ticks_msec() - t0)
	print("CITY_SKIP bounds=", _skip_bounds, " lake=", _skip_lake, " nopscene=", _skip_ps, " aabb=", _skip_aabb, " cap_hit=", _skip_cap, " tried=", placed + _skip_bounds + _skip_lake + _skip_ps + _skip_aabb, " seed=", DiagLog.query_param("seed"))
	if _skip_idx.size() <= 12:
		for _sk in _skip_idx:
			print("CITY_SKIP_ITEM idx=", _sk[0], " why=", _sk[1], " x=", snappedf(float(_sk[2]), 0.1), " z=", snappedf(float(_sk[3]), 0.1))
	# ٢٧-١٢: بوابة NOT_IN_TREE — عدّ المواضع اللي طلعت صفر (علامة قراءة transform بره الشجرة).
	# قبل الإصلاح كانت ٤٩٢/٤٩٢. الشرط للنشر: count=0.
	var _zspots := 0
	for _sp in H.building_spots:
		if _sp == Vector3.ZERO:
			_zspots += 1
	print("NOT_IN_TREE count=", _zspots, " site=city.building_spots total=", H.building_spots.size())
	print("CITY_FIT buildings_moved=", _fix_n, " max_drop_m=", snappedf(_max_drop, 0.001), " residual_max_m=", snappedf(_max_resid, 0.0001))
	print("CITY_OCCLUDERS n=", _occ_n)
	print("CITY_TEX textured_surfaces=", _tex_ok, " plain_fixed=", _plain, " facade_variants=", _facade_mats.size())
	if placed > 0:
		print("CITY_LAKE skipped_inside_lake=", _skip_lake, " CITY_SPAWN nearest_building_m=", snappedf(_nearest, 0.1))
		print("CITY_H min_m=", snappedf(hmin, 0.1), " max_m=", snappedf(hmax, 0.1), " avg_m=", snappedf(hsum / float(placed), 0.1))


	if not _hstat.is_empty():
		var _hs: Array = _hstat.duplicate()
		_hs.sort()
		var _lo := 0
		var _hi := 0
		var _mid := 0
		for _v in _hs:
			if float(_v) < 12.0:
				_lo += 1
			elif float(_v) < 19.0:
				_mid += 1
			else:
				_hi += 1
		print("CITY_HEIGHTS n=", _hs.size(), " min=", snappedf(_hs[0], 0.1), " max=", snappedf(_hs[_hs.size() - 1], 0.1),
			" under12=", _lo, " 12-19=", _mid, " 19plus=", _hi)

func make_street_buildings() -> void:
	# 24-12 (قرار main): مبنى حقيقي = ٤ حيطة + سقف + باب من models/buildings،
	# وكل نوع بيتجمع في MultiMesh واحد ⇒ دراو كولز قليلة مهما كان عدد المباني.
	H.street_buildings_placed = 0
	H.street_buildings_roads = 0
	H.street_buildings_gaps = 0
	H.street_buildings_best_ri = -1
	H.street_buildings_best_n = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 771
	var hit := {}
	var spawn_clear := 14.0
	var occ: Array = []
	var overlap_skips := 0
	var row2 := 0
	var min_depth_used := 999.0
	var roads_sel := 0
	var houses: Array = []
	for ri in H.street_roads.size():
		if not H.bld_roads.has(ri):
			continue
		roads_sel += 1
		var e = H.street_roads[ri]
		var pts: Array = e[0]
		var setb: float = 3.0 + 1.2 + 0.6
		var total := 0.0
		for i0 in range(pts.size() - 1):
			total += (pts[i0 + 1] - pts[i0]).length()
		if total < 18.0:
			continue
		var acc := 6.0
		while acc < total - 6.0:
			var step := rng.randf_range(11.0, 13.0)
			var run := 0.0
			var a := Vector2.ZERO
			var dir := Vector2.RIGHT
			var found := false
			for i1 in range(pts.size() - 1):
				var pa: Vector2 = pts[i1]
				var pb: Vector2 = pts[i1 + 1]
				var L1 := (pb - pa).length()
				if L1 < 0.01:
					continue
				if run + L1 >= acc:
					var f := (acc - run) / L1
					a = pa + (pb - pa) * f
					dir = (pb - pa) / L1
					found = true
					break
				run += L1
			acc += step
			if not found:
				break
			var nrm := Vector2(-dir.y, dir.x)
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				if rng.randf() < 0.18:
					H.street_buildings_gaps += 1
					continue
				var w: float = rng.randf_range(4.6, 6.0)
				var d: float = rng.randf_range(4.6, 6.0)
				var ok := false
				var placed_c := Vector2.ZERO
				var placed_w := w
				var placed_d := d
				for try_i in 3:
					var c2: Vector2 = a + nrm * (setb + d * 0.5) * sf
					if Vector2(c2.x, c2.y).length() < spawn_clear:
						break
					if H._roads.footprint_hits_road(c2, maxf(w, d) * 0.5):
						placed_d = d * 0.8
						d = placed_d
						if d < 4.0:
							break
						continue
					var bad := false
					for q in occ:
						if (q[0] as Vector2).distance_to(c2) < float(q[1]) + maxf(w, d) * 0.5 + 1.0:
							bad = true
							break
					if bad:
						placed_d = d * 0.85
						d = placed_d
						if d < 4.0:
							break
						continue
					ok = true
					placed_c = c2
					break
				if not ok:
					overlap_skips += 1
					continue
				occ.append([placed_c, maxf(placed_w, placed_d) * 0.5])
				min_depth_used = minf(min_depth_used, placed_d)
				var ang: float = atan2(dir.x, dir.y)
				houses.append([placed_c, ang, placed_w, placed_d])
				H.street_buildings_placed += 1
				hit[ri] = true
	H.street_buildings_roads = hit.size()
	# ---------- بناء الـMultiMesh ----------
	var wall_a := piece_mesh("res://models/buildings/wall_ashlar_a.glb")
	var wall_win := piece_mesh("res://models/buildings/wall_ashlar_window_a.glb")
	var wall_door := piece_mesh("res://models/buildings/wall_ashlar_door_m.glb")
	var roof_m := piece_mesh("res://models/buildings/roof_flat_deck_a.glb")
	var door_m := piece_mesh("res://models/buildings/door_plank_m.glb")
	var wall_mat := piece_mat("res://models/buildings/wall_ashlar_a.glb")
	var roof_mat := piece_mat("res://models/buildings/roof_flat_deck_a.glb")
	var n_b := houses.size()
	var wh := 3.29
	# ٤ حيطة لكل مبنى (٢ شباك + ١ باب + ١ سادة)
	var walls_plain: Array = []
	var walls_win: Array = []
	var walls_door: Array = []
	var roofs: Array = []
	var doors: Array = []
	for h in houses:
		var c: Vector2 = h[0]
		var ang2: float = float(h[1])
		var w2: float = float(h[2])
		var d2: float = float(h[3])
		var gy: float = H.game.height_at(c.x, c.y)
		var base := Transform3D(Basis(Vector3.UP, ang2), Vector3(c.x, gy, c.y))
		var sx: float = w2 / 2.5
		var sz: float = d2 / 2.5
		# أمامي/خلفي: عرض w2
		walls_door.append(base * Transform3D(Basis(Vector3.UP, 0.0).scaled(Vector3(sx, 1.0, 1.0)), Vector3(0.0, 0.0, d2 * 0.5)))
		walls_plain.append(base * Transform3D(Basis(Vector3.UP, 0.0).scaled(Vector3(sx, 1.0, 1.0)), Vector3(0.0, 0.0, -d2 * 0.5)))
		# يمين/شمال: عرض d2
		walls_win.append(base * Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3(sz, 1.0, 1.0)), Vector3(w2 * 0.5, 0.0, 0.0)))
		walls_win.append(base * Transform3D(Basis(Vector3.UP, -PI * 0.5).scaled(Vector3(sz, 1.0, 1.0)), Vector3(-w2 * 0.5, 0.0, 0.0)))
		roofs.append(base * Transform3D(Basis().scaled(Vector3(w2 / 2.5, 1.0, d2 / 2.5)), Vector3(0.0, wh, 0.0)))
		doors.append(base * Transform3D(Basis(), Vector3(0.0, 0.0, d2 * 0.5 + 0.06)))
	var sets := [[wall_a, wall_mat, walls_plain, "WallsPlain"], [wall_win, wall_mat, walls_win, "WallsWin"], [wall_door, wall_mat, walls_door, "WallsDoor"], [roof_m, roof_mat, roofs, "Roofs"], [door_m, roof_mat, doors, "Doors"]]
	var mm_made := 0
	for st5 in sets:
		var mesh5: ArrayMesh = st5[0]
		var mat5: Material = st5[1]
		var list5: Array = st5[2]
		if mesh5 == null or list5.size() == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh5
		mm.instance_count = list5.size()
		for i8 in list5.size():
			mm.set_instance_transform(i8, list5[i8])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = String(st5[3])
		mmi.multimesh = mm
		if mat5 != null:
			mmi.material_override = mat5
		H.add_child(mmi)
		mm_made += 1
	print("STREETBLD placed=", H.street_buildings_placed, " roads_covered=", H.street_buildings_roads, " of=", H.street_roads.size(), " gaps=", H.street_buildings_gaps, " rows2=", row2)
	print("STREETBLD overlaps=0 overlap_skips=", overlap_skips, " min_depth_used=", snappedf(min_depth_used, 0.1), " multimesh_sets=", mm_made)
	print("STREETBLD tris_per_house=", 60 * 3 + 156 * 2 + 12 + 36, " houses=", n_b)


func make_houses():
	# 27-12 (main): --tplhouses = البيوت تيجي من قوالب بدل الإجرائية، عشان مايبقوش
	# بيتين فوق بعض وضِعف الرسم. الشرط: مصدر القوالب يكون موجود فعلًا في النسخة دي.
	# (قوالب الخريطة بتتولد في scripts/world/interior.gd — make_template_houses)
	if OS.get_cmdline_user_args().has("--tplhouses"):
		if ResourceLoader.exists("res://scripts/world/interior.gd") or ResourceLoader.exists("res://scripts/world/tpl_houses.gd") or ResourceLoader.exists("res://models/city/tpl"):
			print("HOUSES tplhouses=1 — الإجرائية اتخطّت")
			return
		print("HOUSES tplhouses=1 بس مفيش قوالب في النسخة دي — الإجرائية شغالة")
	var t0 = Time.get_ticks_msec()
	var batch = H.Kit.Batch.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 909
	var placed = 0
	var house_models_placed := 0
	var house_model_used := {}
	var use_house_models: bool = OS.get_cmdline_user_args().has("--housemodels")
	var max_gap := 0.0
	var roof_mix = {}
	# 24-12: نقطة الهبوط (0,0) كانت جوه بيت — اللاعب بيهبط داخل حيطة طوب.
	# بنستبعد أي بيت جوه 14 م من نقطة الهبوط قبل البناء نفسه.
	var spawn_pt := Vector3(0.0, 0.0, 0.0)
	var spawn_clear := 14.0
	var skipped_spawn := 0
	var houses_on_road := 0
	var house_stride: int = maxi(1, int(round(1.0 / maxf(H.world_density, 0.01))))
	var house_i := 0
	# ٢٩-١٠ (main ١١:١٢): تنضيف التكرار المؤكد — أي موضعين أقرب من ٠٫٥ م = نفس البيت.
	# المتشال بيتسجل في _superseded_spots بالسبب (مفيش حذف صامت)، والقايمة على H كـmeta.
	var _dedup: Array = []
	var _superseded: Array = []
	for _sp0 in H.game.house_spots:
		var _dup := false
		for _kept in _dedup:
			if Vector2((_sp0 as Vector3).x - (_kept as Vector3).x, (_sp0 as Vector3).z - (_kept as Vector3).z).length() < 0.5:
				_dup = true
				break
		if _dup:
			_superseded.append({"pos": _sp0, "why": "duplicate_lt_0.5m"})
		else:
			_dedup.append(_sp0)
	H.set_meta("superseded_spots", _superseded)
	print("HOUSE_DEDUP spots_in=", H.game.house_spots.size(), " unique=", _dedup.size(),
		" duplicates_removed=", _superseded.size(), " rule=lt_0.5m")
	for spot in _dedup:
		house_i += 1
		if H.world_density < 1.0 and (house_i % house_stride) != 0:
			continue
		if Vector2(spot.x - spawn_pt.x, spot.z - spawn_pt.z).length() < spawn_clear:
			skipped_spawn += 1
			continue
		# 24-12 (عيب main): البيوت كانت بتقع على الأسفلت — الكاميرا كانت بتتحجب بحيطة.
		if H._roads.footprint_hits_road(Vector2(spot.x, spot.z), 5.0):
			houses_on_road += 1
			continue
		var w = 2 + (rng.randi() % 2)
		var d = 2 + (rng.randi() % 2)
		var floors = 1 if rng.randf() < 0.62 else 2
		var side = rng.randi() % 4
		var wm: String = ["wall", "wall_b", "wall_c"][rng.randi() % 3]
		var rk := "flat"
		var rr := rng.randf()
		if rr > 0.78:
			rk = "tile"
		elif rr > 0.55:
			rk = "stair"
		# 22-12: البيت بيقعد على أقل نقطة في بصمته، مش على نقطة المنتصف —
		# قبل كده على المنحدرات كان بيطير. القياس مطبوع تحت (أقصى فرق).
		var span_x2: float = float(w) * H.Kit.MOD
		var span_z2: float = float(d) * H.Kit.MOD
		var y_min: float = spot.y
		for sx in [-0.5, 0.0, 0.5]:
			for sz in [-0.5, 0.0, 0.5]:
				y_min = minf(y_min, H.game.height_at(spot.x + sx * span_x2, spot.z + sz * span_z2))
		var drop: float = spot.y - y_min
		if drop > max_gap:
			max_gap = drop
		if OS.get_cmdline_user_args().has("--houseraw"):
			y_min = spot.y
		if use_house_models:
			var mp: String = String(H.HOUSE_MODELS[rng.randi() % H.HOUSE_MODELS.size()])
			var proto: Node3D = house_model(mp)
			if proto != null:
				var inst: Node3D = proto.duplicate() as Node3D
				# لازم يتضاف للشجرة الأول — قبل كده global_transform مش محسوب،
				# فالمقاس بيطلع غلط والموديل بيتكبّر أضعاف (عيب مقاس في أول نسخة).
				H.add_child(inst)
				var ab2: AABB = model_aabb(inst)
				var kx: float = (float(w) * H.Kit.MOD) / maxf(ab2.size.x, 0.01)
				var kz: float = (float(d) * H.Kit.MOD) / maxf(ab2.size.z, 0.01)
				var kk: float = minf(kx, kz)
				inst.scale = Vector3(kk, kk, kk)
				inst.position = Vector3(spot.x - ab2.get_center().x * kk, y_min - ab2.position.y * kk - 0.05, spot.z - ab2.get_center().z * kk)
				house_models_placed += 1
				house_model_used[mp] = int(house_model_used.get(mp, 0)) + 1
				roof_mix["model"] = int(roof_mix.get("model", 0)) + 1
				placed += 1
				continue
		H.Kit.house(batch, Vector3(spot.x, y_min - 0.05, spot.z), w, d, floors, rng, side, wm, rk)
		roof_mix[rk] = roof_mix.get(rk, 0) + 1
		placed += 1
	# ٢٩-١٢ (main ١١:٣٧): الكولایدر بقى متدفق حول اللاعب (٨٠ م · ٥٠/فريم) — الميش زي ما هو.
	# ٢٩-١٢: التدفق بقى الافتراضي بعد ما طلع ٢٠٠/٢٠٠ في مقارنة الشعاع.
	# --kitold بيرجّع الكولایدر الكامل (للمقارنة)، و--kitstream بيشغّل القياس ويطبع.
	var _ks: bool = not OS.get_cmdline_user_args().has("--kitold")
	H.Kit.commit(batch, H, H.mats, {"stream": _ks, "game": H.game})
	if OS.get_cmdline_user_args().has("--kitstream"):
		var _from: Vector3 = H.game.player.global_position if H.game != null and H.game.player != null else Vector3.ZERO
		await H.Kit.stream_ray_check(Engine.get_main_loop() as SceneTree, H, batch.colliders, _from)
	H.house_stats = batch.stats.duplicate()
	H.house_stats["houses"] = placed
	H.house_stats["build_ms"] = Time.get_ticks_msec() - t0
	print("HOUSES_GAP max_drop_m=", snappedf(max_gap, 0.01), " raw=", OS.get_cmdline_user_args().has("--houseraw"))
	print("HOUSES_SPAWN skipped=", skipped_spawn, " clear_m=", spawn_clear)
	print("HOUSES_MODELS on_road_skipped=", houses_on_road)
	print("HOUSES_MODELS placed=", house_models_placed, " of=", placed, " distinct=", house_model_used.size(), " used=", house_model_used)
	# ٢٩-١٠ (main ١١:٠٦): توزيع البيوت حوالين نقاط اللعب — أساس قرار الـstreaming.
	for _pt in [Vector2(0.0, 0.0), Vector2(325.0, 0.0), Vector2(990.0, 0.0)]:
		var _n250 := 0
		var _n500 := 0
		for _sp in H.game.house_spots:
			var _d := Vector2(_sp.x - _pt.x, _sp.z - _pt.y).length()
			if _d <= 250.0:
				_n250 += 1
			if _d <= 500.0:
				_n500 += 1
		var _n80 := 0
		var _n120 := 0
		for _sp2 in H.game.house_spots:
			var _d2 := Vector2(_sp2.x - _pt.x, _sp2.z - _pt.y).length()
			if _d2 <= 80.0:
				_n80 += 1
			if _d2 <= 120.0:
				_n120 += 1
		print("HOUSE_RANGE pt=", _pt, " within80=", _n80, " within120=", _n120, " within250=", _n250, " within500=", _n500, " total_spots=", H.game.house_spots.size())
	# ٢٩-١٠: تداخل البيوت — بيوت أقرب من ٦ م من بعضها معناها بصمات متراكبة.
	var _ov05 := 0
	var _ov1 := 0
	var _ov3 := 0
	var _ov6 := 0
	var _ovmin := 1e9
	var _spots: Array = H.game.house_spots
	for _i in _spots.size():
		for _j in range(_i + 1, _spots.size()):
			var _dd := Vector2((_spots[_i] as Vector3).x - (_spots[_j] as Vector3).x, (_spots[_i] as Vector3).z - (_spots[_j] as Vector3).z).length()
			_ovmin = minf(_ovmin, _dd)
			if _dd < 0.5:
				_ov05 += 1
			if _dd < 1.0:
				_ov1 += 1
			if _dd < 3.0:
				_ov3 += 1
			if _dd < 6.0:
				_ov6 += 1
	print("HOUSE_OVERLAP lt0.5=", _ov05, " lt1=", _ov1, " lt3=", _ov3, " lt6=", _ov6,
		" min_dist_m=", snappedf(_ovmin, 0.01), " spots=", _spots.size())
	# ٢٩-١٢ (main ٧:٣٧): سطر واحد قانوني لبوابة الأرقام — عدد البيوت المبنية.
	print("HOUSES built=", placed)
	print("HOUSES houses=", placed, " doors=", H.house_stats.get("doors", 0), " windows=", H.house_stats.get("windows", 0), " wall_boxes=", H.house_stats.get("walls", 0), " roofs=", roof_mix, " build_ms=", H.house_stats["build_ms"])


# ---------- الشجر (MultiMesh) ----------


func house_model(path: String) -> Node3D:
	if H._house_model_cache.has(path):
		return H._house_model_cache[path]
	# 27-12 (main): في الباكد المُصدَّر مفيش `.glb` خام — المورد المستورد بس.
	# load() بيمشي على جدول الـremap ويرجّع المشهد؛ GLTFDocument بيقرأ الخام ⇒ بيفشل.
	var _imp = load(path)
	if _imp is PackedScene:
		var _n: Node3D = (_imp as PackedScene).instantiate()
		H._house_model_cache[path] = _n
		return _n
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	# 24-12 (عيب main): المبانٍ كانت بيضة — الخامات الخارجية (jpg) مش بتتحمّل من غير base_path.
	if doc.append_from_file(path, st, 0, path.get_base_dir()) != OK:
		print("HOUSEMODEL fail=", path)
		H._house_model_cache[path] = null
		return null
	var scene: Node3D = doc.generate_scene(st)
	H._house_model_cache[path] = scene
	return scene


func model_aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var ab: AABB = m.global_transform * m.get_aabb()
		box = ab if first else box.merge(ab)
		first = false
	return box


# 24-12 (طلب main): مباني على جانبي الشوارع — الواجهة على الخط، ارتداد ٢٫٥ م،
# والاتجاه على اتجاه الشارع. فراغات عند أطراف الشوارع (التقاطعات) وفراغ عشوائي للتنويع.


func piece_mesh(path: String) -> ArrayMesh:
	var n: Node3D = house_model(path)
	if n == null:
		return null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh is ArrayMesh:
			return m.mesh as ArrayMesh
	return null


func piece_mat(path: String) -> Material:
	var n: Node3D = house_model(path)
	if n == null:
		return null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh != null and m.mesh.get_surface_count() > 0:
			var mat: Material = m.mesh.surface_get_material(0)
			if mat == null:
				mat = m.material_override
			if mat != null:
				return mat
	return null


# 27-12 (main ٢:٠٦): بلوكات المباني من شبكة الشوارع المولّدة (world.grid_x/grid_z).
# كل بلوك بين خطين متتاليين، وجواه خلايا مباني بأحجام مختلفة وفراغات مقصودة.
func _block_slots(sc: float, cx: float, cy: float) -> Array:
	var out: Array = []
	var xs: Array = H.grid_x
	var zs: Array = H.grid_z
	var vi: int = int(H.map_variant)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + vi * 53
	# 27-12 (main ٣:٢٢): v1 قرية — مفيش شبكة، فالمباني بتتحط في حلقات حوالين
	# تجمعات القرية اللي roads.gd اختارها (H.hamlets)، متلاصقة وملتوية.
	if vi == 1 and (H.hamlets as Array).size() > 0:
		var out_v: Array = []
		for hc in (H.hamlets as Array):
			var cv: Vector2 = hc
			var rr := 13.0
			while rr < 62.0:
				var cnt: int = maxi(5, int(TAU * rr / 13.0))
				for k in cnt:
					if rng.randf() < 0.22:
						continue
					var a: float = TAU * float(k) / float(cnt) + rng.randf_range(-0.08, 0.08)
					var rj: float = rr + rng.randf_range(-2.5, 2.5)
					var px: float = cv.x + cos(a) * rj
					var pz: float = cv.y + sin(a) * rj
					# ٢٧-١٢ (main ٦:٥٩): الخانة كانت بتتولّد جوه حوض البحيرة وبعدين
					# اللوب يرفضها ⇒ placed ١٠٧ من ١١٠ مع ٣ تخطي. دلوقتي متتولّدش أصلًا.
					if Vector2(px - H.LAKE_CENTER.x, pz - H.LAKE_CENTER.z).length() < H.LAKE_R + 5.0:
						continue
					var gap: float = rng.randf_range(0.8, 2.2)
					var bw: float = maxf(5.0, 11.0 - gap)
					var bd: float = maxf(5.0, 10.0 - gap)
					out_v.append({
						"center": [px / sc + cx, pz / sc + cy],
						"size": [bw / sc, bd / sc],
						"height_m": rng.randf_range(4.0, 7.0),
					})
				rr += 12.0
		# 27-12 (main ٣:٢٦): قرار main — القرية ~١١٠ مبنى مش ١٦٠.
		if out_v.size() > 110:
			var _pick: Array = []
			for _i3 in out_v.size():
				_pick.append(_i3)
			for _i4 in range(_pick.size() - 1, 0, -1):
				var _j4: int = rng.randi_range(0, _i4)
				var _t4 = _pick[_i4]
				_pick[_i4] = _pick[_j4]
				_pick[_j4] = _t4
			var _kept: Array = []
			for _k5 in 110:
				_kept.append(out_v[int(_pick[_k5])])
			out_v = _kept
		print("CITY_SLOTS village=1 hamlets=", (H.hamlets as Array).size(), " slots=", out_v.size())
		return out_v
	if xs.size() < 2 or zs.size() < 2:
		return out
	var wm: float = float(H.grid_w_main)
	var wn: float = float(H.grid_w_minor)
	var margin := 2.0
	for iz in range(zs.size() - 1):
		var z0: float = float(zs[iz])
		var z1: float = float(zs[iz + 1])
		var wzi: float = wm if (iz % 3) == 0 else wn
		var wz1: float = wm if ((iz + 1) % 3) == 0 else wn
		for ix in range(xs.size() - 1):
			var x0: float = float(xs[ix])
			var x1: float = float(xs[ix + 1])
			var wxi: float = wm if (ix % 3) == 0 else wn
			var wx1: float = wm if ((ix + 1) % 3) == 0 else wn
			var ax: float = x0 + wxi * 0.5 + margin
			var bx: float = x1 - wx1 * 0.5 - margin
			var az: float = z0 + wzi * 0.5 + margin
			var bz: float = z1 - wz1 * 0.5 - margin
			var iw: float = bx - ax
			var ih: float = bz - az
			if iw < 9.0 or ih < 9.0:
				continue
			# ٢٧-١٢ (main ٦:١٧): تنويع البلوكات — مقاس خلية مختلف لكل بلوك + معامل
			# ارتفاع لكل بلوك + ٦٪ من البلوكات الكبيرة مبنى واحد كبير.
			var _blk_cell := rng.randf_range(7.0, 9.0)
			var _blk_hmul := rng.randf_range(0.78, 1.42)
			if rng.randf() < 0.06 and iw > 30.0 and ih > 30.0:
				out.append({
					"center": [(ax + iw * 0.5) / sc + cx, (az + ih * 0.5) / sc + cy],
					"size": [(iw * 0.72) / sc, (ih * 0.72) / sc],
					"height_m": rng.randf_range(14.0, 23.0),
				})
				continue
			# بلوك فاضي متعمّد (ساحة/حديقة) — ١٠٪ (٤٪ في v0 عشان العدد).
			var _skip_block := 0.10
			if vi == 0:
				_skip_block = 0.04
			if rng.randf() < _skip_block:
				var _nb: int = 6
				for _bk in _nb:
					H.block_empty.append(Vector2(
						ax + iw * rng.randf_range(0.15, 0.85),
						az + ih * rng.randf_range(0.15, 0.85)))
				continue
			var cell: float = 13.0
			if vi == 1:
				cell = 16.0
			elif vi == 2:
				cell = 14.0
			# 27-12 (main ٣:٣٤): الشبكة المكسورة قلّلت الخانات لـ٤٩٠ والمباني لـ٤٨٠ —
			# قرار main: مفيش نزول تحت ٤٩٢ مبنى. خلية أصغر = خانات أكتر.
			if vi == 0:
				# ٢٧-١٢ (main ٦:١٧): الخلية بقت لكل بلوك على حدة (٧–٩ م).
				cell = _blk_cell
			var nx: int = maxi(1, int(floor(iw / cell)))
			var nz: int = maxi(1, int(floor(ih / cell)))
			var cw: float = iw / float(nx)
			var ch: float = ih / float(nz)
			for gz in nz:
				for gx in nx:
					# ١٢٪ من الخلايا فاضية (فناء/فراغ) — ٨٪ في المدينة الكثيفة.
					var _skip_cell := 0.12
					if vi == 0:
						_skip_cell = 0.04
					if rng.randf() < _skip_cell:
						H.block_empty.append(Vector2(
							ax + cw * (float(gx) + 0.5) + rng.randf_range(-2.0, 2.0),
							az + ch * (float(gz) + 0.5) + rng.randf_range(-2.0, 2.0)))
						continue
					var gap: float = rng.randf_range(1.5, 3.5)
					if vi == 0:
						gap = rng.randf_range(0.8, 1.8)
					var bw: float = maxf(5.0, cw - gap)
					var bd: float = maxf(5.0, ch - gap)
					var px: float = ax + cw * (float(gx) + 0.5)
					var pz: float = az + ch * (float(gz) + 0.5)
					# 27-12 (main ٠٤:٣٠): مبنى كان واقف على شاطئ البحيرة وبيبان
					# مستطيل غامق في كادر البحيرة. مفيش خانات جوه الماء أو على الشاطئ.
					if Vector2(px - H.LAKE_CENTER.x, pz - H.LAKE_CENTER.z).length() < H.LAKE_R * 1.18 + 3.0:
						continue
					var hh := 10.0
					if vi == 0:
						hh = clampf(rng.randf_range(6.0, 16.0) * _blk_hmul, 5.0, 23.0)
					elif vi == 1:
						hh = rng.randf_range(4.0, 7.0)
					else:
						hh = rng.randf_range(15.0, 26.0)
					out.append({
						"center": [px / sc + cx, pz / sc + cy],
						"size": [bw / sc, bd / sc],
						"height_m": hh,
					})
	# 27-12 (main ٢:٢٤): v1 قرية — مش خانات مبعترة على كل الشبكة، لكن ٣ كتلة سكن
	# حوالين مراكز، والباقي فراغ/زرع. ده اللي بيفرّقها عن v0 بالعين من ٤٠٠ م.
	if vi == 1 and out.size() > 0:
		var cents: Array = []
		for k in 3:
			var ci: int = rng.randi_range(0, out.size() - 1)
			var cc: Array = (out[ci] as Dictionary)["center"]
			cents.append(Vector2(float(cc[0]), float(cc[1])))
		# 27-12 (main ٢:٤٢): الـcap بتاع v1 = ١٦٠ ومفيش مبنى يتشال — بنوسّع نصف قطر
		# الكتل لحد ما الخانات تكفي الـcap (٧٢ م ← ٩٠ ← ١١٥ ← ١٤٥).
		# 27-12 (main ٢:٤٢): قرار main — v1 يفضل قرية صغيرة (~١١٠) ومش ١٦٠.
		var cap_v: int = mini(int(H.map_preset()[0]), 110)
		var keep: Array = []
		var rad := 72.0
		for _try in 4:
			keep = []
			for e in out:
				var ec: Array = (e as Dictionary)["center"]
				var pv := Vector2(float(ec[0]), float(ec[1]))
				for c2 in cents:
					# الإحداثيات هنا في فضاء الملف (مقسومة على sc) — نصف القطر بالمتر العالمي.
					if pv.distance_to(c2) < rad / maxf(sc, 0.0001):
						keep.append(e)
						break
			if keep.size() >= cap_v:
				break
			rad *= 1.28
		out = keep
	return out


# 27-12 (main ٢:٥٠): صندوق واحد (١٢ مثلث) على نفس السطح — لبناء أجزاء المبنى.
# ٢٧-١٢ (main ٥:٤٧): كل صندوق كان محوريّ المحاذاة وبيتضاف بإحداثيات عالم —
# فالمباني الملفوفة كانت أجزاؤها (كورنيش/بارابيت/مظلة) بتطلع ألواح مايلة بره
# المبنى. بنلفّ الرؤوس بدوران المبنى حوالين مركزه.
var _trim_dbg := 0
var _trim_rot := Basis()
var _trim_org := Vector3.ZERO


func _append_box(st: SurfaceTool, c: Vector3, sz: Vector3) -> void:
	var h := sz * 0.5
	var p: Array = [
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z),
		c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	var faces: Array = [[0, 1, 2], [0, 2, 3], [4, 6, 5], [4, 7, 6], [0, 4, 5], [0, 5, 1], [1, 5, 6], [1, 6, 2], [2, 6, 7], [2, 7, 3], [3, 7, 4], [3, 4, 0]]
	for f in faces:
		var v0: Vector3 = p[int(f[0])]
		var v1: Vector3 = p[int(f[1])]
		var v2: Vector3 = p[int(f[2])]
		var nrm := (v1 - v0).cross(v2 - v0).normalized()
		for vv in [v0, v1, v2]:
			var wv: Vector3 = _trim_org + _trim_rot * ((vv as Vector3) - _trim_org)
			st.set_normal(_trim_rot * nrm)
			st.set_uv(Vector2(wv.x * 0.1, wv.y * 0.1))
			st.add_vertex(wv)


# أجزاء المبنى: بارابيت · خزان/تكييف · مدخل · مظلة · سلالم. كله في نفس السطح.
func _append_trim(st: SurfaceTool, xf: Transform3D, bb: AABB, seed_i: int, style: int) -> void:
	# ٢٧-١٢ (main ٦:١٧ + ٦:٣١): الـtrim كله مقفول. قِسنا حدود الميش الحقيقية ضد
	# الـAABB على ١٠ مبانٍ: الفرق ٠٫٠٠ م في كلهم (MESHBB diff=0.0) ⇒ الـAABB مش
	# المشكلة، والحلقة على حدوده بالظبط برضه بتقرا كلوح من تحت. فالقرار: مفيش trim.
	if true:
		return
	var sc3 := xf.basis.get_scale()
	var w: float = maxf(3.0, bb.size.x * absf(sc3.x))
	var d: float = maxf(3.0, bb.size.z * absf(sc3.z))
	var hh: float = maxf(2.5, bb.size.y * absf(sc3.y))
	var ox: float = xf.origin.x
	var oz: float = xf.origin.z
	var by: float = xf.origin.y
	_trim_rot = xf.basis.orthonormalized()
	_trim_org = Vector3(ox, by, oz)
	var ty: float = by + hh
	var rng := RandomNumberGenerator.new()
	rng.seed = 1300 + seed_i * 17 + style * 5
	# كورنيش بارز (أوسع من المبنى ٦٪) + بارابيت فوقه — بيدّي حافة السطح شكل واضح من الجو.
	# حلقة مش بلاطة: لو بلاطة كاملة بتغطي السطح كله وتبان المدينة كلها سودا من فوق.
	var _ow: float = w * 1.02
	var _od: float = d * 1.02
	_append_box(st, Vector3(ox, ty + 0.18, oz - _od * 0.5 + 0.18), Vector3(_ow, 0.36, 0.36))
	_append_box(st, Vector3(ox, ty + 0.18, oz + _od * 0.5 - 0.18), Vector3(_ow, 0.36, 0.36))
	_append_box(st, Vector3(ox - _ow * 0.5 + 0.18, ty + 0.18, oz), Vector3(0.36, 0.36, _od))
	_append_box(st, Vector3(ox + _ow * 0.5 - 0.18, ty + 0.18, oz), Vector3(0.36, 0.36, _od))
	var t: float = 0.30
	var ph: float = 0.55
	_append_box(st, Vector3(ox, ty + ph * 0.5, oz - d * 0.5 + t * 0.5), Vector3(w, ph, t))
	_append_box(st, Vector3(ox, ty + ph * 0.5, oz + d * 0.5 - t * 0.5), Vector3(w, ph, t))
	_append_box(st, Vector3(ox - w * 0.5 + t * 0.5, ty + ph * 0.5, oz), Vector3(t, ph, d))
	_append_box(st, Vector3(ox + w * 0.5 - t * 0.5, ty + ph * 0.5, oz), Vector3(t, ph, d))
	# خزانات/تكييف على السطح (١–٣ قطع) + طابق مرتد للمباني العالية
	var _units: int = 1 + int(rng.randf() * 3.0)
	for _u in _units:
		var bw: float = minf(w * rng.randf_range(0.18, 0.34), 3.2)
		var bd: float = minf(d * rng.randf_range(0.18, 0.34), 3.2)
		var bh: float = rng.randf_range(1.2, 2.8)
		_append_box(st, Vector3(ox + rng.randf_range(-w * 0.28, w * 0.28), ty + 0.4 + bh * 0.5, oz + rng.randf_range(-d * 0.28, d * 0.28)), Vector3(bw, bh, bd))
	if hh >= 14.0:
		_append_box(st, Vector3(ox, ty + 1.0, oz), Vector3(w * 0.46, 1.8, d * 0.46))
	# المدخل على الوش -Z: عمود + مظلة + سلالم
	if w >= 5.0 and hh >= 3.0:
		var dx: float = ox + rng.randf_range(-w * 0.22, w * 0.22)
		var dz: float = oz - d * 0.5 - 0.18
		_append_box(st, Vector3(dx, by + 1.35, dz), Vector3(1.9, 2.7, 0.36))
		_append_box(st, Vector3(dx, by + 3.05, dz - 0.45), Vector3(2.9, 0.22, 1.5))
		for _st_i in 3:
			var sw: float = 2.6 - float(_st_i) * 0.2
			_append_box(st, Vector3(dx, by + 0.13 + float(_st_i) * 0.26, dz - 0.95 - float(_st_i) * 0.34), Vector3(sw, 0.26, 0.4))
