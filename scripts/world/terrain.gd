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


# ٢٩-١٢ (main ٢:٢١): _town_mask/_bump/_feat_h انتقلت لـmain.gd جنب height_at — مصدر واحد.


func ground_h(x: float, z: float) -> float:
	# ٢٩-١٢ (main ٢:٢١): مفيش حساب تاني هنا — height_at بقى فيها _feat_h وحوض البحيرة.
	# قبل كده الميش كان بياخد +_feat_h وheight_at لأ، فالميش طلع ١٢ م فوق منسوب اللعب.
	return H.game.height_at(x, z)


func chunk_mesh(x0: float, z0: float, size: float, step: float, origin: Vector3 = Vector3.ZERO) -> ArrayMesh:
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
			st.add_vertex(Vector3(x, grid[iz][ix], z) - origin)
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
	var _ty := 0
	for cz in H.CHUNKS:
		for cx in H.CHUNKS:
			# ٢٩-١٢ (main ١٠:٢٥): تسليم فريم كل ٤ شرائح — الأرض تظهر وهي بتتبني.
			_ty += 1
			if _ty % 4 == 0:
				await H.game.get_tree().process_frame
			var x0 = -H.HALF + cx * chunk_m
			var z0 = -H.HALF + cz * chunk_m
			var _tg := Time.get_ticks_usec()
			# ٣٠-١٢ (main ٠٦:٣٧): كل شانك كان أصل العقدة عنده = (0,0,0) لأن الرؤوس بإحداثيات
			# عالمية. وvisibility_range بيتقاس من أصل العقدة مش من الكاميرا للشانك، فكل الشانكات
			# كانت بتتقاس على بعدها من مركز العالم: أي حاجة أبعد من 787 م من الأصل مبتترسمش
			# خالص (الحد البعيد) والـLOD القريب بيتقفل على كل شانك بعيد. بنخلي أصل العقدة مركز
			# الشانك نفسه، فالقياس يبقى من الكاميرا للشانك زي ما المفروض.
			var org = Vector3(x0 + chunk_m * 0.5, 0.0, z0 + chunk_m * 0.5)
			var near = chunk_mesh(x0, z0, chunk_m, H.STEP_NEAR, org)
			var far = chunk_mesh(x0, z0, chunk_m, H.STEP_FAR, org)
			H.terrain_gen_us += Time.get_ticks_usec() - _tg
			tris += tri_count(near) + tri_count(far)
			var mi_near = MeshInstance3D.new()
			mi_near.mesh = near
			mi_near.material_override = H.mats["ground"]
			mi_near.position = org
			mi_near.add_to_group("terrain_chunk")
			mi_near.visibility_range_begin = 0.0
			mi_near.visibility_range_end = 130.0
			H.add_child(mi_near)
			var mi_far = MeshInstance3D.new()
			mi_far.mesh = far
			mi_far.material_override = H.mats["ground"]
			mi_far.position = org
			mi_far.add_to_group("terrain_chunk")
			mi_far.visibility_range_begin = 130.0
			# ٢٨-١٢ (main ٢٠:٣٨): الشوكة البعيدة كانت بتترسم لآخر المدى (0 = بلا حد)
			# فكل الـ١٦ شوكة بتترسم دايمًا. الحد = مدى الرؤية + نصف قطر الشوكة.
			mi_far.visibility_range_end = 900.0 + chunk_m * 0.71
			mi_far.visibility_range_end_margin = 40.0
			H.add_child(mi_far)
			var cs = CollisionShape3D.new()
			var _tc := Time.get_ticks_usec()
			var tri = far.create_trimesh_shape()
			H.terrain_col_us += Time.get_ticks_usec() - _tc
			tri.backface_collision = true
			cs.shape = tri
			cs.position = org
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
			" add=", snappedf(H.game._feat_h(_gx, _gz), 0.01))
	# ٢٩-١٢ (main ٧:٢٥): البركان — المواصفة في data/zones.json:
	# crater{cx:0,cz:0,r:125,rim_h_m:55,crater_depth_m:28}. القياس هنا من التضاريس نفسها.
	var _vp: Array = []
	var _vmax := -1e9
	var _vmax_r := 0.0
	var _r := 0.0
	while _r <= 320.0:
		var _h2: float = ground_h(_r, 0.0)
		_vp.append([_r, _h2])
		if _r <= 200.0 and _h2 > _vmax:
			_vmax = _h2
			_vmax_r = _r
		_r += 10.0
	# ٢٩-١٢ (main ٧:٢٧): القياس على محور +Z — محور +X بيدخل صندوق البلدة (x من ٩٥)
	# فالـ_town_mask بيصفّر المخروط هناك. الاتنين بيتطبعوا عشان الفرق يبان.
	var _h0: float = ground_h(0.0, 0.0)
	var _hz125: float = ground_h(0.0, 125.0)
	var _hz250: float = ground_h(0.0, 250.0)
	var _hx125: float = ground_h(125.0, 0.0)
	var _zmax := -1e9
	var _zmax_r := 0.0
	var _zr := 0.0
	while _zr <= 200.0:
		var _zh: float = ground_h(0.0, _zr)
		if _zh > _zmax:
			_zmax = _zh
			_zmax_r = _zr
		_zr += 5.0
	print("VOLCANO center_h=", snappedf(_h0, 0.01), " r125_h=", snappedf(_hz125, 0.01), " r250_h=", snappedf(_hz250, 0.01),
		" max_h_r200=", snappedf(_zmax, 0.01), " max_at_r=", snappedf(_zmax_r, 0.1),
		" axis_x_r125_h=", snappedf(_hx125, 0.01),
		" spec_rim_m=55 spec_crater_m=28 spec_r=125 axis=+Z src=terrain_sample")
	# ٢٩-١٢ (main ٧:٢٨): القاع لسه ١٫٥ — هل ده تسوية بقعة بيت جوه الفوهة؟
	var _ns: float = 1e9
	var _ns_y := 0.0
	for _sp in H.game.house_spots:
		var _d: float = Vector2(float(_sp.x), float(_sp.z)).length()
		if _d < _ns:
			_ns = _d
			_ns_y = float(_sp.y)
	print("VOLCANO_CENTER nearest_house_spot_m=", snappedf(_ns, 0.1), " spot_y=", snappedf(_ns_y, 0.01), " crater_floor_target=27.0")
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
