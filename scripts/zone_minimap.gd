extends CanvasLayer
# ============================================================================
# خريطة زون المصغرة + الخريطة الكبيرة — وحدة مستقلة (ملف جديد، مش بتلمس hud.gd)
# بتغطي: ١٣٣ خريطة مصغرة · ١٣٤ علامة اللاعب · ١٣٥ دائرة المنطقة · ١٣٦ علامات الزملاء
#         ١٣٧ ماركر اللوت · ١٣٨ ملء الشاشة · ١٣٩ تكبير/تصغير · ١٤٠ مواقع الهبوط · ١٧٨ هود المينيماب
# الاستخدام: var m = ZoneMinimap.new(); add_child(m); m.setup(town, game)
# ============================================================================

const AR_FONT := "res://fonts/IBMPlexSansArabic-Bold.ttf"
const SMALL := 288.0  # 24-12 (قرار main): ١٢٤ بكسل حقيقي على ٣٩٠ (كانت ٤٧)
# 24-12 (قياس): ٥٥٪ من طول شوارع العالم على ٣٥° (وسيط ٣٠° ١٣٪).
# الخريطة كانت بتترسم على محاور العالم فالشوارع طالعة مايلة ٣٥°. دوران ثابت (مش مع اللاعب)
# بيخلّي الشوارع أفقية/رأسية. عايز شمال-فوق حقيقي؟ خلّي الرقم ٠ — سطر واحد.
var map_rot_deg := -35.0

var town = null
var game = null
var zoom := 2.6
var _zoom_keep := 2.6
var full := false
var ar_font: Font = null
var view: Control = null
var btn_in: Button = null
var btn_out: Button = null
var btn_full: Button = null
var panel_bg: ColorRect = null


class MapView extends Control:
	var mm = null
	func _draw() -> void:
		if mm != null:
			mm.draw_map(self)


func setup(t, g) -> void:
	town = t
	game = g
	ar_font = load(AR_FONT)
	layer = 0
	view = MapView.new()
	view.mm = self
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 24-12 (عيب مقيس): الرسم كان بيعدّي بره مستطيل الميني-ماب (خربشة فوق الهود).
	view.clip_contents = true
	add_child(view)
	btn_in = _btn("+")
	btn_out = _btn("−")
	btn_full = _btn("⛶")
	btn_in.pressed.connect(func(): _zoom_step(1))
	btn_out.pressed.connect(func(): _zoom_step(-1))
	btn_full.pressed.connect(_toggle_full)
	_layout()
	capture_map.call_deferred()


# 24-12 (RPT89، مقاس): الميني-ماب كان بيترسم مرة واحدة بس — view.queue_redraw() موجودة
# في _layout() بس (زرار التكبير/التصغير). يعني سهم اللاعب والزملاء واللوت ودواير المنطقة
# كلهم متجمدين على أول فريم، والبلدة بتتقري قبل ما تتولد فتفضل null.
# بنعيد الرسم ١٠ مرات في الثانية — رخيص وكفاية.
var _rd_t := 0.0


func _process(delta: float) -> void:
	_rd_t += delta
	if _rd_t < 0.1:
		return
	_rd_t = 0.0
	if view != null and is_instance_valid(view):
		view.queue_redraw()


var _road_pts: Array = []
var _road_loaded := false


func _load_roads() -> void:
	_road_loaded = true
	# 24-12 (طلب main): مصدر واحد — بنقرا من World.street_roads اللي _make_streets() بتملاها.
	# مفيش تحميل JSON هنا خالص، عشان الخريطة والعالم ما يختلفوش بعدين.
	var wnode = null
	if game != null:
		wnode = game.get_node_or_null("World")
	if wnode == null or not ("street_roads" in wnode) or (wnode.street_roads as Array).is_empty():
		print("MM_ROADS source=empty")
		return
	for e in (wnode.street_roads as Array):
		_road_pts.append([e[0], e[1]])
	print("MM_ROADS source=world.street_roads lines=", _road_pts.size())


func _toggle_full() -> void:
	full = not full
	if full:
		_zoom_keep = zoom
		zoom = fit_zoom()
		print("MM_FIT zoom=", snappedf(zoom, 0.01), " ext_m=", snappedf(_town_extent(), 0.1))
	else:
		zoom = _zoom_keep
	_layout()


# 24-12 (طلب main): الخريطة الكاملة تبقى عن البلدة — ٧٠٪ من أقصر ضلع، مش عن العالم الفاضي.
func _town_extent() -> float:
	if town != null and town.get("bounds") != null:
		var b: AABB = town.bounds
		return maxf(maxf(b.size.x, b.size.z), 1.0)
	if town != null and town.get("stats") != null:
		var st: Dictionary = town.stats
		if st.has("size_x") and st.has("size_z"):
			return maxf(maxf(float(st["size_x"]), float(st["size_z"])), 1.0)
	return 500.0


## ٢٩-١٢ (main ٣:١٧): الزوم بقى ٣ مستويات مقاسة بدل ضرب متصل
const ZOOM_STEPS := [1.8, 2.6, 4.0]


func _zoom_step(dir: int) -> void:
	var i := 1
	for k in ZOOM_STEPS.size():
		if is_equal_approx(zoom, float(ZOOM_STEPS[k])):
			i = k
	i = clampi(i + dir, 0, ZOOM_STEPS.size() - 1)
	zoom = float(ZOOM_STEPS[i])
	print("MAP_ZOOM levels=", ZOOM_STEPS.size(), " current=", zoom, " step=", i)
	_layout()


