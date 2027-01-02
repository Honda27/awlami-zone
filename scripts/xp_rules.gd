extends RefCounted
# ٢٩-١٢ (main ١١:٢٤): مصدر واحد لأرقام الخبرة والمستوى.
# قبل كده: main.gd بيقرا zone_season.json (المستوى ١ = ١٢٠ XP)، واللوبي بيقرا
# zone_modes.json.progression (٥٠٠) — نفس المستوى برقمين، واللاعب بيشوف الاتنين.
# من دلوقتي: أي حد عايز رقم XP أو سقف المستوى بيقرا من هنا. مفيش قراءة مباشرة
# لـzone_modes.progression في أي ملف تاني.
const SEASON_PATH := "res://data/zone_season.json"
const FALLBACK_NEED := 120
const FALLBACK_MAX_LEVEL := 100

static var _cache: Dictionary = {}


static func cfg() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	if FileAccess.file_exists(SEASON_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SEASON_PATH))
		if typeof(d) == TYPE_DICTIONARY:
			_cache = d
	return _cache


static func source() -> String:
	return SEASON_PATH


static func max_level() -> int:
	return maxi(1, int(cfg().get("max_level", FALLBACK_MAX_LEVEL)))


static func need(level_now: int) -> int:
	var arr: Array = cfg().get("xp_per_level", [])
	if arr.is_empty():
		return FALLBACK_NEED
	return maxi(1, int(arr[clampi(level_now - 1, 0, arr.size() - 1)]))
