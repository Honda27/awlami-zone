extends Control
# ═══════════════════════════════════════════════════════════════════════════
# ٢٩-١٢ (main ١٢:١٥): UNUSED — ملف مجهول، مش موصول بأي مشهد.
#   صفر مراجع في الشجرة (grep lobby_design = 0) · كان مش بيتحلل من aecd134
#   لحد ٢٩-١٢ ١١:٣٠ (٣ أخطاء parse) · اللوبي الشغال هو lobby_flat.gd
#   (main.gd:2401 DEFAULT_LOBBY src=lobby_flat).
#   اتصالح تحليله بس عشان يبقى مقروء، ومش بديل عن lobby_flat.
#   بيقرا نفس تلات ملفات (zone_modes · zone_challenges · zone_season) + skins.json
#   ⇒ أي تعديل فيهم لازم يتحقق في الاتنين.
#   متتمسحش. لو السكنات دخلت اللوبي، تتاخد قراءة skins.json لـlobby_flat.
# ═══════════════════════════════════════════════════════════════════════════

# 28-12 (مهند): مفيش رقم لاتيني في أي جملة عربية — نفس قاعدة hud.ar_digits.
const AR_DIGITS := "٠١٢٣٤٥٦٧٨٩"
# ٢٩-١٢ (main ١١:٢٤): رقم الخبرة وسقف المستوى من مصدر واحد — scripts/xp_rules.gd.
const XPRules = preload("res://scripts/xp_rules.gd")


# ٢٩-١٢ (main ١١:٣٠): الملف كان بيستخدم _ar_num ومش معرّفة فيه — الملف مكانش بيتحلل أصلًا.
func _ar_num(n: int) -> String:
	return _ar(str(n))


func _ar(src: String) -> String:
	var out := ""
	for ch in src:
		var c := ch.unicode_at(0)
		if c >= 48 and c <= 57:
			out += AR_DIGITS[c - 48]
		else:
			out += ch
	return out

# 27-12: لوبي بتصميم مرجعي (PUBG · CoD · Fortnite) — هوية أسود وذهبي، الجندي في النص كبير،
# وكل زرار بيفتح شاشته الحقيقية. مفيش عنصر فاضي.

signal play_offline
signal play_online(ip: String)

const SAVE := "user://profile.cfg"
# ٢٩-١٢: XP كان {"kills":10,"matches":25,"wins":100} — وzone_modes.rank_points بيقول ١٢ · ٦٠.
static func _xp_points() -> Dictionary:
	var out := {"kills": 12, "matches": 25, "wins": 60}
	if FileAccess.file_exists("res://data/zone_modes.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_modes.json"))
		if typeof(d) == TYPE_DICTIONARY and d.has("rank_points"):
			var rp: Dictionary = d["rank_points"]
			out["kills"] = int(rp.get("per_kill", out["kills"]))
			out["wins"] = int(rp.get("win", out["wins"]))
			out["top10"] = int(rp.get("top10", 25))
	return out
# ٢٩-١٢: DAILY/WEEKLY كانوا مكتوبين بالإيد — بقوا من data/zone_challenges.json.
# وSKINS (الأسماء والألوان والأسعار) بقت من data/skins.json.
const CHAL_PATH := "res://data/zone_challenges.json"
const SKINS_PATH := "res://data/skins.json"


func _chal() -> Dictionary:
	if not FileAccess.file_exists(CHAL_PATH):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(CHAL_PATH))
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _daily_rows() -> Array:
	var out := []
	var d := _chal()
	if not d.has("daily"):
		return out
	var coins := int(d["daily"].get("coins", 0))
	for it in d["daily"].get("pool", []):
		out.append([str(it.get("metric", "")), str(it.get("text", "")), int(it.get("target", 0)), coins])
	return out


func _weekly_rows() -> Array:
	var out := []
	var d := _chal()
	if not d.has("weekly"):
		return out
	var coins := int(d["weekly"].get("coins_per", 0))
	for it in d["weekly"].get("pool", []):
		out.append([str(it.get("metric", "")), str(it.get("text", "")), int(it.get("target", 0)), coins])
	return out


static func _skins() -> Array:
	var out := []
	if not FileAccess.file_exists(SKINS_PATH):
		return out
	var d = JSON.parse_string(FileAccess.get_file_as_string(SKINS_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for it in d.get("skins", []):
		out.append([str(it.get("name", "")), Color(str(it.get("color", "#ffffff"))), int(it.get("price", 0))])
	return out
const QUALITY := [[30, 0.65, false], [30, 0.8, false], [60, 1.0, true]]
const SEASON := 1  # fallback — الحقيقي من zone_modes.season.number


func _daily_login() -> Dictionary:
	# ٢٩-١٢: كانت +50 × min(streak,7) مكتوبة في الكود.
	var out := {"coins_per_day": 50, "max_streak_days": 7}
	if FileAccess.file_exists(CHAL_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(CHAL_PATH))
		if typeof(d) == TYPE_DICTIONARY and d.has("economy") and d["economy"].has("daily_login"):
			var dl: Dictionary = d["economy"]["daily_login"]
			out["coins_per_day"] = int(dl.get("coins_per_day", 50))
			out["max_streak_days"] = int(dl.get("max_streak_days", 7))
	return out


func _season_number() -> int:
	# ٢٩-١٢: كان const SEASON := 1 — بقى من zone_modes.season.number.
	if FileAccess.file_exists("res://data/zone_modes.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_modes.json"))
		if typeof(d) == TYPE_DICTIONARY and d.has("season") and d["season"].has("number"):
			return int(d["season"]["number"])
	return SEASON


func _players_cap() -> int:
	# ٢٩-١٢: «٥٠ لاعب» كانت مكتوبة في كارت الوضع، والملف بيقول players_cap.
	if FileAccess.file_exists("res://data/zone_modes.json"):
		var _d = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_modes.json"))
		if typeof(_d) == TYPE_DICTIONARY and _d.has("players_cap"):
			return int(_d["players_cap"])
	return 100


# ٢٩-١٢ (main ١٠:١٣): المنحنى بقى تصاعدي، فالمستوى مش قسمة على ثابت.
var _season_cache: Dictionary = {}


func _xp_need(level_now: int) -> int:
	return XPRules.need(level_now)


func _level_from_xp(total: int) -> Dictionary:
	var cap := _season_max_level()
	var lvl := 1
	var rest := maxi(0, total)
	var need := _xp_need(lvl)
	while lvl < cap and rest >= need:
		rest -= need
		lvl += 1
		need = _xp_need(lvl)
	if lvl >= cap:
		rest = mini(rest, need - 1)  # عند السقف البار ميعديش السقف
	return {"level": lvl, "into": rest, "need": need}


func _xp_per_level() -> int:
	# ٢٩-١٢ (main ١١:٢٤): الـ٥٠٠ من zone_modes.progression كان بيخالف ١٢٠ بتاع الماتش.
	# الرقم دلوقتي من نفس مصدر الماتش عن طريق XPRules.
	return XPRules.need(1)
# ٢٩-١٢ (main ١٠:١٣): كان SEASON_TIERS := 200 — بقى سقف الموسم من data/zone_season.json.
func _season_max_level() -> int:
	if FileAccess.file_exists("res://data/zone_season.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_season.json"))
		if typeof(d) == TYPE_DICTIONARY and d.has("max_level"):
			return maxi(1, int(d["max_level"]))
	return 100

const GOLD := Color("c9a227")
const GOLD_L := Color("f0cf6a")
const INK := Color("0b0b10")
const CARD := Color("14141c")
const TXT := Color("ece7dc")

static func _now() -> Dictionary:
	return Time.get_datetime_dict_from_system()
static func _day() -> int:
	return int(Time.get_unix_time_from_datetime_dict(_now()) / 86400)
static func load_profile() -> ConfigFile:
	var c := ConfigFile.new()
	c.load(SAVE)
	for period in [["daily", _day()], ["weekly", (_day() + 4) / 7]]:
		if c.get_value(period[0], "id", -1) != period[1]:
			if c.has_section(period[0]):
				c.erase_section(period[0])
			c.set_value(period[0], "id", period[1])
	return c
static func double_xp() -> bool:
	return _now()["weekday"] in [5, 6]
static func record(key: String, amount := 1) -> void:
	var c := load_profile()
	for section in ["daily", "weekly", "total"]:
		c.set_value(section, key, int(c.get_value(section, key, 0)) + amount)
	c.set_value("me", "xp", int(c.get_value("me", "xp", 0)) + int(_xp_points().get(key, 0)) * amount * (2 if double_xp() else 1))
	c.save(SAVE)
static func skin_color() -> Color:
	var _sk := _skins()
	var _i := int(load_profile().get_value("me", "skin", 0))
	return _sk[_i][1] if _i >= 0 and _i < _sk.size() else Color.WHITE
static func sensitivity() -> float:
	return float(load_profile().get_value("set", "sens", 1.0))
func _sv(section: String, key: String, value: Variant) -> void:
	var c := load_profile()
	c.set_value(section, key, value)
	c.save(SAVE)
func _gv(section: String, key: String, def: Variant) -> Variant:
	return load_profile().get_value(section, key, def)

