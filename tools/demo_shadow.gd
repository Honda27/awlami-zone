extends Node
# ٣٠-١٢ (main): الـawait على إشارة الرندر القديمة كان بيعلّق للأبد لو مفيش رندر فعلي.
# عدّاد فريمات بسقف زمني، وبيرجع false بصوت عالي بدل تعليق صامت.
func _wait_frames(n: int, cap_ms: int = 4000) -> bool:
	var t0 := Time.get_ticks_msec()
	var f0 := Engine.get_frames_drawn()
	while Engine.get_frames_drawn() - f0 < n:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > cap_ms:
			print("FRAME_WAIT_TIMEOUT want=", n, " got=", Engine.get_frames_drawn() - f0, " ms=", Time.get_ticks_msec() - t0)
			return false
	return true


var g_ref = null
const BotScript = preload("res://scripts/bot.gd")
const RigScript = preload("res://scripts/rig.gd")
const WorldScript = preload("res://scripts/world.gd")
const MainScript = preload("res://scripts/main.gd")
const PlayerScript = preload("res://scripts/player.gd")
var cam: Camera3D
var plane_max_pct := 0.0
var plane_max_dist := 0.0
var plane_printed := 0.0

const SPOT = Vector3(-183.3173, -0.195792, 163.0544)


func _plane_pct() -> Array:
	var g2 = get_tree().current_scene
	if g2 == null or not ("plane" in g2) or g2.plane == null or not g2.plane.visible:
		return []
	var cams := get_viewport().get_camera_3d()
	if cams == null:
		return []
	var vp := get_viewport().get_visible_rect().size
	var box := AABB()
	var first := true
	for nd in g2.plane.find_children("*", "MeshInstance3D", true, false):
		var mi3 := nd as MeshInstance3D
		if mi3.mesh == null:
			continue
		var ab: AABB = mi3.global_transform * mi3.get_aabb()
		box = ab if first else box.merge(ab)
		first = false
	if first:
		return []
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for i in 8:
		var pt: Vector3 = box.get_endpoint(i)
		if cams.is_position_behind(pt):
			continue
		var sp: Vector2 = cams.unproject_position(pt)
		mn = Vector2(min(mn.x, sp.x), min(mn.y, sp.y))
		mx = Vector2(max(mx.x, sp.x), max(mx.y, sp.y))
	var cw: float = clamp(mx.x, 0.0, vp.x) - clamp(mn.x, 0.0, vp.x)
	var ch: float = clamp(mx.y, 0.0, vp.y) - clamp(mn.y, 0.0, vp.y)
	var pct: float = max(0.0, cw) * max(0.0, ch) / (vp.x * vp.y) * 100.0
	return [pct, max(0.0, cw) / vp.x * 100.0, max(0.0, ch) / vp.y * 100.0, cams.global_position.distance_to(g2.plane.global_position)]


func _process(_d):
	if not OS.get_cmdline_user_args().has("--demo-shadow"):
		return
	var r := _plane_pct()
	if r.is_empty():
		return
	plane_max_pct = max(plane_max_pct, r[0])
	plane_max_dist = max(plane_max_dist, r[3])
	if plane_max_pct > plane_printed + 1.0:
		plane_printed = plane_max_pct
		print("PLANE_COVER max_pct=%.1f w_pct=%.1f h_pct=%.1f dist=%.1f" % [r[0], r[1], r[2], r[3]])


func _ready():
	if not OS.get_cmdline_user_args().has("--demo-shadow"):
		return
	call_deferred("_run")


# اختبار السيلويت: السلاح أسود على أبيض، بحجمه الحقيقي في كادر الموبايل
func _gun_sil():
	var path := "res://models/guns/AR_m4.glb"
	if OS.get_cmdline_user_args().has("--gun=AR_tac"):
		path = "res://models/guns/AR_m4.glb"
	var root := Node3D.new()
	root.position = Vector3(5000, 0, 0)
	add_child(root)
	var holder := Node3D.new()
	root.add_child(holder)
	if not ResourceLoader.exists(path):
		print("GUNSIL missing ", path)
		return
	var gm = load(path).instantiate()
	holder.add_child(gm)
	# قياس الطول الحقيقي وتظبيطه على ٠٫٧٢ م
	var mn := Vector3(INF, INF, INF)
	var mx := Vector3(-INF, -INF, -INF)
	var n := 0
	var stack: Array[Node] = [gm]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		for c in nd.get_children():
			stack.append(c)
		if nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			if mi.mesh != null:
				n += 1
				var ab: AABB = mi.mesh.get_aabb()
				var gt: Transform3D = mi.global_transform
				for i in 8:
					var pnt: Vector3 = gt * ab.get_endpoint(i)
					mn = mn.min(pnt)
					mx = mx.max(pnt)
	var size := mx - mn
	var longest: float = maxf(size.x, maxf(size.y, size.z))
	print("GUNSIL meshes=", n, " size=", size, " longest=", snappedf(longest, 0.001))
	if longest <= 0.001:
		print("GUNSIL empty")
		return
	holder.scale = Vector3.ONE * (0.72 / longest)
	gm.position = -(mn + mx) * 0.5
	# مادة سودة غير مضاءة لكل المسhes
	var blk := StandardMaterial3D.new()
	blk.albedo_color = Color(0, 0, 0)
	blk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stack = [gm]
	while stack.size() > 0:
		var nd2: Node = stack.pop_back()
		for c in nd2.get_children():
			stack.append(c)
		if nd2 is MeshInstance3D:
			(nd2 as MeshInstance3D).material_override = blk
	# خلفية بيضا
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(1, 1, 1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 1.0
	we.environment = env
	root.add_child(we)
	# نخفي واجهة اللوبي وأي بيئة تانية
	var q: Array[Node] = [get_tree().root]
	while q.size() > 0:
		var nd3: Node = q.pop_back()
		for c3 in nd3.get_children():
			q.append(c3)
		if nd3 is CanvasLayer:
			(nd3 as CanvasLayer).visible = false
		if nd3 is WorldEnvironment and nd3 != we:
			(nd3 as WorldEnvironment).environment = env
	# كاميرا أورثو من الجنب: الطول (z) أفقي، والسلاح ٢٤٠ بكسل في كادر ٣٩٠
	var c := Camera3D.new()
	root.add_child(c)
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	var frame_w := 390.0
	var frame_h := 844.0
	var gun_px := 240.0
	var horiz := 0.72 * frame_w / gun_px
	c.size = horiz * frame_h / frame_w
	c.global_position = root.position + Vector3(3.0, 0.0, 0.0)
	c.look_at(Vector3.ZERO, Vector3.UP)
	c.current = true
	print("GUNSIL ortho_size=", snappedf(c.size, 0.001))
	for i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/gun-sil.png")
	print("GUNSIL saved")


# اختبار الخط العربي: نفس النصوص اللي في الـHUD، بخط المشروع وبالخط الافتراضي للمقارنة
func _ar_font_test():
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.08, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var f: Font = load("res://fonts/NotoSansArabic-Regular.ttf")
	var f2: Font = load("res://fonts/IBMPlexSansArabic-Bold.ttf")
	print("ARFONT regular=", f != null, " bold=", f2 != null, " fallback_same=", f == ThemeDB.fallback_font)
	var k: float = 3.3
	var lines := [
		["قتلت خصم", f, 30 * k],
		["الدائرة بتقفل — اجرى", f, 26 * k],
		["صندوق إمداد نازل", f2, 26 * k],
		["تعمير · انبطاح · تصويب", f, 22 * k],
		["أخدت درع مستوى ٣", f2, 22 * k],
		["بالخط الافتراضي: قتلت خصم", ThemeDB.fallback_font, 26 * k],
	]
	var q2: Array[Node] = [get_tree().root]
	while q2.size() > 0:
		var nd6: Node = q2.pop_back()
		for c6 in nd6.get_children():
			q2.append(c6)
		if nd6 is CanvasLayer and nd6 != layer:
			(nd6 as CanvasLayer).visible = false
	var y := 120.0
	for it in lines:
		var l := Label.new()
		l.text = it[0]
		l.add_theme_font_override("font", it[1])
		l.add_theme_font_size_override("font_size", it[2])
		l.add_theme_color_override("font_color", Color(1, 1, 1))
		l.position = Vector2(30, y)
		layer.add_child(l)
		y += 230.0
	for i in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/ar-font.png")
	print("ARFONT saved")


# لقطة HUD حقيقية بنصوص عربية فيها تشكيل وحروف متوصلة
func _hud_shot():
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var layer := CanvasLayer.new()
	g.add_child(layer)
	var h = g.hud if g.hud != null else load("res://scripts/hud.gd").new()
	if h.get_parent() == null:
		h.game = g
		layer.add_child(h)
	h.touch = true
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.say("اللاعب جاهز — اضغط للبدء")
	if OS.get_cmdline_user_args().has("--ground"):
		var pg = g.player
		pg.air = "ground"
		pg.pitch = -0.06
		pg.global_position = Vector3(12, g.height_at(12, 18) + 1.0, 18)
		for _k in 30:
			await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--spectate"):
		g.player.dead = true
		g.on_death(g.player, null)
		for _j in 40:
			await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--chute"):
		var pl = g.player
		pl.global_position = Vector3(0, 70, 0)
		pl.air = "chute"
		if pl.chute_mesh != null:
			pl.chute_mesh.visible = true
		for _i in 6:
			await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--end"):
		g.player.kills = 3
		g.match_time = 137.0
		g._finish(true, 1)
	if OS.get_cmdline_user_args().has("--trees"):
		var tp = g.player.global_position
		var n8 := 0
		var n15 := 0
		var nearest := 9999.0
		for sp in g.world.tree_spots:
			var d := Vector2(sp.x - tp.x, sp.z - tp.z).length()
			nearest = minf(nearest, d)
			if d <= 8.0:
				n8 += 1
			if d <= 15.0:
				n15 += 1
		print("TREES total=", g.world.tree_spots.size(), " within_8m=", n8, " within_15m=", n15, " nearest_m=", snappedf(nearest, 0.1))
	if OS.get_cmdline_user_args().has("--roundonly"):
		# 22-12: الجولة لوحدها — الرندر سوفتوير فالجولة الكاملة مش بتخلص في نافذة ١٢٠ ثانية
		await _round(g)
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--round"):
		await _round(g)
	if OS.get_cmdline_user_args().has("--btns"):
		var hb = g.hud
		var n := 0
		var overlaps := 0
		var offscreen := 0
		var min_gap := 9999.0
		var list = hb.BUTTONS
		for i in list.size():
			var a = list[i]
			var ca: Vector2 = hb.size + a[1]
			var ra: float = a[2]
			n += 1
			if ca.x - ra < 0.0 or ca.x + ra > hb.size.x or ca.y - ra < 0.0 or ca.y + ra > hb.size.y:
				offscreen += 1
			for j in range(i + 1, list.size()):
				var b2 = list[j]
				var cb: Vector2 = hb.size + b2[1]
				var rb: float = b2[2]
				var gap := ca.distance_to(cb) - (ra + rb)
				min_gap = minf(min_gap, gap)
				if gap < 0.0:
					overlaps += 1
					print("BTN_OVERLAP ", a[0], " x ", b2[0], " gap=", snappedf(gap, 0.1))
		var panels = hb.hud_panels()
		var hits := 0
		for b3 in list:
			var c3: Vector2 = hb.size + b3[1]
			var r3: float = b3[2]
			var br := Rect2(c3 - Vector2(r3, r3), Vector2(r3 * 2.0, r3 * 2.0))
			for pn in panels:
				var pr: Rect2 = pn[1]
				var it: Rect2 = br.intersection(pr)
				if it.size.x > 0.0 and it.size.y > 0.0:
					hits += 1
					print("HUD_OVERLAP btn=", b3[0], " panel=", pn[0], " canvas=", snappedf(it.size.x, 0.1), "x", snappedf(it.size.y, 0.1),
						" dp=", snappedf(it.size.x * 0.542, 0.1), "x", snappedf(it.size.y * 0.542, 0.1))
		print("HUD_OVERLAP pairs=", hits, " buttons=", list.size(), " panels=", panels.size())
		var fit_bad := 0
		for b4 in list:
			var tp4 := TextParagraph.new()
			tp4.width = -1.0
			tp4.direction = TextServer.DIRECTION_AUTO
			tp4.add_string(b4[3], hb._ar_font_get(), 24)
			var tw: float = tp4.get_size().x
			var dia: float = b4[2] * 2.0
			# 22-12: الرسم بيصغّر الخط أوتوماتيك — التدقيق لازم يقيس بالمقاس المصغّر
			var ffs: float = clampf(24.0 * (dia * 0.86) / maxf(tw, 1.0), 12.0, 24.0)
			var twf: float = tw * ffs / 24.0
			if twf > dia * 0.92:
				fit_bad += 1
				print("BTN_TEXT_FIT id=", b4[0], " text_w=", snappedf(twf, 0.1), " circle_d=", snappedf(dia, 0.1), " overflow=", snappedf(twf - dia, 0.1), " fs=", snappedf(ffs, 1))
		print("BTN_TEXT_FIT bad=", fit_bad, " of ", list.size())
		print("BTNS total=", n, " overlapping_pairs=", overlaps, " offscreen=", offscreen,
			" min_gap_canvas=", snappedf(min_gap, 0.1), " min_gap_screen_px=", snappedf(min_gap * 0.542, 0.1),
			" smallest_dp=", snappedf(2.0 * 46.0 * 0.542, 0.1))
	if OS.get_cmdline_user_args().has("--probe"):
		var pz = g.player
		var camz = get_viewport().get_camera_3d()
		var ymin := 9999.0
		var ymax := -9999.0
		var xmin := 9999.0
		var xmax := -9999.0
		for mi in pz.find_children("*", "MeshInstance3D", true, false):
			var m2 := mi as MeshInstance3D
			if m2.mesh == null or not m2.is_visible_in_tree():
				continue
			var bb: AABB = m2.global_transform * m2.get_aabb()
			for k in 8:
				var pt: Vector3 = bb.get_endpoint(k)
				var sp := camz.unproject_position(pt)
				ymin = minf(ymin, sp.y)
				ymax = maxf(ymax, sp.y)
				xmin = minf(xmin, sp.x)
				xmax = maxf(xmax, sp.x)
		var rig2 = pz.rig
		var hips_w := Vector3.ZERO
		var sks2 = rig2.find_children("*", "Skeleton3D", true, false)
		var hips_y := 0.0
		if sks2.size() > 0:
			var sk2 = sks2[0]
			var hb2 = sk2.find_bone("mixamorig_Hips")
			if hb2 >= 0:
				hips_w = sk2.global_transform * sk2.get_bone_global_pose(hb2).origin
				hips_y = hips_w.y - pz.global_position.y
		var rmin := 9999.0
		var rmax := -9999.0
		for mi in pz.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if m3.mesh == null or not m3.is_visible_in_tree():
				continue
			var bb3: AABB = m3.global_transform * m3.get_aabb()
			rmin = minf(rmin, bb3.position.y)
			rmax = maxf(rmax, bb3.position.y + bb3.size.y)
		var bones := {}
		for bn in ["mixamorig_Hips", "mixamorig_Head", "mixamorig_LeftFoot", "mixamorig_RightFoot"]:
			if sks2.size() > 0:
				var sk3 = sks2[0]
				var bi = sk3.find_bone(bn)
				if bi >= 0:
					bones[bn] = snappedf((sk3.global_transform * sk3.get_bone_global_pose(bi).origin).y - pz.global_position.y, 0.01)
		print("PROBE2 rig_aabb_y=", snappedf(rmin - pz.global_position.y, 0.01), "..", snappedf(rmax - pz.global_position.y, 0.01), " world_h=", snappedf(rmax - rmin, 0.01), " bones=", bones)
		print("PROBE cam_h=", snappedf(camz.global_position.y - pz.global_position.y, 0.01),
			" cam_dist=", snappedf(camz.global_position.distance_to(pz.global_position), 0.01),
			" pitch_deg=", snappedf(rad_to_deg(camz.global_rotation.x), 0.1),
			" stance=", pz.stance, " air=", pz.air,
			" feet_y=", snappedf(pz.global_position.y, 0.01), " ground_y=", snappedf(g.height_at(pz.global_position.x, pz.global_position.z), 0.01),
			" hips_above_feet=", snappedf(hips_y, 0.01),
			" rig_rot=", rig2.rotation_degrees,
			" screen_y=", snappedf(ymin, 0.1), "..", snappedf(ymax, 0.1),
			" screen_x=", snappedf(xmin, 0.1), "..", snappedf(xmax, 0.1),
			" px_h=", snappedf(ymax - ymin, 0.1),
			" pct_of_390=", snappedf((ymax - ymin) / 390.0 * 100.0, 0.1))
	for i in 10:
		await get_tree().process_frame
	print("HUD touch=", h.touch, " msg=", h.message, " rect=", h.size)
	if OS.get_cmdline_user_args().has("--uiaudit"):
		get_window().size = Vector2i(844, 390)
		for _rz2 in 3:
			await get_tree().process_frame
		print("UIAUDIT viewport_after_resize=", get_viewport().get_visible_rect().size, " window=", get_window().size)
		_ui_audit(get_tree().current_scene, "hud")
	var _city_arg := ""
	for a8 in OS.get_cmdline_user_args():
		if a8 == "--city" or a8.begins_with("--city="):
			_city_arg = a8
	if _city_arg != "":
		# 22-12 (طلب main): المدينة الحقيقية من بيانات OSM بدل ٣١ بيت ثابتين
		var cn := 2000
		for a9 in OS.get_cmdline_user_args():
			if a9.begins_with("--city="):
				cn = int(a9.split("=")[1])
		_build_city(g, get_tree().current_scene, cn)
	# 23-12: كاميرا رقمية ثابتة للقياس — نفس النقطة بالظبط في كل تشغيل،
	# من غير الاعتماد على معرّف مبنى أو عشوائية نقطة الظهور.
	for a11 in OS.get_cmdline_user_args():
		if a11.begins_with("--campos="):
			var v11: PackedStringArray = a11.split("=")[1].split(",")
			var px11 := float(v11[0])
			var pz11 := float(v11[1])
			g.player.global_position = Vector3(px11, g.height_at(px11, pz11) + 0.15, pz11)
			print("CAMPOS pos=", g.player.global_position)
		if a11.begins_with("--camyaw="):
			g.player.yaw = deg_to_rad(float(a11.split("=")[1]))
			print("CAMPOS yaw_deg=", snappedf(rad_to_deg(g.player.yaw), 0.1))
	for a7 in OS.get_cmdline_user_args():
		if a7.begins_with("--camdist="):
			PlayerScript.cam_len_override = float(a7.split("=")[1])
			print("CAM_DIST override=", PlayerScript.cam_len_override)
	for a6 in OS.get_cmdline_user_args():
		if a6.begins_with("--lookat="):
			# 22-12 (طلب main ٦:٥٠): كاميرا على مبنى محدد — اللاعب على ١٢ م منه ووشه ليه
			var want: String = a6.split("=")[1]
			var md4 = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_masaken_el_salam.json"))
			print("LOOKAT arg=", want, " n_buildings=", (md4["buildings"].size() if md4 != null else -1))
			var ppos: Vector3 = g.player.global_position
			var best_d := 1.0e9
			var best_poly: Array = []
			var best_id := -1
			for b5 in md4["buildings"]:
				var pl5: Array = b5.get("poly", [])
				if pl5.size() < 3:
					continue
				var c5 := Vector2.ZERO
				for q5b in pl5:
					c5 += Vector2(float(q5b[0]), float(q5b[1]))
				c5 /= float(pl5.size())
				var d5: float = Vector2(c5.x - ppos.x, c5.y - ppos.z).length()
				if (want == "nearest" and d5 < best_d) or str(b5.get("id", "")) == want:
					best_d = d5
					best_poly = pl5
					best_id = int(b5.get("id", -1))
			if best_poly.size() >= 3:
				var cc := Vector2.ZERO
				for q6 in best_poly:
					cc += Vector2(float(q6[0]), float(q6[1]))
				cc /= float(best_poly.size())
				# 22-12: ١٢ م من المركز وقعت جوه مبنى تاني. الشارع هو المكان المفتوح،
				# فبنحط اللاعب على أقرب نقطة طريق للمبنى ووشه ليه.
				var tgt := cc
				var bd2 := 1.0e9
				for rd in md4.get("roads", []):
					for pt2 in rd.get("pts", []):
						var rp := Vector2(float(pt2[0]), float(pt2[1]))
						var dd2: float = rp.distance_to(cc)
						if dd2 < bd2:
							bd2 = dd2
							tgt = rp
				print("LOOKAT road_pt=", tgt, " road_dist=", snappedf(bd2, 1))
				# 23-12 (قياس الإضاءة): الاتجاه بقى من مركز المبنى ناحية أقرب نقطة طريق،
				# عشان الكاميرا تقف في الشارع مش جوه حيطة. قبل كده كان اتجاه ثابت (+X)
				# واللاعب بيتحط ٢٠ م من الحرف — وقع جوه مبنى تاني والكاميرا دخلت الطوب.
				var dir9 := (tgt - cc)
				if dir9.length() < 0.01:
					dir9 = Vector2(1, 0)
				dir9 = dir9.normalized()
				# المسافة من الحرف مش من المركز (المباني ٢٠-٣٠ م عرض).
				var rad9 := 0.0
				for q7 in best_poly:
					rad9 = maxf(rad9, cc.distance_to(Vector2(float(q7[0]), float(q7[1]))))
				var cand := cc + dir9 * (rad9 + 12.0)
				var inside_other := false
				for b6 in md4["buildings"]:
					if str(b6.get("id", "")) == want:
						continue
					var pl6: Array = b6.get("poly", [])
					if pl6.size() < 3:
						continue
					var pg6 := PackedVector2Array()
					for q8 in pl6:
						pg6.append(Vector2(float(q8[0]), float(q8[1])))
					if Geometry2D.is_point_in_polygon(cand, pg6):
						inside_other = true
						break
				if inside_other:
					cand = tgt
				print("LOOKAT radius=", snappedf(rad9, 1), " cand=", cand, " inside_other=", inside_other)
				print("LOOKAT near_pt=", cand)
				g.player.global_position = Vector3(cand.x, g.height_at(cand.x, cand.y) + 0.15, cand.y)
				g.player.yaw = atan2(-(cc.x - cand.x), -(cc.y - cand.y))
				print("LOOKAT id=", best_id, " centroid=", cc, " player=", g.player.global_position, " dist_to_center=", snappedf(cand.distance_to(cc), 1))
	if OS.get_cmdline_user_args().has("--nossao") or OS.get_cmdline_user_args().has("--ssao"):
		# 22-12 (قرار main ٧:٠٤): SSAO كان شغال أصلاً في المشهد (main.gd:604 + env.gd:62).
		# بنقيسه مع وبدون قبل أي قرار.
		var on := OS.get_cmdline_user_args().has("--ssao")
		for we2 in get_tree().get_nodes_in_group("__none__"):
			pass
		for n5 in get_tree().current_scene.find_children("*", "WorldEnvironment", true, false):
			var wenv: WorldEnvironment = n5 as WorldEnvironment
			if wenv.environment != null:
				wenv.environment.ssao_enabled = on
				wenv.environment.ssil_enabled = on and false
				print("SSAO set=", on, " env=", wenv.environment.ssao_enabled)
	if OS.get_cmdline_user_args().has("--bluetint"):
		# 22-12 (طلب main ٦:٣٥): الهدوم بنّي على أرض صفراء-خضراء = نفس عائلة اللون.
		var nt := 0
		for m4 in g.player.find_children("*", "MeshInstance3D", true, false):
			var mi4 := m4 as MeshInstance3D
			if mi4.mesh == null:
				continue
			# 22-12: material_override بيعمل أوفررايد للميش كله (زي --mask اللي نجح).
			var first = mi4.get_active_material(0)
			if first is StandardMaterial3D:
				var ov: StandardMaterial3D = (first as StandardMaterial3D).duplicate()
				ov.albedo_color = Color(0.18, 0.30, 0.95)
				mi4.material_override = ov
				nt += 1
				continue
			for si in mi4.mesh.get_surface_count():
				var src = mi4.get_active_material(si)
				if src is ShaderMaterial:
					# 22-12: الهدوم بتترسم بـfabric.gdshader — اللون من uniform base_color مش albedo
					var sm6 := (src as ShaderMaterial).duplicate() as ShaderMaterial
					sm6.set_shader_parameter("base_color", Color(0.10, 0.16, 0.42))
					sm6.set_shader_parameter("dirt_color", Color(0.05, 0.07, 0.16))
					mi4.set_surface_override_material(si, sm6)
					nt += 1
				elif src is StandardMaterial3D:
					var dup: StandardMaterial3D = (src as StandardMaterial3D).duplicate()
					dup.albedo_color = Color(0.30, 0.42, 0.85)
					mi4.set_surface_override_material(si, dup)
					nt += 1
		print("BLUETINT surfaces=", nt)
		var seen5 := {}
		for m5 in g.player.find_children("*", "MeshInstance3D", true, false):
			var mi5 := m5 as MeshInstance3D
			if mi5.mesh == null:
				continue
			for si5 in mi5.mesh.get_surface_count():
				var mm = mi5.get_active_material(si5)
				var cls: String = (mm.get_class() if mm != null else "null")
				var nm: String = (mm.resource_name if mm != null else "-")
				seen5[cls + ":" + nm] = true
		print("MATCLASS ", seen5.keys())
	for a5 in OS.get_cmdline_user_args():
		if a5.begins_with("--tint="):
			# 22-12 (قرار main): جدول درجات — كل درجة بتتقاس لوحدها
			var k5: int = int(a5.split("=")[1])
			var shades := [Color(0.18, 0.30, 0.95), Color(0.35, 0.50, 1.0), Color(0.55, 0.68, 1.0), Color(0.75, 0.85, 1.0), Color(0.26, 0.40, 0.98)]
			g.player.apply_uniform_tint(shades[clampi(k5, 0, 4)])
			print("TINT k=", k5, " col=", shades[clampi(k5, 0, 4)])
	# 23-12: bias — الأخطر في الظل (peter-panning). بنقيسه رقم + بنبص على رجل اللاعب
	for a16 in OS.get_cmdline_user_args():
		if a16.begins_with("--bias="):
			var b16 := float(a16.split("=")[1])
			for n16 in get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false):
				var d16: DirectionalLight3D = n16 as DirectionalLight3D
				if d16.shadow_enabled:
					print("BIAS before=", snappedf(d16.shadow_bias, 0.001), " name=", d16.name)
					d16.shadow_bias = b16
					print("BIAS after=", snappedf(d16.shadow_bias, 0.001))
		if a16.begins_with("--sun="):
			var e16 := float(a16.split("=")[1])
			for n17 in get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false):
				var d17: DirectionalLight3D = n17 as DirectionalLight3D
				if d17.shadow_enabled:
					print("SUN energy before=", snappedf(d17.light_energy, 0.01))
					d17.light_energy = e16
					print("SUN energy after=", snappedf(d17.light_energy, 0.01))
		if a16.begins_with("--filloff"):
			var nf := 0
			for n18 in get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false):
				var d18: DirectionalLight3D = n18 as DirectionalLight3D
				if not d18.shadow_enabled:
					d18.light_energy = 0.0
					nf += 1
			print("FILLOFF count=", nf)
	# 23-12: جرد كل أنوار الاتجاه في المشهد — مين بيظلّل ومين لأ وبأي إعداد
	if OS.get_cmdline_user_args().has("--lights"):
		var li := 0
		for n15 in get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false):
			var d15: DirectionalLight3D = n15 as DirectionalLight3D
			li += 1
			print("LIGHT #", li, " name=", d15.name, " path=", str(get_path_to(d15)),
				" energy=", snappedf(d15.light_energy, 0.01),
				" shadow=", d15.shadow_enabled,
				" mode=", d15.directional_shadow_mode,
				" bias=", snappedf(d15.shadow_bias, 0.001),
				" normal_bias=", snappedf(d15.shadow_normal_bias, 0.01),
				" max_dist=", snappedf(d15.directional_shadow_max_distance, 1.0),
				" rot=", d15.rotation_degrees)
		print("LIGHT total=", li)
	# 23-12: قياس مساهمة الإضاءة المحيطة — الظل بيعتّم ٢٪ بس لأن الـambient غالبه
	for a13 in OS.get_cmdline_user_args():
		if a13.begins_with("--amb="):
			var e13 := float(a13.split("=")[1])
			for n14 in get_tree().current_scene.find_children("*", "WorldEnvironment", true, false):
				var w14: WorldEnvironment = n14 as WorldEnvironment
				if w14.environment != null:
					print("AMB before=", w14.environment.ambient_light_energy, " src=", w14.environment.ambient_light_source, " sky_contrib=", w14.environment.ambient_light_sky_contribution)
					w14.environment.ambient_light_energy = e13
					print("AMB after=", w14.environment.ambient_light_energy)
	# 23-12 (طلب main ٢:٢٧): مسافة الظل وعدد التقسيمات — واحد-واحد بكادر ورقم
	for a12 in OS.get_cmdline_user_args():
		if a12.begins_with("--shdist="):
			var d12 := float(a12.split("=")[1])
			for n12 in get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false):
				(n12 as DirectionalLight3D).directional_shadow_max_distance = d12
				print("SHDIST max_distance=", d12, " mode=", (n12 as DirectionalLight3D).directional_shadow_mode, " bias=", (n12 as DirectionalLight3D).shadow_bias)
		if a12.begins_with("--shsplits="):
			var sp12 := int(a12.split("=")[1])
			for n13 in get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false):
				(n13 as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if sp12 <= 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				print("SHDIST splits=", sp12, " mode=", (n13 as DirectionalLight3D).directional_shadow_mode)
	if OS.get_cmdline_user_args().has("--noshadow") or OS.get_cmdline_user_args().has("--nossao2"):
		# 22-12 (طلب main ٢:٢٧): نفصل الظل عن الـSSAO ونقيس كل واحد لوحده
		var off_sh: bool = OS.get_cmdline_user_args().has("--noshadow")
		var off_ao: bool = OS.get_cmdline_user_args().has("--nossao2")
		for n7 in get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false):
			(n7 as DirectionalLight3D).shadow_enabled = not off_sh
		for n8 in get_tree().current_scene.find_children("*", "WorldEnvironment", true, false):
			var we8: WorldEnvironment = n8 as WorldEnvironment
			if we8.environment != null:
				we8.environment.ssao_enabled = not off_ao
				we8.environment.ssil_enabled = false
				print("LIGHT shadow=", not off_sh, " ssao=", not off_ao, " ssil=false max_dist=", we8.environment.ssao_radius)
	if OS.get_cmdline_user_args().has("--mask"):
		# 22-12: تمريرة قياس — اللاعب لون واحد بلا إضاءة عشان السيلويت يتعزل بالبكسل
		var sm3 := StandardMaterial3D.new()
		sm3.albedo_color = Color(1.0, 0.0, 1.0)
		sm3.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var nm3 := 0
		for m3 in g.player.find_children("*", "MeshInstance3D", true, false):
			(m3 as MeshInstance3D).material_override = sm3
			nm3 += 1
		print("MASK meshes=", nm3)
	if OS.get_cmdline_user_args().has("--grounded"):
		# 22-12 (ملاحظة main ٥:٤١): لقطة الـHUD كانت بتتحفظ واللاعب لسه في الطيارة
		# (air=plane · rig.visible=false · الكاميرا ٣٤٤٧px برّه الكادر) — يعني الشخصية
		# مش في الكادر أصلاً واللي باين كان ماشي طريق. بننزّل اللاعب على الأرض قبل اللقطة.
		var pg0 = g.player
		pg0.air = "ground"
		pg0.rig.visible = true
		pg0.global_position = Vector3(pg0.global_position.x, g.height_at(pg0.global_position.x, pg0.global_position.z) + 0.15, pg0.global_position.z)
		for i9 in 24:
			await get_tree().process_frame
		print("GROUNDED air=", pg0.air, " rig_vis=", pg0.rig.visible, " feet_y=", snappedf(pg0.global_position.y, 2))
	if OS.get_cmdline_user_args().has("--spacecheck"):
		# 22-12 (طلب main ٥:٥٤): فضاءين؟ إحداثيات اللاعب جنب أقرب ٥ مبانٍ في سطر واحد
		var ms2 = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_masaken_el_salam.json"))
		var pp2: Vector3 = g.player.global_position
		var cand := []
		for b9 in ms2["buildings"]:
			var pl9: Array = b9["poly"]
			var cx := 0.0
			var cz := 0.0
			for q9 in pl9:
				cx += float(q9[0])
				cz += float(q9[1])
			cx /= float(pl9.size())
			cz /= float(pl9.size())
			cand.append([Vector2(cx - pp2.x, cz - pp2.z).length(), int(b9["id"]), cx, cz])
		cand.sort()
		var line := "SPACECHECK player=(%.1f, %.1f, %.1f)" % [pp2.x, pp2.y, pp2.z]
		for k9 in mini(5, cand.size()):
			line += " | b%d d=%.1f at=(%.1f, %.1f)" % [cand[k9][1], cand[k9][0], cand[k9][2], cand[k9][3]]
		print(line)
	if OS.get_cmdline_user_args().has("--builddist"):
		# 22-12 (طلب main ٥:٤٦): أقرب مبنى للاعب بالمتر — اللعبة في شارع لازم يبان فيها شارع
		var md = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_masaken_el_salam.json"))
		var pp: Vector3 = g.player.global_position
		var near := 99999.0
		var near_i := -1
		var within40 := 0
		for bi2 in md["buildings"].size():
			var poly2: Array = md["buildings"][bi2]["poly"]
			var pv: Array = []
			for q2 in poly2:
				pv.append(Vector3(float(q2[0]), 0.0, float(q2[1])))
			if pv.size() > 1:
				pv.append(pv[0])
			var dd: float = _dist_to_poly(pv, pp)
			if dd < near:
				near = dd
				near_i = bi2
			if dd <= 40.0:
				within40 += 1
		print("BUILDDIST nearest_m=", snappedf(near, 1), " building=", md["buildings"][near_i]["id"] if near_i >= 0 else "none",
			" within_40m=", within40, " total=", md["buildings"].size(), " player=", pp)
	if OS.get_cmdline_user_args().has("--probe"):
		# 22-12 (ملاحظة main ٥:٤١): القياس لازم يكون على نفس الإطار اللي بيتحفظ
		var pz2 = g.player
		var camz2 = get_viewport().get_camera_3d()
		var ymin2 := 9999.0
		var ymax2 := -9999.0
		for mi2 in pz2.find_children("*", "MeshInstance3D", true, false):
			var m22 := mi2 as MeshInstance3D
			if m22.mesh == null or not m22.is_visible_in_tree():
				continue
			var bb22: AABB = m22.global_transform * m22.get_aabb()
			for k2 in 8:
				var sp2: Vector2 = camz2.unproject_position(bb22.get_endpoint(k2))
				ymin2 = minf(ymin2, sp2.y)
				ymax2 = maxf(ymax2, sp2.y)
		print("PROBESHOT frame_h=", snappedf(ymax2 - ymin2, 1), " screen_y=", snappedf(ymin2,1), "..", snappedf(ymax2,1), " pct_of_390=", snappedf((ymax2 - ymin2) / 390.0 * 100.0, 1),
			" vis_h_px=", snappedf(maxf(minf(ymax2, 326.0) - maxf(ymin2, 0.0), 0.0), 1), " vis_pct=", snappedf(maxf(minf(ymax2, 326.0) - maxf(ymin2, 0.0), 0.0) / 390.0 * 100.0, 1),
			" cam_dist=", snappedf(camz2.global_position.distance_to(pz2.global_position), 2), " fov=", snappedf(camz2.fov, 1), " air=", pz2.air, " vis=", pz2.rig.visible)
	# 23-12: قياس زمن الإطار الحقيقي (رندر + CPU) — 60 إطار بساعة الجدار.
	# لازم يتشغّل من غير --fixed-fps، وإلا الرقم بيبقى مثبّت على 24.
	if OS.get_cmdline_user_args().has("--msr"):
		for _w in 10:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		for _i in 30:
			await get_tree().process_frame
		var dtm := float(Time.get_ticks_usec() - t0) / 1000.0
		print("MSR frames=30 total_ms=", snappedf(dtm, 1), " per_frame_ms=", snappedf(dtm / 30.0, 3),
			" fps=", snappedf(30000.0 / maxf(0.001, dtm), 1), " viewport=", get_viewport().get_visible_rect().size)
	if OS.get_cmdline_user_args().has("--perf"):
		# 22-12 (طلب main ٥:٥٤): الأداء قبل الجرافيك — draw calls ومثلثات وfps
		var ph_sum := 0.0
		var ph_max := 0.0
		var fr_sum := 0.0
		var fr_max := 0.0
		for i8 in 60:
			await get_tree().process_frame
			var ph1: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			var fr1: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			ph_sum += ph1
			ph_max = maxf(ph_max, ph1)
			fr_sum += fr1
			fr_max = maxf(fr_max, fr1)
		print("PHYS_AVG frames=60 phys_mean_ms=", snappedf(ph_sum / 60.0, 2), " phys_max_ms=", snappedf(ph_max, 2),
			" frame_mean_ms=", snappedf(fr_sum / 60.0, 2), " frame_max_ms=", snappedf(fr_max, 2),
			" bots=", g.bots.size() if g.get("bots") != null else -1,
			" bodies=", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
			" pairs=", Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
		print("PERF fps=", Engine.get_frames_per_second(),
			" draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" primitives=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			" objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			" nodes=", get_tree().get_node_count(),
			" res=", OS.get_cmdline_user_args().has("--city"))
	# 23-12: قياس الإضاءة لازم يكون على مشهد ثابت — البوتات بتتحرك ومكانها عشوائي،
	# فالتشغيلين بنفس الإعداد طلعوا فرق متوسط ٩٫٤ و٢٣٫٧٪ من البكسلات. بنخفي البوتات
	# ونجمّد الزمن قبل اللقطة عشان أي قبل/بعد يبقى على نفس الإطار بالظبط.
	if OS.get_cmdline_user_args().has("--snap"):
		# 23-12: وضع القياس — كاميرا مثبتة بدون lerp
		PlayerScript.cam_snap = true
		print("SNAP camera lerp disabled")
	if OS.get_cmdline_user_args().has("--freeze"):
		var nb0 := 0
		if g.get("bots") != null:
			for b0 in g.bots:
				if is_instance_valid(b0):
					b0.visible = false
					b0.process_mode = Node.PROCESS_MODE_DISABLED
					nb0 += 1
		Engine.time_scale = 0.0
		for _f0 in 4:
			await get_tree().process_frame
		print("FREEZE bots_hidden=", nb0, " time_scale=", Engine.time_scale)
	if OS.get_cmdline_user_args().has("--qguns"):
		await _qguns_shot(g)
		get_viewport().get_texture().get_image().save_png("/workspace/shots/qguns.png")
		print("QGUNS saved")
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--gun1"):
		await _gun1_shot(g)
		get_viewport().get_texture().get_image().save_png("/workspace/shots/gun1.png")
		print("GUN1 saved")
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--gunshot"):
		await _guns_shot(g)
		get_viewport().get_texture().get_image().save_png("/workspace/shots/guns.png")
		print("GUNS shot saved")
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--charshot"):
		await _charshot(g)
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--lootshot"):
		await _lootshot(g)
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--matcheck"):
		await _matcheck_shot(g)
		get_viewport().get_texture().get_image().save_png("/workspace/shots/matcheck.png")
		print("MATCHECK saved")
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--itemshot"):
		await _items_shot(g)
		get_viewport().get_texture().get_image().save_png("/workspace/shots/items.png")
		print("ITEMS shot saved")
		get_tree().quit()
		return
	var _shot_n := "hud_nofig.png" if OS.get_cmdline_user_args().has("--nofig") else "hud.png"
	get_viewport().get_texture().get_image().save_png("/workspace/shots/" + _shot_n)
	print("HUD saved")
	get_tree().quit()


func _charshot(g):
	var hh = g.get("hud")
	if hh != null and is_instance_valid(hh):
		hh.visible = false
	g.player.air = "ground"
	var best := Vector3(0.0, g.height_at(0.0, -39.0), -39.0)
	g.player.global_position = best + Vector3(0.0, 0.15, 0.0)
	g.player.yaw = 0.0
	for _i in 25:
		var cf = g.player.get("cam_follow")
		if cf != null:
			cf.global_position = g.player.global_position + Vector3(0.0, 1.55, 0.0)
		await get_tree().process_frame
	var cam = get_viewport().get_camera_3d()
	var cfl = g.player.get("char_fill_spot")
	cfl.light_energy = 0.0
	for _i in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/char_before.png")
	cfl.light_energy = 15.0
	for _i in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/char_after.png")
	# ٢٣-١٢: دليل الحركة — idle / مشي / جري (نوقف فيزيك اللاعب عشان الحركة ما تتلغيش)
	var r = g.player.get("rig")
	if r != null:
		g.player.set_physics_process(false)
		r.animate(0.016, 0.0, 0, 0.0, false)
		for _i in 10:
			r._update_gear()
			await get_tree().process_frame
		r._update_gear()
		for _gi in r.gear_items:
			print("GEARPOS ", _gi[1], " glob=", (_gi[0] as MeshInstance3D).global_position, " player=", g.player.global_position)
		get_viewport().get_texture().get_image().save_png("/workspace/shots/char_idle.png")
		r.animate(0.016, 2.0, 0, 0.0, false)
		for _i in 16:
			r._update_gear()
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/workspace/shots/char_walk.png")
		r.animate(0.016, 6.0, 0, 0.0, false)
		for _i in 12:
			r._update_gear()
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/workspace/shots/char_run.png")
		print("CHARSHOT anims idle/walk/run saved")
	var lsum := {}
	for m9 in g.player.find_children("*", "MeshInstance3D", true, false):
		if m9.mesh != null:
			lsum[m9.layers] = int(lsum.get(m9.layers, 0)) + 1
	print("CHARMESH layers_hist=", lsum)
	print("CHARSPOT e=", cfl.light_energy, " mask=", cfl.light_cull_mask, " glob=", cfl.global_position, " player=", g.player.global_position)
	print("CHARSHOT cam_h=", snappedf(cam.global_position.y - best.y, 0.01), " d=", snappedf(cam.global_position.distance_to(g.player.global_position), 0.01), " fov=", cam.fov)


func _lootshot(g):
	var hh = g.get("hud")
	if hh != null and is_instance_valid(hh):
		hh.visible = false
	if g.world != null:
		g.world.loot_freeze_spin = true
	# مكان ثابت (أرض مستوية مفتوحة) عشان النسخ تتقارن على نفس الكادر بالظبط
	var best := Vector3(0.0, g.height_at(0.0, -39.0), -39.0)
	print("LOOTSPOT fixed=", best)
	var pz := best.z + 4.0
	g.player.global_position = Vector3(best.x, best.y + 0.15, pz)
	g.player.yaw = 0.0
	var row := ["m416", "akm", "scarl", "beryl"]
	var dists := [5.0, 9.0, 13.0]
	for di in dists.size():
		for i in 4:
			var p := Vector3(best.x + (float(i) - 1.5) * 1.4, 0.0, pz - float(dists[di]))
			p.y = g.height_at(p.x, p.z) + 0.35
			g._add_loot(row[i], p)
			var it = g.loot[g.loot.size() - 1]
			it["node"].position = p
	# كاميرا اللاعب الحقيقية — نخرج اللاعب من وضع الطيارة الأول
	g.player.air = "ground"
	for _i in 25:
		var cf = g.player.get("cam_follow")
		if cf != null:
			cf.global_position = g.player.global_position + Vector3(0.0, 1.55, 0.0)
		await get_tree().process_frame
	var cam: Camera3D = get_viewport().get_camera_3d()
	var fallback := false
	if cam == null or absf(cam.global_position.y - best.y) > 20.0 or cam.global_position.distance_to(g.player.global_position) > 30.0:
		fallback = true
		var c2 := Camera3D.new()
		c2.fov = 70.0
		g.add_child(c2)
		c2.global_position = g.player.global_position + Vector3(0.35, 1.75, 6.5)
		c2.look_at(g.player.global_position + Vector3(0.0, 1.0, -8.0), Vector3.UP)
		c2.current = true
		cam = c2
		for _i in 5:
			await get_tree().process_frame
	# ضوء التعبئة زي اللعبة: سبوت على الكاميرا، طبقة اللوت بس
	var sp2 := SpotLight3D.new()
	sp2.light_cull_mask = 4
	sp2.spot_range = 45.0
	sp2.spot_angle = 42.0
	sp2.spot_attenuation = 1.0
	sp2.light_color = Color(0.92, 0.94, 1.0)
	sp2.shadow_enabled = false
	sp2.light_energy = 0.0
	cam.add_child(sp2)
	sp2.position = Vector3(0.0, 0.0, -0.2)
	var guns: Array = []
	for ch2 in g.world.get_children():
		if ch2 is MultiMeshInstance3D and ch2.layers == 5 and ch2.material_override is StandardMaterial3D:
			guns.append(ch2.material_override)
	var d5: float = cam.global_position.distance_to(Vector3(best.x - 2.1, best.y + 0.35, pz - 5.0))
	var d13: float = cam.global_position.distance_to(Vector3(best.x - 2.1, best.y + 0.35, pz - 13.0))
	# ١) من غير ضوء ولا emission
	for _i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/loot_base.png")
	# ٢) ضوء تعبئة ١٥
	sp2.light_energy = 15.0
	for _i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/loot_fill.png")
	# ٣) emission ٠.٥ (أداة قياس بس)
	sp2.light_energy = 0.0
	for m in guns:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.5
	for _i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/loot_emis.png")
	print("LOOTSHOT saved 3 variants same run")
	print("LOOTSHOT fallback=", fallback, " at=", best, " cam_h=", snappedf(cam.global_position.y - best.y, 0.01), " d5=", snappedf(d5, 0.01), " d13=", snappedf(d13, 0.01), " fov=", cam.fov)


func _matcheck_shot(g):
	var hh = g.get("hud")
	if hh != null and is_instance_valid(hh):
		hh.visible = false
	if g.world.get("near_trees") != null:
		for nt in g.world.near_trees:
			if nt != null and is_instance_valid(nt):
				nt.visible = false
	var best := Vector3(0.0, g.height_at(0.0, -39.0), -39.0)
	var mesh: ArrayMesh = g.world.merge_gun_mesh(g.world.LOOT_MODEL["m416"])
	var tint := Color(0.161, 0.164, 0.175)
	var mats := []
	var variants := [
		[Color(0.161,0.164,0.175), 0.0],
		[Color(0.161,0.164,0.175), 0.5],
		[Color(0.300,0.300,0.320), 0.5],
		[Color(0.161,0.164,0.175), 0.9],
	]
	for vv in variants:
		var m := StandardMaterial3D.new()
		m.albedo_color = vv[0]
		m.metallic = 0.05
		m.roughness = 0.60
		if vv[1] > 0.0:
			m.emission_enabled = true
			m.emission = vv[0]
			m.emission_energy_multiplier = vv[1]
		mats.append(m)
	var ab: AABB = mesh.get_aabb()
	var sc: float = g.world.loot_scale.get("m416", 1.0) if g.world.loot_scale.has("m416") else 1.3 / max(ab.size.x, 0.001)
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mats[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * sc
		mi.position = best + Vector3(-1.5 + 1.0 * i, 0.60, 0.0)
		g.add_child(mi)
	var cam := Camera3D.new()
	cam.fov = 40.0
	g.add_child(cam)
	cam.global_position = best + Vector3(0.0, 0.95, 3.4)
	cam.look_at(best + Vector3(0.0, 0.60, 0.0), Vector3.UP)
	cam.current = true
	for _i in 12:
		await get_tree().process_frame
	print("MATCHECK")


func _gun1_shot(g):
	var hh = g.get("hud")
	if hh != null and is_instance_valid(hh):
		hh.visible = false
	if g.world != null:
		g.world.loot_freeze_spin = true
		if g.world.get("near_trees") != null:
			for nt in g.world.near_trees:
				if nt != null and is_instance_valid(nt):
					nt.visible = false
	var best := Vector3(0.0, g.height_at(0.0, -39.0), -39.0)
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(9.0, 5.0, 0.2)
	wall.mesh = bm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.55, 0.56, 0.58)
	wm.roughness = 0.9
	wall.material_override = wm
	g.add_child(wall)
	wall.global_position = best + Vector3(0.0, 1.9, -1.6)
	g._add_loot("akm", best)
	var it = g.loot[g.loot.size() - 1]
	it["node"].position = Vector3(best.x, best.y + 0.62, best.z)
	var cam := Camera3D.new()
	cam.fov = 40.0
	g.add_child(cam)
	cam.global_position = best + Vector3(0.0, 0.72, 3.0)
	cam.look_at(best + Vector3(0.0, 0.62, 0.0), Vector3.UP)
	cam.current = true
	for _i in 12:
		await get_tree().process_frame
	print("GUN1 shot")


func _guns_shot(g):
	var batch := ["akm", "m416", "scarl", "g36c", "qbz95", "ace32", "beryl", "mutant"]
	var hh = g.get("hud")
	if hh != null and is_instance_valid(hh):
		hh.visible = false
	if g.world != null:
		g.world.loot_freeze_spin = true
	if g.world != null and g.world.get("near_trees") != null:
		for nt in g.world.near_trees:
			if nt != null and is_instance_valid(nt):
				nt.visible = false
	var best := Vector3.ZERO
	var bestg := 1e9
	for xi in 26:
		for zi in 26:
			var x := -39.0 + float(xi) * 3.0
			var z := -39.0 + float(zi) * 3.0
			var gx: float = absf(g.height_at(x + 2.0, z) - g.height_at(x - 2.0, z)) / 4.0
			var gz: float = absf(g.height_at(x, z + 2.0) - g.height_at(x, z - 2.0)) / 4.0
			var gr := maxf(gx, gz)
			if gr >= bestg:
				continue
			var p2 := Vector2(x, z)
			var clear := true
			for hs in g.house_spots:
				if Vector2(hs.x, hs.z).distance_to(p2) < 24.0:
					clear = false
					break
			if clear:
				for ts in g.world.tree_spots:
					if Vector2(ts.x, ts.z).distance_to(p2) < 16.0:
						clear = false
						break
			if clear:
				bestg = gr
				best = Vector3(x, g.height_at(x, z), z)
	print("GUNS_FLAT at=", best, " grad=", snappedf(bestg, 0.001))
	var f: Font = load("res://fonts/IBMPlexSansArabic-Bold.ttf")
	for i in batch.size():
		var row := int(i / 4)
		var col := i % 4
		var base := best + Vector3((float(col) - 1.5) * 2.2, 0.0, (float(row) - 0.5) * 2.6)
		base.y = best.y + 0.55
		g._add_loot(batch[i], base)
		var it = g.loot[g.loot.size() - 1]
		it["node"].position = Vector3(base.x, g.height_at(base.x, base.z) + 0.62, base.z)
		var lb := Label3D.new()
		lb.text = g.loot_title(batch[i])
		if f != null:
			lb.font = f
		lb.font_size = 72
		lb.pixel_size = 0.0045
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.outline_size = 18
		lb.outline_modulate = Color(0, 0, 0)
		lb.position = base + Vector3(0, 0.45, 0)
		g.add_child(lb)
	var cam := Camera3D.new()
	cam.fov = 55.0
	g.add_child(cam)
	cam.global_position = best + Vector3(0.0, 2.3, 6.0)
	cam.look_at(best + Vector3(0.0, 0.30, 0.0), Vector3.UP)
	cam.current = true
	for _i in 12:
		await get_tree().process_frame
	print("GUNS_SHOT placed=", batch.size())


func _short_name(kind: String) -> String:
	var t: String = g_ref.loot_title(kind) if g_ref != null else kind
	t = t.replace("ذخيرة ", "").replace("ذخيرة", "")
	t = t.replace("قنبلة 40mm", "قنبلة ٤٠").replace("قذيفة هاون", "هاون").replace("صاروخ إشارة", "إشارة")
	return t.strip_edges()


func _qguns_shot(g):
	var models := {
		"assaultrifle-1": "res://models/guns/Rifle.glb",
		"assaultrifle-2": "res://models/guns/AR_m4.glb",
		"assaultrifle-3": "res://guns_polyy/full/modern_tactical_carbine.glb",
		"assaultrifle-4": "res://guns_polyy/full/compact_submachine_gun.glb",
		"assaultrifle-5": "res://guns_polyy/full/belt_fed_light_machine_gun.glb",
		"assaultrifle2-1": "res://models/guns/AR_m4.glb",
		"assaultrifle2-2": "res://guns_polyy/full/compact_submachine_gun.glb",
		"assaultrifle2-3": "res://models/guns/Rifle.glb",
		"assaultrifle2-4": "res://guns_polyy/full/modern_tactical_carbine.glb",
		"bullpup-1": "res://models/guns/Rifle.glb",
		"bullpup-2": "res://models/guns/AR_m4.glb",
		"bullpup-3": "res://guns_polyy/full/modern_tactical_carbine.glb",
	}
	var hh = g.get("hud")
	if hh != null and is_instance_valid(hh):
		hh.visible = false
	if g.world != null:
		g.world.loot_freeze_spin = true
		if g.world.get("near_trees") != null:
			for nt in g.world.near_trees:
				if nt != null and is_instance_valid(nt):
					nt.visible = false
	var best := Vector3(36.0, g.height_at(36.0, -36.0), -36.0)
	var f: Font = load("res://fonts/IBMPlexSansArabic-Bold.ttf")
	var step := 1.7
	var keys: Array = models.keys()
	for i in keys.size():
		var row := int(i / 4)
		var col := i % 4
		var pos := best + Vector3((float(col) - 1.5) * step, 0.55, (float(row) - 1.0) * step)
		var m: ArrayMesh = g.world.merge_gun_mesh(String(models[keys[i]]))
		if m == null:
			print("QGUN fail ", keys[i])
			continue
		var ab := m.get_aabb()
		var longest: float = maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
		var sc := 1.25 / longest
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = 1
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.55, 0.55, 0.58)
		gm.metallic = 0.1
		gm.roughness = 0.5
		mmi.material_override = gm
		g.add_child(mmi)
		var b := Basis(Vector3.UP, 0.0).scaled(Vector3(sc, sc, sc))
		mm.set_instance_transform(0, Transform3D(b, pos + b * (-ab.get_center())))
		var lb := Label3D.new()
		lb.text = String(keys[i])
		if f != null:
			lb.font = f
		lb.font_size = 48
		lb.pixel_size = 0.0024
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.outline_size = 14
		lb.outline_modulate = Color(0, 0, 0)
		lb.position = pos + Vector3(0, 0.75, 0)
		g.add_child(lb)
	var cam := Camera3D.new()
	cam.fov = 50.0
	g.add_child(cam)
	cam.global_position = best + Vector3(0.0, 6.4, 4.6)
	cam.look_at(best + Vector3(0.0, 0.4, 0.0), Vector3.UP)
	cam.current = true
	for _i in 12:
		await get_tree().process_frame
	print("QGUNS placed=", keys.size())