func fit_zoom() -> float:
	var half: float = 250.0
	if game != null and "HALF" in game:
		half = float(game.HALF)
	return clampf(0.70 * (half * 2.0) / _town_extent(), 0.4, 4.0)


func _btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.13, 0.18, 0.82)))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.22, 0.30, 0.42, 0.92)))
	add_child(b)
	return b


func _sb(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(8)
	return s


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var r: Rect2
	if full:
		r = Rect2(Vector2(8, 8), vp - Vector2(16, 16))
	else:
		# 26-12 (قياس على ٨٤٤×٣٩٠): الميني ماب كان ٢٦٨×٢٦٨ = ٣٢٪ من العرض و٦٩٪ من الارتفاع،
		# وزر ⛶ كان بيتقطع عند حرف الشاشة. بقى نسبة من الكانفس: ٣٠٪ عرض كحد أقصى و٤٦٪ ارتفاع،
		# على ٨٤٤×٣٩٠ ⇒ ١٧٩×١٧٩، وعلى ٣٩٠×٨٤٤ ⇒ ١١٧×١١٧.
		var sm: float = clampf(minf(vp.x * 0.30, vp.y * 0.46), 110.0, SMALL)
		r = Rect2(Vector2(vp.x - sm - 10.0, 10.0), Vector2(sm, sm))
	view.position = r.position
	view.size = r.size
	view.queue_redraw()
	# 26-12 (عيب مؤكد من تشغيل ٨٤٤×٣٩٠): التلات أزرار كانت مرسومة **جوه** مستطيل
	# الميني ماب فوق الخريطة نفسها. بقت صف واحد تحت الخريطة، محاذي لحرفها اليمين.
	var bs := Vector2(30, 30)
	var bgap := 6.0
	var row_y: float = r.end.y + bgap
	var x0: float = r.end.x - (bs.x * 3.0 + bgap * 2.0)
	btn_in.position = Vector2(x0, row_y)
	btn_out.position = Vector2(x0 + bs.x + bgap, row_y)
	btn_full.position = Vector2(x0 + (bs.x + bgap) * 2.0, row_y)
	for b in [btn_in, btn_out, btn_full]:
		b.size = bs


var _last_region_printed := ""
var _loot_cache: Array = []
var _loot_n: int = -1
var _loot_t: int = 0

func draw_map(c: Control) -> void:
	if game == null:
		var cs = get_tree().current_scene
		if cs != null and ("zone_radius" in cs):
			game = cs
	# 24-12 (RPT89، مقاس): hud.gd بيعمل setup(null, game) ⇒ town فضل null، وكل رسم
	# الطرق والأبنية ونقاط الإنزال متحاط بـ if town != null ⇒ الميني-ماب كان بيرسم
	# صفر طريق وصفر مبنى. بنجيب البلدة من المشهد بنفسنا.
	if town == null and game != null:
		var wnode = game.get_node_or_null("World")
		if wnode != null and wnode.get("zone_map_node") != null:
			town = wnode.get("zone_map_node")
	var sz: Vector2 = c.size
	var half: float = 250.0
	if game != null and "HALF" in game:
		half = float(game.HALF)
	# 24-12 (ملاحظة main): في الملء المقياس كان على العرض وارتفاع الخريطة ١٨١٠ ⇒ البلدة صغيرة والفراغ طولي.
	var _span: float = minf(sz.x, sz.y) if full else sz.x
	var k: float = (_span / (half * 2.0)) * zoom
	var mid: Vector2 = sz * 0.5
	# خلفية
	# 25-12 (قرار main): خلفية معتمة ١٠٠٪ — المشهد ٣د كان بيبان منها (٩٤٪) فبيتلّون بنفسجي.
	c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.07, 0.10, 0.13, 1.0))
	if map_tex == null:
		c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.17, 0.21, 0.16, 1.0))
	var _ra: float = deg_to_rad(map_rot_deg)
	var _labels: Array = []
	var _used_rects: Array = []
	# دوران ثابت حوالين مركز الخريطة: p' = mid + R·(p − mid)
	# 25-12 (طلب main): توسيط على البلدة — الرسم كان متوسّط على أصل العالم (0,0) والبلدة
	# على (−٨٨٫٨, ٤٧٫٨) ⇒ مركز الكاميرا كان بعيد ١٢٣٫٧ بكسل كانفس عن مركز الكادر.
	c.draw_set_transform(mid - _rotv(mid, _ra) - _rotv(map_center * k, _ra), _ra, Vector2.ONE)
	# 24-12 (طلب main): الصورة الأورثوجرافية بتغطي ٢٠٧٠ م حوالين مركز العالم = نفس نافذة الرسم.
	# 25-12 (قرار main): طبقة الأورثوجرافيك مخفية — المثلث الأبيض كان بياخد عين اللاعب.
	# الميني-ماب متجه بالكامل: شوارع · أسماء عربية · مؤشر · دايرة · زووم.
	if USE_ORTHO and map_tex != null:
		c.draw_texture_rect(map_tex, Rect2(mid + (map_center - Vector2(map_cover, map_cover) * 0.5) * k, Vector2(map_cover, map_cover) * k), false)
		# 25-12 (طلب main): توسيط الإسقاط — مركز الكادر مقابل مركز الكاميرا بالبكسل.
		if not _ortho_measured:
			_ortho_measured = true
			var _tex_centre: Vector2 = mid + map_center * k
			var _d_canvas: Vector2 = _tex_centre - mid
			var _vp: Vector2 = get_viewport().get_visible_rect().size
			var _img: Vector2 = view.size
			var _ratio: float = _vp.x / maxf(_img.x, 1.0)
			print("ORTHO_FIT frame_centre_canvas=", mid, " camera_centre_canvas=", _tex_centre,
				" delta_canvas_px=", _d_canvas.snapped(Vector2(0.1, 0.1)),
				" delta_screen_px=", (_d_canvas * _ratio).snapped(Vector2(0.1, 0.1)),
				" canvas=", _img, " viewport=", _vp, " ratio=", snappedf(_ratio, 0.001),
				" map_center=", map_center, " cover_m=", map_cover, " k=", snappedf(k, 0.0001))
	# 24-12 (طلب main): الشوارع من ملف المدينة (data/map_masaken_el_salam.json) بتحويل خطي واحد
	# للمدى الفعلي على مساحة العالم، مع نسبة ثابتة بين المحورين، وعرض الخط من width_m.
	if not _road_loaded:
		_load_roads()
	# 24-12 (ملاحظة main): شوارع البلدة من ملف ثابت كانت بتترسم فوق أي خريطة ⇒ التلات
	# خرايط بنفس التخطيط. لو الخريطة لها اسم منطقة، الطرق بتيجي من ميش الخريطة نفسها (town.roads).
	var _town_named := _map_name() != ""
	if _road_pts.size() > 0 and not _town_named:
		for e2 in _road_pts:
			var pl2: Array = e2[0]
			var wm: float = float(e2[1])
			var rw: float = maxf(1.0, wm * k)
			for i2 in range(pl2.size() - 1):
				var a2: Vector2 = mid + (pl2[i2] as Vector2) * k
				var b2: Vector2 = mid + (pl2[i2 + 1] as Vector2) * k
				c.draw_line(a2, b2, Color(0.34, 0.35, 0.36, 0.95), rw)
	# الممرات والمدرج
	if town != null:
		for rr in town.roads:
			var p: Vector2 = mid + Vector2(rr.position.x, rr.position.y) * k
			var s: Vector2 = Vector2(rr.size.x, rr.size.y) * k
			c.draw_rect(Rect2(p - s * 0.5, s), Color(0.30, 0.31, 0.32, 0.95))
	# 24-12 (main ٣:٠٥): ماركرات اللوت والزملاء ومواقع الهبوط كانت بتترسم بره مستطيل
	# الميني ماب وتعدّي على الشاشة (بقعة خضرا فوق الخريطة). كل ماركر بيتقص على المستطيل.
	var _clip := Rect2(Vector2(2, 2), sz - Vector2(4, 4))
	# حد العالم — ٢٢٠ م (BORDER radius_m)
	var _bk: float = (_span / (half * 2.0)) * zoom
	if half >= 220.0:
		c.draw_arc(mid, 220.0 * _bk, 0, TAU, 96, Color(0.62, 0.70, 0.55, 0.75), 2.0)
	# الأبنية
	if town != null:
		for rr in town.footprints:
			var p2: Vector2 = mid + Vector2(rr.position.x, rr.position.y) * k
			if not _clip.has_point(p2):
				continue
			var s2: Vector2 = Vector2(rr.size.x, rr.size.y) * k
			c.draw_rect(Rect2(p2 - s2 * 0.5, s2), Color(0.62, 0.47, 0.32, 0.95))
			c.draw_rect(Rect2(p2 - s2 * 0.5, s2), Color(0.12, 0.09, 0.06, 0.7), false, 1.0)
	if town == null and game != null and "house_spots" in game:
		for s0 in game.house_spots:
			var hp: Vector2 = mid + Vector2(s0.x, s0.z) * k
			if not _clip.has_point(hp):
				continue
			c.draw_rect(Rect2(hp - Vector2(3, 3), Vector2(6, 6)), Color(0.62, 0.47, 0.32, 0.95))
	# مواقع الهبوط
	if town != null:
		for site in town.landing_sites:
			var pos: Vector3 = site["pos"]
			var q: Vector2 = mid + Vector2(pos.x, pos.z) * k
			if not _clip.has_point(q):
				continue
			c.draw_circle(q, 4.0, Color(0.20, 0.85, 1.0, 0.95))
			c.draw_arc(q, 4.0, 0, TAU, 12, Color(1, 1, 1, 0.8), 1.0)
			if full:
				_labels.append([q, String(site["ar"])])
	# دائرة المنطقة والدائرة الجاية
	if game != null and "zone_radius" in game:
		# 23-12 (عيب مقيس): القوس كان بيترسم بره مستطيل الميني ماب فيعدي على لوحة المعلومات.
		# الحل: نقصّه على مستطيل الميني ماب نفسه.
		var mrect2 := Rect2(Vector2(2, 2), sz - Vector2(4, 4))
		if float(game.zone_radius) < half:
			# 24-12 (main ٣:١٩): الدايرة بمقياس الخريطة نفسه (بدون zoom) ومقصوصة على المربع.
			var _kz: float = sz.x / (half * 2.0)
			_arc_in_rect(c, mid + game.zone_center * _kz, float(game.zone_radius) * _kz, Color(0.30, 0.62, 1.0, 0.95), 2.0, mrect2)
			var _ac: Vector2 = mid + game.zone_center * _kz
			var _ar: float = float(game.zone_radius) * _kz
			var _in_px: float = 0.0
			var _out_px: float = 0.0
			for _i9 in 145:
				var _a9 := TAU * float(_i9) / 144.0
				var _q9: Vector2 = _ac + Vector2(cos(_a9), sin(_a9)) * _ar
				if mrect2.has_point(_q9):
					_in_px += 1.0
				else:
					_out_px += 1.0
			print("MM_ARC2 in_pts=", _in_px, " out_pts=", _out_px, " of=145")
			var _bb := Rect2(_ac - Vector2(_ar, _ar), Vector2(_ar, _ar) * 2.0)
			var _ex_l: float = maxf(0.0, mrect2.position.x - _bb.position.x)
			var _ex_t: float = maxf(0.0, mrect2.position.y - _bb.position.y)
			var _ex_r: float = maxf(0.0, (_bb.position.x + _bb.size.x) - (mrect2.position.x + mrect2.size.x))
			var _ex_b: float = maxf(0.0, (_bb.position.y + _bb.size.y) - (mrect2.position.y + mrect2.size.y))
			print("MM_ARCDBG map=", mrect2, " circle_bb=", _bb, " excess_px L=", snappedf(_ex_l, 1), " T=", snappedf(_ex_t, 1), " R=", snappedf(_ex_r, 1), " B=", snappedf(_ex_b, 1))
		if int(game.zone_stage) + 1 < game.RADII.size() and float(game.RADII[game.zone_stage + 1]) < half:
			_arc_in_rect(c, mid + game.next_center * k, float(game.RADII[game.zone_stage + 1]) * k, Color(1, 1, 1, 0.85), 1.5, mrect2)
	# ماركر اللوت — 24-12 (main ٣:٠٨): كان كومة خربشة. تجميع كل ٥م في نقطة واحدة.
	if game != null and is_instance_valid(game) and "loot" in game and game.loot != null:
		var _raw: int = game.loot.size()
		var _groups: Array = []
		# 27-12: الكلسترة كل ٢٠٠ مللي أو لما عدد اللوت يتغير (كانت كل فريم على ٢٥٣ عنصر).
		var _recalc: bool = (_loot_n != _raw) or (Time.get_ticks_msec() - _loot_t >= 200)
		if _recalc:
			_loot_n = _raw
			_loot_t = Time.get_ticks_msec()
		for it0 in game.loot:
			if not _recalc:
				continue
			var _p0 := Vector3.ZERO
			if it0 is Dictionary:
				if it0.has("pos"):
					_p0 = it0["pos"]
				elif it0.has("node") and it0["node"] != null and is_instance_valid(it0["node"]):
					# ٢٦-١٢ (كراش signal 11 — آخر سطر قبل الكراش كان MM_LOOT):
					# `!= null` مش بيكفي في Godot 4: العقدة المحررة مش null، ولمسها بيقع.
					# 28-12 (main): العقدة تحت أب مش في الأصل ⇒ .position محلي؛ المقارنة عالمية.
					var _nd: Node3D = it0["node"] as Node3D
					_p0 = _nd.global_position if _nd.is_inside_tree() else _nd.position
				else:
					continue
			else:
				continue
			var _hit := false
			for g0 in _groups:
				if (_p0 as Vector3).distance_to(g0[0] as Vector3) <= 5.0:
					g0[1] = int(g0[1]) + 1
					_hit = true
					break
			if not _hit:
				_groups.append([_p0, 1])
		if not _recalc:
			_groups = _loot_cache
		else:
			_loot_cache = _groups
		# 24-12 (main ٣:١٥): بس اللي في نطاق ٤٠م من اللاعب، ماركر ٢ بكسل، بدون أرقام.
		var _pp: Vector3 = Vector3.ZERO
		var _have_p: bool = false
		var _gme0 = game.get("me") if game != null else null
		# 24-12 (عيب مقيس): game.me مش موجود ⇒ فلتر الـ١٥ م ماكانش بيتطبق خالص،
		# فكان بيترسم ٥٨ ماركر لوت على ميني-ماب ٤٧ بكسل. بنرجع لـ game.player زي السهم.
		if _gme0 == null and game != null and game.get("player") != null:
			_gme0 = game.player
		if _gme0 != null and _gme0 is Node3D:
			_pp = (_gme0 as Node3D).global_position
			_have_p = true
		var _drawn: int = 0
		var _dmin := 1e9
		var _cand: Array = []
		for g1 in _groups:
			var _gp: Vector3 = g1[0]
			if _have_p:
				_dmin = minf(_dmin, _gp.distance_to(_pp))
			if _have_p and _gp.distance_to(_pp) > 15.0:
				continue
			var _gq: Vector2 = mid + Vector2(_gp.x, _gp.z) * k
			if not _clip.has_point(_gq):
				continue
			_cand.append(_gq)
		if _cand.size() <= 30:
			for _gq2 in _cand:
				_drawn += 1
				c.draw_circle(_gq2, 2.0, Color(1.0, 0.85, 0.25, 0.9))
		else:
			# أكتر من ٣٠: شبكة ٤×٤ بكسل والرقم في الخلية
			var _cells := {}
			for _gq3 in _cand:
				var _cx9: int = int(floor((_gq3.x - _clip.position.x) / 4.0))
				var _cy9: int = int(floor((_gq3.y - _clip.position.y) / 4.0))
				var _key := Vector2i(_cx9, _cy9)
				_cells[_key] = int(_cells.get(_key, 0)) + 1
			for _key2 in _cells.keys():
				var _cp2 := Vector2(_clip.position.x + (_key2 as Vector2i).x * 4.0 + 2.0, _clip.position.y + (_key2 as Vector2i).y * 4.0 + 2.0)
				_drawn += 1
				c.draw_rect(Rect2(_cp2 - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.85, 0.25, 0.55))
		print("MM_LOOT raw=", _raw, " clustered=", _groups.size(), " in15m=", _cand.size(), " drawn=", _drawn,
			" nearest_m=", snappedf(_dmin, 0.1) if _have_p else -1.0, " player=", _pp)
	if false:
		for it in game.loot:
			var lp: Vector3 = Vector3.ZERO
			if it is Dictionary:
				if it.has("pos"):
					lp = it["pos"]
				elif it.has("node") and it["node"] != null:
					lp = it["node"].position
			else:
				continue
			var _lq: Vector2 = mid + Vector2(lp.x, lp.z) * k
			if not _clip.has_point(_lq):
				continue
			c.draw_circle(_lq, 2.0, Color(1.0, 0.85, 0.25, 0.9))
	# الزملاء
	if game != null and "fighters" in game:
		for f in game.fighters:
			if f == null or not is_instance_valid(f):
				continue
			var fp: Vector3 = f.position
			if f == game.get("me"):
				continue
			var _fq: Vector2 = mid + Vector2(fp.x, fp.z) * k
			if not _clip.has_point(_fq):
				continue
			c.draw_circle(_fq, 3.0, Color(0.35, 1.0, 0.45, 0.95))
	# ٢٩-١٢ (main ٣:٢٤): اسم المنطقة كان بيظهر في الخريطة الكاملة بس — بقى في الميني ماب كمان
	var _rn := _map_name()
	if _rn != "" and not full:
		var _lp3 := Vector2(view.position.x + 6.0, view.position.y + 20.0)
		c.draw_string(ar_font, _lp3 + Vector2(1, 1), _rn, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0, 0, 0, 0.9))
		c.draw_string(ar_font, _lp3, _rn, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.92, 0.96, 1.0, 0.95))
	if _rn != _last_region_printed:
		_last_region_printed = _rn
		print("MAP_REGION name=", _rn, " full=", full, " regions_loaded=", _regions_loaded)
	# اللاعب
	var me := Vector3.ZERO
	var yaw := 0.0
	var gme = game.get("me") if game != null else null
	# 24-12 (RPT89): game.me مش موجود خالص (Q2_ME exists=false) ⇒ السهم كان دايمًا في
	# مركز الخريطة مهما اتحرك اللاعب. بنرجع لـ game.player.
	if gme == null and game != null and game.get("player") != null:
		gme = game.player
	if gme != null:
		if gme is Node3D:
			me = (gme as Node3D).global_position
		elif "position" in gme:
			me = gme.position
		yaw = float(gme.yaw) if "yaw" in gme else 0.0
	var mp: Vector2 = mid + Vector2(me.x, me.z) * k
	mp = mp.clamp(Vector2(2, 2), sz - Vector2(2, 2))
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := fwd.orthogonal()
	# 24-12: السهم كان ٨ وحدات = ٣٫٧ بكسل حقيقي على ٣٩٠ — بقى ١٣
	c.draw_colored_polygon(PackedVector2Array([mp + fwd * 13.0, mp - fwd * 8.0 + side * 8.0, mp - fwd * 8.0 - side * 8.0]), Color(1.0, 0.85, 0.15))
	# إطار
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for _lb in _labels:
		if ar_font != null:
			var _lp: Vector2 = mid + _rotv((_lb[0] as Vector2) - mid, _ra)
			var _ltp := TextParagraph.new()
			_ltp.width = -1.0
			_ltp.direction = TextServer.DIRECTION_AUTO
			_ltp.add_string(String(_lb[1]), ar_font, 20)
			var _lts: Vector2 = _ltp.get_size()
			var _lrect := Rect2(_lp - Vector2(2, 2), _lts + Vector2(4, 4))
			var _lclash := false
			for _ur3 in _used_rects:
				if (_ur3 as Rect2).intersects(_lrect):
					_lclash = true
					break
			if _lclash:
				continue
			_used_rects.append(_lrect)
			c.draw_string(ar_font, _lp + Vector2(7, 5), String(_lb[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.95))
	if full:
		if not _regions_loaded:
			_load_regions()
		var _mn := _map_name()
		if _mn != "" and _regions.has(_mn):
			var _names36: Array = _regions[_mn]
			var _spots := _region_spots()
			for _i in mini(_names36.size(), _spots.size()):
				var _rp: Vector2 = mid + _rotv((_spots[_i] as Vector2) * k, _ra)
				if not Rect2(Vector2(2, 2), sz - Vector2(4, 4)).has_point(_rp):
					continue
				var tp2 := TextParagraph.new()
				tp2.width = -1.0
				tp2.direction = TextServer.DIRECTION_AUTO
				tp2.add_string(String(_names36[_i]), ar_font, 26)
				var ts2: Vector2 = tp2.get_size()
				var tp2pos: Vector2 = _rp - Vector2(ts2.x * 0.5, 0.0)
				var _rr2 := Rect2(tp2pos - Vector2(2, 2), ts2 + Vector2(4, 4))
				var _cl2 := false
				for _ur2 in _used_rects:
					if (_ur2 as Rect2).intersects(_rr2):
						_cl2 = true
						break
				if _cl2:
					continue
				_used_rects.append(_rr2)
				tp2.draw_outline(c.get_canvas_item(), tp2pos, 4.0, Color(0, 0, 0, 0.92))
				tp2.draw(c.get_canvas_item(), tp2pos, Color(0.86, 0.94, 1.0, 0.95))
				_drawn_names += 1
	# أسماء الشوارع/المناطق — في الخريطة بدون اسم منطقة بس
	if full and _map_name() == "":
		if not _names_loaded:
			_load_names()
		if _drawn_names < 3:
			print("MM_NTOP sz=", sz, " k=", snappedf(k, 0.001), " n=", _names.size(), " font=", (ar_font != null), " mid=", mid)
			for _i2 in mini(3, _names.size()):
				print("MM_NPT ", _names[_i2][0], " -> ", (mid + _rotv((_names[_i2][1] as Vector2) * k, _ra)).snapped(Vector2(0.1, 0.1)))
		for _nm in _names.slice(0, 12):
			var _npt: Vector2 = mid + _rotv((_nm[1] as Vector2) * k, _ra)
			if not Rect2(Vector2(2, 2), sz - Vector2(4, 4)).has_point(_npt):
				continue
			if ar_font != null:
				# 24-12: draw_string مش بيشكّل العربي — بنستخدم TextParagraph زي hud._text
				var tp := TextParagraph.new()
				tp.width = -1.0
				tp.direction = TextServer.DIRECTION_AUTO
				tp.add_string(_nm[0], ar_font, 22)
				var tsz: Vector2 = tp.get_size()
				var tpos: Vector2 = _npt - Vector2(tsz.x * 0.5, 0.0) + Vector2(0, 8)
				# 24-12 (طلب main): تفادي تراكب الأسماء — الأطول والأهم الأول (الليستة مرتبة بالطول)
				var _trect := Rect2(tpos - Vector2(2, 2), tsz + Vector2(4, 4))
				var _clash := false
				for _ur in _used_rects:
					if (_ur as Rect2).intersects(_trect):
						_clash = true
						break
				if _clash:
					continue
				_used_rects.append(_trect)
				tp.draw_outline(c.get_canvas_item(), tpos, 4.0, Color(0, 0, 0, 0.92))
				tp.draw(c.get_canvas_item(), tpos, Color(0.94, 0.96, 1.0, 0.96))
				_drawn_names += 1
				if _drawn_names <= 2:
					print("MM_NDBG name=", _nm[0], " k=", snappedf(k, 0.001), " sz=", sz, " npt=", _npt, " tsz=", tsz, " tpos=", tpos, " font=", ar_font != null)
	c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.85, 0.92, 1.0, 0.35), false, 1.0)

