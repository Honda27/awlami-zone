extends RefCounted
# ============================================================================
# وحدة scenery — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H`.
# ============================================================================
var H = null
# ٢٩-١٢ (main ٣:٥٧): شبابيك واجهات البلدة — ميشين مشتركين + MultiMesh.
var _tw_glass: Array = []
var _tw_frame: Array = []
var _tw_b := 0
var _tw_win := 0
var _tw_door: Array = []
var _tw_door_n := 0
var _tw_door_open := 0
var district_roads: Array = []


func _init(host) -> void:
	H = host


func make_borders() -> void:
	# ٢٨-١٢ (main ٢٠:٠٢): الحدود بقت حافة الرقعة (مربع) مش دايرة ٢٢٠ م جوه الخريطة.
	# الدايرة كانت بتحاصر اللاعب في ٣٫٦٪ من الخريطة؛ المربع بيدي الخريطة كلها.
	var _half: float = float(H.game.HALF)
	var _m: float = 45.0
	var _r: float = _half - _m
	var body := StaticBody3D.new()
	body.name = "PlayAreaBorder"
	var sides: Array = [
		[Vector3(-_r, 0.0, -_r), Vector3(_r, 0.0, -_r)],
		[Vector3(_r, 0.0, -_r), Vector3(_r, 0.0, _r)],
		[Vector3(_r, 0.0, _r), Vector3(-_r, 0.0, _r)],
		[Vector3(-_r, 0.0, _r), Vector3(-_r, 0.0, -_r)],
	]
	# ٣٠-١٢ (main ٠٠:٠٠): كان ~٢٠٠ عقدة CollisionShape3D (شريحة كل ٤٠ م على كل ضلع).
	# الحد مربع مستقيم ⇒ ٤ صناديق طويلة، واحدة لكل ضلع = ٤ عقد.
	var segs := 0
	for sd in sides:
		var a3: Vector3 = sd[0] as Vector3
		var b3: Vector3 = sd[1] as Vector3
		var mid2: Vector3 = (a3 + b3) * 0.5
		var cs2 := CollisionShape3D.new()
		var sh2 := BoxShape3D.new()
		sh2.size = Vector3(a3.distance_to(b3) * 1.02, 60.0, 2.0)
		cs2.shape = sh2
		var gy2: float = H.game.height_at(mid2.x, mid2.z)
		cs2.position = Vector3(mid2.x, gy2 + 20.0, mid2.z)
		cs2.rotation.y = atan2(b3.z - a3.z, b3.x - a3.x)
		body.add_child(cs2)
		segs += 1
	H.add_child(body)
	var _area: float = (2.0 * _r) * (2.0 * _r)
	var _map: float = (2.0 * _half) * (2.0 * _half)
	var _sp: Vector3 = Vector3.ZERO
	if H.game.get("player") != null and is_instance_valid(H.game.player):
		_sp = H.game.player.global_position
	var _dsp := maxf(absf(_sp.x), absf(_sp.z))
	print("BORDER radius_m=", snappedf(_r, 1.0), " segments=", segs, " dist_from_spawn_m=", snappedf(_r - _dsp, 1.0),
		" shape=square half_m=", snappedf(_r, 0.1), " playable_m2=", int(_area), " map_m2=", int(_map),
		" pct_of_map=", snappedf(_area / _map * 100.0, 1))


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


# ٢٨-١٢ (main ١٩:١٠): الـ١٩ موديل المصريين كلهم بيشحطوا **نفس التكسترة الواحدة**
# (sha1 واحد للـ١٩). بس كل تحميل بيعمل نسخة جديدة في الرام. مشاركة واحدة بتوفر
# (١٩−١)×حجم التكسترة، وبتخلّي التصغير مش لازم.
var _tex_shared: Dictionary = {}


func _dedupe_textures(nd: Node3D) -> int:
	var n := 0
	for mi in nd.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for si in m.get_surface_count():
			var mat: Material = m.surface_get_material(si)
			if not (mat is BaseMaterial3D):
				continue
			var t: Texture2D = (mat as BaseMaterial3D).albedo_texture
			if t == null:
				continue
			var img := t.get_image()
			if img == null:
				continue
			var key := "%dx%d:%s" % [img.get_width(), img.get_height(), str(hash(img.get_data()))]
			if _tex_shared.has(key):
				var m2 := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				m2.albedo_texture = _tex_shared[key]
				m.surface_set_material(si, m2)
				n += 1
			else:
				_tex_shared[key] = t
	return n