func _items_shot(g):
	g_ref = g
	var batch := ["akm", "m416", "scarl", "g36c", "qbz95", "ace32", "beryl", "mutant",
		"ammo_556", "ammo_762", "ammo_9mm", "ammo_45", "ammo_12g", "ammo_300", "ammo_50",
		"ammo_40mm", "ammo_60mm", "ammo_arrow", "ammo_flare", "ammo_4570"]
	var hh = g.get("hud")
	if hh != null and is_instance_valid(hh):
		hh.visible = false
	if g.world != null:
		g.world.loot_freeze_spin = true
		if g.world.get("near_trees") != null:
			for nt in g.world.near_trees:
				if nt != null and is_instance_valid(nt):
					nt.visible = false
	var best := Vector3.ZERO
	var bestg := 1e9
	for xi in 26:
		for zi in 26:
			var x := -39.0 + float(xi) * 3.0
			var z := -39.0 + float(zi) * 3.0
			var gx: float = absf(g.height_at(x + 2.0, z) - g.height_at(x - 2.0, z)) / 4.0
			var gz: float = absf(g.height_at(x, z + 2.0) - g.height_at(x, z - 2.0)) / 4.0
			var gr := maxf(gx, gz)
			if gr >= bestg:
				continue
			var p2 := Vector2(x, z)
			var clear := true
			for hs in g.house_spots:
				if Vector2(hs.x, hs.z).distance_to(p2) < 26.0:
					clear = false
					break
			if clear:
				for ts in g.world.tree_spots:
					if Vector2(ts.x, ts.z).distance_to(p2) < 26.0:
						clear = false
						break
			if clear:
				bestg = gr
				best = Vector3(x, g.height_at(x, z), z)
	print("ITEMS_FLAT at=", best, " grad=", snappedf(bestg, 0.001))
	var f: Font = load("res://fonts/IBMPlexSansArabic-Bold.ttf")
	var step := 1.40
	for i in batch.size():
		var row := int(i / 4)
		var col := i % 4
		var base := best + Vector3((float(col) - 1.5) * step, 0.0, (float(row) - 2.0) * step)
		base.y = best.y + 0.55
		g._add_loot(batch[i], base)
		var it = g.loot[g.loot.size() - 1]
		it["node"].position = base
		var lb := Label3D.new()
		lb.text = _short_name(batch[i])
		if f != null:
			lb.font = f
		lb.font_size = 64
		lb.pixel_size = 0.0026
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.outline_size = 16
		lb.outline_modulate = Color(0, 0, 0)
		lb.position = base + Vector3(0, 0.62, 0.0)
		g.add_child(lb)
	var cam := Camera3D.new()
	cam.fov = 52.0
	g.add_child(cam)
	cam.global_position = best + Vector3(0.0, 7.1, 4.4)
	cam.look_at(best + Vector3(0.0, 0.15, 0.0), Vector3.UP)
	cam.current = true
	for _i in 12:
		await get_tree().process_frame
	print("ITEMS_SHOT placed=", batch.size())


func _flattest(g) -> Vector3:
	var best = g.world.tree_spots[0]
	var best_g = 99.0
	for p in g.world.tree_spots:
		var gx = abs(g.height_at(p.x + 2.0, p.z) - g.height_at(p.x - 2.0, p.z)) / 4.0
		var gz = abs(g.height_at(p.x, p.z + 2.0) - g.height_at(p.x, p.z - 2.0)) / 4.0
		var grad = max(gx, gz)
		if grad < best_g:
			best_g = grad
			best = p
	return best


func _scr_pos(hb, canvas_pos: Vector2) -> Vector2:
	# الحدث بيتبعت بإحداثيات النافذة، والمحرك بيكبّرها لإحداثيات الكانفس
	var vp = get_viewport().get_visible_rect().size
	var win = Vector2(DisplayServer.window_get_size())
	return canvas_pos * (win / vp)


func _touch(hb, idx: int, canvas_pos: Vector2, pressed: bool):
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.pressed = pressed
	ev.position = _scr_pos(hb, canvas_pos)
	Input.parse_input_event(ev)


func _drag(hb, idx: int, canvas_pos: Vector2):
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = _scr_pos(hb, canvas_pos)
	ev.relative = Vector2.ZERO
	Input.parse_input_event(ev)


# جولة كاملة بإيد واحدة: لمس حقيقي على نفس مسار الكود (عصا + نار + تصويب + نهاية)
func _round(g):
	var pl = g.player
	var hb = g.hud
	# 22-12: الجهاز هنا مش تاتش — بنخلي الهود يستقبل أحداث اللمس عشان الجولة تتلعب بإيد واحدة زي الموبايل
	hb.touch = true
	pl.air = "ground"
	pl.pitch = -0.06
	pl.global_position = Vector3(12, g.height_at(12, 18) + 1.0, 18)
	for _k in 8:
		await get_tree().process_frame
	var p0: Vector3 = pl.global_position
	var clips0: int = pl.clips[pl.weapon]
	# ١) عصا الحركة: لمس شمال تحت وسحب لقدام
	var sp := Vector2(300, 560)
	_touch(hb, 1, sp, true)
	await get_tree().process_frame
	for _i in 4:
		_drag(hb, 1, sp + Vector2(0, -90))
		await get_tree().process_frame
	var moved: float = Vector2(pl.global_position.x - p0.x, pl.global_position.z - p0.z).length()
	# ٢) زرار النار
	_touch(hb, 2, hb.size + Vector2(-158, -160), true)
	for _f in 3:
		await get_tree().process_frame
	_touch(hb, 2, hb.size + Vector2(-158, -160), false)
	await get_tree().process_frame
	var shots: int = clips0 - pl.clips[pl.weapon]
	# ٣) زرار التصويب
	var fov0: float = pl.cam.fov
	_touch(hb, 3, hb.size + Vector2(-308, -240), true)
	await get_tree().process_frame
	_touch(hb, 3, hb.size + Vector2(-308, -240), false)
	await get_tree().process_frame
	var fov1: float = pl.cam.fov
	# ٤) عصا الحركة برجوع
	_touch(hb, 1, sp, false)
	await get_tree().process_frame
	var d2: float = pl.move_input.length()
	print("ROUND moved_m=", snappedf(moved, 0.01), " shots=", shots, " ammo=", pl.clips[pl.weapon], "/", pl.reserve[pl.weapon],
		" fov=", snappedf(fov0, 0.1), "->", snappedf(fov1, 0.1), " stick_released=", snappedf(d2, 0.01), " alive=", not pl.dead)
	for _j in 2:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/round_play.png")
	print("ROUND play saved")
	g.player.kills = 3
	g.match_time = 137.0
	g._finish(true, 1)
	for _m in 18:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/round_end.png")
	print("ROUND end saved")


func _match_run():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ts="):
			Engine.time_scale = float(a.substr(5))
			print("TS set ", Engine.time_scale)
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(0, g.height_at(0, 0) + 1.0, 0)
	var t0 := Time.get_ticks_msec()
	var frames := 0
	var max_landed := 0
	var first_death := -1.0
	while not g.over and frames < 90000:
		await get_tree().process_frame
		frames += 1
		var landed := 0
		var dead := 0
		for f in g.fighters:
			if f.dead:
				dead += 1
			elif f.air == "ground":
				landed += 1
		max_landed = maxi(max_landed, landed)
		if dead > 0 and first_death < 0.0:
			first_death = g.match_time
		if frames % 900 == 0:
			print("MATCH t=", snappedf(g.match_time, 0.1), " alive=", g.alive_count(), " landed=", landed, " dead=", dead, " stage=", g.zone_stage)
	var dead_total := 0
	for f in g.fighters:
		if f.dead:
			dead_total += 1
	print("MATCH_END frames=", frames, " over=", g.over, " won=", g.won, " match_s=", snappedf(g.match_time, 0.1),
		" fighters=", g.fighters.size(), " landed_max=", max_landed, " dead=", dead_total,
		" first_death_s=", snappedf(first_death, 0.1), " player_alive=", not g.player.dead,
		" wall_ms=", Time.get_ticks_msec() - t0)
	get_tree().quit()


func _endshot_run():
	# 22-12: لقطة نهاية الماتش — بتفحص لوحة النهاية وسجل القتل مع بعض
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(0, g.height_at(0, 0) + 1.0, 0)
	Engine.time_scale = 8.0
	var frames := 0
	while not g.over and frames < 140:
		await get_tree().process_frame
		frames += 1
	Engine.time_scale = 1.0
	for _k in 12:
		await get_tree().process_frame
	print("ENDSHOT frames=", frames, " over=", g.over, " place=", g.place, " kills=", pl.kills, " alive=", g.alive_count(), " feed=", g.hud.feed.size() if g.hud != null else -1)
	get_viewport().get_texture().get_image().save_png("/workspace/shots/end1.png")
	print("ENDSHOT saved")
	get_tree().quit()