# قوس مقصوص: بنمشي على الدايرة ونرسم الأجزاء اللي جوه المستطيل بس
func _arc_in_rect(c: CanvasItem, ctr: Vector2, rad: float, col: Color, wdt: float, rect: Rect2) -> void:
	var n := 144
	var prev := Vector2.ZERO
	var prev_in := false
	for i in n + 1:
		var a := TAU * float(i) / float(n)
		var pt: Vector2 = ctr + Vector2(cos(a), sin(a)) * rad
		var inside := rect.has_point(pt)
		if i > 0 and inside and prev_in:
			c.draw_line(prev, pt, col, wdt, true)
		prev = pt
		prev_in = inside


func _rotv(v: Vector2, a: float) -> Vector2:
	return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))

# 24-12 (بند ١٣٢/١٣٨): أسماء المناطق على الخريطة الكبيرة — من بيانات حقيقية مش مخترعة:
# أسماء الشوارع العربي في data/map_masaken_el_salam.json (٦٩ شارع مسمّى).
var _drawn_names := 0
var _names_loaded := false
var _names: Array = []


func _load_names() -> void:
	_names_loaded = true
	var f := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
	if f == null:
		print("MM_NAMES file=missing")
		return
	var j = JSON.parse_string(f.get_as_text())
	if j == null or not (j is Dictionary) or not j.has("roads"):
		print("MM_NAMES bad")
		return
	var minx := 1e9; var maxx := -1e9; var miny := 1e9; var maxy := -1e9
	for r in j["roads"]:
		for p in r["pts"]:
			minx = minf(minx, float(p[0])); maxx = maxf(maxx, float(p[0]))
			miny = minf(miny, float(p[1])); maxy = maxf(maxy, float(p[1]))
	var cx: float = (minx + maxx) * 0.5
	var cy: float = (miny + maxy) * 0.5
	var ext: float = maxf(maxx - minx, maxy - miny)
	var half: float = 250.0
	if game != null and "HALF" in game:
		half = float(game.HALF)
	var sc: float = (half * 2.0) / maxf(ext, 1.0)
	var best := {}
	for r2 in j["roads"]:
		var nm: String = str(r2.get("name", "")).strip_edges()
		if nm == "":
			continue
		var pts: Array = r2["pts"]
		if pts.size() < 2:
			continue
		var ln := 0.0
		for i2 in range(pts.size() - 1):
			ln += Vector2(float(pts[i2][0]), float(pts[i2][1])).distance_to(Vector2(float(pts[i2 + 1][0]), float(pts[i2 + 1][1])))
		if best.has(nm) and float(best[nm][2]) >= ln:
			continue
		var m: Array = pts[pts.size() / 2]
		best[nm] = [Vector2((float(m[0]) - cx) * sc, (float(m[1]) - cy) * sc), ln, ln]
	for k in best.keys():
		_names.append([k, best[k][0], float(best[k][1])])
	# الأطول الأول — بنرسم ١٢ اسم بس عشان الخريطة ما تبقاش زحمة على ٣٩٠
	_names.sort_custom(func(a, b): return float(a[2]) > float(b[2]))
	print("MM_NAMES unique=", _names.size(), " scale=", snappedf(sc, 0.0001))
	for _i in mini(3, _names.size()):
		print("MM_NAME ", _names[_i][0], " world=", (_names[_i][1] as Vector2).snapped(Vector2(0.1, 0.1)), " len=", snappedf(float(_names[_i][2]), 1))

