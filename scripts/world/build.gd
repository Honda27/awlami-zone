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
const KitMod = preload("res://scripts/world/kit_assets.gd")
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


var _seed_printed := false


func _step(step_name: String, fn: Callable) -> void:
	# ٢٩-١٢ (main ١٠:٥٥): البناء مش ثابت من غير بذرة. البذرة تتكتب في اللوج مرة واحدة،
	# وأي A/B من غيرها = مقارنة عالمين مختلفين.
	if not _seed_printed:
		_seed_printed = true
		var _sd := "none"
		for _a in OS.get_cmdline_user_args():
			if str(_a).begins_with("--seed="):
				_sd = str(_a).split("=")[1]
		print("BUILD_SEED ", _sd)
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
	var _kit_mod = KitMod.new(H)
	var _bt0 := Time.get_ticks_msec()
	H.game = g
	H.pick_map_variant()
	if OS.get_cmdline_user_args().has("--miniworld"):
		H.world_density = 0.3
	print("WORLD_DENSITY=", H.world_density, " miniworld=", OS.get_cmdline_user_args().has("--miniworld"))
	await _step("make_materials", H._materials.make_materials)
	# ٢٩-١٢ (main ٧:٣٨): قياس زمن بناء البيت الواحد **قبل** التضاريس والمشهد — عشان التحميل
	# الطويل مايمنعش القياس. ١٢ بيت على أرض مستوية عند منسوب صفر.
	if OS.get_cmdline_user_args().has("--tpltime"):
		var _n12 := 12
		for _a2 in OS.get_cmdline_user_args():
			if _a2.begins_with("--tplcap="):
				_n12 = int(_a2.split("=")[1])
		var _t0x := Time.get_ticks_msec()
		var _ms: Array = []
		for _i3 in _n12:
			var _tb2 := Time.get_ticks_msec()
			H._interior.make_type("سكني", Vector3(-300.0 + float(_i3) * 12.0, 0.25, 60.0))
			_ms.append(Time.get_ticks_msec() - _tb2)
		var _tot2 := Time.get_ticks_msec() - _t0x
		var _sum := 0
		for _v in _ms:
			_sum += int(_v)
		var _avg2 := float(_sum) / float(_n12)
		print("TPL_TIME n=%d total_ms=%d avg_ms_per_house=%.2f min_ms=%d max_ms=%d est_full_1354_ms=%d" % [
			_n12, _tot2, _avg2, int(_ms.min()), int(_ms.max()), int(_avg2 * 1354.0)])
		H.game.get_tree().quit()
		return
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
		# ٢٩-١٢ (main ١٠:٢٥): المكتبة **مش بتتشال**. بتحمّل على مراحل والفريمات بتترسم
		# وهي بتتحمّل (كل ٢٠ عنصر بيسلّم الفريم). --kit معناه «حمّلها دلوقتي» مش «شيلها».
		await _step("kit_assets", _kit_mod.make_kit)
		if OS.get_cmdline_user_args().has("--ncount"):
			await _step("nodecount", _kit_mod.nodecount)
			H.game.get_tree().quit()
			return
		if OS.get_cmdline_user_args().has("--gtest"):
			await _step("gtest", _kit_mod.gtest)
			H.game.get_tree().quit()
			return
		if OS.get_cmdline_user_args().has("--gprobe"):
			await _step("probe_ground", _kit_mod.probe_ground)
			H.game.get_tree().quit()
			return
		if OS.get_cmdline_user_args().has("--shots"):
			await _step("shots", _kit_mod.shot_all)
			H.game.get_tree().quit()
			return
		if OS.get_cmdline_user_args().has("--kitshot"):
			await _kit_mod.shot_town()
			H.game.get_tree().quit()
			return
		if OS.get_cmdline_user_args().has("--kitonly"):
			H.game.get_tree().quit()
			return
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
	# ٢٩-١٢ (main ٧:٤٠): عدّ البيوت القالبية مبكرًا — البلدة اتبنت، والتضاريس/المشهد لسه.
	if OS.get_cmdline_user_args().has("--tplearly"):
		var _t0e := Time.get_ticks_msec()
		H._interior.make_template_houses()
		print("TPLEARLY ms=", Time.get_ticks_msec() - _t0e, " house_spots=", H.game.house_spots.size())
		if OS.get_cmdline_user_args().has("--enterearly"):
			var _all3: Array[Node] = []
			var _st3: Array[Node] = [H]
			while _st3.size() > 0:
				var _n3b: Node = _st3.pop_back()
				for _c3 in _n3b.get_children():
					_st3.append(_c3)
				if str(_n3b.name).begins_with("TplHouse"):
					_all3.append(_n3b)
			var _sp3: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
			var _ok3 := 0
			var _bl3 := 0
			for _h3 in _all3:
				var _nd3: Node3D = _h3 as Node3D
				if _nd3 == null:
					continue
				var _gp3 := _nd3.global_position
				var _from3 := _gp3 + Vector3(0.0, 1.0, 5.0)
				var _to3 := _gp3 + Vector3(0.0, 1.0, -1.0)
				var _q3 := PhysicsRayQueryParameters3D.create(_from3, _to3)
				var _hit3 := _sp3.intersect_ray(_q3)
				if _hit3.is_empty():
					_ok3 += 1
				else:
					# عدّى الباب لو نقطة التصادم جوّه البصمة (z أصغر من +3 = حيطة الجنوب)
					var _hp3: Vector3 = _hit3["position"]
					var _lz3: float = _hp3.z - _gp3.z
					if _lz3 < 2.5:
						_ok3 += 1
					else:
						_bl3 += 1
			print("ENTERCHECK total=%d enterable=%d blocked=%d" % [_all3.size(), _ok3, _bl3])
			var _obn: Dictionary = {}
			var _buried := 0
			var _overlap := 0
			var _slope := 0
			for _h4 in _all3:
				var _nd4: Node3D = _h4 as Node3D
				if _nd4 == null:
					continue
				var _gp4 := _nd4.global_position
				var _q4 := PhysicsRayQueryParameters3D.create(_gp4 + Vector3(0.0, 1.0, 5.0), _gp4 + Vector3(0.0, 1.0, -1.0))
				var _hit4 := _sp3.intersect_ray(_q4)
				var _blocked := false
				var _bn4 := "?"
				if not _hit4.is_empty():
					var _hp4: Vector3 = _hit4["position"]
					if _hp4.z - _gp4.z >= 2.5:
						_blocked = true
						var _bc4: Node = _hit4.get("collider") as Node
						if _bc4 != null:
							_bn4 = str(_bc4.name)
				if not _blocked:
					continue
				var _ha4: float = float(H.game.height_at(_gp4.x, _gp4.z))
				var _dy4: float = _gp4.y - _ha4
				# منحدر: فرق المنسوب بين نقطتين على بعد ٤ م
				var _sl4: float = absf(float(H.game.height_at(_gp4.x + 4.0, _gp4.z)) - float(H.game.height_at(_gp4.x - 4.0, _gp4.z)))
				var _near4 := 9999.0
				for _h5 in _all3:
					if _h5 == _h4:
						continue
					var _o5: Node3D = _h5 as Node3D
					if _o5 == null:
						continue
					_near4 = minf(_near4, Vector2(_o5.global_position.x - _gp4.x, _o5.global_position.z - _gp4.z).length())
				if absf(_dy4) > 0.5:
					_buried += 1
				elif _near4 < 8.0:
					_overlap += 1
				elif _sl4 > 1.0:
					_slope += 1
				else:
					_obn[_bn4] = int(_obn.get(_bn4, 0)) + 1
			print("ENTERCLASS_OTHER ", _obn)
			print("ENTERCLASS buried=%d overlap=%d slope=%d other=%d" % [_buried, _overlap, _slope, _bl3 - _buried - _overlap - _slope])
			var _shown3 := 0
			for _h6 in _all3:
				var _nd6: Node3D = _h6 as Node3D
				if _nd6 == null:
					continue
				var _gp6 := _nd6.global_position
				var _q6 := PhysicsRayQueryParameters3D.create(_gp6 + Vector3(0.0, 1.0, 5.0), _gp6 + Vector3(0.0, 1.0, -1.0))
				var _hit6 := _sp3.intersect_ray(_q6)
				if _hit6.is_empty():
					continue
				var _hp6: Vector3 = _hit6["position"]
				if _hp6.z - _gp6.z < 2.5:
					continue
				if _shown3 < 8:
					_shown3 += 1
					var _c6: Node = _hit6["collider"] as Node
					var _nm6 := "?"
					if _c6 != null:
						_nm6 = (str(_c6.get_parent().name) + "/" if _c6.get_parent() != null else "") + str(_c6.name)
					print("ENTERBLOCK house=%s hit=%s at_z=%.1f" % [str(_nd6.name), _nm6, _hp6.z - _gp6.z])
		if OS.get_cmdline_user_args().has("--tplab"):
			var _all2: Array[Node] = []
			var _st2: Array[Node] = [H]
			while _st2.size() > 0:
				var _n2: Node = _st2.pop_back()
				for _c2 in _n2.get_children():
					_st2.append(_c2)
				if str(_n2.name).begins_with("TplHouse"):
					_all2.append(_n2)
			print("TPLAB houses_found=%d" % _all2.size())
			if _all2.size() > 0:
				var _tgt2: Node3D = _all2[0] as Node3D
				var _tp2: Vector3 = _tgt2.global_position
				print("TPLAB target=%s pos=%.1f,%.1f,%.1f" % [str(_tgt2.name), _tp2.x, _tp2.y, _tp2.z])
				var vp3 := SubViewport.new()
				vp3.size = Vector2i(640, 360)
				vp3.world_3d = H.get_world_3d()
				var cam3 := Camera3D.new()
				cam3.fov = 60.0
				cam3.near = 0.1
				cam3.far = 1500.0
				cam3.position = _tp2 + Vector3(0.0, 3.0, 11.0)
				vp3.add_child(cam3)
				H.add_child(vp3)
				cam3.look_at(_tp2 + Vector3(0.0, 1.5, 0.0), Vector3.UP)
				cam3.current = true
				vp3.render_target_update_mode = SubViewport.UPDATE_ONCE
				for _k3 in 3:
					await H.game.get_tree().process_frame
				await RenderingServer.frame_post_draw
				var ia: Image = vp3.get_texture().get_image()
				ia.save_png("/workspace/shots/tpl_ab_on.png")
				for _h2 in _all2:
					_h2.queue_free()
				vp3.render_target_update_mode = SubViewport.UPDATE_ONCE
				for _k4 in 4:
					await H.game.get_tree().process_frame
				await RenderingServer.frame_post_draw
				var ib: Image = vp3.get_texture().get_image()
				ib.save_png("/workspace/shots/tpl_ab_off.png")
				var _diff := 0
				var _mx := 0
				var _n3 := 0
				for _y3 in range(0, 360, 2):
					for _x3 in range(0, 640, 2):
						var ca: Color = ia.get_pixel(_x3, _y3)
						var cb: Color = ib.get_pixel(_x3, _y3)
						var d2: int = int(maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b)) * 255.0)
						if d2 > 2:
							_diff += 1
						_mx = maxi(_mx, d2)
						_n3 += 1
				print("TPLAB pixels_changed=%d of %d (%.2f%%) max_delta=%d" % [_diff, _n3, 100.0 * float(_diff) / float(maxi(1, _n3)), _mx])
		if OS.get_cmdline_user_args().has("--tplshot"):
			var vp2 := SubViewport.new()
			vp2.size = Vector2i(844, 390)
			vp2.world_3d = H.get_world_3d()
			var cam2 := Camera3D.new()
			cam2.fov = 75.0
			cam2.near = 0.1
			cam2.far = 1200.0
			cam2.position = Vector3(298.5, float(H.game.height_at(298.5, -106.0)) + 1.7, -106.0)
			vp2.add_child(cam2)
			H.add_child(vp2)
			cam2.look_at(Vector3(298.5, float(H.game.height_at(298.5, -106.0)) + 1.7, -106.0) + Vector3(0.3, 0.0, -1.0), Vector3.UP)
			cam2.current = true
			vp2.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k2 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img3: Image = vp2.get_texture().get_image()
			img3.save_png("/workspace/shots/tpl_inside.png")
			print("TPLSHOT saved ", img3.get_size())
		if OS.get_cmdline_user_args().has("--lmshot"):
			# المعالم مش بتتبني في مسار --mapshot — بنبنيها هنا قبل الكادر.
			H._interior.make_landmarks()
			# ٢٩-١٢ (main ٨:٠٤): كادر نهار — شمس فوق الراس بدل عصر واطي.
			if OS.get_cmdline_user_args().has("--noon"):
				var _sn: DirectionalLight3D = null
				for _sc in H.get_tree().root.find_children("Sun", "DirectionalLight3D", true, false):
					_sn = _sc as DirectionalLight3D
					break
				if _sn != null:
					_sn.rotation_degrees = Vector3(-72.0, 42.0, 0)
					_sn.light_energy = 1.35
					print("NOON sun_rot=", _sn.rotation_degrees, " energy=", _sn.light_energy)
				else:
					var _nl := DirectionalLight3D.new()
					_nl.name = "ProbeSun"
					_nl.rotation_degrees = Vector3(-72.0, 42.0, 0)
					_nl.light_energy = 1.45
					_nl.shadow_enabled = not OS.get_cmdline_user_args().has("--noshadow")
					H.add_child(_nl)
					print("NOON probe_sun=1 shadow=", _nl.shadow_enabled)
				for _we in H.get_tree().root.find_children("*", "WorldEnvironment", true, false):
					var _wev := _we as WorldEnvironment
					if _wev.environment != null:
						_wev.environment.ambient_light_energy = 1.0
						_wev.environment.background_energy_multiplier = 1.2
						print("NOON env ambient=", _wev.environment.ambient_light_energy, " bg=", _wev.environment.background_energy_multiplier)
						break
			var vp3 := SubViewport.new()
			vp3.size = Vector2i(960, 540)
			vp3.world_3d = H.get_world_3d()
			var cam3 := Camera3D.new()
			cam3.fov = 60.0
			cam3.near = 0.1
			cam3.far = 1200.0
			var _gy3: float = float(H.game.height_at(330.0, -170.0))
			cam3.position = Vector3(330.0, _gy3 + 26.0, -170.0 + 52.0)
			if OS.get_cmdline_user_args().has("--lmtop"):
				cam3.position = Vector3(330.0, _gy3 + 150.0, -170.0 + 1.0)
				cam3.fov = 75.0
			vp3.add_child(cam3)
			H.add_child(vp3)
			cam3.look_at(Vector3(330.0, _gy3 + 7.0, -170.0), Vector3.UP)
			cam3.current = true
			vp3.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k3 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img4: Image = vp3.get_texture().get_image()
			img4.save_png("/workspace/shots/landmarks.png")
			print("LMSHOT saved ", img4.get_size())
		if OS.get_cmdline_user_args().has("--maketexres"):
			# ٢٩-١٢ (main ٩:٤٥): الخامات الجديدة محتاجة import. بنحوّلها `.res` مرة واحدة
			# بـResourceSaver، وبعدها `load()` بيشتغل من الحزمة من غير قراءة ملفات.
			var _dir := DirAccess.open("res://textures/interior")
			if _dir == null:
				print("MAKERES no_dir")
			else:
				for _fn in _dir.get_files():
					if not _fn.ends_with(".png"):
						continue
					var _abs: String = ProjectSettings.globalize_path("res://textures/interior/" + _fn)
					var _img := Image.load_from_file(_abs)
					if _img == null:
						print("MAKERES fail ", _fn)
						continue
					var _tx := ImageTexture.create_from_image(_img)
					var _out := "res://assets/textures/interior/" + _fn.get_basename() + ".res"
					var _err := ResourceSaver.save(_tx, _out)
					print("MAKERES ", _fn, " -> ", _out, " err=", _err, " size=", _img.get_size())
			H.game.get_tree().quit()
			return
		if OS.get_cmdline_user_args().has("--iso"):
			# ٢٩-١٢ (main ٣:٢٩): عزل طبقات الحلقات — كل مرة طبقة واحدة، والباقي ثابت.
			var _iso := "base"
			for _a2 in OS.get_cmdline_user_args():
				if str(_a2).begins_with("--iso="):
					_iso = str(_a2).split("=")[1]
			var _ps3 := DirectionalLight3D.new()
			_ps3.name = "ProbeSun"
			_ps3.rotation_degrees = Vector3(-30.0, 42.0, 0)
			_ps3.light_energy = 1.45
			H.add_child(_ps3)
			for _we6 in H.get_tree().root.find_children("*", "WorldEnvironment", true, false):
				var _wev6 := _we6 as WorldEnvironment
				if _wev6.environment != null:
					_wev6.environment.tonemap_white = 2.5
					_wev6.environment.tonemap_exposure = 1.25
					_wev6.environment.ambient_light_energy = 0.70
					print("ISO_ENV white=", _wev6.environment.tonemap_white, " exp=", _wev6.environment.tonemap_exposure, " amb=", _wev6.environment.ambient_light_energy)
					break
			var _tm := 0
			for _mn2 in H.get_tree().root.find_children("*", "MeshInstance3D", true, false):
				var _mm2 := (_mn2 as MeshInstance3D).material_override
				if _mm2 is ShaderMaterial and (_mm2 as ShaderMaterial).get_shader_parameter("macro_amount") != null:
					_tm += 1
					var _sm := _mm2 as ShaderMaterial
					match _iso:
						"macro":
							_sm.set_shader_parameter("macro_amount", 0.0)
						"detail":
							_sm.set_shader_parameter("detail_amount", 0.0)
						"road":
							_sm.set_shader_parameter("road_on", 0.0)
						"sandgain":
							_sm.set_shader_parameter("sand_gain", 1.0)
						"macroblend":
							_sm.set_shader_parameter("macro_blend", 0.0)
			print("ISO applied=", _iso, " terrain_mats=", _tm)
			var vp7 := SubViewport.new()
			vp7.size = Vector2i(960, 540)
			vp7.world_3d = H.get_world_3d()
			var cam7 := Camera3D.new()
			cam7.fov = 70.0
			cam7.near = 0.1
			cam7.far = 2000.0
			cam7.position = Vector3(278.4, 15.0, -106.1)
			vp7.add_child(cam7)
			H.add_child(vp7)
			cam7.look_at(Vector3(343.4, 7.0, -106.1), Vector3.UP)
			cam7.current = true
			vp7.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k9 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img10: Image = vp7.get_texture().get_image()
			img10.save_png("/workspace/shots/iso_%s.png" % _iso)
			print("ISO saved ", _iso, " bytes=", img10.get_data().size())
		if OS.get_cmdline_user_args().has("--ringcam"):
			# ٢٩-١٢ (main ٣:٢٥): كاميرا كادر الحلقات بالحرف من الباني.
			var _ps2 := DirectionalLight3D.new()
			_ps2.name = "ProbeSun"
			_ps2.rotation_degrees = Vector3(-30.0, 42.0, 0)
			_ps2.light_energy = 1.45
			H.add_child(_ps2)
			for _we5 in H.get_tree().root.find_children("*", "WorldEnvironment", true, false):
				var _wev5 := _we5 as WorldEnvironment
				if _wev5.environment != null:
					_wev5.environment.tonemap_white = 2.5
					_wev5.environment.tonemap_exposure = 1.60
					_wev5.environment.ambient_light_energy = 0.90
					_wev5.environment.ssao_enabled = true
					break
			# ٢٩-١٢ (main ٣:٣٣): عزل طبقة الطريق/الأحياء على نفس الكاميرا.
			if OS.get_cmdline_user_args().has("--noroad2"):
				var _nr := 0
				for _mn3 in H.get_tree().root.find_children("*", "MeshInstance3D", true, false):
					var _mm3 := (_mn3 as MeshInstance3D).material_override
					if _mm3 is ShaderMaterial and (_mm3 as ShaderMaterial).get_shader_parameter("road_on") != null:
						(_mm3 as ShaderMaterial).set_shader_parameter("road_on", 0.0)
						_nr += 1
				print("NOROAD2 mats=", _nr)
			var vp6 := SubViewport.new()
			vp6.size = Vector2i(960, 540)
			vp6.world_3d = H.get_world_3d()
			var cam6 := Camera3D.new()
			cam6.fov = 70.0
			cam6.near = 0.1
			cam6.far = 2000.0
			cam6.position = Vector3(278.4, 15.0, -106.1)
			vp6.add_child(cam6)
			H.add_child(vp6)
			cam6.look_at(Vector3(343.4, 7.0, -106.1), Vector3.UP)
			cam6.current = true
			vp6.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k8 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img9: Image = vp6.get_texture().get_image()
			img9.save_png("/workspace/shots/ring_cam.png")
			print("RINGCAM saved cam=", cam6.position, " bytes=", img9.get_data().size())
		if OS.get_cmdline_user_args().has("--roadlum"):
			# ٢٩-١٢ (main ٣:٤٥): الطريق بياخد الأسفلت ولا لأ، وأغمق من الرمل بكام.
			var _gm7: ShaderMaterial = H.mats["ground"] as ShaderMaterial
			var _ra7 = _gm7.get_shader_parameter("road_alb")
			var _matnm := "none"
			var _bound := false
			if _ra7 != null:
				_bound = true
				_matnm = str((_ra7 as Texture2D).resource_path).get_file()
				if _matnm == "":
					_matnm = "runtime_ImageTexture"
			# ٢٩-١٢ (main ٣:٥٧): تلاشي التفصيلة بالمسافة — الرقم من نفس معادلة الشيدر.
			var _dn := 1.0
			var _df := 0.0
			var _sm := func(d: float) -> float:
				var t := clampf((d - 25.0) / 145.0, 0.0, 1.0)
				return t * t * (3.0 - 2.0 * t)
			_dn = 1.0 - _sm.call(10.0)
			_df = 1.0 - _sm.call(100.0)
			print("ROAD_FADE near_k=", snappedf(_dn, 0.01), " far_k=", snappedf(_df, 0.01), " far_floor=", snappedf(0.35 + 0.65 * _df, 0.01), " drop_pct=", snappedf(100.0 * (1.0 - (0.35 + 0.65 * _df) / maxf(_dn, 0.001)), 0.01), " smooth=25..170 warp=on boost=1.00")
			print("GROUND_ROAD mat=", _matnm, " bound=", _bound, " road_on=", _gm7.get_shader_parameter("road_on"), " scale=", _gm7.get_shader_parameter("road_scale"), " tint_sand=", _gm7.get_shader_parameter("tint_sand"))
			if _bound:
				var _ti: Image = (_ra7 as Texture2D).get_image()
				if _ti != null:
					var _s7 := 0.0
					var _n7 := 0
					for _y7 in range(0, _ti.get_height(), 7):
						for _x7 in range(0, _ti.get_width(), 7):
							var _c7 := _ti.get_pixel(_x7, _y7)
							_s7 += (_c7.r + _c7.g + _c7.b) / 3.0 * 255.0
							_n7 += 1
					print("GROUND_ROAD tex_lum=", snappedf(_s7 / float(maxi(_n7, 1)), 0.01), " size=", _ti.get_width(), "x", _ti.get_height())
			var vp8 := SubViewport.new()
			vp8.size = Vector2i(640, 360)
			vp8.world_3d = H.get_world_3d()
			var cam8 := Camera3D.new()
			cam8.fov = 75.0
			cam8.near = 0.1
			cam8.far = 900.0
			cam8.position = Vector3(378.2, float(H.game.height_at(378.2, -73.8)) + 1.6, -73.8)
			vp8.add_child(cam8)
			H.add_child(vp8)
			cam8.current = true
			vp8.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k11 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var r_on: Image = vp8.get_texture().get_image()
			r_on.save_png("/workspace/shots/road_lum_on.png")
			_gm7.set_shader_parameter("road_on", 0.0)
			vp8.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k12 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var r_off: Image = vp8.get_texture().get_image()
			r_off.save_png("/workspace/shots/road_lum_off.png")
			_gm7.set_shader_parameter("road_on", 1.0)
			var _ro := 0.0
			var _rf := 0.0
			var _rn := 0
			for _yy in r_on.get_height():
				for _xx in r_on.get_width():
					var _co: Color = r_on.get_pixel(_xx, _yy)
					var _cf: Color = r_off.get_pixel(_xx, _yy)
					var _yo := (_co.r + _co.g + _co.b) / 3.0 * 255.0
					var _yf := (_cf.r + _cf.g + _cf.b) / 3.0 * 255.0
					if absf(_yo - _yf) > 2.0:
						_ro += _yo
						_rf += _yf
						_rn += 1
			var _mro := _ro / float(maxi(_rn, 1))
			var _mrf := _rf / float(maxi(_rn, 1))
			print("GROUND_ROAD_LUM road_px=", _rn, " road_lum=", snappedf(_mro, 0.01), " sand_lum=", snappedf(_mrf, 0.01), " ratio=", snappedf(_mro / maxf(_mrf, 0.001), 0.001), " pct_darker=", snappedf(100.0 * (_mrf - _mro) / maxf(_mrf, 0.001), 0.01))
		if OS.get_cmdline_user_args().has("--csshot"):
			# ٢٩-١٢ (main ٣:٣٩): ظل التلامس — نفس الكادر مرتين: الظل شغّال ومطفي، والفرق رقم.
			var _ps3 := DirectionalLight3D.new()
			_ps3.name = "ProbeSun"
			_ps3.rotation_degrees = Vector3(-30.0, 42.0, 0)
			_ps3.light_energy = 1.45
			H.add_child(_ps3)
			for _we6 in H.get_tree().root.find_children("*", "WorldEnvironment", true, false):
				var _wev6 := _we6 as WorldEnvironment
				if _wev6.environment != null:
					_wev6.environment.tonemap_white = 2.5
					_wev6.environment.tonemap_exposure = 1.60
					_wev6.environment.ambient_light_energy = 0.90
					_wev6.environment.ssao_enabled = true
					break
			var _hp3 := Vector3.ZERO
			var _hd3 := 1e9
			for _hn3 in H.find_children("TplHouse_*", "Node3D", true, false):
				var _p3: Vector3 = (_hn3 as Node3D).global_position
				var _d3 := Vector2(_p3.x - 298.4, _p3.z + 106.1).length()
				if _d3 < _hd3:
					_hd3 = _d3
					_hp3 = _p3
			print("CSSHOT house=", _hp3, " dist=", snappedf(_hd3, 0.1))
			var vp7 := SubViewport.new()
			vp7.size = Vector2i(960, 540)
			vp7.world_3d = H.get_world_3d()
			var cam7 := Camera3D.new()
			cam7.fov = 70.0
			cam7.near = 0.1
			cam7.far = 2000.0
			vp7.add_child(cam7)
			H.add_child(vp7)
			cam7.position = _hp3 + Vector3(1.2, 1.7, 7.0)
			cam7.look_at(_hp3 + Vector3(0.0, 1.0, 0.0), Vector3.UP)
			cam7.current = true
			var _csn: Node = H.get_node_or_null("contact_shadows")
			vp7.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k9 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var i_on: Image = vp7.get_texture().get_image()
			i_on.save_png("/workspace/shots/contact_on.png")
			if _csn != null:
				(_csn as Node3D).visible = false
			vp7.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k10 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var i_off: Image = vp7.get_texture().get_image()
			i_off.save_png("/workspace/shots/contact_off.png")
			var _lo := 0.0
			var _lf := 0.0
			var _cn := 0
			var _sd := 0.0
			var _np := 0
			var _w := i_on.get_width()
			var _h := i_on.get_height()
			for yy in _h:
				for xx in _w:
					var co: Color = i_on.get_pixel(xx, yy)
					var cf: Color = i_off.get_pixel(xx, yy)
					var yo := (co.r + co.g + co.b) / 3.0 * 255.0
					var yf := (cf.r + cf.g + cf.b) / 3.0 * 255.0
					_sd += absf(yo - yf)
					_np += 1
					if yy >= int(float(_h) * 0.55):
						_lo += yo
						_lf += yf
						_cn += 1
			var _mo := _lo / float(maxi(_cn, 1))
			var _mf := _lf / float(maxi(_cn, 1))
			print("CONTACT_SHADOW_DARK on_lum=", snappedf(_mo, 0.01), " off_lum=", snappedf(_mf, 0.01), " darken=", snappedf(_mf - _mo, 0.01), " pct=", snappedf(100.0 * (_mf - _mo) / maxf(_mf, 0.001), 0.01), " mean_diff=", snappedf(_sd / float(maxi(_np, 1)), 0.01))
			if _csn != null:
				(_csn as Node3D).visible = true
		if OS.get_cmdline_user_args().has("--palms"):
			# ٢٩-١٢ (main ٣:٢٤): النخل بيتبني في سطر ٧٤٦ — بعد نقطة الخروج المبكر.
			# بنبنيه هنا عشان نقيسه في نفس الرن.
			var _tp0 := Time.get_ticks_msec()
			await H._scenery.make_palms()
			print("PALMS_BUILT ms=", Time.get_ticks_msec() - _tp0)
		if OS.get_cmdline_user_args().has("--palmcount"):
			var _tr := 0
			var _fr := 0
			var _tn := 0
			var _fn := 0
			for _pn in H.get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
				var _p := _pn as MultiMeshInstance3D
				if _p.multimesh == null:
					continue
				var _nm3 := str(_p.name)
				if _nm3.begins_with("palm_trunk") or _nm3.begins_with("palm_t"):
					_tr += _p.multimesh.instance_count
					_tn += 1
				elif _nm3.begins_with("palm_fronds"):
					_fr += _p.multimesh.instance_count
					_fn += 1
			print("PALM total=", _tr, " with_fronds=", _fr, " trunk_nodes=", _tn, " frond_nodes=", _fn)
			# ٢٩-١٢ (main ٣:٢٤): أعمدة الشارع — إيه الخطوط الرفيعة اللي في الكادر؟
			var _spn: Dictionary = {}
			var _spt := 0
			for _sn in H.get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
				var _s2 := _sn as MultiMeshInstance3D
				if _s2.multimesh == null:
					continue
				var _nm4 := str(_s2.name)
				if _nm4.begins_with("palm"):
					continue
				if _nm4.begins_with("Egy") or _nm4.begins_with("World_") or _nm4.begins_with("Tpl"):
					continue
				_spn[_nm4.get_slice("_", 0)] = int(_spn.get(_nm4.get_slice("_", 0), 0)) + _s2.multimesh.instance_count
				_spt += _s2.multimesh.instance_count
			print("STREET_PROP total=", _spt, " kinds=", _spn)
			# ظل التلامس: SSAO في البيئة هو اللي بيثبّت الجسم على الأرض.
			for _we4 in H.get_tree().root.find_children("*", "WorldEnvironment", true, false):
				var _wev4 := _we4 as WorldEnvironment
				if _wev4.environment != null:
					print("CONTACT_SHADOW ssao=", _wev4.environment.ssao_enabled, " ssao_radius=", _wev4.environment.ssao_radius, " ssil=", _wev4.environment.ssil_enabled)
					break
		if OS.get_cmdline_user_args().has("--ringshot"):
			# ٢٩-١٢ (main ٣:١٢): كادر ٤٥° من فوق — الحلقات كانت بتظهر من الارتفاع.
			var _ps := DirectionalLight3D.new()
			_ps.name = "ProbeSun"
			_ps.rotation_degrees = Vector3(-55.0, 42.0, 0)
			_ps.light_energy = 0.95
			H.add_child(_ps)
			for _we3 in H.get_tree().root.find_children("*", "WorldEnvironment", true, false):
				var _wev3 := _we3 as WorldEnvironment
				if _wev3.environment != null:
					_wev3.environment.ambient_light_energy = 0.55
					break
			var vp5 := SubViewport.new()
			vp5.size = Vector2i(960, 540)
			vp5.world_3d = H.get_world_3d()
			var cam5 := Camera3D.new()
			cam5.fov = 60.0
			cam5.near = 0.5
			cam5.far = 3000.0
			# ٢٩-١٢ (main ٣:١٨): الحلقات كانت على تلة. بندوّر على أعلى نقطة ونصوّرها.
			# ٢٩-١٢ (main ٣:١٩): الحلقة القديمة كانت عند h≈17–20.5 م على ميل لطيف.
			# بندوّر على نقطة في المدى ده بميل صغير — دي المكان اللي الكود القديم
			# كان بيرسم فيه شريط صخري كنتوري.
			var _hp := Vector2(250.0, 250.0)
			var _hh := 18.0
			var _best := -9999.0
			for _sx2 in range(-600, 601, 20):
				for _sz2 in range(-600, 601, 20):
					var _fx := float(_sx2)
					var _fz := float(_sz2)
					if Vector2(_fx, _fz).length() < 200.0:
						continue
					var _h2: float = float(H.game.height_at(_fx, _fz))
					if _h2 < 17.4 or _h2 > 20.2:
						continue
					var _gx: float = float(H.game.height_at(_fx + 8.0, _fz)) - float(H.game.height_at(_fx - 8.0, _fz))
					var _gz: float = float(H.game.height_at(_fx, _fz + 8.0)) - float(H.game.height_at(_fx, _fz - 8.0))
					var _sl2: float = Vector2(_gx, _gz).length() / 16.0
					var _sc2: float = -_sl2
					if _sc2 > _best:
						_best = _sc2
						_hh = _h2
						_hp = Vector2(_fx, _fz)
			print("RINGSPOT contour=", _hp, " h=", snappedf(_hh, 0.1), " slope=", snappedf(-_best, 0.001))
			cam5.position = Vector3(_hp.x, _hh + 62.0, _hp.y + 62.0)
			vp5.add_child(cam5)
			H.add_child(vp5)
			cam5.look_at(Vector3(_hp.x, _hh, _hp.y), Vector3.UP)
			cam5.current = true
			vp5.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k7 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img8: Image = vp5.get_texture().get_image()
			img8.save_png("/workspace/shots/terrain_rings.png")
			print("RINGSHOT saved cam=", cam5.position, " bytes=", img8.get_data().size())
		if OS.get_cmdline_user_args().has("--doorsenter"):
			# ٢٩-١٢ (main ١:١٤): عدّ الأبواب اللي اللاعب يقدر يعدي منها فعلًا.
			# شعاع أفقي على ارتفاع ١٫١ م من بره البيت لجوّه — لو أول خبطة بعد مستوى
			# الباب (z<3.4 محليًا) يبقى الفتحة مفتوحة.
			var _op := 0
			var _tot2 := 0
			var _fl := 1
			var _ramps := 0
			var _houses_with_ramp := 0
			for _hn in H.find_children("TplHouse_*", "Node3D", true, false):
				var _nd := _hn as Node3D
				var _p: Vector3 = _nd.global_position
				_tot2 += 1
				var _q := PhysicsRayQueryParameters3D.create(_p + Vector3(0.0, 1.1, 5.2), _p + Vector3(0.0, 1.1, -1.5))
				var _r: Dictionary = H.get_world_3d().direct_space_state.intersect_ray(_q)
				var _open := true
				if not _r.is_empty():
					var _hz: float = (_r["position"] as Vector3).z - _p.z
					if _hz >= 3.4:
						_open = false
				if _open:
					_op += 1
				# ٢ يناير: العدّ من العقد نفسها — كل StairRamp تحت البيت، مش حساب من عدد البيوت.
				var _hr := 0
				for _c2 in _nd.find_children("StairRamp*", "Node3D", true, false):
					_ramps += 1
					_hr += 1
				if _hr > 0:
					_fl = 2
					_houses_with_ramp += 1
			print("DOORS_ENTER opened=%d of=%d floors=%d stairs=%d houses_with_stairs=%d" % [_op, _tot2, _fl, _ramps, _houses_with_ramp])
			if OS.get_cmdline_user_args().has("--houseshot"):
				# ٢ يناير: كادرين للأدلة + رقم — جوّه البيت على الدور التاني، والباب من الشارع.
				var _hs: Node3D = null
				for _hn2 in H.find_children("TplHouse_*", "Node3D", true, false):
					_hs = _hn2 as Node3D
					break
				if _hs == null:
					print("HOUSESHOT no_house")
				else:
					var _base: Vector3 = _hs.global_position
					var _top: float = _base.y
					for _mi2 in _hs.find_children("*", "MeshInstance3D", true, false):
						var _m2 := (_mi2 as MeshInstance3D)
						if _m2 == null or _m2.mesh == null:
							continue
						_top = maxf(_top, (_m2.global_transform * _m2.get_aabb()).end.y)
					var _floor2: float = _base.y + 3.2
					# رقم يثبت الدور التاني: شعاع لتحت من ارتفاع الدور — فين بيخبط؟
					var _rq := PhysicsRayQueryParameters3D.create(Vector3(_base.x, _floor2 + 1.6, _base.z), Vector3(_base.x, _base.y - 1.0, _base.z))
					var _rh: Dictionary = H.get_world_3d().direct_space_state.intersect_ray(_rq)
					var _hit_y: float = float((_rh["position"] as Vector3).y) if not _rh.is_empty() else -999.0
					print("HOUSESHOT floor2_probe house=", _hs.name, " hit_y=", snappedf(_hit_y, 0.01), " above_ground=", snappedf(_hit_y - _base.y, 0.01), " top_y=", snappedf(_top, 0.01))
					var _lamp := OmniLight3D.new()
					_lamp.omni_range = 16.0
					_lamp.light_energy = 3.0
					H.add_child(_lamp)
					var _vp := SubViewport.new()
					_vp.size = Vector2i(960, 540)
					_vp.world_3d = H.get_world_3d()
					var _cam := Camera3D.new()
					_cam.fov = 70.0
					_cam.near = 0.05
					_cam.far = 600.0
					_vp.add_child(_cam)
					H.add_child(_vp)
					_cam.current = true
					_lamp.global_position = Vector3(_base.x, _floor2 + 1.8, _base.z)
					_cam.global_position = Vector3(_base.x, _floor2 + 1.55, _base.z + 2.4)
					_cam.look_at(Vector3(_base.x, _floor2 + 1.2, _base.z - 3.0), Vector3.UP)
					_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
					for _k9 in 3:
						await H.game.get_tree().process_frame
					await RenderingServer.frame_post_draw
					var _img1: Image = _vp.get_texture().get_image()
					_img1.save_png("/workspace/shots/house_floor2.png")
					print("HOUSESHOT floor2 cam_y=", snappedf(_cam.global_position.y, 0.01), " bytes=", _img1.get_data().size())
					_lamp.global_position = Vector3(_base.x, _base.y + 3.0, _base.z + 6.0)
					# ٢-١-٢٧ (main ٤:١٧): الكادر ده طلع حيطة بني فلات — لون واحد ٣٣١٣٩٣ من ٥١٨٤٠٠ بكسل
					# (٦٣٫٩٪) وحجم الـPNG ٤٠٧٤ بايت. الكاميرا كانت على z+11 ثابتة، والبيوت بتتبني
					# بمسافة min_spacing=12.0 — يعني ممكن تبقى جوّه مبنى تاني. بدل رقم ثابت: بنجرّب
					# مسافات من 9.0 لـ3.9، وبناخد أول مسافة مفيش حاجة في أول ٢ متر جوّامها،
					# وبنطبع كل محاولة بأول جسم خبط فيه ومسافته — قياس مش تجربة.
					var _look := Vector3(_base.x, _base.y + 1.4, _base.z + 3.0)
					var _pick_d := -1.0
					var _pick_hit := "-"
					var _dd := 9.0
					while _dd >= 3.9:
						var _cp := Vector3(_base.x, _base.y + 1.7, _base.z + _dd)
						var _dir := (_look - _cp).normalized()
						var _pq := PhysicsRayQueryParameters3D.create(_cp, _cp + _dir * 2.0)
						var _pr: Dictionary = H.get_world_3d().direct_space_state.intersect_ray(_pq)
						var _blocked := not _pr.is_empty()
						var _nm := "-"
						var _hm := -1.0
						if _blocked:
							var _col = _pr["collider"]
							_nm = str((_col as Node).name) if _col is Node else str(_col)
							_hm = snappedf(_cp.distance_to(_pr["position"] as Vector3), 0.01)
						print("HOUSESHOT door_probe dist=", snappedf(_dd, 0.1), " blocked=", str(_blocked), " hit=", _nm, " hit_m=", _hm)
						if not _blocked and _pick_d < 0.0:
							_pick_d = _dd
							_pick_hit = _nm
						_dd -= 1.0
					if _pick_d < 0.0:
						_pick_d = 9.0
						print("HOUSESHOT door_pick none_clear fallback=", snappedf(_pick_d, 0.1))
					else:
						print("HOUSESHOT door_pick dist=", snappedf(_pick_d, 0.1), " first_hit=", _pick_hit)
					_cam.global_position = Vector3(_base.x, _base.y + 1.7, _base.z + _pick_d)
					_cam.look_at(_look, Vector3.UP)
					_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
					for _k10 in 3:
						await H.game.get_tree().process_frame
					await RenderingServer.frame_post_draw
					var _img2: Image = _vp.get_texture().get_image()
					_img2.save_png("/workspace/shots/house_door.png")
					print("HOUSESHOT door cam=", _cam.global_position, " bytes=", _img2.get_data().size())
					_lamp.queue_free()
		if OS.get_cmdline_user_args().has("--interiormats"):
			# ٢٩-١٢ (main ٩:٣٢): الحيطة البرتقالي الفلات — بنسمّيها ونقول خامتها.
			var _ix := 300.0
			var _iz := -100.0
			var _igy: float = float(H.game.height_at(_ix, _iz))
			H._interior.make_type("سكني", Vector3(_ix, _igy + 0.25, _iz), "probe")
			var _root2: Node = null
			for _cn2 in H.find_children("Landmark_*", "Node3D", true, false):
				_root2 = _cn2
				break
			var _nw := 0
			var _nt := 0
			var _names: Array = []
			if _root2 != null:
				for _mi2 in _root2.find_children("*", "MeshInstance3D", true, false):
					var _m2 := _mi2 as MeshInstance3D
					var _mat2 := _m2.material_override
					var _lab := "none"
					var _hastex := false
					if _mat2 is StandardMaterial3D:
						var _bm2 := _mat2 as StandardMaterial3D
						_hastex = _bm2.albedo_texture != null
						var _tp := "null"
						if _bm2.albedo_texture != null:
							_tp = _bm2.albedo_texture.resource_path
						_lab = "tex=%s tri=%s uv=%.2f col=%s" % [_tp.get_file(), str(_bm2.uv1_triplanar), _bm2.uv1_scale.x, str(_bm2.albedo_color)]
					elif _mat2 == null:
						_lab = "NO_MATERIAL"
					else:
						_lab = "other:" + _mat2.get_class()
						_hastex = true
					_nw += 1
					if _hastex:
						_nt += 1
					_names.append(str(_m2.name) + " -> " + _lab)
			print("INTERIOR_MATS walls=", _nw, " textured=", _nt, " flat=", _nw - _nt)
			for _nm2 in _names:
				print("INTERIOR_MAT ", _nm2)
		if OS.get_cmdline_user_args().has("--stairclimb"):
			# ٢٩-١٢ (main ٩:٢٠): السلم بيتعمل بـ`_box(..., false)` — يعني مفيش كوليدر.
			# بنقيسها مرتين: شعاع على كل درجة، وكبسولة حقيقية بتحاول تطلع ٣ ثواني.
			var _sx := 300.0
			var _sz := -100.0
			var _sgy: float = float(H.game.height_at(_sx, _sz))
			H._interior.make_type("سكني", Vector3(_sx, _sgy + 0.25, _sz), "probe")
			await H.game.get_tree().process_frame
			await H.game.get_tree().physics_frame
			var _sh := 0
			for _s in 10:
				var _px := _sx + 3.3
				var _pz := _sz + 3.5 - 0.6 - 0.32 * float(_s)
				var _py := _sgy + 0.25 + 0.18 * float(_s + 1)
				var _q := PhysicsRayQueryParameters3D.create(Vector3(_px, _py + 1.5, _pz), Vector3(_px, _py - 0.6, _pz))
				var _r: Dictionary = H.get_world_3d().direct_space_state.intersect_ray(_q)
				var _hn2 := "none"
				if not _r.is_empty():
					_hn2 = str((_r.get("collider") as Node).name)
					_sh += 1
				print("STAIRPROBE step=%d expect_y=%.2f hit=%s" % [_s, _py, _hn2])
			print("STAIRRAY steps=10 hits=", _sh)
			var _body := CharacterBody3D.new()
			var _cs := CollisionShape3D.new()
			var _cap := CapsuleShape3D.new()
			_cap.radius = 0.35
			_cap.height = 1.7
			_cs.shape = _cap
			_body.add_child(_cs)
			_body.position = Vector3(_sx + 3.3, _sgy + 0.25 + 0.95, _sz + 2.75)
			H.add_child(_body)
			var _start_y: float = _body.position.y
			var _top_y := _start_y
			var _mid := Vector3.ZERO
			for _f in 180:
				if _f == 90:
					_mid = _body.position
				_body.velocity.y -= 9.8 * (1.0 / 60.0)
				_body.velocity.x = 0.0
				_body.velocity.z = -1.6
				_body.move_and_slide()
				_top_y = maxf(_top_y, _body.position.y)
			print("STAIRCLIMB start_y=%.2f end_y=%.2f max_y=%.2f delta=%.2f reached_floor2=%s steps=10" % [_start_y, _body.position.y, _top_y, _top_y - _start_y, str((_top_y - _start_y) > 2.5)])
			# ٢٩-١٢ (main ٩:٢٧): كادرين للمهند — من عين اللاعب على الدور التاني، والباب من بره.
			var _psun := DirectionalLight3D.new()
			_psun.name = "ProbeSun"
			_psun.rotation_degrees = Vector3(-72.0, 42.0, 0)
			_psun.light_energy = 1.45
			_psun.shadow_enabled = true
			H.add_child(_psun)
			for _we2 in H.get_tree().root.find_children("*", "WorldEnvironment", true, false):
				var _wev2 := _we2 as WorldEnvironment
				if _wev2.environment != null:
					_wev2.environment.ambient_light_energy = 1.0
					_wev2.environment.background_energy_multiplier = 1.2
					break
			var vp4 := SubViewport.new()
			vp4.size = Vector2i(960, 540)
			vp4.world_3d = H.get_world_3d()
			var cam4 := Camera3D.new()
			cam4.fov = 70.0
			cam4.near = 0.05
			cam4.far = 400.0
			vp4.add_child(cam4)
			H.add_child(vp4)
			cam4.current = true
			# ٢٩-١٢ (main ٩:٤٠): هل البرتقالي الفلات ده من البيت ولا من مباني البلدة؟
			if OS.get_cmdline_user_args().has("--notown"):
				var _tn := 0
				for _tv in H.get_tree().root.find_children("EgyTown_*", "MultiMeshInstance3D", true, false):
					(_tv as Node3D).visible = false
					_tn += 1
				print("NOTOWN hidden=", _tn)
			# إضاءة للكادرين — جوّه البيت معتم.
			var _fl := OmniLight3D.new()
			_fl.omni_range = 14.0
			_fl.light_energy = 3.0
			_fl.light_color = Color(1.0, 0.96, 0.90)
			H.add_child(_fl)
			# كادر ١: واقف على الدور التاني في وسط البيت، باصص على فتحة السلم.
			var _f2y: float = _sgy + 0.25 + 3.0 + 1.62
			cam4.position = Vector3(_sx + 3.3, _f2y - 0.15, _sz - 0.5)
			cam4.look_at(Vector3(_sx + 3.3, _f2y - 2.6, _sz + 3.2), Vector3.UP)
			_fl.position = cam4.position + Vector3(0.0, 0.6, 0.0)
			vp4.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k4 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img5: Image = vp4.get_texture().get_image()
			img5.save_png("/workspace/shots/house_floor2.png")
			print("FLOOR2SHOT saved cam=", cam4.position)
			# كادر ٢: الباب من بره.
			# كادر ٢: الباب من بره — بناخد موضع الحلق من العقدة نفسها مش بحساب.
			var _dp := Vector3(_sx, _sgy + 0.25 + 1.10, _sz + 3.5)
			for _jn in H.find_children("DoorJamb_L", "MeshInstance3D", true, false):
				_dp = (_jn as MeshInstance3D).global_position
				print("DOORPOS ", _dp)
				break
			cam4.position = _dp + Vector3(1.2, 0.45, 4.2)
			cam4.look_at(_dp + Vector3(0.0, 0.0, 0.0), Vector3.UP)
			_fl.position = cam4.position + Vector3(0.0, 0.8, 0.5)
			vp4.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k5 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img6: Image = vp4.get_texture().get_image()
			img6.save_png("/workspace/shots/house_door.png")
			print("DOORSHOT saved cam=", cam4.position)
			# كادر ٣: اللاعب نص السلم — الدور التاني والفتحة فوقه.
			# موضع ثابت جوّه الدور الأرضي جنب السلم — مش متغيّر مع الكبسولة.
			# من أول السلم باصص لفوق، والنور من فتحة السلم بينزل على الدرج.
			cam4.position = Vector3(_sx + 3.3, _sgy + 0.25 + 1.55, _sz + 3.05)
			cam4.look_at(Vector3(_sx + 3.3, _sgy + 0.25 + 3.60, _sz - 1.2), Vector3.UP)
			# نور ورا الكاميرا بيضرب على وجوه الدرج (الرايزر) اللي كانت سودة.
			_fl.position = cam4.position + Vector3(0.0, 0.9, 1.9)
			_fl.light_energy = 8.0
			_fl.omni_range = 20.0
			_fl.light_energy = 6.0
			_fl.omni_range = 18.0
			vp4.render_target_update_mode = SubViewport.UPDATE_ONCE
			for _k6 in 3:
				await H.game.get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img7: Image = vp4.get_texture().get_image()
			img7.save_png("/workspace/shots/house_stairs.png")
			print("HOUSE_FRAME floors=2 stairs_delta=%.2f cam=inside path=/workspace/shots/house_stairs.png bytes=%d" % [_top_y - _start_y, img7.get_data().size()])
		H.game.get_tree().quit()
		return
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
	# ٣٠-١٢ (main ٩:١٠): الأرض بقت أبيض ٢٥٥,٢٥٥,٢٥٥. الميكانيزم: لو road_mask مش محمّل،
	# texture() بترجع أبيض ⇒ rm=1 ⇒ road_k=1 على كل الخريطة، ولو road_alb كمان ناقص ⇒
	# road_c=1.8 أبيض. الحراسة: مسار الطريق يقفل لو أي واحد من الاتنين ناقص.
	var _gmG = H.mats.get("ground")
	if _gmG is ShaderMaterial:
		var _maskG = (_gmG as ShaderMaterial).get_shader_parameter("road_mask")
		var _albG = (_gmG as ShaderMaterial).get_shader_parameter("road_alb")
		var _onG = (_gmG as ShaderMaterial).get_shader_parameter("road_on")
		if _maskG == null or _albG == null:
			(_gmG as ShaderMaterial).set_shader_parameter("road_on", 0.0)
		# ٣٠-١٢: نفس المشكلة في طبقة الماكرو: لو macro_alb ناقص، _ml=1 ⇒ ×1.34 تفتيح.
		# ٣٠-١٢ (main): الحراسة كانت على macro_amount — وده uniform تاني خالص (ضجيج
		# الماكرو)، فمبارحش الطبقة اللي بتفتّح ×1.323. اللي بيتحرّس بقى macro_blend.
		var _macG = (_gmG as ShaderMaterial).get_shader_parameter("macro_alb")
		if _macG == null:
			(_gmG as ShaderMaterial).set_shader_parameter("macro_blend", 0.0)
		print("MACRO_GUARD macro_alb=", ("ok" if _macG != null else "null"), " macro_blend_after=", (_gmG as ShaderMaterial).get_shader_parameter("macro_blend"))
		print("ROAD_GUARD mask=", ("ok" if _maskG != null else "null"), " alb=", ("ok" if _albG != null else "null"), " road_on_before=", _onG, " road_on_after=", (_gmG as ShaderMaterial).get_shader_parameter("road_on"))
	if OS.get_cmdline_user_args().has("--wallprobe"):
		await _step("wallprobe", _kit_mod.wallprobe)
		H.game.get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--gclip"):
		await _step("sand_clip", _kit_mod.sand_clip)
		H.game.get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--siteprobe"):
		await _step("siteprobe", _kit_mod.siteprobe)
		H.game.get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--ncount2"):
		await _step("nodecount2", _kit_mod.nodecount)
		H.game.get_tree().quit()
		return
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
	if OS.get_cmdline_user_args().has("--surfprobe"):
		_surfprobe()
		return
	if OS.get_cmdline_user_args().has("--roadclose"):
		_roadclose()
		return
	if OS.get_cmdline_user_args().has("--expoab"):
		_expoab()
		return
	if OS.get_cmdline_user_args().has("--matscan"):
		_matscan()
		return
	if OS.get_cmdline_user_args().has("--entercheck"):
		_entercheck()
		return
	if OS.get_cmdline_user_args().has("--buildtypes"):
		H._interior.make_all_types()
		H._interior.make_landmarks()
		if not OS.get_cmdline_user_args().has("--shots"):
			H.game.get_tree().quit()
			return
	if OS.get_cmdline_user_args().has("--housetypes"):
		_housetypes()
		return
	if OS.get_cmdline_user_args().has("--castcount"):
		_castcount()
		return
	if OS.get_cmdline_user_args().has("--sunprint"):
		_sunprint()
		return
	if OS.get_cmdline_user_args().has("--heightray"):
		_heightray()
		return
	if OS.get_cmdline_user_args().has("--horizon4"):
		_horizon4()
		return
	if OS.get_cmdline_user_args().has("--heightdiff"):
		_heightdiff()
		return
	if OS.get_cmdline_user_args().has("--extentprobe"):
		_extentprobe()
		return
	if OS.get_cmdline_user_args().has("--rayprobe"):
		_rayprobe()
		return
	if OS.get_cmdline_user_args().has("--heightedge"):
		print("HEIGHTEDGE h250=%.2f h260=%.2f h270=%.2f h280=%.2f h300=%.2f h400=%.2f" % [H.game.height_at(0.0, 250.0), H.game.height_at(0.0, 260.0), H.game.height_at(0.0, 270.0), H.game.height_at(0.0, 280.0), H.game.height_at(0.0, 300.0), H.game.height_at(0.0, 400.0)])
		H.game.get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--fogtest"):
		_fogtest()
		return
	if OS.get_cmdline_user_args().has("--roadtop"):
		_roadtop()
		return
	if OS.get_cmdline_user_args().has("--pixprobe"):
		_pixprobe()
		return
	# ٢٩-١٢: قياس أثر فك الدمج — عدد العُقد والـdraw calls قبل/بعد دالة الدمج.
	if OS.get_cmdline_user_args().has("--mergetest"):
		_mergetest()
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
		var _ra = _gmd.get_shader_parameter("road_alb")
		print("PIXPROBE road_alb_path=", ("NONE" if _ra == null else str((_ra as Texture2D).resource_path)))
		print("PIXPROBE mat_id=", _gmd.get_instance_id(), " road_on=", _gmd.get_shader_parameter("road_on"),
			" mask=", _gmd.get_shader_parameter("road_mask") != null)
	for _tn in H.find_children("*", "MeshInstance3D", true, false):
		var _tmi := _tn as MeshInstance3D
		if _tmi.material_override == H.mats["ground"]:
			print("PIXPROBE terrain_uses_mat id=", (_tmi.material_override as Material).get_instance_id())
			break
	if OS.get_cmdline_user_args().has("--fogred"):
		var _e3: Environment = H.get_world_3d().environment
		if _e3 != null:
			_e3.fog_light_color = Color(1.0, 0.0, 0.0)
			print("PIXPROBE fog_red=1")
	if OS.get_cmdline_user_args().has("--nofog"):
		var _e2: Environment = H.get_world_3d().environment
		if _e2 != null:
			_e2.fog_enabled = false
			print("PIXPROBE fog_disabled_for_test=1")
	if OS.get_cmdline_user_args().has("--shadow40"):
		for _sn5 in H.get_tree().get_nodes_in_group("sun"):
			var _d5: DirectionalLight3D = _sn5 as DirectionalLight3D
			if _d5 != null:
				_d5.directional_shadow_max_distance = 40.0
				print("SHADOW40 max_distance=40")
	if OS.get_cmdline_user_args().has("--atlas8192"):
		RenderingServer.directional_shadow_atlas_set_size(8192, false)
		print("ATLAS8192 set=8192")
	if OS.get_cmdline_user_args().has("--sunflip"):
		for _sn4 in H.get_tree().get_nodes_in_group("sun"):
			var _d4: DirectionalLight3D = _sn4 as DirectionalLight3D
			if _d4 != null:
				_d4.rotation_degrees = Vector3(-38.0, 222.0, 0.0)
				print("SUNFLIP rot=(-38,222,0)")
	if OS.get_cmdline_user_args().has("--shadow160"):
		for _sn2 in H.get_tree().get_nodes_in_group("sun"):
			var _d2: DirectionalLight3D = _sn2 as DirectionalLight3D
			if _d2 != null:
				_d2.directional_shadow_max_distance = 160.0
				_d2.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				print("SHADOW160 max_distance=160 mode=4SPLITS")
	if OS.get_cmdline_user_args().has("--dimlight"):
		var _e4: Environment = H.get_world_3d().environment
		if _e4 != null:
			_e4.tonemap_exposure = 0.76
		for _sn in H.get_tree().get_nodes_in_group("sun"):
			var _dl: DirectionalLight3D = _sn as DirectionalLight3D
			if _dl != null:
				_dl.light_energy = 1.15
				print("DIMLIGHT sun_energy=1.15 exposure=0.76")
	if OS.get_cmdline_user_args().has("--noroad"):
		var _gm2: ShaderMaterial = H.mats["ground"] as ShaderMaterial
		if _gm2 != null:
			_gm2.set_shader_parameter("road_on", 0.0)
			print("PIXPROBE road_on=0")
	if OS.get_cmdline_user_args().has("--pixtown"):
		if OS.get_cmdline_user_args().has("--buildtypes"):
			cam.position = Vector3(-185.0, float(H.game.height_at(-185.0, 40.0)) + 26.0, 78.0)
		else:
			cam.position = Vector3(298.5, float(H.game.height_at(298.5, -106.0)) + 1.7, -106.0)
	if OS.get_cmdline_user_args().has("--pixhorizon"):
		if OS.get_cmdline_user_args().has("--buildtypes"):
			cam.position = Vector3(-185.0, float(H.game.height_at(-185.0, 40.0)) + 26.0, 78.0)
		else:
			cam.position = Vector3(298.5, float(H.game.height_at(298.5, -106.0)) + 1.7, -106.0)
	if OS.get_cmdline_user_args().has("--pixroad"):
		cam.position = Vector3(-40.0, float(H.game.height_at(-40.0, -660.0)) + 1.6, -660.0)
	if OS.get_cmdline_user_args().has("--pixsand"):
		cam.position = Vector3(-430.0, float(H.game.height_at(-430.0, -480.0)) + 1.6, -480.0)
	vp.add_child(cam)
	H.add_child(vp)
	cam.look_at(Vector3(430.0, float(H.game.height_at(430.0, -40.0)) + 0.2, -40.0), Vector3.UP)
	if OS.get_cmdline_user_args().has("--pixtown"):
		cam.look_at(Vector3(298.5, float(H.game.height_at(298.5, -106.0)) + 1.7, -106.0) + Vector3(0.35, 0.0, -1.0), Vector3.UP)
	if OS.get_cmdline_user_args().has("--pixhorizon"):
		if OS.get_cmdline_user_args().has("--buildtypes"):
			cam.look_at(Vector3(-185.0, float(H.game.height_at(-185.0, 40.0)), 40.0), Vector3.UP)
		else:
			cam.look_at(Vector3(298.5, float(H.game.height_at(298.5, -106.0)) + 1.7, -106.0) + Vector3(0.3, 0.0, -1.0), Vector3.UP)
	if OS.get_cmdline_user_args().has("--pixroad"):
		cam.look_at(Vector3(120.0, float(H.game.height_at(120.0, -666.0)) + 1.0, -666.0), Vector3.UP)
	if OS.get_cmdline_user_args().has("--pixsand"):
		cam.look_at(Vector3(-380.0, float(H.game.height_at(-380.0, -560.0)) + 1.0, -560.0), Vector3.UP)
	cam.current = true
	if OS.get_cmdline_user_args().has("--roadclose"):
		cam.position = Vector3(-40.0, float(H.game.height_at(-40.0, -660.0)) + 2.4, -660.0)
		cam.look_at(Vector3(-36.0, float(H.game.height_at(-36.0, -654.0)), -654.0), Vector3.UP)
	if OS.get_cmdline_user_args().has("--roadtop"):
		cam.fov = 60.0
		cam.near = 1.0
		cam.far = 2000.0
		cam.position = Vector3(325.0, 640.0, 0.0)
		cam.look_at(Vector3(325.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0))
	cam.current = true
	if OS.get_cmdline_user_args().has("--rayprobe"):
		var _space: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
		for _pt in [Vector2(40, 186), Vector2(40, 182), Vector2(600, 186), Vector2(600, 182)]:
			var _o: Vector3 = cam.project_ray_origin(_pt)
			var _d: Vector3 = cam.project_ray_normal(_pt)
			var _q := PhysicsRayQueryParameters3D.create(_o, _o + _d * 4000.0)
			var _h := _space.intersect_ray(_q)
			if _h.is_empty():
				print("HIT px=%s MISS (سما)" % str(_pt))
			else:
				var _mi: Node = _h["collider"] as Node
				var _nm := "?"
				var _mat := "none"
				var _fog := "-"
				if _mi != null:
					_nm = str(_mi.get_parent().name) + "/" + str(_mi.name) if _mi.get_parent() != null else str(_mi.name)
					if _mi is MeshInstance3D:
						var _m3: MeshInstance3D = _mi
						var _mm: Material = _m3.material_override
						if _mm == null and _m3.mesh != null and _m3.mesh.get_surface_count() > 0:
							_mm = _m3.get_surface_override_material(0)
							if _mm == null:
								_mm = _m3.mesh.surface_get_material(0)
						if _mm != null:
							_mat = _mm.get_class()
							if _mm is BaseMaterial3D:
								_fog = str((_mm as BaseMaterial3D).fog_enabled)
				print("HIT px=%s mesh=%s dist=%.1f mat=%s fog_enabled=%s pos=%s" % [str(_pt), _nm, float(_h["position"].distance_to(_o)), _mat, _fog, str(_h["position"])])
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for _k in 2:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	if OS.get_cmdline_user_args().has("--pixroad"):
		img.save_png("/workspace/shots/road_on.png" if not OS.get_cmdline_user_args().has("--noroad") else "/workspace/shots/road_off.png")
	if OS.get_cmdline_user_args().has("--pixtown"):
		img.save_png("/workspace/shots/town_eye_dim.png" if OS.get_cmdline_user_args().has("--dimlight") else "/workspace/shots/town_eye.png")
	elif OS.get_cmdline_user_args().has("--pixhorizon"):
		img.save_png("/workspace/shots/types6.png" if OS.get_cmdline_user_args().has("--buildtypes") else ("/workspace/shots/town_eye_s40.png" if OS.get_cmdline_user_args().has("--shadow40") else ("/workspace/shots/town_eye_atlas8k.png" if OS.get_cmdline_user_args().has("--atlas8192") else ("/workspace/shots/town_eye_flip.png" if OS.get_cmdline_user_args().has("--sunflip") else ("/workspace/shots/town_eye_s160.png" if OS.get_cmdline_user_args().has("--shadow160") else ("/workspace/shots/town_eye_dim.png" if OS.get_cmdline_user_args().has("--dimlight") else "/workspace/shots/town_eye.png"))))))
	elif OS.get_cmdline_user_args().has("--roadclose"):
		img.save_png("/workspace/shots/road_close.png")
	elif OS.get_cmdline_user_args().has("--roadtop"):
		img.save_png("/workspace/shots/road_top.png")
	elif OS.get_cmdline_user_args().has("--pixroad"):
		img.save_png("/workspace/shots/road_fogred.png" if OS.get_cmdline_user_args().has("--fogred") else ("/workspace/shots/road_nofog.png" if OS.get_cmdline_user_args().has("--nofog") else ("/workspace/shots/road_on.png" if not OS.get_cmdline_user_args().has("--noroad") else "/workspace/shots/road_off.png")))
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


