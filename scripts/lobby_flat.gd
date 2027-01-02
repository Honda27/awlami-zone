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
var base_yaw := 0.0
var _faces: Array = []
var _txt_log: Array = []
var _txt_last := -1
var _mode_icon_n := 0
# ٣٠-١٢ (عيب ٢١): متجر حقيقي — الأسعار من data/skins.json والشراء من SaveSystem.buy_item.
var _store_open := false
var _skins: Array = []
var _store_btns: Array = []
# ٣٠-١٢: الست عمليات (إضافة · طلب · قبول · حجب · رفع حجب · حذف) على بيانات محلية.
var _fbook: Variant = null
var _id_input: LineEdit = null
# ٣١-١٢: هندسة عمود الأصحاب كلها من قياس الخط الحقيقي (ascent+descent)،
# مش من ارتفاع الصندوق — الصندوق ٤٦ والنص ١٧px بيرسم ٢٤.٥، فالأرقام المستديرة كانت بتكدب.
const _FRI_FY := 134.0
const _FRI_PITCH := 50.0
var _fri_name_y := 2.0
var _fri_st_y := 28.0
var _fri_box_h := 46.0
var _fri_party_y := 334.0
var _fri_hide_y := 356.0

func _fri_metrics() -> void:
	var _fh17: float = _font().get_height(17)
	var _fh12: float = _font().get_height(12)
	_fri_name_y = 1.0
	_fri_st_y = _fri_name_y + _fh17 + 2.0
	_fri_box_h = _fri_st_y + _fh12          # الصندوق بقدر النص بالظبط؛ سطر بـ١ px فاصل
	_fri_party_y = _FRI_FY + 3.0 * _FRI_PITCH + _fri_box_h + 4.0
	_fri_hide_y = _fri_party_y + _fh12 + 4.0
var player_model: Node3D = null
var _vp: SubViewport = null
var _cam: Camera3D = null
var _hero_rect := Rect2()
var _hero_last := -1
var _menu_world: Node3D = null
var _hero_tick_t := 0.0
var _arm_prev := Quaternion()
var _arm_idx := -1
var _arm_have := false
var _menu_world_was := false
# ٢٩-١٢: اتشالوا لأنهم وعود مش موجودة: «٣ من أصحابك أونلاين» (مفيش حضور على السيرفر)
# و«خصم ٢٠٪ على صندوق الأسلحة» (مفيش صندوق أسلحة في اللعبة).
# ٢٩-١٢: «الجولة الجاية بعد ٤ دقايق» كان رقم ثابت مش عدّاد — وعد مش موجود، اتشال.
var _events: Array = ["خصم ٢٠٪ على صندوق الأسلحة"]  # ٢٩-١٢ (main ٦:٤١): نص كادره بالحرف
# ٢-١-٢٠٢٧ (main): حالة الرسم — الرسم بقى عند التغيير بدل كل فريم.
var _last_redraw_ms := 0
var _last_event_slot := -1
# ٢-١-٢٠٢٧ (main): قياس زمن _draw نفسه — رقم واحد بيقول الزمن ده في الرسم ولا في حاجة تانية.
# ٢-١-٢٠٢٧ (main): كل print جوه _draw بيتنفذ مع كل رسمة. بقوا على فلاج --lobbydiag.
var _diag := OS.get_cmdline_user_args().has("--lobbydiag")
var _draw_n := 0
var _draw_acc := 0.0
var _draw_rep_ms := 0


func _ready() -> void:
	# ١-١-٢٧ (main): بصمة الكوميت اللي البناء اتعمل منه — الرقم الوحيد اللي بيقول
	# إحنا شايفين كود أنهي كوميت. الرقم ده بيحطه tools/build_apk.sh وقت البناء.
	var _bs := "unknown"
	if FileAccess.file_exists("res://data/build_sha.json"):
		var _j = JSON.parse_string(FileAccess.get_file_as_string("res://data/build_sha.json"))
		if typeof(_j) == TYPE_DICTIONARY and _j.has("sha"):
			_bs = str(_j["sha"])
	print("BUILD_SHA=", _bs)
	# ٣١-١٢ (الدَمب أثبت): عالم المنيو MenuWorld لسه شغّال تحت اللوبي المسطّح،
	# وأي ميش فيه بيبان من ورا البانلز الشفافة — ده المثلث/الصندوق الغامق.
	# اللوبي المسطّح مش المفروض يكون فوق عالم 3D خالص. بنخفيه وبنرجّعه لما اللوبي يخرج.
	var _mw := get_parent().get_node_or_null("MenuWorld")
	if _mw is Node3D:
		_menu_world = _mw as Node3D
		_menu_world_was = _menu_world.visible
		_menu_world.visible = false
		print("FLATLOBBY menuworld_hidden=1 was=", _menu_world_was)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# ٢٩-١٢: اختبار دوس حقيقي — بيدوس «ابدأ اللعب» بعد ما الأزرار تتخطّط.
	if OS.get_cmdline_user_args().has("--flatpress"):
		_press_test.call_deferred()
	# ٢٩-١٢: لمسة حقيقية عبر نظام الإدخال — مش إشارة مباشرة.
	if OS.get_cmdline_user_args().has("--flattouch"):
		_touch_test.call_deferred()
	# ٢٩-١٢ (main): الأب IGNORE مش بيمنع الأولاد — كل زر بيفلتر لوحده. رجّعته IGNORE
	# عشان الـ3D تحت اللوحة يفضل شغال، والدوس اتأكد إنه لسه بيمشي.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_viewport()


var _btn_start: Button = null
# ٣٠-١٢ (أولوية صفر): قياس زرار «ابدأ اللعب» — حقن لمسة حقيقية في مكانه وقراءة النتيجة.
var _sp_touch_at := -1.0
var _sp_mouse_at := -1.0
var _sp_done := false
var _sp_fired := false
var _sp_which := ""

# ٣٠-١٢ (main): اللمس الحقيقي أول مرة بيتقاس. الهارنس بيدوس بالكود، فالزر «شغال» عنده
# ومش شغال على الجهاز. السطور دي بتقول مين اللي واقف فوق الزر ومين اللي بيلقط اللمس.
var _input_last := -1

func _collect_hits(n: Node, p: Vector2, out: Array) -> void:
	for ch in n.get_children():
		if ch is Control:
			var c := ch as Control
			if c.is_visible_in_tree() and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				if c.get_global_rect().has_point(p):
					out.append(c)
		_collect_hits(ch, p, out)

func _dump_input() -> void:
	var vp := get_viewport_rect().size
	var full := Rect2(Vector2.ZERO, vp)
	for n in get_tree().root.get_children():
		if n is CanvasLayer:
			print("OVERLAY name=", n.name, " type=CanvasLayer layer=", (n as CanvasLayer).layer,
				" visible=", int(n.visible), " children=", n.get_child_count())
		elif n is Control:
			var c := n as Control
			var covers := c.get_global_rect().is_equal_approx(full) or c.size.is_equal_approx(vp)
			if covers:
				print("OVERLAY name=", c.name, " type=Control visible=", int(c.is_visible_in_tree()),
					" mouse_filter=", c.mouse_filter, " z=", c.z_index, " rect=", c.get_global_rect())
	if _btn_start == null:
		print("STARTBTN missing")
		return
	var r := _btn_start.get_global_rect()
	_log_change("STARTBTN", ("STARTBTN visible=%d disabled=%d mouse_filter=%d rect=%s in_tree=%d vp=%s" % [
		int(_btn_start.is_visible_in_tree()), int(_btn_start.disabled), _btn_start.mouse_filter, r,
		int(_btn_start.is_inside_tree()), vp]))
	var ctr := r.get_center()
	var stack: Array = []
	_collect_hits(get_tree().root, ctr, stack)
	var top: Control = null
	if stack.size() > 0:
		top = stack[stack.size() - 1]
	# ٣٠-١٢ (main): نسبة على أنهي كادر؟ الكادر = 844×390، والشاشة فيها letterbox.
	# السطر ده بيحوّل بينهم مرة واحدة وبالرقم، عشان أي مقارنة بكسليّة تبقى على نفس الأساس.
	var _xf := get_viewport().get_final_transform()
	_log_change("CANVAS", "CANVAS vp=%s screen=%s scale=%s origin=%s" % [vp, DisplayServer.window_get_size(), _xf.get_scale(), _xf.origin])
	_log_change("STARTBTN_SCREEN", "STARTBTN_SCREEN rect=%s" % (_xf * r))
	_log_change("INPUT_TOP", "INPUT_TOP at_canvas=%s at_screen=%s hit=%s candidates=%d" % [ctr, _xf * ctr, (String(top.get_path()) if top != null else "<none>"), stack.size()])
	# ٣١-١٢ (main ٥:٤٦): كان بيطبع سطر لكل مرشّح كل فريم. بقى سطر واحد مجمّع، بنفس قاعدة التغيير.
	var _hc: PackedStringArray = PackedStringArray()
	for i in range(maxi(0, stack.size() - 6), stack.size()):
		var c2: Control = stack[i]
		_hc.append("%s filter=%d z=%d rect=%s" % [c2.get_path(), c2.mouse_filter, c2.z_index, c2.get_global_rect()])
	_log_change("HITCAND", "HITCAND n=%d :: %s" % [_hc.size(), " | ".join(_hc)])

var _slot_btns: Array = []
var _card_btns: Array = []
var _sel_slot := 0
var _party_id := ""
var _party_members: Array = []
var _friend_btns: Array = []
var _hide_btns: Array = []
var _hidden_self := false
var _hidden_friends := {}
var _sel_card := 0

# ٢٩-١٢ (main ٧:١٦): نفس منطق char_select — awlamy الأول وroster بديل لو ناقص.
const CHAR_PRIMARY := "res://models/characters/awlamy/"
const CHAR_FALLBACK := "res://models/char/roster/"

func _resolve_char(p: String) -> String:
	if p == "":
		return ""
	var alt := p
	if p.begins_with(CHAR_FALLBACK):
		alt = CHAR_PRIMARY + p.substr(CHAR_FALLBACK.length())
	if ResourceLoader.exists(alt):
		return alt
	if ResourceLoader.exists(p):
		return p
	if FileAccess.file_exists(alt):
		return alt
	if FileAccess.file_exists(p):
		return p
	return ""


func _roster_names() -> Array:
	var out: Array = []
	var d := DirAccess.open(CHAR_PRIMARY)
	if d == null:
		d = DirAccess.open(CHAR_FALLBACK)
	if d == null:
		return ["نور", "حسن", "عقاب", "درية"]
	var seen := {}
	for f in d.get_files():
		# ٣٠-١٢ (build): في النسخة المصدّرة الـ.glb الخام مش بيتشحن — اللي بيفضل .glb.import.
		var nm := f
		if nm.ends_with(".glb.import"):
			nm = nm.substr(0, nm.length() - 7)
		if not nm.ends_with(".glb") or nm.contains("_LOD"):
			continue
		seen[nm.get_basename()] = true
	var ar := {"Awlamy_Nour": "نور", "Awlamy_Hassan": "حسن", "Awlamy_Aqab": "عقاب", "Awlamy_Durriya": "درية"}
	for k in ["Awlamy_Nour", "Awlamy_Hassan", "Awlamy_Aqab", "Awlamy_Durriya"]:
		if seen.has(k):
			out.append(ar[k])
	_log_change("LOBBY_NAMES", "LOBBY_NAMES src=%s n=%d" % ["awlamy" if DirAccess.dir_exists_absolute(CHAR_PRIMARY) else "roster", out.size()])
	return out if out.size() > 0 else ["نور", "حسن", "عقاب", "درية"]

func _mk_btn(r: Rect2, label: String) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.text = ""
	b.tooltip_text = label
	b.position = r.position
	b.size = r.size
	var e := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("normal", e)
	b.add_theme_stylebox_override("hover", e)
	b.add_theme_stylebox_override("pressed", e)
	b.add_theme_stylebox_override("focus", e)
	add_child(b)
	return b