func _camcheck_run():
	# 22-12: فحص كاميرا الميل لفوق — هل جسم اللاعب بيتخفي لما الكاميرا تقرب؟
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(0, g.height_at(0, 0) + 1.0, 0)
	for _k in 14:
		await get_tree().process_frame
	var d0: float = cam.global_position.distance_to(pl.global_position + Vector3(0, 1.6, 0))
	pl.pitch = 0.95
	for _k in 20:
		await get_tree().process_frame
	cam = get_viewport().get_camera_3d()
	var d1: float = cam.global_position.distance_to(pl.global_position + Vector3(0, 1.6, 0))
	print("CAMCHECK gap_level=", snappedf(d0, 0.01), " gap_pitchup=", snappedf(d1, 0.01), " rig_visible=", pl.rig.visible, " blocked=", pl._cam_blocked_frames)
	print("CAMCHECK spring=", snappedf(pl.arm.spring_length, 0.01), " hit_len=", snappedf(pl.arm.get_hit_length(), 0.01), " mask=", pl.arm.collision_mask, " margin=", snappedf(pl.arm.margin, 0.01), " cam_pos=", pl.cam.global_position, " pl_pos=", pl.global_position)
	var space = get_viewport().world_3d.direct_space_state
	var from: Vector3 = pl.global_position + Vector3(0, 1.6, 0)
	var q = PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, 4.6))
	q.collision_mask = 1
	var hit: Dictionary = space.intersect_ray(q)
	print("CAMCHECK ray_hit=", (str(hit.get("collider").name) if hit.has("collider") else "none"), " at=", (snappedf(from.distance_to(hit["position"]), 0.01) if hit.has("position") else -1.0), " player_layer=", pl.collision_layer, " pl_name=", pl.name)
	get_viewport().get_texture().get_image().save_png("/workspace/shots/cam1.png")
	# الحالة الطبيعية: مكان مفتوح بعيد عن مباني — لازم الجسم يرجع يبان
	pl.pitch = -0.10
	pl.global_position = Vector3(64, g.height_at(64, 64) + 1.0, 64)
	for _k in 24:
		await get_tree().process_frame
	cam = get_viewport().get_camera_3d()
	var d2: float = cam.global_position.distance_to(pl.global_position + Vector3(0, 1.6, 0))
	print("CAMCHECK open_gap=", snappedf(d2, 0.01), " rig_visible=", pl.rig.visible, " hit_len=", snappedf(pl.arm.get_hit_length(), 0.01), " cam_blocked_frames=", pl._cam_blocked_frames)
	get_viewport().get_texture().get_image().save_png("/workspace/shots/cam_open.png")
	# حالة واقعية: اللاعب في العراء ووراه حيطة بيت على ٣ م — الكاميرا لازم تفضل على ناحيته
	if g.house_spots.size() > 0:
		var hs: Vector3 = g.house_spots[0]
		# ندوّر على مكان بره البيت بـ٢.٥ م بالظبط: نمشي بعيد وندور راي على البيت
		var stand: Vector3 = Vector3(hs.x, g.height_at(hs.x, hs.z - 3.5) + 1.0, hs.z - 3.5)
		for d in [12.0, 10.0, 8.0, 6.0, 5.0, 4.0, 3.0]:
			var cand := Vector3(hs.x, g.height_at(hs.x, hs.z - d) + 1.0, hs.z - d)
			var qq = PhysicsRayQueryParameters3D.create(cand + Vector3(0, 1.6, 0), cand + Vector3(0, 1.6, 0) + Vector3(0, 0, 10.0), 1, [pl.get_rid()])
			var hh: Dictionary = get_viewport().world_3d.direct_space_state.intersect_ray(qq)
			if hh.has("position"):
				var wd: float = cand.distance_to(hh["position"])
				if wd >= 2.2 and wd <= 3.2:
					stand = cand
					break
		var gy2: float = stand.y
		pl.global_position = Vector3(stand.x, gy2, stand.z)
		pl.yaw = 0.0
		pl.pitch = -0.05
		for _k in 26:
			await get_tree().process_frame
		cam = get_viewport().get_camera_3d()
		var d3: float = cam.global_position.distance_to(pl.global_position + Vector3(0, 1.6, 0))
		var q2 = PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, 1.6, 0), pl.global_position + Vector3(0, 1.6, 0) + Vector3(0, 0, 8.0), 1, [pl.get_rid()])
		var h2: Dictionary = get_viewport().world_3d.direct_space_state.intersect_ray(q2)
		# إيه اللي الذراع بتصطدم بيه؟ نحسب راي من نفس أصل الذراع
		var arm_org: Vector3 = pl.cam_follow.global_position + pl.arm.position
		var cf_back: Vector3 = pl.cam_follow.global_transform.basis.z.normalized()
		var q3 = PhysicsRayQueryParameters3D.create(arm_org, arm_org + cf_back * 6.0, 1, [pl.get_rid()])
		var h3: Dictionary = get_viewport().world_3d.direct_space_state.intersect_ray(q3)
		print("CAMCHECK arm_origin=", arm_org, " arm_hit=", (str(h3["collider"].name) if h3.has("collider") else "none"), " at=", (snappedf(arm_org.distance_to(h3["position"]), 0.01) if h3.has("position") else -1.0))
		print("CAMCHECK player_screen=", pl.cam.unproject_position(pl.global_position + Vector3(0, 1.2, 0)), " viewport=", get_viewport().get_visible_rect().size, " pitch=", snappedf(pl.pitch, 0.001), " arm_rotx=", snappedf(pl.arm.rotation.x, 0.001), " arm_y=", snappedf(pl.arm.position.y, 0.01))
		print("CAMCHECK houses=", g.house_spots.size(), " spot=", hs, " wall_behind=", (snappedf(pl.global_position.distance_to(h2["position"]), 0.01) if h2.has("position") else -1.0), " cam_gap=", snappedf(d3, 0.01), " hit_len=", snappedf(pl.arm.get_hit_length(), 0.01), " rig_visible=", pl.rig.visible)
		get_viewport().get_texture().get_image().save_png("/workspace/shots/cam_wall.png")
	print("CAMCHECK saved")
	get_tree().quit()


func _deadmsg_run():
	# 22-12: فحص لوحة رسالة «بتتفرج» بعد الموت
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	# 22-12: (0,0) جوه مبنى — نفس غلطة الهارنس اللي كانت في _camcheck_run.
	# بنحط اللاعب في مكان مفتوح (٦٤,٦٤) زي مشهد المساحة المفتوحة.
	pl.global_position = Vector3(64, g.height_at(64, 64) + 1.0, 64)
	for _k in 12:
		await get_tree().process_frame
	pl.dead = true
	for _k in 18:
		await get_tree().process_frame
	print("DEADMSG dead=", pl.dead, " over=", g.over)
	var cg: float = pl.cam.global_position.distance_to(pl.global_position + Vector3(0, 1.5, 0))
	print("DEADMSG cam_gap=", snappedf(cg, 0.01), " spring=", snappedf(pl.arm.spring_length, 0.01), " hit_len=", snappedf(pl.arm.get_hit_length(), 0.01), " rig_visible=", pl.rig.visible, " blocked=", pl._cam_blocked_frames)
	# 22-12: هل الـHUD متعمول instantiate أكتر من مرة؟ (ده اللي بيعمل الشبح)
	var huds: Array = []
	var canvases: Array = []
	for nd in get_tree().get_root().find_children("*", "", true, false):
		var sc = nd.get_script()
		if sc != null and String(sc.resource_path).ends_with("hud.gd"):
			huds.append(nd.get_path())
		if nd is CanvasLayer:
			canvases.append(nd.get_path())
	print("HUDCOUNT hud_nodes=", huds.size(), " paths=", huds, " canvas_layers=", canvases.size(), " cl=", canvases)
	print("HUDCOUNT game_hud=", (g.hud.get_path() if g.hud != null else "null"), " hud_in_tree=", (g.hud.is_inside_tree() if g.hud != null else false), " hud_size=", (g.hud.size if g.hud != null else Vector2.ZERO))
	get_viewport().get_texture().get_image().save_png("/workspace/shots/dead1.png")
	print("DEADMSG saved")
	get_tree().quit()


func _motionshot_run():
	# 22-12: لقطة حركة من الماتش الحقيقي — بوت واقف على الأرض وبيجري، كاميرا عليه
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(0, g.height_at(0, 0) + 1.0, 0)
	Engine.time_scale = 5.0
	var frames := 0
	while frames < 74 and not g.over:
		await get_tree().process_frame
		frames += 1
	var target = null
	var bd := 1e9
	for f in g.fighters:
		if f == pl or f.dead:
			continue
		if f.air != "ground":
			continue
		var dd: float = f.global_position.distance_to(pl.global_position)
		if dd < bd:
			bd = dd
			target = f
	if target == null:
		print("MOTION_SHOT no_ground_bot frames=", frames, " fallback=nearest")
		var bd2 := 1e9
		for f0 in g.fighters:
			if f0 == pl or f0.dead:
				continue
			var d0: float = f0.global_position.distance_to(pl.global_position)
			if d0 < bd2:
				bd2 = d0
				target = f0
		if target == null:
			get_tree().quit()
			return
	var bp: Vector3 = target.global_position
	var dirv: Vector3 = bp - pl.global_position
	dirv.y = 0.0
	if dirv.length() < 0.5:
		dirv = Vector3(0, 0, 1)
	dirv = dirv.normalized()
	pl.global_position = bp - dirv * 5.0
	pl.global_position.y = g.height_at(pl.global_position.x, pl.global_position.z) + 0.2
	pl.yaw = atan2(-dirv.x, -dirv.z)
	pl.pitch = -0.10
	pl.air = "ground"
	for _k in 12:
		await get_tree().process_frame
	# تصويب بالقياس: نحرّك الميل لحد ما البوت يقع وسط الكادر
	var camv = get_viewport().get_camera_3d()
	var sp := Vector2(-1, -1)
	for _it in 3:
		camv = get_viewport().get_camera_3d()
		if camv == null:
			break
		sp = camv.unproject_position(target.global_position + Vector3(0, 1.0, 0))
		if absf(sp.y - 210.0) < 22.0 and absf(sp.x - 422.0) < 120.0:
			break
		pl.yaw -= (sp.x - 422.0) * 0.0009
		pl.pitch -= (sp.y - 210.0) * 0.0012
		for _k2 in 3:
			await get_tree().process_frame
	print("MOTION_AIM bot_screen=", sp, " on_screen=", (sp.x > 0.0 and sp.x < 844.0 and sp.y > 0.0 and sp.y < 390.0), " cam_dist=", snappedf(camv.global_position.distance_to(target.global_position), 0.1) if camv != null else -1.0)
	# قياس الحركة على الأرض
	var snap: Array = []
	for f in g.fighters:
		snap.append(f.global_position)
	var tpos0: Vector3 = target.global_position
	for _k in 12:
		await get_tree().process_frame
	var moved := 0
	var maxd := 0.0
	var grounded := 0
	for i in g.fighters.size():
		var f2 = g.fighters[i]
		if f2.dead:
			continue
		if f2.air == "ground":
			grounded += 1
		var d2: float = f2.global_position.distance_to(snap[i])
		if d2 > 0.4:
			moved += 1
		maxd = maxf(maxd, d2)
	print("MOTION_SHOT fighters=", g.fighters.size(), " grounded=", grounded, " moved_gt_0.4m=", moved, " max_delta_m=", snappedf(maxd, 0.01), " window_frames=18")
	print("MOTION_TARGET moved_m=", snappedf(tpos0.distance_to(target.global_position), 0.01), " speed=", snappedf(Vector2(target.velocity.x, target.velocity.z).length(), 0.01), " air=", target.air)
	var r3 = target.rig
	if r3 != null:
		var aps: Array = r3.find_children("*", "AnimationPlayer", true, false)
		print("MOTION_RIG aps=", aps.size())
		for a4 in aps:
			print("MOTION_AP name=", a4.name, " clip=", a4.current_animation, " assigned=", a4.assigned_animation, " playing=", a4.is_playing(), " pos=", snappedf(a4.current_animation_position, 0.01), " n=", a4.get_animation_list().size())
		var sks: Array = r3.find_children("*", "Skeleton3D", true, false)
		print("MOTION_SKEL count=", sks.size())
	get_viewport().get_texture().get_image().save_png("/workspace/shots/motion1.png")
	print("MOTION_SHOT saved")
	get_tree().quit()


func _perf_run():
	var ti := Time.get_ticks_usec()
	for _z in 60:
		await get_tree().process_frame
	print("PERF_IDLE frame_ms=", snappedf(float(Time.get_ticks_usec() - ti) / 60.0 / 1000.0, 0.01))
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(0, g.height_at(0, 0) + 1.0, 0)
	for f in g.fighters:
		if f == pl:
			continue
		f.air = "ground"
		f.global_position = Vector3(f.global_position.x, g.height_at(f.global_position.x, f.global_position.z) + 0.5, f.global_position.z)
	for _k in 10:
		await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--phys10"):
		Engine.physics_ticks_per_second = 10
		Engine.max_physics_steps_per_frame = 1
		print("PHYS_10 set")
	if OS.get_cmdline_user_args().has("--physcap"):
		Engine.max_physics_steps_per_frame = 1
		print("PHYS_CAP set to 1")
	BotScript.perf_us = 0
	BotScript.perf_frames = 0
	PlayerScript.perf_us = 0
	PlayerScript.perf_calls = 0
	PlayerScript.perf_cam_us = 0
	PlayerScript.perf_move_us = 0
	PlayerScript.perf_grass_us = 0
	MainScript.perf_us = 0
	WorldScript.perf_us = 0
	WorldScript.perf_loot_us = 0
	RigScript.perf_us = 0
	RigScript.perf_frames = 0
	var n := 60
	var t0 := Time.get_ticks_usec()
	for _m in n:
		await get_tree().process_frame
	var total := Time.get_ticks_usec() - t0
	var frame_ms := float(total) / float(n) / 1000.0
	var ai_ms := float(BotScript.perf_us) / float(max(1, n)) / 1000.0
	var ik_ms := float(RigScript.perf_us) / float(max(1, n)) / 1000.0
	var main_ms := float(MainScript.perf_us) / float(max(1, n)) / 1000.0
	var world_ms := float(WorldScript.perf_us) / float(max(1, n)) / 1000.0
	var loot_ms := float(WorldScript.perf_loot_us) / float(max(1, n)) / 1000.0
	var phys_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	print("PERF bots=", g.fighters.size() - 1, " frame_ms=", snappedf(frame_ms, 0.01),
		" ai_ms=", snappedf(ai_ms, 0.01), " ik_ms=", snappedf(ik_ms, 0.01),
		" main_ms=", snappedf(main_ms, 0.01), " player_ms=", snappedf(float(PlayerScript.perf_us) / float(max(1, n)) / 1000.0, 0.01), " player_calls=", snappedf(float(PlayerScript.perf_calls) / float(max(1, n)), 0.01), " cam_ms=", snappedf(float(PlayerScript.perf_cam_us) / float(max(1, n)) / 1000.0, 0.01), " move_ms=", snappedf(float(PlayerScript.perf_move_us) / float(max(1, n)) / 1000.0, 0.01), " grass_ms=", snappedf(float(PlayerScript.perf_grass_us) / float(max(1, n)) / 1000.0, 0.01), " world_ms=", snappedf(world_ms, 0.01), " loot_ms=", snappedf(loot_ms, 0.01), " physics_ms=", snappedf(phys_ms, 0.01),
		" engine_process_ms=", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01), " other_ms=", snappedf(maxf(0.0, frame_ms - ai_ms - ik_ms), 0.01),
		" ai_per_bot_ms=", snappedf(ai_ms / float(max(1, g.fighters.size() - 1)), 0.01))
	g.world.visible = false
	g.world.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	var t1 := Time.get_ticks_usec()
	for _w in 40:
		await get_tree().process_frame
	print("PERF_BISECT world_off frame_ms=", snappedf(float(Time.get_ticks_usec() - t1) / 40.0 / 1000.0, 0.01))
	g.world.visible = true
	g.world.process_mode = Node.PROCESS_MODE_INHERIT
	for f2 in g.fighters:
		f2.visible = false
		f2.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	var t2 := Time.get_ticks_usec()
	for _w2 in 40:
		await get_tree().process_frame
	print("PERF_BISECT fighters_off frame_ms=", snappedf(float(Time.get_ticks_usec() - t2) / 40.0 / 1000.0, 0.01))
	for f3 in g.fighters:
		f3.visible = true
		f3.process_mode = Node.PROCESS_MODE_INHERIT
	await get_tree().process_frame
	var t3 := Time.get_ticks_usec()
	for _w3 in 40:
		await get_tree().process_frame
	print("PERF_BISECT all_on frame_ms=", snappedf(float(Time.get_ticks_usec() - t3) / 40.0 / 1000.0, 0.01))
	g.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	var t4 := Time.get_ticks_usec()
	for _w4 in 40:
		await get_tree().process_frame
	print("PERF_BISECT main_off frame_ms=", snappedf(float(Time.get_ticks_usec() - t4) / 40.0 / 1000.0, 0.01))
	print("PHYS_SETTINGS ticks_per_s=", Engine.physics_ticks_per_second, " max_steps=", Engine.max_physics_steps_per_frame)
	print("COUNTS nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		" objects=", Performance.get_monitor(Performance.OBJECT_COUNT),
		" resources=", Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		" render_objs=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		" phys3d_active=", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		" phys3d_pairs=", Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
		" draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()


func _curve_run():
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	g.player.air = "ground"
	g.player.global_position = Vector3(0, g.height_at(0, 0) + 1.0, 0)
	for f in g.fighters:
		if f == g.player:
			continue
		f.air = "ground"
		f.global_position = Vector3(f.global_position.x, g.height_at(f.global_position.x, f.global_position.z) + 0.5, f.global_position.z)
	for _k in 20:
		await get_tree().process_frame
	var noshoot := OS.get_cmdline_user_args().has("--noshoot")
	for s in 12:
		var t0 := Time.get_ticks_usec()
		for _m in 30:
			if noshoot:
				for f2 in g.fighters:
					if f2 != g.player:
						f2.reaction = 999.0
			await get_tree().process_frame
		print("CURVE t=", snappedf(g.match_time, 1.0),
			" frame_ms=", snappedf(float(Time.get_ticks_usec() - t0) / 30.0 / 1000.0, 0.01),
			" nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			" orphans=", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			" objects=", Performance.get_monitor(Performance.OBJECT_COUNT),
			" mem_mb=", snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1))
	get_tree().quit()


func _measure(n: int) -> float:
	var t0 := Time.get_ticks_usec()
	for _m in n:
		await get_tree().process_frame
	return float(Time.get_ticks_usec() - t0) / float(n) / 1000.0


func _bisect_run():
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(0, g.height_at(0, 0) + 1.0, 0)
	for f in g.fighters:
		if f == pl:
			continue
		f.air = "ground"
		f.global_position = Vector3(f.global_position.x, g.height_at(f.global_position.x, f.global_position.z) + 0.5, f.global_position.z)
	var mN := 30
	if DisplayServer.get_name() != "headless":
		mN = 3
	for _k in 20:
		await get_tree().process_frame
	print("BISECT display=", DisplayServer.get_name(), " n=", mN)
	print("BISECT base frame_ms=", snappedf(await _measure(mN), 0.01))
	if g.env_node != null:
		g.env_node.visible = false
		g.env_node.process_mode = Node.PROCESS_MODE_DISABLED
	print("BISECT env_off frame_ms=", snappedf(await _measure(mN), 0.01))
	var tb = g.world.get_node_or_null("TerrainBody")
	if tb != null:
		var ncs := 0
		for c in tb.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = true
				ncs += 1
		print("BISECT terrain_collision_off shapes=", ncs, " frame_ms=", snappedf(await _measure(mN), 0.01))
	if pl.rig != null:
		pl.rig.process_mode = Node.PROCESS_MODE_DISABLED
		pl.rig.visible = false
	print("BISECT player_rig_off frame_ms=", snappedf(await _measure(mN), 0.01))
	g.world.visible = false
	g.world.process_mode = Node.PROCESS_MODE_DISABLED
	print("BISECT world_off frame_ms=", snappedf(await _measure(mN), 0.01))
	for f4 in g.fighters:
		f4.process_mode = Node.PROCESS_MODE_DISABLED
		f4.visible = false
	for f9 in g.fighters:
		print("BISECT state name=", f9.name, " proc=", f9.is_processing(), " phys=", f9.is_physics_processing(), " mode=", f9.process_mode, " children=", f9.get_child_count())
	for fa in g.fighters:
		fa.set_physics_process(false)
		fa.set_process(false)
	await get_tree().process_frame
	print("BISECT physproc_off frame_ms=", snappedf(await _measure(mN), 0.01))
	print("BISECT phys_flag_after=", g.player.is_physics_processing())
	print("BISECT fighters_off frame_ms=", snappedf(await _measure(mN), 0.01))
	if g.player.cam != null:
		g.player.cam.current = false
		g.player.cam.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("BISECT cam_freed frame_ms=", snappedf(await _measure(mN), 0.01))
	if g.player.arm != null:
		g.player.arm.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("BISECT arm_freed frame_ms=", snappedf(await _measure(mN), 0.01))
	var nm := 0
	for f8 in g.fighters:
		for m8 in f8.find_children("*", "MeshInstance3D", true, false):
			(m8 as MeshInstance3D).queue_free()
			nm += 1
		for s8 in f8.find_children("*", "Skeleton3D", true, false):
			(s8 as Skeleton3D).queue_free()
		for a8 in f8.find_children("*", "AnimationPlayer", true, false):
			(a8 as AnimationPlayer).queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("BISECT meshes_freed n=", nm, " frame_ms=", snappedf(await _measure(mN), 0.01))
	var shapes_n := 0
	for f7 in g.fighters:
		for c7 in f7.find_children("*", "CollisionShape3D", true, false):
			(c7 as CollisionShape3D).queue_free()
			shapes_n += 1
	await get_tree().process_frame
	await get_tree().process_frame
	print("BISECT shape_freed n=", shapes_n, " frame_ms=", snappedf(await _measure(mN), 0.01))
	for f6 in g.fighters:
		if f6.rig != null:
			f6.rig.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("BISECT rig_freed frame_ms=", snappedf(await _measure(mN), 0.01))
	g.world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("BISECT world_freed frame_ms=", snappedf(await _measure(mN), 0.01))
	for f5 in g.fighters:
		f5.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("BISECT fighters_freed frame_ms=", snappedf(await _measure(mN), 0.01))
	var probe := CharacterBody3D.new()
	var pcs := CollisionShape3D.new()
	pcs.shape = CapsuleShape3D.new()
	probe.add_child(pcs)
	g.add_child(probe)
	await get_tree().process_frame
	print("BISECT bare_body frame_ms=", snappedf(await _measure(mN), 0.01))
	probe.queue_free()
	await get_tree().process_frame
	print("BISECT bare_freed frame_ms=", snappedf(await _measure(mN), 0.01))
	for kc in g.player.get_children():
		print("BISECT kids_of_player name=", kc.name, " class=", kc.get_class(), " mode=", kc.process_mode)
	await get_tree().process_frame
	await get_tree().process_frame
	print("BISECT nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " objects=", Performance.get_monitor(Performance.OBJECT_COUNT))
	get_tree().quit()


func _mmtest():
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	g.player.air = "ground"
	g.player.global_position = Vector3(0, g.height_at(0, 0) + 1.0, 0)
	for f in g.fighters:
		if f == g.player:
			continue
		f.air = "ground"
		f.global_position = Vector3(f.global_position.x, g.height_at(f.global_position.x, f.global_position.z) + 0.5, f.global_position.z)
	for _k in 25:
		await get_tree().process_frame
	print("MM base frame_ms=", snappedf(await _measure(20), 0.01))
	get_tree().paused = true
	await get_tree().process_frame
	print("MM paused frame_ms=", snappedf(await _measure(20), 0.01))
	get_tree().paused = false
	await get_tree().process_frame
	print("MM unpaused frame_ms=", snappedf(await _measure(20), 0.01))
	var mms = g.world.find_children("*", "MultiMeshInstance3D", true, false)
	for an in get_tree().root.get_children():
		if an.name in ["Perf", "DemoShadow", "Net"]:
			an.set_process(false)
			an.set_physics_process(false)
	print("MM autoloads_off frame_ms=", snappedf(await _measure(20), 0.01))
	print("MM count=", mms.size())
	var total_inst := 0
	for n in mms:
		var mi := n as MultiMeshInstance3D
		if mi.multimesh != null:
			total_inst += mi.multimesh.instance_count
	print("MM instances=", total_inst)
	for n in mms:
		(n as MultiMeshInstance3D).visible = false
	print("MM hidden frame_ms=", snappedf(await _measure(20), 0.01))
	for n in mms:
		(n as MultiMeshInstance3D).multimesh = null
	print("MM nulled frame_ms=", snappedf(await _measure(20), 0.01))
	get_tree().quit()


func _full_run():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ts="):
			Engine.time_scale = float(a.substr(5))
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(0, g.height_at(0, 0) + 1.0, 0)
	var frames := 0
	var worst := 0.0
	var t_prev := Time.get_ticks_usec()
	while not g.over and g.alive_count() > 1 and frames < 40000:
		pl.hp = 9999.0
		pl.armor = 9999.0
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, float(now - t_prev) / 1000.0)
		t_prev = now
		frames += 1
		if frames % 300 == 0:
			print("FULL t=", snappedf(g.match_time, 0.1), " alive=", g.alive_count(), " dead=", g.fighters.size() - g.alive_count(), " worst_ms=", snappedf(worst, 0.1))
	var dead_total := 0
	var landed := 0
	for f in g.fighters:
		if f.dead:
			dead_total += 1
		elif f.air == "ground":
			landed += 1
	print("FULL_END frames=", frames, " over=", g.over, " match_s=", snappedf(g.match_time, 0.1),
		" fighters=", g.fighters.size(), " dead=", dead_total, " alive=", g.alive_count(),
		" landed=", landed, " worst_frame_ms=", snappedf(worst, 0.1), " zone_stage=", g.zone_stage)
	get_tree().quit()



# 22-12 (طلب main ٥:٢٩): تدقيق «بيد واحدة» — مسافة كل كنترول من ركن التحكم + أقل مقاس للضغط
func _ui_audit(root: Node, tag: String) -> void:
	var vs := get_viewport().get_visible_rect().size
	var corner := Vector2(vs.x, vs.y)
	var lim: float = 0.40 * vs.x
	var n := 0
	var out_arc := 0
	var small := 0
	for nd in root.find_children("*", "Control", true, false):
		var c := nd as Control
		if c == null or not c.visible:
			continue
		var r := c.get_global_rect()
		if r.size.x < 4.0 or r.size.y < 4.0:
			continue
		var ctr := r.position + r.size * 0.5
		var d := ctr.distance_to(corner)
		var inside := d <= lim
		var big := r.size.x >= 44.0 and r.size.y >= 44.0
		if not inside:
			out_arc += 1
		if not big:
			small += 1
		print("UIAUDIT ", tag, " node=", c.name, " rect=", r.position, " size=", r.size, " d_corner=", snappedf(d, 1), " inside_thumb=", inside, " ge44=", big)
		n += 1
	print("UIAUDIT ", tag, " total=", n, " outside_thumb_arc=", out_arc, " under44=", small, " arc_limit=", snappedf(lim, 1), " viewport=", vs)

