extends Node
const GameClock = preload("res://scripts/game_clock.gd")
# ٣٠-١٢: الكوادر من جوه اللعبة بعد إعادة تحميل المشهد.
# Net.start_match() بينده reload_current_scene، فـmain.gd بيتحرّر — وأي مؤقت مربوط
# بيه بيروح على instance ميت (ده سبب صفر FRAME_SAVED في رنّين متتاليين).
# العقدة دي بتتحط تحت root فبتفضل عايشة بعد الـreload، وبتصوّر من الـviewport الحقيقي.
# الكادر بيتاخد من حالة اللاعب الفعلية (air/on_floor) ومش من وقت أعمى،
# وفي وقت احتياطي لو الحالة ما جاتش.

var OUT := "/tmp/run-out"
var _t0_ms := 0

var _t := 0.0
var _done := {}
var _player: Node = null
var _last_tick := 0.0
var _vp_printed := false
var _ground_t0 := -1.0
var _prev_nadir: Image = null
var _prev_tag := ""
# ٣٠-١٢ (main): لحظة أول air=plane — كادر الطيارة بقى مربوط بيها مش برقم ثابت.
var _plane_t0 := -1.0
# ٣٠-١٢ (main): كادر مستوى العين — كاميرا مؤقتة، ومؤشر عشان ما يتناداش مرتين.
var _eye_busy := false

func _process(delta: float) -> void:
	_t += delta
	if not _vp_printed:
		_vp_printed = true
		var w: Vector2i = get_window().size
		var vr: Rect2 = get_viewport().get_visible_rect()
		print("FRAME_VP window=", w.x, "x", w.y, " canvas=", snappedf(vr.size.x, 0.1), "x", snappedf(vr.size.y, 0.1),
			" aspect=", snappedf(float(w.x) / maxf(float(w.y), 1.0), 0.001), " out=", OUT)
	if _player == null or not is_instance_valid(_player):
		var cs := get_tree().current_scene
		if cs != null:
			var p: Node = cs.get("player")
			if p != null and is_instance_valid(p):
				_player = p
	var air := ""
	var on_floor := false
	if _player != null and is_instance_valid(_player):
		air = String(_player.get("air"))
		on_floor = bool(_player.is_on_floor())
	if not _done.has("lobby") and _t >= 3.0:
		_grab("lobby", air)
	# ٣٠-١٢ (main): كان `or _t >= 12.0` بيقص الكادر والعالم لسه بيتبني (WORLD_BUILD ~27 ث)
	# ⇒ لقطة «الطيارة» كانت شاشة تحميل (uniq=641 مقابل 659 للوبي). بقى بعد ثانية كاملة
	# من air=plane. و«chute» كمان بقى بشرطه بس، من غير سقف زمني بيكسر الترتيب.
	if air == "plane" and _plane_t0 < 0.0:
		_plane_t0 = _t
		print("FRAME_PLANE_T0 t=", snappedf(_t, 0.1))
	if not _done.has("plane") and _plane_t0 > 0.0 and _t - _plane_t0 >= 1.0:
		_grab("plane", air)
	if not _done.has("chute") and air == "chute":
		_grab("chute", air)
	# ٣٠-١٢: air=="ground" بيتحط بالملامسة (character.gd:805) — is_on_floor() بيفضل false
	# بعد ما السرعة تتصفّر، فشرط الأرض ما كانش بيتحقق أبدًا. الشرط بقى air بس.
	# ٣٠-١٢: air=="ground" بيتحط بالملامسة بس البرشوت بيفضل ظاهر لحظة. الكادر بقى بعد ٣ ثواني.
	if air == "ground" and _ground_t0 < 0.0:
		_ground_t0 = _t
		print("FRAME_GROUND_T0 t=", snappedf(_t, 0.1))
	if not _done.has("ground") and ((_ground_t0 > 0.0 and _t - _ground_t0 >= 3.0) or _t >= 600.0):
		_grab("ground", air)
	# ٣٠-١٢ (main): كادر من مستوى عين اللاعب بالظبط (١٫٧ م) — قاعدة مهند إن كل قياس
	# لازم فيه كادر من مستوى اللعب، مش من فوق بس. كاميرا مؤقتة، وبعدها بترجع الأصلية.
	if _done.has("ground") and not _done.has("eyecam") and not _eye_busy:
		_grab_eye(air)
	if _t - _last_tick >= 10.0:
		_last_tick = _t
		var _py := -999.0
		if _player != null and is_instance_valid(_player):
			_py = _player.global_position.y
		print("FRAME_TICK t=", snappedf(_t, 0.1), " air=", air, " floor=", on_floor, " y=", snappedf(_py, 0.1), " done=", _done.size())
	# ٣٠-١٢: كادر الشخصية واقفة + كادر الطيارة فوق البلدة.
	if _done.has("ground") and not _done.has("charshot") and _t - _ground_t0 >= 4.0:
		var rig_vis := false
		if _player != null and is_instance_valid(_player):
			var r: Node = _player.get("rig")
			if r != null and is_instance_valid(r):
				rig_vis = bool((r as Node3D).visible)
		_grab("charshot", air)
		print("CHARSHOT rig_visible=", rig_vis, " air=", air)
	if not _done.has("heroshot") and _plane_t0 > 0.0 and _t - _plane_t0 >= 1.5 and _player != null and is_instance_valid(_player):
		var g: Node = _player.get("game")
		if g != null:
			var pl: Node = g.get("plane")
			if pl != null and is_instance_valid(pl):
				var d: float = (pl as Node3D).global_position.distance_to(_player.global_position)
				_grab("heroshot", air)
				print("HEROSHOT plane_y=", snappedf((pl as Node3D).global_position.y, 0.1), " dist_to_player=", snappedf(d, 0.1))
	# ٣٠-١٢: سقف زمني — لو كادر واحد ما جاش (زي heroshot من غير طيارة) العملية تقف
	# وتقول الناقص، بدل ما تفضل شغالة لحد ما الرن يتقطع بالتايم أوت.
	if _done.size() >= 7 or _t >= 150.0:
		set_process(false)
		var miss := []
		for n in ["lobby", "plane", "chute", "ground", "charshot", "heroshot", "eyecam"]:
			if not _done.has(n):
				miss.append(n)
		print("FRAME_DONE n=", _done.size(), " t=", snappedf(_t, 0.1), " missing=", ",".join(miss))

# ٣٠-١٢ (main): `await RenderingServer.frame_post_draw` بتعلّق للأبد لو مفيش رندر فعلي —
# الإشارة دي مابتوصلش في وضع بلا شاشة. البديل: عدّاد فريمات مع سقف زمني بيرجع false
# بصوت عالي، بدل تعليق صامت بياخد دقايق وبيرجع صفر بلا سبب.
func _wait_frames(n: int, cap_ms: int = 4000) -> bool:
	var t0 := Time.get_ticks_msec()
	var f0 := Engine.get_frames_drawn()
	while Engine.get_frames_drawn() - f0 < n:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > cap_ms:
			print("FRAME_WAIT_TIMEOUT want=", n, " got=", Engine.get_frames_drawn() - f0,
				" ms=", Time.get_ticks_msec() - t0)
			return false
	return true


func _ready() -> void:
	_t0_ms = Time.get_ticks_msec()
	var e := OS.get_environment("FRAME_OUT")
	if e != "":
		OUT = e
	DirAccess.make_dir_recursive_absolute(OUT)