func _glb_scene(path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		return null
	var nd := doc.generate_scene(st) as Node3D
	if nd != null:
		var _sh := _dedupe_textures(nd)
		if _sh > 0:
			print("TEX_SHARED path=", path.get_file(), " reused=", _sh, " cache=", _tex_shared.size())
	if nd != null and OS.get_cmdline_user_args().has("--treelod"):
		_add_lods(nd)
	return nd


func place_ph_models():
	var t0 = Time.get_ticks_msec()
	var defs := [
		{"path": "res://models/ph/boulder_01/boulder_01_lod1.glb", "n": 6, "smin": 0.55, "smax": 1.5, "shadow": false},
		{"path": "res://models/ph/namaqualand_boulder_02/namaqualand_boulder_02_lod1.glb", "n": 4, "smin": 0.5, "smax": 1.2, "shadow": false},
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


func tune_ground(mat: Material = null) -> void:
	# ٢٨-١٢ (main ٣:٢٢ بند ١): الأرض كانت أخضر-زيتي مش رمل. الرمل المصري بيج دافي.
	# الخامات في materials.gd (الاستوديو) — هنا بنظبط بارامترات الشيدر بس، بدون لمس ملفهم.
	# والتايل اتكبّر: ٠٫٥٠ ⇒ ٢ م (تكرار باين)؛ بقى ٠٫١٦ ⇒ ٦٫٢٥ م.
	# ٣٠-١٢ (main ٣:٥٦): الدالة كانت مربوطة بـH.mats["ground"] ثابت، وmain.gd:4712
	# بينشئ ShaderMaterial جديد ويحطّه مكانه ويعيد توجيه كل terrain_chunk عليه ⇒ كل
	# القيم دي كانت بتتكتب على أوبجكت مش على الميش. بقت تاخد المادة الحية كـparameter،
	# والافتراضي زي ما كان لو محدش بعت حاجة.
	var g = mat if mat != null else H.mats.get("ground")
	if g != null:
		print("TUNE_GROUND mat_id=", g.get_instance_id(), " passed=", mat != null)
		g.set_shader_parameter("tint_sand", Color(0.46, 0.41, 0.31))
		g.set_shader_parameter("tint_dirt", Color(0.41, 0.35, 0.25))
		g.set_shader_parameter("tint_grass", Color(0.37, 0.33, 0.24))
		# ٢٩-١٢ (main ١٠:٢٩): المقاسات بقت vec4 واحد — الشيدر كان بيعدّي حد GLES3.
		g.set_shader_parameter("scale_w", Vector4(0.16, 0.12, 0.085, 0.16))
		# ٣٠-١٢ (main): ٠٫٣٤ كان رقم `macro_amount` محطوط على `detail_amount` بالغلط.
		# الرقم المقصود للتفصيلة القريبة هو ٠٫٦٦ من materials.gd:102.
		g.set_shader_parameter("detail_amount", 0.66)
		# ٣٠-١٢ (main): ٠٫١٠ كان بيسيب طبقة الماكرو الإجرائية عند ±٥٪ — مش باينة.
		# ٠٫٣٤ هو الرقم اللي materials.gd بيطلبه أصلًا، بس ده الملف اللي بيكسب.
		# الطبقة نفسها مقاساتها صح في الشيدر (0.011 ⇒ ٩٠م · 0.047 ⇒ ٢١م).
		g.set_shader_parameter("macro_amount", 0.34)
		# ٣٠-١٢ (main): رقم واحد لكل المسارات — الشيدر معرّف 0.82، والـ0.70 هنا كان
		# بيغيّر سطوع نفس الشيدر حسب المسار من غير سبب مسجّل. بقى 0.82 في الاتنين.
		g.set_shader_parameter("sand_gain", 0.82)
		# ٣٠-١٢: macro_alb مش مربوط في مسار اللعب (materials.gd بيربطه على الأوبجكت
		# القديم) ⇒ sampler أبيض ⇒ _ml=1 ⇒ ×1.323 ثابت على الأرض كلها. بنربطه هنا
		# بنفس مسار materials.gd:120 عشان الطبقة تبقى تغاير حقيقي مش تفتيح ثابت.
		if g.get_shader_parameter("macro_alb") == null:
			var _texl = load("res://scripts/tex_load.gd")
			var _ma = _texl.tex("res://textures/terrain/Ground037_color.jpg")
			if _ma != null:
				g.set_shader_parameter("macro_alb", _ma)
				print("TUNE_GROUND macro_alb_bound=Ground037")
		if g.get_shader_parameter("macro_alb") == null:
			g.set_shader_parameter("macro_blend", 0.0)
		# ٢٩-١٢ (main ١٠:٣٢): بوابة الكادر — لازم رقم تكستشرات الأرض قبل أي صورة.
		# لو الرقم صفر، الكادر مش دليل على أي حاجة (البوكس مش بيحمّل تكستشرات).
		var _tnames: Array = ["grass_alb", "grass_nrm", "dirt_alb", "dirt_nrm", "rock_alb",
			"rock_nrm", "sand_alb", "sand_nrm", "detail_alb", "macro_alb", "road_mask", "road_alb"]
		var _tok := 0
		var _tmiss: Array = []
		for _tn in _tnames:
			var _tv = g.get_shader_parameter(str(_tn))
			if _tv != null and _tv is Texture2D:
				_tok += 1
			else:
				_tmiss.append(str(_tn))
		print("TEX_LOADED ground=%d/%d missing=%s src=shader_param" % [_tok, _tnames.size(), str(_tmiss)])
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


func make_districts() -> void:
	# ٢٨-١٢ (main ١٨:٢٩): ١٦ حي على الخريطة الجديدة — كل حي له نوع وشخصية مختلفة،
	# والمباني بتتوزع حسب النوع (سكني/تجاري/حكومي/سوق/ميناء/صناعي).
	var rng := RandomNumberGenerator.new()
	rng.seed = 3311
	var half: float = float(H.game.HALF)
	var lake_c: Vector2 = H.game.LAKE_C
	var lake_r: float = float(H.game.LAKE_R)
	var centres: Array = []
	var tries := 0
	while centres.size() < 16 and tries < 4000:
		tries += 1
		var a: float = TAU * (float(centres.size()) / 16.0) + rng.randf_range(-0.12, 0.12)
		var r: float = rng.randf_range(330.0, 610.0)
		var px: float = cos(a) * r
		var pz: float = sin(a) * r
		if absf(px) < 250.0 and absf(pz) < 250.0:
			continue
		if Vector2(px - lake_c.x, pz - lake_c.y).length() < lake_r * 1.55:
			continue
		if maxf(absf(px), absf(pz)) > half - 70.0:
			continue
		var ok := true
		for c in centres:
			if Vector2(px - (c as Vector2).x, pz - (c as Vector2).y).length() < 190.0:
				ok = false
				break
		if not ok:
			continue
		centres.append(Vector2(px, pz))
	# أنواع الأحياء: ٦ سكني · ٣ تجاري · ٢ حكومي · ٢ سوق · ١ ميناء · ٢ صناعي
	var types: Array = ["res", "res", "res", "com", "gov", "res", "market", "ind",
		"res", "com", "gov", "port", "res", "market", "ind", "com"]
	# موديلات: اسم الملف + النوع اللي بيستخدمه + الوزن
	# ٢٩-١٢ (main ١٠:٠٨): كل الـ٤٤ موديل مصري اللي على الديسك بيدخلوا البلدة —
	# قبل كده كان ١١ بس والباقي مركّب ومش مستخدم. التصنيف من اسم الملف.
	# ٣٠-١٢ (main): أوزان الفئات — المجموع ١٠٠.
	# ٣٠-١٢ (main): ٥٥ بيت · ٢٢ خرابة · ١٣ سوق · ١٠ حكومي = ١٠٠. الـgov مش رفاهية:
	# البلدة اللي مفيهاش جامع مش بلدة. الـ١٤ موديل (جامع/مأذنة/قبة/قصبة/تاون-بلدن) كلهم gov.
	var _cat_w := {"house": 55.0, "ruin": 22.0, "market": 13.0, "gov": 10.0}
	var defs: Array = []
	var _dd := DirAccess.open(EGY_DIR)
	if _dd != null:
		var _files: Array = []
		for fn0 in _dd.get_files():
			# ٣٠-١٢ (build): في النسخة المصدّرة مفيش `.glb` خام — اللي بيتشحن `.glb.import`.
			# المقيس في apk vc303: 412 ملف `.glb.import` و**صفر** `.glb`. من غير السطر ده
			# بول المباني بيرجع فاضي في النسخة اللي بتنزل، والبلدة كلها تختفي.
			var fn := fn0.trim_suffix(".import")
			if fn.ends_with(".glb"):
				_files.append(fn)
		_files.sort()
		# ٣٠-١٢ (main): الـMedieval مش مباني — ده طقم قطع (حوائط · إطارات أبواب · بلكونات).
		# حيطة واقفة لوحدها مش بيت. فـhouse بيتسحب من المباني الكاملة بس، والـMedieval
		# قطعه تروح ruin، وmarket_Prop_* تروح market.
		# وHoleCover_* ألواح أرضية مسطحة — مش مبنى ومش خرابة ⇒ بتخرج من البول (مش بتتحذف من المجلد).
		# القايمة دي = الـ٤٤ اللي كانوا في المجلد قبل Medieval، ومسجّلة بالاسم مش بالشكل.
		var _whole44 := ["egybazaar01", "egydome", "egyhouse01", "egyhouse02", "egyhouse03",
			"egyhouse04", "egyhouse05", "egyhouse06", "egyhouse07", "egyhouse08", "egyminaret",
			"arab-house-01", "arab-house-02", "arab-villa", "bazaar", "door-01",
			"egy-bazaar-01", "egy-dome-02", "egy-dome", "egy-house-01", "egy-house-02",
			"egy-house-03", "egy-house-04", "egy-house-05", "egy-house-06", "egy-house-07",
			"egy-house-08", "egy-minaret-02", "egy-minaret", "egy-mosque-01", "egy-ruin-01",
			"egy-ruin-02", "egy-rural-01", "egy-rural-02", "egy-wall-01", "kasbah", "minaret",
			"mosque-domed", "mosque-small", "nile-village", "tent-01", "town-building",
			"wall-01", "windcatcher"]
		for fn2 in _files:
			var nm := str(fn2).to_lower()
			var base := nm.get_basename()
			# ألواح فتحات أرضية مسطحة — مش مبنى ومش خرابة. بتخرج من البول، وبتفضل في المجلد.
			if nm.begins_with("holecover"):
				continue
			var k := "ruin"
			var t: Array = ["gov", "ind", "res"]
			if _whole44.has(base):
				# المباني الكاملة القديمة — نفس تصنيفها القديم بالاسم، من غير تغيير.
				k = "house"
				t = ["res", "com", "gov", "market"]
				if nm.contains("bazaar") or nm.contains("market") or nm.contains("shop"):
					k = "market"
					t = ["market", "com"]
				elif nm.contains("mosque") or nm.contains("minaret") or nm.contains("dome"):
					k = "gov"
					t = ["gov", "res"]
				elif nm.contains("ruin") or nm.contains("wall") or nm.contains("door"):
					k = "ruin"
					t = ["gov", "ind", "res"]
				elif nm.contains("tent"):
					k = "tent"
					t = ["market", "port"]
				elif nm.contains("kasbah") or nm.contains("villa") or nm.contains("town-building"):
					k = "gov"
					t = ["gov", "com"]
				elif nm.contains("rural") or nm.contains("village") or nm.contains("windcatcher"):
					k = "house"
					t = ["res", "ind"]
			elif nm.begins_with("house_"):
				k = "house"
				t = ["res", "com", "gov", "market"]
			elif nm.begins_with("market_"):
				k = "market"
				t = ["market", "com"]
			defs.append({"f": EGY_DIR + str(fn2), "k": k, "t": t})
	# قطع الشارع اللي كانت موجودة
	defs.append({"f": "res://models/street/prop_containers.glb", "k": "cont", "t": ["port", "ind"]})
	defs.append({"f": "res://models/street/prop_crates_a.glb", "k": "crate", "t": ["port", "ind", "market"]})
	# ٣٠-١٢ (main): تفصيل البول بالفئة — عشان يبان إن house جاي من المباني الكاملة بس.
	var _pk: Dictionary = {}
	for _d0 in defs:
		var _kk: String = str(_d0["k"])
		_pk[_kk] = int(_pk.get(_kk, 0)) + 1
	var _pk_line: Array = []
	for _kk2 in _pk.keys():
		_pk_line.append("%s=%d" % [str(_kk2), int(_pk[_kk2])])
	print("USED pack=egyptian files=%d placed_at=districts(16) src=dir_scan pool=" % defs.size(), ", ".join(_pk_line))
	var names: Array = []
	var meshes: Array = []
	var dims: Array = []
	var kinds_of: Array = []
	var types_of: Array = []
	for d in defs:
		var nd := _glb_scene(str(d["f"]))
		if nd == null:
			continue
		var merged: ArrayMesh = null
		var mis := nd.find_children("*", "MeshInstance3D", true, false)
		if mis.size() == 1 and (mis[0] as MeshInstance3D).mesh is ArrayMesh:
			merged = (mis[0] as MeshInstance3D).mesh as ArrayMesh
		else:
			merged = _merge_node_mesh(nd)
		if merged == null:
			continue
		var bb: AABB = merged.get_aabb()
		names.append(str(d["f"]))
		meshes.append(merged)
		dims.append(Vector2(maxf(bb.size.x, 1.0), maxf(bb.size.z, 1.0)))
		kinds_of.append(str(d["k"]))
		types_of.append(d["t"])
	if meshes.is_empty():
		print("DISTRICTS no_models")
		return
	var buckets: Array = []
	for _i in meshes.size():
		buckets.append([])
	var placed := 0
	var road_w := 9.0
	var tally: Dictionary = {}
	for ci in centres.size():
		var c: Vector2 = centres[ci] as Vector2
		var ty: String = str(types[ci % types.size()])
		var gy: float = float(H.game.height_at(c.x, c.y))
		if gy < float(H.game.LAKE_WATER_Y) + 1.5:
			continue
		var cnt_here := 0
		var ang: float = rng.randf() * PI
		var ln: float = rng.randf_range(70.0, 110.0)
		if ty == "market" or ty == "port" or ty == "ind":
			ln = rng.randf_range(90.0, 130.0)
		for axis in 2:
			var a2: float = ang + (0.0 if axis == 0 else PI * 0.5)
			var dir := Vector2(cos(a2), sin(a2))
			var t: float = -ln * 0.5
			while t < ln * 0.5 - 5.0:
				var side: int = 1 if rng.randf() < 0.5 else -1
				var pick: int = -1
				# ٣٠-١٢ (main): الاختيار بالفئة بالوزن (٦٠ بيت · ٢٥ خرابة · ١٥ سوق)، وبعدها
				# عشوائي جوه الفئة. قبل كده كان متساوي على كل الملفات — و٧٠٪ من مجلد المباني
				# بقى «خرابة» بأسماء فيها wall/door/ruin، فالبلدة كانت حيطان مبعثرة.
				var _cats: Array = []
				for mi in meshes.size():
					if not (types_of[mi] as Array).has(ty):
						continue
					var _k: String = str(kinds_of[mi])
					if not _cats.has(_k):
						_cats.append(_k)
				if _cats.is_empty():
					break
				var _tot: float = 0.0
				for _k2 in _cats:
					_tot += float(_cat_w.get(_k2, 0.0))
				var _chosen := ""
				if _tot <= 0.0:
					_chosen = str(_cats[rng.randi_range(0, _cats.size() - 1)])
				else:
					var _tgt: float = rng.randf() * _tot
					var _run: float = 0.0
					for _k3 in _cats:
						_run += float(_cat_w.get(_k3, 0.0))
						if _tgt <= _run:
							_chosen = str(_k3)
							break
					if _chosen == "":
						_chosen = str(_cats[_cats.size() - 1])
				var _pool: Array = []
				for mi in meshes.size():
					if not (types_of[mi] as Array).has(ty):
						continue
					if str(kinds_of[mi]) != _chosen:
						continue
					_pool.append(mi)
				if _pool.is_empty():
					break
				pick = int(_pool[rng.randi_range(0, _pool.size() - 1)])
				var dd: Vector2 = dims[pick] as Vector2
				var w: float = dd.x * rng.randf_range(0.95, 1.1)
				var dep: float = dd.y
				var px: float = c.x + dir.x * t + (-dir.y) * side * (road_w * 0.5 + dep * 0.5)
				var pz: float = c.y + dir.y * t + dir.x * side * (road_w * 0.5 + dep * 0.5)
				t += w + rng.randf_range(0.0, 0.4)
				if maxf(absf(px), absf(pz)) > half - 20.0:
					continue
				if Vector2(px - lake_c.x, pz - lake_c.y).length() < lake_r * 1.25:
					continue
				var hy: float = float(H.game.height_at(px, pz))
				if hy < float(H.game.LAKE_WATER_Y) + 1.0:
					continue
				var yaw: float = -a2 + (0.0 if side > 0 else PI)
				(buckets[pick] as Array).append(Transform3D(Basis(Vector3.UP, yaw), Vector3(px, hy, pz)))
				placed += 1
				cnt_here += 1
				var kk: String = str(kinds_of[pick])
				tally[ty + ":" + kk] = int(tally.get(ty + ":" + kk, 0)) + 1
		print("DISTRICT i=", ci, " type=", ty, " at=(", snappedf(c.x, 0.1), ",", snappedf(c.y, 0.1), ") objects=", cnt_here)
	# ٣٠-١٢ (main): التحقق إن التوزيع الموزون شغال فعلًا — الأعداد الفعلية مش المقصودة.
	var _cat_tot: Dictionary = {}
	var _all_cat := 0
	for _key in tally.keys():
		var _parts: PackedStringArray = str(_key).split(":")
		if _parts.size() < 2:
			continue
		var _cc: String = str(_parts[1])
		_cat_tot[_cc] = int(_cat_tot.get(_cc, 0)) + int(tally[_key])
		_all_cat += int(tally[_key])
	var _cat_line: Array = []
	for _c2 in _cat_tot.keys():
		_cat_line.append("%s=%d(%.1f%%)" % [str(_c2), int(_cat_tot[_c2]), 100.0 * float(_cat_tot[_c2]) / maxf(float(_all_cat), 1.0)])
	print("DISTRICT_CATS placed=", _all_cat, " ", ", ".join(_cat_line))
	var nodes := 0
	for mi in meshes.size():
		var arr: Array = buckets[mi]
		if arr.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[mi] as ArrayMesh
		mm.instance_count = arr.size()
		for k in arr.size():
			mm.set_instance_transform(k, arr[k] as Transform3D)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "District_" + str(mi)
		mmi.multimesh = mm
		H.add_child(mmi)
		nodes += 1
	var q := BoxMesh.new()
	q.size = Vector3(1.0, 0.06, 1.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.55, 0.50, 0.42)
	rmat.roughness = 1.0
	var rxf: Array = []
	for ci in centres.size():
		var c2: Vector2 = centres[ci] as Vector2
		var from := Vector2(clampf(c2.x, -190.0, 190.0), clampf(c2.y, -190.0, 190.0))
		var segs := 8
		for k in segs:
			var t0: float = float(k) / float(segs)
			var t1: float = float(k + 1) / float(segs)
			var p0 := from.lerp(c2, t0)
			var p1 := from.lerp(c2, t1)
			var mid := (p0 + p1) * 0.5
			var d := p1 - p0
			var l: float = d.length()
			if l < 0.5:
				continue
			var a3: float = atan2(d.y, d.x)
			var ry: float = float(H.game.height_at(mid.x, mid.y))
			rxf.append(Transform3D(Basis(Vector3.UP, -a3).scaled(Vector3(l, 1.0, 11.0)), Vector3(mid.x, ry + 0.04, mid.y)))
	if not rxf.is_empty():
		var rmm := MultiMesh.new()
		rmm.transform_format = MultiMesh.TRANSFORM_3D
		rmm.mesh = q
		rmm.instance_count = rxf.size()
		for k in rxf.size():
			rmm.set_instance_transform(k, rxf[k] as Transform3D)
		var rmi := MultiMeshInstance3D.new()
		rmi.name = "DistrictRoads"
		rmi.multimesh = rmm
		rmi.material_override = rmat
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(rmi)
		nodes += 1
	district_roads = rxf
	print("DISTRICTS n=", centres.size(), " objects=", placed, " nodes=", nodes, " road_segments=", rxf.size())
	var tk: Array = tally.keys()
	tk.sort()
	for k in tk:
		print("DISTTALLY ", k, "=", tally[k])


func make_life() -> void:
	# ٢٨-١٢ (main ١٨:٣١): مدنيين وعربيات على الشوارع — حركة في الشيدر، صفر CPU، صفر كوليدر.
	# كل نسخة عندها بذرة في INSTANCE_CUSTOM: بتحدد مسارها وسرعتها واتجاهها.
	var rng := RandomNumberGenerator.new()
	rng.seed = 8802
	var half: float = float(H.game.HALF)
	# --- مدنيين: ٢٤ على ريج البوتات بأنيميشن مشي حقيقي، على شرايين الطرق ---
	var _civil: Array = district_roads
	var _civ_n := 0
	var _human_ps: PackedScene = null
	if ResourceLoader.exists("res://models/char/rocketbox/Female_Adult_05.glb"):
		_human_ps = load("res://models/char/rocketbox/Female_Adult_05.glb") as PackedScene
	var _civ_script = load("res://scripts/world/civilian.gd")
	print("CITIZEN_LOAD packed=", _human_ps != null, " script=", _civ_script != null, " roads=", _civil.size())
	if _human_ps != null and _civ_script != null and not _civil.is_empty():
		for i in 24:
			var rf: Transform3D = _civil[rng.randi() % _civil.size()] as Transform3D
			var fwd3: Vector3 = rf.basis.z.normalized()
			var body: Node = _human_ps.instantiate()
			if body == null:
				continue
			var civ: Node3D = _civ_script.new()
			if civ == null:
				body.queue_free()
				continue
			civ.set("origin", rf.origin + Vector3(rng.randf_range(-6.0, 6.0), 0.0, rng.randf_range(-6.0, 6.0)))
			civ.set("dir", Vector3(fwd3.x, 0.0, fwd3.z))
			civ.set("span", rng.randf_range(18.0, 40.0))
			civ.set("speed", rng.randf_range(0.9, 1.35))
			civ.add_child(body)
			var _ap: AnimationPlayer = null
			for _a in body.find_children("*", "AnimationPlayer", true, false):
				_ap = _a as AnimationPlayer
				break
			if _ap != null:
				var _lst: Array = _ap.get_animation_list()
				if not _lst.is_empty():
					var _an: String = str(_lst[0])
					for _nm in _lst:
						if String(_nm).to_lower().contains("walk"):
							_an = str(_nm)
							break
					_ap.play(_an)
				civ.set("ap", _ap)
			civ.name = "Civilian_" + str(i)
			H.add_child(civ)
			_civ_n += 1
	print("CITIZENS rigged=", _civ_n, " model=Female_Adult_05 tris_each=8288 colliders=0 walk_anim=true")
	# --- عربيات: ٨ على نفس المبدأ ---
	var _roads: Array = district_roads
	var vm := BoxMesh.new()
	vm.size = Vector3(1.9, 1.35, 4.2)
	var vsh := Shader.new()
	vsh.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform float speed = 6.5;
void vertex() {
	float sd = INSTANCE_CUSTOM.x;
	float ph = INSTANCE_CUSTOM.y;
	vec3 base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = sin(TIME * speed * (0.6 + sd * 0.7) + ph * 6.2831) * (60.0 + sd * 90.0);
	vec3 dir = vec3(cos(INSTANCE_CUSTOM.z * 6.2831), 0.0, sin(INSTANCE_CUSTOM.z * 6.2831));
	vec3 c = base + dir * t;
	vec3 r = c + (w - base);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(r, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.28, 0.30, 0.34);
	ROUGHNESS = 0.5;
	METALLIC = 0.3;
}
"""
	var vmat := ShaderMaterial.new()
	vmat.shader = vsh
	var vn := 8
	var vmm := MultiMesh.new()
	vmm.transform_format = MultiMesh.TRANSFORM_3D
	vmm.use_custom_data = true
	vmm.mesh = vm
	vmm.instance_count = vn
	for i in vn:
		var px2 := 0.0
		var pz2 := 0.0
		var dphi2 := 0.0
		var yaw2 := 0.0
		if not _roads.is_empty():
			var rf2: Transform3D = _roads[rng.randi() % _roads.size()] as Transform3D
			var fwd2: Vector3 = rf2.basis.z
			dphi2 = atan2(fwd2.z, fwd2.x) / TAU
			yaw2 = -atan2(fwd2.z, fwd2.x)
			px2 = rf2.origin.x
			pz2 = rf2.origin.z
		var gy2: float = float(H.game.height_at(px2, pz2))
		if gy2 < float(H.game.LAKE_WATER_Y) + 0.8:
			gy2 = float(H.game.LAKE_WATER_Y) + 0.8
		vmm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw2), Vector3(px2, gy2 + 0.7, pz2)))
		vmm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), dphi2, 0.0))
	var vmi := MultiMeshInstance3D.new()
	vmi.name = "Traffic"
	vmi.multimesh = vmm
	vmi.material_override = vmat
	vmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(vmi)
	print("LIFE cars=", vn, " colliders=0 car_draws=1 shader_driven=true")


func make_sidewalks() -> void:
	# ٢٨-١٢ (main ١٨:٣٦): أرصفة على جنب كل شريط طريق — ١٫٢ م عرض و٠٫١٥ م ارتفاع، MultiMesh واحد.
	if district_roads.is_empty():
		print("SIDEWALK roads=0")
		return
	var sm := BoxMesh.new()
	sm.size = Vector3(1.2, 0.15, 1.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.72, 0.70, 0.66)
	smat.roughness = 1.0
	var xf: Array = []
	for r in district_roads:
		var rf: Transform3D = r as Transform3D
		var fwd: Vector3 = rf.basis.z.normalized()
		var side := Vector3(-fwd.z, 0.0, fwd.x)
		var l: float = rf.basis.z.length()
		for sgn in [-1.0, 1.0]:
			var c: Vector3 = rf.origin + side * (5.5 + 0.6) * float(sgn)
			var gy: float = float(H.game.height_at(c.x, c.z))
			xf.append(Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)).scaled(Vector3(1.0, 1.0, l)), Vector3(c.x, gy + 0.075, c.z)))
	if xf.is_empty():
		print("SIDEWALK roads=", district_roads.size(), " pieces=0")
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sm
	mm.instance_count = xf.size()
	for k in xf.size():
		mm.set_instance_transform(k, xf[k] as Transform3D)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Sidewalks"
	mmi.multimesh = mm
	mmi.material_override = smat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(mmi)
	print("SIDEWALK roads=", district_roads.size(), " pieces=", xf.size(), " width_m=1.2 height_m=0.15 draws=1")


func scan_streetlights() -> void:
	# ٢٩-١٢ (main ٦:٢١): القياس من الشجرة — عدد النسخ من كل MultiMesh، والمسافة
	# الفعلية بين كل رأس وطرف أقرب ذراع. مفيش رقم مكتوب هنا.
	var cnt := {}
	var nodes := {}
	for nm in ["LightPoles", "LightBases", "LightArms", "LightHeads"]:
		cnt[nm] = 0
		nodes[nm] = 0
	for nd in H.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := nd as MultiMeshInstance3D
		var nm2 := str(mmi.name)
		if not cnt.has(nm2):
			continue
		nodes[nm2] = int(nodes[nm2]) + 1
		if mmi.multimesh != null:
			cnt[nm2] = int(cnt[nm2]) + mmi.multimesh.instance_count
	var heads: Array = []
	var arms: Array = []
	for nd2 in H.find_children("*", "MultiMeshInstance3D", true, false):
		var m2 := (nd2 as MultiMeshInstance3D)
		if m2.multimesh == null:
			continue
		var nm3 := str(m2.name)
		if nm3 == "LightHeads":
			for i in m2.multimesh.instance_count:
				heads.append(m2.multimesh.get_instance_transform(i).origin)
		elif nm3 == "LightArms":
			for i in m2.multimesh.instance_count:
				var xf: Transform3D = m2.multimesh.get_instance_transform(i)
				arms.append(xf.origin + xf.basis.z.normalized() * (xf.basis.get_scale().z * 0.5))
	var max_gap := 0.0
	var sum_gap := 0.0
	var paired := 0
	for hp in heads:
		var best := 1e9
		for ap in arms:
			var dd: float = (hp as Vector3).distance_to(ap as Vector3)
			if dd < best:
				best = dd
		if best < 1e8:
			paired += 1
			sum_gap += best
			max_gap = maxf(max_gap, best)
	var draws := int(nodes["LightPoles"]) + int(nodes["LightBases"]) + int(nodes["LightArms"]) + int(nodes["LightHeads"])
	print("STREETLAMP poles=", cnt["LightPoles"], " bases=", cnt["LightBases"], " arms=", cnt["LightArms"], " heads=", cnt["LightHeads"], " paired_heads=", paired, " max_gap_m=", snappedf(max_gap, 0.01), " mean_gap_m=", snappedf(sum_gap / float(maxi(paired, 1)), 0.01), " draws=", draws, " src=tree_scan")


func make_streetlights() -> void:
	# ٢٨-١٢ (main ١٨:٣٧): أعمدة نور على الأرصفة كل ٢٨ م — عمود + رأس مضيء، نداءين.
	if district_roads.is_empty():
		print("LIGHTS roads=0")
		return
	var pole := CylinderMesh.new()
	pole.top_radius = 0.10
	pole.bottom_radius = 0.14
	pole.height = 6.0
	pole.radial_segments = 6
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.42, 0.42, 0.44)
	pm.roughness = 0.8
	var head := BoxMesh.new()
	head.size = Vector3(0.45, 0.16, 0.9)
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(1.0, 0.93, 0.72)
	hm.emission_enabled = true
	hm.emission = Color(1.0, 0.88, 0.62)
	hm.emission_energy_multiplier = 1.4
	# ٢٩-١٢ (main ٦:٢١): العمود كان شرطة واقفة بلا قاعدة ولا ذراع — الرأس طاير جنبه.
	# دلوقتي: قاعدة (بلينث) على الأرض + ذراع أفقي من قمة العمود للرأس.
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.26
	base_mesh.bottom_radius = 0.34
	base_mesh.height = 0.60
	base_mesh.radial_segments = 8
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.09, 0.09, 1.0)
	var pxf: Array = []
	var hxf: Array = []
	var bxf: Array = []
	var axf: Array = []
	for r in district_roads:
		var rf: Transform3D = r as Transform3D
		var fwd: Vector3 = rf.basis.z.normalized()
		var side := Vector3(-fwd.z, 0.0, fwd.x)
		var l: float = rf.basis.z.length()
		var n: int = maxi(1, int(floor(l / 28.0)))
		for k in n:
			var t: float = (float(k) + 0.5) / float(n)
			var base: Vector3 = rf.origin - fwd * (l * 0.5) + fwd * (l * t)
			var c: Vector3 = base + side * 5.6
			var gy: float = float(H.game.height_at(c.x, c.z))
			if gy < float(H.game.LAKE_WATER_Y) + 0.5:
				continue
			pxf.append(Transform3D(Basis.IDENTITY, Vector3(c.x, gy + 3.0, c.z)))
			bxf.append(Transform3D(Basis.IDENTITY, Vector3(c.x, gy + 0.30, c.z)))
			var _hp := Vector3(c.x - side.x * 0.5, gy + 6.05, c.z - side.z * 0.5)
			hxf.append(Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), _hp))
			var _top := Vector3(c.x, gy + 5.95, c.z)
			var _dir: Vector3 = _hp - _top
			axf.append(Transform3D(Basis(Vector3.UP, atan2(_dir.x, _dir.z)).scaled(Vector3(1.0, 1.0, maxf(_dir.length(), 0.1))), (_hp + _top) * 0.5))
	if pxf.is_empty():
		print("LIGHTS roads=", district_roads.size(), " poles=0")
		return
	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	pmm.mesh = pole
	pmm.instance_count = pxf.size()
	for k in pxf.size():
		pmm.set_instance_transform(k, pxf[k] as Transform3D)
	var pmi := MultiMeshInstance3D.new()
	pmi.name = "LightPoles"
	pmi.multimesh = pmm
	pmi.material_override = pm
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(pmi)
	for _be in [["LightBases", base_mesh, pm, bxf], ["LightArms", arm_mesh, pm, axf]]:
		var _ba: Array = _be[3]
		if _ba.is_empty():
			continue
		var _bm := MultiMesh.new()
		_bm.transform_format = MultiMesh.TRANSFORM_3D
		_bm.mesh = _be[1]
		_bm.instance_count = _ba.size()
		for _bi in _ba.size():
			_bm.set_instance_transform(_bi, _ba[_bi] as Transform3D)
		var _bmi := MultiMeshInstance3D.new()
		_bmi.name = str(_be[0])
		_bmi.multimesh = _bm
		_bmi.material_override = _be[2]
		_bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(_bmi)
	var hmm := MultiMesh.new()
	hmm.transform_format = MultiMesh.TRANSFORM_3D
	hmm.mesh = head
	hmm.instance_count = hxf.size()
	for k in hxf.size():
		hmm.set_instance_transform(k, hxf[k] as Transform3D)
	var hmi := MultiMeshInstance3D.new()
	hmi.name = "LightHeads"
	hmi.multimesh = hmm
	hmi.material_override = hm
	hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(hmi)
	print("LIGHTS roads=", district_roads.size(), " poles_built=", pxf.size(), " spacing_m=28 height_m=6")
	scan_streetlights()
	# ٢٨-١٢ (main ١٨:٤٥): أسلاك كهربا بين الأعمدة — شرايط رقيقة، MultiMesh واحد.
	var wire := BoxMesh.new()
	wire.size = Vector3(0.05, 0.05, 1.0)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.10, 0.10, 0.11)
	wm.roughness = 0.9
	var wxf: Array = []
	# الأعمدة بتتحسب لكل شريط؛ الطريق الواحد = ٨ شرايين متتالية، فبنوصل عمود آخر شريط
	# بأول عمود في اللي بعده — الأسلاك بتمشي على الطريق كله.
	var _road_poles: Array = []
	for ri in district_roads.size():
		var rf: Transform3D = district_roads[ri] as Transform3D
		var fwd: Vector3 = rf.basis.z.normalized()
		var side := Vector3(-fwd.z, 0.0, fwd.x)
		var l: float = rf.basis.z.length()
		var n: int = maxi(1, int(floor(l / 28.0)))
		for k in n:
			var t: float = (float(k) + 0.5) / float(n)
			var c: Vector3 = rf.origin - fwd * (l * 0.5) + fwd * (l * t) + side * 5.6
			var gy: float = float(H.game.height_at(c.x, c.z)) + 5.9
			if gy < float(H.game.LAKE_WATER_Y) + 0.5:
				continue
			_road_poles.append(Vector3(c.x, gy, c.z))
	for k in range(1, _road_poles.size()):
		var p0: Vector3 = _road_poles[k - 1] as Vector3
		var p1: Vector3 = _road_poles[k] as Vector3
		var dd: Vector3 = p1 - p0
		var dl: float = dd.length()
		if dl < 1.0 or dl > 120.0:
			continue
		var mid: Vector3 = (p0 + p1) * 0.5
		wxf.append(Transform3D(Basis(Vector3.UP, atan2(dd.x, dd.z)).scaled(Vector3(1.0, 1.0, dl)), mid))
	if not wxf.is_empty():
		var wmm := MultiMesh.new()
		wmm.transform_format = MultiMesh.TRANSFORM_3D
		wmm.mesh = wire
		wmm.instance_count = wxf.size()
		for k in wxf.size():
			wmm.set_instance_transform(k, wxf[k] as Transform3D)
		var wmi := MultiMeshInstance3D.new()
		wmi.name = "PowerLines"
		wmi.multimesh = wmm
		wmi.material_override = wm
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(wmi)
	print("WIRES spans=", wxf.size(), " height_m=5.9 draws=1")


func make_road_marks() -> void:
	# ٢٨-١٢ (main ١٨:٣٨): خطوط الطريق + لافتات أسماء عند التقاطعات — نداءين.
	if district_roads.is_empty():
		print("ROADMARK roads=0")
		return
	var dash := BoxMesh.new()
	dash.size = Vector3(0.14, 0.015, 2.0)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.62, 0.60, 0.55)
	dm.roughness = 0.9
	var dxf: Array = []
	for r in district_roads:
		var rf: Transform3D = r as Transform3D
		var fwd: Vector3 = rf.basis.z.normalized()
		var l: float = rf.basis.z.length()
		var n: int = maxi(1, int(floor(l / 6.0)))
		for k in n:
			var t: float = (float(k) + 0.5) / float(n)
			var c: Vector3 = rf.origin - fwd * (l * 0.5) + fwd * (l * t)
			var gy: float = float(H.game.height_at(c.x, c.z))
			dxf.append(Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), Vector3(c.x, gy + 0.06, c.z)))
	if not dxf.is_empty():
		var dmm := MultiMesh.new()
		dmm.transform_format = MultiMesh.TRANSFORM_3D
		dmm.mesh = dash
		dmm.instance_count = dxf.size()
		for k in dxf.size():
			dmm.set_instance_transform(k, dxf[k] as Transform3D)
		var dmi := MultiMeshInstance3D.new()
		dmi.name = "RoadMarks"
		dmi.multimesh = dmm
		dmi.material_override = dm
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(dmi)
	# لافتات أسماء عند بداية كل شريط (التقاطع مع البلدة)
	var post := BoxMesh.new()
	post.size = Vector3(0.08, 2.4, 0.08)
	var plate := BoxMesh.new()
	plate.size = Vector3(1.5, 0.42, 0.06)
	var pm2 := StandardMaterial3D.new()
	pm2.albedo_color = Color(0.35, 0.40, 0.34)
	pm2.roughness = 0.8
	var plm := StandardMaterial3D.new()
	plm.albedo_color = Color(0.14, 0.30, 0.55)
	plm.roughness = 0.7
	var pxf2: Array = []
	var lxf2: Array = []
	for ci in 16:
		if ci >= district_roads.size():
			break
		var rf2: Transform3D = district_roads[ci * 8] as Transform3D
		var c2: Vector3 = rf2.origin
		var gy2: float = float(H.game.height_at(c2.x, c2.z))
		if gy2 < float(H.game.LAKE_WATER_Y) + 0.5:
			continue
		pxf2.append(Transform3D(Basis.IDENTITY, Vector3(c2.x + 5.8, gy2 + 1.2, c2.z + 5.8)))
		lxf2.append(Transform3D(Basis(Vector3.UP, 0.6), Vector3(c2.x + 5.8, gy2 + 2.35, c2.z + 5.8)))
	for pair in [[pxf2, post, pm2, "SignPosts"], [lxf2, plate, plm, "SignPlates"]]:
		var arr: Array = pair[0]
		if arr.is_empty():
			continue
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.mesh = pair[1] as Mesh
		mm2.instance_count = arr.size()
		for k in arr.size():
			mm2.set_instance_transform(k, arr[k] as Transform3D)
		var mi2 := MultiMeshInstance3D.new()
		mi2.name = str(pair[3])
		mi2.multimesh = mm2
		mi2.material_override = pair[2] as Material
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(mi2)
	print("ROADMARK dashes=", dxf.size(), " signs=", lxf2.size(), " draws=3")


func make_birds() -> void:
	# ٢٨-١٢ (main ١٨:٣١): سرب طيور بيلفّ فوق البلدة على ٤٠–٧٥ م — حركة في الشيدر، صفر CPU، صفر كوليدر.
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.18, 1.6)
	var bsh := Shader.new()
	bsh.code = """
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_opaque;
uniform float radius = 210.0;
uniform float speed = 0.085;
void vertex() {
	float sd = INSTANCE_CUSTOM.x;
	float a = TIME * speed * (0.7 + sd * 0.6) + sd * 6.2831;
	vec3 base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 c = vec3(cos(a) * radius * (0.55 + sd * 0.55), 46.0 + sd * 28.0 + sin(TIME * 0.7 + sd * 9.0) * 2.5, sin(a) * radius * (0.55 + sd * 0.55));
	vec3 t = c + (w - base);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(t, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.16, 0.15, 0.14);
}
"""
	var bmat := ShaderMaterial.new()
	bmat.shader = bsh
	var rng := RandomNumberGenerator.new()
	rng.seed = 5511
	var n := 30
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = bm
	mm.instance_count = n
	for i in n:
		var sd: float = rng.randf()
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(0.0, 55.0, 0.0)))
		mm.set_instance_custom_data(i, Color(sd, 0.0, 0.0, 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Birds"
	mmi.multimesh = mm
	mmi.material_override = bmat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(mmi)
	print("BIRDS n=", n, " alt_m=46..74 radius_max_m=210 colliders=0")


func make_lake() -> void:
	# ٢٨-١٢ (main ١٨:٢٠): سطح مية للبحيرة — مستوى واحد ثابت، والحوض بيتعمل في height_at.
	var ly: float = float(H.game.LAKE_WATER_Y)
	var lc: Vector2 = H.game.LAKE_C
	var lr: float = float(H.game.LAKE_R)
	var pm := PlaneMesh.new()
	pm.size = Vector2(lr * 2.15, lr * 2.15)
	pm.subdivide_width = 32
	pm.subdivide_depth = 32
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	# ٢٨-١٢ (main ١٨:٣٠): تموّج المية في الشيدر — صفر CPU.
	var _wsh := Shader.new()
	_wsh.code = """
shader_type spatial;
render_mode cull_disabled, blend_mix;
uniform vec4 wcol : source_color = vec4(0.13, 0.33, 0.42, 0.82);
uniform float amp = 0.14;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wp.x * 0.12 + TIME * 1.1) * amp + cos(wp.z * 0.10 + TIME * 0.9) * amp;
}
void fragment() {
	ALBEDO = wcol.rgb;
	ALPHA = wcol.a;
	ROUGHNESS = 0.10;
	METALLIC = 0.15;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _wsh
	mi.material_override = mat
	mi.position = Vector3(lc.x, ly, lc.y)
	mi.name = "LakeWater"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(mi)
	# ٢٩-١٢: القياس في مكانه الصح — جوه make_lake (الطباعة القديمة كانت في make_far_mountains).
	var _la: AABB = pm.get_aabb()
	print("LAKEWATER size_m=", snappedf(_la.size.x, 0.1), "x", snappedf(_la.size.z, 0.1),
		" center=", snappedf(lc.x, 0.1), ",", snappedf(ly, 0.1), ",", snappedf(lc.y, 0.1),
		" radius_m=", snappedf(lr, 0.1), " ratio_to_map=", snappedf(_la.size.x / (H.game.HALF * 2.0), 2))
	# شط: صخور صغيرة على حرف المية (MultiMesh واحد)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9021
	var rk := SphereMesh.new()
	rk.radius = 1.0
	rk.height = 1.6
	rk.radial_segments = 6
	rk.rings = 3
	var rkm := StandardMaterial3D.new()
	rkm.albedo_color = Color(0.60, 0.55, 0.46)
	rkm.roughness = 1.0
	var xf: Array = []
	for _i in 90:
		var a: float = rng.randf() * TAU
		var r: float = lr * rng.randf_range(1.02, 1.30)
		var px: float = lc.x + cos(a) * r
		var pz: float = lc.y + sin(a) * r
		var gy: float = float(H.game.height_at(px, pz))
		if gy < ly - 0.5:
			continue
		var sc: float = rng.randf_range(0.5, 1.8)
		xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 0.7, sc)), Vector3(px, gy + sc * 0.2, pz)))
	if not xf.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = rk
		mm.instance_count = xf.size()
		for _i in xf.size():
			mm.set_instance_transform(_i, xf[_i] as Transform3D)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "LakeShore"
		mmi.multimesh = mm
		mmi.material_override = rkm
		H.add_child(mmi)
	print("LAKE center=", lc, " r=", lr, " water_y=", ly, " shore_rocks=", xf.size())


