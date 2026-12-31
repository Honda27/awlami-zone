extends Node3D

const ZP = preload("res://scripts/zone_pick.gd")
# بناء العالم بالكامل — كل حاجة متولدة من الكود، وكل حاجة ثابتة بتترسم بـMultiMesh أو شبكة مدموجة.
# الهدف: أقل عدد draw calls ممكن مع نفس الشكل ونفس الكوليزن.

const BuildMod = preload("res://scripts/world/build.gd")
const TickMod = preload("res://scripts/world/tick.gd")
const TerrainMod = preload("res://scripts/world/terrain.gd")
const WaterMod = preload("res://scripts/world/water.gd")
const LootMod = preload("res://scripts/world/loot.gd")
const RoadsMod = preload("res://scripts/world/roads.gd")
const CityMod = preload("res://scripts/world/city.gd")
const NatureMod = preload("res://scripts/world/nature.gd")
const GrassMod = preload("res://scripts/world/grass.gd")
const MaterialsMod = preload("res://scripts/world/materials.gd")
const SceneryMod = preload("res://scripts/world/scenery.gd")
const ZonemapMod = preload("res://scripts/world/zonemap.gd")
var HALF: float = 1035.0  # من data/zone_modes.json (map.world_size_m / 2)

func _init() -> void:
	var _f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if _f != null:
		var _d = JSON.parse_string(_f.get_as_text())
		if _d is Dictionary and _d.has("map") and _d["map"].has("world_size_m"):
			HALF = float(_d["map"]["world_size_m"]) / 2.0
	_build = BuildMod.new(self)
	_tick = TickMod.new(self)
	_terrain = TerrainMod.new(self)
	_water = WaterMod.new(self)
	_loot = LootMod.new(self)
	_roads = RoadsMod.new(self)
	_city = CityMod.new(self)
	_nature = NatureMod.new(self)
	_grass = GrassMod.new(self)
	_materials = MaterialsMod.new(self)
	_scenery = SceneryMod.new(self)
	_zonemap = ZonemapMod.new(self)
const Field = preload("res://scripts/terrain_field.gd")
const Kit = preload("res://scripts/kit.gd")
const CHUNKS = 4
const STEP_NEAR = 7.5
const STEP_FAR = 15.0

var terrain_tris := 0
var terrain_ms := 0
var house_stats := {}

var game
# 23-12: طبقة إضاءة خاصة باللوت — ضوء تعبئة بيضرب اللوت بس، مش المشهد
const LOOT_LAYER_BIT := 4
var mats = {}
var _build = null
var _tick = null
var _nature = null
var _grass = null
var _materials = null
var _scenery = null
var _zonemap = null
var _terrain = null  # وحدة terrain (scripts/world/terrain.gd)
var _water = null  # وحدة water (scripts/world/water.gd)
var _loot = null  # وحدة loot (scripts/world/loot.gd)
var _roads = null  # وحدة roads (scripts/world/roads.gd)
var _city = null  # وحدة city (scripts/world/city.gd)
var _interior = null  # وحدة interior (scripts/world/interior.gd) — بيت واحد يدخله اللاعب
var tree_count = 0
var rock_count = 0
var grass_count = 0
var loot_mm = {}
var loot_detail = {}
var loot_beam = {}
# 23-12 (طلب main): كل سلاح بموديله بدل الصندوق الموحّد.
# الموديلات من models/guns_polyy/full/ (CC0) — نفس اللي في إيد اللاعب.
const LOOT_MODEL = {
	# 26-12 (main ٩:٣٦): المسارات القديمة كانت res://.godot/imported/*.fbx-*.scn —
	# ملفات مش في الشجرة ولا في الـAPK، فكل الـ٨ موديلات كانت بتطلع صندوق.
	# دي موديلات موجودة فعلًا في الشجرة (كلها .glb مع .import).
	"akm": "res://models/guns/Rifle.glb",
	"m416": "res://models/guns/AR_m4.glb",
	"scarl": "res://models/guns/Shotgun.glb",
	"g36c": "res://models/guns/P90.glb",
	"qbz95": "res://models/guns/SniperRifle.glb",
	"ace32": "res://models/guns/Revolver.glb",
	"beryl": "res://models/guns/Pistol.glb",
	"mutant": "res://assets/library/quaternius-guns/models__guns__quaternius__SciFiModularGuns__Barrel_Sniper_1.glb",
}
# مقاس صندوق الذخيرة لكل عيار (متر) — العيارة الكبيرة أعرض وأتخن
const LOOT_AMMO_SIZE = {
	"ammo_556": Vector3(0.25, 0.12, 0.17),
	"ammo_762": Vector3(0.28, 0.13, 0.18),
	"ammo_9mm": Vector3(0.20, 0.10, 0.14),
	"ammo_45": Vector3(0.22, 0.11, 0.15),
	"ammo_12g": Vector3(0.30, 0.14, 0.19),
	"ammo_300": Vector3(0.33, 0.13, 0.18),
	"ammo_50": Vector3(0.36, 0.15, 0.20),
	"ammo_40mm": Vector3(0.24, 0.20, 0.20),
	"ammo_60mm": Vector3(0.36, 0.24, 0.24),
	"ammo_arrow": Vector3(0.45, 0.06, 0.09),
	"ammo_flare": Vector3(0.18, 0.18, 0.18),
	"ammo_4570": Vector3(0.32, 0.13, 0.18),
}
# 23-12: لون كل سلاح — كلهم معدن، والـAK-زي بياخد لمحة خشب
const GUN_TINT = {
	"akm": Color(0.286, 0.201, 0.117),
	"beryl": Color(0.195, 0.201, 0.221),
	"m416": Color(0.299, 0.305, 0.325),
	"scarl": Color(0.338, 0.325, 0.279),
	"g36c": Color(0.221, 0.234, 0.247),
	"qbz95": Color(0.247, 0.273, 0.221),
	"ace32": Color(0.286, 0.273, 0.234),
	"mutant": Color(0.195, 0.208, 0.234),
}
var loot_scale = {}
var loot_off = {}
var loot_fix = {}
var loot_freeze_spin := false
# 23-12 (#23 دفعة 1): 20 نوع جديد — 8 بنادق هجومية + 12 ذخيرة
var loot_kinds = ["ar", "smg", "sniper", "pistol", "medkit", "armor", "ammo",
	"akm", "m416", "scarl", "g36c", "qbz95", "ace32", "beryl", "mutant",
	"ammo_556", "ammo_762", "ammo_9mm", "ammo_45", "ammo_12g", "ammo_300", "ammo_50",
	"ammo_40mm", "ammo_60mm", "ammo_arrow", "ammo_flare", "ammo_4570",
	# ٢٩-١٢: الصناديق أنواع رندر زي أي غنيمة — الصندوق دهبي وصندوق الذخيرة أخضر غامق
	"chest", "ammo_box"]
var _t = 0.0
var _patch_noise: FastNoiseLite
var tree_spots = []
var tree_sizes = []
var near_trees = []
var near_anchor = Vector3(1e9, 0.0, 1e9)
const NEAR_TREE_COUNT = 7

# خامة مع تكستشر بتكرار بالمتر (triplanar) — نفس المقاس على كل صندوق مهما كان حجمه
var zone_map_ok := false
var zone_map_stats := {}
var zone_map_node: Node3D = null
var zone_landing_sites: Array = []

# 24-12 (طلب main/الاستوديو): --miniworld بيقلل كثافة العالم لـ٣٠٪ عشان البناء يخلص
# جوه سقف ١٢٠ ثانية على رندر سوفتوير. الافتراضي ١٠٠٪ — الفلاج لوحده بيقلل.
var world_density := 1.0
# 26-12 (main ١٠:٠٩): «كل الخرايط زي بعض» — ٣ خرائط من نفس الأصول بتوزيع مختلف.
# variant 0 = المدينة الحالية · 1 = ريفي مفتوح · 2 = حضري كثيف.
const MAP_COUNT := 3
var map_variant := 0


func map_preset() -> Array:
	# [cap المباني, نسبة الشوارع اللي عليها مبانٍ, مقياس الشجر]
	if map_variant == 1:
		return [160, 0.30, 1.5]
	if map_variant == 2:
		return [900, 0.78, 0.7]
	# 27-12 (main ٣:٤٨): الخانات بقت ٧١٩ بعد تصغير الخلية — ٤٩٢ كان بيسيب ٢٢٧ خانة
	# فاضية باينة كخرم في المدينة. رفعنا الـcap لـ٧٠٠: placed بيطلع مش بينزل.
	return [800, 0.68, 1.0]


func pick_map_variant() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map_variant = int(a.substr(6)) % MAP_COUNT
			TerrainField.set_variant(map_variant)
			return
	map_variant = int(absi(Net.match_seed)) % MAP_COUNT
	TerrainField.set_variant(map_variant)


# 27-12 (main ٣:١٨): دليل رقمي للتضاريس — أدنى/أعلى ارتفاع ومتوسط الميل لكل خريطة.
func terrain_report() -> void:
	var lo := 9999.0
	var hi := -9999.0
	var sl_sum := 0.0
	var n := 0
	# 27-12 (main ٣:٢٢): ٣٢×٣٢ نقطة كل ~١٥ م كانت بتخفي منحدرات حقيقية — ٧١×٧١ (~٧ م).
	var step := 500.0 / 70.0
	var z := -250.0
	while z <= 250.0:
		var x := -250.0
		while x <= 250.0:
			var hh: float = float(TerrainField.height(x, z))
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
			sl_sum += float(TerrainField.slope_at(x, z))
			n += 1
			x += step
		z += step
	print("TERRAIN_STATS variant=", map_variant, " min=", snappedf(lo, 0.1), " max=", snappedf(hi, 0.1),
		" mean_slope=", snappedf(sl_sum / maxf(1.0, float(n)), 0.001), " samples=", n)


func map_report() -> void:
	var pr := map_preset()
	print("MAP_INFO count=", MAP_COUNT, " variant=", map_variant, " seed=", Net.match_seed,
		" cap=", pr[0], " roads_with_buildings=", pr[1], " tree_scale=", pr[2])

func build(g) -> void:
	await _build.run(g)

static var perf_us := 0
static var perf_loot_us := 0
static var perf_frames := 0

var _map_pending: Node3D = null

# ===== LOD بالمسافة للبلدة (طلب main) =====
# البلدة 576,540 مثلث (مقاس). بنبني نسخة مبسّطة بـvertex-clustering (شبكة ١٫٥ م)
# وبتتحوّل لها تلقائيًا بعد LOD_NEAR متر، فالفريم البعيد مايحمّلش التفاصيل.
# 24-12 (طلب main، RPT76): خلية ٠٫٥ على ٥٥ م كانت بتخلّي البلدة صندوق فلات على ٦٠ م.
# بقى ٣ مراحل: كامل لحد ٩٠ م · خلية ٠٫٢٥ من ٩٠ لـ ١٥٠ · خلية ٠٫٥ من ١٥٠ لـ ٤٢٠.
const LOD_NEAR := 90.0
const LOD_MID := 150.0
const LOD_FAR := 420.0
const LOD_CELL_MID := 0.25
const LOD_CELL_FAR := 0.5