func _palm_nodes() -> Array:
	# ٣٠-١٢ (main): قناع السعف = الفرق بين كادر والسعف ظاهر وكادر و`visible=false`.
	# مش فلتر «أخضر»: الفلتر ده عدّى ٧٦٪ سما. النخيل في العالم اسمه Palms_Belt/Canal/Oasis.
	var out: Array = []
	for n in get_tree().root.find_children("Palms*", "", true, false):
		if n is GeometryInstance3D:
			out.append(n)
	return out


func _palm_mask(a: Image) -> void:
	# ٣٠-١٢ (main): القناع = الفرق بين كادر والسعف ظاهر وكادر و`visible=false`.
	# القياس الأول كان بايظ: الشاهد (كادرين والسعف ظاهر) طلع ٩٠٫٨٧٪ والقناع ٩٠٫٨٥٪ —
	# يعني المشهد بيتغير كله بين فريمين (سوينج + سحاب + حركة)، فالضجيج بياكل الإشارة.
	# الحل: تجميد الزمن قبل التلات كوادر (time_scale=0) عشان الفرق الوحيد يبقى السعف.
	var nodes := _palm_nodes()
	if nodes.is_empty():
		print("PALM_MASK err=no_palm_nodes")
		return
	Engine.time_scale = 0.0
	await _wait_frames(2)
	var a2: Image = get_viewport().get_texture().get_image()
	for n in nodes:
		(n as GeometryInstance3D).visible = false
	await _wait_frames(2)
	var b: Image = get_viewport().get_texture().get_image()
	for n in nodes:
		(n as GeometryInstance3D).visible = true
	await _wait_frames(2)
	var c2: Image = get_viewport().get_texture().get_image()
	Engine.time_scale = 1.0
	if a2 == null or b == null or c2 == null:
		print("PALM_MASK err=no_image")
		return
	var w := a2.get_width()
	var h := a2.get_height()
	var n_mask := 0
	var n_noise := 0
	var rs := 0.0
	var gs := 0.0
	var bs := 0.0
	var ls := 0.0
	var noise_rs := 0.0
	var noise_gs := 0.0
	var noise_bs := 0.0
	var n_noise_col := 0
	var total := 0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			total += 1
			var pa: Color = a2.get_pixel(x, y)
			var pb: Color = b.get_pixel(x, y)
			var pc: Color = c2.get_pixel(x, y)
			var d: float = maxf(maxf(absf(pa.r - pb.r), absf(pa.g - pb.g)), absf(pa.b - pb.b)) * 255.0
			var dn: float = maxf(maxf(absf(pa.r - pc.r), absf(pa.g - pc.g)), absf(pa.b - pc.b)) * 255.0
			if dn > 10.0:
				n_noise += 1
				noise_rs += pc.r * 255.0
				noise_gs += pc.g * 255.0
				noise_bs += pc.b * 255.0
				n_noise_col += 1
			if d > 10.0:
				n_mask += 1
				rs += pa.r * 255.0
				gs += pa.g * 255.0
				bs += pa.b * 255.0
				ls += pa.get_luminance() * 255.0
	print("PALM_NODES n=", nodes.size(), " names=", ", ".join(nodes.slice(0, 4).map(func(z): return String(z.name))))
	print("PALM_MASK n=", n_mask, " pct=", snappedf(100.0 * float(n_mask) / maxf(float(total), 1.0), 0.01),
		" mean_rgb=(", snappedf(rs / maxf(float(n_mask), 1.0), 0.1), ",", snappedf(gs / maxf(float(n_mask), 1.0), 0.1), ",",
		snappedf(bs / maxf(float(n_mask), 1.0), 0.1), ") mean_lum=", snappedf(ls / maxf(float(n_mask), 1.0), 0.1),
		" of=", total, " step2 rule=maxdiff>10 frozen=time_scale0 (يشمل ظل السعف)")
	var _wit: float = 100.0 * float(n_noise) / maxf(float(total), 1.0)
	if _wit >= 1.0:
		# ٣٠-١٢ (main): شرط القبول `witness < 1%`. لو الشاهد أعلى، القياس مرفوض
		# مش «مقرّب» — الضجيج بياكل الإشارة والرقم بيبقى بلا معنى.
		print("PALM_MASK REJECTED witness_pct=", snappedf(_wit, 0.01), " — الضجيج فوق ١٪، القناع مش دليل")
	print("PALM_NOISE n=", n_noise, " pct=", snappedf(100.0 * float(n_noise) / maxf(float(total), 1.0), 0.01),
		" mean_rgb=(", snappedf(noise_rs / maxf(float(n_noise_col), 1.0), 0.1), ",",
		snappedf(noise_gs / maxf(float(n_noise_col), 1.0), 0.1), ",", snappedf(noise_bs / maxf(float(n_noise_col), 1.0), 0.1),
		") — كادرين والسعف ظاهر والزمن مجمّد (لازم ≈ ٠٪)")


