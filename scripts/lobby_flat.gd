extends Control
# ============================================================================
# ٢٨-١٢ (main ٢٣:١٨): اللوبي — «لوبي جبار وشديد وعملاق».
#   ألوان من app.css بتاع lami-hoon: bg #08080a · gold #c8a35b · text #f2e6c8
#   border #4a3f2c · fire #a3562f · gradient #0d0c0f→#141013→#0b0a0c
#   التخطيط: شخصية بتلف في النص · أصحاب شمال · مودات يمين بكروت · زرار ابدأ تحت
#   شريط علوي (عملات/رتبة/موسم) · شريط أحداث بيلف · ٤ خانات فريق.
# ============================================================================
const BG := Color("#08080a")
const GOLD := Color("#c8a35b")
const TEXT := Color("#f2e6c8")
const BORDER := Color("#4a3f2c")
const FIRE := Color("#a3562f")

var t := 0.0
var player_model: Node3D = null
var _vp: SubViewport = null
var _cam: Camera3D = null
var _events: Array = ["بدأ الموسم الجديد — الرتب بتتصفّر كل ٣٠ يوم", "الجولة الجاية بعد ٤ دقايق", "٣ من أصحابك أونلاين", "خصم ٢٠٪ على صندوق الأسلحة"]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_viewport()


func _make_viewport() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(560, 640)
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	add_child(_vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.30, 0.24)
	env.ambient_light_energy = 1.6
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, 34, 0)
	key.light_energy = 2.2
	key.light_color = Color(1.0, 0.88, 0.70)
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, -140, 0)
	rim.light_energy = 1.1
	rim.light_color = Color(0.55, 0.68, 0.95)
	_vp.add_child(rim)
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 1.15, 2.9)
	_cam.fov = 42.0
	_vp.add_child(_cam)
	_cam.current = true
	_cam.look_at(Vector3(0, 1.0, 0))
	print("LOBBYVP cam_pos=", _cam.position, " current=", _cam.current, " vp=", _vp.size)
	_load_char()


func _load_char() -> void:
	var cands := ["res://models/char/soldier.glb", "res://models/soldier.glb"]
	for c in cands:
		if not ResourceLoader.exists(c):
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(c), st) != OK:
			continue
		var scn: Node = doc.generate_scene(st)
		player_model = Node3D.new()
		player_model.add_child(scn)
		_vp.add_child(player_model)
		# ٢٨-١٢: مشهد الجندي فيه أكتر من جسم متباعد — بنقيس **أكبر ميش** بس (مش الـAABB كله).
		var best: MeshInstance3D = null
		var best_t := 0
		for mi in player_model.find_children("*", "MeshInstance3D", true, false):
			var mm := (mi as MeshInstance3D)
			if mm.mesh == null:
				continue
			var tt := 0
			for si in mm.mesh.get_surface_count():
				var arr = mm.mesh.surface_get_arrays(si)
				var idx = arr[Mesh.ARRAY_INDEX]
				tt += (idx.size() / 3) if idx != null else 0
			if tt > best_t:
				best_t = tt
				best = mm
		var box := AABB()
		if best != null:
			# ٢٨-١٢: المقاس الحقيقي = الـtransform الكامل، مش get_aabb المحلي (ده اللي ضلّلني قبل كده).
			box = best.global_transform * best.get_aabb()
		if box.size.y > 0.01:
			var s := 1.8 / box.size.y
			player_model.scale = Vector3(s, s, s)
			var ctr := box.position + box.size * 0.5
			player_model.position = Vector3(-ctr.x * s, -box.position.y * s, -ctr.z * s)
			print("LOBBY best_mesh tris=", best_t, " aabb=", box.size, " scale=", s, " pos=", player_model.position)
		print("LOBBY char=", c, " size=", box.size, " scale=", player_model.scale)
		return
	print("LOBBY char=none")


func _process(delta: float) -> void:
	t += delta
	if player_model != null:
		player_model.rotation.y = t * 0.6
	queue_redraw()


func _box(r: Rect2, col: Color, r2: int = 0) -> void:
	draw_rect(r, col, true)
	if r2 > 0:
		draw_rect(r, BORDER, false, float(r2))


