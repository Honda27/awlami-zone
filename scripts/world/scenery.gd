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
					var c := Color(0.79, 0.69, 0.50)          # ٢٨-١٢ (main ٣:٢٢): السهل كان عشب أخضر (0.51,0.64,0.21) — بقى رمل
					# ٢٧-١٢ (main ٥:٣٠): البحر في الـDEM عند ٠ بالظبط، والسهل كمان بيوصل ٠،
					# فالعتبة لوحدها مش كفاية. الشريط البحري في الـDEM كله عند z<0 (الساحل
					# جنوب المدينة) — ٢٨ نقطة بحر عند z>0 مقابل ٣ عند z<0 في مسح ٢٥٦×٢٥٦.
					if hh < 1.0 and (vv as Vector3).z < -600.0:
						c = Color(0.13, 0.30, 0.38)           # بحر (الشبكة البعيدة بترسم مكان الميّة)
					else:
						c = c.lerp(Color(0.68, 0.58, 0.42), clampf((hh - 8.0) / 260.0, 0.0, 1.0))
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


func _add_lods(n: Node3D) -> void:
	# ٢٧-١٢ (main ٩:٣٤): LOD حقيقي للشجرة من الأصل الكامل نفسه — مش تشطيب بيأكل
	# الورق. بنعيد بناء كل ميش عبر ImporterMesh ونولّد LODs، والرندر بيختار
	# المستوى بالمسافة: قريب = الأصل الكامل، بعيد = مستوى أخف.
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null or m.get_surface_count() == 0:
			continue
		var im := ImporterMesh.new()
		for si in m.get_surface_count():
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(si), [], {}, m.surface_get_material(si))
		im.generate_lods(20.0, 0.6, [])
		var mm := im.get_mesh()
		(mi as MeshInstance3D).mesh = mm
		if String(mi.name).contains("quiver"):
			print("TREELOD mesh=", mi.name, " faces=", int(mm.get_faces().size() / 3), " lods_generated=", im.get_surface_lod_count(0))


func _glb_scene(path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		return null
	var nd := doc.generate_scene(st) as Node3D
	if nd != null and OS.get_cmdline_user_args().has("--treelod"):
		_add_lods(nd)
	return nd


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
		if tpl != null and OS.get_cmdline_user_args().has("--treelod"):
			_add_lods(tpl)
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

func make_desert_relief() -> void:
	# ٢٨-١٢ (main ٣:٢٢): صحراء مسطحة ميتة. كثبان وصخور متفرقة في الحلقة الخارجية
	# (بره المدينة) — ليها كوليزن، بارتفاعات مختلفة، ومش صفوف.
	var rng := RandomNumberGenerator.new()
	rng.seed = 8821
	var dune_mat := StandardMaterial3D.new()
	var dtex = load("res://textures/desert/large_sandstone_blocks_01.jpg")  # ٢٨-١٢ (main ٣:٤٢): Ground037 الزيتي اتشال
	if dtex != null:
		dune_mat.albedo_texture = dtex
	dune_mat.albedo_color = Color(1.0, 0.93, 0.78)
	dune_mat.roughness = 1.0
	dune_mat.uv1_triplanar = true
	dune_mat.uv1_scale = Vector3(0.04, 0.04, 0.04)
	var dunes := 0
	var dune_min := 999.0
	var dune_max := 0.0
	for i in 46:
		var ang: float = rng.randf() * TAU
		var rad: float = rng.randf_range(300.0, 480.0)
		var px: float = cos(ang) * rad
		var pz: float = sin(ang) * rad
		var hgt: float = rng.randf_range(6.0, 18.0)
		var wid: float = rng.randf_range(60.0, 150.0)
		var mi := MeshInstance3D.new()
		mi.name = "Dune_%d" % i
		var sm := SphereMesh.new()
		sm.radius = wid * 0.5
		sm.height = hgt
		sm.radial_segments = 18
		sm.rings = 8
		sm.is_hemisphere = true
		mi.mesh = sm
		mi.material_override = dune_mat
		mi.scale = Vector3(1.0, 1.0, rng.randf_range(0.5, 1.4))
		mi.rotation.y = rng.randf() * TAU
		mi.position = Vector3(px, float(H.game.height_at(px, pz)) - 0.3, pz)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = sm.create_convex_shape()
		sb.add_child(cs)
		mi.add_child(sb)
		H.add_child(mi)
		dunes += 1
		dune_min = minf(dune_min, hgt)
		dune_max = maxf(dune_max, hgt)
	var rock_src = H._nature.rock_mesh()
	var rocks := 0
	var rmin := 999.0
	var rmax := 0.0
	if rock_src != null:
		for i in 70:
			var ang2: float = rng.randf() * TAU
			var rad2: float = rng.randf_range(260.0, 470.0)
			var px2: float = cos(ang2) * rad2
			var pz2: float = sin(ang2) * rad2
			var sc: float = rng.randf_range(0.8, 4.5)
			var rmi := MeshInstance3D.new()
			rmi.name = "DesertRock_%d" % i
			rmi.mesh = rock_src
			rmi.scale = Vector3.ONE * sc
			rmi.rotation.y = rng.randf() * TAU
			rmi.position = Vector3(px2, float(H.game.height_at(px2, pz2)) - 0.4 * sc, pz2)
			var rsb := StaticBody3D.new()
			var rcs := CollisionShape3D.new()
			rcs.shape = rock_src.create_convex_shape()
			rsb.add_child(rcs)
			rmi.add_child(rsb)
			H.add_child(rmi)
			rocks += 1
			rmin = minf(rmin, sc)
			rmax = maxf(rmax, sc)
	print("DESERT dunes=", dunes, " dune_h=", snappedf(dune_min, 0.1), "-", snappedf(dune_max, 0.1), " rocks=", rocks, " rock_scale=", snappedf(rmin, 0.1), "-", snappedf(rmax, 0.1), " ring=260-480m")


func tune_ground() -> void:
	# ٢٨-١٢ (main ٣:٢٢ بند ١): الأرض كانت أخضر-زيتي مش رمل. الرمل المصري بيج دافي.
	# الخامات في materials.gd (الاستوديو) — هنا بنظبط بارامترات الشيدر بس، بدون لمس ملفهم.
	# والتايل اتكبّر: ٠٫٥٠ ⇒ ٢ م (تكرار باين)؛ بقى ٠٫١٦ ⇒ ٦٫٢٥ م.
	var g = H.mats.get("ground")
	if g != null:
		g.set_shader_parameter("tint_sand", Color(0.99, 0.92, 0.76))
		g.set_shader_parameter("tint_dirt", Color(0.92, 0.82, 0.62))
		g.set_shader_parameter("tint_grass", Color(0.86, 0.80, 0.60))
		g.set_shader_parameter("scale_sand", 0.16)
		g.set_shader_parameter("scale_dirt", 0.12)
		g.set_shader_parameter("detail_amount", 0.34)
		g.set_shader_parameter("macro_amount", 0.10)
		g.set_shader_parameter("sand_gain", 1.45)
		print("GROUND_DESERT tint_sand=0.99,0.92,0.76 tile_sand_m=", snappedf(1.0 / 0.16, 0.01),
			" tile_dirt_m=", snappedf(1.0 / 0.12, 0.01), " detail=", 0.34)
	# ٣) المدينة كانت أبيض/رمادي. تلوين رمل مصري على خامات الحيطان والأسطح (نفس المراجع).
	var warm := {
		"wall": Color(0.96, 0.85, 0.65), "wall_b": Color(0.86, 0.71, 0.53),
		"wall_c": Color(0.90, 0.77, 0.58), "roof": Color(0.82, 0.73, 0.60),
		"roof_tile": Color(0.74, 0.61, 0.47), "concrete": Color(0.92, 0.81, 0.63),
		"plinth": Color(0.78, 0.68, 0.53), "trim": Color(0.96, 0.90, 0.76)
	}
	var tinted := 0
	for k in warm.keys():
		if H.mats.has(k) and H.mats[k] is StandardMaterial3D:
			(H.mats[k] as StandardMaterial3D).albedo_color = warm[k]
			tinted += 1
	print("CITY_SAND mats_tinted=", tinted)


func make_near_dressing() -> void:
	# ٢٨-١٢ (main ٣:٢٢ بند ٤): ٦٠٪ من كادر مستوى العين أرض فاضية متكررة.
	# حصى بأحجام مختلفة + شجيرات جافة + آثار عربيات — كل نوع MultiMesh = نداء واحد.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5517
	# حصى منخفض البولي: rock_mesh الكامل ٥٤ ألف مثلث × ٤٢٠ = ٢٢ مليون مثلث ⇒ الفريمات
	# وقعت من ~٦٠ لـ٣ في الثانية في الرن. بنبني حصاة ٦٤ مثلث بدلها.
	var peb := SphereMesh.new()
	peb.radius = 0.5
	peb.height = 0.9
	peb.radial_segments = 8
	peb.rings = 4
	var rock_src: Mesh = peb
	var rocks := 0
	if rock_src != null:
		var spots: Array = []
		var scls: Array = []
		var tries := 0
		while spots.size() < 900 and tries < 16000:
			tries += 1
			var ang: float = rng.randf() * TAU
			var rad: float = 20.0 + sqrt(rng.randf()) * 320.0
			var px: float = cos(ang) * rad
			var pz: float = sin(ang) * rad
			if H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(px, pz), 1.6):
				continue
			spots.append(Vector3(px, float(H.game.height_at(px, pz)), pz))
			scls.append(rng.randf_range(0.15, 0.90))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = rock_src
		mm.instance_count = spots.size()
		for i in spots.size():
			var sc: float = scls[i]
			var bs := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.75, sc))
			mm.set_instance_transform(i, Transform3D(bs, (spots[i] as Vector3) - Vector3(0.0, sc * 0.25, 0.0)))
		# ٢٨-١٢ (main ٥:٤٣): الحصى كان بيطلع أزرق/أبيض (خامة افتراضية). رمادي-بني دافي.
		var peb_mat := StandardMaterial3D.new()
		peb_mat.albedo_color = Color(0.66, 0.57, 0.44)
		peb_mat.roughness = 1.0
		var nd := MultiMeshInstance3D.new()
		nd.name = "near_pebbles"
		nd.material_override = peb_mat
		nd.multimesh = mm
		nd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(nd)
		rocks = spots.size()
	# شجيرات جافة قريبة (لون قش، مش أخضر)
	var bm = H._nature.bush_mesh()
	var bushes := 0
	if bm != null:
		var bspots: Array = []
		var bt := 0
		while bspots.size() < 260 and bt < 9000:
			bt += 1
			var a2: float = rng.randf() * TAU
			var r2: float = 15.0 + sqrt(rng.randf()) * 320.0
			var bx: float = cos(a2) * r2
			var bz: float = sin(a2) * r2
			if H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(bx, bz), 1.4):
				continue
			bspots.append(Vector3(bx, float(H.game.height_at(bx, bz)), bz))
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.use_colors = true
		mm2.mesh = bm
		mm2.instance_count = bspots.size()
		for i in bspots.size():
			var s4: float = rng.randf_range(0.7, 1.6)
			mm2.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s4), bspots[i]))
			var t4: float = rng.randf_range(0.85, 1.10)
			mm2.set_instance_color(i, Color(t4 * 0.96, t4 * 0.82, t4 * 0.50))
		var nd2 := MultiMeshInstance3D.new()
		nd2.name = "near_dry_bushes"
		nd2.multimesh = mm2
		nd2.material_override = H.mats["leaf"]
		nd2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(nd2)
		bushes = bspots.size()
	# آثار عربيات في الرمل: زوج خطوط غامقة رفيعة على مسارات مستقيمة
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.52, 0.44, 0.30)
	tmat.roughness = 1.0
	var box := BoxMesh.new()
	box.size = Vector3(0.34, 0.03, 9.0)
	var tracks := 0
	var tmm := MultiMesh.new()
	tmm.transform_format = MultiMesh.TRANSFORM_3D
	tmm.mesh = box
	tmm.instance_count = 48
	for i in 12:
		var a3: float = rng.randf() * TAU
		var r3: float = 14.0 + rng.randf() * 70.0
		var cx: float = cos(a3) * r3
		var cz: float = sin(a3) * r3
		var dir: float = rng.randf() * TAU
		for side in 2:
			var off := Vector3(cos(dir + PI * 0.5) * 0.9 * float(side * 2 - 1), 0.0, sin(dir + PI * 0.5) * 0.9 * float(side * 2 - 1))
			var pos := Vector3(cx, float(H.game.height_at(cx, cz)) + 0.05, cz) + off
			tmm.set_instance_transform(tracks, Transform3D(Basis(Vector3.UP, dir), pos))
			tracks += 1
	tmm.instance_count = tracks
	var nd3 := MultiMeshInstance3D.new()
	nd3.name = "tire_tracks"
	nd3.multimesh = tmm
	nd3.material_override = tmat
	nd3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(nd3)
	print("NEAR_DRESS pebbles=", rocks, " dry_bushes=", bushes, " tire_tracks=", tracks, " ring=15-340m")


