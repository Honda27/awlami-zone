extends Control
# ============================================================================
# ٢٨-١٢ (main ٢٢:٣١): قائمة v0.9.14 مسطّحة — مطابقة من صورة الشاشة الأصلية.
#   سما متدرجة (17,18,20) فوق → (58,50,39) عند ٧٠٪ → (17,16,14) تحت
#   ظل مباني مسطّح (71,63,50) + أرض منحنية داكنة (31,28,23)
#   أزرار دائرية زجاجية (42,37,31) بنص أبيض · زر «نار» برتقالي (230,130,78)
# كل الإحداثيات نسبية (0..1) من صورة 1568×752.
# ============================================================================

const TOP := Color8(13, 12, 15)
const MID := Color8(20, 16, 19)
const BOT := Color8(17, 16, 14)
const SIL := Color8(58, 50, 44)
const GROUND := Color8(14, 12, 15)
const GLASS := Color8(23, 19, 26)
const GOLD := Color8(200, 163, 91)
const TEXT := Color8(242, 230, 200)
const ORANGE := Color8(226, 192, 122)

# [نص، x، y، نصف القطر، لون مميز]
var buttons := [
	["تكتيكي", 0.045, 0.470, 0.021, false],
	["تمويه", 0.045, 0.600, 0.021, false],
	["حقيبة", 0.140, 0.560, 0.021, false],
	["التقاط", 0.168, 0.760, 0.021, false],
	["علاج", 0.168, 0.895, 0.021, false],
	["المزيد", 0.790, 0.700, 0.021, false],
	["قنص/قصف", 0.878, 0.745, 0.021, false],
	["تصويب", 0.962, 0.700, 0.021, false],
	["تعليم", 0.790, 0.860, 0.021, false],
	["قفز", 0.876, 0.905, 0.021, false],
	["نار", 0.958, 0.845, 0.031, true],
]

# مباني السيلويت: [x0, عرض، ارتفاع] — خط الأرض 0.72
var blocks := [
	[0.00, 0.10, 0.06], [0.08, 0.09, 0.10], [0.17, 0.10, 0.17], [0.26, 0.03, 0.02],
	[0.29, 0.10, 0.06], [0.36, 0.09, 0.11], [0.45, 0.10, 0.05], [0.52, 0.06, 0.02],
	[0.55, 0.10, 0.12], [0.64, 0.10, 0.05], [0.73, 0.10, 0.07], [0.84, 0.10, 0.09],
	[0.93, 0.09, 0.05],
]


var _bpolys: Array = []   # كل مبنى: PackedVector2Array بإحداثيات العالم
var _rlines: Array = []   # كل طريق: PackedVector2Array
var _mb := Rect2()
var _map_loaded := false
var big_map := false
var _mcenter := Vector2.ZERO
var _mapc: Control = null


# ٢٨-١٢ (main ٢٢:٣٤): الخريطة الصغيرة بشكل الأرض الحقيقي — ١٣٥٤ مبنى + ٤٥٢ طريق
# من `data/map_masaken_el_salam.json` (نفس الملف اللي البلدة اتبنت منه).
func _load_map() -> void:
	_map_loaded = true
	var f := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
	if f == null:
		print("MENUMAP missing_json")
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		print("MENUMAP bad_json")
		return
	# ٢٨-١٢ (main ٢٢:٣٥): ١٣٥٤ مبنى كحدود على مساحة صغيرة = شبكة خطوط. بنملأ
	# أكبر ٣٥٠ مبنى بالمساحة، والباقي بيتشال، والمقياس بيتحسب على اللي فاضل.
	var cand: Array = []
	for b in (d.get("buildings", []) as Array):
		var poly: Array = b.get("poly", [])
		if poly.size() < 3:
			continue
		cand.append([float(b.get("area_m2", 0.0)), poly])
	cand.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	var keep: int = mini(350, cand.size())
	var mn := Vector2(9e9, 9e9)
	var mx := Vector2(-9e9, -9e9)
	for i in keep:
		var pv := PackedVector2Array()
		for pt in (cand[i][1] as Array):
			var v := Vector2(float(pt[0]), float(pt[1]))
			pv.append(v)
			mn = Vector2(minf(mn.x, v.x), minf(mn.y, v.y))
			mx = Vector2(maxf(mx.x, v.x), maxf(mx.y, v.y))
		_bpolys.append(pv)
	for r in (d.get("roads", []) as Array):
		var pts: Array = r.get("pts", [])
		if pts.size() < 2:
			continue
		var lv := PackedVector2Array()
		for pt in pts:
			var v := Vector2(float(pt[0]), float(pt[1]))
			lv.append(v)
		_rlines.append([lv, float(r.get("width_m", 6.0))])
	_mb = Rect2(mn, mx - mn)
	_mcenter = _mb.position + _mb.size * 0.5
	print("MENUMAP buildings=", _bpolys.size(), " of ", cand.size(), " roads=", _rlines.size(), " bounds=", _mb)


func _map_panel(w: float, h: float) -> Rect2:
	if big_map:
		return Rect2((w - 512.0) * 0.5, (h - 512.0) * 0.5, 512.0, 512.0)
	return Rect2(w * 0.755, h * 0.035, w * 0.225, h * 0.275)


func _ensure_map_child() -> void:
	if _mapc != null:
		return
	_mapc = (load("res://scripts/menu_map.gd") as GDScript).new()
	_mapc.clip_contents = true
	_mapc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mapc)