# ٢٩-١٢ (main ١:٢٣): تشخيص السطح اللي الكاميرا شايفاه — أسماء كاملة ومسارات خامات. مفيش إصلاح هنا.
func _surfprobe() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		await H.game.get_tree().process_frame
		if H.game != null and H.game.player != null:
			break
	for _i in 8:
		await H.game.get_tree().process_frame
	var cam_pos := Vector3(-40.0, float(H.game.height_at(-40.0, -660.0)) + 1.6, -660.0)
	print("SURF cam=", cam_pos, " ground_h=", snappedf(float(H.game.height_at(-40.0, -660.0)), 0.01))
	var space: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(cam_pos, cam_pos - Vector3(0.0, 200.0, 0.0))
	var r: Dictionary = space.intersect_ray(q)
	if r.is_empty():
		print("SURF ray=none")
	else:
		var col: Node = r.get("collider") as Node
		print("SURF ray_hit path=", col.get_path(), " type=", col.get_class(),
			" is_static=", col is StaticBody3D, " pos=", r.get("position"))
		var par: Node = col.get_parent()
		print("SURF collider_parent=", (par.get_path() if par != null else "-"), " parent_type=", (par.get_class() if par != null else "-"))
	# كل الميش اللي الـAABB بتاعها شاملة النقطة
	var pt := Vector3(-40.0, float(H.game.height_at(-40.0, -660.0)), -660.0)
	var hits: Array = []
	var total := 0
	var _root: Node = H.game.get_tree().current_scene
	for n in _root.find_children("*", "MeshInstance3D", true, false):
		total += 1
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
		if ab.has_point(pt) or ab.has_point(pt + Vector3(0, 1.5, 0)):
			hits.append([mi.global_position.y, mi, ab])
	print("SURF mesh_total=", total, " containing_point=", hits.size())
	print("SURF draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		" prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		" nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	hits.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	for h in hits.slice(0, 10):
		var mi2: MeshInstance3D = h[1]
		var ab2: AABB = h[2]
		var mo: String = "-"
		if mi2.material_override != null:
			mo = String(mi2.material_override.resource_path)
		var sm: String = "-"
		if mi2.mesh.get_surface_count() > 0:
			var m0: Material = mi2.mesh.surface_get_material(0)
			if m0 != null:
				sm = String(m0.resource_path)
		var _mat: Material = mi2.material_override
		if _mat == null and mi2.mesh.get_surface_count() > 0:
			_mat = mi2.mesh.surface_get_material(0)
		var _cls := "-"
		var _mp := "-"
		var _sp3 := "-"
		if _mat != null:
			_cls = _mat.get_class()
			_mp = String(_mat.resource_path)
			if _mat is ShaderMaterial and (_mat as ShaderMaterial).shader != null:
				_sp3 = String((_mat as ShaderMaterial).shader.resource_path)
		print("SURF MATCLS path=", mi2.get_path(), " class=", _cls, " mat_path=", _mp, " shader_path=", _sp3)
		print("SURF mesh path=", mi2.get_path(), " visible=", mi2.visible, " y=", snappedf(mi2.global_position.y, 0.01),
			" aabb=", ab2.size, " mesh_res=", String(mi2.mesh.resource_path), " override=", mo, " surf0_mat=", sm)
	# أي نود اسمه فيه terrain
	var tn: Array = []
	for n2 in H.find_children("*", "", true, false):
		var nm := String((n2 as Node).name).to_lower()
		if nm.contains("terrain"):
			tn.append([(n2 as Node).get_path(), (n2 as Node).get_class(), (n2 as Node3D).global_position if n2 is Node3D else Vector3.ZERO])
	print("SURF ground_mat_id=", (H.mats["ground"] as Material).get_instance_id() if H.mats["ground"] != null else -1)
	var _tc := 0
	for n3 in H.find_children("*", "MeshInstance3D", true, false):
		var mi3 := n3 as MeshInstance3D
		if String(mi3.name).begins_with("TerrainChunk"):
			_tc += 1
			if _tc <= 3:
				print("SURF chunk name=", mi3.name, " override_id=", (mi3.material_override.get_instance_id() if mi3.material_override != null else -1),
					" visible=", mi3.visible, " range=", mi3.visibility_range_begin, "-", mi3.visibility_range_end)
	print("SURF terrain_chunks=", _tc)
	for n4 in H.find_children("*", "MeshInstance3D", true, false):
		var mi4 := n4 as MeshInstance3D
		if String(mi4.name).begins_with("WorldMerged"):
			var vc := 0
			if mi4.mesh != null:
				for si in mi4.mesh.get_surface_count():
					vc += mi4.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX].size()
			print("SURF merged name=", mi4.name, " override_id=", (mi4.material_override.get_instance_id() if mi4.material_override != null else -1),
				" verts=", vc, " surfaces=", (mi4.mesh.get_surface_count() if mi4.mesh != null else -1), " aabb=", (mi4.mesh.get_aabb().size if mi4.mesh != null else Vector3.ZERO))
	print("SURF terrain_named_nodes=", tn.size())
	for t2 in tn.slice(0, 8):
		print("SURF terrain_node path=", t2[0], " type=", t2[1], " pos=", t2[2])
	H.game.get_tree().quit()

