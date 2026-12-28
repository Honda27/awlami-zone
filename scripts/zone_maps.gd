extends Node3D
const TexL = preload("res://scripts/tex_load.gd")
# ============================================================================
# بلدة ومعسكر جوي كامل — أولامي زون
# أصول: 3dassets.dev / Battle Royale Town and Airfield — 83 موديل GLB، ترخيص CC0 1.0
# (licenseLabel = "CC0 1.0 Universal" في كتالوج الباك، ومكتوب في LICENSE الباك)
# + أصول من مكتبة Touhid-HZ/shooter-asset-library (CC0، متحققة صف صف في manifest.json)
#
# الملف مستقل: مش بيلمس أي سكربت تاني ومش بيغير أي مشهد موجود.
# التوصيل: ZoneTown.build(world, Vector3(x, y, z)) من أي مكان.
#
# اللي بيعمله:
#   - يحمّل البلدة المجمّعة (459 شبكة / 470 ألف مثلث) ويدمجها بالخامة ⇒ عدد draw calls صغير
#   - يبني تصادم حقيقي (ConcavePolygonShape3D) للحيطان والأرضيات والأسقف
#   - يستخرج نقاط الإنزال من مواضع العناصر الفعلية (مدرج/حظيرة/برج/وقود/سوق/معسكر...)
#   - يوزّع تغطية إضافية من مكتبة الأصول على الشوارع
#   - يطلّع footprints للأبنية عشان المينيماب
# ============================================================================

var SPEC := {}
const SAL_DIR := "res://models/sal/"

# عناصر مش بتتحط في اللعبة: اللوت المعلّق (بيتولّد من كود اللعبة) والناس المتجمّدة
const SKIP_PATHS := ["loot-", "operator-"]

# الخامات اللي بتتحوّل لتصادم (حيطان/أرضيات/أسقف/أعمدة)
const SOLID := ["concrete", "brick", "glass", "steel", "timber", "gunmetal", "rust", "black", "olive", "orange"]

# نقاط الإنزال: بتتاخد من مواضع العناصر الحقيقية في البلدة، مش من إحداثيات مكتوبة بالإيد
const POI_RULES := [
	{"ar": "المدرج", "match": "runway-slab", "r": 30.0},
	{"ar": "المستودع الجوي", "match": "hangar-arch-bay", "r": 18.0},
	{"ar": "حظيرة الطيران", "match": "hangar-end-wall-door", "r": 15.0},
	{"ar": "برج المراقبة", "match": "control-tower-cab", "r": 14.0},
	{"ar": "محطة الوقود", "match": "fuel-pump-island", "r": 14.0},
	{"ar": "السوق", "match": "shop-bay-awning", "r": 14.0},
	{"ar": "الكتلة السكنية", "match": "balcony-bay", "r": 16.0},
	{"ar": "المعسكر", "match": "sandbag-emplacement", "r": 12.0},
	{"ar": "الحواجز", "match": "jersey-barrier", "r": 12.0},
	{"ar": "الورشة", "match": "wall-bay-roller-door", "r": 14.0},
	{"ar": "الممر الأرضي", "match": "taxiway-slab", "r": 24.0},
	{"ar": "الأسوار", "match": "fence-bay", "r": 20.0},
]

# تغطية إضافية من مكتبة الأصول (CC0) — براميل وصناديق وصخور
const COVER_SAL := ["k-survival-barrel", "k-survival-barrel-open", "k-survival-box-large",
	"k-survival-box", "k-furniture-cardboardboxclosed", "k-nature-rock-largea",
	"k-nature-rock-smallc", "k-nature-stone-largeb", "k-nature-log-stack"]
# شجر وصخور حوالين البلدة (CC0 من نفس المكتبة)
# 28-12 (main): صنوبر وبيرش أوروبي في صحرا مصر = المشهد غلط. اتشالوا من القايمة
# (الدالة زي ما هي) وبقى شجر ميت وشجيرات جافة وصخور.
const NATURE_SAL := ["q-trees-deadtree-2", "q-trees-tree-2", "q-trees-tree-6",
	"k-nature-plant-bushlarge", "k-nature-plant-bush",
	"q-nature150-rock-1", "q-nature150-rock-3"]

