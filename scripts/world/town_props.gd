extends RefCounted
# 28-12: قطع أرض في قلب البلدة المصرية — براميل · صناديق · حواريط · عربيات · حجر مكسّر.
# الهدف: اللاعب يلاقي حاجة يتخبى وراها في أول ١٠ ثواني. مفيش أرض فاضية.

var H: Node = null

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	m.metallic = 0.0
	return m

func _box(size: Vector3, pos: Vector3, c: Color, nm: String, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c)
	mi.name = nm
	mi.position = pos
	parent.add_child(mi)

func _cyl(r: float, h: float, pos: Vector3, c: Color, nm: String, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	mi.mesh = cm
	mi.material_override = _mat(c)
	mi.name = nm
	mi.position = pos
	parent.add_child(mi)

func make_town_props() -> void:
	var t0 := Time.get_ticks_msec()
	var root := Node3D.new()
	root.name = "TownProps"
	H.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228
	var spots: Array = []
	if H.game != null:
		spots = H.game.house_spots
	var placed := 0
	var tries := 0
	var cols := [Color(0.36, 0.24, 0.13), Color(0.42, 0.31, 0.19), Color(0.30, 0.20, 0.11), Color(0.48, 0.38, 0.26)]
	while placed < 200 and tries < 6000:
		tries += 1
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf()) * 100.0
		var px: float = cos(a) * r
		var pz: float = sin(a) * r
		var near: float = 9999.0
		for h in spots:
			var hv: Vector3 = h
			near = minf(near, Vector2(hv.x - px, hv.z - pz).length())
		if near < 3.5:
			continue
		if H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(px, pz), 1.2):
			continue
		var y: float = float(H.game.height_at(px, pz))
		if y < float(H.LAKE_WATER_Y) + 0.5:
			continue
		var kind: int = placed % 5
		var col: Color = cols[placed % cols.size()]
		var nm := "Prop_%d" % placed
		match kind:
			0:
				_cyl(0.32, 0.95, Vector3(px, y + 0.48, pz), col, nm, root)
			1:
				_box(Vector3(0.85, 0.85, 0.85), Vector3(px, y + 0.43, pz), col, nm, root)
			2:
				_box(Vector3(2.4, 1.05, 0.35), Vector3(px, y + 0.53, pz), Color(0.50, 0.41, 0.30), nm, root)
			3:
				_box(Vector3(1.9, 0.55, 1.1), Vector3(px, y + 0.35, pz), Color(0.33, 0.22, 0.12), nm, root)
			4:
				_box(Vector3(0.9, 0.45, 0.7), Vector3(px, y + 0.22, pz), Color(0.45, 0.40, 0.33), nm, root)
		placed += 1
	print("PROPS n=", placed, " tries=", tries, " ms=", Time.get_ticks_msec() - t0)
	# فلاج قياس: --nodecor يطفّي الديكال والقماش عشان نقيس فرق البكسلات بين الرنّين.
	if not OS.get_cmdline_user_args().has("--nodecor"):
		_make_ground_decals(root)
		_make_ground_map(root)
		_make_laundry(root)


# ===== ٢٨-١٢ (main ١:٠٦): ديكال الأرض + قماش معلّق =====
# من القياس: عناصر الشارع ٢٦.٩ مقابل ٧١.٦/١٠٠ ألف بكسل، والعناصر الأفقية ٧.٨ مقابل ٣٤.٨.
# كله MultiMesh: ٤ رسمات للديكال + ٤ للقماش، مفيش موديل جديد.

func _mm_flat(parent: Node3D, nm: String, count: int, c: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	mm.mesh = pm
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.96
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# ٢٨-١٢ (main ١٦:٤١): تلاشي نصف قطرى — ألفا صفر عند الحافة، فالواحد مايتقراش بلاطة.
	var _im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for _y in 64:
		for _x in 64:
			var _d: float = Vector2(float(_x) - 31.5, float(_y) - 31.5).length() / 32.0
			var _a: float = clampf(1.0 - _d, 0.0, 1.0)
			_a = _a * _a * (3.0 - 2.0 * _a)
			_im.set_pixel(_x, _y, Color(1.0, 1.0, 1.0, _a))
	mat.albedo_texture = ImageTexture.create_from_image(_im)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi

func _ok_spot(px: float, pz: float, clear: float) -> bool:
	var spots: Array = []
	if H.game != null:
		spots = H.game.house_spots
	for h in spots:
		var hv: Vector3 = h
		if Vector2(hv.x - px, hv.z - pz).length() < clear:
			return false
	if H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(px, pz), 1.0):
		return false
	var y: float = float(H.game.height_at(px, pz))
	if y < float(H.LAKE_WATER_Y) + 0.5:
		return false
	return true

