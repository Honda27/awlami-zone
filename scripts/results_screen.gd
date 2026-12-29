extends Control
signal again_pressed
signal home_pressed
# ============================================================================
# ٢٨-١٢ (main ٢٣:٣١): شاشة النتائج — بتقرا `user://match_summary.json`.
#   العقد: `display` = ٨ صفوف ثابتة الترتيب {key,label,value,of}.
#   قواعد: `of = 0` ⇒ الرقم لوحده من غير «من ٠» · صفر مش فراغ (صفر بيتكتب).
#   ألوان: نفس ثيم اللوبي/الـHUD (bg #08080a · gold #c8a35b · text #f2e6c8).
# ============================================================================
const BG := Color("#08080a")
const GOLD := Color("#c8a35b")
const TEXT := Color("#f2e6c8")
const BORDER := Color("#4a3f2c")
const FIRE := Color("#a3562f")
const PATH := "user://match_summary.json"

var data: Dictionary = {}
var display: Array = []
var t := 0.0
# ٢٩-١٢ (main): XP وتغيّر التير بتيجي من main._show_results عن طريق setup().
var extra: Dictionary = {}
var _btn_again: Button = null
var _btn_home: Button = null


func setup(d: Dictionary) -> void:
	extra = d


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	load_summary()
	_make_buttons()
	_layout_buttons()
	_measure()


func _make_buttons() -> void:
	_btn_again = _mk("مباراة أخرى", true)
	_btn_again.name = "btn_again"
	_btn_again.pressed.connect(_on_again)
	_btn_home = _mk("الرئيسية", false)
	_btn_home.name = "btn_home"
	_btn_home.pressed.connect(_on_home)


func _mk(label: String, accent: bool) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(1, 0.96, 0.9))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	var sb := StyleBoxFlat.new()
	sb.bg_color = FIRE if accent else Color(0.10, 0.09, 0.10, 0.96)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.bg_color = Color(0.16, 0.13, 0.12, 0.98) if accent else Color(0.16, 0.14, 0.14, 0.98)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	add_child(b)
	return b


func _layout_buttons() -> void:
	var vp := get_viewport_rect().size
	var w: float = vp.x
	var h: float = vp.y
	var bw: float = minf(300.0, w * 0.40)
	var bh: float = maxf(52.0, h * 0.14)
	var gap: float = w * 0.03
	_btn_again.size = Vector2(bw, bh)
	_btn_home.size = Vector2(bw, bh)
	_btn_again.position = Vector2(w * 0.5 - bw - gap * 0.5, h * 0.82)
	_btn_home.position = Vector2(w * 0.5 + gap * 0.5, h * 0.82)


func _on_again() -> void:
	print("RESULT pressed=again")
	again_pressed.emit()


func _on_home() -> void:
	print("RESULT pressed=home")
	home_pressed.emit()


func _ar(src: String) -> String:
	var out := ""
	for ch in src:
		var c := ch.unicode_at(0)
		if c >= 48 and c <= 57:
			out += char(c + 1584)
		else:
			out += ch
	return out


func _tier_for(rp: int) -> String:
	if rp < 0:
		return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_modes.json"))
	if typeof(d) != TYPE_DICTIONARY:
		return ""
	var rows = d.get("ladder", [])
	if typeof(rows) != TYPE_ARRAY:
		return ""
	var nm := ""
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if int(row.get("rp", 0)) <= rp:
			nm = str(row.get("name", nm))
	return nm


func _measure() -> void:
	var live := 0
	if _btn_again != null and _btn_again.pressed.get_connections().size() > 0:
		live += 1
	if _btn_home != null and _btn_home.pressed.get_connections().size() > 0:
		live += 1
	var rf := int(extra.get("rp_from", -1))
	var rt := int(extra.get("rp_to", -1))
	var tc := rf >= 0 and rt >= 0 and _tier_for(rf) != _tier_for(rt)
	print("RESULT rows=", display.size(), " buttons_live=", live, " xp_shown=", extra.has("xp"),
		" tier_change=", tc, " tier_from=", _tier_for(rf), " tier_to=", _tier_for(rt),
		" rp_delta=", (rt - rf) if (rf >= 0 and rt >= 0) else 0)