# ---------- أيقونات مرسومة (مش حروف) ----------
class Icon extends Control:
	var kind := "dot"
	var col := Color("c9a227")
	func _init(k: String, c: Color) -> void:
		kind = k
		col = c
		custom_minimum_size = Vector2(30, 30)
	func _draw() -> void:
		var s := minf(size.x, size.y)
		var c := size * 0.5
		var w := maxf(2.0, s * 0.09)
		match kind:
			"missions":
				for i in 3:
					var y := c.y - s * 0.24 + i * s * 0.24
					draw_line(Vector2(c.x - s * 0.3, y), Vector2(c.x + s * 0.3, y), col, w)
					draw_circle(Vector2(c.x - s * 0.36, y), w * 0.9, col)
			"mail":
				draw_rect(Rect2(c - Vector2(s * 0.32, s * 0.22), Vector2(s * 0.64, s * 0.44)), col, false, w)
				draw_line(c + Vector2(-s * 0.32, -s * 0.22), c, col, w)
				draw_line(c + Vector2(s * 0.32, -s * 0.22), c, col, w)
			"friends":
				draw_circle(c + Vector2(-s * 0.14, -s * 0.1), s * 0.13, col)
				draw_circle(c + Vector2(s * 0.16, -s * 0.04), s * 0.11, col)
				draw_arc(c + Vector2(-s * 0.14, s * 0.24), s * 0.2, PI, TAU, 16, col, w)
			"settings":
				draw_circle(c, s * 0.17, col, false, w)
				for i in 8:
					var a := TAU * float(i) / 8.0
					draw_line(c + Vector2(cos(a), sin(a)) * s * 0.26, c + Vector2(cos(a), sin(a)) * s * 0.36, col, w)
			"store":
				draw_rect(Rect2(c - Vector2(s * 0.3, s * 0.1), Vector2(s * 0.6, s * 0.42)), col, false, w)
				draw_arc(c + Vector2(0, -s * 0.1), s * 0.15, PI, TAU, 12, col, w)
			"play":
				var pts := PackedVector2Array([c + Vector2(-s * 0.18, -s * 0.26), c + Vector2(-s * 0.18, s * 0.26), c + Vector2(s * 0.3, 0)])
				draw_colored_polygon(pts, col)
			"coin":
				draw_circle(c, s * 0.3, col, false, w)
				draw_circle(c, s * 0.12, col)
			"gem":
				var p2 := PackedVector2Array([c + Vector2(0, -s * 0.3), c + Vector2(s * 0.26, 0), c + Vector2(0, s * 0.3), c + Vector2(-s * 0.26, 0)])
				draw_colored_polygon(p2, col)
			"rank":
				draw_arc(c, s * 0.28, 0, TAU, 20, col, w)
				draw_line(c + Vector2(-s * 0.1, 0), c + Vector2(0, s * 0.12), col, w)
				draw_line(c + Vector2(0, s * 0.12), c + Vector2(s * 0.14, -s * 0.12), col, w)
			_:
				draw_circle(c, s * 0.2, col)

var world: SubViewport
var soldier: Node3D = null
const PLATFORM_TOP := 0.08
var _hero_is_army := false
var _hero_ap: AnimationPlayer = null
var _hero_h := 0.0
var _start_clip := ""
var anim: AnimationPlayer = null
var overlay: Control = null
var toast: Label = null

func _ready() -> void:
	# 28-12: --clip=Rifle_Aiming_Idle من سطر الأوامر بيشغّل كليب معيّن أول ما
	# يفتح، عشان كل كليب يتصوّر ويتقاس لوحده.
	for a0 in OS.get_cmdline_args():
		if String(a0).begins_with("--clip="):
			_start_clip = String(a0).substr(7)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	process_priority = 100   # بعد الأنيميشن عشان تصحيح الوقوف ميتلغيش
	mouse_filter = Control.MOUSE_FILTER_PASS
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	_daily_gift()
	_build_world()
	# 27-12 (مهند): اللوبي اتبنى من جديد على كيت Kenney واحد.
	_build_ui_v2()

# 27-12: الواجهة الجديدة — كيت واحد، كل زرار بيعمل حاجة.
func _build_ui_v2() -> void:
	var ui = load("res://scripts/lobby_ui.gd").new()
	ui.name = "LobbyUI"
	add_child(ui)
	ui.build(390.0, 844.0)

# 28-12: أزرار الكليبات — ١ وقوف ٢ مشي ٣ جري ٤ قرفصاء ٥ تصويب ٦ ريلود
# ٧ قفز ٨ موت. عشان الفرعون يبان لاعب كامل مش واقف بس.
const CLIP_KEYS := {
	KEY_1: "Rifle_Idle", KEY_2: "Rifle_Walk", KEY_3: "Rifle_Run",
	KEY_4: "Crouch_Idle", KEY_5: "Rifle_Aiming_Idle", KEY_6: "Reloading",
	KEY_7: "Rifle_Jump_In_Place", KEY_8: "Rifle_Death",
}

func _unhandled_input(ev: InputEvent) -> void:
	if _hero_ap == null or not (ev is InputEventKey) or not ev.pressed:
		return
	var k: int = (ev as InputEventKey).keycode
	if CLIP_KEYS.has(k):
		var cn: String = CLIP_KEYS[k]
		if _hero_ap.has_animation(cn):
			_hero_ap.play(cn)
			print("LOBBY_DESIGN clip_key=", cn)

func _daily_gift() -> void:
	var c := load_profile()
	if int(c.get_value("me", "gift_day", -1)) == _day():
		return
	var streak := int(c.get_value("me", "streak", 0))
	streak = streak + 1 if int(c.get_value("me", "gift_day", -1)) == _day() - 1 else 1
	c.set_value("me", "streak", streak)
	c.set_value("me", "gift_day", _day())
	var _dl := _daily_login()
	# ٢٩-١٢: مكافأة الدخول في المحفظة الواحدة (SaveSystem) بدل عدّاد محلي.
	SaveSystem.add_coins(int(_dl["coins_per_day"]) * mini(streak, int(_dl["max_streak_days"])), "daily")
	c.save(SAVE)

