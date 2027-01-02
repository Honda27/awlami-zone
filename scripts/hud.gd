extends Control
# ٢٩-١٢: الشاشة القديمة (نص مرسوم + زرين مرسومين) — _unused. الباقي results_screen.
const SHOW_END_PANEL := false
const RunLog = preload("res://scripts/run_log.gd")

const SHOW_SQUAD_PANEL := true  # ٣٠-١٢: الفرق بقت شغالة فالبانل بيتفعّل

# 22-12: معامل تحجيم الـHUD كله (٣.٣٪ → ٥٪ من ارتفاع الشاشة زي PUBG)
# 23-12 (قرار main 5:16): المقياس بقى محسوب من ارتفاع الشاشة الفعلي، مش رقم ثابت.
# المرجع 390 ارتفاع — اللي الـHUD اتظبط عليه.
const HUD_REF_H := 720.0
const HUD_SCALE_BASE := 1.5
# 23-12 (main ٩:٥٤): المقياس الحقيقي = بكسلات الشاشة ÷ بكسلات الكانفس.
# على ٣٩٠×٨٤٤ الكانفس ٨٤٤×١٨٢٦ (stretch من project.godot) ⇒ ٠٫٤٦٢.
# أي فاصل أو هامش بيتحسب بالبكسل الحقيقي لازم يتقسم على الرقم ده.
# 25-12 (main، مقيس): الهامش لازم يبقى ٢٤ بكسل شاشة على الأقل في كل الاتجاهات،
# مش ٨ ولا ١٢ وحدة كانفس (اللي بتطلع ٦–١٢ بكسل على ٦٠٤×١٢٨٠).
# 26-12 (بوابة مهند): أي عنصر بيتخطى حدود الشاشة = البناء مرفوض. الدالة دي بتعدّ
# كل مستطيلات الـHUD وبتطلع نسبة اللي بره الشاشة — رقم من تشغيل، مش رأي.
func _safe_rect() -> Rect2:
	var vp := size
	var sa := Rect2(Vector2.ZERO, vp)
	# منطقة الأمان بتاعة الجهاز (نوتش/حواف) لو متاحة — على الديسك بترجع الشاشة كلها.
	if DisplayServer.has_method("get_display_safe_area"):
		var d := DisplayServer.get_display_safe_area()
		var ws := DisplayServer.window_get_size()
		if d.size.x > 0 and d.size.y > 0 and ws.x > 0 and ws.y > 0:
			var sx := float(ws.x) / maxf(vp.x, 1.0)
			var sy := float(ws.y) / maxf(vp.y, 1.0)
			sa = Rect2(Vector2(d.position.x / sx, d.position.y / sy), Vector2(d.size.x / sx, d.size.y / sy))
	return sa


var _bounds_t := -100.0
var _ha_printed := 0


func _bounds_report(dsize: Vector2) -> void:
	var lim := Rect2(Vector2.ZERO, dsize)
	var items: Array = [
		["info", _info_panel],
		["zone", _circle_rect],
		["ammo", _ammo_rect_cache],
		["hp", Rect2(_ammo_rect_cache.position.x + 22, _hp_bar_y(), minf(250.0, dsize.x * 0.52), 10)],
	]
	# 26-12 (main): بانر الرسالة كان بيتحسب ومش بيتقاس — التراكب اللي اتشاف في الكادر
	# (النص الأصفر فوق بلوك «الدائرة بعد …») مكانش بيطلع رقم. بقى عنصر مقاس.
	if _msg_rect.size.y > 1.0:
		items.append(["msg", _msg_rect])
	if _squad_rect.size.y > 1.0:
		items.append(["squad", _squad_rect])
	var mm := get_tree().current_scene.find_child("ZoneMinimap", true, false) if get_tree() != null and get_tree().current_scene != null else null
	if mm != null:
		var v = mm.get("view")
		if v != null:
			items.append(["map", (v as Control).get_global_rect()])
			for b in (mm as Node).find_children("*", "Button", true, false):
				items.append(["mapbtn", (b as Control).get_global_rect()])
	var outside := 0
	for it in items:
		var r: Rect2 = it[1]
		if r.position.x < -0.5 or r.position.y < -0.5 or r.end.x > dsize.x + 0.5 or r.end.y > dsize.y + 0.5:
			outside += 1
			print("HUD_OUT ", it[0], " rect=(", snappedf(r.position.x, 0.1), ",", snappedf(r.position.y, 0.1), " ", snappedf(r.size.x, 0.1), "x", snappedf(r.size.y, 0.1), ") lim=", dsize)
	var pct := 0.0
	if items.size() > 0:
		pct = 100.0 * float(outside) / float(items.size())
	print("HUDBOUNDS vp=", dsize, " items=", items.size(), " outside=", outside, " pct=", snappedf(pct, 0.1))
	# 26-12 (main): out_of_bounds=0 مش كفاية — لازم صفر تراكب كمان.
	# قايمة استثناءات مسمّاة: الاحتواء الكامل (encloses) مسموح، التقاطع الجزئي لأ.
	var allowed_pairs := [["ammo", "hp"], ["map", "mapbtn"]]
	var ov := 0
	var allowed := 0
	for i in items.size():
		for j in range(i + 1, items.size()):
			var na: String = items[i][0]
			var nb: String = items[j][0]
			var ra: Rect2 = items[i][1]
			var rb: Rect2 = items[j][1]
			if ra.size.x <= 0.0 or ra.size.y <= 0.0 or rb.size.x <= 0.0 or rb.size.y <= 0.0:
				continue
			if not ra.intersects(rb):
				continue
			var ok_pair := false
			for ap in allowed_pairs:
				if (ap[0] == na and ap[1] == nb) or (ap[0] == nb and ap[1] == na):
					# مسموح بس لو واحد جوه التاني بالكامل — مش تقاطع جزئي
					if ra.encloses(rb) or rb.encloses(ra):
						ok_pair = true
					break
			if ok_pair:
				allowed += 1
			else:
				ov += 1
				print("HUDOVERLAP ", na, " x ", nb, " a=", ra, " b=", rb)
	print("HUDOVERLAP_TOTAL pairs=", ov, " allowed=", allowed)


func _mg() -> float:
	return 24.0 / maxf(_real_scale(), 0.01)


func _real_scale() -> float:
	var ws: Vector2i = get_window().size
	if size.x <= 1.0 or size.y <= 1.0:
		return 1.0
	return clampf(minf(float(ws.x) / size.x, float(ws.y) / size.y), 0.05, 1.0)

func _hs() -> float:
	# المشروع stretch=canvas_items + aspect=expand على أساس 1280x720، فالـControl size
	# في فضاء الكانفس (ارتفاعه 720 دايمًا) والعرض بيتغير مع نسبة الشاشة. الحساب من size.y
	# محسوب مش ثابت، وعمليًا بيدي 1.5 على أي جهاز — واللي بيتغير هو العرض.
	# 23-12 (main ١٢:١٨): الرسم كله كان بيتضرب في ١٫٧٦ عبر draw_set_transform،
	# والمستطيلات المحسوبة بـsize.x بقت في بكسل حقيقي ⇒ كل عنصر بيتضخم ١٫٧٦ مرة ويطلع بره الشاشة.
	# الحل من الجذر: مفيش تحجيم. الرسم في بكسل الكانفس مباشرة (والكانفس ٣٩٠×٨٤٤).
	return 1.0

var game
var touch = false
var message = ""
# 23-12 (main ١١:٤٧): مستطيلات أزرار شاشة النهاية — لمستخدم اللمس، ≥88×88 بكسل حقيقي
var _end_play_rect := Rect2()
# 24-12 (دمج دفعة ١): --hudmeasure — قياس كل نص مرسوم فعليًا وخروجه عن حدود الكانفس
var _squad: RefCounted = null
var _squad_rect := Rect2()
var _mtxt: Array = []
var _mdone := false
var _end_exit_rect := Rect2()
var message_left = 0.0
var hurt = 0.0
var hit = 0.0
var head_hit = false
var stick_finger = -1
const STICK_ANCHOR := Vector2(0.18, 0.80)
# ٢٩-١٢ (main ٣:٣٧): الجري أوتوماتيك لما الجويستيك يوصل الحرف
const SPRINT_ON := 0.92
const SPRINT_OFF := 0.70
const SPRINT_HOLD_S := 0.30
var _stick_full_t := 0.0
var _sprint_manual := false
var stick_origin = Vector2.ZERO
var stick_vec := Vector2.ZERO
var look_finger = -1
var held = {}
var feed: Array = []

const BUTTONS = [
	# الاسم، المكان من ركن يمين تحت، نص القطر، الكتابة
	# كل زرار ≥ ٤٤dp على الكادر الحقيقي ٨٤٤×٣٩٠ (كانفس ١٥٥٨×٧٢٠ · مقياس 0.542)
	# المسافات متظبطة بحيث أي زوج دواير يبقى بينهم فراغ ≥ ٧٨ كانفس، والتسمية جوه الدايرة.
	# 22-12 (قاعدة main ٥:٣٧): كل زرار مستطيله بالكامل جوه الربع السفلي يمين (x≥1015 كانفس) أو شمال (x≤543).
	# الأماكن دي محسوبة على كادر ١٥٥٨×٧٢٠ = مقياس ٠٫٥٤١٧ للشاشة ٨٤٤×٣٩٠.
	["fire", Vector2(-49, -112), 31.0, "نار"],
	["sprint", Vector2(-278, -80), 46.0, "جري"],
	["jump", Vector2(-192, -112), 31.0, "قفز"],
	["aim", Vector2(-49, -222), 31.0, "تصويب"],
	["crouch", Vector2(-100, -100), 48.0, "قرفصاء"],
	["prone", Vector2(-220, -100), 48.0, "انبطاح"],
	["reload", Vector2(-100, -220), 48.0, "تلقيم"],
	["switch", Vector2(-64, -250), 34.0, "تبديل"],
	["grenade", Vector2(-654, -220), 46.0, "قنبلة"],
	["heal", Vector2(-474, -100), 46.0, "علاج"],
	["pickup", Vector2(-220, -220), 48.0, "التقط"],
	["view", Vector2(-654, -330), 48.0, "كاميرا"],
	["more", Vector2(-192, -222), 31.0, "المزيد"],
	# 23-12 (قايمة هوندا — الإنعاش): زرار بيظهر بس وقت الانهيار، جوّه متناول الإبهام.
	["revive", Vector2(-49, -300), 46.0, "إنعاش"],
	["bag", Vector2(-278, -220), 40.0, "حقيبة"],
	# 23-12 (بند ٧٤): رجوع للوبي — بيظهر بس في شاشة النهاية
	["lobby", Vector2(-779, -700), 42.0, "الغرفة"],
]


func _ready():
	# 23-12: --bagshot بيفتح الحقيبة قبل الكادر (للتصوير بس).
	if OS.get_cmdline_user_args().has("--bagshot"):
		bag_open = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 24-12 (main ٥:١٤): في المتصفح على الموبايل is_touchscreen_available() بيرجع false
	# فالنص كان بيقول «اضغط مسافة» على موبايل. ضفنا has_feature("mobile").
	touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	# 23-12: أداة القياس كانت بتخدعنا — على الديسك is_touchscreen_available() = false
	# فالأزرار مش بتترسم خالص، والكادر يطلع من غير أزرار ونحكم غلط.
	if OS.get_cmdline_user_args().has("--hudshot") or OS.get_cmdline_user_args().has("--touch"):
		touch = true
	say("اضغط مسافة للهبوط من الطائرة" if not touch else "دوس زر «انزل» عشان تنزل من الطيارة")


func feed_add(text: String):
	feed.push_front({"t": text, "left": 6.0})
	while feed.size() > 4:
		feed.pop_back()


func say(text: String):
	message = text
	# 23-12 (main ١١:٥٠): الإشعار كان بيفضل ٣ ث — المطلوب ثانيتين.
	message_left = 2.0


func flash_hurt():
	hurt = 0.45


var hit_numbers: Array = []


# 22-12: رقم الضرر بيطلع من مكان الإصابة ويطير لفوق
func hit_number(dmg: float, head: bool, kill: bool):
	if game != null:
		game._f60_hits += 1
		if kill:
			game._f60_kills += 1
	if kill:
		Sfx.kill_confirm()
	hit_numbers.push_front({"v": dmg, "head": head, "kill": kill, "left": 1.1, "y": 0.0})
	while hit_numbers.size() > 6:
		hit_numbers.pop_back()


const FEEL_HM_VISIBLE_MS := 120
const FEEL_HM_FADE_MS := 40


func mark_hit(head: bool):
	# ٥) علامة الإصابة: ١٢٠ مللي ظاهرة + ٤٠ تلاشي، والظهور في نفس فريم الإصابة
	var _t_hit := Time.get_ticks_usec()
	Sfx.flat("gameplay/hit_head" if head else "gameplay/hit_marker")
	hit = float(FEEL_HM_VISIBLE_MS) / 1000.0
	head_hit = head
	if game != null and game.get("player") != null:
		game.player._feel_once("hitmarker", "FEEL_HITMARKER hitmarker_latency_ms=%d hitmarker_visible_ms=%d head=%s fade_ms=%d" % [
			int((Time.get_ticks_usec() - _t_hit) / 1000.0), FEEL_HM_VISIBLE_MS, str(head), FEEL_HM_FADE_MS])


func _measure_report() -> void:
	if _mdone or _mtxt.size() == 0:
		return
	_mdone = true
	var cw: float = size.x / _hs()
	var ch: float = size.y / _hs()
	# 27-12 (main): قياس على مقاس شاشة حقيقية — --hudsize=1080x2340.
	# الهيدلس بيفتح كانفس مربع، فبنعيد التمرير على مقاس الجهاز.
	var _tw := 0.0
	var _thh := 0.0
	for _a in OS.get_cmdline_user_args():
		if _a.begins_with("--hudsize="):
			var _p := _a.substr(10).split("x")
			if _p.size() == 2:
				_tw = float(_p[0])
				_thh = float(_p[1])
	var _sx: float = (_tw / cw) if (_tw > 0.0 and cw > 0.0) else 1.0
	var _sy: float = (_thh / ch) if (_thh > 0.0 and ch > 0.0) else _sx
	var bad: Array = []
	var worst_l := 1e9
	var worst_r := 0.0
	for e in _mtxt:
		var x0: float = e[2]
		var x1: float = e[3]
		worst_l = minf(worst_l, x0)
		worst_r = maxf(worst_r, x1)
		if x0 < -0.5 or x1 > cw + 0.5:
			bad.append(e)
	if worst_l > 1e8:
		worst_l = 0.0
	print("HUDMEASURE canvas_w=%.1f canvas_h=%.1f texts=%d out_of_bounds=%d min_x=%.1f max_x=%.1f" % [cw, ch, _mtxt.size(), bad.size(), worst_l, worst_r])
	# 27-12 (main): قياسات HUD بالأرقام — مواضع، مسافة أمان، حجم خط، ومنطقة التحكم.
	var _min_edge := 1e9
	var _min_fs := 1e9
	var _ctrl := 0
	for e in _mtxt:
		var _x0: float = e[2]
		var _x1: float = e[3]
		var _y0: float = e[4]
		var _y1: float = e[5]
		var _fs: float = e[1]
		_min_fs = minf(_min_fs, _fs)
		_min_edge = minf(_min_edge, minf(minf(_x0, _y0), minf(cw - _x1, ch - _y1)))
		# منطقة التحكم: الربع الأيمن السفلي (٣٥٪ عرض × ٣٥٪ ارتفاع من الركن)
		if _x1 > cw * 0.65 and _y1 > ch * 0.65:
			_ctrl += 1
	if _min_edge > 1e8:
		_min_edge = 0.0
	if _min_fs > 1e8:
		_min_fs = 0.0
	print("HUD_SAFE edge_px=%.1f target=24 canvas_w=%.1f scale=%.3f" % [_min_edge * _sx, cw * _sx, _sx])
	print("HUD_FONT min_px=%.1f canvas_w=%.1f target_px_at_1080=28" % [_min_fs * _sx, cw * _sx])
	print("HUD_HIT overlaps_control_zone=%d texts=%d" % [_ctrl, _mtxt.size()])
	for e in _mtxt:
		var _t := String(e[0])
		if _t.length() > 18:
			_t = _t.substr(0, 18)
		print("HUD_RECT name=", _t, " x0=%.1f y0=%.1f x1=%.1f y1=%.1f fs=%.1f" % [float(e[2]) * _sx, float(e[4]) * _sy, float(e[3]) * _sx, float(e[5]) * _sy, float(e[1]) * _sx])
	# 26-12 (بوابة مهند: صفر □): نعدّ كل حرف في كل نص، ولو مش موجود في الخط العربي
	# ولا في خط اللاتيني الاحتياطي يبقى □ محتمل — بنطبعه برقمه.
	var f_ar := _ar_font_get()
	var f_lat: Font = null
	if ResourceLoader.exists(LAT_FONT_PATH):
		f_lat = load(LAT_FONT_PATH)
	var tofu := 0
	var seen := {}
	var tofu_chars := ""
	for e in _mtxt:
		var t := String(e[0])
		for i in t.length():
			var cp := t.unicode_at(i)
			if cp < 33:
				continue
			# علامات اتجاه/تنسيق غير مرئية (LRM/RLM/LRI/PDI/ZWJ…) مش □ — بتتخطى
			if cp >= 0x200B and cp <= 0x200F:
				continue
			if cp >= 0x2066 and cp <= 0x2069:
				continue
			if f_ar != null and f_ar.has_char(cp):
				continue
			if f_lat != null and f_lat.has_char(cp):
				continue
			if not seen.has(cp):
				seen[cp] = true
				tofu += 1
				tofu_chars += char(cp)
				print("HUDTOFU code=", cp, " char=", char(cp), " ctx=", t.substr(0, 40))
	print("HUDTOFU_TOTAL missing_unique=", tofu, " chars=", tofu_chars, " texts=", _mtxt.size())
	for e in bad:
		print("HUDOOB txt=%s fs=%d x0=%.1f x1=%.1f w=%.1f" % [str(e[0]).substr(0, 40), int(e[1]), float(e[2]), float(e[3]), float(e[3]) - float(e[2])])
	_mtxt.clear()