func _run():
	if OS.get_cmdline_user_args().has("--litab"):
		await _litab()
		return
	if OS.get_cmdline_user_args().has("--menu"):
		# 22-12: قياس زمن كل كادر في مشهد القائمة
		print("MENU_BEGIN t=", Time.get_ticks_msec())
		for i in 4:
			await get_tree().process_frame
			print("MENUFRAME ", i, " t=", Time.get_ticks_msec())
		if OS.get_cmdline_user_args().has("--uiaudit"):
			get_window().size = Vector2i(844, 390)
			for _rz in 3:
				await get_tree().process_frame
			print("UIAUDIT viewport_after_resize=", get_viewport().get_visible_rect().size, " window=", get_window().size)
			_ui_audit(get_tree().current_scene, "menu")
		get_viewport().get_texture().get_image().save_png("/workspace/shots/menu.png")
		print("MENU saved")
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--arfont"):
		await _ar_font_test()
		return
	if OS.get_cmdline_user_args().has("--mmtest"):
		await _mmtest()
		return
	if OS.get_cmdline_user_args().has("--bisect"):
		await _bisect_run()
		return
	if OS.get_cmdline_user_args().has("--curve"):
		await _curve_run()
		return
	if OS.get_cmdline_user_args().has("--perf"):
		await _perf_run()
		return
	if OS.get_cmdline_user_args().has("--full"):
		await _full_run()
		return
	if OS.get_cmdline_user_args().has("--endshot"):
		await _endshot_run()
		return
	if OS.get_cmdline_user_args().has("--street"):
		await _street_run()
		return
	if OS.get_cmdline_user_args().has("--stages"):
		await _stages_run()
		return
	if OS.get_cmdline_user_args().has("--assetdemo"):
		await _assetdemo_run()
	if OS.get_cmdline_user_args().has("--camcheck"):
		await _camcheck_run()
		return
	if OS.get_cmdline_user_args().has("--deadmsg"):
		await _deadmsg_run()
		return
	if OS.get_cmdline_user_args().has("--motionshot"):
		await _motionshot_run()
		return
	if OS.get_cmdline_user_args().has("--match"):
		await _match_run()
		return
	if OS.get_cmdline_user_args().has("--fpshot"):
		await _fpshot_run()
	if OS.get_cmdline_user_args().has("--guncheck"):
		await _guncheck_run()
		return
	if OS.get_cmdline_user_args().has("--human"):
		await _human_run()
		return
	if OS.get_cmdline_user_args().has("--blocky"):
		await _blocky_run()
		return
	if OS.get_cmdline_user_args().has("--roundonly"):
		var gr = Net.game
		if gr == null:
			Net.start_match()
			for _w in 8:
				await get_tree().process_frame
			gr = Net.game
		await _round(gr)
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--rigtest"):
		await _rigtest_run()
		return
	if OS.get_cmdline_user_args().has("--ual"):
		await _ual_run()
		return
	if OS.get_cmdline_user_args().has("--netcfg"):
		await _netcfg_run()
		return
	if OS.get_cmdline_user_args().has("--settings"):
		await _settings_run()
		return
	if OS.get_cmdline_user_args().has("--car"):
		await _car_run()
		return
	if OS.get_cmdline_user_args().has("--nade"):
		await _nade_run()
		return
	if OS.get_cmdline_user_args().has("--killfeed"):
		await _killfeed_run()
		return
	if OS.get_cmdline_user_args().has("--zone"):
		await _zone_run()
		return
	if OS.get_cmdline_user_args().has("--chute"):
		await _chute_run()
		return
	if OS.get_cmdline_user_args().has("--heal"):
		await _heal_run()
		return
	if OS.get_cmdline_user_args().has("--scope"):
		await _scope_run()
		return
	if OS.get_cmdline_user_args().has("--bag"):
		await _bag_run()
		return
	if OS.get_cmdline_user_args().has("--armor"):
		await _armor_run()
		return
	if OS.get_cmdline_user_args().has("--housewatch"):
		await _housewatch_run()
		return
	if OS.get_cmdline_user_args().has("--skywatch"):
		await _skywatch_run()
		return
	if OS.get_cmdline_user_args().has("--hud"):
		await _hud_shot()
		return
	if OS.get_cmdline_user_args().has("--gunsil"):
		await _gun_sil()
		return
	if OS.get_cmdline_user_args().has("--sil"):
		await _sil()
		return
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var args = OS.get_cmdline_user_args()
	var spot = SPOT
	if not args.has("--fixed"):
		spot = _flattest(g)

	if args.has("--ortho"):
		g.env_node.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	if args.has("--no-zone"):
		g.zone_wall.visible = false
	var base = Vector3(spot.x, g.height_at(spot.x, spot.z), spot.z)
	var pp = g.player
	pp.air = "ground"
	pp.global_position = base + Vector3(7.0, 0, 9.0)
	pp.velocity = Vector3.ZERO
	pp.yaw = atan2(-(base.x - pp.global_position.x), -(base.z - pp.global_position.z))
	pp.pitch = -0.30
	await get_tree().process_frame
	cam = pp.cam
	cam.current = true
	if args.has("--front"):
		var c3 = Camera3D.new()
		g.add_child(c3)
		var b3: Basis = pp.global_transform.basis
		c3.global_position = pp.global_position - b3.z * 3.2 + Vector3(0, 1.25, 0)
		c3.look_at(pp.global_position + Vector3(0, 1.05, 0), Vector3.UP)
		c3.fov = 45.0
		c3.cull_mask = 0xFFFFF & ~(1 << 19)
		c3.current = true
		cam = c3
	if args.has("--house"):
		var bp = g.house_spots[0]
		var bdd := 1e9
		for s3 in g.house_spots:
			var dd := Vector2(s3.x - SPOT.x, s3.z - SPOT.z).length()
			if dd < bdd:
				bdd = dd
				bp = s3
		spot = bp
	if OS.get_cmdline_user_args().has("--hidestd"):
		var hid := 0
		for nd7 in get_tree().current_scene.find_children("*", "MeshInstance3D", true, false):
			var mi7 := nd7 as MeshInstance3D
			if mi7.material_override is StandardMaterial3D and mi7.mesh != null:
				var ab7: AABB = mi7.global_transform * mi7.get_aabb()
				if false:
					mi7.visible = false
					hid += 1
		print("HIDESTD hidden=", hid)
	if OS.get_cmdline_user_args().has("--terrmag"):
		for nd6 in get_tree().current_scene.find_children("*", "MeshInstance3D", true, false):
			var mi6 := nd6 as MeshInstance3D
			if mi6.material_override is ShaderMaterial:
				(mi6.material_override as ShaderMaterial).set_shader_parameter("debug_mag", 1.0)
		print("TERRMAG on")
	if OS.get_cmdline_user_args().has("--skytest"):
		var e3 = g.env_node.world_env.environment
		e3.background_mode = Environment.BG_COLOR
		e3.background_color = Color(1.0, 0.0, 1.0)
		e3.sky = null
		print("SKYTEST magenta background")
	if OS.get_cmdline_user_args().has("--listbig"):
		for nd in get_tree().current_scene.find_children("*", "MeshInstance3D", true, false):
			var mi4 := nd as MeshInstance3D
			if mi4.mesh == null:
				continue
			var ab4: AABB = mi4.global_transform * mi4.get_aabb()
			if ab4.size.x > 18.0 or ab4.size.z > 18.0:
				var mat4 = mi4.material_override
				var mtxt := "none"
				if mat4 is StandardMaterial3D:
					var tx = (mat4 as StandardMaterial3D).albedo_texture
					var tp: String = tx.resource_path if tx != null else "NULL"
					mtxt = "std alb=" + str((mat4 as StandardMaterial3D).albedo_color) + " tex=" + tp
				elif mat4 is ShaderMaterial:
					mtxt = "shader " + str((mat4 as ShaderMaterial).shader.resource_path)
				var vc := 0
				if mi4.mesh.get_surface_count() > 0:
					vc = mi4.mesh.surface_get_array_len(0)
				print("BIGMESH ", mi4.get_path(), " name=", mi4.name, " size=", ab4.size, " y=%.1f" % ab4.position.y, " verts=", vc, " parent=", mi4.get_parent().name, " mat=", mtxt)
	if OS.get_cmdline_user_args().has("--nofar") or OS.get_cmdline_user_args().has("--nonear"):
		var far_on := OS.get_cmdline_user_args().has("--nofar")
		var cnt4 := 0
		for nd2 in get_tree().current_scene.find_children("*", "MeshInstance3D", true, false):
			var mi5 := nd2 as MeshInstance3D
			if mi5.visibility_range_begin > 1.0 and far_on:
				mi5.visible = false
				cnt4 += 1
			elif mi5.visibility_range_begin < 1.0 and mi5.visibility_range_end > 1.0 and not far_on:
				mi5.visible = false
				cnt4 += 1
		print("LODHIDE count=", cnt4, " far_hidden=", far_on)
	if OS.get_cmdline_user_args().has("--sfxcheck"):
		var tot := 0
		for k in ["shot", "reload", "step", "land", "explosion", "hit"]:
			var c := Sfx.count(k)
			tot += c
			print("SFX_KIND ", k, " streams=", c)
			Sfx.play(k, Vector3.ZERO, -6.0)
		print("SFX_TOTAL streams=", tot)
		for k in Sfx.FILES.keys():
			for pth in Sfx.FILES[k]:
				var st = load(pth)
				var fl := FileAccess.open(pth, FileAccess.READ)
				var sz: int = fl.get_length() if fl != null else -1
				if fl != null:
					fl.close()
				var ln: float = st.get_length() if st != null else -1.0
				print("SFX_FILE %s bytes=%d len_s=%.2f" % [pth.get_file(), sz, ln])
		print("SFX_PLAYED ", Sfx.played_total())
		print("SFX_LOOPS ", Sfx.loops_state())
	if OS.get_cmdline_user_args().has("--grenade2"):
		var p0 = g.player
		var hp0: float = p0.hp
		var at2: Vector3 = p0.global_position + Vector3(2.0, 0.0, 0.0)
		print("GRENADE_TEST hp_before=%.1f dist=2.0" % hp0)
		g._detonate(at2)
		await get_tree().process_frame
		print("GRENADE_TEST hp_after=%.1f taken=%.1f" % [p0.hp, hp0 - p0.hp])
		for dd in [0.0, 1.5, 3.0, 4.5, 6.0, 6.5]:
			var dm: float = lerpf(g.GRENADE_DMG_CENTER, g.GRENADE_DMG_EDGE, clampf(dd / g.GRENADE_RADIUS, 0.0, 1.0)) if dd <= g.GRENADE_RADIUS else 0.0
			print("GRENADE_CURVE d=%.1f dmg=%.1f" % [dd, dm])
	if OS.get_cmdline_user_args().has("--grenade"):
		g.throw_grenade(g.player)
		print("GRENADE_THROWN fuse=%.1f radius=%.1f" % [g.GRENADE_FUSE, g.GRENADE_RADIUS])
		for i in 110:
			await get_tree().process_frame
		print("GRENADE_DONE left=", g.grenades.size())
	if args.has("--housecam"):
		var hb = g.house_spots[0]
		var hbd := 1e9
		for s4 in g.house_spots:
			var d4 := Vector2(s4.x - SPOT.x, s4.z - SPOT.z).length()
			if d4 < hbd:
				hbd = d4
				hb = s4
		var hh2: float = g.height_at(hb.x, hb.z)
		var out := Vector2(hb.x, hb.z).normalized()
		if out.length() < 0.1:
			out = Vector2(1, 0)
		var c5 := Camera3D.new()
		g.add_child(c5)
		c5.global_position = Vector3(hb.x + out.x * 13.0, hh2 + 4.2, hb.z + out.y * 13.0)
		c5.look_at(Vector3(hb.x, hh2 + 2.0, hb.z), Vector3.UP)
		c5.fov = 62.0
		c5.cull_mask = 0xFFFFF & ~(1 << 19)
		c5.current = true
		cam = c5
		print("HOUSECAM at ", c5.global_position, " target ", hb)
	if args.has("--village"):
		var vb = g.house_spots[0]
		var vbd := 1e9
		for s6 in g.house_spots:
			var d6 := Vector2(s6.x - SPOT.x, s6.z - SPOT.z).length()
			if d6 < vbd:
				vbd = d6
				vb = s6
		var vh: float = g.height_at(vb.x, vb.z)
		var c6 := Camera3D.new()
		g.add_child(c6)
		c6.global_position = Vector3(vb.x + 26.0, vh + 22.0, vb.z + 26.0)
		c6.look_at(Vector3(vb.x, vh + 1.0, vb.z), Vector3.UP)
		c6.fov = 66.0
		c6.cull_mask = 0xFFFFF & ~(1 << 19)
		c6.current = true
		cam = c6
		print("VILLAGECAM at ", c6.global_position)
		for i7 in 12:
			await get_tree().process_frame
		print("VILLAGECAM grass_built placed=", g.world._gj_placed, " active=", g.world._gj_active)
	if args.has("--tree"):
		var t2 = g.world.tree_spots[0]
		var th: float = g.height_at(t2.x, t2.z)
		var c4 := Camera3D.new()
		g.add_child(c4)
		c4.global_position = Vector3(t2.x + 6.0, th + 1.7, t2.z + 0.4)
		c4.look_at(Vector3(t2.x, th + 2.4, t2.z), Vector3.UP)
		c4.fov = 55.0
		c4.cull_mask = 0xFFFFF & ~(1 << 19)
		c4.current = true
		cam = c4
		print("TREECAM at ", c4.global_position, " target ", Vector3(t2.x, th + 2.4, t2.z))
	if args.has("--side"):
		# كاميرا من جنب اللاعب عشان السلاح يبان في طوله (بنش بس)
		var c2 = Camera3D.new()
		g.add_child(c2)
		var b2: Basis = pp.global_transform.basis
		c2.global_position = pp.global_position + b2.x * 2.4 + Vector3(0, 1.30, 0) - b2.z * 0.9
		c2.look_at(pp.global_position + Vector3(0, 1.15, 0), Vector3.UP)
		c2.fov = 50.0
		c2.cull_mask = 0xFFFFF & ~(1 << 19)
		c2.current = true
		cam = c2
	pp.hp = 100.0
	await _wait_frames(1)
	await _wait_frames(1)
	pp.hp = 100.0
	if g.hud != null:
		g.hud.hurt = 0.0
		g.hud.visible = false
	await _wait_frames(1)
	var sks = pp.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		var s3 = sks[0]
		var lh = s3.find_bone("mixamorig_LeftHand")
		var rh2 = s3.find_bone("mixamorig_RightHand")
		print("PLAYER_DBG skels=", sks.size(), " path=", s3.get_path(), " handL=", s3.global_transform * s3.get_bone_global_pose(lh).origin, " handR=", s3.global_transform * s3.get_bone_global_pose(rh2).origin)
	var aps = pp.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		print("PLAYER_DBG anim=", aps[0].assigned_animation, " clips=", aps[0].get_animation_list())
	if args.has("--ikwait"):
		for i in 30:
			await get_tree().process_frame
	if args.has("--armsolve"):
		for i in 8:
			await get_tree().process_frame
	var ap2 = pp.find_child("AnimationPlayer", true, false)
	if ap2 != null and ap2.has_animation("RifleIdle"):
		var an: Animation = ap2.get_animation("RifleIdle")
		for ti in an.get_track_count():
			var tp: String = str(an.track_get_path(ti))
			if tp.ends_with("mixamorig_LeftArm"):
				var kv = an.track_get_key_value(ti, 0)
				var s5 = pp.find_children("*", "Skeleton3D", true, false)[0]
				var live = s5.get_bone_pose_rotation(s5.find_bone("mixamorig_LeftArm"))
				print("CLIPCHK track=", tp, " key=", kv, " live=", live, " angle_diff=", snappedf(rad_to_deg(kv.angle_to(live)), 0.1))
				break
	var gn = pp.find_child("GunPivot", true, false)
	if gn != null and sks.size() > 0:
		var s4 = sks[0]
		var lw = s4.global_transform * s4.get_bone_global_pose(s4.find_bone("mixamorig_LeftHand")).origin
		var rw = s4.global_transform * s4.get_bone_global_pose(s4.find_bone("mixamorig_RightHand")).origin
		var hgw = gn.global_transform * Vector3(0.0, 0.0, -0.15)
		print("LIVE_DIST right=", snappedf(rw.distance_to(gn.global_transform.origin), 0.001), "m left=", snappedf(lw.distance_to(hgw), 0.001), "m lw=", lw, " rw=", rw, " hgw=", hgw)
	if OS.get_cmdline_user_args().has("--measure"):
		await get_tree().process_frame
		var dc = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var ob = Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		var pr = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		print("MEASURE draw_calls=", dc, " objects=", ob, " primitives=", pr)
		var st2: Array[Node] = [g.world]
		while st2.size() > 0:
			var nd4: Node = st2.pop_back()
			for c4 in nd4.get_children():
				st2.append(c4)
			if nd4 is MultiMeshInstance3D:
				var mmi := nd4 as MultiMeshInstance3D
				if mmi.multimesh != null:
					print("MMI ", mmi.name, " count=", mmi.multimesh.instance_count, " vis=", mmi.visible, " layers=", mmi.layers)
		var mn2 := Vector3(INF, INF, INF)
		var mx2 := Vector3(-INF, -INF, -INF)
		for mi2 in pp.find_children("*", "MeshInstance3D", true, false):
			var mi3 := mi2 as MeshInstance3D
			if mi3.mesh != null and mi3.is_visible_in_tree():
				var ab2: AABB = mi3.global_transform * mi3.mesh.get_aabb()
				mn2 = mn2.min(ab2.position)
				mx2 = mx2.max(ab2.position + ab2.size)
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = 909
		var best_d := 1e9
		var bw := 0
		var bd := 0
		var bf := 0
		var bpos := Vector3.ZERO
		for spot2 in g.house_spots:
			var hw: int = 2 + (rng2.randi() % 2)
			var hd: int = 2 + (rng2.randi() % 2)
			var hfl: int = 1 if rng2.randf() < 0.62 else 2
			var hs: int = rng2.randi() % 4
			var dist2: float = Vector2(spot2.x - pp.global_position.x, spot2.z - pp.global_position.z).length()
			if dist2 < best_d:
				best_d = dist2
				bw = hw
				bd = hd
				bf = hfl
				bpos = spot2
		if bw > 0:
			var hx: float = bw * 3.0
			var hz: float = bd * 3.0
			var hy: float = bf * 3.0
			var mn3 := Vector3(bpos.x - hx * 0.5, bpos.y, bpos.z - hz * 0.5)
			var mx3 := Vector3(bpos.x + hx * 0.5, bpos.y + hy, bpos.z + hz * 0.5)
			var smn := Vector2(INF, INF)
			var smx := Vector2(-INF, -INF)
			for k2 in 8:
				var cp := Vector3(mn3.x if (k2 & 1) == 0 else mx3.x, mn3.y if (k2 & 2) == 0 else mx3.y, mn3.z if (k2 & 4) == 0 else mx3.z)
				var sp2: Vector2 = cam.unproject_position(cp)
				smn = smn.min(sp2)
				smx = smx.max(sp2)
			var vw: float = get_viewport().get_visible_rect().size.x
			var vh2: float = get_viewport().get_visible_rect().size.y
			print("HOUSEMEAS dist_m=", snappedf(best_d, 0.1), " size_m=", snappedf(hx, 0.1), "x", snappedf(hz, 0.1), "x", snappedf(hy, 0.1), " screen_w_pct=", snappedf((smx.x - smn.x) / vw * 100.0, 1), " screen_h_pct=", snappedf((smx.y - smn.y) / vh2 * 100.0, 1))
		var cx: float = (mn2.x + mx2.x) * 0.5
		var cz: float = (mn2.z + mx2.z) * 0.5
		var pa: Vector2 = cam.unproject_position(Vector3(cx, mn2.y, cz))
		var pb: Vector2 = cam.unproject_position(Vector3(cx, mx2.y, cz))
		var sh: float = get_viewport().get_visible_rect().size.y
		var sk: Skeleton3D = null
		var st5: Array[Node] = [pp]
		while st5.size() > 0 and sk == null:
			var nd5: Node = st5.pop_back()
			for c5 in nd5.get_children():
				st5.append(c5)
			if nd5 is Skeleton3D:
				sk = nd5 as Skeleton3D
		if sk != null:
			var hb: int = sk.find_bone("mixamorig_Head")
			var fb: int = sk.find_bone("mixamorig_LeftFoot")
			if hb >= 0 and fb >= 0:
				var hw: Vector3 = sk.global_transform * sk.get_bone_global_pose(hb).origin
				var fw2: Vector3 = sk.global_transform * sk.get_bone_global_pose(fb).origin
				var hp: Vector2 = cam.unproject_position(hw + Vector3(0, 0.12, 0))
				var fp: Vector2 = cam.unproject_position(fw2 - Vector3(0, 0.06, 0))
				print("MEASURE body_px=", snappedf(absf(fp.y - hp.y), 1.0), " pct=", snappedf(absf(fp.y - hp.y) / sh * 100.0, 1), " head_screen_y=", snappedf(hp.y, 1.0), " foot_screen_y=", snappedf(fp.y, 1.0))
		print("MEASURE player_px=", snappedf(absf(pb.y - pa.y), 1.0), " screen_h=", sh, " pct=", snappedf(absf(pb.y - pa.y) / sh * 100.0, 1), " model_h_m=", snappedf(mx2.y - mn2.y, 0.01))
	get_viewport().get_texture().get_image().save_png("/workspace/shots/shadow-on.png")
	g.env_node.sun.shadow_enabled = false
	await _wait_frames(1)
	await _wait_frames(1)
	get_viewport().get_texture().get_image().save_png("/workspace/shots/shadow-off.png")
	if OS.get_cmdline_user_args().has("--noglow"):
		g.env_node.world_env.environment.glow_enabled = false
	if OS.get_cmdline_user_args().has("--nofog"):
		g.env_node.world_env.environment.fog_enabled = false
	var count = 0
	for n in get_tree().current_scene.find_children("*", "WorldEnvironment", true, false):
		count += 1
		print("WE ", n.name, " mat=", n.environment.sky.sky_material if n.environment.sky else null)
	var e2 = g.env_node.world_env.environment
	var e5 = g.env_node.world_env.environment
	print("FOGCHK enabled=", e5.fog_enabled, " density=", e5.fog_density, " color=", e5.fog_light_color, " aerial=", e5.fog_aerial_perspective, " skyaff=", e5.fog_sky_affect)
	if e2.sky != null and e2.sky.sky_material is ShaderMaterial:
		print("HORIZON ", e2.sky.sky_material.get_shader_parameter("horizon_color"), " TOP ", e2.sky.sky_material.get_shader_parameter("top_color"), " count=", count)
	else:
		print("HORIZON hdri_sky count=", count)
	var hud = g.hud
	print("HP ", g.player.hp, " hurt=", hud.hurt if hud != null and "hurt" in hud else "n/a")
	var pr := _plane_pct()
	if not pr.is_empty():
		print("PLANE_COVER now_pct=%.1f max_pct=%.1f dist=%.1f" % [pr[0], plane_max_pct, pr[3]])
	else:
		print("PLANE_COVER max_pct=%.1f (plane hidden at shot)" % plane_max_pct)
	print("SHADOW_CHECK tree=", base, " saved")
	get_tree().quit()


func _sil():
	# اختبار السيلويت: خلفية بيضا، مفيش عالم ولا بوتات ولا لوت، واللاعب أسود مسطح.
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var pp = g.player
	pp.air = "ground"
	var base := Vector3(SPOT.x, g.height_at(SPOT.x, SPOT.z), SPOT.z)
	pp.global_position = base
	pp.velocity = Vector3.ZERO
	pp.yaw = 0.0
	pp.pitch = 0.0
	await get_tree().process_frame
	for n in [g.world, g.zone_wall, g.plane]:
		if n != null:
			n.visible = false
	for b in g.fighters:
		if b != pp and b != null:
			b.visible = false
	for it in g.loot:
		if it.has("node") and it["node"] != null:
			it["node"].visible = false
	for c in g.crates:
		if c.has("node") and c["node"] != null:
			c["node"].visible = false
	if g.env_node != null:
		g.env_node.sun.visible = false
		if g.env_node.fill != null:
			g.env_node.fill.visible = false
		var e: Environment = g.env_node.world_env.environment
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(1, 1, 1)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(1, 1, 1)
		e.ambient_light_energy = 1.0
		e.fog_enabled = false
		e.glow_enabled = false
		e.ssao_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0, 0, 0)
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	var painted := 0
	for mi in pp.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var count := m.mesh.get_surface_count()
		for i in count:
			m.set_surface_override_material(i, black)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		painted += 1
	print("SIL meshes=", painted, " pos=", pp.global_position, " stance=", pp.stance, " air=", pp.air)
	var rg = pp.rig
	if rg != null:
		print("SIL rig rot=", rg.rotation_degrees, " pos=", rg.global_position, " scale=", rg.scale, " child_rot=", (rg.get_child(0).rotation_degrees if rg.get_child_count() > 0 else "none"))
		var sks0 = rg.find_children("*", "Skeleton3D", true, false)
		if sks0.size() > 0:
			var sk0 = sks0[0]
			var hb0 = sk0.find_bone("mixamorig_Hips")
			if hb0 >= 0:
				print("SIL hips pose_rot=", sk0.get_bone_pose_rotation(hb0), " rest_euler_deg=", sk0.get_bone_rest(hb0).basis.get_euler() * 180.0 / PI)
			print("SIL skel rot=", sk0.rotation_degrees, " skel pos=", sk0.position)
	for _w in 30:
		await get_tree().process_frame
	var views := [["front", 1.0], ["side", 0.0]]
	for v in views:
		var c := Camera3D.new()
		g.add_child(c)
		c.projection = Camera3D.PROJECTION_ORTHOGONAL
		c.size = 2.35
		var dir: Vector3 = Vector3(0, 0, 1) if v[0] == "front" else Vector3(1, 0, 0)
		var tgt: Vector3 = pp.global_position + Vector3(0, 0.95, 0)
		c.global_position = tgt + dir * 6.0
		c.look_at(tgt, Vector3.UP)
		c.cull_mask = 0xFFFFF & ~(1 << 19)
		c.current = true
		for i in 4:
			await _wait_frames(1)
		var img := get_viewport().get_texture().get_image()
		img.save_png("/workspace/shots/sil_%s.png" % v[0])
		print("SIL saved ", v[0])
	get_tree().quit()


# لقطة شخصيات Kenney من كاميرا اللعب نفسها: صف بوتات قدام اللاعب
func _blocky_run():
	Net.start_match()
	for _w in 4:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.set_physics_process(false)
	pl.set_process(false)
	pl.air = "ground"
	for _k in 6:
		await get_tree().process_frame
	pl.global_position = Vector3(12, g.height_at(12, 18) + 1.0, 18)
	for _k2 in 4:
		await get_tree().process_frame
	# كاميرا جوه عالم اللعبة على ارتفاع عين لاعب — مرحلة الطيارة بتحرّك كاميرا اللاعب نفسها، فبنصوّر بكاميرا مستقلة
	var cam := Camera3D.new()
	cam.fov = 70.0
	g.add_child(cam)
	var fwd := Vector3(1, 0, 0)
	var right := Vector3(0, 0, 1)
	# أرض فاضية: أبعد نقطة عن الشجر والبيوت عشان محدش يتغطى
	var spot := Vector3(12, 0, 18)
	var bestd := -1.0
	var tree_spots = g.world.tree_spots
	for gx in range(-140, 141, 14):
		for gz in range(-140, 141, 14):
			var mind := 1e9
			for sp in tree_spots:
				var d: float = Vector2(sp.x - gx, sp.z - gz).length()
				mind = minf(mind, d)
			if g.house_spots != null:
				for hs in g.house_spots:
					var d2: float = Vector2(hs.x - gx, hs.z - gz).length()
					mind = minf(mind, d2)
			if mind > bestd:
				bestd = mind
				spot = Vector3(gx, 0, gz)
	var gy: float = g.height_at(spot.x, spot.z)
	cam.global_position = Vector3(spot.x, gy + 1.70, spot.z)
	cam.look_at(Vector3(spot.x, gy + 1.40, spot.z) + fwd * 7.0, Vector3.UP)
	cam.current = true
	var anchor: Vector3 = cam.global_position
	print("BLOCKY_SPOT spot=", spot, " clear_m=", snappedf(bestd, 0.1))
	var probe = null
	for f in g.fighters:
		if f != pl and f.rig != null and f.rig.blocky >= 0:
			probe = f
			break
	if probe != null:
		var seq := []
		probe.rig._blocky_animate(0.0, 0, false)
		seq.append(probe.rig.blocky_anim.current_animation)
		probe.rig._blocky_animate(4.0, 0, false)
		seq.append(probe.rig.blocky_anim.current_animation)
		probe.rig._blocky_animate(6.5, 0, false)
		seq.append(probe.rig.blocky_anim.current_animation)
		probe.rig._blocky_animate(0.0, 1, false)
		seq.append(probe.rig.blocky_anim.current_animation)
		probe.rig._blocky_animate(0.0, 0, true)
		seq.append(probe.rig.blocky_anim.current_animation)
		print("BLOCKY_STATE idle,walk,sprint,sit,die -> ", seq)
		probe.dead = false
	var poses := ["idle", "walk", "sprint", "sit", "holding-both-shoot", "attack-kick-right",
		"holding-right", "interact-left", "emote-yes", "pick-up", "drive", "attack-melee-left",
		"wheelchair-sit", "holding-left", "attack-melee-right", "interact-right", "emote-no", "static"]
	var k := 0
	for f in g.fighters:
		if f == pl:
			continue
		f.set_physics_process(false)
		f.dead = false
		f.air = "ground"
		if f.chute_mesh != null:
			f.chute_mesh.visible = false
		var col: int = k
		var row: int = 0
		var p: Vector3 = anchor + fwd * 7.6 + right * (-8.1 + col * 0.95)
		p.y = g.height_at(p.x, p.z) + 0.02
		f.global_position = p
		f.net_pos = p
		f.rotation.y = atan2(-fwd.x, -fwd.z)
		if f.rig != null and f.rig.blocky >= 0:
			var cl: String = poses[k % poses.size()]
			if f.rig.blocky_anim != null and f.rig.blocky_anim.has_animation(cl):
				f.rig.blocky_anim.play(cl, 0.0)
				f.rig.blocky_anim.seek(0.4, true)
				f.rig.blocky_anim.speed_scale = 0.0
				f.rig.blocky_cur = cl
		k += 1
		if k >= 18:
			break
	var acc := Vector3.ZERO
	var nacc := 0
	for f in g.fighters:
		if f != pl and f.rig != null and f.rig.blocky >= 0 and f.global_position.distance_to(anchor) < 20.0:
			acc += f.global_position
			nacc += 1
	if nacc > 0:
		var center: Vector3 = acc / float(nacc)
		cam.look_at(center + Vector3(0, 1.05, 0), Vector3.UP)
		print("BLOCKY_AIM center=", center, " n=", nacc)
	if g.hud != null:
		var par: Node = g.hud.get_parent()
		if par != null:
			(par as CanvasLayer).visible = false
		g.hud.visible = false
	for _j in 5:
		await get_tree().process_frame
	if g.fighters.size() > 1:
		var b0 = g.fighters[1]
		print("BLOCKY_FRAME cam_pos=", cam.global_position, " b0_dist=", snappedf(cam.global_position.distance_to(b0.global_position), 0.01),
			" b0_screen=", cam.unproject_position(b0.global_position + Vector3(0, 0.9, 0)))
	var chars := 0
	var clips := 0
	var uniq := {}
	var meshes := 0
	for f in g.fighters:
		if f.rig != null and f.rig.blocky >= 0:
			chars += 1
			clips += f.rig.blocky_clips.size()
			uniq[f.rig.blocky] = true
			if f.rig.blocky_model != null:
				meshes += f.rig.blocky_model.find_children("*", "MeshInstance3D", true, false).size()
	print("BLOCKY_IN_GAME chars=", chars, " unique_models=", uniq.size(), " clips_total=", clips,
		" meshes_total=", meshes, " player_rig_blocky=", pl.rig.blocky)
	get_viewport().get_texture().get_image().save_png("/workspace/shots/blocky.png")
	print("BLOCKY saved")
	get_tree().quit()


# اختبار موديل بشري حقيقي في جودوت: بيتحمّل؟ بيتحرك؟ كام عظمة وكام حركة؟
func _human_run():
	Net.start_match()
	for _w in 4:
		await get_tree().process_frame
	var g = Net.game
	var cam := Camera3D.new()
	cam.fov = 55.0
	g.add_child(cam)
	var gy: float = g.height_at(28, 56)
	cam.global_position = Vector3(28, gy + 1.60, 56)
	cam.look_at(Vector3(28, gy + 0.95, 56) + Vector3(1, 0, 0) * 4.0, Vector3.UP)
	cam.current = true
	# 22-12: قياس بشري واقعي — موديل واحد بكادر قريب، مع تطبيع الطول لـ١٫٨٠ م
	var files := ["res://models/char/Male_Casual.glb"]
	var k := 0
	for fpath in files:
		if not ResourceLoader.exists(fpath):
			print("HUMAN_MISSING ", fpath)
			continue
		var m = load(fpath).instantiate()
		g.add_child(m)
		var tris := 0
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if m3.mesh != null:
				for si in m3.mesh.get_surface_count():
					var arr = m3.mesh.surface_get_arrays(si)
					var idx = arr[Mesh.ARRAY_INDEX]
					tris += int((idx.size() if idx != null else arr[Mesh.ARRAY_VERTEX].size()) / 3)
		var sks = m.find_children("*", "Skeleton3D", true, false)
		var aps = m.find_children("*", "AnimationPlayer", true, false)
		var nclips := 0
		var names := []
		if aps.size() > 0:
			var ap := aps[0] as AnimationPlayer
			names = ap.get_animation_list()
			nclips = names.size()
		var joints := 0
		if sks.size() > 0:
			joints = (sks[0] as Skeleton3D).get_bone_count()
		print("HUMAN file=", fpath, " tris=", tris, " joints=", joints, " clips=", nclips, " names=", names.slice(0, 4))
		# 22-12: طول الميش الخام من بلندر = ١٫٦٥٩ م → مقياس ١٫٠٨٥ يوصل ١٫٨٠ م
		var sc2: float = 1.80 / 1.659
		m.scale = Vector3.ONE * sc2
		var aabb_y := 0.0
		var mis = m.find_children("*", "MeshInstance3D", true, false)
		if mis.size() > 0:
			aabb_y = (mis[0] as MeshInstance3D).get_aabb().size.y * sc2
		print("HUMAN_AABB h=", snappedf(aabb_y, 0.01), " scale=", snappedf(sc2, 0.0001))
		var p: Vector3 = cam.global_position + Vector3(2.2 + k * 1.6, 0, 0)
		p.y = g.height_at(p.x, p.z) + 0.02
		m.global_position = p
		m.rotation.y = -PI / 2.0
		if aps.size() > 0:
			var ap2 := aps[0] as AnimationPlayer
			for c in ap2.get_animation_list():
				var a: Animation = ap2.get_animation(c)
				a.loop_mode = Animation.LOOP_LINEAR
			var want := "HumanArmature|Man_Walk" if k == 0 else "HumanArmature|Man_Idle"
			for c2 in ap2.get_animation_list():
				if str(c2).begins_with("MH_Idle"):
					want = c2
					break
			var mhn: Array = []
			for c3 in ap2.get_animation_list():
				if str(c3).begins_with("MH_"):
					mhn.append(c3)
			print("HUMAN_CLIPLIST ", mhn)
			if ap2.has_animation(want):
				ap2.play(want, 0.0)
				ap2.seek(0.5, true)
				ap2.speed_scale = 0.0
				print("HUMAN_PLAY file=", fpath, " clip=", want, " pos=", snappedf(ap2.current_animation_position, 0.01))
		k += 1
	for _j in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/human.png")
	print("HUMAN saved")
	get_tree().quit()


# كاميرا من الجناب على اللاعب من برّه: السلاح بيترسم ولا لأ؟
# 22-12: كادر المنظور الأول — السلاح في الإيد من عين اللاعب
func _fpshot_run():
	Net.start_match()
	for _w in 12:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	var gy: float = g.height_at(28, 56)
	pl.global_position = Vector3(28, gy + 0.1, 56)
	pl.equip("ar")
	for _f in 45:
		await get_tree().process_frame
	var rig2 = pl.get("rig")
	if rig2 != null:
		rig2.visible = false
	pl.cam.current = true
	for _f in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/fp_gun.png")
	print("FPSHOT saved cam_pos=", pl.cam.global_position)
	get_tree().quit()


func _guncheck_run():
	Net.start_match()
	for _w in 6:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.set_physics_process(false)
	pl.set_process(false)
	var gy: float = g.height_at(28, 56)
	pl.global_position = Vector3(28, gy + 0.1, 56)
	for _k in 4:
		await get_tree().process_frame
	var cam := Camera3D.new()
	cam.fov = 45.0
	g.add_child(cam)
	cam.global_position = pl.global_position + Vector3(1.6, 1.15, 2.6)
	cam.look_at(pl.global_position + Vector3(0, 0.95, 0), Vector3.UP)
	cam.current = true
	pl.rig.visible = true
	for _j in 10:
		await get_tree().process_frame
	var r = pl.rig
	if r != null and r.gun != null:
		var gp: Vector3 = r.gun.global_position
		print("GUNCHECK gun_world=", gp, " screen=", cam.unproject_position(gp), " dist=", snappedf(cam.global_position.distance_to(gp), 0.01))
		var n := 0
		for mi in r.gun.find_children("*", "MeshInstance3D", true, false):
			n += 1
		print("GUNCHECK meshes=", n, " gun_vis=", r.gun.visible, " rig_vis=", r.visible, " cam_cull=", cam.cull_mask)
	else:
		print("GUNCHECK no gun node")
	get_viewport().get_texture().get_image().save_png("/workspace/shots/guncheck.png")
	print("GUNCHECK saved")
	get_tree().quit()

# 22-12: كاميرا عالية على الأفق — نتأكد إن الأرض بتبلّغ الأفق من فوق ومفيش فراغ ولا شريط
func _skywatch_run():
	Net.start_match()
	for _w in 5:
		await get_tree().process_frame
	var g = Net.game
	var c := Camera3D.new()
	c.fov = 60.0
	c.far = 1400.0
	g.add_child(c)
	var base: float = g.height_at(0.0, 0.0)
	c.global_position = Vector3(0.0, base + 95.0, 0.0)
	var dirs := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-0.7, 0, -0.7)]
	for dir in dirs:
		c.look_at(c.global_position + dir.normalized() * 600.0 + Vector3(0, -6.0, 0), Vector3.UP)
		c.current = true
		for _j in 3:
			await get_tree().process_frame
		var nm := "sky_%d" % int(round(dir.x * 10.0))
		get_viewport().get_texture().get_image().save_png("/workspace/shots/" + nm + ".png")
		print("SKYWATCH saved ", nm)
	get_tree().quit()

# 22-12: كاميرا قريبة على حرف بصمة أقرب بيت — القاعدة والكورنيش على المنحدر
func _housewatch_run():
	Net.start_match()
	for _w in 5:
		await get_tree().process_frame
	var g = Net.game
	var hb = g.house_spots[0]
	var best := 1e9
	for s4 in g.house_spots:
		var d4 := Vector2(s4.x - 12.0, s4.z - 18.0).length()
		if d4 < best:
			best = d4
			hb = s4
	var c := Camera3D.new()
	c.fov = 55.0
	c.far = 1200.0
	g.add_child(c)
	var i := 0
	var offs := [Vector3(9.0, 1.9, 9.0), Vector3(-11.0, 1.9, 3.0), Vector3(0.5, 0.9, 12.0)]
	for o in offs:
		var p: Vector3 = hb + o
		p.y = g.height_at(p.x, p.z) + o.y
		c.global_position = p
		c.look_at(Vector3(hb.x, g.height_at(hb.x, hb.z) + 1.4, hb.z), Vector3.UP)
		c.current = true
		for _j in 4:
			await get_tree().process_frame
		var gy: float = g.height_at(hb.x, hb.z)
		print("HOUSEWATCH i=", i, " house_y=", snappedf(gy, 0.01), " cam_y=", snappedf(p.y, 0.01))
		get_viewport().get_texture().get_image().save_png("/workspace/shots/house_%d.png" % i)
		i += 1
	# 22-12 (طلب main ٥:٢٣): الخامة بترسم ولا لأ — من المواد المربوطة على مشاهد المشهد وقت الرندر
	var seen := {}
	var nmat := 0
	for mi5 in g.world.find_children("*", "MeshInstance3D", true, false):
		var m5 = mi5 as MeshInstance3D
		var mat5: Material = m5.material_override
		if mat5 == null and m5.mesh != null and m5.mesh.get_surface_count() > 0:
			mat5 = m5.get_active_material(0)
		var sm5 = mat5 as StandardMaterial3D
		if sm5 == null:
			continue
		nmat += 1
		var tp5 := "NULL"
		var w5 := 0
		var h5 := 0
		if sm5.albedo_texture != null:
			tp5 = sm5.albedo_texture.resource_path
			w5 = sm5.albedo_texture.get_width()
			h5 = sm5.albedo_texture.get_height()
			if tp5 == "":
				tp5 = "<embedded>"
		var key := tp5 + " " + str(w5) + "x" + str(h5)
		seen[key] = int(seen.get(key, 0)) + 1
	print("TEXCHECK meshes=", nmat, " distinct=", seen.size())
	for k5 in seen.keys():
		print("TEXCHECK  ", k5, "  x", seen[k5])
	get_tree().quit()

