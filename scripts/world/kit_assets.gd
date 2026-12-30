extends RefCounted
# ============================================================================
# وحدة kit_assets — ٢٩-١٢ (main ٨:٠٦): توصيل الأصول اللي على الديسك ومش موصولة.
#   · addons-unused/models-buildings  477 ملف — كِت قرية مودولار (مش ٤٧٧ مبنى)
#   · addons-unused/vehicles          104 ملف — ٣٠ مركبة بر + ٣٠ مركب مية + قطع
# القاعدة: الأصل الموجود يتوصّل الأول، ومفيش رقم في الـprint مش مقيس من الشجرة.
# ============================================================================
var H = null

const BIDX := "res://data/buildings_index.json"
const VIDX := "res://data/vehicles_index.json"

# قطع بتقف لوحدها كمعلم (مش محتاجة تركيب مع قطعة تانية)
const SOLO := [
	"lighthouse", "water_tower", "mine_adit", "oven_bread", "standing_stone",
	"sea_arch", "lychgate", "guardbox", "privy", "weighhouse", "smokehouse",
	"spire", "bellcote", "headstone", "grave_variety", "heap_hay", "heap_logs",
	"heap_sacks", "heap_stooks", "log_fallen", "net_loft_ruin", "cairn",
	"crane_derrick", "fountain_basin", "fountain_centre", "fountain_trough",
	"hole_window",
]
# قطع تركيب — بتتجمّع في مبنى (plinth + wall + roof + gable + door + window)
const PIECE := [
	"wall", "roof", "gable", "plinth", "door", "window", "chimney", "dormer",
	"balcony", "stair", "infill", "shutters", "oriel", "stain", "cottage_ruin",
	"chapel", "barn", "hall", "tower", "windmill", "ship", "jetty", "ropewalk",
	"shed", "leanto", "granary", "inn", "stable", "fountain_spout", "cross_ridge",
]
const NATURE := ["tree", "bush", "tuft", "fern", "gorse", "heather", "bracken",
	"bramble", "reeds", "lily", "larkspur", "thrift", "grass", "mushrooms", "rock"]


func _init(host) -> void:
	H = host


func _idx(path: String) -> Array:
	if not FileAccess.file_exists(path):
		print("KIT no_index path=", path)
		return []
	var f := FileAccess.open(path, FileAccess.READ)
	var doc = JSON.parse_string(f.get_as_text())
	if doc == null or not (doc is Dictionary):
		return []
	return (doc as Dictionary).get("items", [])


func _settlements() -> Array:
	var zf := FileAccess.open("res://data/zones.json", FileAccess.READ)
	if zf == null:
		return []
	var zd = JSON.parse_string(zf.get_as_text())
	if not (zd is Dictionary):
		return []
	return (zd as Dictionary).get("settlements", [])


func _base(p: String) -> String:
	return p.get_file().get_basename()


func _kind_of(n: String) -> String:
	for k in NATURE:
		if n.begins_with(k + "_") or n == k:
			return "nature"
	for k in SOLO:
		if n.begins_with(k + "_") or n == k:
			return "solo"
	for k in PIECE:
		if n.begins_with(k + "_") or n == k:
			return "piece"
	return "piece"


var _mesh_cache: Dictionary = {}


func _mesh_of(p: String) -> ArrayMesh:
	# ٢٩-١٢ (main ١٠:٢٥): كان بيعيد تحميل ودمج نفس الموديل لكل نسخة — ميش مكرر
	# و+١٩٨ ميجا. دلوقتي الميش الواحد بيتشارك بين كل نسخه.
	if _mesh_cache.has(p):
		return _mesh_cache[p] as ArrayMesh
	var nd: Node3D = H._scenery._glb_scene(p)
	if nd == null:
		return null
	var m: ArrayMesh = null
	var mis := nd.find_children("*", "MeshInstance3D", true, false)
	if mis.size() == 1 and (mis[0] as MeshInstance3D).mesh is ArrayMesh:
		m = (mis[0] as MeshInstance3D).mesh as ArrayMesh
	else:
		m = H._scenery._merge_node_mesh(nd)
	# ٢٩-١٢ (main ٨:٣١): تشخيص الاستوديو — تكستشر الـglTF مدمج من غير resource_path
	# وملك مستند المصدر. تحرير النود بيموّت الصورة والمادة تفضل ⇒ أسود.
	# ٢٩-١٢ (main ١٠:٢٥): المادة والتكستشر بقوا نسخة مستقلة فوق، فمشهد المصدر يتفرّغ
	# فورًا — كان بيتحفظ في _src_keep وده كان بيحبس +٢٠٠ ميجا.
	nd.queue_free()
	# ٢٩-١٢ (main ٨:٣١) إصلاح ٣ من الاستوديو: نسخة مستقلة من المادة والتكستشر
	# قبل ما مستند المصدر يتحرر — التكستشر المدمج من غير resource_path بيموت معاه.
	for si2 in m.get_surface_count():
		var mt2: Material = m.surface_get_material(si2)
		if mt2 is StandardMaterial3D:
			var sm2 := (mt2 as StandardMaterial3D).duplicate() as StandardMaterial3D
			if sm2.albedo_texture != null:
				sm2.albedo_texture = sm2.albedo_texture.duplicate()
			m.surface_set_material(si2, sm2)
	_mesh_cache[p] = m
	return m


# ٢٩-١٢: توزيع المعالم على المستوطنات حسب نوعها — الخرايب تاخد الحجر والآثار،
# والمخازن تاخد الوزنة والرصيف، ونقاط التفتيش تاخد الكشك.
func _solo_for(kind: String, n: String) -> bool:
	if kind == "ruins":
		return (n.begins_with("standing_stone") or n.begins_with("headstone")
			or n.begins_with("grave_variety") or n.begins_with("cairn")
			or n.begins_with("net_loft_ruin") or n.begins_with("oven_bread")
			or n.begins_with("heap_"))
	if kind == "warehouse":
		return (n.begins_with("weighhouse") or n.begins_with("crane_derrick")
			or n.begins_with("water_tower") or n.begins_with("heap_sacks"))
	if kind == "checkpoint":
		return (n.begins_with("guardbox") or n.begins_with("lychgate"))
	if kind == "village":
		return (n.begins_with("lighthouse") or n.begins_with("smokehouse")
			or n.begins_with("privy") or n.begins_with("bellcote")
			or n.begins_with("spire") or n.begins_with("fountain_basin")
			or n.begins_with("fountain_centre") or n.begins_with("fountain_trough")
			or n.begins_with("log_fallen") or n.begins_with("sea_arch")
			or n.begins_with("mine_adit"))
	return false


# ٢٩-١٢: قياس مقاسات الموديول من الميش نفسه — أساس تجميع البيوت من القطع.
func measure_pieces() -> void:
	var bidx := _idx(BIDX)
	var n_all := 0
	var by_kind := {}
	for it in bidx:
		var p := str(it.get("path", ""))
		var n := _base(p)
		if _kind_of(n) != "piece":
			continue
		var m: ArrayMesh = _mesh_of(p)
		if m == null:
			print("KITM_FAIL ", n)
			continue
		var bb: AABB = m.get_aabb()
		n_all += 1
		var pre := n.split("_")[0]
		by_kind[pre] = int(by_kind.get(pre, 0)) + 1
		print("KITM %s size=(%.2f,%.2f,%.2f) off=(%.2f,%.2f,%.2f) tris=%d" % [
			n, bb.size.x, bb.size.y, bb.size.z, bb.position.x, bb.position.y, bb.position.z,
			m.get_faces().size() / 3])
	print("KITM_TOTAL pieces=", n_all)


