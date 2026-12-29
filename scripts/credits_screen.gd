extends Control
# ٢٩-١٢: شاشة «المصادر والتراخيص».
# المصدر الوحيد للبيانات: data/credits.json — وبيتولّد من ASSET-LICENSES.md بـ tools/gen_credits.py.
# القاعدة: كل مصدر في اللعبة له ترخيص ظاهر، وكل ترخيص بيلزم نسبة له سطر هنا.

const DATA_PATH := "res://data/credits.json"
const FONT_PATH := "res://fonts/NotoSansArabic-Regular.ttf"

const C_BG := Color(0.03, 0.035, 0.045, 0.98)
const C_GOLD := Color(0.78, 0.64, 0.36)
const C_TXT := Color(0.95, 0.94, 0.90)
const C_DIM := Color(0.62, 0.66, 0.72)
const C_LINE := Color(0.24, 0.28, 0.34)

var font: Font
var data: Dictionary = {}
var row_count := 0
var req_count := 0
var fam_count := 0


static func open(host: Node) -> Control:
	var cs: Script = load("res://scripts/credits_screen.gd")
	var inst: Control = cs.new()
	inst.name = "CreditsScreen"
	host.add_child(inst)
	return inst


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)
	_load_data()
	_build()
	print("CREDITS_SCREEN rows=", row_count, " required=", req_count, " families=", fam_count, " viewport=", int(size.x), "x", int(size.y))
	if "--creditscheck" in OS.get_cmdline_user_args():
		get_tree().quit(0 if row_count > 0 else 3)


func _load_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_error("CREDITS data missing: " + DATA_PATH)
		return
	var raw := FileAccess.get_file_as_string(DATA_PATH)
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) == TYPE_DICTIONARY:
		data = parsed


func _label(text: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text_direction = Control.TEXT_DIRECTION_RTL
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", sz)
	if font != null:
		l.add_theme_font_override("font", font)
	return l


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var title := _label("المصادر والتراخيص", 30, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.custom_minimum_size = Vector2(0, 46)
	col.add_child(title)

	var sub := _label("كل أصل في اللعبة له ترخيصه. النسبة دي واجبة، مش اختيار.", 16, C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)

	# ١) النسب الواجبة أولًا
	var req: Array = data.get("required", [])
	for r in req:
		list.add_child(_card(str(r.get("title", "")), str(r.get("license", "")), str(r.get("detail", "")), str(r.get("note", "")), str(r.get("url", ""))))
		req_count += 1
		row_count += 1

	# ٢) باقي الأصول
	var fams: Array = data.get("families", [])
	if not fams.is_empty():
		var sep := HSeparator.new()
		sep.add_theme_constant_override("separation", 8)
		list.add_child(sep)
		list.add_child(_label("باقي الأصول", 20, C_TXT, HORIZONTAL_ALIGNMENT_RIGHT))
	for f in fams:
		list.add_child(_card(str(f.get("source", f.get("family", ""))), str(f.get("license", "")), "", "", ""))
		fam_count += 1
		row_count += 1

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(foot)
	var close := Button.new()
	close.text = "رجوع"
	close.custom_minimum_size = Vector2(160, 48)
	close.focus_mode = Control.FOCUS_NONE
	if font != null:
		close.add_theme_font_override("font", font)
	close.add_theme_font_size_override("font_size", 22)
	close.pressed.connect(func(): queue_free())
	foot.add_child(close)


func _card(title: String, lic: String, detail: String, note: String, url: String) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.11, 0.9)
	sb.border_color = C_LINE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	v.add_child(_label(title, 19, C_TXT))
	# ٢٩-١٢: RLM في الأول — السطر بيبدأ بحروف لاتينية (CC0/MIT/ODbL) فكان بيقلب ترتيب الأقواس والأرقام.
	var line := "\u200F" + lic
	if detail != "":
		line += "  ·  " + detail
	v.add_child(_label(line, 15, C_GOLD))
	if note != "":
		v.add_child(_label("\u200F" + note, 14, C_DIM))
	if url != "":
		v.add_child(_label(url, 13, C_DIM))
	return p