var stats := {}
var landing_sites: Array = []
var footprints: Array = []      # Rect2 (x,z,w,d) للأبنية — للمينيماب
var roads: Array = []           # Rect2 للممرات/المدرج
var bounds := AABB()
var sal_used := {}
var tex_applied := 0
var sal_painted := 0
var tree_tallest := 0.0
var tree_widest := 0.0


func build(parent: Node3D, center: Vector3, yaw_deg: float = 0.0) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var starter_path := String(SPEC.get("starter",""))
	var ps: PackedScene = load(starter_path)
	var inst: Node3D = null
	if ps != null:
		inst = ps.instantiate()
	else:
		# 23-12: ملفات 3dassets جاية KHR_mesh_quantization ومش مستوردة ⇒ تحميل وقت التشغيل
		inst = _load_glb_runtime(starter_path)
	if inst == null:
		push_error("ZONE_MAP starter missing")
		return stats
	add_child(inst)
	inst.transform = Transform3D.IDENTITY

	var by_mat := {}          # mat_name -> SurfaceTool
	var solid_faces := PackedVector3Array()
	var meshes_in := 0
	var tris := 0
	var skipped := 0
	var mat_of := {}
	var anchors := {}         # rule index -> Array[Vector3]

	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var path := _path_of(mi, inst)
		var drop := false
		for s in SKIP_PATHS:
			if path.contains(s):
				drop = true
				break
		if drop:
			skipped += 1
			continue
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		meshes_in += 1
		var xf: Transform3D = mi.global_transform
		# footprints للأبنية والممرات — المينيماب بيرسمها
		var ab: AABB = xf * mi.get_aabb()
		var r2 := Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z)
		if path.contains("taxiway-slab") or path.contains("runway-slab") or path.contains("pavement-slab"):
			if r2.size.x > 1.0 and r2.size.y > 1.0:
				roads.append(r2)
		elif path.contains("wall-bay") or path.contains("floor-slab") or path.contains("roof") or path.contains("hangar") or path.contains("shop-bay") or path.contains("control-tower"):
			if r2.size.x > 1.0 and r2.size.y > 1.0:
				footprints.append(r2)
		# مواضع نقاط الإنزال من العناصر الحقيقية
		var RULES: Array = SPEC.get("pois", POI_RULES)
		for ri in RULES.size():
			if path.contains(String(RULES[ri]["match"])):
				if not anchors.has(ri):
					anchors[ri] = []
				anchors[ri].append(xf.origin)
				break
		for si in mesh.get_surface_count():
			var mat := mesh.surface_get_material(si)
			var mname := "default"
			var solid := false
			if mat is BaseMaterial3D and bool(SPEC.get("solid_all", false)):
				solid = true
			if mat is BaseMaterial3D:
				mname = String(mat.resource_name)
				for s in SOLID:
					if mname.to_lower().contains(s):
						solid = true
						break
			var key := mname
			if not by_mat.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				if mat != null:
					st.set_material(mat)
				by_mat[key] = st
			by_mat[key].append_from(mesh, si, xf)
			var arr := mesh.surface_get_arrays(si)
			# 24-12 (عيب مقاس): كان بيعدّ VERTEX/3 — وده عدد الرؤوس مش المثلثات،
			# فكان بيطلع 145,876 بدل 576,540 الحقيقية (٤× أقل). العدّ الصح من الفهرس.
			var idx0 = arr[Mesh.ARRAY_INDEX]
			if idx0 != null and idx0.size() > 0:
				tris += int(idx0.size()) / 3
			else:
				tris += int(arr[Mesh.ARRAY_VERTEX].size()) / 3
			if solid:
				var idx = arr[Mesh.ARRAY_INDEX]
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				if idx == null:
					for v in verts:
						solid_faces.append(xf * v)
				else:
					for ii in idx.size():
						solid_faces.append(xf * verts[int(idx[ii])])

	# الدمج
	var merged := Node3D.new()
	merged.name = "TownMesh"
	add_child(merged)
	var draw_calls := 0
	var box := AABB()
	var box_first := true
	for key in by_mat.keys():
		var st2: SurfaceTool = by_mat[key]
		var m: ArrayMesh = st2.commit()
		if m == null:
			continue
		var mi2 := MeshInstance3D.new()
		mi2.mesh = m
		mi2.name = "m_" + key.replace(" ", "_").replace("/", "_")
		merged.add_child(mi2)
		# 24-12 (قرار main): LOD بعيد — البلدة مش بتترسم بعد ٤٠٠ م.
		mi2.visibility_range_begin = 0.0
		mi2.visibility_range_end = 400.0
		draw_calls += 1
		var ab: AABB = mi2.get_aabb()
		var vc: int = 0
		if m.get_surface_count() > 0:
			var arr2 := m.surface_get_arrays(0)
			vc = arr2[Mesh.ARRAY_VERTEX].size()
		print("MERGEDMESH ", mi2.name, " size=", ab.size, " min=", ab.position, " verts=", vc)
		box = ab if box_first else box.merge(ab)
		box_first = false

	# 24-12: مواد الميش المدمج للغابة جاية غامقة من غير تكستشر ⇒ الشجر سيلويت أسود.
	# نرفع المواد الغامقة (luminance < 0.15) بلون حسب نوعها.
	var fixed_dark := 0
	for mi7 in merged.get_children():
		var m7 := mi7 as MeshInstance3D
		if m7 == null or m7.mesh == null:
			continue
		var base_mat = m7.mesh.surface_get_material(0)
		var lum := -1.0
		var has_tex := false
		if base_mat is BaseMaterial3D:
			var b7 := base_mat as BaseMaterial3D
			has_tex = b7.albedo_texture != null
			lum = 0.2126 * b7.albedo_color.r + 0.7152 * b7.albedo_color.g + 0.0722 * b7.albedo_color.b
		if has_tex or lum < 0.0 or lum >= 0.15:
			continue
		var nm7 := String(m7.name).to_lower()
		var c7 := Color(0.42, 0.42, 0.42)
		if nm7.contains("foliage") or nm7.contains("leaf") or nm7.contains("tree") or nm7.contains("grass"):
			c7 = Color(0.30, 0.50, 0.26)
		elif nm7.contains("bark") or nm7.contains("timber") or nm7.contains("wood") or nm7.contains("log"):
			c7 = Color(0.46, 0.35, 0.23)
		elif nm7.contains("steel") or nm7.contains("gunmetal") or nm7.contains("metal"):
			c7 = Color(0.50, 0.52, 0.55)
		# 28-12 (main): الأسود الخالص مش موجود في الطبيعة. ميش الشارع/الأسفلت بياخد
		# تكستشر أسفلت دافي بـtriplanar (الـUV بتاع الموديل مش مناسب لتكستشر تاني).
		var _is_road := nm7.contains("black") or nm7.contains("road") or nm7.contains("asphalt") or nm7.contains("street")
		var mm7 := StandardMaterial3D.new()
		if _is_road:
			var _rtex: Texture2D = load("res://textures/terrain/Asphalt012_clean.jpg")
			if _rtex != null:
				mm7.albedo_texture = _rtex
				mm7.uv1_triplanar = true
				mm7.uv1_scale = Vector3(0.12, 0.12, 0.12)
				c7 = Color(0.42, 0.38, 0.33)
		mm7.albedo_color = c7
		mm7.roughness = 0.95
		mm7.emission_enabled = true
		mm7.emission = c7
		mm7.emission_energy_multiplier = 0.25
		m7.material_override = mm7
		fixed_dark += 1
	print("MERGEDDARK fixed=", fixed_dark, " merged_nodes=", merged.get_child_count())
	# 28-12 (main): ميش الشارع (m_black) لونه 0.24 رمادي غامق من غير تكستشر ⇒ بيبان أسود.
	# بيدّي أسفلت دافي بـtriplanar. مش بنلمس باقي المجموعات.
	var _road_fixed := 0
	var _rtex2: Texture2D = load("res://textures/terrain/Asphalt012_clean.jpg")
	for mi9 in merged.get_children():
		var m9 := mi9 as MeshInstance3D
		if m9 == null:
			continue
		var nm9 := String(m9.name).to_lower()
		if not (nm9.contains("black") or nm9.contains("road") or nm9.contains("asphalt") or nm9.contains("street")):
			continue
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.52, 0.46, 0.38)
		if _rtex2 != null:
			rm.albedo_texture = _rtex2
			rm.uv1_triplanar = true
			rm.uv1_scale = Vector3(0.12, 0.12, 0.12)
		rm.roughness = 0.95
		m9.material_override = rm
		_road_fixed += 1
	print("MERGEDROAD fixed=", _road_fixed, " tex=", _rtex2 != null)
	# 28-12 (main): تشخيص — خامة كل مجموعة بعد التعديل: مين لسه أسود ومن غير تكستشر.
	for mi8 in merged.get_children():
		var m8 := mi8 as MeshInstance3D
		if m8 == null or m8.mesh == null:
			continue
		var mat8 = m8.material_override
		if mat8 == null:
			mat8 = m8.mesh.surface_get_material(0)
		var col8 := Color(1, 1, 1)
		var tex8 := false
		if mat8 is BaseMaterial3D:
			col8 = (mat8 as BaseMaterial3D).albedo_color
			tex8 = (mat8 as BaseMaterial3D).albedo_texture != null
		print("MERGEDMAT ", m8.name, " albedo=", col8, " tex=", tex8, " override=", m8.material_override != null)
	# تصادم حقيقي
	if solid_faces.size() > 0:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(solid_faces)
		var body := StaticBody3D.new()
		body.name = "TownCollision"
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		add_child(body)

	var tex_map: Dictionary = SPEC.get("tex_map", {})
	tex_applied = 0
	for key in tex_map.keys():
		var mi3 = merged.get_node_or_null("m_" + String(key))
		if mi3 == null:
			continue
		var tex: Texture2D = TexL.tex(String(tex_map[key]))
		if tex == null:
			var img := Image.load_from_file(ProjectSettings.globalize_path(String(tex_map[key])))
			if img != null:
				tex = ImageTexture.create_from_image(img)
		if tex == null:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
		mat.roughness = 0.92
		mi3.material_override = mat
		tex_applied += 1
	# 23-12 (عيب مقيس): العدّاد كان بيعدّ خطوة tex_map بس ⇒ رقم مضلّل.
	# بقى بيعدّ كمان تيكستشرات مواد الموديل نفسه.
	var model_tex := 0
	for mi4 in inst.find_children("*", "MeshInstance3D", true, false):
		var m4 := mi4 as MeshInstance3D
		if m4.mesh == null:
			continue
		for si4 in m4.mesh.get_surface_count():
			var sm4 = m4.mesh.surface_get_material(si4)
			if sm4 is BaseMaterial3D and (sm4 as BaseMaterial3D).albedo_texture != null:
				model_tex += 1
	inst.queue_free()

	# نقاط الإنزال بأسماء عربية — مركز كل مجموعة عناصر
	landing_sites.clear()
	var RULES2: Array = SPEC.get("pois", POI_RULES)
	for ri in RULES2.size():
		if not anchors.has(ri):
			continue
		var pts: Array = anchors[ri]
		var acc := Vector3.ZERO
		for p in pts:
			acc += p
		acc /= float(pts.size())
		landing_sites.append({
			"ar": String(RULES2[ri]["ar"]),
			"pos": acc,
			"r": float(RULES2[ri]["r"]),
			"parts": pts.size(),
		})
	# لو مدرج/ممر اتحسبوا كتير، سيب أول نقطة لكل نوع
	landing_sites.sort_custom(func(a, b): return a["parts"] > b["parts"])

	# تغطية وشجر من مكتبة الأصول
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	if bool(SPEC.get("nature", true)):
		cover_count_and_nature(merged, rng, landing_sites)

	# الحدود والموقع النهائي
	position = center
	rotation_degrees.y = yaw_deg
	bounds = box
	stats = {
		"source": "3dassets.dev/battle-royale-town-and-airfield (CC0 1.0)",
		"meshes_in": meshes_in,
		"skipped": skipped,
		"tris": tris,
		"materials": draw_calls,
		"collision_faces": solid_faces.size() / 3,
		"size_x": snappedf(box.size.x, 0.1),
		"size_y": snappedf(box.size.y, 0.1),
		"size_z": snappedf(box.size.z, 0.1),
		"landing_sites": landing_sites.size(),
		"footprints": footprints.size(),
		"roads": roads.size(),
		"sal_models": sal_used.size(),
		"textures": tex_applied + model_tex,
		"model_textures": model_tex,
		"sal_painted": sal_painted,
		"ground": SPEC.get("ground", Color(0.30, 0.35, 0.22)),
		"tree_tallest_m": snappedf(tree_tallest, 0.1),
		"tree_widest_m": snappedf(tree_widest, 0.1),
		"build_ms": Time.get_ticks_msec() - t0,
	}
	print("TREES tallest_m=", snappedf(tree_tallest, 0.1), " widest_crown_m=", snappedf(tree_widest, 0.1), " ratio_to_player=", snappedf(tree_tallest / 1.8, 0.1))
	return stats


