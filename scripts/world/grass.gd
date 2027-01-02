extends RefCounted
const TexL = preload("res://scripts/tex_load.gd")
# ============================================================================
# وحدة grass — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H`.
# ============================================================================
const GRASS_SHADER = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled, shadows_disabled;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float atlas_n = 4.0;
uniform float wind_strength = 0.10;
uniform float wind_speed = 1.6;
uniform float fade_start = 30.0;
uniform float fade_end = 42.0;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float cam_d = distance(world.xz, CAMERA_POSITION_WORLD.xz);
	float k = 1.0 - smoothstep(fade_start, fade_end, cam_d);
	VERTEX *= k;
	float bend = max(0.0, VERTEX.y) * 3.0;
	float sway = sin(TIME * wind_speed + world.x * 0.35 + world.z * 0.27) * wind_strength * bend;
	sway += sin(TIME * wind_speed * 2.3 + world.z * 0.6) * wind_strength * 0.35 * bend;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.55;
}

void fragment() {
	float vi = floor(COLOR.a * atlas_n + 0.001);
	vec2 auv = vec2((UV.x + vi) / atlas_n, UV.y);
	vec4 t = texture(leaf_tex, auv);
	if (t.a < 0.4) {
		discard;
	}
	float base_ao = mix(0.58, 0.96, clamp(UV.y, 0.0, 1.0));
	vec3 c = t.rgb * COLOR.rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(g), c, 0.60) * 1.02;
	ALBEDO = c * base_ao;
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
}
"""
var H = null


func _init(host) -> void:
	H = host


func grass_card() -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var quad = PlaneMesh.new()
		quad.size = Vector2(0.55, 0.42)
		var b = Basis(Vector3.UP, k * PI / 2.0) * Basis(Vector3.RIGHT, PI * 0.5)
		st.append_from(quad, 0, Transform3D(b, Vector3(0, 0.21, 0)))
	st.generate_normals()
	return st.commit()


# 24-12 (طلب main): استثناء العشب اللي جوّه الشارع. شبكة خلايا ١ م مبنية من H.street_roads
# عشان الفحص يبقى O(1) لكل حتة عشب بدل ٧٥ ألف × ٢٦١٤ مقطع.


var _road_cells: Dictionary = {}


func _near_road_cached(p: Vector3) -> bool:
	# كاش ٨ م: ١٠ آلاف نقطة × مسح الطرق = بناء بطيء جدًا.
	var cell := Vector2i(int(floor(p.x / 8.0)), int(floor(p.z / 8.0)))
	if _road_cells.has(cell):
		return _road_cells[cell]
	var hit: bool = H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(p.x, p.z), 3.2)
	_road_cells[cell] = hit
	return hit


func make_grass():
	var card = grass_card()
	var mat = ShaderMaterial.new()
	var sh = Shader.new()
	sh.code = GRASS_SHADER
	mat.shader = sh
	mat.set_shader_parameter("leaf_tex", TexL.tex("res://textures/grass_atlas.png"))
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = card
	# 28-12 (main): صحرا — نجيل بعيد مخفّض من ١٠٠٠٠ لـ٦٠٠
	# ٢٩-١٢: الرقم كان 0.0 ⇒ صفر نجيل. التعليق بيقول ٦٠٠، والقيمة ٠ — تعارض مسجّل،
	# والقياس بيتطبع في WORLD_BUILD (grass_far) عشان القرار يبقى برقم.
	mm.instance_count = int(round(600.0 * H.world_density))
	H.grass_mm = mm
	H.grass_count = mm.instance_count
	H.grass_on_road = 0
	var rng = RandomNumberGenerator.new()
	rng.seed = 777
	for i in mm.instance_count:
		var p = H.game.random_ground_point(Vector2.ZERO, H.HALF * 1.0)
		if Vector2(p.x - H.LAKE_CENTER.x, p.z - H.LAKE_CENTER.z).length() < H.LAKE_R + 1.0:
			p.y = -60.0
		# نفس قاعدة النصل ٠.٢٠-٠.٣٥ م (الكارت ٠.٤٢ م) — عشب بعيد بس مش عملاق
		var gs := rng.randf_range(0.85, 1.02)
		var b = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(gs, gs * rng.randf_range(0.95, 1.15), gs))
		if H.game._near_house(p, 7.0):
			b = b.scaled(Vector3.ZERO)
		# ٢٨-١٢ (main ٣:٢٢): نجيل أخضر طالع على الكثبان. نطاق الكثبان من ٢٤٠ م — مفيش نجيل هناك.
		if Vector2(p.x, p.z).length() > 235.0:
			b = b.scaled(Vector3.ZERO)
		elif H._roads.on_road(p) or _near_road_cached(p):  # ٢٨-١٢: هامش ٣٫٢ م حوالين الشارع الترابي
			b = b.scaled(Vector3.ZERO)
			H.grass_on_road += 1
		mm.set_instance_transform(i, Transform3D(b, p + Vector3(0, 0.02, 0)))
		if i % 4 == 0:
			H.grass_spots.append(p)
		var tint = rng.randf_range(0.76, 1.02)
		var vi_f := float(rng.randi() % 4)
		# ٢٨-١٢: حشيش صحراوي — لون قش جاف بدل أخضر
		mm.set_instance_color(i, Color(tint * 1.05, tint * 0.92, tint * 0.55, (vi_f + 0.5) / 4.0))
	var node = MultiMeshInstance3D.new()
	node.name = "grass_mm0"
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	H.add_child(node)


# عشب قريب كثيف: حلقة متحركة حوالين اللاعب — كثافة عالية في 35 م، وتتحدّث لما اللاعب يتحرك


func make_grass_near():
	H.near_grass_card = grass_card()
	H.near_grass_mat = ShaderMaterial.new()
	var sh = Shader.new()
	sh.code = GRASS_SHADER
	H.near_grass_mat.shader = sh
	if OS.get_cmdline_user_args().has("--grassold"):
		H.near_grass_mat.set_shader_parameter("leaf_tex", load("res://textures/grass_card.png"))
		H.near_grass_mat.set_shader_parameter("atlas_n", 1.0)
	elif OS.get_cmdline_user_args().has("--grassnew"):
		H.near_grass_mat.set_shader_parameter("leaf_tex", TexL.tex("res://textures/grass_atlas2.png"))
	else:
		H.near_grass_mat.set_shader_parameter("leaf_tex", TexL.tex("res://textures/grass_atlas.png"))
	H.near_grass_mat.set_shader_parameter("fade_start", H.NEAR_GRASS_RADIUS * 0.78)
	H.near_grass_mat.set_shader_parameter("fade_end", H.NEAR_GRASS_RADIUS)
	H.near_grass_mm = MultiMesh.new()
	H.near_grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	H.near_grass_mm.use_colors = true
	H.near_grass_mm.mesh = H.near_grass_card
	H.near_grass_count = int(round(float(H.NEAR_GRASS_COUNT) * H.world_density))
	H.near_grass_mm.instance_count = H.near_grass_count
	var node = MultiMeshInstance3D.new()
	node.name = "grass_mm1"
	node.multimesh = H.near_grass_mm
	node.material_override = H.near_grass_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.name = "GrassNear"
	H.add_child(node)


# بناء العشب القريب في الخلفية: مصفوفة واحدة + دفعات، والقرص القديم يفضل ظاهر لحد ما الجديد يخلص


func update_grass_near(center: Vector3, force: bool = false):
	if H.near_grass_mm == null:
		return
	if H._gj_active and Vector2(center.x, center.z).distance_to(Vector2(H._gj_center.x, H._gj_center.z)) < 12.0:
		return
	if not force and not H._gj_active and Vector2(center.x, center.z).distance_to(Vector2(H.near_grass_last.x, H.near_grass_last.z)) < 6.0:
		return
	H._gj_center = center
	H._gj_buf.resize(H.near_grass_count * 16)
	H._gj_placed = 0
	H._gj_tries = 0
	H._gj_rng.seed = 4242
	H._gj_active = true
	H._near_road_removed = 0
	H._grass_frames = 0
	H._grass_build_ms = 0.0


func grass_step(budget_us: int):
	if not H._gj_active or H.near_grass_mm == null:
		return
	# 24-12: قياس عدد العشب المشال من الطريق — البناء بيخلص قبل ما الـprobe يقفل،
	# فبنسمح بميزانية أكبر في وضع القياس.
	if OS.get_cmdline_user_args().has("--fastgrass"):
		budget_us = 400000
	var t0 := Time.get_ticks_usec()
	var rng: RandomNumberGenerator = H._gj_rng
	var center: Vector3 = H._gj_center
	var buf: Array = H._gj_buf
	while H._gj_placed < H.near_grass_count and H._gj_tries < H.near_grass_count * 8:
		H._gj_tries += 1
		var ang: float = rng.randf() * TAU
		var rad: float = sqrt(rng.randf()) * float(H.NEAR_GRASS_RADIUS)
		var fall := 1.0 - smoothstep(H.NEAR_GRASS_RADIUS * 0.42, H.NEAR_GRASS_RADIUS * 1.02, rad)
		if rng.randf() > fall:
			continue
		var px: float = center.x + cos(ang) * rad
		var pz: float = center.z + sin(ang) * rad
		if absf(px) > H.HALF - 2.0 or absf(pz) > H.HALF - 2.0:
			continue
		var p := Vector3(px, H.game.height_at(px, pz) + 0.02, pz)
		if H.game._near_house(p, 5.0):
			continue
		if H._roads.on_road(p):
			H.grass_on_road += 1
			H._near_road_removed += 1
			continue
		var sc := rng.randf_range(0.85, 1.02)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.95, 1.15), sc))
		var o: int = int(H._gj_placed) * 16
		buf[o + 0] = b.x.x
		buf[o + 1] = b.y.x
		buf[o + 2] = b.z.x
		buf[o + 3] = p.x
		buf[o + 4] = b.x.y
		buf[o + 5] = b.y.y
		buf[o + 6] = b.z.y
		buf[o + 7] = p.y
		buf[o + 8] = b.x.z
		buf[o + 9] = b.y.z
		buf[o + 10] = b.z.z
		buf[o + 11] = p.z
		var tint := rng.randf_range(0.90, 1.12)
		var vg := float(rng.randi() % 4)
		buf[o + 12] = tint * 0.97
		buf[o + 13] = tint * 0.99
		buf[o + 14] = tint * 0.90
		buf[o + 15] = (vg + 0.5) / 4.0
		H._gj_placed += 1
		if Time.get_ticks_usec() - t0 > budget_us:
			break
	H._grass_frames += 1
	H._grass_build_ms += float(Time.get_ticks_usec() - t0) / 1000.0
	if H._gj_placed >= H.near_grass_count or H._gj_tries >= H.near_grass_count * 8:
		H.near_grass_mm.buffer = buf
		H.near_grass_mm.visible_instance_count = H._gj_placed
		H.near_grass_last = H._gj_center
		H._gj_active = false
		print("GRASS_ON_ROAD covered_by_road_grid=", H._near_road_removed)
		print("GRASS_BUILD placed=", H._gj_placed, " total_ms=", snappedf(H._grass_build_ms, 0.1), " frames=", H._grass_frames)