# ---------- مشهد 3D ----------
func _build_world() -> void:
	# 28-12: رجّعنا الـSubViewport. نقل الـ3D للـviewport الرئيسي كان تشخيص غلط:
	# الجسم مش بيتشكّل عشان أوزان السكين مش عشان الـviewport. الـSubViewport
	# هو المسار اللي كان بيرندر صح، فبنرجع له ونصلّح السبب الحقيقي.
	var cont := SubViewportContainer.new()
	cont.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cont.stretch = true
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cont)
	world = SubViewport.new()
	world.own_world_3d = true
	world.transparent_bg = false
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world.msaa_3d = Viewport.MSAA_2X
	cont.add_child(world)
	# خلفية: أرض + ضوء + ضباب
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("1c1108")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8d8f96")
	e.ambient_light_energy = 0.55
	e.fog_enabled = true
	e.fog_light_color = Color("6b5540")
	e.fog_density = 0.018
	# 27-12 (مهند: «باهتة»): الإضاءة كانت كلها fill فمفيش لا ظل ولا لمعة.
	# تون ماب فيلمي + تكثيف التباين بيرجّع الألوان بدل ما تغسل.
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.12
	e.adjustment_saturation = 0.98
	we.environment = e
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-13, -34, 0)   # شمس واطية = ظل طويل
	sun.light_energy = 2.9
	# 27-12 (مهند رفض الكادر): الشمس كانت دهبي فالجندي بقى أصفر. المفتاح أبيض محايد ~6000K.
	sun.light_color = Color("fff6e8")   # محايد — الغروب في الخلفية مش على الوش
	sun.shadow_enabled = true
	world.add_child(sun)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-2.2, 2.2, -1.4)
	rim.light_energy = 2.0
	rim.light_cull_mask = 1   # الطبقة ١ = الصناديق والخلفية. الجندي على ٢ فمش بيتأثر بالدهبي.
	rim.omni_range = 9.0
	rim.light_color = GOLD
	world.add_child(rim)
	# 28-12 (مهند): الرمل والمباني يفضلوا دافيين، بس الفرعون لازم يبان بلونه
	# الحقيقي. مفتاح أبيض محايد على طبقة الشخصية بس (٢) — البيئة مش بتتأثر بيه.
	var hero_key := OmniLight3D.new()
	hero_key.position = Vector3(1.1, 2.0, 2.3)
	hero_key.light_color = Color("ffffff")
	hero_key.light_energy = 3.4
	hero_key.omni_range = 7.0
	hero_key.light_cull_mask = 2
	world.add_child(hero_key)
	# 28-12: وملاية تانية باردة من الناحية التانية بتقتل الصفرة على الجسم
	# وهي مش بتلمس الأرض ولا المباني.
	var hero_fill := OmniLight3D.new()
	hero_fill.position = Vector3(-1.6, 1.5, 1.9)
	hero_fill.light_color = Color("dfe9ff")
	hero_fill.light_energy = 1.5
	hero_fill.omni_range = 6.0
	hero_fill.light_cull_mask = 2
	world.add_child(hero_fill)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor_m.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _noise_tex(6.0, 0.35, Color("3a3d44"), Color("1a1c22"))
	mat.roughness_texture = _noise_tex(14.0, 0.6, Color("888888"), Color("444444"))
	mat.uv1_scale = Vector3(12, 12, 1)
	mat.metallic = 0.25
	mat.roughness = 0.6
	# ٢٨-١٢ (main ٩:١٢): نفس قاعدة --egypt — أرضية اللوبي رمل فاتح مش رمادي غامق.
	var _egy3: bool = not OS.get_cmdline_user_args().has("--caravanserai")
	if _egy3:
		mat.albedo_texture = _noise_tex(6.0, 0.25, Color("e6d3a8"), Color("cdb787"))
		mat.metallic = 0.0
		mat.roughness = 0.95
	floor_m.name = "LobbyFloor"
	floor_m.material_override = mat
	world.add_child(floor_m)
	print("GROUND_MAT scene=lobby name=LobbyFloor albedo=", mat.albedo_color, " egypt=", _egy3)
	# 27-12: مشهد لوبي حقيقي بدل الخلفية المسطحة — حيطة خلفية + جانبية + صناديق + منصة.
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_texture = _noise_tex(8.0, 0.5, Color("2a2d36"), Color("14161c"))
	wall_mat.uv1_scale = Vector3(6, 6, 1)
	wall_mat.metallic = 0.15
	wall_mat.roughness = 0.85
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(14, 7, 0.4)
	back.mesh = bm
	back.material_override = wall_mat
	# 27-12: الحيطة الخلفية كانت على z=-3.6 والمبنى على z=-9 — الحيطة كانت بتحجبه.
	# المبنى بقى الخلفية، والحيطة اتراجعت لورا كسقف للمشهد.
	back.position = Vector3(0, 3.5, -24.0)
	world.add_child(back)
	var side := MeshInstance3D.new()
	var sm2 := BoxMesh.new()
	sm2.size = Vector3(0.4, 7, 9)
	side.mesh = sm2
	side.material_override = wall_mat
	side.position = Vector3(-3.2, 3.5, -0.4)
	world.add_child(side)
	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_texture = _noise_tex(18.0, 0.55, Color("6b5a35"), Color("332a18"))
	crate_mat.uv1_scale = Vector3(2, 2, 1)
	crate_mat.metallic = 0.1
	crate_mat.roughness = 0.9
	var crate_pos := [Vector3(-0.95, 0.4, -2.2), Vector3(-0.9, 1.2, -2.25), Vector3(0.95, 0.35, -2.4), Vector3(0.9, 1.1, -2.5)]
	var crate_size := [Vector3(0.8, 0.8, 0.8), Vector3(0.65, 0.65, 0.65), Vector3(0.7, 0.7, 0.7), Vector3(0.55, 0.55, 0.55)]
	for i in crate_pos.size():
		var cr := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = crate_size[i]
		cr.mesh = cb
		cr.material_override = crate_mat
		cr.position = crate_pos[i]
		cr.rotation_degrees = Vector3(0, 12.0 * float(i), 0)
		world.add_child(cr)
	var fill := OmniLight3D.new()
	fill.position = Vector3(2.6, 2.4, 2.0)
	fill.light_energy = 1.1
	fill.omni_range = 9.0
	fill.light_color = Color("e6eef7")
	world.add_child(fill)
	var rim2 := OmniLight3D.new()
	rim2.position = Vector3(-1.6, 2.0, -1.2)
	rim2.light_energy = 1.0
	rim2.light_cull_mask = 1
	rim2.omni_range = 7.0
	rim2.light_color = GOLD
	world.add_child(rim2)
	# 27-12: جسم حقيقي بعمق ورا الجندي من كيت Kenney.
	var kp := "res://models/city/kenney-city-commercial/building-c.glb"
	var prop: Node3D = null
	if ResourceLoader.exists(kp):
		var kps: PackedScene = load(kp)
		if kps != null:
			prop = kps.instantiate()
	if prop == null:
		var kd := GLTFDocument.new()
		var ks := GLTFState.new()
		if kd.append_from_file(ProjectSettings.globalize_path(kp), ks) == OK:
			prop = kd.generate_scene(ks)
	if prop != null:
		world.add_child(prop)
		var ph := 0.0
		for mi in prop.find_children("*", "MeshInstance3D", true, false):
			var ab2: AABB = (mi as MeshInstance3D).get_aabb()
			ph = maxf(ph, (mi as Node3D).position.y + ab2.end.y)
		var psc := 4.2 / maxf(0.001, ph)
		prop.scale = Vector3(psc, psc, psc)
		prop.position = Vector3(2.4, 0.0, -17.0)
		prop.rotation_degrees = Vector3(0, -14, 0)
		# 27-12: بنسيب مواد المبنى الأصلية (فيها نوافذ وأبواب) ونخفّض السبوت
		# بدل ما نطمس التكسترة بلون مسطح.
		print("LOBBY_DESIGN prop=", kp.get_file(), " native_h=", snappedf(ph, 0.01), " scale=", snappedf(psc, 0.001))
		var nmesh2 := 0
		var gb := AABB()
		var first2 := true
		for mi3 in prop.find_children("*", "MeshInstance3D", true, false):
			nmesh2 += 1
			var mi3n := mi3 as MeshInstance3D
			if mi3n.mesh == null:
				continue
			var ab3: AABB = mi3n.global_transform * mi3n.mesh.get_aabb()
			gb = ab3 if first2 else gb.merge(ab3)
			first2 = false
		# 27-12: المبنى كان بيترسم أبيض مسطح — تكسترته (colormap.png) مش مربوطة.
		var ctex: Texture2D = null
		if ResourceLoader.exists("res://models/city/kenney-city-commercial/Textures/colormap.png"):
			ctex = load("res://models/city/kenney-city-commercial/Textures/colormap.png")
		if ctex != null:
			var km := StandardMaterial3D.new()
			km.albedo_texture = ctex
			km.albedo_color = Color(0.30, 0.29, 0.28)
			km.roughness = 0.95
			km.metallic = 0.0
			km.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			for mi4 in prop.find_children("*", "MeshInstance3D", true, false):
				(mi4 as MeshInstance3D).material_override = km
		print("LOBBY_DESIGN prop_tex=", ctex != null)
		print("LOBBY_DESIGN prop_meshes=", nmesh2, " world_aabb=", gb, " visible=", prop.is_visible_in_tree(), " pos=", prop.global_position)
	else:
		print("LOBBY_DESIGN prop_fail ", kp)
	var front := OmniLight3D.new()
	front.position = Vector3(0.0, 2.2, 3.0)
	front.light_energy = 0.9
	front.omni_range = 8.0
	front.light_color = Color("dbe6ff")
	world.add_child(front)
	var spot := SpotLight3D.new()
	spot.position = Vector3(0.0, 5.2, 1.2)
	spot.rotation_degrees = Vector3(-58, 0, 0)
	spot.light_energy = 1.1
	spot.spot_range = 12.0
	spot.spot_angle = 42.0
	spot.light_color = Color("ffe9c4")
	spot.shadow_enabled = true
	world.add_child(spot)
	# منصة ذهبية تحت الجندي
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.95
	cm.bottom_radius = 1.0
	cm.height = 0.08
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("3a2f14")
	dm.metallic = 0.85
	dm.roughness = 0.3
	disc.material_override = dm
	disc.position = Vector3(0, 0.04, 0)
	world.add_child(disc)
	var cam := Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	# 27-12: المرجع الحقيقي (PUBG) الجندي ٨٢٫٧٪ من ارتفاع الشاشة. مسافة ٣٫١ م
	# بزاوية ٤٠° بتدي ٢٫٢٦ م مجال رأسي ≈ ٨١٪ لجسم ١٫٨٤ م.
	# 28-12 (مهند): الجندي كان كبير زيادة وبره النص. ٣٫٤٥ م بزاوية ٤٠° بتدي
	# ٢٫٥١ م مجال رأسي ≈ ٨٠٪ لجسم ١٫٨٤ م، وإزاحة ٠٫١٣ م في الكاميرا
	# والعين الاتنين بتحطه في نص الكادر.
	cam.position = Vector3(0.13, 1.50, 3.85)
	cam.look_at_from_position(cam.position, Vector3(0.13, 1.12, 0), Vector3.UP)
	cam.current = true
	# 27-12 (main): اللاعب بقى 02_army_soldier_character — هيكل ميكسامو وتكسترات حقيقية.
	# لو فشل التحميل، بنرجع لـMilitary_Rig زي الأول — مفيش حاجة اتشالت.
	soldier = _load_army_hero()
	if soldier != null:
		_hero_is_army = true
	else:
		var ps: PackedScene = load("res://models/char/rocketbox/Female_Adult_06.glb")
		if ps == null:
			print("LOBBY_DESIGN no_model")
			return
		soldier = ps.instantiate()
	var nh := 0.0
	for mi in soldier.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).get_aabb()
		nh = maxf(nh, (mi as Node3D).position.y + ab.end.y)
	# 27-12: بعض الموديلات مكتوبة بالسنتيمتر — بنقيس ارتفاع الهيكل نفسه كمان
	# وبناkick أكبر الرقمين، عشان المقاس يطلع ١٫٨٤ م في الحالتين.
	var skh := 0.0
	for sk0 in soldier.find_children("*", "Skeleton3D", true, false):
		var s3 := sk0 as Skeleton3D
		for b in s3.get_bone_count():
			skh = maxf(skh, s3.get_bone_global_rest(b).origin.y)
		break
	# 27-12: مقاس الميش هو المرجع لو معقول (٠٫٥ م وأكبر). الهيكل بيتقاس بس لو
	# الميش صغير (موديلات مكتوبة بالسنتيمتر). max() المطلق كسّر الحساب: هيكل
	# Military_Rig رستاته ٨٠ وحدة ⇒ scale طلع ٠٫٠٢٣ والجندي اختفى.
	if _hero_is_army:
		nh = _hero_h
		skh = _hero_h
	var raw := nh if nh >= 0.5 else maxf(nh, skh)
	var sc := 1.0 if raw <= 0.001 else (1.84 / raw)
	print("LOBBY_DESIGN measure mesh_h=", snappedf(nh, 0.001), " skel_h=", snappedf(skh, 0.001), " raw=", snappedf(raw, 0.001))
	if not _hero_is_army:
		soldier.scale = Vector3(sc, sc, sc)
	world.add_child(soldier)
	if _start_clip != "" and _hero_ap != null and _hero_ap.has_animation(_start_clip):
		_hero_ap.play(_start_clip)
		print("LOBBY_DESIGN start_clip=", _start_clip, " len=", snappedf(_hero_ap.get_animation(_start_clip).length, 0.01))
	if _hero_is_army:
		_fit_hero()
	for x in soldier.find_children("*", "Skeleton3D", true, false):
		pass
	var skel0: Skeleton3D = null
	for x in soldier.find_children("*", "Skeleton3D", true, false):
		skel0 = x
		break
	_skel = skel0
	for x in soldier.find_children("*", "AnimationPlayer", true, false):
		anim = x
		break
	if anim == null:
		anim = AnimationPlayer.new()
		anim.name = "AnimPlayer"
		soldier.add_child(anim)
	if not _hero_is_army and skel0 != null and ResourceLoader.exists("res://models/char/rocketbox/Male_Adult_01.glb"):
		var _ul_res: Resource = ResourceLoader.load("res://models/char/rocketbox/Male_Adult_02.glb")
		var ulib: AnimationLibrary = _ul_res as AnimationLibrary
		if ulib != null and not anim.has_animation_library("ual"):
			var rel0 := String(soldier.get_path_to(skel0))
			# 27-12: الكليبات اتعملت على هيكل soldier_animated_v1 — لازم فرق الـrest
			# وإلا العظام بتطلع في مكان غلط (الإيد طلعت على ٣٫٦٩ م فوق الراس).
			var src_rest := {}
			var sdoc := GLTFDocument.new()
			var sst := GLTFState.new()
			# ٢٩-١٢ (main ١:٠٤): الملف مش موجود في الريبو — بنحمي التحميل عشان مايتطبعش
			# خطأ محرك. مش بنغيّر المسار لـsoldier.glb لأن ده هيكل تاني وممكن يخرّب الريتارجت.
			var _src_ok: bool = ResourceLoader.exists("res://models/char/rocketbox/Male_Adult_03.glb")
			if _src_ok and sdoc.append_from_file(ProjectSettings.globalize_path("res://models/char/rocketbox/Male_Adult_04.glb"), sst) == OK:
				var sscn = sdoc.generate_scene(sst)
				for sk2 in sscn.find_children("*", "Skeleton3D", true, false):
					var s3: Skeleton3D = sk2
					for b in s3.get_bone_count():
						src_rest[s3.get_bone_name(b)] = s3.get_bone_rest(b).basis.get_rotation_quaternion()
					break
			var dst_rest := {}
			for b in skel0.get_bone_count():
				dst_rest[skel0.get_bone_name(b)] = skel0.get_bone_rest(b).basis.get_rotation_quaternion()
			print("LOBBY_DESIGN rest_map src=", src_rest.size(), " dst=", dst_rest.size())
			var out := AnimationLibrary.new()
			for an in ulib.get_animation_list():
				var a: Animation = (ulib.get_animation(an) as Animation).duplicate(true)
				for t in a.get_track_count():
					var bone := String(a.track_get_path(t)).get_slice(":", 1)
					if bone == "":
						continue
					a.track_set_path(t, NodePath(rel0 + ":" + bone))
					# 27-12: مفيش تصحيح rest هنا — الهيكلين واحد (Bip01) والتصحيح
					# لوى الوضع (دراعات اترمت للجنب والراس اتلوى). بيتفعّل بس لو
					# الموديل هيكله مختلف فعلًا. الرقم قبل/بعد: كان صح من غيره.
				out.add_animation(an, a)
			anim.add_animation_library("ual", out)
	if not _hero_is_army:
		_make_stand_clip(anim)
	if anim != null:
		# 27-12: الجندي الجديد واقف على كليب ميكسامو حقيقي (ضرب النار) بدل تخليق وقفة.
		for want in ["Idle", "mx/idle", "mx/fire", "ual/StandArms", "ual/Pistol_Idle_Loop", "ual/Idle_Loop"]:
			if anim.has_animation(want):
				anim.play(want)
				if want.begins_with("ual/"):
					anim.get_animation(want).loop_mode = Animation.LOOP_LINEAR
				break
	# 27-12: الأنيميشن بلاير جوه الـSubViewport مش بيتقدّم لوحده (الجسم واقف على
	# فريم ٠ = A-pose). بناخد التحكم فيه بإيدينا ونتقدمه كل فريم.
	if anim != null:
		anim.callback_mode_process = AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_attach_weapon()
	# 27-12: قياس الأداء عند الطلب — مفيش أي تأثير على التشغيل العادي.
	var _want_perf := false
	for _a in OS.get_cmdline_user_args():
		if String(_a).begins_with("--perf"):
			_want_perf = true
	if _want_perf:
		var pc = load("res://perf_cycle.gd").new()
		pc.name = "PerfCycle"
		add_child(pc)
	print("LOBBY_DESIGN soldier_h=", snappedf(nh, 0.001), " scale=", snappedf(sc, 0.001),
		" clips=", anim.get_animation_list().size() if anim != null else 0,
		" cur=", anim.current_animation if anim != null else "")