var cover_count := 0

func cover_count_and_nature(root: Node3D, rng: RandomNumberGenerator, sites: Array) -> void:
	# تغطية: براميل/صناديق/صخور حوالين كل نقطة إنزال
	for si in sites.size():
		var site: Dictionary = sites[si]
		var c: Vector3 = site["pos"]
		var rad: float = float(site["r"])
		for k in 10:
			var ang: float = rng.randf() * TAU
			var dist: float = rad * (0.35 + rng.randf() * 0.6)
			var name_i: String = COVER_SAL[rng.randi() % COVER_SAL.size()]
			var node := _spawn_sal(name_i, Vector3(c.x + cos(ang) * dist, 0.0, c.z + sin(ang) * dist), rng.randf() * 360.0, rng.randf_range(0.9, 1.25))
			if node != null:
				root.add_child(node)
				cover_count += 1
	# شجر وصخور حوالين البلدة (حلقة خارجية)
	var outer: float = max(bounds.size.x, bounds.size.z) * 0.62
	for k in 90:
		var ang2: float = rng.randf() * TAU
		var d2: float = outer + rng.randf() * outer * 0.55
		var name_n: String = NATURE_SAL[rng.randi() % NATURE_SAL.size()]
		var n2 := _spawn_sal(name_n, Vector3(cos(ang2) * d2, 0.0, sin(ang2) * d2), rng.randf() * 360.0, rng.randf_range(1.1, 2.2))
		if n2 != null:
			root.add_child(n2)