# 22-12: قياس الدروع والخوذ بدرجاتها + التقاطها + لقطة الهود
func _armor_run():
	Net.start_match()
	for _w in 6:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(12, g.height_at(12, 18) + 1.0, 18)
	pl.pitch = -0.06
	for _k in 6:
		await get_tree().process_frame
	for lvl in [0, 1, 2, 3]:
		pl.hp = 100.0
		pl.armor = 100.0
		pl.helmet_durability = 100.0
		pl.armor_lvl = lvl
		pl.helmet_lvl = lvl
		pl.take_damage(45.0, null, false, false)
		var body: float = 100.0 - pl.hp
		var vest_left: float = pl.armor
		pl.hp = 100.0
		pl.helmet_durability = 100.0
		pl.take_damage(45.0, null, false, true)
		var head: float = 100.0 - pl.hp
		print("ARMOR lvl=", lvl, " body_dmg=", snappedf(body, 0.1), " head_dmg=", snappedf(head, 0.1), " vest_left=", snappedf(vest_left, 0.1))
	pl.armor_lvl = 0
	pl.helmet_lvl = 0
	pl.armor = 0.0
	pl.helmet_durability = 0.0
	for k in ["armor", "helmet"]:
		g.drop_loot(k, pl.global_position + Vector3(1.2, 0, 0))
		var it = g.loot[g.loot.size() - 1]
		var b4 := [pl.armor_lvl, pl.helmet_lvl]
		g.apply_pickup(it["id"], pl)
		print("ARMOR_PICKUP kind=", k, " before=", b4, " after=", [pl.armor_lvl, pl.helmet_lvl], " pool=", snappedf(pl.armor, 0.1), "/", snappedf(pl.helmet_durability, 0.1))
	pl.hp = 100.0
	pl.armor = 100.0
	pl.helmet_durability = 100.0
	pl.armor_lvl = 3
	pl.helmet_lvl = 2
	for _j in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/armor.png")
	print("ARMOR_SHOT saved")
	get_tree().quit()

# 22-12: قياس سعة الشنطة بثلاث درجات + الرفض لما تبقى مليانة
func _bag_run():
	Net.start_match()
	for _w in 6:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(12, g.height_at(12, 18) + 1.0, 18)
	pl.pitch = -0.06
	for _k in 6:
		await get_tree().process_frame
	for lvl in [0, 1, 2, 3]:
		pl.bag_lvl = lvl
		for k in pl.reserve:
			pl.reserve[k] = 0
		pl.medkits = 0
		var accepted := 0
		var rejected := 0
		for i in 40:
			g.drop_loot("ammo", pl.global_position + Vector3(1.2, 0, 0))
			var it = g.loot[g.loot.size() - 1]
			var before: int = pl.bag_used()
			g.apply_pickup(it["id"], pl)
			if pl.bag_used() > before:
				accepted += 1
			else:
				rejected += 1
		print("BAG lvl=", lvl, " cap=", pl.bag_cap(), " used=", pl.bag_used(), " accepted=", accepted, " rejected=", rejected)
	pl.bag_lvl = 2
	for k in pl.reserve:
		pl.reserve[k] = 30
	pl.medkits = 2
	pl.armor_lvl = 3
	pl.helmet_lvl = 2
	pl.armor = 100.0
	pl.helmet_durability = 100.0
	pl.hp = 100.0
	for _j in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/bag.png")
	print("BAG_SHOT saved")
	get_tree().quit()

# 22-12: قياس السكوبات — زوم الكاميرا في مسار التصويب الحقيقي
func _scope_run():
	Net.start_match()
	for _w in 6:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(12, g.height_at(12, 18) + 1.0, 18)
	pl.pitch = -0.06
	for _k in 6:
		await get_tree().process_frame
	for lvl in [0, 1, 2, 3]:
		pl.scope_lvl = lvl
		pl.aiming = true
		for _f in 14:
			await get_tree().process_frame
		var zoom: float = 70.0 / maxf(pl.cam.fov, 0.1)
		print("SCOPE lvl=", lvl, " fov=", snappedf(pl.cam.fov, 0.1), " zoom=", snappedf(zoom, 0.01))
	pl.aiming = false
	for _f in 10:
		await get_tree().process_frame
	pl.scope_lvl = 3
	pl.aiming = true
	for _f in 14:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/scope.png")
	print("SCOPE_SHOT saved")
	get_tree().quit()

# 22-12: قياس العلاج المتدرج
func _heal_run():
	Net.start_match()
	for _w in 6:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(12, g.height_at(12, 18) + 1.0, 18)
	pl.pitch = -0.06
	for _k in 6:
		await get_tree().process_frame
	for case in [[30.0, "bandage"], [80.0, "firstaid"], [99.0, "medkit"]]:
		pl.heals = {"bandage": 1, "firstaid": 1, "medkit": 1}
		pl.hp = case[0]
		print("HEAL_PICK hp=", case[0], " -> ", pl.pick_heal(), " (متوقع ", case[1], ")")
	pl.heals = {"bandage": 1, "firstaid": 0, "medkit": 0}
	pl.hp = 30.0
	pl.heal_left = 0.0
	var f := 0
	pl.heal()
	var cast_start: float = pl.heal_left
	while pl.heal_left > 0.0 and f < 400:
		await get_tree().process_frame
		f += 1
	print("HEAL_RUN item=bandage cast_s=", snappedf(cast_start, 0.1), " frames=", f, " game_s=", snappedf(float(f) / 24.0, 2), " hp=30.0->", snappedf(pl.hp, 0.1), " left=", pl.heal_count())
	pl.heals = {"bandage": 1, "firstaid": 1, "medkit": 1}
	pl.hp = 45.0
	pl.heal_left = 0.0
	pl.heal()
	for _f in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/heal.png")
	print("HEAL_SHOT saved")
	get_tree().quit()

# 22-12: قياس النزول بالمظلة من مسار اللاعب الحقيقي
func _chute_run():
	Net.start_match()
	for _w in 6:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.first_person = false
	pl.global_position = Vector3(20, g.height_at(20, 20) + 120.0, 20)
	pl.air = "fall"
	var alt0: float = pl.global_position.y - g.height_at(20, 20)
	for _f in 12:
		await get_tree().process_frame
	var v_fall: float = -pl.velocity.y
	var alt1: float = pl.global_position.y - g.height_at(pl.global_position.x, pl.global_position.z)
	print("CHUTE fall alt0=", snappedf(alt0, 0.1), " alt_after12f=", snappedf(alt1, 0.1), " sink_mps=", snappedf(v_fall, 0.1), " state=", pl.air)
	pl.open_chute()
	for _f in 12:
		await get_tree().process_frame
	var v_chute: float = -pl.velocity.y
	var v_glide: float = Vector2(pl.velocity.x, pl.velocity.z).length()
	print("CHUTE open state=", pl.air, " sink_mps=", snappedf(v_chute, 0.1), " glide_mps=", snappedf(v_glide, 0.1), " canopy_visible=", pl.chute_mesh.visible)
	# هبوط: من ٤ متر لفوق
	pl.global_position.y = g.height_at(pl.global_position.x, pl.global_position.z) + 4.0
	var f := 0
	while pl.air != "ground" and f < 120:
		await get_tree().process_frame
		f += 1
	print("CHUTE land frames=", f, " game_s=", snappedf(float(f) / 24.0, 2), " state=", pl.air, " canopy_visible=", pl.chute_mesh.visible, " pitch=", snappedf(pl.pitch, 2))
	# لقطة: في المظلة على ارتفاع ٢٥ متر
	pl.global_position = Vector3(20, g.height_at(20, 20) + 25.0, 20)
	pl.air = "chute"
	pl.chute_mesh.visible = true
	pl.velocity = Vector3(0, -9.0, 0)
	pl.pitch = -0.18
	for _f in 10:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/chute.png")
	print("CHUTE_SHOT saved alt=", snappedf(pl.global_position.y - g.height_at(pl.global_position.x, pl.global_position.z), 0.1))
	get_tree().quit()

# 22-12: قياس الدائرة على مراحل — ضرر المرحلة الواحدة في الثانية
func _zone_run():
	Net.start_match()
	for _w in 6:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	g.zone_center = Vector2.ZERO
	print("ZONE radii=", g.RADII, " wait_s=", g.WAIT_TIME, " shrink_s=", g.SHRINK_TIME)
	for stage in range(0, g.RADII.size()):
		g.zone_stage = stage
		g.zone_radius = 20.0
		pl.global_position = Vector3(150, g.height_at(150, 150) + 1.0, 150)
		pl.hp = 100.0
		pl.armor = 0.0
		pl.armor_lvl = 0
		var t0: float = g.match_time
		var f := 0
		while f < 12:
			await get_tree().process_frame
			f += 1
		var dt: float = g.match_time - t0
		var lost: float = 100.0 - pl.hp
		print("ZONE stage=", stage, " frames=", f, " game_s=", snappedf(dt, 0.001), " hp_lost=", snappedf(lost, 0.01), " dps=", snappedf(lost / maxf(dt, 0.001), 0.1))
	# لقطة: برة الدائرة والتحذير ظاهر
	g.zone_stage = 2
	g.zone_radius = 60.0
	g.zone_center = Vector2.ZERO
	pl.global_position = Vector3(150, g.height_at(150, 150) + 1.0, 150)
	pl.hp = 72.0
	pl.pitch = -0.10
	for _f in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/zone.png")
	print("ZONE_SHOT saved hp=", snappedf(pl.hp, 1), " stage=", g.zone_stage)
	get_tree().quit()

# 22-12: سجل القتل + أرقام الضرر من مسار الإصابة الحقيقي
func _killfeed_run():
	Net.start_match()
	for _w in 6:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.global_position = Vector3(12, g.height_at(12, 18) + 1.0, 18)
	var target = null
	for f in g.fighters:
		if f != pl and not f.dead:
			target = f
			break
	if target == null:
		print("KILLFEED no_target")
		get_tree().quit()
		return
	target.armor_lvl = 0
	target.armor = 0.0
	target.helmet_lvl = 0
	target.helmet_durability = 0.0
	target.hp = 100.0
	target.global_position = pl.global_position + Vector3(0, 0, -3.0)
	pl.weapon = "ar"
	pl.clips["ar"] = 30
	pl.reserve["ar"] = 90
	target.take_damage(24.0, pl, false, false)
	print("KILLFEED body_hit dmg=24.0 target_hp=", snappedf(target.hp, 0.1), " numbers=", g.hud.hit_numbers.size(), " feed=", g.hud.feed.size())
	target.take_damage(35.0, pl, false, true)
	print("KILLFEED head_hit dmg=35.0 target_hp=", snappedf(target.hp, 0.1), " numbers=", g.hud.hit_numbers.size(), " head_flag=", target.last_hit_head)
	target.take_damage(200.0, pl, true, false)
	for _f in 2:
		await get_tree().process_frame
	var ftop := "EMPTY" if g.hud.feed.size() == 0 else str(g.hud.feed[0]["t"])
	print("KILLFEED kill dead=", target.dead, " kills=", pl.kills, " feed_top=", ftop, " numbers=", g.hud.hit_numbers.size())
	pl.pitch = -0.16
	for _f in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/killfeed.png")
	print("KILLFEED_SHOT saved")
	get_tree().quit()

# 22-12: قنبلة — قوس الرمي + الانفجار
func _nade_run():
	Net.start_match()
	for _w in 6:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	pl.first_person = false
	pl.global_position = Vector3(12, g.height_at(12, 18) + 1.0, 18)
	pl.pitch = 0.04
	for _f in 24:
		await get_tree().process_frame
	var fwd: Vector3 = -pl.global_transform.basis.z
	var p: Vector3 = pl.global_position + Vector3(0, 1.5, 0) + fwd * 0.5
	var v: Vector3 = fwd * 15.0 + Vector3.UP * 5.5
	var dt := 0.06
	var steps := 0
	for _i in 70:
		v.y -= 22.0 * dt
		p += v * dt
		steps += 1
		if p.y <= g.height_at(p.x, p.z) + 0.11:
			break
	var land_dist: float = Vector2(p.x - pl.global_position.x, p.z - pl.global_position.z).length()
	print("NADE arc steps=", steps, " land_dist_m=", snappedf(land_dist, 0.1), " fuse_s=", g.GRENADE_FUSE)
	var near = null
	var far = null
	for f in g.fighters:
		if f != pl and not f.dead:
			if near == null:
				near = f
			elif far == null:
				far = f
	for t in [near, far]:
		if t != null:
			t.armor_lvl = 0
			t.armor = 0.0
			t.helmet_lvl = 0
			t.hp = 100.0
	var at: Vector3 = pl.global_position + fwd * 6.0
	at.y = g.height_at(at.x, at.z) + 0.5
	if near != null:
		near.global_position = at + Vector3(1.2, 0, 0)
	if far != null:
		far.global_position = at + Vector3(5.0, 0, 0)
	var cam := get_viewport().get_camera_3d()
	print("NADE_DBG player=", pl.global_position, " cam=", (cam.global_position if cam != null else Vector3.ZERO), " fp=", pl.first_person, " arc_pts=", pl.arc_pts.size())
	get_viewport().get_texture().get_image().save_png("/workspace/shots/nade_arc.png")
	print("NADE_ARC_SHOT saved")
	g._detonate(at)
	print("NADE boom near_hp=", snappedf(near.hp, 0.1) if near != null else -1.0, " far_hp=", snappedf(far.hp, 0.1) if far != null else -1.0)
	for _f in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/nade_boom.png")
	print("NADE_SHOT saved")
	get_tree().quit()

# 22-12: المركبة — ركوب وسواقة ونزول
func _car_run():
	Net.start_match()
	for _w in 6:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	var car = g.vehicles[0]
	pl.global_position = car.global_position + Vector3(2.0, 1.2, 0)
	for _f in 24:
		await get_tree().process_frame
	print("CAR near=", g.vehicle_in_reach(pl.global_position) != null, " cars=", g.vehicles.size())
	pl.action("pickup")
	for _f in 4:
		await get_tree().process_frame
	print("CAR entered driver=", car.driver == pl, " rig_visible=", pl.rig.visible)
	car.debug_throttle = 1.0
	var p0: Vector3 = car.global_position
	for _f in 40:
		await get_tree().process_frame
	var dist: float = Vector2(car.global_position.x - p0.x, car.global_position.z - p0.z).length()
	print("CAR drive_speed_mps=", snappedf(car.speed, 0.1), " kmh=", snappedf(car.speed * 3.6, 0.1), " moved_m=", snappedf(dist, 0.1), " seat_ok=", pl.global_position.distance_to(car.seat_position()) < 0.6)
	get_viewport().get_texture().get_image().save_png("/workspace/shots/car_drive.png")
	var y0: float = car.rotation.y
	var pf0: int = Engine.get_physics_frames()
	car.debug_steer = 1.0
	for _f in 12:
		await get_tree().process_frame
	var pf: int = Engine.get_physics_frames() - pf0
	var turned: float = rad_to_deg(absf(car.rotation.y - y0))
	print("CAR turn_deg=", snappedf(turned, 0.1), " phys_ticks=", pf, " deg_per_s=", snappedf(turned / (float(pf) / 60.0), 0.1))
	car.debug_throttle = 0.0
	car.debug_steer = 0.0
	for _f in 10:
		await get_tree().process_frame
	print("CAR coast_speed_mps=", snappedf(car.speed, 0.1))
	pl.action("pickup")
	for _f in 8:
		await get_tree().process_frame
	print("CAR exited driver_null=", car.driver == null, " pl_dist=", snappedf(pl.global_position.distance_to(car.global_position), 0.1), " rig_visible=", pl.rig.visible)
	var to_car: Vector3 = car.global_position - pl.global_position
	pl.yaw = atan2(-to_car.x, -to_car.z)
	for _f in 16:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/car_stand.png")
	print("CAR_SHOT saved")
	get_tree().quit()

# 22-12: الإعدادات — تغيير وتطبيق وحفظ وقراءة تاني
func _settings_run():
	Net.start_match()
	for _w in 8:
		await get_tree().process_frame
	var g = Net.game
	print("SETTEST start quality=", Settings.quality, " volume=", Settings.volume, " sense=", Settings.sense, " touch=", Settings.touch_scale)
	var sun = get_tree().get_first_node_in_group("sun")
	Settings.quality = 0
	Settings.volume = 30
	Settings.sense = 1.5
	Settings.touch_scale = 1.2
	Settings.apply_all(get_tree())
	g.player.mouse_sense = g.player.BASE_SENSE * Settings.sense
	print("SETTEST applied quality=", Settings.quality, " shadow_on=", (sun.shadow_enabled if sun != null else "no_sun"), " shadow_dist=", (snappedf(sun.directional_shadow_max_distance, 1.0) if sun != null else -1.0), " mouse_sense=", snappedf(g.player.mouse_sense, 0.0001), " volume_db=", snappedf(AudioServer.get_bus_volume_db(0), 0.1))
	Settings.save_cfg()
	Settings.quality = 2
	Settings.volume = 100
	Settings.sense = 1.0
	Settings.load_cfg()
	print("SETTEST reloaded quality=", Settings.quality, " volume=", Settings.volume, " sense=", Settings.sense, " touch=", Settings.touch_scale)
	g.player.action("settings")
	for _f in 8:
		await get_tree().process_frame
	var sp = g.settings_panel
	print("SETTEST panel_opened=", sp != null and is_instance_valid(sp))
	Settings.touch_scale = 1.0
	var r100: float = g.hud.btn_r(g.hud.BUTTONS[0])
	Settings.touch_scale = 1.25
	var r125: float = g.hud.btn_r(g.hud.BUTTONS[0])
	print("SETTEST btn_radius 100%=", snappedf(r100, 0.1), " 125%=", snappedf(r125, 0.1))
	Settings.touch_scale = 1.2
	print("SETTEST panel rows=", sp.rows.size(), " quality_text=", sp.panel.get_node("val_quality").text, " volume_text=", sp.panel.get_node("val_volume").text)
	get_viewport().get_texture().get_image().save_png("/workspace/shots/settings.png")
	print("SETTEST_SHOT saved")
	Settings.quality = 2
	Settings.volume = 80
	Settings.sense = 1.0
	Settings.touch_scale = 1.0
	Settings.save_cfg()
	get_tree().quit()

# 22-12: عنوان السيرفر من النت + الكاش لو النت وقع
func _netcfg_run():
	print("NETCFG_START cached_url=", NetConfig.url, " state=", NetConfig.state)
	NetConfig.refresh()
	var waited := 0
	while NetConfig.state == "loading" and waited < 240:
		await get_tree().process_frame
		waited += 1
	print("NETCFG_ONLINE state=", NetConfig.state, " url=", NetConfig.url, " updated_at=", NetConfig.updated_at, " from=", NetConfig.from, " frames=", waited)
	NetConfig.tries = 0
	NetConfig.refresh("https://awlami-watch.invalid.example/net.json")
	waited = 0
	while NetConfig.state == "loading" and waited < 240:
		await get_tree().process_frame
		waited += 1
	print("NETCFG_OFFLINE state=", NetConfig.state, " url_still=", NetConfig.url, " usable=", NetConfig.server_url() != "")
	Net.open("client", "")
	print("NETCFG_JOIN status=", Net.status)
	get_tree().quit()

# 22-12: شخصية UAL — قياس وتصوير
func _ual_run():
	Net.start_match()
	for _w in 10:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	print("UAL count=", g.ual_characters.size())
	if g.ual_characters.is_empty():
		var t0b := Time.get_ticks_usec()
		var fb := 0
		while fb < 30:
			await get_tree().process_frame
			fb += 1
		var msb: float = (Time.get_ticks_usec() - t0b) / 1000.0 / float(fb)
		print("UAL_OFF frame_ms=", snappedf(msb, 1), " fps_equiv=", snappedf(1000.0 / maxf(msb, 0.01), 1))
		get_tree().quit()
		return
	var n = g.ual_characters[0]
	var cc2 := get_viewport().get_camera_3d()
	for cand in g.find_children("*", "GeometryInstance3D", true, false):
		var cp: Vector3 = cand.global_position
		var scr2: Vector2 = cc2.unproject_position(cp)
		if absf(scr2.x - 400.0) < 120.0 and absf(scr2.y - 150.0) < 80.0 and cand.visible:
			var mc = cand.mesh
			print("ORB name=", cand.name, " scr=", scr2, " d=", snappedf(cc2.global_position.distance_to(cp), 0.1), " cls=", (mc.get_class() if mc != null else "null"), " parent=", cand.get_parent().name)
	var ap = n.find_child("AnimationPlayer", true, false)
	var names: Array = ap.get_animation_list() if ap != null else []
	print("UAL anim_player=", ap != null, " clips=", names.size(), " first6=", names.slice(0, 6))
	if ap != null:
		var want := "Jog_Fwd"
		if not names.has(want):
			want = str(names[0]) if names.size() > 0 else ""
		ap.play(want)
		print("UAL playing=", want, " active=", ap.is_playing(), " current=", ap.current_animation)
	var t0 := Time.get_ticks_usec()
	var f := 0
	while f < 30:
		await get_tree().process_frame
		f += 1
	var ms: float = (Time.get_ticks_usec() - t0) / 1000.0 / float(f)
	print("UAL frame_ms=", snappedf(ms, 1), " fps_equiv=", snappedf(1000.0 / maxf(ms, 0.01), 1))
	pl.air = "ground"
	pl.first_person = false
	var target: Vector3 = n.global_position
	pl.global_position = target + Vector3(0, 1.2, 4.5)
	pl.yaw = PI
	pl.pitch = -0.05
	for _f in 20:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/ual.png")
	print("UAL_SHOT saved anim=", (ap.current_animation if ap != null else ""))
	get_tree().quit()

# 22-12: مجسم واقعي ملبَّس على هيكل UAL — هل بيتحرك؟
func _rigtest_run():
	Net.start_match()
	for _w in 10:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	var packed = load("res://models/char/ual/rigged_waistcoat.glb")
	print("RIG load=", packed != null)
	var n = packed.instantiate()
	g.add_child(n)
	var x := 24.0
	var z := 10.0
	pl.air = "ground"
	pl.first_person = false
	pl.global_position = Vector3(x, g.height_at(x, z) + 1.2, z)
	pl.yaw = 0.0
	pl.pitch = -0.38
	for _fw in 10:
		await get_tree().process_frame
	var cam0 := get_viewport().get_camera_3d()
	var fwd: Vector3 = -cam0.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	# 22-12: شبكة مجسمات عشان نلقط واحد في الكادر مهما كان اتجاه الكاميرا
	var right := Vector3(fwd.z, 0.0, -fwd.x)
	var spots: Array = []
	for dd in [4.0, 7.0, 10.0, 14.0, 18.0]:
		for off in [-2.0, 0.0, 2.0]:
			spots.append(pl.global_position + fwd * dd + right * off)
	var copies: Array = [n]
	for i in range(1, spots.size()):
		var c2 = packed.instantiate()
		g.add_child(c2)
		copies.append(c2)
	for i in spots.size():
		var sp: Vector3 = spots[i]
		copies[i].global_position = Vector3(sp.x, g.height_at(sp.x, sp.z) + 0.05, sp.z)
	var spot: Vector3 = spots[0]
	n.global_position = n.global_position
	print("RIG placed at=", n.global_position, " player=", pl.global_position)
	if OS.get_cmdline_user_args().has("--noarc"):
		var hid := 0
		for a3 in pl.arc_pts:
			if a3.visible:
				hid += 1
			a3.visible = false
		print("RIG arc_hidden=", hid, "/", pl.arc_pts.size())
	if OS.get_cmdline_user_args().has("--nomodels"):
		var hm := 0
		for c4 in copies:
			if c4.visible:
				hm += 1
			c4.visible = false
		print("RIG models_hidden=", hm)
	if OS.get_cmdline_user_args().has("--nobots"):
		var hidden := 0
		for f3 in g.fighters:
			if f3 != null and f3 != pl:
				f3.visible = false
				hidden += 1
		print("RIG bots_hidden=", hidden)
	# 22-12: تشخيص — نخفي أعمدة/صناديق اللوت ونشوف الكور الصفرا هتختفي ولا لأ
	if OS.get_cmdline_user_args().has("--noloot") and g.world != null:
		for mi in g.world.find_children("*", "MultiMeshInstance3D", true, false):
			mi.visible = false
		print("RIG loot_hidden=true")
	# 22-12: تشخيص الكور الصفرا — نخفي الـHUD بالكامل ونشوف الكورة هتفضل ولا لأ
	if OS.get_cmdline_user_args().has("--nohud") and g.hud != null:
		g.hud.visible = false
		print("RIG hud_hidden=true")
	# 22-12: نجبر تصويب القنبلة عشان نتأكد إن القوس لسه بيشتغل وقت المسك
	if OS.get_cmdline_user_args().has("--nadeaim") and pl != null:
		pl.nade_aim = true
		print("RIG nade_aim=true")
	# 22-12: إخفاء أي سبرايت/ليبل/جزيئات في العالم (مش مجسمات) — مرشح تاني للكور
	if OS.get_cmdline_user_args().has("--nosprites"):
		var hs := 0
		for nd in get_tree().get_root().find_children("*", "Sprite3D", true, false) + get_tree().get_root().find_children("*", "Label3D", true, false) + get_tree().get_root().find_children("*", "GPUParticles3D", true, false) + get_tree().get_root().find_children("*", "CPUParticles3D", true, false):
			if nd.visible:
				hs += 1
			nd.visible = false
		print("RIG sprites_hidden=", hs)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		print("RIG cam=", cam.global_position, " screen=", cam.unproject_position(n.global_position + Vector3(0,1,0)), " fwd=", -cam.global_transform.basis.z)
	var ap = n.find_child("AnimationPlayer", true, false)
	var names: Array = ap.get_animation_list() if ap != null else []
	print("RIG clips=", names.size(), " has_idle=", names.has("Idle"), " has_jog=", names.has("Jog_Fwd"))
	var mi = n.find_children("*", "MeshInstance3D", true, false)
	print("RIG meshes=", mi.size())
	for m in mi:
		var mat = m.get_active_material(0)
		var tex = "-"
		if mat != null and mat is StandardMaterial3D:
			var t = mat.albedo_texture
			tex = (t.resource_path if t != null else "NO_TEXTURE")
		print("RIG skel=", m.skeleton, " skel_ok=", (m.get_node_or_null(m.skeleton) != null), " vis=", m.visible, " nvis=", n.visible)
		var c1 := get_viewport().get_camera_3d()
		print("RIG mpos=", m.global_position, " npos=", n.global_position, " scr=", c1.unproject_position(m.global_position + Vector3(0,1,0)), " dist=", c1.global_position.distance_to(m.global_position), " layers=", m.layers, " cam_mask=", c1.cull_mask)
		print("RIG mesh=", m.name, " mat=", (mat.resource_name if mat != null else "none"), " albedo=", tex, " aabb=", m.get_aabb().size, " gscale=", m.global_transform.basis.get_scale())
	if ap != null and names.size() > 0:
		var want := "Jog_Fwd" if names.has("Jog_Fwd") else str(names[0])
		ap.play(want)
		print("RIG playing=", want)
	# 22-12: إثبات إن الحركة بتحرّك الهيكل فعلًا — مش بس إن الكليب متسجل في الملف
	if OS.get_cmdline_user_args().has("--motion"):
		var sk = n.find_child("Skeleton3D", true, false)
		if sk == null:
			print("RIG motion NO_SKELETON")
		else:
			var cnt: int = sk.get_bone_count()
			var b0 := -1
			for i in cnt:
				var bn := String(sk.get_bone_name(i)).to_lower()
				if bn.find("hand") >= 0 or bn.find("arm") >= 0:
					b0 = i
					break
			if b0 < 0:
				b0 = int(cnt / 2)
			var snap: Array = []
			for i in cnt:
				snap.append(sk.get_bone_global_pose(i).origin)
			var p1: Vector3 = sk.get_bone_global_pose(b0).origin
			for _mf in 12:
				await get_tree().process_frame
			var p2: Vector3 = sk.get_bone_global_pose(b0).origin
			var moved := 0
			var maxd := 0.0
			for i in cnt:
				var d: float = (sk.get_bone_global_pose(i).origin - snap[i]).length()
				if d > 0.001:
					moved += 1
				maxd = maxf(maxd, d)
			print("RIG motion bone=", sk.get_bone_name(b0), " idx=", b0, " delta=", (p2 - p1).length())
			print("RIG motion bones_moved=", moved, "/", cnt, " max_delta=", maxd, " anim=", ap.current_animation, " at=", ap.current_animation_position)
	for _f in 12:
		await get_tree().process_frame
	for _f in 16:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/rigtest.png")
	print("RIG_SHOT saved")
	get_tree().quit()

# 22-12: عرض أصول world-kit الحقيقية في المشهد — القياس المطلوب: كام واحد استورد
# وكام واحد ظهر فعلًا، ولقطة من مسار اللعبة.
func _assetdemo_run():
	Net.start_match()
	await get_tree().process_frame
	await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.air = "ground"
	var base: Vector3 = Vector3(64, g.height_at(64, 28), 28)
	pl.global_position = base + Vector3(0, 1.0, 16.0)
	pl.pitch = -0.02
	var dir := DirAccess.open("res://models/buildings")
	var glbs: Array = []
	if dir != null:
		for f in dir.get_files():
			if f.ends_with(".glb"):
				glbs.append(f)
	glbs.sort()
	print("ASSETDEMO glb_on_disk=", glbs.size())
	var shown := 0
	var i := 0
	for f in glbs:
		if i >= 6:
			break
		var ps: PackedScene = load("res://models/buildings/" + String(f))
		if ps == null:
			continue
		var n = ps.instantiate()
		g.add_child(n)
		var px: float = 64.0 - 15.0 + float(i) * 6.0
		n.global_position = Vector3(px, g.height_at(px, 28.0), 28.0)
		shown += 1
		i += 1
	print("ASSETDEMO shown=", shown)
	for _k in 40:
		await get_tree().process_frame
	# 22-12: بناء العالم بيشتغل async ويمكن يمسح أطفال المشهد — بنضيف الأفاتار بعد ما يستقر
	# وبنطبع عدد أطفال المشهد قبل وبعد عشان نتأكد إنه مش بيتشال.
	print("ASSETDEMO children_before=", g.get_child_count())
	# 22-12: أفاتار عسكري Rocketbox (Military_Male_01) — خامات color+normal متوصّلة
	# في الـGLB نفسه (مفيش material override)، وأنيميشن وقوف حقيقي من مكتبة Rocketbox.
	var av: PackedScene = load("res://models/char/rocketbox/Male_Adult_03.glb")
	if av != null:
		var an = av.instantiate()
		g.add_child(an)
		an.rotation_degrees = Vector3(0, 0, 0)
		an.global_position = Vector3(64.0 + 1.3, g.height_at(64.0 + 1.3, 40.0), 40.0)
		print("ASSETDEMO avatar=ok pos=", an.global_position)
		var meshes := 0
		var aabb := AABB()
		var first := true
		var texs := 0
		for m in an.find_children("*", "MeshInstance3D", true, false):
			meshes += 1
			var mi := m as MeshInstance3D
			var bb: AABB = mi.get_aabb()
			if first:
				aabb = bb
				first = false
			else:
				aabb = aabb.merge(bb)
			# عدّ الخامات المتوصّلة فعلاً (مش override)
			for si in mi.mesh.get_surface_count():
				var mat = mi.get_active_material(si)
				if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
					texs += 1
					print("ASSETDEMO surf", si, " mat=", mat.resource_name, " tex=", (mat as BaseMaterial3D).albedo_texture.resource_path.get_file())
				else:
					print("ASSETDEMO surf", si, " mat=", mat.resource_name if mat else "null", " tex=NONE")
		print("ASSETDEMO avatar_meshes=", meshes, " textured_surfaces=", texs, " aabb_size=", aabb.size)
		for sk in an.find_children("*", "Skeleton3D", true, false):
			print("ASSETDEMO skeleton name=", sk.name, " bones=", (sk as Skeleton3D).get_bone_count())
		for ap in an.find_children("*", "AnimationPlayer", true, false):
			var apx := ap as AnimationPlayer
			print("ASSETDEMO animplayer=", apx.get_animation_list())
			if apx.has_animation("walk"):
				apx.play("walk")
				apx.seek(0.0, true)
				print("ASSETDEMO playing=walk len=", apx.get_animation("walk").length)
				for _k in 24:
					await get_tree().process_frame
				print("ASSETDEMO idle_pos=", apx.current_animation_position)
	else:
		print("ASSETDEMO avatar=FAILED")
	print("ASSETDEMO children_after=", g.get_child_count())
	for _k in 20:
		await get_tree().process_frame
	print("ASSETDEMO children_later=", g.get_child_count())
	get_viewport().get_texture().get_image().save_png("/workspace/shots/assets1.png")
	print("ASSETDEMO saved shots/assets1.png")

