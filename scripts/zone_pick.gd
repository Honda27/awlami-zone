extends RefCounted
# ملاحظة: مفيش class_name — نسخة Godot دي مبتسجّلش الأصناف عالميًا (import مكسور)،
# فبنتعامل معاها بـ const ZP = preload("res://scripts/zone_pick.gd") في كل ملف بيستخدمها.

# ============================================================================
# ٢٤-١٢ — بندان ١٤ و٣٥: اختيار الخريطة ومنطقة الهبوط من اللوبي.
# الحالة هنا عشان اللوبي واللعبة يقرأوا نفس الحاجة من غير autoload جديد.
# ============================================================================

# أسماء المواقع الستة بالعربي — نفس الأسماء اللي بتيجي من خريطة الزون
const SITES := [
	"الفناء",
	"خان التجار",
	"الإسطبل",
	"البئر",
	"البوابة المقبوبة",
	"السطح",
]

# الخريطة الحالية (من zone_maps.MAPS)
static var map_key: String = "desert"
static var map_ar: String = "الصحراء"

# الموقع المختار — الافتراضي «الفناء» (index ٠)
static var chosen: int = 0


static func site_name(i: int) -> String:
	if i < 0 or i >= SITES.size():
		return SITES[0]
	return SITES[i]


static func chosen_name() -> String:
	return site_name(chosen)


# ٢٤-١٢ — menu.gd بينادي ZP.ensure_loaded() وZP.save()؛ الدالتين دول كانوا ناقصين
# فالـscript مايترجمش. الحفظ في user:// عشان الاختيار يفضل بعد قفل اللعبة.
const SAVE_PATH := "user://zone_pick.cfg"


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("zone", "chosen", chosen)
	cf.set_value("zone", "map_key", map_key)
	var err: int = cf.save(SAVE_PATH)
	if err == OK:
		print("ZONEPICK saved chosen=", chosen, " name=", chosen_name(), " map=", map_key)
	else:
		print("ZONEPICK save_failed err=", err, " path=", SAVE_PATH)


static func ensure_loaded() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		chosen = clampi(int(cf.get_value("zone", "chosen", chosen)), 0, SITES.size() - 1)
		map_key = String(cf.get_value("zone", "map_key", map_key))
	print("ZONEPICK loaded chosen=", chosen, " name=", chosen_name(), " map=", map_key, " sites=", SITES.size())
