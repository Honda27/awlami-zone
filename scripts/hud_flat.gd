extends Control
# ============================================================================
# ٢٨-١٢ (main ٢٢:٣٧): HUD v0.9.14 — مطابق لصورة الشاشة (1568×752)، كل الإحداثيات
# نسبية من الصورة نفسها. بيتحط فوق الماتش الحقيقي في CanvasLayer.
# ============================================================================
const GOLD := Color8(200, 163, 91)
const TEXT := Color8(242, 230, 200)
const ORANGE := Color8(230, 130, 78)
const GREEN := Color8(92, 190, 110)
const DARKBOX := Color8(28, 24, 22)

# [x, y, r] من الصورة
var btns := [
	["حقيبة", 0.035, 0.592, 0.014],
	["التقاط", 0.168, 0.715, 0.014],
	["علاج", 0.168, 0.879, 0.014],
	["المزيد", 0.823, 0.689, 0.014],
	["قنص/قصف", 0.898, 0.715, 0.014],
	["تصويب", 0.967, 0.689, 0.014],
	["تعليم", 0.818, 0.836, 0.014],
	["قفز", 0.875, 0.879, 0.014],
]
var squad := [["ب ي", "برّانص", 0.075], ["ع", "عقاب", 0.146], ["د", "درّجة", 0.196]]
var names := ["شغّ", "غاز", "غاز", "ح"]

var _mapc: Control = null


var _mo = null

func _ready() -> void:
	# ٢٨-١٢ (main ٢٣:٢٥): وحدة حركة الـHUD — ٩ بنود، ملف مستقل مش بيلغي أي رسم موجود.
	_mo = (load("res://scripts/hud_motion.gd") as GDScript).new()
	add_child(_mo)
	_mo.hud = self
	_mapc = (load("res://scripts/menu_map.gd") as GDScript).new()
	_mapc.clip_contents = true
	_mapc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mapc)
	var mp := _map_rect()
	_mapc.position = mp.position
	_mapc.size = mp.size
	_load_map_data()


func _process(delta: float) -> void:
	if _mo != null:
		_mo.tick(delta)


func _load_map_data() -> void:
	var f := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return
	var cand: Array = []
	for b in (d.get("buildings", []) as Array):
		var poly: Array = b.get("poly", [])
		if poly.size() >= 3:
			cand.append([float(b.get("area_m2", 0.0)), poly])
	cand.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	var mn := Vector2(9e9, 9e9)
	var mx := Vector2(-9e9, -9e9)
	for i in mini(350, cand.size()):
		var pv := PackedVector2Array()
		for pt in (cand[i][1] as Array):
			var v := Vector2(float(pt[0]), float(pt[1]))
			pv.append(v)
			mn = Vector2(minf(mn.x, v.x), minf(mn.y, v.y))
			mx = Vector2(maxf(mx.x, v.x), maxf(mx.y, v.y))
		_mapc.polys.append(pv)
	for r in (d.get("roads", []) as Array):
		var pts: Array = r.get("pts", [])
		if pts.size() < 2:
			continue
		var lv := PackedVector2Array()
		for pt in pts:
			lv.append(Vector2(float(pt[0]), float(pt[1])))
		_mapc.lines.append([lv, float(r.get("width_m", 6.0))])
	_mapc.center = (mn + mx) * 0.5
	_mapc.view_m = 400.0
	_mapc.loaded = true
	print("HUDMAP buildings=", _mapc.polys.size(), " roads=", _mapc.lines.size())


func _map_rect() -> Rect2:
	var vs := get_viewport_rect().size
	return Rect2(vs.x * 0.867, vs.y * 0.029, vs.x * 0.123, vs.y * 0.224)


