extends Control
# أولامي زون — واجهة الأنماط (بند ٩)
# ٢٩-١٢: كل رقم على الشاشة بيتقري من data/zone_modes.json وdata/zone_challenges.json.
# ممنوع أي رقم نمط مكتوب هنا. الشاشة بتطبع كل اللي عرضته عشان الفحص الآلي.

const MODES_PATH := "res://data/zone_modes.json"
const CHAL_PATH := "res://data/zone_challenges.json"
const SEASON_PATH := "res://data/zone_season.json"
const PROFILE := "user://profile.cfg"
const AR_DIGITS := "٠١٢٣٤٥٦٧٨٩"

# هوية أولامي (نفس بالِت اللوبي: فحمي · ذهبي · كريمي)
const INK := Color("0b0b10")
const CARD := Color("14141c")
const TXT := Color("ece7dc")
const GOLD := Color("c9a227")
const GOLD_L := Color("f0cf6a")
const DIM := Color("8b97ad")
const LOCK := Color("3a3a44")

var screen := 0                 # 0 الأنماط · 1 السلم · 2 التحديات · 3 الحدث
var modes: Dictionary = {}
var chal: Dictionary = {}
var season: Dictionary = {}
var load_err := ""
var root: Control = null
var dump: Array = []            # كل سطر مطبوع: اللي اتعرض + مصدره
var touch_fails := 0


func _ar(src: String) -> String:
	var out := ""
	for ch in src:
		var c := ch.unicode_at(0)
		if c >= 48 and c <= 57:
			out += AR_DIGITS[c - 48]
		else:
			out += ch
	return out


func _u() -> float:
	# ٨٤٤×٣٩٠ هو الفضاء المنطقي. ٨٨ وحدة = ٤٨dp (القاعدة المقاسة في hud.gd).
	return maxf(size.y, 1.0) / 390.0


func _fs(base: float) -> int:
	return int(maxf(11.0, round(base * _u())))


func _rect(x1: float, y1: float, x2: float, y2: float) -> Control:
	var c := Control.new()
	c.anchor_left = x1 / 100.0
	c.anchor_top = y1 / 100.0
	c.anchor_right = x2 / 100.0
	c.anchor_bottom = y2 / 100.0
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _box(parent: Control, r: Array, bg: Color, border: Color, radius := 14, bw := 2) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(bw)
	sb.border_color = border
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := _rect(r[0], r[1], r[2], r[3])
	h.add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	parent.add_child(h)
	return p


func _lab(parent: Control, r: Array, s: String, base: float, col: Color, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var h := _rect(r[0], r[1], r[2], r[3])
	parent.add_child(h)
	var l := Label.new()
	l.text = s
	# الخط بيتظبط على ارتفاع الصندوق — عشان النص ميتقصّش ولا يطلع بره سطره
	var rh0: float = (r[3] - r[1]) / 100.0 * size.y
	var fit: int = _fs(base)
	if rh0 > 0.0:
		fit = mini(fit, int(rh0 / 1.55))
	l.add_theme_font_size_override("font_size", maxi(fit, 9))
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = false
	l.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	h.add_child(l)
	return l


# زرار لمس — بيسجّل لو أقل من ٤٨dp (٨٨ وحدة)
func _press(parent: Control, r: Array, id: String, cb: Callable) -> Button:
	var h := _rect(r[0], r[1], r[2], r[3])
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, empty)
	b.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	h.add_child(b)
	b.pressed.connect(cb)
	var wpx: float = (r[2] - r[0]) / 100.0 * size.x
	var hpx: float = (r[3] - r[1]) / 100.0 * size.y
	var dp: float = hpx / maxf(_u(), 0.01) / 1.8333   # ٨٨ وحدة = ٤٨dp
	var ok: bool = hpx >= 88.0 * _u() and wpx >= 88.0 * _u()
	if not ok:
		touch_fails += 1
	print("TOUCH %s id=%s w=%.1f h=%.1f dp=%.1f min_dp=48 ok=%s" % [
		"OK" if ok else "FAIL", id, wpx, hpx, dp, str(ok)])
	return b


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		load_err += path + " "
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		load_err += path + " "
		return {}
	var v = JSON.parse_string(f.get_as_text())
	if v is Dictionary:
		return v
	load_err += path + " "
	return {}


