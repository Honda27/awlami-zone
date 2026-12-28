extends RefCounted
# ============================================================================
# وحدة terrain — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H` — مفيش نسخة تانية من الحالة.
# ============================================================================
var H = null


func _init(host) -> void:
	H = host


func ground_color(x: float, z: float, h0: float, h1: float, h2: float) -> Color:
	var v = H._patch_noise.get_noise_2d(x, z)
	var grass = Color(0.063, 0.140, 0.028).lerp(Color(0.126, 0.182, 0.042), clamp(v * 0.5 + 0.5, 0.0, 1.0))
	var dirt = Color(0.140, 0.108, 0.059)
	var c = grass.lerp(dirt, clamp((v - 0.28) * 2.4, 0.0, 1.0))
	var slope = Vector2(h1 - h0, h2 - h0).length() / 2.0
	if slope > 0.55:
		c = c.lerp(Color(0.140, 0.136, 0.126), clamp((slope - 0.55) * 1.8, 0.0, 0.75))
	return c


func tri_count(mesh: Mesh) -> int:
	var arr = mesh.surface_get_arrays(0)
	if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
		return arr[Mesh.ARRAY_INDEX].size() / 3
	return arr[Mesh.ARRAY_VERTEX].size() / 3


# أوزان خلط الأرض لكل رأس — الشيدر بيستخدمها مباشرة (مفيش حساب لكل بكسل)


var _zones_cache: Array = []


func _zones() -> Array:
	if not _zones_cache.is_empty():
		return _zones_cache
	var f := FileAccess.open("res://data/zones.json", FileAccess.READ)
	if f == null:
		return _zones_cache
	var doc = JSON.parse_string(f.get_as_text())
	f.close()
	if doc is Dictionary:
		for _z2 in (doc as Dictionary).get("zones", []):
			_zones_cache.append(_z2)
	return _zones_cache


func _zone_blend(x: float, z: float) -> Array:
	# ٢٨-١٢ (main ٢٠:٥٦): هوية بصرية بالـvertex colors — كل نقطة بتاخد أوزان
	# المنطقة اللي هي فيها، بانتقال ٢٥ م على الحدود عشان مفيش خط حاد.
	for _zz in _zones():
		var zd: Dictionary = _zz as Dictionary
		var x0: float = float(zd.get("x0", 0.0))
		var z0: float = float(zd.get("z0", 0.0))
		var x1: float = float(zd.get("x1", 0.0))
		var z1: float = float(zd.get("z1", 0.0))
		if x < x0 or x > x1 or z < z0 or z > z1:
			continue
		var d: float = minf(minf(x - x0, x1 - x), minf(z - z0, z1 - z))
		var t: float = clampf(d / 25.0, 0.0, 1.0)
		return [str(zd.get("id", "")), t]
	return ["", 0.0]