func _ground_uniforms() -> void:
	# ٣٠-١٢ (main): الرقم اللي بيحكم على الأرض هو قيم المادة اللي بترسم فعلاً وقت الكادر،
	# مش اللي مكتوب في الكود. بنلاقي المادة اللي شيدرها terrain.gdshader وبنطبع قيمها.
	var found := 0
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var m: Material = mi.material_override
		if m == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			m = mi.get_active_material(0)
		if m is ShaderMaterial:
			var sm := m as ShaderMaterial
			if sm.shader != null and String(sm.shader.resource_path).ends_with("terrain.gdshader"):
				found += 1
				if found <= 2:
					print("GROUND_LIVE mat=", found, " node=", mi.name,
						" sand_alb=", ("ok" if sm.get_shader_parameter("sand_alb") != null else "null"),
						" macro_alb=", ("ok" if sm.get_shader_parameter("macro_alb") != null else "null"),
						" macro_blend=", sm.get_shader_parameter("macro_blend"),
						" sand_gain=", sm.get_shader_parameter("sand_gain"),
						" tint_sand=", sm.get_shader_parameter("tint_sand"),
						" macro_amount=", sm.get_shader_parameter("macro_amount"),
						" road_on=", sm.get_shader_parameter("road_on"))
	print("GROUND_LIVE total=", found)
	# ٣٠-١٢ (main): الشيدر مش بيطبع، فبنعيد نفس معادلته بالظبط في GDScript على نفس
	# التكستشرات ونفس الـuniforms ونفس نقطة الأرض تحت اللاعب. المصدر مكتوب في السطر
	# (src=gdscript_replica) — ده مش قياس من جوه الشيدر، ده نفس الحساب من بره.
	if _player == null or not is_instance_valid(_player):
		return
	for n2 in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi2 := n2 as MeshInstance3D
		var m2: Material = mi2.material_override
		if m2 == null and mi2.mesh != null and mi2.mesh.get_surface_count() > 0:
			m2 = mi2.get_active_material(0)
		if not (m2 is ShaderMaterial):
			continue
		var sm2 := m2 as ShaderMaterial
		if sm2.shader == null or not String(sm2.shader.resource_path).ends_with("terrain.gdshader"):
			continue
		var sa = sm2.get_shader_parameter("sand_alb")
		var da = sm2.get_shader_parameter("dirt_alb")
		var ma = sm2.get_shader_parameter("macro_alb")
		if not (sa is Texture2D) or not (ma is Texture2D):
			print("GROUND_ALBEDO_FULL err=sand_or_macro_missing")
			return
		var wp: Vector3 = (_player as Node3D).global_position
		var s_sand: float = float(sm2.get_shader_parameter("scale_sand")) if sm2.get_shader_parameter("scale_sand") != null else 0.20
		var s_dirt: float = float(sm2.get_shader_parameter("scale_dirt")) if sm2.get_shader_parameter("scale_dirt") != null else 0.13
		var s_macro: float = float(sm2.get_shader_parameter("scale_macro")) if sm2.get_shader_parameter("scale_macro") != null else 0.012
		var t_sand: Color = sm2.get_shader_parameter("tint_sand") if sm2.get_shader_parameter("tint_sand") != null else Color(0.46, 0.44, 0.36)
		var gain: float = float(sm2.get_shader_parameter("sand_gain")) if sm2.get_shader_parameter("sand_gain") != null else 0.82
		var mblend: float = float(sm2.get_shader_parameter("macro_blend")) if sm2.get_shader_parameter("macro_blend") != null else 0.95
		# ٣٠-١٢ (main): الشيدر بياخد التكستشر كـ`source_color` يعني بيحوّل sRGB⇒linear قبل
		# أي حساب. النسخة القديمة ضربت قيمة sRGB على طول، فـalbedo_before طلع ٠٫٣٠٠ بدل
		# ٠٫٢٢٥ (فرق ١٫٣٣ = التحويل الغايب). مش ضرب مكرر — تحويل ناقص.
		var cs: Color = (_tex_sample(sa as Texture2D, Vector2(wp.x, wp.z) * s_sand) as Color).srgb_to_linear()
		var cd: Color = (_tex_sample(da as Texture2D, Vector2(wp.x, wp.z) * s_dirt) as Color).srgb_to_linear() if da is Texture2D else Color(0, 0, 0, 1)
		var cm: Color = (_tex_sample(ma as Texture2D, Vector2(wp.x, wp.z) * s_macro) as Color).srgb_to_linear()
		var ml: float = 0.299 * cm.r + 0.587 * cm.g + 0.114 * cm.b
		var fac: float = lerpf(1.0, 0.72 + 0.62 * ml, mblend)
		var sand_lin: Vector3 = Vector3(cs.r * t_sand.r * gain, cs.g * t_sand.g * gain, cs.b * t_sand.b * gain)
		print("GROUND_ALBEDO_FULL src=gdscript_replica node=", mi2.name,
			" sand_alb_sample=(", snappedf(cs.r * 255.0, 0.1), ",", snappedf(cs.g * 255.0, 0.1), ",", snappedf(cs.b * 255.0, 0.1), ")",
			" dirt_alb_sample=(", snappedf(cd.r * 255.0, 0.1), ",", snappedf(cd.g * 255.0, 0.1), ",", snappedf(cd.b * 255.0, 0.1), ")",
			" _ml=", snappedf(ml, 0.001),
			" tint_sand=(", snappedf(t_sand.r, 0.01), ",", snappedf(t_sand.g, 0.01), ",", snappedf(t_sand.b, 0.01), ")",
			" sand_gain=", snappedf(gain, 0.01), " macro_blend=", snappedf(mblend, 0.01), " factor=", snappedf(fac, 0.001),
			" albedo_before=(", snappedf(sand_lin.x, 0.001), ",", snappedf(sand_lin.y, 0.001), ",", snappedf(sand_lin.z, 0.001), ")",
			" albedo_final=(", snappedf(sand_lin.x * fac, 0.001), ",", snappedf(sand_lin.y * fac, 0.001), ",", snappedf(sand_lin.z * fac, 0.001), ")",
			" wpos=", wp.snapped(Vector3(1, 1, 1)))
		return


func _tex_sample(t: Texture2D, uv: Vector2) -> Color:
	var im: Image = t.get_image()
	if im == null:
		return Color(0, 0, 0, 1)
	if im.is_compressed():
		# ٣٠-١٢: صورة مضغوطة (VRAM/BPTC) ⇒ get_pixel بيرجّع أسود. لازم تفك الضغط الأول.
		if im.decompress() != OK:
			return Color(0, 0, 0, 1)
	var w := im.get_width()
	var h := im.get_height()
	if w <= 0 or h <= 0:
		return Color(0, 0, 0, 1)
	var x: int = int(posmod(uv.x * float(w), float(w)))
	var y: int = int(posmod(uv.y * float(h), float(h)))
	return im.get_pixel(x, y)


func _horizon_y() -> int:
	# صف الأفق على الشاشة: نقطة بعيدة في نفس ارتفاع الكاميرا، مسقوطة بالكاميرا الحالية.
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0
	var fwd: Vector3 = -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.001:
		return 0
	var far_p: Vector3 = cam.global_position + fwd.normalized() * 5000.0
	far_p.y = cam.global_position.y
	return int(cam.unproject_position(far_p).y)


func _ml_probe() -> void:
	# ٣٠-١٢ (main): نقطة واحدة مش كفاية. عيّنة على ٨ نقط موزعة على ٦٠٠ م حوالين
	# اللاعب: لو المدى واسع فالماكرو بيعمل تغاير مفيد؛ لو كله قريب من ٠٫٩ فبيضرب
	# سطوع ثابت. الرقمين (0.915 عند اللاعب و0.2794 متوسط التكستشر) مش متعارضين.
	var mats := _terrain_mats()
	if mats.is_empty() or _player == null or not is_instance_valid(_player):
		print("ML_PROBE err=no_mat_or_player")
		return
	var sm := mats[0] as ShaderMaterial
	var ma = sm.get_shader_parameter("macro_alb")
	if not (ma is Texture2D):
		print("ML_PROBE err=macro_alb_null")
		return
	var s_macro: float = float(sm.get_shader_parameter("scale_macro")) if sm.get_shader_parameter("scale_macro") != null else 0.004
	var wp: Vector3 = (_player as Node3D).global_position
	var vals: Array = []
	var txt := ""
	for i in 8:
		var ang: float = TAU * float(i) / 8.0
		var rad: float = 300.0 if i > 0 else 0.0
		var p := Vector3(wp.x + cos(ang) * rad, 0.0, wp.z + sin(ang) * rad)
		var c: Color = (_tex_sample(ma as Texture2D, Vector2(p.x, p.z) * s_macro) as Color).srgb_to_linear()
		var l: float = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
		vals.append(l)
		txt += " p%d=%.3f" % [i, l]
	vals.sort()
	var sum := 0.0
	for v in vals:
		sum += float(v)
	print("ML_PROBE n=8 min=", snappedf(float(vals[0]), 0.001), " max=", snappedf(float(vals[vals.size() - 1]), 0.001),
		" mean=", snappedf(sum / 8.0, 0.001), " scale_macro=", snappedf(s_macro, 0.001), " radius_m=300", txt)


func _live_terrain_mats() -> Array:
	# ٣٠-١٢ (main): المواد اللي بترسم فعلًا هي `material_override` على نودات جروب
	# `terrain_chunk` (main.gd:4721 بيعيّنها لكل شانك). البحث في الشجرة كان بيلاقي
	# مواد تانية بنفس الشيدر — فكل القياسات دي كانت بتتحط على مادة مش هي المرسومة.
	var out: Array = []
	for n in get_tree().get_nodes_in_group("terrain_chunk"):
		var mi := n as MeshInstance3D
		if mi == null:
			continue
		var m: Material = mi.material_override
		if m == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			m = mi.get_active_material(0)
		if m is ShaderMaterial and not out.has(m):
			out.append(m)
	return out


func _block_std(img: Image, x0: int, x1: int, y0: int, y1: int, b: int) -> float:
	var means: Array = []
	for by in range(y0, y1 - b + 1, b):
		for bx in range(x0, x1 - b + 1, b):
			var ssum := 0.0
			var cnt := 0
			for y in range(by, by + b):
				for x in range(bx, bx + b):
					ssum += img.get_pixel(x, y).get_luminance() * 255.0
					cnt += 1
			means.append(ssum / maxf(float(cnt), 1.0))
	if means.is_empty():
		return 0.0
	var m := 0.0
	for v in means:
		m += float(v)
	m /= float(means.size())
	var v2 := 0.0
	for v in means:
		v2 += (float(v) - m) * (float(v) - m)
	return sqrt(v2 / float(means.size()))


