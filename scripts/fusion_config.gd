extends RefCounted
# ٢٤-١٢: بيانات تطبيق فوتون (Fusion 3 Core) — من لوحة فوتون، تطبيق «Awlamy Zone».
# الـApp ID مش سِر (بيتحط في العميل عادي)، بس الباسورد والحساب في الخزنة.
const APP_ID := "6810d33f-a88e-4de3-827e-6c06eda60256"
const REGION := "eu"          # أقرب منطقة لأوروبا/مصر — تتغيّر لو اللاعبين في مكان تاني
static func max_players() -> int:
	var f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if f == null:
		return 100
	var d = JSON.parse_string(f.get_as_text())
	return int(d.get("players_cap", 100)) if d is Dictionary else 100
const ROOM := "awlamy-zone"


# ٢٤-١٢ (قرار مهند): بنسيب دعم armeabi-v7a زي ما هو — منزلش دعم أي جهاز كان شغال.
# فوتون بيشتغل على arm64 بس (الحزمة مفيهاش مكتبة armv7).
# على armv7: اللعبة تشتغل بالبوتات، واللعب الجماعي يتقال إنه محتاج جهاز أحدث.
static func supported() -> bool:
	var a := String(Engine.get_architecture_name()).to_lower()
	if a == "arm64" or a == "x86_64" or a == "x86_64_64":
		return true
	# arm32 / armv7 / armeabi-v7a
	return false


static func unsupported_notice() -> String:
	return "يتطلب اللعب الجماعي جهازاً أحدث (٦٤ بت). ويمكنك اللعب مع البوتات على هذا الجهاز."