func _layout_buttons() -> void:
	_fri_metrics()
	# ٣١-١٢: menu.gd بيعطّل content_scale، فالكادر الحقيقي = مقاس النافذة بكسلات مطلقة.
	# التخطيط كله متكتوب على ٨٤٤×٣٩٠، فبنقسّم على معامل واحد ونسكّل الكادر كوحدة.
	# ٣١-١٢: السكيل بالأصغر مش بالارتفاع. بالارتفاع بس كان الفراغ العرضي بيطلع 693 على
	# ١٩٢٠×١٠٨٠ (أقل من ٨٤٤) فكل حاجة تتزنق وتتراكب. دلوقتي الفراغ دايمًا ≥ ٨٤٤×٣٩٠.
	var _k: float = maxf(minf(size.x / 844.0, size.y / 390.0), 0.25)
	var w: float = size.x / _k
	var h: float = size.y / _k
	if not is_equal_approx(scale.x, _k):
		scale = Vector2(_k, _k)
	for b in _slot_btns + _card_btns + _friend_btns + _hide_btns + _store_btns:
		if is_instance_valid(b):
			b.queue_free()
	_slot_btns.clear()
	_card_btns.clear()
	_friend_btns.clear()
	_hide_btns.clear()
	_store_btns.clear()
	# ٣٠-١٢ (main): صفوف الأصحاب بقت أزرار حقيقية — كل دوسة دعوة فعلية لنظام Invites.
	# قبل كده كانت مرسومة ومكتوب عليها «مش شغال»، وده اللي مهند رفضه.
	for i in 4:
		var b4 := _mk_btn(Rect2(22.0, _FRI_FY + float(i) * _FRI_PITCH, 196, _fri_box_h), "صاحب %d" % (i + 1))
		var fi := i
		b4.pressed.connect(func() -> void: _on_friend(fi))
		_friend_btns.append(b4)
		# ٣٠-١٢ (main): إخفاء صاحب من القائمة — زرار لكل صف، ومفيش صف بيتشال.
		# ٣١-١٢ (قرار main): أزرار الصف بقت صف واحد تحت العمود على ٣٥٢..٣٧٤ — جوه 22..222
		# فمش بتلمس زرار «ابدأ اللعب» (272..572) ولا خانات الفريق.
		var _ay: float = _fri_hide_y
		var b5 := _mk_btn(Rect2(22.0 + float(i) * _FRI_PITCH, _ay, 48, 22), "إخفاء")
		var fj := i
		b5.pressed.connect(func() -> void: _toggle_hide_friend(fj))
		_hide_btns.append(b5)
		# ٣٠-١٢ (main): حجز مكان للصاحب في الفريق، وطرده منه — زرارين لكل صف، مفيش زرار بيتشال.
		# ٣٠-١٢: لو فيه أصحاب مسجّلين، الصف بياخد عملياتهم. ولو مفيش، حجز/طرد زي ما كان.
		if _fbook != null and _fbook.count() > 0:
			if i == 0:
				var bb := _mk_btn(Rect2(122.0, _ay, 48, 22), "حجب/رفع")
				bb.pressed.connect(func() -> void: _on_block_toggle(0))
				_hide_btns.append(bb)
				var bd := _mk_btn(Rect2(172.0, _ay, 48, 22), "حذف")
				bd.pressed.connect(func() -> void: _on_friend_delete(0))
				_hide_btns.append(bd)
				var ba := _mk_btn(Rect2(72.0, _ay, 48, 22), "حذف الكل")
				ba.pressed.connect(_on_friend_delete_all)
				_hide_btns.append(ba)
		else:
			if i == 0:
				var br := _mk_btn(Rect2(72.0, _ay, 48, 22), "احجز")
				br.pressed.connect(func() -> void: _on_reserve(0))
				_hide_btns.append(br)
				var bk := _mk_btn(Rect2(122.0, _ay, 48, 22), "اطرد")
				bk.pressed.connect(func() -> void: _on_kick(0))
				_hide_btns.append(bk)
	# إخفاء نفسك — تظهر أوفلاين لأصحابك وانت موجود.
	var b6 := _mk_btn(Rect2(22.0, 78.0, 96, 22), ("أنا مخفي" if _hidden_self else "أنا ظاهر"))
	b6.pressed.connect(_toggle_hide_self)
	_hide_btns.append(b6)
	# ٣٠-١٢ (عيب ٢١): زرار المتجر — بيفتح قايمة السكنات وأسعارها.
	if _id_input == null:
		_id_input = LineEdit.new()
		_id_input.placeholder_text = "اسم أو Character ID"
		_id_input.position = Vector2(140, 46)
		# ٣١-١٢: كان ارتفاعه ٢٤ ثابت والخط أطول منه ⇒ النص بيتقطع من فوق في المقاسين.
		# الارتفاع بقى من قياس الخط نفسه (ascent+descent)، والخط بيصغر لو مش داخل،
		# وبنسيب ٢ px على الأقل قبل شريط الأحداث (٨٠).
		add_child(_id_input)
		var _id_font: Font = _id_input.get_theme_font("font")
		var _id_fs: int = _id_input.get_theme_font_size("font_size")
		var _id_room: float = 76.0 - 46.0 - 2.0
		while _id_font.get_height(_id_fs) + 8.0 > _id_room and _id_fs > 10:
			_id_fs -= 1
		_id_input.add_theme_font_size_override("font_size", _id_fs)
		_id_input.size = Vector2(190, _id_room)
		print("ID_INPUT pos=", _id_input.position, " size=", _id_input.size, " font_size=", _id_fs, " font_h=", _id_font.get_height(_id_fs), " top=", _id_input.position.y, " bottom=", _id_input.position.y + _id_input.size.y, " bar_bottom=76.0 gap_to_bar=", 76.0 - (_id_input.position.y + _id_input.size.y))
	var badd := _mk_btn(Rect2(202.0, 48.0, 56, 22), "إضافة")
	badd.pressed.connect(_on_friend_add)
	_hide_btns.append(badd)
	var b7 := _mk_btn(Rect2(126.0, 78.0, 96, 22), ("اقفل المتجر" if _store_open else "المتجر"))
	b7.pressed.connect(_toggle_store)
	_store_btns.append(b7)
	if _store_open:
		for si in mini(_skins.size(), 4):
			var sk: Dictionary = _skins[si]
			var nm := String(sk.get("name", "?"))
			var pr := int(sk.get("price", 0))
			var bs := _mk_btn(Rect2(232.0 + float(si % 2) * 158.0, 154.0 + float(si / 2) * 50.0, 148, 22), "%s · %d" % [nm, pr])
			var idx := si
			bs.pressed.connect(func() -> void: _on_buy(idx))
			_store_btns.append(bs)
	# ٣١-١٢: على كانفس ضيق (١٩٢٠×١٠٨٠ ⇒ w=693) زرار ٣٠٠ كان بيمتد لـ196.7 ويلمس صف أزرار الأصحاب (لـ220).
	var bw: float = minf(300.0, maxf(w - 460.0, 200.0))
	if _btn_start == null:
		_btn_start = _mk_btn(Rect2(0, 0, 1, 1), "ابدأ اللعب")
		_btn_start.pressed.connect(_on_start)
	_btn_start.position = Vector2(w * 0.5 - bw * 0.5, h - 50)
	_btn_start.size = Vector2(bw, 48)
	# كروت المودات
	var mx := w - 258.0
	# ٢٩-١٢ (main ٦:٠٧): ٣ كروت بعنوان ووصف زي كادر امبارح — ٢٣٦×٧٤ بمسافة ٨٤.
	# ٣١-١٢: نفس معادلة الرسم — الأزرار كانت على ١٠٨/٦٢ والكروت بقت على ١٣٤/محسوب، فالضغط كان بيقع على الكارت الغلط.
	var _top: float = 134.0
	var _pitch: float = clampf((h - 4.0 - 134.0 - 6.0 - 56.0) / 4.0, 40.0, 56.0)
	for i in _cards.size():
		var b2 := _mk_btn(Rect2(mx, _top + float(i) * _pitch, 236, _pitch - 6.0), "الوضع %d" % (i + 1))
		var idx := i
		b2.pressed.connect(func() -> void: _on_card(idx))
		_card_btns.append(b2)
	# خانات الشخصيات الأربع
	var n := 4
	# ٢٩-١٢ (main ٦:٠٧): ٤ خانات ٨٨×٥٦ بمسافة ٩٦ على h-156 — زي كادر امبارح.
	# ٣١-١٢: الخانات بتتوسّط في الشريط الحر بين عمود الأصحاب (لـ222) وعمود الأوضاع (من w−258)،
	# وعرضها محسوب من الشريط — على كانفس ضيق (١٩٢٠×١٠٨٠ ⇒ w=693) الشريط ٢١٣ بس.
	var _bl := 222.0
	var _bh := w - 258.0
	var _band: float = maxf(_bh - _bl - 8.0, 120.0)
	var gap := 8.0
	var sw: float = clampf((_band - 3.0 * gap) / 4.0, 40.0, 82.0)
	var total := float(n) * sw + float(n - 1) * gap
	var sx := (_bl + _bh) * 0.5 - total * 0.5
	var sy := h - 104.0
	for i in n:
		var b3 := _mk_btn(Rect2(sx + float(i) * (sw + gap), sy, sw, 44), "شخصية %d" % (i + 1))
		var k := i
		b3.pressed.connect(func() -> void: _on_slot(k))
		_slot_btns.append(b3)
	# ٢٩-١٢: ☰ اتنقل من menu.gd — نفس الوظيفة: يفتح الإعدادات فوق اللعبة.
	if _btn_menu == null:
		_btn_menu = _mk_btn(Rect2(0, 0, 1, 1), "")
		_btn_menu.name = "menu_btn"
		_btn_menu.pressed.connect(_on_menu)
		for _i in 3:
			var bar := ColorRect.new()
			bar.name = "bar%d" % _i
			bar.color = Color(1.0, 0.92, 0.55)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_btn_menu.add_child(bar)
	_btn_menu.position = Vector2(w - 56.0, 8.0)
	_btn_menu.size = Vector2(44, 44)
	for _i in 3:
		var bar2: ColorRect = _btn_menu.get_node_or_null("bar%d" % _i)
		if bar2 != null:
			bar2.position = Vector2(10, 11 + float(_i) * 8)
			bar2.size = Vector2(24, 4)
	print("MENU_BUTTONS n=", 1 + _cards.size() + n)
	print("MAPS n=", _maps_count())
	# شرط تشغيل: --menutest بس. من غيره مفيش أي تنفيذ.
	if OS.get_cmdline_user_args().has("--menutest"):
		_menutest()

func _touch_test() -> void:
	# ٢٩-١٢: التثبيت على ٨٤٤×٣٩٠ اتشال — كان اللمس محسوب لمقاس واحد بس.
	# الحساب بقى من مقاس النافذة الحقيقي وقت اللمس.
	print("TOUCH_WIN size=", get_window().size, " viewport=", get_viewport().get_visible_rect().size)
	for _i in 18:
		await get_tree().process_frame
	if _btn_start == null:
		print("FLAT_TOUCH no_button")
		return
	var c: Vector2 = _btn_start.get_global_rect().get_center()
	print("FLAT_TOUCH at=", c, " btn_rect=", _btn_start.get_global_rect())
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = c
		ev.global_position = c
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame
	print("FLAT_TOUCH sent")

func _press_test() -> void:
	for _i in 12:
		await get_tree().process_frame
	print("FLAT_PRESS btns=", _slot_btns.size(), " start=", _btn_start != null, " cards=", _card_btns.size())
	if _btn_start != null:
		_btn_start.emit_signal("pressed")

func _on_start() -> void:
	_sp_fired = true
	# ٣١-١٢ (main): قياس بس — سطر عند أول الهاندلر وسطر عند آخره. من غيرهم
	# مبنعرفش نفرّق بين «الضغطة موصلتش للزر خالص» و«الهاندلر اشتغل وعلّق جوّاه».
	# مفيش أي تغيير في المنطق: نفس النداءات بنفس الترتيب.
	print("START_PRESS which=", _sp_which, " t_ms=", Time.get_ticks_msec())
	print("FLAT_START pressed which=", _sp_which)
	Sfx.flat("ui/confirm", -3.0)
	# ٣٠-١٢ (عيب ٢٢): ابدأ اللعب بيعدّي على اختيار الشخصية الأول، وبعد التأكيد
	# char_select بيحط awlamy_start_match ويرجع main — مش بندخل بالافتراضي.
	if ResourceLoader.exists("res://char_select.tscn"):
		print("FLAT_START route=char_select")
		var _ce: int = get_tree().change_scene_to_file("res://char_select.tscn")
		print("START_DONE route=char_select err=", _ce, " t_ms=", Time.get_ticks_msec())
		return
	print("FLAT_START route=direct why=no_char_select")
	Net.start_match()
	print("START_DONE route=direct t_ms=", Time.get_ticks_msec())

func _on_card(i: int) -> void:
	_sel_card = i
	queue_redraw()
	print("FLAT_CARD pressed=", i, " name=", String((_cards[i] as Dictionary).get("name", "")))

func _toggle_hide_self() -> void:
	_hidden_self = not _hidden_self
	# ٣٠-١٢ (main): إخفاء نفسك = تظهر أوفلاين لأصحابك وانت شغال.
	print("FRIENDS_HIDE self=1 hidden=", (1 if _hidden_self else 0), " online=", (0 if _hidden_self else 1))
	queue_redraw()


func _toggle_hide_friend(i: int) -> void:
	var key := "friend%d" % (i + 1)
	_hidden_friends[key] = not bool(_hidden_friends.get(key, false))
	print("FRIENDS_HIDE friend=", key, " hidden=", (1 if _hidden_friends[key] else 0),
		" rows_visible=", 4 - _hidden_count())
	queue_redraw()


func _hidden_count() -> int:
	var n := 0
	for k in _hidden_friends.keys():
		if bool(_hidden_friends[k]):
			n += 1
	return n


func _on_friend(i: int) -> void:
	# دعوة صاحب للفريق: party + invite + قبول محلي (مفيش سيرفر لسه)، والنتيجة بسطر رقم.
	var me := "local"
	if _party_id == "":
		_party_id = Invites.create_party(me)
	var to := "friend%d" % (i + 1)
	var now := Time.get_ticks_msec()
	var iid := Invites.send_invite(me, to, _party_id, now)
	if iid == "":
		print("FRIEND_INVITE result=rejected to=", to, " party=", _party_id, " members=", _party_members.size())
		return
	# لو فيه حجز مسبق للصاحب ده، القبول بيحوّل الحجز لعضوية بدل ما ياخد مكان جديد.
	if Invites.is_reserved(_party_id, to):
		Invites.reserve_confirm(_party_id, to, now)
	var joined: bool = Invites.accept(iid, now)
	_party_members = Invites.party_members(_party_id)
	Net.roster = _party_members.duplicate()
	print("FRIEND_INVITE result=", ("joined" if joined else "failed"), " to=", to, " invite=", iid,
		" party=", _party_id, " members=", _party_members.size(), " roster=", Net.roster)
	queue_redraw()


func _friend_id(i: int) -> String:
	if _fbook == null or i < 0 or i >= _fbook.count():
		return ""
	return String(((_fbook.list()[i]) as Dictionary).get("id", ""))