func _mergetest() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000:
		await H.game.get_tree().process_frame
		if H.get_tree().get_nodes_in_group("sun").size() > 0:
			break
	for _i in range(8):
		await H.game.get_tree().process_frame
	var root: Node = H.game.get_tree().current_scene
	var mi := 0
	var world_named := 0
	var chunk_named := 0
	var other := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			mi += 1
			var nm := String(n.name)
			if nm.begins_with("World_"):
				world_named += 1
			elif nm.begins_with("TerrainChunk"):
				chunk_named += 1
			else:
				other += 1
	var draws_before := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var objs_before := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	print("MERGETEST before mesh_instances=%d world_prefixed=%d terrain_chunks=%d other=%d draws=%d objects=%d" % [mi, world_named, chunk_named, other, draws_before, objs_before])
	# نستدعي دالة الدمج نفسها (مش ملفي — بنقيس بس، مش بنعدّل)
	var w: Node = root.get_node_or_null("World")
	if w != null and w.has_method("merge_unnamed_statics"):
		var merged := int(w.call("merge_unnamed_statics"))
		print("MERGETEST merge_call merged_nodes=%d" % merged)
		for _j in range(6):
			await H.game.get_tree().process_frame
		var mi2 := 0
		var stack2: Array[Node] = [root]
		while not stack2.is_empty():
			var n2: Node = stack2.pop_back()
			stack2.append_array(n2.get_children())
			if n2 is MeshInstance3D:
				mi2 += 1
		var draws_after := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var objs_after := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		print("MERGETEST after mesh_instances=%d draws=%d objects=%d" % [mi2, draws_after, objs_after])
	else:
		print("MERGETEST merge_call NOT_FOUND world_node=%s" % str(w))
	print("MERGETEST done")