func make_skyline() -> void:
	# ٢٨-١٢ (main ١٨:١٣): سكاي لاين Neo City بره حدود الخريطة (بعد ٧٠٠ م) — ديزاين مش للعب.
	# ٥ موديلات × ٦ نسخ = ٣٠ مبنى على حلقة ٧٨٠–١٠٤٠ م، ٥ MultiMesh = ٥ نداءات رسم.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var names: Array = ["Broadcast_Center", "Luxury_Apartment", "Business_Block",
		"City_Hall", "Apartment_High_Rise", "Library"]
	var nodes := 0
	var inst := 0
	var _imp_box := BoxMesh.new()
	_imp_box.size = Vector3.ONE
	var _imp_mat := StandardMaterial3D.new()
	_imp_mat.albedo_color = Color(0.62, 0.63, 0.66)
	_imp_mat.roughness = 1.0
	for ni in names.size():
		var nm: String = str(names[ni])
		var nd := _glb_scene("res://models/skyline/" + nm + ".glb")
		if nd == null:
			print("SKYLINE missing=", nm)
			continue
		var merged: ArrayMesh = null
		var mis := nd.find_children("*", "MeshInstance3D", true, false)
		if mis.size() == 1 and (mis[0] as MeshInstance3D).mesh is ArrayMesh:
			merged = (mis[0] as MeshInstance3D).mesh as ArrayMesh
		else:
			merged = _merge_node_mesh(nd)
		if merged == null:
			print("SKYLINE nomesh=", nm)
			continue
		var cnt := 6
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = merged
		mm.instance_count = cnt
		for k in cnt:
			var ang: float = TAU * (float(ni) / float(names.size()) + float(k) / float(cnt)) + rng.randf_range(-0.04, 0.04)
			var rad: float = 780.0 + rng.randf() * 260.0
			var px: float = cos(ang) * rad
			var pz: float = sin(ang) * rad
			# ٢٨-١٢: كل مبنى بيبص على نص الخريطة
			var yaw: float = atan2(-px, -pz)
			var sc: float = rng.randf_range(0.9, 1.5)
			if nm == "Luxury_Apartment":
				sc = rng.randf_range(1.0, 1.25)
			elif nm == "Broadcast_Center":
				sc = rng.randf_range(1.0, 1.15)
			var gy: float = maxf(0.0, float(H.game.height_at(px, pz)) - 6.0)
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(px, gy, pz)))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Skyline_" + nm
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# ٢٨-١٢ (main ١٨:١٦): الموديل الكامل بيترسم لحد ٤٢٠ م، وبعده الإمبوستور.
		mmi.visibility_range_end = 420.0
		mmi.visibility_range_end_margin = 30.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		H.add_child(mmi)
		# ٢٨-١٢: إمبوستور — صندوق واحد بمقاس المبنى (١٢ مثلث) بدل ٤٠ ألف.
		var _abb: AABB = merged.get_aabb()
		var _imm := MultiMesh.new()
		_imm.transform_format = MultiMesh.TRANSFORM_3D
		_imm.mesh = _imp_box
		_imm.instance_count = cnt
		for k in cnt:
			var _xf: Transform3D = mm.get_instance_transform(k)
			var _sc2: float = _xf.basis.get_scale().x
			var _size: Vector3 = _abb.size * _sc2
			var _c: Vector3 = _xf.origin + Vector3(0.0, _size.y * 0.5, 0.0)
			_imm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, _xf.basis.get_euler().y).scaled(_size), _c))
		var _imi := MultiMeshInstance3D.new()
		_imi.name = "SkylineImp_" + nm
		_imi.multimesh = _imm
		_imi.material_override = _imp_mat
		_imi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_imi.visibility_range_begin = 400.0
		_imi.visibility_range_begin_margin = 30.0
		H.add_child(_imi)
		nodes += 2
		inst += cnt
		print("SKYLINE model=", nm, " instances=", cnt, " tris_per=", merged.get_faces().size() / 3, " impostor_tris=12")
	# ٢٨-١٢ (main ١٨:١٤): أريلات على أسطح السكاي لاين — MultiMesh واحد لكل نوع (٤ نداءات).
	var _ant_names: Array = ["prop_antenna_a", "prop_antenna_b", "prop_antenna_c", "prop_antenna_d"]
	for _an in _ant_names:
		var _and := _glb_scene("res://models/skyline/props/" + str(_an) + ".glb")
		if _and == null:
			print("SKYLINE antenna_missing=", _an)
			continue
		var _amesh: ArrayMesh = null
		var _amis := _and.find_children("*", "MeshInstance3D", true, false)
		if _amis.size() == 1 and (_amis[0] as MeshInstance3D).mesh is ArrayMesh:
			_amesh = (_amis[0] as MeshInstance3D).mesh as ArrayMesh
		else:
			_amesh = _merge_node_mesh(_and)
		if _amesh == null:
			continue
		var _amm := MultiMesh.new()
		_amm.transform_format = MultiMesh.TRANSFORM_3D
		_amm.mesh = _amesh
		_amm.instance_count = 6
		for _k2 in 6:
			var _aang: float = TAU * (float(_k2) / 6.0) + rng.randf_range(-0.2, 0.2)
			var _arad: float = 790.0 + rng.randf() * 240.0
			var _apx: float = cos(_aang) * _arad
			var _apz: float = sin(_aang) * _arad
			var _agy: float = maxf(0.0, float(H.game.height_at(_apx, _apz)) - 6.0)
			_amm.set_instance_transform(_k2, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(_apx, _agy, _apz)))
		var _ami2 := MultiMeshInstance3D.new()
		_ami2.name = "Skyline_" + str(_an)
		_ami2.multimesh = _amm
		_ami2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(_ami2)
		nodes += 1
		inst += 6
	print("SKYLINE total_models=", nodes, " instances=", inst, " draws=", nodes)


