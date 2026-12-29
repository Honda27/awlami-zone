extends RefCounted
# ============================================================================
# وحدة roads — الكود منقول من world.gd حرفيًا (تفكيك 26-12، معيار مهند #2).
# الحالة والدوال اللي بره الوحدة بتتقرأ من المضيف `H` — مفيش نسخة تانية من الحالة.
# ============================================================================
var H = null


func _init(host) -> void:
	H = host


func build_road_grid() -> void:
	H.road_grid.clear()
	H.road_grid_asphalt.clear()
	for e in H.street_roads:
		var pts: Array = e[0]
		# 24-12 (السبب المقاس): e[1] = width_m × 0.1328 ≈ ٠٫٨ م ⇒ نصف قطر الشبكة كان ٠٫٩ م
		# والأسفلت المرسوم عرضه ٦ م + رصيف ١٫٢ م ⇒ العشب من ٠٫٩ لـ٤٫٢ م كان بيفضل على الطريق.
		# الشبكة بقت بنصف العرض المرسوم + الرصيف.
		var half_w: float = 3.0 + 1.2 + 2.3
		var half_a: float = 3.2
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var L := a.distance_to(b)
			var steps: int = maxi(1, int(ceil(L)))
			for st_i in steps + 1:
				var q: Vector2 = a.lerp(b, float(st_i) / float(steps))
				var r2: int = int(ceil(half_w))
				for dx in range(-r2, r2 + 1):
					for dz in range(-r2, r2 + 1):
						if Vector2(dx, dz).length() <= half_w:
							H.road_grid[Vector2i(int(floor(q.x)) + dx, int(floor(q.y)) + dz)] = true
						if Vector2(dx, dz).length() <= half_a:
							H.road_grid_asphalt[Vector2i(int(floor(q.x)) + dx, int(floor(q.y)) + dz)] = true
	print("ROADGRID cells=", H.road_grid.size())


# 24-12 (قرار main): الخريطة فيها الشارع الواحد مقسوم لمسارات متوازية على ٠٫٣٨ م.
# بندمج المسارات المتوازية (أقل من ٢ م وزاوية ±١٥°) في طريق واحد.


func merge_parallel_roads(roads: Array) -> Array:
	# 24-12 (قياس): وسيط المسافة من كل طريق لأقرب طريق تاني = ٠٫١٤ م، و٨٥٪ من الطرق
	# متوسطها أقل من ٢ م ⇒ الشارع الواحد متكرر كمسارات فوق بعض. بندمج بالشبكة الكثيفة.
	var order: Array = []
	for i in roads.size():
		var pts0: Array = (roads[i] as Array)[0]
		var L0 := 0.0
		for k0 in range(pts0.size() - 1):
			L0 += (pts0[k0 + 1] - pts0[k0]).length()
		order.append([L0, i])
	order.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	var kept: Array = []
	var grid := {}
	var dropped := 0
	var cell := 4.0
	for item in order:
		var ri: int = int(item[1])
		var pts2: Array = (roads[ri] as Array)[0]
		if pts2.size() < 2:
			continue
		var st1: int = maxi(1, pts2.size() / 8)
		var sum := 0.0
		var n := 0
		for s1 in range(0, pts2.size(), st1):
			var p1: Vector2 = pts2[s1]
			var kx := int(floor(p1.x / cell))
			var kz := int(floor(p1.y / cell))
			var bestd := 1e9
			for dx in range(-2, 3):
				for dz in range(-2, 3):
					var key := Vector2i(kx + dx, kz + dz)
					if not grid.has(key):
						continue
					for q in grid[key]:
						var dd: float = (q as Vector2).distance_to(p1)
						if dd < bestd:
							bestd = dd
			if bestd < 1e8:
				sum += bestd
				n += 1
		if n > 0 and (sum / float(n)) < 2.0:
			dropped += 1
			continue
		kept.append(roads[ri])
		for p2k in pts2:
			var kk := Vector2i(int(floor((p2k as Vector2).x / cell)), int(floor((p2k as Vector2).y / cell)))
			if not grid.has(kk):
				grid[kk] = []
			grid[kk].append(p2k)
	print("ROADMERGE raw=", roads.size(), " merged=", kept.size(), " dropped=", dropped, " thr_m=2.0")
	return kept


func footprint_hits_road(c: Vector2, r: float) -> bool:
	var st: int = int(ceil(r))
	for dx in range(-st, st + 1):
		for dz in range(-st, st + 1):
			var q := Vector2(c.x + float(dx), c.y + float(dz))
			if q.distance_to(c) > r:
				continue
			if H.road_grid_asphalt.has(Vector2i(int(floor(q.x)), int(floor(q.y)))):
				return true
	return false


func near_other_road(rpts: Dictionary, p: Vector2, own_ri: int, r: float) -> bool:
	var c := Vector2i(int(floor(p.x / 4.0)), int(floor(p.y / 4.0)))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var k := Vector2i(c.x + dx, c.y + dz)
			if not rpts.has(k):
				continue
			for e in rpts[k]:
				if int(e[0]) == own_ri:
					continue
				if (e[1] as Vector2).distance_to(p) < r:
					return true
	return false


func on_road(p: Vector3) -> bool:
	return H.road_grid.has(Vector2i(int(floor(p.x)), int(floor(p.z))))


var _chunk_t0 := 0


# 26-12 (main ٨:٠٢): الشوارع كانت بتتبني في فريم واحد ٢٠٥١ م ث. بنقف فريم كل ما
# الشغل يعدي ٤٠ م ث — نفس الناتج بالحرف، بس مفيش فريم بيعدي ٥٠ م ث.
func _chunk() -> void:
	if Time.get_ticks_msec() - _chunk_t0 < 25:
		return
	await H.game.get_tree().process_frame
	_chunk_t0 = Time.get_ticks_msec()


