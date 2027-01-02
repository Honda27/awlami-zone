extends RefCounted
# ============================================================================
# وحدة loot — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H` — مفيش نسخة تانية من الحالة.
# ============================================================================
var H = null


func _init(host) -> void:
	H = host


func make_loot_renderers():
	# ٢٩-١٢: لون الصندوق دهبي وصندوق الذخيرة أخضر — بيبانوا من بعيد زي باقي الغنائم
	var colors = {"chest": Color(0.900, 0.660, 0.120), "ammo_box": Color(0.180, 0.470, 0.200),
		"ar": Color(0.350, 0.210, 0.035), "smg": Color(0.350, 0.297, 0.070), "sniper": Color(0.087, 0.262, 0.350),
		"pistol": Color(0.280, 0.280, 0.280), "medkit": Color(0.350, 0.070, 0.070), "armor": Color(0.070, 0.193, 0.350), "ammo": Color(0.105, 0.315, 0.140)}
	var box_mesh = BoxMesh.new()
	box_mesh.size = Vector3(0.6, 0.18, 0.3)
	var beam_mesh = CylinderMesh.new()
	beam_mesh.top_radius = 0.12
	beam_mesh.bottom_radius = 0.34
	beam_mesh.height = 3.0
	beam_mesh.radial_segments = 8
	var crate_detail := false
	for kind in H.loot_kinds:
		crate_detail = false
		# 23-12 (#23): الأنواع الجديدة مالهاش لون في القاموس -> colors[kind] كان بيرمي
		# خطأ ويوقف بناء الرندرات كلها. دلوقتي لون افتراضي حسب النوع.
		var col: Color = colors.get(kind, Color(0.105, 0.126, 0.063) if kind.begins_with("ammo") else Color(0.147, 0.105, 0.056))
		var m = StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.15
		# 23-12: السلاح بياخد موديله، والذخيرة صندوق بمقاس عيارها
		var mesh: Mesh = box_mesh
		var sc := 1.0
		var off := Vector3.ZERO
		if H.LOOT_MODEL.has(kind):
			var ps = load(String(H.LOOT_MODEL[kind]))
			if ps != null:
				var inst = ps.instantiate()
				var mss = inst.find_children("*", "MeshInstance3D", true, false)
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var parts := 0
				var surfs := 0
				for mi2 in mss:
					if mi2.mesh == null:
						continue
					var xf2 := Transform3D.IDENTITY
					var cur: Node = mi2
					while cur != null and cur != inst:
						if cur is Node3D:
							xf2 = (cur as Node3D).transform * xf2
						cur = cur.get_parent()
					for si2 in mi2.mesh.get_surface_count():
						st.append_from(mi2.mesh, si2, xf2)
						surfs += 1
					parts += 1
				if parts > 0:
					var merged: ArrayMesh = st.commit()
					# 23-12: تفاصيل M416 — quad rail قدام وريد دوت فوق
					if kind == "m416":
						merged = add_rail_and_dot(merged, merged.get_aabb())
					mesh = merged
					print("LOOTGUN parts kind=", kind, " mesh_nodes=", mss.size(), " drawn=", parts, " surfaces=", surfs)
					print("LOOTGUN aabb kind=", kind, " size=", mesh.get_aabb().size, " pos=", mesh.get_aabb().position)
					var ab: AABB = mesh.get_aabb()
					var longest: float = maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
					if longest > 0.001:
						sc = 1.70 / longest
					# 23-12: off من غير ضرب في sc — الأساس b فيه sc أصلاً، فالضرب كان بيطلّع الموديل برة الكادر
					off = -ab.get_center()
					# اتجاه موحّد لكل الموديلات: الطويل على X، والتاني على Y، وميل ثابت
					var fx := Basis.IDENTITY
					var sz := ab.size
					if sz.y >= sz.x and sz.y >= sz.z:
						fx = Basis(Vector3.BACK, deg_to_rad(90.0))
						sz = Vector3(sz.y, sz.x, sz.z)
					elif sz.z > sz.x:
						fx = Basis(Vector3.UP, deg_to_rad(90.0))
						sz = Vector3(sz.z, sz.y, sz.x)
					if sz.z > sz.y:
						fx = Basis(Vector3.RIGHT, deg_to_rad(90.0)) * fx
					fx = Basis(Vector3.BACK, deg_to_rad(6.0)) * fx
					H.loot_fix[kind] = fx
				inst.queue_free()
		elif H.LOOT_AMMO_SIZE.has(kind):
			mesh = ammo_crate_mesh(H.LOOT_AMMO_SIZE[kind])
		elif OS.get_cmdline_user_args().has("--oldloot"):
			# للمقارنة قبل/بعد فقط
			mesh = box_mesh
		else:
			# مش سلاح ومش ذخيرة (شنطة/درع/دواء) ⇒ صندوق بحواف مش مكعب مسطّح
			mesh = loot_crate_mesh(H.LOOT_CRATE_SIZE)
			crate_detail = true
		# ٢٩-١٢: الصندوق أكبر من الغنيمة العادية عشان يبان إنه صندوق
		if kind == "chest":
			sc = 1.45
		elif kind == "ammo_box":
			sc = 1.15
		H.loot_scale[kind] = sc
		H.loot_off[kind] = off
		if H.LOOT_MODEL.has(kind):
			print("LOOTGUN kind=", kind, " loaded=", mesh != box_mesh, " aabb=", (mesh.get_aabb().size if mesh != null else Vector3.ZERO), " sc=", snappedf(sc, 0.001))
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = 0
		var mmi = MultiMeshInstance3D.new()
		mmi.name = "loot_mm0"
		mmi.multimesh = mm
		if H.LOOT_MODEL.has(kind):
			# 23-12: مادة الموديل metallic=1.0 وrough=1.0 → البندقية بتطلع سودا على الأرض
			# مادة السلاح (الموديلات من غير تكستشر) — لون مختلف شوية لكل نوع
			var gmat := StandardMaterial3D.new()
			# 28-12 (main): الافتراضي كان (0.147,0.150,0.158) — على الرمل بيبان مستطيل أسود.
			# لون خشب/معدن دافي بدل الأسود.
			gmat.albedo_color = H.GUN_TINT.get(kind, Color(0.36, 0.29, 0.20))
			gmat.metallic = 0.05
			gmat.roughness = 0.60
			var use_emis: bool = OS.get_cmdline_user_args().has("--emis")
			gmat.emission_enabled = use_emis
			if use_emis:
				gmat.emission = gmat.albedo_color
				gmat.emission_energy_multiplier = 0.5
			mmi.material_override = gmat
		else:
			mmi.material_override = m
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.layers = 1 | H.LOOT_LAYER_BIT
		H.add_child(mmi)
		H.loot_mm[kind] = mm
		if H.LOOT_AMMO_SIZE.has(kind):
			var dm := MultiMesh.new()
			dm.transform_format = MultiMesh.TRANSFORM_3D
			dm.mesh = ammo_detail_mesh(H.LOOT_AMMO_SIZE[kind])
			dm.instance_count = 0
			var dmi := MultiMeshInstance3D.new()
			dmi.name = "loot_mm100"
			dmi.multimesh = dm
			var dmat := StandardMaterial3D.new()
			dmat.albedo_color = Color(0.049, 0.056, 0.032)
			dmat.metallic = 0.25
			dmat.roughness = 0.55
			dmi.material_override = dmat
			dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dmi.layers = 1 | H.LOOT_LAYER_BIT
			H.add_child(dmi)
			H.loot_detail[kind] = dm
		if crate_detail:
			var cm := MultiMesh.new()
			cm.transform_format = MultiMesh.TRANSFORM_3D
			cm.mesh = loot_crate_detail_mesh(H.LOOT_CRATE_SIZE)
			cm.instance_count = 0
			var cmi := MultiMeshInstance3D.new()
			cmi.name = "loot_mm101"
			cmi.multimesh = cm
			var cmat := StandardMaterial3D.new()
			cmat.albedo_color = Color(0.92, 0.86, 0.42)
			cmat.metallic = 0.15
			cmat.roughness = 0.45
			cmat.emission_enabled = true
			cmat.emission = Color(1.0, 0.92, 0.45)
			cmat.emission_energy_multiplier = 0.55
			cmi.material_override = cmat
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cmi.layers = 1 | H.LOOT_LAYER_BIT
			H.add_child(cmi)
			H.loot_detail[kind] = cm
		var bm = StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.albedo_color = Color(col.r, col.g, col.b, 0.22)
		# 24-12: كان CULL_DISABLED ⇒ لو الكاميرا دخلت جوّه الشعاع بيملا الشاشة كلها
		# كشريط رمادي. CULL_BACK بيخلي الوش الداخلي مايترسمش.
		bm.cull_mode = BaseMaterial3D.CULL_BACK
		var bmm = MultiMesh.new()
		bmm.transform_format = MultiMesh.TRANSFORM_3D
		bmm.mesh = beam_mesh
		bmm.instance_count = 0
		var bmmi = MultiMeshInstance3D.new()
		bmmi.name = "loot_mm1"
		bmmi.multimesh = bmm
		bmmi.material_override = bm
		bmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(bmmi)
		H.loot_beam[kind] = bmm




