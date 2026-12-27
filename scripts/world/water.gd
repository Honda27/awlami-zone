extends RefCounted
# ============================================================================
# وحدة water — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H` — مفيش نسخة تانية من الحالة.
# ============================================================================
var H = null


func _init(host) -> void:
	H = host


func _lake_radius(a: float) -> float:
	# 27-12 (main ٠٤:٢٠): حافة عضوية — ٣ موجات بأطوال مختلفة، مش دايرة ولا خط مستقيم.
	return H.LAKE_R * (0.78
		+ 0.10 * sin(a * 3.0 + 1.7)
		+ 0.07 * sin(a * 5.0 + 0.4)
		+ 0.05 * sin(a * 8.0 + 2.9))


func make_water():
	var sh = load("res://scripts/zone_water.gdshader")
	if sh == null:
		print("WATER shader_missing")
		return
	# 24-12 (قرار main، بند ١٤٣): بحيرة واحدة مصمّمة — حوض محفور في التضاريس،
	# والماء جوّه الحوض بس على −١٫٢. بره الحوض التضاريس أدنى نقطة −٠٫٤٦ ⇒ صفر نقطة تحت الماء.
	# 27-12 (main ٠٤:٢٠): بدل PlaneMesh مربع (كان بيبان قرص مسطح بأطراف مستقيمة)
	# ميش دائري بحافة متعرّجة، وUV.x = نسبة نصف القطر عشان العمق واللون والرغوة.
	var rings := 16
	var segs := 112
	var verts: Array = []
	var uvs: Array = []
	for ri in rings + 1:
		var t: float = float(ri) / float(rings)
		for si in segs + 1:
			var a: float = TAU * float(si) / float(segs)
			var r: float = _lake_radius(a) * t
			verts.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
			uvs.append(Vector2(t, float(si) / float(segs)))
	var nrm: Array = []
	for _vi in verts.size():
		nrm.append(Vector3.UP)
	var idx: Array = []
	for ri in rings:
		for si in segs:
			var i0: int = ri * (segs + 1) + si
			var i1: int = i0 + 1
			var i2: int = i0 + (segs + 1)
			var i3: int = i2 + 1
			idx.append_array([i0, i2, i1, i1, i2, i3])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array(verts)
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array(uvs)
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(nrm)
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array(idx)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var plane := MeshInstance3D.new()
	plane.mesh = am
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("deep_color", Color(0.010, 0.055, 0.105, 1.0))
	mat.set_shader_parameter("shallow_color", Color(0.045, 0.175, 0.205, 1.0))
	mat.set_shader_parameter("surface_alpha", 0.97)
	plane.material_override = mat
	plane.position = Vector3(H.LAKE_CENTER.x, H.LAKE_WATER_Y, H.LAKE_CENTER.z)
	plane.name = "WaterSurface"
	H.add_child(plane)
	# شاطئ: حلقة رمل مبلول غامق حوالين الحافة، ماشية على ارتفاع الأرض — بتخلي الماء
	# يدخل في الأرض بدل ما يبان ملزوق عليها.
	var sst := SurfaceTool.new()
	sst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shore_out := 1.16
	var wx0: float = H.LAKE_CENTER.x
	var wz0: float = H.LAKE_CENTER.z
	for si in segs:
		var a0: float = TAU * float(si) / float(segs)
		var a1: float = TAU * float(si + 1) / float(segs)
		var quad: Array = []
		for a2 in [a0, a1]:
			var r_in: float = _lake_radius(a2) * 0.985
			var r_out: float = _lake_radius(a2) * shore_out
			var pin := Vector2(cos(a2) * r_in, sin(a2) * r_in)
			var pout := Vector2(cos(a2) * r_out, sin(a2) * r_out)
			var y_in: float = maxf(H.LAKE_WATER_Y + 0.01, H._terrain.ground_h(wx0 + pin.x, wz0 + pin.y) + 0.03)
			var y_out: float = H._terrain.ground_h(wx0 + pout.x, wz0 + pout.y) + 0.03
			quad.append([Vector3(pin.x, y_in, pin.y), Vector3(pout.x, y_out, pout.y)])
		var v0: Vector3 = (quad[0] as Array)[0]
		var v1: Vector3 = (quad[0] as Array)[1]
		var v2: Vector3 = (quad[1] as Array)[0]
		var v3: Vector3 = (quad[1] as Array)[1]
		for vv in [v0, v1, v2, v2, v1, v3]:
			sst.set_normal(Vector3.UP)
			sst.add_vertex(vv)
	var shore := sst.commit()
	if shore != null:
		var smi := MeshInstance3D.new()
		smi.name = "LakeShore"
		smi.mesh = shore
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.24, 0.215, 0.165)
		smat.roughness = 0.95
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		smi.material_override = smat
		smi.position = Vector3(H.LAKE_CENTER.x, 0.0, H.LAKE_CENTER.z)
		H.add_child(smi)
	print("LAKE_MESH rings=", rings, " segs=", segs, " organic=1 shore_ring=1")
	# قياسات الحوض: أقصى عمق · مساحة الحوض · نقاط الأرض تحت الماء جوه/بره
	var deepest := 1e9
	var basin_cells := 0
	var cell := 1.0
	var inside_below := 0
	var outside_below := 0
	var grid_n := 100
	for i in grid_n:
		for j in grid_n:
			var x: float = H.LAKE_CENTER.x - H.LAKE_R + (float(i) / float(grid_n - 1)) * 2.0 * H.LAKE_R
			var z: float = H.LAKE_CENTER.z - H.LAKE_R + (float(j) / float(grid_n - 1)) * 2.0 * H.LAKE_R
			var h: float = H._terrain.ground_h(x, z)
			deepest = minf(deepest, h)
			if h < H.LAKE_WATER_Y:
				inside_below += 1
	for i in 300:
		for j in 300:
			var x2: float = -H.HALF + (float(i) / 299.0) * 2.0 * H.HALF
			var z2: float = -H.HALF + (float(j) / 299.0) * 2.0 * H.HALF
			if Vector2(x2 - H.LAKE_CENTER.x, z2 - H.LAKE_CENTER.z).length() < H.LAKE_R:
				continue
			if H._terrain.ground_h(x2, z2) < H.LAKE_WATER_Y:
				outside_below += 1
	var cell_a: float = (2.0 * H.LAKE_R / float(grid_n - 1)) * (2.0 * H.LAKE_R / float(grid_n - 1))
	print("LAKE center=", H.LAKE_CENTER, " r=", H.LAKE_R, " water_y=", H.LAKE_WATER_Y, " terrain_at_center=", snappedf(H.game.height_at(H.LAKE_CENTER.x, H.LAKE_CENTER.z), 0.01))
	print("LAKE deepest_y=", snappedf(deepest, 0.01), " max_depth_m=", snappedf(H.LAKE_WATER_Y - deepest, 0.01), " area_m2=", snappedf(float(inside_below) * cell_a, 1.0), " cells_below=", inside_below, " outside_below_90000=", outside_below)
	var n_samples := 1000
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var mn := 1e9
	var mx := -1e9
	var acc := 0.0
	var below8 := 0
	for i in n_samples:
		var x: float = rng.randf_range(-220.0, 220.0)
		var z: float = rng.randf_range(-220.0, 220.0)
		var h: float = H._terrain.ground_h(x, z)
		mn = minf(mn, h)
		mx = maxf(mx, h)
		acc += h
		if h < 8.0:
			below8 += 1
	var mean: float = acc / float(n_samples)
	var wl: float = H.LAKE_WATER_Y
	var below_new := 0
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 2024
	for i in n_samples:
		var x3: float = rng2.randf_range(-H.HALF, H.HALF)
		var z3: float = rng2.randf_range(-H.HALF, H.HALF)
		if H._terrain.ground_h(x3, z3) < wl:
			below_new += 1
	print("WATER samples=", n_samples, " min=", snappedf(mn, 0.01), " max=", snappedf(mx, 0.01), " mean=", snappedf(mean, 0.01), " below_8.0=", below8, " lake_level=", snappedf(wl, 0.01), " below_lake=", below_new)


# ===== حدود منطقة اللعب (بند ١٤٤): حاجز فيزيائي غير مرئي على نصف قطر ٢٢٠ م =====