func _cam_shot(tag: String, h: float) -> void:
	# ٣٠-١٢ (main): كادر من ارتفاع اللعب مش من فوق. مهند بيلعب من على الأرض،
	# وكل كوادر النهاردة كانت نادير — فما شفناش الشد اللي هو شافه.
	if _player == null or not is_instance_valid(_player):
		return
	var wp: Vector3 = (_player as Node3D).global_position
	var cam := Camera3D.new()
	cam.global_transform = Transform3D(Basis(), wp + Vector3(0, h, 0))
	cam.fov = 70.0
	cam.far = 3000.0
	var hn := _hud_node()
	var was := true
	if hn != null and is_instance_valid(hn):
		was = bool((hn as CanvasItem).visible)
		(hn as CanvasItem).visible = false
	get_tree().current_scene.add_child(cam)
	cam.current = true
	await _wait_frames(2)
	var img: Image = get_viewport().get_texture().get_image()
	cam.current = false
	cam.queue_free()
	if hn != null and is_instance_valid(hn):
		(hn as CanvasItem).visible = was
	if img == null:
		print(tag, " err=no_image")
		return
	var path := "%s/frame_%s.png" % [OUT, tag.to_lower()]
	img.save_png(path)
	var w := img.get_width()
	var hh := img.get_height()
	var x0 := int(w * 0.25)
	var x1 := int(w * 0.75)
	var y0 := int(hh * 0.25)
	var y1 := int(hh * 0.75)
	_img_stats(tag, img, x0, x1, y0, y1, 2,
		" cam_h=" + str(h) + " fov=70 std_block16=" + str(snappedf(_block_std(img, x0, x1, y0, y1, 16), 0.01))
		+ " std_block32=" + str(snappedf(_block_std(img, x0, x1, y0, y1, 32), 0.01)) + " rect=central50 step2")


func _terrain_live_dump() -> void:
	var lm := _live_terrain_mats()
	print("TERRAIN_LIVE n=", lm.size(), " group=terrain_chunk")
	for i in mini(3, lm.size()):
		var m := lm[i] as ShaderMaterial
		var ma = m.get_shader_parameter("macro_alb")
		print("TERRAIN_LIVE mat=", i, " shader=", (String(m.shader.resource_path) if m.shader != null else "null"),
			" tint_sand=", m.get_shader_parameter("tint_sand"),
			" macro_amount=", m.get_shader_parameter("macro_amount"),
			" macro_blend=", m.get_shader_parameter("macro_blend"),
			" sand_gain=", m.get_shader_parameter("sand_gain"),
			" scale_macro=", m.get_shader_parameter("scale_macro"),
			" force_sand=", m.get_shader_parameter("force_sand"),
			" macro_alb=", ("ok" if ma != null else "null"),
			" sand_alb=", ("ok" if m.get_shader_parameter("sand_alb") != null else "null"))


func _terrain_mats() -> Array:
	# ٣٠-١٢: العالم مقسوم ٣٣ مادة أرض. أول نسخة واحدة بس كانت بتتظبط، فالقياس كان
	# بيغيّر ١ من ٣٣ ويسيب الباقي — وده سبب إن الكادرين طلعوا متطابقين.
	var out: Array = []
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var m: Material = mi.material_override
		if m == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			m = mi.get_active_material(0)
		if m is ShaderMaterial:
			var sm := m as ShaderMaterial
			if sm.shader != null and String(sm.shader.resource_path).ends_with("terrain.gdshader"):
				if not out.has(sm):
					out.append(sm)
	return out


func _terrain_mat() -> ShaderMaterial:
	var l := _terrain_mats()
	return (l[0] as ShaderMaterial) if l.size() > 0 else null


func _nadir() -> void:
	# ٣٠-١٢ (main): كاميرا نادير مضبوطة — basis متعامد بالأيدي مش look_at.
	# وتجربة مقياس الماكرو: نفس الكاميرا ونفس اللحظة، الفرق الوحيد `scale_macro`.
	# ٠٫٠١٢ مثبّت صريح (مش الافتراضي) عشان المقارنة تفضل شغالة لو الافتراضي اتغير.
	# ٣٠-١٢ (main): أربع كوادر، نفس الكاميرا ونفس اللحظة، كل واحد بيغيّر uniform واحد:
	# NADIR  : scale_macro 0.012 · macro_amount 0.10 (الوضع القديم)
	# NADIR2 : scale_macro 0.004 · macro_amount 0.10
	# NADIR3 : scale_macro 0.004 · macro_blend 0
	# NADIR4 : scale_macro 0.004 · macro_amount 0.34 (الباتش الجديد)
	await _nadir_shot("NADIR", 0.012, -1.0, 0.10)
	await _nadir_shot("NADIR2", 0.004, -1.0, 0.10)
	# ٣٠-١٢ (main): شاهد — نفس الإعدادات بالظبط مرتين. الفرق بينهم = حركة المشهد بس.
	# أي فرق بين كادرين متتاليين لازم يتقارن بالشاهد ده، وإلا مش عارفين الفرق من الـuniform
	# ولا من إن اللعبة بتتحرك (الرن بيمشي على ~١ إطار/ثانية).
	await _nadir_shot("NADIR2B", 0.004, -1.0, 0.10)
	await _nadir_shot("NADIR3", 0.004, 0.0, 0.10)
	await _nadir_shot("NADIR4", 0.004, -1.0, 0.34)
	# ٣٠-١٢ (main): NADIR4 طلع مطابق لـNADIR2 بالبكسل — يعني macro_amount مالوش أثر
	# مرسوم. قبل أي استنتاج: هل أنا بظبط المادة اللي بترسم فعلًا؟ NADIR5 بيحط
	# tint_sand بنفسجي على نفس المواد — لو الكادر ما بقاش بنفسجي، المواد مش هي المرسومة.
	await _nadir_shot("NADIR5", 0.004, -1.0, 0.34, Color(1.0, 0.0, 1.0))
	# ٣٠-١٢ (main): من ارتفاع اللعب ومن ١٠٠ م — الشد بيبان من تحت مش من فوق.
	await _cam_shot("EYE", 1.7)
	await _cam_shot("CAM100", 100.0)