# أرضية الزون: رقعة بتتبع تضاريس اللعبة، بتكستشر عشب/تراب حقيقي وتدرّج لوني
# 24-12: مسافة فاضية حوالين اللاعب — نشيل أي عنصر صغير جوه ٥ م (مش الـTownMesh ولا الأرض)
var _player_mats_fixed := false

# 24-12 (RPT77 + طلب main): اللاعب نفسه هو soldier.glb (vanguard_Mesh) وخامته جاية
# من الـGLB بـemission أبيض (1,1,1) بقوة ٠٫٣ وalbedo ٠٫٩١ وroughness ١٫٠ ⇒ بيبان مغسول
# وفلات. مش موديلات الـoutfit — دي حاجة تانية. بنصلّح خامات اللاعب مرة واحدة بعد ما يتولد.
var _cull_last_cut := 0
var _tick_c_phys := 0
var _tick_c_proc := 0
var _tick_t0 := 0


func _tick_report() -> void:
	if _tick_t0 == 0:
		_tick_t0 = Time.get_ticks_msec()
		return
	var now := Time.get_ticks_msec()
	if now - _tick_t0 < 5000:
		return
	var secs := float(now - _tick_t0) / 1000.0
	print("TICKRATE phys_calls=", _tick_c_phys, " phys_per_sec=", snappedf(float(_tick_c_phys) / secs, 0.1),
		" proc_calls=", _tick_c_proc, " proc_per_sec=", snappedf(float(_tick_c_proc) / secs, 0.1),
		" ticks_per_sec=", Engine.physics_ticks_per_second,
		" max_physics_steps=", Engine.max_physics_steps_per_frame,
		" time_scale=", Engine.time_scale,
		" fps=", Engine.get_frames_per_second())
	_tick_c_phys = 0
	_tick_c_proc = 0
	_tick_t0 = now


func _physics_process(_delta) -> void:
	_tick_c_phys += 1
	_tick_report()


var _cull_nodes: Array = []
var _cull_aabb: Dictionary = {}


func _aabb_world(g: GeometryInstance3D, ab: AABB) -> AABB:
	var xf: Transform3D = g.global_transform
	var c: Vector3 = xf * ab.get_center()
	var sc2: Vector3 = xf.basis.get_scale().abs()
	return AABB(c - ab.size * sc2 * 0.5, ab.size * sc2)
var _cull_ready := false
var _cull_t := 0


func _cull_setup() -> void:
	var seen := {}
	for it0 in _cull_nodes:
		seen[it0[0]] = true
	var st: Array = [self]
	while st.size() > 0:
		var nd = st.pop_back()
		for ch in nd.get_children():
			st.append(ch)
		if nd is GeometryInstance3D:
			var g := nd as GeometryInstance3D
			var m: Mesh = null
			if g is MultiMeshInstance3D:
				var mm = (g as MultiMeshInstance3D).multimesh
				if mm != null:
					m = mm.mesh
			elif g is MeshInstance3D:
				m = (g as MeshInstance3D).mesh
			if m == null:
				continue
			var ab: AABB = m.get_aabb()
			var size: float = maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
			# ٢٧-١٢ (main ١١:٣٦): مدى الرؤية على حسب الحجم — البروب الصغير
			# بيختفي أسرع من المبنى. القيمة الحالية لو موجودة بنسيبها.
			if g.visibility_range_end <= 0.0:
				g.visibility_range_end = clampf(size * 90.0, 90.0, 900.0)
				g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if not seen.has(g):
				_cull_nodes.append([g, size, g.cast_shadow])
				_cull_aabb[g] = _aabb_world(g, ab)
	_cull_ready = _cull_nodes.size() > 0
	if _cull_ready:
		print("CULL nodes=", _cull_nodes.size())


func _cull_tick() -> void:
	if not _cull_ready:
		_cull_setup()
		return
	_cull_t += 1
	# إعادة مسح كل ١٠ فريمات لحد ما العالم يخلص بناء (العالم بيتبني على مراحل)
	if _cull_t % 10 == 0 and _cull_nodes.size() < 250:
		var before := _cull_nodes.size()
		_cull_ready = false
		var keep: Array = _cull_nodes
		_cull_nodes = keep
		_cull_setup()
		if _cull_nodes.size() != before:
			print("CULL rescan nodes=", _cull_nodes.size())
	if _cull_t % 30 != 0:
		return
	var cam3 := get_viewport().get_camera_3d()
	if cam3 == null:
		return
	var cp: Vector3 = cam3.global_position
	var cut := 0
	for it in _cull_nodes:
		var g: GeometryInstance3D = it[0]
		var size: float = it[1]
		var base_shadow: int = it[2]
		# ٢٨-١٢: المسافة من مركز AABB الميش في العالم، مش من جذر النود — جذر مشاهد
		# الـglb واقع عند الأصل فكان بيقصّ ظل مباني قريبة.
		var ab2: AABB = _cull_aabb.get(g, AABB())
		var d: float = (ab2.position + ab2.size * 0.5).distance_to(cp) if ab2.size != Vector3.ZERO else g.global_position.distance_to(cp)
		# ٢٧-١٢: الظل للأجسام القريبة بس — الجسم البعيد مش بيبان في ماب الظل أصلًا.
		var want_shadow: int = base_shadow
		if base_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and d > 140.0 and size < 8.0:
			want_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cut += 1
		if g.cast_shadow != want_shadow:
			g.cast_shadow = want_shadow
	_cull_last_cut = cut


var _perf_last := 0

# ٣١-١٢ (main ٥:١٢): سطر PERF كل ثانية — هو اللي بيحوّل «السقف» من كلام لرقم.
func _perf_tick() -> void:
	var now := Time.get_ticks_msec()
	if now - _perf_last < 1000:
		return
	_perf_last = now
	print("PERF fps=", snappedf(Engine.get_frames_per_second(), 0.1),
		" frame_ms=", snappedf(1000.0 / maxf(1.0, Engine.get_frames_per_second()), 0.01),
		" draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		" primitives=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		" video_mem_mb=", snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1))

func _process(delta) -> void:
	_perf_tick()


	_tick_c_proc += 1
	_tick_report()
	if OS.get_cmdline_user_args().has("--cull"):
		_cull_tick()
	_survive_tick()
	_tick.tick(delta)

# ---------- الخامات ----------

# ---------- الأرض ----------

# أوزان خلط الأرض لكل رأس — الشيدر بيستخدمها مباشرة (مفيش حساب لكل بكسل)
# ===== البحيرة المصمّمة (بند ١٤٣) — حوض واحد محفور في التضاريس =====
# الموقع اتقاس: أدنى بقعة أرض مسطّحة ≥٨٠ م من نقطة الهبوط (مسح ٤٠×٤٠ نقطة).
const LAKE_CENTER := Vector3(-232.0, 0.0, 60.0)
const LAKE_R := 30.0
const LAKE_DEPTH := 6.5  # 25-12: كان ٣٫٠ ومركز الحوض طلع فوق الماء (−0.24)
const LAKE_WATER_Y := -1.2
# ===== Skirt: الحلقة الأخيرة من التضاريس بتنزل لتحت عشان حافة الخريطة ما تقفش كحيطة =====
# 27-12 (main ٥:١٤): كانت ٢٣٠→٢٥٠ وده كان بيحفر خندق ٣٠ م حوالين منطقة اللعب —
# الميل ١٫٥ ⇒ وزن صخر ١ ⇒ الشريط الغامق. الـDEM بقى بيغطي ±١٠٣٥ م كاملة،
# فنقلنا الهبوط لحافة الرقعة نفسها (٩٩٠→١٠٣٠) والأرض الحقيقية بقت مكشوفة.
const SKIRT_R0 := 990.0
const SKIRT_R1 := 1030.0
const SKIRT_DROP := 30.0
var skirt_verts := 0

# أرضية مقسّمة شانكس: LOD قريب 2.5 م وLOD بعيد 5 م، والكوليزن من شبكة الـ5 م.
var terrain_gen_us := 0
var terrain_col_us := 0

# البيوت من كيت البناء — أبواب 2.10 م وطوابق 3.00 م بمقاس حقيقي
# ===== حدود منطقة اللعب (بند ١٤٤): حاجز فيزيائي غير مرئي على نصف قطر ٢٢٠ م =====
const BORDER_R := 220.0  # ميت — مفيش أي استخدام ليه (٢٩-١٢). سايبه عشان مرجع قديم في التعليقات.

# 24-12 (طلب main): جسم البيت موديل حقيقي من models/br بدل بلوك الـKit.
# المواقع تفضل من الـJSON (house_spots/footprints) والـ452 طريق زي ما هي.
# بيتفعّل بـ --housemodels. الافتراضي زي ما هو.
const HOUSE_MODELS := [
	"res://models/buildings/wall_ashlar_a.glb",
	"res://models/buildings/wall_cob_a.glb",
	"res://models/buildings/wall_ashlar_window_a.glb",
	"res://models/buildings/wall_cob_window_a.glb",
	"res://models/buildings/wall_ashlar_door_m.glb",
	"res://models/buildings/wall_cob_door_m.glb",
]
var _house_model_cache := {}

# 24-12 (طلب main): مباني على جانبي الشوارع — الواجهة على الخط، ارتداد ٢٫٥ م،
# والاتجاه على اتجاه الشارع. فراغات عند أطراف الشوارع (التقاطعات) وفراغ عشوائي للتنويع.
var street_buildings_placed := 0
var street_buildings_roads := 0
var street_buildings_gaps := 0
var street_buildings_best_ri := -1
var street_buildings_best_n := 0

# ---------- الشجر (MultiMesh) ----------

# 23-12 (طلب main ١٠:٣٧): شجر بحجم حقيقي بدل كروت مسطحة.
# جذع أسطواني ٦ أضلاع + ٣ كتل أوراق منخفضة التقسيم — ~١٣٠ مثلث للشجرة.
# ---------- النجيل (MultiMesh + ريح) ----------

# 24-12 (طلب main): استثناء العشب اللي جوّه الشارع. شبكة خلايا ١ م مبنية من street_roads
# عشان الفحص يبقى O(1) لكل حتة عشب بدل ٧٥ ألف × ٢٦١٤ مقطع.
var _near_road_removed := 0
var road_grid := {}
# شبكة الأسفلت بس (٣٫٢ م) — المباني مسموح لها تقرب من الرصيف بس مش تدخل الأسفلت.
var road_grid_asphalt := {}
# 24-12 (قرار main): مجموعة الطرق المختارة للمباني، والباقي حدائق. بتتحسب مرة في _make_streets.
var bld_roads := {}
var park_roads := {}
var grass_on_road := 0