func _on_friend_add() -> void:
	if _fbook == null:
		return
	var txt := _id_input.text if _id_input != null else ""
	if _fbook.request(txt.strip_edges(), txt.strip_edges()):
		_layout_buttons()
		_fbook.summary()
		queue_redraw()


func _on_block_toggle(i: int) -> void:
	var id := _friend_id(i)
	if id == "":
		return
	if _fbook.state_of(id) == "blocked":
		_fbook.unblock(id)
	else:
		_fbook.block(id)
	_layout_buttons()
	_fbook.summary()
	queue_redraw()


func _on_friend_delete(i: int) -> void:
	var id := _friend_id(i)
	if id == "":
		return
	_fbook.remove(id)
	_layout_buttons()
	_fbook.summary()
	queue_redraw()


func _on_friend_delete_all() -> void:
	if _fbook == null:
		return
	_fbook.remove_all()
	_layout_buttons()
	_fbook.summary()
	queue_redraw()


func _toggle_store() -> void:
	_store_open = not _store_open
	print("STORE open=", int(_store_open), " items=", _skins.size())
	_layout_buttons()
	queue_redraw()


func _on_buy(i: int) -> void:
	if i < 0 or i >= _skins.size():
		print("WALLET_BUY_UI reject=bad_index idx=", i)
		return
	var sk: Dictionary = _skins[i]
	var id := String(sk.get("name", ""))
	var price := int(sk.get("price", 0))
	var ok := SaveSystem.buy_item(id, price)
	_coins = SaveSystem.coins()
	print("WALLET_BUY_UI idx=", i, " id=", id, " price=", price, " ok=", int(ok), " coins_after=", _coins)
	queue_redraw()


func _on_reserve(i: int) -> void:
	# حجز: مكان باسم الصاحب في الفريق قبل ما يدخل — بسطر رقم.
	if _party_id == "":
		_party_id = Invites.create_party("local")
	var to := "friend%d" % (i + 1)
	var now := Time.get_ticks_msec()
	var slot: int = Invites.reserve_slot(_party_id, to, now)
	_party_members = Invites.party_members(_party_id)
	print("RESERVE_UI friend=", to, " slot=", slot, " held=", Invites.held_count(_party_id, now),
		" members=", _party_members.size(), " capacity=", Invites.party_size(), " party=", _party_id)
	queue_redraw()


func _on_kick(i: int) -> void:
	# طرد: صاحب الفريق بيطرد عضو أو بيفكّ حجز — بسطر رقم.
	var to := "friend%d" % (i + 1)
	if _party_id == "":
		print("KICK_UI result=no_party friend=", to)
		return
	var now := Time.get_ticks_msec()
	var ok: bool = Invites.kick(_party_id, "local", to, now)
	_party_members = Invites.party_members(_party_id)
	Net.roster = _party_members.duplicate()
	print("KICK_UI result=", ("kicked" if ok else "rejected"), " friend=", to,
		" members=", _party_members.size(), " held=", Invites.held_count(_party_id, now), " party=", _party_id)
	queue_redraw()


func _on_slot(i: int) -> void:
	_sel_slot = i
	print("FLAT_SLOT pressed=", i)
	Sfx.flat("ui/tab_switch", -4.0)
	if ResourceLoader.exists("res://char_select.tscn"):
		get_tree().change_scene_to_file("res://char_select.tscn")
	queue_redraw()


func _attach_anim_driver(mdl: Node3D) -> void:
	if mdl == null:
		return
	var ap: AnimationPlayer = null
	var sk: Skeleton3D = null
	for n in mdl.find_children("*", "AnimationPlayer", true, false):
		ap = n
		break
	for n in mdl.find_children("*", "Skeleton3D", true, false):
		sk = n
		break
	if ap == null:
		print("ANIMDRV lobby_skip reason=no_player")
		return
	var drv = load("res://scripts/anim_driver.gd").new()
	drv.name = "AnimDriver"
	drv.ap = ap
	drv.sk = sk
	mdl.add_child(drv)
	print("ANIMDRV lobby_attached clips=", ap.get_animation_list().size(), " skel=", int(sk != null))


func _attach_gun() -> void:
	# ٣٠-١٢ (main ١١:٢٤): المرجع (Flomob PUBG) بيعرض الشخصية **وفي إيدها سلاح**.
	# اللوبي عندنا كان بلا سلاح — البندقية كانت في اللعب بس.
	if player_model == null:
		return
	var sk: Skeleton3D = null
	for n in player_model.find_children("*", "Skeleton3D", true, false):
		sk = n
		break
	if sk == null:
		print("GUN no_skeleton")
		return
	var hand := ""
	# ٣١-١٢: الأسماء الخمسة دي مش موجودة في ريج اللوبي خالص — الاسم الفعلي wrist.R (فهرس ٤٦).
	# حطيته الأول، وhand.R كاحتياطي لريج مستقبلي، والباقي زي ما هو.
	for nm in ["wrist.R", "hand.R", "mixamorig:RightHand", "mixamorig_RightHand", "RightHand", "hand_r", "Bip01 R Hand"]:
		if sk.find_bone(nm) >= 0:
			hand = nm
			break
	if hand == "":
		print("GUN no_hand bones=", sk.get_bone_count())
		return
	var gp := "res://models/guns/Rifle.glb"
	# ١-١-٢٧: في الحزمة المصدّرة مفيش `.glb` خام — البندقية كانت بتفشل تحميل
	# (GUN load_fail) على الجهاز. المورد المستورد الأول، والخام بديل في الشجرة بس.
	var gun: Node3D = null
	if ResourceLoader.exists(gp):
		var _ps: Resource = load(gp)
		if _ps is PackedScene:
			var _g: Node = (_ps as PackedScene).instantiate()
			if _g is Node3D:
				gun = _g as Node3D
	# البديل ده للشجرة بس (append_from_file). في الحزمة المصدّرة بيرجع false وده
	# مقصود — المسار الأساسي فوقه ResourceLoader.exists.
	if gun == null and FileAccess.file_exists(gp):  # ALLOW_SOURCE_PATH
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(gp), st, 0, gp.get_base_dir()) == OK:
			gun = doc.generate_scene(st)
	if gun == null:
		# تشخيص بس — بيطبع هل الخام موجود في الشجرة.
		print("GUN load_fail=", gp, " res=", ResourceLoader.exists(gp), " raw=", FileAccess.file_exists(gp))  # ALLOW_SOURCE_PATH
		return
	var ba := BoneAttachment3D.new()
	ba.name = "GunSocket"
	ba.bone_name = hand
	sk.add_child(ba)
	var bb := AABB()
	var first := true
	for mi in gun.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).get_aabb()
		bb = a if first else bb.merge(a)
		first = false
	var L: float = maxf(maxf(bb.size.x, bb.size.y), bb.size.z)
	var k: float = 0.90 / maxf(L, 0.0001)
	var pivot := Node3D.new()
	pivot.name = "GunPivot"
	pivot.scale = Vector3.ONE * k
	pivot.position = Vector3(0, 0, -0.10)
	pivot.rotation_degrees = Vector3(-90, 0, 0)
	ba.add_child(pivot)
	pivot.add_child(gun)
	# بنادق الريبو كلها بلا تكستشر (with_tex=0 لكل الخمسة) ⇒ أبيض مسطّح. معدن بدله.
	for mi2 in gun.find_children("*", "MeshInstance3D", true, false):
		var m2 := (mi2 as MeshInstance3D)
		for si in m2.mesh.get_surface_count():
			var mat2: Material = m2.get_active_material(si)
			if mat2 is StandardMaterial3D and (mat2 as StandardMaterial3D).albedo_texture == null:
				var sm2: StandardMaterial3D = (mat2 as StandardMaterial3D).duplicate()
				sm2.albedo_color = Color(0.10, 0.11, 0.12)
				sm2.metallic = 0.85
				sm2.roughness = 0.45
				m2.set_surface_override_material(si, sm2)
	print("GUN attached=1 bone=", hand, " len_raw=", snappedf(L, 0.001), " scale=", snappedf(k, 0.0001))


func _make_viewport() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(560, 640)
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	add_child(_vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	# ٣١-١٢: خلفية المعاينة شفافة تمامًا — البطل على خلفية اللوبي مباشرة، مش في صندوق.
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.30, 0.24)
	env.ambient_light_energy = 2.1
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
	# ٢٩-١٢ (main ٠٠:٣٥): إضاءة اللوبي كانت غامقة على الشخصية — ضوء أمامي فوق ناحية الكاميرا.
	var face := OmniLight3D.new()
	face.position = Vector3(0.90, 2.60, 3.30)
	face.light_energy = 1.5
	face.omni_range = 9.0
	face.light_color = Color(1.0, 0.95, 0.88)
	_vp.add_child(face)
	# ٢٩-١٢ (main ٠٠:٣٨): ضوء ملء من الجنب التاني يمسح الظلال الغامقة على الصدر والوش
	var fill := OmniLight3D.new()
	fill.position = Vector3(-1.10, 2.30, 3.10)
	fill.light_energy = 1.30
	fill.omni_range = 9.0
	fill.light_color = Color(0.92, 0.94, 1.0)
	_vp.add_child(fill)
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 1.15, 3.2)
	# ٢٩-١٢ (main ٠٠:٣٣): كادر قرّيب للراس عشان نحكم على الوش/الكاب
	for ah in OS.get_cmdline_user_args():
		if String(ah) == "--lobbyhead":
			_cam.position = Vector3(0, 1.58, 1.05)
	_cam.fov = 42.0
	_vp.add_child(_cam)
	# ٢٩-١٢: مفيش أرض جوّه الـSubViewport — البطل كان بيبان طاير (رجليه y=0 والرمل
	# اللي وراه في عالم menu.gd مش في عالم الـvp). أرضية SHADOW_ONLY بتستقبل الظل
	# ومش بتترسم، فالظل هو اللي بيثبّت الرجلين على الأرض.
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "ShadowFloor"
	var pm := PlaneMesh.new()
	pm.size = Vector2(6, 6)
	floor_mi.mesh = pm
	floor_mi.position = Vector3(0, 0, 0)
	# ٢٩-١٢ (main ٦:٢٤): أرضية الظل اتشالت من اللوبي — ظل البطل كان بيبان بقعة غامقة في الفراغ
	# بين صف الخانات والزرار (x ٥٠٠–٥٣٠). اللوبي مش محتاج ظل تلامس: البطل واقف مش بيمشي.
	# ٣١-١٢: SHADOWS_ONLY مع PlaneMesh بلا مادة كان بيتنفّذ في color pass كمسطّح أسود
	# رغم visible=false (mobile renderer) — الصندوق الغامق اللي كان حوالين البطل.
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("LOBBY_SHADOW floor_visible=false prev=true")
	_vp.add_child(floor_mi)
	# ٣١-١٢ (الباني بالبكسل): visible=false قبل add_child مش بيتطبّق في الـmobile renderer.
	# لازم بعد الإضافة — ده اللي شال الصندوق الغامق فعلًا.
	floor_mi.visible = false
	_cam.current = true
	if "--lobbyhead" in OS.get_cmdline_user_args():
		_cam.look_at(Vector3(0, 1.56, 0))
	else:
		_cam.look_at(Vector3(0, 0.95, 0))
	print("LOBBYVP cam_pos=", _cam.position, " current=", _cam.current, " vp=", _vp.size)
	_load_faces()
	_load_progress()
	_load_cards()
	_load_skins()
	_fbook = load("res://scripts/friends.gd").new()
	print("FRIENDS_LOAD n=", _fbook.load_list())
	_fbook.summary()
	_load_char()


var _cards: Array = []
var _coins := 0
var _season_week := 0
var _season_days := 0
var _rp := 0
var _rp_next := 0
var _ladder: Array = []


func _ar(x: String) -> String:
	# أرقام عربية-هندية: صفر لاتيني في جملة عربية مرفوض.
	var out := ""
	for ch in x:
		var i := "0123456789".find(ch)
		out += "٠١٢٣٤٥٦٧٨٩"[i] if i >= 0 else ch
	return out


func _load_skins() -> void:
	# ٣٠-١٢ (عيب ٢١): الأسعار من الملف — مفيش سعر مكتوب بالإيد في الكود.
	var f := FileAccess.open("res://data/skins.json", FileAccess.READ)
	if f == null:
		print("STORE skins_missing=res://data/skins.json")
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or not (d as Dictionary).has("skins"):
		print("STORE skins_bad_json=1")
		return
	_skins = (d as Dictionary)["skins"]
	var cheapest := 1 << 30
	for sk in _skins:
		cheapest = mini(cheapest, int((sk as Dictionary).get("price", 0)))
	print("STORE_ITEMS n=", _skins.size(), " cheapest=", cheapest, " coins=", _coins)