# 22-12: مشهد كامل بيد واحدة — من الشاشة الرئيسية للهبوط، لقطة لكل مرحلة، 844×390
func _stages_run():
	for _f in 40:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/stage1_menu.png")
	print("STAGES 1_menu saved")
	Net.start_match()
	for _w in 10:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	pl.first_person = false
	pl.global_position = Vector3(20, g.height_at(20, 20) + 140.0, 20)
	pl.air = "fall"
	pl.chute_mesh.visible = false
	for _f in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/stage2_fall.png")
	print("STAGES 2_fall alt=", snappedf(pl.global_position.y - g.height_at(pl.global_position.x, pl.global_position.z), 0.1), " state=", pl.air)
	pl.open_chute()
	for _f in 16:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/stage3_chute.png")
	print("STAGES 3_chute alt=", snappedf(pl.global_position.y - g.height_at(pl.global_position.x, pl.global_position.z), 0.1), " canopy=", pl.chute_mesh.visible)
	pl.global_position.y = g.height_at(pl.global_position.x, pl.global_position.z) + 3.0
	var f := 0
	while pl.air != "ground" and f < 200:
		await get_tree().process_frame
		f += 1
	for _f in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/workspace/shots/stage4_land.png")
	print("STAGES 4_land frames=", f, " state=", pl.air)
	get_tree().quit()