var _fps_t := 0
var _wall_last_ms := 0
var _mt_t := 0
var _ticklog_next := 0
var _mt_last := 0
func _process(delta):
	# ٢٩-١٢ (main ٣:٣٧): الجري بيتفعّل لما الجويستيك يوصل ٠٫٩٢ لمدة ٠٫٣ ث، وبيرجع مشي تحت ٠٫٧
	if game != null and game.player != null and not _sprint_manual:
		var _sm: float = stick_vec.length()
		if stick_finger >= 0 and _sm >= SPRINT_ON:
			_stick_full_t += delta
			if _stick_full_t >= SPRINT_HOLD_S:
				game.player.want_sprint = true
		elif _sm < SPRINT_OFF:
			_stick_full_t = 0.0
			game.player.want_sprint = false
	# 27-12: مؤقتات الواجهة (رسالة/سجل قتل/أرقام إصابة) بالزمن الحقيقي مش زمن المحاكاة.
	var _now_wall := Time.get_ticks_msec()
	var wdt := 0.0
	if _wall_last_ms > 0:
		wdt = float(_now_wall - _wall_last_ms) / 1000.0
	_wall_last_ms = _now_wall
	# 26-12 (جهاز حقيقي): سطر أداء كل ثانية — الجهاز السحابي مش بيدي لوج، فده الدليل الوحيد.
	var _ft := Time.get_ticks_msec()
	if _ft - _fps_t >= 1000:
		_fps_t = _ft
		print("FPS=", Engine.get_frames_per_second(),
			" DRAW_CALLS=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" MEM_MB=", ("n/a" if _rss_mb() < 0 else str(_rss_mb())), " MEM_STATIC_MB_RAW=", int(OS.get_static_memory_usage() / 1048576.0),
			" NODES=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			" OBJ=", int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			" TEX_MB=", int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0),
			" MEMORY_STATIC_MB=", int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
			" STATIC_MB=", int(OS.get_static_memory_usage() / 1048576.0),
			" STATIC_PEAK_MB=", int(OS.get_static_memory_peak_usage() / 1048576.0),
			" MEMINFO=", str(OS.get_memory_info()),
			" RSS_MB=n/a",
			" MEM_STATIC_MB=", int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0))
	# ٢٦-١٢ (main ١٠:١٤): الجهاز بيموت بعد ~١٣ ث من بدء الماتش. السطر ده كل ثانية
	# جوّه الماتش — آخر سطر قبل الموت هو المشتبه.
	if get_tree() != null and get_tree().current_scene != null and _mt_t == 0:
		_mt_t = Time.get_ticks_msec()
	if _mt_t > 0 and _ft - _mt_last >= 1000:
		_mt_last = _ft
		RunLog.w("MATCH_TICK t=%d fps=%d" % [int((_ft - _mt_t) / 1000.0), Engine.get_frames_per_second()])
		print("MATCH_TICK t=", int((_ft - _mt_t) / 1000.0), " nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			" calls=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
			" rss_mb=n/a", " fps=", Engine.get_frames_per_second(),
			" ph=", Engine.get_physics_frames(), " ts=", Engine.time_scale, " ms=", Engine.max_physics_steps_per_frame)
	if get_tree() != null and get_tree().current_scene != null:
		var _tl_now := Time.get_ticks_msec()
		if _tl_now >= _ticklog_next:
			_ticklog_next = _tl_now + 250
			var _cs2 = get_tree().current_scene
			var _air2 := "-"
			var _pl2 = _cs2.get("player")
			if _pl2 != null and is_instance_valid(_pl2) and _pl2.get("air") != null:
				_air2 = String(_pl2.get("air"))
			var _alive2 := -1
			if _cs2.get("fighters") != null:
				var _n2 := 0
				for _f2 in _cs2.fighters:
					if _f2 != null and is_instance_valid(_f2) and not bool(_f2.get("dead")):
						_n2 += 1
				_alive2 = _n2
			var _loot2 := -1
			if _cs2.get("loot") != null:
				_loot2 = _cs2.loot.size()
			var _mt2 := -1.0
			if _cs2.get("match_time") != null:
				_mt2 = float(_cs2.get("match_time"))
			print("TICKLOG t=", snappedf(_mt2, 0.01), " air=", _air2, " alive=", _alive2, " loot=", _loot2, " objects=", int(Performance.get_monitor(Performance.OBJECT_COUNT)), " draws=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)), " vid_mb=", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576), " fps=", Engine.get_frames_per_second())
	if OS.get_cmdline_user_args().has("--hudbounds"):
		var _bnow := Time.get_ticks_msec() / 1000.0
		if _bnow - _bounds_t > 2.0:
			_bounds_t = _bnow
			_bounds_report(size)
		# 31-12 (owner): hud_audit() كانت مكتوبة ومحدش بيناديها — سطر HUD_BUTTONS
		# (أصغر زر · التداخل) مكانش بيتطبع أصلًا، وأي حد بيقيس كان بيطارد سطر مستحيل.
		if _ha_printed < 3:
			_ha_printed += 1
			hud_audit()
	if OS.get_cmdline_user_args().has("--hudmeasure") and _mtxt.size() > 30:
		_measure_report()
	# 23-12: وضع قياس — إشعار التقاط ثابت عشان الكادر يورّي حجمه ومكانه فعلًا
	if OS.get_cmdline_user_args().has("--hudmsg") and message_left <= 0.0:
		message = "شنطة أكبر — سعة ٦٠"
		message_left = 999.0
	# 22-12: تلميح «اضغط مسافة عشان تنزل» مالوش لازمة بعد ما ينزل
	if game != null and game.player != null and game.player.air != "plane":
		if message.begins_with("اضغط مسافة") or message.begins_with("دوس زر") or message.begins_with("اللاعب جاهز"):
			message_left = 0.0
	message_left -= wdt
	for e in feed:
		e["left"] -= wdt
	while feed.size() > 0 and feed[feed.size() - 1]["left"] <= 0.0:
		feed.pop_back()
	hurt = max(0.0, hurt - wdt)
	hit = max(0.0, hit - wdt)
	for n in hit_numbers:
		n["left"] -= wdt
		n["y"] += wdt * 46.0
	while hit_numbers.size() > 0 and hit_numbers[hit_numbers.size() - 1]["left"] <= 0.0:
		hit_numbers.pop_back()
	queue_redraw()


# 22-12 (طلب main ٥:٣٣): ١٢ زرار بيغطوا الشاشة. الظاهر ٤ + «المزيد»، والباقي جوه القايمة.
const PRIMARY_BTNS = ["fire", "aim", "jump", "more", "revive", "reload", "switch", "grenade", "sprint", "heal", "pickup"]
var more_open := false
# ٢٩-١٢ (main ٣:١٧): عجلة الأسلحة
var wheel_open := false
var wheel_rows: Array = []
var _circle_rect := Rect2()
var _hudmeas_done := false
var _msg_rect := Rect2()  # 26-12: مستطيل بانر الرسالة — بيتقاس في بوابة التراكب


func _btn_live(id: String, p) -> bool:
	if id == "lobby":
		return game.over
	# ٢٤-١٢: وقت الطيارة زر النزول لازم يبقى ظاهر دايمًا — ده البديل الوحيد للمسافة على الموبايل.
	if id == "jump" and p != null and p.air == "plane":
		return true
	if not more_open and not (id in PRIMARY_BTNS):
		return false
	if id == "pickup":
		return game.loot_in_reach(p.global_position) != null
	if id == "reload":
		return p.clips[p.weapon] < int(p.WEAPONS[p.weapon]["mag"])
	if id == "heal":
		return p.medkits > 0
	if id == "revive":
		# ٣٠-١٢ (عيب ١٩): الزرار بيظهر لما يكون فيه زميل منهار في المتناول وانت واقف —
		# مش لما تكون انت منهار (المنهار مايقدرش ينعش نفسه).
		if p.downed:
			return false
		return p.revive_candidate() != null
	return true


# 22-12: حجم أزرار اللمس من الإعدادات
func btn_r(b) -> float:
	return float(b[2]) * float(Settings.touch_scale)


# 23-12 (قرار main 5:16): الأزرار كانت بتتزاحم على أي كانفس أضيق من 1558.
# الإزاحات في BUTTONS مكتوبة لمساحة كانفس 1039x480 (1558x720 ÷ 1.5). على 1280x720
# المساحة بتبقى 853x480 فالأزرار بتتراكب وتخرج بره الشاشة. بنضغط الإزاحة الأفقية
# بنسبة العرض الحالي للمرجع، والقطر بيفضل زي ما هو (نسبة من الارتفاع).
const DESIGN_VW := 1039.0
func _hx() -> float:
	var vw: float = size.x / _hs()
	return clampf(vw / DESIGN_VW, 0.45, 1.75)


# 25-12 (main، عيب مقيس D-004): الأزرار كانت بتتراكب (١ على ٨٤٤/٩٠٠ و٣ على ٧٢٠/٦٤٠)
# لأن الحصر في الشاشة كان بيزحزح كل زرار لوحده من غير ما يشوف التاني. بقى فيه فصل
# حقيقي بين المراكز (٦ بكسل فاصل) قبل الحصر النهائي.
func _btn_resolved() -> Dictionary:
	var pl = game.player if game != null else null
	var live := []
	for b in BUTTONS:
		if _btn_live(String(b[0]), pl):
			live.append(b)
	var vp: Vector2 = size / _hs()
	var out := {}
	# ٢٩-١٢ (main ٣:٣٠): التوزيع بقى هندسي — التلاتة الثابتة في مكانهم، والباقي على
	# قوس واحد حول محور الإبهام. المسافة بين أي مركزين ≥ r1+r2+4، والمناطق المحجوزة
	# (الميني ماب · الصحة · الذخيرة · الجويستيك) ممنوعة على أي زرار.
	var zones := _zone_rects(vp)
	var placed_c: Array = []
	var placed_r: Array = []
	var by_id := {}
	for b in live:
		by_id[String(b[0])] = b
	# ترتيب الأولوية: الباقي بترتيب القوس
	var prio := ["fire", "aim", "jump", "reload", "heal", "pickup", "sprint", "crouch", "prone", "more", "revive", "switch", "grenade", "view", "bag", "lobby"]
	var pivot := Vector2(vp.x - 64.0, vp.y - 64.0)
	var radii := [160.0, 225.0, 290.0, 355.0, 420.0]
	var angles := [205.0, 232.0, 180.0, 258.0, 155.0, 285.0, 130.0, 310.0, 105.0, 335.0, 80.0, 355.0]
	for pid in prio:
		if not by_id.has(pid) or out.has(pid):
			continue
		var b = by_id[pid]
		var r: float = btn_r(b)
		var got := false
		# مكانه الأصلي الأول — لو نضيف بنسيبه
		var c0: Vector2 = _clamp_center(_btn_raw(b), r, vp)
		if not _slot_bad(c0, r, placed_c, placed_r, zones):
			out[pid] = c0
			placed_c.append(c0)
			placed_r.append(r)
			continue
		for rad in radii:
			for ang in angles:
				var a: float = deg_to_rad(float(ang))
				var c := pivot + Vector2(cos(a), sin(a)) * float(rad)
				c = _clamp_center(c, r, vp)
				if _slot_bad(c, r, placed_c, placed_r, zones):
					continue
				out[pid] = c
				placed_c.append(c)
				placed_r.append(r)
				got = true
				break
			if got:
				break
		if not got:
			# مفيش مكان على القوس: مسح شبكي على الشاشة كلها بنفس قواعد المسافة والمناطق
			var c2 = _free_spot(r, vp, placed_c, placed_r, zones)
			if c2 != null:
				out[pid] = c2
				placed_c.append(c2)
				placed_r.append(r)
	# ٢٩-١٢ (main ٣:٤٢): المستطيلات المحجوزة بتتكبر بعد ما الزرار اتحدد — فبنتحقق في الآخر
	# ٣٠-١٢ (build، قياس HUDDBG buttons overlaps=6): الحلقة القديمة كانت (أ) ٣ مرات بس
	# و(ب) بتستخدم btn_r(_b) بتاع الزرار الحالي لكل الزراير التانية في حساب المسافة،
	# فزرار كبير جنب زرار صغير كان بيعدّي والمسافة الحقيقية أقل من r1+r2+4.
	# وبعدها زرار مالوش مكان كان بيرجع لـ_btn_raw اللي ممكن يقع جوه منطقة محجوزة.
	# دلوقتي: ١٢ مرة، بنصف قطر كل زرار لنفسه، والزرار اللي مالوش مكان بيتساب للـfree_spot
	# الأخير بدل ما يرجع لـ_btn_raw.
	for _pass in 12:
		var _moved := false
		var _ids: Array = out.keys()
		for _id in _ids:
			var _b = null
			for _bb in live:
				if String(_bb[0]) == String(_id):
					_b = _bb
					break
			if _b == null:
				continue
			var _r: float = btn_r(_b)
			var _c: Vector2 = out[_id]
			var _rect := Rect2(_c - Vector2(_r, _r), Vector2(_r, _r) * 2.0)
			var _hit := false
			for _z in zones:
				if _rect.intersects(_z):
					_hit = true
					break
			if not _hit:
				# تداخل زوج: المسافة الحقيقية بين المركزين أقل من r1+r2+4
				for _o in out.keys():
					if String(_o) == String(_id):
						continue
					var _rb := 0.0
					for _bb2 in live:
						if String(_bb2[0]) == String(_o):
							_rb = btn_r(_bb2)
							break
					if _c.distance_to(out[_o]) < _r + _rb + 4.0:
						_hit = true
						break
			if not _hit:
				continue
			var _pc: Array = []
			var _pr: Array = []
			for _o in out.keys():
				if String(_o) == String(_id):
					continue
				_pc.append(out[_o])
				var _rb3 := 0.0
				for _bb3 in live:
					if String(_bb3[0]) == String(_o):
						_rb3 = btn_r(_bb3)
						break
				_pr.append(_rb3)
			var _nc = _free_spot(_r, vp, _pc, _pr, zones)
			if _nc != null:
				out[_id] = _nc
				_moved = true
		if not _moved:
			break
	# أي زرار حي لسه مالوش مكان — بنفس القواعد
	for b in live:
		var id := String(b[0])
		if out.has(id):
			continue
		var r: float = btn_r(b)
		var c4 = _free_spot(r, vp, placed_c, placed_r, zones)
		if c4 == null:
			c4 = _clamp_center(_btn_raw(b), r, vp)
			print("HUD_BTN_NOSPOT id=", id, " r=", snappedf(r, 0.1), " fell_back_to_raw")
		out[id] = c4
		placed_c.append(c4)
		placed_r.append(r)
	return out


## مناطق محجوزة: الميني ماب · شريط الصحة · شريط الذخيرة · منطقة الجويستيك الشمال
func _zone_rects(vp: Vector2) -> Array:
	# ٢٩-١٢ (main ٣:٤٢): المناطق بتتكبر ٨ وحدات — الزرار اللي بيلامس الحرف كان بيعدّي
	var z: Array = []
	z.append((_map_rect() as Rect2).grow(8.0))
	z.append(Rect2(Vector2(8.0, vp.y - 64.0), Vector2(vp.x * 0.45, 28.0)).grow(8.0))
	# ٣٠-١٢ (قياس HUD_OVERLAP ammo x sprint/switch/more): كان بيحجز `_ammo_rect()` —
	# لوحة ٤٥٠ عرض وy=257 — بينما الشريط المرسوم فعلًا هو `_ammo_rect_cache` بعرض
	# الشاشة كله وy=288..366. فالزرار اللي بيقع يمين الشريط (x>470) مكانش بيلاقي
	# منطقة محجوزة هناك وبيتحط جوه الشريط. بقى بيحجز الشريط بعرض الشاشة زي ما بيترسم.
	z.append(Rect2(Vector2(0.0, vp.y - 78.0), Vector2(vp.x, 78.0)).grow(8.0))
	z.append(Rect2(Vector2(0.0, vp.y * 0.55), Vector2(vp.x * 0.38, vp.y * 0.45)).grow(8.0))
	# ٣٠-١٢ (HUDGATE 844×390: info x grenade cov=70.7% · info x lobby cov=86.9%):
	# لوحة المعلومات وصندوق الدائرة مكانوش محجوزين خالص، فزرارين اتحطوا فوقهم
	# في أعلى الشمال. بقوا مناطق محجوزة زي الميني ماب والشريط.
	z.append((_info_panel as Rect2).grow(8.0))
	# ٣٠-١٢ (HUDGATE 844×390: hp x grenade cov=1.9% · الدايرة بتوصل y=200.4 والشريط بيبدأ 198):
	# شريط الصحة مكانش منطقة محجوزة، فزرار القنابل اتحط جنبه وخشّ فيه ٢٫٤px.
	# بقى محجوز بنفس المستطيل اللي البوابة بتقيسه (نفس x/y/العرض/الارتفاع) مكبّر ٨.
	z.append(Rect2(_ammo_rect().position.x + 22.0, _hp_bar_y(), 250.0, 30.0).grow(8.0))
	if _circle_rect.size.y > 0.0:
		z.append((_circle_rect as Rect2).grow(8.0))
	return z


## أول مكان حر على شبكة الشاشة — نفس قواعد المسافة والمناطق المحجوزة
func _free_spot(r: float, vp: Vector2, placed_c: Array, placed_r: Array, zones: Array):
	for gy in range(4, 48):
		for gx in range(1, 32):
			var c := _clamp_center(Vector2(vp.x * float(gx) / 32.0, vp.y * float(gy) / 48.0), r, vp)
			if not _slot_bad(c, r, placed_c, placed_r, zones):
				return c
	return null


func _clamp_center(c: Vector2, r: float, vp: Vector2) -> Vector2:
	# ٢٩-١٢ (main ٣:٣٤): حد أدنى ١٢ بكسل حقيقي من كل حرف — مش ١٠ وحدات كانفس
	var _ps: float = float(DisplayServer.window_get_size().y) / maxf(vp.y, 1.0)
	var margin: float = maxf(4.0, 14.0 / maxf(_ps, 0.01))
	c.x = clampf(c.x, r + margin, vp.x - r - margin)
	c.y = clampf(c.y, r + margin, vp.y - r - margin)
	return c


func _slot_bad(c: Vector2, r: float, placed_c: Array, placed_r: Array, zones: Array) -> bool:
	var rect := Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
	for z in zones:
		if rect.intersects(z):
			return true
	for i in placed_c.size():
		if c.distance_to(placed_c[i]) < r + float(placed_r[i]) + 4.0:
			return true
	return false


func btn_pos(b) -> Vector2:
	var _d := _btn_resolved()
	if _d.has(b[0]):
		return _d[b[0]]
	return _btn_raw(b)


func _btn_raw(b) -> Vector2:
	var off: Vector2 = (b[1] as Vector2) * float(Settings.touch_scale)
	off.x *= _hx()
	var c: Vector2 = (size / _hs()) + off
	# 23-12 (main ١:١١): «المزيد» كان مقصوص على حرف الشاشة الشمال. بنحصر المركز
	# جوه الشاشة بنص القطر + ٦ وحدات، فالدايرة كلها تفضل ظاهرة على أي عرض.
	# 23-12 (main ١٠:١٤): الدواير كانت بتتقص على حرف الشاشة على ٣٩٠ (هامش ٤ بكسل).
	# الهامش بقى ١٠ بكسل حقيقي (الفضاء ده = بكسل الشاشة) فالدواير كلها جوه الكادر.
	# 23-12 (main ١٠:١٤): الفضاء هنا = فضاء الكانفس (٨٤٤×١٨٢٦ على شاشة ٣٩٠×٨٤٤)،
	# فهامش ١٠ كان بيطلع ٤ بكسل حقيقي. الهامش بقى ٨ بكسل حقيقي على الأقل.
	# +٢ بكسل حقيقي عشان حلقة الدايرة بتترسم بره نصف القطر (كانت بتطلع ٧ بدل ٨)
	var r: float = btn_r(b) + maxf(10.0, 10.0 / maxf(_real_scale(), 0.01))
	var vp: Vector2 = size / _hs()
	c.x = clampf(c.x, r, vp.x - r)
	# 23-12 (main ١٠:١٤): الزر السفلي كان على ٢ بكسل من شريط الذخيرة. بنحصر آخر الزر
	# فوق الشريط بـ٨ بكسل حقيقي على الأقل.
	var _ammo_top: float = size.y - 92.0
	c.y = clampf(c.y, r, minf(vp.y - r, _ammo_top - r - 8.0 / maxf(_real_scale(), 0.01)))
	return c


func _button_at(pos: Vector2) -> String:
	var pl = game.player
	for b in BUTTONS:
		if not _btn_live(b[0], pl):
			continue
		if pos.distance_to(btn_pos(b)) <= btn_r(b):
			return b[0]
	return ""


func _input(event):
	if not touch:
		return
	var p = game.player
	if wheel_open:
		if event is InputEventScreenTouch and event.pressed:
			var wpos = make_input_local(event).position
			for row in wheel_rows:
				if (row["rect"] as Rect2).has_point(wpos):
					p.equip(String(row["kind"]))
					print("WEAPON_WHEEL items=", wheel_rows.size(), " selected=", row["kind"])
					wheel_open = false
					queue_redraw()
					return
			wheel_open = false
			queue_redraw()
		return
	if event is InputEventScreenTouch:
		var pos = make_input_local(event).position
		if event.pressed:
			if game.over:
				# 23-12 (main ١١:٤٧): الضغط بقى محصور في الزرارين — مفيش «دوس في أي حتة»
				if _end_play_rect.has_point(pos):
					game.restart()
					return
				if _end_exit_rect.has_point(pos):
					# خروج حقيقي من التطبيق بدل ما اللاعب يقفلها من برّه
					preload("res://scripts/bootlog.gd").q(get_tree(), "hud.gd:465")
					return
				if _button_at(pos) == "lobby":
					game.back_to_lobby()
					return
				return
			var b = _button_at(pos)
			if b == "more":
				more_open = not more_open
				return
			if b == "fire":
				p.want_fire = true
				held[event.index] = b
				if look_finger < 0:
					look_finger = event.index
			elif b == "sprint":
				p.want_sprint = true
				_sprint_manual = true
				held[event.index] = b
			elif b == "grenade":
				# 22-12: دوس مطوّل على القنبلة = تصويب، سيب = رمي
				p.action("grenade_aim")
				held[event.index] = "grenade"
			elif b == "switch":
				wheel_open = true
				print("WEAPON_WHEEL items=", p.clips.size(), " open=true current=", p.weapon)
				queue_redraw()
			elif b != "":
				p.action(b)
			elif pos.x < (size.x / _hs()) * 0.4:
				stick_finger = event.index
				# ٢٩-١٢ (main ٣:٣٤): الجويستيك ثابت تحت شمال في متناول الإبهام — مش مكان الصباع
				stick_origin = Vector2(size.x * STICK_ANCHOR.x, size.y * STICK_ANCHOR.y)
			else:
				look_finger = event.index
		else:
			if held.get(event.index, "") == "fire":
				p.want_fire = false
			if held.get(event.index, "") == "sprint":
				p.want_sprint = false
				_sprint_manual = false
			if held.get(event.index, "") == "grenade":
				p.action("grenade")
			held.erase(event.index)
			if event.index == stick_finger:
				stick_finger = -1
				stick_vec = Vector2.ZERO
				p.move_input = Vector2.ZERO
			if event.index == look_finger:
				look_finger = -1
	elif event is InputEventScreenDrag:
		if event.index == stick_finger:
			var pos = make_input_local(event).position
			var raw = pos - stick_origin
			var target = Vector2.ZERO if raw.length() < 7.0 else (raw / 80.0).limit_length(1.0)
			stick_vec = stick_vec.lerp(target, 0.5)
			p.move_input = stick_vec
		elif event.index == look_finger:
			p.look(event.relative * 1.6)


# 22-12 (عيب مقيس): Noto Sans Arabic بيرسم همزة «إ» طايرة فوق الألف فبتتقري حرف زيادة
# على ٢٨ بكسل. IBM Plex Sans Arabic Bold بيرسمها متصلة (اتقارن في font_cmp.png).
# الخط القديم موجود في fonts/ ومسيبه — الرجوع له تغيير سطر واحد.
const LAT_FONT_PATH := "res://shooter_hud/shooter_hud/fonts/kenney_future.ttf"
const AR_FONT_PATH = "res://fonts/IBMPlexSansArabic-Bold.ttf"
var _ar_font: Font = null


func _ar_font_get() -> Font:
	if _ar_font == null:
		_ar_font = load(AR_FONT_PATH)
		if _ar_font == null:
			_ar_font = ThemeDB.fallback_font
	return _ar_font


# رسم النص عبر TextParagraph عشان العربي يتشكّل ويتظبط من اليمين للشمال صح
func _ammo_rect() -> Rect2:
	# 23-12: ٤٥٠ وحدة × ١٫٧٦ = ٧٩٢ بكسل على شاشة ٣٩٠. بقى نسبة من العرض.
	# 23-12: كان size.y-112 ⇒ شريط الصحة تحته بيطلع بره الشاشة. بقى فوق بـ١٦٨ + منطقة آمنة ٤٨.
	# ٢٦-١٢ (شكوى مهند: تلات سطور HUD فوق بعض): لوحة الذخيرة كانت بتتحسب من تحت
	# بمسافة ثابتة ١٦٨ بغض النظر عن ارتفاع الشاشة، فبتقع فوق سجل القتل ولوحة الدائرة
	# على الشاشات القصيرة. بقت متناسبة مع الارتفاع ومحسوبة تحت آخر عنصر مرسوم.
	var _h: float = clampf(size.y * 0.20, 44.0, 96.0)
	var _y: float = size.y - clampf(size.y * 0.34, 88.0, 168.0)
	if _circle_rect.size.y > 0.0:
		_y = maxf(_y, _circle_rect.end.y + 6.0)
	_y = minf(_y, size.y - _h - 2.0)
	return Rect2(maxf(20.0, _mg()), _y, minf(450.0, size.x * 0.86), _h)


var _info_panel := Rect2(34, 16, 320, 52)
var _ammo_rect_cache := Rect2(20, 278, 450, 96)
func _info_rect() -> Rect2:
	# 23-12: ٣٢٠ وحدة × ١٫٧٦ = ٥٦٣ بكسل ⇒ البلوك كان خارج الشاشة من الشمال.
	return Rect2(_info_panel.position, Vector2(minf(_info_panel.size.x, size.x * 0.86), _info_panel.size.y))


func _hp_bar_y() -> float:
	# ٢٩-١٢ (main ٣:٤٠): الشريط كان بيدخل جوه دايرة الجويستيك (0.77×الارتفاع جوه الدايرة).
	# بقى فوق الجويستيك بفاصل ١٦ بكسل حقيقي على الأقل.
	var _ps: float = float(DisplayServer.window_get_size().y) / maxf(size.y, 1.0)
	var _stick_top: float = size.y * STICK_ANCHOR.y - 80.0
	# ١٦ بكسل فاصل من **حرف الشريط السفلي** مش من أعلاه
	var _y: float = _stick_top - (16.0 / maxf(_ps, 0.01)) - 18.0
	# ٣٠-١٢ (قياس HUD_OVERLAP circle x hp): الشريط كان جوه لوحة الدائرة —
	# circle=[(24,177) 277×64] (لحد 241) و bar=[(46,198) 250×18] (لحد 228) ⇒ تراكب ٣٠ بكسل.
	# قاعدة: مستطيل الشريط ما يلمسش مستطيل الدائرة. بينزل تحتها بفاصل ٦ لو فيه مكان.
	# المستطيل المرسوم فعليًا هو Rect2(y - 22, h=40) ⇒ حرفه السفلي = _y + 18.
	if _circle_rect.size.y > 0.0:
		var _cbot: float = _circle_rect.position.y + _circle_rect.size.y
		if _y - 22.0 < _cbot + 6.0:
			var _below: float = _cbot + 28.0
			if _below + 18.0 <= size.y - 78.0:
				_y = _below
	return _y


func _map_rect() -> Rect2:
	# 23-12 (كادر hud390): الميني ماب كان ٣٦٢×٣٧٠ = ٩٣٪ من عرض ٣٩٠. بقى نسبة من العرض.
	# 23-12 (main ١:٢٢): على ٨٤٤×٣٩٠ الميني ماب كان ٢١٩×٢١٩ = ٥٦٪ من الارتفاع.
	# بقى ١٢٠×١٢٠ ثابت بهامش ١٢ من الحرفين.
	var span: float = 120.0
	# 23-12 (main ٩:٥٤): على ٣٩٠ هامش ١٢ مرجعي = ٦ بكسل حقيقي. بقى ٨ حقيقي على الأقل.
	# 25-12 (main، مقيس على ٦٠٤×١٢٨٠): حبر إطار الميني-ماب كان بيطلع ٣ بكسل بره مستطيله
	# (يمين ٢١ وفوق ٢١ بدل ٢٤). المستطيل بقى متزحزح جوه بـ٨ وحدات زيادة عشان حبر الإطار نفسه ≥٢٤.
	var mm: float = _mg() + 8.0
	return Rect2(size.x - span - mm, mm, span, span)


func hud_panels() -> Array:
	# ٣٠-١٢ (main): الشريط الغامق كان واخد ٧٨ من ٣٩٠ = ٢٠٪ من الشاشة. بقى ٤٨ والحرف السفلي ثابت.
	return [["ammo", Rect2(0, size.y - 62.0, size.x, 48.0)], ["info", _info_rect()], ["map", _map_rect()]]


# 23-12 (قاعدة مهند: «كل شئ بمصادره، بلاش كود»): لوحات الـHUD بقت من Kenney UI Pack
# بدل StyleBoxFlat مرسوم بالكود. لو الاستيراد لسه ما عملش الـ.ctex، بنرجع للرسم القديم
# بدل ما الشاشة تطلع فاضية.
const KUI := "res://assets/ui/kenney_ui/PNG/"
var _kt_cache := {}
# ٣٠-١٢: قياس تعبئة الأزرار — مرة واحدة بس، مش كل فريم.
var _btn_fill_dbg_done := false
# ٣٠-١٢ (main ٤:٣٧): قياس مساحة الأزرار من الشاشة — الـgate كان بيقيس تراكب بس.
# الشكوى إن الأزرار واخدة من مساحة اللعب نفسها.
var _hud_btn_area := 0.0
var _hud_btn_n := 0
var _hud_btn_c: Array = []
var _joy_draws := 0
var _hud_area_reported := false
# 23-12 (بند ٤ — الحقيبة): شاشة محتويات بتفتح من زرار «حقيبة».
var bag_open := false

func _kt(rel: String) -> Texture2D:
	if _kt_cache.has(rel):
		return _kt_cache[rel]
	var t: Texture2D = null
	var path := KUI + rel
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_kt_cache[rel] = t
	return t


func wrect_h(wsz: Vector2) -> float:
	return wsz.y + 16.0


func _panel(r: Rect2, a: float, radius: int):
	var t := _kt("Grey/Default/button_rectangle_flat.png")
	if t != null:
		draw_texture_rect(t, r, false, Color(0.06, 0.07, 0.08, clampf(a * 1.25, 0.0, 1.0)))
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, a)
	sb.set_corner_radius_all(radius)
	draw_style_box(sb, r)