func _nadir_shot(tag: String, macro_scale: float, macro_blend: float = -1.0, macro_amount: float = -1.0, tint_probe: Color = Color(-1, -1, -1)) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var mats := _live_terrain_mats()
	if mats.is_empty():
		mats = _terrain_mats()
	var prev_vals: Array = []
	var prev_blend: Array = []
	if macro_scale > 0.0:
		for m in mats:
			var cur = (m as ShaderMaterial).get_shader_parameter("scale_macro")
			prev_vals.append(cur)
			(m as ShaderMaterial).set_shader_parameter("scale_macro", macro_scale)
	if macro_blend >= 0.0:
		for m in mats:
			prev_blend.append((m as ShaderMaterial).get_shader_parameter("macro_blend"))
			(m as ShaderMaterial).set_shader_parameter("macro_blend", macro_blend)
	var prev_tint: Array = []
	if tint_probe.r >= 0.0:
		for m in mats:
			prev_tint.append((m as ShaderMaterial).get_shader_parameter("tint_sand"))
			(m as ShaderMaterial).set_shader_parameter("tint_sand", tint_probe)
	var prev_amt: Array = []
	if macro_amount >= 0.0:
		for m in mats:
			prev_amt.append((m as ShaderMaterial).get_shader_parameter("macro_amount"))
			(m as ShaderMaterial).set_shader_parameter("macro_amount", macro_amount)
	var wp: Vector3 = (_player as Node3D).global_position
	var cam := Camera3D.new()
	var bs := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
	cam.global_transform = Transform3D(bs, wp + Vector3(0, 60, 0))
	cam.fov = 60.0
	cam.far = 3000.0
	var h := _hud_node()
	var hud_was := true
	if h != null and is_instance_valid(h):
		hud_was = bool((h as CanvasItem).visible)
		(h as CanvasItem).visible = false
	# ٣٠-١٢ (main): قراءة القيمة **من المادة** بعد ما كتبتها — القيمة اللي الشيدر شايفها،
	# مش اللي أنا كتبتها. لو راجعة مختلفة، الـuniform مش واصل.
	if mats.size() > 0:
		var m0 := mats[0] as ShaderMaterial
		print("NADIR_PARAMS tag=", tag, " n_mats=", mats.size(),
			" scale_macro=", m0.get_shader_parameter("scale_macro"),
			" macro_blend=", m0.get_shader_parameter("macro_blend"),
			" macro_amount=", m0.get_shader_parameter("macro_amount"),
			" tint_sand=", m0.get_shader_parameter("tint_sand"),
			" shader=", String(m0.shader.resource_path) if m0.shader != null else "null")
	get_tree().current_scene.add_child(cam)
	cam.current = true
	await _wait_frames(2)
	var img: Image = get_viewport().get_texture().get_image()
	cam.current = false
	cam.queue_free()
	if h != null and is_instance_valid(h):
		(h as CanvasItem).visible = hud_was
	if macro_scale > 0.0:
		for i in mats.size():
			(mats[i] as ShaderMaterial).set_shader_parameter("scale_macro", prev_vals[i])
	if macro_blend >= 0.0:
		for i in mats.size():
			(mats[i] as ShaderMaterial).set_shader_parameter("macro_blend", prev_blend[i])
	if macro_amount >= 0.0:
		for i in mats.size():
			(mats[i] as ShaderMaterial).set_shader_parameter("macro_amount", prev_amt[i])
	if tint_probe.r >= 0.0:
		for i in mats.size():
			(mats[i] as ShaderMaterial).set_shader_parameter("tint_sand", prev_tint[i])
	if img == null:
		print(tag, " err=no_image")
		return
	if _prev_nadir != null:
		var w0 := img.get_width()
		var h0 := img.get_height()
		var w1 := _prev_nadir.get_width()
		var h1 := _prev_nadir.get_height()
		if w0 == w1 and h0 == h1:
			var changed := 0
			var acc := 0.0
			var cnt := 0
			for yy in range(int(h0 * 0.25), int(h0 * 0.75), 2):
				for xx in range(int(w0 * 0.25), int(w0 * 0.75), 2):
					var c1: Color = img.get_pixel(xx, yy)
					var c0: Color = _prev_nadir.get_pixel(xx, yy)
					var d1: float = maxf(maxf(absf(c1.r - c0.r), absf(c1.g - c0.g)), absf(c1.b - c0.b)) * 255.0
					if d1 > 2.0:
						changed += 1
					acc += d1
					cnt += 1
			print("NADIR_DIFF from=", _prev_tag, " to=", tag, " changed_px=", changed, " of=", cnt,
				" mean_abs=", snappedf(acc / maxf(float(cnt), 1.0), 0.01))
	_prev_nadir = img.duplicate()
	_prev_tag = tag
	var path := "%s/frame_%s.png" % [OUT, tag.to_lower()]
	var err := img.save_png(path)
	var bytes := -1
	if err == OK and FileAccess.file_exists(path):
		bytes = FileAccess.get_file_as_bytes(path).size()
	var w := img.get_width()
	var hh := img.get_height()
	_img_stats(tag, img, int(w * 0.25), int(w * 0.75), int(hh * 0.25), int(hh * 0.75), 3,
		" bytes=" + str(bytes) + " px=" + str(w) + "x" + str(hh) + " cam_h=60.0 fov=60 scale_macro=" + str(macro_scale) + " macro_blend=" + str(macro_blend) + " macro_amount=" + str(macro_amount) + " rect=central50 step3")


func _img_stats(tag: String, img: Image, x0: int, x1: int, y0: int, y1: int, step: int, extra: String) -> void:
	var n := 0
	var sum := 0.0
	var sum2 := 0.0
	var pale := 0
	var bright := 0
	var clip := 0
	var rs := 0.0
	var gs := 0.0
	var bs2 := 0.0
	for yy in range(y0, y1, step):
		for xx in range(x0, x1, step):
			var c: Color = img.get_pixel(xx, yy)
			var v := Vector3(c.r * 255.0, c.g * 255.0, c.b * 255.0)
			var lum: float = 0.2126 * v.x + 0.7152 * v.y + 0.0722 * v.z
			var sat: float = maxf(maxf(v.x, v.y), v.z) - minf(minf(v.x, v.y), v.z)
			n += 1
			sum += lum
			sum2 += lum * lum
			rs += v.x
			gs += v.y
			bs2 += v.z
			if lum > 200.0 and sat < 30.0:
				pale += 1
			if lum > 195.0:
				bright += 1
			if v.x > 250.0 and v.y > 250.0 and v.z > 250.0:
				clip += 1
	var dn: float = maxf(float(n), 1.0)
	# ٣٠-١٢ (main): std = التباين. التنبؤ: ٠٫٠٠٤ لازم يرفع الـstd عن ٠٫٠١٢ ويسيب pale_pct
	# زي ما هو (التوزيع بيتغير، اللون لأ). لو pale_pct اتغير مع الرقم، الفهم غلط.
	var _mean: float = sum / dn
	var _var: float = maxf(sum2 / dn - _mean * _mean, 0.0)
	print(tag, " n=", n, " mean_lum=", snappedf(_mean, 0.1), " std_lum=", snappedf(sqrt(_var), 0.01),
		" mean_rgb=(", snappedf(rs / dn, 0.1), ",", snappedf(gs / dn, 0.1), ",", snappedf(bs2 / dn, 0.1), ")",
		" pale_pct=", snappedf(100.0 * float(pale) / dn, 0.01),
		" BRIGHT_pct=", snappedf(100.0 * float(bright) / dn, 0.01),
		" clip250_pct=", snappedf(100.0 * float(clip) / dn, 0.01), extra)


func _hud_node() -> Node:
	# ٣٠-١٢: `player.game` بيبقى null في اللوبي (اللاعب لسه مش في ماتش)، فـHUD_PIX
	# طلع err=no_hud_node. الـhud مملوك للمشهد نفسه (main.gd: `var hud`)، فبناخده من هناك.
	var h: Node = null
	if _player != null and is_instance_valid(_player):
		var g: Node = _player.get("game")
		if g != null and is_instance_valid(g):
			h = g.get("hud")
	if h == null or not is_instance_valid(h):
		var cs := get_tree().current_scene
		if cs != null:
			h = cs.get("hud")
	if h == null or not is_instance_valid(h):
		# ٣٠-١٢: `get("hud")` رجّع null في اللوبي برضه. الحل اللي مش بيعتمد على
		# ملكية ولا اسم: أي نود سكريبتها hud.gd.
		for n in get_tree().root.find_children("*", "", true, false):
			var sc = n.get_script()
			if sc != null and String((sc as Script).resource_path).ends_with("hud.gd"):
				h = n
				break
	if h == null or not is_instance_valid(h):
		return null
	return h


