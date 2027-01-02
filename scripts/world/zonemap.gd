extends RefCounted
# ============================================================================
# وحدة zonemap — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H`.
# ============================================================================
var H = null


func _init(host) -> void:
	H = host


func place_map_once() -> void:
	if H._map_pending == null or H.game == null or H.game.get("player") == null:
		return
	# 27-12: الشرط كان is_on_floor() لوحده. الهبوط في اللعبة بيتقبل بـis_on_floor() أو
	# بارتفاع الجسم تحت الأرض+٠٫١ (character.gd:fall_with_chute) — فلو اللاعب نزل بالشرط التاني
	# البلدة ونقاط الإنزال ما كانوش بيتزرعوا خالص، من غير أي رسالة.
	if not H.game.player.is_on_floor() and String(H.game.player.get("air")) != "ground":
		return
	var pp: Vector3 = H.game.player.global_position
	# 24-12 (قرار main): البلدة تتزح ٦٠ م عن نقطة الهبوط — اللاعب ينزل في أرض مفتوحة
	# والبلدة تبان قدامه. بنختار الاتجاه بالقياس: أقل أعلى-تل على مسار ٦٠ م.
	var best_dir := Vector3(0.0, 0.0, 1.0)
	var best_rise := 1e9
	for k in 8:
		var a := TAU * float(k) / 8.0
		var d := Vector3(cos(a), 0.0, sin(a))
		var mx := -1e9
		for t in 13:
			var q := pp + d * (30.0 * float(t) / 12.0)
			mx = maxf(mx, H.game.height_at(q.x, q.z))
		var rise: float = mx - pp.y
		print("ZONEMAP dir k=", k, " deg=", snappedf(rad_to_deg(a), 1.0), " max_rise_m=", snappedf(rise, 0.01))
		if rise < best_rise:
			best_rise = rise
			best_dir = d
	# ٢٨-١٢ (main ٥:٤٣): ٦٠ م كانت بتخلي اللاعب ينزل في رمل فاضي والمدينة بعيدة.
	# ١٢ م ⇒ اللاعب ينزل وهو شايف مبنى قدامه.
	# 28-12 (main): ١٢ متر كانت بتحط الكاميرا جوه حيطة. ٣٠ متر + فحص البصمات:
	# الاتجاه اللي بيبعد البلدة عن اللاعب من غير ما يدخل مبنى في وشه.
	var shift: Vector3 = best_dir * 30.0
	print("ZONEMAP dir_chosen=", best_dir, " max_rise_m=", snappedf(best_rise, 0.01))
	H._map_pending.global_position = Vector3(pp.x, pp.y, pp.z) + shift
	print("ZONEMAP placed at=", H._map_pending.global_position, " player=", pp, " shift=", shift)
	H.zone_map_node = H._map_pending
	# نقاط الإنزال: على أرض مفتوحة، كل نقطة ≥ ٢٠ م من أقرب مبنى (footprints بلديّة)
	var fp: Array = H._map_pending.get("footprints")
	var mp: Vector3 = H._map_pending.global_position
	var sites: Array = H._map_pending.get("landing_sites")
	print("ZONEMAP spawn_nearest_building_m=", snappedf(nearest_fp_dist(fp, mp, pp), 0.1))
	for i in sites.size():
		var ang := TAU * float(i) / float(maxi(sites.size(), 1))
		var rad := 16.0
		var best := pp
		var bd := 0.0
		while rad <= 60.0:
			var cand: Vector3 = pp + Vector3(cos(ang), 0.0, sin(ang)) * rad
			var dd := nearest_fp_dist(fp, mp, cand)
			if dd >= 20.0:
				best = cand
				bd = dd
				break
			rad += 3.0
		sites[i]["pos"] = best - mp
		sites[i]["world"] = best
		print("ZONEMAP site ar=", sites[i]["ar"], " world=", best, " nearest_building_m=", snappedf(bd, 0.1), " terrain_y=", snappedf(H.game.height_at(best.x, best.z), 0.01))
	H.zone_landing_sites = sites
	print("ZONEMAP sites=", H.zone_landing_sites.size())
	make_town_lod(H._map_pending)
	# ٢٤-١٢ (بند ٣٥): نقطة الهبوط بقت جاية من اختيار اللاعب في اللوبي
	if sites.size() > 0:
		var li: int = clampi(H.ZP.chosen, 0, sites.size() - 1)
		var wl2: Vector3 = sites[li].get("world", pp)
		var gy_land: float = H.game.height_at(wl2.x, wl2.z)
		H.game.player.global_position = Vector3(wl2.x, gy_land + 1.0, wl2.z)
		print("LANDING chosen=", li, " name=", sites[li].get("ar"), " world=", wl2, " lobby=", H.ZP.chosen_name())
		var mind := 1e9
		for ai in sites.size():
			for bi in range(ai + 1, sites.size()):
				var wa: Vector3 = sites[ai].get("world", pp)
				var wb: Vector3 = sites[bi].get("world", pp)
				mind = minf(mind, Vector2(wa.x - wb.x, wa.z - wb.z).length())
		print("LANDING min_gap_m=", snappedf(mind, 0.1))
	# الشجر القريب اتحط وقت الهبوط قبل ما البلدة تتزرع، فمفلترش خط النظر.
	# بعد الزرع بنعيد توزيعه بنفس القاعدة (±٢٨° من اتجاه البلدة فاضي).
	H.near_anchor = Vector3(1e9, 0.0, 1e9)
	H._nature.update_near_trees()
	print("NEAR_TREE replace after_map town_dir=", H.zone_map_node.global_position)
	# 24-12 (main): أول كادر لازم البلدة في نص العرض — بنوجّه اللاعب ناحية مركز البلدة
	if H.game.player != null and "yaw" in H.game.player:
		var dv3: Vector3 = H.zone_map_node.global_position - pp
		var yaw_to_town: float = atan2(-dv3.x, -dv3.z)
		H.game.player.yaw = yaw_to_town
		H.game.player.rotation.y = yaw_to_town
		print("SPAWNCAM yaw_rad=", yaw_to_town, " yaw_deg=", snappedf(rad_to_deg(yaw_to_town), 0.1))
	var gc: Color = H.zone_map_stats.get("ground", Color(0.30, 0.35, 0.22))
	make_zone_ground(pp, gc)
	clear_spawn_area(H._map_pending, pp, 5.0)
	H._map_pending = null