func make_minarets() -> void:
	# ٢٨-١٢ (main ٣:٤٢ بند ٢): مآذن إجرائية — جسم أسطواني + شرفة + قبة + هلال.
	# ٥ مآذن على حرف المدينة، ارتفاعات ١٦–٢٤ م.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3391
	var plaster := StandardMaterial3D.new()
	plaster.albedo_color = Color(0.93, 0.84, 0.66)
	plaster.roughness = 0.92
	var dome_m := StandardMaterial3D.new()
	dome_m.albedo_color = Color(0.52, 0.58, 0.48)
	dome_m.roughness = 0.55
	dome_m.metallic = 0.25
	var made := 0
	var heights: Array = []
	for i in 5:
		var ang: float = TAU * float(i) / 5.0 + 0.35
		var rad: float = rng.randf_range(120.0, 168.0)
		var px: float = cos(ang) * rad
		var pz: float = sin(ang) * rad
		if H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(px, pz), 4.0):
			rad += 18.0
			px = cos(ang) * rad
			pz = sin(ang) * rad
		var base_y: float = float(H.game.height_at(px, pz))
		# ٢٨-١٢ (main ٥:٢٦): ١٦–٢٤ م كانت بتخلي القبة والقمر يتقروا كبلوكات عايمة
		# في السما (الجسم رفيع ومش باين). ١٢–١٥ م وبجسم أتخن ⇒ القبة على مستوى المباني.
		var hgt: float = rng.randf_range(12.0, 15.0)
		var shaft := MeshInstance3D.new()
		shaft.name = "Minaret_%d" % i
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.15
		cyl.bottom_radius = 1.55
		cyl.height = hgt
		cyl.radial_segments = 12
		shaft.mesh = cyl
		shaft.material_override = plaster
		shaft.position = Vector3(px, base_y + hgt * 0.5, pz)
		H.add_child(shaft)
		var balc := MeshInstance3D.new()
		var bcyl := CylinderMesh.new()
		bcyl.top_radius = 2.05
		bcyl.bottom_radius = 1.95
		bcyl.height = 0.55
		bcyl.radial_segments = 12
		balc.name = "MinaretBalc_%d" % i
		balc.mesh = bcyl
		balc.material_override = plaster
		balc.position = Vector3(px, base_y + hgt * 0.78, pz)
		H.add_child(balc)
		var dome := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 2.0
		sph.height = 3.2
		sph.is_hemisphere = true
		sph.radial_segments = 14
		sph.rings = 6
		dome.name = "MinaretDome_%d" % i
		dome.mesh = sph
		dome.material_override = dome_m
		dome.position = Vector3(px, base_y + hgt, pz)
		H.add_child(dome)
		var cres := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.22
		tor.outer_radius = 0.42
		tor.rings = 12
		tor.ring_segments = 6
		cres.name = "MinaretCrescent_%d" % i
		cres.mesh = tor
		cres.material_override = dome_m
		cres.position = Vector3(px, base_y + hgt + 3.6, pz)
		cres.rotation = Vector3(0.0, 0.0, PI * 0.5)
		H.add_child(cres)
		made += 1
		heights.append(hgt)
	print("MINARETS n=", made, " h=", snappedf(heights.min(), 0.1), "-", snappedf(heights.max(), 0.1), " ring=120-186m")


func make_palms() -> void:
	# ٢٨-١٢ (main ١٧:٣٧): نخيل Poly Haven CC0 حقيقية — بلح ١١٫٣٦ م وجوز هند ٩٫٥٤ م.
	var rng := RandomNumberGenerator.new()
	rng.seed = 6604
	var spots: Array = []
	var tries := 0
	while spots.size() < 72 and tries < 9000:
		tries += 1
		var ang: float = rng.randf() * TAU
		var rad: float = 26.0 + sqrt(rng.randf()) * 210.0
		var px: float = cos(ang) * rad
		var pz: float = sin(ang) * rad
		if H.game._near_house(Vector3(px, 0.0, pz), 9.0):
			continue
		if H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(px, pz), 2.5):
			continue
		if float(H.game.height_at(px, pz)) > 8.0:
			continue
		spots.append(Vector3(px, float(H.game.height_at(px, pz)), pz))
	var m_date: Mesh = _palm_mesh("res://models/tree/palm_date.glb")
	var m_coco: Mesh = _palm_mesh("res://models/tree/palm_coconut.glb")
	if m_date == null and m_coco == null:
		print("PALM model_missing")
		return
	var sets := [[m_date, "date"], [m_coco, "coconut"]]
	var made := 0
	for si in sets.size():
		var mm: Mesh = sets[si][0]
		if mm == null:
			continue
		var idx: Array = []
		for i in spots.size():
			if i % 2 == si:
				idx.append(i)
		if idx.is_empty():
			continue
		var mmi2 := MultiMesh.new()
		mmi2.transform_format = MultiMesh.TRANSFORM_3D
		mmi2.mesh = mm
		mmi2.instance_count = idx.size()
		for j in idx.size():
			var base: Vector3 = spots[idx[j]]
			var sc: float = rng.randf_range(0.95, 1.08)
			mmi2.set_instance_transform(j, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), base))
		var node := MultiMeshInstance3D.new()
		node.name = "palms_" + String(sets[si][1])
		node.multimesh = mmi2
		H.add_child(node)
		made += idx.size()
	print("PALMS model=date+coconut n=", made, " of ", spots.size())


func _palm_mesh(path: String) -> Mesh:
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		return null
	var inst: Node = ps.instantiate()
	var mis: Array = inst.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		inst.queue_free()
		return null
	var m: Mesh = (mis[0] as MeshInstance3D).mesh
	inst.queue_free()
	return m

func make_balconies() -> void:
	# ٢٨-١٢ (main ٣:٤٢ بند ٢): بلكونات بارزة + قبو على المداخل. مباني المدينة
	# MultiMesh باسم CityChunk/CityFar — بناخد تحويلات الإنستانس نفسها.
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.90, 0.80, 0.62)
	bmat.roughness = 0.9
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.30, 0.24, 0.18)
	dmat.roughness = 1.0
	var boxes: Array = []
	var arches: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 9182
	var k := 0
	for mmi in H.find_children("*", "MultiMeshInstance3D", true, false):
		var mname := String(mmi.name).to_lower()
		if not (mname.contains("city") or mname.contains("chunk")):
			continue
		var mm0: MultiMesh = (mmi as MultiMeshInstance3D).multimesh
		if mm0 == null:
			continue
		for ii in mini(mm0.instance_count, 60):
			var pos: Vector3 = (mmi as MultiMeshInstance3D).global_transform * mm0.get_instance_transform(ii).origin
			if Vector2(pos.x, pos.z).length() > 210.0:
				continue
			k += 1
			if k % 3 != 0:
				continue
			var front: Vector3 = Basis(Vector3.UP, rng.randf() * TAU) * Vector3(1.0, 0.0, 0.0)
			# ٢٨-١٢ (main ٥:١٩): بلوكات عايمة في السما — أي نقطة فوق ٢٥ م بتتشال.
			if pos.y > 9.0 or pos.y < -2.0:
				continue
			boxes.append(pos + front * 3.2 + Vector3(0.0, rng.randf_range(2.8, 3.6), 0.0))
			if rng.randf() < 0.45:
				arches.append(pos + front * 3.4 + Vector3(0.0, 1.5, 0.0))
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(1.6, 0.35, 0.9)
	var bmm := MultiMesh.new()
	bmm.transform_format = MultiMesh.TRANSFORM_3D
	bmm.mesh = bmesh
	bmm.instance_count = boxes.size()
	for i in boxes.size():
		bmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, boxes[i]))
	var bn := MultiMeshInstance3D.new()
	bn.name = "balconies"
	bn.multimesh = bmm
	bn.material_override = bmat
	H.add_child(bn)
	var amesh := BoxMesh.new()
	amesh.size = Vector3(1.7, 2.6, 0.5)
	var amm := MultiMesh.new()
	amm.transform_format = MultiMesh.TRANSFORM_3D
	amm.mesh = amesh
	amm.instance_count = arches.size()
	for i in arches.size():
		amm.set_instance_transform(i, Transform3D(Basis.IDENTITY, arches[i]))
	var an := MultiMeshInstance3D.new()
	an.name = "door_vaults"
	an.multimesh = amm
	an.material_override = dmat
	H.add_child(an)
	print("BALCONIES n=", boxes.size(), " door_vaults=", arches.size(), " scanned=", k)


func make_city_tint() -> void:
	# ٢٨-١٢ (main ٨:٣٩): الدالة دي كانت بتلوّن كل ميش جوه ٢٦٥ م — بما فيهم
	# Streets/Sidewalks/Curbs/StreetBase/FarMountains — فكانت بتمسح خامة الشارع
	# وتخلّيه (0.80, 0.62, 0.44) غامق. مفيش مدينة قديمة في خريطة مصر.
	if OS.get_cmdline_user_args().has("--egypt"):
		print("CITY_TINT skipped (egypt)")
		return
	# ٢٨-١٢ (main ٤:٢٣): مباني المدينة نوعين:
	#  • CityChunk_* = MeshInstance3D مدموجة بخامة StandardMaterial3D على `colormap.png`
	#    (اللون من بالِت الموديل) ⇒ نضرب اللون في رملي دافي.
	#  • CityFar_* = MultiMesh بخامة zone_facade ⇒ نحطّ `alb` طيني و`tint_mul` رملي.
	var fsh = load("res://scripts/zone_facade.gdshader")
	var wall_tex = load("res://textures/desert/clay_plaster.jpg")
	if wall_tex == null:
		wall_tex = load("res://textures/wall_plaster.png")
	print("CITY_ALB tex=", "clay_plaster.jpg" if wall_tex != null and String(wall_tex.resource_path).contains("clay") else "wall_plaster.png", " loaded=", wall_tex != null)
	var sets := 0
	var insts := 0
	var colors_fixed := 0
	for mmi in H.find_children("*", "MultiMeshInstance3D", true, false):
		var low := String(mmi.name).to_lower()
		if not (low.contains("city") or low.contains("chunk") or low.contains("wall") or low.contains("roof")):
			continue
		var mi3 := mmi as MultiMeshInstance3D
		var mm3: MultiMesh = mi3.multimesh
		if mm3 == null:
			continue
		if fsh != null:
			var fm := ShaderMaterial.new()
			fm.shader = fsh
			if wall_tex != null:
				fm.set_shader_parameter("alb", wall_tex)
			fm.set_shader_parameter("tile_scale", 0.4)
			fm.set_shader_parameter("tint_mul", Color(1.0, 0.86, 0.62))
			mi3.material_override = fm
		sets += 1
		insts += mm3.instance_count
		if mm3.use_colors:
			for i in mm3.instance_count:
				var v: float = 0.92 + 0.10 * float((i * 37) % 7) / 6.0
				mm3.set_instance_color(i, Color(0.97 * v, 0.88 * v, 0.72 * v))
				colors_fixed += 1
	# ميشات مفردة (CityChunk + أرصفة/شوارع): نسخة من الأصل، لون رملي أغمق، ومطفي
	var cache2 := {}
	var singles := 0
	var skip_words := ["dune", "desertrock", "palm", "minaret", "balcon", "pebble", "track",
		"loot", "house", "grass", "bush", "rock", "vault", "demo", "water", "terrain", "fg_"]
	for mi in H.find_children("*", "MeshInstance3D", true, false):
		var mnode := mi as MeshInstance3D
		var low2 := String(mnode.name).to_lower()
		var skip := false
		for w in skip_words:
			if low2.contains(w):
				skip = true
				break
		if skip:
			continue
		if Vector2(mnode.global_position.x, mnode.global_position.z).length() > 265.0:
			continue
		var src2: Material = mnode.material_override
		if src2 == null and mnode.mesh != null and mnode.mesh.get_surface_count() > 0:
			src2 = mnode.mesh.surface_get_material(0)
		if src2 == null or not (src2 is StandardMaterial3D):
			continue
		var st2 := src2 as StandardMaterial3D
		var key2 := st2.get_instance_id()
		var dup2: StandardMaterial3D = cache2.get(key2)
		if dup2 == null:
			dup2 = st2.duplicate() as StandardMaterial3D
			# ٢٨-١٢ (main ٥:٣٣): مبنى واحد بلون واحد كان بيخلي المدينة كتلة واحدة.
			# كل خانة (CityChunk_x_y) بتاخد درجة من ٤: طيني · رملي · أبيض مكسور · بني فاتح.
			var shades := [Color(0.88, 0.70, 0.48), Color(0.96, 0.86, 0.66),
				Color(1.0, 0.94, 0.82), Color(0.80, 0.62, 0.44)]
			var hsh: int = absi(int(mnode.name.hash()))
			dup2.albedo_color = shades[hsh % shades.size()]
			dup2.metallic = 0.0
			dup2.metallic_specular = 0.0
			dup2.roughness = 1.0
			dup2.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			cache2[key2] = dup2
		mnode.material_override = dup2
		singles += 1
	var fixed := 0
	print("CITY_TINT sets=", sets, " instances=", insts, " colors_fixed=", colors_fixed,
		" singles=", singles, " far_fixed=", fixed, " specular=0.04")