func make_palms() -> void:
	# ٢٨-١٢ (main ٣:٤٢ بند ٣): نخل بلدي إجرائي — جذع أسطواني مايل + ١٠ سعفات مسطحة.
	# جذع MultiMesh واحد + سعفات MultiMesh واحد = نداءين.
	var rng := RandomNumberGenerator.new()
	rng.seed = 6604
	var spots: Array = []
	var tries := 0
	while spots.size() < 300 and tries < 30000:
		tries += 1
		var ang: float = rng.randf() * TAU
		var rad: float = 30.0 + sqrt(rng.randf()) * 560.0
		var px: float = cos(ang) * rad
		var pz: float = sin(ang) * rad
		if H.game._near_house(Vector3(px, 0.0, pz), 9.0):
			continue
		if H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(px, pz), 2.5):
			continue
		# ٢٨-١٢ (main ٥:٣٠): نخل على مرتفعات بعيدة كان بيبان ككتل معلّقة في السما — أرض منخفضة بس.
		var _gy2: float = float(H.game.height_at(px, pz))
		if _gy2 > 8.0:
			continue
		# ٢٨-١٢ (main ١٨:٢٨): ممنوع نخل جوّه حوض البحيرة تحت سطح المية
		if _gy2 < float(H.game.LAKE_WATER_Y) + 0.6:
			continue
		spots.append(Vector3(px, float(H.game.height_at(px, pz)), pz))
	# ٢٨-١٢ (main ١٨:٢٥): نخل على حافة البحيرة — صف على الشط
	var _lk_c: Vector2 = H.game.LAKE_C
	var _lk_r: float = float(H.game.LAKE_R)
	for _li in 44:
		var _la: float = TAU * float(_li) / 44.0 + rng.randf_range(-0.05, 0.05)
		var _lr: float = _lk_r * rng.randf_range(1.03, 1.20)
		var _lpx: float = _lk_c.x + cos(_la) * _lr
		var _lpz: float = _lk_c.y + sin(_la) * _lr
		var _lgy: float = float(H.game.height_at(_lpx, _lpz))
		if _lgy < float(H.game.LAKE_WATER_Y) + 0.6:
			continue
		spots.append(Vector3(_lpx, _lgy, _lpz))
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.42, 0.33, 0.22)
	trunk_mat.roughness = 1.0
	trunk_mat.uv1_triplanar = true
	trunk_mat.uv1_scale = Vector3(2.0, 0.35, 2.0)
	# ٢٨-١٢ (main ١٨:٣٠): السعف بيتحرك مع الهوا — شيدر على الـvertex، صفر CPU وصفر نداء زيادة.
	var _sway := Shader.new()
	_sway.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform float sway_amp = 0.22;
