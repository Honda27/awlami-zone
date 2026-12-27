extends RefCounted
# ============================================================================
# وحدة scenery — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H`.
# ============================================================================
var H = null


func _init(host) -> void:
	H = host


func make_borders() -> void:
	var body := StaticBody3D.new()
	body.name = "PlayAreaBorder"
	var segs := 48
	var seg_len: float = TAU * H.BORDER_R / float(segs) * 1.12
	for i in segs:
		var a: float = TAU * float(i) / float(segs)
		var a2: float = TAU * float(i + 1) / float(segs)
		var mid: Vector3 = Vector3(cos(a) * H.BORDER_R, 0.0, sin(a) * H.BORDER_R)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(seg_len, 60.0, 2.0)
		cs.shape = sh
		var gy: float = H.game.height_at(mid.x, mid.z)
		cs.position = Vector3(mid.x, gy + 20.0, mid.z)
		cs.rotation.y = -a2 + PI * 0.5
		body.add_child(cs)
	H.add_child(body)
	print("BORDER radius_m=", H.BORDER_R, " segments=", segs, " dist_from_spawn_m=", snappedf(H.BORDER_R, 0.1))


# 24-12 (طلب main): جسم البيت موديل حقيقي من models/br بدل بلوك الـKit.
# المواقع تفضل من الـJSON (house_spots/footprints) والـ452 طريق زي ما هي.
# بيتفعّل بـ --housemodels. الافتراضي زي ما هو.


# 27-12 (main ٤:٥٩): مشهد جبال بعيد من نفس بيانات الـDEM — ميش منفصل بره منطقة اللعب.
# ٢٥ كم span من z12 (١٣١ كيلوبايت) ⇒ ٩٦×٩٦ خانة ≈ ١٨ ألف مثلث. مش أرض قابلة للمشي.
# 27-12 (main ٥:١٤): ٩٦ خانة على ٢٥ كم = ٢٦٠ م للخانة — ده اللي كان بيطلّع القمة مسطحة.
# ١٦٠ خانة = ١٥٦ م، والـDEM بقى z14 (١٠٢٤) بدل z12 (٢٥٦).
const FAR_N := 160
const FAR_SPAN := 25000.0
const FAR_INNER := 1000.0
const FAR_DEM_N := 1024


static func _far_h(dem: PackedFloat32Array, x: float, z: float) -> float:
	var far := _dem_h(dem, x, z, FAR_SPAN, FAR_DEM_N)
	var r := Vector2(x, z).length()
	if r >= 1800.0:
		return far
	var local := TerrainField.height(x, z)
	return lerpf(local, far, smoothstep(1050.0, 1800.0, r))


static func _dem_h(dem: PackedFloat32Array, x: float, z: float, span: float, n: int) -> float:
	var u: float = (x + span * 0.5) / span * float(n - 1)
	var v: float = (z + span * 0.5) / span * float(n - 1)
	u = clampf(u, 0.0, float(n) - 1.001)
	v = clampf(v, 0.0, float(n) - 1.001)
	var i0 := int(floor(u))
	var j0 := int(floor(v))
	var fu := u - float(i0)
	var fv := v - float(j0)
	var h00: float = dem[j0 * n + i0]
	var h10: float = dem[j0 * n + i0 + 1]
	var h01: float = dem[(j0 + 1) * n + i0]
	var h11: float = dem[(j0 + 1) * n + i0 + 1]
	return lerpf(lerpf(h00, h10, fu), lerpf(h01, h11, fu), fv)