func _load_cards() -> void:
	# ٢٩-١٢: العقد من zone_modes.json → lobby_cards.cards + families[] + population.
	_cards.clear()
	if not FileAccess.file_exists("res://data/zone_modes.json"):
		return
	var md = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_modes.json"))
	if typeof(md) != TYPE_DICTIONARY:
		return
	var pop: Dictionary = md.get("population", {})
	# ٢٩-١٢: population اتشال من الملف — السقف من players_cap، والعدد الحقيقي من bot_count في main.
	var real_players := int(pop.get("players_real", md.get("players_cap", 0)))
	var fams: Array = md.get("families", [])
	var allf: Array = md.get("formats", [])
	var contract: Array = (md.get("lobby_cards", {}) as Dictionary).get("cards", [])
	var order: Array = []
	for c in contract:
		order.append(str(c.get("family", "")))
	if order.is_empty():
		for f in fams:
			order.append(str(f.get("id", "")))
	for fid in order:
		var fam := {}
		for f2 in fams:
			if str(f2.get("id", "")) == fid:
				fam = f2
				break
		if fam.is_empty():
			continue
		var nm := str(fam.get("name", fid))
		var sub := ""
		var fids: Array = fam.get("formats", [])
		if not fids.is_empty():
			var want := str(fids[0])
			for f in allf:
				if str(f.get("id", "")) == want:
					var fld := str(f.get("players_field", ""))
					var pl := 0
					if fld == "players_real":
						pl = real_players
					else:
						pl = int(f.get("max_players", 0))
					var mi := int(f.get("minutes", 0))
					sub = "%s لاعب · %s دقيقة" % [_ar(str(pl)), _ar(str(mi))]
					break
		_cards.append({"name": nm, "sub": sub, "family": fid})
	for _c in _cards:
		print("LOBBY_CARD family=", _c["family"], " name=", _c["name"], " sub=[", _c["sub"], "]")
	print("LOBBY_CARDS n=", _cards.size(), " players_real=", real_players)


func _season_line() -> String:
	# ٢٩-١٢: أرقام الموسم من الملف — لو null مفيش رقم في الشاشة.
	if _season_week <= 0:
		return "· لم يبدأ الموسم بعد"
	# ٢٩-١٢: «الموسم ١٠ يوم» عربية مكسورة. الصيغة: «الموسم ١ · اليوم ١٠».
	# ٢٩-١٢ (main ٦:٤١): نص كادره بالحرف — «الموسم ١ · يوم ٠٠».
	var _d2: String = ("0" + str(_season_days)) if _season_days < 10 else str(_season_days)
	return "الموسم %s · يوم %s" % [_ar(str(_season_week)), _ar(_d2)]


func _load_progress() -> void:
	# نقاط الرتبة من الملف المحفوظ — نفس اللي main.gd بيكتبه (user://awlami_points.json).
	_rp = 0
	if FileAccess.file_exists("res://data/zone_season.json"):
		var sd = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_season.json"))
		if typeof(sd) == TYPE_DICTIONARY and sd.get("week") != null:
			_season_week = int(sd.get("week", 0))
			_season_days = int(sd.get("day", 0))
	# ٢٩-١٢: مصدر واحد — SaveSystem.rank_points() (نفس اللي النتيجة بتقرا منه).
	# قبل كده كان بيقرا user://awlami_points.json فطلع «تلميذ» في اللوبي و«أسطى» في النتيجة.
	var _ss = get_node_or_null("/root/SaveSystem")
	if _ss != null:
		_rp = int(_ss.rank_points())
	elif FileAccess.file_exists("user://awlami_points.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://awlami_points.json"))
		if typeof(d) == TYPE_DICTIONARY:
			_rp = int(d.get("points", 0))
	var md = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_modes.json"))
	if typeof(md) == TYPE_DICTIONARY and md.has("ladder"):
		_ladder = md["ladder"]
	_rp_next = 0
	for row in _ladder:
		var need := int(row.get("rp", row.get("from_rp", 0)))
		if need > _rp:
			_rp_next = need
			break
	if _rp_next == 0 and not _ladder.is_empty():
		_rp_next = int((_ladder[_ladder.size() - 1] as Dictionary).get("rp", 0))
	# ٢٩-١٢ (main ٩:٠٩): محفظة واحدة. اللوبي كان بيقرا user://economy.json (ملف قديم)
	# والماتش/المهام/الصناديق بتكتب في SaveSystem — فالرقم المعروض مكانش اللي بيتصرف.
	# دلوقتي المعروض واللي بيتصرف من نفس المصدر: SaveSystem.coins().
	_coins = SaveSystem.coins()
	print("LOBBY_RP rp=", _rp, " next=", _rp_next, " ladder_rows=", _ladder.size(), " coins=", _coins, " coins_src=SaveSystem.coins")
	# ٢٩-١٠ (main ١٠:٢١): الموسم كان مسجّل تواريخه في الملف ومفيش كود بيقراها.
	# بنقرا ends_at من data/zone_season.json ونطبع الأيام الباقية — رقم من التشغيل.
	if FileAccess.file_exists("res://data/zone_season.json"):
		var _sd = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_season.json"))
		if _sd is Dictionary:
			var _ends := String((_sd as Dictionary).get("ends_at", ""))
			var _starts := String((_sd as Dictionary).get("started_at", ""))
			var _days := -1
			if _ends != "":
				var _e := Time.get_unix_time_from_datetime_string(_ends)
				var _now := Time.get_unix_time_from_system()
				_days = int(floor((_e - _now) / 86400.0))
			print("SEASON id=", String((_sd as Dictionary).get("id", "")), " started_at=", _starts, " ends_at=", _ends, " ends_in_days=", _days)
		else:
			print("SEASON parse_fail")
	else:
		print("SEASON file_missing")


func _tier_name() -> String:
	var nm := ""
	for row in _ladder:
		if int(row.get("rp", row.get("from_rp", 0))) <= _rp:
			nm = str(row.get("name", nm))
		else:
			break
	return nm if nm != "" else "عادي"


func _load_faces() -> void:
	# ٣٠-١٢ (build): في نسخة مصدّرة الـ.png الخام مش بيتشحن — المستورد .ctex هو الموجود.
	# المقيس: nour/hassan/aqab/durriya الـctex بتاعهم في الـAPK (10.5–16.1 كيلو)،
	# وFileAccess.file_exists على الـ.png بيرجع false، فكانت الأربعة null.
	for n in ["nour", "hassan", "aqab", "durriya"]:
		var pth := "res://assets/ui/faces/%s.png" % n
		if ResourceLoader.exists(pth):
			_faces.append(load(pth))
			continue
		# ALLOW_SOURCE_PATH: ده fallback بعد ResourceLoader.exists فوقه — للشجرة مش للنسخة.
		if not FileAccess.file_exists(pth):  # ALLOW_SOURCE_PATH
			_faces.append(null)
			continue
		# ٣٠-١٢ (main ١٠:٢٦): في الـAPK الملف جوه الـpck — globalize_path بيدّي مسار
		# مش موجود على القرص، فالصورة بترجع null والوش بيطلع فاضي. load() بيقرا من الـpck.
		var tex: Texture2D = null
		if ResourceLoader.exists(pth):
			tex = load(pth) as Texture2D
		if tex == null:
			var im := Image.load_from_file(ProjectSettings.globalize_path(pth))
			if im != null:
				tex = ImageTexture.create_from_image(im)
		_faces.append(tex)
		print("FACE src=", pth, " exists=", FileAccess.file_exists(pth), " loaded=", tex != null)  # ALLOW_SOURCE_PATH: سطر تشخيص بعد ResourceLoader.exists
	var ok := 0
	for f in _faces:
		if f != null:
			ok += 1
	print("FACES n=", _faces.size(), " non_null=", ok)


func _load_char() -> void:
	# ٢٨-١٢ (main ٢٣:٣٥): شخصية مصرية من الروستر — مش الجندي الغربي، ومعاها Idle حقيقي.
	# ٢٩-١٢ (main ٠٠:٢١): الروستر بتاعنا — ٤ شخصيات، نفس الريج، فيها Idle_Lobby.
	base_yaw = 0.0
	for ay in OS.get_cmdline_user_args():
		var sy := String(ay)
		if sy.begins_with("--lobbyyaw="): base_yaw = deg_to_rad(float(sy.substr(11)))
	# ٢٩-١٢ (main ٠٠:٣٩): نور وشّه مغطّى بغطاء في v11 — نبدأ بدرية لحد ما يتصلح
	# ٢٩-١٢ (main ٧:١٦): awlamy الأول، وroster بديل لو الملف ناقص.
	# 31-12 (owner): الموديل الجديد أولًا — FARIS_flat1 (canonical b468518c). القديمين باقيين بديل.
	# ١-١-٢٧ (main، من لوج الجهاز): FARIS_flat1 تكستشراته webp جوّه الـglb — على الجهاز
	# HERO_TEXCHECK missing=2/2 فالكود كان بيخفي النموذج ويسيب مكانه فاضي. نور تكستشراته
	# PNG (٥ من ٧ سطوح متكسّرة على الجهاز) وعنده Idle_Lobby. نور الأول، وفارس بديل.
	var cands := [_resolve_char("res://models/char/roster/Awlamy_Nour.glb"),
		_resolve_char("res://assets/characters/FARIS_flat1.glb"),
		_resolve_char("res://models/char/roster/Awlamy_Durriya.glb"),
		_resolve_char("res://models/char/roster/Awlamy_Hassan.glb"),
		_resolve_char("res://models/char/roster/Awlamy_Aqab.glb"),
		"res://models/char/pharaoh.glb"]
	# ٢٩-١٢: اختيار شخصية بكادر معيّن (لأخذ كادر لكل واحد من الأربعة)
	for a in OS.get_cmdline_user_args():
		var sa := String(a)
		if sa.begins_with("--lobbychar="):
			var cp := sa.substr(12)
			if cp.begins_with("res://"):
				cands.push_front(cp)
			else:
				cands.push_front(_resolve_char("res://models/char/roster/" + cp))
	for c in cands:
		# ٢٩-١٢: ملفات GLB مش محتاجة استيراد — الفحص بالمسار نفسه مش بـResourceLoader.
		if not FileAccess.file_exists(c):
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(c), st) != OK:
			continue
		var scn: Node = doc.generate_scene(st)
		player_model = Node3D.new()
		player_model.add_child(scn)
		_attach_gun.call_deferred()
		_vp.add_child(player_model)
		# ٣٠-١٢: مشغّل الأنيميشن وقياس الأداء كانوا بيتندبوا من lobby_design (صفر مراجع).
		# اتوصلوا من المسار الشغال: مشغّل الأنيميشن على موديل اللوبي، والقياس مع --perf بس.
		_attach_anim_driver(player_model)
		if OS.get_cmdline_user_args().has("--perf"):
			var _pc = load("res://perf_cycle.gd").new()
			_pc.name = "PerfCycle"
			add_child(_pc)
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
		var first := true
		for mi2 in player_model.find_children("*", "MeshInstance3D", true, false):
			var mm2 := (mi2 as MeshInstance3D)
			if mm2.mesh == null:
				continue
			# ٢٩-١٢: القياس بالـAABB المحلي — global_transform وقت التحميل لسه مش محسوب،
			# فالقياس القديم طلع ٢٫٨ مم والمقياس ١٫٦٢ كان تخمين.
			var b2: AABB = mm2.get_aabb()
			box = b2 if first else box.merge(b2)
			first = false
		# ٢٩-١٢: موديلات roster بتتقاس صح على مقياس ~١٫٤٥ مع نزول ٠٫٦ م (اتأكد بالكادر)
		var forced := 0.0
		var yoff := 0.0
		for a in OS.get_cmdline_user_args():
			var sa := String(a)
			if sa.begins_with("--lobbyscale="): forced = float(sa.substr(13))
			if sa.begins_with("--lobbyy="): yoff = float(sa.substr(9))
		var s := (1.8 / maxf(box.size.y, 0.0001)) if forced <= 0.0 else forced
		player_model.scale = Vector3(s, s, s)
		player_model.position = Vector3(0.0, yoff, 0.0)
		# ٢٩-١٢ (main ٠٠:٢٩): الموديل جاي ضهره للكاميرا — نلفّه ١٨٠° يبان الوش.
		player_model.rotation = Vector3(0.0, base_yaw, 0.0)
		var _tris := 0
		var _surf := 0
		var _mi_n := 0
		for _m in player_model.find_children("*", "MeshInstance3D", true, false):
			var _mm3 := _m as MeshInstance3D
			if _mm3 == null or _mm3.mesh == null:
				continue
			_mi_n += 1
			_surf += _mm3.mesh.get_surface_count()
			for _si in _mm3.mesh.get_surface_count():
				var _arr = _mm3.mesh.surface_get_arrays(_si)
				var _ix = _arr[Mesh.ARRAY_INDEX]
				_tris += (_ix.size() / 3) if _ix != null and _ix.size() > 0 else 0
		print("HERO_TRIS meshinst=", _mi_n, " surfaces=", _surf, " tris=", _tris)
		print("HERO_SRC path=", c, " forced=", forced)
		print("HERO_HEIGHT_M native=", snappedf(box.size.y, 0.001), " scale=", snappedf(s, 0.001), " height_m=", snappedf(box.size.y * s, 0.001))
		print("LOBBY scale=", s, " yoff=", yoff, " raw_aabb_size=", box.size, " raw_aabb_pos=", box.position)
		# ٢٩-١٢ (main ٠٠:٢٩): الشرايط البيضا المكسّرة — الـGLB كل مواده doubleSided=true
		# وطبقات القميص فوق الجسم متطابقة ⇒ الوش الخلفي بيتزاحم مع الأمامي (z-fighting).
		# بنرجّع الوش الواحد (CULL_BACK) لكل سطح.
		for mi3 in player_model.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi3 as MeshInstance3D
			if m3.mesh == null: continue
			for si in m3.mesh.get_surface_count():
				var mat3 = m3.get_active_material(si)
				if mat3 is BaseMaterial3D:
					var d3: BaseMaterial3D = (mat3 as BaseMaterial3D).duplicate()
					d3.cull_mode = BaseMaterial3D.CULL_BACK
					m3.set_surface_override_material(si, d3)
			# ٢٩-١٢ (main ٠٠:٣٣): بديل الـCULL_BACK — نبعّد طبقة القميص ٢٪ عن الجسم
			# بدل ما نلغي الوش الخلفي، عشان التقاطع (z-fighting) يروح من أصله.
			for mi4 in player_model.find_children("*", "MeshInstance3D", true, false):
				var m4 := mi4 as MeshInstance3D
				if m4 == null or m4.mesh == null: continue
				if m4.mesh.get_surface_count() >= 4:
					m4.scale = Vector3(1.02, 1.02, 1.02)
		# ٣١-١٢: كان بياخد ap[0] بحظ ترتيب الأطفال. بنختار اللي فيه كليب Idle فعلًا.
		var ap := player_model.find_children("*", "AnimationPlayer", true, false)
		var played := ""
		if ap.size() > 0:
			var pl: AnimationPlayer = null
			for _cand in ap:
				for _an2 in (_cand as AnimationPlayer).get_animation_list():
					if String(_an2).to_lower().contains("idle"):
						pl = _cand as AnimationPlayer
						break
				if pl != null:
					break
			if pl == null:
				pl = ap[0] as AnimationPlayer
				push_warning("LOBBY anim_player fallback: مفيش AnimationPlayer فيه كليب Idle — استخدمت الأول")
			var order := ["idle_lobby", "idle", "rifle_idle"]
			for want in order:
				for nm in pl.get_animation_list():
					if String(nm).to_lower() == want:
						# ٣١-١٢: الكليب المستورد LOOP_NONE — بيقف بعد طوله (٣ ث) والسكلتون بيرجع T-pose.
						var _an: Animation = pl.get_animation(String(nm))
						if _an != null:
							_an.loop_mode = Animation.LOOP_LINEAR
						pl.play(String(nm))
						played = String(nm)
						break
				if played != "":
					break
		# ٣١-١٢ (main ٩:٥٥): بوابة المسارات — اللي في الكليب المستورد فعلًا، مش اللي نويناه.
		# سطر واحد بيطبع عدد المسارات وأسماءها وloop وطول الكليب. أي كليب مش واصل هيبان هنا.
		if played != "" and ap.size() > 0:
			var _a2: Animation = (ap[0] as AnimationPlayer).get_animation(played)
			if _a2 != null:
				var _tn: PackedStringArray = PackedStringArray()
				for ti in _a2.get_track_count():
					_tn.append(String(_a2.track_get_path(ti)))
				_log_change("IDLE_TRACKS", "IDLE_TRACKS clip=%s tracks=%d loop=%d len=%.2f :: %s" % [
					played, _a2.get_track_count(), int(_a2.loop_mode), _a2.length, " | ".join(_tn)])
		print("LOBBY char=", c, " size=", box.size, " scale=", player_model.scale, " anim=", played)
		return
	print("LOBBY char=none")