# ============================================================================
# ٢٩-١٢ (main ٨:١٦): ٤–٦ قوالب بيت متجمّعة من الـ٣٤٠ قطعة المودولار.
# الشبكة المقيسة: bay 2.50 م · حيطة 3.29 م · قاعدة h12 = 1.20 م فوق الأرض.
# ============================================================================

var _tpl_cache: Dictionary = {}
var _tick_n := 0


# ٢٩-١٢ (main ١٠:٢٥): تسليم الفريم كل ٢٠ عنصر — المكتبة تتحمّل واللاعب شايف.
func _tick() -> void:
	_tick_n += 1
	if _tick_n % 20 == 0:
		await H.game.get_tree().process_frame
var _src_keep: Array = []


var _path_by_name: Dictionary = {}


func _resolve(n: String) -> String:
	if _path_by_name.is_empty():
		for it in _idx(BIDX):
			var pp := str(it.get("path", ""))
			_path_by_name[_base(pp)] = pp
	return str(_path_by_name.get(n, ""))


func _piece(n: String) -> ArrayMesh:
	if _tpl_cache.has(n):
		return _tpl_cache[n] as ArrayMesh
	var full := _resolve(n)
	if full == "":
		print("KIT_TPL_MISSING ", n)
		return null
	var m: ArrayMesh = _mesh_of(full)
	_tpl_cache[n] = m
	return m


func _add_side(parts: Array, path: String, origin: Vector3, rot: float, count: int, bay: float) -> void:
	var dir := Vector3(cos(rot), 0.0, -sin(rot))
	for i in count:
		var m: ArrayMesh = _piece(path)
		if m == null:
			continue
		parts.append({"m": m, "xf": Transform3D(Basis(Vector3.UP, rot), origin + dir * (float(i) * bay))})


func _add_one(parts: Array, path: String, pos: Vector3, rot: float) -> void:
	var m: ArrayMesh = _piece(path)
	if m == null:
		return
	parts.append({"m": m, "xf": Transform3D(Basis(Vector3.UP, rot), pos)})


# قالب مستطيل: W باي عرض × عمق 3.04 م، بقاعدة + حيطة + سطح مستوي + مدخل + مدخنة.
func _box_house(w_bays: int, plinth: String, wall: String, roof: String, with_door: bool) -> Array:
	var parts: Array = []
	var bay := 2.5
	var depth := 3.04
	var w := float(w_bays) * bay
	var y0 := 0.0
	# ٢٩-١٢: المنسوب بيتحسب من مقاس القطعة نفسها — h12 قاعدة ١٫٣٠ وh24 ٢٫٤٩،
	# فلو حطيت رقم ثابت القالب الطويل بيطلع نفس القصير (اتقاست: الاتنين 6.75 م).
	var pm: ArrayMesh = _piece(plinth)
	var wm: ArrayMesh = _piece(wall)
	var y1: float = 0.0 if pm == null else (pm.get_aabb().position.y + pm.get_aabb().size.y)
	var y2: float = y1 + (0.0 if wm == null else wm.get_aabb().size.y)
	# ٢٩-١٢: السقف مرسوم حول z=-1.79 والحيطة على z=0..3.04 — الإزاحة من AABB السقف نفسه.
	var rm: ArrayMesh = _piece(roof)
	var roof_dz: float = 0.0 if rm == null else -rm.get_aabb().position.z
	for i in w_bays:
		_add_one(parts, plinth, Vector3(float(i) * bay, y0, 0.0), 0.0)
		_add_one(parts, roof, Vector3(float(i) * bay, y2, roof_dz), 0.0)
	# ٢٩-١٢: باي الباب بيتحط بقطعتين بحلقة باب (wall_ashlar_door_l/r) مش حيطة صمّاء —
	# الباب كان مدفون جوّه الحيطة فمبيبانش في الكادر.
	var door_bay: int = w_bays / 2 if with_door else -1
	for bi in w_bays:
		if bi == door_bay:
			_add_one(parts, "wall_ashlar_door_l", Vector3(float(bi) * bay, y1, 0.0), 0.0)
			_add_one(parts, "wall_ashlar_door_r", Vector3(float(bi) * bay + 1.25, y1, 0.0), 0.0)
			_add_one(parts, "door_plank_l", Vector3(float(bi) * bay + 0.35, y1, 0.06), 0.0)
			_add_one(parts, "door_plank_r", Vector3(float(bi) * bay + 1.43, y1, 0.06), 0.0)
		else:
			_add_one(parts, wall, Vector3(float(bi) * bay, y1, 0.0), 0.0)
	_add_side(parts, wall, Vector3(w, y1, depth), PI, w_bays, bay)
	_add_side(parts, wall, Vector3(w, y1, 0.0), -PI * 0.5, 1, depth)
	_add_side(parts, wall, Vector3(0.0, y1, depth), PI * 0.5, 1, depth)
	if with_door:
		_add_one(parts, "door_plank_l", Vector3(w * 0.5 - 0.75, y1, 0.10), 0.0)
		_add_one(parts, "door_plank_r", Vector3(w * 0.5 + 0.05, y1, 0.10), 0.0)
		_add_one(parts, "chimney_stone_ridge_a", Vector3(w - 0.6, y2 + 0.6, -0.9), 0.0)
	return parts


