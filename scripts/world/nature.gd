extends RefCounted
# ============================================================================
# وحدة nature — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H`.
# ============================================================================
const TREE_BILLBOARD_SHADER = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform float alpha_cut = 0.42;

varying float v_angle;
varying float v_dist;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(center, 1.0));
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(sc, 0.0, 0.0, 0.0), vec4(0.0, sc, 0.0, 0.0), vec4(0.0, 0.0, sc, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	vec3 to_cam = CAMERA_POSITION_WORLD - center;
	to_cam.y = 0.0;
	to_cam = normalize(to_cam);
	float cam_az = atan(-to_cam.x, -to_cam.z);
	float inst_yaw = COLOR.a * 6.2831853;
	float rel = cam_az - inst_yaw;
	v_angle = mod(floor(mod(rel / 0.7853982 + 0.5, 8.0)), 8.0);
	v_dist = length(center - CAMERA_POSITION_WORLD);
}

void fragment() {
	float idx = v_angle;
	vec2 tile = vec2(mod(idx, 4.0), floor(idx / 4.0));
	vec2 uv = (UV + tile) / vec2(4.0, 2.0);
	if (v_dist < 5.0) {
		discard;
	}
	vec4 t = texture(atlas, uv);
	if (t.a < alpha_cut) {
		discard;
	}
	ALBEDO = t.rgb * COLOR.rgb;
	// كارت البيلبورد: النورمال على الكاميرا عشان ضهر الكارت ما يبقاش أسود
	NORMAL = vec3(0.0, 0.0, 1.0);
	BACKLIGHT = t.rgb * 0.35;
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
}
"""
var H = null
var _shadow_cut := 0


func _init(host) -> void:
	H = host


func crown_mesh() -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng = RandomNumberGenerator.new()
	rng.seed = 2024
	var cards = 700
	for i in cards:
		var t = float(i) / float(cards)
		var y = 1.3 + t * 7.2
		var rad = lerp(4.6, 0.6, pow(t, 0.6))
		var ang = rng.randf() * TAU
		var rr = rad * sqrt(rng.randf())
		var pos = Vector3(cos(ang) * rr, y, sin(ang) * rr)
		var size = rng.randf_range(0.38, 0.55)
		var quad = PlaneMesh.new()
		quad.size = Vector2(size, size)
		var rot = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.9, 0.9)) * Basis(Vector3.FORWARD, rng.randf_range(-0.6, 0.6))
		st.append_from(quad, 0, Transform3D(rot, pos))
	st.generate_normals()
	return st.commit()


func tree_card() -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad = PlaneMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.orientation = PlaneMesh.FACE_Z
	st.append_from(quad, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)))
	st.generate_normals()
	return st.commit()


func paint_nature() -> void:
	# 24-12 (عيب main): شجر SAL بيطلع أبيض/رمادي — خامة الورق مش في الباك.
	# بنمرّ على كل ميش في العالم ونحط خامة لحاء/ورق لأي نود بلا خامة.
	var leaf_tex: Texture2D = load("res://textures/bush_leaves.png")
	var bark_tex: Texture2D = load("res://textures/bark.png")
	if leaf_tex == null:
		var li := Image.load_from_file(ProjectSettings.globalize_path("res://textures/bush_leaves.png"))
		if li != null:
			leaf_tex = ImageTexture.create_from_image(li)
	if bark_tex == null:
		var bi := Image.load_from_file(ProjectSettings.globalize_path("res://textures/bark.png"))
		if bi != null:
			bark_tex = ImageTexture.create_from_image(bi)
	var painted := 0
	for n in H.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or m.mesh.get_surface_count() == 0:
			continue
		var nm := String(m.name).to_lower()
		var t: Texture2D = null
		# 24-12 (عيب main): مبانٍ بديلة اسمها low-detail-building-* كانت علب بيضة ١٦ م.
		if nm.contains("low-detail") or nm.contains("placeholder"):
			# 24-12 (عيب main): مبانٍ بديلة ٤×١٦×٤ كانت علب بيضة. لون جص ثابت + تكستشر لو متاح.
			var bmat2 := StandardMaterial3D.new()
			var bt: Texture2D = load("res://textures/Plaster001_color.jpg")
			if bt == null:
				var bi2 := Image.load_from_file(ProjectSettings.globalize_path("res://textures/Plaster001_color.jpg"))
				if bi2 != null:
					bt = ImageTexture.create_from_image(bi2)
			if bt != null:
				bmat2.albedo_texture = bt
				bmat2.uv1_triplanar = true
				bmat2.uv1_scale = Vector3(0.3, 0.3, 0.3)
			else:
				bmat2.albedo_color = Color(0.72, 0.66, 0.56)
			bmat2.roughness = 0.92
			m.material_override = bmat2
			# 24-12 (قرار main): العلب البيضة دي مبانٍ بديلة (placeholder) اتغطت بمبانٍ حقيقية.
			# بنخفيها افتراضيًا — كانت أول حاجة اللاعب بيشوفها.
			if not OS.get_cmdline_user_args().has("--showph"):
				m.visible = false
			painted += 1
			continue
		if nm.contains("leaf") or nm.contains("leaves") or nm.contains("foliage"):
			t = leaf_tex
		elif nm.contains("bark") or nm.contains("trunk"):
			t = bark_tex
		if t == null:
			continue
		var cur: Material = m.material_override
		var has := false
		if cur is BaseMaterial3D and (cur as BaseMaterial3D).albedo_texture != null:
			has = true
		if not has:
			var sm: Material = m.mesh.surface_get_material(0)
			if sm is BaseMaterial3D and (sm as BaseMaterial3D).albedo_texture != null:
				has = true
		if has:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = t
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
		mat.roughness = 0.95
		m.material_override = mat
		painted += 1
	print("NATUREPAINT painted=", painted)


func make_trees():
	var groves = []
	var grng = RandomNumberGenerator.new()
	grng.seed = 5150
	# 23-12 (عيب في الميزان): البساتين كانت بتاخد نقاط من global randf() غير seeded،
	# فالشجر بيتحرك بين كل تشغيل والكاميرا بتصوّر حاجة مختلفة ⇒ مفيش before/after.
	for i in 46:
		var ga2: float = grng.randf() * TAU
		var gr2: float = sqrt(grng.randf()) * H.HALF * 1.15
		groves.append(Vector3(cos(ga2) * gr2, 0.0, sin(ga2) * gr2))
	var spots = []
	var tries = 0
	var tree_target: int = int(round(360.0 * H.world_density * float(H.map_preset()[2])))
	while spots.size() < tree_target and tries < 12000:
		tries += 1
		var g = groves[grng.randi() % groves.size()]
		var p = g + Vector3(grng.randf_range(-16.0, 16.0), 0, grng.randf_range(-16.0, 16.0))
		# 24-12: الشجر كان بيوصل ٣١٢ م من المركز، والجذوع بتفضل لوحدها بعد ما كروت الورق
		# بتختفي بالمسافة ⇒ أعمدة رمادية على الأفق في كل اتجاه. الحد بقى ١٧٠ م.
		p = Vector3(clamp(p.x, -H.HALF * 0.7, H.HALF * 0.7), 0, clamp(p.z, -H.HALF * 0.7, H.HALF * 0.7))
		p.y = H.game.height_at(p.x, p.z)
		if H.game._near_house(p, 11.0):
			continue
		spots.append(p)
	H.tree_count = spots.size()
	H.tree_spots = spots
	print("TREES_MADE spots=", spots.size(), " tries=", tries, " groves=", groves.size())
	var body = StaticBody3D.new()
	body.name = "TreesBody"
	var shape = CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = 9.0
	for p in spots:
		var cs = CollisionShape3D.new()
		cs.shape = shape
		cs.position = p + Vector3(0, 4.5, 0)
		body.add_child(cs)
	H.add_child(body)
	var mat = StandardMaterial3D.new()
	# 23-12 (كادر 11:22): تكستشر ورق triplanar + alpha scissor على الكتل ⇒ شجر شبه أكياس بلاستيك
	# ممزقة. الكادر رفضه، فرجعنا للمادة النضيفة. كروت الورق هي الطريق الصح، مش تكستشر على كرة.
	mat.albedo_color = Color(0.34, 0.5, 0.24)
	mat.roughness = 0.92
	mat.vertex_color_use_as_albedo = true
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var parts := tree_parts()
	mm.mesh = parts[1]
	mm.instance_count = spots.size()
	var rng = RandomNumberGenerator.new()
	rng.seed = 991
	for k in spots.size():
		var p = spots[k]
		var h = rng.randf_range(6.4, 9.2)
		var w = h * rng.randf_range(0.55, 0.75)
		var b = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, h, 1.0))
		mm.set_instance_transform(k, Transform3D(b, p))
		H.tree_sizes.append(Vector2(w, h))
		var tint = rng.randf_range(0.82, 1.06)
		# 23-12: ألفا عشوائي كانت بتظلم الشجر (vertex_color_use_as_albedo بيضرب في اللون) ⇒ ألفا ثابتة ١
		mm.set_instance_color(k, Color(tint * 0.96, tint, tint * 0.9, 1.0))
	var node = MultiMeshInstance3D.new()
	node.name = "nature_mm0"
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.visibility_range_end = 165.0
	H.add_child(node)
	# الجذوع: نفس التحويلات، مادة خشب
	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = parts[0]
	trunk_mm.instance_count = mm.instance_count
	for k in mm.instance_count:
		trunk_mm.set_instance_transform(k, mm.get_instance_transform(k))
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.24, 0.19, 0.14)
	trunk_mat.roughness = 0.95
	var trunk_node := MultiMeshInstance3D.new()
	trunk_node.name = "nature_mm100"
	trunk_node.multimesh = trunk_mm
	trunk_node.material_override = trunk_mat
	trunk_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	trunk_node.visibility_range_end = 165.0
	H.add_child(trunk_node)
	# كروت الورق: MultiMesh تالت بنفس تحويلات الشجر ومادة ورق alpha scissor
	if parts.size() > 2 and not OS.get_cmdline_user_args().has("--noleafcards"):
		var card_mat = StandardMaterial3D.new()
		card_mat.albedo_texture = load("res://textures/pine_leaves.png")
		card_mat.albedo_color = Color(0.34, 0.50, 0.24)
		card_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		card_mat.alpha_scissor_threshold = 0.45
		card_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		card_mat.roughness = 0.95
		card_mat.backlight_enabled = true
		card_mat.backlight = Color(0.10, 0.14, 0.06)
		var card_mm := MultiMesh.new()
		card_mm.transform_format = MultiMesh.TRANSFORM_3D
		card_mm.mesh = parts[2]
		card_mm.instance_count = mm.instance_count
		for k2 in mm.instance_count:
			card_mm.set_instance_transform(k2, mm.get_instance_transform(k2))
		var card_node := MultiMeshInstance3D.new()
		card_node.name = "nature_mm101"
		card_node.multimesh = card_mm
		card_node.material_override = card_mat
		card_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card_node.visibility_range_end = 165.0
		H.add_child(card_node)
		print("TREE_CARDS instances=", card_mm.instance_count)
	print("TREE_3D trunks=", trunk_mm.instance_count, " foliage_instances=", mm.instance_count)
	make_bushes()



# 23-12 (طلب main ١٠:٣٧): شجر بحجم حقيقي بدل كروت مسطحة.
# جذع أسطواني ٦ أضلاع + ٣ كتل أوراق منخفضة التقسيم — ~١٣٠ مثلث للشجرة.


func tree_parts() -> Array:
	# 23-12 (خطأ مقياس): الميش لازم يبقى بارتفاع وحدة واحدة، لأن MultiMesh بيضرب في (w,h) وh = 6.4..9.2 متر.
	# قبل كده الميش كان ~6.6 وحدة ⇒ شجر ٦٠ متر.
	var trunk_st = SurfaceTool.new()
	trunk_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tr = CylinderMesh.new()
	tr.top_radius = 0.060
	tr.bottom_radius = 0.095
	tr.height = 0.52
	tr.radial_segments = 6
	tr.rings = 1
	trunk_st.append_from(tr, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.26, 0)))
	trunk_st.generate_normals(true)
	var leaf_st = SurfaceTool.new()
	leaf_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 23-12 (main ١١:٠٧): ٣ كرات بـ٧×٤ = مشروم. ٦ كتل بأحجام وإزاحات غير منتظمة + ٨×٥.
	var brng := RandomNumberGenerator.new()
	brng.seed = 4242
	var blobs := [[Vector3(0, 0.76, 0), 0.26]]
	for bi in 6:
		var ba: float = TAU * float(bi) / 6.0 + brng.randf_range(-0.35, 0.35)
		var brr: float = brng.randf_range(0.25, 0.36)
		var bby: float = brng.randf_range(0.55, 0.78)
		var brad: float = brng.randf_range(0.13, 0.19)
		blobs.append([Vector3(cos(ba) * brr, bby, sin(ba) * brr), brad])
	for b in blobs:
		var sp = SphereMesh.new()
		sp.radius = b[1]
		sp.height = b[1] * 1.55
		# 24-12 (ميزانية main): ٨×٥ كانت ٨٠ مثلث للكرة × ٦ = ٤٨٠. ٥×٣ = ٣٠ × ٦ = ١٨٠.
		sp.radial_segments = 5
		sp.rings = 3
		leaf_st.append_from(sp, 0, Transform3D(Basis.IDENTITY, b[0]))
	leaf_st.generate_normals(true)
	# 23-12 (main ١١:٢٧): كروت ورق مسطّحة على سطح التاج — planes بتكستشر ورق، مش تكستشر على كرة.
	var card_st = SurfaceTool.new()
	card_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crng := RandomNumberGenerator.new()
	crng.seed = 7777
	for ci in 8:
		var ca: float = crng.randf() * TAU
		# لازم تطلع على القشرة الخارجية: نصف قطر الكتلة ٠٫٢٦–٠٫٣٠، فأي كارت جوه ٠٫٣٢ مدفون.
		var cr: float = crng.randf_range(0.26, 0.40)
		var cy: float = crng.randf_range(0.56, 0.96)
		var cp := Vector3(cos(ca) * cr, cy, sin(ca) * cr)
		var crot := Basis(Vector3.UP, crng.randf() * TAU) * Basis(Vector3.RIGHT, crng.randf_range(-1.2, 1.2))
		var cs: float = crng.randf_range(0.26, 0.40)
		var pm := PlaneMesh.new()
		pm.size = Vector2(cs, cs)
		card_st.append_from(pm, 0, Transform3D(crot, cp))
	card_st.generate_normals()
	print("TREE_PARTS canopy_top_unit=", snappedf(0.74 + 0.30 * 0.85, 0.01), " cards=12")
	return [white_colors(trunk_st.commit()), white_colors(leaf_st.commit()), card_st.commit()]


func white_colors(m: ArrayMesh) -> ArrayMesh:
	if m == null or m.get_surface_count() == 0:
		return m
	var arr := m.surface_get_arrays(0)
	var verts = arr[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	cols.fill(Color.WHITE)
	arr[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


func bush_mesh() -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng = RandomNumberGenerator.new()
	rng.seed = 77
	for i in 40:
		var a = rng.randf() * TAU
		var rr = 0.85 * sqrt(rng.randf())
		var pos = Vector3(cos(a) * rr, rng.randf_range(0.15, 1.0), sin(a) * rr)
		var quad = PlaneMesh.new()
		quad.size = Vector2(rng.randf_range(0.3, 0.45), rng.randf_range(0.3, 0.45))
		var rot = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.8, 0.8))
		st.append_from(quad, 0, Transform3D(rot, pos))
	st.generate_normals()
	return st.commit()


func make_bushes():
	var mesh = bush_mesh()
	var rng = RandomNumberGenerator.new()
	rng.seed = 1234
	var spots = []
	var tries = 0
	# 27-12 (main ٢:٤٢): الأرض البيضا بين البلوكات — نبات خفيف أوسع. v2 صناعية بتفضل جافة.
	var _bush_target := 200
	if int(H.map_variant) == 0:
		_bush_target = 90  # ٢٨-١٢: صحراء
	elif int(H.map_variant) == 1:
		_bush_target = 110
	while spots.size() < _bush_target and tries < 9000:
		tries += 1
		var p = H.game.random_ground_point(Vector2.ZERO, H.HALF * 1.25)
		if H.game._near_house(p, 8.0):
			continue
		spots.append(p)
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var p = spots[i]
		var s = rng.randf_range(0.8, 1.5)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p))
		var tint = rng.randf_range(0.75, 1.05)
		mm.set_instance_color(i, Color(tint * 0.96, tint * 0.82, tint * 0.50))
	var node = MultiMeshInstance3D.new()
	node.name = "nature_mm1"
	node.multimesh = mm
	node.material_override = H.mats["leaf"]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(node)
	print("GRASS_ON_ROAD covered_by_road_grid_far=", H.grass_on_road)


func is_clear(p: Vector3, radius: float) -> bool:
	for s in H.game.house_spots:
		if Vector2(p.x, p.z).distance_to(Vector2(s.x, s.z)) < 12.0 + radius:
			return false
	for s in H.tree_spots:
		if Vector2(p.x, p.z).distance_to(Vector2(s.x, s.z)) < 1.2 + radius:
			return false
	return true


func rock_mesh() -> Mesh:
	var path = "res://models/rock/moon_rock_01_1k.gltf"
	if ResourceLoader.exists(path):
		var scene = load(path)
		if scene:
			var inst = scene.instantiate()
			var best = null
			var best_tris = 1 << 30
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				var m = mi.mesh
				if m == null:
					continue
				var tris = 0
				for si in m.get_surface_count():
					var arr = m.surface_get_arrays(si)
					if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
						tris += arr[Mesh.ARRAY_INDEX].size() / 3
				if tris > 0 and tris < best_tris:
					best_tris = tris
					best = m
			inst.queue_free()
			if best:
				return best
	return null


func make_rocks():
	var rock = rock_mesh()
	var mesh = rock
	if mesh == null:
		mesh = SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = 8
		mesh.rings = 4
	var convex = SphereMesh.new()
	convex.radius = 1.0
	convex.height = 2.0
	convex.radial_segments = 8
	convex.rings = 4
	var hull_src = convex.create_convex_shape()
	var spots = []
	var tries = 0
	# 24-12 (ميزانية main): الصخرة الواحدة ١٢٤٤ مثلث × ١٥٠ = ١٨٦٦٠٠. نزّلناها لـ٣٦ = ٤٤٧٨٤.
	var _rock_target := 36
	if int(H.map_variant) == 0:
		_rock_target = 90
	elif int(H.map_variant) == 1:
		_rock_target = 110
	while spots.size() < _rock_target and tries < 6000:
		tries += 1
		var p = H.game.random_ground_point(Vector2.ZERO, H.HALF * 1.3)
		if H.game._near_house(p, 10.0):
			continue
		spots.append(p)
	H.rock_count = spots.size()
	var body = StaticBody3D.new()
	body.name = "RocksBody"
	var rng = RandomNumberGenerator.new()
	rng.seed = 4242
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for k in spots.size():
		var p = spots[k]
		var s = rng.randf_range(0.8, 2.2)
		var b = Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s, s * 0.8, s))
		mm.set_instance_transform(k, Transform3D(b, p))
		var g = rng.randf_range(0.85, 1.15)
		mm.set_instance_color(k, Color(g, g, g * 0.98))
		var points = hull_src.points
		var scaled = PackedVector3Array()
		for i in points.size():
			scaled.append(points[i] * Vector3(s, s * 0.8, s))
		var hull = ConvexPolygonShape3D.new()
		hull.points = scaled
		var cs = CollisionShape3D.new()
		cs.shape = hull
		cs.position = p
		body.add_child(cs)
	H.add_child(body)
	var mmi = MultiMeshInstance3D.new()
	mmi.name = "nature_mm2"
	mmi.multimesh = mm
	if rock == null:
		mmi.material_override = H.mats["rock"]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(mmi)


# ---------- النجيل (MultiMesh + ريح) ----------


func make_near_trees():
	# 22-12: الشجر القريب بياخد دقايق في رندر الشارع (llvmpipe) — مفتاح لتخطيه في الديمو
	if OS.get_cmdline_user_args().has("--nonear"):
		return
	# 24-12: المسار القديم models/tree/tree_lod/tree_lod.gltf مش موجود أصلًا (H.near_trees=0).
	# بقى على موديل CC0 موجود: models/sal/q-trees-pine-1.glb (ارتفاعه ٧٫٦ م على scale=1).
	var near_path := "res://models/sal/q-trees-pine-1.glb"
	var ps = load(near_path)
	if ps == null:
		print("NEAR_TREE load failed path=", near_path, " exists=", ResourceLoader.exists(near_path))
		return
	print("NEAR_TREE loaded path=", near_path)
	for i in int(round(float(H.NEAR_TREE_COUNT) * H.world_density)):
		var inst = ps.instantiate()
		inst.visible = false
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.visibility_range_end = 55.0
			if mi.mesh != null:
				for si in mi.mesh.get_surface_count():
					# 24-12: q-trees-pine-1 جاي بلا أي تكستشر (tex=<null> في الـ١٤ ميش كلهم) ⇒ كان أبيض
					# في أي بناء من غير الـoverride. الحل: تكستشرات لحاء/إبر من نفس الطقم الموجود في المشروع.
					# المصدر: Quaternius — sal pack (models/sal/) · الترخيص CC0 1.0
					#   قشرة: res://models/sal/q-stylized-nature-pine-2_Bark_NormalTree.png (+ نرمال)
					#   ورق:  res://models/sal/q-stylized-nature-pine-2_Leaf_Pine_C.png
					var nm5 := String(mi.name).to_lower()
					var trunk5: bool = nm5.contains("bark") or nm5.contains("trunk") or nm5.contains("wood") or nm5.contains("log") or nm5.contains("stem") or nm5.contains("branch")
					var c5 := StandardMaterial3D.new()
					c5.roughness = 0.95
					c5.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
					if trunk5:
						c5.albedo_color = Color(0.40, 0.31, 0.20)
						c5.albedo_texture = load("res://models/sal/q-stylized-nature-pine-2_Bark_NormalTree.png")
						var bnrm: Texture2D = load("res://models/sal/q-stylized-nature-pine-2_Bark_NormalTree_Normal.png")
						if bnrm != null:
							c5.normal_enabled = true
							c5.normal_texture = bnrm
						c5.uv1_scale = Vector3(1.0, 1.0, 1.0)
					else:
						c5.albedo_color = Color(1.0, 1.0, 1.0)
						c5.albedo_texture = load("res://models/sal/q-stylized-nature-pine-2_Leaf_Pine_C.png")
						c5.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
						c5.alpha_scissor_threshold = 0.45
						c5.cull_mode = BaseMaterial3D.CULL_DISABLED
					c5.emission_enabled = true
					c5.emission = c5.albedo_color
					c5.emission_energy_multiplier = 0.1
					mi.set_surface_override_material(si, c5)
					print("NEAR_TREE tex name=", mi.name, " trunk=", trunk5, " bark=", c5.albedo_texture != null if trunk5 else "-", " leaf=", c5.albedo_texture.resource_path if c5.albedo_texture != null else "NULL")
		H.add_child(inst)
		H.near_trees.append(inst)
	print("NEAR_TREE built ", H.near_trees.size())
	var probe: Node3D = H.near_trees[0]
	for mi in probe.find_children("*", "MeshInstance3D", true, false):
		print("NEAR_TREE aabb ", mi.get_aabb())
		break


func update_near_trees():
	if H.near_trees.is_empty() or H.game == null or H.game.player == null:
		return
	var c: Vector3 = H.game.player.global_position
	if Vector2(c.x - H.near_anchor.x, c.z - H.near_anchor.z).length() < 25.0:
		return
	H.near_anchor = c
	var rng = RandomNumberGenerator.new()
	rng.seed = int(abs(c.x) * 13.0 + abs(c.z) * 7.0) + 17
	var near_removed := 0
	# 24-12: الشجر القريب كان بيقف في خط النظر ناحية البلدة فيسدّ أول كادر.
	# بنستبعد أي زاوية جوه ±٢٨° من اتجاه البلدة.
	var town_dir := Vector3.ZERO
	if is_instance_valid(H.zone_map_node):
		var dv2: Vector3 = H.zone_map_node.global_position - c
		town_dir = Vector3(dv2.x, 0.0, dv2.z).normalized()
	for i in H.near_trees.size():
		if not is_instance_valid(H.near_trees[i]):
			continue
		var ang = rng.randf() * TAU
		# 24-12: مفيش شجر جوه ٢٤ م من نقطة الهبوط — أول كادر عراء والبلدة مكشوفة
		var r = rng.randf_range(24.0, 38.0)
		if town_dir != Vector3.ZERO:
			var tries := 0
			while tries < 8:
				var d3 := Vector3(cos(ang), 0.0, sin(ang))
				if absf(rad_to_deg(acos(clampf(d3.dot(town_dir), -1.0, 1.0)))) > 35.0:
					break
				ang += 0.55
				tries += 1
		var p = Vector3(c.x + cos(ang) * r, 0.0, c.z + sin(ang) * r)
		if H.game._near_house(p, 9.0):
			p.x += 12.0
		p.y = H.game.height_at(p.x, p.z) - 0.15
		var inst = H.near_trees[i]
		if inst == null or not is_instance_valid(inst):
			continue
		# 24-12: أي شجرة جوه ١٢ م من نقطة الهبوط تتشال خالص
		if Vector2(p.x - c.x, p.z - c.z).length() < 12.0:
			inst.visible = false
			near_removed += 1
			continue
		var s = 1.2 * rng.randf_range(0.85, 1.15)
		inst.scale = Vector3(s, s * rng.randf_range(0.95, 1.1), s)
		inst.position = p
		inst.rotation.y = rng.randf() * TAU
		inst.visible = true
		if i == 0:
			print("NEAR_TREE place ", p, " player ", c)
	if near_removed > 0:
		print("NEAR_TREE removed_close=", near_removed)


func shadow_proxy_mesh() -> ArrayMesh:
	# مجسم مبسّط للشجرة (تاج + جذع) بيستخدم بس عشان يرمي ظل حقيقي من الشمس
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown = SphereMesh.new()
	crown.radius = 0.5
	crown.height = 1.0
	# 24-12 (ميزانية main): الظل مش محتاج تفاصيل — ٦×٣ بدل ١٠×٥.
	crown.radial_segments = 6
	crown.rings = 3
	st.append_from(crown, 0, Transform3D(Basis().scaled(Vector3(1.0, 0.78, 1.0)), Vector3(0, 0.62, 0)))
	var trunk = CylinderMesh.new()
	trunk.top_radius = 0.045
	trunk.bottom_radius = 0.075
	trunk.height = 0.42
	trunk.radial_segments = 6
	st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 0.21, 0)))
	st.generate_normals()
	return st.commit()


func make_tree_shadows():
	# ظل الشجر الحقيقي: مجسمات مخصصة للظل على طبقة الكاميرا مش شايفاها، الشمس شايفاها
	if H.tree_spots.is_empty():
		return
	var mesh = shadow_proxy_mesh()
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.042, 0.038, 0.032)
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = H.tree_spots.size()
	for k in H.tree_spots.size():
		var p = H.tree_spots[k]
		var wh = H.tree_sizes[k] if k < H.tree_sizes.size() else Vector2(7.0, 7.6)
		var b = Basis().scaled(Vector3(wh.x * 0.62, wh.y, wh.x * 0.62))
		mm.set_instance_transform(k, Transform3D(b, p))
	var mmi = MultiMeshInstance3D.new()
	mmi.name = "TreeShadowCasters"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mmi.layers = 1 << 19
	H.add_child(mmi)
	print("TREE_SHADOW casters ", H.tree_spots.size())




# ---------- الأفق الأرضي ----------
# الخريطة ٥٠٠×٥٠٠ والأرض بتنزل لـ-4 عند الحافة، فكان وراها سما مكشوفة = شريط أزرق فاتح.
# الحل من الجذر: سهل بعيد (حلقة أرض) + سلسلتين جبال بعيدة داخل مدى الكاميرا (٩٠٠ م).


# 27-12 (main ٢:٣٣): الفراغ جوّه البلوكات — نبات وصخور في الخانات والبلوكات الفاضية
# اللي city.gd سجّلها في H.block_empty. multi-mesh واحد لكل نوع، مش عقدة لكل شجرة.
# 27-12 (main ١٠:٥٦): تقطيع الـMultiMesh مكانيًا + visibility_range.
# المشكلة: MultiMesh واحد بيغطي الخريطة كلها ⇒ AABB واحد كبير ⇒ الـfrustum culling
# مش بيشيل أي جزء. الحل: نفس النسخ بالحرف مقسومة على خانات ١٢٨ م، كل خانة نود لوحدها.
# مفيش نسخة بتتشال: الأصل بيتخبّى (visible=false) والنسخ بتاخد مكانه.
func chunk_multimeshes() -> void:
	var cell := 128.0
	var src: Array = []
	for c in H.get_children():
		if c is MultiMeshInstance3D:
			src.append(c)
	var made := 0
	var hidden := 0
	var groups := 0
	var _chunk_names: Array = []
	for nd in src:
		var mmi := nd as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null:
			continue
		var cnt: int = mmi.multimesh.instance_count
		if cnt < 150:
			continue
		var nm := String(mmi.name)
		var low := nm.to_lower()
		# 27-12 (main ١١:٠٢): شجر «القريب» بيتحرك ويظهر/يختفي كل فريم من update_near_trees —
		# ممنوع يتخبّى. وأي نود عندها أبناء ممنوع تتخبّى كمان (بتخبّي أبناءها معاها).
		if low.contains("near") or mmi.get_child_count() > 0:
			continue
		var vis := 330.0
		if low.contains("grass"):
			vis = 80.0
		elif low.contains("bush") or low.contains("shrub"):
			vis = 150.0
		var buckets := {}
		for i in cnt:
			var xf := mmi.multimesh.get_instance_transform(i)
			var key := Vector2i(int(floor(xf.origin.x / cell)), int(floor(xf.origin.z / cell)))
			if not buckets.has(key):
				buckets[key] = []
			(buckets[key] as Array).append(i)
		var use_col: bool = mmi.multimesh.use_colors
		# 27-12 (main ١٠:٥٦): الخانات الصغيرة (< ٤٠ نسخة) بتتجمّع في نود واحدة للنوع —
		# عشان عدد النودز ما ينفجرش والـdraw calls تفضل معقولة.
		var rest: Array = []
		var nb := {}
		for key0 in buckets.keys():
			if (buckets[key0] as Array).size() < 40:
				rest.append_array(buckets[key0])
			else:
				nb[key0] = buckets[key0]
		if not rest.is_empty():
			nb[Vector2i(9999, 9999)] = rest
		buckets = nb
		for key2 in buckets.keys():
			var idxs: Array = buckets[key2]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = use_col
			mm.mesh = mmi.multimesh.mesh
			mm.instance_count = idxs.size()
			for j in idxs.size():
				var si: int = int(idxs[j])
				mm.set_instance_transform(j, mmi.multimesh.get_instance_transform(si))
				if use_col:
					mm.set_instance_color(j, mmi.multimesh.get_instance_color(si))
			var n2 := MultiMeshInstance3D.new()
			n2.name = nm + "_c" + str((key2 as Vector2i).x) + "_" + str((key2 as Vector2i).y)
			n2.multimesh = mm
			n2.material_override = mmi.material_override
			# ٢٧-١٢ (main ١١:٢٢): الظل بيتحسب لكل شانك على حدة — الشانكات البعيدة
			# (أبعد من ١٠٠ م من مركز الخريطة) مش محتاجة تبعت ظل لماب الظل.
			var _cd: float = Vector2(float((key2 as Vector2i).x) * cell, float((key2 as Vector2i).y) * cell).length()
			n2.cast_shadow = mmi.cast_shadow if _cd <= 100.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if _cd > 100.0:
				_shadow_cut += 1
			n2.visibility_range_end = vis
			n2.visibility_range_end_margin = 12.0
			H.add_child(n2)
			made += 1
		mmi.visible = false
		_chunk_names.append(nm)
		hidden += 1
		groups += 1
	print("NATURE_CHUNKS cell_m=", int(cell), " sources=", groups, " nodes=", made, " hidden=", hidden, " shadow_cut=", _shadow_cut, " names=", _chunk_names)


func make_block_green():
	var spots: Array = H.block_empty
	if spots.is_empty():
		return
	# 27-12 (main ٢:٤٢): v2 صناعية جافة — نبات شبه معدوم. v1 قرية خضراء — نبات كتير.
	var vi_g: int = int(H.map_variant)
	if vi_g == 2:
		print("BLOCK_GREEN skip variant=2 industrial")
		return
	var per_spot := 3
	if vi_g == 1:
		per_spot = 7
	var rng = RandomNumberGenerator.new()
	rng.seed = 5150 + int(H.map_variant) * 37
	var bush_spots: Array = []
	var rock_spots: Array = []
	for p in spots:
		var v0: Vector2 = p
		if Vector2(v0.x - H.LAKE_CENTER.x, v0.y - H.LAKE_CENTER.z).length() < H.LAKE_R + 2.0:
			continue
		# 27-12 (main ٢:٣٥): ٣ قطع لكل خانة فاضية بمشتت ±٣ م — الفراغ بيبان مليان
		# نبات وصخور بدل بقعة واحدة كل ١٥ متر.
		for _k in per_spot:
			var v := Vector2(v0.x + rng.randf_range(-3.0, 3.0), v0.y + rng.randf_range(-3.0, 3.0))
			var r := rng.randf()
			if r < 0.55:
				bush_spots.append(Vector3(v.x, float(H.game.height_at(v.x, v.y)), v.y))
			elif r < 0.80:
				rock_spots.append(Vector3(v.x, float(H.game.height_at(v.x, v.y)), v.y))
	if not bush_spots.is_empty():
		var bm = bush_mesh()
		if bm != null:
			var mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = bm
			mm.instance_count = bush_spots.size()
			for i in bush_spots.size():
				var s2 = rng.randf_range(0.7, 1.4)
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s2), bush_spots[i]))
				var tint = rng.randf_range(0.7, 1.0)
				mm.set_instance_color(i, Color(tint * 0.96, tint * 0.82, tint * 0.50))
			var nd = MultiMeshInstance3D.new()
			nd.name = "block_bushes"
			nd.multimesh = mm
			nd.material_override = H.mats["leaf"]
			nd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			H.add_child(nd)
	if not rock_spots.is_empty():
		var rm = rock_mesh()
		if rm != null:
			var mm2 = MultiMesh.new()
			mm2.transform_format = MultiMesh.TRANSFORM_3D
			mm2.mesh = rm
			mm2.instance_count = rock_spots.size()
			for i in rock_spots.size():
				var s3 = rng.randf_range(0.6, 1.6)
				mm2.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s3, s3 * 0.8, s3)), rock_spots[i]))
			var nd2 = MultiMeshInstance3D.new()
			nd2.name = "block_rocks"
			nd2.multimesh = mm2
			H.add_child(nd2)
	print("BLOCK_GREEN empty=", spots.size(), " bushes=", bush_spots.size(), " rocks=", rock_spots.size())


# 27-12 (main ٣:٠٦): الأرض البيضا بره المدينة — نبات وصخور خفيفة في الحلقة اللي
# حوالين الشبكة (من حافة المدينة لحد ~٣٣٠ م)، بحيث الأطراف مش تبان «مش مبني».
func make_outskirts():
	var vi_o: int = int(H.map_variant)
	var inner: float = 236.0
	var outer: float = 330.0
	var n_bush := 120  # ٢٨-١٢: صحراء — شجيرات جافة قليلة مش غابة
	var n_rock := 150
	if vi_o == 1:
		n_bush = 150
		n_rock = 120
	elif vi_o == 2:
		n_bush = 70
		n_rock = 260
	var rng = RandomNumberGenerator.new()
	rng.seed = 8800 + vi_o * 29
	var bush_spots: Array = []
	var rock_spots: Array = []
	var tries := 0
	while bush_spots.size() < n_bush and tries < 12000:
		tries += 1
		var x: float = rng.randf_range(-outer, outer)
		var z: float = rng.randf_range(-outer, outer)
		if maxf(absf(x), absf(z)) < inner:
			continue
		bush_spots.append(Vector3(x, float(H.game.height_at(x, z)), z))
	tries = 0
	while rock_spots.size() < n_rock and tries < 8000:
		tries += 1
		var x2: float = rng.randf_range(-outer, outer)
		var z2: float = rng.randf_range(-outer, outer)
		if maxf(absf(x2), absf(z2)) < inner:
			continue
		rock_spots.append(Vector3(x2, float(H.game.height_at(x2, z2)), z2))
	if not bush_spots.is_empty():
		var bm = bush_mesh()
		if bm != null:
			var mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = bm
			mm.instance_count = bush_spots.size()
			for i in bush_spots.size():
				var s2 = rng.randf_range(0.9, 2.0)
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s2), bush_spots[i]))
				var tint = rng.randf_range(0.6, 0.95)
				mm.set_instance_color(i, Color(tint * 0.96, tint * 0.82, tint * 0.50))
			var nd = MultiMeshInstance3D.new()
			nd.name = "outskirt_bushes"
			nd.multimesh = mm
			nd.material_override = H.mats["leaf"]
			nd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			H.add_child(nd)
	if not rock_spots.is_empty():
		var rm = rock_mesh()
		if rm != null:
			var mm2 = MultiMesh.new()
			mm2.transform_format = MultiMesh.TRANSFORM_3D
			mm2.mesh = rm
			mm2.instance_count = rock_spots.size()
			for i in rock_spots.size():
				var s3 = rng.randf_range(0.8, 2.4)
				mm2.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s3, s3 * 0.8, s3)), rock_spots[i]))
			var nd2 = MultiMeshInstance3D.new()
			nd2.name = "outskirt_rocks"
			nd2.multimesh = mm2
			H.add_child(nd2)
	print("OUTSKIRTS bushes=", bush_spots.size(), " rocks=", rock_spots.size(), " ring=", inner, "-", outer, " variant=", vi_o)


# 27-12 (main ٣:٣٤): الأرض نفسها — بقع تراب وحصى مسطحة على الأرض. مساحة الأرض
# أكبر حاجة في الكادر، وكانت بيضا فاضية. كواد واحد لكل نوع = نداء رسم واحد.
func make_ground_patches():
	var rng = RandomNumberGenerator.new()
	rng.seed = 6200 + int(H.map_variant) * 41
	var dirt_tex: Texture2D = load("res://textures/terrain/Ground037_color.jpg")
	var grav_tex: Texture2D = load("res://textures/terrain/Gravel023_color.jpg")
	# 27-12 (main ٣:٤١): بقع صغيرة كتير بتبان «قصاصات» من ٤٠٠ م — بقع كبيرة قليلة
	# ودرجة قريبة من الأرض، بتقرا كتنويع تربة مش كونفيتي.
	var groups: Array = [
		[dirt_tex, Color(0.88, 0.84, 0.77), 110, 30.0, 85.0],
		[grav_tex, Color(0.86, 0.84, 0.80), 60, 24.0, 60.0],
	]
	var made := 0
	for g in groups:
		var tex: Texture2D = g[0]
		var tint: Color = g[1]
		var cnt: int = int(g[2])
		if tex == null:
			continue
		var qm := PlaneMesh.new()
		qm.size = Vector2(1.0, 1.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.albedo_color = tint
		mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
		mat.roughness = 0.98
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = qm
		mm.instance_count = cnt
		for i in cnt:
			var x: float = rng.randf_range(-320.0, 320.0)
			var z: float = rng.randf_range(-320.0, 320.0)
			# مفيش بقع على المية ولا على حافة الساحل
			if Vector2(x - H.LAKE_CENTER.x, z - H.LAKE_CENTER.z).length() < H.LAKE_R + 8.0:
				continue
			if maxf(absf(x), absf(z)) > 238.0:
				continue
			var s2: float = rng.randf_range(float(g[3]), float(g[4]))
			var y: float = float(H.game.height_at(x, z)) + 0.06
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s2, 1.0, s2 * rng.randf_range(0.7, 1.3))), Vector3(x, y, z)))
		var nd := MultiMeshInstance3D.new()
		nd.name = "ground_patch_" + str(made)
		nd.multimesh = mm
		nd.material_override = mat
		nd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		H.add_child(nd)
		made += 1
	print("GROUND_PATCHES groups=", made)
