extends SceneTree
# ٣٠-١٢ (main): الـawait على إشارة الرندر القديمة كان بيعلّق للأبد لو مفيش رندر فعلي.
# عدّاد فريمات بسقف زمني، وبيرجع false بصوت عالي بدل تعليق صامت.
func _wait_frames(n: int, cap_ms: int = 4000) -> bool:
	var t0 := Time.get_ticks_msec()
	var f0 := Engine.get_frames_drawn()
	while Engine.get_frames_drawn() - f0 < n:
		await process_frame
		if Time.get_ticks_msec() - t0 > cap_ms:
			print("FRAME_WAIT_TIMEOUT want=", n, " got=", Engine.get_frames_drawn() - f0, " ms=", Time.get_ticks_msec() - t0)
			return false
	return true


# ٢٩-١٢ (main ٠٢:٢١): «مشهد اختبار» لمبانٍ أولامي — ٩ مبانٍ + كوليدرها + كاميرا على باب واحد.
# مش اللعبة ومش «شاشة»: الهدف إثبات المبانٍ والأبواب على صورة.
var vp: SubViewport
var frames := 0
var size_arg := Vector2i(960, 540)
const NAMES := ["small", "clinic", "large", "mosque", "souq", "station", "warehouse", "residential", "tower"]

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--shotsize="):
			var q: PackedStringArray = String(a).substr(11).split("x")
			if q.size() == 2:
				size_arg = Vector2i(int(q[0]), int(q[1]))
	vp = SubViewport.new()
	vp.size = size_arg
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.62, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.72, 0.62, 0.45)
	ground.material_override = gm
	vp.add_child(ground)
	var wh = load("res://scripts/world/walk_house.gd").new(self)
	var shapes := 0
	var placed := 0
	var tex_paths := {}
	var surf_total := 0
	var surf_tex := 0
	var x := 0.0
	var first_door := Vector3.ZERO
	for i in NAMES.size():
		var a: String = NAMES[i]
		var path := "res://models/buildings/awlamy/egy_%s.glb" % a
		if not FileAccess.file_exists(path):
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(path), st) != OK:
			continue
		var scn: Node = doc.generate_scene(st)
		var holder := Node3D.new()
		holder.position = Vector3(x, 0, 0)
		holder.add_child(scn)
		vp.add_child(holder)
		var _skinned := int(wh.call("_skin", holder, i))
		print("SKIN asset=", a, " surfaces_skinned=", _skinned)
		for mi in holder.find_children("*", "MeshInstance3D", true, false):
			var mm := (mi as MeshInstance3D).mesh
			if mm == null: continue
			for si in mm.get_surface_count():
				surf_total += 1
				var mat := (mi as MeshInstance3D).get_active_material(si)
				if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
					surf_tex += 1
					tex_paths[(mat as BaseMaterial3D).albedo_texture.resource_path] = true
		var cf := FileAccess.open("res://data/colliders_%s.json" % a, FileAccess.READ)
		if cf != null:
			var cj: Dictionary = JSON.parse_string(cf.get_as_text())
			cf.close()
			var body := StaticBody3D.new()
			for b in (cj.get("boxes", []) as Array):
				var bb: Array = b["box"]
				var sz := Vector3(absf(float(bb[1]) - float(bb[0])), absf(float(bb[3]) - float(bb[2])), absf(float(bb[5]) - float(bb[4])))
				if sz.x <= 0.001 or sz.y <= 0.001 or sz.z <= 0.001:
					continue
				var cs := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				sh.size = sz
				cs.shape = sh
				cs.position = Vector3(minf(float(bb[0]), float(bb[1])) + sz.x * 0.5, minf(float(bb[2]), float(bb[3])) + sz.y * 0.5, minf(float(bb[4]), float(bb[5])) + sz.z * 0.5)
				body.add_child(cs)
				shapes += 1
			holder.add_child(body)
		placed += 1
		if i == 0:
			first_door = Vector3(x + 1.8, 1.1, 5.0)
		x += 18.0
	var marker := MeshInstance3D.new()
	var mb := BoxMesh.new()
	mb.size = Vector3(1.2, 1.6, 1.2)
	marker.mesh = mb
	var mm2 := StandardMaterial3D.new()
	mm2.albedo_color = Color(1, 0, 1)
	mm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = mm2
	marker.position = Vector3(1.8, 0.9, 3.2)
	vp.add_child(marker)
	print("MATS surf_total=", surf_total, " textured=", surf_tex, " distinct_tex=", tex_paths.size(), " paths=", tex_paths.keys())
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.position = Vector3(1.8, 1.5, 8.6)
	cam.look_at(Vector3(1.8, 1.1, 5.0))
	vp.add_child(cam)
	cam.current = true
	print("AWLAMY_TEST placed=", placed, " collider_shapes=", shapes, " door_target=", first_door, " size=", size_arg)


func _process(_d: float) -> bool:
	frames += 1
	if frames == 45:
		await _wait_frames(1)
		var img := vp.get_texture().get_image()
		if img != null:
			img.save_png("/workspace/shots/awlamy_door.png")
			print("AWLAMY_TEST path=/workspace/shots/awlamy_door.png size=", img.get_size())
		return true
	return false