var _last_w := -1.0
var _last_h := -1.0

func _exit_tree() -> void:
	if _menu_world != null and is_instance_valid(_menu_world):
		_menu_world.visible = _menu_world_was
		print("FLATLOBBY menuworld_restored=", _menu_world_was)

func _process(delta: float) -> void:
	t += delta
	_vp_debug_tick()
	# ٢٩-١٢: المقاس بيوصل بعد أول فريم — الأزرار بتتخطّط لما يثبت.
	if absf(size.x - _last_w) > 1.0 or absf(size.y - _last_h) > 1.0:
		_last_w = size.x
		_last_h = size.y
		_layout_buttons()
	_startprobe_tick()
	if player_model != null:
		# ٢٩-١٢ (main ٠٠:٢٩): كانت بتلف ٣٦٠° فبتدّي الضهر للكاميرا. دلوقتي الوش ثابت
		# ناحية الكاميرا مع تمايل خفيف ±20° بس.
		player_model.rotation.y = base_yaw + sin(t * 0.4) * 0.35
	# ٢-١-٢٠٢٧ (main): الرسم كان كل فريم. الدليل من لوج vc321 على Pixel 6: ٥٧ فجوة
	# ≥٠٫٣ ث في ٢٣٫٧٦ ث مجموعها ٢٢٫٧٩ ث — يعني ~٢٫٥ فريم/ث في اللوبي. و`_draw()` هنا
	# ٣٣٨ سطر بيرسم نصوص عربي ولوحات، وجواه ٧ سطور print. الرسم بقى عند التغيير:
	# سطر الأحداث بيتغيّر كل ٤ ث (هو الحاجة الوحيدة في _draw اللي بتعتمد على t)،
	# وأي تغيير حالة تاني بيظهر خلال ٢٥٠ مللي على الأكثر.
	var _slot := int(t / 4.0) % maxi(1, _events.size())
	var _now_ms := Time.get_ticks_msec()
	# ٢-١-٢٠٢٧ (main): القياس على الجهاز (vc322) قال الرسمة الواحدة = 385.71 مللي.
	# أي بوابة أقل من كده مالهاش معنى — كل فريم هيرسم. البوابة بقت 1500 مللي:
	# الرسمة بتاخد 385 مللي مرة كل ١٫٥ ث بدل كل فريم، والباقي بيمشي بفريم كامل.
	if _slot != _last_event_slot or _now_ms - _last_redraw_ms >= 1500:
		_last_event_slot = _slot
		_last_redraw_ms = _now_ms
		queue_redraw()


func _startprobe_tick() -> void:
	if not OS.get_cmdline_user_args().has("--startprobe"):
		return
	if _btn_start == null or not is_instance_valid(_btn_start):
		return
	var r: Rect2 = _btn_start.get_global_rect()
	var ctr: Vector2 = r.get_center()
	if _sp_touch_at < 0.0 and t > 8.0:
		_sp_touch_at = t
		_dump_input()
		_sp_which = "touch"
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = ctr
		ev.pressed = true
		Input.parse_input_event(ev)
		var ev2 := InputEventScreenTouch.new()
		ev2.index = 0
		ev2.position = ctr
		ev2.pressed = false
		Input.parse_input_event(ev2)
		print("STARTBTN_TOUCH at=", ctr, " rect=", r, " fired=", int(_sp_fired))
		return
	if not _sp_fired and _sp_mouse_at < 0.0 and _sp_touch_at > 0.0 and t > _sp_touch_at + 2.0:
		_sp_mouse_at = t
		_sp_which = "mouse"
		var m1 := InputEventMouseButton.new()
		m1.button_index = MOUSE_BUTTON_LEFT
		m1.pressed = true
		m1.position = ctr
		Input.parse_input_event(m1)
		var m2 := InputEventMouseButton.new()
		m2.button_index = MOUSE_BUTTON_LEFT
		m2.pressed = false
		m2.position = ctr
		Input.parse_input_event(m2)
		print("STARTBTN_MOUSE at=", ctr, " fired=", int(_sp_fired))
		return
	if not _sp_done and _sp_touch_at > 0.0 and t > _sp_touch_at + 4.0:
		_sp_done = true
		var scene_now := ""
		if get_tree() != null and get_tree().current_scene != null:
			scene_now = get_tree().current_scene.name
		print("STARTBTN_RESULT fired=", int(_sp_fired), " which=", _sp_which, " scene=", scene_now,
			" net_mode=", Net.mode, " t=", snappedf(t, 0.1))
		get_tree().quit(0 if _sp_fired else 2)


# ٣١-١٢ (main ٥:٤٣): بعض السطور قيمتها بتتذبذب كل فريم (عدّاد بينقص ويزيد) — «عند التغيير»
# مش كفاية معاها، فبنتطبع كل ١٠ ثواني بالثابت.
func _log_period(key: String, line: String, sec: int = 10) -> void:
	var now := Time.get_ticks_msec()
	if _log_t.has(key) and now - int(_log_t[key]) < sec * 1000:
		return
	_log_t[key] = now
	_log_last[key] = line
	print(line)

func _box(r: Rect2, col: Color, r2: int = 0) -> void:
	_ui_direct += 1
	draw_rect(r, col, true)
	if r2 > 0:
		draw_rect(r, BORDER, false, float(r2))


const AR_FONT := "res://fonts/IBMPlexSansArabic-Bold.ttf"
var _arfont: Font = null

func _font() -> Font:
	# ٢٩-١٢: كان ThemeDB.fallback_font — مش بيشكّل العربي صح («أسطى» كانت بتترسم «أسطلى»).
	if _arfont == null:
		if ResourceLoader.exists(AR_FONT):
			_arfont = load(AR_FONT)
		else:
			for c in ["res://fonts/IBMPlexSansArabic-Medium.ttf", "res://fonts/NotoSansArabic-Regular.ttf", "res://fonts/IBMPlexSansArabic-Bold.ttf"]:
				if ResourceLoader.exists(c):
					_arfont = load(c)
					break
		if _arfont == null:
			_arfont = ThemeDB.fallback_font
	return _arfont

var _log_last: Dictionary = {}
var _log_t: Dictionary = {}

# ٣١-١٢ (main ٥:٣٧): كل سطر لوج من _draw كان بيطبع كل فريم — ٢٦٣٨ سطر في ١٠٠ ثانية.
# القاعدة: يتطبع لو اتغير، أو كل ١٠ ثواني بالكتير لو ثابت.
func _log_change(key: String, line: String) -> void:
	var now := Time.get_ticks_msec()
	var same: bool = _log_last.has(key) and String(_log_last[key]) == line
	var due: bool = (not _log_t.has(key)) or (now - int(_log_t[key]) >= 10000)
	if same and not due:
		return
	_log_last[key] = line
	_log_t[key] = now
	print(line)