# 22-12: مهند بيمنع خلط الأرقام اللاتينية في جملة عربية — كل رقم في الـHUD بيتحوّل
# لعربي-هندي (٠١٢٣٤٥٦٧٨٩) في مكان واحد، بدل ما كل سطر يتصلّح لوحده.
const AR_DIGITS := "٠١٢٣٤٥٦٧٨٩"
# 23-12: تباعد بسيط بين أرقام الرقم الواحد — «٣٠» كانت بتتقري «٣.» لأن الصفر نقطة
# لازقة في اللي قبله. مسافة شعرية (U+200A) بين الأرقام بتفصلهم من غير ما تغيّر الاتجاه.
# 23-12: الفاصل بين أرقام الرقم الواحد بقى محسوب (٥٪ من حجم الخط) مش مسافة يونيكود —
# مسافة الشعر طلعت واسعة و«٦٠» بقت تتقري «٦ ٠». نفس المعادلة في القياس والرسم.
static func num_gap(font_size: int) -> float:
	return maxf(1.0, float(font_size) * 0.05)


static func ar_digits(src: String) -> String:
	var out := ""
	for ch in src:
		var c := ch.unicode_at(0)
		if c >= 48 and c <= 57:
			out += AR_DIGITS[c - 48]
		else:
			out += ch
	return out


# 22-12: قياس عرض النص — اللوحة بتتوسّع على قد الكلام بدل ما النص يطلع برّاها
# 23-12: أرقام بحتة؟ (عربي-هندي أو لاتيني)
static func _is_num_run(t: String) -> bool:
	if t.length() < 2:
		return false
	for ch in t:
		var cc := ch.unicode_at(0)
		if not ((cc >= 0x30 and cc <= 0x39) or (cc >= 0x660 and cc <= 0x669) or cc == 0x2E or cc == 0x2C):
			return false
	return true


func _char_size(ch: String, font_size: int) -> Vector2:
	var tp := TextParagraph.new()
	tp.width = -1.0
	tp.direction = TextServer.DIRECTION_LTR
	tp.add_string(ch, _ar_font_get(), font_size)
	return tp.get_size()


func _text_size(text: String, font_size: int) -> Vector2:
	text = text.replace("\u2066", "").replace("\u2069", "")
	var tp := TextParagraph.new()
	tp.width = -1.0
	tp.direction = TextServer.DIRECTION_AUTO
	var t0 := ar_digits(text)
	# 25-12 (main): الأرقام بقيت بتترسم كنص عادي (TextParagraph واحد) زي أي نص تاني،
	# فالقياس بقى من نفس المسار — مفيش مسار خانة-خانة تاني في الكود خالص.
	tp.add_string(t0, _ar_font_get(), font_size)
	return tp.get_size()


# 22-12: توسيط رأسي حقيقي — ارتفاع صندوق النص من الخط نفسه (مش تقدير 0.82×الحجم)
func _text_vc(center_y: float, pos_x: float, text: String, font_size: int, color: Color = Color.WHITE, centered: bool = true, outline: float = -1.0):
	var sz := _text_size(text, font_size)
	_text(Vector2(pos_x, center_y - sz.y * 0.5 + font_size * 0.82), text, font_size, color, centered, outline)


# 22-12: سطر من أجزاء بأحجام مختلفة (العدّاد أكبر من الكلام) — بيترسم من اليمين للشمال
func _row_right(x_right: float, center_y: float, parts: Array) -> float:
	var cx := x_right
	for pt in parts:
		var t := String(pt[0])
		var fs: int = int(pt[1])
		var col: Color = pt[2] if pt.size() > 2 else Color.WHITE
		var sz := _text_size(t, fs)
		_text_vc(center_y, cx - sz.x * 0.5, t, fs, col, true, -1.0)
		cx -= sz.x + 10.0
	return cx


# 22-12: زوج أرقام «الحالي / الأقصى» — كل رقم بيترسم لوحده من الشمال لليمين.
# السبب: أي سلسلة فيها مسافة حوالين الشرطة الـbidi بيفصلها لرانين ويقلب ترتيبهم.
func _num_pair(x_right: float, center_y: float, a: int, b: int, fs: int, col: Color = Color.WHITE, sep: String = "من"):
	var sa := ar_digits(str(a))
	var sb := ar_digits(str(b))
	var wa := _text_size(sa, fs).x
	var wb := _text_size(sb, fs).x
	# 22-12 (طلب main): «١٠/٦٠» القارئ العربي بيقراها ٦٠/١٠ ويفتكر إن معاه ٦٠.
	# الفاصل بقى كلمة «من» — مستحيل تتقرا غلط في أي اتجاه.
	var sw := _text_size(sep, fs).x + 16.0
	var x := x_right - (wa + sw + wb)
	# 22-12: القارئ العربي بيقرا من اليمين — فالقيمة الحالية (a) لازم تبقى على اليمين
	# جنب اسم السلاح، والأقصى (b) على الشمال. الترتيب القديم كان بيقرا «٦٠ من ٥».
	_text_vc(center_y, x, sb, fs, col, false, -1.0)
	_text_vc(center_y, x + wb + sw * 0.5, sep, fs, col, true, -1.0)
	_text_vc(center_y, x + wb + sw, sa, fs, col, false, -1.0)
	# 25-12: الأرقام دي كانت بتترسم بمسار _text_vc ومش بتتسجل في --hudmeasure،
	# فقياس «نص × شريط» كان أعمى عنها. بتتسجل دلوقتي بمستطيلها.
	if OS.get_cmdline_user_args().has("--hudmeasure"):
		var _nh: float = _text_size(sa, fs).y
		_mtxt.append([sb, fs, x, x + wb, center_y - _nh * 0.5, center_y + _nh * 0.5])
		_mtxt.append([sep, fs, x + wb, x + wb + sw, center_y - _nh * 0.5, center_y + _nh * 0.5])
		_mtxt.append([sa, fs, x + wb + sw, x + wb + sw + wa, center_y - _nh * 0.5, center_y + _nh * 0.5])


func _text(pos: Vector2, text: String, font_size: int, color: Color = Color.WHITE, centered: bool = false, outline: float = -1.0):
	text = text.replace("\u2066", "").replace("\u2069", "")
	text = ar_digits(text)
	# 23-12: الصفر العربي بيرسم نقطة صغيرة وبيتقري «م» أو نقطة. قاعدة مسجلة: الصفر المنفرد يترسم شرطة.
	if text.strip_edges() == "٠":
		text = "–"
	var tp := TextParagraph.new()
	tp.width = -1.0
	# 22-12: الأرقام جوه جملة عربية بتتقلب (AN + RTL) — أي سطر رقمي بحت بيترسم LTR صريح
	var ltr_only := true
	for ch in text:
		var cc := ch.unicode_at(0)
		if not ((cc >= 0x30 and cc <= 0x39) or (cc >= 0x660 and cc <= 0x669) or cc == 0x2F or cc == 0x20 or cc == 0x2D or cc == 0x3A or cc == 0x2E or cc == 0x200E or cc == 0x2066 or cc == 0x2069):
			ltr_only = false
			break
	tp.direction = TextServer.DIRECTION_LTR if ltr_only else TextServer.DIRECTION_AUTO
	# 23-12 (ملاحظة main 6:40): عزل اتجاه صريح حوالين أي سلسلة أرقام بحتة — LRI ... PDI.
	# 25-12 (main): مسار الرسم خانة-خانة اتشال بالكامل — الرقم بيتكتب نص عادي
	# في نفس الـTextParagraph بنفس الخط، والاتجاه LTR مع عزل LRI/PDI تحت.
	if ltr_only:
		text = "\u2066" + text + "\u2069"
	tp.add_string(text, _ar_font_get(), font_size)
	var sz := tp.get_size()
	var at := Vector2(pos.x, pos.y - font_size * 0.82)
	if centered:
		at.x -= sz.x * 0.5
	# 27-12 (main): كل نص جوه المنطقة الآمنة — هامش ٢٤px. لو أعرض من المتاح
	# بنصغّر الخط لحد ٧٠٪ كحد أدنى، وبعدها بنزحزح للنطاق المسموح. ده عام لكل نص.
	var _cw2: float = size.x / _hs()
	if _cw2 > 48.0 and sz.x > _cw2 - 48.0:
		var _fit: float = (_cw2 - 48.0) / maxf(sz.x, 0.001)
		var _nf: int = maxi(10, int(float(font_size) * maxf(_fit, 0.7)))
		if _nf != font_size:
			font_size = _nf
			var _tp2 := TextParagraph.new()
			_tp2.width = -1.0
			_tp2.direction = TextServer.DIRECTION_LTR if ltr_only else TextServer.DIRECTION_AUTO
			_tp2.add_string(text, _ar_font_get(), font_size)
			sz = _tp2.get_size()
			at = Vector2(pos.x, pos.y - font_size * 0.82)
			if centered:
				at.x -= sz.x * 0.5
	if _cw2 > 48.0:
		at.x = clampf(at.x, 24.0, maxf(24.0, _cw2 - 24.0 - sz.x))
	if OS.get_cmdline_user_args().has("--hudmeasure"):
		_mtxt.append([text, font_size, at.x, at.x + sz.x, at.y, at.y + sz.y])
	var ci := get_canvas_item()
	if OS.get_cmdline_user_args().has("--huddbg") and pos.y > 560.0:
		print("TEXTDBG txt=", text, " pos=", pos, " at=", at, " sz=", sz, " fs=", font_size)
	var ow: float = outline if outline >= 0.0 else clampf(font_size * 0.07, 1.5, 3.0)
	if ow > 0.0:
		tp.draw_outline(ci, at, ow, Color(0, 0, 0, 0.92))
	tp.draw(ci, at, color)


var _sp_done: bool = false
var _sp_t: int = 0
var _pf_t: int = 0
var _fix_pos: Array = []
var _pf_frames: int = 0
var _fix_veh: Array = []
var _pf_n: int = 0
var _pf_dc: int = 0
var _pf_pr: int = 0
var _pf_ob: int = 0
var _pf_fps: float = 0.0


## ٢٩-١٢ (main ٣:٢٦): قياس التكدّس — عدد الأزرار وأصغر عنصر لمس والتراكب
func hud_audit() -> void:
	var p = game.player if game != null else null
	var total := BUTTONS.size()
	var primary := 0
	var minw := 1e9
	var minh := 1e9
	var rects: Array = []
	for b in BUTTONS:
		if not _btn_live(String(b[0]), p):
			continue
		if PRIMARY_BTNS.has(String(b[0])):
			primary += 1
		var r: float = btn_r(b)
		var c: Vector2 = btn_pos(b)
		minw = minf(minw, r * 2.0)
		minh = minf(minh, r * 2.0)
		rects.append([Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), String(b[0]), c, r])
	var overlaps := 0
	var ids: Array = []
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			# التقاطع الحقيقي = تقاطع دايرتين (المسافة < r1+r2)، مش تقاطع المستطيلات
			if (rects[i][2] as Vector2).distance_to(rects[j][2]) < float(rects[i][3]) + float(rects[j][3]):
				overlaps += 1
				ids.append(String(rects[i][1]) + "/" + String(rects[j][1]))
				# ٢-١-٢٠٢٧ (main): التراكب بالبكسل = (r1+r2) − المسافة بين المركزين.
				var _d: float = (rects[i][2] as Vector2).distance_to(rects[j][2])
				print("HUD_OVERLAP_PAIR a=", rects[i][1], " b=", rects[j][1], " dist_px=", snappedf(_d * _ps2, 0.1), " need_px=", snappedf((float(rects[i][3]) + float(rects[j][3])) * _ps2, 0.1), " overlap_px=", snappedf(((float(rects[i][3]) + float(rects[j][3])) - _d) * _ps2, 0.1))
	# ٢٩-١٢ (main ٣:٣٤): كل زرار — اسمه ومقاسه ومقطوع ولا لأ
	var _ps2: float = float(DisplayServer.window_get_size().y) / maxf(size.y, 1.0)
	var min_margin := 1e9
	for b in BUTTONS:
		if not _btn_live(String(b[0]), p):
			continue
		var r2: float = btn_r(b)
		var c2: Vector2 = btn_pos(b)
		var lbl := String(b[3])
		var lw2: float = _text_size(lbl, 24).x
		var lfs2: float = clampf(24.0 * (r2 * 2.0 * 0.86) / maxf(lw2, 1.0), 12.0, 24.0)
		var fits: bool = _text_size(lbl, lfs2).x <= r2 * 2.0 * 0.86
		print("HUD_LABEL btn=", b[0], " text=", lbl, " clipped=", not fits, " fs=", int(lfs2), " need=", int(_text_size(lbl, lfs2).x), " avail=", int(r2 * 2.0 * 0.86))
		# ٢-١-٢٠٢٧ (main): إحداثيات كل زرار بالبكسل — عشان التراكب يتقاس مش يتوصف.
		print("HUD_RECT btn=", b[0], " text=", lbl, " rect=[P:(", snappedf((c2.x - r2) * _ps2, 0.1), ", ", snappedf((c2.y - r2) * _ps2, 0.1), ") S:(", snappedf(r2 * 2.0 * _ps2, 0.1), ", ", snappedf(r2 * 2.0 * _ps2, 0.1), ")] center=(", snappedf(c2.x * _ps2, 0.1), ", ", snappedf(c2.y * _ps2, 0.1), ") r_px=", snappedf(r2 * _ps2, 0.1))
		min_margin = minf(min_margin, minf(minf(c2.x - r2, size.x - (c2.x + r2)), minf(c2.y - r2, size.y - (c2.y + r2))) * _ps2)
	print("HUD_EDGE min_margin=", int(min_margin))
	print("HUD_STICK x=", STICK_ANCHOR.x, " y=", STICK_ANCHOR.y)
	print("HUD_SPRINT auto=1 threshold=", SPRINT_ON, " manual_btn=arc")
	var _hpc := Color(0.95, 0.18, 0.15)
	var _bgc := Color(0.05, 0.06, 0.07)
	var _l1: float = 0.2126 * pow(_hpc.r, 2.2) + 0.7152 * pow(_hpc.g, 2.2) + 0.0722 * pow(_hpc.b, 2.2)
	var _l2: float = 0.2126 * pow(_bgc.r, 2.2) + 0.7152 * pow(_bgc.g, 2.2) + 0.0722 * pow(_bgc.b, 2.2)
	var _ratio: float = (maxf(_l1, _l2) + 0.05) / (minf(_l1, _l2) + 0.05)
	var _stick_top2: float = size.y * STICK_ANCHOR.y - 80.0
	var _gap_px: float = (_stick_top2 - (_hp_bar_y() + 18.0)) * _ps2
	print("HUD_HEALTH h=", snappedf(18.0 * _ps2, 0.1), " contrast=", snappedf(_ratio, 0.1), " gap_to_stick=", snappedf(_gap_px, 0.1))
	print("HUD_AMMO color=ffffff fs=40 bar=dark")
	var _cross := 0
	var _zs: Array = _zone_rects(size)
	for b in BUTTONS:
		if not _btn_live(String(b[0]), p):
			continue
		var r3: float = btn_r(b)
		var c3: Vector2 = btn_pos(b)
		var rc := Rect2(c3 - Vector2(r3, r3), Vector2(r3, r3) * 2.0)
		for z in _zs:
			if rc.intersects(z):
				_cross += 1
				break
	print("HUD_OVERLAP buttons=", overlaps, " rects=", _zs.size(), " cross=", _cross)
	print("HUD_BUTTONS slots=", PRIMARY_BTNS.size(), " live=", rects.size(), " min_touch=", int(minw), "x", int(minh), " overlaps=", overlaps, " pairs=", ids, " blocked_zones=", _zone_rects(size).size())