var _stance_ready := false
var _stance_frames := 0
var _stance_q := {}     # bone_idx -> تصحيح محلي
var _stance_deg := 0.0
var _stance_axis := ""
var _stance_m := 0.0

func _foot_gap() -> float:
	if _skel == null:
		return -1.0
	var lf := _skel.find_bone("Bip01 L Foot")
	var rf := _skel.find_bone("Bip01 R Foot")
	if lf < 0 or rf < 0:
		return -1.0
	var a: Vector3 = (_skel.global_transform * _skel.get_bone_global_pose(lf)).origin
	var b: Vector3 = (_skel.global_transform * _skel.get_bone_global_pose(rf)).origin
	return absf(a.x - b.x) + absf(a.z - b.z)

func _stance_search() -> void:
	# 27-12: مسافة الرجلين المطلوبة ٠٫٤٠ م. بنجرّب محور ودوران على الفخذين
	# ونقيس المسافة الفعلية، ونختار الأقرب — مش تخمين زاوية.
	if _skel == null:
		return
	var lt := _skel.find_bone("Bip01 L Thigh")
	var rt := _skel.find_bone("Bip01 R Thigh")
	if lt < 0 or rt < 0:
		print("LOBBY_DESIGN stance_no_thigh")
		return
	var ql0: Quaternion = _skel.get_bone_pose_rotation(lt)
	var qr0: Quaternion = _skel.get_bone_pose_rotation(rt)
	var base := _foot_gap()
	var best := base
	var best_axis := Vector3.ZERO
	var best_deg := 0.0
	for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		for deg in range(-30, 31, 5):
			var q := Quaternion(axis, deg_to_rad(float(deg)))
			_skel.set_bone_pose_rotation(lt, q * ql0)
			_skel.set_bone_pose_rotation(rt, q.inverse() * qr0)
			_skel.force_update_all_bone_transforms()
			var g := _foot_gap()
			if g > 0.0 and absf(g - 0.40) < absf(best - 0.40):
				best = g
				best_axis = axis
				best_deg = float(deg)
	_skel.set_bone_pose_rotation(lt, ql0)
	_skel.set_bone_pose_rotation(rt, qr0)
	_skel.force_update_all_bone_transforms()
	_stance_m = best
	_stance_axis = str(best_axis)
	_stance_deg = best_deg
	if best_axis != Vector3.ZERO:
		var q2 := Quaternion(best_axis, deg_to_rad(best_deg))
		_stance_q = {lt: q2, rt: q2.inverse()}
		_stance_ready = true
	print("LOBBY_DESIGN stance base_m=", snappedf(base, 0.001), " best_m=", snappedf(best, 0.001),
		" axis=", _stance_axis, " deg=", _stance_deg)

func _make_stand_clip(anim: AnimationPlayer) -> void:
	# 27-12: الوقفة — رجلين مفتوحين وثبات (mil_mil_stand) + دراعات مسك السلاح
	# (Pistol_Idle_Loop). الكليب القديم رجلينه متشابكة والجسم مايل لورا.
	if anim == null or not anim.has_animation("ual/mil_mil_stand") or not anim.has_animation("ual/Pistol_Idle_Loop"):
		print("LOBBY_DESIGN stand_blend_missing")
		return
	var base: Animation = anim.get_animation("ual/mil_mil_stand").duplicate(true)
	var src: Animation = anim.get_animation("ual/Pistol_Idle_Loop")
	var ARM := ["UpperArm", "ForeArm", "Hand", "Clavicle", "Shoulder"]
	base.length = src.length
	base.loop_mode = Animation.LOOP_LINEAR
	var replaced := 0
	for t in base.get_track_count():
		var pth := str(base.track_get_path(t))
		var is_arm := false
		for k in ARM:
			if pth.contains(k):
				is_arm = true
				break
		if not is_arm:
			continue
		for t2 in src.get_track_count():
			if str(src.track_get_path(t2)) == pth and src.track_get_type(t2) == base.track_get_type(t):
				for k in base.track_get_key_count(t):
					var tt: float = fmod(base.track_get_key_time(t, k), maxf(0.001, src.length))
					var ki: int = src.track_find_key(t2, tt, Animation.FIND_MODE_NEAREST)
					if ki >= 0:
						base.track_set_key_value(t, k, src.track_get_key_value(t2, ki))
				replaced += 1
				break
	anim.get_animation_library("ual").add_animation("StandArms", base)
	print("LOBBY_DESIGN stand_blend tracks=", base.get_track_count(), " arms_replaced=", replaced, " len=", snappedf(base.length, 0.01))

func _noise_tex(freq: float, contrast: float, a: Color, b: Color) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.noise = n
	t.seamless = true
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	t.color_ramp = g
	return t

var weapon_len_m := 0.0
var _gun: Node3D = null
var _hand_bone := -1
var _dbg_frames := 0
var _gun_native := Vector3.ZERO
var _gun_scale := 1.0
var _skel: Skeleton3D = null