func _make_ground_decals(root: Node3D) -> void:
	# ٢٨-١٢ (main ١:٥٠): القياس الأول: ١٦٠ ديكال على دايرة ٩٥ م = واحد كل ١٧٧ م²،
	# يعني صفر في الكادر. دلوقتي: ملزوقة على واجهات البيوت جوه ٤٥ م، ٣٠٠ ديكال.
	var t0 := Time.get_ticks_msec()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228 + 7
	# ٢٨-١٢ (task ٣:٥٠ — موافقة main): الكثافة واللون. القياس القديم: ٥٤١ ديكال
	# = واحد/١٩٤ م² = ١-٤ بيكسل في الكادر العمودي، وكل الألوان جوه مدى لون الرمل.
	# الألوان الجديدة أبعد ما يمكن عن الرمل (208,192,163) — حجارة رمادية وبقع غامقة.
	# ٢٨-١٢ (main ١٦:٤١): الأرض كانت بتقرا بلاط — الحل في الشكل مش العدد:
	# تلاشي للحافة + لون قريب من الرمل (فرق ≤ ١٥٪ سطوع) + عدد أقل ومقاس أكبر.
	var cols := [Color(0.72, 0.66, 0.55), Color(0.84, 0.80, 0.71), Color(0.62, 0.57, 0.47), Color(0.76, 0.70, 0.60)]
	var sizes := [Vector2(7.0, 2.6), Vector2(7.0, 0.70), Vector2(4.0, 0.35), Vector2(2.8, 2.8)]
	var names := ["DecalPath", "DecalKerb", "DecalCrack", "DecalGravel"]
	# ٢٨-١٢: مركز البيوت مش مكان نزول اللاعب (فرق ٢٤٦ م في القياس). الديكال بيتوسّط على
	# نقاط الإنزال (zone_landing_sites) — المكان اللي اللاعب بيشوفه في أول ٦٠ ثانية.
	var spots: Array = []
	var ctr := Vector2.ZERO
	var centers: Array = []
	# zone_landing_sites فيها Dictionary مش Vector3 — ده كان بيعمل SCRIPT ERROR ويوقف
	# الديكال كله (اتأكدت من اللوج: town_props.gd:143 Dictionary→Vector3).
	if "zone_landing_sites" in H:
		for _ls in (H.zone_landing_sites as Array):
			var lsv := Vector3.ZERO
			if _ls is Vector3:
				lsv = _ls
			elif _ls is Dictionary:
				var _ld: Dictionary = _ls
				var _lp = _ld.get("pos", _ld.get("position", null))
				if _lp is Vector3:
					lsv = _lp
			if lsv != Vector3.ZERO:
				centers.append(Vector2(lsv.x, lsv.z))
	if centers.is_empty() and H.game != null:
		var all0: Array = H.game.house_spots
		if not all0.is_empty():
			var c0 := Vector2.ZERO
			for h0 in all0:
				var hv00: Vector3 = h0
				c0 += Vector2(hv00.x, hv00.z)
			centers.append(c0 / float(all0.size()))
	if not centers.is_empty():
		ctr = centers[0]
	# ٢٨-١٢: مكان نزول اللاعب بيتغيّر بين الرنّات (شوفت -٢٤٨ و-١١٧ بنفس السيد)،
	# فمفيش مركز واحد ينفع. الديكال بيتحط حوالين كل البيوت، في أي مكان ينزل فيه يبقى فيه ديكال.
	if H.game != null:
		for h in H.game.house_spots:
			spots.append(h)
		if not spots.is_empty():
			var c1 := Vector2.ZERO
			for h1 in spots:
				var hv1: Vector3 = h1
				c1 += Vector2(hv1.x, hv1.z)
			ctr = c1 / float(spots.size())
			centers = [ctr]
	var want := [500, 350, 400, 250]
	var tf: Array = [[], [], [], []]
	var tries := 0
	var total := 0
	while total < 1500 and tries < 400000:
		tries += 1
		var kind: int = total % 4
		if tf[kind].size() >= int(want[kind]):
			kind = (kind + 1) % 4
			if tf[kind].size() >= int(want[kind]):
				continue
		var base := Vector3.ZERO
		if not spots.is_empty() and rng.randf() < 0.8:
			base = spots[rng.randi() % spots.size()]
		else:
			var ra: float = rng.randf() * TAU
			var rr: float = sqrt(rng.randf()) * 34.0
			var cc: Vector2 = centers[rng.randi() % centers.size()] if not centers.is_empty() else ctr
			base = Vector3(cc.x + cos(ra) * rr, 0.0, cc.y + sin(ra) * rr)
		var ang2: float = rng.randf() * TAU
		var dd: float = 1.6 + rng.randf() * 1.6
		var px: float = base.x + cos(ang2) * dd
		var pz: float = base.z + sin(ang2) * dd

		# الديكال بيتحط على الشارع نفسه: مفيش رفض للطريق هنا (ده مكانه)، بس ميّة/بيوت.
		var _y0: float = float(H.game.height_at(px, pz))
		if _y0 < float(H.LAKE_WATER_Y) + 0.5:
			continue
		var _near := false
		for h2 in (H.game.house_spots if H.game != null else []):
			var h2v: Vector3 = h2
			if Vector2(h2v.x - px, h2v.z - pz).length() < 0.6:
				_near = true
				break
		if _near:
			continue
		var y: float = float(H.game.height_at(px, pz))
		var sz: Vector2 = sizes[kind]
		var ang: float = rng.randf() * TAU
		var bs := Basis(Vector3.UP, ang).scaled(Vector3(sz.x, 1.0, sz.y))
		tf[kind].append(Transform3D(bs, Vector3(px, y + 0.15, pz)))
		total += 1
	for k in 4:
		var arr: Array = tf[k]
		if arr.is_empty():
			continue
		var mmi := _mm_flat(root, String(names[k]), arr.size(), cols[k])
		for i in arr.size():
			mmi.multimesh.set_instance_transform(i, arr[i])
	print("DECALS path=", tf[0].size(), " kerb=", tf[1].size(), " crack=", tf[2].size(), " gravel=", tf[3].size(),
		" spots45=", spots.size(), " centers=", centers.size(),
		" ctr=", ctr, " c0=", (centers[0] if not centers.is_empty() else Vector2.ZERO),
		" tries=", tries, " ms=", Time.get_ticks_msec() - t0)
	# تفريغ مواضع البيوت عشان نحسب أقرب بيت لنقطة نزول اللاعب بعد الرن.
	var _f := FileAccess.open("/tmp/house_spots.txt", FileAccess.WRITE)
	if _f != null:
		for h9 in spots:
			var hv9: Vector3 = h9
			_f.store_line("%f %f" % [hv9.x, hv9.z])
		_f.close()