func _draw() -> void:
	var vs := get_viewport_rect().size
	var w := vs.x
	var h := vs.y
	var font := ThemeDB.fallback_font
	var fs := int(h * 0.024)

	# ١- خريطة صغيرة فوق يمين + مثلث اللاعب + التسميات
	var mp := _map_rect()
	_mapc.position = mp.position
	_mapc.size = mp.size
	draw_rect(mp, Color8(26, 22, 28), true)
	var tri := PackedVector2Array([mp.position + Vector2(mp.size.x * 0.5, mp.size.y * 0.52),
		mp.position + Vector2(mp.size.x * 0.5 - 8, mp.size.y * 0.52 + 14),
		mp.position + Vector2(mp.size.x * 0.5 + 8, mp.size.y * 0.52 + 14)])
	draw_colored_polygon(tri, Color(1, 1, 1, 0.95))
	draw_string(font, mp.position + Vector2(mp.size.x * 0.08, mp.size.y - 8), "حانة البرية",
		HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.018), TEXT)
	draw_string(font, mp.position + Vector2(mp.size.x * 0.02, mp.size.y + h * 0.026), "بيانات الخريطة من OpenStreetMap",
		HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.015), Color(0.6, 0.58, 0.52, 0.9))

	# ٢- ٣ شرائط حياة فوق شمال + حرف + اسم
	for sq in squad:
		var y: float = float(sq[2]) * h
		draw_rect(Rect2(w * 0.023, y, w * 0.125, h * 0.014), Color8(30, 26, 24), true)
		draw_rect(Rect2(w * 0.023, y, w * 0.125 * 0.55, h * 0.014), GREEN, true)
		draw_rect(Rect2(w * 0.141, y - h * 0.004, h * 0.028, h * 0.022), Color8(38, 32, 28), true)
		draw_string(font, Vector2(w * 0.145, y + h * 0.014), str(sq[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.018), TEXT)
		draw_string(font, Vector2(w * 0.152, y + h * 0.014), str(sq[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.018), Color(0.85, 0.80, 0.70))

	# ٣- شريط الأسماء فوق نص + «١٢ حي»
	var bar := Rect2(w * 0.333, h * 0.024, w * 0.335, h * 0.040)
	draw_rect(bar, Color(0.06, 0.05, 0.06, 0.55), true)
	draw_rect(bar, Color(1, 1, 1, 0.08), false, 1.0)
	for i in names.size():
		var cx := bar.position.x + bar.size.x * (float(i) + 0.5) / float(names.size())
		var tw := font.get_string_size(str(names[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(cx - tw * 0.5, bar.position.y + bar.size.y * 0.70), str(names[i]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TEXT)
	draw_string(font, Vector2(w * 0.045, h * 0.045), "١٢ حي", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TEXT)

	# ٤- بلوك النص شمال (صفّان) + خط برتقالي رفيع
	var lines2 := ["عقاب صفّ توتس", "برّانص صفّ تطل"]
	for i in lines2.size():
		var by: float = h * 0.389 + float(i) * h * 0.042
		var bx := Rect2(w * 0.022, by, w * 0.060, h * 0.036)
		draw_rect(bx, Color(0.10, 0.09, 0.09, 0.85), true)
		draw_rect(Rect2(bx.position.x + bx.size.x - 2, bx.position.y, 2, bx.size.y), ORANGE, true)
		draw_string(font, Vector2(bx.position.x + 4, by + h * 0.026), str(lines2[i]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.020), Color(0.88, 0.84, 0.76))

	# ٥- عصا التحكم (دايرة منقّطة + دايرة صلبة)
	var stick := Vector2(w * 0.060, h * 0.792)
	draw_arc(stick, h * 0.107, 0.0, TAU, 64, Color(1, 1, 1, 0.35), 1.5)
	draw_circle(stick, h * 0.048, Color(0.45, 0.43, 0.42, 0.55))

	# ٦- أزرار دائرية + «نار»
	for bt in btns:
		var c := Vector2(float(bt[1]) * w, float(bt[2]) * h)
		var r: float = float(bt[3]) * w
		draw_circle(c, r, Color(0.10, 0.09, 0.10, 0.78))
		draw_arc(c, r, 0.0, TAU, 40, Color(GOLD.r, GOLD.g, GOLD.b, 0.45), 1.2)
		var fs2 := int(r * 0.62)
		var t2 := str(bt[0])
		var tw2 := font.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		draw_string(font, c + Vector2(-tw2 * 0.5, fs2 * 0.36), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, TEXT)
	var fire := Vector2(w * 0.952, h * 0.848)
	var fr: float = h * 0.062
	draw_circle(fire, fr, ORANGE)
	draw_arc(fire, fr, 0.0, TAU, 48, Color(1, 0.85, 0.70, 0.6), 2.0)
	var ffs := int(fr * 0.5)
	var ftw := font.get_string_size("نار", HORIZONTAL_ALIGNMENT_LEFT, -1, ffs).x
	draw_string(font, fire + Vector2(-ftw * 0.5, ffs * 0.36), "نار", HORIZONTAL_ALIGNMENT_LEFT, -1, ffs, Color8(40, 20, 10))

	# ٧- بلوك السلاح يمين وسط
	draw_string(font, Vector2(w * 0.895, h * 0.443), "AK · بتدقية مجموعية", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.022), TEXT)
	var big := int(h * 0.060)
	draw_string(font, Vector2(w * 0.930, h * 0.520), "٧٤", HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(0.97, 0.95, 0.90))
	draw_string(font, Vector2(w * 0.892, h * 0.500), "من ١٣٠", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.022), TEXT)

	# ٨- شريط حياة عريض تحت + الرقم
	draw_rect(Rect2(w * 0.440, h * 0.892, w * 0.134, h * 0.016), Color8(30, 26, 24), true)
	draw_rect(Rect2(w * 0.440, h * 0.892, w * 0.134 * 0.57, h * 0.016), GREEN, true)
	draw_string(font, Vector2(w * 0.585, h * 0.908), "٧٤", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.030), TEXT)

	# ٩- الإصدار
	draw_string(font, Vector2(w * 0.022, h * 0.962), "v0.9.14 · HPI by HONDA", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.019), Color(0.55, 0.53, 0.48))

	# ٢٨-١٢: طبقة الحركة فوق كل الرسم (لف/وميض/بادج/عدّاد/حلقة تذخير/هزة).
	if _mo != null:
		_mo.draw_extras(self, null)