# ---------- 27-12: أسماء العظام بين ميكسامو والجندي ----------
# ميكسامو بيسلّم "mixamorig:Hips"، وجودوت بيحوّل ":" لـ"_" وقت الاستيراد،
# والجندي عظامه "mott_var01_RightUpLeg_00". القاعدة: شيل البادئة وشيل "_رقم" من الآخر.
func _norm_bone(b: String) -> String:
	var t := b
	if t.begins_with("mixamorig:"):
		t = t.substr(10)
	elif t.begins_with("mixamorig_"):
		t = t.substr(10)
	if t.begins_with("mott_var01_"):
		t = t.substr(11)
	var parts := t.split("_")
	if parts.size() > 1 and parts[parts.size() - 1].is_valid_int():
		parts.remove_at(parts.size() - 1)
	return "_".join(parts)

func _bone_by_norm(skel: Skeleton3D, want: String) -> int:
	if skel == null:
		return -1
	for b in skel.get_bone_count():
		if _norm_bone(skel.get_bone_name(b)) == want:
			return b
	return -1

func _find_hand(skel: Skeleton3D, side: String) -> int:
	if skel == null:
		return -1
	var legacy := "Bip01 %s Hand" % side
	var i := skel.find_bone(legacy)
	if i >= 0:
		return i
	return _bone_by_norm(skel, "RightHand" if side == "R" else "LeftHand")

# 27-12: ضبط المقاس من الصندوق الكلي في العالم (العقد متداخلة بمقاييس جوّه).
func _hero_aabb() -> AABB:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for mi in soldier.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var ab: AABB = m.global_transform * m.mesh.get_aabb()
		lo = lo.min(ab.position)
		hi = hi.max(ab.position + ab.size)
	if lo == Vector3.INF:
		return AABB()
	return AABB(lo, hi - lo)

# 28-12: ارتفاع الهيكل وأوطى عظمة — المرجع الحقيقي لمقاس الشخصية.
func _skel_span() -> Vector2:
	var lo := 1.0e9
	var hi := -1.0e9
	for x in soldier.find_children("*", "Skeleton3D", true, false):
		var s3 := x as Skeleton3D
		for b in s3.get_bone_count():
			var py: float = (s3.global_transform * s3.get_bone_global_rest(b).origin).y
			lo = minf(lo, py)
			hi = maxf(hi, py)
		break
	if hi < lo:
		return Vector2.ZERO
	return Vector2(lo, hi - lo)

func _fit_hero() -> void:
	# 27-12: لفة ٣/٤ — الوش للكاميرا والسلاح يقرأ في عرض الكادر مش في عين اللاعب.
	soldier.rotation_degrees = Vector3(0, 30, 0)
	var b0 := _hero_aabb()
	if b0.size.y <= 0.001:
		print("LOBBY_DESIGN fit_fail")
		return
	# 28-12: الفرعون ميشه مقاسه ٠٫٤ م والهيكل ١٫٧٥ م. التكبير على الميش كان
	# بيطلّع العظام على ٦ م فوق الكادر (hand_world y=6.3) فالجسم يختفي.
	# الهيكل هو مرجع المقاس لما الميش يبقى بعيد عنه بالشكل ده.
	var ref := b0.size.y
	var sp0 := _skel_span()
	if sp0.y > 0.5 and (ref < sp0.y * 0.7 or ref > sp0.y * 1.6):
		ref = sp0.y
		print("LOBBY_DESIGN fit_ref=skel mesh=", snappedf(b0.size.y, 0.01), " skel=", snappedf(sp0.y, 0.01))
	var k := 1.84 / ref
	soldier.scale = soldier.scale * k
	var b1 := _hero_aabb()
	# 27-12 (مهند شافها): الرجلين كانت مدفونة. البلاتفورم أسطوانة ارتفاع ٠٫٠٨
	# ومركزها ٠٫٠٤، يعني سطحها عند ٠٫٠٨ — والجندي كان واقف على ٠٫٠ فالنص تحت السطح.
	# الرقم كان بيقول feet_y=0.0 والكادر بيقول مدفون: الصح سطح البلاتفورم مش الصفر.
	var feet_y := b1.position.y
	var sp1 := _skel_span()
	if sp1.y > 0.5:
		feet_y = minf(feet_y, sp1.x)
	soldier.position.y += PLATFORM_TOP - feet_y
	soldier.position.x -= b1.position.x + b1.size.x * 0.5
	var b2 := _hero_aabb()
	print("LOBBY_DESIGN fit h0=", snappedf(b0.size.y, 0.01), " k=", snappedf(k, 0.0001),
		" h1=", snappedf(b2.size.y, 0.01), " feet_y=", snappedf(b2.position.y, 0.001),
		" x=", snappedf(b2.position.x, 0.001), " z=", snappedf(b2.position.z, 0.001))

# 27-12: تركيب كليب ميكسامو على هيكل الجندي — نفس القاعدة لكل الكليبات.
# ميكسامو بيسلّم "mixamorig:Hips" وجودوت بيحوّله "mixamorig_Hips"، والجندي
# عظامه "mott_var01_RightHand_035". النسبة بين وحدات الهيكل والكليب بتتقاس من رست الحوض.
func _mount_mixamo(n: Node3D, skel: Skeleton3D, ap: AnimationPlayer, path: String, key: String) -> void:
	if not FileAccess.file_exists(path):
		print("LOBBY_DESIGN mx_missing ", path)
		return
	var d := GLTFDocument.new()
	var st := GLTFState.new()
	if d.append_from_file(ProjectSettings.globalize_path(path), st) != OK:
		print("LOBBY_DESIGN mx_open_fail ", path)
		return
	var cs = d.generate_scene(st)
	var cap: AnimationPlayer = null
	for x in cs.find_children("*", "AnimationPlayer", true, false):
		cap = x
		break
	if cap == null or cap.get_animation_list().size() == 0:
		print("LOBBY_DESIGN mx_no_clip ", path)
		return
	var an: String = cap.get_animation_list()[0]
	var a: Animation = cap.get_animation(an).duplicate(true)
	var sp := String(n.get_path_to(skel))
	var hit := 0
	for t in a.get_track_count():
		var nb := _norm_bone(String(a.track_get_path(t).get_concatenated_subnames()))
		var bi := _bone_by_norm(skel, nb)
		if bi >= 0:
			a.track_set_path(t, NodePath(sp + ":" + skel.get_bone_name(bi)))
			hit += 1
	# 27-12: ميكسامو بيصدّر بالمتر والهيكل هنا بالسنتيمتر → ١٠٠ ثابتة.
	# الاشتقاق من (رست الحوض / أول مفتاح) بيخلط الوضع بالوحدة: طلع ١٠٤٫٦٦ و١٠٢٫٨٨ و١٢٣٫٥٥
	# لكليبات من نفس المصدر — الفرق ده وضع مش وحدة.
	var hi_i := _bone_by_norm(skel, "Hips")
	var ratio := 100.0 if hi_i >= 0 and absf(skel.get_bone_global_rest(hi_i).origin.y) > 20.0 else 1.0
	if true:
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, a.track_get_key_value(t, k) * ratio)
	# اللي بيلف: وقوف/مشي/جري/تصويب/قرفصاء/سقوط. اللي بيخلص مرة: ضرب/تعمير/قفز/موت/وقفة.
	if key in ["idle", "walk", "run", "aim", "crouch", "fall"]:
		a.loop_mode = Animation.LOOP_LINEAR
	if not ap.has_animation_library("mx"):
		ap.add_animation_library("mx", AnimationLibrary.new())
	ap.get_animation_library("mx").add_animation(key, a)
	print("LOBBY_DESIGN mx key=", key, " tracks=", hit, "/", a.get_track_count(),
		" len=", snappedf(a.length, 0.001), " ratio=", snappedf(ratio, 0.01))

