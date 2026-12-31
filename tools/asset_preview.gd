extends SceneTree
# asset_preview.gd — كادر لموديل من ملف GLB، من غير ما يكون في مشهد.
# ٣١-١٢ (main): الرقم مش كفاية — مهند بيشك في أي «تم» من غير ما يشوف.
# بيحمّل الملف بـGLTFDocument (مش بالاستيراد) عشان يشتغل في الشجرة وفي الـCI
# بنفس الطريقة، وبيحط كاميرا وإضاءة، وبيصوّر فريم واحد PNG.
# لو الموديل مش باين في الكادر، الرن بيفشل — مفيش صورة سودة تتحسب نجاح.
#
# الاستخدام:
#   godot --display-driver x11 --rendering-driver opengl3 --resolution 800x800 \
#     --script res://tools/asset_preview.gd -- res://x.glb /tmp/run-out/preview.png

const MIN_NONBG_PCT := 2.0   # أقل نسبة بكسلات مش خلفية تعتبر «الموديل باين»

var _glb := ""
var _out := ""
var _anim_glb := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("ASSETPREVIEW ok=false why=args")
		quit(2)
		return
	_glb = String(args[0])
	_out = String(args[1])
	if args.size() > 2:
		_anim_glb = String(args[2])
	_run.call_deferred()


# ٣١-١٢ (main): تركيب حركة على الميش من غير إعادة تارجت — نفس ريج ميكسامو.
# بيتحمّل ملف الأنيميشن كـAnimationLibrary على AnimationPlayer جوه المشهد،
# وبيتأكد إن عدد العظام واحد في الاتنين (ده شرط «من غير تارجت»).
func _attach_animations(target: Node) -> void:
	if _anim_glb == "" or not FileAccess.file_exists(_anim_glb):
		if _anim_glb != "":
			print("ASSETANIM ok=false why=no_file path=", _anim_glb)
		return
	var adoc := GLTFDocument.new()
	var astate := GLTFState.new()
	if adoc.append_from_file(_anim_glb, astate) != OK:
		print("ASSETANIM ok=false why=gltf_append path=", _anim_glb)
		return
	var ainst := adoc.generate_scene(astate)
	if ainst == null:
		print("ASSETANIM ok=false why=no_scene")
		return
	var dst_bones := 0
	for sk in target.find_children("*", "Skeleton3D", true, false):
		dst_bones = maxi(dst_bones, (sk as Skeleton3D).get_bone_count())
	var src_bones := 0
	for sk2 in ainst.find_children("*", "Skeleton3D", true, false):
		src_bones = maxi(src_bones, (sk2 as Skeleton3D).get_bone_count())
	# ٣١-١٢ (main): تلات فخاخ لازم يتطبعوا مع أي حركة داخلة:
	#   mesh_tris  — لازم ٠ (الحركة مش شايلة ميش)
	#   hips_horizontal_m — إزاحة الـHips الأفقية؛ ٠ = in-place (المطلوب)
	var mesh_tris := 0
	for mi in ainst.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for si in m.get_surface_count():
			var arr := m.surface_get_arrays(si)
			if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
				mesh_tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			elif arr.size() > 0 and arr[Mesh.ARRAY_VERTEX] != null:
				mesh_tris += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	var hips := 0.0
	var hips_fwd := 0.0
	var hips_side := 0.0
	var hips_vert := 0.0
	var hips_net := 0.0
	var lib := AnimationLibrary.new()
	var count := 0
	for s in ainst.find_children("*", "AnimationPlayer", true, false):
		var sap := s as AnimationPlayer
		if sap == null:
			continue
		for nm in sap.get_animation_list():
			var an := sap.get_animation(nm)
			if an != null:
				lib.add_animation(nm, an)
				count += 1
				for ti in an.get_track_count():
					var tp := String(an.track_get_path(ti))
					if not tp.contains("Hips") or an.track_get_type(ti) != Animation.TYPE_POSITION_3D:
						continue
					var kc := an.track_get_key_count(ti)
					if kc < 2:
						continue
					var p0: Vector3 = an.track_get_key_value(ti, 0)
					var pn: Vector3 = an.track_get_key_value(ti, kc - 1)
					# الانسياق الصافي = الفرق الأفقي بين أول وآخر مفتاح. التمايل (يمين
					# وشمال ويرجع) مش انسياق — ده اللي بيفرق بين حوض بيتنفس وكابتن بيعوم.
					hips_net = maxf(hips_net, (pn - p0).length())
					for ki in kc:
						var pv: Vector3 = an.track_get_key_value(ti, ki)
						hips_side = maxf(hips_side, absf(pv.x - p0.x))
						hips_fwd = maxf(hips_fwd, absf(pv.z - p0.z))
						hips_vert = maxf(hips_vert, absf(pv.y - p0.y))
					hips = maxf(hips, maxf(hips_side, hips_fwd))
	var ap := AnimationPlayer.new()
	ap.name = "AnimImported"
	target.add_child(ap)
	if count > 0:
		ap.add_animation_library("ext", lib)
	# ٣١-١٢ (main): التلات محاور منفصلين — «الانتقال الأمامي على المحور الرأسي»
	# عيب بيبان كأن اللعبة بقت مجنونة، مش كأنه عيب أنيميشن. in-place = fwd وvert ≤ 0.02.
	# حدود main (٣١-١٢، بعد التصحيح): تمايل أفقي ≤ 0.10 · رأسي ≤ 0.20 · انسياق صافي (٣ محاور) ≤ 0.02
	# الفرق: القيمة القصوى بترفض التنفّس (٤٫٤ سم)، والانسياق الصافي هو اللي بيكشف
	# الـroot motion: جري بيخلص في مكان تاني صافيه ٢٫٢ متر حتى لو مطلعش فوق ٨ سم.
	var ok := count > 0 and mesh_tris == 0 and src_bones > 0 and src_bones == dst_bones \
		and hips <= 0.10 and hips_vert <= 0.20 and hips_net <= 0.02
	print("ASSETANIM ok=", ok, " clips=", count, " bones_src=", src_bones, "/", dst_bones,
		" same_rig=", src_bones > 0 and src_bones == dst_bones,
		" mesh_tris=", mesh_tris,
		" hips_sway_max_m=", snappedf(hips, 0.0001),
		" hips_net_drift_m=", snappedf(hips_net, 0.0001),
		" hips_vertical_max_m=", snappedf(hips_vert, 0.0001),
		" libs=", ap.get_animation_library_list())
	ainst.queue_free()


