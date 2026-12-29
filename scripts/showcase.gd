extends Node3D
# ============================================================================
# ٢٩-١٢ (main ٩:٤٠): مشهد عرض حي للّوبي — كاميرا بتلف على البلدة، شمس بتتحرك،
# ظل بيتحرك، ومفيش أي مشهد قتال. ملف مستقل: يتحمّل لوحده من غير العالم الكبير.
# القياس بيتطبع في اللوج: draws · tris · ذروة الرام · زمن التحميل.
# ============================================================================

const EGY := "res://models/buildings/egyptian/"
const HOUSE_PATHS := [
	"egy-house-01.glb", "egy-house-02.glb", "egy-house-03.glb", "egy-house-04.glb",
	"egy-house-05.glb", "egy-house-06.glb", "egy-house-07.glb", "egy-house-08.glb",
	"mosque-domed.glb", "bazaar.glb", "kasbah.glb",
]
const BLOCK := 7          # ٧×٧ بلوك = ٤٩ بيت
const BAY := 12.0         # المسافة بين بيت وبيت
const ORBIT_R := 78.0     # نصف قطر الكاميرا
const ORBIT_S := 96.0     # ثانية للفة كاملة
const SUN_S := 180.0      # ثانية لدورة الشمس

var _cam: Camera3D = null
var _sun: DirectionalLight3D = null
var _t := 0.0
var _mesh_cache: Dictionary = {}
var _tris := 0
var _draws := 0


func _glb_mesh(p: String) -> ArrayMesh:
	if _mesh_cache.has(p):
		return _mesh_cache[p] as ArrayMesh
	if not FileAccess.file_exists(p):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(p, st) != OK:
		return null
	var n := doc.generate_scene(st)
	if n == null:
		return null
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat: Material = null
	var any := false
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for s in m.get_surface_count():
			if mat == null:
				mat = m.surface_get_material(s)
			st2.append_from(m, s, (mi as MeshInstance3D).transform)
			any = true
	var out: ArrayMesh = st2.commit() if any else null
	if out != null and mat != null:
		for s2 in out.get_surface_count():
			out.surface_set_material(s2, mat)
	_mesh_cache[p] = out
	return out


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	# --- أرضية ---
	var gm := PlaneMesh.new()
	gm.size = Vector2(420.0, 420.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.46, 0.41, 0.31)
	gmat.roughness = 1.0
	gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for _tp in ["res://textures/terrain/sand_alb.jpg", "res://textures/terrain/ph_ground_diff.jpg",
			"res://textures/terrain/Grass004_color.jpg"]:
		if ResourceLoader.exists(_tp):
			gmat.albedo_texture = load(_tp) as Texture2D
			gmat.uv1_scale = Vector3(28.0, 28.0, 1.0)
			gmat.albedo_color = Color(0.40, 0.35, 0.26)
			break
	var ground := MeshInstance3D.new()
	ground.name = "ShowcaseGround"
	ground.mesh = gm
	ground.material_override = gmat
	add_child(ground)
	_draws += 1
	_tris += 2
	# --- بيوت: MultiMesh لكل موديل ---
	var buckets: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	for gx in BLOCK:
		for gz in BLOCK:
			var px := (float(gx) - float(BLOCK) * 0.5) * BAY
			var pz := (float(gz) - float(BLOCK) * 0.5) * BAY
			var idx := rng.randi() % HOUSE_PATHS.size()
			if not buckets.has(idx):
				buckets[idx] = []
			var jx := rng.randf_range(-2.5, 2.5)
			var jz := rng.randf_range(-2.5, 2.5)
			var sc := rng.randf_range(0.85, 1.25)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc))
			(buckets[idx] as Array).append(Transform3D(b, Vector3(px + jx, 0.0, pz + jz)))
	var placed := 0
	for idx in buckets:
		var m: ArrayMesh = _glb_mesh(EGY + str(HOUSE_PATHS[int(idx)]))
		if m == null:
			continue
		var xfs: Array = buckets[idx] as Array
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = xfs.size()
		for k in xfs.size():
			mm.set_instance_transform(k, xfs[k] as Transform3D)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "ShowcaseHouses_" + str(idx)
		mmi.multimesh = mm
		add_child(mmi)
		_draws += 1
		_tris += (m.get_faces().size() / 3) * xfs.size()
		placed += xfs.size()
	# --- شمس متحركة ---
	_sun = DirectionalLight3D.new()
	_sun.name = "ShowcaseSun"
	_sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	_sun.light_color = Color(1.0, 0.93, 0.80)
	_sun.light_energy = 1.15
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 160.0
	_sun.shadow_bias = 0.09
	add_child(_sun)
	# --- بيئة ---
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.74, 0.88)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.65, 0.78)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = false
	var we := WorldEnvironment.new()
	we.name = "ShowcaseEnv"
	we.environment = env
	add_child(we)
	# --- كاميرا بتلف ---
	_cam = Camera3D.new()
	_cam.name = "ShowcaseCam"
	_cam.fov = 55.0
	_cam.far = 600.0
	add_child(_cam)
	_cam.current = true
	_place_cam(0.0)
	var ms := Time.get_ticks_msec() - t0
	var rss := OS.get_static_memory_peak_usage() / 1048576.0
	print("SHOWCASE load_ms=%d houses=%d models=%d draws=%d tris=%d peak_rss_mb=%.1f orbit_s=%.0f sun_s=%.0f" % [
		ms, placed, buckets.size(), _draws, _tris, rss, ORBIT_S, SUN_S])
	print("SHOWCASE combat=none shadows=true cam_orbit=true sun_moving=true")
	if OS.get_cmdline_user_args().has("--shot"):
		await _grab()


func _grab() -> void:
	for _i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png("/workspace/shots/showcase.png")
		var sum := 0.0
		var n := 0
		for y in range(int(img.get_height() * 0.6), img.get_height() - 4, 6):
			for x in range(4, img.get_width() - 4, 6):
				var c := img.get_pixel(x, y)
				sum += (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) * 255.0
				n += 1
		print("SHOWCASE_SHOT %dx%d ground_lum=%.1f" % [img.get_width(), img.get_height(), sum / maxf(float(n), 1.0)])
	get_tree().quit()


func _place_cam(t: float) -> void:
	var a := TAU * fmod(t / ORBIT_S, 1.0)
	_cam.position = Vector3(cos(a) * ORBIT_R, 34.0, sin(a) * ORBIT_R)
	_cam.look_at(Vector3(0.0, 6.0, 0.0), Vector3.UP)


func _process(delta: float) -> void:
	_t += delta
	_place_cam(_t)
	if _sun != null:
		_sun.rotation_degrees = Vector3(-42.0 + 16.0 * sin(TAU * _t / SUN_S),
			-35.0 + 70.0 * fmod(_t / SUN_S, 1.0), 0.0)