func _load_army_hero() -> Node3D:
	# 27-12: الجندي اللي بيتباع — soldier_mixamo_rigged.glb (٢٧٨٬٩٦٩ مثلث، ٦٦ عظمة،
	# العشر كليبات جوّاه). القديم بيفضل بديل لو الملف مش موجود.
	# 28-12 (السبب الحقيقي للـA-pose): soldier_mixamo_rigged.glb كل الـ١٧١٬٢٧٧ رأس
	# فيه مربوطين بعظمة واحدة اسمها neutral_bone بوزن ١٫٠ — الميش جسم صلب،
	# الأنيميشن بيحرّك العظام والميش عمره ما يتبعها. army_soldier.glb أوزانة
	# صح (لحد ٣٤ عظمة للرأس) فبنستخدمه هو، والكليبات بتتركّب عليه بـretarget.
	# 28-12 (مهند): الفرعون المصحّح بقى البطل — أوزانه صح (٥٢ عظمة، لحد ٤ أوزان
	# للرأس) والـ١١ كليب جوّاه. الجندي بيفضل بديل جاهز في نفس الدالة.
	var gp := "res://models/anim/UAL1_Standard.glb"
	var internal_clips := true
	var imported := false
	if internal_clips and ResourceLoader.exists(gp):
		var ips: PackedScene = load(gp)
		if ips != null:
			var inode: Node3D = ips.instantiate()
			if inode != null:
				var isk: Skeleton3D = null
				for x in inode.find_children("*", "Skeleton3D", true, false):
					isk = x
					break
				var iap: AnimationPlayer = null
				for x in inode.find_children("*", "AnimationPlayer", true, false):
					iap = x
					break
				if isk != null and iap != null and iap.get_animation_list().size() > 0:
					# 27-12: الكليبات المستوردة loop_mode = NONE، فبعد ٨٫٦ ثانية بتقف
					# على آخر مفتاح (وضع A). لازم تلف.
					for an2 in iap.get_animation_list():
						var a2: Animation = iap.get_animation(an2)
						# 28-12: الفرعون كليبه Rifle_Idle — الشرط القديم كان بيبدأ بـIdle فمش شامله.
						if String(an2).contains("Idle") or String(an2).begins_with("Walk") or String(an2).begins_with("Run") or String(an2).begins_with("Crouch") or String(an2).begins_with("Falling") or String(an2).contains("Aiming"):
							a2.loop_mode = Animation.LOOP_LINEAR
					_hero_h = 1.8
					# 27-12: التشغيل والتقديم الاتنين مع الموديل نفسه.
					var drv = load("res://scripts/anim_driver.gd").new()
					drv.name = "AnimDriver"
					drv.ap = iap
					drv.sk = isk
					inode.add_child(drv)
					# 28-12: الفرعون كليباته اسمها Rifle_Idle مش Idle — بنختار أول كليب
					# فيه Idle، ولو مفيش خالص بنشغّل أول كليب في القايمة.
					var want0 := ""
					for an3 in iap.get_animation_list():
						if String(an3) == "Idle" or String(an3) == "Rifle_Idle":
							want0 = an3
							break
					if want0 == "" and iap.get_animation_list().size() > 0:
						want0 = iap.get_animation_list()[0]
					iap.play(want0)
					_hero_ap = iap
					# 28-12: الفرعون كان لسه على طبقة ١، يعني ضوء الريم الدهبي بيلمسه
					# والمفتاح الأبيض بتاع الشخصية مش بيلمسه. بنحطه على ٢ زيه زي الجندي.
					for mi0 in inode.find_children("*", "MeshInstance3D", true, false):
						var m0 := mi0 as MeshInstance3D
						if m0.mesh == null:
							continue
						m0.layers = 2
						for s3 in m0.mesh.get_surface_count():
							var src3 = m0.mesh.surface_get_material(s3)
							if src3 is BaseMaterial3D:
								var b3 := (src3 as BaseMaterial3D).duplicate() as BaseMaterial3D
								b3.roughness = 0.45
								b3.metallic = 0.05
								b3.metallic_specular = 0.65
								m0.set_surface_override_material(s3, b3)
					print("LOBBY_DESIGN hero_imported clips=", iap.get_animation_list().size(), " bones=", isk.get_bone_count(), " play=", want0, " layer2=", inode.find_children("*", "MeshInstance3D", true, false).size())
					return inode
				print("LOBBY_DESIGN hero_imported_fail skel=", isk != null, " ap=", iap != null)
	# ALLOW_SOURCE_PATH: المسار ده بيتقرا خام بـappend_from_file (تصميم وقت التطوير) — الفحص
	# لازم يبقى على الملف الخام نفسه. المسار المستورد بيتم قبلها في hero_imported.
	if not FileAccess.file_exists(gp):  # ALLOW_SOURCE_PATH
		gp = "res://assets/library/quaternius-characters/models__char__quaternius__Suit.glb"
		internal_clips = false
	if not FileAccess.file_exists(gp):  # ALLOW_SOURCE_PATH
		print("LOBBY_DESIGN army_missing")
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(gp), st) != OK:
		print("LOBBY_DESIGN army_open_fail")
		return null
	var n: Node3D = doc.generate_scene(st)
	if n == null:
		print("LOBBY_DESIGN army_scene_fail")
		return null
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var ab: AABB = m.transform * m.mesh.get_aabb()
		lo = lo.min(ab.position)
		hi = hi.max(ab.position + ab.size)
	var h := hi.y - lo.y
	if h <= 0.001:
		print("LOBBY_DESIGN army_no_mesh")
		return null
	var sc := 1.0
	_hero_h = h
	var skel: Skeleton3D = null
	for x in n.find_children("*", "Skeleton3D", true, false):
		skel = x
		break
	if skel == null:
		print("LOBBY_DESIGN army_no_skel")
		return null
	# الموديل جوّاه AnimationPlayer خاص بيه (mixamo_com) — بنستخدمه هو نفسه
	# عشان find_children يلاقي نفس اللاعب بعدين، وبنضيف مكتبتنا جانبه.
	# 27-12: ماتيريالز الموديل جاية roughness=0.6 metallic=0 spec=0.5 ومفيش normal،
	# فمهما قوّيت النور هتفضل مسطحة. بنرفع اللمعة ونقلل الخشونة لكل سطح.
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s2 in m.mesh.get_surface_count():
			var src2 = m.mesh.surface_get_material(s2)
			if src2 is BaseMaterial3D:
				var b2 := (src2 as BaseMaterial3D).duplicate() as BaseMaterial3D
				b2.roughness = 0.45
				b2.metallic = 0.05
				b2.metallic_specular = 0.65
				m.set_surface_override_material(s2, b2)
		# 27-12: الجندي على طبقة ٢ عشان إضاءة الصناديق الدهبي ماتلمسوش.
		m.layers = 2
	var ap: AnimationPlayer = null
	for x in n.find_children("*", "AnimationPlayer", true, false):
		ap = x
		break
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "AnimPlayer"
		n.add_child(ap)
	ap.root_node = ap.get_path_to(n)
	var mounted := 0
	# 27-12: الموديل الجديد كليباته جوّاه ومتركّبة على نفس الهيكل — مفيش retarget.
	if internal_clips and ap.get_animation_list().size() > 0:
		# 27-12: الكليبات جوّه الملف مساراتها على عقد الـglTF مش على عظام الـSkeleton3D،
		# فـplay() كان بيشتغل والجسم واقف في A-pose. بنعيد ربط المسارات بالعظام.
		# 27-12: مسارات الكليب بتتحل نسبة لـroot_node. لو الأنيميشن بلاير مش ابن مباشر
		# للسكين، ".." بيشاور على غلط فالكليب بيشتغل على ولا حاجة. بنثبته على السكين.
		ap.root_node = ap.get_path_to(n)
		var sp := String(n.get_path_to(skel))
		var names := ap.get_animation_list()
		var fixed := 0
		var total := 0
		for an in names:
			var a: Animation = ap.get_animation(an).duplicate(true)
			for t in a.get_track_count():
				total += 1
				var nb := _norm_bone(String(a.track_get_path(t).get_concatenated_subnames()))
				var bi := _bone_by_norm(skel, nb)
				if bi >= 0:
					a.track_set_path(t, NodePath(sp + ":" + skel.get_bone_name(bi)))
					fixed += 1
			if String(an).begins_with("Idle") or String(an).begins_with("Walk") or String(an).begins_with("Run") or String(an).begins_with("Crouch") or String(an).begins_with("Falling"):
				a.loop_mode = Animation.LOOP_LINEAR
			ap.get_animation_library("").add_animation(an, a)
		print("LOBBY_DESIGN hero_rebind fixed=", fixed, "/", total, " clips=", names.size(),
			" root=", ap.root_node, " sp=", sp)
		var rh := _find_hand(skel, "R")
		print("LOBBY_DESIGN hero_skels=", n.find_children("*", "Skeleton3D", true, false).size(),
			" right_hand=", (skel.get_bone_name(rh) if rh >= 0 else "NONE"))
		return n
	var CLIPS := {
		"idle": "Rifle_Idle", "walk": "Rifle_Walk", "run": "Rifle_Run",
		"fire": "Firing_Rifle", "aim": "Rifle_Aiming_Idle", "reload": "Reloading",
		"crouch": "Crouch_Idle", "jump": "Rifle_Jump_In_Place", "fall": "Falling_Idle",
		"death": "Rifle_Death", "walk_stop": "Rifle_Walk_To_Stop",
	}
	for key: String in CLIPS:
		_mount_mixamo(n, skel, ap, "res://models/char/new/%s.glb" % CLIPS[key], key)
		mounted += 1
	print("LOBBY_DESIGN mx_clips=", ap.get_animation_list())
	print("LOBBY_DESIGN army_h=", snappedf(h, 0.01), " scale=", snappedf(sc, 0.0001), " tracks=", mounted, "/", 53)
	return n

func _attach_weapon() -> void:
	var skel: Skeleton3D = null
	for x in soldier.find_children("*", "Skeleton3D", true, false):
		skel = x
		break
	if skel == null:
		print("LOBBY_DESIGN no_skel_for_weapon")
		return
	var hand := _find_hand(skel, "R")
	if hand < 0:
		hand = _find_hand(skel, "L")
	if hand < 0:
		print("LOBBY_DESIGN no_hand_bone")
		return
	var wp := "res://assets/library/weapons-polyy/modern_tactical_carbine.glb"
	var gun: Node3D = null
	if ResourceLoader.exists(wp):
		var wps: PackedScene = load(wp)
		if wps != null:
			gun = wps.instantiate()
	if gun == null:
		# addons-unused مش مستورد — بنقرا الـglb وقت التشغيل زي ما rig.gd بيعمل.
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(wp), st) != OK:
			print("LOBBY_DESIGN weapon_open_fail ", wp)
			return
		gun = doc.generate_scene(st)
	if gun == null:
		print("LOBBY_DESIGN weapon_load_fail")
		return
	var bb := AABB()
	var first := true
	for mi in gun.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).get_aabb()
		var t: Transform3D = (mi as MeshInstance3D).transform
		ab = t * ab
		bb = ab if first else bb.merge(ab)
		first = false
	var longest: float = maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
	weapon_len_m = longest
	var gs := 1.0
	if longest > 0.01:
		gs = 0.78 / longest
	gun.scale = Vector3(gs, gs, gs)
	# 27-12: السلاح بيتثبت على موضع اليد كل فريم — تحكم كامل في الاتجاه، مش على عظمة.
	world.add_child(gun)
	_gun = gun
	_hand_bone = hand
	_gun_native = bb.size
	print("LOBBY_DESIGN weapon_box=", bb.size, " scale=", snappedf(gs, 0.001))
	print("LOBBY_DESIGN weapon=", wp.get_file(), " native_len=", snappedf(weapon_len_m, 0.001),
		" scale=", snappedf(gs, 0.001), " final_len_m=", snappedf(longest * gs, 0.001),
		" bone=", skel.get_bone_name(hand))
	_gun_scale = gs