var _regions: Dictionary = {}
var _regions_loaded := false


func _load_regions() -> void:
	_regions_loaded = true
	var f := FileAccess.open("res://data/zone_region_names.json", FileAccess.READ)
	if f == null:
		print("MM_REGIONS file=missing")
		return
	var j = JSON.parse_string(f.get_as_text())
	if j is Dictionary:
		_regions = j
		var names := 0
		for k in _regions.keys():
			var v = _regions[k]
			if v is Array:
				names += (v as Array).size()
			elif v is Dictionary:
				names += (v as Dictionary).size()
		print("REGION_NAMES loaded=", names, " maps=", _regions.size())
		print("MM_REGIONS maps=", _regions.size())


func _map_name() -> String:
	if game == null:
		return ""
	var w = game.get_node_or_null("World")
	if w == null:
		return ""
	var st = w.get("zone_map_stats")
	if st is Dictionary:
		return String((st as Dictionary).get("name_ar", ""))
	return ""


func _region_spots() -> Array:
	# 24-12: مكان كل اسم لازم يكون على حاجة حقيقية — مباني + نقاط إنزال + ممرات،
	# وبعدها نختار ٣٦ نقطة متباعدة (أكبر المباني الأول).
	var cands: Array = []
	if town == null:
		return cands
	var fps: Array = []
	for rr in town.footprints:
		fps.append(rr)
	fps.sort_custom(func(a, b): return (a as Rect2).get_area() > (b as Rect2).get_area())
	for r2 in fps:
		cands.append((r2 as Rect2).position)
	for site in town.landing_sites:
		var p3: Vector3 = site["pos"]
		cands.append(Vector2(p3.x, p3.z))
	for rr2 in town.roads:
		cands.append((rr2 as Rect2).position)
	var out: Array = []
	var min_gap := 42.0
	for c in cands:
		var ok := true
		for o in out:
			if (c as Vector2).distance_to(o as Vector2) < min_gap:
				ok = false
				break
		if ok:
			out.append(c)
		if out.size() >= 36:
			break
	# لو المباني مجمّعة في النص، نكمل على شبكة تغطي حد الـ٢٢٠ م — مش نسيب اسم على الفراغ
	if out.size() < 36:
		var step := 60.0
		var r := 210.0
		var gx := -r
		while gx <= r and out.size() < 36:
			var gz := -r
			while gz <= r and out.size() < 36:
				var gp := Vector2(gx, gz)
				if gp.length() <= r:
					var ok2 := true
					for o2 in out:
						if gp.distance_to(o2 as Vector2) < min_gap * 0.8:
							ok2 = false
							break
					if ok2:
						out.append(gp)
				gz += step
			gx += step
	return out