# 22-12: شخصية بتمشي في شارع حقيقي من بيانات مساكن السلام (OSM)
func _closest_on_poly(poly: Array, p: Vector3) -> Vector3:
	var best := 1.0e9
	var bp := Vector3.ZERO
	for i in range(poly.size() - 1):
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[i + 1]
		var ab := b - a
		var t := 0.0
		if ab.length_squared() > 0.0001:
			t = clamp((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var q := a + ab * t
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d < best:
			best = d
			bp = q
	return bp


func _dist_to_poly(poly: Array, p: Vector3) -> float:
	# 22-12: مسافة أفقية من نقطة لمركز الشارع (أقرب نقطة على الخط المتعدد)
	var best := 1.0e9
	for i in range(poly.size() - 1):
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[i + 1]
		var ab := b - a
		var t := 0.0
		if ab.length_squared() > 0.0001:
			t = clamp((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var q := a + ab * t
		best = min(best, Vector2(p.x - q.x, p.z - q.z).length())
	return best


func _street_pt(poly: Array, dist: float) -> Array:
	var acc := 0.0
	for i in range(poly.size() - 1):
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[i + 1]
		var seg := a.distance_to(b)
		if seg < 0.001:
			continue
		if acc + seg >= dist:
			var t := (dist - acc) / seg
			return [a.lerp(b, t), (b - a).normalized()]
		acc += seg
	var last: Vector3 = poly[poly.size() - 1]
	var prev: Vector3 = poly[poly.size() - 2]
	return [last, (last - prev).normalized()]


func _street_cam(cam: Camera3D, an: Node3D, fwd: Vector3):
	# 22-12: كاميرا فوق الكتف — ٥٫٥ م ورا و٢٫٥ م فوق مع إزاحة نص متر لليمين
	var right := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	cam.global_position = an.global_position - fwd * 5.5 + right * 0.9 + Vector3(0, 2.5, 0)
	cam.look_at(an.global_position + fwd * 4.0 + Vector3(0, 1.35, 0), Vector3.UP)


func _street_run():
	Net.start_match()
	for _w in 10:
		await get_tree().process_frame
	var g = Net.game
	var pl = g.player
	var f = FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	# اختيار أحسن نقطة في الخريطة كلها: أكتر مباني حواليها
	var bx := PackedFloat32Array()
	var bz := PackedFloat32Array()
	for bd0 in d["buildings"]:
		bx.append(float(bd0["center"][0]))
		bz.append(float(bd0["center"][1]))
	var nbn := bx.size()
	var best = null
	var best_i0 := 0
	var best_cnt0 := -1
	for r in d["roads"]:
		var rp: Array = r["pts"]
		var step: int = max(1, int(rp.size() / 10))
		for i in range(0, rp.size(), step):
			var qx := float(rp[i][0])
			var qz := float(rp[i][1])
			var cnt := 0
			for j in range(nbn):
				var dx := qx - bx[j]
				var dz := qz - bz[j]
				if dx * dx + dz * dz < 3600.0:
					cnt += 1
			if cnt > best_cnt0:
				best_cnt0 = cnt
				best = r
				best_i0 = i
	print("STREET picked road=", best.get("name"), " point=", best_i0, " buildings_within_60m=", best_cnt0)
	var poly: Array = []
	for q in best["pts"]:
		poly.append(Vector3(float(q[0]), 0.0, float(q[1])))
	var total := 0.0
	for i in range(poly.size() - 1):
		total += (poly[i] as Vector3).distance_to(poly[i + 1])
	print("STREET name=", best.get("name"), " len_m=", snappedf(total, 0.1), " pts=", poly.size())

	# ١) التضاريس off — الشارع هو الأرض
	for nm in ["world", "zone_wall", "plane", "hud"]:
		var nd = g.get(nm)
		if nd != null:
			nd.visible = false
			print("STREET hide ", nm, " visible=", nd.visible)
	var we2 = g.env_node.get("world_env")
	if we2 != null and we2.environment != null:
		we2.environment.tonemap_exposure = 1.0
		print("STREET exposure=", we2.environment.tonemap_exposure)
		var skyk := "day"
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--sky="):
				skyk = a.substr(6)
		var env2 = we2.environment
		if env2.sky != null and env2.sky.sky_material is PanoramaSkyMaterial:
			var pano2 = env2.sky.sky_material as PanoramaSkyMaterial
			var sp := "res://textures/sky_day.hdr"
			if skyk == "dusk":
				sp = "res://textures/sky_day.hdr"
			elif skyk == "old":
				sp = "res://textures/sky_day.hdr"
			var t2 = load(sp)
			if t2 != null:
				pano2.panorama = t2
				print("STREET sky=", sp, " ok=", pano2.panorama != null)
			else:
				print("STREET sky FAILED ", sp)
	var rig = pl.get("rig")
	if rig != null:
		rig.visible = false

	# ٢) الأرض: مستوى كبير متمركز على الشارع نفسه مش على أصل الخريطة
	var mid := Vector3.ZERO
	for q in poly:
		mid += q
	mid /= float(poly.size())
	print("STREET mid=", mid, " origin_dist=", snappedf(mid.length(), 0.1))
	var plane := PlaneMesh.new()
	plane.size = Vector2(4000, 4000)
	var pmi := MeshInstance3D.new()
	pmi.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.62, 0.62, 0.58)
	gm.roughness = 1.0
	var gtex = load("res://textures/terrain/Ground037_color.jpg")
	if gtex != null:
		gm.albedo_texture = gtex
		gm.uv1_scale = Vector3(400, 400, 1)
		print("STREET ground_tex=", gtex.resource_path)
	pmi.material_override = gm
	var acc_d := 0.0
	for i in range(min(best_i0, poly.size() - 1)):
		acc_d += (poly[i] as Vector3).distance_to(poly[i + 1])
	print("STREET start_at_m=", snappedf(acc_d, 0.1))
	var st0 := _street_pt(poly, acc_d)
	var p0v: Vector3 = st0[0]
	pmi.position = Vector3(p0v.x, 0.0, p0v.z)
	g.add_child(pmi)
	print("STREET ground_plane y=", pmi.position.y, " size=", plane.size.x, " flat=true")
	print("STREET ground_center=", pmi.position, " size=", plane.size)

	# ٣) شريط الشارع من نقاط OSM
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.20, 0.20, 0.21)
	rm.roughness = 1.0
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rtex = load("res://textures/pbr/aerial_mud_1_diff_1k.jpg")
	if rtex != null:
		rm.albedo_texture = rtex
		print("STREET road_tex=", rtex.resource_path, " w=", rtex.get_width())
	var rnrm = load("res://textures/pbr/aerial_mud_1_nor_gl_1k.jpg")
	if rnrm != null:
		rm.normal_enabled = true
		rm.normal_texture = rnrm
		rm.normal_scale = 0.35
		print("STREET road_normal=", rnrm.resource_path)
	var rrgh = load("res://textures/pbr/aerial_mud_1_rough_1k.jpg")
	if rrgh != null:
		pass
	mi.material_override = rm
	# 22-12: عرض الشارع من نوع الطريق في البيانات (tertiary ١٥ · residential ١٠ · service ٦ · footway ٣ · غيرهم ٨)
	var road_w := float(best.get("width_m", 8.0))
	var half := road_w * 0.5
	print("STREET road_type=", best.get("type"), " width_m=", road_w, " half=", half)
	var segs := 0
	for i in range(poly.size() - 1):
		var a: Vector3 = poly[i] + Vector3(0, 0.05, 0)
		var b: Vector3 = poly[i + 1] + Vector3(0, 0.05, 0)
		var dir := b - a
		if dir.length() < 0.1:
			continue
		dir = dir.normalized()
		var side := Vector3(-dir.z, 0, dir.x) * half
		var alen := a.distance_to(b) / 9.0
		var w2 := half / 4.5
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		im.surface_set_uv(Vector2(0, 0))
		im.surface_add_vertex(a - side)
		im.surface_set_uv(Vector2(w2, 0))
		im.surface_add_vertex(a + side)
		im.surface_set_uv(Vector2(w2, alen))
		im.surface_add_vertex(b + side)
		im.surface_set_uv(Vector2(0, 0))
		im.surface_add_vertex(a - side)
		im.surface_set_uv(Vector2(w2, alen))
		im.surface_add_vertex(b + side)
		im.surface_set_uv(Vector2(0, alen))
		im.surface_add_vertex(b - side)
		im.surface_end()
		segs += 1
	g.add_child(mi)
	print("STREET road_segments=", segs, " half_w=", half, " aabb=", im.get_aabb(), " surf=", im.get_surface_count())

	# أرصفة على الجنبين — PavingStones131
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.52, 0.50, 0.47)
	smat.roughness = 0.9
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sc_tex = load("res://textures/pbr/aerial_grass_rock_diff_1k.jpg")
	if sc_tex != null:
		smat.albedo_texture = sc_tex
		print("STREET walk_tex=", sc_tex.resource_path, " w=", sc_tex.get_width())
	var sn_tex = load("res://textures/pbr/aerial_grass_rock_nor_gl_1k.jpg")
	if sn_tex != null:
		smat.normal_enabled = true
		smat.normal_texture = sn_tex
	var sim := ImmediateMesh.new()
	var smi := MeshInstance3D.new()
	smi.mesh = sim
	smi.material_override = smat
	g.add_child(smi)
	var sw := 3.0
	var nwalks := 0
	for i in range(poly.size() - 1):
		var a3: Vector3 = poly[i]
		var b3: Vector3 = poly[i + 1]
		var d3 := b3 - a3
		if d3.length() < 0.1:
			continue
		d3 = d3.normalized()
		var sd := Vector3(-d3.z, 0, d3.x)
		var alen3 := a3.distance_to(b3) / 6.0
		for sgn in [-1.0, 1.0]:
			# 22-12: رصيف بارتفاع ٠٫١٦ م + وجه عمودي (كان سطح عايم على ٠٫٠٩)
			var curbh := 0.14
			# 22-12: الرصيف كان غاطس في التضاريس — بقى بيتظبط على ارتفاع الأرض عند نص القطعة
			var mw: Vector3 = (a3 + b3) * 0.5
			var basew: float = 0.0
			var i0: Vector3 = a3 + sd * half * sgn + Vector3(0, basew + curbh, 0)
			var i1: Vector3 = a3 + sd * (half + sw) * sgn + Vector3(0, basew + curbh, 0)
			var i2: Vector3 = b3 + sd * (half + sw) * sgn + Vector3(0, basew + curbh, 0)
			var i3: Vector3 = b3 + sd * half * sgn + Vector3(0, basew + curbh, 0)
			sim.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			sim.surface_set_uv(Vector2(0, 0))
			sim.surface_add_vertex(i0)
			sim.surface_set_uv(Vector2(sw / 6.0, 0))
			sim.surface_add_vertex(i1)
			sim.surface_set_uv(Vector2(sw / 6.0, alen3))
			sim.surface_add_vertex(i2)
			sim.surface_set_uv(Vector2(0, 0))
			sim.surface_add_vertex(i0)
			sim.surface_set_uv(Vector2(sw / 6.0, alen3))
			sim.surface_add_vertex(i2)
			sim.surface_set_uv(Vector2(0, alen3))
			sim.surface_add_vertex(i3)
			sim.surface_end()
			# وجه الرصيف العمودي من ٠ لـ٠٫١٦
			var c0: Vector3 = a3 + sd * half * sgn + Vector3(0, basew, 0)
			var c1: Vector3 = b3 + sd * half * sgn + Vector3(0, basew, 0)
			sim.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			sim.surface_set_uv(Vector2(0, 0))
			sim.surface_add_vertex(c0)
			sim.surface_set_uv(Vector2(alen3, 0))
			sim.surface_add_vertex(c1)
			sim.surface_set_uv(Vector2(alen3, curbh))
			sim.surface_add_vertex(c1 + Vector3(0, curbh, 0))
			sim.surface_set_uv(Vector2(0, 0))
			sim.surface_add_vertex(c0)
			sim.surface_set_uv(Vector2(alen3, curbh))
			sim.surface_add_vertex(c1 + Vector3(0, curbh, 0))
			sim.surface_set_uv(Vector2(0, curbh))
			sim.surface_add_vertex(c0 + Vector3(0, curbh, 0))
			sim.surface_end()
			nwalks += 1
	print("STREET walkways=", nwalks, " width=", sw)

	# 22-12: بلكونات مجسمة — بلاطة + درابزين على واجهات المباني القريبة
	var kmat := StandardMaterial3D.new()
	kmat.vertex_color_use_as_albedo = true
	kmat.roughness = 0.9
	kmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var kmesh := ImmediateMesh.new()
	var kmi := MeshInstance3D.new()
	kmi.mesh = kmesh
	kmi.material_override = kmat
	g.add_child(kmi)
	var nbal := 0
	kmesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for bd in d["buildings"]:
		var cc3: Array = bd["center"]
		var cv3 := Vector3(float(cc3[0]), 0.0, float(cc3[1]))
		# 22-12: البلكونات على المباني في نطاق ٣٢٠ م — أبعد من كده مش باين في الكادر وبيكلّف مثلثات
		if cv3.distance_to(p0v) > 320.0:
			continue
		var pp3: Array = bd["poly"]
		if pp3.size() < 3:
			continue
		var fl: int = int(bd.get("floors", 4))
		var bseed: int = int(bd["id"]) % 7
		for i in range(pp3.size() - 1):
			var a5 := Vector3(float(pp3[i][0]), 0.0, float(pp3[i][1]))
			var b5 := Vector3(float(pp3[i + 1][0]), 0.0, float(pp3[i + 1][1]))
			var seg5 := b5 - a5
			var L5 := seg5.length()
			if L5 < 4.0:
				continue
			var dir5 := seg5 / L5
			var nrm5 := Vector3(seg5.z, 0.0, -seg5.x).normalized()
			if (a5 + nrm5 * 0.5).distance_to(cv3) < a5.distance_to(cv3):
				nrm5 = -nrm5
			var nb_slots: int = int(floor(L5 / 5.0))
			if nb_slots < 1:
				nb_slots = 1
			for f5 in range(1, fl):
				if (f5 + bseed) % 2 != 0:
					continue
				for k5 in range(nb_slots):
					var t5: float = (float(k5) + 0.5) / float(nb_slots)
					# 22-12: _add_box بياخد size.x على المحور العمودي (r) وsize.z على fwd
					# فالبلاطة: ٢٫٢ على الحيطة (fwd) × ٠٫٩ نازلة في الشارع (r)
					var c5: Vector3 = a5 + seg5 * t5 + nrm5 * 0.45
					var y5: float = float(f5) * 3.2
					var fwd5 := Vector3(dir5.x, 0, dir5.z)
					kmesh.surface_set_color(Color(0.86, 0.84, 0.80))
					_add_box(kmesh, c5 + Vector3(0, y5, 0), Vector3(0.9, 0.18, 2.2), fwd5)
					kmesh.surface_set_color(Color(0.66, 0.68, 0.70))
					_add_box(kmesh, c5 + Vector3(0, y5 + 0.55, 0) + nrm5 * 0.40, Vector3(0.08, 0.9, 2.2), fwd5)
					if cv3.distance_to(p0v) < 90.0:
						for sg5 in [-1.0, 1.0]:
							_add_box(kmesh, c5 + fwd5 * (sg5 * 1.06) + Vector3(0, y5 + 0.55, 0), Vector3(0.9, 0.9, 0.08), fwd5)
					nbal += 1
	kmesh.surface_end()
	print("STREET balconies=", nbal, " tris=", kmesh.get_faces().size())

	# 22-12: أعمدة نور على الشارع كل ٢٥ م بالتبادل على الجنبين
	var lmat := StandardMaterial3D.new()
	lmat.vertex_color_use_as_albedo = true
	lmat.roughness = 0.6
	var lmesh := ImmediateMesh.new()
	var lmi := MeshInstance3D.new()
	lmi.mesh = lmesh
	lmi.material_override = lmat
	g.add_child(lmi)
	var nlamp := 0
	lmesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var ldist := maxf(4.0, acc_d - 25.0)
	var lside := 1.0
	while ldist < acc_d + 130.0:
		var sp6 := _street_pt(poly, ldist)
		var cp6: Vector3 = sp6[0]
		var cf6: Vector3 = sp6[1].normalized()
		var side6 := Vector3(-cf6.z, 0.0, cf6.x) * lside * (half + 0.6)
		var base6: Vector3 = cp6 + side6
		lmesh.surface_set_color(Color(0.30, 0.31, 0.33))
		_add_box(lmesh, base6 + Vector3(0, 2.6, 0), Vector3(0.14, 5.2, 0.14), Vector3(cf6.x, 0, cf6.z))
		lmesh.surface_set_color(Color(0.95, 0.90, 0.72))
		var inward := Vector3(-side6.x, 0.0, -side6.z).normalized() * 0.55
		_add_box(lmesh, base6 + Vector3(0, 5.25, 0) + inward, Vector3(0.7, 0.18, 0.32), Vector3(cf6.x, 0, cf6.z))
		nlamp += 1
		lside = -lside
		ldist += 25.0
	lmesh.surface_end()
	print("STREET lamps=", nlamp, " tris=", lmesh.get_faces().size())

	# 22-12: حاجات الشارع — صناديق زبالة كل ٤٥ م + لافتات كل ٦٥ م
	var pmat9 := StandardMaterial3D.new()
	pmat9.vertex_color_use_as_albedo = true
	pmat9.roughness = 0.75
	var pmesh9 := ImmediateMesh.new()
	var pmi9 := MeshInstance3D.new()
	pmi9.mesh = pmesh9
	pmi9.material_override = pmat9
	g.add_child(pmi9)
	var nbins9 := 0
	var nsigns9 := 0
	pmesh9.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var bdist := acc_d - 20.0
	var bside := -1.0
	while bdist < acc_d + 120.0:
		var sp7 := _street_pt(poly, bdist)
		var cp7: Vector3 = sp7[0]
		var cf7: Vector3 = sp7[1].normalized()
		var sd7 := Vector3(-cf7.z, 0.0, cf7.x) * bside * (half + 2.4)
		var bp: Vector3 = cp7 + sd7 + Vector3(0, 0.16, 0)
		pmesh9.surface_set_color(Color(0.18, 0.32, 0.22))
		_add_box(pmesh9, bp + Vector3(0, 0.45, 0), Vector3(0.52, 0.9, 0.52), Vector3(cf7.x, 0, cf7.z))
		pmesh9.surface_set_color(Color(0.12, 0.22, 0.15))
		_add_box(pmesh9, bp + Vector3(0, 0.95, 0), Vector3(0.58, 0.1, 0.58), Vector3(cf7.x, 0, cf7.z))
		nbins9 += 1
		bside = -bside
		bdist += 45.0
	pmesh9.surface_end()
	var smesh9 := ImmediateMesh.new()
	var smi9 := MeshInstance3D.new()
	smi9.mesh = smesh9
	smi9.material_override = pmat9
	g.add_child(smi9)
	smesh9.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var sdist := acc_d - 8.0
	var sside := 1.0
	while sdist < acc_d + 120.0:
		var sp8 := _street_pt(poly, sdist)
		var cp8: Vector3 = sp8[0]
		var cf8: Vector3 = sp8[1].normalized()
		var sd8 := Vector3(-cf8.z, 0.0, cf8.x) * sside * (half + 2.6)
		var sp8p: Vector3 = cp8 + sd8 + Vector3(0, 0.16, 0)
		smesh9.surface_set_color(Color(0.35, 0.36, 0.38))
		_add_box(smesh9, sp8p + Vector3(0, 1.4, 0), Vector3(0.09, 2.8, 0.09), Vector3(cf8.x, 0, cf8.z))
		smesh9.surface_set_color(Color(0.10, 0.28, 0.55))
		_add_box(smesh9, sp8p + Vector3(0, 2.55, 0), Vector3(0.06, 0.62, 0.9), Vector3(cf8.x, 0, cf8.z))
		smesh9.surface_set_color(Color(0.92, 0.92, 0.90))
		_add_box(smesh9, sp8p + Vector3(0, 2.55, 0), Vector3(0.03, 0.30, 0.62), Vector3(cf8.x, 0, cf8.z))
		nsigns9 += 1
		sside = -sside
		sdist += 65.0
	smesh9.surface_end()
	print("STREET bins=", nbins9, " signs=", nsigns9, " tris=", pmesh9.get_faces().size() + smesh9.get_faces().size())

	# 22-12: شجر على الأرصفة الحقيقية (footway) — كل ٨–١٢ م
	var tree_scene = load("res://models/sal/q-trees-pine-1.glb")
	var trng := RandomNumberGenerator.new()
	trng.seed = 5150
	var ntree := 0
	var nfoot := 0
	for r in d["roads"]:
		if String(r.get("type")) != "footway":
			continue
		var rp: Array = r["pts"]
		var used := false
		for i in range(rp.size() - 1):
			var a := Vector3(float(rp[i][0]), 0.0, float(rp[i][1]))
			var b := Vector3(float(rp[i + 1][0]), 0.0, float(rp[i + 1][1]))
			if a.distance_to(p0v) > 350.0 and b.distance_to(p0v) > 350.0:
				continue
			var seg := b - a
			var L := seg.length()
			if L < 2.0:
				continue
			var dir := seg / L
			var sidev := Vector3(-dir.z, 0.0, dir.x)
			var t := trng.randf_range(8.0, 12.0)
			while t < L:
				var p := a + dir * t + sidev * trng.randf_range(-0.6, 0.6)
				if tree_scene != null:
					var tr = tree_scene.instantiate()
					g.add_child(tr)
					tr.global_position = Vector3(p.x, 0.05, p.z)
					tr.rotation.y = trng.randf() * TAU
					var s3 := trng.randf_range(0.85, 1.25)
					tr.scale = Vector3(s3, s3, s3)
					ntree += 1
					used = true
				t += trng.randf_range(8.0, 12.0)
		if used:
			nfoot += 1
	print("STREET trees=", ntree, " footways_used=", nfoot, " tree_scene=", tree_scene != null)

	# 22-12: عربيات على residential/tertiary بس — على مسار الطريق نفسه
	var V = load("res://scripts/vehicle.gd")
	var cars: Array = []
	# 22-12: عربيتين على الشارع اللي بنمشي فيه
	for off in [18.0, -22.0]:
		var sp0 := _street_pt(poly, acc_d + off)
		var cp0: Vector3 = sp0[0]
		var cf0: Vector3 = sp0[1].normalized()
		var side0 := Vector3(-cf0.z, 0.0, cf0.x)
		var c0 = V.new()
		g.add_child(c0)
		var st0b: Vector3 = cp0 + side0 * (half * 0.5) + Vector3(0, 0.35, 0)
		c0.global_position = st0b
		c0.rotation.y = atan2(cf0.x, cf0.z)
		# 22-12: العربية اللي ورا الكاميرا تبدأ على ١٤ م من بداية مسارها — بتعدّي الشخصية في الفيديو
		var t_start := 14.0 if off < 0.0 else 0.0
		cars.append({"n": c0, "a": cp0, "b": cp0 + cf0 * 40.0, "len": 40.0, "dir": cf0, "side": side0, "w": half * 2.0, "t": t_start, "spd": 5.5})
	for r in d["roads"]:
		if cars.size() >= 14:
			break
		var ty := String(r.get("type"))
		if ty != "residential" and ty != "tertiary":
			continue
		var rp2: Array = r["pts"]
		for i in range(rp2.size() - 1):
			var a2 := Vector3(float(rp2[i][0]), 0.0, float(rp2[i][1]))
			var b2 := Vector3(float(rp2[i + 1][0]), 0.0, float(rp2[i + 1][1]))
			if a2.distance_to(p0v) > 120.0 and b2.distance_to(p0v) > 120.0:
				continue
			var seg2 := b2 - a2
			if seg2.length() < 8.0:
				continue
			var c = V.new()
			g.add_child(c)
			var d2 := seg2.normalized()
			var side2 := Vector3(-d2.z, 0.0, d2.x)
			var start: Vector3 = a2 + side2 * (float(r.get("width_m", 10.0)) * 0.25) + Vector3(0, 0.35, 0)
			c.global_position = start
			c.rotation.y = atan2(d2.x, d2.z)
			cars.append({"n": c, "a": a2, "b": b2, "len": seg2.length(), "dir": d2, "side": side2,
				"w": float(r.get("width_m", 10.0)), "t": 2.0, "spd": 5.5})
			break
	print("STREET cars=", cars.size())

	# ٤) الشخصية
	var use_rig := OS.get_cmdline_user_args().has("--rig")
	# 22-12: --char=<path> لاختبار العزل — حمّل موديل مجهّز تاني في نفس المشهد
	var char_path := "res://models/char/rocketbox/Male_Adult_04.glb" if use_rig else "res://models/char/rocketbox/Male_Adult_05.glb"
	for a10 in OS.get_cmdline_user_args():
		if a10.begins_with("--char="):
			char_path = a10.substr(7)
			if not char_path.begins_with("res://"):
				char_path = "res://" + char_path
	print("STREET char_path=", char_path)
	var av: PackedScene = load(char_path)
	var an = av.instantiate()
	g.add_child(an)
	var st := _street_pt(poly, acc_d)
	var p0: Vector3 = st[0]
	var fwd: Vector3 = st[1]
	# 22-12 (قرار main ٤:٣٠): اللاعب على الرصيف مش في نص الشارع
	var sd_p := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	an.global_position = p0 + sd_p * (half + 1.6) + Vector3(0, 0.32, 0)
	an.look_at(an.global_position - fwd, Vector3.UP)
	print("STREET player_lat=", snappedf(half + 1.6, 2), " pos=", an.global_position)

	# 22-12: ناس في الشارع — ١٠ شخصيات على الرصيف بتمشي في الاتجاهين
	var npeds := 0
	if OS.get_cmdline_user_args().has("--peds"):
		var prng := RandomNumberGenerator.new()
		prng.seed = 771
		var peds := 10
		for a12 in OS.get_cmdline_user_args():
			if a12.begins_with("--pedn="):
				peds = int(a12.substr(7))
		for pi in range(peds):
			var pd = av.instantiate()
			g.add_child(pd)
			var pd_d: float = acc_d + 6.0 + float(pi) * 7.0 + prng.randf_range(-2.0, 2.0)
			var pst := _street_pt(poly, pd_d)
			var ppos: Vector3 = pst[0]
			var pfw: Vector3 = pst[1].normalized()
			var psd: Vector3 = Vector3(-pfw.z, 0.0, pfw.x)
			var sgn2 := 1.0 if (pi % 2 == 0) else -1.0
			var flatp: Vector3 = ppos + psd * sgn2 * (half + 1.6)
			pd.global_position = flatp + Vector3(0, 0.16, 0)
			if pi < 3:
				print("PEDCHK i=", pi, " d=", snappedf(pd_d, 1), " lat=", snappedf(half + 1.6, 2), " half=", half, " pos=", pd.global_position, " center=", ppos)
			pd.look_at(pd.global_position - pfw * sgn2, Vector3.UP)
			var apl2: Array = pd.find_children("*", "AnimationPlayer", true, false)
			if apl2.size() > 0:
				var pap: AnimationPlayer = apl2[0]
				var wnm: String = pap.get_animation_list()[0]
				for nm2 in pap.get_animation_list():
					if String(nm2).to_lower().contains("walk"):
						wnm = nm2
						break
				pap.play(wnm)
				pap.seek(prng.randf() * 1.0, true)
			npeds += 1
		print("STREET peds=", npeds)
	await get_tree().process_frame
	var meshes: Array = []
	if an is MeshInstance3D:
		meshes.append(an)
	meshes.append_array(an.find_children("*", "MeshInstance3D", true, false))
	var ab: AABB = AABB()
	var first := true
	for m in meshes:
		var mm = m as MeshInstance3D
		if mm.mesh == null:
			continue
		var loc: AABB = mm.transform * mm.get_aabb()
		ab = loc if first else ab.merge(loc)
		first = false
		for si in mm.mesh.get_surface_count():
			var mt = mm.get_active_material(si)
			var txn := "NONE"
			if mt is StandardMaterial3D and (mt as StandardMaterial3D).albedo_texture != null:
				txn = (mt as StandardMaterial3D).albedo_texture.resource_path
			print("STREET mat ", mm.name, "#", si, " mat=", mt.resource_name if mt != null else "null", " tex=", txn)
	print("STREET char meshes=", meshes.size(), " aabb_size=", ab.size, " feet_y=", snappedf(ab.position.y, 0.01))
	# 22-12: تشخيص سكيننغ — هل الشبكة مربوطة بالهيكل ولا بترسم bind pose
	for mm2 in meshes:
		var mi2 = mm2 as MeshInstance3D
		print("STREET skinchk mesh=", mi2.name, " skeleton_path=", mi2.skeleton, " skin_null=", mi2.skin == null, " parent=", mi2.get_parent().name)

	var ap: AnimationPlayer = null
	if use_rig:
		var apl: Array = an.find_children("*", "AnimationPlayer", true, false)
		print("STREET anim_players=", apl.size())
		if apl.size() > 0:
			ap = apl[0]
			print("STREET anims=", ap.get_animation_list())
			var skl: Array = an.find_children("*", "Skeleton3D", true, false)
			print("STREET skeletons=", skl.size())
			if skl.size() > 0:
				var sk = skl[0] as Skeleton3D
				print("STREET bones=", sk.get_bone_count(), " b0=", sk.get_bone_name(0), " b1=", sk.get_bone_name(1), " b5=", sk.get_bone_name(5))
			if ap.get_animation_list().size() > 0:
				var nm0: String = ap.get_animation_list()[0]
				var an_w = ap.get_animation(nm0)
				print("STREET playing walk len=", an_w.length, " tracks=", an_w.get_track_count())
				for ti in range(min(3, an_w.get_track_count())):
					var tp := an_w.track_get_path(ti)
					print("STREET track", ti, " path=", tp, " exists=", an.get_node_or_null(tp) != null)
				ap.play(nm0)
				print("STREET playing=", nm0)

	# ٤ب) مباني من مضلعات OSM الحقيقية حوالين الشارع (عشان الشارع يبقى شارع)
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.roughness = 0.92
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	# 22-12: واجهات — نمط شبابيك إجرائي بدل حيطة مصمتة (UV: دور واحد = ٣٫٢ م · ٣ م عرض)
	var btex = _facade_tex()
	bm.albedo_texture = btex
	bm.albedo_color = Color(0.86, 0.84, 0.80)
	print("STREET facade_tex=", btex.get_width(), "x", btex.get_height())
	var bnrm = load("res://textures/terrain/Concrete034_normal.jpg")
	if bnrm != null:
		bm.normal_enabled = true
		bm.normal_texture = bnrm
		bm.normal_scale = 1.2
	var bmesh := ImmediateMesh.new()
	var bmi := MeshInstance3D.new()
	bmi.mesh = bmesh
	bmi.material_override = bm
	g.add_child(bmi)
	var nb := 0
	bmesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for bd in d["buildings"]:
		var cc: Array = bd["center"]
		var cv := Vector3(float(cc[0]), 0.0, float(cc[1]))
		var near: float = cv.distance_to(p0v)
		if near > 150.0 and not OS.get_cmdline_user_args().has("--aerial"):
			continue
		var pp: Array = bd["poly"]
		if pp.size() < 3:
			continue
		# 22-12: الارتفاع من مساحة المضلع (height_m) — OSM مالوش ارتفاعات هنا
		var h := 9.0
		if bd.get("height_m") != null:
			h = float(bd["height_m"])
		elif bd.get("levels") != null:
			h = maxf(3.0, float(bd["levels"]) * 3.2)
		var hue := float(int(bd["id"]) % 100) / 100.0
		bmesh.surface_set_color(Color(0.92 + hue * 0.08, 0.90 + hue * 0.06, 0.86 + hue * 0.06))
		for i in range(pp.size() - 1):
			var a := Vector3(float(pp[i][0]), 0.0, float(pp[i][1]))
			var b := Vector3(float(pp[i + 1][0]), 0.0, float(pp[i + 1][1]))
			var at := a + Vector3(0, h, 0)
			var bt := b + Vector3(0, h, 0)
			# 22-12: تنويع — كل مبنى له تباعد شبابيك مختلف (٢٫٤ / ٢٫٩ / ٣٫٤ / ٣٫٩ م لكل شباكين)
			var per_w: float = 2.4 + float(int(bd["id"]) % 4) * 0.5
			var elen := a.distance_to(b) / per_w
			var vh := h / 3.2
			bmesh.surface_set_uv(Vector2(0, 0))
			bmesh.surface_add_vertex(a)
			bmesh.surface_set_uv(Vector2(0, vh))
			bmesh.surface_add_vertex(at)
			bmesh.surface_set_uv(Vector2(elen, vh))
			bmesh.surface_add_vertex(bt)
			bmesh.surface_set_uv(Vector2(0, 0))
			bmesh.surface_add_vertex(a)
			bmesh.surface_set_uv(Vector2(elen, vh))
			bmesh.surface_add_vertex(bt)
			bmesh.surface_set_uv(Vector2(elen, 0))
			bmesh.surface_add_vertex(b)
		bmesh.surface_set_color(Color(0.55, 0.53, 0.50))
		var c0 := Vector3(float(pp[0][0]), h, float(pp[0][1]))
		for i in range(1, pp.size() - 1):
			var a2 := Vector3(float(pp[i][0]), h, float(pp[i][1]))
			var b2 := Vector3(float(pp[i + 1][0]), h, float(pp[i + 1][1]))
			bmesh.surface_set_uv(Vector2(0.02, 0.02))
			bmesh.surface_add_vertex(c0)
			bmesh.surface_set_uv(Vector2(0.02, 0.02))
			bmesh.surface_add_vertex(a2)
			bmesh.surface_set_uv(Vector2(0.02, 0.02))
			bmesh.surface_add_vertex(b2)
		nb += 1
	bmesh.surface_end()
	print("STREET buildings=", nb, " of ", d["buildings"].size(), " tris=", bmesh.get_faces().size())

	# 22-12: عمق الواجهات — عتب شبابيك بارز + مداخل غاطسة للمباني القريبة
	var dmat := StandardMaterial3D.new()
	dmat.vertex_color_use_as_albedo = true
	dmat.roughness = 0.8
	dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dmesh := ImmediateMesh.new()
	var dmi := MeshInstance3D.new()
	dmi.mesh = dmesh
	dmi.material_override = dmat
	g.add_child(dmi)
	var nsill := 0
	var ndoor := 0
	dmesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for bd2 in d["buildings"]:
		var cc2: Array = bd2["center"]
		var cv2 := Vector3(float(cc2[0]), 0.0, float(cc2[1]))
		if cv2.distance_to(p0v) > 70.0:
			continue
		var pp2: Array = bd2["poly"]
		if pp2.size() < 3:
			continue
		var h2 := 9.0
		if bd2.get("height_m") != null:
			h2 = float(bd2["height_m"])
		var per2: float = 2.4 + float(int(bd2["id"]) % 4) * 0.5
		var nfl := int(floor(h2 / 3.2))
		var best_i := 0
		var best_d := 1e9
		for i2 in range(pp2.size() - 1):
			var mid2 := Vector3((float(pp2[i2][0]) + float(pp2[i2 + 1][0])) * 0.5, 0.0, (float(pp2[i2][1]) + float(pp2[i2 + 1][1])) * 0.5)
			var dl2: float = mid2.distance_to(p0v)
			if dl2 < best_d:
				best_d = dl2
				best_i = i2
		for i2 in range(pp2.size() - 1):
			var a3b := Vector3(float(pp2[i2][0]), 0.0, float(pp2[i2][1]))
			var b3b := Vector3(float(pp2[i2 + 1][0]), 0.0, float(pp2[i2 + 1][1]))
			var seg2 := b3b - a3b
			var L2 := seg2.length()
			if L2 < 3.0:
				continue
			var dir2 := seg2 / L2
			var nrm2 := Vector3(seg2.z, 0.0, -seg2.x).normalized()
			if (a3b + nrm2 * 0.5).distance_to(cv2) < a3b.distance_to(cv2):
				nrm2 = -nrm2
			var fwd2 := Vector3(dir2.x, 0.0, dir2.z)
			var step2: float = per2 * 0.5
			var t2: float = step2 * 0.5
			while t2 < L2 - 0.4:
				for f2 in range(1, nfl):
					var y2: float = float(f2) * 3.2 + 0.86
					var c2b: Vector3 = a3b + dir2 * t2 + nrm2 * 0.06 + Vector3(0, y2, 0)
					dmesh.surface_set_color(Color(0.86, 0.84, 0.80))
					_add_box(dmesh, c2b, Vector3(0.16, 0.10, 0.98), fwd2)
					nsill += 1
				t2 += step2
			# 22-12 (قرار main ٤:٣٢): مدخل على كل واجهة مطلة على الشارع، مش على أقرب ضلع واحد بس
			var mid_s := (a3b + b3b) * 0.5
			if L2 > 5.0 and _dist_to_poly(poly, mid_s) < 22.0:
				var dc2: Vector3 = a3b + dir2 * (L2 * 0.5) + nrm2 * 0.02
				dmesh.surface_set_color(Color(0.12, 0.12, 0.13))
				_add_box(dmesh, dc2 + Vector3(0, 1.15, 0), Vector3(0.10, 2.30, 1.30), fwd2)
				dmesh.surface_set_color(Color(0.70, 0.68, 0.64))
				_add_box(dmesh, dc2 + Vector3(0, 2.40, 0), Vector3(0.18, 0.20, 1.60), fwd2)
				ndoor += 1
	dmesh.surface_end()
	print("STREET sills=", nsill, " doors=", ndoor, " tris=", dmesh.get_faces().size())

	# 22-12: الدور الأرضي — أبواب ومحلات على نفس المضلعات (متقدّم ٣ سم للخارج)
	var gmat := StandardMaterial3D.new()
	gmat.vertex_color_use_as_albedo = true
	gmat.albedo_texture = _shop_tex()
	gmat.roughness = 0.85
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gmesh := ImmediateMesh.new()
	var gmi := MeshInstance3D.new()
	gmi.mesh = gmesh
	gmi.material_override = gmat
	g.add_child(gmi)
	var ng := 0
	gmesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for bd in d["buildings"]:
		var cc2: Array = bd["center"]
		var cv2 := Vector3(float(cc2[0]), 0.0, float(cc2[1]))
		if cv2.distance_to(p0v) > 150.0 and not OS.get_cmdline_user_args().has("--aerial"):
			continue
		var pp2: Array = bd["poly"]
		if pp2.size() < 3:
			continue
		var gh := 3.2
		var hue2 := float(int(bd["id"]) % 100) / 100.0
		gmesh.surface_set_color(Color(0.92 + hue2 * 0.08, 0.90 + hue2 * 0.06, 0.86 + hue2 * 0.06))
		for i in range(pp2.size() - 1):
			var a3 := Vector3(float(pp2[i][0]), 0.0, float(pp2[i][1]))
			var b3 := Vector3(float(pp2[i + 1][0]), 0.0, float(pp2[i + 1][1]))
			var seg3 := b3 - a3
			if seg3.length() < 0.5:
				continue
			var nrm := Vector3(seg3.z, 0.0, -seg3.x).normalized()
			if (a3 + nrm * 0.5).distance_to(cv2) < a3.distance_to(cv2):
				nrm = -nrm
			var a4: Vector3 = a3 + nrm * 0.03
			var b4: Vector3 = b3 + nrm * 0.03
			var at4: Vector3 = a4 + Vector3(0, gh, 0)
			var bt4: Vector3 = b4 + Vector3(0, gh, 0)
			var eu: float = maxf(1.0, round(a3.distance_to(b3) / 4.0))
			gmesh.surface_set_uv(Vector2(0, 0))
			gmesh.surface_add_vertex(a4)
			gmesh.surface_set_uv(Vector2(0, 1))
			gmesh.surface_add_vertex(at4)
			gmesh.surface_set_uv(Vector2(eu, 1))
			gmesh.surface_add_vertex(bt4)
			gmesh.surface_set_uv(Vector2(0, 0))
			gmesh.surface_add_vertex(a4)
			gmesh.surface_set_uv(Vector2(eu, 1))
			gmesh.surface_add_vertex(bt4)
			gmesh.surface_set_uv(Vector2(eu, 0))
			gmesh.surface_add_vertex(b4)
			ng += 1
	gmesh.surface_end()
	print("STREET ground_floor_walls=", ng, " tris=", gmesh.get_faces().size())

	# 22-12: كاميرا من فوق للتشخيص — تشوف الشارع والرصيف والناس من فوق
	if OS.get_cmdline_user_args().has("--topcam"):
		var tc := Camera3D.new()
		g.add_child(tc)
		tc.fov = 60.0
		tc.near = 0.5
		tc.far = 500.0
		# 22-12: علامات على الأرض — أحمر = an ، سماوي = pl.rig ، عشان الموضع يتشاف مش يتخمّن
		var mkr := func(pos: Vector3, col: Color) -> void:
			var mi3 := MeshInstance3D.new()
			var mbm := BoxMesh.new()
			mbm.size = Vector3(1.4, 0.4, 1.4)
			mi3.mesh = mbm
			var mm := StandardMaterial3D.new()
			mm.albedo_color = col
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi3.material_override = mm
			g.add_child(mi3)
			mi3.global_position = Vector3(pos.x, pos.y + 2.2, pos.z)
		mkr.call(an.global_position, Color(1, 0.1, 0.1))
		var cpt: Vector3 = _closest_on_poly(poly, an.global_position)
		mkr.call(cpt, Color(0.1, 0.9, 0.1))
		var focus: Vector3 = an.global_position
		tc.global_position = focus + Vector3(0, 26.0, 0)
		tc.look_at(focus, Vector3.UP)
		tc.make_current()
		for _tf in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/workspace/shots/topcam.png")
		print("TOPCAM an_pos=", an.global_position, " an_center_d=", snappedf(_dist_to_poly(poly, an.global_position), 2),
			" rig_pos=", g.player.rig.global_position, " rig_center_d=", snappedf(_dist_to_poly(poly, g.player.rig.global_position), 2), " half=", half)
		print("TOPCAM saved")
		get_tree().quit()
		return

	# ٥) الكاميرا ورا الشخصية — تتحرك معاها
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 65.0
	cam.near = 0.05
	cam.far = 4000.0
	_street_cam(cam, an, fwd)
	cam.make_current()

	# تشخيص: إطار بمستوى ماجنتا عشان أعرف بالظبط أي بكسلات هي الأرض
	gm.albedo_color = Color(1.0, 0.0, 1.0)
	for _f in (0 if OS.get_cmdline_user_args().has("--aerial") else 6):
		await get_tree().process_frame
		_street_cam(cam, an, fwd)
	get_viewport().get_texture().get_image().save_png("/workspace/shots/street_dbg.png")
	gm.albedo_color = Color(0.34, 0.36, 0.30)

	if ap != null and not OS.get_cmdline_user_args().has("--aerial"):
		for _f in 20:
			await get_tree().process_frame
		var skl2: Array = an.find_children("*", "Skeleton3D", true, false)
		if skl2.size() > 0:
			var sk2 = skl2[0] as Skeleton3D
			var nn := sk2.get_bone_count()
			var moved := 0
			for bi in range(nn):
				var bp := sk2.get_bone_global_pose(bi).origin
				if bp.length() > 0.001:
					moved += 1
			print("STREET anim_pos=", ap.current_animation_position, " bones_nonzero_pose=", moved, "/", nn)

	# ٦) تلات كوادر على مسافات على الشارع
	var dists := [acc_d, acc_d + 14.0, acc_d + 28.0]
	var tags := ["a", "b", "c"]
	for i in (0 if (OS.get_cmdline_user_args().has("--fire") or OS.get_cmdline_user_args().has("--aerial") or OS.get_cmdline_user_args().has("--walkvid")) else 3):
		var stp := _street_pt(poly, float(dists[i]))
		var np: Vector3 = stp[0]
		var nf: Vector3 = stp[1]
		# 22-12 (قرار main ٤:٣٢): الشخصية على الرصيف مش على خط منتصف الشارع
		var nsd := Vector3(-nf.z, 0.0, nf.x).normalized()
		an.global_position = np + nsd * (half + 1.5) + Vector3(0, 0.16, 0)
		an.look_at(an.global_position - nf, Vector3.UP)
		pl.global_position = np + nsd * (half + 1.5) - nf * 3.0 + Vector3(0, 1.7, 0)
		pl.rotation.y = atan2(-nf.x, -nf.z)
		if ap != null:
			var alen2: float = ap.get_animation(ap.get_animation_list()[0]).length
			ap.seek(0.15 + float(i) * 0.30 * alen2, true)
			ap.pause()
			print("STREET seek=", 0.15 + float(i) * 0.30 * alen2)
		for _f in 10:
			await get_tree().process_frame
			_street_cam(cam, an, nf)
		if ap != null:
			var sk3: Array = an.find_children("*", "Skeleton3D", true, false)
			if sk3.size() > 0:
				var s3 = sk3[0] as Skeleton3D
				var hi := s3.find_bone("Bip01 R Hand")
				var li := s3.find_bone("Bip01 L Foot")
				print("STREET pose t=", ap.current_animation_position, " hand=", s3.get_bone_global_pose(hi).origin if hi >= 0 else Vector3.ZERO, " foot=", s3.get_bone_global_pose(li).origin if li >= 0 else Vector3.ZERO)
		var img := get_viewport().get_texture().get_image()
		img.save_png("/workspace/shots/street_%s.png" % tags[i])
		var rigp: Vector3 = g.player.rig.global_position
		var latp: float = (an.global_position - np).cross(nf.normalized()).length()
		print("STREET frame ", tags[i], " avatar=", an.global_position, " avatar_lat=", snappedf(latp, 2), " avatar_center_d=", snappedf(_dist_to_poly(poly, an.global_position), 2),
			" rig=", rigp, " rig_center_d=", snappedf(_dist_to_poly(poly, rigp), 2), " half=", half,
			" cam=", cam.global_position, " dist=", snappedf(cam.global_position.distance_to(an.global_position), 0.01), " at_m=", dists[i])
	if OS.get_cmdline_user_args().has("--walkvid"):
		# 22-12: مقطع مشي — الكاميرا بتمشي ورا الشخصية والعربيات بتعدي في نفس الوقت
		DirAccess.make_dir_recursive_absolute("/workspace/shots/walkvid")
		var nfr := 120
		for a9 in OS.get_cmdline_user_args():
			if a9.begins_with("--frames="):
				nfr = int(a9.substr(9))
		if ap != null:
			# 22-12: اختار أنيميشن المشي بالاسم لو موجود (Male_Casual أول أنيميشن عنده تصفيق)
			var pick := ap.get_animation_list()[0]
			for nmw in ap.get_animation_list():
				if String(nmw).to_lower().contains("walk"):
					pick = nmw
					break
			ap.play(pick)
			print("WALKVID anim=", pick)
		# 22-12: السلاح في الإيد اليمين — البندقية من Polyy على عظمة اليد
		var skl9: Array = an.find_children("*", "Skeleton3D", true, false)
		var ba9: BoneAttachment3D = null
		var gun9: Node3D = null
		if skl9.size() > 0:
			var sk9 = skl9[0] as Skeleton3D
			var hb9 := -1
			for bi9 in range(sk9.get_bone_count()):
				var bn9: String = String(sk9.get_bone_name(bi9)).to_lower()
				# 22-12: الإيد اليمين بس — MiddleHand.L موجودة كمان ولازم نتخطاها
				var is_r: bool = bn9.ends_with(".r") or bn9.contains("righthand") or bn9.ends_with("r hand")
				if is_r and bn9.contains("hand"):
					hb9 = bi9
					break
			print("WALKVID hand_bone=", hb9, " name=", sk9.get_bone_name(hb9) if hb9 >= 0 else "none")
			if hb9 >= 0:
				ba9 = BoneAttachment3D.new()
				ba9.bone_name = sk9.get_bone_name(hb9)
				sk9.add_child(ba9)
				var gm9 = load("res://assets/library/quaternius-guns/models__guns__quaternius__SciFiModularGuns__Barrel_Sniper_2.glb").instantiate()
				gun9 = Node3D.new()
				g.add_child(gun9)
				gun9.add_child(gm9)
		# 22-12: سرعة المشي — دورة الأنيميشن ١٫٠٤٢ ثانية (مقيسة من الـglb)، وخطوة ~١٫٥ م
		# → ١٫٤٤ م/ث. بنمشي ١٫٣ (أبطأ شوية) عشان الزحلق يخف لو الخطوة أقصر من كده.
		var wspeed := 1.3
		var fstart := 0
		var sidecam := false
		for a11 in OS.get_cmdline_user_args():
			if a11.begins_with("--speed="):
				wspeed = float(a11.substr(8))
			if a11 == "--sidecam":
				sidecam = true
		var sst := _street_pt(poly, acc_d)
		var spv: Vector3 = sst[0]
		var sfv: Vector3 = sst[1].normalized()
		var sv: Vector3 = Vector3(-sfv.z, 0.0, sfv.x)
		var nopng := OS.get_cmdline_user_args().has("--nopng")
		var nofig := OS.get_cmdline_user_args().has("--nofig")
		var fixedcam := OS.get_cmdline_user_args().has("--fixedcam")
		if nofig:
			an.visible = false
			print("SLIDE nofig=1 (الشخصية مخفية لقياس الخلفية)")
		if OS.get_cmdline_user_args().has("--silhouette"):
			# 22-12: تمريرة قياس — الشخصية كلها لون واحد بلا إضاءة عشان السيلويت يتعزل بدقة
			var sm2 := StandardMaterial3D.new()
			sm2.albedo_color = Color(1.0, 0.0, 1.0)
			sm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var nm2 := 0
			for m2 in an.find_children("*", "MeshInstance3D", true, false):
				(m2 as MeshInstance3D).material_override = sm2
				nm2 += 1
			print("SLIDE silhouette=1 meshes=", nm2)
		if sidecam and fixedcam:
			# 22-12: كاميرا ثابتة في العالم — العلامات ثابتة في الكادر والقدم المتحركة هي اللي بتقاس
			var fst := _street_pt(poly, acc_d + 3.0)
			var fpv: Vector3 = fst[0]
			cam.global_position = fpv + sv * (half + 1.5 - 7.0) + Vector3(0, 1.20, 0)
			cam.look_at(fpv + sv * (half + 1.5) + Vector3(0, 1.00, 0), Vector3.UP)
			print("SLIDE fixedcam=1 pos=", cam.global_position, " look=", fpv)
		if sidecam:
			# 22-12: كاميرا بروفايل بتتبع الشخصية كل إطار — الشخصية ثابتة في الكادر والأرض هي اللي بتتحرك
			cam.global_position = spv + sv * 5.0 + Vector3(0, 1.25, 0)
			cam.look_at(spv + Vector3(0, 1.0, 0), Vector3.UP)
			# علامات أرضية كل متر — بتوري حركة الأرض
			for mi3 in range(0, 60):
				var mp := _street_pt(poly, acc_d + float(mi3))
				var mpv: Vector3 = mp[0]
				var mki := MeshInstance3D.new()
				var mkbm := BoxMesh.new()
				mkbm.size = Vector3(0.16, 0.04, 0.9)
				mki.mesh = mkbm
				var mkm := StandardMaterial3D.new()
				mkm.albedo_color = Color(1.0, 0.95, 0.2) if (mi3 % 5 == 0) else Color(0.95, 0.25, 0.15)
				mkm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mki.material_override = mkm
				g.add_child(mki)
				mki.global_position = mpv + sv * (half + 1.5) + Vector3(0, 0.20, 0)
			print("SLIDE markers=60 step_m=1.0 cam_side=5.0 cam_h=1.25")
		# عظام القدم لقياس الزحلق في إحداثيات العالم
		var skA: Array = an.find_children("*", "Skeleton3D", true, false)
		var skfA = skA[0] as Skeleton3D if skA.size() > 0 else null
		var fiR2 := -1
		var fiL2 := -1
		if skfA != null:
			for bi2 in range(skfA.get_bone_count()):
				var bn2 := String(skfA.get_bone_name(bi2)).to_lower()
				if bn2.contains("foot") and bn2.ends_with(".r"):
					fiR2 = bi2
				if bn2.contains("foot") and bn2.ends_with(".l"):
					fiL2 = bi2
		print("SLIDE bones footR=", fiR2, " footL=", fiL2)
		# 22-12: get_bone_global_pose بيرجع أصفار على الموديل ده — بنستخدم BoneAttachment3D (زي اللي شغّلت السلاح)
		var baR: BoneAttachment3D = null
		var baL: BoneAttachment3D = null
		if skfA != null and fiR2 >= 0 and fiL2 >= 0:
			baR = BoneAttachment3D.new()
			baR.bone_name = skfA.get_bone_name(fiR2)
			skfA.add_child(baR)
			baL = BoneAttachment3D.new()
			baL.bone_name = skfA.get_bone_name(fiL2)
			skfA.add_child(baL)
			print("SLIDE attach R=", baR.bone_name, " L=", baL.bone_name)
		var footR: Array = []
		var footL: Array = []
		print("WALKVID speed=", wspeed, " sidecam=", sidecam)
		# 22-12: سرعة الأنيميشن مربوطة بسرعة الحركة (قرار main ٥:١٦) — scale = سرعة الحركة ÷ اللي الأنيميشن بيطلبه
		# SPEED_IMPLIED لسه غير مقيس: الافتراضي = سرعة الحركة → scale = 1.0 (مفيش تغيير سلوك لحد ما يتقاس)
		if ap != null:
			var SPEED_IMPLIED := wspeed
			ap.speed_scale = clampf(wspeed / maxf(SPEED_IMPLIED, 0.01), 0.2, 2.0)
			print("WALKVID speed=", snappedf(wspeed, 2), " implied=", snappedf(SPEED_IMPLIED, 2), " speed_scale=", snappedf(ap.speed_scale, 3))
		for a9 in OS.get_cmdline_user_args():
			if a9.begins_with("--fstart="):
				fstart = int(a9.substr(9))
		for f9 in range(fstart, nfr):
			var dd: float = float(f9) * wspeed / 24.0
			var sp9 := _street_pt(poly, acc_d + dd)
			var np9: Vector3 = sp9[0]
			var nf9: Vector3 = sp9[1].normalized()
			an.global_position = np9 + sv * (half + 1.5) + Vector3(0, 0.16, 0)
			an.look_at(an.global_position - nf9, Vector3.UP)
			pl.global_position = np9 - nf9 * 3.0 + Vector3(0, 1.7, 0)
			pl.rotation.y = atan2(-nf9.x, -nf9.z)
			for cd9 in cars:
				cd9["t"] = float(cd9["t"]) + float(cd9["spd"]) / 24.0
				if float(cd9["t"]) > float(cd9["len"]):
					cd9["t"] = 0.0
				var cp9: Vector3 = cd9["a"] + cd9["dir"] * float(cd9["t"]) + cd9["side"] * float(cd9["w"]) * 0.25
				var nd9 = cd9["n"]
				nd9.global_position = Vector3(cp9.x, 0.35, cp9.z)
				nd9.rotation.y = atan2(cd9["dir"].x, cd9["dir"].z)
			await get_tree().process_frame
			if baR != null and baL != null:
				var wR: Vector3 = baR.global_position
				var wL: Vector3 = baL.global_position
				footR.append(wR)
				footL.append(wL)
				print("SLIDEFR f=", f9, " R=(", snappedf(wR.x, 3), ",", snappedf(wR.y, 3), ",", snappedf(wR.z, 3), ") L=(", snappedf(wL.x, 3), ",", snappedf(wL.y, 3), ",", snappedf(wL.z, 3), ")")
			if sidecam:
				if f9 % 2 == 0:
					print("SLIDEPOS f=", f9, " an=", an.global_position, " cam=", cam.global_position, " d=", snappedf(cam.global_position.distance_to(an.global_position), 3), " np9=", np9)
				if not fixedcam:
					cam.global_position = np9 + sv * (half + 1.5 - 4.5) + Vector3(0, 1.15, 0)
					cam.look_at(np9 + sv * (half + 1.5) + Vector3(0, 0.95, 0), Vector3.UP)
				if f9 == 0:
					print("SLIDE cam_dist=", snappedf(cam.global_position.distance_to(np9), 2), " fov=", cam.fov, " near=", cam.near)
				if not nopng:
					get_viewport().get_texture().get_image().save_png("/workspace/shots/walkvid/f%04d.png" % f9)
		if footR.size() > 4:
			# 22-12: الزحلق = إزاحة القدم في إحداثيات العالم خلال فترة التلامس (لازم تكون صفر)
			for pair in [["R", footR], ["L", footL]]:
				var nm: String = pair[0]
				var arr: Array = pair[1]
				var th3 := 1.0e9
				for p in arr:
					th3 = min(th3, (p as Vector3).y)
				th3 += 0.06
				var i3 := 0
				var worst := 0.0
				var nrun := 0
				while i3 < arr.size():
					if (arr[i3] as Vector3).y <= th3:
						var j3 := i3
						while j3 + 1 < arr.size() and (arr[j3 + 1] as Vector3).y <= th3:
							j3 += 1
						if j3 - i3 >= 2:
							var a3v: Vector3 = arr[i3]
							var b3v: Vector3 = arr[j3]
							var d3 := Vector2(b3v.x - a3v.x, b3v.z - a3v.z).length()
							worst = max(worst, d3)
							nrun += 1
							print("SLIDE foot=", nm, " contact_frames=", i3, "-", j3, " n=", j3 - i3 + 1, " drift_m=", snappedf(d3, 4))
						i3 = j3 + 1
					else:
						i3 += 1
				print("SLIDE speed=", snappedf(wspeed, 2), " foot=", nm, " runs=", nrun, " worst_drift_m=", snappedf(worst, 4), " th=", snappedf(th3, 3))
		print("WALKVID frames=", nfr, " from=", fstart, " walked_m=", snappedf(float(nfr) * wspeed / 24.0, 2), " cars=", cars.size())
		get_tree().quit()
		return

	if OS.get_cmdline_user_args().has("--fire"):
		await _fire_sequence(g, pl, cam, poly, acc_d, an)

	if OS.get_cmdline_user_args().has("--aerial"):
		var st5 := _street_pt(poly, acc_d + 6.0)
		var np5: Vector3 = st5[0]
		var nf5: Vector3 = st5[1]
		an.global_position = np5 + Vector3(0, 0.06, 0)
		an.look_at(an.global_position - nf5, Vector3.UP)
		pl.global_position = np5 - nf5 * 3.0 + Vector3(0, 1.7, 0)
		pl.rotation.y = atan2(-nf5.x, -nf5.z)
		for _f5 in 3:
			await get_tree().process_frame
			_street_cam(cam, an, nf5)
			for cd in cars:
				cd["t"] = float(cd["t"]) + float(cd["spd"]) / 24.0
				if float(cd["t"]) > float(cd["len"]):
					cd["t"] = 0.0
				var cp: Vector3 = cd["a"] + cd["dir"] * float(cd["t"]) + cd["side"] * float(cd["w"]) * 0.25
				var nd = cd["n"]
				nd.global_position = Vector3(cp.x, 0.35, cp.z)
				nd.rotation.y = atan2(cd["dir"].x, cd["dir"].z)
		get_viewport().get_texture().get_image().save_png("/workspace/shots/facade_street.png")
		print("FACADE street shot saved")
		# 22-12: كل شوارع الخريطة كشرائط أسفلت — المدينة من فوق محتاجة شبكة طرق
		var rmat9 := StandardMaterial3D.new()
		rmat9.vertex_color_use_as_albedo = true
		rmat9.roughness = 0.95
		rmat9.cull_mode = BaseMaterial3D.CULL_DISABLED
		var rmesh9 := ImmediateMesh.new()
		var rmi9 := MeshInstance3D.new()
		rmi9.mesh = rmesh9
		rmi9.material_override = rmat9
		g.add_child(rmi9)
		var nroad9 := 0
		rmesh9.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for r9 in d["roads"]:
			var pts9: Array = r9["pts"]
			var w9 := float(r9.get("width_m", 8.0)) * 0.5
			if String(r9.get("type")) == "footway":
				w9 = 1.2
			for i9 in range(pts9.size() - 1):
				var a9 := Vector3(float(pts9[i9][0]), 0.04, float(pts9[i9][1]))
				var b9 := Vector3(float(pts9[i9 + 1][0]), 0.04, float(pts9[i9 + 1][1]))
				var dd9 := b9 - a9
				if dd9.length() < 0.2:
					continue
				var n9 := Vector3(-dd9.z, 0.0, dd9.x).normalized() * w9
				var shade := 0.17 if String(r9.get("type")) != "footway" else 0.30
				rmesh9.surface_set_color(Color(shade, shade, shade + 0.01))
				rmesh9.surface_add_vertex(a9 - n9)
				rmesh9.surface_add_vertex(a9 + n9)
				rmesh9.surface_add_vertex(b9 + n9)
				rmesh9.surface_add_vertex(a9 - n9)
				rmesh9.surface_add_vertex(b9 + n9)
				rmesh9.surface_add_vertex(b9 - n9)
			nroad9 += 1
		rmesh9.surface_end()
		print("AERIAL roads=", nroad9, " tris=", rmesh9.get_faces().size())
		var hud2 = g.get("hud")
		if hud2 != null:
			hud2.visible = false
		var acam := Camera3D.new()
		g.add_child(acam)
		acam.fov = 55.0
		acam.near = 1.0
		acam.far = 6000.0
		# 22-12: كاميرا جو أقرب — ٢٢٠ م على مسافة أفقية ٢٦٢ م عشان المدينة تملأ الكادر
		acam.global_position = Vector3(p0v.x - 170.0, 220.0, p0v.z + 200.0)
		acam.look_at(Vector3(p0v.x, 0.0, p0v.z), Vector3.UP)
		acam.make_current()
		for _af in 8:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/workspace/shots/aerial.png")
		print("AERIAL saved cam=", acam.global_position, " buildings_in_mesh=", nb)
	print("STREET done fps=", Engine.get_frames_per_second())
	get_tree().quit()


# 22-12: الإطلاق — مسار الطلق الحقيقي على عدو بيمشي وبيتصاب وبيقع
func _fire_sequence(g, pl, cam, poly: Array, acc_d: float, old_an: Node3D):
	if old_an != null:
		old_an.visible = false
	var st := _street_pt(poly, acc_d + 30.0)
	var p0: Vector3 = st[0]
	var f0: Vector3 = st[1].normalized()
	var want := 130
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frames="):
			want = int(a.substr(9))
	var yaw_me: float = atan2(-f0.x, -f0.z)
	# اللاعب — موديل المشي (عنده ٨٠ عظمة) واقف في مكانه
	var me: Node3D = load("res://models/char/rocketbox/Male_Adult_06.glb").instantiate()
	g.add_child(me)
	me.global_position = p0 + Vector3(0, 0.06, 0)
	me.look_at(me.global_position - f0, Vector3.UP)
	# 22-12: مفيش تشغيل أنيميشن للاعب — البوز بيتحط بالكود والأنيميشن الموقوف بيمسحه
	# السلاح في الإيد اليمين
	var gun_holder: Node3D = null
	var hand_ba: BoneAttachment3D = null
	var gsc := 1.0
	var skl: Array = me.find_children("*", "Skeleton3D", true, false)
	if skl.size() > 0:
		var sk = skl[0] as Skeleton3D
		var hi: int = sk.find_bone("Bip01 R Hand")
		if hi >= 0:
			hand_ba = BoneAttachment3D.new()
			hand_ba.bone_name = sk.get_bone_name(hi)
			sk.add_child(hand_ba)
			var gm = load("res://assets/library/quaternius-guns/models__guns__quaternius__SciFiModularGuns__Body_AR4.glb").instantiate()
			gun_holder = Node3D.new()
			gun_holder.add_child(gm)
			hand_ba.add_child(gun_holder)
			var box := AABB()
			var first := true
			for mi in gm.find_children("*", "MeshInstance3D", true, false):
				var a2: AABB = (mi as MeshInstance3D).get_aabb()
				box = a2 if first else box.merge(a2)
				first = false
			var size := box.size
			var longest: float = maxf(size.x, maxf(size.y, size.z))
			gsc = 0.72 / maxf(longest, 0.001)
			gm.position = -box.get_center()
			if size.x >= size.y and size.x >= size.z:
				gm.rotation_degrees = Vector3(0, 90, 0)
			elif size.y >= size.x and size.y >= size.z:
				gm.rotation_degrees = Vector3(90, 0, 0)
			print("FIRE gun size=", size, " scale=", snappedf(gsc, 0.001), " bone=", hand_ba.bone_name)
		else:
			print("FIRE gun_bone MISSING bones=", sk.get_bone_count())
	else:
		print("FIRE gun_no_skeleton skl=", skl.size())
	# 22-12: وقفة تصويب بالكود — لف عظام الكتف والكوع (الموديل فيه كليب مشي بس)
	if skl.size() > 0:
		var sk2 = skl[0] as Skeleton3D
		# 22-12: الشخصية بتتلف بـlook_at(pos - f0) فمحور +Z بتاعها = f0 (قدام ناحية العدو)
		var facing: Vector3 = f0
		var rightv: Vector3 = Vector3.UP.cross(facing).normalized()
		var inv: Basis = sk2.global_transform.basis.inverse()
		var want_r: Vector3 = (inv * (facing * 0.78 + rightv * 0.34 - Vector3.UP * 0.22).normalized()).normalized()
		var want_l: Vector3 = (inv * (facing * 0.88 - rightv * 0.12 - Vector3.UP * 0.18).normalized()).normalized()
		_aim_arm(sk2, "Bip01 R UpperArm", "Bip01 R Forearm", want_r, -40.0)
		_aim_arm(sk2, "Bip01 L UpperArm", "Bip01 L Forearm", want_l, 40.0)
	# العدو — بيمشي ناحية اللاعب
	var en: Node3D = load("res://models/char/rocketbox/Female_Adult_01.glb").instantiate()
	g.add_child(en)
	var epos: Vector3 = p0 + f0 * 8.0 + Vector3(0, 0.06, 0)
	en.global_position = epos
	en.look_at(Vector3(p0.x, epos.y, p0.z), Vector3.UP)
	var en_ap = null
	var eapl: Array = en.find_children("*", "AnimationPlayer", true, false)
	if eapl.size() > 0:
		en_ap = eapl[0]
		if en_ap.get_animation_list().size() > 0:
			en_ap.play(en_ap.get_animation_list()[0])
	var Tgt = load("res://scripts/demo_target.gd")
	var body = Tgt.new()
	body.add_child(_fire_capsule())
	g.add_child(body)
	body.global_position = epos
	body.hp = 100.0
	body.setup(en)
	print("FIRE enemy_pos=", epos, " player_pos=", p0, " dist_m=", snappedf(p0.distance_to(epos), 0.01))
	# اللاعب المنطقي = نفس مكان الشخصية
	pl.air = "ground"
	pl.global_position = p0 + Vector3(0, 0.1, 0)
	pl.rotation.y = yaw_me
	pl.pitch = -0.02
	pl.recoil_off = 0.0
	pl.aiming = true
	pl.weapon = "ar"
	pl.clips["ar"] = 30
	pl.reserve["ar"] = 90
	pl.cooldown = 0.0
	pl.reload_left = 0.0
	var hudn = g.get("hud")
	if hudn != null:
		hudn.visible = true
	print("FIRE ammo_start=", pl.clips[pl.weapon], "/", pl.reserve[pl.weapon], " weapon=", pl.weapon, " hud=", hudn != null)
	var side := f0.cross(Vector3.UP).normalized()
	DirAccess.make_dir_recursive_absolute("/workspace/shots/fire")
	var cam_pos: Vector3 = p0 - f0 * 3.0 + Vector3(0, 2.15, 0) + side * 1.75
	cam.fov = 50.0
	cam.global_position = cam_pos
	cam.look_at(en.global_position + Vector3(0, 1.05, 0), Vector3.UP)
	cam.make_current()
	var n := 0
	var shots := 0
	var death_frame := -1
	while n < want:
		await get_tree().process_frame
		if not body.dead:
			var d: Vector3 = p0 - en.global_position
			d.y = 0.0
			if d.length() > 4.6:
				en.global_position += d.normalized() * 1.4 / 24.0
			body.global_position = en.global_position
			body.base_pos = en.global_position
			body.base_yaw = en.rotation.y
		elif en_ap != null and en_ap.is_playing():
			en_ap.pause()
		# 22-12: اللاعب بيرجع لمكانه كل إطار — فيزياء المشهد بترجّعه لنقطة السبان لو سيبته
		pl.global_position = p0 + Vector3(0, 0.1, 0)
		pl.rotation.y = yaw_me
		var chest: Vector3 = en.global_position + Vector3(0, 1.05, 0)
		if n == 3:
			var from3: Vector3 = pl.eye_position()
			var q3 := PhysicsRayQueryParameters3D.create(from3, from3 + (chest - from3).normalized() * 60.0, 3, [pl.get_rid()])
			var h3 = pl.get_world_3d().direct_space_state.intersect_ray(q3)
			print("FIRE ray from=", from3, " chest=", chest, " hit=", h3.get("collider"), " has_dmg=", (h3.get("collider") != null and h3["collider"].has_method("take_damage")), " at=", h3.get("position"))
		if n > 44 and not body.dead and pl.cooldown <= 0.0 and pl.reload_left <= 0.0:
			if pl.try_fire(chest):
				shots += 1
		if body.dead and death_frame < 0:
			death_frame = n
		if gun_holder != null and hand_ba != null:
			var hp2: Vector3 = hand_ba.global_position
			var look: Vector3 = (chest - hp2).normalized()
			var bb := Basis.looking_at(look, Vector3.UP)
			gun_holder.global_transform = Transform3D(bb.scaled(Vector3.ONE * gsc), hp2)
		cam.global_position = cam_pos
		cam.look_at(chest, Vector3.UP)
		get_viewport().get_texture().get_image().save_png("/workspace/shots/fire/f%04d.png" % n)
		n += 1
	print("FIRE frames=", n, " shots_fired=", shots, " ammo_end=", pl.clips[pl.weapon], "/", pl.reserve[pl.weapon],
		" enemy_hp=", snappedf(maxf(body.hp, 0.0), 0.1), " dead=", body.dead, " death_frame=", death_frame,
		" kills=", pl.kills, " enemy_moved_m=", snappedf(9.5 - p0.distance_to(en.global_position), 0.01))


func _fire_capsule() -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	return cs


# 22-12: توجيه عظمة ناحية اتجاه — بدوران محسوب مش بتخمين زوايا
func _aim_arm(sk: Skeleton3D, upper: String, lower: String, want: Vector3, bend_deg: float):
	var ui := sk.find_bone(upper)
	var li := sk.find_bone(lower)
	if ui < 0 or li < 0:
		print("POSE missing ", upper, " / ", lower)
		return
	var h: Vector3 = sk.get_bone_global_pose(ui).origin
	var t: Vector3 = sk.get_bone_global_pose(li).origin
	var cur := t - h
	if cur.length() < 0.0001 or want.length() < 0.0001:
		return
	var q := Quaternion(cur.normalized(), want.normalized())
	var rg: Basis = sk.get_bone_global_rest(ui).basis
	sk.set_bone_pose_rotation(ui, (rg.inverse() * Basis(q) * rg).get_rotation_quaternion())
	if absf(bend_deg) > 0.01:
		sk.set_bone_pose_rotation(li, Quaternion(Vector3.RIGHT, deg_to_rad(bend_deg)))
	print("POSE ", upper, " from=", cur.normalized(), " to=", want.normalized(), " bend=", bend_deg)


# 22-12: واجهة مبنى إجرائية — دور واحد: شباكين + بلكونة + شريط دور
func _facade_tex() -> ImageTexture:
	var W := 256
	var H := 128
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	img.fill(Color(0.87, 0.85, 0.81))
	img.fill_rect(Rect2i(0, H - 8, W, 8), Color(0.70, 0.68, 0.64))
	for cx in [26, 148]:
		img.fill_rect(Rect2i(cx - 5, 21, 92, 80), Color(0.70, 0.68, 0.64))
		img.fill_rect(Rect2i(cx, 26, 82, 70), Color(0.52, 0.50, 0.47))
		img.fill_rect(Rect2i(cx + 6, 32, 70, 58), Color(0.30, 0.36, 0.44))
		img.fill_rect(Rect2i(cx + 6, 32, 70, 11), Color(0.15, 0.18, 0.23))
		img.fill_rect(Rect2i(cx + 6, 32, 7, 58), Color(0.19, 0.23, 0.29))
		img.fill_rect(Rect2i(cx + 6, 84, 70, 6), Color(0.13, 0.16, 0.20))
		img.fill_rect(Rect2i(cx + 6, 32, 70, 14), Color(0.42, 0.50, 0.58))
		img.fill_rect(Rect2i(cx + 36, 32, 6, 58), Color(0.58, 0.56, 0.53))
		img.fill_rect(Rect2i(cx - 8, 94, 98, 8), Color(0.94, 0.93, 0.90))
		img.fill_rect(Rect2i(cx - 8, 102, 98, 3), Color(0.62, 0.60, 0.57))
	img.fill_rect(Rect2i(0, 0, 5, H), Color(0.78, 0.76, 0.72))
	img.fill_rect(Rect2i(5, 0, 2, H), Color(0.66, 0.64, 0.60))
	img.fill_rect(Rect2i(W - 5, 0, 5, H), Color(0.78, 0.76, 0.72))
	return ImageTexture.create_from_image(img)


# 22-12: الدور الأرضي — باب + واجهة محل
func _shop_tex() -> ImageTexture:
	var W := 256
	var H := 128
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	img.fill(Color(0.84, 0.82, 0.78))
	img.fill_rect(Rect2i(20, 44, 72, 84), Color(0.55, 0.53, 0.50))
	img.fill_rect(Rect2i(26, 50, 60, 78), Color(0.34, 0.40, 0.46))
	img.fill_rect(Rect2i(166, 44, 72, 84), Color(0.55, 0.53, 0.50))
	img.fill_rect(Rect2i(172, 50, 60, 78), Color(0.34, 0.40, 0.46))
	img.fill_rect(Rect2i(104, 34, 48, 94), Color(0.52, 0.50, 0.47))
	img.fill_rect(Rect2i(110, 40, 36, 88), Color(0.26, 0.21, 0.18))
	img.fill_rect(Rect2i(0, H - 6, W, 6), Color(0.62, 0.60, 0.57))
	return ImageTexture.create_from_image(img)


# 22-12: صندوق بسيط في ImmediateMesh — مركز + مقاس + اتجاه أفقي
func _add_box(im: ImmediateMesh, c: Vector3, size: Vector3, fwd: Vector3) -> void:
	var f := fwd.normalized()
	if f.length() < 0.01:
		f = Vector3(0, 0, 1)
	var r := Vector3(f.z, 0.0, -f.x).normalized()
	var hx := r * (size.x * 0.5)
	var hz := f * (size.z * 0.5)
	var hy := Vector3.UP * (size.y * 0.5)
	var p000: Vector3 = c - hx - hy - hz
	var p100: Vector3 = c + hx - hy - hz
	var p110: Vector3 = c + hx - hy + hz
	var p010: Vector3 = c - hx - hy + hz
	var p001: Vector3 = c - hx + hy - hz
	var p101: Vector3 = c + hx + hy - hz
	var p111: Vector3 = c + hx + hy + hz
	var p011: Vector3 = c - hx + hy + hz
	var uv := Vector2(0.02, 0.02)
	var faces := [
		[p000, p010, p110, p100], [p001, p101, p111, p011],
		[p000, p100, p101, p001], [p010, p011, p111, p110],
		[p000, p001, p011, p010], [p100, p110, p111, p101],
	]
	for quad in faces:
		var v0: Vector3 = quad[0]
		var v1: Vector3 = quad[1]
		var v2: Vector3 = quad[2]
		var v3: Vector3 = quad[3]
		im.surface_set_uv(uv)
		im.surface_add_vertex(v0)
		im.surface_set_uv(uv)
		im.surface_add_vertex(v1)
		im.surface_set_uv(uv)
		im.surface_add_vertex(v2)
		im.surface_set_uv(uv)
		im.surface_add_vertex(v0)
		im.surface_set_uv(uv)
		im.surface_add_vertex(v2)
		im.surface_set_uv(uv)
		im.surface_add_vertex(v3)


# 22-12 (طلب main ٥:٥٣): المدينة الحقيقية — ١٣٥٤ مبنى من بيانات OSM في المشهد.
# قبل كده العالم كان بيبني ٣١ بيت من قائمة نقاط ثابتة (main.gd:489)، وملف الخريطة
# كان بيتقرأ في الخريطة الصغيرة بس. الدالة دي بتسحب بصمة كل مبنى لارتفاعه.
func _build_city(gref, parent: Node3D, limit_n: int = 2000) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var md = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_masaken_el_salam.json"))
	if md == null or not (md is Dictionary):
		print("CITY file=bad")
		return {}
	# 22-12 (طلب main): مدينة كلها طوب واحد = حيط مصنع. ٣ مواد بتتوزع على المباني.
	var sts := []
	for k9 in 3:
		var s9 := SurfaceTool.new()
		s9.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts.append(s9)
	var st: SurfaceTool = sts[0]
	var rt := SurfaceTool.new()
	rt.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 22-12 (طلب main ٦:٢٨): الحوائط كانت بلا شباك — مباني مش حوائط.
	# شبابيك مضافة هندسياً: كل ٣ م أفقي وكل ٣ م طابق، ٠٫٩ × ١٫٣ م، بارزة ٣ سم.
	var wt := SurfaceTool.new()
	wt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var win_n := 0
	var placed := 0
	var skipped := 0
	var pts_sum := 0
	var pts_max := 0
	var tri_fail := 0
	var no_height := 0
	var max_h := 0.0
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	# 22-12 (ملاحظة main ٦:٢١): أول ٥٠ مبنى في الملف مش حوالين اللاعب — الكادر فضل فاضي.
	# الترتيب بقى بالأقرب للاعب الأول، فالنطاق المحدود يبان في الكادر فعلاً.
	var order := []
	var pp0: Vector3 = gref.player.global_position
	for bi3 in md["buildings"].size():
		var pl3: Array = md["buildings"][bi3].get("poly", [])
		if pl3.size() < 3:
			order.append([1.0e9, bi3])
			continue
		var cx3 := 0.0
		var cz3 := 0.0
		for q3 in pl3:
			cx3 += float(q3[0])
			cz3 += float(q3[1])
		cx3 /= float(pl3.size())
		cz3 /= float(pl3.size())
		order.append([Vector2(cx3 - pp0.x, cz3 - pp0.z).length(), bi3])
	order.sort()
	for pair3 in order:
		var b = md["buildings"][pair3[1]]
		if placed >= limit_n:
			break
		# 22-12: مبنى فوق راس اللاعب = كاميرا جوه حيطة. نطاق فاضي ١٢ م حوالين اللاعب.
		if float(pair3[0]) < 9.0:
			skipped += 1
			continue
		if not (b is Dictionary) or not b.has("poly"):
			skipped += 1
			continue
		var poly: Array = b["poly"]
		if poly.size() < 3:
			skipped += 1
			continue
		var h := float(b.get("height_m", 0.0))
		if h <= 0.5:
			h = float(b.get("floors", 2)) * 3.0
			no_height += 1
		h = clampf(h, 3.0, 60.0)
		max_h = maxf(max_h, h)
		var pts := PackedVector2Array()
		for q in poly:
			if not (q is Array) or q.size() < 2:
				continue
			var v := Vector2(float(q[0]), float(q[1]))
			pts.append(v)
			lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
			hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
		if pts.size() < 3:
			skipped += 1
			continue
		# جدران: شريط رأسي على كل ضلع، قاعدته أعلى نقطة في البصمة (مش هتغرق في الأرض)
		var base_y := -1e9
		for v in pts:
			base_y = maxf(base_y, gref.height_at(v.x, v.y))
		base_y -= 0.15
		for i in pts.size():
			var a: Vector2 = pts[i]
			var c: Vector2 = pts[(i + 1) % pts.size()]
			var e := c - a
			if e.length() < 0.05:
				continue
			var n := Vector3(-e.y, 0.0, e.x).normalized()
			# 22-12: الـUV كانت بإحداثيات العالم (بتوصل ١٠٠+) فالتكستشر مش بتتقرا صح.
			# بقيت UV محلية لكل ضلع: الطول على ٣ م والارتفاع على ٣ م.
			var el: float = e.length()
			var uv0 := Vector2(0.0, 0.0)
			var uv1 := Vector2(el / 2.0, 0.0)
			var uv2 := Vector2(el / 2.0, h / 2.0)
			var uv3 := Vector2(0.0, h / 2.0)
			var p0 := Vector3(a.x, base_y, a.y)
			var p1 := Vector3(c.x, base_y, c.y)
			var p2 := Vector3(c.x, base_y + h, c.y)
			var p3 := Vector3(a.x, base_y + h, a.y)
			# 22-12: تنويع لون كل مبنى (vertex color) — المدينة كلها طوب واحد بتبان مصنع.
			# 22-12 (طلب main ٦:٣٤): المدى ٠٫٧٨–١٫٠ كان ضيق فمفيش فرق بين مبنى ومبنى. بقى ٠٫٦٥–١٫١
			var tint := Color(0.65 + float(placed % 5) * 0.11, 0.66 + float(placed % 3) * 0.14, 0.62 + float(placed % 7) * 0.08)
			for tri in [[p0, p1, p2, uv0, uv1, uv2, n], [p0, p2, p3, uv0, uv2, uv3, n]]:
				for k in 3:
					st.set_normal(tri[6])
					st.set_uv(tri[3 + k])
					st.set_color(tint)
					st.add_vertex(tri[k])
		pts_sum += pts.size()
		pts_max = maxi(pts_max, pts.size())
		st = sts[placed % 3]
		# شبابيك على كل ضلع
		var floor_y := base_y + 1.4
		while floor_y + 1.3 < base_y + h - 0.6:
			for wi in pts.size():
				var wa: Vector2 = pts[wi]
				var wc: Vector2 = pts[(wi + 1) % pts.size()]
				var we := wc - wa
				var wl: float = we.length()
				if wl < 2.0:
					continue
				var wd := we / wl
				var wn := Vector3(-we.y, 0.0, we.x).normalized()
				var nwin: int = maxi(1, int(wl / 2.8))
				for k2 in nwin:
					var ctr: Vector2 = wa + wd * (wl * (float(k2) + 0.5) / float(nwin))
					# 22-12: العمودي بيتبع لف المضلع — لو طالع لجوه المبنى الشباك يختفي.
					var cmid2 := Vector2.ZERO
					for qq in pts:
						cmid2 += qq
					cmid2 /= float(pts.size())
					var ow := Vector2(ctr.x - cmid2.x, ctr.y - cmid2.y)
					var wn2 := wn
					if ow.length() > 0.01 and wn.dot(Vector3(ow.x, 0.0, ow.y)) < 0.0:
						wn2 = -wn
					var q0 := Vector3(ctr.x, floor_y, ctr.y) - Vector3(wd.x, 0.0, wd.y) * 0.45 + wn2 * 0.14
					var q1 := q0 + Vector3(wd.x, 0.0, wd.y) * 0.9
					var q2 := q1 + Vector3(0.0, 1.3, 0.0)
					var q3 := q0 + Vector3(0.0, 1.3, 0.0)
					for tri2 in [[q0, q1, q2], [q0, q2, q3]]:
						for k3 in 3:
							wt.set_normal(wn2)
							wt.set_uv(Vector2(0.0, 0.0))
							wt.add_vertex(tri2[k3])
					win_n += 1
			floor_y += 3.0
		# سطح
		var idx := Geometry2D.triangulate_polygon(pts)
		if idx.size() < 3:
			tri_fail += 1
		var roof_y := base_y + h
		for k in range(0, idx.size(), 3):
			var v0 := pts[idx[k]]
			var v1 := pts[idx[k + 1]]
			var v2 := pts[idx[k + 2]]
			for v in [v0, v1, v2]:
				rt.set_normal(Vector3.UP)
				rt.set_uv(Vector2(v.x * 0.25, v.y * 0.25))
				rt.add_vertex(Vector3(v.x, roof_y, v.y))
		placed += 1
		if placed % 50 == 0:
			print("CITY_PROGRESS placed=", placed, " ms=", Time.get_ticks_msec() - t0)
	var mi := MeshInstance3D.new()
	# 22-12: المادة فيها normal map — من غير تانجنت الميش بيطلع لون فلت/ماجنتا
	var mats3 := []
	for k8 in 3:
		var tx8 = load(["res://textures/Bricks105_color.jpg", "res://textures/Plaster001_color.jpg", "res://textures/terrain/Concrete034_color.jpg"][k8])
		if tx8 == null:
			tx8 = load("res://textures/wall_plaster.png")
		var mm8 := StandardMaterial3D.new()
		mm8.albedo_texture = tx8
		mm8.uv1_scale = Vector3(1.0, 1.0, 1.0)
		mm8.roughness = 0.92
		mm8.vertex_color_use_as_albedo = true
		mats3.append(mm8)
	for k7 in 3:
		var sm7: SurfaceTool = sts[k7]
		sm7.generate_tangents()
		var mi7 := MeshInstance3D.new()
		mi7.mesh = sm7.commit()
		mi7.material_override = mats3[k7]
		parent.add_child(mi7)
	# (الميش الواحد القديم اتشال — بقى ٣ ميشات بمادة لكل نوع فوق)
	# 22-12 (ملاحظة main ٦:٢٤): مادة الكيت كانت triplanar + vertex color + tint 0.3،
	# والميش الجديد مش بيورّي خامة (لون فلت وردي). مادة مستقلة بسيطة للمدينة:
	# تكستشر مباشر، UV من إحداثيات العالم، من غير vertex color ولا triplanar.
	var wall_mat: Material = null
	# 22-12 (ملاحظة main ٦:٢٦): Plaster001 بياضه شبه فلت فالمدينة بتبان بلا خامة.
	# الطوب هو اللي بيقرا كخامة من أول نظرة. التنويع لكل مبنى هو الخطوة اللي بعده.
	var wtex = load("res://textures/Bricks105_color.jpg")
	if wtex == null:
		wtex = load("res://textures/wall_plaster.png")
	if wtex != null:
		var wm2 := StandardMaterial3D.new()
		wm2.albedo_texture = wtex
		wm2.uv1_scale = Vector3(1.0, 1.0, 1.0)
		wm2.roughness = 0.92
		wm2.vertex_color_use_as_albedo = true
		wall_mat = wm2
	if wall_mat is StandardMaterial3D:
		var wm: StandardMaterial3D = wall_mat
		var tx = wm.albedo_texture
		print("CITY_MAT wall_tex=", (tx.resource_path if tx != null else "NULL"),
			" size=", (str(tx.get_size()) if tx != null else "-"),
			" uv_scale=", wm.uv1_scale, " triplanar=", wm.uv1_triplanar,
			" albedo=", wm.albedo_color, " shading=", wm.shading_mode)
	else:
		print("CITY_MAT wall_mat=", wall_mat)
	if wall_mat != null:
		mi.material_override = wall_mat
	parent.add_child(mi)
	var wi2 := MeshInstance3D.new()
	wi2.mesh = wt.commit()
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.10, 0.13, 0.17)
	wmat.roughness = 0.35
	wmat.metallic = 0.2
	# 22-12: اتجاه لف الشكوب مش مضمون — إلغاء الـculling يضمن إنها تبان من برّه
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wi2.material_override = wmat
	parent.add_child(wi2)
	print("CITY_WINDOWS n=", win_n)
	var ri := MeshInstance3D.new()
	ri.mesh = rt.commit()
	var roof_mat: Material = null
	var rtex = load("res://textures/roof_concrete.png")
	if rtex != null:
		var rm2 := StandardMaterial3D.new()
		rm2.albedo_texture = rtex
		rm2.uv1_scale = Vector3(0.35, 0.35, 0.35)
		rm2.roughness = 0.95
		roof_mat = rm2
	if roof_mat != null:
		ri.material_override = roof_mat
	parent.add_child(ri)
	var res := {"placed": placed, "skipped": skipped, "ms": Time.get_ticks_msec() - t0,
		"max_h": snappedf(max_h, 1), "lo": lo, "hi": hi,
		"wall_tris": -1, "roof_tris": ri.mesh.get_faces().size() / 3}
	res["tri_fail"] = tri_fail
	res["pts_avg"] = snappedf(float(pts_sum) / maxf(float(placed), 1.0), 1)
	res["pts_max"] = pts_max
	res["no_height"] = no_height
	print("CITY pts_avg=", res["pts_avg"], " pts_max=", pts_max, " tri_fail=", tri_fail, " no_height=", no_height)
	print("CITY placed=", placed, " skipped=", skipped, " ms=", res["ms"], " max_h=", res["max_h"],
		" bbox=", lo, "..", hi, " wall_tris=", res["wall_tris"], " roof_tris=", res["roof_tris"])
	return res

