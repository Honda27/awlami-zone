extends RefCounted
# ============================================================================
# وحدة water — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H` — مفيش نسخة تانية من الحالة.
# ============================================================================
var H = null


func _init(host) -> void:
	H = host


func make_water():
	var sh = load("res://scripts/zone_water.gdshader")
	if sh == null:
		print("WATER shader_missing")
		return
	# 24-12 (قرار main، بند ١٤٣): بحيرة واحدة مصمّمة — حوض محفور في التضاريس،
	# والماء جوّه الحوض بس على −١٫٢. بره الحوض التضاريس أدنى نقطة −٠٫٤٦ ⇒ صفر نقطة تحت الماء.
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(H.LAKE_R * 2.0 + 1.0, H.LAKE_R * 2.0 + 1.0)
	pm.subdivide_width = 32
	pm.subdivide_depth = 32
	plane.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("deep_color", Color(0.016, 0.105, 0.20, 1.0))
	mat.set_shader_parameter("shallow_color", Color(0.10, 0.34, 0.42, 1.0))
	mat.set_shader_parameter("surface_alpha", 0.93)
	plane.material_override = mat
	plane.position = Vector3(H.LAKE_CENTER.x, H.LAKE_WATER_Y, H.LAKE_CENTER.z)
	plane.name = "WaterSurface"
	H.add_child(plane)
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