func _draw_wheel() -> void:
	var p = game.player
	if p == null:
		return
	wheel_rows.clear()
	var owned: Array = p.clips.keys()
	var row_h := 56.0 * _hs()
	var w := 300.0 * _hs()
	var x := size.x - w - 24.0 * _hs()
	var y := 90.0 * _hs()
	# ٢٩-١٢ (main ٥:٤٨): الخلفية والصفوف من Kenney بدل draw_rect — أصل جاهز مش شكل مرسوم.
	# الأرشيف: draw_rect(bg, Color(0,0,0,0.72)) + draw_rect(row, Color(0.16,0.19,0.24,0.9)).
	var _wt := _kt("Grey/Default/button_rectangle_depth_flat.png")
	var _wbg := Rect2(Vector2(x - 12.0 * _hs(), y - 12.0 * _hs()), Vector2(w + 24.0 * _hs(), (row_h + 8.0 * _hs()) * owned.size() + 24.0 * _hs()))
	if _wt != null:
		draw_texture_rect(_wt, _wbg, false, Color(0.06, 0.07, 0.09, 0.88))
	else:
		draw_rect(_wbg, Color(0, 0, 0, 0.72))
	for i in owned.size():
		var kind := String(owned[i])
		var r := Rect2(Vector2(x, y + i * (row_h + 8.0 * _hs())), Vector2(w, row_h))
		wheel_rows.append({"kind": kind, "rect": r})
		var sel: bool = kind == String(p.weapon)
		if _wt != null:
			draw_texture_rect(_wt, r, false, Color(0.85, 0.65, 0.2, 0.90) if sel else Color(0.16, 0.19, 0.24, 0.92))
		else:
			draw_rect(r, Color(0.85, 0.65, 0.2, 0.85) if sel else Color(0.16, 0.19, 0.24, 0.9))
		_text(r.position + Vector2(16.0 * _hs(), r.size.y * 0.5 + 10.0 * _hs()), kind, int(28 * _hs()), Color(1, 1, 1))