# ٢٩-١٢: كادر من فوق البلد — نشوف شوارع القناع الـ٢٦ بعيننا، مش بالأرقام بس.
func _roadtop() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		var w3: World3D = H.get_world_3d()
		if w3 != null and w3.environment != null and not H.get_tree().get_nodes_in_group("sun").is_empty():
			break
	for _w in 4:
		await H.game.get_tree().process_frame
	# كاميرا اللعب الحقيقية — مفيش SubViewport خالص
	var vp: Viewport = H.game.get_viewport()
	var cam: Camera3D = vp.get_camera_3d()
	print("ROADTOP cam=", str(cam), " pos=", str(cam.global_position))
	# نجمّد اللاعب عشان مايرجّعش الكاميرا (وقت تشغيل بس — مش تعديل في player.gd)
	if H.game.player != null:
		H.game.player.set_process(false)
		H.game.player.set_physics_process(false)
	cam.top_level = true
	# ١) من فوق البلد
	cam.global_position = Vector3(325.0, 700.0, 0.0)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	cam.fov = 60.0
	cam.far = 3000.0
	for _i in 6:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	img.save_png("/workspace/shots/road_top.png")
	print("ROADTOP saved size=", img.get_size(), " cam_after=", str(cam.global_position))
	# ٢) قريب من الرصيف
	cam.global_position = Vector3(-40.0, float(H.game.height_at(-40.0, -660.0)) + 2.6, -660.0)
	cam.rotation_degrees = Vector3(-38.0, 0.0, 0.0)
	cam.fov = 70.0
	cam.far = 500.0
	for _j in 6:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img2: Image = vp.get_texture().get_image()
	img2.save_png("/workspace/shots/road_close.png")
	print("ROADCLOSE saved size=", img2.get_size(), " cam_after=", str(cam.global_position))
	H.game.get_tree().quit()