func terrain_weights(x: float, z: float, grid: Array, ix: int, iz: int, step: float) -> Color:
	var h: float = grid[iz][ix]
	var hx: float = grid[iz][mini(ix + 1, grid[0].size() - 1)] - grid[iz][maxi(ix - 1, 0)]
	var hz: float = grid[mini(iz + 1, grid.size() - 1)][ix] - grid[maxi(iz - 1, 0)][ix]
	var slope: float = Vector2(hx, hz).length() / (2.0 * step)
	# ٢٧-١٢ (main ٥:٣٦ بند ٣): حد العشب/الرمل كان smoothstep على ١٫٥ م ارتفاع ⇒ خط
	# مستقيم حاد. بنموّج عتبة الرمل بنويز طوله ~١٨ م وبنوسّع المدى لـ٦ م ⇒ تداخل ٥–١٥ م.
	# ٢٨-١٢ (main ٣:٠٦): الأرض كانت نجيلة خضرا. أولامي زون صحراء مصرية:
	# رمل هو الأساس، صخر على المنحدرات والمرتفعات، بقع تراب فاتح، ونبات جاف قليل.
	var edge_n: float = (H.Field.macro(x * 3.1, z * 3.1) - 0.5) * 2.0
	var w_sand: float = clampf(0.74 + edge_n * 0.30, 0.30, 1.0)
	var w_rock: float = clampf(smoothstep(0.22, 0.50, slope) + smoothstep(17.0, 20.5, h) * 0.95, 0.0, 1.0)
	var m: float = H.Field.macro(x, z)
	# ٢٧-١٢ (main ٥:٣٦ بند ٢): العشب كان لون واحد. بنضيف بقع تراب على مقياس ~١٦٠ م
	# (نويز تاني) ⇒ ٢–٣ درجات لون مختلفة على الخريطة بدل سجادة.
	var broad: float = (H.Field.macro(x * 0.35 + 400.0, z * 0.35 - 220.0) - 0.5) * 2.0
	var w_dirt: float = maxf(smoothstep(0.18, 0.40, slope) * (1.0 - w_rock), smoothstep(0.62, 0.90, m) * 0.45)
	w_dirt = clampf(w_dirt + maxf(0.0, broad) * 0.30 * (1.0 - w_rock - w_sand), 0.0, 1.0)
	var w_grass: float = maxf(0.0, 1.0 - w_sand - w_rock - w_dirt) * 0.18
	# ٢٨-١٢ (main ٨:٢٣): البلدة المصرية على رمل ١٠٠٪ — كان حجر غامق بيبان جوه البلدة.
	if OS.get_cmdline_user_args().has("--egypt") and Vector2(x, z).length() < 130.0:
		if absf(x) < 2.5 and absf(z + 52.0) < 2.5:
			print("TERRAIN_WEIGHTS at=", snappedf(x, 0.1), ",", snappedf(z, 0.1),
				" grass=", snappedf(w_grass, 0.03), " dirt=", snappedf(w_dirt, 0.03),
				" rock=", snappedf(w_rock, 0.03), " sand=", snappedf(w_sand, 0.03),
				" sum=", snappedf(w_grass + w_dirt + w_rock + w_sand, 0.03))
		w_grass = 0.0
		w_dirt = 0.0
		w_rock = 0.0
		w_sand = 1.0
	# هوية المنطقة
	var _zb: Array = _zone_blend(x, z)
	if str(_zb[0]) != "":
		var _zt: float = float(_zb[1])
		var _zw: Array = [0.0, 0.0, 0.0, 0.0]
		match str(_zb[0]):
			"sand":
				_zw = [0.0, 0.0, 0.0, 1.0]
			"rock":
				_zw = [0.0, 0.05, 0.95, 0.0]
			"trees":
				_zw = [0.0, 0.85, 0.15, 0.0]
			"canal":
				_zw = [0.0, 0.55, 0.45, 0.0]
			"volcano":
				_zw = [0.0, 0.25, 0.75, 0.0]
			_:
				_zw = [0.0, 0.0, 0.0, 1.0]
		w_grass = lerpf(w_grass, float(_zw[0]), _zt)
		w_dirt = lerpf(w_dirt, float(_zw[1]), _zt)
		w_rock = lerpf(w_rock, float(_zw[2]), _zt)
		w_sand = lerpf(w_sand, float(_zw[3]), _zt)
	var sum: float = w_grass + w_dirt + w_rock + w_sand + 1e-4
	return Color(w_grass / sum, w_dirt / sum, w_rock / sum, 1.0 + (m - 0.5) * 0.36 + broad * 0.10)


# ===== البحيرة المصمّمة (بند ١٤٣) — حوض واحد محفور في التضاريس =====
# الموقع اتقاس: أدنى بقعة أرض مسطّحة ≥٨٠ م من نقطة الهبوط (مسح ٤٠×٤٠ نقطة).


# ٢٨-١٢ (main ٢١:٤٨): خريطة ارتفاعات المناطق — تل رملي، حرف صخري، حافة الترعة، قاعدة البركان.
# كلها إضافية وناعمة (smoothstep) فالميش والكوليزن يفضلوا متصلين، ومصفّرة جوّه البلدة.
func _town_mask(x: float, z: float) -> float:
	var dx: float = maxf(maxf(95.0 - x, x - 555.0), 0.0)
	var dz: float = maxf(maxf(-230.0 - z, z - 230.0), 0.0)
	return smoothstep(0.0, 45.0, Vector2(dx, dz).length())