# 24-12 (قرار main): الخريطة فيها الشارع الواحد مقسوم لمسارات متوازية على ٠٫٣٨ م.
# بندمج المسارات المتوازية (أقل من ٢ م وزاوية ±١٥°) في طريق واحد.
# عشب قريب كثيف: حلقة متحركة حوالين اللاعب — كثافة عالية في 35 م، وتتحدّث لما اللاعب يتحرك
const NEAR_GRASS_COUNT := 10000
var near_grass_count := NEAR_GRASS_COUNT
const NEAR_GRASS_RADIUS := 84.0
var near_grass_mm: MultiMesh
var grass_mm: MultiMesh
var grass_spots: Array = []
var near_grass_mat: ShaderMaterial
var near_grass_card: ArrayMesh
var near_grass_last := Vector3(99999, 0, 99999)

# بناء العشب القريب في الخلفية: مصفوفة واحدة + دفعات، والقرص القديم يفضل ظاهر لحد ما الجديد يخلص
var _gj_active := false
var _gj_buf := PackedFloat32Array()
var _gj_center := Vector3.ZERO
var _gj_rng := RandomNumberGenerator.new()
var _gj_placed := 0
var _gj_tries := 0
var _grass_build_ms := 0.0
var _grass_frames := 0


# 28-12 (مهند): الصندوق كان 0.55×0.40×0.40 — بيضيع من ٢٠ متر. بقى مقروء.
const LOOT_CRATE_SIZE := Vector3(0.90, 0.62, 0.62)

# 23-12: صندوق ذخيرة — جسم (لون العيار) + تفاصيل (لون غامق) في ميشين
# 24-12 (طلب main): صندوق اللوت كان BoxMesh مسطّح 0.6×0.18×0.3 بلون واحد بلا تفاصيل
# ⇒ من فوق بيبان مستطيل أخضر فلات. بقى صندوق بحواف وغطا ناتئ وأركان معدنية.
# علامة الصندوق: لوحة فاتحة على الغطا + قفل + شرايط جناب — بلون مختلف عشان تبان من بعيد
# 23-12: تفاصيل الصندوق: غطا ناتئ + شريطين + شنطة + قفل + أضلاع على الجناب
# 23-12: دمج كل أجزاء موديل السلاح في ميش واحد
# 23-12: أعلى نقطة في الميش جوه مدى X معين — عشان الـrail ينام على الـhandguard مش يعوم
# 23-12: موديلات FBX دي نورمالها مقلوب — السطح العلوي بيطلع أغمق من اللي تحته.
# 23-12: quad rail على الـhandguard + ريد دوت فوق المستقبل (مساحة الميش: X طول، Y فوق)
# ---------- الأفق الأرضي ----------
# الخريطة ٥٠٠×٥٠٠ والأرض بتنزل لـ-4 عند الحافة، فكان وراها سما مكشوفة = شريط أزرق فاتح.
# الحل من الجذر: سهل بعيد (حلقة أرض) + سلسلتين جبال بعيدة داخل مدى الكاميرا (٩٠٠ م).
# 22-12: موديلات Poly Haven حقيقية (CC0) في العالم — صخور وشجرة، بتتكرر على الأرض
# 23-12: خريطة الزون من zone_maps (3dassets) بدل/جنب البناء القديم.
# آمنة: لو فشلت، zone_map_ok يفضل false والبناء القديم يكمل زي ما هو.
# ٢٤-١٢: الشوارع كانت في الميني ماب بس. بقت تُبنى في العالم نفسه من نفس ملف
# data/map_masaken_el_salam.json، بمقاس مصغّر على العالم (٥٠٠م) وعرض ٦م للشارع.
# 24-12 (main ١:٠٦): عقد التكامل مع zone_minimap.gd — كل طريق [pts, width_world, width_m]
var street_roads: Array = []
# 27-12 (main ٢:٠٦): خطوط شبكة الشوارع المولّدة (إحداثيات عالم) — city.gd بيبني البلوكات عليها.
var grid_x: Array = []
var grid_z: Array = []
var grid_w_main := 8.0
var grid_w_minor := 6.0
# 27-12 (main ٢:٣٣): خانات/بلوكات فاضية جوه المدينة — nature.gd بيحط فيها نبات وصخور.
var block_empty: Array = []
# 27-12 (main ٣:٢٢): مراكز كتل القرية (v1) — roads.gd بيختارها وcity.gd بيحط المباني حواليها.
var hamlets: Array = []

# ٢٤-١٢: المدينة من بيانات OSM (١٠٣٥٤ مبنى) بموديلات Kenney city-commercial،
# على نفس مقياس ومركز الشوارع. عدد محدود عشان الأداء في القياس.
# 24-12 (طلب main): دمج ميشات مشهد واحد في ArrayMesh واحد (بتحويلات أبنائه)

# ---------- تصنيف السطح (قراءة فقط) ----------
# 26-12 (main ٩:٠١): قارئ واحد لوكيل الصوت وغيره: أي نقطة على الخريطة نوعها إيه.
# مفيش تعديل على ملفات الخريطة — الجدول بيتبني من street_roads والبحيرة بعد البناء.
const SURFACE_CELL := 4.0
var surface_grid: Dictionary = {}
var building_spots: Array = []


func loot_model_report() -> int:
	var ok := 0
	for k in LOOT_MODEL.keys():
		if ResourceLoader.exists(String(LOOT_MODEL[k])):
			ok += 1
	print("LOOT_MODELS ok=", ok, "/", LOOT_MODEL.size())
	return ok


const MERGE_MAX_MESH_VERTS := 20000
const MERGE_MAX_GROUP_VERTS := 120000


func merge_unnamed_statics() -> int:
	# 26-12 (main ٩:٤٨): ~١٠٠ ميش فردي مضاف على World مباشرة = ~٢٠٠ نداء رسم.
	# بنخبزهم في ميش واحد لكل مادة (نفس الـtransform) ونشيل الأصل — ستاتيك بالكامل.
	var groups := {}
	var victims: Array = []
	for c in get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if not String(mi.name).begins_with("World_"):
			continue
		var key: int = 0
		if mi.material_override != null:
			key = mi.material_override.get_instance_id()
		# ٢٩-١٢ (main ١٢:١٥): الدمج كان بيكوّم كل ميش World_* في SurfaceTool واحد لكل مادة
		# من غير سقف ⇒ R‌SS بيضرب السقف جوه الدمج نفسه (مقيس: RSS_STEP name_nodes=1011 ثم Killed).
		# السقف دلوقتي: ميش فردي كبير بيتخطى، والمجموعة بتقف عند حد رؤوس.
		var _vs := 0
		if mi.mesh is ArrayMesh:
			for si in mi.mesh.get_surface_count():
				_vs += (mi.mesh as ArrayMesh).surface_get_array_len(si)
		else:
			_vs = 2000  # ميش بريميتيف (CylinderMesh وغيره) — صغير، تقدير ثابت
		if _vs > MERGE_MAX_MESH_VERTS:
			continue
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = [st, mi.material_override, 0, 0]
		if int(groups[key][3]) + _vs > MERGE_MAX_GROUP_VERTS:
			continue
		var st2: SurfaceTool = groups[key][0]
		var xf: Transform3D = mi.transform
		for si in mi.mesh.get_surface_count():
			st2.append_from(mi.mesh, si, xf)
		groups[key][1] = mi.material_override
		groups[key][2] = int(groups[key][2]) + 1
		groups[key][3] = int(groups[key][3]) + _vs
		victims.append(mi)
	var made := 0
	var _merged_verts := 0
	for k in groups.keys():
		var g: Array = groups[k]
		if int(g[2]) < 2:
			continue
		var m: ArrayMesh = (g[0] as SurfaceTool).commit()
		if m == null:
			continue
		var out := MeshInstance3D.new()
		out.name = "WorldMerged" + str(made)
		out.mesh = m
		_merged_verts += m.get_surface_count() * 0
		out.material_override = g[1]
		add_child(out)
		made += 1
	if made > 0:
		for v in victims:
			var gk: int = 0
			if (v as MeshInstance3D).material_override != null:
				gk = (v as MeshInstance3D).material_override.get_instance_id()
			if int(groups[gk][2]) >= 2:
				# 26-12 (main ١١:١٦): queue_free على عقد ممكن حد لسه ماسكها = use-after-free
				# ⇒ signal 11. بنخفيها بدل ما نحذفها — نفس نداءات الرسم (المخفية مش بتترسم).
				(v as MeshInstance3D).visible = false
				# ٢٩-١٢ (main ١٢:١٤): الدمج كان بيسيب الميش الأصلي في الرام — البيانات بتتضاعف
				# والنود بيفضل. بنفكّ مرجع الميش بعد الخبز: النود موجود (مفيش use-after-free)
				# والبيانات بتتحرر. مقيس: RSS_STEP merge_statics.
				(v as MeshInstance3D).mesh = null
	print("WORLD_MERGE groups=", made, " merged_nodes=", victims.size(), " originals_mesh_freed=", (victims.size() if made > 0 else 0))
	return made


func name_unnamed_nodes() -> int:
	# 26-12 (main ٩:٤٥): جدول فيه «unnamed» مش جدول. كل عقدة من غير اسم بتاخد
	# اسم من ميشها (اسم الملف) — مصدرها يبان في التقرير.
	var n := 0
	for mi in find_children("*", "MultiMeshInstance3D", true, false):
		var m := mi as MultiMeshInstance3D
		if m == null or not String(m.name).begins_with("@"):
			continue
		var base := String(m.get_parent().name).substr(0, 16) if m.get_parent() != null else "mm"
		if m.multimesh != null and m.multimesh.mesh != null and m.multimesh.mesh.resource_path != "":
			base = String(m.multimesh.mesh.resource_path).get_file().get_basename().substr(0, 18)
		m.name = "%s_%d" % [base, n]
		n += 1
	for mi2 in find_children("*", "MeshInstance3D", true, false):
		var m2 := mi2 as MeshInstance3D
		if m2 == null or not String(m2.name).begins_with("@"):
			continue
		var base2 := String(m2.get_parent().name).substr(0, 16) if m2.get_parent() != null else "mesh"
		if m2.mesh != null and m2.mesh.resource_path != "":
			base2 = String(m2.mesh.resource_path).get_file().get_basename().substr(0, 18)
		m2.name = "%s_%d" % [base2, n]
		n += 1
	print("NODE_NAMES renamed=", n)
	return n