func _roadclose() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		var w3: World3D = H.get_world_3d()
		if w3 != null and w3.environment != null and not H.get_tree().get_nodes_in_group("sun").is_empty():
			break
	print("ROADCLOSE enter")
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 360)
	vp.world_3d = H.get_world_3d()
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	cam.far = 400.0
	cam.position = Vector3(-40.0, float(H.game.height_at(-40.0, -660.0)) + 2.2, -660.0)
	vp.add_child(cam)
	H.add_child(vp)
	cam.look_at(Vector3(-37.0, float(H.game.height_at(-37.0, -655.0)), -655.0), Vector3.UP)
	cam.current = true
	print("ROADCLOSE camera set")
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for _k in 3:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("ROADCLOSE post_draw")
	var img: Image = vp.get_texture().get_image()
	img.save_png("/workspace/shots/road_close.png")
	print("ROADCLOSE saved 800x600 at road centre")
	H.game.get_tree().quit()

func _expoab() -> void:
	var e: Environment = H.get_world_3d().environment
	print("EXPO tonemap_mode=%d exposure=%.3f white=%.3f adjustment=%s" % [e.tonemap_mode, e.tonemap_exposure, e.tonemap_white, str(e.adjustment_enabled)])
	print("EXPO done")
	H.game.get_tree().quit()