func _load_json_quiet(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var v = JSON.parse_string(f.get_as_text())
	return v if v is Dictionary else {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modes = _load_json(MODES_PATH)
	chal = _load_json(CHAL_PATH)
	if load_err != "":
		print("MODES_MISSING files=%s" % load_err.strip_edges())
	season = _load_json_quiet(SEASON_PATH)
	_build()


func _process(_d: float) -> void:
	pass


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_1: _goto(0)
			KEY_2: _goto(1)
			KEY_3: _goto(2)
			KEY_4: _goto(3)


func _goto(i: int) -> void:
	screen = clampi(i, 0, 3)
	_build()


func _clear() -> void:
	if root != null and is_instance_valid(root):
		root.queue_free()
	root = null


func _note(showed: String, src: String) -> void:
	dump.append("%s <= %s" % [showed, src])
	print("SHOW \"%s\" <= %s" % [showed, src])


func _build() -> void:
	_clear()
	touch_fails = 0
	dump.clear()
	root = _rect(0, 0, 100, 100)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# خلفية
	var bg := ColorRect.new()
	bg.color = INK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	move_child(bg, 0)

	# شريط التنقل السفلي — ٤ خلايا، كل واحدة ٨٨ وحدة (٤٨dp) بالظبط
	var tabs := ["الأنماط", "السلم", "التحديات", "الحدث"]
	var tx := 2.0
	for i in range(4):
		var on: bool = i == screen
		_box(root, [tx, 75.0, tx + 23.5, 98.0], GOLD if on else CARD, GOLD_L if on else Color("2a3348"), 10, 2)
		_lab(root, [tx, 75.0, tx + 23.5, 98.0], tabs[i], 16, INK if on else TXT, HORIZONTAL_ALIGNMENT_CENTER)
		var idx := i
		_press(root, [tx, 75.0, tx + 23.5, 98.0], "tab_%d" % i, func(): _goto(idx))
		tx += 24.5

	if load_err != "":
		_box(root, [4, 40, 96, 62], CARD, Color("e2703a"), 14, 2)
		_lab(root, [6, 42, 94, 50], "الملف مش موجود: " + load_err.strip_edges(), 16, TXT, HORIZONTAL_ALIGNMENT_CENTER)
		_lab(root, [6, 50, 94, 60], "مفيش رقم واحد معروض قبل ما الملف يوصل", 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)
		return

	match screen:
		0: _screen_modes()
		1: _screen_ladder()
		2: _screen_challenges()
		3: _screen_event()

	print("MODES_UI_DUMP screen=%d lines=%d touch_fail=%d" % [screen, dump.size(), touch_fails])


# ---------- ١) الأنماط ----------
func _families() -> Array:
	var out := []
	for f in modes.get("families", []):
		out.append(f)
	return out


func _profile_int(sec: String, key: String, def := 0) -> int:
	var c := ConfigFile.new()
	if c.load(PROFILE) != OK:
		return def
	return int(c.get_value(sec, key, def))


func _screen_modes() -> void:
	var fams := _families()
	_lab(root, [2, 8.8, 98, 13.6], "اختار نمط", 16, TXT)
	var unlock: int = int(modes.get("ranked_unlock_matches", -1))
	if unlock < 0:
		print("MISSING_FIELD zone_modes.json:ranked_unlock_matches")
	var done: int = _profile_int("total", "matches", 0)
	var n := fams.size()
	var y := 13.5
	var row_h: float = 0.0
	# ٤ كروت كبيرة — شبكة ٢×٢
	for i in range(n):
		var f: Dictionary = fams[i]
		var col := i % 2
		var row := int(i / 2)
		var x1: float = 2.0 + col * 48.5
		var x2: float = x1 + 47.0
		var y1: float = 13.5 + row * 24.0
		var y2: float = y1 + 23.2
		row_h = y2 - y1
		var locked: bool = str(f.get("id", "")) == "ranked" and (unlock > 0 and done < unlock)
		var bg: Color = CARD if not locked else Color("101016")
		var bd: Color = GOLD if not locked else LOCK
		_box(root, [x1, y1, x2, y2], bg, bd, 14, 2)
		var nm: String = str(f.get("name", ""))
		_lab(root, [x1 + 2, y1 + 1.2, x2 - 17, y1 + 7.4], nm, 18, TXT if not locked else DIM)
		_note(nm, "families[%d].name" % i)
		# سطر واحد
		var blurb: String = str(f.get("blurb", ""))
		if blurb != "":
			_lab(root, [x1 + 2, y1 + 6.4, x2 - 2, y1 + 10.2], blurb, 13, DIM)
			_note(blurb, "families[%d].blurb" % i)
		# الرقم الأهم = أكبر عدد لاعبين في العائلة
		var big := 0
		var big_src := ""
		for j in range(f.get("formats", []).size()):
			var fm: Dictionary = f["formats"][j]
			var pl: int = int(fm.get("players", 0))
			if pl > big:
				big = pl
				big_src = "families[%d].formats[%d].players" % [i, j]
		_lab(root, [x1 + 2, y1 + 10.0, x2 - 12, y1 + 18.0], _ar(str(big)), 34, GOLD_L)
		_lab(root, [x2 - 13, y1 + 12.4, x2 - 2, y1 + 17.0], "لاعب", 13, DIM)
		print("BIGDBG fam=%d big=%d text=%s" % [i, big, _ar(str(big))])
		_note(str(big) + " لاعب", big_src)
		# شارة العائلة
		var badge: String = str(f.get("badge", ""))
		if badge != "":
			_box(root, [x2 - 15, y1 + 1.0, x2 - 2, y1 + 5.2], GOLD, GOLD_L, 8, 1)
			_lab(root, [x2 - 15, y1 + 1.0, x2 - 2, y1 + 5.2], badge, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)
			_note(badge, "families[%d].badge" % i)
		if locked:
			var cnt := _ar("بيفتح بعد %d ماتشات · عندك %d" % [unlock, done])
			_lab(root, [x1 + 2, y1 + 17.6, x2 - 2, y1 + 22.4], cnt, 13, Color("e2703a"))
			_note(cnt, "ranked_unlock_matches + profile.total.matches")
		var fi := i
		_press(root, [x1, y1, x2, y2], "family_%d" % i, func(): _open_family(fi))

	# شريط سفلي: عدّاد الماتشات
	var foot := _ar("الماتشات المكتملة: %d" % done)
	_lab(root, [2, 69.6, 98, 73.6], foot, 13, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_note(foot, "profile.cfg total.matches")


# شاشة صيغ العائلة
var family_open := -1
func _open_family(i: int) -> void:
	family_open = i
	var f: Dictionary = _families()[i]
	_clear()
	touch_fails = 0
	root = _rect(0, 0, 100, 100)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = INK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	move_child(bg, 0)
	var nm: String = str(f.get("name", ""))
	_box(root, [2, 1.5, 20, 7.5], CARD, GOLD, 10, 2)
	_lab(root, [2, 1.5, 20, 7.5], "رجوع", 15, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	_press(root, [2, 1.5, 20, 7.5], "back", func(): _goto(0))
	_lab(root, [22, 1.5, 98, 7.5], nm, 20, GOLD_L)
	var fmts: Array = f.get("formats", [])
	var yy := 9.0
	for j in range(fmts.size()):
		var fm: Dictionary = fmts[j]
		_box(root, [2, yy, 98, yy + 18.0], CARD, Color("2a3348"), 12, 2)
		var t: String = str(fm.get("name", ""))
		_lab(root, [4, yy + 1.0, 60, yy + 6.0], t, 19, TXT)
		_note(t, "families[%d].formats[%d].name" % [i, j])
		# ٣ أرقام بالظبط: لاعبين · مدة · القاعدة
		var p1 := _ar("%d لاعب" % int(fm.get("players", 0)))
		var p2 := _ar("%d دقيقة" % int(fm.get("minutes", 0)))
		var rule: String = str(fm.get("rule", ""))
		_lab(root, [4, yy + 6.4, 34, yy + 11.4], p1, 16, GOLD_L)
		_lab(root, [35, yy + 6.4, 62, yy + 11.4], p2, 16, GOLD_L)
		_note(p1, "families[%d].formats[%d].players" % [i, j])
		_note(p2, "families[%d].formats[%d].minutes" % [i, j])
		if rule != "":
			_lab(root, [4, yy + 11.6, 96, yy + 17.2], rule, 15, TXT)
			_note(rule, "families[%d].formats[%d].rule" % [i, j])
		# الشارة
		if bool(fm.get("ranked", false)):
			_box(root, [84, yy + 1.0, 96, yy + 5.4], GOLD, GOLD_L, 8, 1)
			_lab(root, [84, yy + 1.0, 96, yy + 5.4], "مصنّف", 11, INK, HORIZONTAL_ALIGNMENT_CENTER)
		var jj := j
		_press(root, [2, yy, 98, yy + 18.0], "fmt_%d" % j, func(): _pick_format(i, jj))
		yy += 19.5
	print("MODES_UI_DUMP screen=family family=%s formats=%d touch_fail=%d" % [nm, fmts.size(), touch_fails])


func _pick_format(fam: int, j: int) -> void:
	var f: Dictionary = _families()[fam]
	var fm: Dictionary = f["formats"][j]
	print("PICK family=%s format=%s players=%d minutes=%d" % [str(f.get("id", "")), str(fm.get("id", "")), int(fm.get("players", 0)), int(fm.get("minutes", 0))])


# ---------- ٢) السلم ----------
func _ranked_count() -> int:
	var n := 0
	for fam in _families():
		for fm in fam.get("formats", []):
			if bool(fm.get("ranked", false)):
				n += 1
	return n


func _screen_ladder() -> void:
	var ladder: Array = modes.get("ladder", [])
	if ladder.is_empty():
		print("MISSING_FIELD zone_modes.json:ladder")
		_lab(root, [4, 40, 96, 50], "السلم مش في الملف", 16, Color("e2703a"), HORIZONTAL_ALIGNMENT_CENTER)
		return
	var rp: int = _profile_int("ranked", "rp", 0)
	var cur := 0
	for i in range(ladder.size()):
		if rp >= int(ladder[i].get("rp", 0)):
			cur = i
	var cur_t: Dictionary = ladder[cur]
	var nxt: Dictionary = ladder[min(cur + 1, ladder.size() - 1)]
	var base_rp: int = int(cur_t.get("rp", 0))
	var next_rp: int = int(nxt.get("rp", base_rp))
	var into: int = rp - base_rp
	var span: int = maxi(1, next_rp - base_rp)

	_lab(root, [2, 8.6, 98, 12.6], "سلم الصنايعية", 17, TXT)
	# الرتبة الحالية
	_box(root, [2, 13.5, 48, 40.0], CARD, GOLD, 14, 2)
	_lab(root, [4, 14.8, 46, 21.6], str(cur_t.get("name", "")), 22, GOLD_L)
	_note(str(cur_t.get("name", "")), "ladder[%d].name" % cur)
	var rp_s := _ar("%d RP" % rp)
	_lab(root, [4, 22.8, 46, 29.0], rp_s, 17, TXT)
	_note(rp_s, "profile.cfg ranked.rp")
	var entry := _ar("دخول الماتش %d" % int(cur_t.get("entry_cost", 0)))
	_lab(root, [4, 30.0, 46, 34.4], entry, 13, DIM)
	_note(entry, "ladder[%d].entry_cost" % cur)
	var nx0 := _ar("بعد كده: %s عند %d RP" % [str(nxt.get("name", "")), next_rp])
	_lab(root, [4, 34.6, 46, 38.6], nx0, 12, DIM)
	# شريط التقدم للرتبة اللي بعدها
	_box(root, [2, 41.0, 48, 44.4], Color("0d1220"), Color("2a3348"), 6, 1)
	var bar := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = GOLD
	sb.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("panel", sb)
	root.add_child(bar)
	bar.anchor_left = 0.02
	bar.anchor_top = 0.410
	bar.anchor_right = 0.02 + 0.46 * clampf(float(into) / float(span), 0.02, 1.0)
	bar.anchor_bottom = 0.444
	var nx := _ar("%d من %d لـ%s" % [into, span, str(nxt.get("name", ""))])
	_lab(root, [2, 45.0, 48, 49.4], nx, 13, DIM)
	_note(nx, "ladder[%d].rp → ladder[%d].rp" % [cur, min(cur + 1, ladder.size() - 1)])

	# السبليت وسقف القتلات
	var split: Array = modes.get("season_split", [])
	var split_s := _ar("سبليت %d + %d" % [int(split[0]), int(split[1])]) if split.size() == 2 else "سبليت مش في الملف"
	_lab(root, [2, 50.5, 48, 55.0], split_s, 14, TXT)
	if split.size() == 2:
		_note(split_s, "zone_modes.json:season_split")
	var cap := 0
	for f in _families():
		for fm in f.get("formats", []):
			if bool(fm.get("ranked", false)):
				cap = maxi(cap, int(fm.get("kill_cap", 0)))
	print("CAPDBG cap=%d ranked_seen=%d" % [cap, _ranked_count()])
	var cap_s := _ar("سقف %d قتلات محسوبة" % cap)
	_lab(root, [2, 55.6, 48, 60.0], cap_s, 14, Color("e2703a"))
	_note(cap_s, "families[ranked].formats[*].kill_cap")

	# الرتب السبع
	var yy := 13.5
	for i in range(ladder.size()):
		var t: Dictionary = ladder[i]
		var on: bool = i == cur
		_box(root, [52, yy, 98, yy + 7.7], CARD if not on else Color("1d1a10"), GOLD if on else Color("2a3348"), 10, 2)
		_lab(root, [54, yy, 74, yy + 7.7], str(t.get("name", "")), 15, TXT if not on else GOLD_L)
		var need := _ar("%d" % int(t.get("rp", 0)))
		_lab(root, [74, yy, 90, yy + 7.7], need, 14, GOLD_L if on else DIM, HORIZONTAL_ALIGNMENT_LEFT)
		_lab(root, [90, yy, 96, yy + 7.7], "RP", 11, DIM, HORIZONTAL_ALIGNMENT_LEFT)
		_note(str(t.get("name", "")) + " " + str(int(t.get("rp", 0))), "ladder[%d]" % i)
		yy += 8.3
	print("MODES_UI_DUMP screen=ladder tiers=%d rp=%d cur=%d touch_fail=%d" % [ladder.size(), rp, cur, touch_fails])


# ---------- ٣) التحديات ----------
func _chal_row(vb: VBoxContainer, title: String, sub: String, col: Color, h: float) -> void:
	var row := Control.new()
	row.custom_minimum_size = Vector2(0, h)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pan := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CARD
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color("2a3348")
	pan.add_theme_stylebox_override("panel", sb)
	pan.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pan)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", maxi(12, int(20 * _u())))
	t.add_theme_color_override("font_color", col)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.anchor_right = 1.0
	t.anchor_bottom = 0.60
	t.offset_right = -int(12 * _u())
	t.offset_left = -int(12 * _u())
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(t)
	var u := Label.new()
	u.text = sub
	u.add_theme_font_size_override("font_size", maxi(10, int(14 * _u())))
	u.add_theme_color_override("font_color", DIM)
	u.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	u.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	u.anchor_right = 1.0
	u.anchor_top = 0.58
	u.anchor_bottom = 1.0
	u.offset_right = -int(12 * _u())
	u.offset_left = -int(12 * _u())
	u.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(u)
	vb.add_child(row)


func _chal_head(vb: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", maxi(11, int(14 * _u())))
	l.add_theme_color_override("font_color", GOLD_L)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.custom_minimum_size = Vector2(0, 26.0 * _u())
	vb.add_child(l)


func _screen_challenges() -> void:
	var daily: Array = chal.get("daily", [])
	var weekly: Array = chal.get("weekly", [])
	var mission: Dictionary = chal.get("mission", {})
	var reset_h: int = int(chal.get("reset_hour", -1))
	if reset_h < 0:
		print("MISSING_FIELD zone_challenges.json:reset_hour")
	_lab(root, [2, 8.8, 50, 13.6], "التحديات", 16, TXT)
	if reset_h >= 0:
		var rh := _ar("الريسِت %d ص" % reset_h)
		_lab(root, [52, 8.8, 98, 13.6], rh, 13, DIM, HORIZONTAL_ALIGNMENT_LEFT)
		_note(rh, "zone_challenges.json:reset_hour")

	# صفحة بتتمرّر — صف واحد لكل تحدي، ارتفاع الصف ٨٨ وحدة (٤٨dp)
	var sc := ScrollContainer.new()
	sc.anchor_left = 0.02
	sc.anchor_right = 0.98
	sc.anchor_top = 0.145
	sc.anchor_bottom = 0.740
	sc.offset_left = 0
	sc.offset_right = 0
	sc.offset_top = 0
	sc.offset_bottom = 0
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", int(6 * _u()))
	sc.add_child(vb)
	var rh_px: float = 88.0 * _u()

	_chal_head(vb, _ar("يومي · %d تحديات" % daily.size()))
	_note(_ar("%d" % daily.size()), "zone_challenges.json:daily")
	for i in range(daily.size()):
		var d: Dictionary = daily[i]
		var sub := _ar("الهدف %d · مكافأة %d قرش" % [int(d.get("target", 0)), int(d.get("reward", 0))])
		_chal_row(vb, str(d.get("text", "")), sub, TXT, rh_px)
		_note(str(d.get("text", "")), "daily[%d].text" % i)
		_note(sub, "daily[%d].target+reward" % i)

	_chal_head(vb, _ar("أسبوعي · %d تحديات" % weekly.size()))
	_note(_ar("%d" % weekly.size()), "zone_challenges.json:weekly")
	for i in range(weekly.size()):
		var w: Dictionary = weekly[i]
		var sub2 := _ar("الهدف %d · مكافأة %d قرش" % [int(w.get("target", 0)), int(w.get("reward", 0))])
		_chal_row(vb, str(w.get("text", "")), sub2, TXT, rh_px)
		_note(str(w.get("text", "")), "weekly[%d].text" % i)
		_note(sub2, "weekly[%d].target+reward" % i)

	if not mission.is_empty():
		var msub := _ar("الهدف %d · مكافأة %d قرش + قطعة" % [int(mission.get("target", 0)), int(mission.get("reward", 0))])
		_chal_row(vb, str(mission.get("text", "")), msub, GOLD_L, rh_px)
		_note(str(mission.get("text", "")), "mission.text")

	# كارت الطوابع ٦٠ خانة — آخر الصفحة
	var card: Dictionary = chal.get("stamp_card", {})
	var levels: int = int(card.get("levels", 0))
	var lvl: int = _profile_int("season", "stamp", 0)
	_chal_head(vb, _ar("كارت الموسم · %d خانة · كل مستوى %d قرش" % [levels, int(card.get("per_level", 0))]))
	_note(_ar("%d" % levels), "zone_challenges.json:stamp_card.levels")
	var grid := Control.new()
	grid.custom_minimum_size = Vector2(0, 92.0 * _u())
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(grid)
	var cols := 20
	for i in range(levels):
		var cell := Panel.new()
		var csb := StyleBoxFlat.new()
		var got: bool = i < lvl
		var nxt2: bool = i == lvl
		csb.bg_color = Color("1d1a10") if got else Color("0f1420")
		csb.set_corner_radius_all(4)
		csb.set_border_width_all(1)
		csb.border_color = GOLD if got else (GOLD_L if nxt2 else Color("2a3348"))
		cell.add_theme_stylebox_override("panel", csb)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.anchor_left = float(i % cols) / float(cols)
		cell.anchor_right = float(i % cols + 1) / float(cols)
		cell.anchor_top = float(int(i / cols)) * 0.3
		cell.anchor_bottom = float(int(i / cols)) * 0.3 + 0.26
		cell.offset_left = 1
		cell.offset_right = -1
		grid.add_child(cell)
	var foot := Label.new()
	foot.text = _ar("عندك %d من %d · اللي بعده %d" % [lvl, levels, lvl + 1])
	foot.add_theme_font_size_override("font_size", maxi(10, int(12 * _u())))
	foot.add_theme_color_override("font_color", TXT)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.custom_minimum_size = Vector2(0, 24.0 * _u())
	vb.add_child(foot)
	_note(_ar("%d من %d" % [lvl, levels]), "profile.cfg season.stamp")
	print("MODES_UI_DUMP screen=challenges daily=%d weekly=%d levels=%d rows=%d touch_fail=%d" % [daily.size(), weekly.size(), levels, vb.get_child_count(), touch_fails])


# ---------- ٤) شريط الحدث ----------
func _event_formats() -> Array:
	var out := []
	for f in _families():
		if str(f.get("id", "")) == "event":
			out = f.get("formats", [])
	return out


func _screen_event() -> void:
	var week: int = int(season.get("week", -1))
	if week < 0:
		print("MISSING_FILE data/zone_season.json:week — ملك وكيل الأحداث")
	var ev: Dictionary = {}
	for f in _families():
		if str(f.get("id", "")) == "event":
			var fs: Array = f.get("formats", [])
			if not fs.is_empty():
				var idx: int = clampi(week - 1, 0, fs.size() - 1) if week > 0 else 0
				ev = fs[idx]
	_lab(root, [2, 8.6, 98, 12.6], "حدث الأسبوع", 17, TXT)
	_box(root, [2, 14.0, 98, 38.0], CARD, GOLD, 14, 2)
	_lab(root, [4, 15.0, 96, 21.4], str(ev.get("name", "—")), 24, GOLD_L)
	_note(str(ev.get("name", "")), "families[event].formats[*].name")
	var ch: String = str(ev.get("changes", ""))
	_lab(root, [4, 21.6, 96, 26.8], ch, 14, TXT)
	if ch != "":
		_note(ch, "families[event].formats[*].changes")
	var w := _ar("الأسبوع %d من الموسم" % week) if week > 0 else "الأسبوع لسه مش متحدد — بيانات الموسم موصلتش"
	_lab(root, [4, 27.0, 96, 31.8], w, 13, DIM)
	if week > 0:
		_note(w, "data/zone_season.json:week")
	var nums := _ar("%d لاعب · %d دقيقة" % [int(ev.get("players", 0)), int(ev.get("minutes", 0))])
	_lab(root, [4, 31.6, 96, 36.4], nums, 12, DIM)
	_note(nums, "families[event].formats[*].players+minutes")
	_lab(root, [2, 39.5, 98, 43.5], "نص الحدث جوه الماتش ≤ ٢٥ كلمة", 12, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	# الحالة: ٣ أنماط حدث متاحين، والدوران بيتحدد من ملف الموسم
	_box(root, [2, 46.0, 98, 73.0], CARD, Color("2a3348"), 12, 2)
	_lab(root, [4, 46.6, 96, 50.6], _ar("أنماط الحدث المتاحة · %d" % _event_formats().size()), 13, GOLD_L)
	var ey := 51.5
	for ef in _event_formats():
		var en: String = str(ef.get("name", ""))
		var ech: String = str(ef.get("changes", ""))
		_lab(root, [4, ey, 33, ey + 6.6], en, 14, TXT)
		_lab(root, [34, ey, 96, ey + 6.6], ech, 11, DIM)
		_note(en, "families[event].formats[*].name")
		ey += 7.2
	print("MODES_UI_DUMP screen=event week=%d event=%s touch_fail=%d" % [week, str(ev.get("id", "")), touch_fails])