func load_summary() -> bool:
	if not FileAccess.file_exists(PATH):
		print("RESULTS no_file=", PATH)
		return false
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		print("RESULTS bad_json")
		return false
	data = d
	display = (d.get("display", []) as Array)
	print("RESULTS rows=", display.size())
	for r in display:
		print("RESULTS row key=", r.get("key"), " label=", r.get("label"),
			" value=", int(r.get("value", 0)), " of=", int(r.get("of", 0)))
	return display.size() > 0


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


var _arfont: Font = null


func _font() -> Font:
	# ٢٩-١٢: كان ThemeDB.fallback_font — مش بيشكّل العربي صح (نفس عيب «أسطلى» في اللوبي).
	if _arfont == null:
		for c in ["res://fonts/IBMPlexSansArabic-Medium.ttf", "res://fonts/NotoSansArabic-Regular.ttf", "res://fonts/IBMPlexSansArabic-Bold.ttf"]:
			if ResourceLoader.exists(c):
				_arfont = load(c)
				break
		if _arfont == null:
			_arfont = ThemeDB.fallback_font
	return _arfont


func _txt(pos: Vector2, s: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font(), pos, s, align, -1, sz, col)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 1.0 or h < 1.0:
		w = get_viewport_rect().size.x
		h = get_viewport_rect().size.y
	draw_rect(Rect2(0, 0, w, h), Color(BG.r, BG.g, BG.b, 0.99), true)
	# عنوان
	var title := "نتيجة المباراة"
	var m = data.get("match", {})
	if typeof(m) == TYPE_DICTIONARY and str(m.get("mode", "")) != "":
		title = "نتيجة الماتش · " + str(m.get("mode"))
	_txt(Vector2(w * 0.5, h * 0.10), title, int(h * 0.045), GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	# ٨ صفوف
	var n: int = maxi(display.size(), 1)
	var top := h * 0.18
	var row_h := (h * 0.46) / float(n)  # ٢٩-١٢: كانت ٠.٥٦ فسطور XP والتير وقعت فوق آخر صف
	var x0 := w * 0.16
	var x1 := w * 0.84
	for i in display.size():
		var r: Dictionary = display[i]
		var y := top + row_h * float(i)
		if i % 2 == 0:
			draw_rect(Rect2(x0, y, x1 - x0, row_h * 0.92), Color(0.09, 0.08, 0.09, 0.85), true)
		var val := int(r.get("value", 0))
		var of := int(r.get("of", 0))
		# ٢٩-١٢: أرقام هندية عربية زي باقي اللعبة (كانت لاتينية).
		var txt := _ar(str(val))
		if of > 0:
			# RLM في الأول: «٣ من ٣٢» كانت بتترسم «٣٢ من ٣» (الرقمين بيتقلبوا في السياق العربي).
			txt = "\u200F" + _ar(str(val)) + " من " + _ar(str(of))
		_txt(Vector2(x0 + 16.0, y + row_h * 0.62), str(r.get("label", "")), int(h * 0.028), TEXT)
		_txt(Vector2(x1 - 16.0, y + row_h * 0.62), txt, int(h * 0.030), GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	# ٢٩-١٢ (main): الأزرار المرسومة اتشالت — بقت Button حقيقية (btn_again · btn_home).
	# الخبرة وتغيّر التير — السطرين اللي كانوا ناقصين.
	if extra.has("xp"):
		_txt(Vector2(w * 0.5, h * 0.665), "+" + _ar(str(int(extra.get("xp", 0)))) + " خبرة", int(h * 0.036), Color(0.55, 1.0, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	var rf2 := int(extra.get("rp_from", -1))
	var rt2 := int(extra.get("rp_to", -1))
	if rf2 >= 0 and rt2 >= 0:
		var tfrom := _tier_for(rf2)
		var tto := _tier_for(rt2)
		var dlt := rt2 - rf2
		var tl := ""
		if tfrom != tto:
			tl = "رتبة جديدة: من " + tfrom + " إلى " + tto
		else:
			tl = "الرتبة: " + tto
		tl += "  (" + ("+" if dlt >= 0 else "−") + _ar(str(absi(dlt))) + " نقطة)"
		_txt(Vector2(w * 0.5, h * 0.725), tl, int(h * 0.030), GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(w * 0.02, h * 0.985), "v0.9.14 · HPI by HONDA", int(h * 0.018), Color(0.45, 0.42, 0.38))