# أرضية الزون: رقعة بتتبع تضاريس اللعبة، بتكستشر عشب/تراب حقيقي وتدرّج لوني


func make_zone_ground(center: Vector3, base: Color) -> void:
	var size := 150.0
	var step := 2.5
	var n := int(size / step)
	# 24-12 (قرار main): Grass004 هو مصدر الخطوط العرضية — نستخدم Ground037 (ترابي ناعم) وبلاطة ٢٫٥ م
	var tex: Texture2D = load("res://textures/terrain/Ground037_color.jpg")
	if tex == null:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://textures/terrain/Ground037_color.jpg"))
		if img != null:
			tex = ImageTexture.create_from_image(img)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := center.x - size * 0.5
	var z0 := center.z - size * 0.5
	var h := []
	for iz in n + 1:
		var row := []
		for ix in n + 1:
			row.append(H._terrain.ground_h(x0 + ix * step, z0 + iz * step))
		h.append(row)
	# منسوب الماء: الخريطة كلها على ٨٫٠ والماء ٥٠٠×٥٠٠ على نفس المنسوب ⇒ الرقعة تفضل فوقه
	var water_y := -9999.0
	for wn in H.game.find_children("*", "MeshInstance3D", true, false):
		var wl := String(wn.name).to_lower()
		if wl.contains("water") or wl.contains("sea") or wl.contains("ocean") or wl.contains("river"):
			water_y = maxf(water_y, (wn as Node3D).global_position.y)
	var min_y: float = water_y + 0.25 if water_y > -9998.0 else -9999.0
	print("ZONEGROUND water_y=", snappedf(water_y, 0.1), " min_y=", snappedf(min_y, 0.2))
	# 24-12: التدرّج كان بيضرب التكستشر في رقم صغير ⇒ الأرض سودا (luminance 0.068).
	# بقى التدرّج تفتيح/تعتيم حول ١٫٠ والأساس اللوني في albedo_color.
	# 28-12 (main): أرض البلدة كانت خضرا (vertex color أخضر + albedo زيتي).
	# صحرا مصر: تفتيح/تعتيم حول رملي دافي، مفيش أي مكوّن أخضر.
	var c_grass := Color(1.0, 0.94, 0.80)
	var c_dirt := Color(1.0, 0.88, 0.68)
	for iz in n:
		for ix in n:
			var px := x0 + ix * step
			var pz := z0 + iz * step
			var quad: Array = [[ix, iz], [ix + 1, iz], [ix + 1, iz + 1], [ix, iz], [ix + 1, iz + 1], [ix, iz + 1]]
			for q in quad:
				var wx: float = x0 + float(q[0]) * step
				var wz: float = z0 + float(q[1]) * step
				var wy: float = maxf(float(h[int(q[1])][int(q[0])]) + 0.05, min_y)
				var nz: float = sin(wx * 0.11) * cos(wz * 0.09) * 0.5 + 0.5
				var nz2: float = sin(wx * 0.031 + 1.7) * cos(wz * 0.027 - 0.6) * 0.5 + 0.5
				var col: Color = c_grass.lerp(c_dirt, clampf(nz * 0.55 + nz2 * 0.45, 0.0, 1.0))
				st.set_color(col)
				# 24-12: نورمال محسوب من شبكة الارتفاع — النورمال لكل وجه كان بيعمل خطوط أفقية كل ٢٫٥ م
				var ix0: int = clampi(int(q[0]), 0, n)
				var iz0: int = clampi(int(q[1]), 0, n)
				var ixm: int = maxi(ix0 - 1, 0)
				var ixp: int = mini(ix0 + 1, n)
				var izm: int = maxi(iz0 - 1, 0)
				var izp: int = mini(iz0 + 1, n)
				var dhx: float = (float(h[iz0][ixp]) - float(h[iz0][ixm])) / (float(ixp - ixm) * step + 1e-5)
				var dhz: float = (float(h[izp][ix0]) - float(h[izm][ix0])) / (float(izp - izm) * step + 1e-5)
				st.set_normal(Vector3(-dhx, 1.0, -dhz).normalized())
				st.set_uv(Vector2(wx * 0.25, wz * 0.25))
				st.add_vertex(Vector3(wx, wy, wz))
	var mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "ZoneGround"
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.72, 0.60, 0.42)
	mat.vertex_color_use_as_albedo = true
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.40, 0.40, 0.40)
	mat.roughness = 0.95
	mi.material_override = mat
	print("ZONEGROUND tex=Ground037 filter=", mat.texture_filter, " anisotropy=", mat.anisotropy, " tile_m=", snappedf(1.0 / mat.uv1_scale.x, 0.01))
	print("ZONEGROUND uv1_triplanar=", mat.uv1_triplanar, " world_triplanar=", mat.uv1_world_triplanar, " uv1_scale=", mat.uv1_scale, " tile_m=", snappedf(1.0 / mat.uv1_scale.x, 0.01))
	H.add_child(mi)
	print("ZONEGROUND size_m=", size, " verts=", (n + 1) * (n + 1), " tex=", tex != null, " base=", base)