func _coverage(img: Image) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var bg := Color(0.12, 0.13, 0.16)
	var nonbg := 0
	var total := 0
	var step: int = maxi(1, int(w / 200))
	var y := 0
	while y < h:
		var x := 0
		while x < w:
			var c := img.get_pixel(x, y)
			total += 1
			if absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b) > 0.06:
				nonbg += 1
			x += step
		y += step
	return 100.0 * float(nonbg) / float(maxi(total, 1))


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	if not FileAccess.file_exists(_glb):
		print("ASSETPREVIEW ok=false why=no_file path=", _glb)
		quit(2)
		return

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(_glb, state)
	if err != OK:
		print("ASSETPREVIEW ok=false why=gltf_append err=", err)
		quit(3)
		return
	var inst := doc.generate_scene(state)
	if inst == null:
		print("ASSETPREVIEW ok=false why=no_scene")
		quit(3)
		return
	root.add_child(inst)
	# لازم فريم قبل القياس: transforms الولد لسه مش محدّثة بعد add_child،
	# فالقياس بيطلع بمقاس الميش الخام (×0.01 على موديلات Mixamo) مش بمقاس العالم.
	await process_frame
	inst.force_update_transform()

	_attach_animations(inst)

	# نطاق الموديل: من عظام السكلتون أولًا — الميشات المسلوحة مقاسها في مساحة
	# السكلتون، فتحويل العقدة بيطلع صندوق أصغر من المرئي (شوفناها: ٠٫٠١٨ للموديل
	# اللي طوله ١٫٨٥، والكاميرا طلعت جوّه الجزمة). العظام هي اللي بتحدد الجسم.
	var box := AABB()
	var first := true
	for sk in inst.find_children("*", "Skeleton3D", true, false):
		var skel := sk as Skeleton3D
		if skel == null:
			continue
		for bi in skel.get_bone_count():
			var wp: Vector3 = skel.global_transform * skel.get_bone_global_pose(bi).origin
			if first:
				box = AABB(wp, Vector3.ZERO)
				first = false
			else:
				box = box.expand(wp)
	if first:
		for n in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var a: AABB = mi.global_transform * mi.get_aabb()
			if first:
				box = a
				first = false
			else:
				box = box.merge(a)
	if not first:
		box = box.grow(maxf(box.size.length() * 0.12, 0.05))

	var center := box.get_center()
	var radius: float = maxf(box.size.length() * 0.5, 0.2)
	print("ASSETPREVIEW box size=", box.size, " center=", center, " radius=", snappedf(radius, 0.001))

	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.05
	cam.far = radius * 20.0
	var dir := Vector3(0.45, 0.35, 1.0).normalized()
	# مسافة الكادر من الصندوق نفسه مش من نصف القطر: نصف القطر بيحسب امتداد الإيدين
	# فيطلع صغير والراس بيتقص. بنحسب الرأسي والأفقي من الـfov وناخد الأكبر.
	var fov_r := deg_to_rad(cam.fov)
	var half_v := box.size.y * 0.5
	var half_h := maxf(box.size.x, box.size.z) * 0.5
	var fit := maxf((half_v * 1.18) / tan(fov_r * 0.5), (half_h * 1.18) / tan(fov_r * 0.5))
	cam.position = center + dir * fit
	root.add_child(cam)
	cam.look_at(center, Vector3.UP)
	cam.make_current()

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, -35, 0)
	light.light_energy = 1.6
	light.shadow_enabled = false
	root.add_child(light)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.12, 0.13, 0.16)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.58, 0.65)
	e.ambient_light_energy = 0.9
	env.environment = e
	root.add_child(env)

	# كام فريم نستنى؟ على llvmpipe الفريم غالي — بنستنى لحد ٤ فريمات أو ٢٠ ثانية.
	var f0 := Engine.get_frames_drawn()
	var t := 0.0
	while Engine.get_frames_drawn() < f0 + 4 and t < 20.0:
		await process_frame
		t += 0.05

	# ضبط المسافة بقياس التغطية: مش بنعتمد على الصندوق لوحده.
	var vp := root.get_viewport()
	var dist := fit
	var shot: Image = null
	var pct := 0.0
	for attempt in 3:
		cam.position = center + dir * dist
		cam.look_at(center, Vector3.UP)
		var f0b := Engine.get_frames_drawn()
		var tb := 0.0
		while Engine.get_frames_drawn() < f0b + 3 and tb < 12.0:
			await process_frame
			tb += 0.05
		var t2 := vp.get_texture()
		if t2 == null:
			break
		shot = t2.get_image()
		if shot == null or shot.is_empty():
			shot = null
			break
		pct = _coverage(shot)
		print("ASSETPREVIEW attempt=", attempt, " dist=", snappedf(dist, 0.001), " nonbg_pct=", snappedf(pct, 0.01))
		if pct >= 8.0 and pct <= 60.0:
			break
		if pct < 8.0:
			dist *= 0.45
		else:
			dist *= 1.8

	if vp == null:
		print("ASSETPREVIEW ok=false why=no_viewport")
		quit(5)
		return
	print("ASSETPREVIEW step=capture w=", vp.get_visible_rect().size)
	var tex := vp.get_texture()
	if tex == null:
		print("ASSETPREVIEW ok=false why=no_tex")
		quit(5)
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		print("ASSETPREVIEW ok=false why=no_image")
		quit(5)
		return

	var w := img.get_width()
	var h := img.get_height()
	pct = _coverage(img)

	var dirp := _out.get_base_dir()
	if dirp != "" and not DirAccess.dir_exists_absolute(dirp):
		DirAccess.make_dir_recursive_absolute(dirp)
	var serr := img.save_png(_out)
	print("ASSETPREVIEW ok=", serr == OK and pct >= MIN_NONBG_PCT,
		" png=", serr == OK, " w=", w, " h=", h, " nonbg_pct=", snappedf(pct, 0.01),
		" min_pct=", MIN_NONBG_PCT, " ms=", Time.get_ticks_msec() - t0, " out=", _out)
	quit(0 if (serr == OK and pct >= MIN_NONBG_PCT) else 1)
