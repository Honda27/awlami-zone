extends RefCounted
# وحدة التحديث كل فريم — منقولة من world.gd (تفكيك 26-12).
const NatureMod = preload("res://scripts/world/nature.gd")
const GrassMod = preload("res://scripts/world/grass.gd")
const MaterialsMod = preload("res://scripts/world/materials.gd")
const SceneryMod = preload("res://scripts/world/scenery.gd")
const ZonemapMod = preload("res://scripts/world/zonemap.gd")
const TerrainMod = preload("res://scripts/world/terrain.gd")
const WaterMod = preload("res://scripts/world/water.gd")
const LootMod = preload("res://scripts/world/loot.gd")
const RoadsMod = preload("res://scripts/world/roads.gd")
const CityMod = preload("res://scripts/world/city.gd")
var H = null


func _init(host) -> void:
	H = host


func tick(delta):
	H._zonemap.fix_player_mats()
	var _t0 := Time.get_ticks_usec()
	H._t += delta
	var _l0 := Time.get_ticks_usec()
	H._loot.tick_loot()
	H.perf_loot_us += Time.get_ticks_usec() - _l0
	H._nature.update_near_trees()
	H._zonemap.place_map_once()
	var _gb := 1000
	if OS.get_cmdline_user_args().has("--grassfast"):
		_gb = 600000
	H._grass.grass_step(_gb)
	H.perf_us += Time.get_ticks_usec() - _t0
	# ٢٨-١٢ (living world): نبضة طبقة الحياة — بتتنفّذ بس لو الخطوة اتبنت بالعلم --lw.
	# ٢-١-٢٧ (main ٤:٢٠): الـdefault بـnull **مش** بيمنع الخطأ — في المحرك الشرط `p_default != Variant()`
	# وnull يساوي Variant()، فالفرع اللي بيرمي ERR_FAIL_V_MSG هو اللي بيشتغل (object.cpp:1049-1055).
	# النتيجة: سطر على stderr كل تيك — ١٥٢ مرة في u17 على الجهاز و٢٨ في رن البيت #149.
	# الحارس has_meta بيقفل الطباعة من غير ما يغيّر السلوك.
	var _lw = H.get_meta("lw") if H.has_meta("lw") else null
	if _lw != null:
		_lw.tick(delta)
	H.perf_frames += 1