func make_far_mountains() -> void:
	var f := FileAccess.open("res://data/dem_far_1024_z14.bin", FileAccess.READ)
	if f == null:
		print("FARMT missing res://data/dem_far_1024_z14.bin")
		return
	var need: int = FAR_DEM_N * FAR_DEM_N * 2
	var buf := f.get_buffer(need)
	if buf.size() < need:
		print("FARMT short buf=", buf.size(), " need=", need)
		return
	var dem := PackedFloat32Array()
	dem.resize(FAR_DEM_N * FAR_DEM_N)
	var mn := 99999.0
	var mx := -99999.0
	for i in FAR_DEM_N * FAR_DEM_N:
		var h := float(buf.decode_s16(i * 2)) - 1.5
		dem[i] = h
		mn = minf(mn, h)
		mx = maxf(mx, h)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step: float = FAR_SPAN / float(FAR_N)
	var quads := 0
	for j in FAR_N:
		for i in FAR_N:
			var x0: float = -FAR_SPAN * 0.5 + float(i) * step
			var z0: float = -FAR_SPAN * 0.5 + float(j) * step
			var ccx: float = x0 + step * 0.5
			var ccz: float = z0 + step * 0.5
			if Vector2(ccx, ccz).length() < FAR_INNER:
				continue
			# 27-12 (main ٥:٠٣): الحلقة الداخلية كانت بتنزل من ارتفاع الأرض (~٤٠ م) لـ−١٫٥ م
			# فبتعمل حيطة غامقة على الأفق. بنعمل تدرّج من ارتفاع الأرض المحلية للـDEM البعيد.
			var p00 := Vector3(x0, _far_h(dem, x0, z0), z0)
			var p10 := Vector3(x0 + step, _far_h(dem, x0 + step, z0), z0)
			var p01 := Vector3(x0, _far_h(dem, x0, z0 + step), z0 + step)
			var p11 := Vector3(x0 + step, _far_h(dem, x0 + step, z0 + step), z0 + step)
			for tri in [[p00, p01, p10], [p10, p01, p11]]:
				for vv in tri:
					var hh: float = (vv as Vector3).y
					# ٢٧-١٢ (main ٥:١٤): الألوان مقيسة من البكسل مش مخمّنة —
					# العشب المرسوم في اللقطة (129,162,53) ⇒ ٠٫٥١,٠٫٦٤,٠٫٢١.
					var c := Color(0.51, 0.64, 0.21)          # سهل ساحلي = نفس العشب المرسوم
					# ٢٧-١٢ (main ٥:٣٠): البحر في الـDEM عند ٠ بالظبط، والسهل كمان بيوصل ٠،
					# فالعتبة لوحدها مش كفاية. الشريط البحري في الـDEM كله عند z<0 (الساحل
					# جنوب المدينة) — ٢٨ نقطة بحر عند z>0 مقابل ٣ عند z<0 في مسح ٢٥٦×٢٥٦.
					if hh < 1.0 and (vv as Vector3).z < -600.0:
						c = Color(0.13, 0.30, 0.38)           # بحر (الشبكة البعيدة بترسم مكان الميّة)
					else:
						c = c.lerp(Color(0.42, 0.45, 0.28), clampf((hh - 8.0) / 260.0, 0.0, 1.0))
						c = c.lerp(Color(0.52, 0.48, 0.38), clampf((hh - 300.0) / 500.0, 0.0, 1.0))
						c = c.lerp(Color(0.66, 0.63, 0.56), clampf((hh - 800.0) / 500.0, 0.0, 1.0))
						c = c.lerp(Color(0.80, 0.81, 0.80), clampf((hh - 1300.0) / 400.0, 0.0, 1.0))
					# ٢٧-١٢ (قرار main ٥:٣٢): شيلت الضباب المحسوب من ألوان الرؤوس —
					# التزويق في الألوان بيتعارض مع أي تغيير إضاءة. الجبل بياخد ضباب
					# البيئة الطبيعي (env.gd: density 1.0 · begin 250 · end 14000 · curve 1.6).
					st.set_color(c)
					st.set_normal(Vector3.UP)
					st.add_vertex(vv)
			quads += 1
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	if mesh == null:
		print("FARMT mesh=null")
		return
	var mi := MeshInstance3D.new()
	mi.name = "FarMountains"
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	# 27-12 (main ٥:١٢): من الأرض بنشوف الجبل بزاوية منخفضة — الإضاءة كانت بتخليه
	# شظايا سودا. UNSHADED + بلا cull = سيلويت ثابت من أي زاوية.
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(mi)
	print("FARMT dem=", FAR_DEM_N, " grid=", FAR_N, " quads=", quads, " verts=", mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), " min=", snappedf(mn, 0.1), " max=", snappedf(mx, 0.1), " span_m=", int(FAR_SPAN))