func _bump(x: float, z: float, cx: float, cz: float, r: float, h: float) -> float:
	var d: float = Vector2(x - cx, z - cz).length()
	if d >= r:
		return 0.0
	var t: float = 1.0 - d / r
	return h * t * t * (3.0 - 2.0 * t)

func _feat_h(x: float, z: float) -> float:
	var add := 0.0
	# ١) تل الرملة — قمة ١٨ م في الرملة المفتوحة
	add += _bump(x, z, -430.0, -610.0, 240.0, 18.0)
	# ٢) حرف صخري — ١٢ م في وسط الأرض الصخرية
	add += _bump(x, z, 60.0, 640.0, 320.0, 12.0)
	# ٣) حافة الترعة — جسر ترابي ٣ م على الحد الغربي للترعة (x=525) بطول المنطقة
	if z > -200.0 and z < 200.0:
		var bx: float = (x - 580.0) / 26.0
		add += 3.0 * exp(-bx * bx)
	# ٤) قاعدة البركان — رفع من ٠ عند ٣٠٠ م لـ١٢ م عند حد الفوهة ١٢٥ م
	var vr: float = Vector2(x, z).length()
	if vr < 300.0:
		add += 12.0 * smoothstep(300.0, 125.0, vr)
	return add * _town_mask(x, z)

func ground_h(x: float, z: float) -> float:
	var h: float = H.game.height_at(x, z)
	h += _feat_h(x, z)
	var d: float = Vector2(x - H.LAKE_CENTER.x, z - H.LAKE_CENTER.z).length()
	if d < H.LAKE_R:
		var t: float = d / H.LAKE_R
		h -= H.LAKE_DEPTH * (1.0 - t * t)
	return h


func chunk_mesh(x0: float, z0: float, size: float, step: float) -> ArrayMesh:
	var cells = int(round(size / step))
	# ٢٧-١٢ (main ٧:٢٩): chunk_m = 129.375 م و52 خلية × 2.5 = 130 م ⇒ كل شانك بيطلع
	# 0.625 م بره حدّه وبيتداخل مع جاره على نفس الارتفاع ⇒ z-fighting على شريط طوله
	# 0.625 م = الخط الرأسي. بنوزّع المقاس على الخلايا بالظبط (mesh_w == chunk_m).
	step = size / float(cells)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid = []
	grid.resize(cells + 1)
	for iz in cells + 1:
		var row = PackedFloat32Array()
		row.resize(cells + 1)
		for ix in cells + 1:
			var hv: float = ground_h(x0 + ix * step, z0 + iz * step)
			var rr: float = maxf(absf(x0 + ix * step), absf(z0 + iz * step))
			if rr > H.SKIRT_R0:
				var tt: float = clampf((rr - H.SKIRT_R0) / (H.SKIRT_R1 - H.SKIRT_R0), 0.0, 1.0)
				hv -= H.SKIRT_DROP * tt * tt
				H.skirt_verts += 1
			row[ix] = hv
		grid[iz] = row
	for iz in cells + 1:
		for ix in cells + 1:
			var x = x0 + ix * step
			var z = z0 + iz * step
			st.set_uv(Vector2(x, z) * 0.1)
			st.set_color(terrain_weights(x, z, grid, ix, iz, step))
			st.add_vertex(Vector3(x, grid[iz][ix], z))
	for iz in cells:
		for ix in cells:
			var a = iz * (cells + 1) + ix
			var b = a + cells + 1
			for index in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(index)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


# أرضية مقسّمة شانكس: LOD قريب 2.5 م وLOD بعيد 5 م، والكوليزن من شبكة الـ5 م.


