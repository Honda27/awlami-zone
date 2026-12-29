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
# ٢٨-١٢ (main ١٨:٤٩): الرام هي اللي بتقتل الرن (الاستوديو: موت عند ١٤–١٧ ث جوه بناء البلدة).
# كل خطوة بقت تطبع ذروة الرام بعدها، و--preview بيبني أقل عدد خطوات يكفي للقطة.
# شرط التشغيل: --rsspost بس. بيطبع الرام بين خطوات آخر البناء.
func _rss_step(tag: String) -> void:
	if OS.get_cmdline_user_args().has("--rsspost"):
		print("RSS_STEP ", tag, " rss_mb=", rss_mb(), " at=", Time.get_ticks_msec())


func rss_mb() -> int:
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


func _preview_skip(step_name: String) -> bool:
	if not OS.get_cmdline_user_args().has("--preview"):
		return false
	var keep: Array = ["make_materials", "tune_ground", "make_terrain", "make_streets",
		"build_road_grid", "egypt_town", "street_props", "make_horizon", "make_water", "make_borders"]
	return not keep.has(step_name)


func _step(step_name: String, fn: Callable) -> void:
	if _preview_skip(step_name):
		print("BUILD skip=", step_name, " rss_mb=", rss_mb(), " reason=preview")
		return
	var rss0 := rss_mb()
	var t := Time.get_ticks_msec()
	await fn.call()
	var took := Time.get_ticks_msec() - t
	if took > max_step_ms:
		max_step_ms = took
	print("BUILD step=", step_name, " ms=", took, " rss_mb=", rss_mb(), " drss_mb=", rss_mb() - rss0, " at=", Time.get_ticks_msec())
	# 26-12 (main ٨:١٢): فريم بين كل خطوة بيزوّد الإجمالي (كل فريم على الجهاز ~١٥٠ مللي).
	# بنقف فريم بس لما الخطوة نفسها عدّت ٣٠ مللي — الباقي بيكمل في نفس الفريم.
	if took > 30:
		_spread_batches += 1
		await H.game.get_tree().process_frame


func _mesh_tris(m: Mesh) -> int:
	if m == null:
		return 0
	var t := 0
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		if arr.is_empty():
			continue
		var ia = arr[Mesh.ARRAY_INDEX]
		if ia != null:
			t += (ia as PackedInt32Array).size() / 3
		else:
			var va = arr[Mesh.ARRAY_VERTEX]
			if va != null:
				t += (va as PackedVector3Array).size() / 3
	return t