func _draw():
	# ٢٨-١٢: فلاج تشخيصي — نقارن كادر بالـHUD وكادر من غيره عشان نعرف مين بيلوّن المستطيل.
	if OS.get_cmdline_user_args().has("--nohud"):
		return
	if wheel_open:
		_draw_wheel()
	# 24-12 (قياس): تثبيت الكاميرا — نفس الموضع والاتجاه كل تشغيل عشان الأرقام تبقى قابلة للمقارنة.
	# 24-12 (قياس): وضع القياس الثابت — البوتات مخفية تمامًا، فالكادر ثابت بين التشغيلات.
	# تشخيص البقع الغامقة: نخفي مجسمات ظل الشجر بالكامل.
	if OS.get_cmdline_user_args().has("--noshadow"):
		var _ts = get_tree().current_scene.find_child("TreeShadowCasters", true, false)
		if _ts != null:
			(_ts as Node3D).visible = false
		# كمان نطفي ظل الشمس نفسه — عشان نفصل ظل الشجر عن shadow acne بتاع التربة.
		for _ln in get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false):
			(_ln as DirectionalLight3D).shadow_enabled = false
	# قياس تكلفة البلدة الحقيقية: نخفي TownMesh ونقارن.
	if OS.get_cmdline_user_args().has("--notown"):
		var _tm = get_tree().current_scene.find_child("TownMesh", true, false)
		if _tm != null:
			(_tm as Node3D).visible = false
	if OS.get_cmdline_user_args().has("--nobots"):
		var _fs4 = game.get("fighters")
		if _fs4 != null:
			for _b4 in _fs4:
				if _b4 != null and _b4 != game.player:
					(_b4 as Node3D).visible = false
	if OS.get_cmdline_user_args().has("--fixcam") and game.player != null:
		var _fp = game.player
		_fp.position = Vector3(57.3, 9.0, -30.6)
		_fp.velocity = Vector3.ZERO
		_fp.yaw = -PI / 2.0
		_fp.pitch = -0.12
		# البوتات بتتحرك في الكادر فبتغيّر الأرقام بين تشغيل وتشغيل — بنثبتها في مكانها الأول.
		var _fs2 = game.get("fighters")
		if _fs2 != null:
			if _fix_pos.is_empty():
				for _b in _fs2:
					_fix_pos.append((_b as Node3D).position if _b != null else Vector3.ZERO)
			else:
				var _vs2 = game.get("vehicles")
				if _vs2 != null:
					if _fix_veh.is_empty():
						for _v2 in _vs2:
							_fix_veh.append((_v2 as Node3D).position if _v2 != null else Vector3.ZERO)
					else:
						var _i8 := 0
						for _v3 in _vs2:
							if _v3 != null and _i8 < _fix_veh.size():
								(_v3 as Node3D).position = _fix_veh[_i8]
								if _v3 is CharacterBody3D:
									(_v3 as CharacterBody3D).velocity = Vector3.ZERO
							_i8 += 1
				var _i7 := 0
				for _b2 in _fs2:
					if _b2 != null and _i7 < _fix_pos.size():
						(_b2 as Node3D).position = _fix_pos[_i7]
						(_b2 as CharacterBody3D).velocity = Vector3.ZERO
					_i7 += 1
	# قياس ثابت: فريم ١٢٠ بعد بدء الماتش (مش مؤقت زمني) — نفس الحالة كل تشغيل.
	if OS.get_cmdline_user_args().has("--perf") and game.player != null:
		_pf_frames += 1
		# A/B جوه نفس العملية: نفس الكاميرا، نفس اللحظة، والفرق الوحيد هو اللي بنقيسه.
		if OS.get_cmdline_user_args().has("--ab") and _pf_frames == 20:
			print("AB_A draw_calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " primitives=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " objects=", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
			var _fs3 = game.get("fighters")
			if _fs3 != null:
				for _b3 in _fs3:
					if _b3 != null and _b3 != game.player:
						(_b3 as Node3D).visible = false
		if OS.get_cmdline_user_args().has("--ab") and _pf_frames == 40:
			print("AB_B draw_calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " primitives=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " objects=", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		# (أ) هل نود المنيو لسه موجود وبيرسم وقت الماتش؟
		if _pf_frames == 1 or _pf_frames == 5 or _pf_frames == 12:
			var _pz = game.player.position if game.player != null else Vector3.ZERO
			var _c2 = game.get("zone_center")
			var _cc := Vector2(_c2.x, _c2.y) if _c2 is Vector2 else Vector2(_c2.x, _c2.z)
			print("ZONEF f=", _pf_frames, " r=", snappedf(float(game.get("zone_radius")), 0.1), " dist=", snappedf(Vector2(_pz.x - _cc.x, _pz.z - _cc.y).length(), 0.1), " air=", (game.player.air if game.player != null else "?"), " stage=", game.get("zone_stage"))
		if _pf_frames == 30:
			# (١) نقطة البداية مقابل الدائرة الآمنة
			var _p0 = game.player.position if game.player != null else Vector3.ZERO
			var _zc2 = game.get("zone_center")
			var _zc := Vector2(_zc2.x, _zc2.y) if _zc2 is Vector2 else Vector2(_zc2.x, _zc2.z)
			var _zr: float = float(game.get("zone_radius")) if game.get("zone_radius") != null else 0.0
			var _dz: float = Vector2(_p0.x - _zc.x, _p0.z - _zc.y).length()
			print("SPAWNZONE spawn=", snappedf(_p0.x,0.1), ",", snappedf(_p0.z,0.1), " center=", snappedf(_zc.x,0.1), ",", snappedf(_zc.y,0.1), " radius=", snappedf(_zr,0.1), " dist=", snappedf(_dz,0.1), " inside=", _dz <= _zr)
			# (٢) لون البيئة/السما
			var _we = game.get("env_node")
			if _we != null and (_we as Node).get("world_env") != null:
				var _wen = (_we as Node).get("world_env")
				var _ev: Environment = (_wen as WorldEnvironment).environment if _wen is WorldEnvironment else _wen
				var _sm = _ev.sky.sky_material if _ev.sky != null else null
				print("ENVSKY type=", (_sm.get_class() if _sm != null else "none"), " fog_light=", _ev.fog_light_color, " fog_density=", snappedf(_ev.fog_density, 0.001))
				if _sm is ShaderMaterial:
					var _sl: Array = []
					for _u in (_sm as ShaderMaterial).shader.get_shader_uniform_list():
						var _nm := String(_u.get("name", ""))
						_sl.append(_nm + "=" + str((_sm as ShaderMaterial).get_shader_parameter(_nm)))
					print("ENVSKY_PARAMS ", ", ".join(_sl))
				print("ENVTM tonemap=", _ev.tonemap_mode, " exposure=", snappedf(_ev.tonemap_exposure, 0.01), " white=", snappedf(_ev.tonemap_white, 0.01), " glow=", _ev.glow_enabled, " adjust=", _ev.adjustment_enabled, " sat=", snappedf(_ev.adjustment_saturation, 0.01))
				# ٣٠-١٢ (main ٤:٤٠): أرقام البلوم الحية من البيئة نفسها — مش من ملف إعداد.
				print("ENVGLOW enabled=", _ev.glow_enabled, " intensity=", snappedf(_ev.glow_intensity, 0.01), " strength=", snappedf(_ev.glow_strength, 0.01), " bloom=", snappedf(_ev.glow_bloom, 0.01), " hdr_threshold=", snappedf(_ev.glow_hdr_threshold, 0.01), " blend=", _ev.glow_blend_mode)
				print("ENVTINT bg=", _ev.background_mode, " sky_top=", (_ev.sky.sky_material as ProceduralSkyMaterial).sky_top_color if (_ev.sky != null and _ev.sky.sky_material is ProceduralSkyMaterial) else "n/a", " ambient=", _ev.ambient_light_color, " energy=", snappedf(_ev.ambient_light_energy, 0.01), " fog=", _ev.fog_enabled)
			else:
				print("ENVTINT env_node_missing")
			var _mn = game.get("menu")
			if _mn != null:
				var _vis := (_mn as Node3D).visible if _mn is Node3D else true
				var _mi3 := (_mn as Node).find_children("*", "MeshInstance3D", true, false)
				print("MENU_IN_MATCH exists=true visible=", _vis, " meshes=", _mi3.size(), " in_tree=", (_mn as Node).is_inside_tree())
			else:
				print("MENU_IN_MATCH exists=false")
		if _pf_frames == 30:
			print("PERF_ONCE draw_calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " primitives=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " objects=", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
	if OS.get_cmdline_user_args().has("--perf") and (Time.get_ticks_msec() - _pf_t) > 2000:
		_pf_t = Time.get_ticks_msec()
		var _dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var _pr: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var _ob: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		var _fps: float = Performance.get_monitor(Performance.TIME_FPS)
		_pf_n += 1
		_pf_dc += _dc
		_pf_pr += _pr
		_pf_ob += _ob
		_pf_fps += _fps
		if _pf_n == 13:
			var _all = get_tree().current_scene.find_children("*", "MeshInstance3D", true, false)
			var _grp := {}
			for _m in _all:
				var _path: Node = _m
				var _top := String(_m.name)
				while _path.get_parent() != null and _path.get_parent() != get_tree().current_scene:
					_path = _path.get_parent()
				_top = String(_path.name)
				_grp[_top] = int(_grp.get(_top, 0)) + 1
			var _arr: Array = []
			for _k in _grp.keys():
				_arr.append([_k, _grp[_k]])
			_arr.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
			var _top5: String = ""
			for _i in mini(8, _arr.size()):
				_top5 += String(_arr[_i][0]) + "=" + str(_arr[_i][1]) + " "
			print("PERF_MESH total=", _all.size(), " top=", _top5)
		print("PERF n=", _pf_n, " draw_calls=", _dc, " primitives=", _pr, " objects=", _ob, " fps=", snappedf(_fps, 0.1))
	if OS.get_cmdline_user_args().has("--moveprobe") and (Time.get_ticks_msec() - _sp_t) > 1000:
		_sp_t = Time.get_ticks_msec()
		var _pl = game.player
		if _pl != null:
			var _spd: float = Vector2(_pl.velocity.x, _pl.velocity.z).length()
			var _clip: String = ""
			var _rig = _pl.get("rig")
			if _rig != null and _rig.has_method("current_clip"):
				_clip = String(_rig.current_clip())
			print("MOVEPROBE stance=", _pl.stance, " aiming=", _pl.aiming, " sprint=", _pl.want_sprint, " speed=", snappedf(_spd, 0.01), " clip=", _clip, " p=", snappedf(_pl.position.x,0.1), ",", snappedf(_pl.position.z,0.1))
	if OS.get_cmdline_user_args().has("--streetprobe") and (Time.get_ticks_msec() - _sp_t) > 2000:
		_sp_t = Time.get_ticks_msec()
		if game.player != null:
			var _rd: float = -1.0
			if game.world != null and ("street_roads" in game.world):
				var _bd: float = 1e9
				for _e in (game.world.street_roads as Array):
					for _q in (_e[0] as Array):
						var _dd: float = Vector2((_q as Vector2).x - game.player.position.x, (_q as Vector2).y - game.player.position.z).length()
						_bd = minf(_bd, _dd)
				_rd = _bd
			print("STREETPROBE road_m=", snappedf(_rd, 0.01))
			print("STREETPROBE t=", snappedf(Time.get_ticks_msec() / 1000.0, 0.1), " p=", snappedf(game.player.position.x,0.1), ",", snappedf(game.player.position.y,0.2), ",", snappedf(game.player.position.z,0.1), " air=", game.player.air)
	if OS.get_cmdline_user_args().has("--streetprobe") and not _sp_done:
		_sp_done = true
		var _st = get_tree().current_scene.find_child("Streets", true, false)
		var _pl = game.player
		if _st != null and _pl != null:
			print("STREETPROBE gt=", (_st as Node3D).global_transform, " parent=", (_st as Node3D).get_parent().name)
			var _arr: Array = (_st as MeshInstance3D).mesh.surface_get_arrays(0)
			var _vs: PackedVector3Array = _arr[Mesh.ARRAY_VERTEX]
			var _plx: Vector3 = game.player.position
			var _mind: float = 1e9
			var _near: int = 0
			var _near_y: float = 0.0
			for _v in _vs:
				var _d2: float = Vector2(_v.x - _plx.x, _v.z - _plx.z).length()
				if _d2 < _mind:
					_mind = _d2
				if _d2 < 5.0:
					_near += 1
					_near_y = _v.y
			print("STREETPROBE mesh_min_xz=", snappedf(_mind, 0.01), " verts_within5m=", _near, " road_y_near=", snappedf(_near_y, 0.2), " player_y=", snappedf(_plx.y, 0.2))
			var _sp := PhysicsRayQueryParameters3D.create(Vector3(_plx.x, _plx.y + 8.0, _plx.z), Vector3(_plx.x, _plx.y - 8.0, _plx.z))
			_sp.collide_with_areas = true
			var _hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(_sp)
			print("STREETPROBE ray=", _hit.get("collider", null), " at=", snappedf(float((_hit.get("position", Vector3.ZERO) as Vector3).y), 0.2))
			print("STREETPROBE found=true aabb=", (_st as MeshInstance3D).get_aabb(), " visible=", (_st as MeshInstance3D).visible, " player=", snappedf(_pl.position.x,0.1), ",", snappedf(_pl.position.y,0.2), ",", snappedf(_pl.position.z,0.1), " h_at_player=", snappedf(float(game.height_at(_pl.position.x, _pl.position.z)),0.2))
		else:
			print("STREETPROBE found=", _st != null, " player=", _pl != null)
	if OS.get_cmdline_user_args().has("--animprobe"):
		_anim_probe_draw()
	# 22-12: الـHUD كان ٣.٣٪ من ارتفاع الشاشة مقابل ٥٪ في PUBG — معامل واحد بيتحجّم بيه كل حاجة
	var dsize := size / _hs()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_hs(), _hs()))
	var p = game.player
	var mid = dsize / 2.0
	if hurt > 0.0:
		draw_rect(Rect2(Vector2.ZERO, dsize), Color(0.8, 0, 0, hurt * 0.6))
	# ٢٩-١٢ (main): شاشة النهاية بقت results_screen بس. الكود ده _unused — متقفل، مش متمسوح.
	if game.over and SHOW_END_PANEL:
		draw_rect(Rect2(Vector2.ZERO, dsize), Color(0, 0, 0, 0.30))
		# 23-12 (main ١١:٤٧، عيب RTL): «ترتيبك #٨» كانت بتتقري مقلوبة — الرقم والعلامة
		# بيتبدلوا في السياق العربي. بقت «ترتيبك ٨» من غير علامة #.
		# 28-12 (مهند): الترتيب لازم يبان «من كام» — مش رقم لوحده.
		var _tot: int = maxi(1, game.fighters.size())
		# 28-12 (مهند): الترتيب هو أهم رقم في الشاشة — سطر لوحده بخط ٧٢.
		var title: String = "الفوز ليك!" if game.won else "خلصت اللعبة"
		var rankline: String = ("الأول من %s" % ar_digits(str(_tot))) if game.won else ("ترتيبك %s من %s" % [ar_digits(str(game.place)), ar_digits(str(_tot))])
		var secs := int(game.match_time)
		# 23-12 (main ١١:٥٨): «قتلت ٠» كانت بتترسم نقطة عربية بتتقري «٠٠» مع النقطة اللي
		# جنبها. القاعدة المسجلة: الصفر المنفرد يترسم شرطة. اتطبقت هنا على القتل والزمن.
		# 23-12 (main ١٢:٠٢): الوقت لازم يظهر دايمًا «عشت ١:٤٢» — الشرطة للقتل بس.
		var _kills_s: String = ("—" if int(p.kills) == 0 else ar_digits(str(int(p.kills))))
		var _time_s: String = ar_digits("%d:%02d" % [secs / 60, secs % 60])
		var line2 := "قتلت %s  |  عشت %s  |  أحياء %s" % [_kills_s, _time_s, ar_digits(str(game.alive_count()))]
		# 23-12 (بند ٧٣): XP المكتسب في الماتش — رقم حقيقي من add_xp
		var gain: int = int(game.get("last_xp_gain"))
		# 23-12 (main ١٢:٠٢): المستوى بيبدأ من ١ — كان بيطلع «المستوى ٠» في أول ماتش.
		var _lvl: int = maxi(1, int(game.get("level")))
		# 24-12 (main ٤:٢٤): الأرقام كانت لاتينية («V» من شكل الخط) — بقت هندية عربية.
		var line2b := "+%s خبرة  |  المستوى %s" % [ar_digits(str(gain)), ar_digits(str(_lvl))]
		# 23-12 (main ١١:٤٧): «Enter للعب تاني» كانت تعليمة كيبورد على موبايل.
		# على اللمس مفيش نص تعليمة خالص — زرارين حقيقيين بدالها.
		# 24-12 (main ٤:٢٣): «Enter» كلمة إنجليزية جوّه العربي — بقت «اضغط للعب تاني».
		var line3 := "" if touch else "اضغط للعب مرة أخرى"
		# 22-12: اللوحة كانت ٦٨٠ ثابتة والسطور أطول منها — بقت على قد أطول سطر
		var wmax: float = maxf(_text_size(rankline, 72).x, maxf(_text_size(title, 48).x, maxf(_text_size(line2, 30).x, maxf(_text_size(line2b, 26).x, _text_size(line3, 28).x))))
		var pw: float = maxf(680.0, wmax + 72.0)
		# 23-12 (main ١١:٥٨): البانل كان شبه شفاف (0.46×1.25 = 57٪) فالمباني السودة كانت
		# بتبان من ورا النص. بقى 0.70×1.25 = 87.5٪ + حدود ٣ بكسل واضحة، والنص يتقاس
		# بتباين WCAG ≥ 4.5:1 على الخلفية اللي وراه.
		# 28-12: البانل اتطوّل من ٢٥٠ لـ٢٩٠ عشان سطر الترتيب (٧٢) والتوقيع.
		var _epr := Rect2(mid.x - pw * 0.5, mid.y - 70, pw, 300)
		# 23-12: تيكستشر Kenney بيرسم بشفافية، والمباني السودة كانت لسه بتبان من ورا النص.
		# مستطيل معتم 94٪ الأول، وبعده التيكستشر — فالخلفية معتمة فعلًا مش على الورق.
		draw_rect(_epr, Color(0.035, 0.045, 0.055, 0.94), true)
		_panel(_epr, 0.70, 22)
		draw_rect(_epr, Color(1.0, 0.84, 0.38, 0.92), false, 3.0)
		_text(Vector2(mid.x, mid.y - 34), title, 48, Color(1, 0.8, 0.25), true)
		_text(Vector2(mid.x, mid.y + 30), rankline, 72, Color(1, 0.88, 0.45), true)
		_text(Vector2(mid.x, mid.y + 92), line2, 30, Color(0.92, 0.95, 1.0), true)
		_text(Vector2(mid.x, mid.y + 130), line2b, 26, Color(0.55, 1.0, 0.62), true)
		if not touch:
			_text(Vector2(mid.x, mid.y + 168), line3, 28, Color.WHITE, true)
		# 24-12 (main ٤:٢٣): التوقيع كان إنجليزي — بقى عربي (HONDA اسم علم بس).
		_text(Vector2(mid.x, mid.y + 204), "أولامي زون • صناعة HONDA", 26, Color(0.8, 0.8, 0.8), true)
		# 23-12 (main ١١:٤٧): شاشة النهاية على اللمس — زرارين حقيقيين 100×100 بكسل
		# («لعب تاني» و«خروج») بدل «Enter للعب تاني» وبدل «دوس في أي حتة».
		# القياس: 100 ≥ 88 (أقل مساحة لمس مريحة)، والمسافة بينهم 24.
		if touch:
			# المقياس المقاس: الكانفس 844×1800 والشاشة 390×844 ⇒ 0.462 بكسل حقيقي لكل وحدة.
			# 190 وحدة × 0.462 = 87.8 بكسل حقيقي (المطلوب ≥88) — 100 وحدة كانت بتطلع 46 بس.
			var bw2: float = 190.0
			var bgap: float = 40.0
			var by: float = mid.y + 252.0
			_end_play_rect = Rect2(mid.x - bw2 - bgap * 0.5, by, bw2, bw2)
			_end_exit_rect = Rect2(mid.x + bgap * 0.5, by, bw2, bw2)
			var bt2 := _kt("Grey/Default/button_rectangle_depth_flat.png")
			if bt2 != null:
				draw_texture_rect(bt2, _end_play_rect, false, Color(0.16, 0.55, 0.28, 0.96))
				draw_texture_rect(bt2, _end_exit_rect, false, Color(0.58, 0.20, 0.20, 0.96))
			else:
				draw_rect(_end_play_rect, Color(0.16, 0.55, 0.28, 0.96), true)
				draw_rect(_end_exit_rect, Color(0.58, 0.20, 0.20, 0.96), true)
			_text(_end_play_rect.get_center() + Vector2(0, 8), "العب مرة أخرى", 26, Color.WHITE, true)
			_text(_end_exit_rect.get_center() + Vector2(0, 8), "القائمة الرئيسية", 22, Color.WHITE, true)
			if OS.get_cmdline_user_args().has("--huddbg"):
				print("ENDBTN play=", _end_play_rect, " exit=", _end_exit_rect, " min_side=", snappedf(minf(_end_play_rect.size.x, _end_play_rect.size.y), 0.1))
		else:
			# ديسكتوب: زرار «لوبي» الدائري زي ما هو
			for b in BUTTONS:
				if b[0] != "lobby":
					continue
				var at = btn_pos(b)
				var br: float = btn_r(b)
				var bt := _kt("Grey/Default/button_round_depth_flat.png")
				if bt != null:
					draw_texture_rect(bt, Rect2(at - Vector2(br, br), Vector2(br * 2.0, br * 2.0)), false, Color(0.13, 0.42, 0.22, 0.94))
				else:
					draw_circle(at, br, Color(0.13, 0.42, 0.22, 0.94))
					draw_arc(at, br, 0, TAU, 40, Color(0.55, 1.0, 0.62, 1.0), 3.0)
				_text(at, "الغرفة", 26, Color.WHITE, true)
		return

	# 22-12: مؤشر النزول — مظلة/سقوط حر + الارتفاع بالأمتار
	if p.air == "chute" or p.air == "fall" or OS.get_cmdline_user_args().has("--para"):
		var alt: float = p.global_position.y - float(game.height_at(p.global_position.x, p.global_position.z))
		var label := ("مظلة" if p.air == "chute" else "سقوط حر") + " | ارتفاع %d م" % int(maxf(0.0, alt))
		# 24-12 (main ٦:٣٦): على ٤٣٠ البانر كان بيبدأ عند ١٣٨٫٦ واللوحة بتخلص عند ١٣٨٫٥
		# ⇒ تلامس ٠٫١ بكسل. بقى بيبدأ بعد اللوحة بـ٨ بكسل حقيقي على أي مقاس.
		var _pgap: float = 8.0 / maxf(_real_scale(), 0.01)
		var _pill_x: float = maxf(mid.x - 150.0, _info_panel.position.x + _info_panel.size.x + _pgap)
		# ٣٠-١٢: كان بيتحصر من الشمال بس، فطرفه اليمين بيدخل تحت الميني ماب على ٨٤٤×٣٩٠.
		_pill_x = minf(_pill_x, _map_rect().position.x - _pgap - 300.0)
		_panel(Rect2(_pill_x, 84, 300, 44), 0.42, 18)
		_text(Vector2(_pill_x + 150.0, 112), label, 26, Color(0.85, 0.95, 1.0), true)
		if OS.get_cmdline_user_args().has("--huddbg"):
			print("PARABOX pill_x=", snappedf(_pill_x, 0.1), " info_right=", snappedf(_info_panel.position.x + _info_panel.size.x, 0.1),
				" gap_real_px=", snappedf((_pill_x - (_info_panel.position.x + _info_panel.size.x)) * _real_scale(), 0.1))

	# 22-12: تلميح تصويب القنبلة — القوس ما بقاش يظهر إلا وقت المسك
	if p.nade_aim:
		var _pgap2: float = 8.0 / maxf(_real_scale(), 0.01)
		var _bomb_x: float = maxf(mid.x - 190.0, _info_panel.position.x + _info_panel.size.x + _pgap2)
		_panel(Rect2(_bomb_x, 84, 380, 44), 0.42, 18)
		_text(Vector2(_bomb_x + 190.0, 112), "قنبلة — اترك الزر للرمي", 26, Color(1.0, 0.92, 0.55), true)

	if bag_open and not p.dead:
		var lines := [
			"السلاح: %s — %d / %d" % [str(p.WEAPONS[p.weapon]["title"]), p.clips[p.weapon], p.reserve[p.weapon]],
			"الشنطة: %d / %d" % [p.bag_used(), p.bag_cap()],
			"ضمادة %d | إسعاف %d | عدة %d" % [int(p.heals["bandage"]), int(p.heals["firstaid"]), int(p.heals["medkit"])],
			"درع %d | خوذة %d | سكوب %d" % [p.armor_lvl, p.helmet_lvl, p.scope_lvl],
			"اضغط «الحقيبة» مرة أخرى للإغلاق",
		]
		var wmax := 0.0
		for ln in lines:
			wmax = maxf(wmax, _text_size(ln, 20).x)
		var bh: float = 40.0 + float(lines.size()) * 30.0
		var brect := Rect2(Vector2(mid.x - wmax * 0.5 - 22.0, size.y * 0.34), Vector2(wmax + 44.0, bh))
		_panel(brect, 0.92, 14)
		var yy := brect.position.y + 26.0
		for ln in lines:
			_text(Vector2(mid.x, yy), ln, 20, Color(0.94, 0.96, 1.0), true, 0.0)
			yy += 30.0
	if p.downed:
		# 23-12 (الإنعاش): عدّاد واضح + تعليمات — الزرار بيظهر لوحده تحت.
		var dtxt := "سقطت | %d ثانية | اضغط «إنعاش»" % int(ceil(p.down_timer))
		var dsz := _text_size(dtxt, 26)
		var drect := Rect2(Vector2(mid.x - dsz.x * 0.5 - 20.0, size.y * 0.30), Vector2(dsz.x + 40.0, dsz.y + 16.0))
		_panel(drect, 0.86, 12)
		_text(Vector2(mid.x, drect.position.y + drect.size.y * 0.5), dtxt, 26, Color(1.0, 0.62, 0.62), true, 0.0)
	if p.air == "ground" and not p.dead:
		if p.aiming and p.weapon == "sniper":
			var r = dsize.y * 0.42
			draw_arc(mid, r + 600.0, 0, TAU, 96, Color.BLACK, 1200.0)
			draw_line(mid - Vector2(r, 0), mid + Vector2(r, 0), Color.BLACK, 1.5)
			draw_line(mid - Vector2(0, r), mid + Vector2(0, r), Color.BLACK, 1.5)
		else:
			# 22-12 (عيب مظاهر): الأبيض على النجيلة الفاتحة كان بيختفي. حد أسود تحت
			# الأبيض + نقطة في النص — بيبان على أي خلفية.
			# 22-12 (ملاحظة main ٦:٢٢): الأجزاء الأفقية كانت بتضيع على العشب الفاتح —
			# الطول بقى ١٢ والفراغ ٩، والحد الأسود أعرض من الأبيض بـ٢px من كل ناحية.
			var gap = 5.0 if p.aiming else 9.0
			for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_line(mid + d * gap, mid + d * (gap + 12.0), Color(0, 0, 0, 0.9), 5.0)
			for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_line(mid + d * gap, mid + d * (gap + 12.0), Color.WHITE, 2.0)
			draw_circle(mid, 2.0, Color(0, 0, 0, 0.9))
			draw_circle(mid, 1.2, Color.WHITE)
		# 22-12: أرقام الضرر
		var ny := 0.0
		for n in hit_numbers:
			var na: float = clamp(n["left"] / 0.45, 0.0, 1.0)
			var ntxt := "-%d" % int(round(n["v"]))
			if n["kill"]:
				ntxt += "  قتل"
			var ncol := Color(1, 0.32, 0.28, na) if (n["head"] or n["kill"]) else Color(1, 0.95, 0.85, na)
			_text(Vector2(mid.x + 62, mid.y + 22 + ny - n["y"]), ntxt, 34 if n["kill"] else 28, ncol, false, 2.0)
			ny += 26.0
		if hit > 0.0:
			var c = Color(1, 0.2, 0.2) if head_hit else Color.WHITE
			for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
				draw_line(mid + d * 7.0, mid + d * 16.0, c, 3.0)

	# لوحة واحدة غامقة تحت شريط الحياة: الذخيرة والحياة يبانوا على أي خلفية
	var spec = p.WEAPONS[p.weapon]
	var ammo = "%s  \u200E%d / %d" % [spec["title"], p.clips[p.weapon], p.reserve[p.weapon]]
	# 22-12: لوحة الذخيرة بقت على قد النص (كانت ٤٥٠ ثابتة والكلام بيتقص)
	var asz := _text_size(ammo, 34)
	# 22-12: لوحة الذخيرة على قد النص + ارتفاع يكفي البار والنص (الرقم كان بيتقص تحت البار)
	# 22-12: عرض اللوحة بيتقاس من أجزاء السطر الحقيقية (الكلام ٢٢ + الأرقام ٣٤) مش من نص واحد بحجم واحد
	var seg_w := 0.0
	seg_w += _text_size(str(spec["title"]), 26).x + 10.0
	seg_w += _text_size("\u2066%d / %d\u2069" % [p.clips[p.weapon], p.reserve[p.weapon]], 34).x + 10.0
	# 22-12 (قاعدة main ٥:٤٠): شريط سفلي رفيع بعرض الشاشة — y≥326 وارتفاع ≤٦٤ بكسل على الشاشة
	# فضاء الرسم = dsize، والشاشة = dsize × ٠٫٨١٢٥ → ٦٤ بكسل شاشة = ٧٨ فضاء رسم
	# 23-12 (main ٩:٥٤): شريط الذخيرة كان من x=٠ لـx=عرض الشاشة (لازق في الحرفين).
	# بقى بهامش ٨ بكسل حقيقي من كل ناحية.
	var _i8: float = 8.0 / maxf(_real_scale(), 0.01)
	# 24-12 (main ٣:٠٥): الشريط كان ملزوق في حد الشاشة السفلي ⇒ نصه التحتاني بيتقص.
	# ١٤ وحدة كانفس ≈ ٨ بكسل حقيقي هامش تحت.
	var _mb := _mg()
	var ar := Rect2(_mb, dsize.y - 78.0 - _mb, dsize.x - _mb * 2.0, 78.0)
	if OS.get_cmdline_user_args().has("--huddbg"):
		print("HUDDBG3 weapon_w=", snappedf(_text_size(str(spec["title"]), 26).x, 0.1), " ammo_w=", snappedf(_text_size("%d / %d" % [p.clips[p.weapon], p.reserve[p.weapon]], 34).x, 0.1), " hp_label_w=", snappedf(_text_size("صحة", 26).x, 0.1), " hp_num_w=", snappedf(_text_size("%d من %d" % [int(p.hp), 100], 34).x, 0.1))
		print("HUDDBG2 dsize=", dsize, " size=", size, " ammo_bar=", ar, " hp_bar=", Rect2(ar.position.x + 22, ar.position.y - 40.0, minf(250.0, size.x * 0.52), 30))
	_ammo_rect_cache = ar
	_panel(ar, 0.68, 16)
	if p.reload_left > 0.0:
		ammo = "بيعمّر... " + ar_digits("%.1f" % p.reload_left).replace(".", "٫")
	var ax := _ammo_rect_cache
	var acx := ax.position.x + ax.size.x * 0.5
	# 22-12: أرقام الذخيرة أكبر من الكلام (نفس قاعدة العدّادات)
	var wname: String = str(spec["title"])
	# 22-12: الحالي الأول والأقصى التاني + مسافات حوالين الشرطة زي الصحة
	# U+2066/U+2069 = عزل LTR عشان الأرقام ما تتقلبش في السياق العربي
	# 22-12 (ملاحظة main ٥:٤١): حشو ١٦px على حرف الشاشة كان ٢٤ وحدة = ١٩٫٥px — بقى ٤٠ وحدة = ٣٢٫٥px
	var acx2: float = ax.position.x + ax.size.x - 40.0
	var tsz2 := _text_size(wname, 26)
	_text_vc(ax.position.y + asz.y * 0.5 + 10.0, acx2 - tsz2.x, wname, 26, Color(0.86, 0.90, 0.94), false, -1.0)
	# 22-12 (طلب main ٥:٢٩): «١٠ من ٠» بتتقري «١٠ من صفر» — المخزن والاحتياطي مش نسبة.
	# الفاصل بقى «+» زي كل ألعاب التصويب: المخزن + الاحتياطي.
	# 23-12 (مراجع ١١:٤٢، بند ٥): الذخيرة كانت مكتوبة «١٠ من ٦» والمطلوب «٦ / ١٠»
	# (المخزن / الاحتياطي) بترتيب قراءة واحد مش بكلمة عربية بتقلب الاتجاه.
	# 23-12 (main ١٢:٣٨): الترتيب كان بيتقلب في السياق العربي («١٠/٦» بدل «٦ / ١٠»).
	# U+2066 LRI … U+2069 PDI = عزل اتجاه كامل حوالين الرقمين، مش مجرد علامة LRM.
	# 24-12 (main ١٠:٣٠): «الذخيرة مقلوبة». الشرطة بتخلي الرقمين يتقروا في الاتجاهين،
	# وعزل LRI اللي كان مستخدم مكانش كافي. بقى زي شريط الصحة بالظبط: كل جزء بيترسم
	# بموضعه (المخزن يمين، الاحتياطي شمال) والفاصل كلمة «من» — مستحيل تتقرا غلط.
	# 26-12 (عيب من جهاز أندرويد حقيقي): «مسدس ١٠ من ٦» — الرقمين متعكوسين.
	# الحل الجذري: نص واحد معزول LTR (U+2066 … U+2069) بترتيب «المخزن / الاحتياطي» —
	# مستحيل يتقلب في أي اتجاه قراءة، ومفيش كلمة عربية في النص تتسبب في انعكاس.
	# 26-12: كلمة «من» جوه عزل RTL (U+2067 … U+2069) — بتتقرا «المخزن من الاحتياطي»
	# بالترتيب العربي الصح، ومفيش انعكاس لأن الاتجاه مثبّت حوالين النص كله.
	# 26-12 (جهاز حقيقي): U+2067/2069 مش شغالين في ريندرر أندرويد والرقمين بيطلعوا مقلوبين.
	# بقى نص واحد متسلسل من غير أي حرف تحكم، بترتيب الرسم: المخزن ثم «من» ثم الاحتياطي.
	# 28-12 (مهند): «مسدس ١٠ من ٦» — الرقمين بيتقلبوا لما يكونوا في نص واحد، مهما
	# حطينا حروف عزل. بقوا تلات رسمات منفصلة كل واحد بموضعه المحسوب من اليمين:
	# [الاحتياطي] [من] [المخزن] [اسم السلاح] — القراءة من اليمين: مسدس ٦ من ١٠.
	var _ammo_pair: String = "المخزن " + str(p.clips[p.weapon]) + " من " + str(p.reserve[p.weapon])
	var _av_y: float = ax.position.y + asz.y * 0.5 + 10.0
	var _cl_s := str(p.clips[p.weapon])
	var _rs_s := str(p.reserve[p.weapon])
	var _w_cl := _text_size(_cl_s, 40).x
	var _w_mn := _text_size("من", 30).x
	var _w_rs := _text_size(_rs_s, 34).x
	var _x_cl: float = acx2 - tsz2.x - 18.0 - _w_cl
	var _x_mn: float = _x_cl - 8.0 - _w_mn
	var _x_rs: float = _x_mn - 8.0 - _w_rs
	_text_vc(_av_y, _x_rs, _rs_s, 34, Color(1, 1, 1), false, -1.0)
	_text_vc(_av_y, _x_mn, "من", 30, Color(0.86, 0.90, 0.94), false, -1.0)
	_text_vc(_av_y, _x_cl, _cl_s, 40, Color(1, 1, 1), false, -1.0)
	print("HUDAMMO weapon=", str(spec["title"]), " text=", _ammo_pair, " clips=", p.clips[p.weapon], " reserve=", p.reserve[p.weapon])
	if OS.get_cmdline_user_args().has("--huddbg"):
		print("HUDDBG ammo weapon=", str(spec["title"]), " clip=", p.clips[p.weapon], " reserve=", p.reserve[p.weapon], " rect=", ax)
	# 22-12: «علاج ٠» — الصفر العربي نقطة، فكان بيبان كنقطة زيادة بعد الكلمة.
	# العدد صفر بيترسم شرطة، والرقم بيظهر بس لما يكون فيه علاج فعلاً.
	# 22-12 (طلب main ٥:٣٣): «علاج» اتشالت من سطر السلاح — السطر للسلاح والذخيرة بس
	var heal_n: int = int(p.heal_count())
	if p.heal_left > 0.0:
		draw_rect(Rect2(acx - 98, ax.position.y - 60, 196, 36), Color(0.02, 0.06, 0.03, 0.62), true)
		_text(Vector2(acx, ax.position.y - 40), ar_digits("بتتعالج... %.1f" % p.heal_left).replace(".", "٫"), 26, Color(0.80, 1.0, 0.80), true)
	# 22-12: البار بقى ٣٠ بكسل والنص جواه في النص بالظبط (كان ٢٤ والخط ٢٦ فالنص كان بيتقص)
	# 23-12: عرض البار كان ٢٥٠ وحدة ⇒ ٤٤٠ بكسل على ٣٩٠ (بره الشاشة). بقى نسبة من العرض.
	var bar := Rect2(ax.position.x + 22, _hp_bar_y(), minf(250.0, size.x * 0.52), 18)
	# 22-12: تشخيص — إحداثيات الـHUD الحقيقية (الكانفس مش ٨٤٤×٣٩٠، بيترندر بمقياس)
	if OS.get_cmdline_user_args().has("--huddbg"):
		print("VALDBG weapon=", p.weapon, " clips=", p.clips[p.weapon], " reserve=", p.reserve[p.weapon], " hp=", p.hp, " ammo_str=", "%d / %d" % [p.clips[p.weapon], p.reserve[p.weapon]], " hp_str=", "%d / %d" % [int(p.hp), 100])
		var _rects := {"info": _info_panel, "zone": _circle_rect, "ammo": _ammo_rect_cache}
		if feed.size() > 0:
			_rects["feed"] = Rect2(24.0, _info_panel.position.y + _info_panel.size.y + 10.0, _text_size(String(feed[0]["t"]), 26).x + 24.0, _text_size(String(feed[0]["t"]), 26).y + 12.0)
		var _pairs := 0
		var _keys := _rects.keys()
		for _i in _keys.size():
			for _j in range(_i + 1, _keys.size()):
				var _r1: Rect2 = _rects[_keys[_i]]
				var _r2: Rect2 = _rects[_keys[_j]]
				if _r1.size.y > 0.0 and _r2.size.y > 0.0 and _r1.intersects(_r2):
					_pairs += 1
					# ٣٠-١٢ (طلب main): كل زوج بالاسم + نسبة التغطية = مساحة التقاطع / أصغر مساحة.
					var _ov := _r1.intersection(_r2)
					var _oa: float = maxf(_ov.size.x, 0.0) * maxf(_ov.size.y, 0.0)
					var _ma: float = minf(_r1.size.x * _r1.size.y, _r2.size.x * _r2.size.y)
					var _cov: float = 100.0 * _oa / maxf(_ma, 1.0)
					print("HUD_OVERLAP_PAIR ", _keys[_i], " x ", _keys[_j], " cov=", snappedf(_cov, 0.1), "% ", _r1, " ", _r2)
		print("HUD_OVERLAP pairs=", _pairs, " vp=", dsize)
		print("HUDDBG canvas=", dsize, " scale=", get_viewport().get_visible_rect().size, " ammo_panel=", ax, " bar=", bar, " hp_text_baseline=", bar.position.y + 22, " info_panel=", _info_panel, " feed_n=", feed.size())

	# (اللوحة بتترسم تحت بعد ما نقيس النص)
	# 22-12: الدروع والخوذ على نفس سطر العدّاد — مكان مضمون جوه اللوحة
	var gear := ""
	if p.armor_lvl > 0:
		gear += "     درع %d" % p.armor_lvl
	if p.helmet_lvl > 0:
		gear += "     خوذة %d" % p.helmet_lvl
	# 22-12: الشنطة اتنقلت للسطر الأساسي بفواصل واضحة
	if p.scope_lvl > 0:
		gear += "     " + ["", "نقطة حمرا", "٢×", "٤×"][p.scope_lvl]
	# 22-12: فواصل صريحة — الصفر العربي «٠» كان بيبان كنقطة غامضة جوه السطر
	var c_lab := Color(0.86, 0.90, 0.94)
	var c_num := Color(1, 1, 1)
	var parts: Array = [
		["الأحياء", 24, c_lab], [str(game.alive_count()), 36, c_num], ["|", 24, c_lab],
	]
	# ٢٩-١٢ (main): «قتلت –» — الصفر المنفرد بيتحوّل شرطة بقاعدة مسجّلة، والكلمة من غير رقم بتلخبط.
	# القرار: الزوج كله (الكلمة + الرقم) بيتشال لحد ما يبقى فيه قتل فعلي، وبعدها بيظهر بالرقم.
	if int(p.kills) > 0:
		parts.append_array([["قتلت", 24, c_lab], [str(p.kills), 36, c_num], ["|", 24, c_lab]])
	# ٢٩-١٢ (main): «شنطة ٦٠ من ١٢٠» مكانش واضح إنه حمولة الشنطة — الكلمة بقت «حمولة».
	# 22-12 (طلب main ٥:٢٩): كل جزء رسمة لوحده، لأن السلسلة الواحدة بتتقلب في RTL.
	parts.append_array([["حمولة", 24, c_lab], [str(p.bag_used()), 36, c_num], ["من", 24, c_lab], [str(p.bag_cap()), 36, c_num]])
	if gear != "":
		parts.append([gear.strip_edges(), 22, c_lab])
	# 23-12: السطر كان أوسع من الشاشة ⇒ «أحياء» اتقصت من اليمين و«شنطة» طلعت بره الشمال.
	# الحل من الجذر: نقيس السطر، ولو أوسع من المتاح نصغّر كل الأجزاء بنسبة واحدة.
	# 23-12: سطرين بدل سطر. السطر الواحد كان أوسع من المساحة جنب الميني ماب،
	# والنص العربي بيتقاس أقل من عرضه الحقيقي ⇒ الطرف بيتقص (تالت مرة). سطرين = مساحة مضاعفة.
	var avail := dsize.x - 34.0
	var mrect := _map_rect()
	if mrect.size.x > 0.0 and mrect.position.x > 40.0:
		avail = minf(avail, mrect.position.x - 30.0)
	# 27-12 (main): توزيع الصفوف بالقياس — بنحط أجزاء في الصف لحد ما يمتلي، مش ٦ ثابتة.
	# وكل صف لوحده بيتصغّر لو لسه أوسع من المتاح. كده الصندوق بيوسّع على قد النص ومفيش قص.
	var _lgap: float = maxf(4.0, 4.0 / maxf(_real_scale(), 0.01))
	var _rowmax: float = maxf(80.0, avail - 34.0)
	var rows: Array = []
	var _cur: Array = []
	var _curw := 0.0
	for pt in parts:
		var _w0: float = _text_size(String(pt[0]), int(pt[1])).x + 10.0
		if _cur.size() > 0 and _curw + _w0 > _rowmax:
			rows.append(_cur)
			_cur = []
			_curw = 0.0
		_cur.append(pt)
		_curw += _w0
	if _cur.size() > 0:
		rows.append(_cur)
	var _fit_iters := 0
	for r in rows:
		var rw := 0.0
		for pt in r:
			rw += _text_size(String(pt[0]), int(pt[1])).x + 10.0
		var it := 0
		while rw > _rowmax and it < 8:
			it += 1
			_fit_iters = maxi(_fit_iters, it)
			var sc := maxf(0.55, _rowmax / maxf(rw, 1.0))
			rw = 0.0
			for pt in r:
				pt[1] = maxi(15, int(float(pt[1]) * sc))
				rw += _text_size(String(pt[0]), int(pt[1])).x + 10.0
	var wmax := 0.0
	var hsum := 0.0
	for r in rows:
		var rw3 := 0.0
		var rh3 := 0.0
		for pt in r:
			var psz4 := _text_size(String(pt[0]), int(pt[1]))
			rw3 += psz4.x + 10.0
			rh3 = maxf(rh3, psz4.y)
		wmax = maxf(wmax, rw3)
		hsum += rh3 + _lgap
	if OS.get_cmdline_user_args().has("--huddbg"):
		print("HUD_FIT rows=", rows.size(), " row_w=", snappedf(wmax, 0.1), " avail=", snappedf(avail, 0.1), " iters=", _fit_iters, " font_px=", rows[0][0][1] if rows.size() > 0 else -1)
	_info_panel = Rect2(_mg(), _mg(), minf(wmax + 34.0, dsize.x - 2.0 * _mg()), hsum + 14.0)
	_panel(_info_panel, 0.78, 14)
	var ry: float = _info_panel.position.y + 9.0
	# 23-12 (main ١١:٠٣): قياس فعلي لأسطر لوحة المعلومات — بنطبع حدود كل سطر
	# والفاصل بينه وبين اللي بعده، عشان التراكب يبقى رقم من تشغيل مش تقدير.
	var _lrects: Array = []
	for r in rows:
		var rh3 := 0.0
		for pt in r:
			rh3 = maxf(rh3, _text_size(String(pt[0]), int(pt[1])).y)
		if OS.get_cmdline_user_args().has("--huddbg"):
			var _rw9 := 0.0
			for _pt9 in r:
				_rw9 += _text_size(String(_pt9[0]), int(_pt9[1])).x + 10.0
			var _end9: float = _info_panel.position.x + _info_panel.size.x - 17.0
			print("INFOROW drawn_w=", snappedf(_rw9, 0.1), " end_x=", snappedf(_end9, 0.1), " start_x=", snappedf(_end9 - _rw9, 0.1), " canvas_w=", snappedf(dsize.x, 0.1), " fits=", (_end9 - _rw9) >= 0.0)
		_row_right(_info_panel.position.x + _info_panel.size.x - 17.0, ry + rh3 * 0.5, r)
		_lrects.append(Rect2(_info_panel.position.x, ry, _info_panel.size.x, rh3))
		ry += rh3 + _lgap
	if OS.get_cmdline_user_args().has("--huddbg"):
		var _gs: Array = []
		var _min_gap := 9999.0
		for i2 in range(1, _lrects.size()):
			var g2: float = (_lrects[i2] as Rect2).position.y - ((_lrects[i2 - 1] as Rect2).position.y + (_lrects[i2 - 1] as Rect2).size.y)
			_min_gap = minf(_min_gap, g2)
			_gs.append(snappedf(g2, 0.1))
		var _last: Rect2 = _lrects[_lrects.size() - 1] if _lrects.size() > 0 else Rect2()
		print("INFOLINES n=", _lrects.size(), " panel=", _info_panel, " rects=", _lrects, " gaps=", _gs,
			" min_gap=", snappedf(_min_gap, 0.1), " text_bottom=", snappedf(_last.position.y + _last.size.y, 0.1),
			" inside=", (_last.position.y + _last.size.y) <= (_info_panel.position.y + _info_panel.size.y))
	if Engine.has_meta("show_fps") and bool(Engine.get_meta("show_fps")):
		var fps_i := Engine.get_frames_per_second()
		var fcol := Color(0.55, 1.0, 0.45) if fps_i >= 30 else Color(1.0, 0.78, 0.25)
		_text(Vector2(dsize.x - 176.0, 262.0), "%d إطار" % fps_i, 46, fcol)
	if OS.get_cmdline_user_args().has("--dbg"):
		_text(Vector2(24, 130), "إطارات %d  |  رسم %d  |  أجسام %d" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)], 16, Color(0.75, 1.0, 0.75))
	# 22-12: السجل بقى سطر واحد بس (آخر حدث) بلوحة على قد النص — كان ٤ سطور صغيرة متلزقة
	if feed.size() > 0:
		var fe = feed[0]
		var fa: float = clamp(fe["left"], 0.0, 1.0)
		var ftxt := String(fe["t"])
		var fsz := _text_size(ftxt, 26)
		# 22-12: سطر الدائرة بيتكتب عند y=80 — سجل القتل بيتحط تحته عشان ما يتداخلش معاه
		# 23-12 (main ١:٥١): السجل كان ملزوق في شريط الصحة. بقى تحت بلوك المعلومات + ٦.
		# 23-12 (main ٢:١٠): السجل كان في نص الشاشة فوق اللاعب (٤٣٪ من الارتفاع).
		# بقى فوق خالص في المساحة الحرة بين بلوك المعلومات والميني ماب.
		# ٢٦-١٢ (شكوى مهند: «خط حُسم متراكب على سطر الأحياء/شنطة»): القياس على ٨٤٤×٣٩٠
		# طلع بلوك المعلومات آخره ١٣٢ والسجل كان بيبدأ ١٣٨ (٦ بكسل بس) وحشوه الأفقي ٧٦
		# كان بيخلي الصندوق أعرض من النص بكتير فبيبان راكب على اللي فوقه.
		# بقى: ١٠ بكسل فراغ رأسي مقاس + حشو أفقي ٢٤ بدل ٧٦.
		var fpos := Vector2(24.0, _info_panel.position.y + _info_panel.size.y + 10.0)
		print("HUD_FEEDRECT panel_y=", snappedf(_info_panel.position.y, 0.1), " panel_h=", snappedf(_info_panel.size.y, 0.1),
			" feed_y=", snappedf(fpos.y, 0.1), " feed_h=", snappedf(fsz.y + 12.0, 0.1))
		# 22-12: الحشو زاد من ٤٤ لـ٧٦ — النص العربي بالحدود كان بيتقص من الشمال
		var frect := Rect2(fpos.x, fpos.y, fsz.x + 24.0, fsz.y + 12.0)
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = Color(0.03, 0.04, 0.06, 0.92 * fa)
		fsb.set_corner_radius_all(10)
		draw_style_box(fsb, frect)
		_text(Vector2(frect.position.x + 12.0, frect.position.y + 6.0), ftxt, 26, Color(1.0, 0.90, 0.62, fa), false)
	# 22-12: الدائرة على مراحل — الكلمة والرقم رسمتين مستقلتين عشان الرقم ما يتقلبش
	var zone_line = "بتضيق" if game.shrinking else "بعد"
	var stage_num := "%d من %d" % [mini(game.zone_stage + 1, game.RADII.size()), game.RADII.size()]
	var zc_lab := Color(0.78, 0.90, 1.0)
	# 22-12 (طلب main ٥:٣٣): «الدائرة | من ٦ · بعد ٥ ث» مش جملة. بقت «الدائرة بعد ٥ ث» و«آخر دائرة» في النهاية.
	var zparts: Array = [["الدائرة", 34, zc_lab]]
	if game.zone_stage + 1 < game.RADII.size():
		zparts.append([zone_line, 34, zc_lab])
		zparts.append([str(int(ceil(game.zone_timer))), 34, Color(1, 1, 1)])
		zparts.append(["ث", 34, zc_lab])
	else:
		zparts.append(["آخر دائرة", 34, zc_lab])
	var zw := 0.0
	var zh := 0.0
	for zp in zparts:
		var zpsz := _text_size(String(zp[0]), int(zp[1]))
		zw += zpsz.x + 8.0
		zh = maxf(zh, zpsz.y)
	# 23-12 (main ٩:٥٤): الفواصل والهوامش بقت بالبكسل الحقيقي مش ببكسل المرجع —
	# على ٣٩٠ عرض المقياس ~٠٫٤٦ ففاصل ٨ مرجعي كان بيطلع ٣٫٧ حقيقي، والهامش ١٤
	# كان بيطلع ٦ (البانر كان لازق في الحرف). g = ٨ بكسل حقيقي، mx = ٨ على الأقل.
	var _hsc: float = maxf(_real_scale(), 0.01)
	var _g: float = 8.0 / _hsc
	var _mx: float = _mg()
	var _info_bottom: float = _info_panel.position.y + _info_panel.size.y
	var _outside: bool = Vector2(p.position.x, p.position.z).distance_to(game.zone_center) > game.zone_radius and p.air == "ground"
	if OS.get_cmdline_user_args().has("--hudwarn"):
		_outside = true
	var _dps_b: int = int(1.0 + float(game.zone_stage) * 2.0)
	var _wmsg: String = "إنت خارج الدائرة! بتخسر " + ar_digits(str(_dps_b)) + " صحة في الثانية"
	var _banner_h: float = 0.0
	if _outside:
		_banner_h = _text_size(_wmsg, 34).y + 12.0
	# الترتيب من فوق لتحت: المعلومات · سجل القتل · البانر · الدائرة — كل فاصل ٨ حقيقي
	var _y: float = _info_bottom
	if feed.size() > 0:
		# ٢٦-١٢ (قياس HUD_OVERLAP pairs=1): المحجوز لسجل القتل كان ٣٨+٦ = ٤٤ بكسل،
		# والصندوق المرسوم فعليًا ارتفاعه = ارتفاع النص + ١٢ (٥٣ على ٨٤٤×٤٥٧).
		# بقى المحجوز = نفس الارتفاع المرسوم + ٦.
		_y += 6.0 + _text_size(String(feed[0]["t"]), 26).y + 12.0
	_y += _g
	var _banner_y: float = _y
	if _outside:
		_y += _banner_h + _g
	var zy: float = _y
	var zr := Rect2(_mx, zy, minf(zw + 64.0, dsize.x - _mx * 2.0), zh + 12.0)
	_circle_rect = zr
	if OS.get_cmdline_user_args().has("--hudmeas") and not _hudmeas_done:
		_hudmeas_done = true
		var _jw := ""
		for _zp3 in zparts:
			_jw += String(_zp3[0]) + " "
		var _tw: float = _text_size(_jw.strip_edges(), 34).x
		print("HUDZONE zw=", snappedf(zw, 0.1), " text_w=", snappedf(_tw, 0.1), " rect=", zr,
			" slack_right=", snappedf(zr.size.x - 14.0 - _tw, 0.1), " vw=", size.x, " vh=", size.y)
	_panel(zr, 0.66, 10)
	_row_right(zr.position.x + zr.size.x - 14.0, zr.position.y + zr.size.y * 0.5, zparts)
	if (Vector2(p.position.x, p.position.z).distance_to(game.zone_center) > game.zone_radius and p.air == "ground") or OS.get_cmdline_user_args().has("--warnforce"):
		var dps := int(1.0 + float(game.zone_stage) * 2.0)
		# 22-12 (عيب مظاهر مقيس): التحذير كان أحمر على رمل بيج — مش مقروء، وبيركب على
		# اللوحة العلوية. بقى على لوحة داكنة ونص فاتح، وتحت شريط الدائرة على طول.
		var wmsg := "إنت خارج الدائرة! بتخسر " + ar_digits(str(dps)) + " صحة في الثانية"
		var wsz := _text_size(wmsg, 34)
		# 23-12 (main ٨:٠٥): المساحة الوحيدة الفاضية فعلًا: بين بلوك المعلومات (لحد ١٤٩)
		# وشريط الدائرة (من ٢٠٢). يمين الشاشة فيه الأزرار، وتحت فيه شريط الصحة.
		# 23-12 (main ١١:٤٧، قياس المراجع): البانر كان بيقع فوق شريط الصحة بالظبط —
		# نسبة البكسلات الخضرا في منطقة الشريط نزلت من 31.93٪ لـ0.79٪ في كادر التحذير.
		# المعيار الجديد: منطقة الشريط ظاهرة 100٪ من الوقت. البانر بقى فوق الشريط
		# بفاصل ٨ بكسل حقيقي، فمستطيله ما بيلمسش مستطيل الشريط أبدًا.
		var _hp_top: float = _hp_bar_y()
		# ٣٠-١٢ (كادر 844×390: البانر الأصفر كان فوق صندوق «الدائرة» ومقطوع):
		# المكان كان بيتحسب من شريط الصحة لفوق، وبعدها بيتزقّ ضد الميني ماب واللوحة
		# والدايرة بالتبادل فبيرجع يتراكب. المكان بقى هو النطاق المحجوز `_banner_y`
		# اللي التخطيط حجزه أصلًا بين اللوحة العلوية وصندوق الدائرة.
		var wy: float = _banner_y
		var wrect := Rect2(_mx, wy, minf(wsz.x + 36.0, dsize.x - _mx * 2.0), wsz.y + 12.0)
		# البانر الذهبي ما يركبش على الميني ماب ولا على شريط الدائرة
		if wrect.intersects(_map_rect()):
			var _mr: Rect2 = _map_rect()
			wy = _mr.position.y + _mr.size.y + _g
			wrect = Rect2(_mx, wy, wrect.size.x, wrect.size.y)
		# 24-12 (main ١:١٣): بعد ما البانر ينزل تحت الميني ماب كان بيركب على شريط الصحة.
		# قاعدة: مستطيل البانر ما يلمسش مستطيل الشريط — فاصل ٦ بكسل على الأقل.
		var _hpr2 := Rect2(_ammo_rect().position.x + 22, _hp_top, minf(250.0, size.x * 0.52), 18.0)
		if wrect.intersects(_hpr2):
			wy = _hpr2.position.y - wrect.size.y - 6.0
			wrect = Rect2(_mx, wy, wrect.size.x, wrect.size.y)
		# 24-12: البانر ما يركبش على بلوك المعلومات كمان — ينزل تحته بفاصل ٦
		var _ip2: Rect2 = _info_rect()
		if wrect.intersects(_ip2):
			wy = _ip2.position.y + _ip2.size.y + 6.0
			wrect = Rect2(_mx, wy, wrect.size.x, wrect.size.y)
		# وما يركبش على لوحة الدائرة كمان
		if _circle_rect.size.y > 0.0 and wrect.intersects(_circle_rect):
			wy = _circle_rect.position.y - wrect.size.y - 6.0
			wrect = Rect2(_mx, wy, wrect.size.x, wrect.size.y)
		if OS.get_cmdline_user_args().has("--hudwarn"):
			print("WARNBOX info=", _ip2, " circle=", _circle_rect, " info_overlap=", wrect.intersects(_ip2), " circle_overlap=", (wrect.intersects(_circle_rect) if _circle_rect.size.y > 0.0 else false))
		if OS.get_cmdline_user_args().has("--hudwarn"):
			var _hpr := Rect2(_ammo_rect().position.x + 22, _hp_top, minf(250.0, size.x * 0.52), 18.0)
			print("WARNBOX banner=", wrect, " hpbar=", _hpr, " overlap=", wrect.intersects(_hpr), " gap=", snappedf(_hpr.position.y - (wrect.position.y + wrect.size.y), 0.1))
		_panel(wrect, 0.8, 10)
		# 24-12 (main ٦:١٨): النص كان ١٨ وحدة = ~٨ بكسل حقيقي على ٣٩٠ ⇒ مش مقروء
		# (المراجع قراه «اتو جهز لتحرك اصحك الحقيبة» وهو سليم أصلًا). بقى ٣٤.
		_text(Vector2(wrect.position.x + 18.0, wy + wrect.size.y * 0.5 + 11.0), wmsg, 34, Color(1, 0.94, 0.78))

	if OS.get_cmdline_user_args().has("--huddbg"):
		var tot5 := 0.0
		var live5 := 0
		for b5 in BUTTONS:
			if not _btn_live(b5[0], p):
				continue
			live5 += 1
			var r5: float = btn_r(b5)
			tot5 += PI * r5 * r5
			var c5b: Vector2 = btn_pos(b5)
			# 23-12: التدقيق بقى بيحوّل للمرجع 844x390 على المحورين — قبل كده كان
			# بيستخدم معامل العرض للاتنين، فكان غلط على أي مقاس مش 844x390.
			var vw5: float = size.x / _hs()
			var vh5: float = size.y / _hs()
			var scx: float = 844.0 / maxf(vw5, 1.0)
			var scy: float = 390.0 / maxf(vh5, 1.0)
			var rx5: float = (c5b.x - r5) * scx
			var ry5: float = (c5b.y - r5) * scy
			var rw5: float = 2.0 * r5 * scx
			var rh5: float = 2.0 * r5 * scy
			var above: bool = (ry5 + rh5) <= 326.0
			var inR: bool = rx5 >= 550.0 and above and (rx5 + rw5) <= 844.0
			var inL: bool = (rx5 + rw5) <= 294.0 and above
			print("HUDDBG btn ", b5[0], " screen_rect=(", snappedf(rx5,1), ",", snappedf(ry5,1), ",", snappedf(rw5,1), "x", snappedf(rh5,1), ") bottom=", snappedf(ry5+rh5,1), " above_strip=", above, " zone=", ("right" if inR else ("left" if inL else "OUT")))
		var mind := 9999.0
		var mind_ids := ""
		var live_rects: Array = []
		for b1 in BUTTONS:
			if not _btn_live(String(b1[0]), p):
				continue
			var c1: Vector2 = btn_pos(b1)
			var r1: float = btn_r(b1)
			live_rects.append([String(b1[0]), Rect2(c1 - Vector2(r1, r1), Vector2(r1, r1) * 2.0)])
			for b2 in BUTTONS:
				if String(b2[0]) <= String(b1[0]) or not _btn_live(String(b2[0]), p):
					continue
				var c2: Vector2 = btn_pos(b2)
				var gap: float = c1.distance_to(c2) - r1 - btn_r(b2)
				if gap < mind:
					mind = gap
					mind_ids = String(b1[0]) + "-" + String(b2[0])
		var hits := 0
		# ٣٠-١٢ (كادر 844×390، HUDGATE pairs=146 على زوج واحد): العدّاد كان بيقارن
		# مستطيلات الأزرار، ودواير نصف قطرها ٣١ ومراكزها ٧٤ بعيد مش بتتقاطع لكن
		# مستطيليها بيتقاطعوا في الركن ⇒ تراكب وهمي ٤ بكسل. الزرار زرار دايرة،
		# فالمقارنة بينهم بقت بالمسافة (r1+r2) زي ما الرسم بيعمل. اللوحات مستطيلات فعلاً.
		var prs: Array = [["info", _info_panel, 0.0], ["circle", _circle_rect, 0.0], ["hp", Rect2(_ammo_rect().position.x + 22, _hp_bar_y(), 250.0, 30.0), 0.0], ["map", _map_rect(), 0.0], ["ammo", Rect2(0, size.y - 78.0, size.x, 78.0), 0.0]]
		for lr in live_rects:
			prs.append([lr[0], lr[1], (lr[1] as Rect2).size.x * 0.5])
		for i1 in prs.size():
			for i2 in range(i1 + 1, prs.size()):
				var ra: Rect2 = prs[i1][1]
				var rb: Rect2 = prs[i2][1]
				if ra.size.x <= 0.0 or rb.size.x <= 0.0:
					continue
				var radu: float = float(prs[i1][2])
				var rbdu: float = float(prs[i2][2])
				if radu > 0.0 and rbdu > 0.0:
					var dd: float = ra.get_center().distance_to(rb.get_center())
					if dd < radu + rbdu:
						hits += 1
						print("HUD_OVERLAP ", prs[i1][0], " x ", prs[i2][0], " circle_gap=", snappedf(dd - radu - rbdu, 0.1), " ", ra, " ", rb)
				elif ra.intersects(rb):
					hits += 1
					var _ov2 := ra.intersection(rb)
					var _oa2: float = maxf(_ov2.size.x, 0.0) * maxf(_ov2.size.y, 0.0)
					var _ma2: float = minf(ra.size.x * ra.size.y, rb.size.x * rb.size.y)
					print("HUD_OVERLAP ", prs[i1][0], " x ", prs[i2][0], " cov=", snappedf(100.0 * _oa2 / maxf(_ma2, 1.0), 0.1), "% ", ra, " ", rb)
		print("HUDDBG buttons live=", live5, " area=", snappedf(tot5, 0), " of_canvas=", snappedf(tot5 / maxf(size.x * size.y, 1.0) * 100.0, 1), "% min_gap_px=", snappedf(mind, 0.1), " pair=", mind_ids, " overlaps=", hits, " canvas=", size)
		var rr := [["info", _info_panel], ["zone", zr], ["ammo", _ammo_rect_cache]]
		for i5 in range(rr.size()):
			print("HUDDBG rect ", rr[i5][0], " = ", rr[i5][1])
			for j5 in range(i5 + 1, rr.size()):
				var A: Rect2 = rr[i5][1]
				var B: Rect2 = rr[j5][1]
				var inter := A.intersection(B)
				var ov := inter.size.x > 0.0 and inter.size.y > 0.0
				print("HUDDBG overlap ", rr[i5][0], "/", rr[j5][0], " = ", ov, " area=", snappedf(inter.size.x * inter.size.y, 1))
	_draw_map(p)
	# ٢٤-١٢ (بند ١٣٦): طبقة السكواد — تُبنى من game.fighters مرة واحدة، والرسم في وحدة مستقلة
	if _squad == null:
		_squad = load("res://scripts/squad_marks.gd").new()
		var _me: Node3D = p as Node3D
		_squad.build(game.fighters, _me)
		print("SQUAD members=", _squad.count(), " fighters=", game.fighters.size())
	# 26-12 (main ٢:٠٥ م): «البلوك اللي فوق يمين ده ديبج داخلي، شيله من الشاشة نهائيًا».
	# الكود باقي زي ما هو (مفيش مسح) — الرسم بس اتقفل بالفلاج ده.
	if SHOW_SQUAD_PANEL and _squad != null and _squad.count() > 0:
		# 25-12 (main، مقيس ٦٠٤×١٢٨٠): اللوحة كانت ٣٩٠ وحدة ثابتة (٢٧٩ بكسل) والاسم على
		# حرفها اليمين والحالة على حرفها الشمال — الفراغ بينهم ١٥٠ بكسل، فالكادر بيقرا
		# «إنت        حي ٩٠» كأنه نص متمدد بكشيدة. مفيش أي تمديد نص في الكود
		# (tp.width = -١) — العيب كان عرض اللوحة. بقت على قد محتوى أوسع صف + حشو.
		var _pw_fit: float = 200.0
		for _m5 in _squad.members:
			var _nw5: float = _text_size(str(_m5["name"]), 34).x
			var _sw5: float = _text_size(ar_digits(_squad.state_text(_m5)), 30).x
			_pw_fit = maxf(_pw_fit, _nw5 * 0.5 + _sw5 * 1.5 + 82.0)
		var _pw: float = minf(_pw_fit, size.x - _mg() * 2.0)
		var _ph: float = 36.0 * float(_squad.count())
		# ٢٤-١٢ (main ٦:٣٣): اللوحة تحت الميني-ماب على اليمين — أرضية فاضية
		var _mr3 := _map_rect()
		var _pr := Rect2(_mr3.end.x - _pw, maxf(_mr3.end.y, 128.0) + 10.0, _pw, _ph)
		# 25-12 (main، عيب مقيس D-003): على 720×360 اللوحة كانت بتتقاطع مع بلوك المعلومات
		# (٦٧٫٦×٨) ومع الكروس هير (٢٨×١٢). بقت تتنزّل لحد ما تبعد عن الاتنين، وتتحصر
		# فوق بلوك الذخيرة، وما تخرجش من الشاشة على الشمال.
		var _cxb := Rect2(mid - Vector2(20.0, 20.0), Vector2(40.0, 40.0))
		for _k in 4:
			if _pr.intersects(Rect2(_info_panel.position, _info_panel.size)):
				_pr.position.y = _info_panel.position.y + _info_panel.size.y + 8.0
			if _pr.intersects(_cxb):
				_pr.position.y = _cxb.end.y + 8.0
			if _circle_rect.size.y > 1.0 and _pr.intersects(_circle_rect):
				_pr.position.y = _circle_rect.position.y + _circle_rect.size.y + 8.0
		var _ammo_top_s: float = size.y - 92.0
		if _pr.position.y + _pr.size.y > _ammo_top_s - 8.0:
			_pr.position.y = _ammo_top_s - 8.0 - _pr.size.y
		if _pr.position.x < 8.0:
			_pr.position.x = 8.0
		print("SQUADPANEL pr=", _pr, " size=", size, " hs=", _hs(), " info=", _info_panel, " dsize=", dsize)
		var _tf := func(xr: float, yc: float, txt: String, fs2: int, col2: Color) -> void:
			var w2: float = _text_size(txt, fs2).x
			_text_vc(yc, xr - w2 * 0.5, txt, fs2, col2, false, -1.0)
		_squad_rect = _pr
		_squad.draw_panel(self, _pr, _ar_font_get(), 32, ar_digits, _tf, _sq_text_l)

	# 24-12 (main ٥:١٩): كادر vc97 قاس البانر فوق لوحة «أحياء/شنطة» (البانر ١٢..١٠١، اللوحة ١٤..١٤٩
	# ⇒ تغطية ٨٧ بكسل). السبب: لو اللوحة لسه مش مقاسة، الكود كان بيرجع لـmsg_y=22 بدل ما يستنى.
	# بقى: منرسمش البانر خالص لحد ما اللوحة تبقى مقاسة — مستحيل يقع فوقها.
	if message_left > 0.0 and _info_panel.size.y > 1.0:
		# نص الرسالة: أكبر + لوحة غامقة تحته عشان يبان على السما الفاتحة
		var fs: int = 46
		var tp2 := TextParagraph.new()
		tp2.width = -1.0
		tp2.direction = TextServer.DIRECTION_AUTO
		tp2.add_string(message, _ar_font_get(), fs)
		var sz2 := tp2.get_size()
		# 22-12 (طلب main ٥:٢٩): الرسالة كانت بتتراكب مع اللوحة العلوية (١٨→٩١). بقت تحت شريط الدائرة (ينتهي ١٤٥).
		# 23-12 (main ١:٥١): «الحقيبة مليانة» كانت في نص الشاشة وبتغطي اللاعب.
		# بقت في التلت العلوي (٣٠٪ من الارتفاع) وحجمها أصغر.
		# 23-12 (تصحيح مقياس): الكانفس 390×844 والرسم من غير تحجيم ⇒ 26 وحدة = 26 بكسل
		# حقيقي، والمراجع طلب ≤20. بقى 19 بكسل.
		fs = 24
		# 23-12 (main ٢:١٠): كان في عيب — اللوحة الغامقة بتترسم عند msg_y والنص نفسه عند size.y-214،
		# فالنص كان بيطلع في نص الشاشة (١٧٦ من ٣٩٠ = ٤٥٪) واللوحة في التلت العلوي. بقى الاتنين فوق خالص.
		# 23-12 (main ٩:٤٥): «الحقيبة مليانة» كانت في التلت العلوي وطرفها الشمال تحت لوحة
		# المعلومات (اللي بيخلص عند ~٢٥٥ بكسل أفقيًا) ⇒ باينة مقطوعة. بقت تحت، فوق شريط
		# السلاح، في نص المساحة الفاضية بين لوحة المعلومات (تنتهي ٢٢٣) وشريط السلاح (٢٧٢).
		# 24-12 (عيب مقيس في كادر hud390): الصندوق كان ثابت على ٢٢ واللوحة العلوية
		# بتبدأ من ١٨ ⇒ الكلمة الذهبية كانت بتغطي «قتلى ٠» في أول سطر.
		# بقى تحت اللوحة بفاصل ٨ بكسل حقيقي محوّل لفضاء الكانفس.
		var _msg_gap: float = 8.0 / maxf(_real_scale(), 0.01)
		var msg_y: float = 22.0
		var _below: float = 0.0
		if _info_panel.size.y > 1.0:
			_below = _info_panel.position.y + _info_panel.size.y
		# 24-12: النزول تحت اللوحة لوحده خلّى الصندوق يلمس شريط «الدائرة بعد …».
		# بقى تحت أطول الاتنين (اللوحة أو شريط الدائرة) + الفاصل.
		if _circle_rect.size.y > 1.0:
			_below = maxf(_below, _circle_rect.position.y + _circle_rect.size.y)
		if _below > 0.0:
			msg_y = _below + _msg_gap + 10.0
		# 23-12 (main ٩:٥٤): الصندوق كان بيبدأ عند ٢٥٠ ولوحة المعلومات بتخلص عند ٢٥٥
		# ⇒ مدفون تحتها. بقى بفاصل ٨ حقيقي عن اللوحة مهما كان المقاس.
		# 23-12 (main ١١:٥٠، عيب مقيس): الإشعار الأصفر كان في وسط الشاشة فوق اللاعب
		# وبحجم أكبر من أي عنصر. بقى في مكان ثابت: تحت لوحة المعلومات على الشمال
		# (اللاعب في النص، فمش بيتغطى)، بحجم 26 وحدة = 12px حقيقي على 390، وبيختفي بعد ثانيتين.
		# 25-12 (main، عيب مقيس D-002): البانر كان بيتحسب من اللوحة/الدائرة بس، وعلى
		# 720×360 و٦٤٠×٣٦٠ بيقع فوق شريط الصحة. القاعدة الجديدة: البانر بيتحصر بين
		# آخر عنصر علوي (اللوحة أو شريط الدائرة) وشريط الصحة. لو المساحة مش كفاية
		# للوحة الغامقة، النص بيترسم لوحده من غير لوحة — التراكب ممنوع، والقراءة أهم.
		var _hp_top_m: float = _hp_bar_y()
		var _th: float = _text_size(message, fs).y
		var _mbox_h: float = _th + 20.0
		var _top_limit: float = _info_panel.position.y + _info_panel.size.y
		if _circle_rect.size.y > 1.0:
			_top_limit = maxf(_top_limit, _circle_rect.position.y + _circle_rect.size.y)
		# 26-12 (بوابة التراكب، مقيس): _hp_bar_y جوه لوحة الذخيرة، فالبانر كان بينزل
		# لـ288 ويلامس حرف اللوحة (232+57=289) ⇒ زوج ammo x msg. الحد بقى حرف اللوحة نفسها.
		var _bot_limit: float = minf(_hp_top_m, _ammo_rect_cache.position.y) - 6.0
		var _draw_panel_bg: bool = (_bot_limit - _top_limit) >= (_mbox_h + 4.0)
		if _draw_panel_bg:
			msg_y = clampf(_top_limit + 4.0 + 10.0, _top_limit + 10.0, _bot_limit - _mbox_h + 10.0)
		else:
			_mbox_h = _th
			msg_y = clampf((_top_limit + _bot_limit) * 0.5 - _th * 0.5 + 10.0, _top_limit + 10.0, _bot_limit - _th + 10.0)
		var _mbx: float = _mx
		# 25-12: على ٦٤٠×٣٦٠ لوحة السكواد بتقع على نفس ارتفاع البانر — البانر بيتقصّر
		# لحد حرفها الشمال بدل ما يتراكب معاها.
		var _bw: float = minf(sz2.x + 52.0, dsize.x - _mx * 2.0)
		if _squad_rect.size.y > 1.0 and msg_y - 10.0 + _mbox_h > _squad_rect.position.y and msg_y - 10.0 < _squad_rect.position.y + _squad_rect.size.y:
			_bw = minf(_bw, _squad_rect.position.x - _mx - 8.0)
		var mbox := Rect2(Vector2(_mbx, msg_y - 10.0), Vector2(maxf(_bw, 60.0), _mbox_h))
		# 26-12 (بوابة التراكب): ضمان هندسي — البانر مينزلش على لوحة الذخيرة ولا شريط الصحة،
		# مهما كانت الأرقام اللي فوق. بيتزح لفوق، ولو مفيش مساحة بيفضل عند الحد العلوي.
		var _max_bottom: float = minf(_hp_bar_y(), _ammo_rect_cache.position.y) - 4.0
		if mbox.end.y > _max_bottom:
			mbox.position.y = maxf(_top_limit + 2.0, _max_bottom - mbox.size.y)
		if mbox.end.y > _max_bottom:
			# 26-12 (مقيس): المساحة بين شريط الدائرة (ينتهي ٢٧٢) ولوحة الذخيرة (تبدأ ٢٨٨)
			# = ١٢ وحدة، والباكس ٣٧ ⇒ مستحيل يقف فيها. البانر بيتحط على يمين شريط
			# الدائرة في نفس الشريط الرأسي، بعرض محدود عشان ما يوصلش للميني-ماب.
			var _rx: float = maxf(_circle_rect.position.x + _circle_rect.size.x + 8.0, _mx + 300.0)
			var _rw: float = minf(minf(dsize.x - _rx - 24.0, 300.0), mbox.size.x)
			if _rw >= 160.0:
				mbox = Rect2(Vector2(_rx, maxf(_circle_rect.position.y, _info_panel.position.y)), Vector2(_rw, _mbox_h))
		_msg_rect = mbox
		if _draw_panel_bg:
			_panel(mbox, 0.62, 10)
		if OS.get_cmdline_user_args().has("--huddbg"):
			print("BADGEBOX mbox=", mbox, " info=", _info_panel, " circle=", _circle_rect,
				" gap_info_real_px=", snappedf((mbox.position.y - (_info_panel.position.y + _info_panel.size.y)) * _real_scale(), 0.1),
				" gap_circle_real_px=", snappedf((mbox.position.y - (_circle_rect.position.y + _circle_rect.size.y)) * _real_scale(), 0.1))
		_text(Vector2(mbox.position.x + 18.0, mbox.position.y + mbox.size.y * 0.5), message, fs, Color(1, 0.92, 0.55), false, 0.0)
	if p.air == "ground" and not p.dead:
		var item = game.loot_in_reach(p.global_position)
		if item != null:
			_text(Vector2(mid.x, mid.y + 70), "افتح «" + game.loot_title(item["kind"]) + "»", 26, Color.WHITE, true)

	if touch and not game.over and not p.dead:
		# ٢٨-١٢ (مهند): كان ٣ مستطيلات سودة متراكبة بـ٥٪ ⇒ حواف حادة باينة زي «مستطيل أبيض
		# فوق الأرض» في كل كادر. بقى تدرّج ناعم على محورين: مفيش حافة أصلًا، والقراية لسه واضحة.
		var c0 := Vector2(dsize.x - 330, dsize.y - 430)
		var c1 := Vector2(dsize.x, dsize.y)
		var _sw2: float = maxf(c1.x - c0.x, 1.0)
		var _sh2: float = maxf(c1.y - c0.y, 1.0)
		var _cells := 12
		for _iy in _cells:
			for _ix in _cells:
				var _tx: float = (float(_ix) + 0.5) / float(_cells)
				var _ty: float = (float(_iy) + 0.5) / float(_cells)
				var _aa: float = 0.36 * pow(_ty, 1.7) * pow(_tx, 1.1)
				if _aa < 0.004:
					continue
				# ٢٩-١٢ (main ٥:٤٨): خلية السجل من Kenney بدل draw_rect (الأرشيف تحت).
				var _kf := _kt("Grey/Default/button_rectangle_depth_flat.png")
				var _kr := Rect2(c0.x + _sw2 * float(_ix) / float(_cells), c0.y + _sh2 * float(_iy) / float(_cells),
					_sw2 / float(_cells) + 1.0, _sh2 / float(_cells) + 1.0)
				if _kf != null:
					draw_texture_rect(_kf, _kr, false, Color(0, 0, 0, _aa))
				else:
					draw_rect(_kr, Color(0, 0, 0, _aa))
		for b in BUTTONS:
			if not _btn_live(b[0], p):
				continue
			var at = btn_pos(b)
			var br: float = btn_r(b)
			# ٢٩-١٢ (main ٥:٤٦): رجعنا للأصل — الزرار بياخد صورته من Kenney نفسها
			# (`button_round_depth_flat.png`، ٦٤×٦٤، قرص مليان) مش دايرة مرسومة بالكود.
			var bt := _kt("Grey/Default/button_round_depth_flat.png")
			# ٣٠-١٢ (طلب main: «الخلفية المليانة رجعت ولا لأ؟»): الرقم اللي بيحكم على
			# خلفية الزرار هو اللي بيترسم فعلاً — لا الأيقونة ولا `area=9.0%`.
			# fill_alpha = شفافية التعبئة اللي بترسم، fill_area_px = مساحة القرص المليان،
			# bg_texture = هل تكستشر Kenney اتحمّل ولا الكود رجع للرسم القديم،
			# ring_only = مفيش تعبئة (حلقة بس) — ده اللي مهند شافه بعينه.
			if OS.get_cmdline_user_args().has("--huddbg") and not _btn_fill_dbg_done:
				var fa_m: float = 0.80 if bt != null else 0.46
				print("HUD_BTN name=", String(b[0]), " r=", snappedf(br, 0.1),
					" bg_texture=", ("kenney" if bt != null else "null"),
					" fill_alpha=", snappedf(fa_m, 0.01),
					" fill_area_px=", int(PI * br * br),
					" ring_only=", (fa_m < 0.1))
			if bt != null:
				draw_texture_rect(bt, Rect2(at - Vector2(br, br), Vector2(br * 2.0, br * 2.0)), false, Color(0.10, 0.11, 0.12, 0.80))
			else:
				draw_circle(at, br, Color(0, 0, 0, 0.46))
				draw_arc(at, br, 0, TAU, 40, Color(1, 1, 1, 0.78), 3.0)
			# 22-12 (ملاحظة main ٥:٤١): «تغيير السلاح» كان بيطلع برّه دايرة ٣٢px (١١٢ مقابل ٦٤).
			# الخط بيصغر أوتوماتيك لحد ما النص يدخل جوه ٨٦٪ من قطر الدايرة.
			# ٢٤-١٢: على الموبايل مفيش «مسافة». أثناء الطيارة زر «قفز» بيبقى هو زر النزول وبيتسمى «انزل».
			var lbl: String = b[3]
			if b[0] == "jump" and p != null and p.air == "plane":
				lbl = "انزل"
			# 28-12 (مهند): لما يكون في صندوق في المتناول، زرار الالتقاط بيتسمى «افتح».
			if b[0] == "pickup" and p != null and not p.dead and game != null and game.loot_in_reach(p.global_position) != null:
				lbl = "افتح"
			_hud_btn_area += PI * br * br
			_hud_btn_n += 1
			_hud_btn_c.append([at, br])
			var lw: float = _text_size(lbl, 24).x
			var lfs: float = clampf(24.0 * (btn_r(b) * 2.0 * 0.86) / maxf(lw, 1.0), 12.0, 24.0)
			_text(at + Vector2(0, lfs * 0.33), lbl, lfs, Color.WHITE, true, 2.4)
		_btn_fill_dbg_done = true
		if not _hud_area_reported and _hud_btn_area > 0.0:
			_hud_area_reported = true
			var _sw: float = size.x * size.y
			print("HUDAREA btn_px=", int(_hud_btn_area), " screen_px=", int(_sw), " pct=", snappedf(100.0 * _hud_btn_area / maxf(_sw, 1.0), 0.01), " n=", _hud_btn_n)
			# ٣٠-١٢ (main ٤:٤٠): تغطية منطقة التصويب — مستطيل متمركز ٥٠٪×٥٠٪ من الشاشة.
			# الشبكة ٨ بكسل: الرقم ±٠٫٢٪، وكفاية للحكم (الحد ٥٪).
			var _cw: float = size.x * 0.5
			var _ch: float = size.y * 0.5
			var _cx0: float = size.x * 0.5 - _cw * 0.5
			var _cy0: float = size.y * 0.5 - _ch * 0.5
			var _ccells := 0
			var _hit := 0
			var _step := 8.0
			var _gy := _cy0
			while _gy < _cy0 + _ch:
				var _gx := _cx0
				while _gx < _cx0 + _cw:
					_ccells += 1
					var _pt := Vector2(_gx + _step * 0.5, _gy + _step * 0.5)
					for _bc in _hud_btn_c:
						if _pt.distance_to(_bc[0]) <= float(_bc[1]):
							_hit += 1
							break
					_gx += _step
				_gy += _step
			var _cell_px: float = _step * _step
			print("HUDCENTER covered_px=", int(_hit * _cell_px), " center_px=", int(_cw * _ch), " pct=", snappedf(100.0 * float(_hit) / maxf(float(_ccells), 1.0), 0.01), " rect=", Vector2(_cw, _ch))
		# ٣٠-١٢ (main ٤:٣٩): عدّاد رسم العصا — عشان نعرف كام مرة بتترسم في الفريم.
		_joy_draws = 0
		if stick_finger >= 0:
			_joy_draws = 1
			print("JOYSTICK_DRAW finger=", stick_finger, " origin=", stick_origin, " r=80 alpha=0.45 vec=", stick_vec)
			# 23-12 (قاعدة «كل شئ بمصادره»): العصاية من Kenney — قاعدة دائرية + مقبض.
			var jb := _kt("Grey/Default/button_round_border.png")
			var jk := _kt("Grey/Default/button_round_depth_flat.png")
			if jb != null and jk != null:
				draw_texture_rect(jb, Rect2(stick_origin - Vector2(80, 80), Vector2(160, 160)), false, Color(1, 1, 1, 0.45))
				draw_texture_rect(jk, Rect2(stick_origin + stick_vec * 80.0 - Vector2(26, 26), Vector2(52, 52)), false, Color(1, 1, 1, 0.55))
			else:
				draw_arc(stick_origin, 80, 0, TAU, 40, Color(1, 1, 1, 0.5), 3.0)
				draw_circle(stick_origin + stick_vec * 80.0, 26, Color(1, 1, 1, 0.45))

	if p.dead and not game.over:
		# 22-12: كانت أبيض على نجيلة بدون لوحة — صعب تتقري
		var wtxt := "بتتفرج | شاشة النهاية بعد لحظات"
		var wsz := _text_size(wtxt, 24)
		# 22-12: الرسالة كانت بتترسم جوه لوحة الذخيرة (نفس الـy). بقت فوقها بمسافة محسوبة.
		# 22-12: كانت فوق لوحة الذخيرة فبتغطي جسم اللاعب — بقت تحت لوحات المعلومات فوق
		var wtop: float = _info_panel.position.y + _info_panel.size.y + 64.0
		_panel(Rect2(mid.x - wsz.x * 0.5 - 26.0, wtop, wsz.x + 52.0, wsz.y + 16.0), 0.62, 10)
		_text_vc(wtop + (wsz.y + 16.0) * 0.5, mid.x, wtxt, 24, Color(0.9, 0.93, 1.0), true)

	_draw_hp_bar(p)