func _fogtest() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		var w3: World3D = H.get_world_3d()
		if w3 != null and w3.environment != null and not H.get_tree().get_nodes_in_group("sun").is_empty():
			break
	var e: Environment = H.get_world_3d().environment
	print("FOG before enabled=%s mode=%d begin=%.1f end=%.1f density=%.5f color=%s sky_affect=%.2f" % [
		str(e.fog_enabled), e.fog_mode, e.fog_depth_begin, e.fog_depth_end, e.fog_density, str(e.fog_light_color), e.fog_sky_affect])
	var vp: Viewport = H.game.get_viewport()
	var cam: Camera3D = vp.get_camera_3d()
	if H.game.player != null:
		H.game.player.set_process(false)
		H.game.player.set_physics_process(false)
	cam.top_level = true
	cam.global_position = Vector3(-40.0, float(H.game.height_at(-40.0, -660.0)) + 2.0, -660.0)
	cam.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	cam.fov = 70.0
	cam.far = 3000.0
	for _i in 3:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("/workspace/shots/fog_before.png")
	print("FOG saved before")
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_depth_begin = 150.0
	e.fog_depth_end = 700.0
	e.fog_depth_curve = 0.9
	e.fog_light_color = Color(0.72, 0.76, 0.80)
	print("FOG sky_affect_kept=%.2f curve_now=%.2f" % [e.fog_sky_affect, e.fog_depth_curve])
	for _j in 3:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("/workspace/shots/fog_after.png")
	print("FOG saved after")
	print("FOG after enabled=%s begin=%.1f end=%.1f color=%s" % [str(e.fog_enabled), e.fog_depth_begin, e.fog_depth_end, str(e.fog_light_color)])
	H.game.get_tree().quit()