# ---------- أدوات ----------
func _rect(x1: float, y1: float, x2: float, y2: float) -> Control:
	var c := Control.new()
	c.anchor_left = x1 / 100.0
	c.anchor_top = y1 / 100.0
	c.anchor_right = x2 / 100.0
	c.anchor_bottom = y2 / 100.0
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _box(parent: Control, r: Array, bg: Color, border: Color, radius := 16, bw := 2) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(bw)
	sb.border_color = border
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := _rect(r[0], r[1], r[2], r[3])
	holder.add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	parent.add_child(holder)
	return p

func _text(parent: Control, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _lab(parent: Control, r: Array, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var holder := _rect(r[0], r[1], r[2], r[3])
	parent.add_child(holder)
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	holder.add_child(l)
	return l

func _icon(parent: Control, kind: String, col: Color, px := 30) -> Icon:
	var ic := Icon.new(kind, col)
	ic.custom_minimum_size = Vector2(px, px)
	ic.size = Vector2(px, px)
	parent.add_child(ic)
	return ic

func _press(parent: Control, r: Array, cb: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	var holder := _rect(r[0], r[1], r[2], r[3])
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, empty)
	holder.add_child(b)
	parent.add_child(holder)
	b.pressed.connect(cb)
	return b

# ---------- الواجهة ----------
func _build_ui() -> void:
	var root := _rect(0, 0, 100, 100)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var c := load_profile()
	var coins := int(c.get_value("me", "coins", 0))
	var uc := int(c.get_value("me", "uc", 0))
	var xp := int(c.get_value("me", "xp", 0))
	var _lp := _level_from_xp(xp)
	var lvl: int = _lp["level"]
	var into: int = _lp["into"]
	var _xpl: int = _lp["need"]
	var name_s := str(c.get_value("me", "name", "مهند"))

	# ١) كارت اللاعب (PUBG ١-٢٢٪ × ١-١٣٪)
	_box(root, [2, 1.0, 56, 8.6], CARD, GOLD, 16, 2)
	_box(root, [3, 1.6, 12.5, 8.0], Color("22304a"), GOLD, 12, 2)
	var ah := _rect(4.0, 2.2, 11.5, 7.4)
	root.add_child(ah)
	var avi := _icon(ah, "rank", GOLD_L, 28)
	avi.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_lab(root, [13.5, 1.4, 55, 4.9], name_s, 23, TXT)
	_lab(root, [13.5, 4.5, 55, 7.4], _ar("المستوى %d" % lvl), 18, GOLD_L)
	_box(root, [13.5, 7.2, 54, 8.2], Color("0d1220"), Color("2a3348"), 6, 1)
	var bar := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = GOLD
	sb.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("panel", sb)
	root.add_child(bar)
	bar.anchor_left = 0.135
	bar.anchor_top = 0.072
	bar.anchor_right = 0.135 + 0.405 * clampf(float(into) / float(maxi(_xpl, 1)), 0.02, 1.0)
	bar.anchor_bottom = 0.082
	_lab(root, [13.5, 7.2, 54, 8.2], _ar("%d/%d XP" % [into, _xpl]), 12, Color("c9d3e6"), HORIZONTAL_ALIGNMENT_CENTER)

	# ٢) شريط العملات (CoD ٣-٢٢٪ × ١٣-١٩٪)
	_box(root, [58, 1.0, 98, 8.6], CARD, Color("2a3348"), 16, 2)
	var ch1 := _rect(60.5, 2.6, 65.5, 7.0)
	root.add_child(ch1)
	var ci := _icon(ch1, "coin", GOLD_L, 22)
	ci.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_lab(root, [65, 1.4, 79, 8.2], str(coins), 22, TXT, HORIZONTAL_ALIGNMENT_LEFT)
	_box(root, [79.5, 2.4, 84.5, 7.2], Color("1d2a16"), Color("3f6b2a"), 8, 1)
	_lab(root, [79.5, 2.4, 84.5, 7.2], "+", 18, Color("8fd35a"), HORIZONTAL_ALIGNMENT_CENTER)
	_press(root, [79.5, 2.4, 84.5, 7.2], func(): _open_store())
	var ch2 := _rect(85.5, 2.6, 89.5, 7.0)
	root.add_child(ch2)
	var gi := _icon(ch2, "gem", Color("7fd0ff"), 20)
	gi.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_lab(root, [89.5, 1.4, 97.5, 8.2], str(uc), 22, TXT, HORIZONTAL_ALIGNMENT_LEFT)

	# ٣) أيقونات أعلى الوسط (CoD ٣٦-٧٢٪ × ٢-٨٪)
	var icons := [["missions", "المهام", Color("ff9f43")], ["mail", "البريد", Color("7fd0ff")], ["friends", "الأصدقاء", Color("8fd35a")], ["settings", "الإعدادات", Color("c9a227")]]
	var ix := 2.0
	for it in icons:
		_box(root, [ix, 9.4, ix + 10.2, 15.0], CARD, Color("2a3348"), 12, 2)
		var cell := _rect(ix + 2.6, 10.6, ix + 7.6, 13.8)
		root.add_child(cell)
		var ic := _icon(cell, it[0], it[2], 24)
		ic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		ic.size = Vector2(24, 24)
		var nm: String = it[1]
		_press(root, [ix, 9.4, ix + 10.2, 15.0], func(): _open_named(nm))
		ix += 11.4

	# ٤) بار الموسم (CoD TIER 1 SEASON 1)
	_box(root, [48.5, 9.4, 98, 15.0], CARD, GOLD, 12, 2)
	_lab(root, [50, 9.4, 97, 15.0], _ar("الموسم %d · المستوى %d/%d · %d/%d" % [_season_number(), lvl, _season_max_level(), into, _xpl]), 17, GOLD_L, HORIZONTAL_ALIGNMENT_CENTER)
	_press(root, [48.5, 9.4, 98, 15.0], func(): _open_season())

	# ٥) أوضاع اللعب — صف فوق زر البدء
	var modes := [["سريعة", "٤×٤"], ["بقاء", _ar_num(_players_cap()) + " لاعب"], ["تدريب", "بوتات"]]
	var mx := 2.0
	for m in modes:
		_box(root, [mx, 75.6, mx + 31.0, 82.6], Color(0.08, 0.08, 0.11, 0.92), Color("2a3348"), 12, 2)
		_lab(root, [mx + 1.5, 76.0, mx + 29.5, 79.2], str(m[0]), 19, TXT, HORIZONTAL_ALIGNMENT_CENTER)
		_lab(root, [mx + 1.5, 79.2, mx + 29.5, 82.2], str(m[1]), 14, Color("8b97ad"), HORIZONTAL_ALIGNMENT_CENTER)
		var mtxt: String = str(m[0])
		_press(root, [mx, 75.6, mx + 31.0, 82.6], func(): _toast("الوضع: " + mtxt))
		mx += 33.0

	# ٦) لوحة العتاد
	_box(root, [2, 83.2, 98, 88.2], Color(0.08, 0.08, 0.11, 0.92), Color("2a3348"), 12, 2)
	_lab(root, [3.5, 83.4, 20, 88.0], "العتاد", 15, GOLD_L)
	var lo := _loadout()
	var slots := [lo[0], lo[1], lo[2], lo[3]]
	var sx := 21.0
	for sl in slots:
		_box(root, [sx, 83.8, sx + 17.5, 87.6], Color("0f1420"), Color("2a3348"), 8, 1)
		_lab(root, [sx, 83.8, sx + 17.5, 87.6], sl, 13, Color("8b97ad"), HORIZONTAL_ALIGNMENT_CENTER)
		sx += 19.0

	# ٧) زر البدء (PUBG ٣-١٨٪ × ٧٩-٩٠٪)
	_box(root, [2, 89.0, 57, 95.4], GOLD, GOLD_L, 16, 2)
	var sph := _rect(50.0, 90.6, 55.5, 94.0)
	root.add_child(sph)
	var spi := _icon(sph, "play", INK, 24)
	spi.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_lab(root, [4, 89.0, 55, 95.4], "ابدأ المباراة", 27, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_press(root, [2, 89.0, 57, 95.4], func(): _start_offline())

	# ٨) المتجر
	_box(root, [59, 89.0, 98, 95.4], CARD, GOLD, 16, 2)
	var sth := _rect(93.0, 90.6, 97.0, 94.0)
	root.add_child(sth)
	var sti := _icon(sth, "store", GOLD_L, 22)
	sti.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_lab(root, [61, 89.0, 93, 95.4], "المتجر", 22, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	_press(root, [59, 89.0, 98, 95.4], func(): _open_store())

	# ٩) شريط تلميحات (Fortnite)
	_lab(root, [2, 96.0, 98, 99.2], "اختر وضع · المتجر · العتاد · الإعدادات", 13, Color("6f7b91"), HORIZONTAL_ALIGNMENT_CENTER)

	# ١٠) توست
	toast = _lab(root, [6, 40, 94, 46], "", 20, GOLD_L, HORIZONTAL_ALIGNMENT_CENTER)

var _diag_n := 0
func _process(_d: float) -> void:
	# 27-12: الأنيميشن بلاير جوه الـSubViewport مش بيتقدّم لوحده. بنتقدّمه هنا
	# بلا أي شرط — مفيش اعتماد على _hero_is_army ولا على _skel.
	if anim != null:
		if anim.callback_mode_process != AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			anim.callback_mode_process = AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if anim.is_playing():
			anim.advance(_d)
	_diag_n += 1
	if _hero_ap != null and is_instance_valid(_hero_ap) and _hero_ap.is_playing():
		_hero_ap.advance(_d)
	if true:
		print("HERO_AP f=", _diag_n, " valid=", is_instance_valid(_hero_ap),
			" t=", (snappedf(_hero_ap.current_animation_position, 0.01) if is_instance_valid(_hero_ap) else -1.0),
			" playing=", (_hero_ap.is_playing() if is_instance_valid(_hero_ap) else false))
	if false and anim != null and _diag_n % 10 == 0:
		print("HERO_ANIM f=", _diag_n, " cur=", anim.current_animation, " t=", snappedf(anim.current_animation_position, 0.01), " playing=", anim.is_playing())
	if false:
		if true:
			var b := _bone_by_norm(_skel, "LeftArm")
			print("HERO_DIAG f=", _diag_n, " t=", snappedf(anim.current_animation_position, 0.01),
				" playing=", anim.is_playing(), " bone=", b,
				" pose=", (_skel.get_bone_pose_rotation(b) if b >= 0 else Quaternion()))
	if soldier != null and not _hero_is_army and not _stance_ready:
		if _skel == null:
			for x in soldier.find_children("*", "Skeleton3D", true, false):
				_skel = x
				break
		_stance_frames += 1
		if _stance_frames == 20:
			_stance_search()
	if _stance_ready and _skel != null:
		for bi in _stance_q.keys():
			_skel.set_bone_pose_rotation(bi, (_stance_q[bi] as Quaternion) * _skel.get_bone_pose_rotation(bi))
	if _gun != null and soldier != null:
		if _skel == null:
			for x in soldier.find_children("*", "Skeleton3D", true, false):
				_skel = x
				break
		var lh := _find_hand(_skel, "L")
		var rh := _find_hand(_skel, "R")
		if _skel != null and lh >= 0 and rh >= 0:
			var lw: Vector3 = (_skel.global_transform * _skel.get_bone_global_pose(lh)).origin
			var rw: Vector3 = (_skel.global_transform * _skel.get_bone_global_pose(rh)).origin
			var hw: Vector3 = (lw + rw) * 0.5
			var fwd: Vector3 = (lw - rw).normalized()
			var up: Vector3 = Vector3.UP
			var right: Vector3 = fwd.cross(up).normalized()
			up = right.cross(fwd).normalized()
			var b := Basis(right, up, -fwd)
			# أطول ضلع في السلاح يترصّ على اتجاه النظر
			var along := "x"
			if _gun_native.y >= _gun_native.x and _gun_native.y >= _gun_native.z:
				along = "y"
			elif _gun_native.z >= _gun_native.x and _gun_native.z >= _gun_native.y:
				along = "z"
			if along == "x":
				b = b * Basis(Vector3.UP, -PI / 2.0)
			elif along == "y":
				b = b * Basis(Vector3.RIGHT, PI / 2.0)
			_gun.global_transform = Transform3D(b.scaled(Vector3(_gun_scale, _gun_scale, _gun_scale)), hw + up * 0.02)
	if _gun != null and soldier != null and _dbg_frames < 40:
		_dbg_frames += 1
		if _dbg_frames == 38:
			var skel: Skeleton3D = null
			for x in soldier.find_children("*", "Skeleton3D", true, false):
				skel = x
				break
			var hw := Vector3.ZERO
			if skel != null and _hand_bone >= 0:
				hw = (skel.global_transform * skel.get_bone_global_pose(_hand_bone)).origin
			print("LOBBY_DESIGN gun_world=", _gun.global_position, " hand_world=", hw,
				" dist=", snappedf(_gun.global_position.distance_to(hw), 0.001),
				" visible=", _gun.is_visible_in_tree())

func _toast(s: String) -> void:
	if toast == null:
		return
	toast.text = s
	toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(toast, "modulate:a", 0.0, 0.6)

func _open_named(title: String) -> void:
	match title:
		"المهام":
			_open_missions()
		"المتجر":
			_open_store()
		"الأصدقاء":
			_open_friends()
		"الإعدادات":
			_open_settings()
		"الموسم":
			_open_season()
		"البريد":
			_open_mail()

func _open(title: String, rows: Array) -> void:
	if overlay != null and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = _rect(0, 0, 100, 100)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	overlay.add_child(dim)
	var pan := _box(overlay, [4, 16, 96, 84], Color("111119"), GOLD, 20, 2)
	var t := _text(pan, title, 30, GOLD_L, HORIZONTAL_ALIGNMENT_CENTER)
	t.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	t.size = Vector2(pan.size.x, 44)
	var list := VBoxContainer.new()
	list.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	list.offset_top = 54
	list.offset_left = 14
	list.offset_right = -14
	list.offset_bottom = -70
	list.add_theme_constant_override("separation", 8)
	pan.add_child(list)
	for r in rows:
		var l := Label.new()
		l.text = str(r)
		l.add_theme_font_size_override("font_size", 21)
		l.add_theme_color_override("font_color", TXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(l)
	var close := _box(overlay, [30, 86, 70, 92], Color("1d2330"), Color("3a4356"), 14, 2)
	var cl := _text(close, "إغلاق", 22, TXT, HORIZONTAL_ALIGNMENT_CENTER)
	cl.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_press(overlay, [30, 86, 70, 92], func(): overlay.queue_free())

func _open_missions() -> void:
	var c := load_profile()
	var rows := ["— مهام يومية —"]
	for m in _daily_rows():
		var have := int(c.get_value("daily", m[0], 0))
		var _lbl: String = (m[1] % m[2]) if "%d" in String(m[1]) else String(m[1])
		rows.append(_ar("%s  ·  %d/%d  ·  +%d" % [_lbl, mini(have, m[2]), m[2], m[3]]))
	rows.append("— مهام أسبوعية —")
	for m in _weekly_rows():
		var have2 := int(c.get_value("weekly", m[0], 0))
		var _lbl2: String = (m[1] % m[2]) if "%d" in String(m[1]) else String(m[1])
		rows.append(_ar("%s  ·  %d/%d  ·  +%d" % [_lbl2, mini(have2, m[2]), m[2], m[3]]))
	rows.append("")
	rows.append("مضاعف الخبرة: %s" % ("مفعّل اليوم ×٢" if double_xp() else "الجمعة والسبت"))
	_open("المهام", rows)

func _open_store() -> void:
	var c := load_profile()
	var coins := int(c.get_value("me", "coins", 0))
	var rows := [_ar("رصيدك: %d عملة" % coins), ""]
	var _sk2 := _skins()
	for i in _sk2.size():
		var s: Array = _sk2[i]
		var owned := int(c.get_value("me", "skin", 0)) == i
		rows.append("%s  ·  %s" % [s[0], "مُختار" if owned else _ar("%d عملة" % s[2])])
	rows.append("")
	rows.append("الأسعار بالعملة، والشراء بيتخصم من رصيدك فورًا.")
	_open("المتجر", rows)

func _open_friends() -> void:
	var rows := ["قائمة الأصدقاء من Nakama."]
	if Engine.has_singleton("Nakama"):
		rows.append("متصل بالسيرفر.")
	else:
		rows.append("الخادم غير متصل في هذه الجلسة — ستبقى القائمة فارغة حتى يعمل Nakama.")
	rows.append("")
	rows.append("لا يوجد أصدقاء مضافون حتى الآن.")
	_open("الأصدقاء", rows)

func _open_mail() -> void:
	var rows := ["— صندوق البريد —"]
	var _dl := _daily_login()
	rows.append(_ar("هدية الدخول اليومية: %d عملة" % (int(_dl["coins_per_day"]) * mini(int(load_profile().get_value("me", "streak", 1)), int(_dl["max_streak_days"])))))
	rows.append(_ar("أيام متتالية: %d" % int(load_profile().get_value("me", "streak", 0))))
	rows.append("")
	rows.append("لا توجد رسائل أخرى.")
	_open("البريد", rows)

func _open_season() -> void:
	var c := load_profile()
	var _lp := _level_from_xp(int(c.get_value("me", "xp", 0)))
	var _xpl: int = _lp["need"]
	var into: int = _lp["into"]
	var rows := [_ar("الموسم %d" % _season_number()), _ar("المستوى الحالي: %d/%d" % [_lp["level"], _season_max_level()])]
	rows.append(_ar("التقدم: %d / %d XP · السقف %d" % [into, _xpl, _season_max_level()]))
	rows.append("")
	rows.append("مكافأة المستوى: ١٠٠ عملة + لون زي.")
	_open("الموسم", rows)

func _open_settings() -> void:
	var c := load_profile()
	var rows := []
	rows.append("الجودة: %s" % ["منخفضة", "متوسطة", "عالية"][int(c.get_value("set", "quality", 1))])
	rows.append(_ar("الموسيقى: %d%%" % int(float(c.get_value("set", "Music", 0.8)) * 100)))
	rows.append(_ar("المؤثرات: %d%%" % int(float(c.get_value("set", "SFX", 0.8)) * 100)))
	rows.append(_ar("الحساسية: %.2f" % float(c.get_value("set", "sens", 1.0))).replace(".", "٫"))
	rows.append("")
	rows.append("التحكم بيتحفظ في ملف الحساب على الجهاز.")
	_open("الإعدادات", rows)

func _loadout() -> Array:
	var c := load_profile()
	var primary := str(c.get_value("loadout", "primary", "بندقية هجومية"))
	var side := str(c.get_value("loadout", "sidearm", "مسدس"))
	var armor := int(c.get_value("loadout", "armor", 1))
	var helm := int(c.get_value("loadout", "helmet", 1))
	return [primary, side, _ar("سترة %d" % armor), _ar("خوذة %d" % helm)]

func _start_offline() -> void:
	play_offline.emit()
	print("LOBBY_DESIGN play_offline")

func _start_online(ip: String) -> void:
	play_online.emit(ip)
	print("LOBBY_DESIGN play_online ip=", ip)

func open() -> void:
	visible = true