# 24-12: مسافة فاضية حوالين اللاعب — نشيل أي عنصر صغير جوه ٥ م (مش الـTownMesh ولا الأرض)


func clear_spawn_area(map_node: Node3D, center: Vector3, radius: float) -> void:
	if map_node == null:
		return
	var removed := 0
	var seen := 0
	var stack: Array = [map_node]
	while not stack.is_empty() and seen < 4000:
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			if ch is Node3D:
				seen += 1
				var n3 := ch as Node3D
				var nm := String(n3.name)
				if nm.contains("Town") or nm.contains("ZoneGround") or nm.contains("Collision"):
					continue
				var leaf := true
				for c2 in n3.get_children():
					if c2 is Node3D:
						leaf = false
						break
				if leaf:
					var gp: Vector3 = n3.global_position
					if Vector2(gp.x - center.x, gp.z - center.z).length() < radius:
						n3.queue_free()
						removed += 1
				else:
					stack.push_back(n3)
	print("ZONECLEAR radius_m=", radius, " scanned=", seen, " removed=", removed)


func fix_player_mats() -> void:
	if H._player_mats_fixed or H.game == null or H.game.get("player") == null:
		return
	var p = H.game.player
	var fixed := 0
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		# 24-12 (RPT86): الميش عليه material_override (أزرق 0.18,0.3,0.95) بانبعاث أبيض
		# مفعّل — والـoverride بيتجاهل خامات السطح كلها، فإصلاح السطح مابيظهرش.
		var mo = m.material_override
		if mo is BaseMaterial3D:
			var bo := mo as BaseMaterial3D
			if bo.emission_enabled and bo.emission.r > 0.9 and bo.emission.g > 0.9 and bo.emission.b > 0.9:
				var no := bo.duplicate() as BaseMaterial3D
				no.emission_enabled = false
				no.emission_energy_multiplier = 0.0
				no.roughness = 0.7
				m.material_override = no
				fixed += 1
		for si in m.mesh.get_surface_count():
			var mat = m.get_surface_override_material(si)
			if mat == null:
				mat = m.mesh.surface_get_material(si)
			if not (mat is BaseMaterial3D):
				continue
			var b := mat as BaseMaterial3D
			if String(m.name).to_lower().contains("rifle") or String(m.name).to_lower().contains("gun"):
				continue
			var nm := b.duplicate() as BaseMaterial3D
			var ch := false
			if b.emission_enabled and b.emission.r > 0.9 and b.emission.g > 0.9 and b.emission.b > 0.9:
				nm.emission_enabled = false
				nm.emission_energy_multiplier = 0.0
				ch = true
			if b.albedo_color.r > 0.85 and b.albedo_color.g > 0.85 and b.albedo_color.b > 0.85:
				nm.albedo_color = Color(0.6, 0.6, 0.6)
				nm.roughness = 0.7
				ch = true
			if ch:
				m.set_surface_override_material(si, nm)
				fixed += 1
	H._player_mats_fixed = true
	print("PLAYERMATS fixed=", fixed)