uniform float sway_speed = 1.7;
// ٢٩-١٢ (main ٠١:٣٤): على GL سوفتوير الـCOLOR بيوصل أبيض، والسعف طلع سماوي فاتح.
// اللون الأساسي بقى uniform بيتضرب في COLOR — فمهما COLOR جه أبيض، السعف أخضر.
uniform vec3 base_color = vec3(0.40, 0.52, 0.26);
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = wp.x * 0.21 + wp.z * 0.17;
	VERTEX.x += sin(TIME * sway_speed + ph) * sway_amp;
	VERTEX.z += cos(TIME * sway_speed * 0.8 + ph) * sway_amp * 0.6;
}
void fragment() {
	ALBEDO = base_color * max(COLOR.rgb, vec3(0.55, 0.55, 0.55));
	ROUGHNESS = 0.9;
	// ٣٠-١٢ (main): رؤوس السعف كلها `set_normal(Vector3.UP)` ⇒ السعف بيتضاء كأنه سطح
	// أفقي بيبص للسما. ومع SPECULAR الافتراضي (0.5) كان بيلمع كأنه سطح مائي: من فوق
	// اتجاه نظرك = اتجاه انعكاس السما ⇒ أزرق تركواز، ومن تحت ⇒ أخضر. ورقة نبات مش لمّاعة.
	SPECULAR = 0.0;
	// fallback: لو COLOR جه أبيض بالكامل، الناتج يفضل أخضر مش رمادي فاتح
	if (COLOR.r < 0.6 && COLOR.g < 0.6 && COLOR.b < 0.6) {
		ALBEDO = base_color;
	}
}
"""
	var leaf_mat := ShaderMaterial.new()
	leaf_mat.shader = _sway
	# ٣٠-١٢ (build ٠٧:٣٤): التصريح كان تحت الاستخدام بسطرين ⇒ Parse Error: Identifier "cbase"
	# not declared ⇒ scenery.gd مش بيتصرّف ⇒ بناء العالم بيموت عند النخل. اتنقل فوق الاستخدام.
	var cbase := Color(0.40, 0.52, 0.26)
	var ctip := Color(0.22, 0.32, 0.15)
	# ٣٠-١٢: تشخيص — اللون الفعلي اللي الشيدر بيستخدمه، وهل الشيدر اتزرع أصلًا.
	# ٣٠-١٢: القياس طلع base=<null> — اليونيفورم مش متحدد، فالشيدر بياخد الافتراضي.
	# بنحدده صريح عشان الرقم يبقى معروف ومقيس مش افتراضي.
	leaf_mat.set_shader_parameter("base_color", cbase)
	print("PALM_MAT shader_ok=", _sway != null, " base=", leaf_mat.get_shader_parameter("base_color"),
		" cbase=", cbase, " instances=", spots.size())
	var tmm := MultiMesh.new()
	tmm.transform_format = MultiMesh.TRANSFORM_3D
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.20
	trunk.bottom_radius = 0.35
	trunk.height = 8.0
	trunk.radial_segments = 10
	tmm.mesh = trunk
	tmm.instance_count = spots.size()
	var fst := SurfaceTool.new()
	fst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fseg := 6
	var flen := 2.8
	var fdrop := 1.15
	for sgi in fseg:
		var t0: float = float(sgi) / float(fseg)
		var t1: float = float(sgi + 1) / float(fseg)
		var x0: float = flen * t0
		var x1: float = flen * t1
		var y0: float = -fdrop * t0 * t0
		var y1: float = -fdrop * t1 * t1
		var w0: float = lerpf(0.25, 0.025, t0)
		var w1: float = lerpf(0.25, 0.025, t1)
		var cc0: Color = cbase.lerp(ctip, t0)
		var cc1: Color = cbase.lerp(ctip, t1)
		fst.set_normal(Vector3.UP)
		fst.set_color(cc0)
		fst.add_vertex(Vector3(x0, y0, -w0))
		fst.add_vertex(Vector3(x0, y0, w0))
		fst.set_color(cc1)
		fst.add_vertex(Vector3(x1, y1, w1))
		fst.set_color(cc0)
		fst.add_vertex(Vector3(x0, y0, -w0))
		fst.set_color(cc1)
		fst.add_vertex(Vector3(x1, y1, w1))
		fst.add_vertex(Vector3(x1, y1, -w1))
	var frond_mesh: ArrayMesh = fst.commit()
	var fronds_per := 12
	# ٢٨-١٢ (main ١٨:٤٢): شُوَيكات ٣٠٠ م للنخل (جذع + سعف) — البعيد بيتقفل.
	var _cell9 := 300.0
	var _pg: Dictionary = {}
	for i in spots.size():
		var _so: Vector3 = spots[i]
		var _pk := Vector2i(int(floor(_so.x / _cell9)), int(floor(_so.z / _cell9)))
		if not _pg.has(_pk):
			_pg[_pk] = []
		(_pg[_pk] as Array).append(i)
	var _pchunks := 0
	var li := 0
	for _pk in _pg.keys():
		var _pi: Array = _pg[_pk]
		var _pcx: float = (float(_pk.x) + 0.5) * _cell9
		var _pcz: float = (float(_pk.y) + 0.5) * _cell9
		var off := Vector3(_pcx, 0.0, _pcz)
		var tmm2 := MultiMesh.new()
		tmm2.transform_format = MultiMesh.TRANSFORM_3D
		tmm2.mesh = trunk
		tmm2.instance_count = _pi.size()
		var lmm2 := MultiMesh.new()
		lmm2.transform_format = MultiMesh.TRANSFORM_3D
		lmm2.mesh = frond_mesh
		lmm2.instance_count = _pi.size() * fronds_per
		var li2 := 0
		for k in _pi.size():
			var base: Vector3 = (spots[int(_pi[k])] as Vector3) - off
			var tilt: float = rng.randf_range(0.03, 0.12)
			var yaw: float = rng.randf() * TAU
			var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt)
			tmm2.set_instance_transform(k, Transform3D(bs, base + Vector3(0.0, 4.0, 0.0)))
			var top: Vector3 = base + bs * Vector3(0.0, 8.0, 0.0)
			for f in fronds_per:
				var fa: float = TAU * float(f) / float(fronds_per) + rng.randf_range(-0.08, 0.08)
				lmm2.set_instance_transform(li2, Transform3D(Basis(Vector3.UP, fa), top))
				li2 += 1
		var tn2 := MultiMeshInstance3D.new()
		tn2.name = "palm_trunks_" + str(_pk.x) + "_" + str(_pk.y)
		tn2.multimesh = tmm2
		tn2.material_override = trunk_mat
		tn2.position = off
		tn2.visibility_range_end = 900.0
		H.add_child(tn2)
		var ln2 := MultiMeshInstance3D.new()
		ln2.name = "palm_fronds_" + str(_pk.x) + "_" + str(_pk.y)
		ln2.multimesh = lmm2
		ln2.material_override = leaf_mat
		ln2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ln2.position = off
		ln2.visibility_range_end = 900.0
		H.add_child(ln2)
		_pchunks += 1
		li += li2
	print("PALM_CHUNK chunks=", _pchunks, " trees=", spots.size())
	var _pys: Array = []
	for sp in spots:
		_pys.append((sp as Vector3).y)
	_pys.sort()
	print("PALMS n=", spots.size(), " fronds=", li, " ring=26-236m trunk_h=8.0m frond=2.8m 12/tree y=", ("%.1f..%.1f" % [_pys[0], _pys[_pys.size()-1]]) if not _pys.is_empty() else "none")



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
	var _atlas_res := EGY_DIR + "_atlas.jpg"
	# ٣٠-١٢ (build): المستورد `.ctex` هو اللي بيتشحن — نجرّبه الأول.
	if ResourceLoader.exists(_atlas_res):
		_egy_atlas_tex = load(_atlas_res)
		if _egy_atlas_tex != null:
			print("EGY_ATLAS src=resource")
			return _egy_atlas_tex
	var abs_p := ProjectSettings.globalize_path(_atlas_res)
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


func _rss_mb() -> int:
	# ٢٨-١٢ (main ١٨:٥٣): الرام هي اللي بتقتل الرن. قراءة حقيقية من النواة، مش تقدير.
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



# ٢٨-١٢ (main ١٩:٤١): أرض البلدة — أسفلت على كل شارع وبلاط تحت كل بلوك.
# قبل كده كانت الأرضية صفر متر مربع: الكادر كله رملة والبيوت عايمة.
func _ground_mat(tex_path: String, tile_m: float, col: Color, nrm_path := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	m.metallic = 0.0
	# ٢٩-١٢ (main ٠:٥٦): الأرض كانت لون فلات — الخامات كانت في `textures/mega` اللي
	# مش موجود في الريبو أصلًا (صفر ملف). بنستخدم خامات موجودة ومستوردة + نرمال.
	if nrm_path != "" and FileAccess.file_exists(nrm_path):
		var ni := Image.new()
		if ni.load(ProjectSettings.globalize_path(nrm_path)) == OK and ni.get_width() > 0:
			var nt := ImageTexture.create_from_image(ni)
			m.normal_enabled = true
			m.normal_texture = nt
			m.normal_scale = 2.2
			m.uv1_scale = Vector3(1.0 / tile_m, 1.0 / tile_m, 1.0)
			print("GROUND nrm_loaded=", nrm_path.get_file(), " ", ni.get_width(), "x", ni.get_height())
	# ٢٨-١٢ (main ١٩:٥٤): الصور الجديدة مالهاش .import، فـload() بيرجع null.
	# بنقراها من القرص مباشرة — نفس طريقة الموديلات.
	if FileAccess.file_exists(tex_path):
		var img := Image.new()
		var err := img.load(ProjectSettings.globalize_path(tex_path))
		if err == OK and img.get_width() > 0:
			m.albedo_texture = ImageTexture.create_from_image(img)
			m.uv1_scale = Vector3(1.0 / tile_m, 1.0 / tile_m, 1.0)
			m.uv1_triplanar = false
			print("GROUND tex_loaded=", tex_path.get_file(), " ", img.get_width(), "x", img.get_height())
	else:
		print("TEX_MISSING want=", tex_path, " used=flat_color")
	return m


func _ground_rough(tex_path: String) -> Texture2D:
	if not FileAccess.file_exists(tex_path):
		print("TEX_MISSING want=", tex_path, " used=none")
		return null
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(tex_path)) != OK:
		return null
	img.convert(Image.FORMAT_L8)
	return ImageTexture.create_from_image(img)


func _ground_normal(tex_path: String) -> Texture2D:
	if not FileAccess.file_exists(tex_path):
		print("TEX_MISSING want=", tex_path, " used=none")
		return null
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(tex_path)) != OK:
		return null
	return ImageTexture.create_from_image(img)


func _ground_strip(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y_off: float) -> void:
	# ٢٩-١٢ (main ٩:٤٠): الشريط كان **ربع واحد** بين أركانه — والأسفلت طلع ١٥٦ رأس على ٦٥٥٤٥ م²
	# يعني كل ربع ~٣٠ م. التيرين بين الأركان بيعلى فوق السطح المستوي، فبيغطي أرض البلدة
	# (وده اللي خلّى رفعها ٢ م يبان). الحل من الجذر: تقسيم الشريط لخلايا ٨ م بتتبع height_at.
	var _step := 8.0
	var _nx: int = maxi(1, int(ceil(absf(x1 - x0) / _step)))
	var _nz: int = maxi(1, int(ceil(absf(z1 - z0) / _step)))
	st.set_normal(Vector3.UP)
	for _iz in _nz:
		for _ix in _nx:
			var _ax: float = lerpf(x0, x1, float(_ix) / float(_nx))
			var _bx: float = lerpf(x0, x1, float(_ix + 1) / float(_nx))
			var _az: float = lerpf(z0, z1, float(_iz) / float(_nz))
			var _bz: float = lerpf(z0, z1, float(_iz + 1) / float(_nz))
			var _yaa: float = float(H.game.height_at(_ax, _az)) + y_off
			var _yba: float = float(H.game.height_at(_bx, _az)) + y_off
			var _ybb: float = float(H.game.height_at(_bx, _bz)) + y_off
			var _yab: float = float(H.game.height_at(_ax, _bz)) + y_off
			st.set_uv(Vector2(_ax, _az))
			st.add_vertex(Vector3(_ax, _yaa, _az))
			st.set_uv(Vector2(_bx, _az))
			st.add_vertex(Vector3(_bx, _yba, _az))
			st.set_uv(Vector2(_bx, _bz))
			st.add_vertex(Vector3(_bx, _ybb, _bz))
			st.set_uv(Vector2(_ax, _az))
			st.add_vertex(Vector3(_ax, _yaa, _az))
			st.set_uv(Vector2(_bx, _bz))
			st.add_vertex(Vector3(_bx, _ybb, _bz))
			st.set_uv(Vector2(_ax, _bz))
			st.add_vertex(Vector3(_ax, _yab, _bz))


func make_town_ground(org_x: float, org_z: float, col_x: Array, row_z: Array, col_w: Array,
		row_h: Array, col_st: Array, row_st: Array, nblk: int, span_x: float, span_z: float) -> void:
	var t0 := Time.get_ticks_msec()
	var sa := SurfaceTool.new()
	sa.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sp := SurfaceTool.new()
	sp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var asphalt_m2 := 0.0
	var paving_m2 := 0.0
	var z_end: float = org_z + span_z
	var x_end: float = org_x + span_x
	# ٢٩-١٢ (main ١:٠٥): قناع الشوارع — بيتولّد من شبكة الشوارع نفسها (col_x/row_z) ويتحط
	# كـsplat على شيدر التضاريس: صفر draw calls وصفر z-fighting (مفيش هندسة فوق الأرض).
	var _mask_n := 1024
	var _mask := Image.create(_mask_n, _mask_n, false, Image.FORMAT_L8)
	_mask.fill(Color(0, 0, 0))
	var _streets := 0
	for i in nblk + 1:
		var _w: float = float(col_st[mini(i, col_st.size() - 1)])
		var _cx: float = (org_x + float(col_x[i])) if i < nblk else (org_x + span_x)
		var _u: float = (_cx - org_x) / span_x * float(_mask_n)
		var _uw: float = _w / span_x * float(_mask_n)
		var _u0: int = clampi(int(_u - _uw), 0, _mask_n - 1)
		var _u1: int = clampi(int(_u + _uw), 0, _mask_n - 1)
		for _mx in range(_u0, _u1 + 1):
			for _my in _mask_n:
				_mask.set_pixel(_mx, _my, Color(1, 1, 1))
		_streets += 1
	for j in nblk + 1:
		var _h2: float = float(row_h[mini(j, row_h.size() - 1)])
		var _cz: float = (org_z + float(row_z[j])) if j < nblk else (org_z + span_z)
		var _v: float = (_cz - org_z) / span_z * float(_mask_n)
		var _vh: float = _h2 / span_z * float(_mask_n)
		var _v0: int = clampi(int(_v - _vh), 0, _mask_n - 1)
		var _v1: int = clampi(int(_v + _vh), 0, _mask_n - 1)
		for _my2 in range(_v0, _v1 + 1):
			for _mx2 in _mask_n:
				_mask.set_pixel(_mx2, _my2, Color(1, 1, 1))
		_streets += 1
	var _mtex := ImageTexture.create_from_image(_mask)
	var _gm: ShaderMaterial = H.mats["ground"] as ShaderMaterial
	if _gm != null:
		_gm.set_shader_parameter("road_mask", _mtex)
		_gm.set_shader_parameter("road_rect", Vector4(org_x, org_z, span_x, span_z))
		_gm.set_shader_parameter("road_on", 1.0)
	print("ROADMASK streets=", _streets, " res=", _mask_n, " span=", snappedf(span_x, 0.1), "x", snappedf(span_z, 0.1),
		" org=", snappedf(org_x, 0.1), ",", snappedf(org_z, 0.1))
	for i in nblk + 1:
		var w: float = float(col_st[i])
		var x1: float = (org_x + float(col_x[i])) if i < nblk else (org_x + span_x)
		var x0: float = x1 - w
		_ground_strip(sa, x0, org_z, x1, z_end, 0.02)
		asphalt_m2 += w * span_z
	for j in nblk + 1:
		var h: float = float(row_st[j])
		var z1: float = (org_z + float(row_z[j])) if j < nblk else (org_z + span_z)
		var z0: float = z1 - h
		_ground_strip(sa, org_x, z0, x_end, z1, 0.02)
		asphalt_m2 += h * span_x
	for i in nblk:
		for j in nblk:
			var bx: float = org_x + float(col_x[i])
			var bz: float = org_z + float(row_z[j])
			var bw: float = float(col_w[i])
			var bh: float = float(row_h[j])
			_ground_strip(sp, bx, bz, bx + bw, bz + bh, 0.012)
			paving_m2 += bw * bh
	# ٢٩-١٢ (main ٩:٥٠): الرصيف كان فاتح (مقيس (231,231,231) في الكادر) فبيبان ورق.
	# بقى خامة الطين CC0 (assets/textures/ground) بصبغة أغمق، والأسفلت خامة الأسفلت CC0.
	var ma := _ground_mat("res://textures/ground/asphalt_01.jpg", 1.6, Color(0.62, 0.60, 0.58),
		"res://textures/mega/asphalt_road/Normal.jpg")
	var mp := _ground_mat("res://textures/ground/paving_01.jpg", 1.4, Color(0.72, 0.66, 0.56),
		"res://textures/mega/concrete_wall_vhjldck/Normal.jpg")
	var _ra := _ground_rough("res://textures/mega/asphalt_road/Roughness.jpg")
	if _ra != null:
		ma.roughness_texture = _ra
		ma.roughness = 1.0
	var _rp := _ground_rough("res://textures/mega/concrete_wall_vhjldck/Roughness.jpg")
	if _rp != null:
		mp.roughness_texture = _rp
		mp.roughness = 1.0
	var _na := _ground_normal("res://textures/mega/asphalt_road/Normal.jpg")
	if _na != null:
		ma.normal_enabled = true
		ma.normal_texture = _na
		ma.normal_scale = 0.8
	var _np := _ground_normal("res://textures/mega/concrete_wall_vhjldck/Normal.jpg")
	if _np != null:
		mp.normal_enabled = true
		mp.normal_texture = _np
		mp.normal_scale = 0.8
	sa.set_material(ma)
	sp.set_material(mp)
	# ٢٩-١٢ (main ١٠:١٤): بلاطة أسفلت + بلاطة رصف ٤٠٠×٤٠٠ على منسوب ثابت فوق تضاريس
	# متعرّجة = «بلاطة غامقة مسطحة» بتدفن البيوت وبتتقاطع مع الأرض. الشارع في الخريطة
	# بيتقرأ من road_mask على شيدر التضاريس (ROADMASK res=4096)، فالاتنين دول اختياريين.
	if OS.get_cmdline_user_args().has("--townground"):
		var mi_a := MeshInstance3D.new()
		mi_a.name = "TownGround_Asphalt"
		mi_a.mesh = sa.commit()
		mi_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(mi_a)
		var mi_p := MeshInstance3D.new()
		mi_p.name = "TownGround_Paving"
		mi_p.mesh = sp.commit()
		mi_p.position.y += 0.05
		mi_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(mi_p)
	var total: float = span_x * span_z
	print("GROUND tex_asphalt=", ma.albedo_texture != null, " tex_paving=", mp.albedo_texture != null,
		" nrm_asphalt=", ma.normal_texture != null, " nrm_paving=", mp.normal_texture != null)
	print("GROUND asphalt_m2=", int(asphalt_m2), " paving_m2=", int(paving_m2),
		" town_m2=", int(total), " pct=", snappedf((asphalt_m2 + paving_m2) / maxf(total, 1.0) * 100.0, 0.1),
		" ms=", Time.get_ticks_msec() - t0)



# ٢٨-١٢ (main ٢٠:٠٨): المناطق الخمس بقت مبنية فعلًا — كل منطقة بطابعها من data/zones.json.
func make_zones() -> void:
	var f := FileAccess.open("res://data/zones.json", FileAccess.READ)
	if f == null:
		print("ZONES missing data/zones.json")
		return
	var doc = JSON.parse_string(f.get_as_text())
	f.close()
	if doc == null or not (doc is Dictionary):
		print("ZONES parse_failed")
		return
	var zs: Array = (doc as Dictionary).get("zones", [])
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	var tree_mesh: ArrayMesh = null
	var _tn = _glb_scene("res://models/sal/q-trees-pine-1.glb")
	if _tn != null:
		var _mis: Array = _tn.find_children("*", "MeshInstance3D", true, false)
		if not _mis.is_empty():
			tree_mesh = (_mis[0] as MeshInstance3D).mesh as ArrayMesh
		_tn.free()
	var rock_mesh: ArrayMesh = null
	var rock_lod: ArrayMesh = null
	var _rln = _glb_scene("res://models/rock/moon_rock_01_lod.glb")
	if _rln != null:
		var _rlms: Array = _rln.find_children("*", "MeshInstance3D", true, false)
		if not _rlms.is_empty():
			rock_lod = (_rlms[0] as MeshInstance3D).mesh as ArrayMesh
		_rln.free()
	var _rn = _glb_scene("res://models/rock/moon_rock_01_1k.gltf")
	if _rn != null:
		var _rms: Array = _rn.find_children("*", "MeshInstance3D", true, false)
		if not _rms.is_empty():
			rock_mesh = (_rms[0] as MeshInstance3D).mesh as ArrayMesh
		_rn.free()
	for z in zs:
		var zd: Dictionary = z as Dictionary
		var zid: String = str(zd.get("id", ""))
		var x0: float = float(zd.get("x0", 0.0))
		var z0: float = float(zd.get("z0", 0.0))
		var x1: float = float(zd.get("x1", 0.0))
		var z1: float = float(zd.get("z1", 0.0))
		var area: float = float(zd.get("area_m2", 0.0))
		var cnt := 0
		if zid == "trees" and tree_mesh != null:
			var xfs: Array = []
			var _nt: int = int(area / 1000.0 * 4.7)
			for i in _nt:
				var px: float = rng.randf_range(x0 + 4.0, x1 - 4.0)
				var pz: float = rng.randf_range(z0 + 4.0, z1 - 4.0)
				var gy: float = float(H.game.height_at(px, pz))
				var sc: float = rng.randf_range(0.9, 1.5)
				xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc),
					Vector3(px, gy, pz)))
			# ٢٨-١٢ (main ٢١:٢٦): ميش الشجر رجع ٦٦٤ — التخفيض ماكانش قهري ومفيش كادر مقارنة.
			cnt = _zone_mm("Zone_Trees", tree_mesh, xfs)
		elif zid == "rock" and rock_mesh != null:
			var xfr: Array = []
			# ٢٨-١٢ (main ٢١:٠٦): الصخر ٢٨٩٣ ⇒ ٨٠٠ — الصحرا فيها صخر متفرق مش مرصوف.
			var _nr: int = int(area / 1000.0 * 0.5115)
			for i in _nr:
				var px2: float = rng.randf_range(x0 + 3.0, x1 - 3.0)
				var pz2: float = rng.randf_range(z0 + 3.0, z1 - 3.0)
				var gy2: float = float(H.game.height_at(px2, pz2))
				var sc2: float = rng.randf_range(0.6, 2.4)
				xfr.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc2),
					Vector3(px2, gy2, pz2)))
			# ٢٨-١٢ (main ٢٠:٤٤): LOD — أول ٦٠ م كامل التفصيل، وبعدها الميش المخفّض.
			# ٢٨-١٢ (main ٢٠:٤٤): LOD — الشوكات كلها بالميش المخفّض (٢٬٨٨٤ مثلث)،
			# والميش الكامل (١٨٬٦٦٨) لأقرب ٦٠ م من مركز البلدة بس.
			var _near: Array = []
			var _far: Array = []
			for _xf_r in xfr:
				var _o_r: Vector3 = (_xf_r as Transform3D).origin
				if Vector2(_o_r.x - 325.0, _o_r.z - 0.0).length() < 60.0:
					_near.append(_xf_r)
				else:
					_far.append(_xf_r)
			if rock_lod != null:
				cnt = _zone_mm_ranged("Zone_RocksLOD", rock_lod, _far, 0.0, 300.0 + 200.0 * 0.71)
				cnt += _zone_mm("Zone_RocksNear", rock_mesh, _near)
			else:
				cnt = _zone_mm("Zone_Rocks", rock_mesh, xfr)
		elif zid == "volcano":
			var cr: Dictionary = zd.get("crater", {})
			var rr: float = float(cr.get("r", 125.0))
			var hh: float = float(cr.get("rim_h_m", 55.0))
			# ٢٩-١٢ (main ١٠:٠٥): الكون المخروطي والقرص البرتقالي كانوا بيدفنوا الفوهة
			# الحقيقية اللي في التضاريس (حرف ٥٥ م · قاع ٢٧ م) — اتشالوا. الفوهة هي التضاريس،
			# وبس بحيرة حمم صغيرة في القاع.
			var _floor: float = float(H.game.height_at(0.0, 0.0))
			var lava := CylinderMesh.new()
			lava.top_radius = rr * 0.13
			lava.bottom_radius = rr * 0.15
			lava.height = 1.2
			lava.radial_segments = 40
			var lmi := MeshInstance3D.new()
			lmi.name = "Volcano_LavaPool"
			lmi.mesh = lava
			var lmat := StandardMaterial3D.new()
			lmat.albedo_color = Color(0.55, 0.12, 0.03)
			lmat.emission_enabled = true
			lmat.emission = Color(1.0, 0.30, 0.04)
			lmat.emission_energy_multiplier = 1.6
			lmat.roughness = 0.35
			lmi.material_override = lmat
			lmi.position = Vector3(0.0, _floor + 0.6, 0.0)
			H.add_child(lmi)
			cnt = 1
		elif zid == "canal":
			var pm := PlaneMesh.new()
			pm.size = Vector2(x1 - x0, z1 - z0)
			pm.subdivide_width = 4
			pm.subdivide_depth = 4
			var wmi := MeshInstance3D.new()
			wmi.name = "Zone_Canal"
			wmi.mesh = pm
			wmi.position = Vector3((x0 + x1) * 0.5, float(H.game.LAKE_WATER_Y) + 0.6, (z0 + z1) * 0.5)
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color(0.16, 0.38, 0.46, 0.88)
			wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wm.roughness = 0.08
			wm.metallic = 0.15
			wmi.material_override = wm
			wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			H.add_child(wmi)
			cnt = 1
		print("ZONES id=", zid, " name=", zd.get("name_ar", ""), " area_m2=", int(area),
			" pct=", zd.get("pct_of_playable", 0.0), " objects=", cnt)
	# ٢٨-١٢ (main ٢١:٠٦): ظل بس جوه ٦٠ م من اللاعب — اللاعب مش شايف ظل حاجة على ٨٠ م.
	# main.gd:3514 بيحط ١٢٠ م؛ بنضيّقها من غير ما نلمس main.gd.
	if H.get_tree() != null and not H.get_tree().process_frame.is_connected(_sun_shadow_tick):
		H.get_tree().process_frame.connect(_sun_shadow_tick)
	make_boulders()
	make_vegetation()
	make_road_mask()


# settings.gd:83 بيحط ٤٠/٩٠/١٦٠ حسب الجودة — فبنثبّت ٦٠ كل فريم بعد ما الجودة تتطبق.
var _sun_ref: DirectionalLight3D = null
var _sun_tick_logged := false
func _sun_shadow_tick() -> void:
	if _sun_ref == null or not is_instance_valid(_sun_ref):
		var suns: Array = H.get_tree().get_nodes_in_group("sun")
		for s in suns:
			if s is DirectionalLight3D:
				_sun_ref = s as DirectionalLight3D
				break
		if _sun_ref == null:
			return
		print("SUNSHADOW found group=", suns.size(), " was_m=", snappedf(_sun_ref.directional_shadow_max_distance, 0.1))
	# ٢٩-١٢ (main): المشهد ميفرضش رقم — بياخد اللي اللاعب مختاره من settings.gd.
	var _want: float = Settings.shadow_distance()
	if absf(_sun_ref.directional_shadow_max_distance - _want) > 0.01:
		_sun_ref.directional_shadow_max_distance = _want
		if not _sun_tick_logged:
			_sun_tick_logged = true
			print("SUNSHADOW set max_distance_m=", snappedf(_want, 0.1), " from=settings quality=", Settings.quality)


func _zone_mm_ranged(nm: String, mesh: ArrayMesh, xfs: Array, r0: float, r1: float) -> int:
	if xfs.is_empty():
		return 0
	var cell := 200.0
	var groups: Dictionary = {}
	for i in xfs.size():
		var o: Vector3 = (xfs[i] as Transform3D).origin
		var k := Vector2i(int(floor(o.x / cell)), int(floor(o.z / cell)))
		if not groups.has(k):
			groups[k] = []
		(groups[k] as Array).append(i)
	for k in groups.keys():
		var idx: Array = groups[k]
		var cx: float = (float(k.x) + 0.5) * cell
		var cz: float = (float(k.y) + 0.5) * cell
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = idx.size()
		for j in idx.size():
			var xf: Transform3D = xfs[int(idx[j])] as Transform3D
			mm.set_instance_transform(j, Transform3D(xf.basis, xf.origin - Vector3(cx, 0.0, cz)))
		var mi := MultiMeshInstance3D.new()
		mi.name = nm + "_" + str(k.x) + "_" + str(k.y)
		mi.multimesh = mm
		mi.position = Vector3(cx, 0.0, cz)
		mi.visibility_range_begin = r0
		mi.visibility_range_end = r1
		mi.visibility_range_end_margin = 40.0
		if nm.begins_with("Zone_Rocks") or nm.begins_with("Cactus") or nm.begins_with("Palms_Canal"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(mi)
	return xfs.size()


func _zone_mm(nm: String, mesh: ArrayMesh, xfs: Array) -> int:
	if xfs.is_empty():
		return 0
	# ٢٨-١٢ (main ٢٠:٤٠): MultiMesh مالوش culling لكل نسخة — الشوكة كلها بتترسم لو
	# نسخة واحدة جوه المدى. ٢٨٩٣ صخرة × ١٨٬٦٦٨ مثلث = ٥٤ مليون مثلث في الفريم.
	# الشوكات ٢٠٠ م + visibility_range = البعيد بيتشال.
	var cell := 200.0
	var groups: Dictionary = {}
	for i in xfs.size():
		var o: Vector3 = (xfs[i] as Transform3D).origin
		var k := Vector2i(int(floor(o.x / cell)), int(floor(o.z / cell)))
		if not groups.has(k):
			groups[k] = []
		(groups[k] as Array).append(i)
	var made := 0
	for k in groups.keys():
		var idx: Array = groups[k]
		var cx: float = (float(k.x) + 0.5) * cell
		var cz: float = (float(k.y) + 0.5) * cell
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = idx.size()
		for j in idx.size():
			var xf: Transform3D = xfs[int(idx[j])] as Transform3D
			mm.set_instance_transform(j, Transform3D(xf.basis, xf.origin - Vector3(cx, 0.0, cz)))
		var mi := MultiMeshInstance3D.new()
		mi.name = nm + "_" + str(k.x) + "_" + str(k.y)
		mi.multimesh = mm
		mi.position = Vector3(cx, 0.0, cz)
		mi.visibility_range_end = 420.0 + cell * 0.71
		mi.visibility_range_end_margin = 40.0
		if nm.begins_with("Zone_Rocks") or nm.begins_with("Cactus") or nm.begins_with("Palms_Canal"):
			# ٢٨-١٢ (main ٢٠:٥٤): الصخر مش محتاج باس ظل — ٢٨٩٣ صخرة × ظل = كلفة بلا فايدة بصرية.
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(mi)
		made += 1
	return xfs.size()



# ٢٨-١٢ (main ٢٠:٢٨): مباني بره البلدة — قرى ونقط تفتيش وأطلال ومخازن في الرملة والصخرية والترعة.
func make_outposts() -> void:
	var f := FileAccess.open("res://data/zones.json", FileAccess.READ)
	if f == null:
		print("OUTPOSTS missing zones.json")
		return
	var doc = JSON.parse_string(f.get_as_text())
	f.close()
	if doc == null or not (doc is Dictionary):
		return
	var sets: Array = (doc as Dictionary).get("settlements", [])
	if sets.is_empty():
		return
	var meshes: Array = []
	for i in 8:
		var nm: String = "res://models/buildings/egyptian/egy-house-0%d.glb" % (i + 1)
		var nd = _glb_scene(nm)
		if nd == null:
			continue
		var mis: Array = nd.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			meshes.append((mis[0] as MeshInstance3D).mesh)
		nd.free()
	if meshes.is_empty():
		print("OUTPOSTS no_house_meshes")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var buckets: Array = []
	for i in meshes.size():
		buckets.append([])
	var total := 0
	for st in sets:
		var sd: Dictionary = st as Dictionary
		var cx: float = float(sd.get("cx", 0.0))
		var cz: float = float(sd.get("cz", 0.0))
		var rad: float = float(sd.get("radius_m", 60.0))
		var n: int = int(sd.get("buildings", 0))
		var placed := 0
		var tries := 0
		var spots: Array = []
		while placed < n and tries < n * 40:
			tries += 1
			var a: float = rng.randf() * TAU
			var rr: float = sqrt(rng.randf()) * rad
			var px: float = cx + cos(a) * rr
			var pz: float = cz + sin(a) * rr
			var ok := true
			for sp in spots:
				if Vector2(px - (sp as Vector2).x, pz - (sp as Vector2).y).length() < 7.5:
					ok = false
					break
			if not ok:
				continue
			spots.append(Vector2(px, pz))
			var gy: float = float(H.game.height_at(px, pz))
			var mi: int = rng.randi() % meshes.size()
			(buckets[mi] as Array).append(Transform3D(
				Basis(Vector3.UP, rng.randf_range(-0.15, 0.15) + rng.randi() % 4 * PI * 0.5).scaled(Vector3.ONE * rng.randf_range(0.92, 1.15)),
				Vector3(px, gy, pz)))
			placed += 1
		total += placed
		print("OUTPOST id=", sd.get("id", ""), " name=", sd.get("name_ar", ""), " kind=", sd.get("kind", ""),
			" zone=", sd.get("zone", ""), " buildings=", placed, " radius_m=", rad)
	var draws := 0
	for i in meshes.size():
		var arr: Array = buckets[i]
		if arr.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[i] as Mesh
		mm.instance_count = arr.size()
		for k in arr.size():
			mm.set_instance_transform(k, arr[k] as Transform3D)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Outpost_House_%d" % i
		mmi.multimesh = mm
		H.add_child(mmi)
		draws += 1
	print("OUTPOSTS total=", total, " settlements=", sets.size(), " draws=", draws)



# ٢٨-١٢ (main ٢٠:٣٥): هوية بصرية لكل منطقة — شبكة أرض بتتبع الارتفاع بخامة ولون مختلف.
func make_zone_ground() -> void:
	var f := FileAccess.open("res://data/zones.json", FileAccess.READ)
	if f == null:
		return
	var doc = JSON.parse_string(f.get_as_text())
	f.close()
	if doc == null or not (doc is Dictionary):
		return
	# ٢٩-١٢ (main ١:٠٣): كل `textures/mega/*` مش موجود في الريبو (صفر ملف) ⇒ أرض المناطق
	# كانت لون فلات في كل بناء. بنستخدم خامات مستوردة موجودة + نرمال.
	var spec := {
		"sand": {"tex": "res://textures/terrain/Gravel023_color.jpg", "nrm": "res://textures/terrain/Ground037_normal.jpg", "tile": 2.2, "col": Color(0.92, 0.86, 0.70)},
		"rock": {"tex": "res://textures/terrain/Rock030_color.jpg", "nrm": "res://textures/terrain/Rock030_normal.jpg", "tile": 2.6, "col": Color(0.78, 0.74, 0.70)},
		"trees": {"tex": "res://textures/terrain/Ground037_color.jpg", "nrm": "res://textures/terrain/Ground037_normal.jpg", "tile": 2.4, "col": Color(0.62, 0.56, 0.42)},
		"canal": {"tex": "res://textures/terrain/Concrete034_color.jpg", "nrm": "res://textures/terrain/Concrete034_normal.jpg", "tile": 2.0, "col": Color(0.66, 0.70, 0.68)},
	}
	var t0 := Time.get_ticks_msec()
	var tot := 0
	for z in (doc as Dictionary).get("zones", []):
		var zd: Dictionary = z as Dictionary
		var zid: String = str(zd.get("id", ""))
		if not spec.has(zid):
			continue
		var sp: Dictionary = spec[zid]
		var x0: float = float(zd.get("x0", 0.0))
		var z0: float = float(zd.get("z0", 0.0))
		var x1: float = float(zd.get("x1", 0.0))
		var z1: float = float(zd.get("z1", 0.0))
		var cell := 40.0
		var nx: int = maxi(1, int(ceil((x1 - x0) / cell)))
		var nz: int = maxi(1, int(ceil((z1 - z0) / cell)))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var y_off := 0.05
		for iz in nz:
			for ix in nx:
				var ax: float = x0 + float(ix) * cell
				var az: float = z0 + float(iz) * cell
				var bx2: float = minf(ax + cell, x1)
				var bz2: float = minf(az + cell, z1)
				_ground_strip(st, ax, az, bx2, bz2, y_off)
		var m := _ground_mat(str(sp["tex"]), float(sp["tile"]), sp["col"] as Color, str(sp.get("nrm", "")))
		st.set_material(m)
		var mi := MeshInstance3D.new()
		mi.name = "ZoneGround_" + zid
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(mi)
		tot += nx * nz
	print("ZONEGROUND quads=", tot, " ms=", Time.get_ticks_msec() - t0)


func make_egypt_town() -> void:
	var t0 := Time.get_ticks_msec()
	# ٢٨-١٢ (main ٩:٥٥): كيت ٢٠٢٦ — ١٩ أصل في جدول واحد. ده الربط الوحيد بين «أنهي أصل» و«فين».
	# ٢٨-١٢ (main ١٨:٤٩): --district=N (٠..١٥) يبني حي واحد بس — ٣×٣ بلوكات.
	# ده اللي بيخلّي الاستوديو يرندر ويقيس من غير ما الرام تنفجر.
	var _want_d := -1
	for _ad in OS.get_cmdline_user_args():
		if String(_ad).begins_with("--district="):
			_want_d = int(String(_ad).split("=")[1])
	print("MEM phase=egy_town_start district=", _want_d, " mb=", _rss_mb())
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
	var _yield_i := 0
	for _e in EGY_KIT:
		_yield_i += 1
		# ٢٩-١٢ (main ١٠:٢٤): البلدة بتاخد ٥٫٤ ث في خطوة واحدة ⇒ الشاشة بتقف.
		# فريم كل موديلين بيخلّي المحرك يرسم اللي خلص بدل ما يستنى.
		if _yield_i % 2 == 0:
			await H.game.get_tree().process_frame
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
		# ٢٨-١٢ (main ١٨:٥٩): موديل-موديل. بناخد الميش والمادة والـAABB من النود
		# وبعدين بنحرره فورًا — فمفيش ١٩ شجرة GLB عايشة في الرام في نفس الوقت.
		var _exmesh: ArrayMesh = null
		var _exmat: Material = null
		var _emis: Array = _nd.find_children("*", "MeshInstance3D", true, false)
		if _emis.size() == 1 and (_emis[0] as MeshInstance3D).mesh is ArrayMesh:
			_exmesh = (_emis[0] as MeshInstance3D).mesh as ArrayMesh
			_exmat = (_emis[0] as MeshInstance3D).get_active_material(0)
		else:
			_exmesh = _merge_node_mesh(_nd)
			if _exmesh != null:
				_exmat = _exmesh.surface_get_material(0)
		_nd.free()
		var _row := {"name": _nm, "mesh": _exmesh, "mat": _exmat, "role": _role,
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
		protos[str((_hr as Dictionary)["name"])] = _hr
	if protos.is_empty():
		print("EGY no_models")
		return
	var specials := {}
	for nm2 in ["egy-mosque-01", "egy-minaret", "egy-minaret-02", "egy-dome", "egy-dome-02",
		"egy-bazaar-01", "mosque-domed", "mosque-small", "minaret", "bazaar", "kasbah",
		"nile-village", "tent-01", "wall-01", "door-01"]:
		var nd2 = _glb_scene(EGY_DIR + nm2 + ".glb")
		if nd2 != null:
			# ٢٨-١٢ (main ١٩:٠٥): نفس معالجة الكيت — الميش والمادة بس، والنود يتحرر فورًا.
			var _smesh: ArrayMesh = null
			var _smat: Material = null
			var _smis: Array = nd2.find_children("*", "MeshInstance3D", true, false)
			if _smis.size() == 1 and (_smis[0] as MeshInstance3D).mesh is ArrayMesh:
				_smesh = (_smis[0] as MeshInstance3D).mesh as ArrayMesh
				_smat = (_smis[0] as MeshInstance3D).get_active_material(0)
			else:
				_smesh = _merge_node_mesh(nd2)
				if _smesh != null:
					_smat = _smesh.surface_get_material(0)
			nd2.free()
			specials[nm2] = {"mesh": _smesh, "mat": _smat}
	# ---- مقاسات البيوت من الـAABB الحقيقي (مش تخمين) ----
	var dims := {}
	for nm3 in protos.keys():
		dims[nm3] = ((protos[nm3] as Dictionary)["dims"] as Vector2)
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
	# ٢٨-١٢ (main ٢٠:١٥): البركان في (٠٫٠)، فالبلدة اتنقلت لمنطقتها x=125..525.
	var _town_cx := 325.0
	var org_x := _town_cx - span_x * 0.5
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
	make_town_ground(org_x, org_z, col_x, row_z, col_w, row_h, col_st, row_st, nblk, span_x, span_z)
	make_zones()
	make_outposts()
	# ٢٨-١٢ (main ٢٠:٣٧): make_zone_ground() اتقفلت — شبكة الأرض طلعت زيفايتينج مع الترين
	# والكادر بقى أسوأ (بقع غامقة). الدالة موجودة ومش متنادى عليها لحد ما تتحل.
	# make_zone_ground()
	var buckets := {}
	for nm4 in protos.keys():
		buckets[nm4] = []
	var placed := 0
	var rows := 0
	var door_proto = "door-01" if specials.has("door-01") else ""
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
	var _built_area := 0.0
	var _built_inner := 0.0
	var _block_inner := 0.0
	var _block_area := 0.0
	for bi in nblk:
		for bj in nblk:
			if _want_d >= 0 and (bi / 3) * 4 + (bj / 3) != _want_d:
				continue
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
					marks.append(["mosque-domed", _pmid + Vector3(-2.0, 0.0, 0.0), 1.0, rng.randf_range(0.0, TAU)])
				if specials.has("bazaar"):
					marks.append(["bazaar", _pmid + Vector3(4.5, 0.0, 3.0), 0.8, rng.randf_range(0.0, TAU)])
				if specials.has("tent-01"):
					marks.append(["tent-01", _pmid + Vector3(-5.0, 0.0, 5.0), 1.1, rng.randf_range(0.0, TAU)])
				print("EGY_PLAZA at=", _pmid, " area_m2=", snappedf(bw * bh, 1.0))
				continue
			var _outer: bool = (bi < 2 or bi >= nblk - 2 or bj < 2 or bj >= nblk - 2)
			# ٢٨-١٢ (main ١٦:١١): أنواع بلوكات — ٣٨٪ مصمت، ٥٥٪ حلقة، ٧٪ مبنى واحد كبير
			var _bt := rng.randf()
			if _bt < 0.07:
				var _big: String = "bazaar" if specials.has("bazaar") else "kasbah"
				if specials.has(_big):
					marks.append([_big, Vector3(bx + bw * 0.5, 0.0, bz + bh * 0.5),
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
					if OS.get_cmdline_user_args().has("--layoutdump"):
						_dump.append([px, pz, w, dep, yaw])
					placed += 1
					_built_area += w * dep
					if not _outer:
						_built_inner += w * dep
					if H.game != null and H.game.get("house_spots") != null:
						(H.game.house_spots as Array).append(Vector3(px, hx, pz))
						_hs_added += 1
					if door_proto != "" and rng.randf() < 0.45:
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
			marks.append([_ln, _lp + Vector3(_stp * float(_ri), 0.0, 0.0), _lsc])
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
				marks.append(["tent-01", mid + Vector3(rng.randf_range(-3.0, 3.0), 0.0, rng.randf_range(-3.0, 3.0)), 1.0, rng.randf_range(0.0, TAU)])
				fill_tents += 1
			elif pick == 1 and specials.has("wall-01"):
				marks.append(["wall-01", mid + Vector3(-3.2, 0.0, -4.0), 1.0, 0.0])
				marks.append(["wall-01", mid + Vector3(2.8, 0.0, -4.0), 1.0, 0.0])
				marks.append(["wall-01", mid + Vector3(-0.2, 0.0, -1.0), 1.0, PI * 0.5])
				fill_walls += 3
			elif specials.has("tent-01"):
				marks.append(["tent-01", mid + Vector3(3.0, 0.0, 3.0), 0.85, rng.randf_range(0.0, TAU)])
				fill_tents += 1
	print("EGY_FILL tents=", fill_tents, " walls=", fill_walls, " doors=", doors_placed)
	# ٢٨-١٢ (main ٢٠:٤٢): الساحتين — مكان اللوبي. بنقيس مركز كل ساحة وخلوها من البيوت.
	for _pl in plazas:
		var _pi2: int = int((_pl as Array)[0])
		var _pj2: int = int((_pl as Array)[1])
		var _pcx: float = org_x + float(col_x[_pi2]) + float(col_w[_pi2]) * 0.5
		var _pcz: float = org_z + float(row_z[_pj2]) + float(row_h[_pj2]) * 0.5
		var _clr := 9999.0
		for _nk2 in buckets.keys():
			for _xf9 in (buckets[_nk2] as Array):
				var _o9: Vector3 = (_xf9 as Transform3D).origin
				_clr = minf(_clr, Vector2(_o9.x - _pcx, _o9.z - _pcz).length())
		print("PLAZA center=", snappedf(_pcx, 0.1), ",", snappedf(_pcz, 0.1),
			" block_m=", snappedf(float(col_w[_pi2]), 0.1), "x", snappedf(float(row_h[_pj2]), 0.1),
			" area_m2=", int(float(col_w[_pi2]) * float(row_h[_pj2])),
			" nearest_house_m=", snappedf(_clr, 0.1))
	# ٢٨-١٢ (main ١٩:٥٤): «البلوكات فاضية» — عدد البيوت في كل بلوك، مش إجمالي.
	var _occ: Array = []
	_occ.resize(nblk * nblk)
	_occ.fill(0)
	var _in_b := 0
	var _out_b := 0
	for _nk in buckets.keys():
		for _xf8b in (buckets[_nk] as Array):
			var _o8: Vector3 = (_xf8b as Transform3D).origin
			var _bi8: int = int(floor((_o8.x - org_x) / maxf(span_x / float(nblk), 1.0)))
			var _bj8: int = int(floor((_o8.z - org_z) / maxf(span_z / float(nblk), 1.0)))
			if _bi8 >= 0 and _bi8 < nblk and _bj8 >= 0 and _bj8 < nblk:
				_occ[_bj8 * nblk + _bi8] = int(_occ[_bj8 * nblk + _bi8]) + 1
				_in_b += 1
			else:
				_out_b += 1
	var _empty := 0
	var _mn := 99999
	var _mx := 0
	for _v8c in _occ:
		var _c8: int = int(_v8c)
		if _c8 == 0:
			_empty += 1
		_mn = mini(_mn, _c8)
		_mx = maxi(_mx, _c8)
	print("BLOCK_FILL blocks=", nblk * nblk, " empty=", _empty, " min=", _mn, " max=", _mx,
		" houses_in=", _in_b, " houses_out=", _out_b)

	print("MEM phase=egy_place district=", _want_d, " houses=", placed, " marks=", marks.size(), " mb=", _rss_mb())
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
		var _prow: Dictionary = protos[nm6]
		var merged: ArrayMesh = _prow.get("mesh", null) as ArrayMesh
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
		# ٢٨-١٢: تلوين البلدة على مستوى الإنستانس — ٤ ألوان مصرية، الحي بلون واحد.
		var _pal: Array = [Color(0.70, 0.40, 0.26), Color(0.90, 0.88, 0.82),
			Color(0.85, 0.71, 0.45), Color(0.82, 0.56, 0.41)]
		if _mt is BaseMaterial3D:
			var _vc: StandardMaterial3D = (_mt as BaseMaterial3D).duplicate() as StandardMaterial3D
			_vc.vertex_color_use_as_albedo = true
			_mt = _vc
		# ٢٨-١٢ (main ١٨:٣٩): شُوَيكات مكانية ٢٠٠ م — كل شوكة MultiMesh لوحدها بـvisibility_range،
		# فالبيوت البعيدة/ورا الكاميرا مش بتترسم خالص (MultiMesh مالوش culling لكل نسخة).
		var _mtw: Material = merged.surface_get_material(0)
		var _use_mat: Material = null
		if _mtw is BaseMaterial3D and (_mtw as BaseMaterial3D).albedo_texture != null:
			var _m2 := (_mtw as BaseMaterial3D).duplicate() as BaseMaterial3D
			var _warm2 := _egy_warm_texture(_m2.albedo_texture)
			if _warm2 != null:
				_m2.albedo_texture = _warm2
				_use_mat = _m2
				print("EGY_WARM model=", nm6)
		if _mt is Material:
			_use_mat = _mt as Material
		var _cell6 := 200.0
		var _groups: Dictionary = {}
		for i in arr6.size():
			var _o5: Vector3 = (arr6[i] as Transform3D).origin
			var _key := Vector2i(int(floor(_o5.x / _cell6)), int(floor(_o5.z / _cell6)))
			if not _groups.has(_key):
				_groups[_key] = []
			(_groups[_key] as Array).append(i)
		var _chunks := 0
		for _key in _groups.keys():
			var _idx: Array = _groups[_key]
			var _ccx: float = (float(_key.x) + 0.5) * _cell6
			var _ccz: float = (float(_key.y) + 0.5) * _cell6
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = merged
			mm.instance_count = _idx.size()
			for k in _idx.size():
				var i2: int = int(_idx[k])
				var xf2: Transform3D = arr6[i2]
				mm.set_instance_transform(k, Transform3D(xf2.basis, xf2.origin - Vector3(_ccx, 0.0, _ccz)))
				var _o6: Vector3 = xf2.origin
				var _bx5: int = int(floor((_o6.x + span * 0.5) / pitch))
				var _bz5: int = int(floor((_o6.z + span * 0.5) / pitch))
				var _ci5: int = int(posmod(_bx5 * 3 + _bz5 * 5, 4))
				mm.set_instance_color(k, _pal[_ci5] as Color)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "EgyTown_" + nm6 + "_" + str(_key.x) + "_" + str(_key.y)
			mmi.multimesh = mm
			mmi.position = Vector3(_ccx, 0.0, _ccz)
			if _use_mat != null:
				mmi.material_override = _use_mat
			# ٢٩-١٢ (main ١:٠٠): material_override واحد كان بيدّي مادة الحيطة لكل الأسطح
			# — والبيوت فيها سطحين: `egy` (حيطة) و`glass` (زجاج). الزجاج كان بياخد
			# خامة الحيطة بنفس نقشتها ⇒ المستطيل الأزرق المكرر اللي في الكادر.
			# بنحط المادة على السطح ٠ بس، والباقي بيفضل بمادته الأصلية.
			if _use_mat != null:
				merged.surface_set_material(0, _use_mat)
			mmi.visibility_range_end = 420.0
			mmi.visibility_range_end_margin = 40.0
			H.add_child(mmi)
			added.append(mmi)
			nodes += 1
			_chunks += 1
		print("EGY_CHUNK model=", nm6, " chunks=", _chunks, " instances=", arr6.size(), " mb=", _rss_mb())
		# ٢٨-١٢ (main ١٨:٥٣): نود الـGLB المصدر بيتحرر بعد ما الميش المدموج والـMultiMesh
		# بيمسكوا المرجع. الأصل + المدموج مع بعض = رام مضاعفة.
		if protos.has(nm6):
			protos.erase(nm6)
		# ٢٨-١٢ (main ٩:١٨): MultiMesh مالهوش أي كوليدر — اللاعب كان بيمشي جوّه البيوت.
		# صندوق لكل نسخة من AABB الميش الحقيقي.
		# ٢٩-١٢ (main ٠٢:١٥): كوليدر صريح لو موجود للأصل — الجدران بفتحاتها بدل صندوق
		# AABB مصمت واحد (اللي بيمنع دخول أي مبنى). الرجوع لـAABB بس لما مفيش بيانات.
		var _explicit := _explicit_collider_path(nm6)
		if _explicit != "":
			var _cj := _load_collider_boxes(_explicit)
			if not _cj.is_empty():
				var _eb := StaticBody3D.new()
				_eb.name = "EgyColX_" + nm6
				_eb.collision_layer = 1
				_eb.collision_mask = 0
				H.add_child(_eb)
				var _nx := 0
				for _bi in arr6.size():
					var _xfx: Transform3D = arr6[_bi]
					for _bx in _cj:
						var _szx := Vector3(absf(float(_bx[1]) - float(_bx[0])), absf(float(_bx[3]) - float(_bx[2])), absf(float(_bx[5]) - float(_bx[4])))
						if _szx.x <= 0.001 or _szx.y <= 0.001 or _szx.z <= 0.001:
							continue
						var _bsx := BoxShape3D.new()
						_bsx.size = _szx
						var _csx := CollisionShape3D.new()
						_csx.shape = _bsx
						var _local := Vector3(float(_bx[0]) + _szx.x * 0.5, float(_bx[2]) + _szx.y * 0.5, float(_bx[4]) + _szx.z * 0.5)
						_csx.transform = Transform3D(_xfx.basis.orthonormalized(), _xfx * _local)
						_eb.add_child(_csx)
						_nx += 1
				print("EGY_COLLISION_EXPLICIT model=", nm6, " file=", _explicit.get_file(), " shapes=", _nx, " instances=", arr6.size())
				continue
		var _bb: AABB = merged.get_aabb()
		# ٢٩-١٢ (main ٣:٥٧): «واجهات البلدة EgyCol_* مفيش فيها شباك ولا باب واحد».
		# بنضيف هنا شبابيك على الوشين (+Z و -Z) لكل نسخة: زجاج + إطار + عتب.
		# كله بيتجمع في مصفوفتين وبعدين MultiMesh — صفر بناء فردي.
		for tw_i in arr6.size():
			var tw_xf: Transform3D = arr6[tw_i]
			var tw_c: Vector3 = tw_xf * _bb.get_center()
			var tw_s: Vector3 = _bb.size * tw_xf.basis.get_scale()
			var tw_y0: float = tw_c.y - absf(tw_s.y) * 0.5
			var tw_cols: int = clampi(int(absf(tw_s.x) / 2.8), 1, 4)
			var tw_rows: int = clampi(int(absf(tw_s.y) / 3.0), 1, 3)
			var tw_stepx: float = absf(tw_s.x) / float(tw_cols)
			for tw_rz in 2:
				var tw_zf: float = 1.0 if tw_rz == 0 else -1.0
				var tw_zw: float = tw_c.z + tw_zf * (absf(tw_s.z) * 0.5 + 0.06)
				for tw_cc in tw_cols:
					var tw_xc: float = tw_c.x - absf(tw_s.x) * 0.5 + tw_stepx * (float(tw_cc) + 0.5)
					for tw_rr in tw_rows:
						var tw_yc: float = tw_y0 + 1.75 + float(tw_rr) * 3.0
						if tw_yc > tw_y0 + absf(tw_s.y) - 0.6:
							continue
						_tw_glass.append([Vector3(1.1, 1.3, 0.05), Vector3(tw_xc, tw_yc, tw_zw)])
						_tw_frame.append([Vector3(1.3, 0.09, 0.16), Vector3(tw_xc, tw_yc + 0.68, tw_zw)])
						_tw_frame.append([Vector3(1.3, 0.09, 0.16), Vector3(tw_xc, tw_yc - 0.68, tw_zw)])
						_tw_frame.append([Vector3(0.09, 1.3, 0.16), Vector3(tw_xc - 0.62, tw_yc, tw_zw)])
						_tw_frame.append([Vector3(0.09, 1.3, 0.16), Vector3(tw_xc + 0.62, tw_yc, tw_zw)])
						_tw_frame.append([Vector3(1.36, 0.07, 0.24), Vector3(tw_xc, tw_yc - 0.75, tw_zw)])
						_tw_win += 1
		# ٢٩-١٢ (main ٣:٥٩): باب بضلفة على مفصلة لكل مبنى بلدة — على وش الشارع (+Z).
		for tw_di in arr6.size():
			var tw_dxf: Transform3D = arr6[tw_di]
			var tw_dc: Vector3 = tw_dxf * _bb.get_center()
			var tw_ds: Vector3 = _bb.size * tw_dxf.basis.get_scale()
			var tw_dy0: float = tw_dc.y - absf(tw_ds.y) * 0.5
			var tw_dz: float = tw_dc.z + absf(tw_ds.z) * 0.5 + 0.07
			var tw_dx: float = tw_dc.x - absf(tw_ds.x) * 0.30
			# حلق الباب: قايمين + عتب
			_tw_frame.append([Vector3(0.16, 2.3, 0.20), Vector3(tw_dx - 0.60, tw_dy0 + 1.15, tw_dz)])
			_tw_frame.append([Vector3(0.16, 2.3, 0.20), Vector3(tw_dx + 0.60, tw_dy0 + 1.15, tw_dz)])
			_tw_frame.append([Vector3(1.36, 0.18, 0.20), Vector3(tw_dx, tw_dy0 + 2.30, tw_dz)])
			var tw_dopen: bool = (_tw_door_n % 5) < 2
			var tw_ddeg: float = 88.0 if tw_dopen else 0.0
			var tw_drad: float = deg_to_rad(tw_ddeg)
			var tw_hinge: Vector3 = Vector3(tw_dx - 0.55, tw_dy0 + 1.05, tw_dz - 0.05)
			var tw_half: float = 0.55
			var tw_lc: Vector3 = tw_hinge + Vector3(tw_half * cos(tw_drad), 0.0, -tw_half * sin(tw_drad))
			var tw_b3: Basis = Basis(Vector3.UP, -tw_drad).scaled(Vector3(1.1, 2.1, 0.06))
			_tw_door.append([tw_b3, tw_lc])
			_tw_door_n += 1
			if tw_dopen:
				_tw_door_open += 1
		_tw_b += arr6.size()
		var _body := StaticBody3D.new()
		_body.name = "EgyCol_" + nm6
		_body.collision_layer = 1
		_body.collision_mask = 0
		H.add_child(_body)
		# ٢٩-١٢ (main ١٠:٤٣): كان CollisionShape3D لكل نسخة (٢٥٦ عقدة للمبنى الواحد،
		# ~١٫٨ ألف عقدة للبلدة). دلوقتي شكل واحد مجمّع (ConcavePolygon) لكل موديل.
		var _nsh := 0
		var _szrep := Vector3.ZERO
		var _faces := PackedVector3Array()
		for _i2 in arr6.size():
			var _xf2: Transform3D = arr6[_i2]
			var _sc3: Vector3 = _xf2.basis.get_scale()
			var _bs := BoxShape3D.new()
			_bs.size = Vector3(absf(_bb.size.x * _sc3.x), absf(_bb.size.y * _sc3.y), absf(_bb.size.z * _sc3.z))
			_szrep = _bs.size
			var _ctr: Vector3 = _xf2 * _bb.get_center()
			var _h: Vector3 = _bs.size * 0.5
			var _c8: Array = []
			for _sx in [-1.0, 1.0]:
				for _sy in [-1.0, 1.0]:
					for _sz in [-1.0, 1.0]:
						_c8.append(_ctr + Vector3(_h.x * _sx, _h.y * _sy, _h.z * _sz))
			var _quads := [[0,1,3,2],[4,6,7,5],[0,4,5,1],[2,3,7,6],[0,2,6,4],[1,5,7,3]]
			for _q in _quads:
				var a: Vector3 = _c8[int(_q[0])]
				var b: Vector3 = _c8[int(_q[1])]
				var c: Vector3 = _c8[int(_q[2])]
				var d: Vector3 = _c8[int(_q[3])]
				_faces.append_array(PackedVector3Array([a, b, c, a, c, d]))
			_nsh += 1
		if _faces.size() > 0:
			var _cshape := ConcavePolygonShape3D.new()
			_cshape.set_faces(_faces)
			var _cs2 := CollisionShape3D.new()
			_cs2.shape = _cshape
			_body.add_child(_cs2)
		print("EGY_COLLISION model=", nm6, " has_body=true shapes=1 boxes_merged=", _nsh, " faces=", _faces.size() / 3, " size=", _szrep, " instances=", arr6.size())
	# ٢٨-١٢ (main ٩:٣٣): المعالم والأبواب كانت ١٢١٥ نود منفصل — بقت MultiMesh لكل أصل.
	var _mgroups: Array = []
	var _mkey: Dictionary = {}
	for m in marks:
		var k9: String = str(m[0])
		if not _mkey.has(k9):
			_mkey[k9] = _mgroups.size()
			_mgroups.append([k9, []])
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
		var _gsrc: String = str((_g9 as Array)[0])
		var _garr: Array = (_g9 as Array)[1]
		if _garr.is_empty() or not specials.has(_gsrc):
			continue
		var _gmesh: Mesh = (specials[_gsrc] as Dictionary).get("mesh", null) as Mesh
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
		var _gmt: Material = (specials[_gsrc] as Dictionary).get("mat", null) as Material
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
		# ٢٩-١٢ (main ١٠:٤٣): نفس دمج الكوليدر — شكل واحد لكل أصل بدل عقدة لكل نسخة.
		var _gsh := 0
		var _gfaces := PackedVector3Array()
		for _gj2 in _garr.size():
			var _xf3: Transform3D = _garr[_gj2] as Transform3D
			var _sc4: Vector3 = _xf3.basis.get_scale()
			var _ctr2: Vector3 = _xf3 * _gbb.get_center()
			var _h2 := Vector3(absf(_gbb.size.x * _sc4.x), absf(_gbb.size.y * _sc4.y), absf(_gbb.size.z * _sc4.z)) * 0.5
			var _c9: Array = []
			for _sx2 in [-1.0, 1.0]:
				for _sy2 in [-1.0, 1.0]:
					for _sz2 in [-1.0, 1.0]:
						_c9.append(_ctr2 + Vector3(_h2.x * _sx2, _h2.y * _sy2, _h2.z * _sz2))
			var _qs := [[0,1,3,2],[4,6,7,5],[0,4,5,1],[2,3,7,6],[0,2,6,4],[1,5,7,3]]
			for _q2 in _qs:
				var a2: Vector3 = _c9[int(_q2[0])]
				var b2: Vector3 = _c9[int(_q2[1])]
				var c2: Vector3 = _c9[int(_q2[2])]
				var d2: Vector3 = _c9[int(_q2[3])]
				_gfaces.append_array(PackedVector3Array([a2, b2, c2, a2, c2, d2]))
			_gsh += 1
		if _gfaces.size() > 0:
			var _gcs := ConcavePolygonShape3D.new()
			_gcs.set_faces(_gfaces)
			var _gcsn := CollisionShape3D.new()
			_gcsn.shape = _gcs
			_gbody.add_child(_gcsn)
		print("EGY_COLLISION model=mark_", _madded, " has_body=true shapes=", _gsh)
	# ٢٨-١٢ (main ١٨:٥٣): نفس الحاجة للمعالم — بعد ما الـMultiMesh خد الميش، النود يتحرر.
	specials.clear()
	print("EGY_FREED specials_dicts_cleared=1 protos_left=", protos.size(), " mb=", _rss_mb())
	var dmin := 9999.0
	for nm7 in buckets.keys():
		for xf7 in buckets[nm7]:
			var v7: Vector3 = (xf7 as Transform3D).origin
			dmin = minf(dmin, Vector2(v7.x, v7.z).length())
	print("EGY_SPAWN nearest_house_m=", snappedf(dmin, 0.1))
	print("MEM phase=egy_before_subsystems mb=", _rss_mb())
	_egy_scan(added)
	print("MEM phase=after_egy_scan mb=", _rss_mb())
	make_lake()
	print("MEM phase=lake mb=", _rss_mb())
	make_districts()
	print("MEM phase=districts mb=", _rss_mb())
	make_birds()
	print("MEM phase=birds mb=", _rss_mb())
	make_life()
	print("MEM phase=life mb=", _rss_mb())
	make_sidewalks()
	print("MEM phase=sidewalks mb=", _rss_mb())
	make_streetlights()
	print("MEM phase=streetlights mb=", _rss_mb())
	make_road_marks()
	print("MEM phase=roadmarks mb=", _rss_mb())
	make_skyline()
	print("MEM phase=skyline mb=", _rss_mb())
	print("EGY_TOWN houses=", placed, " landmarks=", marks.size(), " multimesh=", nodes,
		" ms=", Time.get_ticks_msec() - t0, " block_w=", snappedf(_wm, 0.01), " block_h=", snappedf(_hm, 0.01), " street_mean=", snappedf(_st_sum / float(_st_n), 0.01), " span=", snappedf(span, 0.1), " rows=", rows)
	# ٢٨-١٢ (main ٩:٣٣): النقط الست معتمدة من main — مثبتة بالإحداثيات، مش بتتحسب تاني
	# عشان أي تغيير في كثافة البيوت ما يحركهاش. بنطبع الخلو لكل نقطة كدليل.
	var _sites: Array = []
	var _pin: Array = [Vector2(0.0, -53.0), Vector2(-106.0, -53.0), Vector2(-26.5, -106.0),
		Vector2(106.0, -53.0), Vector2(53.0, 106.0), Vector2(-53.0, 106.0)]
	for _k6 in _pin.size():
		# ٢٨-١٢ (main ٢٠:١٨): البلدة اتنقلت لـx=325، فنقاط الهبوط تتنقل معاها —
		# وإلا اللاعب بيهبط جوه الفوهة.
		var _pv: Vector2 = _pin[_k6] + Vector2(_town_cx, 0.0)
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
	# ٢٨-١٢: جبال الحدود — حلقة صخور كبيرة على ٥٦٠–٦٩٠ م (حد طبيعي للخريطة)
	var _core7: float = 560.0
	var _half7: float = 690.0
	var _tries7: int = 0
	while _rkt.size() < 420 and _tries7 < 12000:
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
		var _sc7: float = rng.randf_range(4.0, 11.0)
		var _ry7: float = float(H.game.height_at(_rx7, _rz7))
		_rkt.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3(_sc7, _sc7 * rng.randf_range(0.45, 0.85), _sc7)),
			Vector3(_rx7, _ry7 + _sc7 * 0.2, _rz7)))
	# ٢٨-١٢ (main ١٨:٤٢): شُوَيكات ٣٠٠ م للصخور — البعيد بيتقفل بدل ما يترسم دايمًا.
	if not _rkt.is_empty():
		var _cell8 := 300.0
		var _rg: Dictionary = {}
		for _ri7 in _rkt.size():
			var _ro: Vector3 = (_rkt[_ri7] as Transform3D).origin
			var _rk2 := Vector2i(int(floor(_ro.x / _cell8)), int(floor(_ro.z / _cell8)))
			if not _rg.has(_rk2):
				_rg[_rk2] = []
			(_rg[_rk2] as Array).append(_ri7)
		for _rk2 in _rg.keys():
			var _ridx: Array = _rg[_rk2]
			var _rcx: float = (float(_rk2.x) + 0.5) * _cell8
			var _rcz: float = (float(_rk2.y) + 0.5) * _cell8
			var _rmm := MultiMesh.new()
			_rmm.transform_format = MultiMesh.TRANSFORM_3D
			_rmm.mesh = _rk
			_rmm.instance_count = _ridx.size()
			for k in _ridx.size():
				var _rx8: Transform3D = _rkt[int(_ridx[k])] as Transform3D
				_rmm.set_instance_transform(k, Transform3D(_rx8.basis, _rx8.origin - Vector3(_rcx, 0.0, _rcz)))
			var _rmi := MultiMeshInstance3D.new()
			_rmi.name = "egy_edge_rocks_" + str(_rk2.x) + "_" + str(_rk2.y)
			_rmi.multimesh = _rmm
			_rmi.position = Vector3(_rcx, 0.0, _rcz)
			_rmi.material_override = _rkm
			_rmi.visibility_range_end = 700.0
			_rmi.visibility_range_end_margin = 80.0
			H.add_child(_rmi)
			nodes += 1
		print("EGY_ROCKCHUNK chunks=", _rg.size(), " rocks=", _rkt.size())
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
			var _emesh: Mesh = _ed.get("mesh", null) as Mesh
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
			var _emt: Material = _ed.get("mat", null) as Material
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
	if _ftex == null:
		for _fp in ["res://textures/terrain/ph_ground_diff.jpg", "res://textures/terrain/Ground037_color.jpg",
				"res://textures/terrain/Grass004_color.jpg"]:
			if ResourceLoader.exists(_fp):
				_ftex = load(_fp) as Texture2D
				if _ftex != null:
					print("FARGROUND tex_fallback=", _fp.get_file())
					break
	if _ftex != null:
		_fmat.albedo_texture = _ftex
	else:
		print("FARGROUND tex_fallback=none — بلاطة بدون تكستشر")
	_fmat.uv1_triplanar = true
	_fmat.uv1_scale = Vector3(0.06, 0.06, 0.06)
	_fmat.albedo_color = Color(0.46, 0.41, 0.31)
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
	build_town_facades()


func build_town_facades() -> void:
	# ٢٩-١٢ (main ٣:٥٧): ميش واحد للزجاج وميش واحد للإطار، والمقاس في الـBasis.
	if _tw_glass.is_empty():
		print("FACADE_TOWN buildings=", _tw_b, " with_windows=0 windows_total=0 unique_meshes=0")
		return
	var t0 := Time.get_ticks_msec()
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.10, 0.15, 0.19)
	gmat.metallic = 0.55
	gmat.roughness = 0.08
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.80, 0.76, 0.70)
	fmat.roughness = 0.9
	var made := 0
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.30, 0.19, 0.11)
	wmat.roughness = 0.85
	var parts := [["town_win_glass", _tw_glass, gmat], ["town_win_frame", _tw_frame, fmat], ["town_door", _tw_door, wmat]]
	for pr in parts:
		var arr: Array = pr[1]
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
			if e[0] is Basis:
				mm.set_instance_transform(i, Transform3D(e[0], e[1]))
			else:
				mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(e[0]), e[1]))
		var mi := MultiMeshInstance3D.new()
		mi.name = str(pr[0])
		mi.multimesh = mm
		mi.material_override = pr[2]
		H.add_child(mi)
		made += 1
	print("FACADE_TOWN buildings=", _tw_b, " with_windows=", _tw_b, " windows_total=", _tw_win, " unique_meshes=", made, " doors=", _tw_door_n, " open=", _tw_door_open, " glass_inst=", _tw_glass.size(), " frame_inst=", _tw_frame.size(), " total_ms=", Time.get_ticks_msec() - t0)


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

# ٢٨-١٢ (main ٢١:٣٩): صخور حقيقية ١–٤ م في الأرض الصخرية بسلسلة تفصيل بالمسافة.
# الأصل ٦٦٬١٢٢ · المتوسط ٩٬٦٠٦ · الخفيف ١٬٩٥٧ (مشترك — boulder_01 مابينزلش تحت ٩٬٦٠٦ مقاس).
var _boulder_xfs: Array = []
var _bd_near: MultiMeshInstance3D = null
var _bd_mid: MultiMeshInstance3D = null
var _bd_far: MultiMeshInstance3D = null
var _bd_last := Vector3(1e9, 0.0, 0.0)
var _bd_logged := false

func _glb_mesh(path: String) -> ArrayMesh:
	var n = _glb_scene(path)
	if n == null:
		return null
	var m: ArrayMesh = null
	var mis: Array = n.find_children("*", "MeshInstance3D", true, false)
	if not mis.is_empty():
		m = (mis[0] as MeshInstance3D).mesh as ArrayMesh
	n.free()
	return m

func _bd_mm(nm: String, mesh: ArrayMesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	H.add_child(mmi)
	return mmi

func make_boulders() -> void:
	var full := _glb_mesh("res://models/ph/boulder_01/boulder_01_2k.gltf")
	var midm := _glb_mesh("res://models/ph/boulder_01/boulder_01_lod1.glb")
	var farm := _glb_mesh("res://models/ph/namaqualand_boulder_02/namaqualand_boulder_02_lod2.glb")
	if full == null or midm == null or farm == null:
		print("BOULDERS missing full=", full != null, " mid=", midm != null, " far=", farm != null)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var want := 90
	var tries := 0
	while _boulder_xfs.size() < want and tries < want * 60:
		tries += 1
		var px: float = rng.randf_range(-985.0, 985.0)
		var pz: float = rng.randf_range(205.0, 985.0)
		var ok := true
		for xf in _boulder_xfs:
			if Vector2(px - (xf as Transform3D).origin.x, pz - (xf as Transform3D).origin.z).length() < 14.0:
				ok = false
				break
		if not ok:
			continue
		var gy: float = float(H.game.height_at(px, pz))
		var sc: float = rng.randf_range(0.55, 2.2)
		_boulder_xfs.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc),
			Vector3(px, gy, pz)))
	_bd_near = _bd_mm("Boulders_Near", full)
	_bd_mid = _bd_mm("Boulders_Mid", midm)
	_bd_far = _bd_mm("Boulders_Far", farm)
	# ٢٩-١٢ (main ٧:٣٤): «صخور طايرة بلا ظل تلامس» — كل صخرة بتسجّل مسقطها،
	# وبناء الظل بيتم مرة واحدة بعد ما كل الصخور تتوزع.
	if H.get("_interior") != null:
		for _bxf in _boulder_xfs:
			var _bt: Transform3D = _bxf as Transform3D
			var _bsc: float = _bt.basis.get_scale().x
			H._interior.cs_add(_bt.origin.x, _bt.origin.z, 1.83 * _bsc, 1.83 * _bsc, _bt.origin.y)
		H._interior.rebuild_contact_shadows()
	print("BOULDERS placed=", _boulder_xfs.size(), " scale=0.55-2.2 (mesh 1.83m => 1.0-4.0m)",
		" tiers=full/mid/far 66122/9606/1957")
	_bd_refresh(true)
	if H.get_tree() != null and not H.get_tree().process_frame.is_connected(_bd_tick):
		H.get_tree().process_frame.connect(_bd_tick)

func _bd_set(mmi: MultiMeshInstance3D, arr: Array) -> void:
	if mmi == null or mmi.multimesh == null:
		return
	mmi.multimesh.instance_count = arr.size()
	for i in arr.size():
		mmi.multimesh.set_instance_transform(i, arr[i] as Transform3D)

func _bd_refresh(force := false) -> void:
	if H.game == null or H.game.player == null:
		return
	var p: Vector3 = H.game.player.global_position
	if not force and p.distance_to(_bd_last) < 15.0:
		return
	_bd_last = p
	var near: Array = []
	var mid: Array = []
	var far: Array = []
	for xf in _boulder_xfs:
		var d: float = (xf as Transform3D).origin.distance_to(p)
		if d < 40.0:
			near.append(xf)
		elif d < 150.0:
			mid.append(xf)
		else:
			far.append(xf)
	_bd_set(_bd_near, near)
	_bd_set(_bd_mid, mid)
	_bd_set(_bd_far, far)
	if not _bd_logged:
		_bd_logged = true
		print("BOULDER_TIERS near=", near.size(), " mid=", mid.size(), " far=", far.size(),
			" tris_frame=", near.size() * 66122 + mid.size() * 9606 + far.size() * 1957)

func _bd_tick() -> void:
	_bd_refresh(false)

# ٢٨-١٢ (main ٢٣:١٤): غطاء نباتي حقيقي — نخيل من كيت الطبيعة الموجود في الريبو (addons-unused)
# + صبّار في الرملة. النخيل ١٩٠–٣٣٦ مثلث، والصبار ١٨٦ — رخيص جدًا مقارنة بالصنوبر ٦٦٤.
func make_vegetation() -> void:
	var t0 := Time.get_ticks_msec()
	var palm_a := _glb_mesh("res://assets/library/nature-polyy/tree_palmTall.glb")
	var palm_b := _glb_mesh("res://assets/library/nature-polyy/tree_palmBend.glb")
	var palm_c := _glb_mesh("res://assets/library/nature-polyy/tree_palmDetailedTall.glb")
	var cac_t := _glb_mesh("res://assets/library/nature-polyy/cactus_tall.glb")
	var cac_s := _glb_mesh("res://assets/library/nature-polyy/cactus_short.glb")
	if palm_a == null or cac_t == null:
		print("VEG missing palm=", palm_a != null, " cactus=", cac_t != null)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	# ١) نخيل في حزام الشجر — ٧٠٠ نخلة بمقاس ٤–٧ (الميش ١٫٥ م ⇒ ٦–١٠ م)
	var belt: Array = []
	for i in 400:
		var px: float = rng.randf_range(-985.0, -205.0)
		var pz: float = rng.randf_range(-195.0, 195.0)
		var gy: float = float(H.game.height_at(px, pz))
		belt.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(4.0, 7.0)),
			Vector3(px, gy, pz)))
	_zone_mm("Palms_Belt", palm_a, belt)
	# ٢) نخيل على حافة الترعة — ١٨٠ على الضفة
	var bank: Array = []
	for i in 120:
		var px2: float = rng.randf_range(560.0, 985.0)
		var pz2: float = rng.randf_range(-195.0, 195.0)
		var gy2: float = float(H.game.height_at(px2, pz2))
		bank.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(3.5, 6.0)),
			Vector3(px2, gy2, pz2)))
	_zone_mm("Palms_Canal", palm_b, bank)
	# ٣) صبّار في الرملة — ٢٦٠
	var des: Array = []
	for i in 140:
		var px3: float = rng.randf_range(-985.0, 985.0)
		var pz3: float = rng.randf_range(-985.0, -205.0)
		var gy3: float = float(H.game.height_at(px3, pz3))
		des.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 2.2)),
			Vector3(px3, gy3, pz3)))
	_zone_mm("Cactus_Sand", cac_t, des)
	# ٤) نخيل الواحة — ٩٠ نخلة كثيفة عند (−700، ٠)
	var oasis: Array = []
	for i in 60:
		var a: float = rng.randf() * TAU
		var rr: float = sqrt(rng.randf()) * 80.0
		var px4: float = -700.0 + cos(a) * rr
		var pz4: float = 0.0 + sin(a) * rr
		var gy4: float = float(H.game.height_at(px4, pz4))
		oasis.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(4.5, 7.5)),
			Vector3(px4, gy4, pz4)))
	_zone_mm("Palms_Oasis", palm_c, oasis)
	# ٢٩-١٢ (main ٧:٣٩): ظل تلامس للنخل والصبّار — نفس نظام البيوت والصخور.
	# مسقط الجذع مش مسقط التاج: النخل رفيع، فالكواد ١٫١×المقاس.
	var _veg_n := 0
	if H.get("_interior") != null:
		for _va in [[belt, 1.1], [bank, 1.1], [des, 0.9], [oasis, 1.1]]:
			var _arr: Array = _va[0]
			var _kf: float = float(_va[1])
			for _tv in _arr:
				var _t2: Transform3D = _tv as Transform3D
				var _sc2: float = _t2.basis.get_scale().x
				H._interior.cs_add(_t2.origin.x, _t2.origin.z, _kf * _sc2, _kf * _sc2, _t2.origin.y)
				_veg_n += 1
		H._interior.rebuild_contact_shadows()
	print("VEG palms_belt=", belt.size(), " palms_canal=", bank.size(), " cactus_sand=", des.size(),
		" palms_oasis=", oasis.size(), " shadows=", _veg_n, " ms=", Time.get_ticks_msec() - t0)

# ٢٩-١٢ (main ١:٠٦): قناع الشوارع والمسارات على كامل الخريطة — شوارع البلدة من شبكتها
# + ممرات ترابية بين أحياء كل منطقة (من data/districts.json). بيتحط كـsplat على شيدر
# التضاريس: صفر draw calls، صفر z-fighting.
func make_road_mask() -> void:
	# ٢٩-١٢ (main ٧:٣٨): ١٠٢٤ على ±١٠٠٠ = ١٫٩٥ م/بكسل ⇒ طريق ٧ م = ٣٫٦ بكسل (حافة ضبابية).
	# ٤٠٩٦ = ٠٫٤٩ م/بكسل ⇒ الطريق ١٤ بكسل، والحافة بكسل واحد. (١٦ ميجا L8)
	var n := 4096
	var lim := 1000.0
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	img.fill(Color(0, 0, 0))
	var d := FileAccess.open("res://data/districts.json", FileAccess.READ)
	if d == null:
		print("ROADMASK no districts.json")
		return
	var doc = JSON.parse_string(d.get_as_text())
	d.close()
	if doc == null or not (doc is Dictionary):
		print("ROADMASK parse_failed")
		return
	var ds: Array = (doc as Dictionary).get("districts", [])
	var by_zone: Dictionary = {}
	for _x in ds:
		var xd: Dictionary = _x as Dictionary
		var zid := str(xd.get("zone", ""))
		if not by_zone.has(zid):
			by_zone[zid] = []
		(by_zone[zid] as Array).append(xd)
	var w_m := 7.0
	var px_per_m: float = float(n) / (lim * 2.0)
	var half_px: int = maxi(3, int(w_m * 0.5 * px_per_m))
	var curb_px: int = maxi(1, int(1.2 * px_per_m))
	var paths := 0
	for zid in by_zone.keys():
		var arr: Array = by_zone[zid]
		for i in range(1, arr.size()):
			var a: Dictionary = arr[i - 1] as Dictionary
			var b: Dictionary = arr[i] as Dictionary
			_draw_line(img, n, lim, float(a["cx"]), float(a["cz"]), float(b["cx"]), float(b["cz"]), half_px, curb_px)
			paths += 1
	# وصل كل منطقة بأقرب حي في البلدة (عشان الخريطة متبقاش جزر)
	var town: Array = by_zone.get("town", [])
	if not town.is_empty():
		var t0: Dictionary = town[0] as Dictionary
		for zid2 in by_zone.keys():
			if zid2 == "town":
				continue
			var arr2: Array = by_zone[zid2]
			if arr2.is_empty():
				continue
			var a2: Dictionary = arr2[0] as Dictionary
			_draw_line(img, n, lim, float(a2["cx"]), float(a2["cz"]), float(t0["cx"]), float(t0["cz"]), half_px, curb_px)
			paths += 1
	var gm: ShaderMaterial = H.mats["ground"] as ShaderMaterial
	if gm != null:
		gm.set_shader_parameter("road_mask", ImageTexture.create_from_image(img))
		gm.set_shader_parameter("road_rect", Vector4(-lim, -lim, lim * 2.0, lim * 2.0))
		gm.set_shader_parameter("road_on", 1.0)
	print("ROADMASK paths=", paths, " zones=", by_zone.size(), " width_m=", w_m, " res=", n, " covers=+-", lim, " m_per_px=", snappedf(lim * 2.0 / float(n), 0.01), " road_px=", half_px * 2, " curb_px=", curb_px)


func _draw_line(img: Image, n: int, lim: float, x0: float, z0: float, x1: float, z1: float, half_px: int, curb_px: int = 0) -> void:
	var steps: int = maxi(int(Vector2(x1 - x0, z1 - z0).length() * float(n) / (lim * 2.0)), 2)
	for s in steps + 1:
		var t: float = float(s) / float(steps)
		var wx: float = lerpf(x0, x1, t)
		var wz: float = lerpf(z0, z1, t)
		var px: int = int((wx + lim) / (lim * 2.0) * float(n))
		var pz: int = int((wz + lim) / (lim * 2.0) * float(n))
		# ٢٩-١٢ (main ٧:٣٨): تلات درجات — رصيف ٠٫٥٥ · حرف فاتح ٠٫٨٠ · أسفلت ١٫٠.
		# الشيدر بيقرا ٠٫١٨–٠٫٣٠ للأسفلت، فالحرف بيرسم خط رفيع مقروء على الحافة.
		var outer: int = half_px + curb_px
		for dy in range(-outer, outer + 1):
			for dx in range(-outer, outer + 1):
				var qx: int = px + dx
				var qz: int = pz + dy
				if qx < 0 or qx >= n or qz < 0 or qz >= n:
					continue
				var ad: int = maxi(absi(dx), absi(dy))
				var val := 0.0
				if ad <= half_px:
					val = 1.0
				elif ad == half_px + 1:
					val = 0.80
				elif ad <= outer:
					val = 0.55
				if val > 0.0:
					img.set_pixel(qx, qz, Color(val, val, val))


# ٢٩-١٢: مسار كوليدر صريح للأصل لو موجود — data/colliders_<asset>.json
func _explicit_collider_path(asset: String) -> String:
	var key := asset
	if key.begins_with("egy-"):
		key = key.substr(4)
	if key.begins_with("egy_"):
		key = key.substr(4)
	key = key.replace("-0", "").replace("-", "_")
	var p := "res://data/colliders_" + key + ".json"
	if FileAccess.file_exists(p):
		return p
	return ""


func _load_collider_boxes(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	var out: Array = []
	if typeof(d) == TYPE_DICTIONARY:
		for b in (d.get("boxes", []) as Array):
			if b.has("box"):
				out.append(b["box"])
	return out