func make_streets() -> void:
	var _st0 := Time.get_ticks_msec()
	# 27-12 (main ٢:٠٠): الخرايط التلاتة كانت بتقرا نفس ملف الطرق (مساكن السلام)
	# فالتخطيط واحد والفرق كان في عدد المباني بس — وده اللي طلّع «نجمة» رايحة للفراغ.
	# دلوقتي كل variant بيولّد شبكة شوارع بمخططه هو: بلوكات مستطيلة، شوارع أفقية
	# ورأسية متقاطعة، وكلها جوّه حدود المدينة.
	var _synth: bool = not OS.get_cmdline_user_args().has("--oldmap")
	var j = null
	if _synth:
		j = _make_grid_roads(int(H.map_variant))
		print("STREETS synth=grid variant=", H.map_variant, " roads=", (j["roads"] as Array).size())
	else:
		var f := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
		if f == null:
			print("STREETS file=missing")
			return
		var _txt := f.get_as_text()
		var _tp := Time.get_ticks_msec()
		j = JSON.parse_string(_txt)
		print("STREETS parse ms=", Time.get_ticks_msec() - _tp, " bytes=", _txt.length())
	if j == null or not (j is Dictionary) or not j.has("roads"):
		print("STREETS bad")
		return
	var minx := 1e9; var maxx := -1e9; var miny := 1e9; var maxy := -1e9
	for r in j["roads"]:
		for p in r["pts"]:
			minx = minf(minx, float(p[0])); maxx = maxf(maxx, float(p[0]))
			miny = minf(miny, float(p[1])); maxy = maxf(maxy, float(p[1]))
	var cx: float = (minx + maxx) * 0.5
	var cy: float = (miny + maxy) * 0.5
	var ext: float = maxf(maxx - minx, maxy - miny)
	if ext <= 0.0:
		print("STREETS bad_extent")
		return
	var sc: float = (H.game.HALF * 2.0) / ext
	if _synth:
		# نقاط الشبكة المولّدة بالإحداثيات النهائية بالمتر حول (0,0) — من غير أي تحجيم.
		cx = 0.0
		cy = 0.0
		sc = 1.0
	var width := 6.0
	# 24-12: نفس التحويل بالظبط (sc + المركز) — الخريطة بتقرا من هنا ومش بتقرا JSON
	var _roads_mm: Array = []
	for r2 in j["roads"]:
		var _pts2: Array = []
		for p2 in r2["pts"]:
			_pts2.append(Vector2((float(p2[0]) - cx) * sc, (float(p2[1]) - cy) * sc))
		# 24-12: حقل "width" في الملف قيمته null لكل الطرق — العرض الحقيقي في "width_m"
		var _wm: float = width
		if r2.has("width_m") and r2["width_m"] != null:
			_wm = float(r2["width_m"])
		elif r2.has("width") and r2["width"] != null:
			_wm = float(r2["width"])
		_roads_mm.append([_pts2, _wm * sc, _wm])
	var _t1 := Time.get_ticks_msec()
	H.street_roads = merge_parallel_roads(_roads_mm)
	print("STREETS phase=merge ms=", Time.get_ticks_msec() - _t1, " roads_in=", _roads_mm.size(), " roads_merged=", H.street_roads.size())
	var _t2 := Time.get_ticks_msec()
	_chunk_t0 = _t2
	var _th := 0
	var _tc := 0
	var _tq := 0
	var _tsw := 0
	var _tswp := 0
	var _tnr := 0
	var _tnrc := 0
	var _in_world := 0
	for r3 in _roads_mm:
		if (r3[0] as Array).size() >= 2:
			_in_world += 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var swst := SurfaceTool.new()
	swst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clst := SurfaceTool.new()
	clst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	var n_sw := 0
	var n_cl := 0
	var roads_wide := 0
	var _roads_lake := 0
	var tiles_lake := 0
	var _width_hist := {}
	var _curb_on: bool = not OS.get_cmdline_user_args().has("--nocrub")
	var curb_st := SurfaceTool.new()
	curb_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_quads := 0
	var roads_park := 0
	var n_park := 0
	# 24-12 (قرار main): الاختيار بالطول — أطول ٤٥٪ من الطرق عليها مباني، والباقي حدائق.
	H.bld_roads.clear()
	H.park_roads.clear()
	var rlens: Array = []
	for ri1 in H.street_roads.size():
		var p1: Array = (H.street_roads[ri1] as Array)[0]
		var L1 := 0.0
		for i4 in range(p1.size() - 1):
			L1 += (p1[i4 + 1] - p1[i4]).length()
		rlens.append([L1, ri1])
	rlens.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
	var sel_n: int = int(round(float(rlens.size()) * 0.68))
	for i5 in rlens.size():
		var ridx: int = int(rlens[i5][1])
		if i5 < sel_n:
			H.bld_roads[ridx] = true
		else:
			H.park_roads[ridx] = true
	var parkst := SurfaceTool.new()
	parkst.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 24-12 (طلب main): شبكة نقاط كل الطرق — بنستخدمها عشان نقص الرصيف وخط المنتصف
	# عند حدود أي طريق تاني (التقاطعات)، بدل بقع رمادية وأبيض متعرج على الأسفلت.
	var rpts := {}
	for ri0 in j["roads"].size():
		await _chunk()
		var pr0: Array = j["roads"][ri0]["pts"]
		for i2 in pr0.size():
			var q0 := Vector2((float(pr0[i2][0]) - cx) * sc, (float(pr0[i2][1]) - cy) * sc)
			var ck0 := Vector2i(int(floor(q0.x / 4.0)), int(floor(q0.y / 4.0)))
			if not rpts.has(ck0):
				rpts[ck0] = []
			rpts[ck0].append([ri0, q0])
	for ri in j["roads"].size():
		await _chunk()
		var r: Dictionary = j["roads"][ri]
		if H.park_roads.has(ri):
			roads_park += 1
		var pts: Array = r["pts"]
		# 24-12 (طلب main): العرض المرسوم بقى من width_m الحقيقي (٣–١٥ م) محصور في ٦–١٥،
		# عشان خط المنتصف يتحط على الطرق الأوسع من ٧ م فعلاً.
		# 24-12 (مقاس على الكادر): عرض width_m الحقيقي (٣–١٥ م) على خريطة مضغوطة ٠٫١٣٢٨
		# خلى الشوارع تتغطى على بعضها وتتحول لبلاطة أسفلت واحدة. العرض المرسوم رجع ٦ م ثابت،
		# وقرار «أوسع من ٧ م» بيتاخد من width_m الحقيقي في الملف.
		# 25-12 (دمج من نسخة الخريطة): العرض من الملف محصور ٣٫٢–٨ م، ١٠ م→٧٫٠ و١٥ م→٨٫٠.
		var _wm: float = float(r.get("width_m", 6.0))
		var dw: float = _wm
		if _wm < 3.2:
			dw = 3.2
		elif _wm <= 8.0:
			dw = _wm
		elif _wm <= 10.0:
			dw = 7.0
		else:
			dw = 8.0
		_width_hist[dw] = int(_width_hist.get(dw, 0)) + 1
		var wide: bool = float(r.get("width_m", 6.0)) > 7.0
		if wide:
			roads_wide += 1
		for i in range(pts.size() - 1):
			var a := Vector2((float(pts[i][0]) - cx) * sc, (float(pts[i][1]) - cy) * sc)
			var b := Vector2((float(pts[i + 1][0]) - cx) * sc, (float(pts[i + 1][1]) - cy) * sc)
			var d := b - a
			if d.length() < 0.02:
				continue
			# 25-12 (دمج): شرائح الطرق كانت بتعدّي على حوض البحيرة — استثناء أي شريحة بتقطعه.
			var _lc := Vector2(H.LAKE_CENTER.x, H.LAKE_CENTER.z)
			var _ab := b - a
			var _tl: float = clampf(((_lc - a).dot(_ab)) / maxf(_ab.length_squared(), 1e-6), 0.0, 1.0)
			if (a + _ab * _tl).distance_to(_lc) < H.LAKE_R + 2.0:
				_roads_lake += 1
				continue
			var u := Vector2(-d.y, d.x).normalized()
			var nrm := u * (dw * 0.5)
			# 25-12 (دمج، قرار main): كيرب ٠٫٢٥ م على حافتي كل طريق بنفس مادة الرصيف.
			if _curb_on:
				var _c0 := Time.get_ticks_usec()
				var _co: float = 0.25
				var _h0 := Time.get_ticks_usec()
				var _ha: float = float(H.game.height_at(a.x, a.y))
				var _hb: float = float(H.game.height_at(b.x, b.y))
				_th += Time.get_ticks_usec() - _h0
				for _sgn in [-1.0, 1.0]:
					var _o0: Vector2 = a + u * (_sgn * (dw * 0.5))
					var _o1: Vector2 = b + u * (_sgn * (dw * 0.5))
					var _i0: Vector2 = a + u * (_sgn * (dw * 0.5 + _co))
					var _i1: Vector2 = b + u * (_sgn * (dw * 0.5 + _co))
					var _y0: float = _ha + 0.16
					var _y1: float = _hb + 0.16
					# 26-12 (main ٨:١٠): set_normal مرة واحدة لكل ربع بدل مرة لكل رأس —
					# نفس الناتج بالحرف (كل الرؤوس UP) و٦ نداءات أقل لكل ربع.
					curb_st.set_normal(Vector3.UP)
					for _v in [Vector3(_o0.x, _y0, _o0.y), Vector3(_o1.x, _y1, _o1.y), Vector3(_i1.x, _y1, _i1.y),
							Vector3(_o0.x, _y0, _o0.y), Vector3(_i1.x, _y1, _i1.y), Vector3(_i0.x, _y0, _i0.y)]:
						curb_st.add_vertex(_v)
					curb_quads += 1
				_tc += Time.get_ticks_usec() - _c0
			var _bx0: float = minf(minf(a.x + nrm.x, a.x - nrm.x), minf(b.x + nrm.x, b.x - nrm.x))
			var _bx1: float = maxf(maxf(a.x + nrm.x, a.x - nrm.x), maxf(b.x + nrm.x, b.x - nrm.x))
			var _bz0: float = minf(minf(a.y + nrm.y, a.y - nrm.y), minf(b.y + nrm.y, b.y - nrm.y))
			var _bz1: float = maxf(maxf(a.y + nrm.y, a.y - nrm.y), maxf(b.y + nrm.y, b.y - nrm.y))
			var _q0 := Time.get_ticks_usec()
			var _qy: float = -1e9
			for _sz in range(5):
				for _sx in range(5):
					_qy = maxf(_qy, float(H.game.height_at(lerpf(_bx0, _bx1, float(_sx) / 4.0), lerpf(_bz0, _bz1, float(_sz) / 4.0))))
			_tq += Time.get_ticks_usec() - _q0
			_qy += 0.30
			var quad := [Vector3(a.x + nrm.x, _qy, a.y + nrm.y), Vector3(b.x + nrm.x, _qy, b.y + nrm.y), Vector3(b.x - nrm.x, _qy, b.y - nrm.y),
				Vector3(a.x + nrm.x, _qy, a.y + nrm.y), Vector3(b.x - nrm.x, _qy, b.y - nrm.y), Vector3(a.x - nrm.x, _qy, a.y - nrm.y)]
			st.set_normal(Vector3.UP)
			for v in quad:
				st.add_vertex(v)
			n += 1
			# 24-12 (طلب main): الطرق اللي مش مختارة للمباني بتبقى حدائق/أرض فاضية مقصودة،
			# بشريط أخضر ٧ م على الجانبين بعد الرصيف.
			# 24-12: كل قطعة بتتقسم لأجزاء ~١٫٥ م، وأي جزء midpoint بتاعه جوه ٣٫٦ م
			# من خط طريق تاني بيتشال ⇒ الرصيف والخط بيقفوا عند حدود التقاطع.
			var _s0 := Time.get_ticks_usec()
			var L := d.length()
			var nsub: int = maxi(1, int(ceil(L / 1.5)))
			for ksub in nsub:
				var t0 := float(ksub) / float(nsub)
				var t1 := float(ksub + 1) / float(nsub)
				var sa := a.lerp(b, t0)
				var sb := a.lerp(b, t1)
				var mid := (sa + sb) * 0.5
				var _nr0 := Time.get_ticks_usec()
				var _near := near_other_road(rpts, mid, ri, 4.6)
				_tnr += Time.get_ticks_usec() - _nr0
				_tnrc += 1
				if _near:
					continue
				var _sw0 := Time.get_ticks_usec()
				for sgn in [-1.0, 1.0]:
					var sf: float = float(sgn)
					var in0: Vector2 = sa + u * (dw * 0.5) * sf
					var in1: Vector2 = sb + u * (dw * 0.5) * sf
					var ou0: Vector2 = sa + u * (dw * 0.5 + 1.2) * sf
					var ou1: Vector2 = sb + u * (dw * 0.5 + 1.2) * sf
					var swq := [Vector3(in0.x, 0, in0.y), Vector3(in1.x, 0, in1.y), Vector3(ou1.x, 0, ou1.y),
						Vector3(in0.x, 0, in0.y), Vector3(ou1.x, 0, ou1.y), Vector3(ou0.x, 0, ou0.y)]
					# 24-12: الرصيف على نفس مستوى ميش الطريق ناقص ٤ سم
					swst.set_normal(Vector3.UP)
					for v in swq:
						v.y = _qy - 0.04
						swst.add_vertex(v)
					n_sw += 1
				_tsw += Time.get_ticks_usec() - _sw0
				if wide:
					var ln := u * 0.14
					var clq := [Vector3(sa.x + ln.x, 0, sa.y + ln.y), Vector3(sb.x + ln.x, 0, sb.y + ln.y), Vector3(sb.x - ln.x, 0, sb.y - ln.y),
						Vector3(sa.x + ln.x, 0, sa.y + ln.y), Vector3(sb.x - ln.x, 0, sb.y - ln.y), Vector3(sa.x - ln.x, 0, sa.y - ln.y)]
					clst.set_normal(Vector3.UP)
					for v in clq:
						v.y = _qy + 0.04
						clst.add_vertex(v)
					n_cl += 1
	var mesh := st.commit()
	if mesh == null:
		print("STREETS mesh=null")
		return
	var mi := MeshInstance3D.new()
	mi.name = "Streets"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # 24-12: ميش واحد بيغطي الخريطة — ظله حساب كامل كل فريم
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	# 24-12: ترتيب رؤوس المربعات بيخلي الوش لتحت ⇒ كان بيتشال بالـcull (مشهد عشب)،
	# ولما اتفتح الـcull طلع أسود لأن الوش التاني نورماله لتحت. UNSHADED بلون أسفلت
	# بيدي رمادي ثابت من أي اتجاه — من غير إعادة بناء رؤوس.
	# 27-12 (main): UNSHADED كانت بتخلي الشارع شريط مسطح مش متأثر بالضوء خالص.
	# النورمالز متعمدة Vector3.UP عند كل رأس، فالمواد العادية بتضيّء صح؛
	# cull معطّل لأن ترتيب الرؤوس كان بيخلي الوش لتحت والـcull بيشيله.
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# 27-12: أسفلت غامق + خشونة عالية (الأسفلت مش لامع).
	m.albedo_color = Color(0.235, 0.239, 0.255)
	m.roughness = 0.90
	m.metallic = 0.0
	# 24-12 (دمج الخريطة): الأسفلت كان لون سادة — تكستشر Asphalt012 triplanar
	# 28-12 (مهند): الشارع الأسود اللامع كان بيكسر الصورة. بقى تراب مدكوك بلا لمعة.
	var _asph_path := "res://textures/terrain/Ground037_color.jpg"
	# 24-12: علم للمقارنة قبل/بعد التنظيف بنفس الزاوية بالظبط
	if OS.get_cmdline_user_args().has("--asphaltold"):
		_asph_path = "res://textures/terrain/Asphalt012_color.jpg"
	# ٢٨-١٢ (main ٧:١٦): الصحرا كمان تراب مدكوك مش أسفلت — نفس تكسترة التراب.
	if int(H.map_variant) == 0:
		_asph_path = "res://textures/desert/large_sandstone_blocks_01.jpg"
	# 27-12 (main ٢:٤٢): v1 قرية — طرق ترابية مش أسفلت. نفس الميش، تكستشر تراب ولون بني.
	if int(H.map_variant) == 1:
		_asph_path = "res://textures/terrain/Ground037_color.jpg"
	# 28-12 (main ٩:٠٤): البلدة المصرية — الشارع ترابي فاتح. variant بيطلع ١ أو ٢ عشوائي،
	# وvariant=1 (القرية) بياخد Ground037 الزيتوني (152,147,88) → الشارع بيبقى أخضر.
	# تكسترة الحجر الرملي (متوسط 146,133,104) × (1.25,1.29,1.33) = (183,172,138).
	if not OS.get_cmdline_user_args().has("--caravanserai"):
		# ٢٩-١٢ (main ٣:٥٣): الافتراضي أسفلت مش حجر رملي فاتح. الحجر الرملي للخان (--caravanserai) بس.
		_asph_path = "res://textures/terrain/Asphalt012_color.jpg"
	var asph_tex: Texture2D = load(_asph_path)
	if asph_tex == null:
		var ai := Image.load_from_file(ProjectSettings.globalize_path(_asph_path))
		if ai != null:
			asph_tex = ImageTexture.create_from_image(ai)
	# ٢٩-١٢: الخامة الناقصة لازم تكون بصوت عالي — لون هادي بيبان شغل مقصود.
	if asph_tex == null:
		print("TEX_FLAT material=road path=", _asph_path, " reason=texture_null (السطح هيطلع لون فلات)")
	if asph_tex != null:
		m.albedo_texture = asph_tex
		m.uv1_triplanar = true
		# 25-12 (قرار main): ٠٫٣٠ = ٣٫٣٣ م — التكرار الأضيق أنعم شكلًا (sd ٢١٫١ مقابل ٢١٫٦).
		# 27-12 (main): تكرار التكسترة كل ~٤٫٥ م بدل ٣٫٣ م — أنسب لشارع بعرض ٨ م.
		m.uv1_scale = Vector3(0.22, 0.22, 0.22)
		# ٢٨-١٢ (main ٦:٥٩): خريطة الصحرا كانت أسفلت أسود بيبلع نص الكادر.
		# تنت رملي غامق على نفس التكسترة = تراب مدكوك، مش أسفلت.
		m.albedo_color = Color(0.35, 0.34, 0.33)
		if int(H.map_variant) == 0:
			# ٢٩-١٢ (main ٣:٥٣): أسفلت يبان أسفلت — بين ٠٫٣٠ و٠٫٤٥ sRGB.
			m.albedo_color = Color(0.35, 0.34, 0.33)
		if int(H.map_variant) == 1:
			# 27-12 (main ٣:٣٤): Ground037 لونه زيتي (152,147,88) — التنت كان بيغمّقه
			# ويسيبه أخضر. تنت بني بيحوّله تراب (≈152,106,48).
			m.albedo_color = Color(1.0, 0.72, 0.55)
		# ٢٩-١٢ (إصلاح مقيس): التنت (1.25,1.29,1.33) كان لحجر الخان الرملي (146,133,104).
		# لما الأسفلت (69,67,67) بقى الافتراضي، التنت ده ضرب السطح لـ(174,174,171) أبيض.
		if OS.get_cmdline_user_args().has("--caravanserai"):
			m.albedo_color = Color(1.25, 1.29, 1.33)
		elif _asph_path.ends_with("Asphalt012_color.jpg"):
			m.albedo_color = Color(0.32, 0.32, 0.33)
		print("STREETS_TEX asphalt=ok variant=", H.map_variant)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	H.add_child(mi)
	# الرصيف: لون أفتح من الأسفلت
	var swm := swst.commit()
	if swm != null:
		var swi := MeshInstance3D.new()
		swi.name = "Sidewalks"
		swi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # 24-12: ميش واحد بيغطي الخريطة — ظله حساب كامل كل فريم
		swi.mesh = swm
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		# ٢٩-١٢ (إصلاح مقيس): الرصيف UNSHADED + albedo (1,1,1) × خرسانة = سطح أبيض ١٧٤ مش بيتأثر بنور.
		sm.albedo_color = Color(0.25, 0.25, 0.26)
		var ctex: Texture2D = load("res://textures/terrain/Concrete034_color.jpg")
		if ctex == null:
			var ci := Image.load_from_file(ProjectSettings.globalize_path("res://textures/terrain/Concrete034_color.jpg"))
			if ci != null:
				ctex = ImageTexture.create_from_image(ci)
		if ctex != null:
			sm.albedo_texture = ctex
			sm.uv1_triplanar = true
			sm.uv1_scale = Vector3(0.35, 0.35, 0.35)
			sm.albedo_color = Color(0.25, 0.25, 0.26)
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		swi.material_override = sm
		H.add_child(swi)
	# ٢٨-١٢ (main ٤:٤١): الخط الأبيض الناصع اتشال — طرق ترابية مفيهاش طلاء.
	# لو احتجنا علامة، تبقى آثار كاوتش أو حجارة (FG_PROPS في scenery.gd).
	var clm := clst.commit()
	if clm != null:
		print("CENTERLINE removed segments=", n_cl, " (طريق ترابي)")
	if _curb_on:
		var _cm := curb_st.commit()
		if _cm != null:
			var _ci := MeshInstance3D.new()
			_ci.name = "Curbs"
			_ci.mesh = _cm
			var _cmat := StandardMaterial3D.new()
			_cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_cmat.albedo_color = Color(0.70, 0.71, 0.74)
			var _ctex: Texture2D = load("res://textures/terrain/Concrete034_color.jpg")
			if _ctex != null:
				_cmat.albedo_texture = _ctex
				_cmat.uv1_triplanar = true
				_cmat.uv1_scale = Vector3(0.35, 0.35, 0.35)
				_cmat.albedo_color = Color(1, 1, 1)
			_cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_ci.material_override = _cmat
			_ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			H.add_child(_ci)
			print("CURBS quads=", curb_quads, " tris=", curb_quads * 2)
	print("ROAD_WIDTHS_DRAWN hist=", _width_hist, " distinct=", _width_hist.size(), " roads_lake_cut=", _roads_lake)
	print("PARK strips=0 removed=1 roads_park=", roads_park, " tiles_lake_cut=", tiles_lake)
	print("SIDEWALK segments=", n_sw, " width_m=1.2")
	print("CENTERLINE segments=", n_cl, " roads_wide=", roads_wide, " of=", j["roads"].size())
	# 24-12 (قرار main): مستوى أسفلت واحد تحت كل البلدة — أي فجوة بين قطع الطرق تبان أسفلت
	# مش حشيش. draw call واحد، وشبكة ٦٠×٦٠ بتتبع ارتفاع الأرض.
	var bxs := 1e9
	var bxe := -1e9
	var bzs := 1e9
	var bze := -1e9
	for e4 in H.street_roads:
		for p4 in (e4[0] as Array):
			bxs = minf(bxs, (p4 as Vector2).x)
			bxe = maxf(bxe, (p4 as Vector2).x)
			bzs = minf(bzs, (p4 as Vector2).y)
			bze = maxf(bze, (p4 as Vector2).y)
	var base_dy := 0.22
	for a9 in OS.get_cmdline_user_args():
		if a9.begins_with("--basey="):
			base_dy = float(a9.substr(8))
	var base_st := SurfaceTool.new()
	base_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 24-12: build_road_grid() بيتنده بعد make_streets()، فمش متاح هنا — بنبني غطاء محلي
	# بنفس منطق الشبكة (نقاط كل ١ م × ±٧ م) عشان نعرف الخلايا القريبة من طريق بس.
	var cov := {}
	for e5 in H.street_roads:
		var p5: Array = e5[0]
		for i5 in range(p5.size() - 1):
			var a5: Vector2 = p5[i5]
			var b5: Vector2 = p5[i5 + 1]
			var st5: int = maxi(1, int(ceil(a5.distance_to(b5))))
			for k5 in st5 + 1:
				var q5: Vector2 = a5.lerp(b5, float(k5) / float(st5))
				var cx5: int = int(floor(q5.x))
				var cz5: int = int(floor(q5.y))
				for dx5 in range(-5, 6):
					for dz5 in range(-5, 6):
						if dx5 * dx5 + dz5 * dz5 <= 25:
							cov[Vector2i(cx5 + dx5, cz5 + dz5)] = true
	# 24-12: الخلايا اللي بعيدة عن أي طريق مبتترسمش — عشان الحشيش المفتوح يفضل حشيش.
	var NBX: int = maxi(1, int(ceil((bxe - bxs) / 4.0)))
	var NBZ: int = maxi(1, int(ceil((bze - bzs) / 4.0)))
	var NB := NBX
	var base_cells := 0
	var _base_skip := 0
	for iz in NBZ:
		for ix in NBX:
			var x0: float = lerpf(bxs, bxe, float(ix) / float(NBX))
			var x1: float = lerpf(bxs, bxe, float(ix + 1) / float(NBX))
			var z0: float = lerpf(bzs, bze, float(iz) / float(NBZ))
			var z1: float = lerpf(bzs, bze, float(iz + 1) / float(NBZ))
			# 24-12 (عيب مقاس): StreetBase كان بيرسم أسفلت فوق سطح البحيرة ويدفنها.
			# بنستثني أي خلية جوه نصف قطر البحيرة.
			if Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5).distance_to(Vector2(H.LAKE_CENTER.x, H.LAKE_CENTER.z)) < H.LAKE_R + 2.0:
				continue
			# 25-12 (دمج، أمر main): البلاطة كانت تحت البلد كلها (١١٢٩٧ خلية ⇒ ٧٨٪ من الكادر
			# أسفلت). بقت تحت خلايا الطرق بس (غطاء ٥ م حوالين نقاط الطرق).
			if not cov.has(Vector2i(int(floor((x0 + x1) * 0.5)), int(floor((z0 + z1) * 0.5)))):
				_base_skip += 1
				continue
			base_cells += 1
			# 24-12: الخلية بتتوسّع ٨ سم من كل ناحية عشان تشقّقات الشبكة ما تبانش كخطوط حشيش.
			x0 -= 0.08
			x1 += 0.08
			z0 -= 0.08
			z1 += 0.08
			var q4 := [Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1),
				Vector3(x0, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)]
			for v4 in q4:
				# 24-12: ميش التضاريس بين رؤوسه بيطلع فوق height_at في الأودية، فالمستوى
				# المسطّح كان بينزل تحته والحشيش بيبان من الفتحات. بناخد أعلى عيّنة في
				# مربع ٤ م حوالين الرأس، وده بيرفع المستوى على قد ما التضاريس طالعة بس.
				var hmax: float = float(H.game.height_at(v4.x, v4.z))
				for sx4 in [-2.2, -1.1, 0.0, 1.1, 2.2]:
					for sz4 in [-2.2, -1.1, 0.0, 1.1, 2.2]:
						hmax = maxf(hmax, float(H.game.height_at(v4.x + sx4, v4.z + sz4)))
				v4.y = hmax + base_dy
				base_st.set_normal(Vector3.UP)
				base_st.add_vertex(v4)
	var bm := base_st.commit()
	if bm != null:
		var bmi := MeshInstance3D.new()
		bmi.name = "StreetBase"
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # 24-12: ميش واحد بيغطي الخريطة — ظله حساب كامل كل فريم
		bmi.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bmat.albedo_color = Color(0.80, 0.80, 0.82)
		# ٢٨-١٢ (main ٨:٥١): StreetBase بلا إضاءة بلون رمادي-مزرق = بلاطة مسطحة في نص البلدة.
		if int(H.map_variant) == 0:
			bmat.albedo_color = Color(0.72, 0.67, 0.55)
		if asph_tex != null:
			bmat.albedo_texture = asph_tex
			bmat.uv1_triplanar = true
			bmat.uv1_scale = Vector3(0.30, 0.30, 0.30)
		bmi.material_override = bmat
		H.add_child(bmi)
		print("STREETBASE bbox=", Vector2(bxs, bzs), "→", Vector2(bxe, bze), " cells=", base_cells, " skipped_far_from_road=", _base_skip, " total_cells=", base_cells + _base_skip)
	print("STREETS road_mesh_faces=", n * 2, " segments=", n, " scale=", snappedf(sc, 0.0001), " width_m=", width, " center=", snappedf(cx, 0.1), ",", snappedf(cy, 0.1), " roads=", _roads_mm.size(), " in_world=", _in_world,
		" mesh_ms=", Time.get_ticks_msec() - _t2,
		" height_us=", _th, " curb_us=", _tc, " q5x5_us=", _tq, " near_road_us=", _tnr, " near_calls=", _tnrc, " sidewalk_us=", _tsw, " segs=", n, " total_ms=", Time.get_ticks_msec() - _st0)
	# ---- هجين (قرار main): بلاطات Kenney للتقاطعات والمنحنيات، والألواح للمسافات ----
	var tile_root := Node3D.new()
	tile_root.name = "RoadTiles"
	H.add_child(tile_root)
	var proto_cross: Node3D = H._city.house_model("res://models/city/kenney-city-roads/road-crossroad.glb")
	var proto_curve: Node3D = H._city.house_model("res://models/city/kenney-city-roads/road-curve.glb")
	# 24-12: شبكة نقاط الطرق المدموجة — التقاطعات بتتحسب عليها مش على المسارات الخام.
	var mrpts := {}
	for ri9 in H.street_roads.size():
		var mpts: Array = (H.street_roads[ri9] as Array)[0]
		for im in mpts.size():
			var qm: Vector2 = mpts[im]
			var ckm := Vector2i(int(floor(qm.x / 4.0)), int(floor(qm.y / 4.0)))
			if not mrpts.has(ckm):
				mrpts[ckm] = []
			mrpts[ckm].append([ri9, qm])
	var junc := {}
	for ri2 in H.street_roads.size():
		var pj: Array = (H.street_roads[ri2] as Array)[0]
		for ij in pj.size():
			var pv: Vector2 = pj[ij]
			if not near_other_road(mrpts, pv, ri2, 3.0):
				continue
			var key := Vector2i(int(floor(pv.x / 12.0)), int(floor(pv.y / 12.0)))
			if not junc.has(key):
				junc[key] = pv
	var crvs: Array = []
	for ri3 in H.street_roads.size():
		var pc: Array = (H.street_roads[ri3] as Array)[0]
		for ic in range(1, pc.size() - 1):
			var q0: Vector2 = pc[ic - 1]
			var q1: Vector2 = pc[ic]
			var q2: Vector2 = pc[ic + 1]
			var d0 := (q1 - q0)
			var d1 := (q2 - q1)
			if d0.length() < 0.5 or d1.length() < 0.5:
				continue
			var ang := rad_to_deg(absf(d0.normalized().angle_to(d1.normalized())))
			if ang > 40.0:
				crvs.append([q1, d0.normalized()])
	var tiles_used := 0
	var _cross_xf: Array = []
	var _curve_xf: Array = []
	if proto_cross != null:
		var step_j: int = maxi(1, int(ceil(float(junc.size()) / 140.0)))
		var kj := 0
		for key2 in junc:
			kj += 1
			if kj % step_j != 0:
				continue
			var pj2: Vector2 = junc[key2]
			# 25-12 (دمج): بلاطات التقاطعات/المنحنيات جوّه حوض البحيرة.
			if Vector2(pj2.x - H.LAKE_CENTER.x, pj2.y - H.LAKE_CENTER.z).length() < H.LAKE_R + 5.0:
				tiles_lake += 1
				continue
			var t: Node3D = proto_cross.duplicate() as Node3D
			tile_root.add_child(t)
			var bb: AABB = H._city.model_aabb(t)
			var kk: float = 6.0 / maxf(bb.size.x, 0.01)
			t.scale = Vector3(kk, kk, kk)
			t.position = Vector3(pj2.x, float(H.game.height_at(pj2.x, pj2.y)) + 0.09, pj2.y)
			# 24-12: بنجمع التحويلات بدل نود لكل تقاطع (١١٠ نداء → ٢)
			_cross_xf.append(Transform3D(Basis().scaled(Vector3(kk, kk, kk)), t.position))
			t.queue_free()
			tiles_used += 1
	var curves_used := 0
	if proto_curve != null:
		var step_c: int = maxi(1, int(ceil(float(crvs.size()) / 120.0)))
		var kc := 0
		for item in crvs:
			kc += 1
			if kc % step_c != 0:
				continue
			var pv2: Vector2 = item[0]
			var dv2: Vector2 = item[1]
			if Vector2(pv2.x - H.LAKE_CENTER.x, pv2.y - H.LAKE_CENTER.z).length() < H.LAKE_R + 5.0:
				tiles_lake += 1
				continue
			var t2: Node3D = proto_curve.duplicate() as Node3D
			tile_root.add_child(t2)
			var bb2: AABB = H._city.model_aabb(t2)
			var kk2: float = 6.0 / maxf(bb2.size.x, 0.01)
			t2.scale = Vector3(kk2, kk2, kk2)
			t2.position = Vector3(pv2.x, float(H.game.height_at(pv2.x, pv2.y)) + 0.09, pv2.y)
			t2.rotation.y = atan2(dv2.x, dv2.y)
			_curve_xf.append(Transform3D(Basis(Vector3.UP, t2.rotation.y).scaled(Vector3(kk2, kk2, kk2)), t2.position))
			t2.queue_free()
			curves_used += 1
	for _pair in [[proto_cross, _cross_xf], [proto_curve, _curve_xf]]:
		var _pr = _pair[0]
		var _xfs: Array = _pair[1]
		if _pr == null or _xfs.is_empty():
			continue
		var _pm: ArrayMesh = H._city.merge_scene_mesh(_pr)
		if _pm == null:
			continue
		var _mmr := MultiMesh.new()
		_mmr.transform_format = MultiMesh.TRANSFORM_3D
		_mmr.mesh = _pm
		_mmr.instance_count = _xfs.size()
		for _i4 in _xfs.size():
			_mmr.set_instance_transform(_i4, _xfs[_i4])
		var _mmri := MultiMeshInstance3D.new()
		_mmri.multimesh = _mmr
		_mmri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile_root.add_child(_mmri)
	print("ROADTILES cross=", tiles_used, " curve=", curves_used, " junc_found=", junc.size(), " curves_found=", crvs.size(), " types_used=2")