func build_surface_grid() -> void:
	surface_grid.clear()
	var cell := SURFACE_CELL
	var n_asp := 0
	var n_water := 0
	var n_grass := 0
	var n_conc := 0
	# ٠) عشب: من نفس MultiMesh اللي بيرسم العشب فعلًا (١٠٠٠٠ بعيد + ١٠٠٠٠ قريب)
	for gp in grass_spots:
		var cg := Vector2i(int(floor(float(gp.x) / cell)), int(floor(float(gp.z) / cell)))
		if surface_grid.has(cg):
			continue
		surface_grid[cg] = "grass"
		n_grass += 1
	# ١) أسفلت: كل خلية جوّه عرض الطريق (تمريرة أولى، بتغلب العشب)
	var road_cells: Array = []
	for r in street_roads:
		var pts: Array = r[0]
		var hw: float = float(r[1]) * 0.5
		var rc_asp: int = int(ceil(hw / cell))
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var steps: int = maxi(1, int(ceil(a.distance_to(b) / (cell * 0.5))))
			for s2 in steps + 1:
				var pt: Vector2 = a.lerp(b, float(s2) / float(steps))
				var c0 := Vector2i(int(floor(pt.x / cell)), int(floor(pt.y / cell)))
				for dz in range(-rc_asp, rc_asp + 1):
					for dx in range(-rc_asp, rc_asp + 1):
						var c: Vector2i = c0 + Vector2i(dx, dz)
						if not surface_grid.has(c) or String(surface_grid[c]) != "asphalt":
							surface_grid[c] = "asphalt"
							road_cells.append(c)
	n_asp = road_cells.size()
	# ٢) خرسانة: حزام الرصيف حوالين الأسفلت — بعد ما الأسفلت اتثبت
	for rc2 in road_cells:
		for dz2 in range(-1, 2):
			for dx2 in range(-1, 2):
				var c2b: Vector2i = (rc2 as Vector2i) + Vector2i(dx2, dz2)
				if surface_grid.has(c2b):
					continue
				surface_grid[c2b] = "concrete"
				n_conc += 1
	# ٣) مياه: دائرة البحيرة
	var rc: int = int(ceil(LAKE_R / cell))
	var cc := Vector2i(int(floor(LAKE_CENTER.x / cell)), int(floor(LAKE_CENTER.z / cell)))
	for dz2 in range(-rc, rc + 1):
		for dx2 in range(-rc, rc + 1):
			var c2: Vector2i = cc + Vector2i(dx2, dz2)
			var w := Vector2((float(c2.x) + 0.5) * cell, (float(c2.y) + 0.5) * cell)
			if w.distance_to(Vector2(LAKE_CENTER.x, LAKE_CENTER.z)) <= LAKE_R:
				surface_grid[c2] = "water"
				n_water += 1
	# ٤) خرسانة المباني: بصمة كل مبنى اتحط فعلًا (city.gd بيسجلها في building_spots)
	for bp in building_spots:
		var c3 := Vector2i(int(floor(float(bp.x) / cell)), int(floor(float(bp.z) / cell)))
		for dz3 in range(-1, 2):
			for dx3 in range(-1, 2):
				var c4: Vector2i = c3 + Vector2i(dx3, dz3)
				if surface_grid.has(c4) and String(surface_grid[c4]) != "asphalt":
					continue
				surface_grid[c4] = "concrete"
				n_conc += 1
	# ٦) معدن: بنعدّ أي ميش في العالم بيستخدم World.mats["metal"] — لو صفر يبقى مفيش معدن
	var n_metal := 0
	var metal_mat: Material = mats.get("metal", null)
	if metal_mat != null:
		for mi in find_children("*", "MeshInstance3D", true, false):
			var mm2 := mi as MeshInstance3D
			if mm2.material_override == metal_mat:
				var c6 := Vector2i(int(floor(mm2.global_position.x / cell)), int(floor(mm2.global_position.z / cell)))
				surface_grid[c6] = "metal"
				n_metal += 1
	var total_cells: int = int(pow(2.0 * HALF / cell, 2.0))
	var n_dirt: int = maxi(0, total_cells - n_asp - n_water - n_grass - n_conc)
	print("SURFACE_GRID cell_m=", cell, " dirt=", n_dirt,
		" asphalt=", n_asp, " water=", n_water, " grass=", n_grass, " concrete=", n_conc, " metal=", n_metal,
		" cells=", surface_grid.size())


# ترجّع: "asphalt" · "concrete" · "grass" · "water" · "metal" · "dirt" (الافتراضي).
# كل القيم من هندسة موجودة فعلًا في الشجرة (طرق · رصيف · عشب · بحيرة · مبانٍ · ميش معدن).
func surface_at(pos: Vector3) -> String:
	if surface_grid.is_empty():
		return "dirt"
	var key := Vector2i(int(floor(pos.x / SURFACE_CELL)), int(floor(pos.z / SURFACE_CELL)))
	return String(surface_grid.get(key, "dirt"))


# ---------- تقرير نداءات الرسم (قياس، مش تقدير) ----------
# 26-12 (main ٩:٢٢): 997 draw call على Mali-G68. التقرير بيقسّمهم بالمصدر:
# كل MeshInstance3D = عدد أسطحه، وكل MultiMeshInstance3D = عدد أسطحه مرة واحدة،
# و+١ لكل سطح لو cast_shadow شغال (pass الظل). بيتنادى مع --drawreport.
var _draw_report_done := false


func draw_report() -> void:
	var by_src := {}
	var total := 0
	var stack: Array = [self]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n == null or not is_instance_valid(n):
			continue
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var surf := mi.mesh.get_surface_count()
			var calls := surf
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				calls += surf
			var src := _draw_src(mi)
			var row: Array = by_src.get(src, [0, 0])
			row[0] = int(row[0]) + calls
			row[1] = int(row[1]) + 1
			by_src[src] = row
			total += calls
		elif n is MultiMeshInstance3D:
			var mmi := n as MultiMeshInstance3D
			if mmi.multimesh == null or not mmi.is_visible_in_tree():
				continue
			var surf2: int = mmi.multimesh.mesh.get_surface_count() if mmi.multimesh.mesh != null else 1
			var calls2 := surf2
			if mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				calls2 += surf2
			var src2 := _draw_src(mmi)
			var row2: Array = by_src.get(src2, [0, 0])
			row2[0] = int(row2[0]) + calls2
			row2[1] = int(row2[1]) + 1
			by_src[src2] = row2
			total += calls2
	var keys := by_src.keys()
	keys.sort_custom(func(a, b): return int(by_src[a][0]) > int(by_src[b][0]))
	print("DRAWCALL total=", total, " sources=", keys.size())
	for k in keys:
		var r: Array = by_src[k]
		print("DRAWCALL src=", k, " calls=", r[0], " nodes=", r[1], " pct=", snappedf(100.0 * float(r[0]) / maxf(float(total), 1.0), 0.1))


func _draw_src(n: Node) -> String:
	# 26-12 (main ٩:٤٥): لو العقدة نفسها من غير اسم، بنطلع لأقرب أب مسمّى —
	# عشان الجدول ما يبقاش فيه «unnamed» من غير مصدر.
	var cur: Node = n
	var guard := 0
	while cur != null and cur.get_parent() != null and cur.get_parent() != self and guard < 24:
		if not String(cur.name).begins_with("@"):
			break
		cur = cur.get_parent()
		guard += 1
	var top: String = String(cur.name) if cur != null else "?"
	if top.begins_with("@"):
		top = "World"
	var kind := "Mesh"
	if n is MultiMeshInstance3D:
		kind = "MM"
	return top + "(" + kind + ")"


func _draw_report_later() -> void:
	if _draw_report_done or not OS.get_cmdline_user_args().has("--drawreport"):
		return
	_draw_report_done = true
	for i in 60:
		await get_tree().process_frame
	# ٣١-١٢ (main ٥:١٢): السطر القديم كان بيطبع Engine.get_frames_drawn() — عدّاد فريمات مش درو كولز.
	# أي رقم «درو كولز» اتقرا من هنا قبل كده لاغي.
	print("DRAWCALL draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		" primitives=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		" fps=", snappedf(Engine.get_frames_per_second(), 0.1))
	draw_report()


var _survive_t0 := 0
var _survive_last := 0


func _survive_tick() -> void:
	# 26-12 (main ١١:١٦): نبضة كل ١٠ ثواني — وجود السطر = اللعبة عايشة.
	if _survive_t0 == 0:
		_survive_t0 = Time.get_ticks_msec()
		return
	var sec: int = int((Time.get_ticks_msec() - _survive_t0) / 1000)
	if sec >= _survive_last + 10:
		_survive_last = sec - (sec % 10)
		print("SURVIVE sec=", _survive_last, " crash=0 fps=", snappedf(Engine.get_frames_per_second(), 0.1),
			" nodes=", get_tree().get_node_count(), " bodies=", building_spots.size())


# 27-12 (main ١٠:٤٣): تقرير وزن المدينة — رؤوس/مثلثات لكل مصدر، نودز، مواد فريدة،
# وتكسترات المواد بأبعادها. بيطبع بس مع --memreport (مش بيدخل البناء العادي).
# 27-12 (main ١٠:٥٦): توحيد المواد المتكررة — نفس التكسترة ونفس الإعدادات = مادة واحدة.
# مش بيغيّر الشكل: اللي بيتوحّد هو نسخ متطابقة بالحرف.
func dedupe_materials() -> void:
	var canon := {}
	var seen := 0
	var merged := 0
	var stack: Array = [self]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n == null or not is_instance_valid(n):
			continue
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m = mi.get_surface_override_material(si)
			if m == null:
				m = mi.mesh.surface_get_material(si)
			if m == null:
				continue
			seen += 1
			var key := ""
			if m is StandardMaterial3D:
				var bm := m as StandardMaterial3D
				var tid: int = 0
				if bm.albedo_texture != null:
					tid = bm.albedo_texture.get_instance_id()
				key = "S|" + str(tid) + "|" + str(bm.albedo_color) + "|" + str(snappedf(bm.roughness, 0.01)) + "|" + str(snappedf(bm.metallic, 0.01)) + "|" + str(bm.shading_mode) + "|" + str(bm.transparency)
			elif m is ShaderMaterial:
				var sm := m as ShaderMaterial
				key = "H|" + String(sm.shader.resource_path if sm.shader != null else "")
			else:
				continue
			if canon.has(key):
				if mi.get_surface_override_material(si) != canon[key]:
					mi.set_surface_override_material(si, canon[key])
					merged += 1
			else:
				canon[key] = m
	print("MAT_DEDUPE surfaces=", seen, " unique=", canon.size(), " merged=", merged)


# تشخيص (main ٥:١٤): --hidenodes=<substr> يخفي أي نود اسمها فيه؛ --hidemm يخفي كل MultiMesh.
func hide_probe() -> void:
	var sub := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hidenodes="):
			sub = a.substr(12)
	var allmm := OS.get_cmdline_user_args().has("--hidemm")
	if sub == "" and not allmm:
		return
	var n := 0
	var stack: Array = [self]
	while not stack.is_empty():
		var nd = stack.pop_back()
		if nd == null or not is_instance_valid(nd):
			continue
		for c in nd.get_children():
			stack.append(c)
		if not (nd is Node3D):
			continue
		var nm := String((nd as Node).name)
		if (allmm and nd is MultiMeshInstance3D) or (sub != "" and nm.to_lower().contains(sub)):
			(nd as Node3D).visible = false
			n += 1
	print("HIDEPROBE sub=", sub, " allmm=", allmm, " hidden=", n)


