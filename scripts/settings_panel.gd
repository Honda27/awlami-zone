extends Control
# 22-12: شاشة إعدادات حقيقية — كل تغيير بيتطبق فورًا وبيتحفظ على الجهاز

const FONT_PATH = "res://fonts/NotoSansArabic-Regular.ttf"

var font: Font
var rows: Array = []
var panel: Panel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)
	_build()


func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	return sb


func _btn(text: String, cb: Callable, w: float = 56.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 44)
	b.focus_mode = Control.FOCUS_NONE
	if font != null:
		b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", _style(Color(0.16, 0.19, 0.24), Color(0.35, 0.42, 0.52)))
	b.add_theme_stylebox_override("hover", _style(Color(0.22, 0.26, 0.33), Color(0.55, 0.65, 0.8)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.12, 0.14, 0.18), Color(0.55, 0.65, 0.8)))
	b.pressed.connect(cb)
	return b


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	panel = Panel.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.09, 0.11, 0.14, 0.97), Color(0.30, 0.38, 0.48)))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(560, 392)
	panel.size = Vector2(560, 392)
	panel.position = Vector2(-280, -196)
	add_child(panel)

	var title := Label.new()
	title.text = "الإعدادات"
	title.position = Vector2(0, 18)
	title.size = Vector2(560, 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if font != null:
		title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	panel.add_child(title)

	rows = [
		{"key": "quality", "label": "جودة الرسم", "value": Callable(Settings, "quality_name"), "minus": _q(-1), "plus": _q(1)},
		{"key": "volume", "label": "الصوت", "value": Callable(self, "_v_volume"), "minus": _v(-10), "plus": _v(10)},
		{"key": "sense", "label": "حساسية النظر", "value": Callable(self, "_v_sense"), "minus": _s(-0.1), "plus": _s(0.1)},
		{"key": "touch_scale", "label": "حجم أزرار اللمس", "value": Callable(self, "_v_touch"), "minus": _t(-0.1), "plus": _t(0.1)},
	]
	var y := 74.0
	for r in rows:
		var lab := Label.new()
		lab.text = r["label"]
		lab.position = Vector2(28, y + 10)
		lab.size = Vector2(240, 34)
		if font != null:
			lab.add_theme_font_override("font", font)
		lab.add_theme_font_size_override("font_size", 24)
		lab.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
		panel.add_child(lab)

		var minus: Button = _btn("−", r["minus"])
		minus.position = Vector2(268, y)
		panel.add_child(minus)

		var val := Label.new()
		val.name = "val_" + str(r["key"])
		val.text = str((r["value"] as Callable).call())
		val.position = Vector2(332, y + 10)
		val.size = Vector2(120, 34)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if font != null:
			val.add_theme_font_override("font", font)
		val.add_theme_font_size_override("font_size", 24)
		val.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
		panel.add_child(val)

		var plus: Button = _btn("+", r["plus"])
		plus.position = Vector2(460, y)
		panel.add_child(plus)
		y += 62.0

	var del := _btn("حذف البيانات من الجهاز", Callable(self, "_ask_delete"), 240.0)
	del.name = "del_btn"
	del.position = Vector2(12, y + 6)
	panel.add_child(del)
	var close := _btn("إلغاء", Callable(self, "_close"), 120.0)
	close.position = Vector2(262, y + 6)
	panel.add_child(close)


var _del_stage := 0


func _ask_delete() -> void:
	# ٢٩-١٢: تأكيد مزدوج — ضغطة أولى تسأل، والتانية تمسح فعلًا.
	_del_stage += 1
	var b: Button = panel.get_node_or_null("del_btn")
	if _del_stage == 1:
		print("ACCOUNT_DELETE stage=confirm1")
		if b != null:
			b.text = "متأكد؟ اضغط تاني"
		return
	print("ACCOUNT_DELETE stage=confirm2")
	SaveSystem.delete_account()
	_del_stage = 0
	_close()


func _refresh() -> void:
	for r in rows:
		var val: Label = panel.get_node("val_" + str(r["key"]))
		if val != null:
			val.text = str((r["value"] as Callable).call())


func _changed() -> void:
	Settings.apply_all(get_tree())
	if get_tree().current_scene != null:
		var pl = get_tree().current_scene.get("player")
		if pl != null:
			pl.mouse_sense = pl.BASE_SENSE * float(Settings.sense)
	Settings.save_cfg()
	_refresh()


func _q(d: int) -> Callable:
	return func(): Settings.quality = clampi(Settings.quality + d, 0, 2); _changed()
func _v(d: int) -> Callable:
	return func(): Settings.volume = clampi(Settings.volume + d, 0, 100); _changed()
func _s(d: float) -> Callable:
	return func(): Settings.sense = clampf(snappedf(Settings.sense + d, 0.1), 0.5, 2.0); _changed()
func _t(d: float) -> Callable:
	return func(): Settings.touch_scale = clampf(snappedf(Settings.touch_scale + d, 0.05), 0.85, 1.25); _changed()


func _v_volume() -> String: return "%d بالمئة" % Settings.volume
func _v_sense() -> String: return "%.1f x" % Settings.sense
func _v_touch() -> String: return "%d بالمئة" % int(Settings.touch_scale * 100.0)


func _close() -> void:
	queue_free()