# 24-12 (main ١:٥٨): شريط الصحة بيترسم آخر حاجة في _draw — ممنوع أي لوحة إشعار تغطيه.
func _draw_hp_bar(p) -> void:
	var ax := _ammo_rect()
	# 24-12: لو لوحة الدائرة نزلت تحت، الشريط ينزل تحتها — مش يترسم فوقها
	var bar_w: float = size.x * 0.38
	# 23-12: ax هي الشريط السفلي (dsize.y-78 .. dsize.y) ⇒ البار كان تحت الحرف السفلي. بقى فوقه.
	# 23-12 (main ١:١١): أزرار اللمس بقت تترسم على الشاشة، وشريط الصحة كان تحتها
	# («تبديل» و«المزيد» فوقه). اترفع لـy = ax.y - 106 ⇒ فوق كل الأزرار.
	# 23-12 (main ١:٢٢): الشريط يتحدد من نهاية بلوك «الدائرة» مش من شريط الذخيرة،
	# عشان التداخل يبقى صفر على أي مقاس شاشة.
	# 23-12 (main ١٢:٣٨): «بوكس السلاح ملزوق في شريط الصحة» — الفاصل كان ٤٠ وحدة
	# (١٨٫٥px) والنص جوه البوكس بيوصل لحد حرفه. بقى ٧٠ وحدة = ٣٢px فراغ مقاس.
	# 24-12 (قاعدة الحجم): خط «صحة» ورقمها بقوا ٢٦/٣٤ وحدة ⇒ الشريط لازم يبقى ٤٦ مش ٣٠
	# 24-12 (main ١:١٣): زي ببجي — شريط رفيع فوق شريط الذخيرة مباشرةً، مش شريط عريض في النص الشمال
	# 24-12: مصدر واحد للحساب — نفس _hp_bar_y() اللي البانر بيستخدمها، فالقياس والرسم ما يختلفوش
	var bar_y: float = _hp_bar_y()
	# 25-12 (main، مقيس ٦٠٤×١٢٨٠): الشريط كان ٨ وحدات = ٥٫٧ بكسل حقيقي، وشريط الدرع فوقه
	# ٤ وحدات = ٢٫٩ بكسل — «خط شعرة» مش شريط. بقى الصحة ١٠ وحدات (٧٫٢ بكسل) والدرع
	# ٩ وحدات (٦٫٤ بكسل) وبينهم فاصل ٨ وحدات (٥٫٧ بكسل) ⇒ الاتنين ≥٦ بكسل ومفصولين.
	# ٢٩-١٢ (main ٦:٢٠): شريط الصحة ٥٫٤ نقطة كان رفيع (١٨ وحدة × ٠٫٣ = ٥٫٤). بقى ٤٠ وحدة = ١٢ نقطة.
	var _h_units := 40.0
	var bar = Rect2(ax.position.x + 22, bar_y - (_h_units - 18.0), bar_w, _h_units)
	print("HUD_HEALTH h_units=", _h_units, " h_pt=", snappedf(_h_units * 0.3, 0.1), " prev_units=18 prev_pt=5.4")
	if OS.get_cmdline_user_args().has("--hudwarn"):
		var _cg: float = bar.position.y - (_circle_rect.position.y + _circle_rect.size.y)
		print("HPGAP bar_y=", snappedf(bar.position.y, 0.1), " circle_bottom=", snappedf(_circle_rect.position.y + _circle_rect.size.y, 0.1), " gap=", snappedf(_cg, 0.1))
	# ٣٠-١٢: البلوك اللي كان هنا اتشال — رقم الصحة بقى في البانل تحت (سطر _hp_right)،
	# ولو سيبناه فاضي كان بيكسر الملف كله (Expected indented block).
	# 23-12 (قاعدة «كل شئ بمصادره»): خلفية شريط الصحة والتعبئة بقت من Kenney بدل draw_rect.
	var bar_tex := _kt("Grey/Default/button_rectangle_depth_flat.png")
	if bar_tex != null:
		draw_texture_rect(bar_tex, bar, false, Color(0.05, 0.06, 0.07, 0.85))
		var fill := Rect2(bar.position, Vector2(bar_w * p.hp / 100.0, bar.size.y))
		if fill.size.x > 0.5:
			# ٢٩-١٢ (main ٣:٣٧): أحمر على غامق دايمًا + رقم الصحة جنبه
			draw_texture_rect(bar_tex, fill, false, Color(0.95, 0.18, 0.15))
	else:
		draw_rect(bar, Color(0, 0, 0, 0.72))
		draw_rect(Rect2(bar.position, Vector2(bar_w * p.hp / 100.0, bar.size.y)), Color(0.30, 0.63, 0.34) if p.hp > 30 else Color(0.86, 0.20, 0.18))
	if p.armor > 0.0:
		var ar2 := Rect2(bar.position - Vector2(0, 13), Vector2(bar_w * p.armor / 100.0, 9))
		if bar_tex != null:
			draw_texture_rect(bar_tex, ar2, false, Color(0.30, 0.65, 1.0, 0.95))
		else:
			draw_rect(ar2, Color(0.3, 0.65, 1.0))
	# 22-12 (ملاحظة main): «١٠٠ من ١٠٠» كان رقم من غير تسمية — الشريط بقى مكتوب عليه «صحة»
	# 23-12 (مراجع ١١:٤٢، بند ٥): خط الصحة كان 40px على الشاشة = 10.3٪ (المطلوب ≤24px).
	# 40px كانت من 28 وحدة × مقياس 1.43 ⇒ 17 وحدة = 24px بالظبط على 390.
	# 24-12: ليبل «صحة» اتشال — كان بيركب على الرقم، والشريط الرفيع مش محتاج ليبل
	# 23-12 (main ١١:٤٧): الشريط كان بيكتب «٩٩ من ١٠٠» وhp=100 — السبب int() بيقطع
	# الكسر لتحت (99.7 ⇒ 99). التقريب بقى roundi عشان 100 تبان 100.
	# 25-12 (main، مقيس): رقم الصحة كان متمركز على bar.y - 12 والنص ارتفاعه ٢٥،
	# فنازلته تحت أول بيكسل في الشريط (تداخل ٠٫٥ بكسل) والشريط كان بيقطع النص.
	# ورفعه فوق الشريط خلّى البانر (اللي بيقع فوق الشريط) يغطّيه على ٦٤٠/٧٢٠ —
	# المساحة بين شريط الدائرة والشريط مش كفاية لاتنين. الحل: الرقم جنب الشريط
	# على اليمين، على نفس خطه الرأسي: مش فوق الشريط ومش تحت البانر.
	# 26-12 (عيب مؤكد من تشغيل ٨٤٤×٣٩٠): الرقم كان ١٦ على الرمل من غير خلفية ⇒ مش مقروء.
	# بقى ٢٢ جوه قرص داكن جنب الشريط على نفس خطه الرأسي.
	# ٣٠-١٢: بانل منفصل + نص «١٠٠ من ١٠٠» كانوا بيركبوا على طرف الشريط على ٨٤٤×٣٩٠.
	# الحل: رقم واحد جوه الشريط نفسه — مفيش عنصر تاني يتزاحم معاه.
	_text(Vector2(bar.position.x + bar.size.x - 34.0, bar.position.y + bar.size.y - 7.0),
		ar_digits(str(roundi(p.hp))), 24, Color(1, 1, 1), true, 3.0)

