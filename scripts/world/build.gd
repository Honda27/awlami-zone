extends RefCounted
# وحدة التجميع — بناء العالم بالترتيب (تفكيك 26-12، معيار مهند #2).
# المسؤولية: ترتيب نداءات الوحدات فقط. مفيش منطق هنا.
const NatureMod = preload("res://scripts/world/nature.gd")
const GrassMod = preload("res://scripts/world/grass.gd")
const MaterialsMod = preload("res://scripts/world/materials.gd")
const SceneryMod = preload("res://scripts/world/scenery.gd")
const ZonemapMod = preload("res://scripts/world/zonemap.gd")
const TerrainMod = preload("res://scripts/world/terrain.gd")
const WaterMod = preload("res://scripts/world/water.gd")
const LootMod = preload("res://scripts/world/loot.gd")
const RoadsMod = preload("res://scripts/world/roads.gd")
const CityMod = preload("res://scripts/world/city.gd")
const InteriorMod = preload("res://scripts/world/interior.gd")
var H = null


func _init(host) -> void:
	H = host



var max_step_ms := 0
var _spread_batches := 0


# 26-12 (main ٨:٠٢): العالم كان بيتبني كله في فريم واحد — ٥٤٦٠ م ث مقفولة.
# كل مرحلة بقت بتقف بعدها فريم كامل، والفريم الواحد مش بيعدي مرحلة واحدة.
func _step(step_name: String, fn: Callable) -> void:
	var t := Time.get_ticks_msec()
	await fn.call()
	var took := Time.get_ticks_msec() - t
	if took > max_step_ms:
		max_step_ms = took
	print("BUILD step=", step_name, " ms=", took, " at=", Time.get_ticks_msec())
	# 26-12 (main ٨:١٢): فريم بين كل خطوة بيزوّد الإجمالي (كل فريم على الجهاز ~١٥٠ مللي).
	# بنقف فريم بس لما الخطوة نفسها عدّت ٣٠ مللي — الباقي بيكمل في نفس الفريم.
	if took > 30:
		_spread_batches += 1
		await H.game.get_tree().process_frame