func _ready() -> void:
	_ensure_map_child()


func _draw_map_items() -> void:
	if not _map_loaded:
		_load_map()
	var szc := _mapc.size
	draw_rect(Rect2(Vector2.ZERO, szc), Color8(20, 18, 26), true)
	draw_rect(Rect2(Vector2.ZERO, szc), Color8(74, 63, 44), false, 1.0)
	if _mb.size.x <= 1.0:
		return
	var inner := Rect2(Vector2(4, 4), szc - Vector2(8, 8))
	var view_m: float = 600.0 if big_map else 400.0
	var k: float = minf(inner.size.x, inner.size.y) / view_m
	var off: Vector2 = inner.position + inner.size * 0.5 - _mcenter * k
	for e in _rlines:
		var lv: PackedVector2Array = e[0]
		var pv := PackedVector2Array()
		for v in lv:
			pv.append(off + v * k)
		draw_polyline(pv, Color8(58, 52, 40), 2.0)
	var bc := Color8(107, 90, 62)
	for poly in _bpolys:
		var pv2 := PackedVector2Array()
		for v in poly:
			pv2.append(off + v * k)
		draw_colored_polygon(pv2, bc)
	for e2 in _rlines:
		var lv2: PackedVector2Array = e2[0]
		var wm2: float = float(e2[1])
		if wm2 < 10.0:
			continue
		var pv3 := PackedVector2Array()
		for v in lv2:
			pv3.append(off + v * k)
		draw_polyline(pv3, Color8(96, 88, 70), 3.0)


func _draw_topbar(w: float, h: float) -> void:
	var bar := Rect2(w * 0.335, h * 0.030, w * 0.335, h * 0.048)
	draw_rect(bar, Color(0.08, 0.08, 0.08, 0.72), true)
	draw_rect(bar, Color(1, 1, 1, 0.10), false, 1.0)
	var font := ThemeDB.fallback_font
	var fs := int(h * 0.021)
	var names := ["نار", "شجاع", "غازي", "حي"]
	var n := names.size()
	for i in n:
		var cx := bar.position.x + bar.size.x * (float(i) + 0.5) / float(n)
		var tw := font.get_string_size(str(names[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(cx - tw * 0.5, bar.position.y + bar.size.y * 0.68), str(names[i]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.92, 0.90, 0.86, 0.9))
	draw_string(font, Vector2(bar.position.x - w * 0.09, bar.position.y + bar.size.y * 0.68), "١٢ حي",
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.92, 0.90, 0.86, 0.9))


func _draw() -> void:
	var vs := get_viewport_rect().size
	var w := vs.x
	var h := vs.y
	# ١- التدرّج
	var steps := 64
	for i in steps:
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var c := _grad(t0)
		draw_rect(Rect2(0, t0 * h, w, (t1 - t0) * h + 1.0), c, true)
	# ٢- ظل المباني
	var base_y := 0.72 * h
	for b in blocks:
		var x0: float = float(b[0]) * w
		var bw: float = float(b[1]) * w
		var bh: float = float(b[2]) * h
		draw_rect(Rect2(x0, base_y - bh, bw, bh + 0.02 * h), SIL, true)
	# ٣- الأرض المنحنية (قوس عريض داكن)
	var pts := PackedVector2Array()
	pts.append(Vector2(0, h))
	pts.append(Vector2(0, 0.83 * h))
	var n := 48
	for i in n + 1:
		var t := float(i) / float(n)
		var x := t * w
		var y := (0.83 - 0.10 * sin(t * PI)) * h
		pts.append(Vector2(x, y))
	pts.append(Vector2(w, 0.83 * h))
	pts.append(Vector2(w, h))
	draw_colored_polygon(pts, GROUND)
	# ٣ب- الخريطة الصغيرة (كنترول فرعي مقصوص) + الشريط العلوي
	var mp := _map_panel(w, h)
	_mapc.position = mp.position
	_mapc.size = mp.size
	if not _map_loaded:
		_load_map()
	_mapc.polys = _bpolys
	_mapc.lines = _rlines
	_mapc.center = _mcenter
	_mapc.view_m = 600.0 if big_map else 400.0
	_mapc.loaded = true
	_mapc.queue_redraw()
	_draw_topbar(w, h)
	# ٤- الأزرار
	var font := ThemeDB.fallback_font
	for bt in buttons:
		var c := Vector2(float(bt[1]) * w, float(bt[2]) * h)
		var r: float = float(bt[3]) * w
		var hot: bool = bool(bt[4])
		var fill := ORANGE if hot else GLASS
		draw_circle(c, r, fill)
		draw_arc(c, r, 0.0, TAU, 48, Color(GOLD.r, GOLD.g, GOLD.b, 0.55 if not hot else 0.9), maxf(1.0, r * 0.05))
		var fs := int(r * 0.46)
		var txt := str(bt[0])
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-tw * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TEXT)
	# ٥- سطر الإصدار
	var vfs := int(h * 0.022)
	draw_string(font, Vector2(0.015 * w, h - 0.012 * h), "v0.9.14 · HPI by HONDA",
		HORIZONTAL_ALIGNMENT_LEFT, -1, vfs, Color(0.75, 0.72, 0.68, 0.85))


func _grad(t: float) -> Color:
	if t < 0.70:
		return TOP.lerp(MID, t / 0.70)
	return MID.lerp(BOT, (t - 0.70) / 0.30)