# 22-12 (ملاحظة main): الخريطة كانت مربع أخضر مسطح — مش خريطة.
# طبقة تضاريس حقيقية من ارتفاعات العالم نفسه، مخزّنة ومتحدّثة كل ٥ ثواني.
var _map_tex: ImageTexture = null
var _map_tex_t := -100.0
func _map_terrain() -> ImageTexture:
	var now: float = Time.get_ticks_msec() / 1000.0
	if _map_tex != null and (now - _map_tex_t) < 5.0:
		return _map_tex
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var half: float = float(game.HALF)
	for iy in n:
		for ix in n:
			var wx: float = -half + (float(ix) + 0.5) / float(n) * half * 2.0
			var wz: float = -half + (float(iy) + 0.5) / float(n) * half * 2.0
			var h: float = float(game.height_at(wx, wz))
			var c := Color(0.18, 0.30, 0.15)
			if h < 0.15:
				c = Color(0.13, 0.26, 0.36)
			elif h > 22.0:
				c = Color(0.52, 0.50, 0.44)
			elif h > 13.0:
				c = Color(0.42, 0.42, 0.30)
			elif h > 6.0:
				c = Color(0.32, 0.42, 0.22)
			elif h > 2.0:
				c = Color(0.25, 0.38, 0.19)
			img.set_pixel(ix, iy, c)
	_map_tex = ImageTexture.create_from_image(img)
	_map_tex_t = now
	return _map_tex