func make_terrain():
	H.terrain_gen_us = 0
	H.terrain_col_us = 0
	var t0 = Time.get_ticks_msec()
	var chunk_m = (H.HALF * 2.0) / float(H.CHUNKS)
	var body = StaticBody3D.new()
	body.name = "TerrainBody"
	var tris = 0
	for cz in H.CHUNKS:
		for cx in H.CHUNKS:
			var x0 = -H.HALF + cx * chunk_m
			var z0 = -H.HALF + cz * chunk_m
			var _tg := Time.get_ticks_usec()
			var near = chunk_mesh(x0, z0, chunk_m, H.STEP_NEAR)
			var far = chunk_mesh(x0, z0, chunk_m, H.STEP_FAR)
			H.terrain_gen_us += Time.get_ticks_usec() - _tg
			tris += tri_count(near) + tri_count(far)
			var mi_near = MeshInstance3D.new()
			mi_near.mesh = near
			mi_near.material_override = H.mats["ground"]
			mi_near.visibility_range_begin = 0.0
			mi_near.visibility_range_end = 130.0
			H.add_child(mi_near)
			var mi_far = MeshInstance3D.new()
			mi_far.mesh = far
			mi_far.material_override = H.mats["ground"]
			mi_far.visibility_range_begin = 130.0
			# ٢٨-١٢ (main ٢٠:٣٨): الشوكة البعيدة كانت بتترسم لآخر المدى (0 = بلا حد)
			# فكل الـ١٦ شوكة بتترسم دايمًا. الحد = مدى الرؤية + نصف قطر الشوكة.
			mi_far.visibility_range_end = 420.0 + chunk_m * 0.71
			mi_far.visibility_range_end_margin = 40.0
			H.add_child(mi_far)
			var cs = CollisionShape3D.new()
			var _tc := Time.get_ticks_usec()
			var tri = far.create_trimesh_shape()
			H.terrain_col_us += Time.get_ticks_usec() - _tc
			tri.backface_collision = true
			cs.shape = tri
			body.add_child(cs)
	H.add_child(body)
	H.terrain_tris = tris
	H.terrain_ms = Time.get_ticks_msec() - t0
	print("TERRAIN half=", H.HALF, " chunks=", H.CHUNKS * H.CHUNKS, " tris=", tris, " build_ms=", H.terrain_ms, " gen_ms=", snappedf(H.terrain_gen_us / 1000.0, 0.1), " col_ms=", snappedf(H.terrain_col_us / 1000.0, 0.1), " rest_ms=", snappedf((H.terrain_ms * 1000.0 - H.terrain_gen_us - H.terrain_col_us) / 1000.0, 0.1))
	for _p in [["تل_الرملة", -430.0, -610.0], ["حرف_صخري", 60.0, 640.0], ["حافة_الترعة", 580.0, 0.0],
			["قاعدة_البركان", 0.0, 210.0], ["وسط_البلدة", 325.0, 0.0], ["رملة_مسطحة", -800.0, -400.0]]:
		var _gx: float = float(_p[1])
		var _gz: float = float(_p[2])
		print("TERRAIN_FEAT ", _p[0], " ground_h=", snappedf(ground_h(_gx, _gz), 0.01),
			" base=", snappedf(H.game.height_at(_gx, _gz), 0.01),
			" add=", snappedf(_feat_h(_gx, _gz), 0.01))
	print("SKIRT verts=", H.skirt_verts, " max_drop=", H.SKIRT_DROP, " from_r=", H.SKIRT_R0, " to_r=", H.SKIRT_R1)


# البيوت من كيت البناء — أبواب 2.10 م وطوابق 3.00 م بمقاس حقيقي


func measure_y(n: Node, base: Transform3D) -> Vector2:
	var lo := INF
	var hi := -INF
	for c in n.get_children():
		var t: Transform3D = base
		if c is Node3D:
			t = base * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var a: AABB = t * (c as MeshInstance3D).mesh.get_aabb()
			lo = min(lo, a.position.y)
			hi = max(hi, a.position.y + a.size.y)
		var r: Vector2 = measure_y(c, t)
		if r.x != INF:
			lo = min(lo, r.x)
			hi = max(hi, r.y)
	return Vector2(lo, hi)