func _rayprobe() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		if H.get_tree().get_nodes_in_group("sun").size() > 0 and H.game.player != null:
			break
	var cam: Camera3D = H.game.get_viewport().get_camera_3d()
	var fov := 75.0
	var W := 640.0
	var HH := 360.0
	var th := tan(deg_to_rad(fov * 0.5))
	var aspect := W / HH
	var _pos := Vector3(0.0, float(H.game.height_at(0.0, -595.0)) + 1.7, -595.0)
	var _tgt := Vector3(0.0, float(H.game.height_at(0.0, -595.0)) + 1.7, -1595.0)
	var _xf := Transform3D(Basis(), _pos).looking_at(_tgt, Vector3.UP)
	var basis := _xf.basis
	var origin := _pos
	print("RAYPROBE cam_pos=", str(_pos), " cam_tgt=", str(_tgt))
	var space: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
	var pts: Array[Vector2] = []
	for _ry in range(190, 360, 6):
		pts.append(Vector2(320, _ry))
	for pt: Vector2 in pts:
		var nx := (pt.x / W) * 2.0 - 1.0
		var ny := 1.0 - (pt.y / HH) * 2.0
		var dc := Vector3(nx * th * aspect, ny * th, -1.0).normalized()
		var dw := (basis * dc).normalized()
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dw * 6000.0)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			print("HIT px=%s MISS" % str(pt))
		else:
			var mi: Node = hit["collider"] as Node
			var nm := "?"
			var matn := "none"
			var fog := "-"
			if mi != null:
				nm = (str(mi.get_parent().name) + "/" if mi.get_parent() != null else "") + str(mi.name)
				if mi is MeshInstance3D:
					var m3: MeshInstance3D = mi
					var mm: Material = m3.material_override
					if mm == null and m3.mesh != null and m3.mesh.get_surface_count() > 0:
						mm = m3.get_surface_override_material(0)
						if mm == null:
							mm = m3.mesh.surface_get_material(0)
					if mm != null:
						matn = mm.get_class()
						if mm is BaseMaterial3D:
							fog = str((mm as BaseMaterial3D).fog_enabled)
						elif mm is ShaderMaterial and (mm as ShaderMaterial).shader != null:
							matn = "Shader:" + (mm as ShaderMaterial).shader.resource_path
			print("HIT px=%s mesh=%s dist=%.1f mat=%s fog=%s" % [str(pt), nm, float(hit["position"].distance_to(origin)), matn, fog])
	H.game.get_tree().quit()

func _matscan() -> void:
	print("MATSCAN skipped")
	H.game.get_tree().quit()

func _extentprobe() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		if H.game.player != null:
			break
	var tb: Node = null
	for n in H.find_children("TerrainChunkNear_*", "MeshInstance3D", true, false):
		tb = n
		break
	var _u := AABB()
	var _uc := 0
	for _n in H.find_children("TerrainChunk*", "MeshInstance3D", true, false):
		var _m: MeshInstance3D = _n as MeshInstance3D
		var _a: AABB = _m.global_transform * _m.get_aabb()
		if _uc == 0:
			_u = _a
		else:
			_u = _u.merge(_a)
		_uc += 1
	print("TERRAIN_CHUNKS count=%d union_min=%s union_max=%s span_x=%.1f span_z=%.1f" % [_uc, str(_u.position), str(_u.position + _u.size), _u.size.x, _u.size.z])
	print("EXTENT half_from_game=%.1f" % float(H.game.HALF))
	if tb != null and tb is MeshInstance3D:
		var mi: MeshInstance3D = tb as MeshInstance3D
		var ab: AABB = mi.global_transform * mi.get_aabb()
		print("TERRAIN_EXTENT node=%s aabb_min=%s aabb_max=%s span_x=%.1f span_z=%.1f" % [str(mi.get_parent().name) + "/" + str(mi.name), str(ab.position), str(ab.position + ab.size), ab.size.x, ab.size.z])
		var half_map: float = float(H.game.HALF)
		print("MAP_SIZE world_size_m=%.1f terrain_span_m=%.1f coverage_pct=%.2f" % [half_map * 2.0, ab.size.x, (ab.size.x * ab.size.z) / ((half_map * 2.0) * (half_map * 2.0)) * 100.0])
	else:
		print("TERRAIN_EXTENT node=NOT_FOUND class=", (tb.get_class() if tb != null else "null"), " name=", (str(tb.name) if tb != null else "null"))
	var pl: Node3D = H.game.player
	var sp := pl.global_position if pl != null else Vector3.ZERO
	print("SPAWN x=%.1f y=%.1f z=%.1f" % [sp.x, sp.y, sp.z])
	var inside_t := "no"
	if tb != null:
		var mi2: MeshInstance3D = tb as MeshInstance3D
		var ab2: AABB = mi2.global_transform * mi2.get_aabb()
		inside_t = "yes" if ab2.has_point(sp) else "no"
	print("SPAWN inside_terrain=%s" % inside_t)
	var bd: Node = null
	for n2 in H.find_children("PlayAreaBorder", "StaticBody3D", true, false):
		bd = n2
		break
	if bd != null:
		var b3: Node3D = bd as Node3D
		var cs := b3.get_child_count()
		var first: Node3D = b3.get_child(0) as Node3D if cs > 0 else null
		var fp := first.global_position if first != null else b3.global_position
		print("BORDER pos=%s children=%d first_shape_pos=%s dist_from_spawn=%.1f" % [str(b3.global_position), cs, str(fp), sp.distance_to(fp)])
	else:
		print("BORDER NOT_FOUND")
	H.game.get_tree().quit()

func _heightdiff() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		if H.game.player != null:
			break
	var pts: Array[Vector2] = [
		Vector2(27.8, 134.7), Vector2(0.0, 0.0), Vector2(120.0, -80.0),
		Vector2(-200.0, 150.0), Vector2(300.0, 300.0), Vector2(-400.0, -300.0),
		Vector2(500.0, -500.0), Vector2(-100.0, 400.0), Vector2(250.0, -250.0),
		Vector2(-600.0, 600.0)]
	var best: Array[float] = []
	var bestd: Array[float] = []
	for i in pts.size():
		best.append(-9999.0)
		bestd.append(1e9)
	var vtot := 0
	for n in H.find_children("TerrainChunk*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var arr: Array = mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		vtot += verts.size()
		var xf := mi.global_transform
		for v: Vector3 in verts:
			var g: Vector3 = xf * v
			for i in pts.size():
				var d: float = Vector2(g.x - pts[i].x, g.z - pts[i].y).length()
				if d < bestd[i] and d < 8.0:
					bestd[i] = d
					best[i] = g.y
	print("HEIGHTDIFF vertices_scanned=", vtot)
	var diffs: Array[float] = []
	for i in pts.size():
		var ha: float = float(H.game.height_at(pts[i].x, pts[i].y))
		var my: float = best[i]
		var df: float = my - ha
		if my > -9000.0:
			diffs.append(df)
		print("HEIGHTDIFF i=%d x=%.1f z=%.1f height_at=%.2f mesh_y=%.2f diff=%.2f nearest_v=%.1f" % [i, pts[i].x, pts[i].y, ha, my, df, bestd[i]])
	if diffs.size() > 1:
		var m := 0.0
		for d2 in diffs:
			m += d2
		m /= float(diffs.size())
		var s2 := 0.0
		for d3 in diffs:
			s2 += (d3 - m) * (d3 - m)
		print("HEIGHTDIFF n=%d mean_diff=%.2f diff_sd=%.2f" % [diffs.size(), m, sqrt(s2 / float(diffs.size()))])
	H.game.get_tree().quit()

func _horizon4() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		if H.game.player != null:
			break
	var _pts2: Array[Vector2] = [Vector2(298.5, -106.0), Vector2(0.0, -595.0), Vector2(-500.0, -500.0)]
	for _p2: Vector2 in _pts2:
		_horizon_at(_p2)
	H.game.get_tree().quit()


func _horizon_at(_p2: Vector2) -> void:
	var sp := Vector3(_p2.x, float(H.game.height_at(_p2.x, _p2.y)), _p2.y)
	var _brd: Node = null
	for _bn in H.find_children("PlayAreaBorder", "", true, false):
		_brd = _bn
		break
	var _excl: Array[RID] = []
	if _brd is CollisionObject3D:
		_excl.append((_brd as CollisionObject3D).get_rid())
	print("HORIZON4_VIS point=%.1f,%.1f y=%.2f HALF=%.1f" % [sp.x, sp.z, sp.y, float(H.game.HALF)])
	var space: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
	var dirs := {"N": Vector3(0, 0, -1), "E": Vector3(1, 0, 0), "S": Vector3(0, 0, 1), "W": Vector3(-1, 0, 0)}
	for k in dirs.keys():
		var d: Vector3 = dirs[k]
		var o := Vector3(sp.x, float(H.game.height_at(sp.x, sp.z)) + 1.7, sp.z)
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 3000.0)
		q.exclude = _excl
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			print("HORIZON4_VIS dir=%s end_m=MISS hit=MISS border_hit=no" % k)
		else:
			var mi: Node = hit["collider"] as Node
			var nm := "?"
			if mi != null:
				nm = (str(mi.get_parent().name) + "/" if mi.get_parent() != null else "") + str(mi.name)
			print("HORIZON4_VIS point=%.1f,%.1f dir=%s end_m=%.1f hit=%s border_hit=%s" % [sp.x, sp.z, k, float(hit["position"].distance_to(o)), nm, ("yes" if nm.contains("PlayAreaBorder") else "no")])

func _heightray() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		if H.game.player != null:
			break
	var pts: Array[Vector2] = [Vector2(300, 100), Vector2(-300, 200), Vector2(12, 112), Vector2(27.8, 134.7), Vector2(0, 0), Vector2(120, -80), Vector2(-200, 150),
		Vector2(300, 300), Vector2(-400, -300), Vector2(500, -500), Vector2(-100, 400),
		Vector2(250, -250), Vector2(-600, 600), Vector2(325, 0), Vector2(0, -595)]
	var space: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
	var ds: Array[float] = []
	for pt: Vector2 in pts:
		var ha: float = float(H.game.height_at(pt.x, pt.y))
		var o := Vector3(pt.x, ha + 60.0, pt.y)
		var q := PhysicsRayQueryParameters3D.create(o, Vector3(pt.x, ha - 60.0, pt.y))
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			print("HEIGHTRAY x=%.1f z=%.1f height_at=%.2f RAY_MISS" % [pt.x, pt.y, ha])
		else:
			var hy: float = float((hit["position"] as Vector3).y)
			var d: float = hy - ha
			ds.append(d)
			print("HEIGHTRAY x=%.1f z=%.1f height_at=%.2f ray_y=%.2f diff=%.2f" % [pt.x, pt.y, ha, hy, d])
	if ds.size() > 1:
		var m := 0.0
		for v in ds:
			m += v
		m /= float(ds.size())
		var s2 := 0.0
		for v in ds:
			s2 += (v - m) * (v - m)
		var mx := 0.0
		for v in ds:
			mx = maxf(mx, absf(v))
		print("HEIGHTRAY n=%d mean=%.2f sd=%.2f abs_max=%.2f" % [ds.size(), m, sqrt(s2 / float(ds.size())), mx])
	H.game.get_tree().quit()