func make_horizon():
	# 27-12 (main ٥:٠٠): مع DEM حقيقي + مشهد الجبال البعيد، حلقة السهل الصناعي بقت
	# بتغطي الأفق وتخفي الجبال. بنبنيها بس لو الـDEM مش موجود (fallback).
	if not is_nan(TerrainField.dem_sample(0.0, 0.0)):
		print("HORIZON skipped (real DEM + far mountains)")
		return
	var noise = FastNoiseLite.new()
	noise.seed = 4242
	noise.frequency = 0.006
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4

	# ١) سهل بعيد: حلقة أرض من ٢٤٠ لـ٧٠٠ م على -٥ م — تسد الفجوة بين حافة الخريطة والجبال
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 240
	var c_in := Color(0.105, 0.122, 0.077)
	var c_mid := Color(0.147, 0.161, 0.119)
	# 22-12: حافة السهل البعيد بتاخد لون الضباب بالظبط — قبل كده كانت أزرق فاتح ×٢٫٣٥ فطلعت شريط رمادي فاتح في الأفق
	var c_out := Color(0.154, 0.168, 0.126)
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		# الحافة الداخلية بتاخد ارتفاع الأرض نفسها عند ٢٣٨ م — مفيش هبوط مفاجئ ولا جزيرة طايرة
		# 27-12 (main ٤:٤٧): التضاريس بقت من DEM وبتغطي لحد ١٠٣٥ م — الهورايزن لازم يبدأ
		# من حافة التضاريس مش من ٢٣٨ م، وإلا حلقة السهل بتغطي الجبال الحقيقية.
		var _ring_in: float = H.HALF - 2.0
		var h0: float = H.game.height_at(cos(a0) * _ring_in, sin(a0) * _ring_in) - 0.4
		var h1: float = H.game.height_at(cos(a1) * _ring_in, sin(a1) * _ring_in) - 0.4
		var i0 := Vector3(cos(a0) * _ring_in, h0, sin(a0) * _ring_in)
		var i1 := Vector3(cos(a1) * _ring_in, h1, sin(a1) * _ring_in)
		var m0 := Vector3(cos(a0) * (H.HALF + 380.0), h0 - 0.6, sin(a0) * (H.HALF + 380.0))
		var m1 := Vector3(cos(a1) * (H.HALF + 380.0), h1 - 0.6, sin(a1) * (H.HALF + 380.0))
		var o0 := Vector3(cos(a0) * (H.HALF + 850.0), h0 - 1.5, sin(a0) * (H.HALF + 850.0))
		var o1 := Vector3(cos(a1) * (H.HALF + 850.0), h1 - 1.5, sin(a1) * (H.HALF + 850.0))
		st.set_color(c_in); st.add_vertex(i0); st.set_color(c_mid); st.add_vertex(m0); st.set_color(c_mid); st.add_vertex(m1)
		st.set_color(c_in); st.add_vertex(i0); st.set_color(c_mid); st.add_vertex(m1); st.set_color(c_in); st.add_vertex(i1)
		st.set_color(c_mid); st.add_vertex(m0); st.set_color(c_out); st.add_vertex(o0); st.set_color(c_out); st.add_vertex(o1)
		st.set_color(c_mid); st.add_vertex(m0); st.set_color(c_out); st.add_vertex(o1); st.set_color(c_mid); st.add_vertex(m1)
	add_horizon_mesh(st.commit(), "HorizonPlain")

	# ٢) سلسلتين جبال — القريبة أوطى والبعيدة أعلى، عشان يبقى فيه عمق
	# لون أفق السما نفسه (نفس قيمة sky.gd/env.gd) — الجبال بتدوب فيه بالمسافة
	var sky_h := Color(0.210, 0.245, 0.287)
	var rings = [
		# 22-12: الجبال البعيدة كانت أفتح من الضباب فبقت شريط فاتح — دلوقتي بتدوب في لون الضباب
		{"r": 620.0, "h": 34.0, "amp": 30.0, "col": Color(0.154, 0.168, 0.126).lerp(sky_h, 0.18)},
		{"r": 860.0, "h": 55.0, "amp": 42.0, "col": Color(0.154, 0.168, 0.126).lerp(sky_h, 0.42)},
	]
	for ring in rings:
		var r: float = ring["r"]
		var base_h: float = ring["h"]
		var amp: float = ring["amp"]
		var col: Color = ring["col"]
		var rs := 420
		var tops := []
		for i in rs + 1:
			var a := TAU * float(i) / float(rs)
			var n := noise.get_noise_2d(cos(a) * 260.0, sin(a) * 260.0)
			var n2 := noise.get_noise_2d(cos(a) * 80.0 + 31.0, sin(a) * 80.0 - 17.0)
			var n3 := noise.get_noise_2d(cos(a) * 40.0 - 77.0, sin(a) * 40.0 + 53.0)
			var h := base_h + amp * (0.5 + 0.5 * n) + amp * 0.55 * absf(n2) + amp * 0.30 * absf(n3)
			tops.append(Vector3(cos(a) * r, h, sin(a) * r))
		var st2 = SurfaceTool.new()
		st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in rs:
			var p0: Vector3 = tops[i]
			var p1: Vector3 = tops[i + 1]
			var b0 := Vector3(p0.x, -30.0, p0.z)
			var b1 := Vector3(p1.x, -30.0, p1.z)
			var low: Color = col.lerp(Color(0.115, 0.126, 0.095), 0.62)
			st2.set_color(low)
			st2.add_vertex(b0); st2.add_vertex(b1); st2.set_color(col); st2.add_vertex(p1)
			st2.set_color(low)
			st2.add_vertex(b0); st2.set_color(col); st2.add_vertex(p1); st2.set_color(col); st2.add_vertex(p0)
		add_horizon_mesh(st2.commit(), "HorizonRidge")