func decimate_mesh(m: Mesh, cell: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(si)
		if arr.size() == 0:
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		if verts.size() == 0:
			continue
		# نربط كل رأس لخلية شبكة ونحسب متوسط الموضع لكل خلية
		var key_to_new := {}
		var new_verts := PackedVector3Array()
		var sums := {}
		var counts := {}
		var remap := PackedInt32Array()
		remap.resize(verts.size())
		for i in verts.size():
			var v: Vector3 = verts[i]
			var k: Vector3i = Vector3i(roundi(v.x / cell), roundi(v.y / cell), roundi(v.z / cell))
			if not sums.has(k):
				sums[k] = v
				counts[k] = 1
				key_to_new[k] = new_verts.size()
				new_verts.append(v)
			else:
				sums[k] = sums[k] + v
				counts[k] = counts[k] + 1
			remap[i] = key_to_new[k]
		for k2 in sums.keys():
			new_verts[key_to_new[k2]] = sums[k2] / float(counts[k2])
		# مثلثات جديدة بدون المنحط
		var new_idx := PackedInt32Array()
		var tri_count: int = int(idx.size() / 3) if (idx != null and idx.size() > 0) else int(verts.size() / 3)
		for t in tri_count:
			var a: int
			var b: int
			var c: int
			if idx != null and idx.size() > 0:
				a = remap[idx[t * 3]]
				b = remap[idx[t * 3 + 1]]
				c = remap[idx[t * 3 + 2]]
			else:
				a = remap[t * 3]
				b = remap[t * 3 + 1]
				c = remap[t * 3 + 2]
			if a == b or b == c or a == c:
				continue
			new_idx.append(a)
			new_idx.append(b)
			new_idx.append(c)
		if new_idx.size() == 0:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t2 in int(new_idx.size() / 3):
			st.add_vertex(new_verts[new_idx[t2 * 3]])
			st.add_vertex(new_verts[new_idx[t2 * 3 + 1]])
			st.add_vertex(new_verts[new_idx[t2 * 3 + 2]])
		st.generate_normals()
		var mat = m.surface_get_material(si)
		if mat != null:
			st.set_material(mat)
		var part: ArrayMesh = st.commit()
		for ps in part.get_surface_count():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.surface_get_arrays(ps))
			if mat != null:
				out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


func tris_of_mesh(m: Mesh) -> int:
	var t := 0
	for si in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(si)
		if arr.size() == 0:
			continue
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			t += int(idx.size() / 3)
		else:
			var v = arr[Mesh.ARRAY_VERTEX]
			if v != null:
				t += int(v.size() / 3)
	return t


