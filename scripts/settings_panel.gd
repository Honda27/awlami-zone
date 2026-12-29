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

	# ٢٩-١٢ (main ١٢:٥٥): عرض اللوحة كان ٥٦٠ ثابت — على تليفون ٤١٢ بتتقص.
	# بقى min(560, 92% من عرض الشاشة)، والطول يتمرّر لو زاد.
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = Vector2(960, 540)
	var pw: float = minf(560.0, vp.x * 0.92)
	var ph: float = minf(392.0, vp.y * 0.92)
	panel = Panel.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.09, 0.11, 0.14, 0.97), Color(0.30, 0.38, 0.48)))
	panel.custom_minimum_size = Vector2(pw, ph)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -pw * 0.5
	panel.offset_top = -ph * 0.5
	panel.offset_right = pw * 0.5
	panel.offset_bottom = ph * 0.5
	add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.name = "scroll"
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	panel.add_child(scroll)

	var box := VBoxContainer.new()
	box.name = "box"
	box.custom_minimum_size = Vector2(pw - 24.0, 0.0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)

	var title := Label.new()
	title.text = "الإعدادات"
	title.custom_minimum_size = Vector2(pw - 24.0, 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if font != null:
		title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	box.add_child(title)

	rows = [
		{"key": "quality", "label": "جودة الرسم", "value": Callable(Settings, "quality_name"), "minus": _q(-1), "plus": _q(1)},
		{"key": "volume", "label": "الصوت", "value": Callable(self, "_v_volume"), "minus": _v(-10), "plus": _v(10)},
		{"key": "sense", "label": "حساسية النظر", "value": Callable(self, "_v_sense"), "minus": _s(-0.1), "plus": _s(0.1)},
		{"key": "touch_scale", "label": "حجم أزرار اللمس", "value": Callable(self, "_v_touch"), "minus": _t(-0.1), "plus": _t(0.1)},
	]
	var narrow: bool = pw < 460.0
	for r in rows:
		var row: BoxContainer
		var ctl: Control
		if narrow:
			# عرض ضيق: العنوان فوق والزرار والرقم تحت — عشان النص مايتقصش
			row = VBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			var lab_n := _row_label(str(r["label"]))
			lab_n.custom_minimum_size = Vector2(pw - 24.0, 30.0)
			lab_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(lab_n)
			var hb := HBoxContainer.new()
			hb.name = "ctl"
			hb.alignment = BoxContainer.ALIGNMENT_END
			hb.add_theme_constant_override("separation", 6)
			row.add_child(hb)
			ctl = hb
		else:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			row.custom_minimum_size = Vector2(0, 52)
			var lab_w := _row_label(str(r["label"]))
			lab_w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lab_w.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(lab_w)
			ctl = row
		row.name = "row_" + str(r["key"])
		box.add_child(row)

		var minus: Button = _btn("−", r["minus"], 44.0)
		ctl.add_child(minus)

		var val := Label.new()
		val.name = "val_" + str(r["key"])
		val.text = str((r["value"] as Callable).call())
		val.custom_minimum_size = Vector2(96, 44)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if font != null:
			val.add_theme_font_override("font", font)
		val.add_theme_font_size_override("font_size", 24)
		val.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
		ctl.add_child(val)

		var plus: Button = _btn("+", r["plus"], 44.0)
		ctl.add_child(plus)

	var foot := HBoxContainer.new()
	foot.name = "foot"
	foot.add_theme_constant_override("separation", 6)
	box.add_child(foot)

	var del := _btn("حذف البيانات من الجهاز", Callable(self, "_ask_delete"), 240.0)
	del.name = "del_btn"
	del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(del)
	# ٢٩-١٢: شاشة المصادر والتراخيص — نسبة OSM/ODbL واجبة، والزر من هنا عشان يبقى في متناول اللاعب.
	var cred := _btn("المصادر والتراخيص", Callable(self, "_open_credits"), 200.0)
	cred.name = "credits_btn"
	foot.add_child(cred)
	var close := _btn("إلغاء", Callable(self, "_close"), 120.0)
	foot.add_child(close)

	# الرقم اللي بيحكم: هل اللوحة والمحتوى جوه الشاشة
	var content_h: float = box.get_combined_minimum_size().y
	# الطول يكبر ليدخل المحتوى، وبيتمرّر بس لو الشاشة نفسها أقصر
	var want_h: float = clampf(content_h + 24.0, 392.0, vp.y * 0.92)
	if not is_equal_approx(want_h, ph):
		ph = want_h
		panel.custom_minimum_size = Vector2(pw, ph)
		panel.offset_left = -pw * 0.5
		panel.offset_top = -ph * 0.5
		panel.offset_right = pw * 0.5
		panel.offset_bottom = ph * 0.5
	var scroll_needed := content_h > ph
	print("SETTINGS_PANEL w=", int(pw), " h=", int(ph), " viewport=", int(vp.x), "x", int(vp.y), " win=", DisplayServer.window_get_size(),
		" content_h=", int(content_h), " scroll_needed=", scroll_needed,
		" fits=", (pw <= vp.x and ph <= vp.y))
func _row_label(t: String) -> Label:
	var lab := Label.new()
	lab.text = t
	if font != null:
		lab.add_theme_font_override("font", font)
	lab.add_theme_font_size_override("font_size", 24)
	lab.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	return lab


var _del_stage := 0


func _ask_delete() -> void:
	# ٢٩-١٢: تأكيد مزدوج — ضغطة أولى تسأل، والتانية تمسح فعلًا.
	_del_stage += 1
	var b: Button = panel.find_child("del_btn", true, false)
	if _del_stage == 1:
		print("ACCOUNT_DELETE stage=confirm1")
		if b != null:
			b.text = "هل أنت متأكد؟ اضغط مرة أخرى"
		return
	print("ACCOUNT_DELETE stage=confirm2")
	SaveSystem.delete_account()
	_del_stage = 0
	_close()


func _refresh() -> void:
	for r in rows:
		var val: Label = panel.find_child("val_" + str(r["key"]), true, false)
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


func _open_credits() -> void:
	var host: Node = get_tree().current_scene
	if host == null:
		host = self
	var cs: Script = load("res://scripts/credits_screen.gd")
	if cs == null:
		push_error("CREDITS script missing")
		return
	var inst: Control = cs.new()
	inst.name = "CreditsScreen"
	host.add_child(inst)
	print("CREDITS_OPEN from=settings")
