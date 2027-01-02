extends Node
# 22-12: إعدادات حقيقية — بتتحفظ على الجهاز وبتتطبق على اللعبة فورًا

const PATH := "user://settings.cfg"
const QUALITY_NAMES := ["منخفضة", "متوسطة", "عالية"]

var quality := 2
# ٢٩-١٢ (main): حرس — apply_all هي المالك الوحيد لمسافة الظل، و`applied` بيقول اتشغلت ولا لأ.
var applied := false
var volume := 80
var sense := 1.0
var touch_scale := 1.0
# ===== بند ٦ + ٤ (قايمة هوندا): اختيارات حقيقية بتتحفظ وبتظهر في اللعب =====
# كل قايمة ليها مصدر واحد للحقيقة هنا، والواجهة بتقرا منه واللعب بيقرا منه.
var map_id := "masaken_el_salam"
var weapon_id := "m416"
var weapon_skin := "default"
var plane_skin := "mint"
var chute_skin := "default"
var character_id := "Male_Adult_01"
# 28-12: مسار موديل اللاعب المختار من الاستوديو (فاضي = الافتراضي في main.gd)
var character_path := ""
# 23-12 (بند ٢٥): وضع اللعب — سولو/دوز/سكواد، بيتحفظ وبيتطبّق على عدد البوتات
var mode := "solo"

const MAPS := ["masaken_el_salam"]
const WEAPONS := ["m416", "akm", "scarl", "g36c", "qbz95", "ace32", "beryl", "mutant"]
const WEAPON_SKINS := ["default"]
const PLANE_SKINS := ["mint"]
const CHUTE_SKINS := ["default"]
const CHARACTERS := ["Male_Adult_01", "Male_Adult_02", "Male_Adult_03", "Male_Adult_04", "Male_Adult_05", "Male_Adult_06",
	"Female_Adult_01", "Female_Adult_02", "Female_Adult_03", "Female_Adult_04", "Female_Adult_05", "Female_Adult_06"]


func _ready() -> void:
	load_cfg()


func load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		print("SETTINGS no_file defaults quality=", quality, " volume=", volume, " sense=", sense, " touch=", touch_scale)
		return
	quality = int(c.get_value("game", "quality", quality))
	volume = int(c.get_value("game", "volume", volume))
	sense = float(c.get_value("game", "sense", sense))
	touch_scale = float(c.get_value("game", "touch_scale", touch_scale))
	map_id = str(c.get_value("game", "map_id", map_id))
	weapon_id = str(c.get_value("game", "weapon_id", weapon_id))
	weapon_skin = str(c.get_value("game", "weapon_skin", weapon_skin))
	plane_skin = str(c.get_value("game", "plane_skin", plane_skin))
	chute_skin = str(c.get_value("game", "chute_skin", chute_skin))
	character_id = str(c.get_value("game", "character_id", character_id))
	character_path = str(c.get_value("game", "character_path", character_path))
	mode = str(c.get_value("game", "mode", mode))
	print("SETTINGS loaded quality=", quality, " volume=", volume, " sense=", sense, " touch=", touch_scale)


func save_cfg() -> void:
	var c := ConfigFile.new()
	c.set_value("game", "quality", quality)
	c.set_value("game", "volume", volume)
	c.set_value("game", "sense", sense)
	c.set_value("game", "touch_scale", touch_scale)
	c.set_value("game", "map_id", map_id)
	c.set_value("game", "weapon_id", weapon_id)
	c.set_value("game", "weapon_skin", weapon_skin)
	c.set_value("game", "plane_skin", plane_skin)
	c.set_value("game", "chute_skin", chute_skin)
	c.set_value("game", "character_id", character_id)
	c.set_value("game", "character_path", character_path)
	c.set_value("game", "mode", mode)
	c.save(PATH)
	print("SETTINGS saved quality=", quality, " volume=", volume, " sense=", sense, " touch=", touch_scale)


func apply_all(tree: SceneTree) -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, volume <= 0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, float(volume) / 100.0)))
	var lights := tree.get_nodes_in_group("sun")
	for l in lights:
		if l is DirectionalLight3D:
			l.shadow_enabled = quality > 0
			l.directional_shadow_max_distance = [40.0, 90.0, 160.0][clampi(quality, 0, 2)]
	applied = true
	print("SETTINGS applied volume_db=", snappedf(AudioServer.get_bus_volume_db(bus), 0.1), " suns=", lights.size(), " shadow_on=", quality > 0)


# ٢٩-١٢ (main): مصدر واحد لمسافة الظل — المشهد يقرا من هنا، مفيش أرقام ظل في سكربتات المشهد.
func shadow_distance() -> float:
	return [40.0, 90.0, 160.0][clampi(quality, 0, 2)]


func quality_name() -> String:
	return QUALITY_NAMES[clampi(quality, 0, 2)]