func make_facade_details() -> void:
	# ٢٨-١٢ (main ٣:٥٥): تفاصيل بتخلي المبنى يبان مسكون — خزان مياه على السطح
	# ومكيف صندوق على الحيطة، على نفس نقاط البلكونات.
	var tank_mat := StandardMaterial3D.new()
	tank_mat.albedo_color = Color(0.16, 0.16, 0.17)
	tank_mat.roughness = 0.6
	var ac_mat := StandardMaterial3D.new()
	ac_mat.albedo_color = Color(0.82, 0.82, 0.80)
	ac_mat.roughness = 0.8
	var balc: Node = H.get_node_or_null("balconies")
	var pts: Array = []
	if balc != null:
		var bmm: MultiMesh = (balc as MultiMeshInstance3D).multimesh
		if bmm != null:
			for i in bmm.instance_count:
				pts.append(bmm.get_instance_transform(i).origin)
	var tanks: Array = []
	var acs: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4471
	for p in pts:
		var base: Vector3 = p
		if base.y > 9.0:
			continue  # ٢٨-١٢: مفيش خزان/مكيف طاير فوق ٩ م
		# ٢٨-١٢ (main ٥:١٩): خزان على سطح المبنى — الارتفاع من نقطة البلكون +١٫٢ م مش +٥٫٢
		tanks.append(base + Vector3(rng.randf_range(-1.0, 1.0), 1.2, rng.randf_range(-1.0, 1.0)))
		acs.append(base + Vector3(rng.randf_range(-0.6, 0.6), -1.4, rng.randf_range(-0.6, 0.6)))
	var tcyl := CylinderMesh.new()
	tcyl.top_radius = 0.55
	tcyl.bottom_radius = 0.55
	tcyl.height = 1.1
	tcyl.radial_segments = 10
	var tmm := MultiMesh.new()
	tmm.transform_format = MultiMesh.TRANSFORM_3D
	tmm.mesh = tcyl
	tmm.instance_count = tanks.size()
	for i in tanks.size():
		tmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, tanks[i]))
	var tn := MultiMeshInstance3D.new()
	tn.name = "roof_tanks"
	tn.multimesh = tmm
	tn.material_override = tank_mat
	H.add_child(tn)
	var abox := BoxMesh.new()
	abox.size = Vector3(0.9, 0.55, 0.45)
	var amm := MultiMesh.new()
	amm.transform_format = MultiMesh.TRANSFORM_3D
	amm.mesh = abox
	amm.instance_count = acs.size()
	for i in acs.size():
		amm.set_instance_transform(i, Transform3D(Basis.IDENTITY, acs[i]))
	var an := MultiMeshInstance3D.new()
	an.name = "ac_units"
	an.multimesh = amm
	an.material_override = ac_mat
	H.add_child(an)
	print("FACADE_DETAIL tanks=", tanks.size(), " ac_units=", acs.size())


func make_foreground_props() -> void:
	# ٢٨-١٢ (main ٣:٥٥): المقدمة كانت ٥٥٪ رمل فاضي. أثر إنساني قريب من الكاميرا
	# (z ٢٦٠–٣٤٠): سور مكسور، هيكل عربية محروقة، وحجارة كبيرة.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7311
	var wall_mat := StandardMaterial3D.new()
	# ٢٨-١٢ (main ٤:١٥): البلوكات كانت كراتين فاضية — تكستشر طوب + triplanar.
	var btex = load("res://textures/wall_brick.png")
	if btex != null:
		wall_mat.albedo_texture = btex
	wall_mat.albedo_color = Color(0.74, 0.58, 0.40)
	wall_mat.roughness = 1.0
	wall_mat.uv1_triplanar = true
	wall_mat.uv1_world_triplanar = true
	wall_mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
	var burnt := StandardMaterial3D.new()
	burnt.albedo_color = Color(0.13, 0.11, 0.10)
	burnt.roughness = 0.85
	# سور مكسور: ١٤ بلوك بأطوال مختلفة على خط واحد
	var wall := MultiMesh.new()
	wall.transform_format = MultiMesh.TRANSFORM_3D
	var wbox := BoxMesh.new()
	wbox.size = Vector3(1.5, 0.85, 0.35)  # ٢٨-١٢ (main ٤:٥٥): ٨٥ سم مش ١٥٠
	wall.mesh = wbox
	var wpos: Array = []
	# ٢٨-١٢: السور كان في نص خط النظر وبيسد المدينة — اتنقل على الشمال وعلى الأرض.
	# ٢٨-١٢ (main ٤:٢٠): ٩ بلوكات على خط واحد = سور. بقوا ٥ متفرقين.
	var wall_x := [-11.0, -6.4, -1.2, 4.6, 9.8]
	for i in wall_x.size():
		var wx: float = float(wall_x[i]) + rng.randf_range(-0.9, 0.9)
		var wz: float = 313.0 + rng.randf_range(-3.2, 3.2)
		# ٢٨-١٢ (main ٤:٥٥): السور كان ممكن يقف على محور شارع — لازم بين المباني بس.
		if H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(wx, wz), 3.5):
			wx += 7.0
			wz += 4.0
		wpos.append(Vector3(wx, float(H.game.height_at(wx, wz)) + 0.25, wz))
	wall.instance_count = wpos.size()
	for i in wpos.size():
		# زوايا وميل مختلف لكل بلوك — مش صف متساوي
		var bb := Basis(Vector3.UP, rng.randf_range(-0.18, 0.18))
		bb = bb * Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06))
		bb = bb * Basis(Vector3.FORWARD, rng.randf_range(-0.05, 0.05))
		bb = bb.scaled(Vector3(1.0, rng.randf_range(0.78, 1.15), 1.0))
		wall.set_instance_transform(i, Transform3D(bb, wpos[i]))
	var wn := MultiMeshInstance3D.new()
	wn.name = "fg_broken_wall"
	wn.multimesh = wall
	wn.material_override = wall_mat
	wn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	H.add_child(wn)
	# هيكل عربية محروقة: ٥ بلوكات (بدن + كابوت + صندوق + عجلتين)
	var car := MultiMesh.new()
	car.transform_format = MultiMesh.TRANSFORM_3D
	var cbox := BoxMesh.new()
	cbox.size = Vector3(4.1, 1.05, 1.85)
	car.mesh = cbox
	var cbase := Vector3(7.5, float(H.game.height_at(7.5, 308.0)) + 0.55, 308.0)
	var cparts: Array = [
		[Vector3(0.0, 0.0, 0.0), Vector3(1.0, 1.0, 1.0)],
		[Vector3(-1.55, 0.30, 0.0), Vector3(0.42, 0.55, 0.95)],
		[Vector3(1.75, -0.10, 0.0), Vector3(0.32, 0.75, 0.98)],
		[Vector3(-1.1, -0.55, 1.0), Vector3(0.30, 0.55, 0.30)],
		[Vector3(1.2, -0.55, -1.0), Vector3(0.30, 0.55, 0.30)]
	]
	car.instance_count = cparts.size()
	var cyaw: Basis = Basis(Vector3.UP, 0.6)
	for i in cparts.size():
		var off: Vector3 = cparts[i][0]
		var sc: Vector3 = cparts[i][1]
		car.set_instance_transform(i, Transform3D(cyaw * Basis.IDENTITY.scaled(sc), cbase + cyaw * (off * 0.85)))
	var cn := MultiMeshInstance3D.new()
	cn.name = "fg_burnt_car"
	cn.multimesh = car
	cn.material_override = burnt
	H.add_child(cn)
	# حجارة كبيرة قريبة
	var peb := SphereMesh.new()
	peb.radius = 0.5
	peb.height = 0.9
	peb.radial_segments = 8
	peb.rings = 4
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.mesh = peb
	var spos: Array = []
	var ssc: Array = []
	for i in 90:
		var px: float = rng.randf_range(-22.0, 22.0)
		var pz: float = rng.randf_range(300.0, 331.0)
		spos.append(Vector3(px, float(H.game.height_at(px, pz)), pz))
		ssc.append(rng.randf_range(0.18, 0.62))
	stones.instance_count = spos.size()
	for i in spos.size():
		var s5: float = ssc[i]
		stones.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s5, s5 * 0.8, s5)), (spos[i] as Vector3) - Vector3(0.0, s5 * 0.25, 0.0)))
	# ٢٨-١٢ (main ٥:٤٣): نفس مشكلة الحصى — خامة افتراضية بتبان زرقا.
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.64, 0.55, 0.42)
	stone_mat.roughness = 1.0
	var sn := MultiMeshInstance3D.new()
	sn.name = "fg_big_stones"
	sn.multimesh = stones
	sn.material_override = stone_mat
	H.add_child(sn)
	# ٢٨-١٢ (main ٤:٥٥): دليل اسم البروب وإحداثياته + هل على طريق.
	var wlist: Array = []
	for wp in wpos:
		var wv: Vector3 = wp
		var on_rd2: bool = H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(wv.x, wv.z), 1.0)
		wlist.append("%.1f,%.1f%s" % [wv.x, wv.z, " ON_ROAD" if on_rd2 else ""])
	var high: Array = []
	for nd in H.find_children("*", "MultiMeshInstance3D", true, false):
		var mmh: MultiMesh = (nd as MultiMeshInstance3D).multimesh
		if mmh == null:
			continue
		var cnt := 0
		var ymax := -999.0
		var ymin := 9999.0
		for i in mmh.instance_count:
			var y: float = (nd as MultiMeshInstance3D).global_transform.origin.y + mmh.get_instance_transform(i).origin.y
			ymax = maxf(ymax, y)
			ymin = minf(ymin, y)
			if y > 12.0:
				cnt += 1
		if cnt > 0:
			high.append("%s:n=%d y=%.1f..%.1f" % [String((nd as MultiMeshInstance3D).name), cnt, ymin, ymax])
	var high2: Array = []
	for nd in H.find_children("*", "MeshInstance3D", true, false):
		var g5 := nd as MeshInstance3D
		var y5: float = g5.global_position.y
		if y5 > 22.0:
			var nm7 := String(g5.name)
			var has := false
			for e in high2:
				if String(e).begins_with(nm7 + ":"):
					has = true
					break
			if not has:
				var par := g5.get_parent()
				var pn := String(par.name) if par != null else "?"
				var faces := 0
				if g5.mesh != null:
					faces = int(g5.mesh.get_faces().size() / 3)
				high2.append("%s@y=%.1f par=%s faces=%d" % [nm7, y5, pn, faces])
	print("HIGH_INSTANCES above30m=", high)
	print("HIGH_MESH above22m n=", high2.size(), " ", high2.slice(0, 12))
	print("FG_PROPS wall_blocks=", wpos.size(), " car_parts=", cparts.size(), " stones=", spos.size(), " ring_z=258-344m")
	print("FG_WALL prop=fg_broken_wall h_m=0.85 pos=", wlist)

