extends Control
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


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	load_summary()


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


func _txt(pos: Vector2, s: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font, pos, s, align, -1, sz, col)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 1.0 or h < 1.0:
		w = get_viewport_rect().size.x
		h = get_viewport_rect().size.y
	draw_rect(Rect2(0, 0, w, h), Color(BG.r, BG.g, BG.b, 0.94), true)
	# عنوان
	var title := "نتيجة الماتش"
	var m = data.get("match", {})
	if typeof(m) == TYPE_DICTIONARY and str(m.get("mode", "")) != "":
		title = "نتيجة الماتش · " + str(m.get("mode"))
	_txt(Vector2(w * 0.5, h * 0.10), title, int(h * 0.045), GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	# ٨ صفوف
	var n: int = maxi(display.size(), 1)
	var top := h * 0.18
	var row_h := (h * 0.56) / float(n)
	var x0 := w * 0.16
	var x1 := w * 0.84
	for i in display.size():
		var r: Dictionary = display[i]
		var y := top + row_h * float(i)
		if i % 2 == 0:
			draw_rect(Rect2(x0, y, x1 - x0, row_h * 0.92), Color(0.09, 0.08, 0.09, 0.85), true)
		var val := int(r.get("value", 0))
		var of := int(r.get("of", 0))
		var txt := str(val)
		if of > 0:
			txt = "%d من %d" % [val, of]
		_txt(Vector2(x0 + 16.0, y + row_h * 0.62), str(r.get("label", "")), int(h * 0.028), TEXT)
		_txt(Vector2(x1 - 16.0, y + row_h * 0.62), txt, int(h * 0.030), GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	# ٣ أزرار
	var bw := w * 0.24
	var by := h * 0.82
	var labels := ["ماتش تاني", "الرئيسية", "الخروج"]
	for i in 3:
		var bx := w * 0.5 + (float(i) - 1.0) * (bw + w * 0.02) - bw * 0.5
		var r2 := Rect2(bx, by, bw, h * 0.09)
		draw_rect(r2, FIRE if i == 0 else Color(0.10, 0.09, 0.10), true)
		draw_rect(r2, GOLD, false, 2.0)
		_txt(Vector2(bx + bw * 0.5, by + h * 0.058), labels[i], int(h * 0.026), Color(1, 0.96, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(w * 0.5, h * 0.965), "v0.9.14 · HPI by HONDA", int(h * 0.018), Color(0.45, 0.42, 0.38), HORIZONTAL_ALIGNMENT_CENTER)
