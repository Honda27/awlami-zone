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
var player_model: Node3D = null
var _vp: SubViewport = null
var _cam: Camera3D = null
# ٢٩-١٢: اتشالوا لأنهم وعود مش موجودة: «٣ من أصحابك أونلاين» (مفيش حضور على السيرفر)
# و«خصم ٢٠٪ على صندوق الأسلحة» (مفيش صندوق أسلحة في اللعبة).
# ٢٩-١٢: «الجولة الجاية بعد ٤ دقايق» كان رقم ثابت مش عدّاد — وعد مش موجود، اتشال.
var _events: Array = ["بدأ الموسم الجديد — الرتب بتتصفّر كل ٣٠ يوم"]


func _ready() -> void:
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
# ٢٩-١٢: الدعوات — Invites autoload (project.godot:38) و٨ دوال وصفر نداء. الواجهة كانت ناقصة.
var _btn_invite: Button = null
var _party_id := ""
var _me_id := "local"
var _pend_last := -1
var _invite_btns: Array = []
var _slot_btns: Array = []
var _card_btns: Array = []
var _sel_slot := 0

func _roster_names() -> Array:
	var out: Array = []
	var d := DirAccess.open("res://models/char/roster")
	if d == null:
		return ["نور", "حسن", "عقاب", "درية"]
	var seen := {}
	for f in d.get_files():
		if not f.ends_with(".glb") or f.contains("_LOD"):
			continue
		seen[f.get_basename()] = true
	var ar := {"Awlamy_Nour": "نور", "Awlamy_Hassan": "حسن", "Awlamy_Aqab": "عقاب", "Awlamy_Durriya": "درية"}
	for k in ["Awlamy_Nour", "Awlamy_Hassan", "Awlamy_Aqab", "Awlamy_Durriya"]:
		if seen.has(k):
			out.append(ar[k])
	return out if out.size() > 0 else ["نور", "حسن", "عقاب", "درية"]

# ---------- ٢٩-١٢: الدعوات والسكواد ----------
func _invite_target() -> String:
	# مفيش قايمة أصدقاء على الشبكة لسه — الهدف أول اسم في الروستر المعروض.
	var names := _roster_names()
	if names.size() == 0:
		return ""
	return "roster:" + str(names[0])


func _on_invite() -> void:
	if _party_id == "":
		_party_id = Invites.create_party(_me_id)
		print("INVITE party=created code=", _party_id, " members=", Invites.party_members(_party_id).size())
		return
	var to := _invite_target()
	if to == "":
		print("INVITE sent=0 reason=no_target")
		return
	var id := Invites.send_invite(_me_id, to, _party_id, Time.get_ticks_msec())
	# ٢٩-١٢: الهدف معرّف روستر مؤقت مش هوية لاعب — بنسميه peer=local عشان محدش يقراه كلاعب حقيقي.
	print("INVITE sent=", 1 if id != "" else 0, " peer=local target=", to, " ttl=", int(Invites.ttl_ms() / 1000))


func _on_accept(inv_id: String, from_id: String) -> void:
	var ok: bool = Invites.accept(inv_id, Time.get_ticks_msec())
	var mem := 0
	if ok:
		mem = Invites.party_members(_party_id).size()
	print("INVITE accepted=", 1 if ok else 0, " from=", from_id, " members=", mem)
	_layout_buttons()