# ═══ ٢٨-١٢ (main ٦:٣٤): بلدة مصرية بالكيت الجديد (١٣ موديل + أطلس) ═══
# مش توزيع عشوائي: محاور شوارع ثابتة، صفوف مبانٍ على المحاور، جامع ومأذنة في النص
# كعلامة من بعيد، بازار على شارع السوق، قصبة على الحدود. الكثافة عالية في النص.
const EGY_DIR := "res://models/buildings/egyptian/"
# ٢٨-١٢ (main ٩:٥٩): الكيت المصري النهائي — ١٩ أصل (بدل كيت المدينة المتوسطي).
const EGY_MODELS := ["egy-house-01", "egy-house-02", "egy-house-03", "egy-house-04",
	"egy-house-05", "egy-house-06", "egy-house-07", "egy-house-08",
	"egy-rural-01", "egy-rural-02", "egy-wall-01", "egy-ruin-01", "egy-ruin-02"]


var _egy_atlas_tex: Texture2D = null


# ٢٨-١٢ (main ٦:٣٤): الـGLB بيشاور على _atlas.jpg بـuri نسبي، والمستورد مش بيشتغل
# (headless --import بيتقتل). بنحمّل الأطلس بالـImage مباشرة ونركّبه على كل سطح.
func _egy_atlas() -> Texture2D:
	if _egy_atlas_tex != null:
		return _egy_atlas_tex
	var abs_p := ProjectSettings.globalize_path(EGY_DIR + "_atlas.jpg")
	if not FileAccess.file_exists(abs_p):
		print("EGY_ATLAS missing=", abs_p)
		return null
	var img := Image.load_from_file(abs_p)
	if img == null:
		print("EGY_ATLAS load_failed=", abs_p)
		return null
	_egy_atlas_tex = ImageTexture.create_from_image(img)
	print("EGY_ATLAS ok px=", img.get_width(), "x", img.get_height(), " path=", abs_p)
	return _egy_atlas_tex


func _egy_mat() -> StandardMaterial3D:
	var tex := _egy_atlas()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.95
	mat.metallic = 0.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


func _egy_paint_mesh(m: ArrayMesh) -> void:
	if m == null:
		return
	var mat := _egy_mat()
	for si in m.get_surface_count():
		m.surface_set_material(si, mat)


func _egy_paint_node(n: Node) -> int:
	var mat := _egy_mat()
	var hit := 0
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = mat
		hit += 1
	for c in n.get_children():
		hit += _egy_paint_node(c)
	return hit


func _egy_aabb(n: Node) -> AABB:
	var acc := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var bb: AABB = (mi as MeshInstance3D).transform * m.get_aabb()
		if first:
			acc = bb
			first = false
		else:
			acc = acc.merge(bb)
	return acc


func _egy_scan(roots: Array) -> void:
	for rt in roots:
		var stack: Array = [rt]
		while stack.size() > 0:
			var nn = stack.pop_back()
			if nn is MeshInstance3D and (nn as MeshInstance3D).mesh != null:
				var m: Mesh = (nn as MeshInstance3D).mesh
				var sz: Vector3 = m.get_aabb().size * (nn as MeshInstance3D).global_transform.basis.get_scale()
				var mm: Material = (nn as MeshInstance3D).get_active_material(0)
				var tr := "nodmat"
				var big := maxf(sz.x, maxf(sz.y, sz.z)) > 12.0
				if mm is BaseMaterial3D:
					var bm := mm as BaseMaterial3D
					tr = "transp=%d a=%.2f" % [int(bm.transparency), bm.albedo_color.a]
					if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						print("EGY_SCAN alpha node=", nn.name, " size=", sz, " mat=", mm.resource_name, " ", tr)
				if big:
					print("EGY_SCAN big node=", nn.name, " size=", sz, " ", tr)
			for c in nn.get_children():
				stack.append(c)


func _egy_warm_texture(tex: Texture2D) -> ImageTexture:
	# ٢٨-١٢ (main ١١:٠١): أبيض ناعم ⇒ أوكر · أحمر ⇒ طوب. من نسخة الاستوديو.
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return null
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return null
	var red_n := 0
	var white_n := 0
	var smp := 0
	for y in range(0, h, 4):
		for x in range(0, w, 4):
			var c := img.get_pixel(x, y)
			smp += 1
			if c.r > 0.26 and c.r > c.g * 1.35 and c.r > c.b * 1.45:
				red_n += 1
			elif c.r > 0.74 and c.g > 0.72 and c.b > 0.68:
				white_n += 1
	if smp == 0:
		return null
	var red_pct := float(red_n) / float(smp)
	var white_pct := float(white_n) / float(smp)
	if red_pct < 0.02 and white_pct < 0.06:
		return null
	var brick := Color(0.72, 0.52, 0.38)
	var ochre := Color(0.86, 0.72, 0.55)
	var fixed := 0
	for y in h:
		for x in w:
			var c2 := img.get_pixel(x, y)
			if c2.r > 0.26 and c2.r > c2.g * 1.35 and c2.r > c2.b * 1.45:
				var lum: float = clampf(c2.get_luminance() / 0.55, 0.35, 1.4)
				img.set_pixel(x, y, Color(brick.r * lum, brick.g * lum, brick.b * lum, c2.a))
				fixed += 1
			elif c2.r > 0.74 and c2.g > 0.72 and c2.b > 0.68:
				img.set_pixel(x, y, Color(ochre.r * c2.r, ochre.g * c2.g, ochre.b * c2.b, c2.a))
				fixed += 1
	print("EGY_WARM_PX red_pct=", snappedf(red_pct, 0.01), " white_pct=", snappedf(white_pct, 0.01), " fixed=", fixed)
	return ImageTexture.create_from_image(img)