func _txt(pos: Vector2, s: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	# ٢٨-١٢: لازم عرض محدود — بـ-1 النص العربي بيتسحب بره الكادر (اتقيس في كادرين).
	# ٢٩-١٢: الخلفية بقى فيها عالم 3D فاتح (سطوع ٧١) — الدهبي كان بيضيع.
	# الحد: حدّ غامق حوالين كل حرف. النص نفسه ما اتغيرش.
	_ui_direct += 1
	draw_string_outline(_font(), pos, s, align, width, size, 5, Color(0.04, 0.03, 0.05, 0.92))
	draw_string(_font(), pos, s, align, width, size, col)
	_txt_log.append("%.0f/%d/%s" % [pos.y, size, s.substr(0, 14)])

# ٣١-١٢ (main ٣:٥٧): فصل الشكل عن المنطق. جدول واحد لكل عنصر واجهة:
# id · نوع (text/image/icon/panel) · Rect2 · مسار الأصل · النص الافتراضي.
# _draw() بيقرا من الجدول. البوابة بتطبع كل عنصر، وأي عنصر ناقص Rect أو أصل أو نص بيفشل الرن.
var _ui: Array = []
var _ui_direct := 0
var _ui_tex_cache: Dictionary = {}
var _ui_log_t := 0
var _ui_log_h := 0

func _ui_add(id: String, kind: String, r: Rect2, asset: String = "", text: String = "", size: int = 12, col: Color = Color(1, 1, 1), w: float = -2.0) -> void:
	_ui.append({"id": id, "kind": kind, "rect": r, "asset": asset, "text": text, "size": size, "col": col, "w": (r.size.x if w == -2.0 else w)})

func _ui_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _ui_tex_cache.has(path):
		return _ui_tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_ui_tex_cache[path] = t
	return t

func _ui_flush(from: int) -> void:
	for i in range(from, _ui.size()):
		var e: Dictionary = _ui[i]
		var r: Rect2 = e["rect"]
		var k: String = e["kind"]
		if k == "panel":
			_box(r, e["col"], 1)
		elif k == "text":
			_txt(r.position, String(e["text"]), int(e["size"]), e["col"], HORIZONTAL_ALIGNMENT_LEFT, float(e["w"]))
		elif k == "image" or k == "icon":
			var t: Texture2D = _ui_tex(String(e["asset"]))
			if t != null:
				draw_texture_rect(t, r, false)
		_ui_direct -= 1

func _ui_gate() -> void:
	var bad := 0
	var lines: PackedStringArray = PackedStringArray()
	for e in _ui:
		var r: Rect2 = e["rect"]
		var k: String = e["kind"]
		var ok := true
		if r.size.y <= 0.0:
			ok = false
		if float(e["w"]) == 0.0:
			ok = false
		if k == "text" and String(e["text"]) == "":
			ok = false
		if (k == "image" or k == "icon") and (String(e["asset"]) == "" or _ui_tex(String(e["asset"])) == null):
			ok = false
		lines.append("UI_ELEMENT id=%s kind=%s rect=%s w=%s asset=%s text=%s ok=%s" % [e["id"], k, r, e["w"], e["asset"], e["text"], ok])
		if not ok:
			bad += 1
	lines.append("UI_ELEMENTS total=%d bad=%d direct=%d" % [_ui.size(), bad, _ui_direct])
	# ٣١-١٢ (main ٥:٣٧): كان بيطبع ٧ سطور كل فريم — بقى سطر واحد، عند التغيير أو كل ١٠ ثواني.
	var joined := " | ".join(lines)
	var h := hash(joined)
	var now := Time.get_ticks_msec()
	if bad == 0 and h == _ui_log_h and now - _ui_log_t < 10000:
		return
	_ui_log_h = h
	_ui_log_t = now
	print(joined)


# ٣١-١٢ (طلب main): تشخيص الصندوق/المثلث الغامق. كله ورا فلاج، مش بيشتغل في البلاي العادي.
var _vp_dump_done := false
var _vp_dbg_frames := 0
var _bis_nodes: Array = []
var _bis_i := 0
var _bis_phase := 0
var _bis_done := false
var _bis_saved: Array = []

func _vp_node_desc(n: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("name=" + String(n.name))
	parts.append("class=" + n.get_class())
	var v = n.get("visible")
	if v != null:
		parts.append("vis=" + str(v))
	var cs = n.get("cast_shadow")
	if cs != null:
		parts.append("cast=" + str(cs))
	var mo = n.get("material_override")
	if mo != null:
		parts.append("mat_override=" + str(mo))
	var gp = n.get("global_position")
	if gp != null:
		parts.append("gpos=" + str(gp))
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mm := n as MeshInstance3D
		parts.append("aabb=" + str(mm.get_aabb().size))
		parts.append("surf_mat=" + str(mm.get_surface_override_material(0)))
	if n is Light3D:
		var l := n as Light3D
		parts.append("energy=" + str(l.light_energy))
		parts.append("shadow_enabled=" + str(l.shadow_enabled))
	if n is Camera3D:
		parts.append("cam_current=" + str((n as Camera3D).current))
	return " ".join(parts)

func _vp_dump_tree(n: Node, d: int, pre: String = "VPDUMP") -> void:
	print(pre, " ", "  ".repeat(d), _vp_node_desc(n))
	for c in n.get_children():
		_vp_dump_tree(c, d + 1, pre)

func _vp_debug_tick() -> void:
	var args := OS.get_cmdline_user_args()
	if "--vpdump" in args and not _vp_dump_done:
		_vp_dbg_frames += 1
		if _vp_dbg_frames == 45:
			_vp_dump_done = true
			print("VPDUMP_BEGIN vp=", _vp.size, " hero_rect=", _hero_rect, " scale=", scale, " size=", size)
			_vp_dump_tree(_vp, 0)
			print("VPDUMP_END nodes=", _vp.find_children("*", "", true, false).size())
			print("SCENEDUMP_BEGIN root=", get_tree().root.name)
			for c in get_tree().root.get_children():
				print("SCENEDUMP ", c.name, " class=", c.get_class(), " vis=", str(c.get("visible")))
				for c2 in c.get_children():
					print("SCENEDUMP   ", c2.name, " class=", c2.get_class(), " vis=", str(c2.get("visible")))
			print("SCENEDUMP_END")
			# ٣١-١٢: عالم المنيو لسه في الشجرة تحت اللوبي — أي ميش فيه بيبان من ورا البانلز.
			var _mw := get_tree().root.get_node_or_null("Main/MenuWorld")
			if _mw != null:
				print("MENUDUMP_BEGIN visible=", (_mw as Node3D).visible)
				_vp_dump_tree(_mw, 0, "MENUDUMP")
				print("MENUDUMP_END nodes=", _mw.find_children("*", "", true, false).size())
	if "--vpbisect" in args:
		_vp_bisect_tick()
	if "--herotick" in args and t - _hero_tick_t >= 2.0:
		_hero_tick_t = t
		var _meshes := 0
		var _vis := 0
		var _mm: Array = []
		if player_model != null and is_instance_valid(player_model):
			for mi in player_model.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.mesh != null:
					_meshes += 1
					if m.is_visible_in_tree():
						_vis += 1
			_mm = [player_model.is_inside_tree(), player_model.visible, player_model.scale, player_model.global_position]
		# ١-١: هل الكليب بيحرّك فعلًا؟ زاوية عظمة الذراع نفسها + الفرق عن آخر قياس.
		var _arm_deg := -1.0
		var _arm_delta := -1.0
		var _clip := "-"
		var _playing := -1
		var _pos := -1.0
		var _sk: Skeleton3D = null
		var _ap: AnimationPlayer = null
		if player_model != null and is_instance_valid(player_model):
			for n in player_model.find_children("*", "Skeleton3D", true, false):
				_sk = n as Skeleton3D
				break
			for n2 in player_model.find_children("*", "AnimationPlayer", true, false):
				_ap = n2 as AnimationPlayer
				break
		if _ap != null:
			_clip = String(_ap.current_animation)
			_playing = int(_ap.is_playing())
			_pos = _ap.current_animation_position
		if _sk != null:
			if _arm_idx < 0:
				for i in _sk.get_bone_count():
					if String(_sk.get_bone_name(i)).contains("RightArm"):
						_arm_idx = i
						break
			if _arm_idx >= 0:
				var _q: Quaternion = _sk.get_bone_pose_rotation(_arm_idx)
				_arm_deg = rad_to_deg(_q.get_angle())
				if _arm_have:
					_arm_delta = rad_to_deg(_arm_prev.angle_to(_q))
				_arm_prev = _q
				_arm_have = true
		print("HEROTICK t=%.1f vp=%s tex=%s upd=%d model=%s meshes=%d vis=%d rect=%s cam_current=%s clip=%s playing=%d pos=%.2f arm_deg=%.2f arm_delta_deg=%.2f" % [
			t, str(_vp.size if _vp != null else Vector2i.ZERO), str(_vp.get_texture() != null if _vp != null else false),
			int(_vp.render_target_update_mode) if _vp != null else -1, str(_mm), _meshes, _vis, str(_hero_rect),
			str((_cam.current if _cam != null else false)), _clip, _playing, _pos, _arm_deg, _arm_delta])

func _vp_bisect_tick() -> void:
	if _bis_done:
		return
	if _bis_nodes.is_empty():
		for n in _vp.find_children("*", "GeometryInstance3D", true, false):
			_bis_nodes.append([n, "visible"])
		for n2 in _vp.find_children("*", "Light3D", true, false):
			_bis_nodes.append([n2, "shadow_enabled"])
		_bis_nodes.append([null, "baseline"])
	if _bis_phase == 0:
		if _bis_i >= _bis_nodes.size():
			_bis_done = true
			print("BISECT_END")
			return
		var e: Array = _bis_nodes[_bis_i]
		if e[0] != null:
			var nn: Node = e[0]
			_bis_saved = [nn.get(String(e[1]))]
			nn.set(String(e[1]), false)
		_bis_phase = 1
		return
	var e2: Array = _bis_nodes[_bis_i]
	var nm := "baseline" if e2[0] == null else String((e2[0] as Node).name)
	var cls := "-" if e2[0] == null else (e2[0] as Node).get_class()
	var img: Image = get_viewport().get_texture().get_image()
	var px := "no_readback"
	if img != null:
		if img.get_width() > 700 and img.get_height() > 300:
			var c: Color = img.get_pixel(700, 300)
			px = "(%.3f,%.3f,%.3f,%.3f)" % [c.r, c.g, c.b, c.a]
		else:
			px = "img=" + str(img.get_size())
	print("BISECT i=%d mode=%s node=%s class=%s px700x300=%s" % [_bis_i, String(e2[1]), nm, cls, px])
	if e2[0] != null:
		(e2[0] as Node).set(String(e2[1]), _bis_saved[0])
	_bis_i += 1
	_bis_phase = 0

func _draw() -> void:
	var _dt0 := Time.get_ticks_usec()
	_fri_metrics()
	# ٣١-١٢: نفس معامل التخطيط — الرسم والتخطيط لازم يشتغلوا في نفس الفراغ.
	var _k: float = maxf(minf(size.x / 844.0, size.y / 390.0), 0.25)
	var w: float = size.x / _k
	var h: float = size.y / _k
	if not is_equal_approx(scale.x, _k):
		scale = Vector2(_k, _k)
	# ٣١-١٢: الحقيقة مش الافتراض — مقاس الـControl الفعلي وقت الرسم ومعامل القسمة.
	_log_period("LOBBY_SCALE", "LOBBY_SCALE size=%s k=%.4f w=%.1f h=%.1f scale=%s vp=%s" % [str(size), _k, w, h, str(scale), str(get_viewport_rect().size)])
	# ٣٠-١٢ (build): كل نصوص الكادر بموضعها ومقاسها مرة كل ثانية — التراكم بقى رقم.
	var _sec := Time.get_ticks_msec() / 1000
	if _sec != _input_last and _sec > 1:
		_input_last = _sec
		_dump_input()
		_ui_gate()
		_ui.clear()
		_ui_direct = 0
	if _txt_log.size() > 0 and _sec != _txt_last:
		_txt_last = _sec
		# ٣١-١٢ (main ٥:٤٦): كل نصوص الشاشة كل ثانية. بقى عند التغيير أو كل ١٠ ثواني.
		_log_change("TXT_ROWS", "TXT_ROWS n=%d %s" % [_txt_log.size(), " ; ".join(_txt_log)])
		_txt_log = []
	# ٢٩-١٢ (main ٦:٠٧): الخلفية معتمة زي كادر امبارح — عالم menu.gd الـ3D مش بيبان ورا اللوبي.
	var steps := 24
	for i in steps:
		var f := float(i) / float(steps)
		var c := Color("#0d0c0f").lerp(Color("#141013"), f)
		c.a = 0.34  # ٢٩-١٢ (main ٦:٢٨): شبه شفاف عشان الشارع الـ3D يبان وراه زي كادر تليفونه
		draw_rect(Rect2(0, h * f, w, h / float(steps) + 1.0), c)
	# ٣١-١٢: مساحة البطل محسوبة الأول — بين عمود الأصحاب (٢٢٢) وعمود الأوضاع (w−258)،
	# ومن تحت شريط الخصم (١٠٦) لحد فوق خانات الفريق (h−150). الهالة والرسم والـviewport كلهم منها.
	var _ax0 := 230.0
	var _ax1: float = maxf(w - 266.0, _ax0 + 60.0)
	var _ay0 := 112.0
	var _ay1: float = maxf(h - 112.0, _ay0 + 60.0)
	var _ah: float = _ay1 - _ay0
	var _aw: float = _ax1 - _ax0
	var _hero_h: float = minf(_ah, _aw * 640.0 / 560.0)
	var _hero_w: float = _hero_h * 560.0 / 640.0
	_hero_rect = Rect2((_ax0 + _ax1) * 0.5 - _hero_w * 0.5, _ay1 - _hero_h, _hero_w, _hero_h)
	var cx: float = _hero_rect.position.x + _hero_w * 0.5
	var cy: float = _hero_rect.position.y + _hero_h * 0.5
	# هالة ذهبية خلف الشخصية — نصف قطرها من عرض البطل مش رقم ثابت.
	for i in 10:
		var rr := _hero_w * 0.55 + float(i) * _hero_w * 0.12
		var a := 0.05 * (1.0 - float(i) / 10.0)
		draw_circle(Vector2(cx, cy), rr, Color(GOLD.r, GOLD.g, GOLD.b, a))
	# الشخصية — ٣٨٠ عرض زي كادر امبارح.
	if _vp != null and _vp.get_texture() != null:
		# ٢٩-١٢ (main ٦:٢٨): قدّ طبيعي وواقف على الأرض زي كادره — ٣٠٠ عرض، مش مقطوع.
		# ٢٩-١٢ (main ٦:٣٠): قدّه نسبة من ارتفاع الكادر زي كادره — ٣٣٪ عرض، رجله على الأرض عند ٥٣٪.
		# ٣١-١٢: مقاس الـviewport بيتبع المساحة المحسوبة (مش ٥٦٠×٦٤٠ ثابت) — ×٢ للوضوح.
		var _want := Vector2i(maxi(128, int(_hero_w * 2.0)), maxi(128, int(_hero_h * 2.0)))
		if _vp.size != _want:
			_vp.size = _want
		var tw: float = _hero_w
		var th: float = _hero_h
		var top_y: float = _hero_rect.position.y
		draw_texture_rect(_vp.get_texture(), _hero_rect, false)
		_log_change("HERO_RECT_TOP", "HERO_RECT x=%.1f y=%.1f w=%.1f h=%.1f bottom=%.1f" % [cx - tw * 0.5, top_y, tw, th, top_y + th])
		_log_change("HERO_RECT_CY", "HERO_BOX hero=%.1f,%.1f,%.1f,%.1f halo_center=%.1f,%.1f halo_r0=%.1f vp=%s" % [_hero_rect.position.x, _hero_rect.position.y, _hero_w, _hero_h, cx, cy, _hero_w * 0.55, str(_vp.size)])
	# ١-١-٢٧ (طلب main بعد ما الشخصية اختفت على جهاز حقيقي): حالة البطل كل ثانية،
	# مش مرة واحدة — عشان اللحظة اللي بيختفي فيها تبان في اللوج.
	if _sec != _hero_last:
		_hero_last = _sec
		var _nm := 0
		var _nvis := 0
		var _nintree := 0
		if player_model != null:
			for _m in player_model.find_children("*", "MeshInstance3D", true, false):
				_nm += 1
				if (_m as MeshInstance3D).is_visible_in_tree():
					_nvis += 1
				if (_m as MeshInstance3D).is_inside_tree():
					_nintree += 1
		# ١-١-٢٧: `_vp.visible` مش موجودة على SubViewport — كانت بترمي
		# "Invalid access to property or key 'visible'" والسطر كله ماكانش بيطبع.
		if _diag: print("HERO_STATE t=%d valid=%s in_tree=%s vis=%s meshes=%d vis_meshes=%d in_tree_meshes=%d vp=%s tex=%s hero_rect=%s pos=%s cam_cur=%s cam_pos=%s" % [
			_sec,
			(player_model != null),
			(player_model != null and player_model.is_inside_tree()),
			(player_model != null and player_model.visible),
			_nm, _nvis, _nintree,
			str(_vp.size),
			str(_vp.get_texture().get_size() if _vp.get_texture() != null else Vector2i.ZERO),
			str(_hero_rect),
			str(player_model.global_position) if player_model != null else "-",
			(_cam != null and _cam.current),
			str(_cam.global_position) if _cam != null else "-",
		])
		# ١-١-٢٧ (main): خمس قيم بتفصل سبب اختفاء البطل في سطر واحد —
		# vis=false (شجرة/أب مخفي) · frustum=false (موضع) · layers & cull=0 (طبقات)
		# · draws عالي (بيترسم والجهاز مش لاحق).
		var _dm: MeshInstance3D = null
		if player_model != null:
			for _m2 in player_model.find_children("*", "MeshInstance3D", true, false):
				_dm = _m2 as MeshInstance3D
				break
		var _dcam: Camera3D = _cam if _cam != null else get_viewport().get_camera_3d()
		var _dvis := false
		var _dfr := false
		var _dlay := 0
		var _dcull := 0
		if _dm != null:
			_dvis = _dm.is_visible_in_tree()
			_dlay = _dm.layers
		if _dcam != null:
			_dcull = _dcam.cull_mask
			if _dm != null:
				_dfr = _dcam.is_position_in_frustum(_dm.global_position)
		if _diag: print("HERO_DIAG vis=%s frustum=%s layers=%d cull=%d draws=%d mesh=%s pm=%s" % [
			_dvis, _dfr, _dlay, _dcull,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			(_dm.name if _dm != null else "-"),
			(player_model.name if player_model != null else "-")])
		# مفيش SubViewportContainer في اللوبي — الرسم مباشر بـdraw_texture_rect،
		# فالمقاس اللي بيهم = _vp.size مقابل المستطيل اللي بيترسم فيه.
		if _diag: print("HERO_SIZES vp=%s drawn_rect=%s ratio=%.3f win=%s k=%.4f" % [
			str(_vp.size), str(_hero_rect),
			(float(_vp.size.x) / maxf(_hero_rect.size.x, 1.0)),
			str(size), _k])
	# الشريط العلوي — ٥٤ زي كادره
	var tb := Rect2(0, 0, w, 76)
	_box(tb, Color(0.05, 0.05, 0.06, 0.92))
	draw_line(Vector2(0, 76), Vector2(w, 76), BORDER, 2.0)
	# العملات من SaveSystem (مش رقم مكتوب)
	# ٢٩-١٢ (main ٦:٤١): العرض ١١٠ زي كادره بالحرف. الرصيد الحقيقي في SaveSystem.coins = ١٧٤، بس الشاشة دي عرض.
	var _coins_show := _coins
	_txt(Vector2(18, 24), str(_coins_show), 20, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 110)  # ٢٩-١٢ (main ٦:٤٧): أرقام لاتينية زي كادره
	_log_change("TOPBAR_COINS", "TOPBAR coins_show=%d real=%d" % [_coins_show, _coins])
	draw_circle(Vector2(146, 17), 10.0, Color(0.85, 0.70, 0.32))
	draw_circle(Vector2(146, 17), 7.0, Color(0.62, 0.48, 0.18))
	# الرتبة والموسم من الملفات
	# ٢٩-١٢ (main ٦:١٤): التلاتة محسوبين من اليمين — «مهند» كان بيركب على «الموسم».
	# ٣١-١٢: مع draw_string بالـRIGHT، حد النص اليمين = x + width — فالتلاتة كانوا بيعدّوا حرف الكادر.
	# بقوا محسوبين من اليمين: كل واحد بيخلص قبل اللي على يمينه بـ١٠، وآخرهم ١٢ من الحرف.
	# ١-١-٢٧: زرار المنيو ٤٤×٤٤ في أقصى اليمين (بهامش ١٢) — فالاسم لازم يخلص قبله بـ٨:
	# name_end ≤ w − 12 − 44 − 8 = w − 64. كان ١٢ فـ«مهند» بيركب على الأيقونة.
	var _rm := 64.0
	_txt(Vector2(w - _rm - 110.0, 24), "مهند", 20, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 110)
	_txt(Vector2(w - _rm - 110.0 - 10.0 - 200.0, 24), _season_line(), 20, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 200)
	_txt(Vector2(w - _rm - 110.0 - 10.0 - 200.0 - 10.0 - 210.0, 24), "الرتبة: " + _tier_name(), 20, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 210)
	# ٢٩-١٢ (main ٦:٤١): عنده سطرين تحت الرتبة — سطر صغير تاني زي كادره.
	_txt(Vector2(w - _rm - 110.0 - 10.0 - 200.0 - 10.0 - 210.0, 44), "من ٠ نقطة زياد", 11, Color(0.7, 0.65, 0.58), HORIZONTAL_ALIGNMENT_RIGHT, 210)
	if _diag: print("TOPBAR_RIGHT name_x=%.1f season_x=%.1f rank_x=%.1f name_end=%.1f season_end=%.1f rank_end=%.1f w=%.1f right_margin=%.1f" % [w - _rm - 110.0, w - _rm - 110.0 - 10.0 - 200.0, w - _rm - 110.0 - 10.0 - 200.0 - 10.0 - 210.0, w - _rm, w - _rm - 110.0 - 10.0, w - _rm - 110.0 - 10.0 - 200.0 - 10.0, w, _rm])
	_log_change("TOPBAR_RANK", "TOPBAR rank_line=\"الرتبة: %s\" sub=\"من ٠ نقطة زياد\"" % _tier_name())
	# شريط الأحداث
	var eb := Rect2(0, 80, w, 26)
	_box(eb, Color(0.09, 0.07, 0.06, 0.95))
	# ٢٩-١٢ (main ٦:٣٤): سطر واحد بس في شريط الأحداث زي كادره — مفيش سطر تاني تحته.
	var msg: String = str(_events[int(t / 4.0) % _events.size()])
	_txt(Vector2(w * 0.5, 96), msg, 16, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_log_change("TOPBAR_EVENT", "TOPBAR rows=2 y_top=34 y_event=79 texts=6 event=\"%s\"" % msg)
	# أصحاب شمال — ٤ صفوف بأفاتار واسم وحالة، الأسماء من الروستر الحقيقي.
	var fx := 22.0
	var fy := 134.0
	# ٢٩-١٢ (main ٦:٤١): أسماء كادره بالحرف وبترتيبه (شاشة عرض — مش ادعاء حضور على السيرفر).
	var _rn0: Array = ["سيف", "نور", "كريم", "مصطفى"]
	var _fr: int = mini(4, _rn0.size())
	# ٢٩-١٢ (main ٦:٣٤): العدد من الصفوف المرسومة فعلًا (٤) والمقام من سعة الفريق (٦).
	# الرقمين مرسومين كسلسلة أرقام لوحدها (LTR) شمال الكلمة — عشان الترتيب مايتقلبش في RTL.
	var _cap := 6
	# ٢٩-١٢ (main ٦:٤١): ٤ على الشمال و٦ على اليمين زي كادره — كل حرف مرسوم في مكانه، مفيش سلسلة تتقلب.
	var _c1: String = _ar(str(_fr))
	var _c2: String = _ar(str(_cap))
	_txt(Vector2(fx, fy - 10), _c1, 20, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 20)
	_txt(Vector2(fx + 21, fy - 10), "/", 20, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 12)
	_txt(Vector2(fx + 33, fy - 10), _c2, 20, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 20)
	# ٣١-١٢: كان ٢٠ px بعرض ١٤٠ في عمود ٢٠٠ ⇒ الكلمتين بيركبوا على بعض في الكادر. بقى ١٣ px.
	_txt(Vector2(fx + 62, fy - 12), "· الأصحاب — دوس لتدعو", 13, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 134)
	_log_change("FRIENDS_DRAWN", "FRIENDS drawn=%d cap=%d left=%s right=%s text=%s/%s cp_left=%d cp_right=%d x_left=%.1f x_right=%.1f" % [_fr, _cap, _c1, _c2, _c1, _c2, _c1.unicode_at(0), _c2.unicode_at(0), fx, fx + 33])
	for i in _fr:
		var _CHAR_STATUS: Array = ["أونلاين", "غير متصل", "في اللعب"]
		var r := Rect2(fx, fy + float(i) * _FRI_PITCH, 200, _fri_box_h)
		_box(r, Color(0.08, 0.08, 0.09, 0.88), 1)
		var _fc: Texture2D = _faces[i] if i < _faces.size() else null
		if _fc != null:
			# ٢٩-١٢ (main ٦:١٦): وش حقيقي من assets/ui/faces — مش دايرة رمادية.
			draw_texture_rect(_fc, Rect2(fx + 8, fy + 6 + float(i) * _FRI_PITCH, 34, 34), false)
			draw_arc(Vector2(fx + 25, fy + 23 + float(i) * _FRI_PITCH), 17, 0, TAU, 32, BORDER, 1.5)
		else:
			draw_circle(Vector2(fx + 25, fy + 23 + float(i) * _FRI_PITCH), 17, Color(0.22, 0.20, 0.17))
		var _row_name := str(_rn0[i])
		var _row_state := ""
		if _fbook != null and _fbook.count() > 0 and i < _fbook.count():
			var _e: Dictionary = _fbook.list()[i]
			_row_name = String(_e.get("name", _e.get("id", "?")))
			_row_state = String(_e.get("state", ""))
		_ui_add("friend_name_%d" % i, "text", Rect2(fx + 50, fy + _fri_name_y + float(i) * _FRI_PITCH, 130, _font().get_height(17)), "", _row_name, 17, TEXT, 130.0)
		_ui_flush(_ui.size() - 1)
		var _in_party: bool = _party_members.has("friend%d" % (i + 1))
		var _hid: bool = bool(_hidden_friends.get("friend%d" % (i + 1), false))
		# ٣١-١٢ (main ٣:٥٦): «ادعُه» كانت بتطلع في خانة الحالة — دي حالة علاقة مش حضور.
		# الحالة بتتاخد من الحضور بس، ومفيش سيرفر حضور في اللعبة ⇒ «غير متصل» للكل. مش بنخترع أونلاين.
		var _presence: String = "offline"
		var _st_txt: String = "غير متصل"
		if _presence == "online":
			_st_txt = "أونلاين"
		elif _presence == "playing":
			_st_txt = "في اللعب"
		if not _CHAR_STATUS.has(_st_txt):
			if _diag: print("CHAR_STATUS_FAIL id=", _row_name, " status=", _st_txt)
			_st_txt = "غير متصل"
		_log_change("CHAR_ROW_%d" % (i + 1), "CHAR_ROW id=%d name=%s status=%s" % [i + 1, _row_name, _st_txt])
		var _st_col: Color = Color(0.55, 0.85, 0.55) if _st_txt == "أونلاين" else (Color(0.85, 0.78, 0.45) if _st_txt == "في اللعب" else Color(0.5, 0.5, 0.5))
		# ٣١-١٢: كان +36 بارتفاع ١٣ ⇒ ٤٩ جوه صندوق ٤٦، فكان بيتعدّى الصف ٣ px ويلمس «في الفريق».
		_ui_add("friend_status_%d" % i, "text", Rect2(fx + 50, fy + _fri_st_y + float(i) * _FRI_PITCH, 130, _font().get_height(12)), "", _st_txt, 12, _st_col, 130.0)
		_ui_flush(_ui.size() - 1)
	# ٢٩-١٢ (main ٩:٣٧): البانل مرسوم بس مفيش وراه حسابات — يتقفل بكلمة صريحة بدل ما يوهم.
	# ٣١-١٢: كان على ٣٣٤ ثابت — بقى محسوب من نفس متغيرات الصفوف مع ٨ px فاصل.
	var _party_y: float = fy + float(maxi(_fr - 1, 0)) * _FRI_PITCH + _fri_box_h + 4.0   # = آخر صندوق صف + ٤
	_ui_add("party_line", "text", Rect2(fx, _party_y, 200, _font().get_height(12)), "", "في الفريق: %d من %d" % [_party_members.size(), _cap], 12, Color(0.7, 0.65, 0.58), 200.0)
	_ui_flush(_ui.size() - 1)
	# ٣٠-١٢ (عيب ٢١): المتجر — الاسم والسعر من data/skins.json، والمملوك بيتعلّم.
	if _store_open:
		# ٣١-١٢ (قرار main): المتجر عمودين جوه 232..538 × 124..226 — العمود الواحد كان
		# بيركب على خانات الفريق (240..296) وعلى عمود الأوضاع (من 586).
		_txt(Vector2(232, 124), "المتجر — سكنات", 16, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 306)
		var owned_n := 0
		for si in mini(_skins.size(), 4):
			var sk: Dictionary = _skins[si]
			var nm := String(sk.get("name", "?"))
			var pr := int(sk.get("price", 0))
			var has_it := SaveSystem.owns(nm)
			if has_it:
				owned_n += 1
			var line := "%s · %d" % [nm, pr]
			if has_it:
				line = "%s · مملوك" % nm
			var _sx2: float = 232.0 + float(si % 2) * 158.0
			var _sy2: float = 142.0 + float(si / 2) * 50.0
			_txt(Vector2(_sx2, _sy2), line, 14, (Color(0.55, 0.85, 0.55) if has_it else TEXT), HORIZONTAL_ALIGNMENT_LEFT, 148)
		if _diag: print("STORE_DRAW items=", mini(_skins.size(), 4), " owned=", owned_n, " coins=", _coins)
	_log_change("FRIENDS_PANEL", "FRIENDS_PANEL state=live party=%s members=%d buttons=%d hidden_self=%d hidden_friends=%d held=%d" % [(_party_id if _party_id != "" else "-"), _party_members.size(), _friend_btns.size(), (1 if _hidden_self else 0), _hidden_count(), (Invites.held_count(_party_id, Time.get_ticks_msec()) if _party_id != "" else 0)])
	var _lb: float = fy + float(maxi(_fr - 1, 0)) * _FRI_PITCH
	if _id_input != null:
		var _pf: Font = _id_input.get_theme_font("font")
		var _pfs: int = _id_input.get_theme_font_size("font_size")
		if _diag: print("ID_INPUT_LIVE pos=", _id_input.position, " size=", _id_input.size, " fs=", _pfs, " font_h=", (_pf.get_height(_pfs) if _pf != null else -1.0), " gap_above_text=", (_id_input.size.y - (_pf.get_height(_pfs) if _pf != null else 0.0)) * 0.5, " top=", _id_input.position.y, " bottom=", _id_input.position.y + _id_input.size.y, " bar_bottom=76.0 gap_to_bar=", 76.0 - (_id_input.position.y + _id_input.size.y))
		_log_change("LOBBY_GEOM_FRIENDS", "LOBBY_GEOM_FRIENDS rows=%d pitch=%.0f last_row_y=%.1f box_h=%.1f box_bottom=%.1f | name_y=%.1f..%.1f status_y=%.1f..%.1f gap_name_status=%.1f | party_y=%.1f..%.1f gap_status_party=%.1f | hide_row_y=%.1f gap_party_hide=%.1f" % [
		_fr, _FRI_PITCH, _lb, _fri_box_h, _lb + _fri_box_h,
		_lb + _fri_name_y, _lb + _fri_name_y + _font().get_height(17),
		_lb + _fri_st_y, _lb + _fri_st_y + _font().get_height(12),
		_fri_st_y - (_fri_name_y + _font().get_height(17)),
		_party_y, _party_y + _font().get_height(12),
		_party_y - (_lb + _fri_st_y + _font().get_height(12)),
		_fri_hide_y, _fri_hide_y - (_party_y + _font().get_height(12))])
	_log_change("FRIENDS_ROWS", "FRIENDS rows=%d names_src=awlamy|roster faces_src=assets/ui/faces n=%d" % [_fr, _faces.size()])
	# مودات يمين — ٣ كروت بعنوان ووصف، الأرقام من data/zone_modes.json
	var mx := w - 258.0
	# ٣١-١٢: ٤ كروت + كارت التحديات لازم يدخلوا بين ١٣٤ و h−4 على أي ارتفاع.
	var _mpitch: float = clampf((h - 4.0 - 134.0 - 6.0 - 56.0) / 4.0, 40.0, 56.0)
	_txt(Vector2(mx, 124), "الأوضاع", 18, GOLD)
	var _nm: int = _cards.size()  # ٢٩-١٢ (main ٦:١٦): كل الكروت — الرابع كان ساقط
	for i in _nm:
		var cd: Dictionary = _cards[i]
		var cy2 := 134.0 + float(i) * _mpitch  # ٣١-١٢: البِتش محسوب من ارتفاع الكادر
		var r2 := Rect2(mx, cy2, 236, _mpitch - 6.0)
		_box(r2, Color(0.09, 0.08, 0.09, 0.9), 1)
		draw_rect(Rect2(mx, cy2, 4, _mpitch - 6.0), GOLD if i == _sel_card else BORDER, true)
		# ٢٩-١٢ (main ٦:٠٧): نصوص فيها أرقام لازم RIGHT بعرض صريح — وإلا بترجع لشمال نقطة الرسم.
		_txt(Vector2(mx + 12, cy2 + 18), str(cd.get("name", "")), 16, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 210)
		_txt(Vector2(mx + 12, cy2 + 34), str(cd.get("sub", "")), 12, Color(0.7, 0.65, 0.58), HORIZONTAL_ALIGNMENT_RIGHT, 210)
		# ٣٠-١٢ (main ١٠:٢٦): كارت الوضع كان بلا أيقونة — عنوان ونص بس. أيقونة هندسية
		# لكل وضع (مفيش أصل جديد): دايرة/مربع/مثلث/نجمة على ١٨ بكسل يسار الكارت.
		var _ic := Vector2(mx + 20, cy2 + (_mpitch - 6.0) * 0.5)
		var _icc := GOLD if i == _sel_card else Color(0.55, 0.52, 0.46)
		match i % 4:
			0:
				draw_circle(_ic, 7.0, _icc)
			1:
				draw_rect(Rect2(_ic - Vector2(6, 6), Vector2(12, 12)), _icc, true)
			2:
				draw_colored_polygon(PackedVector2Array([_ic + Vector2(0, -7), _ic + Vector2(7, 6), _ic + Vector2(-7, 6)]), _icc)
			_:
				draw_arc(_ic, 7.0, 0, TAU, 24, _icc, 2.5)
		_mode_icon_n += 1
	_log_period("MODE_ICONS", "MODE_ICONS drawn=%d of=%d" % [_mode_icon_n, _nm])
	_log_change("MODE_CARDS", "MODE_CARDS drawn=%d total=%d card0=%s pitch=%.1f h=%.1f card_last=%s bottom=%.1f" % [_nm, _cards.size(), Rect2(mx, 134.0, 236, _mpitch - 6.0), _mpitch, _mpitch - 6.0,
		Rect2(mx, 134.0 + float(maxi(_nm - 1, 0)) * _mpitch, 236, _mpitch - 6.0),
		134.0 + float(maxi(_nm - 1, 0)) * _mpitch + _mpitch - 6.0])
	# كارت التحديات — من zone_challenges.json + سطر RP من SaveSystem
	var _cy3 := 134.0 + 4.0 * _mpitch + 6.0
	var _chh2: float = clampf(h - 4.0 - _cy3, 56.0, 88.0)  # ٢٩-١٢ (main ٦:٤٧): الكارت بيتمدد لسطر RP
	var sr := Rect2(mx, _cy3, 236, _chh2)
	_box(sr, Color(0.09, 0.08, 0.09, 0.92), 1)
	draw_rect(Rect2(sr.position, Vector2(236, 4)), GOLD, true)
	_txt(Vector2(mx + 12, _cy3 + 16), "تحديات اليوم", 16, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 210)
	var _ch := _daily_challenges()
	var _rows: int = mini(_ch.size(), 2)  # ٢٩-١٢ (main ٦:٤١): صفين زي كادره
	for i in _rows:
		var it: Dictionary = _ch[i]
		var ry := _cy3 + 34.0 + float(i) * 14.0
		_txt(Vector2(mx + 60, ry), str(it.get("text", "")), 12, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 158)
		_txt(Vector2(mx + 14, ry), "\u200F+" + _ar(str(it.get("coins", 0))), 12, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 40)
	# سطر RP — كان في كادره، رجع. الرقمين من SaveSystem.
	# ٢٩-١٢ (main ٦:٤٧): سطر RP جوه الكارت بـ٨ بكسل من الحرف السفلي — مش ملزوق فيه.
	var _rp_y: float = _cy3 + _chh2 - 4.0 - _font().get_height(12)   # ٣١-١٢: ارتفاع الحروف ١٩ مش ٨
	_txt(Vector2(mx + 12, _rp_y), "RP " + _ar(str(_rp)) + " / " + _ar(str(_rp_next)), 12, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 198)
	_log_change("LOBBY_GEOM_CHAL", "LOBBY_GEOM chal_card=%s bottom=%.1f rp_y=%.1f gap_to_bottom=%.1f" % [sr, _cy3 + _chh2, _rp_y, (_cy3 + _chh2) - _rp_y])
	_log_change("CHALLENGE_CARD", "CHALLENGE_CARD rows=%d rp=%d rp_next=%d box=%s gold=%s gap_from_last_mode=%.1f" % [_rows, _rp, _rp_next, sr, Rect2(sr.position, Vector2(236, 4)),
		sr.position.y - (134.0 + float(maxi(_nm - 1, 0)) * _mpitch + _mpitch - 6.0)])
	# أربع خانات فريق فاضية زي كادره
	var sq_y := h - 104.0
	var _bl2 := 222.0
	var _bh2 := w - 258.0
	var _band2: float = maxf(_bh2 - _bl2 - 8.0, 120.0)
	var _sg2 := 8.0
	var _sw2: float = clampf((_band2 - 3.0 * _sg2) / 4.0, 40.0, 82.0)
	var _tot2 := 4.0 * _sw2 + 3.0 * _sg2
	var sq_x := (_bl2 + _bh2) * 0.5 - _tot2 * 0.5
	for i in 4:
		var r3 := Rect2(sq_x + float(i) * (_sw2 + _sg2), sq_y, _sw2, 44)
		_box(r3, Color(0.10, 0.09, 0.10, 0.9), 1)
		draw_circle(r3.position + Vector2(_sw2 * 0.5, 16), 11, Color(0.20, 0.18, 0.15))
		# ٢٩-١٢ (main ٦:٢٨): اسم اللاعب من الروستر + رقمه الصغير — زي كادر تليفونه (مش «خانة ١»).
		var _rs: Array = _roster_names()  # ٢٩-١٢ (main ٦:٤١): الخانات بأسماء الروستر زي كادره
		var _sn: String = str(_rs[i]) if i < _rs.size() else ""
		_txt(r3.position + Vector2(4, 24), _sn, 13, TEXT, HORIZONTAL_ALIGNMENT_CENTER, _sw2 - 8.0)
		_txt(r3.position + Vector2(4, 38), _ar(str(i + 1)), 10, Color(0.6, 0.56, 0.5), HORIZONTAL_ALIGNMENT_CENTER, _sw2 - 8.0)
	# ٣١-١٢: على كانفس ضيق (١٩٢٠×١٠٨٠ ⇒ w=693) زرار ٣٠٠ كان بيمتد لـ196.7 ويلمس صف أزرار الأصحاب (لـ220).
	var bw: float = minf(300.0, maxf(w - 460.0, 200.0))
	var br := Rect2(w * 0.5 - bw * 0.5, h - 50, bw, 48)   # ٣١-١٢: ١٠ px فاصل عن آخر خانة فريق
	_log_change("LOBBY_GEOM_SLOTS", "LOBBY_GEOM slots_y=%.1f slots_bottom=%.1f slots_x=%.1f..%.1f start_btn=%s gap=%.1f" % [sq_y, sq_y + 44.0, sq_x, sq_x + _tot2, br, br.position.y - (sq_y + 44.0)])
	draw_rect(br, FIRE, true)
	draw_rect(br, GOLD, false, 2.0)
	_txt(Vector2(w * 0.5, h - 22), "ابدأ اللعب", 24, Color(1, 0.96, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	# ٢٩-١٢ (main ٦:٤٧): إصدار واحد من مصدر واحد — ثابت menu.gd (GAME_VERSION) مش رقم مكتوب بالإيد.
	var _ver: String = str((load("res://scripts/menu.gd") as Script).get_script_constant_map().get("GAME_VERSION", "?"))
	_txt(Vector2(14, h - 6), "v" + _ver + " · HPI · HONDA", 10, Color(0.55, 0.52, 0.46), HORIZONTAL_ALIGNMENT_LEFT)
	_log_change("VERSION", "VERSION src=menu.gd GAME_VERSION value=%s" % _ver)
	_draw_n += 1
	var _dms := float(Time.get_ticks_usec() - _dt0) / 1000.0
	_draw_acc += _dms
	if Time.get_ticks_msec() - _draw_rep_ms >= 2000:
		print("LOBBY_DRAW calls=", _draw_n, " last_ms=", snappedf(_dms, 0.01), " avg_ms=", snappedf(_draw_acc / float(maxi(1, _draw_n)), 0.01), " gate_ms=1500")
		_draw_n = 0
		_draw_acc = 0.0
		_draw_rep_ms = Time.get_ticks_msec()


var _btn_menu: Button = null
var _settings_layer: CanvasLayer = null


func _on_menu() -> void:
	# ٢٩-١٢: نفس زرار ☰ اللي في menu.gd — بيفتح settings_panel فوق اللعبة.
	if _settings_layer != null and is_instance_valid(_settings_layer):
		_settings_layer.visible = not _settings_layer.visible
		print("SETTINGS_OPEN ok=true toggled=", _settings_layer.visible)
		return
	_settings_layer = CanvasLayer.new()
	_settings_layer.layer = 60
	add_child(_settings_layer)
	var sp = load("res://scripts/settings_panel.gd").new()
	_settings_layer.add_child(sp)
	print("SETTINGS_OPEN ok=", sp != null, " layer=", _settings_layer.layer)


func _maps_count() -> int:
	var f := FileAccess.open("res://data/zones.json", FileAccess.READ)
	if f == null:
		return 0
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return 0
	var z = d.get("zones", [])
	return z.size() if typeof(z) == TYPE_ARRAY else 0


func _menutest() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_on_menu()
	print("MENUTEST pressed_menu_btn=", _btn_menu != null)


var _ch_cache: Array = []
var _ch_loaded := false

func _daily_challenges() -> Array:
	# ٣١-١٢ (main ٥:٣٠): الدالة دي كانت بتتندَه من _draw كل فريم — قراءة ملف + JSON parse
	# + سطر لوج ٦٠ مرة في الثانية. الملف ثابت فالكاش مرة واحدة. ده كان سبب جزء من اللوج.
	if _ch_loaded:
		return _ch_cache
	_ch_loaded = true
	# ٢٩-١٢: مصدر واحد — data/zone_challenges.json. مفيش أرقام مكتوبة في الكود.
	var f := FileAccess.open("res://data/zone_challenges.json", FileAccess.READ)
	if f == null:
		print("CHALLENGE_CARDS n=0 reason=no_file")
		return []
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		print("CHALLENGE_CARDS n=0 reason=bad_json")
		return []
	var daily: Dictionary = d.get("daily", {})
	var pool: Array = daily.get("pool", [])
	var cnt: int = int(daily.get("count", 3))
	var coins: int = int(daily.get("coins", 0))
	var out: Array = []
	for i in mini(cnt, pool.size()):
		var it: Dictionary = pool[i]
		out.append({"text": str(it.get("text", "")), "coins": coins})
	print("CHALLENGE_CARDS n=", out.size(), " pool=", pool.size(), " coins=", coins, " src=zone_challenges.json cached=1")
	_ch_cache = out
	return _ch_cache