func mem_report() -> void:
	if not OS.get_cmdline_user_args().has("--memreport"):
		return
	var rows := {}
	var tot_v := 0
	var tot_t := 0
	var mi_n := 0
	var mm_n := 0
	var mm_inst := 0
	var mats := {}
	var stack: Array = [self]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n == null or not is_instance_valid(n):
			continue
		for c in n.get_children():
			stack.append(c)
		var mname: String = _draw_src(n)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			mi_n += 1
			var v := 0
			var t := 0
			for si in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(si)
				if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
					continue
				v += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				var ia = arr[Mesh.ARRAY_INDEX]
				t += (ia.size() / 3) if ia != null else ((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
				var mm2 = mi.mesh.surface_get_material(si)
				if mm2 == null:
					mm2 = mi.material_override
				if mm2 != null:
					mats[mm2.get_instance_id()] = mm2
			var r: Array = rows.get(mname, [0, 0, 0])
			r[0] = int(r[0]) + v
			r[1] = int(r[1]) + t
			r[2] = int(r[2]) + 1
			rows[mname] = r
			tot_v += v
			tot_t += t
		elif n is MultiMeshInstance3D:
			var mmi := n as MultiMeshInstance3D
			if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree():
				continue
			mm_n += 1
			var cnt: int = mmi.multimesh.instance_count
			mm_inst += cnt
			var v2 := 0
			var t2 := 0
			for si2 in mmi.multimesh.mesh.get_surface_count():
				var a2 := mmi.multimesh.mesh.surface_get_arrays(si2)
				if a2.is_empty() or a2[Mesh.ARRAY_VERTEX] == null:
					continue
				v2 += (a2[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				var i2 = a2[Mesh.ARRAY_INDEX]
				t2 += (i2.size() / 3) if i2 != null else ((a2[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
			if mmi.material_override != null:
				mats[mmi.material_override.get_instance_id()] = mmi.material_override
			var r2: Array = rows.get(mname, [0, 0, 0])
			r2[0] = int(r2[0]) + v2 * cnt
			r2[1] = int(r2[1]) + t2 * cnt
			r2[2] = int(r2[2]) + 1
			rows[mname] = r2
			tot_v += v2 * cnt
			tot_t += t2 * cnt
	var keys := rows.keys()
	keys.sort_custom(func(a, b): return int(rows[a][1]) > int(rows[b][1]))
	for k in keys:
		var r3: Array = rows[k]
		print("MEM_SRC src=", k, " verts=", r3[0], " tris=", r3[1], " nodes=", r3[2])
	print("MEM_TOTAL verts=", tot_v, " tris=", tot_t, " mesh_nodes=", mi_n, " multimesh_nodes=", mm_n, " mm_instances=", mm_inst, " materials=", mats.size())
	var tex_rows: Array = []
	for id in mats.keys():
		var m = mats[id]
		if m is ShaderMaterial:
			var sm := m as ShaderMaterial
			for pn in ["alb", "grass_alb", "dirt_alb", "rock_alb", "sand_alb", "detail_alb"]:
				var tx = sm.get_shader_parameter(pn)
				if tx is Texture2D:
					tex_rows.append([(tx as Texture2D).get_width(), (tx as Texture2D).get_height(), pn, sm.resource_path])
		elif m is BaseMaterial3D:
			var bm := m as BaseMaterial3D
			if bm.albedo_texture != null:
				tex_rows.append([bm.albedo_texture.get_width(), bm.albedo_texture.get_height(), "albedo", bm.resource_path])
	for tr in tex_rows:
		print("MEM_TEX ", tr[0], "x", tr[1], " slot=", tr[2], " mat=", tr[3])
	print("MEM_TEX_COUNT n=", tex_rows.size())


func _face_count(m: Mesh) -> int:
	if m == null:
		return 0
	return int(m.get_faces().size() / 3)


func _cat_of(nd: Node, pth: String) -> String:
	var n := String(nd.name).to_lower()
	var p := pth.to_lower()
	if n.begins_with("grass"):
		return "grass"
	if nd is GeometryInstance3D and (nd as GeometryInstance3D).material_override != null and (nd as GeometryInstance3D).material_override == mats.get("ground"):
		return "terrain"
	for k in ["city", "bld", "build", "house", "shop", "tower", "block", "street", "road"]:
		if n.contains(k) or p.contains(k):
			return "city"
	for k in ["tree", "rock", "bush", "nature", "plant", "prop"]:
		if n.contains(k) or p.contains(k):
			return "nature"
	for k in ["bot", "char", "player", "body", "head", "arm", "gun", "weapon", "enemy", "zombie"]:
		if n.contains(k) or p.contains(k):
			return "characters"
	for k in ["sky", "cloud", "sun", "star", "plane", "fog"]:
		if n.contains(k) or p.contains(k):
			return "sky"
	return "other"


func tris_probe() -> void:
	var cats := {}
	var cat_objs := {}
	var cat_shadow := {}
	var big: Array = []
	var parent_faces := {}
	var total_faces := 0
	var total_objs := 0
	var shadow_total := 0
	var shadow_near := 0
	var terrain_detail: Array = []
	var nature_detail: Array = []
	var multi_surf: Array = []
	var city_lod_yes := 0
	var city_lod_total := 0
	var city_lod_max := 0
	var t_near := 0
	var t_far := 0
	var city_mi := 0
	var city_mm := 0
	var city_inst := 0
	var ppos: Vector3 = game.player_pos if game != null and "player_pos" in game else Vector3.ZERO
	var stack3: Array = [[self, "World"]]
	while stack3.size() > 0:
		var item: Array = stack3.pop_back()
		var nd: Node = item[0]
		var pth: String = item[1]
		for ch in nd.get_children():
			stack3.append([ch, pth + "/" + String(ch.name)])
		if nd is GeometryInstance3D:
			var g3 := nd as GeometryInstance3D
			var faces := 0
			var inst := 1
			if g3 is MultiMeshInstance3D:
				var mmm: MultiMesh = (g3 as MultiMeshInstance3D).multimesh
				if mmm != null:
					faces = _face_count(mmm.mesh)
					inst = mmm.instance_count
					if mmm.visible_instance_count >= 0:
						inst = mmm.visible_instance_count
			elif g3 is MeshInstance3D:
				faces = _face_count((g3 as MeshInstance3D).mesh)
			if faces <= 0:
				continue
			var f := faces * inst
			total_faces += f
			total_objs += 1
			var cat := _cat_of(nd, pth)
			cats[cat] = int(cats.get(cat, 0)) + f
			cat_objs[cat] = int(cat_objs.get(cat, 0)) + 1
			var casts: bool = g3.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if casts:
				shadow_total += 1
				cat_shadow[cat] = int(cat_shadow.get(cat, 0)) + 1
				if g3.global_position.distance_to(ppos) < 60.0:
					shadow_near += 1
			if cat == "terrain":
				terrain_detail.append([String(nd.name), f, g3.visible, snappedf(g3.visibility_range_begin, 0.1), snappedf(g3.visibility_range_end, 0.1), g3 is MultiMeshInstance3D])
				if is_equal_approx(g3.visibility_range_end, 130.0):
					t_near += f
				elif is_equal_approx(g3.visibility_range_begin, 130.0):
					t_far += f
			if cat == "nature":
				nature_detail.append([String(nd.name), f, inst])
			var _surf := 0
			if g3 is MultiMeshInstance3D:
				var _mm4 = (g3 as MultiMeshInstance3D).multimesh
				if _mm4 != null and _mm4.mesh != null:
					_surf = _mm4.mesh.get_surface_count()
			elif g3 is MeshInstance3D:
				var _m4 = (g3 as MeshInstance3D).mesh
				if _m4 != null:
					_surf = _m4.get_surface_count()
			if _surf >= 2:
				multi_surf.append([String(nd.name), _surf, f, inst, pth])
			if cat == "city":
				if g3 is MultiMeshInstance3D:
					city_mm += 1
					city_inst += inst
				else:
					city_mi += 1
					city_inst += 1
			big.append([f, cat, pth])
			var pn := pth.split("/")
			var pkey := ("/" + pn[1]) if pn.size() > 2 else pth
			parent_faces[pkey] = int(parent_faces.get(pkey, 0)) + f
	print("TRIS total=", total_faces, " objects=", total_objs, " shadow_casters=", shadow_total, " shadow_near60=", shadow_near)
	var ks: Array = cats.keys()
	ks.sort()
	for k in ks:
		print("TRIS cat=", k, " faces=", cats[k], " objects=", cat_objs[k], " shadow=", int(cat_shadow.get(k, 0)))
	print("TRIS nature_list:")
	var nl: Array = nature_detail
	nl.sort_custom(func(a, b): return a[1] > b[1])
	for it in nl:
		print("TRIS nat name=", it[0], " faces=", it[1], " inst=", it[2])
	print("TRIS surfaces>=2 count=", multi_surf.size())
	var ms2: Array = multi_surf
	ms2.sort_custom(func(a, b): return a[1] > b[1])
	for it in ms2:
		print("TRIS surf name=", it[0], " surfaces=", it[1], " faces=", it[2], " instances=", it[3], " path=", it[4])
	print("TRIS terrain_near=", t_near, " terrain_far=", t_far)
	for gd in terrain_detail:
		print("TRIS tmesh name=", gd[0], " faces=", gd[1], " visible=", gd[2], " vr=", gd[3], "..", gd[4], " multimesh=", gd[5])
	print("TRIS city meshinst=", city_mi, " multimesh=", city_mm, " instances=", city_inst, " avg_faces_per_instance=", snappedf(float(cats.get("city", 0)) / maxf(float(city_inst), 1.0), 1))
	big.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(15, big.size()):
		print("TRIS top", i + 1, " faces=", big[i][0], " cat=", big[i][1], " path=", big[i][2])
	var pk: Array = parent_faces.keys()
	pk.sort_custom(func(a, b): return parent_faces[a] > parent_faces[b])
	for i in mini(12, pk.size()):
		print("TRIS parent ", pk[i], " faces=", parent_faces[pk[i]])


func map_shot() -> void:
	# 26-12 (main ١٠:٢٤): التصوير من SubViewport مستقل بعالم مشترك — كاميرا اللاعب
	# بترجع current كل فريم فيزياء فبتغلب أي كاميرا في نفس الـviewport.
	if not OS.get_cmdline_user_args().has("--mapshot"):
		return
	for i in (6 if OS.get_cmdline_user_args().has("--fastshot") else 20):
		await get_tree().process_frame
	# الضباب بيغطي الخريطة من ٩٠٠ م — بنقفله وقت التصوير ونرجّعه بعده
	var we: WorldEnvironment = null
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		we = n as WorldEnvironment
		break
	var fog_was := false
	if we != null and we.environment != null:
		fog_was = we.environment.fog_enabled
		we.environment.fog_enabled = false
	if we != null and we.environment != null:
		var ev2: Environment = we.environment
		print("ENVDIAG tonemap=", ev2.tonemap_mode, " exp=", ev2.tonemap_exposure, " white=", ev2.tonemap_white,
			" amb_energy=", ev2.ambient_light_energy, " amb_sky=", ev2.ambient_light_sky_contribution)
	# ٢٨-١٢: لقطات البلدة المصرية (مركزها z=300 مع --egypt) — من فوق ومن الأرض.
	if OS.get_cmdline_user_args().has("--egypt"):
		var tsv := SubViewport.new()
		tsv.size = Vector2i(640, 640)
		tsv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		tsv.world_3d = get_world_3d()
		var tcam := Camera3D.new()
		tcam.far = 4000.0
		tsv.add_child(tcam)
		add_child(tsv)
		# ٢٨-١٢ (main ٧:١٢): عرض الـ١٧ أصل في صفين — كل واحد بلونه، إثبات بصري لكل ملف.
		if OS.get_cmdline_user_args().has("--egygrid"):
			var gnames: Array = ["egy-house-01", "egy-house-02", "egy-house-03", "arab-house-01",
				"arab-house-02", "arab-villa", "windcatcher", "town-building", "mosque-small",
				"mosque-domed", "minaret", "bazaar", "kasbah", "nile-village", "tent-01", "wall-01", "door-01"]
			var gi2 := 0
			var base_y: float = float(game.height_at(0.0, 0.0))
			for gn in gnames:
				var d2 := GLTFDocument.new()
				var s2 := GLTFState.new()
				if d2.append_from_file("res://models/buildings/egyptian/" + String(gn) + ".glb", s2) == OK:
					var n2 := d2.generate_scene(s2) as Node3D
					if n2 != null:
						var col: int = gi2 % 9
						var row: int = gi2 / 9
						n2.position = Vector3(-24.0 + float(col) * 6.0, base_y, -200.0 - float(row) * 9.0)
						add_child(n2)
						print("EGYGRID ", gi2, " ", gn, " at ", n2.position)
				gi2 += 1
			# ٢٨-١٢ (main ٧:٢١): شعار Kenney الأخضر العائم — بنطبع أي نود حوالين منطقة العرض.
			for gi4 in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
				var g4 := gi4 as GeometryInstance3D
				if g4 == null:
					continue
				var gp: Vector3 = g4.global_position
				if absf(gp.z + 210.0) < 70.0 and absf(gp.x) < 90.0:
					var mpath := "null"
					if g4 is MeshInstance3D and (g4 as MeshInstance3D).mesh != null:
						mpath = str((g4 as MeshInstance3D).mesh.resource_path)
					print("NEARGRID name=", g4.name, " pos=", gp, " mesh=", mpath)
			tcam.projection = Camera3D.PROJECTION_PERSPECTIVE
			tcam.fov = 62.0
			tcam.position = Vector3(0.0, base_y + 7.0, -174.0)
			tcam.look_at(Vector3(0.0, base_y + 2.0, -206.0), Vector3.UP)
			for i in 10:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var gi3 := tsv.get_texture().get_image()
			if gi3 != null:
				gi3.save_png("/workspace/shots/egy_grid.png")
				print("EGYSHOT grid=/workspace/shots/egy_grid.png size=", gi3.get_size())
			# ٢٨-١٢ (main ٧:٣٢): لقطة قريبة على مكان الشعار الأخضر (x≈5, z≈-210).
			tcam.fov = 45.0
			tcam.position = Vector3(5.0, base_y + 9.0, -190.0)
			tcam.look_at(Vector3(5.0, base_y + 9.0, -215.0), Vector3.UP)
			for i in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var kk = tsv.get_texture().get_image()
			if kk != null:
				kk.save_png("/workspace/shots/egy_kclose.png")
				print("EGYSHOT kclose size=", kk.get_size())
		tcam.projection = Camera3D.PROJECTION_PERSPECTIVE
		tcam.fov = 70.0
		# ٢٨-١٢ (main ٧:٠٢): الكاميرا كانت تحت سطح الشارع (شفت وش الميش من تحت).
		# بناخد أعلى ارتفاع على خط النظر + ٤ م، وبنقف في نص شارع بين بلوكين.
		var cx: float = -26.5
		var cz: float = -52.0
		var gy: float = float(game.height_at(cx, cz))
		for k in 6:
			gy = maxf(gy, float(game.height_at(cx, cz + float(k) * 12.0)))
		gy += 1.8
		tcam.position = Vector3(cx, gy, cz)
		tcam.look_at(Vector3(cx, gy - 2.5, cz + 70.0), Vector3.UP)
		print("EGYSHOT cam pos=", tcam.position, " ground=", float(game.height_at(cx, cz)))
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var gi := tsv.get_texture().get_image()
		if gi != null:
			gi.save_png("/workspace/shots/egy_street.png")
			print("EGYSHOT street=/workspace/shots/egy_street.png size=", gi.get_size())
		tcam.projection = Camera3D.PROJECTION_ORTHOGONAL
		tcam.size = 190.0
		tcam.position = Vector3(0.0, 420.0, 0.0)
		tcam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ti := tsv.get_texture().get_image()
		if ti != null:
			ti.save_png("/workspace/shots/egy_top.png")
			print("EGYSHOT top=/workspace/shots/egy_top.png size=", ti.get_size())
	# 27-12 (main ٦:١٢): قيم أوزان الأرض على ١١ نقطة، ٢ م بين كل نقطة، على خط عمودي
	# على الحد اللي في كادر الأرض (z=−520) — عشان نعرف الحد ده أوزان ولا ميش.
	if OS.get_cmdline_user_args().has("--probe3"):
		var grid3: Array = []
		var st3: float = 7.5
		for _i3 in 2:
			grid3.append([])
		for _k3 in 11:
			var _x3: float = -10.0 + float(_k3) * 2.0
			var _z3: float = -520.0
			var _h3: float = float(game.height_at(_x3, _z3))
			var _hx: float = float(game.height_at(_x3 + st3, _z3)) - float(game.height_at(_x3 - st3, _z3))
			var _hz: float = float(game.height_at(_x3, _z3 + st3)) - float(game.height_at(_x3, _z3 - st3))
			var _sl: float = Vector2(_hx, _hz).length() / (2.0 * st3)
			var _ws: float = smoothstep(2.4, -3.6, _h3)
			var _wr: float = clampf(smoothstep(0.22, 0.50, _sl), 0.0, 1.0)
			var _m3: float = TerrainField.macro(_x3, _z3)
			var _wd: float = smoothstep(0.74, 0.94, _m3) * 0.28
			var _wg: float = maxf(0.0, 1.0 - _ws - _wr - _wd)
			print("WEIGHTS x=", snappedf(_x3, 0.1), " z=", snappedf(_z3, 0.1), " h=", snappedf(_h3, 0.01),
				" sand=", snappedf(_ws, 0.001), " grass=", snappedf(_wg, 0.001), " dirt=", snappedf(_wd, 0.001), " rock=", snappedf(_wr, 0.001))
	var sv := SubViewport.new()
	# ٢٨-١٢ (main ٥:١٠): الرن السوفتوير بقى ١–٢ فريم/ث واللقطة مش بتخلص في ١١٥ ثانية.
	# --fastshot: فيوبورت ٣٢٠ وانتظار أقصر (نفس الكاميرا والزاوية).
	var _fast: bool = OS.get_cmdline_user_args().has("--fastshot")
	sv.size = Vector2i(640, 640)  # ٢٨-١٢: الحكم البصري محتاج ٦٤٠
	sv.world_3d = get_world_3d()
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 560.0
	cam.position = Vector3(0.0, 400.0, 0.0)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	cam.far = 4000.0
	cam.current = true
	sv.add_child(cam)
	for i in (5 if OS.get_cmdline_user_args().has("--fastshot") else 15):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	# 27-12 (main ٥:٣٦): كادر من جوّه المدينة على ارتفاع عين اللاعب — شارع ومباني قريب.
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 72.0
	cam.far = 4000.0
	# ٢٧-١٢ (main ٥:٤٢): الكاميرا الأولى كانت جوّه مبنى. خطوط الشوارع من
	# STREETBASE bbox=(-190,-194.27)→(182,187.90) على شبكة ٨×٧ ⇒ تقاطع الشارع عند x=−4.0.
	var ey: float = float(game.height_at(-4.0, 24.0)) + 1.70
	cam.position = Vector3(-4.0, ey, 24.0)
	cam.look_at(Vector3(-4.0, ey - 0.7, -80.0), Vector3.UP)
	for i in (5 if OS.get_cmdline_user_args().has("--fastshot") else 12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var imgs := sv.get_texture().get_image()
	if imgs != null:
		var ps := "/workspace/shots/map_%d_street.png" % map_variant
		imgs.save_png(ps)
		print("STREETSHOT saved=", ps, " eye_y=", snappedf(ey, 0.01))
	# 27-12 (main ٥:٤٧): أي ميش فوق ٢٠ م في كادر الشارع، ونوع مادته — عشان المستطيلات البيضا.
	if OS.get_cmdline_user_args().has("--probe2"):
		var groups := {}
		var stack2: Array = [self]
		var tot := 0
		while not stack2.is_empty():
			var nd2 = stack2.pop_back()
			if nd2 == null or not is_instance_valid(nd2):
				continue
			for c2 in nd2.get_children():
				stack2.append(c2)
			if not (nd2 is GeometryInstance3D):
				continue
			var gi2 := nd2 as GeometryInstance3D
			if not gi2.visible:
				continue
			var ab2 := AABB()
			if gi2 is MeshInstance3D and (gi2 as MeshInstance3D).mesh != null:
				ab2 = (gi2 as MeshInstance3D).mesh.get_aabb()
			elif gi2 is MultiMeshInstance3D and (gi2 as MultiMeshInstance3D).multimesh != null:
				ab2 = (gi2 as MultiMeshInstance3D).multimesh.get_aabb()
			else:
				continue
			var wab: AABB = gi2.global_transform * ab2
			if wab.end.y < 20.0:
				continue
			var d2 := wab.get_center().distance_to(cam.global_position)
			if d2 > 400.0:
				continue
			var kind := "none"
			var ov := gi2.material_override
			if ov is ShaderMaterial and (ov as ShaderMaterial).shader != null:
				kind = "shader:" + (ov as ShaderMaterial).shader.resource_path.get_file()
			elif ov is StandardMaterial3D:
				kind = "std:" + str((ov as StandardMaterial3D).albedo_color)
			var key := "%s | %s" % [String(nd2.name).split("_")[0], kind]
			groups[key] = int(groups.get(key, 0)) + 1
			tot += 1
		print("PROBE2 above20m=", tot)
		var ks: Array = groups.keys()
		ks.sort()
		for k in ks:
			print("PROBE2 group=", k, " count=", groups[k])
	# 27-12 (main ٥:٤٢): كادر منخفض على حد العشب/الرمل ناحية الساحل (بند ٣).
	# 27-12 (main ٦:٠٩): الحد الفعلي على z≈−520 — الكادر القديم على −٣٠٠ كان كله عشب.
	if OS.get_cmdline_user_args().has("--tris"):
		tris_probe()
	if OS.get_cmdline_user_args().has("--draws"):
		var hcd: float = float(game.height_at(0.0, 0.0))
		cam.position = Vector3(0.0, hcd + 2.0, 40.0)
		cam.look_at(Vector3(0.0, hcd + 2.0, 0.0), Vector3.UP)
		for i in 10:
			await get_tree().process_frame
		var d_on: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		var p_on: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		print("DRAWS shadow_on draws=", d_on, " prims=", p_on)
		var px2: Array = []
		var stX: Array = [self]
		while stX.size() > 0:
			var nnX = stX.pop_back()
			for chX in nnX.get_children():
				if String(chX.name).begins_with("TreeShadowCasters"):
					px2.append(chX)
				stX.append(chX)
		for pX in px2:
			pX.visible = false
		for i in 10:
			await get_tree().process_frame
		print("DRAWS no_proxy draws=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)), " prims=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)), " hidden=", px2.size())
		for pX in px2:
			pX.visible = true
		for i in 4:
			await get_tree().process_frame
		var dl2: Node = null
		var lts := get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false)
		if lts.size() > 0:
			dl2 = lts[0]
		if dl2 != null:
			(dl2 as DirectionalLight3D).shadow_enabled = false
			for i in 10:
				await get_tree().process_frame
			var d_off: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			var p_off: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			print("DRAWS shadow_off draws=", d_off, " prims=", p_off)
			(dl2 as DirectionalLight3D).shadow_enabled = true
		else:
			print("DRAWS no_dirlight")
	if OS.get_cmdline_user_args().has("--brickonly"):
		var bc0 := Vector3(163.0, float(game.height_at(163.0, 152.0)), 152.0)
		cam.position = Vector3(bc0.x - 13.0, bc0.y + 6.0, bc0.z + 15.0)
		cam.look_at(Vector3(bc0.x, bc0.y + 4.0, bc0.z), Vector3.UP)
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ibr := sv.get_texture().get_image()
		if ibr != null:
			ibr.save_png("/workspace/shots/comm_brick_close.png")
			print("BRICKSHOT saved")
	if OS.get_cmdline_user_args().has("--eyelevel"):
		var eye_h: float = float(game.height_at(0.0, 330.0))
		cam.position = Vector3(0.0, eye_h + 1.7, 330.0)
		cam.look_at(Vector3(6.0, eye_h + 8.0, 120.0), Vector3.UP)
		for i in (5 if OS.get_cmdline_user_args().has("--fastshot") else 14):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ie := sv.get_texture().get_image()
		if ie != null:
			ie.save_png("/workspace/shots/eye_level.png")
			print("EYESHOT saved")
	if OS.get_cmdline_user_args().has("--aerial"):
		cam.position = Vector3(60.0, 46.0, 190.0)
		cam.look_at(Vector3(40.0, 4.0, 60.0), Vector3.UP)
		for i in 14:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ia1 := sv.get_texture().get_image()
		if ia1 != null:
			ia1.save_png("/workspace/shots/aerial_map.png")
			print("AERIALSHOT saved")
	if OS.get_cmdline_user_args().has("--topshot"):
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 620.0
		cam.position = Vector3(0.0, 700.0, 0.0)
		cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		cam.far = 4000.0
		for i in 14:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var it0 := sv.get_texture().get_image()
		if it0 != null:
			it0.save_png("/workspace/shots/top_map.png")
			print("TOPSHOT saved")
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.position = Vector3(60.0, 46.0, 190.0)
		cam.look_at(Vector3(40.0, 4.0, 60.0), Vector3.UP)
		for i in 14:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var it1 := sv.get_texture().get_image()
		if it1 != null:
			it1.save_png("/workspace/shots/aerial_map.png")
			print("AERIALSHOT saved")
	if OS.get_cmdline_user_args().has("--lootshot"):
		var lc0 := Vector3(150.0, float(game.height_at(150.0, 152.0)), 152.0)
		cam.position = Vector3(lc0.x + 1.0, lc0.y + 1.75, lc0.z + 4.0)
		cam.look_at(Vector3(150.0, lc0.y + 1.2, 140.0), Vector3.UP)
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var il0 := sv.get_texture().get_image()
		if il0 != null:
			il0.save_png("/workspace/shots/loot_ground.png")
			print("LOOTSHOT saved")
	if OS.get_cmdline_user_args().has("--commshot"):
		var cc := Vector3(150.0, float(game.height_at(150.0, 140.0)), 140.0)
		cam.position = Vector3(cc.x - 52.0, cc.y + 30.0, cc.z + 52.0)
		cam.look_at(Vector3(cc.x, cc.y + 6.0, cc.z), Vector3.UP)
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ic := sv.get_texture().get_image()
		if ic != null:
			ic.save_png("/workspace/shots/comm_wide.png")
			print("COMMSHOT wide saved")
		cam.position = Vector3(cc.x + 2.0, cc.y + 7.0, cc.z + 22.0)
		cam.look_at(Vector3(cc.x, cc.y + 7.0, cc.z), Vector3.UP)
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ic2 := sv.get_texture().get_image()
		if ic2 != null:
			ic2.save_png("/workspace/shots/comm_office_close.png")
			print("COMMSHOT office_close saved")
		var bc := Vector3(163.0, float(game.height_at(163.0, 152.0)), 152.0)
		cam.position = Vector3(bc.x - 9.0, bc.y + 4.0, bc.z + 11.0)
		cam.look_at(Vector3(bc.x, bc.y + 3.0, bc.z), Vector3.UP)
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ic3 := sv.get_texture().get_image()
		if ic3 != null:
			ic3.save_png("/workspace/shots/comm_brick_close.png")
			print("COMMSHOT brick_close saved")
	if OS.get_cmdline_user_args().has("--house"):
		var hc2 := Vector3(-240.0, float(game.height_at(-240.0, 27.0)), 27.0)
		if _interior != null:
			hc2 = _interior.house_center
		cam.position = hc2 + Vector3(11.0, 5.0, 11.0)
		cam.look_at(hc2 + Vector3(0.0, 1.5, 0.0), Vector3.UP)
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var io := sv.get_texture().get_image()
		if io != null:
			io.save_png("/workspace/shots/house_out.png")
			print("HOUSESHOT out saved")
		cam.position = hc2 + Vector3(-2.9, 1.7, 2.5)
		cam.look_at(hc2 + Vector3(1.2, 1.2, -2.4), Vector3.UP)
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ii := sv.get_texture().get_image()
		if ii != null:
			ii.save_png("/workspace/shots/house_in.png")
			print("HOUSESHOT in saved")
	if OS.get_cmdline_user_args().has("--roof2"):
		var cp2 := Vector3(-29.6, 0.0, 29.5)
		cp2.y = float(game.height_at(cp2.x, cp2.z))
		cam.position = Vector3(cp2.x + 34.0, cp2.y + 54.0, cp2.z + 34.0)
		cam.look_at(Vector3(cp2.x, cp2.y + 16.0, cp2.z), Vector3.UP)
		for i in 14:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ir2 := sv.get_texture().get_image()
		if ir2 != null:
			ir2.save_png("/workspace/shots/roof_fixed.png")
			print("ROOF2 saved cam=", snappedf(cam.position.x, 0.1), ",", snappedf(cam.position.y, 0.1), ",", snappedf(cam.position.z, 0.1))
	if OS.get_cmdline_user_args().has("--roofshot"):
		var best_y := -1e9
		var best_c := Vector3.ZERO
		var st8: Array = [self]
		while st8.size() > 0:
			var nn8 = st8.pop_back()
			for ch8 in nn8.get_children():
				if ch8 is MeshInstance3D and String(ch8.name).begins_with("CityChunk"):
					var m8 := (ch8 as MeshInstance3D).mesh
					if m8 != null:
						var ab: AABB = m8.get_aabb()
						if ab.position.y + ab.size.y > best_y:
							best_y = ab.position.y + ab.size.y
							best_c = ab.get_center()
				st8.append(ch8)
		print("ROOFSHOT top_y=", snappedf(best_y, 0.1), " center=", snappedf(best_c.x, 0.1), ",", snappedf(best_c.z, 0.1))
		cam.position = Vector3(best_c.x + 34.0, best_y + 30.0, best_c.z + 34.0)
		cam.look_at(Vector3(best_c.x, best_y - 4.0, best_c.z), Vector3.UP)
		for i in 14:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var ir := sv.get_texture().get_image()
		if ir != null:
			ir.save_png("/workspace/shots/roof_45.png")
			print("ROOFSHOT saved")
		var dl: Node = null
		var st9: Array = [self]
		while st9.size() > 0 and dl == null:
			var nn9 = st9.pop_back()
			for ch9 in nn9.get_children():
				if ch9 is DirectionalLight3D:
					dl = ch9
					break
				st9.append(ch9)
		if dl != null:
			for i in 10:
				await get_tree().process_frame
			var d_on: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			var p_on: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			(dl as DirectionalLight3D).shadow_enabled = false
			for i in 10:
				await get_tree().process_frame
			var d_off: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			var p_off: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			print("ROOFSHOT shadow_on draws=", d_on, " prims=", p_on, " shadow_off draws=", d_off, " prims=", p_off)
			(dl as DirectionalLight3D).shadow_enabled = true
	if OS.get_cmdline_user_args().has("--treeshadow"):
		var tgt2: Node3D = null
		var st6: Array = [self]
		while st6.size() > 0 and tgt2 == null:
			var nn6 = st6.pop_back()
			for ch6 in nn6.get_children():
				if ch6 is GeometryInstance3D and String(ch6.name).contains("quiver_tree"):
					tgt2 = ch6 as Node3D
					break
				st6.append(ch6)
		if tgt2 != null:
			var tp2: Vector3 = tgt2.global_position
			cam.position = tp2 + Vector3(16.0, 2.0, 16.0)
			cam.look_at(tp2 + Vector3(0.0, 3.0, 0.0), Vector3.UP)
			for i in 12:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var ia := sv.get_texture().get_image()
			if ia != null:
				ia.save_png("/workspace/shots/tshadow_on.png")
				print("TREESHOT on saved pos=", snappedf(tp2.x, 0.1), ",", snappedf(tp2.z, 0.1))
			var pxs: Array = []
			var st7: Array = [self]
			while st7.size() > 0:
				var nn7 = st7.pop_back()
				for ch7 in nn7.get_children():
					if String(ch7.name).begins_with("TreeShadowCasters"):
						pxs.append(ch7)
					st7.append(ch7)
			for p7 in pxs:
				p7.visible = false
			print("TREESHOT hidden=", pxs.size())
			for i in 10:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var ib := sv.get_texture().get_image()
			if ib != null:
				ib.save_png("/workspace/shots/tshadow_off.png")
				print("TREESHOT off saved")
			for p7 in pxs:
				p7.visible = true
	if OS.get_cmdline_user_args().has("--perf"):
		var hc: float = float(game.height_at(0.0, 0.0))
		var spots := [["near", Vector3(0.0, hc + 2.0, 40.0), Vector3(0.0, hc + 2.0, 0.0)],
			["far", Vector3(0.0, hc + 2.0, 400.0), Vector3(0.0, hc + 2.0, 0.0)]]
		for sp in spots:
			cam.position = sp[1]
			cam.look_at(sp[2], Vector3.UP)
			for i in 14:
				await get_tree().process_frame
			var pr: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			var dc: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			print("PERF spot=", sp[0], " prims=", pr, " draws=", dc)
		cam.position = spots[0][1]
		cam.look_at(spots[0][2], Vector3.UP)
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var imgw := sv.get_texture().get_image()
		if imgw != null:
			imgw.save_png("/workspace/shots/perf_proxy.png")
			print("PERFSHOT saved=/workspace/shots/perf_proxy.png")
		var prox: Array = []
		var st5: Array = [self]
		while st5.size() > 0:
			var nn5 = st5.pop_back()
			for ch5 in nn5.get_children():
				if String(ch5.name).begins_with("TreeShadowCasters"):
					prox.append(ch5)
				st5.append(ch5)
		for p5 in prox:
			p5.visible = false
		print("PERF hidden_proxies=", prox.size())
		cam.position = spots[0][1]
		cam.look_at(spots[0][2], Vector3.UP)
		for i in 14:
			await get_tree().process_frame
		var pr2: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		var dc2: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		print("PERF spot=near_noproxy prims=", pr2, " draws=", dc2)
		await RenderingServer.frame_post_draw
		var imgp := sv.get_texture().get_image()
		if imgp != null:
			imgp.save_png("/workspace/shots/perf_noproxy.png")
			print("PERFSHOT saved=/workspace/shots/perf_noproxy.png")
		for p5 in prox:
			p5.visible = true
	if OS.get_cmdline_user_args().has("--lodshot"):
		var tgt: Node3D = null
		var stack4: Array = [self]
		while stack4.size() > 0 and tgt == null:
			var nn2 = stack4.pop_back()
			for ch in nn2.get_children():
				if ch is GeometryInstance3D and String(ch.name).contains("quiver_tree"):
					tgt = ch as Node3D
					break
				stack4.append(ch)
		if tgt != null:
			var tp: Vector3 = tgt.global_position
			cam.position = tp + Vector3(9.0, 2.5, 9.0)
			cam.look_at(tp + Vector3(0.0, 4.0, 0.0), Vector3.UP)
			for i in 12:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var imgt := sv.get_texture().get_image()
			if imgt != null:
				imgt.save_png("/workspace/shots/lod_tree.png")
				print("LODSHOT tree=", tgt.name, " pos=", snappedf(tp.x, 0.1), ",", snappedf(tp.y, 0.1), ",", snappedf(tp.z, 0.1))
		else:
			print("LODSHOT tree=NONE")
	var gy: float = float(game.height_at(0.0, -520.0)) + 1.70
	cam.position = Vector3(0.0, gy, -520.0)
	cam.look_at(Vector3(-40.0, gy - 0.4, -760.0), Vector3.UP)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var imgg := sv.get_texture().get_image()
	if imgg != null:
		var pg := "/workspace/shots/map_%d_ground.png" % map_variant
		imgg.save_png(pg)
		print("GROUNDSHOT saved=", pg, " eye_y=", snappedf(gy, 0.01))
	if OS.get_cmdline_user_args().has("--lodprobe"):
		var gm: Array = []
		for nd in get_children():
			if nd is MeshInstance3D and nd.material_override != null and nd.material_override == mats.get("ground"):
				gm.append(nd)
		var near_list: Array = []
		var far_list: Array = []
		for nd in gm:
			if is_equal_approx(nd.visibility_range_end, 130.0):
				near_list.append(nd)
			elif is_equal_approx(nd.visibility_range_begin, 130.0):
				far_list.append(nd)
		print("LODPROBE ground_meshes=", gm.size(), " near=", near_list.size(), " far=", far_list.size())
		for nd in near_list:
			nd.visible = false
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img_n := sv.get_texture().get_image()
		if img_n != null:
			img_n.save_png("/workspace/shots/map_%d_ground_nearoff.png" % map_variant)
			print("LODSHOT near_off path=/workspace/shots/map_%d_ground_nearoff.png" % map_variant)
		for nd in near_list:
			nd.visible = true
		for nd in far_list:
			nd.visible = false
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img_f := sv.get_texture().get_image()
		if img_f != null:
			img_f.save_png("/workspace/shots/map_%d_ground_faroff.png" % map_variant)
			print("LODSHOT far_off path=/workspace/shots/map_%d_ground_faroff.png" % map_variant)
		for nd in far_list:
			nd.visible = true
	if OS.get_cmdline_user_args().has("--fpsprobe"):
		var grass: Array = []
		var stack2: Array = [self]
		while stack2.size() > 0:
			var nn = stack2.pop_back()
			for ch in nn.get_children():
				if ch is GeometryInstance3D and String(ch.name).begins_with("grass_mm0"):
					grass.append(ch)
				stack2.append(ch)
		print("FPSPROBE grass_nodes=", grass.size())
		for rng in [80, 150, 250, 400, -1]:
			for gnd in grass:
				gnd.visibility_range_end = (0.0 if rng < 0 else float(rng))
				gnd.visible = (rng >= 0)
			for i in 30:
				await get_tree().process_frame
			var t0 := Time.get_ticks_msec()
			var frames := 0
			while Time.get_ticks_msec() - t0 < 2500:
				await get_tree().process_frame
				frames += 1
			var el := float(Time.get_ticks_msec() - t0) / 1000.0
			print("FPSRANGE end=", rng, " fps=", snappedf(float(frames) / el, 0.1), " frames=", frames, " secs=", snappedf(el, 0.01))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 560.0
	cam.position = Vector3(0.0, 400.0, 0.0)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	cam.far = 4000.0
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	if img != null:
		var path := "/workspace/shots/map_%d.png" % map_variant
		img.save_png(path)
		print("MAPSHOT saved=", path, " size=", img.get_size(), " variant=", map_variant,
			" buildings=", building_spots.size())
	# 27-12 (main ٢:٠٦): لقطة قريبة ١٥٠ م فوق مركز البلد — الشوارع والمباني فرد فرد.
	cam.size = 260.0
	cam.position = Vector3(0.0, 150.0, 0.0)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img2 := sv.get_texture().get_image()
	if img2 != null:
		var path2 := "/workspace/shots/map_%d_150.png" % map_variant
		img2.save_png(path2)
		print("MAPSHOT150 saved=", path2, " size=", img2.get_size(), " variant=", map_variant)
	# 27-12 (main ٢:٥٤): لقطة ٦٠ م فوق حي صغير — عشان أجزاء المبنى (مدخل/مظلة/سلالم/
	# بارابيت) تبان بالبكسل. الأرقام في BUILDING_PARTS.
	cam.size = 90.0
	cam.position = Vector3(0.0, 60.0, 0.0)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img3 := sv.get_texture().get_image()
	if img3 != null:
		var path3 := "/workspace/shots/map_%d_60.png" % map_variant
		img3.save_png(path3)
		print("MAPSHOT60 saved=", path3, " size=", img3.get_size(), " variant=", map_variant)
	# 27-12 (main ٤:٤٧): كادر واسع يوضّح تضاريس الـDEM + كادر أفقي ناحية أعلى قمة.
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2200.0
	cam.position = Vector3(0.0, 900.0, 0.0)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var imgw := sv.get_texture().get_image()
	if imgw != null:
		var pw := "/workspace/shots/map_%d_wide.png" % map_variant
		imgw.save_png(pw)
		print("WIDESHOT saved=", pw, " size=", imgw.get_size())
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 60.0
	cam.far = 40000.0   # الجبال البعيد على ٨٫٧ كم — لازم تبقى داخل مدى الرؤية
	# 27-12 (main ٥:١٤): قمة جبل الأقرع في الـDEM عند (x=-757, z=+8740) — أي في
	# اتجاه +Z. الكاميرا القديمة كانت بتبص على −Z (ظهرها للجبل) فاللي كان بيبان
	# تل منخفض مش القمة. بنقف جنوب المدينة وبنبص على القمة نفسها.
	cam.position = Vector3(-100.0, 70.0, -470.0)
	cam.look_at(Vector3(-757.0, 1100.0, 8740.0), Vector3.UP)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var imgh := sv.get_texture().get_image()
	if imgh != null:
		var ph := "/workspace/shots/map_%d_horizon.png" % map_variant
		imgh.save_png(ph)
		print("HORIZONSHOT saved=", ph, " size=", imgh.get_size())
	# 27-12 (main ٥:١٤): تشخيص — أي نود بيقع في الشريط السفلي من الكادر؟ (مرة واحدة، مش كل فريم)
	if OS.get_cmdline_user_args().has("--probe"):
		var rows := []
		var stack: Array = [self]
		while not stack.is_empty():
			var nd = stack.pop_back()
			if nd == null or not is_instance_valid(nd):
				continue
			for c in nd.get_children():
				stack.append(c)
			if not (nd is GeometryInstance3D):
				continue
			var gi := nd as GeometryInstance3D
			if not gi.visible:
				continue
			var ab := AABB()
			if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
				ab = (gi as MeshInstance3D).mesh.get_aabb()
			elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
				ab = (gi as MultiMeshInstance3D).multimesh.get_aabb()
			else:
				continue
			var c3 := gi.global_transform * ab.get_center()
			var d := c3.distance_to(cam.global_position)
			if d > 4000.0:
				continue
			var sp := cam.unproject_position(c3)
			if sp.y < 430.0 or sp.y > 900.0 or sp.x < -200.0 or sp.x > 840.0:
				continue
			rows.append([d, sp.y, sp.x, String(nd.name), c3])
		rows.sort_custom(func(a, b): return a[0] < b[0])
		for r in rows.slice(0, 16):
			print("PROBE dist=%.0f y=%.0f x=%.0f node=%s pos=%s" % [r[0], r[1], r[2], r[3], str(r[4])])
		print("PROBE total=", rows.size())
	# 27-12 (main ٠٤:٢٠): لقطتين للبحيرة — من فوق ١٢٠ م (شكل الحافة) ومنخفضة
	# بزاوية من الشاطئ (الانعكاس والشاطئ). الأرقام: LAKE_MESH.
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 120.0
	cam.position = Vector3(LAKE_CENTER.x, 90.0, LAKE_CENTER.z)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img4 := sv.get_texture().get_image()
	if img4 != null:
		var path4 := "/workspace/shots/map_%d_lake.png" % map_variant
		img4.save_png(path4)
		print("LAKESHOT saved=", path4, " size=", img4.get_size(), " variant=", map_variant)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 62.0
	cam.far = 4000.0
	# من جوّه الماء عند الشاطئ الشمالي، باصص عبر البحيرة — كده الانعكاس والشاطئ
	# بيبانوا من غير ما مبنى يسدّ الكادر.
	cam.position = Vector3(LAKE_CENTER.x + 2.0, 2.6, LAKE_CENTER.z - LAKE_R * 0.88)
	cam.look_at(Vector3(LAKE_CENTER.x - 3.0, 0.2, LAKE_CENTER.z + LAKE_R * 0.55), Vector3.UP)
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img5 := sv.get_texture().get_image()
	if img5 != null:
		var path5 := "/workspace/shots/map_%d_lake_low.png" % map_variant
		img5.save_png(path5)
		print("LAKESHOT_LOW saved=", path5, " size=", img5.get_size(), " variant=", map_variant)
	sv.queue_free()
	if we != null and we.environment != null:
		we.environment.fog_enabled = fog_was