# 23-12: صندوق ذخيرة — جسم (لون العيار) + تفاصيل (لون غامق) في ميشين
# 24-12 (طلب main): صندوق اللوت كان BoxMesh مسطّح 0.6×0.18×0.3 بلون واحد بلا تفاصيل
# ⇒ من فوق بيبان مستطيل أخضر فلات. بقى صندوق بحواف وغطا ناتئ وأركان معدنية.


func loot_crate_mesh(sz: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := BoxMesh.new()
	body.size = sz
	st.append_from(body, 0, Transform3D(Basis.IDENTITY, Vector3.ZERO))
	var lid := BoxMesh.new()
	lid.size = Vector3(sz.x * 1.08, sz.y * 0.16, sz.z * 1.08)
	st.append_from(lid, 0, Transform3D(Basis.IDENTITY, Vector3(0, sz.y * 0.52, 0)))
	var band := BoxMesh.new()
	band.size = Vector3(sz.x * 1.03, sz.y * 0.09, sz.z * 1.03)
	for by in [-0.24, 0.24]:
		st.append_from(band, 0, Transform3D(Basis.IDENTITY, Vector3(0, sz.y * by, 0)))
	var post := BoxMesh.new()
	post.size = Vector3(sz.x * 0.10, sz.y * 1.02, sz.z * 0.10)
	for px in [-0.45, 0.45]:
		for pz in [-0.45, 0.45]:
			st.append_from(post, 0, Transform3D(Basis.IDENTITY, Vector3(sz.x * px, 0, sz.z * pz)))
	st.generate_normals()
	return st.commit()


# علامة الصندوق: لوحة فاتحة على الغطا + قفل + شرايط جناب — بلون مختلف عشان تبان من بعيد


func loot_crate_detail_mesh(sz: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plate := BoxMesh.new()
	plate.size = Vector3(sz.x * 0.46, sz.y * 0.07, sz.z * 0.46)
	st.append_from(plate, 0, Transform3D(Basis.IDENTITY, Vector3(0, sz.y * 0.62, 0)))
	var latch := BoxMesh.new()
	latch.size = Vector3(sz.x * 0.13, sz.y * 0.20, sz.z * 0.06)
	st.append_from(latch, 0, Transform3D(Basis.IDENTITY, Vector3(0, sz.y * 0.36, sz.z * 0.55)))
	var stripe := BoxMesh.new()
	stripe.size = Vector3(sz.x * 0.08, sz.y * 0.72, sz.z * 1.04)
	for sx2 in [-0.30, 0.30]:
		st.append_from(stripe, 0, Transform3D(Basis.IDENTITY, Vector3(sz.x * sx2, 0, 0)))
	st.generate_normals()
	return st.commit()


func ammo_crate_mesh(sz: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := BoxMesh.new()
	body.size = sz
	st.append_from(body, 0, Transform3D(Basis.IDENTITY, Vector3.ZERO))
	return st.commit()


# 23-12: تفاصيل الصندوق: غطا ناتئ + شريطين + شنطة + قفل + أضلاع على الجناب


func ammo_detail_mesh(sz: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lid := BoxMesh.new()
	lid.size = Vector3(sz.x * 1.12, sz.y * 0.18, sz.z * 1.12)
	st.append_from(lid, 0, Transform3D(Basis.IDENTITY, Vector3(0, sz.y * 0.58, 0)))
	var strap := BoxMesh.new()
	strap.size = Vector3(sz.x * 0.10, sz.y * 1.16, sz.z * 1.14)
	for sx in [-0.27, 0.27]:
		st.append_from(strap, 0, Transform3D(Basis.IDENTITY, Vector3(sz.x * sx, sz.y * 0.02, 0)))
	var handle := BoxMesh.new()
	handle.size = Vector3(sz.x * 0.40, sz.y * 0.16, sz.z * 0.16)
	st.append_from(handle, 0, Transform3D(Basis.IDENTITY, Vector3(0, sz.y * 0.78, 0)))
	var latch := BoxMesh.new()
	latch.size = Vector3(sz.x * 0.16, sz.y * 0.30, sz.z * 0.07)
	st.append_from(latch, 0, Transform3D(Basis.IDENTITY, Vector3(0, sz.y * 0.40, sz.z * 0.56)))
	var rib := BoxMesh.new()
	rib.size = Vector3(sz.x * 1.01, sz.y * 0.06, sz.z * 1.01)
	for ry in [-0.30, 0.30]:
		st.append_from(rib, 0, Transform3D(Basis.IDENTITY, Vector3(0, sz.y * ry, 0)))
	# زوايا معدنية
	var post := BoxMesh.new()
	post.size = Vector3(sz.x * 0.10, sz.y * 1.12, sz.z * 0.10)
	for px in [-0.46, 0.46]:
		for pz in [-0.46, 0.46]:
			st.append_from(post, 0, Transform3D(Basis.IDENTITY, Vector3(sz.x * px, 0, sz.z * pz)))
	return st.commit()


# 23-12: دمج كل أجزاء موديل السلاح في ميش واحد
# 23-12: أعلى نقطة في الميش جوه مدى X معين — عشان الـrail ينام على الـhandguard مش يعوم
# 23-12: موديلات FBX دي نورمالها مقلوب — السطح العلوي بيطلع أغمق من اللي تحته.


func flip_normals(m: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var nrm = arr[Mesh.ARRAY_NORMAL]
		if nrm == null:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			continue
		var nn: PackedVector3Array = nrm
		for i in nn.size():
			nn[i] = -nn[i]
		arr[Mesh.ARRAY_NORMAL] = nn
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


func top_y_in_range(m: ArrayMesh, x0: float, x1: float) -> float:
	var best := -1e9
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v in verts:
			if v.x >= x0 and v.x <= x1 and v.y > best:
				best = v.y
	return best


# 23-12: quad rail على الـhandguard + ريد دوت فوق المستقبل (مساحة الميش: X طول، Y فوق)


func add_rail_and_dot(base: ArrayMesh, ab: AABB) -> ArrayMesh:
	var L: float = ab.size.x
	var H: float = ab.size.y
	var W: float = ab.size.z
	var zc: float = ab.position.z + W * 0.5
	var top: float = ab.position.y + H
	var rail_x0: float = ab.position.x + L * 0.47
	var rail_x1: float = ab.position.x + L * 0.85
	var hg_top: float = top_y_in_range(base, rail_x0, rail_x1)
	var rail_h: float = H * 0.024
	var tooth_h: float = H * 0.012
	# الإضافات في ميش لوحدها — نورمالها بتتعكس عشان تشبه جسم الموديل (نورماله مقلوب)
	var ex_st := SurfaceTool.new()
	ex_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dot := BoxMesh.new()
	dot.size = Vector3(L * 0.09, H * 0.15, W * 1.20)
	ex_st.append_from(dot, 0, Transform3D(Basis.IDENTITY, Vector3(ab.position.x + L * 0.35, top + H * 0.08, zc)))
	var tube := BoxMesh.new()
	tube.size = Vector3(L * 0.045, H * 0.11, W * 0.75)
	ex_st.append_from(tube, 0, Transform3D(Basis.IDENTITY, Vector3(ab.position.x + L * 0.35, top + H * 0.21, zc)))
	var rail := BoxMesh.new()
	rail.size = Vector3(rail_x1 - rail_x0, rail_h, W * 0.92)
	ex_st.append_from(rail, 0, Transform3D(Basis.IDENTITY, Vector3((rail_x0 + rail_x1) * 0.5, hg_top - rail_h * 0.45, zc)))
	var tooth := BoxMesh.new()
	tooth.size = Vector3(L * 0.010, tooth_h, W * 0.92)
	for ti in 10:
		var tx: float = rail_x0 + (rail_x1 - rail_x0) * (0.08 + 0.09 * float(ti))
		ex_st.append_from(tooth, 0, Transform3D(Basis.IDENTITY, Vector3(tx, hg_top + rail_h * 0.10 + tooth_h * 0.5, zc)))
	var extras: ArrayMesh = ex_st.commit()
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for si in base.get_surface_count():
		st2.append_from(base, si, Transform3D.IDENTITY)
	for si in extras.get_surface_count():
		st2.append_from(extras, si, Transform3D.IDENTITY)
	print("M416 rail hg_top=", snappedf(hg_top, 0.001), " rail_h=", snappedf(rail_h, 0.001))
	return st2.commit()


func merge_gun_mesh(path: String) -> ArrayMesh:
	var ps = load(path)
	if ps == null:
		return null
	var inst = ps.instantiate()
	var mss = inst.find_children("*", "MeshInstance3D", true, false)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := 0
	for mi2 in mss:
		if mi2.mesh == null:
			continue
		var xf2 := Transform3D.IDENTITY
		var cur: Node = mi2
		while cur != null and cur != inst:
			if cur is Node3D:
				xf2 = (cur as Node3D).transform * xf2
			cur = cur.get_parent()
		for si2 in mi2.mesh.get_surface_count():
			st.append_from(mi2.mesh, si2, xf2)
		parts += 1
	if parts == 0:
		inst.queue_free()
		return null
	# 23-12 (قرار main 08:09): النورمال يتولد من الـwinding بدل ما نعكسه — يخلي الموديل كله متسق
	st.generate_normals()
	var merged: ArrayMesh = st.commit()
	inst.queue_free()
	return merged


var _loot_live := 0
var _loot_virtual := 0
var _loot_print_ms := 0


func tick_loot():
	if H.game == null or H.game.loot == null:
		return
	# ٣٠-١٢ (main ٠٠:٠٠): LOD على الـMultiMesh نفسه — ٨٤١٨ عنصر كانوا كلهم في الميش.
	# القريب بس (≤ LOOT_LIVE_R) بيتحط في الـMultiMesh، والبعيد بيفضل في السجل (virtual).
	var _cam0: Camera3D = H.get_viewport().get_camera_3d()
	var _cpos: Vector3 = _cam0.global_position if _cam0 != null else Vector3.ZERO
	var _live_r := 45.0
	for _a0 in OS.get_cmdline_user_args():
		if str(_a0).begins_with("--lootr="):
			_live_r = float(str(_a0).split("=")[1])
	var counts = {}
	var virtual_n := 0
	# ٣٠-١٢ (build ٠٨:٠٠): نفصل السببين — عقدة مش موجودة (nulln) ولا موجودة وبعيدة (farn).
	var null_n := 0
	var far_n := 0
	for kind in H.loot_kinds:
		counts[kind] = 0
	for item in H.game.loot:
		var kind = item["kind"]
		if not counts.has(kind):
			continue
		var nd0 = item["node"]
		if nd0 == null or not is_instance_valid(nd0):
			virtual_n += 1
			null_n += 1
			continue
		if (_cpos - (nd0 as Node3D).position).length() > _live_r:
			virtual_n += 1
			far_n += 1
			continue
		counts[kind] += 1
	_loot_live = 0
	for kind in H.loot_kinds:
		_loot_live += int(counts[kind])
	_loot_virtual = virtual_n
	# عدّادات الكتابة في الميش: بتتحسب هنا لأن سطر LOOT_RENDER فوق حلقة الكتابة.
	var written := 0
	var overflow := 0
	for kind in H.loot_kinds:
		# 26-12 (main ٨:٠٥): المفاتيح بتتعمل في make_loot_renderers — أي نوع لسه
		# مالوش MultiMesh بيتخطى بدل ما يرمي «Invalid access to key» ١٧ مرة.
		if not H.loot_mm.has(kind):
			continue
		H.loot_mm[kind].instance_count = counts[kind]
		if H.loot_detail.has(kind):
			H.loot_detail[kind].instance_count = counts[kind]
		if H.loot_beam.has(kind):
			H.loot_beam[kind].instance_count = counts[kind]
	var seen = {}
	for kind in H.loot_kinds:
		seen[kind] = 0
	for item in H.game.loot:
		var kind = item["kind"]
		if not H.loot_mm.has(kind):
			continue
		var node = item["node"]
		# ٢٦-١٢ (كراش signal 11 بعد ~١٣ ث من اللعب — اتقاس: بيختفي مع --skiploot ويرجع
		# مع بناء اللوت، والحراسة دي بتمنعه): العقدة ممكن تكون اتحررت (العنصر اتلمّ)
		# وهي لسه في قائمة اللوت ⇒ قراءة .position بعد التحرير = use-after-free = كراش.
		if node == null or not is_instance_valid(node):
			continue
		var p = node.position
		# ٣٠-١٢: البعيد مش بيتحط في الميش خالص (LOD) — والالتقاط بيقرا من السجل.
		if (_cpos - p).length() > _live_r:
			continue
		# ٣٠-١٢ (main ٠٦:٥٢): العدّاد كان بيزيد قبل فلتر الـLOD، فالعناصر الحيّة كانت
		# بتتكتب على فهارس محسوبة على (حي + بعيد) بينما instance_count = الحيّ بس.
		# أي فهرس ≥ instance_count بيتجاهله المحرك ⇒ عنصر حيّ مش بيتعرض = عنصر ضايع.
		# الفهرس بقى بيتحسب بعد كل الفلاتر، فالتعبئة كثيفة من 0 لـcounts[kind]-1.
		var i = seen[kind]
		seen[kind] = i + 1
		if i >= int(counts[kind]):
			overflow += 1
			continue
		written += 1
		var bob = sin(H._t * 2.4 + float(item["id"])) * 0.07
		var ang: float = 0.0 if H.loot_freeze_spin else H._t * 1.6 + float(item["id"])
		var b = Basis(Vector3.UP, ang)
		var sc2: float = H.loot_scale.get(kind, 1.0)
		var fx2: Basis = H.loot_fix.get(kind, Basis.IDENTITY)
		b = b * fx2
		if sc2 != 1.0:
			b = b.scaled(Vector3(sc2, sc2, sc2))
		var off2: Vector3 = H.loot_off.get(kind, Vector3.ZERO)
		H.loot_mm[kind].set_instance_transform(i, Transform3D(b, p + Vector3(0, bob, 0) + b * off2))
		if H.loot_detail.has(kind):
			H.loot_detail[kind].set_instance_transform(i, Transform3D(b, p + Vector3(0, bob, 0) + b * off2))
		if H.loot_beam.has(kind):
			# 24-12 (RPT86، مقاس): شعاع ٣ م على ٢ م من الكاميرا = ٥٩٧ بكسل طول
			# (COLHIT: rect 157.8×597.4) ⇒ شريط رمادي شفاف بيغطي نص الكادر.
			# بنصغّر الشعاع لأقرب من ٤٫٥ م من الكاميرا بدل ما يتشال (يفضل علامة من بعيد).
			var bc: Camera3D = H.get_viewport().get_camera_3d()
			var bb2 := Basis.IDENTITY
			if bc != null and (p - bc.global_position).length() < 4.5:
				bb2 = Basis.IDENTITY.scaled(Vector3(0.001, 0.001, 0.001))
			H.loot_beam[kind].set_instance_transform(i, Transform3D(bb2, p + Vector3(0, 1.4, 0)))

	# ٣٠-١٢: الطباعة بقت بعد حلقة الكتابة — قبلها written/overflow كانوا دايماً صفر،
	# فـlost كان بيطلع = live ويقول إن كل الغنايم ضايعة وهي مش كده.
	if Time.get_ticks_msec() - _loot_print_ms > 1000:
		_loot_print_ms = Time.get_ticks_msec()
		print("LOOT_RENDER live=%d virtual=%d nulln=%d farn=%d total=%d r=%.0f written=%d overflow=%d lost=%d" % [
			_loot_live, _loot_virtual, null_n, far_n, H.game.loot.size(), _live_r, written, overflow,
			_loot_live - written])