func _make_ground_map(root: Node3D) -> void:
	var t0 := Time.get_ticks_msec()
	var tex: Texture2D = load("res://models/ground/ground_map.png") as Texture2D
	if tex == null:
		print("GROUNDMAP missing_texture")
		return
	var grain: Texture2D = load("res://models/ground/sand_grain.png") as Texture2D
	var span := 400.0
	var n := 80
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in n:
		for ix in n:
			var x0: float = -span * 0.5 + span * float(ix) / float(n)
			var x1: float = -span * 0.5 + span * float(ix + 1) / float(n)
			var z0: float = -span * 0.5 + span * float(iz) / float(n)
			var z1: float = -span * 0.5 + span * float(iz + 1) / float(n)
			var p00 := Vector3(x0, float(H.game.height_at(x0, z0)) + 0.08, z0)
			var p10 := Vector3(x1, float(H.game.height_at(x1, z0)) + 0.08, z0)
			var p11 := Vector3(x1, float(H.game.height_at(x1, z1)) + 0.08, z1)
			var p01 := Vector3(x0, float(H.game.height_at(x0, z1)) + 0.08, z1)
			var u0: float = float(ix) / float(n)
			var u1: float = float(ix + 1) / float(n)
			var v0: float = float(iz) / float(n)
			var v1: float = float(iz + 1) / float(n)
			var quad: Array = [[p00, Vector2(u0, v0)], [p10, Vector2(u1, v0)], [p11, Vector2(u1, v1)],
				[p00, Vector2(u0, v0)], [p11, Vector2(u1, v1)], [p01, Vector2(u0, v1)]]
			for q in quad:
				var qv: Vector3 = q[0]
				var quv: Vector2 = q[1]
				st.set_normal(Vector3.UP)
				st.set_uv(quv)
				st.set_uv2(quv * (span / 3.0))
				st.add_vertex(qv)
	var mesh: ArrayMesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if grain != null:
		mat.detail_enabled = true
		mat.detail_albedo = grain
		mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	var mi := MeshInstance3D.new()
	mi.name = "GroundMap"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	print("GROUNDMAP mesh=", n, "x", n, " span=", span, " tris=", n * n * 2, " ms=", Time.get_ticks_msec() - t0)