func make_templates() -> void:
	var t0 := Time.get_ticks_msec()
	var defs: Array = [
		{"n": "kit_flat2", "w": 2, "p": "plinth_found_h12_a", "wa": "wall_ashlar_u_a", "r": "roof_flat_parapet_a", "door": true},
		{"n": "kit_flat3", "w": 3, "p": "plinth_found_h12_a", "wa": "wall_ashlar_u_window_a", "r": "roof_flat_parapet_a", "door": true},
		{"n": "kit_tall2", "w": 2, "p": "plinth_found_h24_a", "wa": "wall_ashlar_u_a", "r": "roof_flat_parapet_a", "door": true},
		{"n": "kit_arcade3", "w": 3, "p": "plinth_found_h12_a", "wa": "wall_arcade_a", "r": "roof_flat_parapet_a", "door": false},
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7712
	var base := Vector3(-120.0, 0.0, -30.0)
	var idx := 0
	var placed := 0
	for d in defs:
		var parts: Array = _box_house(int(d["w"]), str(d["p"]), str(d["wa"]), str(d["r"]), bool(d["door"]))
		if parts.is_empty():
			print("KIT_TPL_FAIL name=", d["n"])
			continue
		# ٢٩-١٢: الدمج بـappend_from (بيحافظ على UV والـmaterial) — الدمج القديم
		# بـadd_vertex كان بيرمي UV فالقوالب طلعت صناديق رمادية مفيهاش شبابيك.
		var holder := Node3D.new()
		var box := AABB()
		var first := true
		for pt in parts:
			var mm: ArrayMesh = pt["m"] as ArrayMesh
			var xf: Transform3D = pt["xf"] as Transform3D
			var bb: AABB = xf * mm.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
			var mii := MeshInstance3D.new()
			mii.mesh = mm
			mii.transform = xf
			holder.add_child(mii)
		# ٢٩-١٢ (main ٨:٣٠): الدمج هو اللي بيطلّع الميش أسود — القطع بتفضل عُقد ميش منفصلة
		# زي نمط البيوت المصرية اللي نجح، والـtris بتتحسب من القطع نفسها.
		# ٢٩-١٢: مفيش دمج خالص — كل قطعة عقدة ميش بمادتها الأصلية.
		var tris := 0
		for pt in parts:
			var mm3: ArrayMesh = pt["m"] as ArrayMesh
			tris += mm3.get_faces().size() / 3
		holder.free()
		# ٢٩-١٢ (main ٨:٣١): المادة اتصلحت (mat_ok=true) — القوالب بترجع البلدة،
		# نسخة عند كل قرية (٦ قرى) على مسافة من المركز.
		for si in _settlements().size():
			var sv: Dictionary = _settlements()[si]
			if str(sv.get("kind", "")) != "village":
				continue
			var cx := float(sv.get("cx", 0.0))
			var cz := float(sv.get("cz", 0.0))
			var rad := float(sv.get("radius_m", 60.0))
			var ang := rng.randf() * TAU
			var px := cx + cos(ang) * rad * rng.randf_range(0.40, 0.65)
			var pz := cz + sin(ang) * rad * rng.randf_range(0.40, 0.65)
			var gy := float(H.game.height_at(px, pz))
			if gy < float(H.game.LAKE_WATER_Y) + 0.8:
				continue
			var nd := Node3D.new()
			nd.name = "KitTpl_" + str(d["n"]) + "_" + str(si)
			for pt2 in parts:
				var mm2: ArrayMesh = pt2["m"] as ArrayMesh
				var xf2: Transform3D = pt2["xf"] as Transform3D
				var pi := MeshInstance3D.new()
				pi.mesh = mm2
				pi.transform = xf2
				nd.add_child(pi)
			nd.position = Vector3(px, gy, pz)
			nd.rotation.y = rng.randf() * TAU
			H.add_child(nd)
			print("KIT_TPL_AT name=%s pos=(%.1f,%.1f) y=%.2f" % [str(d["n"]), px, pz, gy])
			placed += 1
		var surf_n := 0
		var mat_ok := 0
		var tex_ok := 0
		for pt3 in parts:
			var mm4: ArrayMesh = pt3["m"] as ArrayMesh
			for s4 in mm4.get_surface_count():
				surf_n += 1
				var mt: Material = mm4.surface_get_material(s4)
				if mt != null:
					mat_ok += 1
					if mt is StandardMaterial3D and (mt as StandardMaterial3D).albedo_texture != null:
						tex_ok += 1
		print("KIT_TPL name=%s bays=%d parts=%d size=(%.2f,%.2f,%.2f) tris=%d surfaces=%d" % [
			d["n"], int(d["w"]), parts.size(), box.size.x, box.size.y, box.size.z, tris, surf_n])
		print("TPL mat_ok=%s tex_ok=%s name=%s surfaces=%d with_mat=%d with_tex=%d" % [
			str(mat_ok == surf_n), str(tex_ok == surf_n), d["n"], surf_n, mat_ok, tex_ok])
		idx += 1
	print("KIT_TPL_TOTAL templates=%d instances=%d ms=%d" % [idx, placed, Time.get_ticks_msec() - t0])


# ٢٩-١٢ (main ٨:١٨): كادر من رندر اللعبة نفسها بعد ما الكِت والقوالب اتحطوا —
# قبل ما اللعب يبدأ (البوكس بيموت OOM بعد كده).
func shot_town() -> void:
	var px := -750.0
	var pz := -570.0
	var gy := float(H.game.height_at(px, pz))
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 900.0
	H.add_child(cam)
	var _camx := 600.0
	var _camz := 70.0
	cam.global_position = Vector3(_camx, float(H.game.height_at(_camx, _camz)) + 22.0, _camz)
	cam.look_at(Vector3(520.0, float(H.game.height_at(520.0, 0.0)) + 6.0, 0.0), Vector3.UP)
	cam.current = true
	# ٢٩-١٢: شاشة التحميل بتغطي الكادر — تتخفي قبل الالتقاط وترجع بعده.
	var _hidden: Array = []
	for cl in H.game.find_children("*", "CanvasLayer", true, false):
		var c2 := cl as CanvasLayer
		if c2.visible:
			c2.visible = false
			_hidden.append(c2)
	for ct in H.game.find_children("*", "Control", true, false):
		var c3 := ct as Control
		if c3.visible and c3.get_parent() is CanvasLayer:
			c3.visible = false
			_hidden.append(c3)
	print("KITSHOT hidden=", _hidden.size())
	# ٢٩-١٢ (main ٨:٣٨): الكادر كان غامق لأن مفيش شمس ولا بيئة في الشجرة وقت الالتقاط
	# (LIGHT suns=0 envs=0) — البناء لسه ما وصلش _make_environment. بننده دالة اللعبة
	# نفسها قبل الالتقاط، مش بنغيّر إعدادات.
	var _root: Node = H.game.get_tree().root
	if _root.find_children("*", "WorldEnvironment", true, false).is_empty() and H.game.has_method("_make_environment"):
		H.game.call("_make_environment")
		print("KITSHOT built_env=1")
	var _suns: Array = _root.find_children("*", "DirectionalLight3D", true, false)
	print("LIGHT suns=", _suns.size())
	for _sn in _suns:
		var _dl := _sn as DirectionalLight3D
		print("LIGHT sun name=%s energy=%.2f rot=%.1f/%.1f shadow=%s dist=%.0f" % [
			_dl.name, _dl.light_energy, _dl.rotation_degrees.x, _dl.rotation_degrees.y,
			str(_dl.shadow_enabled), _dl.directional_shadow_max_distance])
	var _wes: Array = _root.find_children("*", "WorldEnvironment", true, false)
	print("LIGHT envs=", _wes.size())
	for _we in _wes:
		var _en: Environment = (_we as WorldEnvironment).environment
		if _en != null:
			print("LIGHT env name=%s ambient=%.2f exposure=%.2f tonemap=%d fog=%s bg=%d" % [
				(_we as Node).name, _en.ambient_light_energy, _en.tonemap_exposure,
				_en.tonemap_mode, str(_en.fog_enabled), _en.background_mode])
	print("KITSHOT cam=", cam.global_position, " yard=(-120,", snappedf(gy, 0.1), ",-30)")
	# ٢٩-١٢ (main ٨:٤٢): لازم نتأكد إن الـviewport بيرسم أصلًا — وقت التحميل ممكن يكون
	# update_mode مش ALWAYS فبناخد فريم قديم من غير شمس ولا بيئة.
	var _vp: Viewport = H.game.get_viewport()
	if _vp is SubViewport:
		(_vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for _i in 6:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var _sun2: DirectionalLight3D = null
	for _s3 in H.game.get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_sun2 = _s3 as DirectionalLight3D
		break
	print("SUN rot=%s energy=%.2f shadow=%s" % [str(_sun2.rotation_degrees) if _sun2 != null else "none",
		-1.0 if _sun2 == null else _sun2.light_energy, str(_sun2 != null and _sun2.shadow_enabled)])
	print("CAM pos=%s rot=%s fov=%.0f current=%s" % [str(cam.global_position), str(cam.rotation_degrees), cam.fov, str(cam.current)])
	print("LIGHT suns=%d envs=%d upd=%d" % [
		H.game.get_tree().root.find_children("*", "DirectionalLight3D", true, false).size(),
		H.game.get_tree().root.find_children("*", "WorldEnvironment", true, false).size(),
		0 if _vp is Window else int((_vp as SubViewport).render_target_update_mode)])
	var img: Image = H.game.get_viewport().get_texture().get_image()
	if img == null:
		print("KITSHOT no_image")
		return
	var _sky := img.get_pixel(img.get_width() / 2, 8)
	print("KITSHOT sky_px=", _sky, " ground_px=", img.get_pixel(img.get_width() / 2, img.get_height() - 8))
	img.save_png("/workspace/shots/kit_town.png")
	print("KITSHOT saved ", img.get_width(), "x", img.get_height(), " bytes=", img.get_data().size())


# ============================================================================
# ٢٩-١٢ (main ٨:٣٠): Kenney Survival Kit 2.0 — CC0، ٨٠ موديل، ١٢٬٦٦٥ مثلث.
# محتواه عدّة/معسكر (براميل · صناديق · خيام · أسوار · أرضيات · نار) مش مبانٍ —
# فبيتحط معسكر عند نقاط التفتيش الأربعة، مش كبيوت.
# ============================================================================
const KIDX := "res://data/kenney_survival_index.json"

const CAMP_STRUCT := ["fence", "floor", "metal-panel", "campfire", "patch-grass"]
const CAMP_PROP := ["barrel", "box", "chest", "bucket", "bottle", "bedroll", "resource",
	"rock", "grass", "fish", "workbench", "crate"]


func make_camps() -> void:
	var t0 := Time.get_ticks_msec()
	var items := _idx(KIDX)
	if items.is_empty():
		print("CAMP no_index")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var placed := 0
	var tris := 0
	var nodes := 0
	var per_camp := 0
	var settle: Array = _settlements()
	for sv in settle:
		var d: Dictionary = sv as Dictionary
		if str(d.get("kind", "")) != "checkpoint":
			continue
		var cx := float(d.get("cx", 0.0))
		var cz := float(d.get("cz", 0.0))
		var rad := float(d.get("radius_m", 26.0))
		per_camp = 0
		# سور حول النقطة + نار + عدّة جوّه
		for k in 14:
			var ang := TAU * float(k) / 14.0
			var px := cx + cos(ang) * rad * 0.75
			var pz := cz + sin(ang) * rad * 0.75
			var gy := float(H.game.height_at(px, pz))
			if gy < float(H.game.LAKE_WATER_Y) + 0.8:
				continue
			var it: Dictionary = items[rng.randi() % items.size()]
			var nm := str(it.get("name", ""))
			var path := str(it.get("path", ""))
			if not (nm.begins_with("fence") or nm.begins_with("metal-panel")):
				it = items[rng.randi() % items.size()]
				path = str(it.get("path", ""))
			var m: ArrayMesh = _mesh_of(path)
			if m == null:
				continue
			var nd := Node3D.new()
			nd.name = "Camp_%s_%d" % [str(d.get("id", "cp")), placed]
			var mi := MeshInstance3D.new()
			mi.mesh = m
			nd.add_child(mi)
			nd.position = Vector3(px, gy, pz)
			nd.rotation.y = -ang + PI * 0.5
			H.add_child(nd)
			nodes += 1
			placed += 1
			per_camp += 1
			tris += m.get_faces().size() / 3
			_tick()
		for k in 10:
			var ang2 := rng.randf() * TAU
			var rr := rng.randf_range(3.0, rad * 0.5)
			var px2 := cx + cos(ang2) * rr
			var pz2 := cz + sin(ang2) * rr
			var gy2 := float(H.game.height_at(px2, pz2))
			if gy2 < float(H.game.LAKE_WATER_Y) + 0.8:
				continue
			var it2: Dictionary = items[rng.randi() % items.size()]
			var m2: ArrayMesh = _mesh_of(str(it2.get("path", "")))
			if m2 == null:
				continue
			var nd2 := Node3D.new()
			nd2.name = "CampProp_%s_%d" % [str(d.get("id", "cp")), placed]
			var mi2 := MeshInstance3D.new()
			mi2.mesh = m2
			nd2.add_child(mi2)
			nd2.position = Vector3(px2, gy2, pz2)
			nd2.rotation.y = rng.randf() * TAU
			H.add_child(nd2)
			nodes += 1
			placed += 1
			per_camp += 1
			tris += m2.get_faces().size() / 3
	print("CAMP files=%d camps=4 objects=%d per_camp~%d tris=%d nodes=%d ms=%d" % [
		items.size(), placed, per_camp, tris, nodes, Time.get_ticks_msec() - t0])


# ============================================================================
# ٢٩-١٢ (main ٨:٣٨): Quaternius LowPoly Buildings — CC0 من OpenGameArt،
# ١٠ مبانٍ ات حوّلت OBJ→GLB بـtools/obj2glb.py (مفيش بلندر على البوكس).
# ============================================================================
const QDIR := "res://models/buildings/quaternius/"


func make_quat() -> void:
	var t0 := Time.get_ticks_msec()
	var names: Array = ["House", "House2", "House3", "House4", "House5", "Flat", "Flat2", "Shop", "Bank", "Hospital"]
	var meshes: Array = []
	var tris_each: Array = []
	for n in names:
		var m: ArrayMesh = _mesh_of(QDIR + str(n) + ".glb")
		meshes.append(m)
		tris_each.append(0 if m == null else m.get_faces().size() / 3)
	var ok := 0
	for m in meshes:
		if m != null:
			ok += 1
	if ok == 0:
		print("QUAT no_models")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 99221
	var placed := 0
	var tris := 0
	var draws := 0
	# حلقة حول قلب البلدة: ٣٠ موضع، كل موضع مبنى واحد من العشرة بالتناوب.
	for k in 30:
		var ang := TAU * float(k) / 30.0 + rng.randf_range(-0.05, 0.05)
		var rr := rng.randf_range(190.0, 300.0)
		var px := 325.0 + cos(ang) * rr
		var pz := 0.0 + sin(ang) * rr
		var gy := float(H.game.height_at(px, pz))
		if gy < float(H.game.LAKE_WATER_Y) + 0.8:
			continue
		var mi: int = k % meshes.size()
		var m2: ArrayMesh = meshes[mi] as ArrayMesh
		if m2 == null:
			continue
		var nd := Node3D.new()
		nd.name = "Quat_" + str(names[mi]) + "_" + str(k)
		var mii := MeshInstance3D.new()
		mii.mesh = m2
		nd.add_child(mii)
		nd.position = Vector3(px, gy, pz)
		nd.rotation.y = -ang
		H.add_child(nd)
		if placed < 4:
			print("QUAT_AT %s pos=(%.1f,%.1f) y=%.2f" % [str(names[mi]), px, pz, gy])
		placed += 1
		draws += 1
		tris += int(tris_each[mi])
		_tick()
	print("QUAT models=%d loaded=%d instances=%d draws=%d tris=%d ms=%d" % [
		names.size(), ok, placed, draws, tris, Time.get_ticks_msec() - t0])


# ٢٩-١٢ (main ١٠:٠٥): ٤ كوادر من نفس النسخة — البركان برّه وجوّه، والبلدة فوق وتحت.
func shot_all() -> void:
	var _root: Node = H.game.get_tree().root
	if _root.find_children("*", "WorldEnvironment", true, false).is_empty() and H.game.has_method("_make_environment"):
		H.game.call("_make_environment")
		print("SHOTS built_env=1")
	for _h in H.game.find_children("*", "CanvasLayer", true, false):
		(_h as CanvasLayer).visible = false
	# ٢٩-١٢ (main ١٠:٠٧): ربط تكستشر الأسفلت بيحصل متأخر في البناء، فالكادر البدري
	# كان بيطلّع الطرق بيضا (road_alb مش مربوط). بنربطه هنا بنفس مسار اللعبة.
	var _gm = H.mats.get("ground")
	var _ra = null if not (_gm is ShaderMaterial) else (_gm as ShaderMaterial).get_shader_parameter("road_alb")
	if _gm is ShaderMaterial and not (_ra is Texture2D):
		for _tp in ["res://textures/terrain/Asphalt012_color.jpg", "res://textures/terrain/Asphalt012_clean.jpg"]:
			if ResourceLoader.exists(_tp):
				(_gm as ShaderMaterial).set_shader_parameter("road_alb", load(_tp))
				(_gm as ShaderMaterial).set_shader_parameter("road_on", 1.0)
				print("SHOTS road_alb_bound=", _tp.get_file())
				break
	if _gm is ShaderMaterial and not ((_gm as ShaderMaterial).get_shader_parameter("macro_alb") is Texture2D):
		for _mp in ["res://textures/terrain/Ground037_color.jpg", "res://textures/terrain/ph_ground_diff.jpg"]:
			if ResourceLoader.exists(_mp):
				(_gm as ShaderMaterial).set_shader_parameter("macro_alb", load(_mp))
				print("SHOTS macro_alb_bound=", _mp.get_file())
				break
	var cam := Camera3D.new()
	cam.far = 1600.0
	H.add_child(cam)
	cam.current = true
	var hy := func(x: float, z: float) -> float: return float(H.game.height_at(x, z))
	var views: Array = [
		{"n": "volcano_out", "pos": Vector3(0.0, 118.0, -330.0), "look": Vector3(0.0, 40.0, 0.0), "fov": 62.0},
		{"n": "volcano_in", "pos": Vector3(0.0, 52.0, 96.0), "look": Vector3(0.0, 30.0, -10.0), "fov": 68.0},
		{"n": "town_air", "pos": Vector3(120.0, 330.0, -430.0), "look": Vector3(200.0, 20.0, 0.0), "fov": 58.0},
		{"n": "town_street", "pos": Vector3(318.0, float(hy.call(318.0, -60.0)) + 2.2, -60.0),
			"look": Vector3(332.0, float(hy.call(332.0, 40.0)) + 5.0, 40.0), "fov": 70.0},
	]
	for v in views:
		cam.global_position = v["pos"] as Vector3
		cam.look_at(v["look"] as Vector3, Vector3.UP)
		cam.fov = float(v["fov"])
		for _i in 6:
			await H.game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im: Image = H.game.get_viewport().get_texture().get_image()
		if im == null:
			print("SHOT no_image ", v["n"])
			continue
		im.save_png("/workspace/shots/" + str(v["n"]) + ".png")
		var lum := 0.0
		var nn := 0
		for yy in range(int(im.get_height() * 0.62), im.get_height() - 4, 8):
			for xx in range(4, im.get_width() - 4, 8):
				var c := im.get_pixel(xx, yy)
				lum += (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) * 255.0
				nn += 1
		print("SHOT %s %dx%d ground_lum=%.1f cam=%s fov=%.0f" % [str(v["n"]), im.get_width(), im.get_height(),
			lum / maxf(float(nn), 1.0), str(cam.global_position), cam.fov])


# ٢٩-١٢ (main ١٠:١٤): قياس الأرض — كل ميش كبير فوق البلدة باسمه وحدوده ومالكه،
# وكل مادة من غير تكستشر (أبيض افتراضي في جودت).
func probe_ground() -> void:
	var box := AABB(Vector3(325.0 - 260.0, -50.0, -260.0), Vector3(520.0, 400.0, 520.0))
	var found: Array = []
	_gwalk(H.game, box, found)
	found.sort_custom(func(a, b): return (a["sz"] as Vector3).x * (a["sz"] as Vector3).z > (b["sz"] as Vector3).x * (b["sz"] as Vector3).z)
	print("GROUNDPROBE flat_meshes_over_town=", found.size())
	for i in mini(found.size(), 12):
		var f: Dictionary = found[i]
		var sz: Vector3 = f["sz"]
		var ps: Vector3 = f["pos"]
		print("GROUNDPROBE_ITEM %d name=%s class=%s size=(%.1f,%.2f,%.1f) at=(%.1f,%.1f,%.1f) mat=%s tex=%s" % [
			i, f["n"], f["c"], sz.x, sz.y, sz.z, ps.x, ps.y, ps.z, f["mat"], f["tex"]])


func _gwalk(n: Node, box: AABB, found: Array) -> void:
	for ch in n.get_children():
		var mi := ch as MeshInstance3D
		var mmi := ch as MultiMeshInstance3D
		var mesh: Mesh = null
		var xf := Transform3D.IDENTITY
		if mmi != null and mmi.multimesh != null:
			mesh = mmi.multimesh.mesh
			xf = mmi.global_transform
		elif mi != null:
			mesh = mi.mesh
			xf = mi.global_transform
		if mesh != null:
			var bb: AABB = xf * mesh.get_aabb()
			var flat := bb.size.y < maxf(bb.size.x, bb.size.z) * 0.15
			if flat and bb.intersects(box) and maxf(bb.size.x, bb.size.z) > 60.0:
				var mat: Material = null
				if mi != null:
					mat = mi.material_override
					if mat == null and mesh.get_surface_count() > 0:
						mat = mesh.surface_get_material(0)
				elif mmi != null:
					mat = mmi.material_override
					if mat == null and mesh.get_surface_count() > 0:
						mat = mesh.surface_get_material(0)
				var tex := "none"
				if mat is StandardMaterial3D:
					tex = "yes" if (mat as StandardMaterial3D).albedo_texture != null else "MISSING"
				elif mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
					tex = "shader:" + str((mat as ShaderMaterial).shader.resource_path.get_file())
				found.append({"n": str(ch.name), "c": ch.get_class(), "sz": bb.size, "pos": bb.position,
					"mat": ("none" if mat == null else mat.get_class()), "tex": tex})
		if not (ch is MeshInstance3D) and not (ch is MultiMeshInstance3D):
			_gwalk(ch, box, found)


# ٢٩-١٢ (main ١٠:١٤): تعطيل ميشات الأرض واحد واحد وتصوير نفس الكادر لكل واحد —
# اللي يختفي عنده الخط الأبيض يبقى هو المصدر. مش تخمين.
func gtest() -> void:
	var _root: Node = H.game.get_tree().root
	if _root.find_children("*", "WorldEnvironment", true, false).is_empty() and H.game.has_method("_make_environment"):
		H.game.call("_make_environment")
	for _h in H.game.find_children("*", "CanvasLayer", true, false):
		(_h as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.far = 1600.0
	cam.global_position = Vector3(120.0, 330.0, -430.0)
	cam.look_at(Vector3(200.0, 20.0, 0.0), Vector3.UP)
	cam.fov = 58.0
	H.add_child(cam)
	cam.current = true
	var targets: Array = ["Streets", "Sidewalks", "Curbs", "TownGround_Asphalt", "TownGround_Paving", "egy_far_ground", "Zone_Canal"]
	var found: Dictionary = {}
	for nm in targets:
		var nd = H.game.find_child(str(nm), true, false)
		found[nm] = nd
		print("GTEST target=%s found=%s" % [str(nm), str(nd != null)])
	# كادر مرجعي
	for _i in 4:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var base: Image = H.game.get_viewport().get_texture().get_image()
	if base != null:
		base.save_png("/workspace/shots/gt_base.png")
	for nm2 in targets:
		var nd2 = found[nm2]
		if nd2 == null:
			continue
		(nd2 as Node3D).visible = false
		for _i in 3:
			await H.game.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im: Image = H.game.get_viewport().get_texture().get_image()
		if im != null:
			im.save_png("/workspace/shots/gt_no_" + str(nm2) + ".png")
			# فرق البكسل عن المرجع
			var diff := 0
			var n := 0
			for yy in range(0, im.get_height(), 4):
				for xx in range(0, im.get_width(), 4):
					var a := im.get_pixel(xx, yy)
					var b := base.get_pixel(xx, yy)
					if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.06:
						diff += 1
					n += 1
			print("GTEST off=%s diff_px=%d of %d (%.1f%%)" % [str(nm2), diff, n, 100.0 * float(diff) / maxf(float(n), 1.0)])
		(nd2 as Node3D).visible = true


# ٢٩-١٢ (main ١٠:٤٣): عدّ العقد — مين اللي بيعمل ٢٦ ألف عقدة.
func nodecount() -> void:
	var total := 0
	var tops: Array = []
	var _host: Node = H.game
	for ch in H.game.get_children():
		if str(ch.name) == "World":
			_host = ch
	for ch in _host.get_children():
		var n := 1 + _count_nodes(ch)
		total += n
		tops.append({"n": str(ch.name), "c": n})
	tops.sort_custom(func(a, b): return int(a["c"]) > int(b["c"]))
	print("NODES total=%d children_of_world=%d" % [total + 1, H.game.get_child_count()])
	for i in mini(tops.size(), 15):
		var t: Dictionary = tops[i]
		print("NODES_TOP %d name=%s count=%d" % [i, t["n"], t["c"]])
	var mm := 0
	var mi := 0
	var other := 0
	_type_count(H.game, mm, mi, other)


func _type_count(n: Node, mm: int, mi: int, other: int) -> void:
	for c2 in n.get_children():
		if c2 is MultiMeshInstance3D:
			mm += 1
		elif c2 is MeshInstance3D:
			mi += 1
		else:
			other += 1
		_type_count(c2, mm, mi, other)


func _count_nodes(n: Node) -> int:
	var c := 0
	for ch in n.get_children():
		c += 1 + _count_nodes(ch)
	return c


# ٣٠-١٢ (main ٠٦:٣٧): اللاعب بينزل عند نقطة ويلاقي سما فاضية.
# القياس لازم يطلع من نفس البوز اللي اتبعت: x=-332.8 z=-29.8 y=1.5 pitch=-3.4.
func siteprobe() -> void:
	var sx := -332.8
	var sz := -29.8
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--site="):
			var p2: PackedStringArray = str(a).substr(7).split(",")
			if p2.size() == 2:
				sx = float(p2[0])
				sz = float(p2[1])
	var gy := float(H.game.height_at(sx, sz))
	print("SITE x=%.1f z=%.1f height_at=%.2f half=%.1f chunk_m=%.2f" % [sx, sz, gy, H.HALF, (H.HALF * 2.0) / float(H.CHUNKS)])
	# البيئة والشاشة: نفس مسار shot_all اللي بيطلّع كوادر حقيقية
	var _root: Node = H.game.get_tree().root
	if _root.find_children("*", "WorldEnvironment", true, false).is_empty() and H.game.has_method("_make_environment"):
		H.game.call("_make_environment")
		print("SITE built_env=1")
	for _h in H.game.find_children("*", "CanvasLayer", true, false):
		(_h as CanvasLayer).visible = false
	# كاميرا بنفس بوز اللاعب اللي اتبعت
	var c := Camera3D.new()
	c.far = 900.0
	c.fov = 70.0
	c.near = 0.05
	H.add_child(c)
	c.global_position = Vector3(sx, gy + 1.0, sz)
	c.rotation_degrees = Vector3(-3.4, 0.0, 0.0)
	c.current = true
	for _i in 8:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var fr := c.get_frustum()
	var chunks: Array = H.game.get_tree().get_nodes_in_group("terrain_chunk")
	var vis := 0
	var infr := 0
	var lod := "none"
	for n in chunks:
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if mi.is_visible_in_tree():
			vis += 1
		var bb: AABB = mi.global_transform * mi.mesh.get_aabb()
		if c.is_position_in_frustum(bb.get_center()):
			infr += 1
		if bb.has_point(Vector3(sx, gy, sz)):
			var tag := ("near" if mi.visibility_range_end <= 200.0 else "far")
			var d2 := Vector2(mi.global_position.x - sx, mi.global_position.z - sz).length()
			lod += "%s[begin=%.0f end=%.0f dist_from_cam=%.1f] " % [tag, mi.visibility_range_begin, mi.visibility_range_end, d2]
	print("SITE chunks_visible=%d in_frustum=%d lod_level=%s" % [vis, infr, lod])
	print("SITE terrain_has_height(%d,%d)=%s" % [int(sx), int(sz), str(H.game.has_method("height_at"))])
	print("SITE draw_calls=%d cam_pos=%s pitch=%.1f far=%.0f" % [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), str(c.global_position), c.rotation_degrees.x, c.far])
	var vcam: Camera3D = H.game.get_viewport().get_camera_3d()
	print("SITE viewport_cam=%s mine_is_current=%s" % [("null" if vcam == null else str(vcam.global_position)), str(c.current)])
	var we = H.game.get_world_3d().environment
	if we != null:
		print("SITE env fog_enabled=%s fog_density=%.4f fog_light_color=%s bg_mode=%d ambient=%s" % [
			str(we.fog_enabled), we.fog_density, str(we.fog_light_color), we.background_mode, str(we.ambient_light_color)])
	else:
		print("SITE env=null")
	var sp = H.game.get_world_3d().direct_space_state
	for dirv in [Vector3(0, 0, -1), Vector3(0, -1, 0), Vector3(0, -0.2, -1).normalized()]:
		var q := PhysicsRayQueryParameters3D.create(c.global_position, c.global_position + dirv * 400.0)
		q.collide_with_areas = false
		var r: Dictionary = sp.intersect_ray(q)
		print("SITE ray dir=%s hit=%s d=%.1f" % [str(dirv), str(r.get("collider", null)), (c.global_position.distance_to(r.get("position", c.global_position)) if r.has("position") else -1.0)])
	var im: Image = H.game.get_viewport().get_texture().get_image()
	if im != null:
		im.save_png("/workspace/shots/site_eye.png")
		print("SITE px center=%s top=%s bottom=%s" % [str(im.get_pixel(480, 270)), str(im.get_pixel(480, 20)), str(im.get_pixel(480, 520))])
		var sky := 0
		var tot := 0
		for yy in range(0, im.get_height(), 6):
			for xx in range(0, im.get_width(), 6):
				var col := im.get_pixel(xx, yy)
				tot += 1
				if col.b > 0.55 and col.b > col.r + 0.12 and col.b > col.g + 0.06:
					sky += 1
		print("SITE_SHOT eye %dx%d sky_frac=%.1f%%" % [im.get_width(), im.get_height(), 100.0 * float(sky) / float(max(tot, 1))])
	# كادر من فوق عند نفس النقطة
	c.global_position = Vector3(sx, gy + 300.0, sz + 210.0)
	c.look_at(Vector3(sx, gy, sz), Vector3.UP)
	for _i in 6:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im2: Image = H.game.get_viewport().get_texture().get_image()
	if im2 != null:
		im2.save_png("/workspace/shots/site_air.png")
		print("SITE_SHOT air %dx%d draw_calls=%d" % [im2.get_width(), im2.get_height(), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	# كادر للخارج (-X) من نفس النقطة: هنا كان الحد البعيد بيقص العالم.
	c.global_position = Vector3(sx, gy + 1.6, sz)
	c.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	for _i in 6:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im3: Image = H.game.get_viewport().get_texture().get_image()
	if im3 != null:
		im3.save_png("/workspace/shots/site_edge.png")
		var sk := 0
		var tt := 0
		for yy in range(0, im3.get_height(), 4):
			for xx in range(0, im3.get_width(), 4):
				var col := im3.get_pixel(xx, yy)
				tt += 1
				if col.b > col.r + 0.03 and col.b > 0.35:
					sk += 1
		print("SITE_SHOT edge_out %dx%d sky_frac=%.1f%% draw_calls=%d" % [im3.get_width(), im3.get_height(), 100.0 * float(sk) / float(max(tt, 1)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])


# ٣٠-١٢ (main ٩:١٠): أداة SAND_CLIP — تقيس الأرض نفسها بالأرقام بدل الحكم بالعين.
# clip_pct = نسبة البكسلات اللي فيها قناة ≥ 0.99 (أبيض مقصوص). mean/median بالـ0..255.
func sand_clip() -> void:
	var sx := 378.2
	var sz := -73.8
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--site="):
			var p2: PackedStringArray = str(a).substr(7).split(",")
			if p2.size() == 2:
				sx = float(p2[0])
				sz = float(p2[1])
	var _root: Node = H.game.get_tree().root
	if _root.find_children("*", "WorldEnvironment", true, false).is_empty() and H.game.has_method("_make_environment"):
		H.game.call("_make_environment")
	for _h in H.game.find_children("*", "CanvasLayer", true, false):
		(_h as CanvasLayer).visible = false
	var gy := float(H.game.height_at(sx, sz))
	var c := Camera3D.new()
	c.fov = 70.0
	c.near = 0.1
	c.far = 900.0
	H.add_child(c)
	c.global_position = Vector3(sx, gy + 1.7, sz)
	c.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
	c.current = true
	for _i in 8:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im: Image = H.game.get_viewport().get_texture().get_image()
	if im == null:
		print("SAND_CLIP im=null")
		return
	im.save_png("/workspace/shots/sand_clip.png")
	var lums: Array = []
	var clip := 0
	var tot := 0
	for yy in range(0, im.get_height(), 2):
		for xx in range(0, im.get_width(), 2):
			var col := im.get_pixel(xx, yy)
			var lum := (col.r * 0.299 + col.g * 0.587 + col.b * 0.114) * 255.0
			lums.append(lum)
			tot += 1
			if col.r >= 0.99 or col.g >= 0.99 or col.b >= 0.99:
				clip += 1
	lums.sort()
	var med: float = float(lums[lums.size() / 2]) if lums.size() > 0 else 0.0
	var sum := 0.0
	for l in lums:
		sum += float(l)
	print("SAND_CLIP x=%.1f z=%.1f clip_pct=%.2f mean_lum=%.1f median=%.1f px=%d" % [
		sx, sz, 100.0 * float(clip) / float(max(tot, 1)), sum / float(max(lums.size(), 1)), med, tot])


# ٣٠-١٢ (main ١٠:٢٥): قياس البكسل قبل/بعد للحيطة الفلات وللمباني البعيدة.
# مش «بقت أحسن»: اسم الميش، اسم/حالة المادة، بكسل المركز قبل وبعد، ونسبة البكسلات اللي اتغيرت.
func _proc_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var cc := 0.85 if ((int(x / 8) + int(y / 8)) % 2 == 0) else 0.45
			img.set_pixel(x, y, Color(cc, cc * 0.95, cc * 0.88))
	return ImageTexture.create_from_image(img)


func _grab() -> Image:
	for _i in 5:
		await H.game.get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return H.game.get_viewport().get_texture().get_image()


func _pixdiff(a: Image, b: Image) -> Dictionary:
	var ch := 0
	var tot := 0
	for yy in range(0, a.get_height(), 3):
		for xx in range(0, a.get_width(), 3):
			var c1: Color = a.get_pixel(xx, yy)
			var c2: Color = b.get_pixel(xx, yy)
			tot += 1
			if absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) > 0.02:
				ch += 1
	return {"pct": 100.0 * float(ch) / float(max(tot, 1)), "n": tot}


func _std_lum(im: Image) -> float:
	var vals: Array = []
	for yy in range(0, im.get_height(), 3):
		for xx in range(0, im.get_width(), 3):
			var col: Color = im.get_pixel(xx, yy)
			vals.append(col.r * 0.299 + col.g * 0.587 + col.b * 0.114)
	var m := 0.0
	for v in vals:
		m += float(v)
	m /= float(max(vals.size(), 1))
	var acc := 0.0
	for v in vals:
		acc += (float(v) - m) * (float(v) - m)
	return sqrt(acc / float(max(vals.size(), 1))) * 255.0


func wallprobe() -> void:
	var _root: Node = H.game.get_tree().root
	if _root.find_children("*", "WorldEnvironment", true, false).is_empty() and H.game.has_method("_make_environment"):
		H.game.call("_make_environment")
	for _h in H.game.find_children("*", "CanvasLayer", true, false):
		(_h as CanvasLayer).visible = false
	var hm: MeshInstance3D = H.game.get_tree().get_root().find_child("HouseMerged", true, false) as MeshInstance3D
	if hm == null or hm.mesh == null:
		print("WALLPROBE HouseMerged=none")
		return
	var bb: AABB = hm.global_transform * hm.mesh.get_aabb()
	print("WALLPROBE mesh=", str(hm.name), " surfaces=", hm.mesh.get_surface_count(), " aabb_size=", str(bb.size))
	var stds: Array = []
	for si in hm.mesh.get_surface_count():
		var m: Material = hm.mesh.surface_get_material(si)
		if m == null and hm.material_override != null:
			m = hm.material_override
		if m is StandardMaterial3D:
			var sm := m as StandardMaterial3D
			stds.append(sm)
			print("WALLPROBE surf=", si, " mat=StandardMaterial3D albedo_tex=", ("ok" if sm.albedo_texture != null else "NULL"),
				" tex_path=", (sm.albedo_texture.resource_path if sm.albedo_texture != null else "none"),
				" color=", str(sm.albedo_color), " triplanar=", str(sm.uv1_triplanar))
		else:
			print("WALLPROBE surf=", si, " mat=", (str(m) if m != null else "null"))
	var c := Camera3D.new()
	c.fov = 60.0
	c.near = 0.05
	c.far = 900.0
	H.add_child(c)
	var ctr: Vector3 = bb.get_center()
	c.global_position = ctr + Vector3(bb.size.x * 1.6, bb.size.y * 1.2, bb.size.z * 1.6)
	c.look_at(ctr, Vector3.UP)
	c.current = true
	var im0: Image = await _grab()
	var px0: Color = im0.get_pixel(im0.get_width() / 2, im0.get_height() / 2)
	var w0 := 0
	var t0 := 0
	for yy in range(0, im0.get_height(), 3):
		for xx in range(0, im0.get_width(), 3):
			var cc: Color = im0.get_pixel(xx, yy)
			t0 += 1
			if cc.r > 0.96 and cc.g > 0.96 and cc.b > 0.96:
				w0 += 1
	print("WALLPROBE px_center_before=", str(px0), " white_pct_before=", snappedf(100.0 * float(w0) / float(max(t0, 1)), 1.0), " std_lum_before=", snappedf(_std_lum(im0), 0.1))
	if stds.is_empty():
		print("WALLPROBE no StandardMaterial3D surfaces")
		return
	var pt: ImageTexture = _proc_tex()
	for sm2 in stds:
		(sm2 as StandardMaterial3D).albedo_texture = pt
		(sm2 as StandardMaterial3D).uv1_triplanar = true
		(sm2 as StandardMaterial3D).uv1_scale = Vector3(0.5, 0.5, 0.5)
	var im1: Image = await _grab()
	var px1: Color = im1.get_pixel(im1.get_width() / 2, im1.get_height() / 2)
	var d: Dictionary = _pixdiff(im0, im1)
	var w1 := 0
	var t1 := 0
	for yy in range(0, im1.get_height(), 3):
		for xx in range(0, im1.get_width(), 3):
			var cc2: Color = im1.get_pixel(xx, yy)
			t1 += 1
			if cc2.r > 0.96 and cc2.g > 0.96 and cc2.b > 0.96:
				w1 += 1
	print("WALLPROBE px_center_after=", str(px1), " changed_pct=", snappedf(float(d["pct"]), 0.1), " px=", d["n"],
		" white_pct_after=", snappedf(100.0 * float(w1) / float(max(t1, 1)), 1.0), " std_lum_after=", snappedf(_std_lum(im1), 0.1))
	# المباني البعيدة
	var names: Array = []
	for n in H.game.get_tree().get_root().find_children("*City*", "", true, false):
		names.append(str(n.name))
	print("FARPROBE city_nodes=", names.size(), " sample=", str(names.slice(0, 6)))


func make_kit() -> void:
	_tick_n = 0
	if OS.get_cmdline_user_args().has("--kitmeasure"):
		measure_pieces()
		return
	if OS.get_cmdline_user_args().has("--kittpl"):
		make_templates()
	if OS.get_cmdline_user_args().has("--camp"):
		make_camps()
	if OS.get_cmdline_user_args().has("--quat"):
		make_quat()
	var t0 := Time.get_ticks_msec()
	var bidx := _idx(BIDX)
	var vidx := _idx(VIDX)
	var settle: Array = []
	var zf := FileAccess.open("res://data/zones.json", FileAccess.READ)
	if zf != null:
		var zd = JSON.parse_string(zf.get_as_text())
		if zd is Dictionary:
			settle = (zd as Dictionary).get("settlements", [])
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	# --- ١) المعالم المستقلة ---
	var solo_meshes: Array = []
	var solo_names: Array = []
	var kinds := {"nature": 0, "solo": 0, "piece": 0}
	for it in bidx:
		var p := str(it.get("path", ""))
		var n := _base(p)
		var k := _kind_of(n)
		kinds[k] = int(kinds.get(k, 0)) + 1
		if k != "solo":
			continue
		solo_meshes.append(p)
		solo_names.append(n)
	# --- ٢) المركبات ---
	var land: Array = []
	var boats: Array = []
	for it in vidx:
		var p2 := str(it.get("path", ""))
		var n2 := _base(p2)
		if n2.begins_with("boat") or n2.begins_with("ship") or n2.begins_with("buoy"):
			boats.append(p2)
		elif n2.begins_with("wheel") or n2.begins_with("debris") or n2 == "box" or n2 == "hatch":
			continue
		elif n2.begins_with("cone") or n2 == "arrow" or n2 == "arrow-standing" or n2 == "gate" or n2 == "gate-finish" or n2.begins_with("ramp") or n2.begins_with("cargo"):
			boats.append("")
			continue
		else:
			land.append(p2)
	var placed_solo := 0
	var placed_land := 0
	var placed_boat := 0
	var nodes := 0
	var tally := {}
	for si in settle.size():
		var s: Dictionary = settle[si]
		var kind := str(s.get("kind", "village"))
		var cx := float(s.get("cx", 0.0))
		var cz := float(s.get("cz", 0.0))
		var rad := float(s.get("radius_m", 60.0))
		var gi := 0
		for mi in solo_meshes.size():
			if not _solo_for(kind, str(solo_names[mi])):
				continue
			var ang := rng.randf() * TAU
			var rr := rng.randf_range(rad * 0.35, rad * 0.95)
			var px := cx + cos(ang) * rr
			var pz := cz + sin(ang) * rr
			var gy := float(H.game.height_at(px, pz))
			if gy < float(H.game.LAKE_WATER_Y) + 0.8:
				continue
			var m: ArrayMesh = _mesh_of(str(solo_meshes[mi]))
			if m == null:
				continue
			var nd2 := Node3D.new()
			nd2.name = "Kit_" + str(solo_names[mi]) + "_" + str(si) + "_" + str(gi)
			var mii := MeshInstance3D.new()
			mii.mesh = m
			mii.name = "mesh"
			nd2.add_child(mii)
			nd2.position = Vector3(px, gy, pz)
			nd2.rotation.y = rng.randf() * TAU
			H.add_child(nd2)
			nodes += 1
			placed_solo += 1
			_tick()
			gi += 1
			tally[kind] = int(tally.get(kind, 0)) + 1
			if gi >= 6:
				break
	# --- ٣) عربيات البر على شرايين الأحياء ---
	var roads: Array = H._scenery.district_roads
	var li := 0
	for ri in roads.size():
		if land.is_empty():
			break
		var rf: Transform3D = roads[ri] as Transform3D
		var fwd := rf.basis.z.normalized()
		var off := Vector3(fwd.x, 0.0, fwd.z) * rng.randf_range(-4.0, 4.0)
		var p3: Vector3 = rf.origin + off
		var gy2 := float(H.game.height_at(p3.x, p3.z))
		if gy2 < float(H.game.LAKE_WATER_Y) + 0.8:
			continue
		var pth := str(land[li % land.size()])
		li += 1
		var m2: ArrayMesh = _mesh_of(pth)
		if m2 == null:
			continue
		var nd3 := Node3D.new()
		nd3.name = "Veh_" + _base(pth) + "_" + str(ri)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = m2
		nd3.add_child(mi2)
		nd3.position = Vector3(p3.x, gy2 + 0.05, p3.z)
		nd3.rotation.y = atan2(fwd.x, fwd.z)
		H.add_child(nd3)
		nodes += 1
		placed_land += 1
		_tick()
	# --- ٤) المراكب: مفيش جسم مية ⇒ حوض جفاف مرتّب عند المخازن، بمسافات متساوية ---
	# ٢٩-١٢ (main ٨:٣٠): كانت ٩٧ مركب مكومين على شرايين الطرق. دلوقتي صف واحد
	# كل ١٤ م، والمركب متعامد على الصف، والتكرار بيقف عند عدد الموديلات.
	var boat_slots: Array = []
	for si2 in settle.size():
		var s2: Dictionary = settle[si2]
		if str(s2.get("kind", "")) != "warehouse":
			continue
		boat_slots.append(Vector2(float(s2.get("cx", 0.0)), float(s2.get("cz", 0.0))))
	var bi := 0
	var placed_boats := 0
	var last_pos := Vector3.ZERO
	var min_gap := 9999.0
	for slot in boat_slots:
		var c0: Vector2 = slot as Vector2
		for k3 in 10:
			if bi >= boats.size():
				break
			var p6 := str(boats[bi])
			bi += 1
			if p6 == "":
				continue
			var px3 := c0.x + 14.0 * float(k3 - 5)
			var pz3 := c0.y + 26.0
			var gy3 := float(H.game.height_at(px3, pz3))
			if gy3 < float(H.game.LAKE_WATER_Y) + 0.8:
				continue
			var m5: ArrayMesh = _mesh_of(p6)
			if m5 == null:
				continue
			var nd5 := Node3D.new()
			nd5.name = "BoatYard_" + _base(p6) + "_" + str(placed_boats)
			var mi5 := MeshInstance3D.new()
			mi5.mesh = m5
			nd5.add_child(mi5)
			nd5.position = Vector3(px3, gy3, pz3)
			nd5.rotation.y = PI * 0.5
			H.add_child(nd5)
			nodes += 1
			placed_boats += 1
			_tick()
			var v3 := Vector3(px3, gy3, pz3)
			if placed_boats > 1:
				min_gap = minf(min_gap, v3.distance_to(last_pos))
			last_pos = v3
	print("BOAT_YARD slots=%d placed=%d min_gap_m=%.1f" % [boat_slots.size(), placed_boats, min_gap])
	var ms := Time.get_ticks_msec() - t0
	print("KIT files_buildings=%d files_vehicles=%d kind_nature=%d kind_solo=%d kind_piece=%d" % [
		bidx.size(), vidx.size(), int(kinds["nature"]), int(kinds["solo"]), int(kinds["piece"])])
	print("KIT_PLACED solo=%d land_vehicles=%d boats=%d nodes=%d ms=%d roads=%d" % [
		placed_solo, placed_land, placed_boats, nodes, ms, roads.size()])
	var tk: Array = tally.keys()
	tk.sort()
	for k3 in tk:
		print("KITTALLY ", k3, "=", tally[k3])