func _hud_pix(img: Image) -> void:
	# ٣٠-١٢ (طلب main: «الخلفية المليانة رجعت ولا لأ؟»): قياس من البكسلات نفسها،
	# مش من الكود. لكل زرار: وسط القرص (0.45r) مقابل حلقة بره القرص (1.35r).
	# لو في خلفية مليانة، الوسط أغمق من بره بفرق واضح. لو حلقة رفيع بس، الفرق ≈ 0.
	var h := _hud_node()
	if h == null:
		print("HUD_PIX err=no_hud_node")
		return
	var w := img.get_width()
	var hh := img.get_height()
	for b in h.BUTTONS:
		var id := String(b[0])
		if not bool(h._btn_live(id, _player)):
			continue
		var c: Vector2 = h.btn_pos(b)
		var r: float = h.btn_r(b)
		var insum := 0.0
		var inn := 0
		for d in [Vector2(0, 0), Vector2(0.45, 0), Vector2(-0.45, 0), Vector2(0, 0.45), Vector2(0, -0.45)]:
			var px: Vector2 = c + d * r
			if px.x < 0.0 or px.y < 0.0 or px.x >= float(w) or px.y >= float(hh):
				continue
			var col: Color = img.get_pixel(int(px.x), int(px.y))
			insum += col.get_luminance() * 255.0
			inn += 1
		var outsum := 0.0
		var outn := 0
		for d in [Vector2(0, -1.35), Vector2(1.35, 0), Vector2(-1.35, 0), Vector2(0, 1.35)]:
			var px2: Vector2 = c + d * r
			if px2.x < 0.0 or px2.y < 0.0 or px2.x >= float(w) or px2.y >= float(hh):
				continue
			var col2: Color = img.get_pixel(int(px2.x), int(px2.y))
			outsum += col2.get_luminance() * 255.0
			outn += 1
		var inl: float = insum / maxf(float(inn), 1.0)
		var outl: float = outsum / maxf(float(outn), 1.0)
		print("HUD_PIX name=", id, " r=", snappedf(r, 0.1),
			" in_lum=", snappedf(inl, 0.1), " out_lum=", snappedf(outl, 0.1),
			" delta=", snappedf(inl - outl, 0.1), " n_in=", inn, " n_out=", outn,
			" filled=", (absf(inl - outl) > 10.0))


func _proof(nm: String) -> String:
	# ٣٠-١٢: كل كادر بيثبت إنه من اللعبة الحقيقية: المشهد + الكوميت + وقت اللعبة.
	var cs: Node = get_tree().current_scene if get_tree() != null else null
	var scn: String = str(cs.name) if cs != null else "none"
	var sha := "unknown"
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path("res://.git/HEAD"), FileAccess.READ)
	if f != null:
		var h: String = f.get_as_text().strip_edges()
		f.close()
		if h.begins_with("ref: "):
			var f2: FileAccess = FileAccess.open(ProjectSettings.globalize_path("res://.git/" + h.substr(5)), FileAccess.READ)
			if f2 != null:
				h = f2.get_as_text().strip_edges()
				f2.close()
		sha = h.substr(0, 12)
	return "FRAME_PROOF name=%s scene=%s commit=%s game_s=%.2f" % [nm, scn, sha, GameClock.elapsed_s(_t0_ms)]


# ٣٠-١٢ (main): كاميرا عند راس اللاعب (١٫٧ م) بتبص ١٠ م للأمام، fov 70 — نفس أرقام
# لوج ٢٩ ديسمبر اللي مهند طلبها. بتترجع كاميرا اللعب بعد الكادر.
func _grab_eye(air: String) -> void:
	_eye_busy = true
	if _player == null or not is_instance_valid(_player):
		_eye_busy = false
		return
	var pl: Node3D = _player as Node3D
	var prev = _player.get("cam")
	var ec := Camera3D.new()
	ec.name = "EYE_ShotCam"
	var host: Node = get_tree().current_scene
	if host == null:
		host = self
	host.add_child(ec)
	var fwd: Vector3 = -pl.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	ec.global_position = pl.global_position + Vector3(0.0, 1.7, 0.0)
	ec.look_at(pl.global_position + Vector3(0.0, 1.6, 0.0) + fwd * 10.0, Vector3.UP)
	ec.fov = 70.0
	ec.current = true
	print("EYESHOT cam=", ec.global_position.snapped(Vector3(0.1, 0.1, 0.1)),
		" player=", pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)),
		" h_above_player_m=", snappedf(ec.global_position.y - pl.global_position.y, 0.01),
		" fov=", snappedf(ec.fov, 0.1))
	await get_tree().process_frame
	await get_tree().process_frame
	_grab("eyecam", air)
	ec.queue_free()
	if prev is Camera3D and is_instance_valid(prev):
		(prev as Camera3D).current = true
	_eye_busy = false