func make_town_lod(map_node: Node3D) -> void:
	var full := 0
	var mid := 0
	var low := 0
	var made := 0
	var holder := Node3D.new()
	holder.name = "TownLOD"
	map_node.add_child(holder)
	for mi in map_node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		if m.get_parent() != null and String(m.get_parent().name) != "TownMesh":
			continue
		var t0: int = tris_of_mesh(m.mesh)
		full += t0
		var dec: ArrayMesh = decimate_mesh(m.mesh, H.LOD_CELL_MID)
		var t1: int = tris_of_mesh(dec)
		mid += t1
		var lod := MeshInstance3D.new()
		lod.name = String(m.name) + "_lod"
		lod.mesh = dec
		lod.material_override = m.material_override
		lod.transform = m.transform
		lod.cast_shadow = m.cast_shadow
		lod.visibility_range_begin = H.LOD_NEAR
		lod.visibility_range_end = H.LOD_MID
		holder.add_child(lod)
		var dec2: ArrayMesh = decimate_mesh(m.mesh, H.LOD_CELL_FAR)
		var t2: int = tris_of_mesh(dec2)
		low += t2
		var lod2 := MeshInstance3D.new()
		lod2.name = String(m.name) + "_lod2"
		lod2.mesh = dec2
		lod2.material_override = m.material_override
		lod2.transform = m.transform
		lod2.cast_shadow = m.cast_shadow
		lod2.visibility_range_begin = H.LOD_MID
		lod2.visibility_range_end = H.LOD_FAR
		holder.add_child(lod2)
		m.visibility_range_end = H.LOD_NEAR
		made += 1
	print("TOWNLOD near_m=", H.LOD_NEAR, " mid_m=", H.LOD_MID, " far_m=", H.LOD_FAR, " cell_mid=", H.LOD_CELL_MID, " cell_far=", H.LOD_CELL_FAR, " meshes=", made, " full_tris=", full, " mid_tris=", mid, " far_tris=", low)


func nearest_fp_dist(fp: Array, map_pos: Vector3, p: Vector3) -> float:
	var best := 1e9
	for r in fp:
		var rr: Rect2 = r
		var x0: float = map_pos.x + rr.position.x
		var z0: float = map_pos.z + rr.position.y
		var cx: float = clampf(p.x, x0, x0 + rr.size.x)
		var cz: float = clampf(p.z, z0, z0 + rr.size.y)
		var d: float = Vector2(p.x - cx, p.z - cz).length()
		if d < best:
			best = d
	return best


func make_zone_map() -> void:
	if OS.get_cmdline_user_args().has("--nomap"):
		print("ZONEMAP skipped by --nomap")
		return
	var key := "desert"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			# ٢٨-١٢ (main ٥:٤١): `--map=0` (رقم الفاريانت) كان بيتاخد كـkey للخريطة
			# ⇒ "ZONEMAP no_spec key=0" ⇒ الخريطة الحقيقية ما بتحمّلش والصناديق البيضا
			# بتطلع كبديل صامت. الأرقام مش مفاتيح — المفتاح اسم زي "desert".
			var _mv2 := a.substr(6)
			if not _mv2.is_valid_int():
				key = _mv2
	if H.game != null and H.game.get("map_key") != null:
		key = String(H.game.map_key)
	var MS = load("res://scripts/zone_maps.gd")
	if MS == null:
		print("ZONEMAP no_script")
		return
	var spec: Dictionary = MS.MAPS.get(key, {})
	if spec.is_empty():
		print("ZONEMAP no_spec key=", key)
		return
	var m = MS.new()
	m.SPEC = spec
	H.add_child(m)
	var st: Dictionary = m.build(H, Vector3.ZERO, 0.0)
	if st.is_empty() or int(st.get("meshes_in", 0)) <= 0:
		print("ZONEMAP failed key=", key, " ", JSON.stringify(st))
		m.queue_free()
		return
	H.zone_map_ok = true
	H.zone_map_stats = st
	# الخريطة بتتبني عند الأصل واللاعب بينزل مكان تاني — نستنى اللاعب ينزل ونلزقها تحته
	H._map_pending = m
	print("ZONEMAP pending_place")
	print("ZONEMAP built key=", key, " meshes=", st.get("meshes_in"), " tris=", st.get("tris"), " collision_faces=", st.get("collision_faces"), " textures=", st.get("textures"), " sal_painted=", st.get("sal_painted"), " footprints=", st.get("footprints"), " landing_sites=", st.get("landing_sites"))


# ٢٤-١٢: الشوارع كانت في الميني ماب بس. بقت تُبنى في العالم نفسه من نفس ملف
# data/map_masaken_el_salam.json، بمقاس مصغّر على العالم (٥٠٠م) وعرض ٦م للشارع.
# 24-12 (main ١:٠٦): عقد التكامل مع zone_minimap.gd — كل طريق [pts, width_world, width_m]