# ٢٤-١٢: المدينة من بيانات OSM (١٠٣٥٤ مبنى) بموديلات Kenney city-commercial،
# على نفس مقياس ومركز الشوارع. عدد محدود عشان الأداء في القياس.


# 27-12 (main ٢:٠٠): مولّد شبكة شوارع لكل خريطة — بلوكات مستطيلة وشوارع متقاطعة.
# v0 مدينة كثيفة · v1 قرية/ضواحي متباعدة · v2 صناعية بأحواض طويلة.
func _make_grid_roads(variant: int) -> Dictionary:
	var half := 470.0
	var step_x := 64.0
	var step_z := 64.0
	var w_main := 8.0
	var w_minor := 6.0
	var jitter := 3.0
	var skip := 0.0
	if variant == 1:
		half = 232.0
		step_x = 108.0
		step_z = 108.0
		w_main = 6.5
		w_minor = 5.0
		jitter = 16.0
		skip = 0.22
	elif variant == 2:
		# 27-12 (main ٢:٢٤): الأرض الملعوبة ٥٠٠×٥٠٠ (main.HALF=250) — أي شبكة أكبر بتتقص،
		# فكان ٧٤٪ من خانات v2 بره الأرض واتشالوا. الشبكة بقت جوّه الحدود.
		# 27-12 (main ٣:٢٦): ممر خطي — شوارع أفقية متوازية طويلة وقاطعين بس.
		half = 232.0
		step_x = 232.0
		step_z = 58.0
		w_main = 12.0
		w_minor = 8.0
		jitter = 2.0
		skip = 0.04
	else:
		# 27-12 (main ٠٤:٠٣): الشوارع كانت ماشية لآخر الكادر بره المباني.
		# الشبكة بقت ٣٨٠×٣٨٠ جوّه كادر ٤٠٠ م — آخر طريق بيخلص مع آخر مبنى.
		# ومسافات أوسع تفاوتًا (٠٫٥٥–١٫٨٥) عشان الشبكة تبان مكسورة فعلًا.
		half = 190.0
		step_x = 45.0
		step_z = 45.0
		w_main = 9.0
		w_minor = 5.5
		jitter = 6.0
		skip = 0.05
	if variant == 1:
		return _make_village_roads()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7000 + variant * 131
	var roads: Array = []
	# 27-12 (main ٢:٠٦): بنسجّل خطوط الشبكة على الـhost عشان city.gd يبني البلوكات
	# على نفس الخطوط بالظبط — البلوكات والمباني مش هتتفق غير كده.
	H.grid_x = []
	H.grid_z = []
	H.grid_w_main = w_main
	H.grid_w_minor = w_minor
	# 27-12 (main ٣:٢٦): شبكة مكسورة — مسافات مختلفة بين الشوارع، شارع رئيسي أعرض،
	# وشوارع مبتوصلش (بتخلص في نص الطريق) عشان الخريطة متبقاش «مصنوعة بالمسطرة».
	var zlines: Array = []
	var zc: float = -half
	while zc <= half:
		zlines.append(zc + rng.randf_range(-jitter, jitter))
		zc += step_z * rng.randf_range(0.80, 1.40)
	var xlines: Array = []
	var xc: float = -half
	while xc <= half:
		xlines.append(xc + rng.randf_range(-jitter, jitter))
		xc += step_x * rng.randf_range(0.80, 1.40)
	for iz in zlines.size():
		if skip > 0.0 and rng.randf() < skip:
			continue
		var z0: float = float(zlines[iz])
		var w: float = w_main if (iz % 3) == 0 else w_minor
		if absf(z0) < 14.0:
			w = w_main * 1.8
		(H.grid_z as Array).append(z0)
		var cut := 0.0
		if rng.randf() < 0.30:
			cut = half * rng.randf_range(0.25, 0.6)
		var from_left: bool = rng.randf() < 0.5
		var xa: float = -half + (cut if from_left else 0.0)
		var xb: float = half - (cut if not from_left else 0.0)
		var pts: Array = []
		var x2: float = xa
		while x2 <= xb + 0.01:
			pts.append([x2, z0 + rng.randf_range(-jitter * 0.3, jitter * 0.3)])
			x2 += 12.0
		roads.append({"pts": pts, "width_m": w, "width": w})
	for ix in xlines.size():
		if skip > 0.0 and rng.randf() < skip:
			continue
		var x0: float = float(xlines[ix])
		var w2: float = w_main if (ix % 3) == 0 else w_minor
		if absf(x0) < 14.0:
			w2 = w_main * 1.8
		(H.grid_x as Array).append(x0)
		var cut2 := 0.0
		if rng.randf() < 0.30:
			cut2 = half * rng.randf_range(0.25, 0.6)
		var from_top: bool = rng.randf() < 0.5
		var za: float = -half + (cut2 if from_top else 0.0)
		var zb: float = half - (cut2 if not from_top else 0.0)
		var pts2: Array = []
		var z2: float = za
		while z2 <= zb + 0.01:
			pts2.append([x0 + rng.randf_range(-jitter * 0.3, jitter * 0.3), z2])
			z2 += 12.0
		roads2_add(roads, pts2, w2)
	return {"roads": roads}