func _make_laundry(root: Node3D) -> void:
	var t0 := Time.get_ticks_msec()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228 + 11
	var spots: Array = []
	if H.game != null:
		spots = H.game.house_spots
	if spots.is_empty():
		print("LAUNDRY none")
		return
	var ccols := [Color(0.20, 0.26, 0.50), Color(0.14, 0.50, 0.48), Color(0.90, 0.88, 0.82), Color(0.66, 0.36, 0.24)]
	var mms: Array = []
	for k in 4:
		mms.append(_mm_flat(root, "Cloth%d" % k, 40, ccols[k]))
	var got := [0, 0, 0, 0]
	var lines := 0
	var tries := 0
	while lines < 34 and tries < 900:
		tries += 1
		var sp: Vector3 = spots[rng.randi() % spots.size()]
		var ang: float = rng.randf() * TAU
		var ln: float = 3.0 + rng.randf() * 1.2
		var ax := Vector3(sp.x + cos(ang) * ln * 0.5, 0.0, sp.z + sin(ang) * ln * 0.5)
		var bx := Vector3(sp.x - cos(ang) * ln * 0.5, 0.0, sp.z - sin(ang) * ln * 0.5)
		if not _ok_spot(ax.x, ax.z, 1.0) or not _ok_spot(bx.x, bx.z, 1.0):
			continue
		var ay: float = float(H.game.height_at(ax.x, ax.z)) + 2.55
		var by: float = float(H.game.height_at(bx.x, bx.z)) + 2.55
		_box(Vector3(0.07, 2.7, 0.07), Vector3(ax.x, ay - 1.35, ax.z), Color(0.34, 0.24, 0.15), "Lp_%d_a" % lines, root)
		_box(Vector3(0.07, 2.7, 0.07), Vector3(bx.x, by - 1.35, bx.z), Color(0.34, 0.24, 0.15), "Lp_%d_b" % lines, root)
		var mid := Vector3((ax.x + bx.x) * 0.5, (ay + by) * 0.5, (ax.z + bx.z) * 0.5)
		var dir := (Vector3(bx.x, by, bx.z) - Vector3(ax.x, ay, ax.z))
		var rope := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.035, 0.035, dir.length())
		rope.mesh = rm
		rope.material_override = _mat(Color(0.72, 0.68, 0.58))
		rope.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), mid)
		rope.name = "Rope_%d" % lines
		root.add_child(rope)
		for j in 4:
			var f: float = 0.18 + 0.21 * float(j)
			var cp := Vector3(ax.x + dir.x * f, ay + (by - ay) * f - 0.42, ax.z + dir.z * f)
			var cw: float = 0.45 + rng.randf() * 0.25
			var ch: float = 0.65 + rng.randf() * 0.35
			var kk: int = (lines + j) % 4
			if got[kk] >= 40:
				continue
			var bs2 := Basis(Vector3.UP, ang + PI * 0.5).scaled(Vector3(cw, ch, 1.0)) * Basis(Vector3.RIGHT, -PI * 0.5)
			var mmi3: MultiMeshInstance3D = mms[kk]
			mmi3.multimesh.set_instance_transform(got[kk], Transform3D(bs2, cp))
			got[kk] += 1
		lines += 1
	for k in 4:
		var mmi4: MultiMeshInstance3D = mms[k]
		mmi4.multimesh.instance_count = got[k]
	print("LAUNDRY lines=", lines, " cloth=", got[0] + got[1] + got[2] + got[3], " ms=", Time.get_ticks_msec() - t0)