func _spawn_sal(model: String, pos: Vector3, yaw: float, scl: float) -> Node3D:
	var p := SAL_DIR + model + ".glb"
	if not ResourceLoader.exists(p):
		return null
	var ps: PackedScene = load(p)
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	n.position = pos
	n.rotation_degrees.y = yaw
	n.scale = Vector3.ONE * scl
	# 23-12: موديلات sal جاية unlit وبدون صور ⇒ كانت كتلة بيضا. مواد حقيقية بتدرّج.
	var low := model.to_lower()
	var nature := low.contains("tree") or low.contains("pine") or low.contains("bush") or low.contains("plant") or low.contains("log") or low.contains("branch")
	# 24-12 (عيب مقيس): مقاسات الشجر كانت ١٫١–٢٫٢ × مقاس الموديل ⇒ صنوبرة ١٩٫٦ م وعرض ١١ م.
	# بقى بنسكّل بالهدف: ارتفاع ٨–١٣ م، وتاج أقصى ٤٫٢ م.
	if nature:
		var ab0 := AABB()
		var first0 := true
		for mi6 in n.find_children("*", "MeshInstance3D", true, false):
			var m6 := mi6 as MeshInstance3D
			if m6.mesh == null:
				continue
			var a6: AABB = m6.get_aabb()
			ab0 = a6 if first0 else ab0.merge(a6)
			first0 = false
		var base_h: float = maxf(0.2, ab0.size.y)
		var base_w: float = maxf(0.2, maxf(ab0.size.x, ab0.size.z))
		var rng3 := RandomNumberGenerator.new()
		rng3.seed = hash(model) + int(pos.x * 3.0) + int(pos.z * 11.0)
		var th: float = rng3.randf_range(8.0, 13.0)
		var sy: float = th / base_h
		var sxz: float = minf(sy, 4.2 / base_w)
		n.scale = Vector3(sxz, sy, sxz)
		tree_tallest = maxf(tree_tallest, base_h * sy)
		tree_widest = maxf(tree_widest, base_w * sxz)
	if nature:
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = hash(model) + int(pos.x * 7.0) + int(pos.z * 13.0)
		# 24-12: الشجر كان بيطلع سيلويت أسود (luminance 0.108) — ألوان غامقة + ضوء خلفي.
		# ألوان أفتح + انبعاث صغير بيحاكي ضوء محيط عشان مايبقاش أسود في الظل.
		var green := Color(0.26, 0.46, 0.22).lerp(Color(0.36, 0.58, 0.28), rng2.randf())
		var brown := Color(0.40, 0.31, 0.20).lerp(Color(0.52, 0.40, 0.27), rng2.randf())
		for mi5 in n.find_children("*", "MeshInstance3D", true, false):
			var m5 := mi5 as MeshInstance3D
			if m5.mesh == null:
				continue
			var nm5 := String(m5.name).to_lower()
			# 24-12: اسم الجذع في موديلات sal هو "Bark" — الفلتر القديم مكانش بيشوفه
			# فالجذع كان بياخد لون الورق الأخضر. وكمان مفيش تكستشر خالص ⇒ الشجرة بتبان فلات.
			# المصدر: Quaternius — sal pack (models/sal/) · الترخيص CC0 1.0
			var trunk := nm5.contains("bark") or nm5.contains("trunk") or nm5.contains("wood") or nm5.contains("log") or nm5.contains("stem") or nm5.contains("branch")
			var mat5 := StandardMaterial3D.new()
			mat5.albedo_color = brown if trunk else Color(1.0, 1.0, 1.0)
			mat5.roughness = 1.0
			mat5.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			mat5.vertex_color_use_as_albedo = false
			if trunk:
				var bt: Texture2D = TexL.tex("res://models/sal/q-stylized-nature-pine-2_Bark_NormalTree.png")
				if bt != null:
					mat5.albedo_texture = bt
					mat5.albedo_color = Color(0.85, 0.78, 0.70)
			else:
				var lt: Texture2D = TexL.tex("res://models/sal/q-stylized-nature-pine-2_Leaf_Pine_C.png")
				if lt != null:
					mat5.albedo_texture = lt
					mat5.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					mat5.alpha_scissor_threshold = 0.45
					mat5.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat5.emission_enabled = true
			mat5.emission = mat5.albedo_color
			mat5.emission_energy_multiplier = 0.1
			m5.material_override = mat5
			sal_painted += 1
	sal_used[model] = int(sal_used.get(model, 0)) + 1
	return n