func _on_decline(inv_id: String) -> void:
	var ok: bool = Invites.decline(inv_id, Time.get_ticks_msec())
	print("INVITE declined=", 1 if ok else 0, " id=", inv_id)
	_layout_buttons()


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
	var w := size.x
	var h := size.y
	for b in _slot_btns + _card_btns:
		if is_instance_valid(b):
			b.queue_free()
	_slot_btns.clear()
	_card_btns.clear()
	# زرار ابدأ
	var bw := 300.0
	if _btn_start == null:
		_btn_start = _mk_btn(Rect2(0, 0, 1, 1), "ابدأ اللعب")
		_btn_start.pressed.connect(_on_start)
	_btn_start.position = Vector2(w * 0.5 - bw * 0.5, h - 84)
	_btn_start.size = Vector2(bw, 62)
	# ٢٩-١٢: زرار الدعوة — تحت شمال، بره زرار «ابدأ اللعب» (المتمركز ٣٠٠ وسط الشاشة).
	if _btn_invite == null:
		_btn_invite = _mk_btn(Rect2(0, 0, 1, 1), "دعوة")
		_btn_invite.name = "invite_btn"
		_btn_invite.pressed.connect(_on_invite)
	_btn_invite.position = Vector2(18.0, h - 84.0)
	_btn_invite.size = Vector2(96, 62)
	# كروت المودات
	var mx := w - 258.0
	var _top := 100.0
	var _pitch := 52.0
	for i in _cards.size():
		var b2 := _mk_btn(Rect2(mx, _top + float(i) * _pitch, 236, 46), "مود %d" % (i + 1))
		var idx := i
		b2.pressed.connect(func() -> void: _on_card(idx))
		_card_btns.append(b2)
	# خانات الشخصيات الأربع
	var n := 4
	var sw := 64.0
	var gap := 8.0
	var total := float(n) * sw + float(n - 1) * gap
	var sx := w * 0.5 - total * 0.5
	var sy := h - 148.0
	for i in n:
		var b3 := _mk_btn(Rect2(sx + float(i) * (sw + gap), sy, sw, 46), "شخصية %d" % (i + 1))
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
	# ٢٩-١٢: صفوف الدعوات أزرار حقيقية — القبول والرفض بلمسة.
	for b4 in _invite_btns:
		if is_instance_valid(b4):
			b4.queue_free()
	_invite_btns.clear()
	var _pend2: Array = Invites.pending_for(_me_id, Time.get_ticks_msec())
	var _ry := 104.0
	for _inv2 in _pend2:
		var _iid := str(_inv2.get("id", ""))
		var _from := str(_inv2.get("from", ""))
		var ab := _mk_btn(Rect2(18, _ry, 210, 44), "اقبل · " + _from)
		ab.name = "accept_" + _iid
		ab.pressed.connect(func() -> void: _on_accept(_iid, _from))
		_invite_btns.append(ab)
		var db := _mk_btn(Rect2(234, _ry, 84, 44), "ارفض")
		db.name = "decline_" + _iid
		db.pressed.connect(func() -> void: _on_decline(_iid))
		_invite_btns.append(db)
		_ry += 50.0
	if _pend2.size() != _pend_last:
		_pend_last = _pend2.size()
		print("INVITE pending=", _pend2.size())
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
	print("FLAT_START pressed")
	Sfx.flat("ui/confirm", -3.0)
	Net.start_match()

func _on_card(i: int) -> void:
	print("FLAT_CARD pressed=", i, " name=", String((_cards[i] as Dictionary).get("name", "")))

func _on_slot(i: int) -> void:
	_sel_slot = i
	print("FLAT_SLOT pressed=", i)
	Sfx.flat("ui/tab_switch", -4.0)
	if ResourceLoader.exists("res://char_select.tscn"):
		get_tree().change_scene_to_file("res://char_select.tscn")
	queue_redraw()