func _litab() -> void:
	var t0 := Time.get_ticks_msec()
	get_window().size = Vector2i(390, 844)
	for _rz in 3:
		await get_tree().process_frame
	var g2 = get_tree().current_scene
	for i in 8:
		await get_tree().process_frame
	print("LITAB scene_ready_ms=", Time.get_ticks_msec() - t0, " scene=", g2.name)
	if OS.get_cmdline_user_args().has("--litmatch"):
		Net.start_match()
		for _i in 90:
			await get_tree().process_frame
		g2 = get_tree().current_scene
		print("LITAB match_started_ms=", Time.get_ticks_msec() - t0, " scene=", g2.name)
	var pg = g2.get("player")
	if pg != null:
		pg.air = "ground"
		pg.rig.visible = true
		pg.global_position = Vector3(pg.global_position.x, g2.height_at(pg.global_position.x, pg.global_position.z) + 0.15, pg.global_position.z)
	for i in 24:
		await get_tree().process_frame
	print("LITAB grounded_ms=", Time.get_ticks_msec() - t0)
	if OS.get_cmdline_user_args().has("--littrees") and pg != null:
		var wr = g2.get("world")
		if wr != null and wr.get("tree_spots") != null and wr.tree_spots.size() > 0:
			var sp2: Vector3 = wr.tree_spots[0]
			pg.global_position = Vector3(sp2.x + 6.0, g2.height_at(sp2.x + 6.0, sp2.z + 10.0) + 0.15, sp2.z + 10.0)
			for _f2 in 20:
				await get_tree().process_frame
			var free_cam := Camera3D.new()
			g2.add_child(free_cam)
			var hud2 = g2.get("hud")
			if hud2 != null:
				hud2.visible = false
			free_cam.global_position = sp2 + Vector3(26.0, 11.0, 26.0)
			free_cam.look_at(sp2 + Vector3(0, 3.6, 0), Vector3.UP)
			free_cam.fov = 55
			# 23-12: الطبقة ٢٠ فيها بروكسي ظل الشجر (ألبييدو ٠٫٠٤) — كاميرا الهارنس كانت بترسمها
			# فالشجر كله بيطلع سيلويت أسود. كل كاميرات اللعبة بتستثنيها؛ الهارنس كان ناسيها.
			free_cam.cull_mask = 0xFFFFF & ~(1 << 19)
			# 23-12 (عيب في الميزان الخامس): كاميرا اللاعب كانت بترجع تاخد current كل فريم،
			# فساعة الكادر بتصوّر من كاميرا وساعة من التانية ⇒ تشغيلين بنفس الإحداثيات و٩٠٪ بكسل مختلف.
			var pcam = pg.get("cam")
			for _f3 in 6:
				if pcam != null:
					pcam.current = false
				free_cam.current = true
				await get_tree().process_frame
			print("LITAB trees_near=", wr.tree_spots.size(), " cam=", free_cam.global_position, " tree0=", sp2)
			# تشخيص الجسم الأسود
			var space := free_cam.get_world_3d().direct_space_state
			var from3: Vector3 = free_cam.global_position
			var to3: Vector3 = from3 - free_cam.global_transform.basis.z * 40.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from3, to3))
			if hit.is_empty():
				print("LITAB ray=no_hit")
			else:
				var col = hit.get("collider")
				print("LITAB ray_hit name=", (col.name if col != null else "?"), " class=", (col.get_class() if col != null else "?"), " pos=", hit.get("position"), " dist=", snappedf(from3.distance_to(hit.get("position")), 0.1))
			if OS.get_cmdline_user_args().has("--treehide"):
				var hid := 0
				for nd3 in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
					(nd3 as MultiMeshInstance3D).visible = false
					hid += 1
				print("LITAB treehide hidden=", hid)
			var gnd = g2.get("ground")
			if gnd == null:
				gnd = g2.find_child("Ground", true, false)
			if gnd != null:
				var m4 = gnd.find_children("*", "MeshInstance3D", true, false)
				if m4.size() > 0:
					var mm4 := m4[0] as MeshInstance3D
					if mm4.mesh != null:
						for s4 in mm4.mesh.get_surface_count():
							var mat4 = mm4.mesh.surface_get_material(s4)
							if mat4 is BaseMaterial3D:
								var b4 := mat4 as BaseMaterial3D
								print("GROUND surf=", s4, " tex=", (b4.albedo_texture.resource_path if b4.albedo_texture != null else "none"), " filter=", b4.texture_filter, " mip=", (b4.albedo_texture.get_mipmaps() if b4.albedo_texture != null else false), " uv1=", b4.uv1_scale)

	var we := get_tree().root.find_children("*", "WorldEnvironment", true, false)
	var env: Environment = null
	if we.size() > 0:
		env = (we[0] as WorldEnvironment).environment
	var sun: DirectionalLight3D = null
	for nd in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var d := nd as DirectionalLight3D
		if sun == null or d.light_energy > sun.light_energy:
			sun = d
	print("LITAB found we=", we.size(), " env=", env != null, " sun=", sun != null, " sun_energy=", snappedf(sun.light_energy, 0.01) if sun != null else -1.0)
	if env == null or sun == null:
		get_viewport().get_texture().get_image().save_png("/workspace/shots/lit_none.png")
		print("LITAB abort")
		get_tree().quit()
		return
	# 23-12 (طلب main ١١:٠٢): قياس ضوء/مادة الشجر قبل أي تعديل.
	print("LITAB sun energy=", snappedf(sun.light_energy, 0.01), " shadow=", sun.shadow_enabled, " max_dist=", snappedf(sun.directional_shadow_max_distance, 0.1), " cull_mask=", sun.light_cull_mask, " color=", sun.light_color)
	print("LITAB env amb_source=", env.ambient_light_source, " amb_energy=", snappedf(env.ambient_light_energy, 0.01), " sky_contrib=", snappedf(env.ambient_light_sky_contribution, 0.01), " amb_color=", env.ambient_light_color, " refl=", env.reflected_light_source, " exposure=", snappedf(env.tonemap_exposure, 0.01), " fog=", env.fog_enabled, " fog_density=", snappedf(env.fog_density, 0.0001))
	for nd2 in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
		var mi2 := nd2 as MultiMeshInstance3D
		if mi2.multimesh == null or mi2.multimesh.instance_count < 100:
			continue
		var mo2 = mi2.material_override
		var bc2 = Color(0, 0, 0, 0)
		var vc2 = false
		var sm2 = -1
		var cm2 = -1
		var at2 = "none"
		if mo2 is BaseMaterial3D:
			bc2 = (mo2 as BaseMaterial3D).albedo_color
			vc2 = (mo2 as BaseMaterial3D).vertex_color_use_as_albedo
			sm2 = (mo2 as BaseMaterial3D).shading_mode
			cm2 = (mo2 as BaseMaterial3D).cull_mode
			if (mo2 as BaseMaterial3D).albedo_texture != null:
				at2 = (mo2 as BaseMaterial3D).albedo_texture.resource_path
		var has_col2 = false
		var nc2 = 0
		if mi2.multimesh.mesh != null and mi2.multimesh.mesh.get_surface_count() > 0:
			var a2 := mi2.multimesh.mesh.surface_get_arrays(0)
			has_col2 = a2[Mesh.ARRAY_COLOR] != null
			if has_col2:
				nc2 = (a2[Mesh.ARRAY_COLOR] as PackedColorArray).size()
		print("TREEPROBE node=", mi2.name, " count=", mi2.multimesh.instance_count, " vis=", mi2.multimesh.visible_instance_count, " use_colors=", mi2.multimesh.use_colors, " color0=", mi2.multimesh.get_instance_color(0), " mesh_cols=", has_col2, "/", nc2, " albedo=", bc2, " vc_as_albedo=", vc2, " shading=", sm2, " cull=", cm2, " tex=", at2, " layers=", mi2.layers)
	# 23-12 (main ١١:٢٢): منحنى الضرر بعد التظبيط على ببجي — ٤ نقاط مقيسة من الدالة الحقيقية
	if g2.get("player") != null:
		var pl3 = g2.player
		for dd in [10.0, 60.0, 200.0, 445.0]:
			print("DMG ar@", dd, "m=", snappedf(pl3.damage_at("ar", dd), 0.1), "  m416@", dd, "m=", snappedf(pl3.damage_at("m416", dd), 0.1), "  smg=", snappedf(pl3.damage_at("smg", dd), 0.1), "  sniper=", snappedf(pl3.damage_at("sniper", dd), 0.1))
		print("DMG armor_reduce=", pl3.ARMOR_REDUCE, " recoil_stance=", pl3.RECOIL_STANCE, " speeds=", pl3.SPEEDS, " sprint=", pl3.SPRINT_SPEED)
	# 23-12: قياس زمن الفيزياء الحقيقي — مقارنة محرك جودت الافتراضي وJolt.
	var phys_sum := 0.0
	var phys_n := 0
	for _pf in 60:
		await get_tree().physics_frame
		phys_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		phys_n += 1
	print("PHYSBENCH engine=", ProjectSettings.get_setting("physics/3d/physics_engine", "GodotPhysics3D"), " frames=", phys_n, " avg_ms=", snappedf(phys_sum / float(max(1, phys_n)) * 1000.0, 0.01))
	sun.shadow_enabled = false
	env.ssao_enabled = false
	env.ssil_enabled = false
	for i in 6:
		await _wait_frames(1)
	get_viewport().get_texture().get_image().save_png("/workspace/shots/lit_before.png")
	print("LITAB before_ms=", Time.get_ticks_msec() - t0, " viewport=", get_viewport().get_visible_rect().size)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_bias = 0.03
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.5
	for i in 6:
		await _wait_frames(1)
	get_viewport().get_texture().get_image().save_png("/workspace/shots/lit_after.png")
	print("LITAB after_ms=", Time.get_ticks_msec() - t0, " shadow=", sun.shadow_enabled, " ssao=", env.ssao_enabled)
	get_tree().quit()