func _grab(nm: String, air: String) -> void:
	_done[nm] = true
	print(_proof(nm))
	# ٣٠-١٢ (main): فريم الكادر نفسه — يتقارن بـTUNE_RETUNE at_frame عشان ترتيب
	# «الضبط ثم الصورة» يبان من اللوج، مش يتفترض.
	print("FRAME_AT name=", nm, " frames=", Engine.get_frames_drawn(), " air=", air)
	var vp := get_viewport()
	var img: Image = vp.get_texture().get_image() if vp != null else null
	if img == null:
		print("FRAME_SAVED name=", nm, " bytes=-1 err=no_image")
		return
	var p := "%s/frame_%s.png" % [OUT, nm]
	var err := img.save_png(p)
	var sz := -1
	if err == OK and FileAccess.file_exists(p):
		sz = FileAccess.get_file_as_bytes(p).size()
	# ٣٠-١٢: كان على كادر اللوبي — والـHUD لسه مش موجود ساعتها (err=no_hud_node في
	# تلات رنّات). بقى على كادر الأرض، والـHUD موجود ومقيس فيه HUD_BTN.
	if nm == "ground":
		_hud_pix(img)
	if nm == "ground" and _player != null and is_instance_valid(_player):
		# ٣٠-١٢: الرقم اللي بيحكم إذا كان اللاعب تحت الأرض ولا لأ.
		# الـgame بنجيبه من اللاعب نفسه — current_scene.get("game") رجّع null في الرن اللي فات.
		var _g = _player.get("game")
		if true:
			var _pos: Vector3 = _player.global_position
			var _h: float = -9999.0
			if _g != null:
				_h = _g.height_at(_pos.x, _pos.z)
			var _cam := get_viewport().get_camera_3d()
			var _pitch := 0.0
			if _cam != null:
				_pitch = _cam.global_rotation_degrees.x
			var _of := false
			if _player.has_method("is_on_floor"):
				_of = bool(_player.is_on_floor())
			print("FRAME_GROUND_Y y=", snappedf(_pos.y, 0.1), " ground_y=", snappedf(_h, 0.1),
				" diff=", snappedf(_pos.y - _h, 0.1), " pitch=", snappedf(_pitch, 0.1),
				" on_floor=", _of, " cam=", _cam != null,
				" x=", snappedf(_pos.x, 0.1), " z=", snappedf(_pos.z, 0.1))
			# ٣٠-١٢ (طلب main): عدّ الجيومتري وقت الكادر — الشانكات موجودة؟ قريبة؟ جوه frustum؟
			var _meshes := 0
			var _vis := 0
			var _inview := 0
			var _chunks: Array = []
			var _tree := get_tree()
			if _tree != null:
				var _stack: Array = [_tree.root]
				while not _stack.is_empty():
					var _n: Node = _stack.pop_back()
					for _c in _n.get_children():
						_stack.append(_c)
					if _n is MeshInstance3D:
						_meshes += 1
						if (_n as MeshInstance3D).is_visible_in_tree():
							_vis += 1
							if _cam != null and _cam.is_position_in_frustum((_n as Node3D).global_position):
								_inview += 1
					var _ln := str(_n.name).to_lower()
					if _n is Node3D and (_ln.begins_with("chunk") or _ln.begins_with("terrain") or _ln.begins_with("ground")):
						_chunks.append(_n)
			# ٣٠-١٢: الشانكات بتتسمّى MeshInstance3D، فبنضم مجموعة terrain_chunk للقايمة.
			for _g4 in get_tree().get_nodes_in_group("terrain_chunk"):
				if not _chunks.has(_g4):
					_chunks.append(_g4)
			var _rows: Array = []
			for _c in _chunks:
				_rows.append([_player.global_position.distance_to((_c as Node3D).global_position), str(_c.name), (_c as Node3D).global_position])
			_rows.sort_custom(func(a, b): return a[0] < b[0])
			var _txt := ""
			for _i in range(min(3, _rows.size())):
				_txt += " | %s at %s d=%.1f" % [_rows[_i][1], str(_rows[_i][2]), _rows[_i][0]]
			print("WORLDCOUNT meshes=", _meshes, " visible=", _vis, " inview=", _inview,
				" chunknodes=", _chunks.size(), _txt)
			# ٣٠-١٢ (طلب main): أصل الشانك + مدى الرؤية + الظهور — الإصلاح وصل للمسار اللي بيرسم؟
			var _grp := get_tree().get_nodes_in_group("terrain_chunk")
			var _zero := 0
			for _g2 in _grp:
				if (_g2 as Node3D).global_position.is_equal_approx(Vector3.ZERO):
					_zero += 1
			print("CHUNKINFO group=", _grp.size(), " origin_zero=", _zero)
			for _i2 in range(min(3, _rows.size())):
				var _nd = null
				for _g3 in _grp:
					if (_g3 as Node3D).global_position.is_equal_approx(_rows[_i2][2]):
						_nd = _g3
						break
				if _nd == null:
					print("CHUNK at ", str(_rows[_i2][2]), " d=%.1f no_node" % _rows[_i2][0])
				else:
					print("CHUNK at ", str((_nd as Node3D).global_position), " d=%.1f" % _rows[_i2][0],
						" vis=", (_nd as GeometryInstance3D).is_visible_in_tree(),
						" vr=", snappedf((_nd as GeometryInstance3D).visibility_range_begin, 0.1),
						"..", snappedf((_nd as GeometryInstance3D).visibility_range_end, 0.1),
						" in_frustum=", (_cam != null and _cam.is_position_in_frustum((_nd as Node3D).global_position)),
						" aabb_in=", (_cam != null and (_nd as GeometryInstance3D).get_aabb().has_point(Vector3.ZERO) == false))
	# ٣٠-١٢: إيه بالظبط اللي تحت المشهد — شعاع من الكاميرا لنص الشاشة، واسم النود والماتيريال.
	if nm == "ground":
		var _cam3 := get_viewport().get_camera_3d()
		if _cam3 == null:
			print("GROUNDHIT nocam")
		else:
			var _from2: Vector3 = _cam3.global_position
			var _dir2: Vector3 = -_cam3.global_transform.basis.z
			var _q2 := PhysicsRayQueryParameters3D.create(_from2, _from2 + _dir2 * 400.0)
			var _h2: Dictionary = get_viewport().get_world_3d().direct_space_state.intersect_ray(_q2)
			if _h2.is_empty():
				print("GROUNDHIT none from=", _from2, " dir=", _dir2)
			else:
				var _node: Node = _h2.get("collider")
				var _meshpath := "no_mesh_parent"
				var _mat := "none"
				var _walk: Node = _node
				var _guard := 0
				while _walk != null and _guard < 12:
					_guard += 1
					if _walk is MeshInstance3D:
						_meshpath = str(_walk.get_path())
						var _mm = (_walk as MeshInstance3D).material_override
						if _mm == null and (_walk as MeshInstance3D).mesh != null and (_walk as MeshInstance3D).mesh.get_surface_count() > 0:
							_mm = (_walk as MeshInstance3D).mesh.surface_get_material(0)
						if _mm is StandardMaterial3D:
							_mat = "std albedo=" + str((_mm as StandardMaterial3D).albedo_color) + " emission=" + str((_mm as StandardMaterial3D).emission_enabled)
						elif _mm is ShaderMaterial:
							var _sh = (_mm as ShaderMaterial).shader
							_mat = "shader=" + (str(_sh.resource_path) if _sh != null else "null")
						elif _mm != null:
							_mat = "mat=" + str(_mm)
						break
					_walk = _walk.get_parent()
				print("GROUNDHIT d=", snappedf(_from2.distance_to(_h2.get("position")), 0.1), " collider=", _node,
					" mesh=", _meshpath, " mat=", _mat)
	# ٣٠-١٢ (طلب main): SAND_CLIP و mean_lum — نسبة البكسلات اللي فوق ٢٥٠ ومتوسط الإضاءة.
	# المستطيل: يمين لوحة الدائرة (لحد x=301) وشمال الميني-ماب، وفوق شريط الذخيرة (من y=312).
	if nm == "ground":
		var _n := 0
		var _clip := 0
		var _sum := 0.0
		var _lums: Array = []
		for _yy in range(245, 311, 2):
			for _xx in range(310, 761, 2):
				var _c: Color = img.get_pixel(_xx, _yy)
				var _l: float = (0.2126 * _c.r + 0.7152 * _c.g + 0.0722 * _c.b) * 255.0
				_n += 1
				_sum += _l
				_lums.append(_l)
				if _c.r > 0.9803 and _c.g > 0.9803 and _c.b > 0.9803:
					_clip += 1
		_lums.sort()
		var _med: float = 0.0
		if _lums.size() > 0:
			_med = float(_lums[_lums.size() / 2])
		var _mean: float = _sum / maxf(float(_n), 1.0)
		var _pct: float = 100.0 * float(_clip) / maxf(float(_n), 1.0)
		print("SANDCLIP px=", _n, " clip250=", _clip, " pct=", snappedf(_pct, 0.1),
			" mean_lum=", snappedf(_mean, 0.1), " median_lum=", snappedf(_med, 0.1),
			" rect=x310..760 y245..310 step2")
	# ٣٠-١٢ (طلب main): PALE — البكسلات الفاتحة (luminance>200 و sat<30) في مستطيل الأرض.
	# clip_pct بيعدّ ٢٥٥ بس، فالكثبان الكريمي ~220-240 بتمر منه. ده الرقم اللي بيمسكها.
	if nm == "ground":
		# ٣٠-١٢ (main): الرقم من غير n مرفوض، والسماء فوق خط الأفق مش أرض.
		# خط الأفق بيتقاس من الكاميرا نفسها: نقطة على ٥ كم في نفس ارتفاع العين ⇒
		# إسقاطها على الشاشة هو صف الأفق. البكسلات تحته بس هي اللي بتتحسب.
		var _hy: int = _horizon_y()
		var _pn := 0
		var _pale := 0
		var _top: int = maxi(245, _hy + 2)
		for _py in range(_top, 311, 2):
			for _px in range(310, 761, 2):
				var _pc: Color = img.get_pixel(_px, _py)
				var _p8: Vector3 = Vector3(_pc.r * 255.0, _pc.g * 255.0, _pc.b * 255.0)
				var _pl: float = 0.2126 * _p8.x + 0.7152 * _p8.y + 0.0722 * _p8.z
				var _psat: float = maxf(maxf(_p8.x, _p8.y), _p8.z) - minf(minf(_p8.x, _p8.y), _p8.z)
				_pn += 1
				if _pl > 200.0 and _psat < 30.0:
					_pale += 1
		print("PALE n=", _pn, " pale_px=", _pale, " pct=", snappedf(100.0 * float(_pale) / maxf(float(_pn), 1.0), 0.01),
			" horizon_y=", _hy, " rule=lum>200 sat<30 rect=x310..760 y=", _top, "..310 step2 (تحت الأفق بس)")
		# ٣٠-١٢ (main): PALE بيطلب تشبع <30، ورمل الصحرا تشبعه ~٧١ — فالعدّاد عمره ما
		# هيشتغل على أرض فاتحة. BRIGHT = سطوع بس، من غير شرط التشبع. بيقاس الأول.
		_img_stats("BRIGHT", img, 310, 761, _top, 311, 2, " rule=lum>195 rect=x310..760 y=" + str(_top) + "..310 step2 (تحت الأفق)")
	# ٣٠-١٢ (طلب main): ROADPX — لمعان الأسفلت نفسه، مش الأرض كلها.
	# شريط في نص الكادر التحتاني، والبكسلات «الرملادية» بس (فرق قنوات < 25) عشان
	# نستثني الرمل الدافي والمباني البرتقالي.
	if nm == "ground":
		var _rn := 0
		var _rsum := 0.0
		var _rmax := 0.0
		var _rp: Array = []
		for _ry in range(235, 286, 2):
			for _rx in range(150, 471, 2):
				var _rc: Color = img.get_pixel(_rx, _ry)
				var _r8: Vector3 = Vector3(_rc.r * 255.0, _rc.g * 255.0, _rc.b * 255.0)
				var _sat: float = maxf(maxf(_r8.x, _r8.y), _r8.z) - minf(minf(_r8.x, _r8.y), _r8.z)
				if _sat > 25.0:
					continue
				var _rl: float = 0.2126 * _r8.x + 0.7152 * _r8.y + 0.0722 * _r8.z
				if _rl < 40.0:
					continue
				_rn += 1
				_rsum += _rl
				_rmax = maxf(_rmax, _rl)
				if _rp.size() < 3:
					_rp.append("%d,%d,%d" % [int(_r8.x), int(_r8.y), int(_r8.z)])
		print("ROADPX n=", _rn, " mean=", snappedf(_rsum / maxf(float(_rn), 1.0), 0.1),
			" max=", snappedf(_rmax, 0.1), " samples=[", ", ".join(_rp), "]",
			" rect=x150..470 y235..285 sat<25")
	# ٣٠-١٢ (طلب main): أرقام الضباب — لو لونه أبيض وكثافته عالية، البعيد بيغرق أبيض.
	if nm == "ground":
		_ground_uniforms()
		_terrain_live_dump()
		_ml_probe()
		# ٣٠-١٢: قناع السعف متوقف. تلات محاولات: فلتر اسم غلط · ضجيج المشهد · الكوروتين
		# بيقف عند أول await بعد time_scale=0 (ومعاه خطر إن الوقت يفضل مجمّد للرن كله).
		# القياس هيتعمل بطريقة تانية (لون السعف من البكسلات) في رن لوحده، مش على حساب الأرض.
		# _palm_mask(img)
		_nadir()
	if nm == "ground":
		var _e2: Environment = get_viewport().get_world_3d().environment
		if _e2 == null:
			print("FOG env=null")
		else:
			print("FOG fog_enabled=", _e2.fog_enabled, " fog_light_color=", _e2.fog_light_color,
				" fog_density=", snappedf(_e2.fog_density, 0.0001), " fog_sky_affect=", snappedf(_e2.fog_sky_affect, 0.01),
				" fog_aerial_perspective=", snappedf(_e2.fog_aerial_perspective, 0.01), " fog_mode=", _e2.fog_mode,
				" bg=", _e2.background_mode, " bg_color=", _e2.background_color, " glow=", _e2.glow_enabled,
				" glow_thr=", snappedf(_e2.glow_hdr_threshold, 0.01), " exposure=", snappedf(_e2.tonemap_exposure, 0.01))
	# ٣٠-١٢ (طلب main): لون الأرض نفسه — ٣ بكسلات من النص التحتاني. قبل/بعد باتش الألوان.
	if nm == "ground":
		# ٣٠-١٢: النقط كانت على y=330/352 — ده جوه شريط الذخيرة (312..390) فكانت بتقيس الـHUD
		# مش الأرض (طلعت 22,22,21 و49,51,54). بقت جوه مستطيل SANDCLIP نفسه.
		var _p1: Color = img.get_pixel(340, 262)
		var _p2: Color = img.get_pixel(520, 285)
		var _p3: Color = img.get_pixel(720, 268)
		print("GROUNDPX p1=%d,%d,%d p2=%d,%d,%d p3=%d,%d,%d" % [
			int(_p1.r * 255.0), int(_p1.g * 255.0), int(_p1.b * 255.0),
			int(_p2.r * 255.0), int(_p2.g * 255.0), int(_p2.b * 255.0),
			int(_p3.r * 255.0), int(_p3.g * 255.0), int(_p3.b * 255.0)])
	if nm == "chute" and _player != null and is_instance_valid(_player):
		# ٣٠-١٢: البرشوت — معدل الهبوط والقبة ظاهرة ولا لأ.
		var vy: float = float((_player as CharacterBody3D).velocity.y) if _player is CharacterBody3D else 0.0
		# ٣٠-١٢ (main): الفلتر القديم كان بيدوّر على اسم فيه chute/canopy/parachute،
		# والمظلة في character.gd:272 بتتعمل `MeshInstance3D.new()` باسم افتراضي —
		# فالعدّاد كان بيقول false والمظلة موجودة. القياس بقى من النود نفسها،
		# وبنطبع كل ميش تحت اللاعب (اسمه/ظهوره/ارتفاعه) كدليل مش كبديل.
		var canopy := false
		var canopy_src := "none"
		var listed: Array = []
		for n in _player.find_children("*", "MeshInstance3D", true, false):
			var mi2 := n as MeshInstance3D
			var dy2: float = mi2.global_position.y - _player.global_position.y
			var vis2 := mi2.is_visible_in_tree()
			listed.append("%s(vis=%s,dy=%.2f)" % [String(mi2.name), str(vis2), dy2])
		var cm2 = _player.get("chute_mesh")
		if cm2 != null and is_instance_valid(cm2):
			canopy = (cm2 as Node3D).is_visible_in_tree()
			canopy_src = "chute_mesh:" + String((cm2 as Node).name)
		else:
			for n2 in _player.find_children("*", "MeshInstance3D", true, false):
				var mi3 := n2 as MeshInstance3D
				if mi3.is_visible_in_tree() and (mi3.global_position.y - _player.global_position.y) > 3.0:
					canopy = true
					canopy_src = "dy>3:" + String(mi3.name)
					break
		print("CHUTE sink_mps=", snappedf(-vy, 0.1), " canopy_visible=", canopy, " meshes=", listed.size(), " air=", air, " src=", canopy_src)
		print("CHUTE_MESHES ", " ".join(listed))
	print("FRAME_SAVED name=", nm, " bytes=", sz, " err=", err,
		" px=", img.get_width(), "x", img.get_height(),
		" air=", air, " t=", snappedf(_t, 0.1))