func _make_viewport() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(560, 640)
	_vp.transparent_bg = true
	# ٢٩-١٢: كان UPDATE_ALWAYS — الـviewport بيرندر ٦٠/ث طول الوقت حتى في الماتش.
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_vp.own_world_3d = true
	add_child(_vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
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
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_vp.add_child(floor_mi)
	_cam.current = true
	if "--lobbyhead" in OS.get_cmdline_user_args():
		_cam.look_at(Vector3(0, 1.56, 0))
	else:
		_cam.look_at(Vector3(0, 0.95, 0))
	print("LOBBYVP cam_pos=", _cam.position, " current=", _cam.current, " vp=", _vp.size)
	_load_faces()
	_load_progress()
	_load_cards()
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
		return "· الموسم لسه ما بدأش"
	# ٢٩-١٢: «الموسم ١٠ يوم» عربية مكسورة. الصيغة: «الموسم ١ · اليوم ١٠».
	return "الموسم %s · اليوم %s" % [_ar(str(_season_week)), _ar(str(_season_days))]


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
	for n in ["nour", "hassan", "aqab", "durriya"]:
		var pth := "res://assets/ui/faces/%s.png" % n
		if not FileAccess.file_exists(pth):
			_faces.append(null)
			continue
		var im := Image.load_from_file(ProjectSettings.globalize_path(pth))
		_faces.append(ImageTexture.create_from_image(im) if im != null else null)


func _load_char() -> void:
	# ٢٨-١٢ (main ٢٣:٣٥): شخصية مصرية من الروستر — مش الجندي الغربي، ومعاها Idle حقيقي.
	# ٢٩-١٢ (main ٠٠:٢١): الروستر بتاعنا — ٤ شخصيات، نفس الريج، فيها Idle_Lobby.
	base_yaw = 0.0
	for ay in OS.get_cmdline_user_args():
		var sy := String(ay)
		if sy.begins_with("--lobbyyaw="): base_yaw = deg_to_rad(float(sy.substr(11)))
	# ٢٩-١٢ (main ٠٠:٣٩): نور وشّه مغطّى بغطاء في v11 — نبدأ بدرية لحد ما يتصلح
	var cands := ["res://models/char/roster/Awlamy_Durriya.glb", "res://models/char/roster/Awlamy_Hassan.glb",
		"res://models/char/roster/Awlamy_Aqab.glb", "res://models/char/roster/Awlamy_Nour.glb",
		"res://models/char/pharaoh.glb"]
	# ٢٩-١٢: اختيار شخصية بكادر معيّن (لأخذ كادر لكل واحد من الأربعة)
	for a in OS.get_cmdline_user_args():
		var sa := String(a)
		if sa.begins_with("--lobbychar="):
			var cp := sa.substr(12)
			if cp.begins_with("res://"):
				cands.push_front(cp)
			else:
				cands.push_front("res://models/char/roster/" + cp)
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
		_vp.add_child(player_model)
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
		var ap := player_model.find_children("*", "AnimationPlayer", true, false)
		var played := ""
		if ap.size() > 0:
			var pl := ap[0] as AnimationPlayer
			var order := ["idle_lobby", "idle", "rifle_idle"]
			for want in order:
				for nm in pl.get_animation_list():
					if String(nm).to_lower() == want:
						pl.play(String(nm))
						played = String(nm)
						break
				if played != "":
					break
		print("LOBBY char=", c, " size=", box.size, " scale=", player_model.scale, " anim=", played)
		return
	print("LOBBY char=none")


var _last_w := -1.0
var _last_h := -1.0

func _process(delta: float) -> void:
	# ٢٩-١٢: تنظيف الدعوات المنتهية — القاموس بلا سقف = تراكم بلا حد.
	var _pn: int = Invites.prune(Time.get_ticks_msec())
	if _pn > 0:
		print("INVITE pruned=", _pn)
	t += delta
	# ٢٩-١٢: المقاس بيوصل بعد أول فريم — الأزرار بتتخطّط لما يثبت.
	if absf(size.x - _last_w) > 1.0 or absf(size.y - _last_h) > 1.0:
		_last_w = size.x
		_last_h = size.y
		_layout_buttons()
	if player_model != null:
		# ٢٩-١٢ (main ٠٠:٢٩): كانت بتلف ٣٦٠° فبتدّي الضهر للكاميرا. دلوقتي الوش ثابت
		# ناحية الكاميرا مع تمايل خفيف ±20° بس.
		player_model.rotation.y = base_yaw + sin(t * 0.4) * 0.35
	queue_redraw()


func _box(r: Rect2, col: Color, r2: int = 0) -> void:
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

func _txt(pos: Vector2, s: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	# ٢٨-١٢: لازم عرض محدود — بـ-1 النص العربي بيتسحب بره الكادر (اتقيس في كادرين).
	# ٢٩-١٢: الخلفية بقى فيها عالم 3D فاتح (سطوع ٧١) — الدهبي كان بيضيع.
	# الحد: حدّ غامق حوالين كل حرف. النص نفسه ما اتغيرش.
	draw_string_outline(_font(), pos, s, align, width, size, 5, Color(0.04, 0.03, 0.05, 0.92))
	draw_string(_font(), pos, s, align, width, size, col)


func _draw() -> void:
	var w := size.x
	var h := size.y
	# خلفية متدرّجة
	# ٢٩-١٢: كانت معتمة (١٦/٢٥٥) فالعالم ٣D مش بيبان. بقت شبه شفافة فوقه.
	var _op := 0.34
	var steps := 24
	for i in steps:
		var f := float(i) / float(steps)
		var c := Color("#0d0c0f").lerp(Color("#141013"), f)
		c.a = _op
		draw_rect(Rect2(0, h * f, w, h / float(steps) + 1.0), c)
	# هالة ذهبية خلف الشخصية
	var cx := w * 0.5
	var cy := h * 0.52
	# ٢٩-١٢: ٤٠ حلقة بألفا منخفضة — الهالة كانت بتتقري كـ١٠ دوائر متحدة المركز.
	for i in 40:
		var f2 := float(i) / 40.0
		var rr := 110.0 + f2 * 260.0
		var a := 0.0025 * (1.0 - f2)
		draw_circle(Vector2(cx, cy), rr, Color(GOLD.r, GOLD.g, GOLD.b, a))
	# الشخصية
	if _vp != null and _vp.get_texture() != null:
		# ٢٨-١٢: الكادر أعلى وأصغر — الرجلين كانت بتتقاطع مع خانات الفريق وزرار ابدأ.
		# ٢٩-١٢: الجسم كامل — الرجلين كانت بتتقص عند ٠٫٧٢ من الطول.
		# ٢٩-١٢: كانت ٢٥٩ عرض ⇒ القدمان تحت صف الخانات. بقت ١٧٢ والبطل كامل فوقه.
		var tw := 172.0
		var th := tw * 640.0 / 560.0
		var top := 62.0
		draw_texture_rect(_vp.get_texture(), Rect2(cx - tw * 0.5, top, tw, th), false)
		# أرضية بظل تحت الرجلين — الشخصية كانت بتبان طايرة.
		# ٢٩-١٢: ظل متدرّج (٧ حلقات بتذوب) بدل بيضاوي حاد الحواف.
		draw_set_transform(Vector2(cx, top + th + 4.0), 0.0, Vector2(1.0, 0.20))
		var rings := 40
		for k in rings:
			var f := float(k) / float(rings)
			var rr2 := 96.0 * (1.0 - f * 0.94)
			# ألفا بتزيد لجوه بشكل تربيعي — هالة واحدة بتذوب، مش حلقات.
			draw_circle(Vector2.ZERO, rr2, Color(0.0, 0.0, 0.0, 0.0035 + f * f * 0.010))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# الشريط العلوي
	# ٢٩-١٢: الشريط كان ٥٤ وسطر الرتبة (٦٢–٩٢) واقع تحته بره الخلفية. بقى ٩٦ والفاصل تحته.
	var tb := Rect2(0, 0, w, 96)
	_box(tb, Color(0.05, 0.05, 0.06, 0.92))
	draw_line(Vector2(0, 96), Vector2(w, 96), BORDER, 2.0)
	# ٢٩-١٢: صفوف الدعوات بقت أزرار (اقبل/ارفض) في _layout_buttons — مش رسم على الكانفس.
	# ٢٨-١٢: النص العربي بيتسحب لليسار من نقطة الرسم ⇒ كل ليبل بنقطة = حده اليمين.
	# ٢٨-١٢: أربع خانات بأعراض محددة — «الموسم» كان بيركب على «الرتبة».
	_txt(Vector2(w - 286, 34), "مهند", 20, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 210)  # ٢٩-١٢: كان تحت ☰
	print("HERO_TIER name=\"", _tier_name(), "\" len=", _tier_name().length(), " rp=", _rp, " next=", _rp_next)
	# ٢٩-١٢: الرتبة والعملات في سطر لوحدهم تحت الشريط (٦٢–٩٢) — مش مدسوسين مع الاسم والموسم.
	_txt(Vector2(w - 22, 62), "الرتبة: " + _tier_name(), 20, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	# ٢٩-١٢: «/» كانت بتتقري معكوسة في RTL — بقت «من».
	_txt(Vector2(w - 22, 78), _ar(str(_rp)) + " من " + _ar(str(_rp_next)) + " نقطة رتبة", 11, Color(0.72, 0.67, 0.58), HORIZONTAL_ALIGNMENT_RIGHT, 300)
	_txt(Vector2(w * 0.5 - 250, 34), _season_line(), 20, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 240)
	_txt(Vector2(18, 62), _ar(str(_coins)), 24, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 110)
	# ٢٩-١٢: الأيقونة كانت جلايف ناقص في الخط (مربع فاضي) — بقت دايرة مرسومة.
	draw_circle(Vector2(132, 54), 10.0, Color(0.85, 0.70, 0.32))
	draw_circle(Vector2(132, 54), 7.0, Color(0.62, 0.48, 0.18))
	# شريط الأحداث
	var eb := Rect2(0, 58, w, 30)
	_box(eb, Color(0.09, 0.07, 0.06, 0.95))
	var msg: String = str(_events[int(t / 4.0) % _events.size()])
	_txt(Vector2(w * 0.5, 79), msg, 16, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	# أصحاب شمال
	var fx := 22.0
	var fy := 108.0
	# ٢٩-١٢: كانت ٤ أسماء مخترعة («سيف/نور/كريم/مصطفى») مكتوب جنبها «أونلاين · جاهز» —
	# ودي نفس أسماء الشخصيات القابلة للعب. مفيش حضور على السيرفر، فالقايمة فاضية بصدق.
	var _online: int = 0  # مفيش مصدر حضور لحد دلوقتي — الرقم من السيرفر لما يتوصل
	_txt(Vector2(fx, fy + 4), "الأصحاب · " + _ar(str(_online)) + "/" + _ar("6"), 18, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 236)
	_box(Rect2(fx, fy + 18, 236, 96), Color(0.08, 0.08, 0.09, 0.88), 1)
	_txt(Vector2(fx + 118, fy + 58), "مفيش حد أونلاين", 16, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(fx + 118, fy + 82), "الأصحاب هيظهروا هنا لما يتوصلوا بالسيرفر", 11, Color(0.62, 0.58, 0.52), HORIZONTAL_ALIGNMENT_CENTER)
	print("FRIENDS online=", _online, " source=none (مفيش حضور على السيرفر — مفيش أسماء مخترعة)")
	# ٢٩-١٢: كروت العائلات من data/zone_modes.json — صفر نص مكتوب هنا.
	var mx := w - 258.0
	# ٢٩-١٢: العمود كان بمسافات ثابتة فكارت التحديات بيركب فوق كروت المودات على ٣٩٠ ارتفاع.
	# بقى محسوب: الكروت من ١٠٤ بمسافة ٥٦، والتحديات بتاخد اللي فاضل لحد تحت.
	# ٢٩-١٢: ٥ كروت بـ٥٢ + كارت التحديات = أطول من ٣٩٠. المسافة بقت ٤٢ والكارت ٣٨.
	var _top := 96.0
	var _pitch := 42.0
	var _chh := 38.0
	_txt(Vector2(mx, 92), "المودات", 16, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 236)
	for i in _cards.size():
		var cd: Dictionary = _cards[i]
		var cy2 := _top + float(i) * _pitch
		var r2 := Rect2(mx, cy2, 236, _chh)
		_box(r2, Color(0.09, 0.08, 0.09, 0.9), 1)
		# علامة «مختار» على اليمين — RTL.
		draw_rect(Rect2(mx + 232, cy2, 4, _chh), GOLD if i == 0 else BORDER, true)
		_txt(Vector2(mx + 10, cy2 + 18), str(cd.get("name", "")), 14, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 216)
		_txt(Vector2(mx + 10, cy2 + 33), str(cd.get("sub", "")), 11, Color(0.7, 0.65, 0.58), HORIZONTAL_ALIGNMENT_RIGHT, 216)
	# كارت التحديات — بياخد الفراغ من آخر كارت لآخر الشاشة (مش إحداثي ثابت).
	var _cbottom := _top + float(_cards.size()) * _pitch + 4.0
	var _srh: float = maxf(72.0, h - 8.0 - _cbottom)  # ٢٩-١٢: بيتحدد بالمساحة الفاضية فعلًا — ٣ صفوف لازم تدخل
	var sr := Rect2(mx, _cbottom, 236, _srh)
	_box(sr, Color(0.09, 0.08, 0.09, 0.92), 1)
	draw_rect(Rect2(sr.position, Vector2(236, 4)), GOLD, true)
	_txt(Vector2(sr.position.x + 10, sr.position.y + 18), "تحديات اليوم", 14, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 216)
	# ٢٩-١٢: كانت هاردكود. بقت من zone_challenges.json (daily.count / pool / coins).
	# والهدف والمكافأة في ليبلين منفصلين — «٢٠ · +٤٠» كانت بتطلع «٣٠٠+» من خلط الـbidi.
	var _ch := _daily_challenges()
	var _rows: int = mini(_ch.size(), int((_srh - 22.0) / 14.0))
	for i in _rows:
		var it: Dictionary = _ch[i]
		var ry := sr.position.y + 32 + float(i) * 14.0
		_txt(Vector2(sr.position.x + 50, ry), str(it.get("text", "")), 11, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 176)
		# RLM في الأول: الـ«+» محايد فكان بيتقلب جوّه العربي («+4٠»). الحد بيثبّته.
		_txt(Vector2(sr.position.x + 8, ry), "\u200F+" + _ar(str(it.get("coins", 0))), 11, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 40)
		print("CHALLENGE_ROW i=", i, " text=", str(it.get("text", "")), " coins=+", str(it.get("coins", 0)))


	# ٢٩-١٢: ٤ خانات شخصيات (كانت مش موجودة في الكود). الاسم من مجلد الروستر.
	var _rn: Array = _roster_names()
	var _n: int = mini(4, _rn.size())
	var _sw := 64.0
	var _gap := 8.0
	var _tot := float(_n) * _sw + float(_n - 1) * _gap
	var _sx := w * 0.5 - _tot * 0.5
	var _sy := h - 148.0
	for i in _n:
		var _r := Rect2(_sx + float(i) * (_sw + _gap), _sy, _sw, 46)
		_box(_r, Color(0.10, 0.09, 0.10, 0.92), 1)
		draw_rect(_r, GOLD if i == _sel_slot else BORDER, false, 2.0 if i == _sel_slot else 1.0)
		_txt(Vector2(_r.position.x + _sw * 0.5, _r.position.y + 20), str(_rn[i]), 13, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		# ٢٩-١٢: الرقم (١..٤) تحت الاسم مكانه مش واضح للاعب — اتشال. الاسم لوحده كفاية.


	# زرار ابدأ
	var bw := 300.0
	var br := Rect2(w * 0.5 - bw * 0.5, h - 84, bw, 62)
	draw_rect(br, FIRE, true)
	draw_rect(br, GOLD, false, 2.0)
	_txt(Vector2(w * 0.5, h - 44), "ابدأ اللعب", 26, Color(1, 0.96, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	# ٢٩-١٢: كان على h-4 فآخره ١٢ بكسل بره الشاشة على المقاسين. بقى h-20 (آخره h-4).
	# ٢٩-١٢: الفراغ بين "HPI" و"by" كان بيتلغي في تشكيل RTL فبيقرا "HPIby".
	# فاصل مرئي بين الكلمتين بدل الفراغ، والسطر على h-24 (آخره h-8).
	_txt(Vector2(w * 0.5, h - 24), "v0.9.14 · HPI · HONDA", 11, Color(0.55, 0.52, 0.46), HORIZONTAL_ALIGNMENT_CENTER)  # ٢٩-١٢: كان لازق في الزرار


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


func _daily_challenges() -> Array:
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
	print("CHALLENGE_CARDS n=", out.size(), " pool=", pool.size(), " coins=", coins, " src=zone_challenges.json")
	return out