func add_horizon_mesh(mesh: ArrayMesh, nm: String):
	# 22-12: الأفق الصناعي (سهل + سلسلتين جبال) كان هو الشريط الرمادي الفاتح اللي بيقطع المشهد.
	# الأرض نفسها بقت توصل للأفق، فالأفق الصناعي اتقفل افتراضيًا — مش اتشال: `--horizon` بيرجّعه.
	if not OS.get_cmdline_user_args().has("--horizon"):
		return
	var mi = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if nm == "HorizonPlain":
		m.albedo_texture = load("res://textures/terrain/ph_ground_diff.jpg")
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.16, 0.16, 0.16)
		m.albedo_color = Color(0.438, 0.438, 0.438)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(mi)

# 22-12: موديلات Poly Haven حقيقية (CC0) في العالم — صخور وشجرة، بتتكرر على الأرض


func make_outfits():
	var list = [
		{"p": "res://models/soldier.glb", "x": -3.0, "z": 22.0},
		{"p": "res://models/char/Male_Casual.glb", "x": 0.0, "z": 22.0},
		{"p": "res://models/char/Male_LongSleeve.glb", "x": 3.0, "z": 22.0},
	]
	var n := 0
	for e in list:
		if not ResourceLoader.exists(String(e["p"])):
			print("OUTFIT missing ", e["p"])
			continue
		var ps: PackedScene = load(String(e["p"]))
		if ps == null:
			print("OUTFIT load_fail ", e["p"])
			continue
		var node: Node3D = ps.instantiate()
		var r = H._terrain.measure_y(node, node.transform)
		var lo: float = r.x
		var hi: float = r.y
		var raw: float = hi - lo
		if raw > 0.01:
			var k: float = 1.75 / raw
			node.scale = Vector3(k, k, k)
			var y: float = float(H.game.height_at(float(e["x"]), float(e["z"])))
			node.position = Vector3(float(e["x"]), y - lo * k, float(e["z"]))
		else:
			var y2: float = float(H.game.height_at(float(e["x"]), float(e["z"])))
			node.position = Vector3(float(e["x"]), y2, float(e["z"]))
		node.rotation_degrees.y = 180.0
		node.name = "Outfit%d" % n
		# 24-12 (عيب مقاس): موديل الجندي جاي بخامة فيها emission أبيض (1,1,1) بقوة ٠٫٣
		# ⇒ الشخصية بتبان مغسولة وفاتحة. بنطفي الانبعاث الأبيض ونسيب لون التكستشر.
		var fixed_emis := 0
		var albedo_fixed := 0
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			var m2 := mi as MeshInstance3D
			if m2.mesh == null:
				continue
			for si in m2.mesh.get_surface_count():
				var sm = m2.mesh.surface_get_material(si)
				if sm is BaseMaterial3D:
					var b := sm as BaseMaterial3D
					# 24-12 (طلب main): الجندي albedo ٠٫٩١ + roughness ١٫٠ = سطح أبيض فلات.
					if b.albedo_color.r > 0.85 and b.albedo_color.g > 0.85 and b.albedo_color.b > 0.85:
						var nm2 := b.duplicate() as BaseMaterial3D
						nm2.albedo_color = Color(0.6, 0.6, 0.6)
						nm2.roughness = 0.7
						m2.set_surface_override_material(si, nm2)
						albedo_fixed += 1
					if b.emission_enabled and b.emission.r > 0.9 and b.emission.g > 0.9 and b.emission.b > 0.9:
						var nm := b.duplicate() as BaseMaterial3D
						nm.emission_enabled = false
						nm.emission_energy_multiplier = 0.0
						m2.set_surface_override_material(si, nm)
						fixed_emis += 1
		if albedo_fixed > 0:
			print("OUTFIT_ALB fixed=", albedo_fixed, " path=", String(e["p"]))
		if fixed_emis > 0:
			print("OUTFIT_EMIS fixed=", fixed_emis, " path=", String(e["p"]))
		H.add_child(node)
		print("OUTFIT ", String(e["p"]), " raw_h=", snappedf(raw, 0.01), " scale=", snappedf(node.scale.x, 0.001))
		n += 1
	print("OUTFITS placed=", n)


