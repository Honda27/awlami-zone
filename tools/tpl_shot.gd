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


# ٢٩-١٢ (main ٨:٣٠): القوالب من كِت addons-unused/models-buildings طالعة سودا بعد الدمج.
# الكادر ده بيوري كل قطعة بـMeshInstance3D لوحدها بمادتها الأصلية (مفيش دمج) + سطر TPL لكل قطعة.
var vp: SubViewport
var frames := 0

func _initialize() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(960, 540)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var w: World3D = vp.world_3d
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.86, 0.88, 0.90)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.15
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 4.2, 11.0)
	cam.look_at_from_position(Vector3(0, 4.2, 11.0), Vector3(0, 1.4, 0))
	vp.add_child(cam)
	# أرضية فاتحة
	var fl := MeshInstance3D.new(); var bm := BoxMesh.new()
	bm.size = Vector3(40, 0.2, 40)
	fl.mesh = bm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.93, 0.92, 0.88)
	fl.material_override = fm
	fl.position = Vector3(0, -0.1, 0)
	vp.add_child(fl)

	var dir := "res://addons-unused/models-buildings/"
	var da := DirAccess.open(dir)
	var files: Array = []
	for f in da.get_files():
		var n := f.trim_suffix(".import")
		if n.ends_with(".glb"):
			files.append(n)
	files.sort()
	var pick: Array = []
	for want in ["house_", "wall_", "roof_", "window_", "balcony_", "stairs_"]:
		for n in files:
			if String(n).begins_with(want) and not pick.has(n):
				pick.append(n); break
	while pick.size() < 6 and pick.size() < files.size():
		var n2 = files[pick.size()]
		if not pick.has(n2): pick.append(n2)
	var x := -6.0
	var mat_ok := true
	var tex_ok := true
	for n in pick:
		var p: String = dir + String(n)
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(p), st) != OK:
			print("TPL piece=", n, " load=FAIL")
			continue
		var inst: Node3D = doc.generate_scene(st)
		vp.add_child(inst)
		var bb := AABB()
		var first := true
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			bb = a if first else bb.merge(a); first = false
		inst.position = Vector3(x, 0.0, 0.0)
		x += 4.0
		# تشخيص المادة والتكستشر والـUV لكل سطح
		var mi0: MeshInstance3D = null
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			mi0 = m; break
		var mname := "none"; var has_tex := false; var has_uv := false; var surfs := 0
		if mi0 != null and mi0.mesh != null:
			surfs = mi0.mesh.get_surface_count()
			var mat: Material = mi0.get_active_material(0)
			if mat == null and mi0.mesh.surface_get_material(0) != null:
				mat = mi0.mesh.surface_get_material(0)
			if mat != null:
				mname = mat.get_class()
				if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
					has_tex = true
			var arr = mi0.mesh.surface_get_arrays(0)
			has_uv = arr.size() > 4 and arr[Mesh.ARRAY_TEX_UV] != null and (arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() > 0
		if mname == "none": mat_ok = false
		if not has_tex: tex_ok = false
		print("TPL piece=", n, " mat=", mname, " tex=", has_tex, " uvs=", has_uv, " surfaces=", surfs)
	print("TPL mat_ok=", mat_ok, " tex_ok=", tex_ok, " pieces=", pick.size())

func _process(_d: float) -> bool:
	frames += 1
	if frames == 45:
		await _wait_frames(1)
		var img := vp.get_texture().get_image()
		img.save_png("/downloads/tpl-kit.png")
		print("TPL_SHOT /downloads/tpl-kit.png ", img.get_width(), "x", img.get_height())
		return true
	return false