# 24-12 (طلب main): خريطة أورثوجرافية حقيقية — كاميرا من فوق تصوّر المشهد مرة واحدة،
# والصورة تبقى خلفية الميني-ماب والخريطة الكاملة. مطابقة للعالم بالبناء، مش استخراج.
var map_tex: ImageTexture = null
var _cap_tries := 0
var MAP_SPAN: float = 2070.0  # من data/zone_modes.json (map.world_size_m)
# 24-12: الرندر على البلدة نفسها (٦٢٠ م) مش على العالم كله — البلدة عرضها ~٥٠٠ م.
const USE_ORTHO := false  # 25-12: مقفول بقرار main
var map_center := Vector2.ZERO
var _ortho_measured := false
var map_cover := 620.0


# 24-12 (طلب main): خريطة أورثوجرافية من المشهد نفسه — كاميرا من فوق تصوّر البلدة مرة
# واحدة، والصورة تبقى خلفية الميني-ماب والخريطة الكاملة (مطابقة للعالم بالبناء).
func capture_map() -> void:
	_cap_tries += 1
	await get_tree().process_frame
	var cs = get_tree().current_scene
	if cs == null:
		return
	if town == null and game != null:
		var wn = game.get_node_or_null("World")
		if wn != null:
			town = wn.get("zone_map_node")
	# 24-12 (عيب مقاس): أول تصوير طلع أسود بالكامل — ساعتها لسه Env (الشمس/السماء) مبني
	# بعد، لأن main.gd بيعمل setup الميني-ماب قبل env_node.build(). نستنى الاثنين.
	var _we_ready = get_tree().root.find_children("*", "WorldEnvironment", true, false)
	var _light_ready = get_tree().root.find_children("*", "DirectionalLight3D", true, false)
	if town == null or town.get_child_count() == 0 or _we_ready.size() == 0 or _light_ready.size() == 0:
		if _cap_tries < 60:
			await get_tree().create_timer(0.25).timeout
			capture_map()
		else:
			print("MM_AER gave_up try=", _cap_tries, " town=", town != null, " children=", (town.get_child_count() if town != null else -1), " env=", _we_ready.size(), " light=", _light_ready.size())
		return
	var vp := get_viewport()
	var prev_cam := vp.get_camera_3d()
	var vh: float = float(vp.get_visible_rect().size.y)
	var vw: float = float(vp.get_visible_rect().size.x)
	# نطاق الرؤية الرأسي بحيث يكون عرض الصورة = ٢٠٧٠ م بالظبط
	var ortho_h: float = map_cover * (vh / vw)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ortho_h
	cam.near = 1.0
	cam.far = 6000.0
	if town != null and town is Node3D:
		map_center = Vector2((town as Node3D).global_position.x, (town as Node3D).global_position.z)
	cam.position = Vector3(map_center.x, 1400.0, map_center.y)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	cs.add_child(cam)
	# الضباب بيغطي المشهد من ٢٤٠٠ م — نقفله لحظة التصوير ونرجعه
	var we = get_tree().root.find_child("WorldEnvironment", true, false)
	var was_fog := false
	var _was_amb := 0
	var _was_amb_c := Color.WHITE
	var _was_amb_e := 1.0
	if we != null and we.environment != null:
		was_fog = we.environment.fog_enabled
		we.environment.fog_enabled = false
		# 24-12 (اقتراح main): الميني-ماب محتاج «شكل» مش إضاءة — نرفع الإضاءة المحيطة
		# لحظة التصوير عشان المدينة ما تطلعش غامقة تحت الشمس.
		_was_amb = we.environment.ambient_light_source
		_was_amb_c = we.environment.ambient_light_color
		_was_amb_e = we.environment.ambient_light_energy
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = Color(1, 1, 1)
		we.environment.ambient_light_energy = 2.2
	var hud = game.get("hud") if game != null else null
	var hud_layer = hud.get_parent() if hud != null else null
	var was_hud := true
	if hud_layer != null:
		was_hud = (hud_layer as CanvasLayer).visible
		(hud_layer as CanvasLayer).visible = false
	var was_self := visible
	visible = false
	cam.current = true
	await get_tree().process_frame
	await _drawn_frame()
	var img := vp.get_texture().get_image()
	visible = was_self
	if hud_layer != null:
		(hud_layer as CanvasLayer).visible = was_hud
	if we != null and we.environment != null:
		we.environment.fog_enabled = was_fog
		we.environment.ambient_light_source = _was_amb
		we.environment.ambient_light_color = _was_amb_c
		we.environment.ambient_light_energy = _was_amb_e
	if prev_cam != null:
		prev_cam.current = true
	cam.queue_free()
	if img == null:
		print("MM_AER null_image try=", _cap_tries)
		return
	# ناخد المربع المركزي (عرض الصورة = ٢٠٧٠ م) وبعده نكبّر
	var sq: int = int(minf(vw, vh))
	var ox: int = int((vw - float(sq)) * 0.5)
	var oy: int = int((vh - float(sq)) * 0.5)
	var crop := img.get_region(Rect2i(ox, oy, sq, sq))
	if crop == null:
		print("MM_AER null_crop try=", _cap_tries)
		return
	crop.resize(1024, 1024, Image.INTERPOLATE_BILINEAR)
	# 24-12: الكادر طلع غامق (متوسط ٣٨٫٧ من ٢٥٥) — رفع إضاءة الصورة نفسها.
	crop.adjust_bcs(1.55, 1.10, 1.15)
	map_tex = ImageTexture.create_from_image(crop)
	var d := crop.get_data()
	var acc := 0.0
	var n := 0
	var i := 0
	var step: int = maxi(4, int(d.size() / 20000.0))
	while i + 2 < d.size():
		acc += float(d[i]) + float(d[i + 1]) + float(d[i + 2])
		n += 3
		i += step
	print("MM_AER ortho_tex=", map_tex.get_size(), " mean=", snappedf(acc / maxf(1.0, float(n)), 0.1), " try=", _cap_tries, " town_children=", town.get_child_count(), " town_bounds=", town.get("bounds"))
	if view != null:
		view.queue_redraw()


# 28-12: فريم مرسوم فعليًا لو فيه شاشة، وفريم عادي في الـheadless.
# من غيرها أي await على frame_post_draw بيقف للأبد في الـheadless (مفيش رسم = مفيش إشارة)
# والتحميل كله بيتجمّد عند ٣-٤٪ معالج — السبلاش ما بيتشالش واللعبة ما بتوصلش للمباراة.
func _drawn_frame() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