func _tri_budget() -> void:
	var cache: Dictionary = {}
	var rows: Array = []
	for n in H.find_children("*", "Node3D", true, false):
		var t := 0
		var cnt := 1
		var nm := String(n.name)
		if n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null:
				continue
			var k := mm.mesh.get_instance_id()
			if not cache.has(k):
				cache[k] = _mesh_tris(mm.mesh)
			t = int(cache[k])
			cnt = mm.instance_count
		elif n is MeshInstance3D:
			var m2 := (n as MeshInstance3D).mesh
			if m2 == null:
				continue
			var k2 := m2.get_instance_id()
			if not cache.has(k2):
				cache[k2] = _mesh_tris(m2)
			t = int(cache[k2])
		else:
			continue
		if t <= 0:
			continue
		rows.append([t * cnt, nm, t, cnt])
	rows.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	var tot := 0
	for r in rows:
		tot += int(r[0])
	for i in mini(20, rows.size()):
		print("TRIBUDGET ", i + 1, " node=", rows[i][1], " tris=", rows[i][2], " copies=", rows[i][3], " total=", rows[i][0])
	print("TRIBUDGET_TOTAL tris=", tot, " nodes=", rows.size())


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
	await _step("tune_ground", H._scenery.tune_ground)
	await _step("make_terrain", H._terrain.make_terrain)
	await _step("make_streets", H._roads.make_streets)
	await _step("build_road_grid", H._roads.build_road_grid)
	# ٢٨-١٢ (main ٦:٢٩): make_city كانت بتتبني **دائماً** (٦٥٨ مبنى Kenney) وبعدها
	# make_zone_map بتحمّل خريطة الخان فوقها ⇒ حاجتين فوق بعض. الخريطة الأول، والمدينة
	# الإجرائية بتبقى بديل لما الخريطة تفشل بس.
	# ٢٨-١٢: مع --egypt منحمّلش خريطة الخان عشان البلدة تبان لوحدها في اللقطات.
	# 28-12 (main ٧:٣٢): البلدة المصرية هي الافتراضية. خريطة الخان بـ--caravanserai بس.
	var _egy_fail := 0
	if OS.get_cmdline_user_args().has("--caravanserai"):
		await _step("make_zone_map", H._zonemap.make_zone_map)
	if OS.get_cmdline_user_args().has("--caravanserai") and H.zone_map_ok:
		pass
	else:
		await _step("egypt_town", H._scenery.make_egypt_town)
		if H.has_meta("egypt_failed"):
			_egy_fail = int(H.get_meta("egypt_failed"))
			print("BUILD FAILED step=egypt_town missing=", _egy_fail, " fallback=off")
	# 28-12: ٢٠٠ قطعة أرض في قلب البلدة (براميل · صناديق · حواريط · عربيات · حجر).
	if _egy_fail == 0 and not OS.get_cmdline_user_args().has("--caravanserai"):
		var _tp = load("res://scripts/world/town_props.gd").new()
		_tp.H = H
		await _step("town_props", _tp.make_town_props)
	# ٢٨-١٢ (main ١٩:٢٢): الملف كان موجود ومش بيتنادى من أي حتة — بقى خطوة.
	if _egy_fail == 0 and not OS.get_cmdline_user_args().has("--caravanserai"):
		var _sp = load("res://scripts/world/street_props.gd").new(H)
		await _step("street_props", _sp.make_street_props)
	# ٢٩-١٢ (main ٠٢:١٥): مبانٍ أولامي الـ٩ (egy_small … egy_mosque) بكوليدر صريح من
	# data/colliders_*.json — مسار walk_house.gd كان موجود ومش بيتنادى من أي مكان.
	# الفلاچ --awlamy عشان يبان في القياس الأول قبل ما يبقى افتراضي.
	if OS.get_cmdline_user_args().has("--awlamy") and _egy_fail == 0:
		var _wh = load("res://scripts/world/walk_house.gd").new(H)
		await _step("walk_house", _wh.make_walk_house)
	await _step("make_horizon", H._scenery.make_horizon)
	await _step("far_mountains", H._scenery.make_far_mountains)
	# 24-12: مع --housemodels بنبني البيوت كمان حتى لو البلدة اتحملت (عشان نشوف مبانٍ حقيقية).
	# ٢٨-١٢ (main ٧:٠٤): مع --egypt مفيش مدينة إجرائية Kenney — كانت بتتبني فوق البلدة
	# المصرية وده اللي كان بيطلّع بيوت في نص البلوكات.
	if _egy_fail > 0:
		print("BUILD FAILED no_fallback=kenney_houses")
	elif (not H.zone_map_ok and not OS.get_cmdline_user_args().has("--egypt")) or OS.get_cmdline_user_args().has("--housemodels"):
		await _step("make_houses", H._city.make_houses)
	if OS.get_cmdline_user_args().has("--housemodels"):
		await _step("make_street_buildings", H._city.make_street_buildings)
	await _step("city_facades", _city_facades)
	await _step("make_water", H._water.make_water)
	await _step("make_borders", H._scenery.make_borders)
	await _step("make_outfits", H._scenery.make_outfits)
	# ٢٨-١٢ (main ٣:٢٢): شجر مكعّب أخضر في صحراء مصرية — اتقفل.
	pass
	# ٢٧-١٢ (main ٨:٣٤): بروكسي ظل الشجر ميش زيادة — الشجر نفسه بيـcast shadow.
	# القياس: ٥٥ نداء و٥٠٦٬٣٧٨ مثلث (DRAWS shadow_on مقابل no_proxy).
	pass
	pass
	await _step("make_rocks", H._nature.make_rocks)
	pass
	await _step("outskirts", H._nature.make_outskirts)
	await _step("palms", H._scenery.make_palms)
	await _step("minarets", H._scenery.make_minarets)
	await _step("balconies", H._scenery.make_balconies)
	await _step("city_tint", H._scenery.make_city_tint)
	await _step("facade_details", H._scenery.make_facade_details)
	await _step("foreground_props", H._scenery.make_foreground_props)
	await _step("desert_relief", H._scenery.make_desert_relief)
	await _step("near_dressing", H._scenery.make_near_dressing)
	# 27-12 (main ٣:٤٣): بقع الأرض اتجربت بشكلين — صغيرة بتبان كونفيتي من ٤٠٠ م،
	# وكبيرة بتبان ألواح صفرا فوق المباني. شلتها من البناء لحد ما نلاقي حل صح.
	# await _step("ground_patches", H._nature.make_ground_patches)
	await _step("place_ph_models", H._scenery.place_ph_models)
	await _step("demo_house", H._interior.make_demo_house)
	# ٢٨-١٢ (main ٧:١٢): مبانٍ Sketchfab كانت بتتحط فوق البلدة المصرية (بيوت بيضا
	# بشبابيك) — اتقفلت مع --egypt.
	if not OS.get_cmdline_user_args().has("--egypt"):
		await _step("sketchfab_buildings", H._interior.place_sketchfab_buildings)
	await _step("world_loot", H._interior.make_world_loot)
	if OS.get_cmdline_user_args().has("--tplhouses"):
		await _step("template_houses", H._interior.make_template_houses)
	await _step("make_grass", H._grass.make_grass)
	await _step("paint_nature", H._nature.paint_nature)
	await _step("chunk_nature", H._nature.chunk_multimeshes)
	H._grass.make_grass_near()
	H._loot.make_loot_renderers()
	# ٢٨-١٢ (living world): طبقة الحياة — خطوة إضافية في آخر البناء، تحت العلم --lw بس.
	# مش بتلمس أي خطوة قبله، ولو العلم مقفول مفيش أي فرق في البناء.
	if OS.get_cmdline_user_args().has("--lw"):
		var _lw = load("res://scripts/living_world/lw_world.gd").new()
		H.add_child(_lw)
		H.set_meta("lw", _lw)
		await _step("living_world", _lw.build.bind(H))
	print("WORLD_BUILD ms=", Time.get_ticks_msec() - _bt0, " density=", H.world_density, " trees=", H.tree_spots.size(), " houses_spots=", H.game.house_spots.size(), " grass_far=", H.grass_count, " grass_near=", H.near_grass_count)
	H.map_report()
	H.terrain_report()
	H.loot_model_report()
	H.name_unnamed_nodes()
	_rss_step("name_nodes")
	H.merge_unnamed_statics()
	_rss_step("merge_statics")
	H.hide_probe()
	_rss_step("hide_probe")
	H.dedupe_materials()
	_rss_step("dedupe_materials")
	H.mem_report()
	H.map_shot()
	H.build_surface_grid()
	# ٢٨-١٢ (main ٢٠:٤٨): عدّاد حصص المثلثات — لكل عقدة: المثلثات × عدد النسخ.
	if OS.get_cmdline_user_args().has("--tribudget") or OS.get_cmdline_user_args().has("--preview"):
		_tri_budget()
	H._draw_report_later()
	# ٢٨-١٢ (main ٢١:١٣): الكادر الرسمي — من الأرض في البلدة بتبص على البركان.
	# كاميرا (٣٢٥، أرض+١٫٦، ٠) → (٠، ١٥٠، ٠) · FOV ٧٥ · ١٢٨٠×٧٢٠ · نهار بـ--dayamb.
	# ٢٨-١٢ (main ٢١:٢٠): الكادر ميتصوّرش هنا — البيئة والشمس بيتعملوا بعد ما البناء يرجع.
	# فبنبدأ التصوير ونرجع فورًا، والتصوير يستنى البيئة والشمس.
	if OS.get_cmdline_user_args().has("--heroshot"):
		_heroshot_begin()
		return
	# ٢٨-١٢ (main ٢٣:١٤): كادر الغطاء النباتي — من الأرض في حزام الشجر، بيستنى البيئة والشمس.
	if OS.get_cmdline_user_args().has("--vegshot"):
		_vegshot()
		return
	# ٢٨-١٢ (main ٢١:٤٩): خريطة الارتفاعات — بنقرا نفس دالة الميش (ground_h) على شبكة ٥١٢.
	if OS.get_cmdline_user_args().has("--pixprobe"):
		_pixprobe()
		return
	if OS.get_cmdline_user_args().has("--groundscan"):
		_groundscan()
		return
	if OS.get_cmdline_user_args().has("--camprobe"):
		_camprobe()
	if OS.get_cmdline_user_args().has("--coltest"):
		_coltest()
	if OS.get_cmdline_user_args().has("--heightmap"):
		_heightmap()
		return
	# ٢٨-١٢ (main ٢١:٤٣): اختبار حقيقي لسلسلة الصخر — اللاعب بيتنقل جوّه الأرض الصخرية
	# وبنسجّل الحصص من موقعه الفعلي (مش من موضع مزوّر).
	if OS.get_cmdline_user_args().has("--bdtest"):
		_bd_test()
		return
	# ٢٨-١٢ (main ٢٠:٣٢): كادر من فوق للعبة نفسها — بعد البناء وقبل أي حاجة تانية.
	if OS.get_cmdline_user_args().has("--zoneshot"):
		var sv := SubViewport.new()
		sv.size = Vector2i(1600, 1600)
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sv.world_3d = H.get_world_3d()
		var cam := Camera3D.new()
		cam.fov = 60.0
		cam.near = 1.0
		cam.far = 6000.0
		cam.position = Vector3(0.0, 2100.0, 0.0)
		cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		sv.add_child(cam)
		cam.current = true
		H.add_child(sv)
		for _i in 8:
			await H.game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := sv.get_texture().get_image()
		img.save_png("/workspace/shots/game_topdown.png")
		# ٢٨-١٢ (main ٢٠:٥٤): كادر أرضي في حزام الشجر — إثبات إن ظل الشجر القريب لسه موجود.
		var sv2 := SubViewport.new()
		sv2.size = Vector2i(1280, 720)
		sv2.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sv2.world_3d = H.get_world_3d()
		var cam2 := Camera3D.new()
		cam2.fov = 75.0
		cam2.near = 0.1
		cam2.far = 3000.0
		cam2.position = Vector3(-190.0, float(H.game.height_at(-190.0, 0.0)) + 1.6, 0.0)
		cam2.rotation_degrees = Vector3(-8.0, 90.0, 0.0)
		sv2.add_child(cam2)
		cam2.current = true
		H.add_child(sv2)
		for _j in 6:
			await H.game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img2 := sv2.get_texture().get_image()
		img2.save_png("/workspace/shots/game_trees.png")
		print("TREESHOT saved size=", img2.get_size())
		print("ZONESHOT saved size=", img.get_size(),
			" draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			" prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		H.game.get_tree().quit()
		return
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
		# ٢٨-١٢ (main ٧:٠٦): البلدة المصرية ليها تكستشرها المدمج — ممنوع واجهة Kenney فوقها.
		if low.begins_with("egytown_"):
			continue
		var looks_building := low.contains("wall") or low.contains("bld") or low.contains("build") \
			or low.contains("roof") or low.contains("house") or low.contains("block") or low.contains("city")
		if not looks_building:
			continue
		names.append(nm)
		(mmi as MultiMeshInstance3D).material_override = H._city.make_facade_mat(n % 3)
		n += 1
	print("CITY_FACADE sets=", n, " names=", names)


# ٢٨-١٢ (main ٢١:٢٠): مصوّر الكادر الرسمي — بيستنى WorldEnvironment والشمس، بعدها يصوّر ويخرج.
func _heroshot_begin() -> void:
	var hv := SubViewport.new()
	hv.size = Vector2i(1280, 720)
	hv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hv.world_3d = H.get_world_3d()
	H.add_child(hv)
	var hc := Camera3D.new()
	hc.fov = 75.0
	hc.near = 0.1
	hc.far = 8000.0
	hc.position = Vector3(325.0, float(H.game.height_at(325.0, 0.0)) + 1.6, 0.0)
	hv.add_child(hc)
	hc.look_at(Vector3(0.0, 150.0, 0.0), Vector3.UP)
	hc.current = true
	_heroshot_capture(hv, hc)


func _heroshot_capture(hv: SubViewport, hc: Camera3D) -> void:
	var t0 := Time.get_ticks_msec()
	var ok := false
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		var w3: World3D = H.get_world_3d()
		if w3 != null and w3.environment != null and not H.get_tree().get_nodes_in_group("sun").is_empty():
			ok = true
			break
	print("HEROWAIT ok=", ok, " ms=", Time.get_ticks_msec() - t0,
		" env=", H.get_world_3d().environment != null, " suns=", H.get_tree().get_nodes_in_group("sun").size())
	for _k in 3:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var _ev: Environment = H.get_world_3d().environment
	if _ev != null:
		print("HEROENV tonemap=", _ev.tonemap_mode, " exp=", snappedf(_ev.tonemap_exposure, 0.01),
			" amb_src=", _ev.ambient_light_source, " amb_energy=", snappedf(_ev.ambient_light_energy, 0.01),
			" amb_sky=", snappedf(_ev.ambient_light_sky_contribution, 0.01),
			" amb_col=", _ev.ambient_light_color, " bg=", _ev.background_mode)
	var himg := hv.get_texture().get_image()
	var hday := OS.get_cmdline_user_args().has("--dayamb")
	var hname := "hero_day.png" if hday else "hero_night.png"
	himg.save_png("/workspace/shots/" + hname)
	print("HEROSHOT saved ", hname, " size=", himg.get_size(), " cam=", hc.position,
		" look=(0,150,0) fov=", hc.fov, " dayamb=", hday,
		" draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		" prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	H.game.get_tree().quit()


func _bd_test() -> void:
	var t0 := Time.get_ticks_msec()
	while (H.game == null or H.game.player == null) and Time.get_ticks_msec() - t0 < 60000:
		await H.game.get_tree().process_frame
	if H.game == null or H.game.player == null:
		print("BDTEST no_player")
		H.game.get_tree().quit()
		return
	var _spots: Array = []
	if not H._scenery._boulder_xfs.is_empty():
		var _o: Vector3 = (H._scenery._boulder_xfs[0] as Transform3D).origin
		var _o2: Vector3 = (H._scenery._boulder_xfs[40] as Transform3D).origin
		_spots = [Vector3(_o.x, 0.0, _o.z), Vector3(_o2.x, 0.0, _o2.z), Vector3(0.0, 0.0, 300.0)]
		print("BDTEST boulder0=", snappedf(_o.x, 0.1), ",", snappedf(_o.z, 0.1), " boulder40=", snappedf(_o2.x, 0.1), ",", snappedf(_o2.z, 0.1))
	for spot in _spots:
		var gy: float = float(H.game.height_at(spot.x, spot.z))
		H.game.player.global_position = Vector3(spot.x, gy + 1.2, spot.z)
		for _i in 6:
			await H.game.get_tree().process_frame
		var p: Vector3 = H.game.player.global_position
		print("BDTEST at=", snappedf(p.x, 0.1), ",", snappedf(p.z, 0.1), " tiers_logged=", H._scenery._bd_logged)
		H._scenery._bd_logged = false
		H._scenery._bd_refresh(true)
		for _j in 3:
			await H.game.get_tree().process_frame
	print("BDTEST done")
	H.game.get_tree().quit()


func _heightmap() -> void:
	var n := 512
	var half: float = float(H.HALF)
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	var lo := 1e9
	var hi := -1e9
	for iz in n:
		for ix in n:
			var wx: float = -half + (float(ix) + 0.5) / float(n) * half * 2.0
			var wz: float = -half + (float(iz) + 0.5) / float(n) * half * 2.0
			var h: float = H._terrain.ground_h(wx, wz)
			hs[iz * n + ix] = h
			lo = minf(lo, h)
			hi = maxf(hi, h)
	for iz in n:
		for ix in n:
			var h: float = hs[iz * n + ix]
			# شرائط ارتفاع ثابتة عشان الفروق الصغيرة تبان (الخريطة فيها جبل ٢٧٥ م بيغسل الباقي)
			var c: Color
			if h < 0.0:
				c = Color(0.16, 0.34, 0.48).lerp(Color(0.78, 0.72, 0.52), clampf((h + 12.0) / 12.0, 0.0, 1.0))
			elif h < 6.0:
				c = Color(0.78, 0.72, 0.52).lerp(Color(0.72, 0.62, 0.42), h / 6.0)
			elif h < 14.0:
				c = Color(0.72, 0.62, 0.42).lerp(Color(0.66, 0.47, 0.30), (h - 6.0) / 8.0)
			elif h < 30.0:
				c = Color(0.66, 0.47, 0.30).lerp(Color(0.72, 0.58, 0.44), (h - 14.0) / 16.0)
			else:
				c = Color(0.72, 0.58, 0.44).lerp(Color(0.97, 0.96, 0.94), clampf((h - 30.0) / 45.0, 0.0, 1.0))
			# تظليل بالتدرّج (hillshade) — الضوء من الشمال الغربي
			var hx: float = hs[iz * n + mini(ix + 1, n - 1)] - hs[iz * n + maxi(ix - 1, 0)]
			var hz: float = hs[mini(iz + 1, n - 1) * n + ix] - hs[maxi(iz - 1, 0) * n + ix]
			var shade: float = clampf(0.72 + (hx * 0.55 - hz * 0.55) * 0.08, 0.35, 1.25)
			c = Color(c.r * shade, c.g * shade, c.b * shade)
			img.set_pixel(ix, iz, c)
	img.save_png("/workspace/shots/heightmap.png")
	print("HEIGHTMAP saved size=", img.get_size(), " min_m=", snappedf(lo, 0.1), " max_m=", snappedf(hi, 0.1))
	H.game.get_tree().quit()


func _vegshot() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		var w3: World3D = H.get_world_3d()
		if w3 != null and w3.environment != null and not H.get_tree().get_nodes_in_group("sun").is_empty():
			break
	print("VEGSHOT env_ready_ms=", Time.get_ticks_msec() - t0)
	# كاميرا في المشهد الرئيسي نفسه (مش SubViewport) — الـSubViewport كان بيموت العملية.
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.1
	cam.far = 3000.0
	cam.position = Vector3(-190.0, float(H.game.height_at(-190.0, 0.0)) + 1.6, 0.0)
	H.add_child(cam)
	cam.look_at(Vector3(-120.0, float(H.game.height_at(-120.0, 0.0)) + 4.0, 0.0), Vector3.UP)
	for _k in 3:
		cam.current = true
		await H.game.get_tree().process_frame
	cam.current = true
	await RenderingServer.frame_post_draw
	var img: Image = H.get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/vegshot.png")
	print("VEGSHOT saved size=", img.get_size(), " cam=", cam.position)
	H.game.get_tree().quit()


func _coltest() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		await H.game.get_tree().process_frame
		if H.game != null and H.game.player != null and H.find_child("EgyTownBody", true, false) != null:
			break
	print("COLTEST ready body=", H.find_child("EgyTownBody", true, false) != null,
		" player=", H.game != null and H.game.player != null, " ms=", Time.get_ticks_msec() - t0)
	var space: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
	var org := Vector3(378.2, float(H.game.height_at(378.2, -73.8)) + 1.5, -73.8)
	var hits := 0
	var dirs := 8
	for i in dirs:
		var a: float = TAU * float(i) / float(dirs)
		var to := org + Vector3(cos(a) * 70.0, 0.0, sin(a) * 70.0)
		var q := PhysicsRayQueryParameters3D.create(org, to)
		q.collide_with_areas = false
		var r: Dictionary = space.intersect_ray(q)
		if r.is_empty():
			print("COLTEST dir=", i, " NO_HIT within 70m")
		else:
			var d: float = org.distance_to(r["position"])
			var nm: String = "-"
			if r.get("collider") != null:
				nm = String((r["collider"] as Node).name)
			print("COLTEST dir=", i, " hit_m=", snappedf(d, 0.1), " collider=", nm)
			hits += 1
	print("COLTEST summary hits=", hits, " of=", dirs, " origin=", org)
	H.game.get_tree().quit()


# ٢٩-١٢ (main ٠:١٦): مسبار الكاميرا والضباب — الرقم اللي بيحكم على مدى الرؤية الفعلي.
func _camprobe() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		await H.game.get_tree().process_frame
		if H.game != null and H.game.player != null:
			break
	for _i in 8:
		await H.game.get_tree().process_frame
	var cam: Camera3D = H.get_viewport().get_camera_3d()
	var ev: Environment = H.get_world_3d().environment
	print("CAMPROBE far=", snappedf(cam.far, 1.0), " near=", snappedf(cam.near, 0.01),
		" cam=", (cam.get_parent().name if cam.get_parent() != null else "-"))
	if ev != null:
		print("CAMPROBE fog_enabled=", ev.fog_enabled, " density=", snappedf(ev.fog_density, 0.0001),
			" begin=", snappedf(ev.fog_depth_begin, 1.0), " end=", snappedf(ev.fog_depth_end, 1.0),
			" curve=", snappedf(ev.fog_depth_curve, 0.01), " sky_affect=", snappedf(ev.fog_sky_affect, 0.01))
	else:
		print("CAMPROBE env=null")
	print("CAMPROBE prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		" draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	# ٢٩-١٢ (main ٠:١٧): تجربة مدى الرؤية — بنغيّر في وقت التشغيل بس، من غير أي تعديل
	# في ملفات الاستوديو (env/player)، وبنقيس الفرق في نفس المكان.
	if OS.get_cmdline_user_args().has("--viewtest"):
		if ev != null:
			ev.fog_depth_begin = 150.0
			ev.fog_depth_end = 900.0
		cam.far = 1400.0
		var _nch := 0
		for _n in H.find_children("*", "MeshInstance3D", true, false):
			var _mi := _n as MeshInstance3D
			if _mi.visibility_range_begin >= 100.0:
				_mi.visibility_range_end = 900.0
				_nch += 1
		for _j in 3:
			await H.game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		print("VIEWTEST fog=150..900 far=1400 terrain_chunks=", _nch,
			" prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			" draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	H.game.get_tree().quit()


# ٢٩-١٢ (main ٠:٤٦): فحص تغطية الأرضية بالـraycast — شبكة ٢٠ م جوه ±٦٥٥ من ارتفاع ٥٠ م.
func _groundscan() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		await H.game.get_tree().process_frame
		if H.game != null and H.game.player != null:
			break
	for _i in 6:
		await H.game.get_tree().process_frame
	var space: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
	var lim := 655.0
	var step := 20.0
	var total := 0
	var hit := 0
	var miss: Array = []
	var kinds: Dictionary = {}
	var x := -lim
	while x <= lim:
		var z := -lim
		while z <= lim:
			total += 1
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400.0, z), Vector3(x, -250.0, z))
			q.collide_with_areas = false
			var r: Dictionary = space.intersect_ray(q)
			if r.is_empty():
				miss.append("(%.0f,%.0f)" % [x, z])
			else:
				var nm0 := "-"
				if r.get("collider") != null:
					nm0 = String((r["collider"] as Node).name)
				if nm0 == "TerrainBody" or nm0.begins_with("EgyCol") or nm0.begins_with("Ground"):
					hit += 1
				else:
					if miss.size() < 40:
						miss.append("(%.0f,%.0f):%s" % [x, z, nm0])
				var nm := nm0
				if r.get("collider") != null:
					nm = String((r["collider"] as Node).name)
				kinds[nm] = int(kinds.get(nm, 0)) + 1
			z += step
		x += step
	print("GROUNDSCAN total=", total, " hit=", hit, " pct=", snappedf(float(hit) / float(maxi(total, 1)) * 100.0, 0.1))
	print("GROUNDSCAN empty_n=", miss.size(), " first10=", miss.slice(0, 10))
	print("GROUNDSCAN empty_all=", miss)
	for _mp in miss.slice(0, 5):
		var _c: String = String(_mp).replace("(", "").replace(")", "")
		var _p: PackedStringArray = _c.split(",")
		var _mx: float = float(_p[0])
		var _mz: float = float(_p[1])
		var _h: float = H._terrain.ground_h(_mx, _mz)
		var _q2 := PhysicsRayQueryParameters3D.create(Vector3(_mx, _h + 3.0, _mz), Vector3(_mx, _h - 30.0, _mz))
		var _r2: Dictionary = space.intersect_ray(_q2)
		print("GROUNDSCAN probe at=", _mp, " ground_h=", snappedf(_h, 0.01), " ray_from_h+3 hit=", not _r2.is_empty())
	var _ks: Array = kinds.keys()
	_ks.sort_custom(func(a, b): return int(kinds[a]) > int(kinds[b]))
	for _k in _ks.slice(0, 6):
		print("GROUNDSCAN collider=", _k, " n=", kinds[_k])
	print("GROUNDSCAN prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	H.game.get_tree().quit()


# ٢٩-١٢ (main ٠:٥٠): قراءة بكسلات الأرض فعلًا — كادر صغير ٦٤٠×٣٦٠ ومتوسط RGB للثلث السفلي.
func _pixprobe() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		var w3: World3D = H.get_world_3d()
		if w3 != null and w3.environment != null and not H.get_tree().get_nodes_in_group("sun").is_empty():
			break
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 360)
	vp.world_3d = H.get_world_3d()
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.1
	cam.far = 900.0
	cam.position = Vector3(378.2, float(H.game.height_at(378.2, -73.8)) + 1.6, -73.8)
	var _gmd: ShaderMaterial = H.mats["ground"] as ShaderMaterial
	if _gmd != null:
		print("PIXPROBE mat_id=", _gmd.get_instance_id(), " road_on=", _gmd.get_shader_parameter("road_on"),
			" mask=", _gmd.get_shader_parameter("road_mask") != null)
	for _tn in H.find_children("*", "MeshInstance3D", true, false):
		var _tmi := _tn as MeshInstance3D
		if _tmi.material_override == H.mats["ground"]:
			print("PIXPROBE terrain_uses_mat id=", (_tmi.material_override as Material).get_instance_id())
			break
	if OS.get_cmdline_user_args().has("--noroad"):
		var _gm2: ShaderMaterial = H.mats["ground"] as ShaderMaterial
		if _gm2 != null:
			_gm2.set_shader_parameter("road_on", 0.0)
			print("PIXPROBE road_on=0")
	if OS.get_cmdline_user_args().has("--pixroad"):
		cam.position = Vector3(-40.0, float(H.game.height_at(-40.0, -660.0)) + 1.6, -660.0)
	if OS.get_cmdline_user_args().has("--pixsand"):
		cam.position = Vector3(-430.0, float(H.game.height_at(-430.0, -480.0)) + 1.6, -480.0)
	vp.add_child(cam)
	H.add_child(vp)
	cam.look_at(Vector3(430.0, float(H.game.height_at(430.0, -40.0)) + 0.2, -40.0), Vector3.UP)
	if OS.get_cmdline_user_args().has("--pixroad"):
		cam.look_at(Vector3(120.0, float(H.game.height_at(120.0, -666.0)) + 1.0, -666.0), Vector3.UP)
	if OS.get_cmdline_user_args().has("--pixsand"):
		cam.look_at(Vector3(-380.0, float(H.game.height_at(-380.0, -560.0)) + 1.0, -560.0), Vector3.UP)
	cam.current = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for _k in 2:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	if OS.get_cmdline_user_args().has("--pixroad"):
		img.save_png("/workspace/shots/road_on.png" if not OS.get_cmdline_user_args().has("--noroad") else "/workspace/shots/road_off.png")
	elif OS.get_cmdline_user_args().has("--pixsand"):
		img.save_png("/workspace/shots/pixprobe_sand.png")
	else:
		img.save_png("/workspace/shots/pixprobe.png")
	# متوسط الثلث السفلي (الأرض) + شريط ٤٠ بكسل فوق الحد السفلي
	var n := 0
	var sum := Vector3.ZERO
	var low := Vector3.ZERO
	var nl := 0
	for y in range(240, 360):
		for x in range(0, 640, 4):
			var c := img.get_pixel(x, y)
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	for y in range(330, 360):
		for x in range(0, 640, 2):
			var c2 := img.get_pixel(x, y)
			low += Vector3(c2.r, c2.g, c2.b)
			nl += 1
	var m := sum / float(maxi(n, 1)) * 255.0
	var m2 := low / float(maxi(nl, 1)) * 255.0
	print("PIXPROBE ground_bottom_third RGB=", snappedf(m.x, 0.1), "/", snappedf(m.y, 0.1), "/", snappedf(m.z, 0.1),
		" R-B=", snappedf(m.x - m.z, 0.1))
	# ٢٩-٢٩ (main ٠:٥٦): الانحراف المعياري + التفصيل عالي التردد (فرق عن بلور ٣ بكسل)
	var sd := Vector3.ZERO
	var cnt := 0
	var px := PackedFloat32Array()
	for y in range(240, 360):
		for x in range(640):
			var c3 := img.get_pixel(x, y)
			px.append(c3.r)
			cnt += 1
	var mu := 0.0
	for v in px:
		mu += v
	mu /= float(maxi(cnt, 1))
	for v in px:
		sd.x += (v - mu) * (v - mu)
	sd.x = sqrt(sd.x / float(maxi(cnt, 1))) * 255.0
	var hf := 0.0
	var hn := 0
	for y in range(240, 360):
		for x in range(2, 638):
			var a0 := img.get_pixel(x, y).r
			var b0 := (img.get_pixel(x - 2, y).r + img.get_pixel(x + 2, y).r) * 0.5
			hf += absf(a0 - b0)
			hn += 1
	hf = (hf / float(maxi(hn, 1))) * 255.0
	print("PIXPROBE ground_sd_R=", snappedf(sd.x, 0.01), " hf_detail=", snappedf(hf, 0.001))
	print("PIXPROBE ground_low_strip RGB=", snappedf(m2.x, 0.1), "/", snappedf(m2.y, 0.1), "/", snappedf(m2.z, 0.1),
		" R-B=", snappedf(m2.x - m2.z, 0.1))
	print("PIXPROBE saved size=", img.get_size())
	H.game.get_tree().quit()