func _path_of(node: Node, stop: Node) -> String:
	var out := ""
	var cur := node
	while cur != null and cur != stop:
		out = String(cur.name) + "/" + out
		cur = cur.get_parent()
	return out


# ============================================================================
# مواصفات الخرائط — كل خريطة: مشهدها + جوها + أرضها + نقاط هبوطها
# كل الأصول CC0 1.0 متحققة (3dassets.dev / Kenney / Quaternius)
# ============================================================================
const MAPS := {
	"desert": {
		"name_ar": "الصحراء",
		"starter": "res://models/desert/desert-caravanserai-and-bazaar-ochre-car-e45a309c-starter-scene.glb",
		"ground": Color(0.78, 0.66, 0.45), "nature": false, "solid_all": true, "tex_map": {"cream": "res://textures/desert/old_sandstone_02.jpg", "white": "res://textures/desert/clay_plaster.jpg", "stone": "res://textures/desert/large_sandstone_blocks_01.jpg", "oak": "res://textures/desert/dark_wooden_planks.jpg", "blue": "res://textures/desert/blue_metal_plate.jpg"},
		"sun": Color(1.0, 0.93, 0.80), "sun_energy": 1.15, "sun_rot": Vector3(-38, 62, 0),
		"sky_top": Color(0.25, 0.45, 0.72), "sky_horizon": Color(0.90, 0.82, 0.66),
		"fog": Color(0.88, 0.80, 0.64), "fog_density": 0.0035,
		"pois": [
			{"ar": "البوابة المقببة", "match": "gatehouse", "r": 14.0},
			{"ar": "الفناء", "match": "courtyard-arcade", "r": 16.0},
			{"ar": "خان التجار", "match": "merchant-lodging", "r": 14.0},
			{"ar": "الإسطبل", "match": "stable-bay", "r": 12.0},
			{"ar": "السوق", "match": "bazaar", "r": 14.0},
			{"ar": "السطح", "match": "rooftop-stair", "r": 10.0},
			{"ar": "البئر", "match": "well", "r": 10.0},
			{"ar": "السور", "match": "wall", "r": 18.0},
		],
	},
	"forest": {
		"name_ar": "الغابة",
		"starter": "res://models/desert/desert-caravanserai-and-bazaar-ochre-car-e45a309c-starter-scene.glb",
		"ground": Color(0.28, 0.34, 0.21), "nature": true, "solid_all": true,
		"sun": Color(1.0, 0.96, 0.86), "sun_energy": 1.0, "sun_rot": Vector3(-34, 118, 0),
		"sky_top": Color(0.34, 0.47, 0.62), "sky_horizon": Color(0.78, 0.82, 0.80),
		"fog": Color(0.74, 0.79, 0.76), "fog_density": 0.0075,
		"pois": [
			{"ar": "بوابة الحصن", "match": "palisade-gate", "r": 14.0},
			{"ar": "السور الخشبي", "match": "palisade-bay", "r": 18.0},
			{"ar": "السلك الشائك", "match": "chain-link-bay", "r": 14.0},
			{"ar": "برج المراقبة", "match": "watch-tower", "r": 12.0},
			{"ar": "الكوخ", "match": "hut", "r": 12.0},
			{"ar": "الورشة", "match": "shed", "r": 12.0},
			{"ar": "البئر", "match": "well", "r": 10.0},
			{"ar": "النار", "match": "fire", "r": 10.0},
		],
	},
	"snow": {
		"name_ar": "الثلج",
		"starter": "res://models/snow/alpine-snow-village-alpine-village-squar-027f04a9-starter-scene.glb",
		"ground": Color(0.92, 0.94, 0.97), "nature": false, "solid_all": true,
		"sun": Color(0.92, 0.96, 1.0), "sun_energy": 0.85, "sun_rot": Vector3(-28, 140, 0),
		"sky_top": Color(0.42, 0.55, 0.72), "sky_horizon": Color(0.86, 0.90, 0.94),
		"fog": Color(0.86, 0.90, 0.95), "fog_density": 0.0060,
		"pois": [
			{"ar": "الساحة", "match": "village-squar", "r": 16.0},
			{"ar": "الشاليهات", "match": "chalet", "r": 14.0},
			{"ar": "المخبز", "match": "bakery", "r": 12.0},
			{"ar": "الكنيسة", "match": "chapel", "r": 12.0},
			{"ar": "برج الساعة", "match": "belfry", "r": 12.0},
			{"ar": "بيت الضيافة", "match": "guesthouse", "r": 14.0},
			{"ar": "الجناح", "match": "pavilion", "r": 12.0},
			{"ar": "الغابة", "match": "pine", "r": 18.0},
		],
	},
}

# تحميل GLB وقت التشغيل (بدل الاستيراد): بيجرّب المسار زي ما هو، وبعدين نسخة _q المتحوّلة
func _load_glb_runtime(path: String) -> Node3D:
	var tries: Array[String] = [path]
	if path.contains("/models/forest/"):
		tries.append(path.replace("/models/forest/", "/models/forest_q/"))
	if path.contains("/models/squad/"):
		tries.append(path.replace("/models/squad/", "/models/squad_q/"))
	for p2 in tries:
		if not FileAccess.file_exists(p2):
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(p2, st) != OK:
			continue
		var scn := doc.generate_scene(st)
		if scn is Node3D:
			print("ZONE_MAP runtime_glb=", p2)
			return scn as Node3D
	return null