func roads2_add(roads: Array, pts: Array, w: float) -> void:
	roads.append({"pts": pts, "width_m": w, "width": w})


# 27-12 (main ٣:٢٢): قرية v1 — مفيش شبكة. ٣ تجمعات، لكل واحدة حلقة ملتوية ومسالك
# بتطلع منها، وطريق بيوصل التجمعات. الطرق بترقّ وتخلص عند آخر بيت.
func _make_village_roads() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	var roads: Array = []
	H.hamlets = []
	var centres: Array = []
	var tries := 0
	while centres.size() < 3 and tries < 400:
		tries += 1
		var p := Vector2(rng.randf_range(-150.0, 150.0), rng.randf_range(-150.0, 150.0))
		var ok := true
		for c in centres:
			if p.distance_to(c) < 130.0:
				ok = false
				break
		if ok:
			centres.append(p)
	if centres.size() < 3:
		centres = [Vector2(-90.0, -70.0), Vector2(80.0, 40.0), Vector2(-10.0, 120.0)]
	H.hamlets = centres
	H.grid_x = []
	H.grid_z = []
	H.grid_w_main = 6.5
	H.grid_w_minor = 5.0
	for ci in centres.size():
		var c: Vector2 = centres[ci]
		# حلقة ملتوية حول التجمع
		var ring: Array = []
		var n_pts := 14
		var rad: float = 46.0 + rng.randf_range(-8.0, 8.0)
		for k in n_pts + 1:
			var a: float = TAU * float(k) / float(n_pts)
			var rr: float = rad + sin(a * 3.0 + float(ci)) * 7.0 + rng.randf_range(-2.5, 2.5)
			ring.append([c.x + cos(a) * rr, c.y + sin(a) * rr])
		roads.append({"pts": ring, "width_m": 5.5, "width": 5.5})
		# ٤ مسالك من الحلقة للخارج، بتنتهي عند آخر بيت (مش في الفراغ)
		for k2 in 4:
			var a2: float = TAU * float(k2) / 4.0 + rng.randf_range(-0.3, 0.3)
			var pts: Array = []
			var r0: float = rad
			while r0 < rad + 34.0:
				var w: float = sin((r0 - rad) / 34.0 * PI) * 3.0
				pts.append([c.x + cos(a2) * r0 + rng.randf_range(-w, w), c.y + sin(a2) * r0 + rng.randf_range(-w, w)])
				r0 += 9.0
			roads.append({"pts": pts, "width_m": 4.5, "width": 4.5})
	# طرق بتوصل التجمعات ببعض
	for ci2 in centres.size():
		var a3: Vector2 = centres[ci2]
		var b3: Vector2 = centres[(ci2 + 1) % centres.size()]
		var seg: Array = []
		var steps := 10
		for k3 in steps + 1:
			var t3: float = float(k3) / float(steps)
			var p3: Vector2 = a3.lerp(b3, t3)
			# انحناء عضوي في النص
			var bend: float = sin(t3 * PI) * 16.0
			p3 += Vector2(-(b3 - a3).y, (b3 - a3).x).normalized() * bend * (1.0 if ci2 % 2 == 0 else -1.0)
			seg.append([p3.x, p3.y])
		roads.append({"pts": seg, "width_m": 6.0, "width": 6.0})
	print("STREETS village=1 hamlets=", centres.size(), " roads=", roads.size())
	return {"roads": roads}