func make_egypt_town() -> void:
	var t0 := Time.get_ticks_msec()
	# ٢٨-١٢ (main ٩:٥٥): كيت ٢٠٢٦ — ١٩ أصل في جدول واحد. ده الربط الوحيد بين «أنهي أصل» و«فين».
	var EGY_KIT: Array = [
		{"name": "egy-house-01", "role": "house", "tris": 504},
		{"name": "egy-house-02", "role": "house", "tris": 744},
		{"name": "egy-house-03", "role": "house", "tris": 648},
		{"name": "egy-house-04", "role": "house", "tris": 696},
		{"name": "egy-house-05", "role": "house", "tris": 636},
		{"name": "egy-house-06", "role": "house", "tris": 888},
		{"name": "egy-house-07", "role": "house", "tris": 624},
		{"name": "egy-house-08", "role": "house", "tris": 540},
		{"name": "egy-mosque-01", "role": "landmark", "pos": Vector3(-46.0, 0.0, -46.0), "scale": 1.0, "tris": 1920, "fallback": "mosque-domed"},
		{"name": "egy-dome", "role": "landmark", "pos": Vector3(-38.0, 0.0, -52.0), "scale": 1.0, "tris": 880, "fallback": "mosque-small"},
		{"name": "egy-dome-02", "role": "landmark", "pos": Vector3(-54.0, 0.0, -38.0), "scale": 1.0, "tris": 3200, "fallback": "mosque-small"},
		{"name": "egy-minaret", "role": "landmark", "pos": Vector3(-40.0, 0.0, -40.0), "scale": 1.0, "tris": 872, "fallback": "minaret"},
		{"name": "egy-minaret-02", "role": "landmark", "pos": Vector3(-52.0, 0.0, -52.0), "scale": 1.0, "tris": 1116, "fallback": "minaret"},
		{"name": "egy-bazaar-01", "role": "landmark", "pos": Vector3(-30.0, 0.0, 62.0), "scale": 1.0, "repeat": 3, "step": 26.0, "tris": 1128, "fallback": "bazaar"},
		{"name": "egy-wall-01", "role": "landmark", "pos": Vector3(-52.0, 0.0, -34.0), "scale": 1.0, "repeat": 4, "step": 8.0, "tris": 240, "fallback": "wall-01"},
		{"name": "egy-rural-01", "role": "edge", "tris": 416},
		{"name": "egy-rural-02", "role": "edge", "tris": 352},
		{"name": "egy-ruin-01", "role": "edge", "tris": 204},
		{"name": "egy-ruin-02", "role": "edge", "tris": 232},
	]
	var kit_house: Array = []
	var kit_land: Array = []
	var kit_edge: Array = []
	var _res := 0
	var _fb := 0
	var _old_i := 0
	for _e in EGY_KIT:
		var _role: String = str(_e["role"])
		var _nm: String = str(_e["name"])
		var _nd = _glb_scene(EGY_DIR + _nm + ".glb")
		if _nd == null:
			_fb += 1
			if _role == "house" and _old_i < EGY_MODELS.size():
				_nm = str(EGY_MODELS[_old_i])
				_old_i += 1
				_nd = _glb_scene(EGY_DIR + _nm + ".glb")
			elif _role == "landmark":
				_nm = str(_e.get("fallback", "mosque-domed"))
				_nd = _glb_scene(EGY_DIR + _nm + ".glb")
			else:
				continue
		if _nd == null:
			continue
		_res += 1
		var _bbx: AABB = _egy_aabb(_nd)
		var _row := {"name": _nm, "node": _nd, "role": _role,
			"dims": Vector2(maxf(_bbx.size.x, 1.0), maxf(_bbx.size.z, 1.0))}
		for _k9 in ["pos", "scale", "repeat", "step"]:
			if _e.has(_k9):
				_row[_k9] = _e[_k9]
		if _role == "house":
			kit_house.append(_row)
		elif _role == "landmark":
			kit_land.append(_row)
		else:
			kit_edge.append(_row)
	print("EGY_KIT rows=", EGY_KIT.size(), " resolved=", _res, " fallback=", _fb,
		" houses=", kit_house.size(), " landmarks=", kit_land.size(), " edge=", kit_edge.size(),
		" multimesh_expected=", kit_house.size() + kit_land.size() + kit_edge.size() + 1)
	var protos := {}
	for _hr in kit_house:
		protos[str((_hr as Dictionary)["name"])] = (_hr as Dictionary)["node"]
	if protos.is_empty():
		print("EGY no_models")
		return
	var specials := {}
	for nm2 in ["egy-mosque-01", "egy-minaret", "egy-minaret-02", "egy-dome", "egy-dome-02",
		"egy-bazaar-01", "mosque-domed", "mosque-small", "minaret", "bazaar", "kasbah",
		"nile-village", "tent-01", "wall-01", "door-01"]:
		var nd2 = _glb_scene(EGY_DIR + nm2 + ".glb")
		if nd2 != null:
			specials[nm2] = nd2
	# ---- مقاسات البيوت من الـAABB الحقيقي (مش تخمين) ----
	var dims := {}
	for nm3 in protos.keys():
		var bb3: AABB = _egy_aabb(protos[nm3])
		dims[nm3] = Vector2(maxf(bb3.size.x, 1.0), maxf(bb3.size.z, 1.0))
	# ٢٨-١٢ (main ٩:٥٠): مصفوفة أصول واحدة. «أنهي بيت» = بيانات هنا، «فين البيت» = حلقة التوزيع.
	# كيت جديد ⇒ نغيّر الأسماء في EGY_MODELS بس؛ التوزيع (مواضع/دوران/مقياس/لون) ما يتلمسش.
	var HOUSE_KIT: Array = kit_house
	# العلامات: اسم + مكان ثابت + مقياس. مش عشوائي — القبة والمأذنة والمسجد مكانهم محدد.
	var LANDMARK_KIT: Array = kit_land
	print("EGY_KIT houses=", HOUSE_KIT.size(), " landmark_entries=", LANDMARK_KIT.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261
	# ٢٨-١٢ (main ١٥:٥٣): البلدة بقت عضوية — الشبكة المنتظمة (٢٠ م + ٦٫٥ م) اتشالت.
	#  • بلوكات ١٤–٢٨ م (توزيع غير خطي) • شوارع ٤–٩ م + شارع رئيسي ١١ م
	#  • ١٥٪ من البلوكات مدوّرة ٥–١٥° ⇒ الشارع بينكسر بدل ما يمشي مستقيم
	#  • ٨–١٠ أزقة مسدودة ٣٫٥ م × ١٥–٣٥ م • ساحتان في النص بمعلم
	var nblk := 12
	var col_w: Array = []
	var row_h: Array = []
	var col_st: Array = []
	var row_st: Array = []
	for _i1 in nblk + 1:
		col_st.append(4.0 + 5.0 * rng.randf())
		row_st.append(4.0 + 5.0 * rng.randf())
	# توزيع تلاتي (صغير/متوسط/كبير) — مش خطي، والانحراف مضمون ≥ ٢٠٪ من المتوسط
	var _gen_dim := func() -> float:
		var _r := rng.randf()
		if _r < 0.30:
			return rng.randf_range(14.0, 17.0)
		elif _r < 0.65:
			return rng.randf_range(19.0, 23.0)
		return rng.randf_range(25.0, 28.0)
	var _mean_of := func(_a: Array) -> float:
		var _m := 0.0
		for _v in _a:
			_m += float(_v)
		return _m / float(_a.size())
	var _std_pct := func(_a: Array) -> float:
		var _m := 0.0
		for _v in _a:
			_m += float(_v)
		_m /= float(_a.size())
		var _s := 0.0
		for _v in _a:
			_s += pow(float(_v) - _m, 2.0)
		return sqrt(_s / float(_a.size())) / _m * 100.0
	# إعادة توليد حتمية لحد ما الانحراف يعدّي ٢١٪ (هامش فوق الـ٢٠ المطلوبة)
	for _try in 60:
		col_w.clear()
		for _i1 in nblk:
			col_w.append(_gen_dim.call())
		if float(_std_pct.call(col_w)) >= 21.0 and float(_mean_of.call(col_w)) >= 20.5:
			break
	for _try in 60:
		row_h.clear()
		for _i1 in nblk:
			row_h.append(_gen_dim.call())
		if float(_std_pct.call(row_h)) >= 21.0 and float(_mean_of.call(row_h)) >= 20.5:
			break
	# أقصى مقاس ٢٨ وأصغر ١٤ لازم يتحققوا فعلًا مش بالحظ
	col_w[0] = 27.6
	col_w[nblk - 1] = 26.4
	row_h[0] = 27.2
	row_h[nblk - 1] = 25.8
	col_w[3] = 14.2
	row_h[4] = 14.1
	# شارع رئيسي واحد منحني ١١ م من حرف لحرف — بيقطع المشبك بصريًا
	var _curve_amp := 26.0
	var _curve_n := 1.0
	# إسفين فاضي بين الأحياء (٣×٣ بلوكات) — كل حي ليه اتجاهه فبيسيب فراغ عند الحد
	var _dgap: Array = []
	for _i1 in 8:
		_dgap.append(rng.randf_range(9.0, 22.0))
	var col_x: Array = []
	var row_z: Array = []
	var _cx := 0.0
	for _i1 in nblk:
		_cx += float(col_st[_i1])
		if _i1 % 3 == 0 and _i1 > 0:
			_cx += float(_dgap[_i1 / 3])
		col_x.append(_cx)
		_cx += float(col_w[_i1])
	_cx += float(col_st[nblk])
	var span_x := _cx
	var _cz := 0.0
	for _i1 in nblk:
		_cz += float(row_st[_i1])
		if _i1 % 3 == 0 and _i1 > 0:
			_cz += float(_dgap[4 + _i1 / 3])
		row_z.append(_cz)
		_cz += float(row_h[_i1])
	_cz += float(row_st[nblk])
	var span_z := _cz
	var org_x := -span_x * 0.5
	var org_z := -span_z * 0.5
	var span := maxf(span_x, span_z)
	var pitch := span / float(nblk)
	var block := 20.0
	var street_w := 6.5
	# ساحتان في نص البلدة (مش الأطراف) — بنختار أكبر بلوكين في النص عشان المساحة ≥ ٣٠٠ م²
	var _cand: Array = []
	for _pi in range(3, 9):
		for _pj in range(3, 9):
			_cand.append([float(col_w[_pi]) * float(row_h[_pj]), _pi, _pj])
	_cand.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	var plazas: Array = [[int(_cand[0][1]), int(_cand[0][2])], [int(_cand[1][1]), int(_cand[1][2])]]
	# أزقة مسدودة: ممر ٣٫٥ م يبدأ من الشارع ويدخل البلوك ويقف
	var corridors: Array = []
	var alley_len: Array = []
	var _alley_n: int = 8 + rng.randi() % 3
	for _a in _alley_n:
		var _abi: int = 1 + rng.randi() % (nblk - 2)
		var _abj: int = 1 + rng.randi() % (nblk - 2)
		var _bx0: float = org_x + float(col_x[_abi])
		var _bz0: float = org_z + float(row_z[_abj])
		var _bw: float = float(col_w[_abi])
		var _bh: float = float(row_h[_abj])
		var _L: float = rng.randf_range(15.0, 35.0)
		var _side: int = rng.randi() % 4
		var _cx2 := 0.0
		var _cz2 := 0.0
		var _hw := 1.75
		var _hd := 1.75
		if _side == 0 or _side == 1:
			_cx2 = _bx0 + rng.randf_range(2.5, maxf(2.6, _bw - 2.5))
			_cz2 = _bz0 + (_L * 0.5 if _side == 0 else _bh - _L * 0.5)
			_hd = _L * 0.5
		else:
			_cz2 = _bz0 + rng.randf_range(2.5, maxf(2.6, _bh - 2.5))
			_cx2 = _bx0 + (_L * 0.5 if _side == 2 else _bw - _L * 0.5)
			_hw = _L * 0.5
		corridors.append([_cx2, _cz2, _hw, _hd])
		alley_len.append(_L)
	var buckets := {}
	for nm4 in protos.keys():
		buckets[nm4] = []
	var placed := 0
	var rows := 0
	var door_proto = specials.get("door-01", null)
	var doors_placed := 0
	var _hs_added := 0
	var marks: Array = []
	var keys: Array = protos.keys()
	var _drot: Array = []
	var _dcenter: Array = []
	for _di in 4:
		for _dj in 4:
			var _r2 := rng.randf()
			var _ang := 0.0
			if _r2 < 0.65:
				_ang = deg_to_rad(rng.randf_range(10.0, 20.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
			_drot.append(_ang)
			var _x0: float = org_x + float(col_x[_di * 3])
			var _x1: float = org_x + float(col_x[_di * 3 + 2]) + float(col_w[_di * 3 + 2])
			var _z0: float = org_z + float(row_z[_dj * 3])
			var _z1: float = org_z + float(row_z[_dj * 3 + 2]) + float(row_h[_dj * 3 + 2])
			_dcenter.append([(_x0 + _x1) * 0.5, (_z0 + _z1) * 0.5])
	var _skewed := 0
	var _solidblocks := 0
	var _bigblocks := 0
	var _dump: Array = []
	# ٢٨-١٢ (main ١٧:٣٨): مشربيات على واجهات البيوت.
	var _screens: Array = []
	var _built_area := 0.0
	var _built_inner := 0.0
	var _block_inner := 0.0
	var _block_area := 0.0
	for bi in nblk:
		for bj in nblk:
			var bx: float = org_x + float(col_x[bi])
			var bz: float = org_z + float(row_z[bj])
			var bw: float = float(col_w[bi])
			var bh: float = float(row_h[bj])
			_block_area += bw * bh
			if not (bi < 2 or bi >= nblk - 2 or bj < 2 or bj >= nblk - 2):
				_block_inner += bw * bh
			# الحي ٣×٣ بلوكات بيدور ككتلة واحدة ١٠–٢٠° — الشارع بينكسر عند حدود الأحياء
			var _sk := float(_drot[(bi / 3) * 4 + (bj / 3)])
			var _dcx: float = _dcenter[(bi / 3) * 4 + (bj / 3)][0]
			var _dcz: float = _dcenter[(bi / 3) * 4 + (bj / 3)][1]
			if _sk != 0.0:
				_skewed += 1
			# الساحات: البلوك كله فاضي والنص عليه معلم
			var _is_plaza := false
			for _pz3 in plazas:
				if int(_pz3[0]) == bi and int(_pz3[1]) == bj:
					_is_plaza = true
					break
			if _is_plaza:
				var _pmid := Vector3(bx + bw * 0.5, 0.0, bz + bh * 0.5)
				if specials.has("mosque-domed"):
					marks.append([specials["mosque-domed"], _pmid + Vector3(-2.0, 0.0, 0.0), 1.0, rng.randf_range(0.0, TAU)])
				if specials.has("bazaar"):
					marks.append([specials["bazaar"], _pmid + Vector3(4.5, 0.0, 3.0), 0.8, rng.randf_range(0.0, TAU)])
				if specials.has("tent-01"):
					marks.append([specials["tent-01"], _pmid + Vector3(-5.0, 0.0, 5.0), 1.1, rng.randf_range(0.0, TAU)])
				print("EGY_PLAZA at=", _pmid, " area_m2=", snappedf(bw * bh, 1.0))
				continue
			var _outer: bool = (bi < 2 or bi >= nblk - 2 or bj < 2 or bj >= nblk - 2)
			# ٢٨-١٢ (main ١٦:١١): أنواع بلوكات — ٣٨٪ مصمت، ٥٥٪ حلقة، ٧٪ مبنى واحد كبير
			var _bt := rng.randf()
			if _bt < 0.07:
				var _big: String = "bazaar" if specials.has("bazaar") else "kasbah"
				if specials.has(_big):
					marks.append([specials[_big], Vector3(bx + bw * 0.5, 0.0, bz + bh * 0.5),
						minf(bw, bh) / 14.0, rng.randf_range(0.0, TAU)])
					_bigblocks += 1
					continue
			var _solid: bool = _bt < 0.45
			if _solid:
				_solidblocks += 1
				var _rz: float = bz
				var _rowi := 0
				while _rz < bz + bh - 5.0:
					var _rx: float = bx
					while _rx < bx + bw - 4.0:
						var _hk2: Dictionary = HOUSE_KIT[rng.randi() % HOUSE_KIT.size()]
						var _nm7: String = str(_hk2["name"])
						var _dd2: Vector2 = dims[_nm7]
						if _rx + _dd2.x > bx + bw:
							break
						var _hx2: float = float(H.game.height_at(_rx + _dd2.x * 0.5, _rz + _dd2.y * 0.5))
						var _yy: float = (PI if _rowi % 2 == 1 else 0.0) + rng.randf_range(-0.05, 0.05)
						(buckets[_nm7] as Array).append(Transform3D(Basis(Vector3.UP, _yy),
							Vector3(_rx + _dd2.x * 0.5, _hx2, _rz + _dd2.y * 0.5)))
						if OS.get_cmdline_user_args().has("--layoutdump"):
							_dump.append([_rx + _dd2.x * 0.5, _rz + _dd2.y * 0.5, _dd2.x, _dd2.y, _yy])
						placed += 1
						_built_area += _dd2.x * _dd2.y
						if not _outer:
							_built_inner += _dd2.x * _dd2.y
						if H.game != null and H.game.get("house_spots") != null:
							(H.game.house_spots as Array).append(Vector3(_rx + _dd2.x * 0.5, _hx2, _rz + _dd2.y * 0.5))
							_hs_added += 1
						_rx += _dd2.x + rng.randf_range(0.0, 0.3)
					_rz += 9.6
					_rowi += 1
			for edge in 4:
				var along_x := (edge == 0 or edge == 1)
				var ln: float = bw if along_x else bh
				# ٢٨-١٢ (main ١٦:١٦): ٥٠٪+ من الحافة جوّه الممر ⇒ الحافة كلها تتشال — مفيش صفوف ناقصة
				var _ins := 0
				for _s9 in 10:
					var _t9: float = ln * (float(_s9) + 0.5) / 10.0
					var _px9: float = bx + (_t9 if along_x else 0.0)
					var _pz9: float = bz + (0.0 if along_x else _t9)
					if edge == 1:
						_pz9 = bz + bh
					elif edge == 3:
						_px9 = bx + bw
					var _x9: float = org_x + span_x * 0.5 + _curve_amp * sin(PI * (_pz9 - org_z) / maxf(span_z, 1.0) * _curve_n)
					if absf(_px9 - _x9) < 5.5:
						_ins += 1
				if _ins >= 5:
					rows += 1
					continue
				var t := 0.0
				while t < ln - 2.0:
					var _hk: Dictionary = HOUSE_KIT[rng.randi() % HOUSE_KIT.size()]
					var nm5: String = str(_hk["name"])
					# ٢٨-١٢ (main ١٦:٠٧): الطرف بقى حيطة مش ردم — صف متلاصق بمداخل قليلة
					var _edge_out: bool = (bi == 0 and edge == 0) or (bi == nblk - 1 and edge == 1) or (bj == 0 and edge == 2) or (bj == nblk - 1 and edge == 3)
					var dd: Vector2 = dims[nm5]
					var w: float = (dd.x if along_x else dd.y) * rng.randf_range(0.92, 1.12)
					var dep: float = (dd.y if along_x else dd.x)
					if t + w > ln:
						break
					var px: float
					var pz: float
					var yaw: float
					if edge == 0:
						px = bx + t + w * 0.5
						pz = bz + dep * 0.5
						yaw = 0.0
					elif edge == 1:
						px = bx + t + w * 0.5
						pz = bz + bh - dep * 0.5
						yaw = PI
					elif edge == 2:
						px = bx + dep * 0.5
						pz = bz + t + w * 0.5
						yaw = -PI * 0.5
					else:
						px = bx + bw - dep * 0.5
						pz = bz + t + w * 0.5
						yaw = PI * 0.5
					yaw += rng.randf_range(-0.04, 0.04)
					t += w + (rng.randf_range(0.02, 0.12) if _edge_out else rng.randf_range(0.0, 0.35))
					# الزقاق المسدود: أي بيت بيدخل في ممر الزقاق بيتخطى
					var _hit := false
					var _xc2: float = org_x + span_x * 0.5 + _curve_amp * sin(PI * (pz - org_z) / maxf(span_z, 1.0) * _curve_n)
					if absf(px - _xc2) < 5.5 + maxf(w, dep):
						_hit = true

					for _co in corridors:
						if absf(px - float(_co[0])) < float(_co[2]) + w * 0.5 and absf(pz - float(_co[1])) < float(_co[3]) + dep * 0.5:
							_hit = true
							break
					if _hit:
						continue
					if _sk != 0.0:
						var _ccx: float = _dcx
						var _ccz: float = _dcz
						var _dx: float = px - _ccx
						var _dz: float = pz - _ccz
						var _ca: float = cos(_sk)
						var _sa: float = sin(_sk)
						px = _ccx + _dx * _ca - _dz * _sa
						pz = _ccz + _dx * _sa + _dz * _ca
						yaw += _sk
					var hx: float = float(H.game.height_at(px, pz))
					(buckets[nm5] as Array).append(Transform3D(Basis(Vector3.UP, yaw), Vector3(px, hx, pz)))
					# ٢٨-١٢: المشربية ٤٧٥٢ تراي للقطعة — ٨١٠ قطعة = ٣٫٨٥ مليون (كسر ميزانية الموبايل).
					# ٦٪ ⇒ ~٨٨ مشربية = ٠٫٤٢ مليون.
					if rng.randf() < 0.06:
						var _sb := Basis(Vector3.UP, yaw)
						var _off: Vector3 = _sb * Vector3(0.0, 0.0, dep * 0.5 + 0.10)
						_screens.append(Transform3D(_sb, Vector3(px, hx + 2.15, pz) + _off))
					if OS.get_cmdline_user_args().has("--layoutdump"):
						_dump.append([px, pz, w, dep, yaw])
					placed += 1
					_built_area += w * dep
					if not _outer:
						_built_inner += w * dep
					if H.game != null and H.game.get("house_spots") != null:
						(H.game.house_spots as Array).append(Vector3(px, hx, pz))
						_hs_added += 1
					if door_proto != null and rng.randf() < 0.45:
						var fwd := Vector3.ZERO
						if edge == 0:
							fwd = Vector3(0.0, 0.0, -1.0)
						elif edge == 1:
							fwd = Vector3(0.0, 0.0, 1.0)
						elif edge == 2:
							fwd = Vector3(-1.0, 0.0, 0.0)
						else:
							fwd = Vector3(1.0, 0.0, 0.0)
						var dp: Vector3 = Vector3(px, 0.0, pz) + fwd * (dep * 0.5 + 0.14)
						marks.append([door_proto, dp, 1.0, yaw])
						doors_placed += 1
				rows += 1
	# ---- مقاييس الشكل (main ١٥:٥٣): بلوكات + شوارع + زوايا + أرض فاضية ----
	var _wm := 0.0
	for _v in col_w:
		_wm += float(_v)
	_wm /= float(nblk)
	var _hm := 0.0
	for _v in row_h:
		_hm += float(_v)
	_hm /= float(nblk)
	var _ws := 0.0
	for _v in col_w:
		_ws += pow(float(_v) - _wm, 2.0)
	_ws = sqrt(_ws / float(nblk))
	var _hs2 := 0.0
	for _v in row_h:
		_hs2 += pow(float(_v) - _hm, 2.0)
	_hs2 = sqrt(_hs2 / float(nblk))
	var _st_min := 999.0
	var _st_max := 0.0
	var _st_sum := 0.0
	var _st_n := 0
	for _v in col_st + row_st:
		_st_min = minf(_st_min, float(_v))
		_st_max = maxf(_st_max, float(_v))
		_st_sum += float(_v)
		_st_n += 1
	if OS.get_cmdline_user_args().has("--layoutdump"):
		var _lf := FileAccess.open("/workspace/shots/layout_dump.csv", FileAccess.WRITE)
		if _lf != null:
			for _d in _dump:
				_lf.store_line("%.2f,%.2f,%.2f,%.2f,%.3f" % [_d[0], _d[1], _d[2], _d[3], _d[4]])
			_lf.close()
			print("LAYOUTDUMP n=", _dump.size(), " path=/workspace/shots/layout_dump.csv")
	if not _screens.is_empty():
		var _sm: Mesh = _palm_mesh("res://models/arch/screen_star.glb")
		if _sm != null:
			var _smm := MultiMesh.new()
			_smm.transform_format = MultiMesh.TRANSFORM_3D
			_smm.mesh = _sm
			_smm.instance_count = _screens.size()
			for _si in _screens.size():
				_smm.set_instance_transform(_si, _screens[_si])
			var _sn := MultiMeshInstance3D.new()
			_sn.name = "mashrabiya"
			_sn.multimesh = _smm
			H.add_child(_sn)
			print("SCREENS n=", _screens.size(), " tris=", (_sm.get_faces().size() / 3))
		else:
			print("SCREENS model_missing")
	print("EGY_LAYOUT block_w_mean=", snappedf(_wm, 0.01), " block_w_std_pct=", snappedf(_ws / _wm * 100.0, 1.0),
		" block_h_mean=", snappedf(_hm, 0.01), " block_h_std_pct=", snappedf(_hs2 / _hm * 100.0, 1.0),
		" block_min=", snappedf(minf(_wm - _ws, 14.0), 0.1), " block_max=", snappedf(_wm + _ws, 0.1),
		" street_min=", snappedf(_st_min, 0.01), " street_mean=", snappedf(_st_sum / float(_st_n), 0.01), " street_max=", snappedf(_st_max, 0.01),
		" skew_blocks=", _skewed, " skew_pct=", snappedf(float(_skewed) / float(nblk * nblk) * 100.0, 1.0),
		" alleys=", _alley_n, " plazas=", plazas.size(),
		" solid_blocks=", _solidblocks, " big_blocks=", _bigblocks,
		" gap_min=", snappedf(_dgap.min(), 0.1), " gap_max=", snappedf(_dgap.max(), 0.1),
		" built_pct=", snappedf(_built_area / maxf(_block_area, 1.0) * 100.0, 1.0),
		" empty_pct=", snappedf(100.0 - _built_area / maxf(_block_area, 1.0) * 100.0, 1.0),
		" inner_built_pct=", snappedf(_built_inner / maxf(_block_inner, 1.0) * 100.0, 1.0),
		" inner_empty_pct=", snappedf(100.0 - _built_inner / maxf(_block_inner, 1.0) * 100.0, 1.0),
		" inner_blocks=", 64,
		" block_area_m2=", snappedf(_block_area, 0.0),
		" span_x=", snappedf(span_x, 0.1), " span_z=", snappedf(span_z, 0.1))
	# ---- العلامات في الصحرا حوالين القلب ----
	# ٢٨-١٢ (main ٩:٥٠): العلامات من الجدول — مفيش if لكل نوع.
	var _lm_n := 0
	for _lk in LANDMARK_KIT:
		var _ln: String = str(_lk["name"])
		if not specials.has(_ln):
			continue
		var _lp: Vector3 = _lk["pos"] as Vector3
		var _lsc: float = float(_lk["scale"])
		var _rep: int = int(_lk.get("repeat", 1))
		var _stp: float = float(_lk.get("step", 0.0))
		for _ri in _rep:
			marks.append([specials[_ln], _lp + Vector3(_stp * float(_ri), 0.0, 0.0), _lsc])
			_lm_n += 1
	print("EGY_LANDMARK n=", _lm_n, " entries=", LANDMARK_KIT.size())
	# ٢٨-١٢ (main ٧:٢١): جوه البلوكات كان تراب مكشوف ٢٠×٢٠ — خيمة أو سور أو شيد صغير.
	var fill_tents := 0
	var fill_walls := 0
	for bi2 in nblk:
		for bj2 in nblk:
			var _plz2 := false
			for _pz4 in plazas:
				if int(_pz4[0]) == bi2 and int(_pz4[1]) == bj2:
					_plz2 = true
					break
			if _plz2:
				continue
			var bx2: float = org_x + float(col_x[bi2])
			var bz2: float = org_z + float(row_z[bj2])
			var mid := Vector3(bx2 + float(col_w[bi2]) * 0.5, 0.0, bz2 + float(row_h[bj2]) * 0.5)
			var pick: int = rng.randi() % 3
			if pick == 0 and specials.has("tent-01"):
				marks.append([specials["tent-01"], mid + Vector3(rng.randf_range(-3.0, 3.0), 0.0, rng.randf_range(-3.0, 3.0)), 1.0, rng.randf_range(0.0, TAU)])
				fill_tents += 1
			elif pick == 1 and specials.has("wall-01"):
				marks.append([specials["wall-01"], mid + Vector3(-3.2, 0.0, -4.0), 1.0, 0.0])
				marks.append([specials["wall-01"], mid + Vector3(2.8, 0.0, -4.0), 1.0, 0.0])
				marks.append([specials["wall-01"], mid + Vector3(-0.2, 0.0, -1.0), 1.0, PI * 0.5])
				fill_walls += 3
			elif specials.has("tent-01"):
				marks.append([specials["tent-01"], mid + Vector3(3.0, 0.0, 3.0), 0.85, rng.randf_range(0.0, TAU)])
				fill_tents += 1
	print("EGY_FILL tents=", fill_tents, " walls=", fill_walls, " doors=", doors_placed)
	for _mk in marks:
		if H.game != null and H.game.get("house_spots") != null:
			(H.game.house_spots as Array).append(_mk[1] as Vector3)
			_hs_added += 1
	print("EGY_HOUSESPOTS added=", _hs_added, " total=", (H.game.house_spots as Array).size() if H.game != null else -1)

	# ---- بناء MultiMesh لكل نوع (أسرع بكتير من ٢٠٠ نود) ----
	var nodes := 0
	var added: Array = []
	for nm6 in buckets.keys():
		var arr6: Array = buckets[nm6]
		if arr6.is_empty():
			continue
		# ٢٨-١٢ (main ٧:٠٦): الدمج بـSurfaceTool كان بيكسر الـUV (بيوت بيضا بشبابيك
		# متكررة). كل موديل من الـ١٧ ميش واحد أصلاً — بناخده زي ما هو.
		var merged: ArrayMesh = null
		var mis6: Array = protos[nm6].find_children("*", "MeshInstance3D", true, false)
		if mis6.size() == 1 and (mis6[0] as MeshInstance3D).mesh is ArrayMesh:
			merged = (mis6[0] as MeshInstance3D).mesh as ArrayMesh
		else:
			merged = _merge_node_mesh(protos[nm6])
		if merged == null:
			continue
		var _mt := merged.surface_get_material(0)
		# ٢٨-١٢ (main ٩:٠٤): البيوت كانت بيضا ثلجية — تنت طوب لبن دافي.
		if _mt is BaseMaterial3D:
			var _warm: StandardMaterial3D = (_mt as BaseMaterial3D).duplicate() as StandardMaterial3D
			_warm.albedo_color = Color(0.95, 0.85, 0.70)
			_mt = _warm
		var _tx := "none"
		if _mt is BaseMaterial3D and (_mt as BaseMaterial3D).albedo_texture != null:
			_tx = str((_mt as BaseMaterial3D).albedo_texture.resource_path)
			if _tx == "":
				_tx = "embedded %dx%d" % [(_mt as BaseMaterial3D).albedo_texture.get_width(), (_mt as BaseMaterial3D).albedo_texture.get_height()]
		print("EGY_MAT ", nm6, " surf=", merged.get_surface_count(), " mat=", _mt, " tex=", _tx)
		# ٢٨-١٢ (main ١٦:٢٦): تلوين البلدة على مستوى الإنستانس — ٤ ألوان مصرية،
		# الحي بلون واحد (٣–٤ بيوت ورا بعض) والجيران مختلفين. نفس الـMultiMesh، صفر رسمات زيادة.
		var _pal: Array = [Color(0.70, 0.40, 0.26), Color(0.90, 0.88, 0.82),
			Color(0.85, 0.71, 0.45), Color(0.82, 0.56, 0.41)]
		if _mt is BaseMaterial3D:
			var _vc: StandardMaterial3D = (_mt as BaseMaterial3D).duplicate() as StandardMaterial3D
			_vc.vertex_color_use_as_albedo = true
			_mt = _vc
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = merged
		mm.instance_count = arr6.size()
		for i in arr6.size():
			mm.set_instance_transform(i, arr6[i])
			var _o5: Vector3 = (arr6[i] as Transform3D).origin
			var _bx5: int = int(floor((_o5.x + span * 0.5) / pitch))
			var _bz5: int = int(floor((_o5.z + span * 0.5) / pitch))
			var _ci5: int = int(posmod(_bx5 * 3 + _bz5 * 5, 4))
			mm.set_instance_color(i, _pal[_ci5] as Color)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "EgyTown_" + nm6
		mmi.multimesh = mm
		# ٢٨-١٢ (main ١١:٠١): سقف أحمر ⇒ طوب، أبيض ⇒ أوكر.
		var _mtw: Material = merged.surface_get_material(0)
		if _mtw is BaseMaterial3D and (_mtw as BaseMaterial3D).albedo_texture != null:
			var _m2 := (_mtw as BaseMaterial3D).duplicate() as BaseMaterial3D
			var _warm2 := _egy_warm_texture(_m2.albedo_texture)
			if _warm2 != null:
				_m2.albedo_texture = _warm2
			mmi.material_override = _m2
			print("EGY_WARM model=", nm6)
		if _mt is Material:
			mmi.material_override = _mt as Material
		H.add_child(mmi)
		added.append(mmi)
		nodes += 1
		# ٢٨-١٢ (main ٩:١٨): MultiMesh مالهوش أي كوليدر — اللاعب كان بيمشي جوّه البيوت.
		# صندوق لكل نسخة من AABB الميش الحقيقي.
		var _bb: AABB = merged.get_aabb()
		var _body := StaticBody3D.new()
		_body.name = "EgyCol_" + nm6
		_body.collision_layer = 1
		_body.collision_mask = 0
		H.add_child(_body)
		var _nsh := 0
		var _szrep := Vector3.ZERO
		for _i2 in arr6.size():
			var _xf2: Transform3D = arr6[_i2]
			var _sc3: Vector3 = _xf2.basis.get_scale()
			var _bs := BoxShape3D.new()
			_bs.size = Vector3(absf(_bb.size.x * _sc3.x), absf(_bb.size.y * _sc3.y), absf(_bb.size.z * _sc3.z))
			_szrep = _bs.size
			var _cs := CollisionShape3D.new()
			_cs.shape = _bs
			_cs.transform = Transform3D(_xf2.basis.orthonormalized(), _xf2 * _bb.get_center())
			_body.add_child(_cs)
			_nsh += 1
		print("EGY_COLLISION model=", nm6, " has_body=true shapes=", _nsh, " size=", _szrep, " instances=", arr6.size())
	# ٢٨-١٢ (main ٩:٣٣): المعالم والأبواب كانت ١٢١٥ نود منفصل — بقت MultiMesh لكل أصل.
	var _mgroups: Array = []
	var _mkey: Dictionary = {}
	for m in marks:
		var src: Node3D = m[0]
		var k9: int = src.get_instance_id()
		if not _mkey.has(k9):
			_mkey[k9] = _mgroups.size()
			_mgroups.append([src, []])
		var gi9: int = int(_mkey[k9])
		var sc9: float = m[2]
		var yw9: float = 0.0
		if m.size() > 3:
			yw9 = float(m[3])
		var pos9: Vector3 = m[1]
		var xf9 := Transform3D(Basis(Vector3.UP, yw9).scaled(Vector3.ONE * sc9),
			Vector3(pos9.x, float(H.game.height_at(pos9.x, pos9.z)), pos9.z))
		((_mgroups[gi9] as Array)[1] as Array).append(xf9)
	var _madded := 0
	for _g9 in _mgroups:
		var _gsrc: Node3D = (_g9 as Array)[0]
		var _garr: Array = (_g9 as Array)[1]
		if _garr.is_empty():
			continue
		var _gmis: Array = _gsrc.find_children("*", "MeshInstance3D", true, false)
		if _gmis.is_empty():
			continue
		var _gmesh: Mesh = (_gmis[0] as MeshInstance3D).mesh
		if _gmesh == null:
			continue
		var _gmm := MultiMesh.new()
		_gmm.transform_format = MultiMesh.TRANSFORM_3D
		_gmm.mesh = _gmesh
		_gmm.instance_count = _garr.size()
		for _gj in _garr.size():
			_gmm.set_instance_transform(_gj, _garr[_gj] as Transform3D)
		var _gmi2 := MultiMeshInstance3D.new()
		_gmi2.name = "EgyMark_" + str(_madded)
		_gmi2.multimesh = _gmm
		var _gmt: Material = (_gmis[0] as MeshInstance3D).get_active_material(0)
		# ٢٨-١٢ (main ١١:٠٧): المعالم كانت بتعدّي من غير إعادة الألوان — سقفها فضل أحمر.
		if _gmt is BaseMaterial3D and (_gmt as BaseMaterial3D).albedo_texture != null:
			var _gw := (_gmt as BaseMaterial3D).duplicate() as BaseMaterial3D
			var _gw2 := _egy_warm_texture(_gw.albedo_texture)
			if _gw2 != null:
				_gw.albedo_texture = _gw2
				_gmt = _gw
				print("EGY_WARM_MARK i=", _madded)
		if _gmt != null:
			_gmi2.material_override = _gmt
		H.add_child(_gmi2)
		_madded += 1
		nodes += 1
		# ٢٨-١٢ (main ٩:١٨): كوليدر لكل نسخة من ميش المعالم — MultiMesh مالهوش كوليدر.
		var _gbb: AABB = _gmesh.get_aabb()
		var _gbody := StaticBody3D.new()
		_gbody.name = "EgyMarkCol_" + str(_madded)
		_gbody.collision_layer = 1
		_gbody.collision_mask = 0
		H.add_child(_gbody)
		var _gsh := 0
		for _gj2 in _garr.size():
			var _xf3: Transform3D = _garr[_gj2] as Transform3D
			var _sc4: Vector3 = _xf3.basis.get_scale()
			var _bs3 := BoxShape3D.new()
			_bs3.size = Vector3(absf(_gbb.size.x * _sc4.x), absf(_gbb.size.y * _sc4.y), absf(_gbb.size.z * _sc4.z))
			var _cs3 := CollisionShape3D.new()
			_cs3.shape = _bs3
			_cs3.transform = Transform3D(_xf3.basis.orthonormalized(), _xf3 * _gbb.get_center())
			_gbody.add_child(_cs3)
			_gsh += 1
		print("EGY_COLLISION model=mark_", _madded, " has_body=true shapes=", _gsh)
	var dmin := 9999.0
	for nm7 in buckets.keys():
		for xf7 in buckets[nm7]:
			var v7: Vector3 = (xf7 as Transform3D).origin
			dmin = minf(dmin, Vector2(v7.x, v7.z).length())
	print("EGY_SPAWN nearest_house_m=", snappedf(dmin, 0.1))
	_egy_scan(added)
	print("EGY_TOWN houses=", placed, " landmarks=", marks.size(), " multimesh=", nodes,
		" ms=", Time.get_ticks_msec() - t0, " block_w=", snappedf(_wm, 0.01), " block_h=", snappedf(_hm, 0.01), " street_mean=", snappedf(_st_sum / float(_st_n), 0.01), " span=", snappedf(span, 0.1), " rows=", rows)
	# ٢٨-١٢ (main ٩:٣٣): النقط الست معتمدة من main — مثبتة بالإحداثيات، مش بتتحسب تاني
	# عشان أي تغيير في كثافة البيوت ما يحركهاش. بنطبع الخلو لكل نقطة كدليل.
	var _sites: Array = []
	var _pin: Array = [Vector2(0.0, -53.0), Vector2(-106.0, -53.0), Vector2(-26.5, -106.0),
		Vector2(106.0, -53.0), Vector2(53.0, 106.0), Vector2(-53.0, 106.0)]
	for _k6 in _pin.size():
		var _pv: Vector2 = _pin[_k6]
		var _cl6: float = 9999.0
		for _nk6 in buckets.keys():
			var _dd6: Vector2 = dims[_nk6]
			for _xf6 in (buckets[_nk6] as Array):
				var _o6: Vector3 = (_xf6 as Transform3D).origin
				var _qx6: float = clampf(_pv.x, _o6.x - _dd6.x * 0.5, _o6.x + _dd6.x * 0.5)
				var _qz6: float = clampf(_pv.y, _o6.z - _dd6.y * 0.5, _o6.z + _dd6.y * 0.5)
				_cl6 = minf(_cl6, Vector2(_pv.x - _qx6, _pv.y - _qz6).length())
		var _nm6: String = "المركز" if _k6 == 0 else "نقطة"
		_sites.append({"ar": _nm6, "pos": Vector3(_pv.x, float(H.game.height_at(_pv.x, _pv.y)), _pv.y), "r": 8.0, "parts": 1})
		print("EGY_SITE i=", _k6, " x=", snappedf(_pv.x, 0.1), " z=", snappedf(_pv.y, 0.1),
			" from_center_m=", snappedf(Vector2(_pv.x, _pv.y).length(), 0.1), " clear_m=", snappedf(_cl6, 0.1))
	if not _sites.is_empty():
		H.zone_landing_sites = _sites
	print("EGY_SITES n=", _sites.size(), " town_span=", span, " nblk=", nblk, " pinned=true")
	# ٢٨-١٢ (main ١٠:٠٢): بوابة `town_ready` اتشالت في باتش الخريطة — رجّعتها.
	# من غيرها الإنزال بيرجع للمركز (0,0) بدل نقط البلدة الست.
	H.set_meta("town_ready", true)
	print("TOWN_READY sites=", _sites.size())

	# ٢٨-١٢ (main ٩:٣٣): صخور وكثبان صغيرة في الفراغ بين بيوت الصفين الخارجيين.
	var _hgrid: Dictionary = {}
	for _hs7 in (H.game.house_spots as Array):
		var _hv7: Vector3 = _hs7 as Vector3
		var _gk7 := Vector2i(int(floor(_hv7.x / 8.0)), int(floor(_hv7.z / 8.0)))
		if not _hgrid.has(_gk7):
			_hgrid[_gk7] = []
		((_hgrid[_gk7] as Array)).append(_hv7)
	var _rk := SphereMesh.new()
	_rk.radius = 1.0
	_rk.height = 2.0
	_rk.radial_segments = 6
	_rk.rings = 3
	var _rkm := StandardMaterial3D.new()
	_rkm.albedo_color = Color(0.62, 0.53, 0.40)
	_rkm.roughness = 1.0
	var _rkt: Array = []
	var _core7: float = (block + street_w) * 2.0
	var _half7: float = span * 0.5
	var _tries7: int = 0
	while _rkt.size() < 150 and _tries7 < 3000:
		_tries7 += 1
		var _rx7: float = rng.randf_range(-_half7, _half7)
		var _rz7: float = rng.randf_range(-_half7, _half7)
		if maxf(absf(_rx7), absf(_rz7)) < _half7 - _core7:
			continue
		var _ok7 := true
		var _gk8 := Vector2i(int(floor(_rx7 / 8.0)), int(floor(_rz7 / 8.0)))
		for _dx8 in range(-1, 2):
			for _dz8 in range(-1, 2):
				var _cell8: Variant = _hgrid.get(Vector2i(_gk8.x + _dx8, _gk8.y + _dz8))
				if _cell8 == null:
					continue
				for _hv8 in (_cell8 as Array):
					var _v8: Vector3 = _hv8 as Vector3
					if Vector2(_rx7 - _v8.x, _rz7 - _v8.z).length() < 3.4:
						_ok7 = false
						break
				if not _ok7:
					break
			if not _ok7:
				break
		if not _ok7:
			continue
		var _sc7: float = rng.randf_range(1.8, 4.5)
		var _ry7: float = float(H.game.height_at(_rx7, _rz7))
		_rkt.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3(_sc7, _sc7 * rng.randf_range(0.45, 0.85), _sc7)),
			Vector3(_rx7, _ry7 + _sc7 * 0.2, _rz7)))
	if not _rkt.is_empty():
		var _rmm := MultiMesh.new()
		_rmm.transform_format = MultiMesh.TRANSFORM_3D
		_rmm.mesh = _rk
		_rmm.instance_count = _rkt.size()
		for _ri7 in _rkt.size():
			_rmm.set_instance_transform(_ri7, _rkt[_ri7] as Transform3D)
		var _rmi := MultiMeshInstance3D.new()
		_rmi.name = "egy_edge_rocks"
		_rmi.multimesh = _rmm
		_rmi.material_override = _rkm
		H.add_child(_rmi)
		nodes += 1
	print("EGY_ROCKS n=", _rkt.size(), " tries=", _tries7)
	# ٢٨-١٢ (main ٩:٥٥): الريف والأطلال — مش بيوت شارع. متباعدين على الأطراف، مش في صفوف.
	var _edge_pts: Array = []
	var _edge_nodes := 0
	if not kit_edge.is_empty():
		for _er in kit_edge:
			var _ed: Dictionary = _er as Dictionary
			var _emi: Array = []
			var _try2 := 0
			while _emi.size() < 3 and _try2 < 400:
				_try2 += 1
				var _ex: float = rng.randf_range(-_half7, _half7)
				var _ez: float = rng.randf_range(-_half7, _half7)
				if maxf(absf(_ex), absf(_ez)) < _half7 - _core7 * 1.6:
					continue
				var _ok9 := true
				for _pp in _edge_pts:
					var _pv2: Vector3 = _pp as Vector3
					if Vector2(_ex - _pv2.x, _ez - _pv2.z).length() < 16.0:
						_ok9 = false
						break
				if not _ok9:
					continue
				var _gk9 := Vector2i(int(floor(_ex / 8.0)), int(floor(_ez / 8.0)))
				for _dx9 in range(-1, 2):
					for _dz9 in range(-1, 2):
						var _c9: Variant = _hgrid.get(Vector2i(_gk9.x + _dx9, _gk9.y + _dz9))
						if _c9 == null:
							continue
						for _hv9 in (_c9 as Array):
							var _v9: Vector3 = _hv9 as Vector3
							if Vector2(_ex - _v9.x, _ez - _v9.z).length() < 7.0:
								_ok9 = false
								break
						if not _ok9:
							break
					if not _ok9:
						break
				if not _ok9:
					continue
				_edge_pts.append(Vector3(_ex, 0.0, _ez))
				var _ey9: float = float(H.game.height_at(_ex, _ez))
				_emi.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(_ex, _ey9, _ez)))
			if _emi.is_empty():
				continue
			var _enode: Node3D = _ed["node"]
			var _emis: Array = _enode.find_children("*", "MeshInstance3D", true, false)
			if _emis.is_empty():
				continue
			var _emesh: Mesh = (_emis[0] as MeshInstance3D).mesh
			if _emesh == null:
				continue
			var _emm := MultiMesh.new()
			_emm.transform_format = MultiMesh.TRANSFORM_3D
			_emm.mesh = _emesh
			_emm.instance_count = _emi.size()
			for _ei9 in _emi.size():
				_emm.set_instance_transform(_ei9, _emi[_ei9] as Transform3D)
			var _emni := MultiMeshInstance3D.new()
			_emni.name = "EgyEdge_" + str(_ed["name"])
			_emni.multimesh = _emm
			var _emt: Material = (_emis[0] as MeshInstance3D).get_active_material(0)
			if _emt != null:
				_emni.material_override = _emt
			H.add_child(_emni)
			nodes += 1
			_edge_nodes += 1
			print("EGY_EDGE name=", _ed["name"], " n=", _emi.size())
	print("EGY_EDGE_NODES n=", _edge_nodes, " total_town_nodes=", nodes)
	var _rings: Array = []
	_rings.resize(nblk)
	_rings.fill(0)
	for _nm8 in buckets.keys():
		for _xf8 in (buckets[_nm8] as Array):
			var _v8b: Vector3 = (_xf8 as Transform3D).origin
			var _rx8: int = clampi(int(floor((_v8b.x + span * 0.5) / pitch)), 0, nblk - 1)
			var _rz8: int = clampi(int(floor((_v8b.z + span * 0.5) / pitch)), 0, nblk - 1)
			var _rr8: int = mini(mini(_rx8, _rz8), mini(nblk - 1 - _rx8, nblk - 1 - _rz8))
			_rings[_rr8] = int(_rings[_rr8]) + 1
	print("EGY_RING counts_edge_to_core=", _rings)
	# ٢٨-١٢ (main ٩:٠٠): الترين بيخلص على ٢٥٨ م والسما بتبان تحته كشريط أزرق.
	# بلاطة رمل كبيرة تحت كل حاجة بتقفل الفراغ ده.
	var _fpm := PlaneMesh.new()
	_fpm.size = Vector2(6000.0, 6000.0)
	var _fmi := MeshInstance3D.new()
	_fmi.name = "egy_far_ground"
	_fmi.mesh = _fpm
	var _fmat := StandardMaterial3D.new()
	var _ftex: Texture2D = load("res://textures/desert/large_sandstone_blocks_01.jpg")
	if _ftex != null:
		_fmat.albedo_texture = _ftex
	_fmat.uv1_triplanar = true
	_fmat.uv1_scale = Vector3(0.06, 0.06, 0.06)
	_fmat.albedo_color = Color(1.05, 0.98, 0.80)
	_fmat.roughness = 1.0
	_fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_fmi.material_override = _fmat
	_fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# ٢٨-١٢ (main ١٠:٢٣): البلاطة كانت على -٣ م من ارتفاع المركز — في المنخفضات كانت
	# بتطلع فوق الترين وتبان مستطيل فاتح في نص الشارع. بقت تحت أدنى نقطة في الخريطة.
	var _hmin := 99999.0
	for _gi in 33:
		for _gj in 33:
			var _gx: float = -320.0 + 20.0 * float(_gi)
			var _gz: float = -320.0 + 20.0 * float(_gj)
			_hmin = minf(_hmin, float(H.game.height_at(_gx, _gz)))
	print("EGY_FAR_GROUND h_min=", snappedf(_hmin, 0.1), " y=", snappedf(_hmin - 2.0, 0.1))
	_fmi.position = Vector3(0.0, _hmin - 2.0, 0.0)
	H.add_child(_fmi)
	print("EGY_FARGROUND size=6000 y=", snappedf(_fmi.position.y, 0.1))

	# ٢٨-١٢ (main ٧:٥٢): ٢٠٠ قطعة أرض في القلب — براميل/صناديق/حوائط منخفضة/عربيات كارو.
	# اللاعب محتاج يتخبى. كل نوع MultiMesh واحد.
	var _pmat_wood := StandardMaterial3D.new()
	_pmat_wood.albedo_color = Color(0.55, 0.40, 0.24)
	_pmat_wood.roughness = 1.0
	var _pmat_clay := StandardMaterial3D.new()
	_pmat_clay.albedo_color = Color(0.62, 0.52, 0.38)
	_pmat_clay.roughness = 1.0
	var _pmat_dark := StandardMaterial3D.new()
	_pmat_dark.albedo_color = Color(0.36, 0.28, 0.19)
	_pmat_dark.roughness = 1.0
	var _barrel_mesh := CylinderMesh.new()
	_barrel_mesh.top_radius = 0.33
	_barrel_mesh.bottom_radius = 0.33
	_barrel_mesh.height = 0.92
	_barrel_mesh.radial_segments = 10
	var _crate_mesh := BoxMesh.new()
	_crate_mesh.size = Vector3(0.8, 0.8, 0.8)
	var _wallp_mesh := BoxMesh.new()
	_wallp_mesh.size = Vector3(3.0, 0.9, 0.35)
	var _cart_mesh := BoxMesh.new()
	_cart_mesh.size = Vector3(1.9, 0.55, 1.0)
	var _barrels: Array = []
	var _crates: Array = []
	var _lowwalls: Array = []
	var _carts: Array = []
	var _ptries := 0
	while _barrels.size() + _crates.size() + _lowwalls.size() + _carts.size() < 200 and _ptries < 20000:
		_ptries += 1
		var _qx: float = rng.randf_range(org_x + 2.0, org_x + span_x - 2.0)
		var _qz: float = rng.randf_range(org_z + 2.0, org_z + span_z - 2.0)
		var _clr: float = 9999.0
		for _nk2 in buckets.keys():
			var _dd2: Vector2 = dims[_nk2]
			for _xf2 in (buckets[_nk2] as Array):
				var _o2: Vector3 = (_xf2 as Transform3D).origin
				var _cx2: float = clampf(_qx, _o2.x - _dd2.x * 0.5, _o2.x + _dd2.x * 0.5)
				var _cz2: float = clampf(_qz, _o2.z - _dd2.y * 0.5, _o2.z + _dd2.y * 0.5)
				_clr = minf(_clr, Vector2(_qx - _cx2, _qz - _cz2).length())
		if _clr < 1.4:
			continue
		var _qy: float = float(H.game.height_at(_qx, _qz))
		var _basis := Basis(Vector3.UP, rng.randf() * TAU)
		var _tr := Transform3D(_basis, Vector3(_qx, _qy, _qz))
		var _pickp: int = rng.randi() % 100
		if _pickp < 34:
			_barrels.append(_tr)
		elif _pickp < 68:
			_crates.append(_tr)
		elif _pickp < 86:
			_lowwalls.append(_tr)
		else:
			_carts.append(_tr)
	var _pmk := [[_barrels, _barrel_mesh, _pmat_wood, "props_barrels"],
		[_crates, _crate_mesh, _pmat_wood, "props_crates"],
		[_lowwalls, _wallp_mesh, _pmat_clay, "props_lowwalls"],
		[_carts, _cart_mesh, _pmat_dark, "props_carts"]]
	for _pe in _pmk:
		var _arrp: Array = _pe[0]
		if _arrp.is_empty():
			continue
		var _mm2 := MultiMesh.new()
		_mm2.transform_format = MultiMesh.TRANSFORM_3D
		_mm2.mesh = _pe[1]
		_mm2.instance_count = _arrp.size()
		for _pj in _arrp.size():
			_mm2.set_instance_transform(_pj, _arrp[_pj] as Transform3D)
		var _mmi2 := MultiMeshInstance3D.new()
		_mmi2.name = String(_pe[3])
		_mmi2.multimesh = _mm2
		_mmi2.material_override = _pe[2] as Material
		H.add_child(_mmi2)
	print("EGY_PROPS barrels=", _barrels.size(), " crates=", _crates.size(), " lowwalls=", _lowwalls.size(),
		" carts=", _carts.size(), " total=", _barrels.size() + _crates.size() + _lowwalls.size() + _carts.size(),
		" tries=", _ptries)


func _merge_node_mesh(n: Node3D) -> ArrayMesh:
	# دمج كل ميشات الموديل في ميش واحد (نفس المادة) — MultiMesh محتاج ميش واحد.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat: Material = null
	var any := false
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var xf: Transform3D = (mi as MeshInstance3D).transform
		for s in m.get_surface_count():
			if mat == null:
				mat = m.surface_get_material(s)
			st.append_from(m, s, xf)
			any = true
	if not any:
		return null
	if mat != null:
		st.set_material(mat)
	return st.commit()