func run(g):
	H._nature = H.NatureMod.new(H)
	H._grass = H.GrassMod.new(H)
	H._materials = H.MaterialsMod.new(H)
	H._scenery = H.SceneryMod.new(H)
	H._zonemap = H.ZonemapMod.new(H)
	H._terrain = H.TerrainMod.new(H)
	H._water = H.WaterMod.new(H)
	H._loot = H.LootMod.new(H)
	H._roads = H.RoadsMod.new(H)
	H._city = H.CityMod.new(H)
	H._interior = InteriorMod.new(H)
	var _bt0 := Time.get_ticks_msec()
	H.game = g
	H.pick_map_variant()
	if OS.get_cmdline_user_args().has("--miniworld"):
		H.world_density = 0.3
	print("WORLD_DENSITY=", H.world_density, " miniworld=", OS.get_cmdline_user_args().has("--miniworld"))
	await _step("make_materials", H._materials.make_materials)
	H.game.mats = H.mats
	await _step("make_terrain", H._terrain.make_terrain)
	await _step("make_streets", H._roads.make_streets)
	await _step("build_road_grid", H._roads.build_road_grid)
	await _step("make_city", H._city.make_city)
	await _step("make_zone_map", H._zonemap.make_zone_map)
	await _step("make_horizon", H._scenery.make_horizon)
	await _step("far_mountains", H._scenery.make_far_mountains)
	# 24-12: مع --housemodels بنبني البيوت كمان حتى لو البلدة اتحملت (عشان نشوف مبانٍ حقيقية).
	if not H.zone_map_ok or OS.get_cmdline_user_args().has("--housemodels"):
		await _step("make_houses", H._city.make_houses)
	if OS.get_cmdline_user_args().has("--housemodels"):
		await _step("make_street_buildings", H._city.make_street_buildings)
	await _step("city_facades", _city_facades)
	await _step("make_water", H._water.make_water)
	await _step("make_borders", H._scenery.make_borders)
	# 28-12 (main): دوال الصحرا كانت مكتوبة في scenery.gd بس **محدش بينادي عليها**،
	# فالأرض فضلت نجيل أخضر في اللايف. النداء هنا هو اللي بيخليها تشتغل.
	await _step("desert_relief", H._scenery.make_desert_relief)
	await _step("ground_tune", H._scenery.tune_ground)
	await _step("palms", H._scenery.make_palms)
	await _step("minarets", H._scenery.make_minarets)
	await _step("balconies", H._scenery.make_balconies)
	await _step("city_tint", H._scenery.make_city_tint)
	await _step("facade_details", H._scenery.make_facade_details)
	await _step("foreground_props", H._scenery.make_foreground_props)
	await _step("make_outfits", H._scenery.make_outfits)
	await _step("make_trees", H._nature.make_trees)
	# ٢٧-١٢ (main ٨:٣٤): بروكسي ظل الشجر ميش زيادة — الشجر نفسه بيـcast shadow.
	# القياس: ٥٥ نداء و٥٠٦٬٣٧٨ مثلث (DRAWS shadow_on مقابل no_proxy).
	pass
	await _step("make_near_trees", H._nature.make_near_trees)
	await _step("make_rocks", H._nature.make_rocks)
	await _step("block_green", H._nature.make_block_green)
	await _step("outskirts", H._nature.make_outskirts)
	# 27-12 (main ٣:٤٣): بقع الأرض اتجربت بشكلين — صغيرة بتبان كونفيتي من ٤٠٠ م،
	# وكبيرة بتبان ألواح صفرا فوق المباني. شلتها من البناء لحد ما نلاقي حل صح.
	# await _step("ground_patches", H._nature.make_ground_patches)
	await _step("place_ph_models", H._scenery.place_ph_models)
	await _step("demo_house", H._interior.make_demo_house)
	await _step("sketchfab_buildings", H._interior.place_sketchfab_buildings)
	if OS.get_cmdline_user_args().has("--tplhouses"):
		await _step("template_houses", H._interior.make_template_houses)
	await _step("make_grass", H._grass.make_grass)
	await _step("paint_nature", H._nature.paint_nature)
	await _step("chunk_nature", H._nature.chunk_multimeshes)
	H._grass.make_grass_near()
	H._loot.make_loot_renderers()
	print("WORLD_BUILD ms=", Time.get_ticks_msec() - _bt0, " density=", H.world_density, " trees=", H.tree_spots.size(), " houses_spots=", H.game.house_spots.size(), " grass_far=", H.grass_count, " grass_near=", H.near_grass_count)
	H.map_report()
	H.terrain_report()
	H.loot_model_report()
	# 28-12 (main): ليستة ميشات حول نقطة السبان — رن headless بدون رندر (مفيش ذاكرة كارت).
	if OS.get_cmdline_user_args().has("--nearmesh"):
		var _ref: Vector3 = H.game.player.global_position if H.game.player != null else Vector3.ZERO
		if H.game.player == null and H.zone_landing_sites.size() > 0:
			_ref = H.zone_landing_sites[0].get("world", Vector3.ZERO)
		if H.game.player == null and H.zone_landing_sites.size() > 0:
			_ref = H.zone_landing_sites[0].get("world", Vector3.ZERO)
		var _list: Array = []
		var _total := 0
		var _tris := 0
		for _mi in H.get_tree().get_root().find_children("*", "MeshInstance3D", true, false):
			var _m := _mi as MeshInstance3D
			if _m == null or _m.mesh == null:
				continue
			_total += 1
			if _m.mesh.get_surface_count() > 0:
				var _a := _m.mesh.surface_get_arrays(0)
				if _a.size() > 0 and _a[Mesh.ARRAY_VERTEX] != null:
					_tris += int(_a[Mesh.ARRAY_VERTEX].size()) / 3
			var _d: float = _m.global_position.distance_to(_ref)
			if _d > 25.0:
				continue
			var _ab: AABB = _m.mesh.get_aabb()
			_list.append([_ab.size.x * _ab.size.y * _ab.size.z, _d, _m, _ab])
		_list.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
		print("NEARMESH ref=", _ref, " total_meshes=", _total, " total_tris=", _tris, " within25m=", _list.size())
		for _e in _list.slice(0, 30):
			var _m2: MeshInstance3D = _e[2]
			var _ab2: AABB = _e[3]
			var _info := ""
			for _si in mini(_m2.mesh.get_surface_count(), 3):
				var _mat = _m2.material_override
				if _mat == null:
					_mat = _m2.mesh.surface_get_material(_si)
				if _mat is BaseMaterial3D:
					var _b := _mat as BaseMaterial3D
					_info += "[s%d alb=%s tex=%s] " % [_si, str(_b.albedo_color), _b.albedo_texture != null]
				elif _mat is ShaderMaterial:
					var _sm := _mat as ShaderMaterial
					var _pn: Array = []
					for _p in _sm.shader.get_shader_uniform_list() if _sm.shader != null else []:
						_pn.append(String(_p.get("name", "?")))
					_info += "[s%d shader=%s params=%s] " % [_si, (_sm.shader.resource_path if _sm.shader != null else "null"), str(_pn.slice(0, 12))]
				else:
					_info += "[s%d mat=%s] " % [_si, ("null" if _mat == null else _mat.get_class())]
			print("NEARMESH ", _m2.get_path(), " aabb=", _ab2.size, " area=", snappedf(_e[0], 1.0), " d=", snappedf(_e[1], 0.1),
				" surf=", _m2.mesh.get_surface_count(), " shadow=", _m2.cast_shadow, " ", _info)
		print("NEARMESH done")
		if not OS.get_cmdline_user_args().has("--shots3"):
			H.game.get_tree().quit()
	H.name_unnamed_nodes()
	H.merge_unnamed_statics()
	H.hide_probe()
	H.dedupe_materials()
	H.mem_report()
	H.map_shot()
	H.build_surface_grid()
	H._draw_report_later()
	await H.game.get_tree().process_frame
	await H.game.get_tree().process_frame
	print("BUILD_SPREAD batches=", _spread_batches, " max_frame_ms=", max_step_ms, " total_ms=", Time.get_ticks_msec() - _bt0)
	print("BUILD max_step_ms=", max_step_ms,
		" draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))

	# 24-12: قياس مباشر لأرقام الرسم بعد بناء العالم (بدل انتظار 60 ثانية بروب)
	# بنأجلها ٣ ثواني عشان تكون بعد أول فريم مرسوم مش وقت التحميل
	H.get_tree().create_timer(3.0).timeout.connect(func():
		print("PERFDIRECT draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" primitives=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			" objects=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
		# جرد الميشات المرئية بالفئة (أول كلمة في الاسم) — عشان نعرف مين بيعمل النداءات
		var _cats := {}
		for _mi in H.get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var _m2 := _mi as MeshInstance3D
			if _m2 == null or _m2.mesh == null or not _m2.is_visible_in_tree():
				continue
			var _nm := String(_m2.name).to_lower()
			var _cat := _nm.split("_")[0].split("-")[0]
			_cats[_cat] = int(_cats.get(_cat, 0)) + 1
		var _ks := _cats.keys()
		_ks.sort_custom(func(a, b): return int(_cats[a]) > int(_cats[b]))
		var _out := ""
		for _i3 in mini(12, _ks.size()):
			_out += "%s=%d " % [_ks[_i3], int(_cats[_ks[_i3]])]
		print("MESHCATS visible=", _cats.values().reduce(func(a,b): return a+b, 0), " ", _out))


# 28-12 (مهند): «المباني كلها بيضاء فاضية». مباني الشوارع بتترسم كـMultiMesh وكل
# مجموعة بتاخد material_override من wall_mat/roof_mat اللي مفيهمش أي تكستشر،
# فبتطلع مكعبات بيضا. بنركّب عليها واجهة city.make_facade_mat (خرسانة + شبابيك)
# على نفس المجموعات — نفس المادة اللي المباني المفردة بتستخدمها.
func _city_facades() -> void:
	if H._city == null:
		return
	var n := 0
	var names := []
	for mmi in H.find_children("*", "MultiMeshInstance3D", true, false):
		var nm := String(mmi.name)
		var low := nm.to_lower()
		var looks_building := low.contains("wall") or low.contains("bld") or low.contains("build") \
			or low.contains("roof") or low.contains("house") or low.contains("block") or low.contains("city")
		if not looks_building:
			continue
		names.append(nm)
		(mmi as MultiMeshInstance3D).material_override = H._city.make_facade_mat(n % 3)
		n += 1
	print("CITY_FACADE sets=", n, " names=", names)