func _glb_scene(path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		return null
	return doc.generate_scene(st) as Node3D


func place_ph_models():
	var t0 = Time.get_ticks_msec()
	var defs := [
		{"path": "res://lod/boulder_01_lod10k.glb", "n": 6, "smin": 0.55, "smax": 1.5, "shadow": false},
		{"path": "res://lod/namaqualand_boulder_02_lod10k.glb", "n": 4, "smin": 0.5, "smax": 1.2, "shadow": false},
		{"path": "res://models/ph/quiver_tree_01/quiver_tree_01_2k.gltf", "n": 4, "smin": 0.85, "smax": 1.25, "shadow": true},
	]
	var rng = RandomNumberGenerator.new()
	rng.seed = 771
	var placed := 0
	for d in defs:
		var tpl: Node3D = null
		if ResourceLoader.exists(d["path"]):
			var ps0 = load(d["path"]) as PackedScene
			if ps0 != null:
				tpl = ps0.instantiate() as Node3D
		if tpl == null:
			tpl = _glb_scene(d["path"])
		if tpl == null:
			print("PH_MISSING ", d["path"])
			continue
		var made := 0
		var guard := 0
		while made < int(d["n"]) and guard < 400:
			guard += 1
			var p: Vector3 = H.game.random_ground_point(Vector2.ZERO, H.HALF * 1.25)
			if H.game._near_house(p, 12.0):
				continue
			var mi := tpl.duplicate() as Node3D
			if mi == null:
				continue
			var sc: float = rng.randf_range(d["smin"], d["smax"])
			mi.scale = Vector3.ONE * sc
			mi.rotation.y = rng.randf() * TAU
			mi.position = Vector3(p.x, H.game.height_at(p.x, p.z) - 0.12 * sc, p.z)
			for ch in mi.find_children("*", "GeometryInstance3D", true, false):
				(ch as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			H.add_child(mi)
			made += 1
		print("PH_MODEL path=", d["path"], " placed=", made)
		placed += made
	print("PH_TOTAL placed=", placed, " ms=", Time.get_ticks_msec() - t0)

# 23-12: خريطة الزون من zone_maps (3dassets) بدل/جنب البناء القديم.
# آمنة: لو فشلت، H.zone_map_ok يفضل false والبناء القديم يكمل زي ما هو.