# 22-12 (طلب main ٥:٢٩): الخريطة الصغيرة كانت مربع أخضر فاضي — مفيش شوارع.
# بنقرا الشوارع من نفس ملف الخريطة اللي الشارع اتبنى منه (٤٥٢ طريق).
var _road_cache: Array = []
var _road_center := Vector2.ZERO
var _road_extent := 0.0


func _sq_text_l(xl: float, yc: float, txt: String, fs2: int, col2: Color) -> void:
	var w2: float = _text_size(txt, fs2).x
	print("SQTXT L \"", txt, "\" fs=", fs2, " w=", w2, " left=", xl, " right=", xl + w2)
	_text_vc(yc, xl + w2 * 0.5, txt, fs2, col2, false, -1.0)


func _map_roads() -> Array:
	if not _road_cache.is_empty():
		return _road_cache
	var f := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
	if f == null:
		print("MINIMAP roads_file=missing")
		return _road_cache
	var j = JSON.parse_string(f.get_as_text())
	if j == null or not (j is Dictionary) or not j.has("roads"):
		print("MINIMAP roads_file=bad")
		return _road_cache
	var _minx := 1e9; var _maxx := -1e9; var _miny := 1e9; var _maxy := -1e9
	for r in j["roads"]:
		if r is Dictionary and r.has("pts"):
			_road_cache.append(r["pts"])
			for pt in r["pts"]:
				_minx = minf(_minx, float(pt[0])); _maxx = maxf(_maxx, float(pt[0]))
				_miny = minf(_miny, float(pt[1])); _maxy = maxf(_maxy, float(pt[1]))
	# ٢٤-١٢ (قياس): خريطة مساكن السلام ٢٧٦٨×٣٧٦٤ متر وعالم اللعبة ٥٠٠×٥٠٠ —
	# الرسم بنفس k بتاع العالم كان بيقصّ ٧٨٫٨٪ من الطرق. بنحسب مقياس ومركز خاصين بالطرق.
	_road_center = Vector2((_minx + _maxx) * 0.5, (_miny + _maxy) * 0.5)
	_road_extent = maxf(_maxx - _minx, _maxy - _miny)
	print("MINIMAP roads=", _road_cache.size(), " center=", _road_center, " extent=", _road_extent)
	return _road_cache


func _draw_map(p):
	# 24-12 (main ٣:٠٨): نسختين من الميني ماب كانت بتترسم فوق بعض — عقدة ZoneMinimap
	# ونسخة hud دي. ده كان بيضاعف ماركرات اللوت ويرسم دايرة المنطقة مرتين (وحدة بره
	# المربع). مصدر واحد: ZoneMinimap لو موجود، hud ما بيرسمش.
	var _cur = get_tree().current_scene if get_tree() != null else null
	if _cur != null and _cur.find_child("ZoneMinimap", true, false) != null:
		return
	var span: float = _map_rect().size.x
	var origin = _map_rect().position
	if OS.get_cmdline_user_args().has("--huddbg"):
		print("HUDDBG map size=", size, " rect=", _map_rect(), " span=", span, " hs=", _hs(), " ammo=", _ammo_rect(), " info=", _info_rect())
	var k = span / (game.HALF * 2.0)
	var mid = origin + Vector2(span, span) / 2.0
	draw_texture_rect(_map_terrain(), Rect2(origin, Vector2(span, span)), false)
	# 23-12: إطار الميني ماب من Kenney (بدل draw_rect) مع fallback.
	var mf := _kt("Grey/Default/button_rectangle_border.png")
	if mf != null:
		draw_texture_rect(mf, Rect2(origin - Vector2(4, 4), Vector2(span + 8, span + 8)), false, Color(1, 1, 1, 0.55))
	else:
		draw_rect(Rect2(origin, Vector2(span, span)), Color(0.9, 0.95, 1.0, 0.35), false, 1.0)
	# 22-12: الشوارع الأول (تحت المباني) عشان الخريطة تبقى خريطة
	# وبتترسم مقطع مقطع ومقصورة جوه مستطيل الخريطة — draw_polyline مابيقصّش
	var mrect := Rect2(origin, Vector2(span, span))
	var _kmap: float = (span / _road_extent) if _road_extent > 0.0 else k
	var _midmap: Vector2 = mid - _road_center * _kmap
	for pts in _map_roads():
		var prev := Vector2(1e9, 1e9)
		for pt in pts:
			if not (pt is Array) or pt.size() < 2:
				continue
			var q5: Vector2 = _midmap + Vector2(float(pt[0]), float(pt[1])) * _kmap
			if mrect.has_point(q5) and mrect.has_point(prev):
				draw_line(prev, q5, Color(0.72, 0.68, 0.55, 0.55), 1.0)
			prev = q5
	for s in game.house_spots:
		draw_rect(Rect2(mid + Vector2(s.x, s.z) * k - Vector2(4, 4), Vector2(8, 8)), Color(0.62, 0.40, 0.24))
		draw_rect(Rect2(mid + Vector2(s.x, s.z) * k - Vector2(4, 4), Vector2(8, 8)), Color(0.15, 0.10, 0.06, 0.8), false, 1.0)
	for crate in game.crates:
		var _cn = crate.get("node", null)
		if _cn == null or not is_instance_valid(_cn):
			continue
		var cp = _cn.position
		draw_circle(mid + Vector2(cp.x, cp.z) * k, 4, Color(1, 0.2, 0.2))
	# 24-12 (main ٣:٠٥): دايرة المنطقة كانت بتطلع بره مربع الخريطة (draw_arc مابيقصّش).
	if game.zone_radius < game.HALF:
		_arc_clip(mid + game.zone_center * k, game.zone_radius * k, Color(0.3, 0.6, 1.0), 2.0, mrect)
	if game.zone_stage + 1 < game.RADII.size() and game.RADII[game.zone_stage + 1] < game.HALF:
		_arc_clip(mid + game.next_center * k, game.RADII[game.zone_stage + 1] * k, Color.WHITE, 1.0, mrect)
	var me = mid + Vector2(p.position.x, p.position.z) * k
	# 23-12 (main ١١:٠٠): العلامة كانت بتتقص على حد الخريطة (نص المثلث بره المستطيل) —
	# الحصر بقى بمسافة ٩ بكسل جوه الحد عشان العلامة تبان كاملة.
	me = me.clamp(origin + Vector2(9, 9), origin + Vector2(span - 9, span - 9))
	var f = Vector2(-sin(p.yaw), -cos(p.yaw))
	var side = f.orthogonal()
	draw_colored_polygon(PackedVector2Array([me + f * 8.0, me - f * 5.0 + side * 5.0, me - f * 5.0 - side * 5.0]), Color(1, 0.85, 0.2))

# 24-12: عدّاد الأنيميشن من _draw (بيتنادى كل فريم) — _process بتاع Main بيتقفل في المنيو
var _ap_t := -1.0
var _ap_before: Array = []
var _ap_state := 0

func _anim_probe_draw() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if _ap_state == 0:
		var _fs0 = game.get("fighters")
		if _fs0 == null or (_fs0 as Array).is_empty():
			return
		_ap_t = now + 20.0
		_ap_state = 1
		return
	if _ap_state == 1:
		if now < _ap_t:
			return
		_ap_before.clear()
		var fs = game.get("fighters")
		if fs == null:
			return
		for f in fs:
			var sk = null
			if f != null:
				sk = f.find_child("Skeleton3D", true, false)
			if sk != null and (sk as Skeleton3D).get_bone_count() > 1:
				var _pp: Array = []
				var _bc: int = (sk as Skeleton3D).get_bone_count()
				for bi in [1, 3, 5, 10, 20, 30]:
					if bi < _bc:
						_pp.append((sk as Skeleton3D).get_bone_global_pose(bi).origin)
				_ap_before.append([sk, _pp])
			else:
				_ap_before.append([sk, null])
		var ap0 = null
		for f2 in fs:
			if f2 == null:
				continue
			var aps = f2.find_children("*", "AnimationPlayer", true, false)
			if aps.size() > 0:
				ap0 = aps[0]
				break
		if ap0 != null:
			print("ANIMSTATE anim=", (ap0 as AnimationPlayer).current_animation, " playing=", (ap0 as AnimationPlayer).is_playing(), " pos=", snappedf((ap0 as AnimationPlayer).current_animation_position, 0.01))
		print("ANIMPROBE sampled=", _ap_before.size())
		_ap_t = now
		_ap_state = 2
		return
	if _ap_state == 2:
		if now - _ap_t < 0.25:
			return
		print("ANIMPROBE dt=", snappedf(now - _ap_t, 0.01))
		var moving := 0
		var with_skel := 0
		for e in _ap_before:
			if e[0] == null or e[1] == null:
				continue
			with_skel += 1
			var _old: Array = e[1]
			var _i := 0
			var _moved := false
			for bi in [1, 3, 5, 10, 20, 30]:
				if _i >= _old.size():
					break
				var d: float = ((e[0] as Skeleton3D).get_bone_global_pose(bi).origin - (_old[_i] as Vector3)).length()
				if d > 0.001:
					_moved = true
					break
				_i += 1
			if _moved:
				moving += 1
			else:
				var _owner = e[0].get_parent()
				while _owner != null and not (_owner is CharacterBody3D):
					_owner = _owner.get_parent()
				print("ANIMSTATIC air=", (str(_owner.get("air")) if _owner != null else "?"), " dead=", (str(_owner.get("dead")) if _owner != null else "?"), " is_player=", (str(_owner == game.get("player")) if _owner != null else "?"))
		print("ANIMPROBE total=", _ap_before.size(), " with_skeleton=", with_skel, " moving=", moving)
		_ap_state = 3



# 24-12: قوس مقصوص على مستطيل — بنرسم بس القطع اللي طرفيها جوه المستطيل.
func _arc_clip(ctr: Vector2, rad: float, col: Color, wdt: float, rect: Rect2) -> void:
	var n := 144
	var prev := Vector2.ZERO
	var prev_in := false
	for i in n + 1:
		var a := TAU * float(i) / float(n)
		var pt: Vector2 = ctr + Vector2(cos(a), sin(a)) * rad
		var inside := rect.has_point(pt)
		if i > 0 and inside and prev_in:
			draw_line(prev, pt, col, wdt, true)
		prev = pt
		prev_in = inside

# ٢٦-١٢ (main ١٠:١٠): عدادات جودو بتطلع صفر/-١ على أندرويد — الرقم المتاح هناك
# هو MEM_STATIC. قراءة ملفات النظام اتشالت ٢٧-١٢ (كانت بتجمّد اللعبة).
func _rss_mb() -> int:
	# ٢٧-١٢: قراءة /proc بحلقة eof_reached كانت بتجمّد أندرويد ٤٣ ث.
	# ٢٩-١٢ (main ١٢:٤٩): رجعت بس بأمان — بنقرا الملف كله مرة واحدة (get_as_text) وبنقسّمه،
	# مفيش حلقة. وعلى أندرويد بترجع -1 زي الأول.
	if OS.has_feature("mobile") or OS.get_name() == "Android":
		return -1
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1
	# ٢٩-١٢: /proc طوله 0 فـget_as_text بيرجع فاضي — سطر سطر بعدّاد محدود.
	for _i in 64:
		if f.eof_reached():
			break
		var line := f.get_line()
		if line.begins_with("VmRSS:"):
			f.close()
			return int(line.replace("VmRSS:", "").replace("kB", "").strip_edges()) / 1024
	f.close()
	return -1