func _txt(pos: Vector2, s: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := ThemeDB.fallback_font
	draw_string(f, pos, s, align, -1, size, col)


func _draw() -> void:
	var w := size.x
	var h := size.y
	# خلفية متدرّجة
	var steps := 24
	for i in steps:
		var f := float(i) / float(steps)
		var c := Color("#0d0c0f").lerp(Color("#141013"), f)
		draw_rect(Rect2(0, h * f, w, h / float(steps) + 1.0), c)
	# هالة ذهبية خلف الشخصية
	var cx := w * 0.5
	var cy := h * 0.52
	for i in 10:
		var rr := 120.0 + float(i) * 26.0
		var a := 0.05 * (1.0 - float(i) / 10.0)
		draw_circle(Vector2(cx, cy), rr, Color(GOLD.r, GOLD.g, GOLD.b, a))
	# الشخصية
	if _vp != null and _vp.get_texture() != null:
		var tw := 380.0
		var th := tw * 640.0 / 560.0
		draw_texture_rect(_vp.get_texture(), Rect2(cx - tw * 0.5, cy - th * 0.58, tw, th), false)
	# الشريط العلوي
	var tb := Rect2(0, 0, w, 54)
	_box(tb, Color(0.05, 0.05, 0.06, 0.92))
	draw_line(Vector2(0, 54), Vector2(w, 54), BORDER, 2.0)
	_txt(Vector2(18, 34), "🪙 1,240", 20, GOLD)
	_txt(Vector2(w * 0.30, 34), "الرتبة: ذهبي II", 20, TEXT)
	_txt(Vector2(w * 0.58, 34), "الموسم 3 · 12 يوم", 20, TEXT)
	_txt(Vector2(w - 150, 34), "مهند", 20, GOLD)
	# شريط الأحداث
	var eb := Rect2(0, 58, w, 30)
	_box(eb, Color(0.09, 0.07, 0.06, 0.95))
	var msg: String = str(_events[int(t / 4.0) % _events.size()])
	_txt(Vector2(w * 0.5, 79), msg, 16, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	# أصحاب شمال
	var fx := 22.0
	var fy := 108.0
	_txt(Vector2(fx, fy - 8), "الأصحاب · 4/6", 18, GOLD)
	for i in 4:
		var r := Rect2(fx, fy + float(i) * 62.0, 236, 54)
		_box(r, Color(0.08, 0.08, 0.09, 0.88), 1)
		draw_circle(Vector2(fx + 27, fy + 27 + float(i) * 62.0), 18, Color(0.22, 0.20, 0.17))
		_txt(Vector2(fx + 54, fy + 26 + float(i) * 62.0), ["سيف", "نور", "كريم", "مصطفى"][i], 17, TEXT)
		_txt(Vector2(fx + 54, fy + 45 + float(i) * 62.0), "أونلاين · جاهز", 13, Color(0.55, 0.75, 0.5))
	# مودات يمين
	var mx := w - 258.0
	_txt(Vector2(mx, 100), "المودات", 18, GOLD)
	for i in 3:
		var r2 := Rect2(mx, 108.0 + float(i) * 84.0, 236, 74)
		_box(r2, Color(0.09, 0.08, 0.09, 0.9), 1)
		draw_rect(Rect2(mx, 108.0 + float(i) * 84.0, 4, 74), GOLD if i == 0 else BORDER, true)
		_txt(Vector2(mx + 14, 134.0 + float(i) * 84.0), ["حرب الشوارع", "صندوق الليل", "سباق الرمل"][i], 17, TEXT)
		_txt(Vector2(mx + 14, 156.0 + float(i) * 84.0), ["٦٤ لاعب · جولة", "٣ جولات · جوائز", "تحمّل · سرعة"][i], 13, Color(0.7, 0.65, 0.58))
	# أربع خانات فريق
	var sq := Rect2(w * 0.5 - 190, h - 156, 380, 56)
	for i in 4:
		var r3 := Rect2(sq.position.x + float(i) * 96.0, sq.position.y, 88, 56)
		_box(r3, Color(0.10, 0.09, 0.10, 0.9), 1)
		draw_circle(r3.position + Vector2(44, 22), 13, Color(0.20, 0.18, 0.15))
		_txt(r3.position + Vector2(22, 50), "خانة %d" % (i + 1), 11, Color(0.6, 0.56, 0.5))
	# زرار ابدأ
	var bw := 300.0
	var br := Rect2(w * 0.5 - bw * 0.5, h - 84, bw, 62)
	draw_rect(br, FIRE, true)
	draw_rect(br, GOLD, false, 2.0)
	_txt(Vector2(w * 0.5, h - 44), "ابدأ اللعب", 26, Color(1, 0.96, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(w * 0.5, h - 12), "v0.9.14 · HPI by HONDA", 11, Color(0.45, 0.42, 0.38), HORIZONTAL_ALIGNMENT_CENTER)