func _sunprint() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		if not H.get_tree().get_nodes_in_group("sun").is_empty():
			break
	for n in H.get_tree().get_nodes_in_group("sun"):
		var dl: DirectionalLight3D = n as DirectionalLight3D
		if dl == null:
			continue
		print("SUN name=%s group=sun energy=%.2f rot_deg=(%.1f,%.1f,%.1f) visible=%s shadow_enabled=%s max_distance=%.1f splits=%d bias=%.3f normal_bias=%.2f blend=%s color=%s" % [
			str(dl.name), dl.light_energy, dl.rotation_degrees.x, dl.rotation_degrees.y, dl.rotation_degrees.z,
			str(dl.visible), str(dl.shadow_enabled), dl.directional_shadow_max_distance, dl.directional_shadow_mode,
			dl.shadow_bias, dl.shadow_normal_bias, str(dl.directional_shadow_blend_splits), str(dl.light_color)])
	var cnt := 0
	for n2 in H.find_children("*", "DirectionalLight3D", true, false):
		cnt += 1
	print("SUN total_directional_lights=%d" % cnt)
	print("SHADOWCFG mode=%d max_distance=%.1f split1=%.2f blend_splits=%s bias=%.3f normal_bias=%.2f blur=%.2f fade_start=%.2f opacity=%.2f atlas=%s" % [
		(H.get_tree().get_nodes_in_group("sun")[0] as DirectionalLight3D).directional_shadow_mode,
		(H.get_tree().get_nodes_in_group("sun")[0] as DirectionalLight3D).directional_shadow_max_distance,
		(H.get_tree().get_nodes_in_group("sun")[0] as DirectionalLight3D).directional_shadow_split_1,
		str((H.get_tree().get_nodes_in_group("sun")[0] as DirectionalLight3D).directional_shadow_blend_splits),
		(H.get_tree().get_nodes_in_group("sun")[0] as DirectionalLight3D).shadow_bias,
		(H.get_tree().get_nodes_in_group("sun")[0] as DirectionalLight3D).shadow_normal_bias,
		(H.get_tree().get_nodes_in_group("sun")[0] as DirectionalLight3D).shadow_blur,
		(H.get_tree().get_nodes_in_group("sun")[0] as DirectionalLight3D).directional_shadow_fade_start,
		(H.get_tree().get_nodes_in_group("sun")[0] as DirectionalLight3D).shadow_opacity,
		str(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size"))])
	var _cam: Camera3D = H.game.get_viewport().get_camera_3d()
	if _cam != null:
		print("SHADOWCFG camera_far=%.1f near=%.2f fov=%.1f" % [_cam.far, _cam.near, _cam.fov])
	H.game.get_tree().quit()

func _castcount() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		if H.game.player != null:
			break
	for _wf in 10:
		await H.game.get_tree().process_frame
	var tot := 0
	var on := 0
	var off := 0
	var shadows_only := 0
	var other := 0
	var by_prefix: Dictionary = {}
	var _root: Node = H.game.get_tree().current_scene
	for n in _root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		var nm := str(mi.name)
		var key := nm.split("_")[0] if nm.contains("_") else nm
		tot += 1
		match mi.cast_shadow:
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				on += 1
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				off += 1
			GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				shadows_only += 1
			_:
				other += 1
		if not by_prefix.has(key):
			by_prefix[key] = [0, 0, 0]
		var rec: Array = by_prefix[key]
		rec[0] += 1
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			rec[1] += 1
		elif mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			rec[2] += 1
	print("CASTCOUNT buildings_total=%d cast_on=%d cast_off=%d shadows_only=%d other=%d" % [tot, on, off, shadows_only, other])
	var bt := 0
	var bon := 0
	var boff := 0
	for n2 in _root.find_children("*", "MeshInstance3D", true, false):
		var m2: MeshInstance3D = n2 as MeshInstance3D
		var nm2 := str(m2.name)
		if nm2.begins_with("EgyCol_") or nm2.contains("egy-house") or nm2.begins_with("House") or nm2.begins_with("house"):
			bt += 1
			if m2.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				bon += 1
			elif m2.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				boff += 1
	print("CASTCOUNT buildings_named=%d cast_on=%d cast_off=%d" % [bt, bon, boff])
	var mt := 0
	var mon := 0
	var moff := 0
	var mins := 0
	for n5 in _root.find_children("*", "MultiMeshInstance3D", true, false):
		var m5: MultiMeshInstance3D = n5 as MultiMeshInstance3D
		mt += 1
		var ic := 0
		if m5.multimesh != null:
			ic = m5.multimesh.instance_count
		mins += ic
		if m5.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			mon += 1
		elif m5.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			moff += 1
		var _nm5 := str(m5.name)
		if _nm5.begins_with("Zone_") and not _nm5.begins_with("Zone_Rocks") and not _nm5.begins_with("Zone_Trees"):
			print("MMESH name=%s cast=%d instances=%d parent=%s" % [_nm5, int(m5.cast_shadow), ic, (str(m5.get_parent().name) if m5.get_parent() != null else "?")])
	print("CASTCOUNT multimesh_total=%d cast_on=%d cast_off=%d instances_sum=%d" % [mt, mon, moff, mins])
	var _bn := 0
	var _bon := 0
	var _boff := 0
	for n6 in _root.find_children("*", "MeshInstance3D", true, false):
		var m6: MeshInstance3D = n6 as MeshInstance3D
		if m6.mesh == null:
			continue
		var ab6: AABB = m6.global_transform * m6.get_aabb()
		var big := maxf(ab6.size.x, ab6.size.z)
		if big >= 6.0 and ab6.size.y >= 3.0:
			_bn += 1
			if m6.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				_bon += 1
			else:
				_boff += 1
			if _bn <= 12:
				print("BIGMESH name=%s cast=%d size=%.1fx%.1fx%.1f parent=%s" % [str(m6.name), int(m6.cast_shadow), ab6.size.x, ab6.size.y, ab6.size.z, (str(m6.get_parent().name) if m6.get_parent() != null else "?")])
	print("CASTCOUNT big_meshes(>=6m x >=3m)=%d cast_on=%d cast_off=%d" % [_bn, _bon, _boff])
	var _eg: Node = null
	for n7 in _root.find_children("EgyCol_*", "", true, false):
		_eg = n7
		break
	if _eg != null:
		print("EGYCLS node=%s class=%s parent=%s children=%d" % [str(_eg.name), _eg.get_class(), (str(_eg.get_parent().name) if _eg.get_parent() != null else "?"), _eg.get_child_count()])
		var _par: Node = _eg.get_parent()
		if _par != null:
			var _k := 0
			for n8 in _par.get_children():
				if _k < 12:
					_k += 1
					var _mc := -1
					if n8 is MeshInstance3D:
						_mc = int((n8 as MeshInstance3D).cast_shadow)
					print("EGYCLS sibling=%s class=%s cast=%d" % [str(n8.name), n8.get_class(), _mc])
	else:
		print("EGYCLS not_found")
	var _hm := 0
	var _hon := 0
	var _hoff := 0
	var _shown2 := 0
	for n9 in _root.find_children("*", "MeshInstance3D", true, false):
		var m9: MeshInstance3D = n9 as MeshInstance3D
		if m9.mesh == null:
			continue
		var rp := m9.mesh.resource_path
		var low := rp.to_lower()
		if low.contains("house") or low.contains("egy") or low.contains("bld") or low.contains("kit") or low.contains("br/"):
			_hm += 1
			if m9.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				_hon += 1
			else:
				_hoff += 1
			if _shown2 < 8:
				_shown2 += 1
				print("HOUSEMESH name=%s cast=%d path=%s" % [str(m9.name), int(m9.cast_shadow), rp])
	print("CASTCOUNT house_meshes=%d cast_on=%d cast_off=%d" % [_hm, _hon, _hoff])
	var _an := 0
	var _aon := 0
	var _aoff := 0
	for n10 in _root.find_children("*", "MeshInstance3D", true, false):
		var m10: MeshInstance3D = n10 as MeshInstance3D
		if str(m10.name).begins_with("@"):
			_an += 1
			if m10.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				_aon += 1
			else:
				_aoff += 1
	print("CASTCOUNT autonames=%d cast_on=%d cast_off=%d" % [_an, _aon, _aoff])
	var _tn2 := 0
	var _ton := 0
	var _toff := 0
	var _s3 := 0
	for n11 in _root.find_children("*", "MeshInstance3D", true, false):
		var m11: MeshInstance3D = n11 as MeshInstance3D
		if not str(m11.name).begins_with("@"):
			continue
		var gp: Vector3 = m11.global_position
		if gp.x >= 95.0 and gp.x <= 555.0 and gp.z >= -230.0 and gp.z <= 230.0:
			_tn2 += 1
			if m11.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				_ton += 1
			else:
				_toff += 1
			if _s3 < 8:
				_s3 += 1
				var ab11: AABB = m11.global_transform * m11.get_aabb()
				print("TOWNMESH name=%s cast=%d pos=%.1f,%.1f,%.1f size=%.1fx%.1fx%.1f" % [str(m11.name), int(m11.cast_shadow), gp.x, gp.y, gp.z, ab11.size.x, ab11.size.y, ab11.size.z])
	print("CASTCOUNT town_autonames=%d cast_on=%d cast_off=%d" % [_tn2, _ton, _toff])
	var _mt2 := 0
	var _mton := 0
	var _mtoff := 0
	var _s4 := 0
	for n12 in _root.find_children("*", "MultiMeshInstance3D", true, false):
		var m12: MultiMeshInstance3D = n12 as MultiMeshInstance3D
		var gp2: Vector3 = m12.global_position
		if gp2.x >= 95.0 and gp2.x <= 555.0 and gp2.z >= -230.0 and gp2.z <= 230.0:
			_mt2 += 1
			if m12.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				_mton += 1
			else:
				_mtoff += 1
			if _s4 < 12:
				_s4 += 1
				var ic2 := 0
				if m12.multimesh != null:
					ic2 = m12.multimesh.instance_count
				print("TOWNMM name=%s cast=%d inst=%d pos=%.0f,%.0f,%.0f" % [str(m12.name), int(m12.cast_shadow), ic2, gp2.x, gp2.y, gp2.z])
	print("CASTCOUNT town_multimesh=%d cast_on=%d cast_off=%d" % [_mt2, _mton, _mtoff])
	var _w: Node = _root.get_node_or_null("World")
	if _w != null:
		var _i2 := 0
		for n4 in _w.find_children("*", "MeshInstance3D", true, false):
			var m4: MeshInstance3D = n4 as MeshInstance3D
			if not str(m4.name).begins_with("TerrainChunk") and _i2 < 30:
				_i2 += 1
				print("WMESH name=%s cast=%d parent=%s" % [str(m4.name), int(m4.cast_shadow), (str(m4.get_parent().name) if m4.get_parent() != null else "?")])
	var _shown := 0
	for n3 in _root.find_children("*", "MeshInstance3D", true, false):
		var m3: MeshInstance3D = n3 as MeshInstance3D
		var nm3 := str(m3.name)
		if (nm3.begins_with("EgyCol_") or nm3.contains("egy-house")) and _shown < 10:
			_shown += 1
			print("BLDG name=%s cast=%d visible=%s parent=%s" % [nm3, int(m3.cast_shadow), str(m3.visible), (str(m3.get_parent().name) if m3.get_parent() != null else "?")])
	var keys := by_prefix.keys()
	keys.sort()
	for k in keys:
		var r: Array = by_prefix[k]
		if r[2] > 0:
			print("CASTCOUNT prefix=%s total=%d on=%d off=%d" % [str(k), r[0], r[1], r[2]])
	H.game.get_tree().quit()

func _housetypes() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		if H.game.player != null:
			break
	for _wf2 in 10:
		await H.game.get_tree().process_frame
	var root: Node = H.game.get_tree().current_scene
	var types: Dictionary = {}
	for n in root.find_children("EgyTown_*", "MultiMeshInstance3D", true, false):
		var mm: MultiMeshInstance3D = n as MultiMeshInstance3D
		var nm := str(mm.name)
		var base := nm
		var parts := nm.split("_")
		if parts.size() >= 2:
			base = parts[0] + "_" + parts[1]
		if not types.has(base):
			types[base] = [0, 0, Vector3.ZERO, Vector3.ZERO, 0]
		var rec: Array = types[base]
		var ic := 0
		if mm.multimesh != null:
			ic = mm.multimesh.instance_count
		rec[0] += 1
		rec[1] += ic
		if mm.multimesh != null and mm.multimesh.mesh != null:
			var ab: AABB = mm.multimesh.mesh.get_aabb()
			if rec[4] == 0:
				rec.append((mm.multimesh.mesh as ArrayMesh).get_faces().size() / 3)
			if rec[4] == 0:
				rec[2] = ab.position
				rec[3] = ab.size
				rec[4] = 1
	var keys := types.keys()
	keys.sort()
	for k in keys:
		var r: Array = types[k]
		var _tr := 0
		if r.size() > 5:
			_tr = int(r[5])
		print("HOUSETYPE name=%s nodes=%d instances=%d mesh_size=%.2fx%.2fx%.2f tris=%d floors_est=%d" % [str(k), r[0], r[1], (r[3] as Vector3).x, (r[3] as Vector3).y, (r[3] as Vector3).z, _tr, int(round((r[3] as Vector3).y / 3.3))])
	print("HOUSETYPE total_types=%d" % keys.size())
	H.game.get_tree().quit()

func _entercheck() -> void:
	var t0 := Time.get_ticks_msec()
	await H.game.get_tree().process_frame
	H._interior.make_all_types()
	H._interior.make_landmarks()
	H._interior.make_template_houses()
	while Time.get_ticks_msec() - t0 < 40000:
		await H.game.get_tree().process_frame
		if H.game.player != null:
			break
	for _wf in 8:
		await H.game.get_tree().process_frame
	var root: Node = H.game.get_tree().current_scene
	var space: PhysicsDirectSpaceState3D = H.get_world_3d().direct_space_state
	var ok := 0
	var blocked := 0
	var total := 0
	var _all: Array[Node] = []
	var _st: Array[Node] = [root]
	while _st.size() > 0:
		var _n: Node = _st.pop_back()
		for _c in _n.get_children():
			_st.append(_c)
		if str(_n.name).begins_with("Tpl"):
			_all.append(_n)
	print("ENTERCHECK found_tpl=%d" % _all.size())
	if _all.size() > 0:
		print("ENTERCHECK first=%s class=%s" % [str(_all[0].name), _all[0].get_class()])
	for n in _all:
		var nd: Node3D = n as Node3D
		if nd == null:
			continue
		total += 1
		# من برّه الباب (جنوب المبنى) لجوّه — لو الشعاع عدّى، المدخل مفتوح
		var gp := nd.global_position
		var from := gp + Vector3(0.0, 1.0, 6.0)
		var to := gp + Vector3(0.0, 1.0, -2.0)
		var q := PhysicsRayQueryParameters3D.create(from, to)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			ok += 1
			if ok <= 6:
				print("ENTER name=%s open=yes" % str(nd.name))
		else:
			blocked += 1
			if blocked <= 6:
				var c: Node = hit["collider"] as Node
				print("ENTER name=%s open=no hit=%s" % [str(nd.name), (str(c.name) if c != null else "?")])
	print("ENTERCHECK total=%d enterable=%d blocked=%d" % [total, ok, blocked])
	H.game.get_tree().quit()
