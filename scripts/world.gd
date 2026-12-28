extends Node3D
const DiagLog = preload("res://scripts/diag_log.gd")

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
const InteriorMod = preload("res://scripts/world/interior.gd")
const HALF = 1035.0

func _init() -> void:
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
	_interior = InteriorMod.new(self)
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
# 28-12 (خطأ vc291): build.gd بيسند H._interior لكن world.gd مكانش معرّفها خالص،
# فجودوت بيرمي «Invalid assignment of property _interior on Node3D (world.gd)».
# الحل الجذري: تعريف صريح غير مقيّد (Variant) زي باقي الوحدات (_city/_roads/_loot)
# + إنشاؤها في نفس مكان إنشاء باقي الوحدات. مش تحايل ومش نوع مخصوص لوحدة واحدة.
var _interior = null  # وحدة interior (scripts/world/interior.gd)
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
	"mutant": "res://models/guns_polyy/full/modern_tactical_carbine.glb",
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
	"ammo_40mm", "ammo_60mm", "ammo_arrow", "ammo_flare", "ammo_4570"]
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
	# 27-12 (main): تشخيص — ?map=N في رابط الويب يختار الـvariant. للتشخيص بس.
	var _mv := DiagLog.query_param("map")
	if _mv != "":
		map_variant = int(_mv) % MAP_COUNT
		TerrainField.set_variant(map_variant)
		return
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
func _process(delta) -> void:
	_survive_tick()
	_tick.tick(delta)

# ---------- الخامات ----------

# ---------- الأرض ----------

# أوزان خلط الأرض لكل رأس — الشيدر بيستخدمها مباشرة (مفيش حساب لكل بكسل)
# ===== البحيرة المصمّمة (بند ١٤٣) — حوض واحد محفور في التضاريس =====
# الموقع اتقاس: أدنى بقعة أرض مسطّحة ≥٨٠ م من نقطة الهبوط (مسح ٤٠×٤٠ نقطة).
const LAKE_CENTER := Vector3(-104.6, 0.0, 18.5)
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
const BORDER_R := 220.0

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
# 28-12 (main): صحرا — النجيل المخفّض (كان ١٠٠٠٠ وبيغطي الكادر أخضر)
const NEAR_GRASS_COUNT := 800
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


const LOOT_CRATE_SIZE := Vector3(0.55, 0.40, 0.40)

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
		if not groups.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = [st, mi.material_override, 0]
		var st2: SurfaceTool = groups[key][0]
		var xf: Transform3D = mi.transform
		for si in mi.mesh.get_surface_count():
			st2.append_from(mi.mesh, si, xf)
		groups[key][1] = mi.material_override
		groups[key][2] = int(groups[key][2]) + 1
		victims.append(mi)
	var made := 0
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
	print("WORLD_MERGE groups=", made, " merged_nodes=", victims.size())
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
	print("DRAWCALL frame=", Engine.get_frames_drawn(), " fps=", snappedf(Engine.get_frames_per_second(), 0.1))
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


func map_shot() -> void:
	# 26-12 (main ١٠:٢٤): التصوير من SubViewport مستقل بعالم مشترك — كاميرا اللاعب
	# بترجع current كل فريم فيزياء فبتغلب أي كاميرا في نفس الـviewport.
	if not OS.get_cmdline_user_args().has("--mapshot"):
		return
	for i in 20:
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
	sv.size = Vector2i(640, 640)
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
	for i in 15:
		await get_tree().process_frame
	await _drawn_frame()
	# 27-12 (main ٥:٣٦): كادر من جوّه المدينة على ارتفاع عين اللاعب — شارع ومباني قريب.
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 72.0
	cam.far = 4000.0
	# ٢٧-١٢ (main ٥:٤٢): الكاميرا الأولى كانت جوّه مبنى. خطوط الشوارع من
	# STREETBASE bbox=(-190,-194.27)→(182,187.90) على شبكة ٨×٧ ⇒ تقاطع الشارع عند x=−4.0.
	var ey: float = float(game.height_at(-4.0, 24.0)) + 1.70
	cam.position = Vector3(-4.0, ey, 24.0)
	cam.look_at(Vector3(-4.0, ey - 0.7, -80.0), Vector3.UP)
	for i in 12:
		await get_tree().process_frame
	await _drawn_frame()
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
	var gy: float = float(game.height_at(0.0, -520.0)) + 1.70
	cam.position = Vector3(0.0, gy, -520.0)
	cam.look_at(Vector3(-40.0, gy - 0.4, -760.0), Vector3.UP)
	for i in 12:
		await get_tree().process_frame
	await _drawn_frame()
	var imgg := sv.get_texture().get_image()
	if imgg != null:
		var pg := "/workspace/shots/map_%d_ground.png" % map_variant
		imgg.save_png(pg)
		print("GROUNDSHOT saved=", pg, " eye_y=", snappedf(gy, 0.01))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 560.0
	cam.position = Vector3(0.0, 400.0, 0.0)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	cam.far = 4000.0
	for i in 8:
		await get_tree().process_frame
	await _drawn_frame()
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
	await _drawn_frame()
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
	await _drawn_frame()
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
	await _drawn_frame()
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
	await _drawn_frame()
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
	await _drawn_frame()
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
	await _drawn_frame()
	var img5 := sv.get_texture().get_image()
	if img5 != null:
		var path5 := "/workspace/shots/map_%d_lake_low.png" % map_variant
		img5.save_png(path5)
		print("LAKESHOT_LOW saved=", path5, " size=", img5.get_size(), " variant=", map_variant)
	sv.queue_free()
	if we != null and we.environment != null:
		we.environment.fog_enabled = fog_was


# 28-12: فريم مرسوم فعليًا لو فيه شاشة، وفريم عادي في الـheadless.
# من غيرها أي await على frame_post_draw بيقف للأبد في الـheadless (مفيش رسم = مفيش إشارة)
# والتحميل كله بيتجمّد عند ٣-٤٪ معالج — السبلاش ما بيتشالش واللعبة ما بتوصلش للمباراة.
func _drawn_frame() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
