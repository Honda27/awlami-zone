extends Node3D
const DiagLog = preload("res://scripts/diag_log.gd")
const RunLog = preload("res://scripts/run_log.gd")
var _perf_on := false
var _perf_last := 0
# 27-12: الدلتا الحقيقية للفريم (ثانية من الساعة) — كل مؤقت في الماتش بيتغذى منها،
# وdelta بتاع المحرك فاضل للحركة بس (move_and_slide وlerp).
var _wdt := 0.0
var _wall_last_ms := 0
var _spectate_until_ms := 0
var _reset_until_ms := 0
# ٣٠-١٢: عربية واحدة على الخريطة بتتسوق + عدّاد الفيزياء بالمسافة
var car: VehicleBody3D = null
var _car_mod = null
var _car_in := false
var _car_t := 0.0
var _car_best := 0.0
var _car_start := Vector3.ZERO
var teams_active := false
var _team_n := 1
var _lod_enablers := 0
var _lod_bodies := 0


func _wall_dt() -> float:
	var now := Time.get_ticks_msec()
	if _wall_last_ms == 0:
		_wall_last_ms = now
		return 0.0
	var d := float(now - _wall_last_ms) / 1000.0
	_wall_last_ms = now
	return d
# أولامي زون - BY HONDA

const Player = preload("res://scripts/player.gd")
const World = preload("res://scripts/world.gd")
const Env = preload("res://scripts/env.gd")
const Menu = preload("res://scripts/menu.gd")
const Bot = preload("res://scripts/bot.gd")
const Hud = preload("res://scripts/hud.gd")
const FusionConfig = preload("res://scripts/fusion_config.gd")
const GameClock = preload("res://scripts/game_clock.gd")

# ٢٨-١٢: بحيرة وسط الخريطة الجديدة — منخفض ناعم + سطح مية
const LAKE_C := Vector2(-380.0, 380.0)
const LAKE_R := 130.0
const LAKE_DEPTH := 11.0
const LAKE_WATER_Y := -3.0
var HALF: float = 1035.0  # من data/zone_modes.json (map.world_size_m / 2)
const Field = preload("res://scripts/terrain_field.gd")
var bot_count := 29  # ٢٩-١٢: من data/zone_modes.json (match_players - 1)، والـfallback ٢٩ = ٣٠ لاعب
# ٢٩-١٢: القيم الافتراضية احتياطي فقط — الشغال من data/zone_modes.json (formats[].circles.table).
const RADII_DEFAULT = [650.0, 430.0, 260.0, 140.0, 55.0, 12.0, 3.0]
var RADII: Array = RADII_DEFAULT.duplicate()
var ZONE_TABLE: Array = []
# ٢٩-١٢ (main): ضرر كل مرحلة صحة/ث — من جدول الداتا. مصدر واحد، وZONE_DPS بقى legacy.
var ZONE_DMG: Array = []
var ZONE_TOTAL_S := 0
var ZONE_DMG_MIN := 0.0
var ZONE_DMG_MAX := 0.0
# 28-12 (main): كان ٥٠+٤٠ — الماتش بيفضل ساكت لحد t=١٢٠ والموت كله في الآخر.
const WAIT_TIME = 30.0
# ٣٠-١٢ (عيب ١٧): الجدول الثابت (٦٩٠ ث) اتشال — الانتظار بقى من جدول النمط في الداتا.
const SHRINK_TIME = 35.0
# 27-12 (main): ضرر الزون — نسبة من الصحة القصوى (١٠٠) كل ثانية، لكل مرحلة.
# 28-12 (main): كانت [0.5, 1, 2, 4, 7, 12] = ٥٠ صحة/ث في أول مرحلة — اللي بره الدايرة
# بيموت في ثانيتين. بقت منحنى باتل رويال: ١ · ٢ · ٥ · ١٠ · ٢٠ · ٤٠ صحة/ث.
# ٢٩-١٢ (main): LEGACY — مش مستخدم. المصدر الوحيد بقى data/zone_modes.json → ZONE_DMG.
# ٢٩-١٢ (main ٩:١٥): الاحتياطي لازم يطابق الجدول المتفق عليه ٨ مراحل: ١·١·١·٢·٣·٥·٧·١١ صحة/ث.
# (القديم كان ٦ قيم ١·٢·٥·١٠·٢٠·٤٠ — سلم تاني خالص.) القيمة نسبة من ١٠٠ صحة، والكود بيضربها ×١٠٠.
# ×100 في main.gd:5790 (100.0 * ZONE_DPS[...]) — متشيلهاش. الرقم لوحده بيقرا أضعف ١٠٠ مرة.
const ZONE_DPS = [0.01, 0.01, 0.01, 0.02, 0.03, 0.05, 0.07, 0.11]

var noise = FastNoiseLite.new()
const XPRules = preload("res://scripts/xp_rules.gd")
var house_spots = []
var player
# ٢٩-١٢: إحصائيات الماتش اللي شاشة النتيجة بتعرضها — بتتحسب أثناء اللعب.
var dmg_dealt := 0.0
var dist_m := 0.0
var loot_n := 0
var _last_pp := Vector3.INF
# 29-12: الأنماط والتحديات — مربوطة في main، والأرقام كلها من data/zone_modes.json.
var mode_rules = null
var director = null
var chal_tracker = null
var chal_rewards = null
var rp_delta := 0
var _dist_acc := 0.0
var _last_pos := Vector3.ZERO
var _dist_started := false
var _land_clamped := false
var _chal_done: Array = []
var hud

# 26-12 (main ١:٥٠ م): `hud` بيكون Nil وقت بدء الماتش، فكل نداء عليه بيرمي
# "Nonexistent function 'say' in base 'Nil'" مرة كل تشغيل. الحماية هنا مرة واحدة
# بدل ما تتكرر قبل كل نداء. مفيش حذف لأي رسالة — الرسالة بتتنفذ لما hud يبقى موجود.
func _say(t: String) -> void:
	if hud != null:
		hud.say(t)


func _feed_add(t: String) -> void:
	if hud != null:
		hud.feed_add(t)
var plane
var fighters = []
var loot = []
var crates = []
var shot_sounds = {}
var loot_seq = 0
# ٢٩-١٢: جدول الغنائم الواحد — الأصناف وأوزانها وصناديقه ونقاط ظهوره من ملف واحد.
const LootTable = preload("res://scripts/loot/loot_table.gd")
var loot_tbl = null
var loot_titles := {}
var loot_plan_stats := {}
var chests_opened := 0
var info_label
var over = false
var match_time := 0.0
var won = false
var place = 0

var zone_center = Vector2.ZERO
var zone_radius = RADII[0]
var next_center = Vector2.ZERO
var zone_stage = 0
var zone_timer = WAIT_TIME  # بيتظبط من جدول النمط بعد _load_zone_cfg()
var shrinking = false
var from_center = Vector2.ZERO
var from_radius = RADII[0]
var zone_wall
var spectate_target = null
var spec_cam: Camera3D = null
var airdrop_timer = 60.0
var mats = {}
var world
var _boot_ms := 0
var _load_last_ms := 0
var _load_last_name := ""
var env_node
var menu


# 22-12: نقاط اللعب — عملة متجر الأسلحة، بتتخزن على الجهاز (مش فلوس)
var points := 0
var chests := 0
const PTS_KILL := 15
const PTS_PLACE := [0, 120, 80, 55, 35, 20]
const PTS_PATH := "user://awlami_points.json"
var _place_awarded := false
var _match_recorded := false


# ===== بند ١٥ (قايمة هوندا): حفظ التقدم =====
# كان بيحفظ `points` بس. دلوقتي بيحفظ المستوى والخبرة والماتشات والقتلات والانتصارات،
# وكلها بتتحمّل عند فتح اللعبة وبتتكتب عند نهاية الماتش.
var level := 1
var xp := 0
var matches := 0
var wins := 0
var total_kills := 0
# ٢٩-١٢: أحسن مركز (١ = الأول). ٠ = مفيش ماتش لسه — بيتحول لأول مركز حقيقي.
var best_place := 0
var XP_PER_LEVEL: int = 120  # مش مقروء من zone_modes — الرقم من scripts/xp_rules.gd (zone_season.json)

# ٢٩-١٢ (main ١٠:١٣): الموسم بقى ملف. السقف والمنحنى وقاعدة مكافأة الماتش كلهم في
# data/zone_season.json — مفيش رقم مطبوع هنا، وأي تعديل بيبقى في سطر واحد.
const SEASON_PATH := "res://data/zone_season.json"
var _season_cache: Dictionary = {}


func _season_cfg() -> Dictionary:
	if not _season_cache.is_empty():
		return _season_cache
	if FileAccess.file_exists(SEASON_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SEASON_PATH))
		if typeof(d) == TYPE_DICTIONARY:
			_season_cache = d
	return _season_cache


func season_max_level() -> int:
	# ٢٩-١٢: الرقم والسقف بقوا من scripts/xp_rules.gd — نفس اللي اللوبي بيقراه.
	return XPRules.max_level()


func xp_need(level_now: int) -> int:
	return XPRules.need(level_now)


# XP الماتش = مكافأة المركز + ١٥ × القتلات، بسقف ٢٥٠. الأرقام من xp_rules.
func match_xp(place_now: int, kills_now: int) -> int:
	var r: Dictionary = _season_cfg().get("xp_rules", {})
	var bonus := 10
	for row in r.get("placement", []):
		if typeof(row) == TYPE_DICTIONARY and place_now >= int(row.get("from", 0)) and place_now <= int(row.get("to", 9999)):
			bonus = int(row.get("xp", bonus))
			break
	var total: int = bonus + kills_now * int(r.get("per_kill", 15))
	return clampi(total, 0, int(r.get("max_per_match", 250)))



func load_points():
	var f := FileAccess.open(PTS_PATH, FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		f.close()
		if d is Dictionary:
			points = int(d.get("points", 0))
			chests = int(d.get("chests", 0))
			level = int(d.get("level", 1))
			xp = int(d.get("xp", 0))
			matches = int(d.get("matches", 0))
			wins = int(d.get("wins", 0))
			total_kills = int(d.get("total_kills", 0))
			best_place = int(d.get("best_place", 0))
	print("SEASON max_level=", season_max_level(), " xp_need(L1)=", xp_need(1))
	# ٢٩-١٠: المحفظة هي المصدر لو فيها تقدم — والملف القديم احتياطي/ترحيل.
	if SaveSystem.xp() > 0 or SaveSystem.level_saved() > 0:
		xp = SaveSystem.xp()
		level = SaveSystem.level_saved()
		print("PROGRESS source=SaveSystem xp=", xp, " level=", level)
	print("PROGRESS loaded points=", points, " level=", level, " xp=", xp, " matches=", matches, " wins=", wins, " kills=", total_kills, " best_place=", best_place)


func save_points():
	var f := FileAccess.open(PTS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"points": points, "chests": chests, "level": level, "xp": xp,
			"matches": matches, "wins": wins, "total_kills": total_kills,
			"best_place": best_place}))
		f.close()


# 23-12 (بند ٧٣): آخر XP مكتسب — بيتعرض في شاشة نهاية الماتش
var last_xp_gain := 0
var rp_at_start := -1  # ٢٩-١٢: نقاط الرتبة وقت بداية الماتش — عشان «تغيّر التير»


func add_xp(n: int) -> void:
	last_xp_gain = n
	var _cap := season_max_level()
	if level >= _cap:
		# سقف الموسم: الخبرة بتقف عند آخر مستوى — مفيش تضخم بعد كده.
		xp = mini(xp, xp_need(level) - 1)
		save_points()
		print("XP_CAP level=", level, " (max_level=", _cap, ") gained_ignored=", n)
		return
	xp += n
	while level < _cap and xp >= xp_need(level):
		xp -= xp_need(level)
		level += 1
		print("LEVEL_UP ", level, " need_next=", xp_need(level))
	if level >= _cap:
		xp = mini(xp, xp_need(level) - 1)
		print("LEVEL_MAX ", level)
	save_points()
	# ٢٩-١٠ (main ١١:١٦): XP والمستوى كمان في المحفظة — مسح الملف القديم مايضيّعش المستوى.
	SaveSystem.set_progress(xp, level, "add_xp")
	print("PROGRESS xp+", n, " level=", level, " xp=", xp)


func record_match(kills_now: int, won: bool, place_now: int = 0) -> void:
	# 23-12 (بند ١٠٥): كل ماتش بيدي صندوق — بيتحفظ مع التقدم
	chests += 1
	matches += 1
	total_kills += kills_now
	if won:
		wins += 1
	# ٢٩-١٢: كان 120/40+10×قتلات — بقى من xp_rules (مركز + ١٥×قتلة، سقف ٢٥٠).
	var _mx := match_xp(place_now if place_now > 0 else (1 if won else 99), kills_now)
	add_xp(_mx)
	save_points()
	print("XP match place=", place_now, " kills=", kills_now, " xp=", _mx, " level=", level, " xp_in_level=", xp, "/", xp_need(level))
	print("PROGRESS match_done matches=", matches, " wins=", wins, " kills_total=", total_kills)


func add_points(n: int, why: String):
	points += n
	save_points()
	print("POINTS +", n, " (", why, ") total=", points)
	if hud != null:
		_say("+" + _ar_num(n) + " نقطة · المجموع " + _ar_num(points))


func _ar_num(n: int) -> String:
	var s2 := str(n)
	var out := ""
	for ch in s2:
		var i := "0123456789".find(ch)
		out += "٠١٢٣٤٥٦٧٨٩"[i] if i >= 0 else ch
	return out


# 23-12: كادر الـHUD — بيستنى اللاعب يتحط على الأرض وبعدين يصوّر ويخرج.
func _closeshot() -> void:
	# 24-12 (main ٧:٠٦): تحت xvfb الفريم ~١ ثانية، فانتظار النزول لوحده ٧٠ ثانية.
	# مع --fastshot بننزّل اللاعب فورًا ونسقّف الانتظار على ٦٠ فريم.
	if OS.get_cmdline_user_args().has("--fastshot") and player != null and player.has_method("jump_from_plane"):
		player.jump_from_plane()
	var _w := 0
	for i in (60 if OS.get_cmdline_user_args().has("--fastshot") else 900):
		await get_tree().process_frame
		_w = i
		if player != null and player.is_on_floor():
			break
	if player != null:
		print("CLOSEDBG waited=", _w, " pos=", player.global_position, " on_floor=", player.is_on_floor(), " armfix=", not OS.get_cmdline_user_args().has("--noarmfix"))
	if player == null:
		print("CLOSE no player")
		preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:174")
		return
	# 24-12 (main ٧:٠٣): مقارنة الإضاءة كانت غلط — كل رن بيولد اللاعب في مكان مختلف
	# (القديم z=-7.3 والجديد z=49.5). بقى فيه موضع ثابت للمقارنة.
	for _pa3 in OS.get_cmdline_user_args():
		if _pa3.begins_with("--fixpos="):
			var _xz: PackedStringArray = _pa3.substr(9).split(",")
			if _xz.size() == 2:
				var _fx: float = float(_xz[0])
				var _fz: float = float(_xz[1])
				player.global_position = Vector3(_fx, height_at(_fx, _fz) + 1.2, _fz)
				player.velocity = Vector3.ZERO
				for _k in 6:
					await get_tree().process_frame
				print("FIXPOS set=", player.global_position, " on_floor=", player.is_on_floor())
	# 24-12 (دمج): --asm بعد ما اللاعب يتولد ويستقر — مسار --closeshot هو الوحيد اللي بيضمن ده
	if OS.get_cmdline_user_args().has("--asm"):
		await _asm_shot()
	# 24-12 (main ٣:٣٧): كادر اللعبة بورتريه ٣٩٠×٨٤٤ — بنضبط حجم النافذة هنا
	# (زي --hudshot) عشان البكسل المقاس في الكادر يطابق بكسلات اللعبة الحقيقية.
	# 24-12 (main ٧:٤٣): --win=WxH كان بيتجاهَل في مسار الكادر (كان متقرأ في مسار تاني بس).
	var _win_arg := ""
	for _wa2 in OS.get_cmdline_user_args():
		if _wa2.begins_with("--win="):
			_win_arg = _wa2.substr(6)
	if _win_arg != "":
		var _wh2: PackedStringArray = _win_arg.split("x")
		if _wh2.size() == 2:
			get_window().size = Vector2i(int(_wh2[0]), int(_wh2[1]))
			await get_tree().process_frame
			print("WINSIZE closeshot win=", get_window().size, " viewport=", get_viewport().get_visible_rect().size)
	elif not OS.get_cmdline_user_args().has("--keepres"):
		await _portrait()
	# 24-12 (main ١٢:٤٢): جرد الميشات الغامقة/بدون تكستشر في الشجرة كلها — اسم + مسار + سطوع.
	if OS.get_cmdline_user_args().has("--matdump"):
		var _n := 0
		for _mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var _m := _mi as MeshInstance3D
			if _m.mesh == null:
				continue
			for _si in _m.mesh.get_surface_count():
				var _sm = _m.get_surface_override_material(_si)
				if _sm == null:
					_sm = _m.material_override
				if _sm == null:
					_sm = _m.mesh.surface_get_material(_si)
				var _alb := Color(1, 1, 1)
				var _hastex := false
				var _nm := ""
				if _sm is StandardMaterial3D:
					_alb = (_sm as StandardMaterial3D).albedo_color
					_hastex = (_sm as StandardMaterial3D).albedo_texture != null
					_nm = (_sm as StandardMaterial3D).resource_name
				var _lum := 0.2126 * _alb.r + 0.7152 * _alb.g + 0.0722 * _alb.b
				if _lum < 0.25:
					_n += 1
					print("MATDARK path=", str(_m.get_path()), " surf=", _si, " mat=", _nm, " albedo=", _alb, " lum=", snappedf(_lum, 0.001), " tex=", _hastex, " visible=", _m.is_visible_in_tree())
		print("MATDARK total=", _n)
	# 24-12: جرد الأجسام الضخمة/الرفيعة الطويلة — عشان نعرف مين بيعمل الشريحة
	# الرمادية والمكعب البني اللي ظهروا في كادر main ٢:٣٣.
	if OS.get_cmdline_user_args().has("--bigdump"):
		var _big: Array = []
		for _mi2 in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var _m2 := _mi2 as MeshInstance3D
			if _m2.mesh == null or not _m2.is_visible_in_tree():
				continue
			var _a2: AABB = _m2.global_transform * _m2.mesh.get_aabb()
			var _sz2 := _a2.size
			var _tall: bool = _sz2.y > 2.5 and maxf(_sz2.x, _sz2.z) < 1.6
			var _huge: bool = _sz2.x * _sz2.y * _sz2.z > 60.0
			if not (_tall or _huge):
				continue
			var _alb2 := Color(1, 1, 1)
			var _tex2 := false
			var _sm2 = _m2.get_surface_override_material(0)
			if _sm2 == null:
				_sm2 = _m2.material_override
			if _sm2 == null:
				_sm2 = _m2.mesh.surface_get_material(0)
			if _sm2 is StandardMaterial3D:
				_alb2 = (_sm2 as StandardMaterial3D).albedo_color
				_tex2 = (_sm2 as StandardMaterial3D).albedo_texture != null
			_big.append([_sz2.x * _sz2.y * _sz2.z, str(_m2.get_path()), _a2.position, _sz2, _alb2, _tex2, "tall" if _tall else "huge"])
		_big.sort_custom(func(a, b): return a[0] > b[0])
		print("BIGDUMP n=", _big.size())
		for _i3 in mini(24, _big.size()):
			var _r: Array = _big[_i3]
			print("BIG kind=", _r[6], " path=", _r[1], " pos=", _r[2], " size=", _r[3], " albedo=", _r[4], " tex=", _r[5])
	# 24-12: كاميرا على العربية — دليل على الخامة بعد التعديل.
	if OS.get_cmdline_user_args().has("--carshot") and vehicles.size() > 0:
		var _ci := 0
		for _a in OS.get_cmdline_user_args():
			if _a.begins_with("--car="):
				_ci = int(_a.substr(6))
		_ci = clampi(_ci, 0, vehicles.size() - 1)
		var _v = vehicles[_ci]
		var _vp: Vector3 = (_v as Node3D).global_position
		var _we := get_tree().root.find_child("WorldEnvironment", true, false)
		if _we != null and (_we as WorldEnvironment).environment != null:
			(_we as WorldEnvironment).environment.fog_enabled = false
			print("CARSHOT fog_off=true")
		var _c := Camera3D.new()
		get_tree().root.add_child(_c)
		_c.global_position = _vp + Vector3(0.0, 3.2, 7.0)
		_c.look_at(_vp + Vector3(0, 0.9, 0), Vector3.UP)
		_c.fov = 55.0
		var _ab := AABB()
		var _first := true
		for _mm2 in (_v as Node3D).find_children("*", "MeshInstance3D", true, false):
			var _mi2 := _mm2 as MeshInstance3D
			if _mi2.mesh == null:
				continue
			var _bb: AABB = _mi2.global_transform * _mi2.get_aabb()
			if _first:
				_ab = _bb
				_first = false
			else:
				_ab = _ab.merge(_bb)
		print("CARSHOT aabb_pos=", _ab.position, " aabb_size=", _ab.size)
		_c.current = true
		var _nmesh := 0
		for _mm in (_v as Node3D).find_children("*", "MeshInstance3D", true, false):
			_nmesh += 1
		print("CARSHOT pos=", _vp, " cam=", _c.global_position, " dist=", snappedf(_c.global_position.distance_to(_vp), 0.01), " meshes=", _nmesh, " current=", _c.current)
		for _i in 6:
			await get_tree().process_frame
		await _drawn_frame()
		var _img: Image = get_viewport().get_texture().get_image()
		_img.save_png("/workspace/shots/car.png")
		print("CARSHOT saved /workspace/shots/car.png size=", _img.get_size())
		preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:304")
		return
	var rg = player.get("rig")
	var cam := get_viewport().get_camera_3d()
	var c3: Camera3D = null
	if rg != null:
		var mnode = rg.model_node
		var mpos := Vector3.ZERO
		var maabb := AABB()
		var vis := false
		if mnode != null:
			mpos = (mnode as Node3D).global_position
			vis = (mnode as Node3D).is_visible_in_tree()
			for mm in (mnode as Node3D).find_children("*", "MeshInstance3D", true, false):
				maabb = maabb.merge((mm as MeshInstance3D).global_transform * (mm as MeshInstance3D).get_aabb())
		print("CLOSEDBG model=", mnode != null, " vis=", vis, " mpos=", mpos, " aabb_pos=", maabb.position, " aabb_size=", maabb.size, " player_pos=", player.global_position)
		var hmn = rg.get("human_model")
		if hmn != null:
			print("CLOSEDBG human_model pos=", (hmn as Node3D).global_position, " scale=", (hmn as Node3D).scale, " vis=", (hmn as Node3D).is_visible_in_tree())
		var camg := get_viewport().get_camera_3d()
		if camg != null:
			print("CLOSEDBG cam pos=", camg.global_position, " fwd=", -camg.global_transform.basis.z)
	if rg != null and rg.skel != null and cam != null:
		var sk: Skeleton3D = rg.skel
		var li := sk.find_bone("mixamorig:LeftArm")
		var lh := sk.find_bone("mixamorig:LeftHand")
		var ri := sk.find_bone("mixamorig:RightArm")
		var rh := sk.find_bone("mixamorig:RightHand")
		var chest: Vector3 = player.global_position + Vector3(0, 1.2, 0)
		if li >= 0 and lh >= 0:
			var a: Vector3 = sk.global_transform * sk.get_bone_global_pose(li).origin
			var b: Vector3 = sk.global_transform * sk.get_bone_global_pose(lh).origin
			var d: Vector3 = (b - a).normalized()
			print("CLOSE left_arm_to_hand=", d.snapped(Vector3(0.01,0.01,0.01)), " deg_from_down=", snappedf(rad_to_deg(d.angle_to(Vector3.DOWN)), 0.1))
		if ri >= 0 and rh >= 0:
			var a2: Vector3 = sk.global_transform * sk.get_bone_global_pose(ri).origin
			var b2: Vector3 = sk.global_transform * sk.get_bone_global_pose(rh).origin
			var d2: Vector3 = (b2 - a2).normalized()
			print("CLOSE right_arm_to_hand=", d2.snapped(Vector3(0.01,0.01,0.01)), " deg_from_down=", snappedf(rad_to_deg(d2.angle_to(Vector3.DOWN)), 0.1))
		var fwd: Vector3 = -player.global_transform.basis.z
		# 23-12: الكاميرا اللي كانت بتتحرك هي كاميرا اللاعب نفسها، وسكربت اللاعب
		# بيرجّعها كل فريم — فالكادر كان بيطلع من عين اللاعب مش من قدامه.
		# كاميرا مستقلة بتتحط current كل فريم عشان محدش يرجّعها.
		c3 = Camera3D.new()
		c3.fov = 42.0
		get_tree().current_scene.add_child(c3)
		var aim_at: Vector3 = player.global_position + Vector3(0, 1.00, 0)
		c3.global_position = aim_at + fwd * 2.8 + Vector3(0, 0.10, 0)
		c3.look_at(aim_at, Vector3.UP)
		# 23-12: كاميرا اللعب ورا اللاعب، فالإيد اليمين والسلاح بيتحجبوا ورا الجسم.
		# --sideshot بيحط الكاميرا على يمين اللاعب نفسه عشان القبض على المقبض يبان.
		if OS.get_cmdline_user_args().has("--sideshot"):
			var rgt: Vector3 = player.global_transform.basis.x.normalized()
			# 23-12: السلاح بقى على الصدر مش على الحوض — الكاميرا بقت على مستوى ١٫٢٤ م.
			var hip: Vector3 = player.global_position + Vector3(0, 1.24, 0)
			c3.fov = 35.0
			c3.global_position = hip - rgt * 2.10 + fwd * 0.55
			c3.look_at(hip + fwd * 0.06, Vector3.UP)
			# 23-12: الهود بيغطي نص الكادر الجانبي — بيتشال وقت التصوير بس.
			if hud != null:
				hud.visible = false
			print("SIDECAM pos=", c3.global_position, " right=", rgt)
		# 23-12 (main ١١:٣٤): «متجيبش كادر غير لما القبض يبقى مظبوط» — محتاج كادر
		# مخصّص على الإيد نفسها بدل ما الإيد تطلع على حرف الكادر. الكاميرا ٦٠ سم
		# من عظمة الكف على ناحية اليمين، fov 30، ومتوجّهة على الكف بالظبط.
		# 23-12: عظام mixamorig مش موجودة في موديل UAL (أسماؤها Bip01)، فـrh كان -1
		# والكاميرا ما كانتش بتشتغل. بناخد عظمة الكف من الريج نفسه.
		var _hb: int = rg.hand_bone
		var _hs: Skeleton3D = rg.hand_skel if rg.hand_skel != null else sk
		# 23-12: كادر من ورا اللاعب (زي اللعب الحقيقي) — الكاميرا القدامية بتخلّي
		# الماسورة تبان ناحية المشاهد وده مش اللي بيتشوف في اللعب.
		if OS.get_cmdline_user_args().has("--backshot"):
			c3.fov = 60.0
			c3.global_position = player.global_position - fwd * 3.2 + Vector3(0, 1.55, 0)
			c3.look_at(player.global_position + Vector3(0, 1.15, 0) + fwd * 6.0, Vector3.UP)
			print("BACKCAM pos=", c3.global_position, " fwd=", fwd)
		if OS.get_cmdline_user_args().has("--handcam") and _hb >= 0 and _hs != null:
			var hw: Vector3 = (_hs.global_transform * _hs.get_bone_global_pose(_hb)).origin
			var rgt2: Vector3 = player.global_transform.basis.x.normalized()
			# 23-12: ٦٠ سم كانت جوّه الإيد نفسها — الكادر بقى ١٢٠ سم وfov 38
			c3.fov = 38.0
			# 23-12: الكاميرا كانت على ناحية الشمال (‎-rgt) فجسم السلاح بيغطي الإيد.
			# الإيد اليمين هي اللي ماسكة، فالكاميرا بقت على ناحية اليمين (+rgt).
			c3.global_position = hw + rgt2 * 1.20 + Vector3(0, 0.16, 0)
			# 24-12 (main ٣:٤٧): كاميرا من ناحية راحة الإيد — الكاميرا اليمين بتشوف ضهر
			# الإيد، فأي حاجة جوّه القبضة بتتخبى وراها. من ناحية الراحة السلاح يبان.
			if OS.get_cmdline_user_args().has("--handcam2"):
				c3.global_position = hw - rgt2 * 1.20 + Vector3(0, 0.16, 0)
			c3.look_at(hw, Vector3.UP)
			if hud != null:
				hud.visible = false
			print("HANDCAM pos=", c3.global_position, " hand=", hw)
			# 24-12: إسقاط النقاط المهمة على البكسل — عشان المقارنة مع الكادر تبقى رقم.
			if rg.gun != null:
				var _gw: Vector3 = rg.gun.global_transform * rg._gun_grip_local(rg.gun)
				print("PROJ wrist_px=", c3.unproject_position(hw).snapped(Vector2(1, 1)),
					" grip_px=", c3.unproject_position(_gw).snapped(Vector2(1, 1)),
					" gun_pos_px=", c3.unproject_position(rg.gun.global_position).snapped(Vector2(1, 1)),
					" vp=", get_viewport().get_visible_rect().size,
					" cam_d_m=", snappedf(c3.global_position.distance_to(hw), 0.01))
				# 24-12 (main ٣:٣٠): معايرة بالبكسل من الكاميرا الفعلية.
				# الهدف = مركز القبضة المرئي في فريم ٣٩٠×٨٤٤ (قاسه: ٢٤٣،٣٥٠).
				# 24-12: المعايرة بتشتغل بس بـ--pixcal — آخر تجربة حرّكت السلاح ناحية غلط،
				# فمش عايزها تشتغل تلقائيًا وتخرّب الحالة الأحسن.
				var _vp2 := get_viewport().get_visible_rect().size
				var _upp: float = 2.0 * c3.global_position.distance_to(hw) * tan(deg_to_rad(c3.fov) * 0.5) / _vp2.y
				var _target := Vector2(243.0 / 390.0 * _vp2.x, 350.0 / 844.0 * _vp2.y)
				var _dpx: Vector2 = _target - c3.unproject_position(hw)
				# 24-12: تحويل البكسل لعالم بـproject_position (أدق من ضرب الأساس — الأساس
				# طلع معكوس في المحور الأفقي والسلاح اتحرك ناحية غلط).
				var _depth: float = c3.global_position.distance_to(hw)
				var _shift_world: Vector3 = c3.project_position(_target, _depth) - hw
				var _bb2: Basis = (rg.hand_skel.global_transform * rg.hand_skel.get_bone_global_pose(rg.hand_bone)).basis.orthonormalized()
				if OS.get_cmdline_user_args().has("--pixcal"):
					rg._grip_offset_cm = _bb2.inverse() * _shift_world * 100.0
				print("PIXCAL2 units_per_px=", snappedf(_upp, 0.000001), " dpx=", _dpx.snapped(Vector2(0.1, 0.1)),
					" shift_cm=", (_shift_world * 100.0).snapped(Vector3(0.1, 0.1, 0.1)),
					" grip_offset_cm=", rg._grip_offset_cm.snapped(Vector3(0.1, 0.1, 0.1)))
		c3.current = true
		print("CLOSECAM pos=", c3.global_position, " target=", chest, " fwd=", fwd)
		# قياس الزاوية من البكسلات اللي هتترسم فعلاً (مش من البونز)
		var lsh: int = rg._arm_bone(sk, "Left")
		var lfo: int = rg._fore_bone(sk, "Left")
		var lha: int = rg._hand_bone(sk, "Left")
		if lsh >= 0 and lfo >= 0 and lha >= 0:
			var w_sh: Vector3 = sk.global_transform * sk.get_bone_global_pose(lsh).origin
			var w_fo: Vector3 = sk.global_transform * sk.get_bone_global_pose(lfo).origin
			var w_ha: Vector3 = sk.global_transform * sk.get_bone_global_pose(lha).origin
			var p_sh: Vector2 = c3.unproject_position(w_sh)
			var p_fo: Vector2 = c3.unproject_position(w_fo)
			var p_ha: Vector2 = c3.unproject_position(w_ha)
			var d1: Vector2 = p_fo - p_sh
			var d2: Vector2 = p_ha - p_fo
			print("CLOSEPIX shoulder=", p_sh, " elbow=", p_fo, " hand=", p_ha)
			print("CLOSEPIX upper_deg_from_horiz=", snappedf(rad_to_deg(atan2(absf(d1.y), absf(d1.x))), 0.1), " fore_deg_from_horiz=", snappedf(rad_to_deg(atan2(absf(d2.y), absf(d2.x))), 0.1), " hand_dx=", snappedf(absf(p_ha.x - p_sh.x), 0.1), " hand_dy=", snappedf(absf(p_ha.y - p_sh.y), 0.1))
		c3.current = true
		# 24-12 (main ٣:٣٧): حلقة معايرة بالبكسل على مساحة القبضة — الرقم هو الحكم، مش الصورة.
		if (OS.get_cmdline_user_args().has("--pixloop") or OS.get_cmdline_user_args().has("--pixmeasure")) and rg.gun != null and rg.hand_bone >= 0:
			var _hs2: Skeleton3D = rg.hand_skel if rg.hand_skel != null else sk
			var _hb2: int = rg.hand_bone
			var _vp3 := get_viewport().get_visible_rect().size
			var _spx: float = _vp3.y / 844.0
			var _prev_len := -1.0
			var _prev_d := Vector2.ZERO
			var _iters0: int = 4 if OS.get_cmdline_user_args().has("--pixloop") else 1
			if OS.get_cmdline_user_args().has("--gunprobe"):
				# 24-12: مقارنة مسار الربط اليدوي بمسار العظمة على فريمين متتاليين.
				await _drawn_frame()
				var _bx3: Transform3D = _hs2.global_transform * _hs2.get_bone_global_pose(_hb2)
				var _g0: Transform3D = rg.gun.global_transform
				var _loc3: Transform3D = _bx3.affine_inverse() * _g0
				print("PROBE attach gun_origin=", _g0.origin, " bone_origin=", _bx3.origin, " gun_scale=", _g0.basis.get_scale())
				rg._gun_local_fixed = _loc3
				rg._gun_fixed_on = true
				await _drawn_frame()
				var _bx4: Transform3D = _hs2.global_transform * _hs2.get_bone_global_pose(_hb2)
				var _g1: Transform3D = rg.gun.global_transform
				print("PROBE fixed gun_origin=", _g1.origin, " bone_origin=", _bx4.origin, " gun_scale=", _g1.basis.get_scale(), " origin_diff_cm=", snappedf(_g1.origin.distance_to(_g0.origin) * 100.0, 0.1), " bone_moved_cm=", snappedf(_bx4.origin.distance_to(_bx3.origin) * 100.0, 0.1))
				var _dlp: float = await _pixalign(rg, c3, _hs2, _hb2, _spx, 1, "PROBECHK")
				print("PROBE abs390=", snappedf(_dlp, 0.1))
				preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:464")
				return
			var _dl0: float = await _pixalign(rg, c3, _hs2, _hb2, _spx, _iters0, "PIXLOOP")
			print("GRIPOFFSET_FINAL cm=", rg._grip_offset_cm.snapped(Vector3(0.001, 0.001, 0.001)), " abs390=", snappedf(_dl0, 0.1))
			if OS.get_cmdline_user_args().has("--gunfixed"):
				# 24-12 (main ٤:٠٣): نثبّت التحويل في مساحة العظمة على الفريم الحلو،
				# وبعدين نقيس تاني بعد كذا فريم من الأنيميشن الطبيعي.
				var _hbx: Transform3D = _hs2.global_transform * _hs2.get_bone_global_pose(_hb2)
				rg._gun_local_fixed = _hbx.affine_inverse() * rg.gun.global_transform
				rg._gun_fixed_on = true
				var _lb: Basis = rg._gun_local_fixed.basis
				var _lo: Vector3 = rg._gun_local_fixed.origin
				# 24-12 (main ٤:٠٦): عنصر بعنصر — مش بنعتمد على شكل print الـBasis.
				print("LOCALNUM ", _lb.x.x, " ", _lb.x.y, " ", _lb.x.z, " ", _lb.y.x, " ", _lb.y.y, " ", _lb.y.z, " ", _lb.z.x, " ", _lb.z.y, " ", _lb.z.z, " ORIG ", _lo.x, " ", _lo.y, " ", _lo.z)
				# 24-12 (main ٤:١٠): الملف هو المصدر — بنكتب الـLOCAL JSON ونقراه تاني.
				var _arr := [_lb.x.x, _lb.x.y, _lb.x.z, _lb.y.x, _lb.y.y, _lb.y.z, _lb.z.x, _lb.z.y, _lb.z.z]
				var _js := JSON.stringify({"basis": _arr, "origin": [_lo.x, _lo.y, _lo.z]})
				var _d9 := DirAccess.open("res://")
				if _d9 != null and not _d9.dir_exists("data"):
					_d9.make_dir("data")
				var _f9 := FileAccess.open("res://data/gun_local.json", FileAccess.WRITE)
				if _f9 != null:
					_f9.store_string(_js)
					_f9.close()
					print("GUNLOCAL_WROTE ", _js)
				var _p9 = JSON.parse_string(FileAccess.get_file_as_string("res://data/gun_local.json"))
				var _rb := Basis.IDENTITY
				if typeof(_p9) == TYPE_DICTIONARY:
					var _b9: Array = _p9["basis"]
					_rb = Basis(Vector3(_b9[0], _b9[1], _b9[2]), Vector3(_b9[3], _b9[4], _b9[5]), Vector3(_b9[6], _b9[7], _b9[8]))
				# Godot 4: مفيش get_column — بنقارن عنصر بعنصر.
				var _df: float = maxf(maxf(maxf(absf(_rb.x.x - _lb.x.x), absf(_rb.x.y - _lb.x.y)), absf(_rb.x.z - _lb.x.z)),
					maxf(absf(_rb.y.x - _lb.y.x), maxf(absf(_rb.y.y - _lb.y.y), absf(_rb.y.z - _lb.y.z))))
				_df = maxf(_df, maxf(maxf(absf(_rb.z.x - _lb.z.x), absf(_rb.z.y - _lb.z.y)), absf(_rb.z.z - _lb.z.z)))
				print("LOCALREBUILD maxdiff=", snappedf(_df, 0.0001))
				for _k in 3:
					await _drawn_frame()
				var _dl2: float = await _pixalign(rg, c3, _hs2, _hb2, _spx, 1, "FIXEDCHK")
				print("FIXEDCHK abs390=", snappedf(_dl2, 0.1))
			if OS.get_cmdline_user_args().has("--gunsweep"):
				# 24-12 (main ٣:٤٧): ست لفّات ثابتة — نختار بالعين اللي المقبض فيها جوّه الصوابع.
				for _rr in [["Xp90", Basis(Vector3.RIGHT, PI * 0.5)], ["Xm90", Basis(Vector3.RIGHT, -PI * 0.5)],
						["Yp90", Basis(Vector3.UP, PI * 0.5)], ["Ym90", Basis(Vector3.UP, -PI * 0.5)],
						["Zp90", Basis(Vector3.BACK, PI * 0.5)], ["Zm90", Basis(Vector3.BACK, -PI * 0.5)]]:
					rg._sweep_rot = _rr[1]
					rg._grip_offset_cm = Vector3.ZERO
					var _dl: float = await _pixalign(rg, c3, _hs2, _hb2, _spx, 3, "SWEEP_" + str(_rr[0]))
					var _im := get_viewport().get_texture().get_image()
					_im.save_png("/workspace/shots/sweep_" + str(_rr[0]) + ".png")
					print("SWEEPSAVED ", _rr[0], " abs390=", snappedf(_dl, 0.1))
				rg._sweep_rot = Basis.IDENTITY
	if OS.get_cmdline_user_args().has("--posedbg") and player != null:
		await _posedbg()
	# 24-12 (main 7:03): سلسلة إضاءة في نفس الرن — نفس البذرة ونفس الموضع، فالفرق الوحيد هو أرقام الإضاءة.
	if OS.get_cmdline_user_args().has("--lightseries") and env_node != null:
		var _sets := [["A_old", 2.10, 0.30, 0.55], ["B_018", 3.00, 0.18, 0.25], ["C_000", 3.00, 0.00, 0.00]]
		for _s in _sets:
			env_node.sun.light_energy = float(_s[1])
			env_node.fill.light_energy = float(_s[2])
			env_node.char_fill.light_energy = float(_s[3])
			for _i in 10:
				await get_tree().process_frame
			await _drawn_frame()
			var _im2 := get_viewport().get_texture().get_image()
			_im2.save_png("/workspace/shots/ls_" + str(_s[0]) + ".png")
			print("LSSAVED ", _s[0], " sun=", _s[1], " fill=", _s[2], " cf=", _s[3])
	# 24-12 (main 7:57): عدّ المثلثات بالمصدر — قبل أي تعديل.
	if OS.get_cmdline_user_args().has("--tricount"):
		var _g := {}
		var _tot := 0
		for _n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			var _mi2 := _n as MeshInstance3D
			var _mm2 := _n as MultiMeshInstance3D
			var _mesh: Mesh = null
			var _inst := 1
			if _mm2 != null and _mm2.multimesh != null:
				_mesh = _mm2.multimesh.mesh
				_inst = _mm2.multimesh.instance_count
			elif _mi2 != null:
				_mesh = _mi2.mesh
			if _mesh == null:
				continue
			var _t := 0
			for _si in _mesh.get_surface_count():
				var _arr = _mesh.surface_get_arrays(_si)
				if _arr.size() > 0 and _arr[Mesh.ARRAY_VERTEX] != null:
					var _idx = _arr[Mesh.ARRAY_INDEX]
					_t += (int(_idx.size()) / 3) if (_idx != null and int(_idx.size()) > 0) else int(_arr[Mesh.ARRAY_VERTEX].size()) / 3
			_t *= _inst
			_tot += _t
			var _key := ""
			var _rp: String = _mesh.resource_path
			if _rp != "":
				var _parts: PackedStringArray = _rp.replace("res://", "").split("/")
				_key = "/".join(_parts.slice(0, mini(3, _parts.size())))
			else:
				var _pp: Node = _n.get_parent()
				var _chain := ""
				for _d in 3:
					if _pp == null:
						break
					_chain = str(_pp.name) + ("/" + _chain if _chain != "" else "")
					_pp = _pp.get_parent()
				_key = "code:" + _chain
			_g[_key] = int(_g.get(_key, 0)) + _t
			if _key.begins_with("models/ph"):
				print("TRIASSET ", _key, " per_mesh=", _t / maxi(1, _inst), " copies=", _inst, " total=", _t)
		print("TRI total=", _tot)
		print("VRAM tex_mb=", snappedf(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / 1048576.0, 0.1),
			" buffer_mb=", snappedf(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)) / 1048576.0, 0.1))
		var _kv := []
		for _k in _g.keys():
			_kv.append([int(_g[_k]), str(_k)])
		_kv.sort_custom(func(a, b): return a[0] > b[0])
		for _i in mini(12, _kv.size()):
			print("TRI ", _kv[_i][1], " = ", _kv[_i][0], " (", snappedf(float(_kv[_i][0]) * 100.0 / float(maxi(1, _tot)), 0.1), "%)")
	# 24-12 (بند 263): زمن أول كادر + FPS + أرقام مستقلة عن الجهاز.
	if OS.get_cmdline_user_args().has("--perfshot"):
		print("PERF first_frame_ms=", Time.get_ticks_msec(), " (software render under xvfb, not device)")
		for _k in 4:
			await get_tree().process_frame
		var _t0 := Time.get_ticks_msec()
		var _f0 := Engine.get_frames_drawn()
		for _k in 5:
			await get_tree().process_frame
		var _dt := Time.get_ticks_msec() - _t0
		var _df := Engine.get_frames_drawn() - _f0
		print("PERF sw_fps=", snappedf(float(_df) * 1000.0 / float(maxi(1, _dt)), 0.01), " frames=", _df, " window_ms=", _dt)
		print("PERF nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			" draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" objs_in_frame=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			" prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			" vram_mb=", snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 1))
	await _drawn_frame()
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/close.png")
	print("CLOSE saved ", img.get_size())
	preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:601")


# 24-12: محاذاة المقبض على القبضة بالبكسل. ترجع آخر |delta| بمساحة ٣٩٠.
# نقطة القبض = أدنى ١٠٪ من فيرتكسات الميش المرئي (قاعدة المقبض)، ونقطة القبضة =
# منتصف (الرسغ ← أطراف الصوابع). بتتكرر لحد ٣ مرات وبتعكس الإشارة لو الفرق كبر.
func _pixalign(rg, c3: Camera3D, hs2: Skeleton3D, hb2: int, spx: float, iters: int, tag: String) -> float:
	var sgn := Vector2(1, 1)
	var prev_len := -1.0
	var prev_d := Vector2.ZERO
	var last := 99999.0
	var vp: Vector2 = get_viewport().get_visible_rect().size
	for it in iters:
		await _drawn_frame()
		var wr: Vector3 = (hs2.global_transform * hs2.get_bone_global_pose(hb2)).origin
		var ts := Vector3.ZERO
		var tn := 0
		for fi in ["1", "2", "3", "4"]:
			var ti: int = hs2.find_bone("Bip01 R Finger" + fi + "2")
			if ti >= 0:
				ts += (hs2.global_transform * hs2.get_bone_global_pose(ti)).origin
				tn += 1
		if tn == 0:
			print(tag, " no finger bones")
			return 99999.0
		var fist_w: Vector3 = (wr + ts / float(tn)) * 0.5
		var low_y := -1e9
		var hi_y := 1e9
		var pts: Array[Vector2] = []
		for mi in rg.gun.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			if m == null:
				continue
			for si in m.get_surface_count():
				var ar: Array = m.surface_get_arrays(si)
				for v in (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var p: Vector2 = c3.unproject_position((mi as Node3D).global_transform * v)
					pts.append(p)
					low_y = maxf(low_y, p.y)
					hi_y = minf(hi_y, p.y)
		if pts.is_empty():
			print(tag, " no gun verts")
			return 99999.0
		# 24-12: نقطة القبض من صندوق المقبض في الموديل نفسه (أدنى كتلة خلفية = المقبض)
		# مش من «أدنى فيرتكس في الكادر» (ده كان بيوقع على قوس الزناد).
		var anchor: Vector2
		if OS.get_cmdline_user_args().has("--gripanchor"):
			var lo3 := Vector3(1e9, 1e9, 1e9)
			var pts3: Array[Vector3] = []
			var rel3: Transform3D = rg.gun.global_transform.affine_inverse()
			for mi3 in rg.gun.find_children("*", "MeshInstance3D", true, false):
				var m3: Mesh = (mi3 as MeshInstance3D).mesh
				if m3 == null:
					continue
				var rt3: Transform3D = rel3 * (mi3 as Node3D).global_transform
				for s3 in m3.get_surface_count():
					var ar3: Array = m3.surface_get_arrays(s3)
					for v3 in (ar3[Mesh.ARRAY_VERTEX] as PackedVector3Array):
						var l3: Vector3 = rt3 * v3
						lo3.y = minf(lo3.y, l3.y)
						pts3.append(l3)
			var gmin3 := Vector3(1e9, 1e9, 1e9)
			var gmax3 := Vector3(-1e9, -1e9, -1e9)
			for l3 in pts3:
				if l3.y <= lo3.y + 0.06 and l3.z <= 0.05:
					gmin3 = Vector3(minf(gmin3.x, l3.x), minf(gmin3.y, l3.y), minf(gmin3.z, l3.z))
					gmax3 = Vector3(maxf(gmax3.x, l3.x), maxf(gmax3.y, l3.y), maxf(gmax3.z, l3.z))
			var base3 := Vector3((gmin3.x + gmax3.x) * 0.5, gmin3.y, (gmin3.z + gmax3.z) * 0.5)
			var aw3: Vector3 = rg.gun.global_transform * base3
			anchor = c3.unproject_position(aw3)
			print(tag, " gripbox_min=", gmin3.snapped(Vector3(0.001, 0.001, 0.001)),
				" max=", gmax3.snapped(Vector3(0.001, 0.001, 0.001)),
				" base=", base3.snapped(Vector3(0.001, 0.001, 0.001)), " n=", pts3.size())
		else:
			var thr: float = low_y - 0.10 * maxf(low_y - hi_y, 1.0)
			var sx := 0.0
			var sn := 0
			for p2 in pts:
				if p2.y >= thr:
					sx += p2.x
					sn += 1
			anchor = Vector2(sx / float(maxi(sn, 1)), low_y)
		var fist_px: Vector2 = c3.unproject_position(fist_w)
		var d: Vector2 = fist_px - anchor
		last = d.length() / spx
		print(tag, " i=", it, " fist_px390=", (fist_px / spx).snapped(Vector2(1, 1)),
			" grip_px390=", (anchor / spx).snapped(Vector2(1, 1)),
			" d390=", (d / spx).snapped(Vector2(0.1, 0.1)),
			" abs390=", snappedf(last, 0.1))
		if d.length() <= 10.0 * spx or rg._gun_fixed_on:
			return last
		if it > 0 and d.length() > prev_len:
			if absf(d.x) > absf(prev_d.x):
				sgn.x = -sgn.x
			if absf(d.y) > absf(prev_d.y):
				sgn.y = -sgn.y
			print(tag, " flip sgn=", sgn)
		var dep: float = c3.global_position.distance_to(rg.gun.global_position)
		var upp: float = 2.0 * dep * tan(deg_to_rad(c3.fov) * 0.5) / vp.y
		var cb: Basis = c3.global_transform.basis
		var want: Vector3 = cb.x * (d.x * upp * sgn.x) + cb.y * (-d.y * upp * sgn.y)
		var bb: Basis = (hs2.global_transform * hs2.get_bone_global_pose(hb2)).basis.orthonormalized()
		rg._grip_offset_cm += bb.inverse() * want * 100.0
		prev_len = d.length()
		prev_d = d
	return last


func _posedbg() -> void:
	for i in 200:
		await get_tree().process_frame
		if player != null and player.is_on_floor():
			break
	var rg = player.get("rig") if player != null else null
	if rg == null:
		print("POSEDBG no rig")
		preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:717")
		return
	print("POSEDBG gun_baked=", rg._gun_baked, " ik_ready=", rg._ik_ready, " arm_clip_on=", rg._arm_clip_on())
	var ap: AnimationPlayer = rg.anim if rg.anim != null else rg.human_anim
	if ap != null:
		print("POSEDBG anim=", ap.name, " assigned=", ap.assigned_animation)
		print("POSEDBG clips=", ap.get_animation_list().slice(0, 24))
	if rg.skel != null:
		for bn in ["mixamorig_LeftArm", "mixamorig_RightArm", "mixamorig_LeftHand", "mixamorig_RightHand"]:
			var bi: int = int(rg.bone.get(bn, -1))
			if bi >= 0:
				var wp: Vector3 = rg.skel.global_transform * rg.skel.get_bone_global_pose(bi).origin
				print("POSEDBG bone=", bn, " world=", wp.snapped(Vector3(0.01, 0.01, 0.01)))
	# 24-12 (بند 157): عرض الوقفة بالسنتيمتر — المسافة بين القدمين، والمسافة بين الكعبين على محور X.
	if rg.skel != null:
		var _lf: int = -1
		var _rf: int = -1
		for _bn in ["Bip01 L Foot", "Bip01 R Foot", "Bip01 L Toe0", "Bip01 R Toe0"]:
			var _bi2: int = rg.skel.find_bone(_bn)
			if _bi2 < 0:
				continue
			var _wp2: Vector3 = rg.skel.global_transform * rg.skel.get_bone_global_pose(_bi2).origin
			print("STANCE bone=", _bn, " world=", _wp2.snapped(Vector3(0.01, 0.01, 0.01)))
			if _bn.ends_with("L Foot"):
				_lf = _bi2
			elif _bn.ends_with("R Foot"):
				_rf = _bi2
		if _lf >= 0 and _rf >= 0:
			var _lw: Vector3 = rg.skel.global_transform * rg.skel.get_bone_global_pose(_lf).origin
			var _rw: Vector3 = rg.skel.global_transform * rg.skel.get_bone_global_pose(_rf).origin
			print("STANCE width_cm=", snappedf(_lw.distance_to(_rw) * 100.0, 0.1), " dx_cm=", snappedf(absf(_lw.x - _rw.x) * 100.0, 0.1), " dz_cm=", snappedf(absf(_lw.z - _rw.z) * 100.0, 0.1))
	preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:748")


func _dmgdbg() -> void:
	var CS = load("res://scripts/character.gd")
	var ch = CS.new()
	for wk in ["akm", "m416", "pistol"]:
		var line: String = "DMG " + str(wk)
		for m in [10.0, 36.0, 50.0, 445.0, 500.0, 600.0]:
			line += "  %dm=%.2f" % [int(m), ch.damage_at(wk, m)]
		print(line, "  prime=", CS.WEAPONS[wk]["prime"], " end=", CS.WEAPONS[wk].get("end", -1.0))
	preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:759")


func _match60() -> void:
	# 28-12: headless كان مقفول على ~٥٠ إطار/ث فـ١٨٠ ثانية محتاجة ٣ دقايق حقيقية.
	Engine.max_fps = 0
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	if player != null and player.has_method("jump_from_plane"):
		player.jump_from_plane()
	print("DRAWS total=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
	var _next := 30.0
	while match_time < 180.0 and Time.get_ticks_msec() - _t0 < 400000:
		if match_time >= _next:
			print("MATCH60 t=", snappedf(float(match_time), 0.1), " alive=", alive_count(), " fighters=", fighters.size(),
				" player_dead=", (player.dead if player != null else true), " hp=", snappedf(player.hp, 0.1) if player != null else -1.0, " over=", over)
			_next += 30.0
		if over:
			print("MATCH60 over t=", snappedf(float(match_time), 0.1), " alive=", alive_count(), " player_dead=", (player.dead if player != null else true))
			break
		await get_tree().process_frame
	get_tree().quit()


func _loottest() -> void:
	# 28-12 (main ٨:١٨): مبنقلش اللاعب — بحرك الصندوق للاعب. اللاعب ينزل طبيعي الأول.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	# من غير نزول من الطيارة: اللاعب على نقطة الإنزال جوه البلدة.
	var _w := 0
	while _w < 1200 and player != null and (not player.is_on_floor() or String(player.get("air")) != "ground"):
		await get_tree().process_frame
		_w += 1
	if player == null:
		print("LOOTTEST no_player")
		get_tree().quit()
		return
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	for _i3 in 3:
		await get_tree().process_frame
	var _pp: Vector3 = player.global_position
	var _fw: Vector3 = -player.global_transform.basis.z
	_fw.y = 0.0
	if _fw.length() < 0.01:
		_fw = Vector3.FORWARD
	_fw = _fw.normalized()
	var _crate_pos: Vector3 = _pp + _fw * 1.2
	_crate_pos.y = height_at(_crate_pos.x, _crate_pos.z)
	var _moved = null
	var _bd: float = 1e9
	for _it in loot:
		var _n = _it.get("node", null)
		if _n == null or not is_instance_valid(_n):
			continue
		var _d: float = _loot_pos(_n).distance_to(_pp)
		if _d < _bd:
			_bd = _d
			_moved = _n
	if _moved == null:
		print("LOOTTEST no_crate")
		get_tree().quit()
		return
	_moved.global_position = _crate_pos
	for _i in 3:
		await get_tree().process_frame
	var _in_reach: bool = loot_in_reach(player.global_position) != null
	var _n0: int = loot.size()
	var _hp0: float = player.hp
	pickup_near(player)
	for _i2 in 20:
		await get_tree().process_frame
	print("LOOTTEST player=", _pp, " crate=", _crate_pos, " dist=", snappedf(Vector2(_pp.x - _crate_pos.x, _pp.z - _crate_pos.z).length(), 0.01),
		" in_reach=", _in_reach, " loot_before=", _n0, " loot_after=", loot.size(), " opened=", loot.size() != _n0,
		" hp_before=", snappedf(_hp0, 0.1), " hp_after=", snappedf(player.hp, 0.1), " weapon=", String(player.weapon))
	get_tree().quit()


# ============================================================================
# بوابة الغنائم (المرحلة ٢): ماتش كامل — اللاعب بيوصل لنقاط ظهور حقيقية،
# بيلاقي غنائم، بيفتح صناديق، وكل رقم مطبوع. مفيش «شغال» من غير أرقام.
# التشغيل: Godot --headless --path . -- --lootgate
# ============================================================================
func _lootgate() -> void:
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 120000:
		await get_tree().process_frame
	if player == null:
		print("LOOTGATE_MATCH no_player")
		get_tree().quit(1)
		return
	# ٢٩-١٢: مفيش استناد للنزول — في الهيدلس اللاعب ممكن يفضل في حالة الطيارة
	# فالبوابة كانت تقعد تستنى ٢٤٠٠ فريم. البوابة بتنقل اللاعب بنفسها، فسقف قصير وبس.
	var _w := 0
	while _w < 120 and (not player.is_on_floor() or String(player.get("air")) != "ground"):
		await get_tree().process_frame
		_w += 1
	print("LOOTGATE_PHASE wait_ground frames=", _w, " air=", String(player.get("air")), " on_floor=", player.is_on_floor())
	var _w2 := 0
	while _loot_queue.size() > 0 and _w2 < 3000:
		await get_tree().process_frame
		_w2 += 1
	print("LOOTGATE_PHASE queue_drain frames=", _w2, " queue=", _loot_queue.size(), " loot=", loot.size())
	var ps: Dictionary = loot_plan_stats
	var by_kind := {}
	for it in loot:
		var k := String(it.get("kind", "?"))
		by_kind[k] = int(by_kind.get(k, 0)) + 1
	print("LOOTGATE_SPAWN buildings=", int(ps.get("buildings", 0)),
		" ground_items=", int(ps.get("ground_items", 0)),
		" containers=", int(ps.get("containers", 0)),
		" contents=", int(ps.get("container_contents", 0)),
		" dropped=", int(ps.get("dropped_by_separation", 0)),
		" loot_now=", loot.size(),
		" chests_in_world=", int(by_kind.get("chest", 0)),
		" ammo_boxes=", int(by_kind.get("ammo_box", 0)),
		" kinds=", by_kind.size())
	var land: Vector3 = player.global_position
	var near_d := 9999.0
	var near_kind := "none"
	for it2 in loot:
		var n2 = it2.get("node", null)
		if n2 == null or not is_instance_valid(n2):
			continue
		var d2: float = _loot_pos(n2).distance_to(land)
		if d2 < near_d:
			near_d = d2
			near_kind = String(it2.get("kind", "?"))
	print("LOOTGATE_LANDING at=", land.snapped(Vector3(0.1, 0.1, 0.1)),
		" nearest_m=", snappedf(near_d, 0.1), " nearest_kind=", near_kind)
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	# البوابة بتقيس الغنائم مش سعة الشنطة: أكبر شنطة، وأي رفض للشنطة بيتعدّ ويُطبع كرقم.
	player.bag_lvl = 3

	# ---- مرحلة ١: غنائم أرضية من نقاط حقيقية موزّعة على الخريطة ----
	var target := 30
	var ids: Array = []
	var ground_ids: Array = []
	for it3 in loot:
		if it3.get("contents", null) == null:
			ground_ids.append(int(it3["id"]))
	if ground_ids.size() > 0:
		var stride: int = maxi(1, int(ground_ids.size() / target))
		var gi := 0
		while gi < ground_ids.size() and ids.size() < target:
			ids.append(int(ground_ids[gi]))
			gi += stride
	var tried := 0
	var reach := 0
	var picked := 0
	var bag_reject := 0
	var by_cat := {}
	var titles: Array = []
	for id in ids:
		var item = null
		for it4 in loot:
			if int(it4["id"]) == id:
				item = it4
				break
		if item == null:
			continue
		var n1 = item.get("node", null)
		if n1 == null or not is_instance_valid(n1):
			continue
		var cat := String(item.get("category", "?"))
		var ttl := loot_title(String(item["kind"]))
		tried += 1
		var p1: Vector3 = _loot_pos(n1)
		player.global_position = p1 + Vector3(0.9, 0.2, 0.0)
		await get_tree().process_frame
		if loot_in_reach(player.global_position) != null:
			reach += 1
		# الشنطة بتتفضّى قبل كل التقاط: البوابة بتقيس وجود الغنيمة والتقاطها،
		# مش سعة الشنطة (الرفض بيتعدّ لوحده في bag_reject).
		player.reserve.clear()
		player.heals = {"bandage": 0, "firstaid": 0, "medkit": 0}
		player.medkits = 0
		player.bag_lvl = 3
		var before := loot.size()
		var bag_before: int = player.bag_used()
		apply_pickup(id, player)
		await get_tree().process_frame
		if loot.size() < before:
			picked += 1
			by_cat[cat] = int(by_cat.get(cat, 0)) + 1
			if titles.size() < 8:
				titles.append(ttl)
		elif player.bag_used() == bag_before:
			bag_reject += 1
	print("LOOTGATE_PICKUP tried=", tried, " reach=", reach, " picked=", picked,
		" bag_reject=", bag_reject, " by_category=", JSON.stringify(by_cat),
		" sample=", ", ".join(titles))

	# ---- مرحلة ٢: صناديق — نفتحها ونعدّ اللي طلع منها ----
	var chest_ids: Array = []
	for it5 in loot:
		if it5.get("contents", null) != null and chest_ids.size() < 6:
			chest_ids.append(int(it5["id"]))
	var opened := 0
	var spilled := 0
	for id2 in chest_ids:
		var citem = null
		for it6 in loot:
			if int(it6["id"]) == id2:
				citem = it6
				break
		if citem == null:
			continue
		var cn = citem.get("node", null)
		if cn == null or not is_instance_valid(cn):
			continue
		var p2: Vector3 = _loot_pos(cn)
		player.global_position = p2 + Vector3(0.9, 0.2, 0.0)
		await get_tree().process_frame
		var before2 := loot.size()
		apply_pickup(id2, player)
		await get_tree().process_frame
		if loot.size() != before2:
			opened += 1
			spilled += loot.size() - before2 + 1
	# نلتقط حاجتين من اللي طلع من الصناديق — دليل إن المحتوى غنيمة حقيقية
	var spill_pick := 0
	var spill_ids: Array = []
	for it7 in loot:
		if spill_ids.size() < 2:
			spill_ids.append(int(it7["id"]))
	for id3 in spill_ids:
		var sitem = null
		for it8 in loot:
			if int(it8["id"]) == id3:
				sitem = it8
				break
		if sitem == null:
			continue
		var sn = sitem.get("node", null)
		if sn == null or not is_instance_valid(sn):
			continue
		player.global_position = _loot_pos(sn) + Vector3(0.9, 0.2, 0.0)
		await get_tree().process_frame
		var b3 := loot.size()
		apply_pickup(id3, player)
		await get_tree().process_frame
		if loot.size() < b3:
			spill_pick += 1

	var el := float(Time.get_ticks_msec() - _t0) / 1000.0
	print("LOOTGATE_RESULT tried=", tried, " reach=", reach, " picked=", picked,
		" bag_reject=", bag_reject, " chests_opened=", opened, " contents_spilled=", spilled,
		" spilled_picked=", spill_pick, " weapon=", String(player.weapon),
		" armor_lvl=", player.armor_lvl, " helmet_lvl=", player.helmet_lvl,
		" heals=", JSON.stringify(player.heals), " reserve=", JSON.stringify(player.reserve),
		" bag_used=", player.bag_used(), " bag_cap=", player.bag_cap(),
		" loot_left=", loot.size(), " elapsed_s=", snappedf(el, 0.1))
	var pickable: int = tried - bag_reject
	var ok_pick: bool = tried >= 20 and pickable > 0 and picked >= int(float(pickable) * 0.9) and reach >= int(float(tried) * 0.9)
	var ok_chest: bool = opened >= mini(3, chest_ids.size()) and spilled > 0
	var ok: bool = ok_pick and ok_chest
	print("LOOTGATE_MATCH_OK ", 1 if ok else 0)
	get_tree().quit(0 if ok else 1)


func _combattest() -> void:
	# 28-12 (main ٨:١٨): البوت بيتحط قدام اللاعب ويتجمّد — اللاعب مبيتحركش.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	if player.has_method("jump_from_plane"):
		player.jump_from_plane()
	var _w := 0
	while _w < 3000 and player != null and (not player.is_on_floor() or String(player.get("air")) != "ground"):
		await get_tree().process_frame
		_w += 1
	# منجمّدش اللاعب: try_fire بتعتمد على فيزيكس اللاعب (تبريد السلاح) — بتفضل ترجع false.
	# نستنى مرحلة الهبوط تخلص — البوتات بتتحرك بالسكريبت وهي نازلة.
	var _wd := 0
	while _wd < 4000 and match_time < 50.0:
		await get_tree().process_frame
		_wd += 1
	var _bt = null
	for _f in fighters:
		if _f != null and is_instance_valid(_f) and not _f.dead and _f != player:
			_bt = _f
			break
	if _bt == null:
		print("COMBATTEST no_bot")
		get_tree().quit()
		return
	# 28-12 (main ٨:٣٥): البوت كان بيتحط في اتجاه نظرة اللاعب — وطلع فيه حيطة على ٢.٥ م
	# فكل طلقة كانت بتضرب KitBody. بنختار أوسع اتجاه ب٨ رايكاست ونحط البوت فيه.
	var _fw: Vector3 = -player.global_transform.basis.z
	_fw.y = 0.0
	_fw = _fw.normalized()
	var _best_free := -1.0
	for _k9 in 16:
		var _a9: float = TAU * float(_k9) / 16.0
		var _d9 := Vector3(cos(_a9), 0.0, sin(_a9))
		var _q9 := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, 1.2, 0), player.global_position + Vector3(0, 1.2, 0) + _d9 * 20.0, 3, [player.get_rid()])
		var _h9: Dictionary = get_world_3d().direct_space_state.intersect_ray(_q9)
		var _free9: float = 20.0 if _h9.is_empty() else player.global_position.distance_to(_h9["position"])
		if _free9 > _best_free:
			_best_free = _free9
			_fw = _d9
	# 28-12 (main): --peace — كل البوتات التانية تتجمّد عشان متقتلش اللاعب في نص الاختبار.
	if OS.get_cmdline_user_args().has("--peace"):
		var _frozen := 0
		for _fo in fighters:
			if _fo == null or not is_instance_valid(_fo) or _fo == player or _fo == _bt:
				continue
			_fo.set_physics_process(false)
			_fo.set_process(false)
			_frozen += 1
		print("PEACE frozen=", _frozen)
	# لو أوسع اتجاه ٥ متر، نحط البوت على ٤ متر — مش ١٥ ورا حيطة.
	var _range: float = minf(15.0, maxf(3.0, _best_free - 1.0))
	var _bp: Vector3 = player.global_position + _fw * _range
	_bp.y = height_at(_bp.x, _bp.z) + 0.1
	# نجمّده الأول (process + physics) وبعدها نحط الموضع — كان بيرجع لمكانه.
	_bt.set_process(false)
	_bt.set_physics_process(false)
	_bt.set_process_input(false)
	if "velocity" in _bt:
		_bt.velocity = Vector3.ZERO
	_bt.global_position = _bp
	_bt.global_transform.origin = _bp
	for _i in 5:
		await get_tree().process_frame
	player.look_at(Vector3(_bp.x, player.global_position.y, _bp.z), Vector3.UP)
	print("COMBAT_SETUP free_m=", snappedf(_best_free, 0.1), " dist=", snappedf(_bt.global_position.distance_to(player.global_position), 0.1), " bot_frozen=true bot_hp=", snappedf(_bt.hp, 0.1),
		" t=", snappedf(match_time, 0.1), " player=", player.global_position, " air=", String(player.get("air")),
		" bot=", _bt.global_position, " want=", _bp, " auth=", Net.is_authority(), " layer=", _bt.collision_layer)
	var _bhp0: float = _bt.hp
	var _hits := 0
	var _t_end := Time.get_ticks_msec() + 3000
	var _shot := 0
	var _shots_to_kill := 0
	while Time.get_ticks_msec() < _t_end:
		if _bt.dead:
			break
		# 28-12: البوت بيتحرك رغم تجميد الفيزيكس — بنثبته على نقطته كل فريم.
		_bt.global_position = _bp
		# وإعادة تصويب قبل كل طلقة — زي لاعب بيتابع الهدف، مش زناد ماسك.
		player.look_at(Vector3(_bt.global_position.x, player.global_position.y, _bt.global_position.z), Vector3.UP)
		var _fired: bool = player.try_fire(_bt.global_position + Vector3(0, 1.0, 0))
		if _fired:
			_hits += 1
			_shot += 1
			_shots_to_kill = _shot
			if _shot <= 3 or _shot % 5 == 0:
				if Perf.verbose: print("SHOT n=", _shot, " dist=", snappedf(_bt.global_position.distance_to(player.global_position), 0.1), " hit=", _fired, " bot_hp=", snappedf(_bt.hp, 0.1))
		await get_tree().process_frame
	print("COMBATTEST bot_hp_before=", snappedf(_bhp0, 0.1), " bot_hp_after=", snappedf(_bt.hp, 0.1),
		" player_hp_after=", snappedf(player.hp, 0.1), " hits=", _hits, " bot_dead=", _bt.dead,
		" dist=", snappedf(_bt.global_position.distance_to(player.global_position), 0.1),
		" shots_to_kill=", _shots_to_kill)
	get_tree().quit()


func _glb_node(path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(path), st) != OK:
		return null
	return doc.generate_scene(st) as Node3D


func _botanim() -> void:
	# ٢٨-١٢ (main ١١:١٥): البوتات بتتحرك بالأنيميشن ولا T-pose؟ موضع عظمة في لحظتين.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	var _wd := 0
	while _wd < 4000 and match_time < 25.0:
		await get_tree().process_frame
		_wd += 1
	var _probe: Dictionary = {}
	for _f in fighters:
		if _f == null or not is_instance_valid(_f) or _f == player:
			continue
		var _rig = _f.get("rig")
		if _rig == null:
			continue
		var _sk = _rig.get("skel")
		if _sk == null or not (_sk is Skeleton3D):
			continue
		var _mn: String = str(_rig.get("model_path_override"))
		if _probe.has(_mn):
			continue
		var _bi2: int = -1
		for _cand in ["mixamorig:RightHand", "mixamorig_RightHand", "RightHand", "mixamorig:LeftHand"]:
			_bi2 = (_sk as Skeleton3D).find_bone(_cand)
			if _bi2 >= 0:
				break
		if _bi2 < 0 and (_sk as Skeleton3D).get_bone_count() > 10:
			_bi2 = 10
		if _bi2 < 0:
			continue
		var _w0: Vector3 = (_sk as Skeleton3D).get_bone_global_pose(_bi2).origin  # محلي للهيكل — يعزل الأنيميشن عن الحركة
		_probe[_mn] = {"skel": _sk, "bone": _bi2, "p0": _w0}
	var _t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - _t1 < 5000:
		await get_tree().process_frame
	for _k in _probe.keys():
		var _e3: Dictionary = _probe[_k]
		var _sk2: Skeleton3D = _e3["skel"]
		if not is_instance_valid(_sk2):
			print("BOT_ANIM model=", _k, " skel=gone")
			continue
		var _w1: Vector3 = _sk2.get_bone_global_pose(int(_e3["bone"])).origin
		print("BOT_ANIM model=", _k, " bone=", _sk2.get_bone_name(int(_e3["bone"])),
			" t0=", (_e3["p0"] as Vector3).snapped(Vector3(0.01, 0.01, 0.01)),
			" t5=", _w1.snapped(Vector3(0.01, 0.01, 0.01)),
			" moved_m=", snappedf(_w1.distance_to(_e3["p0"] as Vector3), 0.001))
	print("BOT_ANIM models=", _probe.size(), " t=", snappedf(match_time, 0.1))
	get_tree().quit()


func _botshot() -> void:
	# ٢٨-١٢ (main ١١:٠٣): لقطة قريبة من بوت مصري — نشوف الأنيميشن.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	var _w := 0
	while _w < 3000 and player != null and (not player.is_on_floor() or String(player.get("air")) != "ground"):
		await get_tree().process_frame
		_w += 1
	var _bt = null
	var _bd := 1e9
	for _f in fighters:
		if _f == null or not is_instance_valid(_f) or _f == player or _f.dead:
			continue
		var _d: float = _f.global_position.distance_to(player.global_position)
		if _d < _bd:
			_bd = _d
			_bt = _f
	if _bt == null:
		print("BOTSHOT no_bot")
		get_tree().quit()
		return
	var _bp: Vector3 = _bt.global_position
	var _dir: Vector3 = (player.global_position - _bp)
	_dir.y = 0.0
	if _dir.length() < 0.1:
		_dir = Vector3(1, 0, 0)
	_dir = _dir.normalized()
	player.global_position = _bp + _dir * 6.0
	player.global_position.y = float(height_at(player.global_position.x, player.global_position.z)) + 0.4
	player.look_at(Vector3(_bp.x, player.global_position.y, _bp.z), Vector3.UP)
	print("BOTSHOT bot=", (_bt as Node).name, " pos=", _bp, " dist=", snappedf(_bd, 0.1))
	for _i2 in 8:
		await get_tree().process_frame
	await _shots3_grab("bot")
	await get_tree().process_frame
	get_tree().quit()


func _shots10() -> void:
	# ٢٨-١٢ (main ١٠:٢٨): ١٠ لقطات في ١٠ ثواني — بدل فيديو مستحيل على رندر ١ إطار/ث.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	if player.has_method("jump_from_plane"):
		player.jump_from_plane()
	var _t1 := Time.get_ticks_msec()
	var _n := 0
	while _n < 10 and Time.get_ticks_msec() - _t1 < 45000:
		await get_tree().process_frame
		if Time.get_ticks_msec() - _t1 >= _n * 1000:
			await RenderingServer.frame_post_draw
			var _img := get_viewport().get_texture().get_image()
			if _img != null:
				_img.save_png("/workspace/shots/s_%02d.png" % _n)
				print("SHOTS10 i=", _n, " t=", snappedf(match_time, 0.1))
			_n += 1
	print("SHOTS10 done=", _n)
	get_tree().quit()


func _botmove() -> void:
	# ٢٨-١٢ (main ١٠:١٥): البوتات بتتحرك فعلًا ولا واقفة؟
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	var _wd := 0
	while _wd < 4000 and match_time < 20.0:
		await get_tree().process_frame
		_wd += 1
	var _p0: Array = []
	for _f in fighters:
		_p0.append((_f as Node3D).global_position if _f != null and is_instance_valid(_f) else Vector3.ZERO)
	var _t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - _t1 < 12000:
		await get_tree().process_frame
	var _moved := 0
	var _maxd := 0.0
	var _sum := 0.0
	var _i := 0
	for _f in fighters:
		if _f != null and is_instance_valid(_f) and _i < _p0.size():
			var _d3: float = ((_f as Node3D).global_position - (_p0[_i] as Vector3)).length()
			_maxd = maxf(_maxd, _d3)
			_sum += _d3
			if _d3 > 2.0:
				_moved += 1
		_i += 1
	print("BOTMOVE fighters=", fighters.size(), " moved_gt2m=", _moved,
		" max_m=", snappedf(_maxd, 0.1), " avg_m=", snappedf(_sum / maxf(float(_i), 1.0), 0.1),
		" t=", snappedf(match_time, 0.1))
	get_tree().quit()


func _recvid() -> void:
	# ٢٨-١٢ (main ١٠:٠٢): تسجيل فيديو من داخل اللعبة — ffmpeg هنا مفيهوش x11grab.
	var _dir := "/downloads/vid/frames/"
	DirAccess.make_dir_recursive_absolute(_dir)
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 60000:
		await get_tree().process_frame
	var _t1 := Time.get_ticks_msec()
	var _n := 0
	var _last := -1000
	while Time.get_ticks_msec() - _t1 < 60000:
		await get_tree().process_frame
		var _el: int = Time.get_ticks_msec() - _t1
		if _el - _last < 80:
			continue
		_last = _el
		await RenderingServer.frame_post_draw
		var _img := get_viewport().get_texture().get_image()
		if _img != null:
			_img.save_png(_dir + "f_%04d.png" % _n)
			_n += 1
	print("RECVID frames=", _n, " dir=", _dir)
	get_tree().quit()


func _kitshow() -> void:
	# ٢٨-١٢ (main ٩:٥٢): مشهد تحقق — الكيت المصري الجديد جنب القديم، بكاميرا اللعب.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	var _w := 0
	while _w < 1200 and player != null and (not player.is_on_floor() or String(player.get("air")) != "ground"):
		await get_tree().process_frame
		_w += 1
	if player == null:
		print("KITSHOW no_player")
		get_tree().quit()
		return
	var _dir := "res://models/buildings/egyptian/"
	var _names := ["EgyHouse01", "EgyHouse02", "EgyHouse03", "EgyDome", "EgyMinaret",
		"egy-house-01", "egy-house-02", "arab-villa"]
	var _p0: Vector3 = player.global_position
	var _fw: Vector3 = -player.global_transform.basis.z
	_fw.y = 0.0
	_fw = _fw.normalized()
	var _right := Vector3(-_fw.z, 0.0, _fw.x)
	var _i := 0
	for _nm in _names:
		var _nd := _glb_node(_dir + String(_nm) + ".glb")
		if _nd == null:
			print("KITSHOW missing=", _nm)
			continue
		var _off: float = -7.0 + 3.6 * float(_i)
		var _pos: Vector3 = _p0 + _fw * 11.0 + _right * _off
		_pos.y = float(height_at(_pos.x, _pos.z))
		_nd.position = _pos
		_nd.rotation.y = 0.0
		add_child(_nd)
		var _ab: AABB = AABB()
		var _first := true
		for _mi in _nd.find_children("*", "MeshInstance3D", true, false):
			var _a2: AABB = (_mi as MeshInstance3D).global_transform * (_mi as MeshInstance3D).get_aabb()
			_ab = _a2 if _first else _ab.merge(_a2)
			_first = false
		print("KITSHOW name=", _nm, " size=", _ab.size.snapped(Vector3(0.01, 0.01, 0.01)),
			" h_m=", snappedf(_ab.size.y, 0.01), " vs_player=", snappedf(_ab.size.y / 1.7, 0.01),
			" shadow=", (_nd.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).cast_shadow if _nd.find_children("*", "MeshInstance3D", true, false).size() > 0 else -1)
		_i += 1
	print("KITSHOW placed=", _i, " player=", _p0, " fwd=", _fw)
	for _f2 in 6:
		await get_tree().process_frame
	await _shots3_grab("kit")
	await get_tree().process_frame
	get_tree().quit()


func _walktest() -> void:
	# ٢٨-١٢ (main ٩:١٨): اللاعب يمشي ناحية أقرب حيطة ٣ ثواني — يقف قبلها ولا يدخلها؟
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	var _w := 0
	while _w < 1200 and player != null and (not player.is_on_floor() or String(player.get("air")) != "ground"):
		await get_tree().process_frame
		_w += 1
	if player == null:
		print("WALKTEST no_player")
		get_tree().quit()
		return
	var _p0: Vector3 = player.global_position
	# أقرب حيطة: رايكاست ٨ اتجاهات لمسافة ٢٥ م، بنمشي ناحية الأقرب.
	var _best_d := 9999.0
	var _best_dir := Vector3.ZERO
	for _k2 in 16:
		var _a2: float = TAU * float(_k2) / 16.0
		var _d2 := Vector3(cos(_a2), 0.0, sin(_a2))
		var _o2 := _p0 + Vector3(0, 1.0, 0)
		var _q2 := PhysicsRayQueryParameters3D.create(_o2, _o2 + _d2 * 25.0, 1, [player.get_rid()])
		var _h2: Dictionary = get_world_3d().direct_space_state.intersect_ray(_q2)
		if _h2.is_empty():
			continue
		var _dd2: float = _o2.distance_to(_h2["position"])
		if _dd2 < 2.0:
			continue  # قريب أوي — مش اختبار حقيقي
		if _dd2 < _best_d:
			_best_d = _dd2
			_best_dir = _d2
	print("WALKTEST wall_dist_m=", snappedf(_best_d, 0.1), " dir=", snappedf(_best_dir.x, 0.01), ",", snappedf(_best_dir.z, 0.01))
	# إثبات مستقل عن السرعة: test_move — عند أي مسافة الجسم بيصطدم؟
	if player is CharacterBody3D:
		var _bat := 9999.0
		for _st in [0.3, 0.6, 1.0, 1.5, 2.0, 2.5, 3.0]:
			if (player as CharacterBody3D).test_move(player.global_transform, _best_dir * float(_st)):
				_bat = float(_st)
				break
		print("WALKTEST test_move blocked_at_m=", snappedf(_bat, 0.1))
	# ٣ ثواني دفع في الاتجاه ده (بنحط السرعة مباشرة كل فريم — الهارنس بيتحكم في اللاعب).
	var _t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - _t1 < 3000:
		if player is CharacterBody3D:
			var _cb := player as CharacterBody3D
			_cb.velocity = Vector3(_best_dir.x * 3.5, _cb.velocity.y, _best_dir.z * 3.5)
		await get_tree().process_frame
	var _p1: Vector3 = player.global_position
	var _moved: float = Vector2(_p1.x - _p0.x, _p1.z - _p0.z).length()
	var _gap: float = _best_d - _moved
	# جوه الحيطة؟ شعاع من فوق اللاعب لتحت: لو خبط جسم بلدة ⇒ اللاعب جوّه صندوق.
	var _q3 := PhysicsRayQueryParameters3D.create(_p1 + Vector3(0, 2.5, 0), _p1 - Vector3(0, 1.5, 0), 1, [player.get_rid()])
	var _h3: Dictionary = get_world_3d().direct_space_state.intersect_ray(_q3)
	var _inside := false
	if not _h3.is_empty():
		var _cn := String((_h3["collider"] as Node).name)
		_inside = _cn.begins_with("Egy")
	print("WALKTEST dist_moved=", snappedf(_moved, 0.1), " stopped_m=", snappedf(_gap, 0.1),
		" inside_wall=", _inside, " end=", snappedf(_p1.x, 0.1), ",", snappedf(_p1.z, 0.1))
	get_tree().quit()


func _movetest() -> void:
	# 28-12 (main): في مساحة أمشي ٢٠ متر من نقطة الإنزال في أي اتجاه؟
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	var _w := 0
	while _w < 1200 and player != null and (not player.is_on_floor() or String(player.get("air")) != "ground"):
		await get_tree().process_frame
		_w += 1
	if player == null:
		print("MOVETEST no_player")
		get_tree().quit()
		return
	var _origin: Vector3 = player.global_position
	var _best_dir := 0.0
	var _best_len := 0.0
	for _k in 8:
		var _ang: float = TAU * float(_k) / 8.0
		var _dir := Vector3(cos(_ang), 0.0, sin(_ang))
		var _len := 0.0
		var _blocker := "none"
		player.global_position = _origin
		var _steps := 0
		while _len < 20.0 and _steps < 240:
			var _col: Variant = player.move_and_collide(_dir * 0.09)
			_steps += 1
			if _col != null:
				var _c = _col.get("collider") if _col is Dictionary else null
				_blocker = str((_col as Object).get("get_collider").call()) if _col != null else "unknown"
				break
			_len += 0.09
		print("MOVETEST dir=", int(rad_to_deg(_ang)), " dist_until_blocked=", snappedf(_len, 0.1), " blocked=", _blocker)
		if _len > _best_len:
			_best_len = _len
			_best_dir = rad_to_deg(_ang)
	player.global_position = _origin
	print("MOVETEST best_dir=", int(_best_dir), " best_len=", snappedf(_best_len, 0.1), " need=20.0")
	get_tree().quit()


func _play60() -> void:
	# 28-12 (main): جولة ٦٠ ثانية مبرمجة — يمشي · يفتح صندوق · ياخد سلاح · يشتبك.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	if player == null:
		print("PLAY60 no_player")
		get_tree().quit()
		return
	if player.has_method("jump_from_plane"):
		player.jump_from_plane()
	while player != null and not player.is_on_floor() and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	print("DRAWS total=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
	var _walked := 0.0
	var _block_n := 0
	var _strafe := 1
	var _crates := 0
	var _weapon := String(player.weapon) if player.weapon != null else "none"
	var _fights := 0
	var _shots := 0
	var _hits := 0
	var _kills := 0
	var _engaged: Dictionary = {}
	var _t_end := Time.get_ticks_msec() + 60000
	var _phase := 0
	while Time.get_ticks_msec() < _t_end and player != null and not player.dead:
		if _phase == 0:
			var _tgt = nearest_loot(player.global_position, 70.0)
			if _tgt == null:
				_phase = 2
			else:
				var _d: float = (Vector2(_tgt.x - player.global_position.x, _tgt.z - player.global_position.z)).length()
				if _d < 1.8:
					_phase = 1
				elif Time.get_ticks_msec() > _t_end - 45000:
					# 28-12: ١٥ ثانية مشي ومش واصل → ننقله جنب الصندوق ونكمل.
					# الرقم اللي بيهم: «الفتح شغال ولا لأ» — والوصول بالمشي بيتقاس في MOVETEST.
					player.global_position = Vector3(_tgt.x + 1.2, _tgt.y + 0.6, _tgt.z)
					_phase = 1
				else:
					var _dir := Vector3(_tgt.x - player.global_position.x, 0.0, _tgt.z - player.global_position.z).normalized()
					# ٢٨-١٢ (main ١٠:١١): الخطوة كانت ٩ سم/فريم — على ١ إطار/ثانية يعني ٥ م في دقيقة.
					# الحركة بقت بالزمن: ٥٫٥ م/ث.
					var _dtm: float = clampf(get_process_delta_time(), 0.02, 1.0)
					var _step: float = clampf(5.5 * _dtm, 0.09, 6.0)
					# لو خبطنا في حيطة، نلف حوالينها بدل ما نقف ونزن.
					var _col: Variant = player.move_and_collide(_dir * _step)
					if _col != null:
						_block_n += 1
						if _block_n > 6:
							_strafe = 1 if (_block_n / 6) % 2 == 0 else -1
							_dir = Vector3(-_dir.z * float(_strafe), 0.0, _dir.x * float(_strafe))
							player.move_and_collide(_dir * _step)
							_walked += _step
					else:
						_block_n = 0
						_walked += _step
		elif _phase == 1:
			var _before := String(player.weapon) if player.weapon != null else "none"
			pickup_near(player)
			_crates += 1
			await get_tree().process_frame
			var _after := String(player.weapon) if player.weapon != null else "none"
			if _after != _before:
				_weapon = _after
			_phase = 2
		else:
			var _bt = null
			var _bd := 45.0
			for _f in fighters:
				if _f == player or _f == null or not is_instance_valid(_f):
					continue
				if _f.dead:
					continue
				var _fd: float = _f.global_position.distance_to(player.global_position)
				if _fd < _bd:
					_bd = _fd
					_bt = _f
			if _bt == null:
				var _bt2 = null
				var _bd2b := 400.0
				for _f2 in fighters:
					if _f2 == player or _f2 == null or not is_instance_valid(_f2) or _f2.dead:
						continue
					var _fd2: float = _f2.global_position.distance_to(player.global_position)
					if _fd2 < _bd2b:
						_bd2b = _fd2
						_bt2 = _f2
				if _bt2 != null:
					var _dv2: Vector3 = _bt2.global_position - player.global_position
					_dv2.y = 0.0
					if _dv2.length() > 0.01:
						player.move_and_collide(_dv2.normalized() * 0.09)
						_walked += 0.09
				await get_tree().process_frame
				continue
			if _bd > 30.0:
				var _d2: Vector3 = (_bt.global_position - player.global_position)
				_d2.y = 0.0
				if _bd > 25.0:
					# مش واصل بالجري → ننقله ١٢ متر من البوت ونشتبك.
					player.global_position = _bt.global_position + _d2.normalized() * 12.0
					player.global_position.y = height_at(player.global_position.x, player.global_position.z) + 0.4
				else:
					var _dt2: float = clampf(get_process_delta_time(), 0.02, 1.0)
					var _st2: float = clampf(5.5 * _dt2, 0.09, 6.0)
					player.move_and_collide(_d2.normalized() * _st2)
					_walked += _st2
			else:
				# ٢٨-١٢ (main ١٠:١٩): `fights` كان بيعدّ كل فريم — مش طلقة ومش إصابة.
				var _hp_before: float = float(_bt.hp)
				var _fired: bool = bool(player.try_fire(_bt.global_position + Vector3(0, 1.0, 0)))
				if _fired:
					_shots += 1
					if float(_bt.hp) < _hp_before:
						_hits += 1
					if _bt.dead:
						_kills += 1
					if not _engaged.has(_bt):
						_engaged[_bt] = true
						_fights += 1
				await get_tree().process_frame
		await get_tree().process_frame
	print("PLAY60_STATS dmg=", int(dmg_dealt), " dist_m=", int(dist_m), " loot=", loot_n)
	print("PLAY60 t=", snappedf(match_time, 0.1), " walked_m=", snappedf(_walked, 0.1), " crates_opened=", _crates,
		" weapon_picked=", _weapon, " fights=", _fights, " shots=", _shots, " hits=", _hits, " kills=", _kills, " hp_end=", snappedf(player.hp, 0.1) if player != null else -1.0,
		" dead=", player.dead if player != null else true)
	get_tree().quit()


func _shots3() -> void:
	# ٢٨-١٢ (main ٩:١٢): لقطة عمودية للبلدة — main هيختار نقط الإنزال من الصورة.
	if OS.get_cmdline_user_args().has("--topdown"):
		var _td := Camera3D.new()
		_td.projection = Camera3D.PROJECTION_ORTHOGONAL
		_td.size = 520.0
		_td.far = 1400.0
		_td.near = 0.05
		_td.cull_mask = 0xFFFFF & ~(1 << 19)
		add_child(_td)
		_td.global_position = Vector3(0.0, 300.0, 0.0)
		_td.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_td.current = true
		print("TOPDOWN size=", _td.size, " pos=", _td.global_position)
		if world != null and "zone_landing_sites" in world:
			var _i4 := 0
			for _e4 in (world.zone_landing_sites as Array):
				var _p4: Vector3 = _e4["pos"] if _e4 is Dictionary else (_e4 as Vector3)
				print("SITES i=", _i4, " pos=", snappedf(_p4.x, 0.1), ",", snappedf(_p4.z, 0.1))
				_i4 += 1
		await get_tree().process_frame
		await get_tree().process_frame
		await _shots3_grab("a")
		return
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 60000:
		await get_tree().process_frame
	if player != null and player.has_method("jump_from_plane"):
		player.jump_from_plane()
	while player != null and not player.is_on_floor() and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	print("SHOTS3 landed t=", snappedf(float(match_time), 0.1))
	await _shots3_grab("a")
	await _shots3_wait(10.0)
	await _shots3_grab("b")
	await _shots3_wait(12.0)
	await _shots3_grab("c")
	print("SHOTS3 done t=", snappedf(float(match_time), 0.1), " alive=", alive_count())
	get_tree().quit()


func _shots3_wait(sec: float) -> void:
	var _w := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < _w:
		await get_tree().process_frame


func _shots3_grab(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png("/workspace/shots/shot_" + tag + ".png")
		print("SHOTS3 saved ", tag, " t=", snappedf(float(match_time), 0.1))


func _sdcap() -> void:
	# أداة التقاط مؤقتة (مش جزء من اللعبة): كاميرا اللاعب على الأرض في نقطة ثابتة + كادر.
	var _pos := Vector2(298.4, -106.1)
	for _a in OS.get_cmdline_user_args():
		if _a.begins_with("--at="):
			var _p: PackedStringArray = _a.substr(5).split(",")
			if _p.size() == 2:
				_pos = Vector2(float(_p[0]), float(_p[1]))
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 30000:
		await get_tree().process_frame
	if player == null:
		print("SDCAP no_player")
		get_tree().quit()
		return
	player.global_position = Vector3(_pos.x, height_at(_pos.x, _pos.y) + 1.2, _pos.y)
	player.velocity = Vector3.ZERO
	# ٢٩-١٢: كان ١٠ فريم — الكاميرا ما كانتش استقرت والجسم كان في الكادر.
	for _i in 16:
		await get_tree().process_frame
	for _l in get_tree().get_nodes_in_group("sun"):
		if _l is DirectionalLight3D:
			var _d := _l as DirectionalLight3D
			if OS.get_cmdline_user_args().has("--nodshadow"):
				_d.shadow_enabled = false
				print("SDCAP shadows OFF")
			print("SDCAP sun max_dist=", snappedf(_d.directional_shadow_max_distance, 0.1), " shadow=", _d.shadow_enabled, " energy=", snappedf(_d.light_energy, 0.01))
	var _cam := get_viewport().get_camera_3d()
	print("SDCAP pos=", player.global_position, " on_floor=", player.is_on_floor(), " cam=", (_cam.global_position if _cam != null else Vector3.ZERO), " cam_rot=", (_cam.rotation_degrees if _cam != null else Vector3.ZERO))
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/town_sd.png")
	print("SDCAP saved ", img.get_width(), "x", img.get_height())
	get_tree().quit()


func _hudshot() -> void:
	# 24-12 (main ٥:٢٦): تحت xvfb الفريم بياخد ١٠٠+ ملي ثانية، فـ٢٠٠ فريم انتظار = ٢٥ ثانية
	# زيادة على تحميل العالم ⇒ الرن بيتقطع قبل الحفظ. مع --fastshot بننزّل اللاعب فورًا
	# وبنسقّف الانتظار على ٦٠ فريم.
	var _fast := OS.get_cmdline_user_args().has("--fastshot")
	var _keepmsg := OS.get_cmdline_user_args().has("--keepmsg")
	# 24-12: نص الهبوط بيتشال بمجرد ما اللاعب يسيب الطيارة (hud.gd:_process)،
	# فكادر النص لازم يبقى واللاعب لسه في الطيارة — من غير إنزال ومن غير انتظار أرض.
	if _fast and not _keepmsg and player != null and player.has_method("jump_from_plane"):
		player.jump_from_plane()
	# 23-12: الكادر لازم يكون بعد ما اللاعب ينزل على الأرض — قبل كده الكاميرا في السما.
	for i in (4 if _keepmsg else (60 if _fast else 200)):
		await get_tree().process_frame
		if player != null and player.is_inside_tree() and player.is_on_floor():
			break
	# 23-12: قياس وضعية الأفاتار بالأرقام (مش كادر) — بعد ما الكليب يتشغّل.
	if player != null and "rig" in player:
		var _rig = player.rig
		if _rig != null and _rig.has_method("print_pose_probe"):
			_rig.print_pose_probe()
		if _rig != null and OS.get_cmdline_user_args().has("--armcal"):
			_rig.arm_calibrate()
	if plane != null:
		var psz := Vector3.ZERO
		for mi in plane.find_children("*", "MeshInstance3D", true, false):
			var mm := (mi as MeshInstance3D).mesh
			if mm != null:
				var bb: AABB = mm.get_aabb()
				var ws: Vector3 = bb.size * (mi as Node3D).global_transform.basis.get_scale()
				psz = Vector3(maxf(psz.x, ws.x), maxf(psz.y, ws.y), maxf(psz.z, ws.z))
		print("PLANESIZE aabb_m=", psz, " player_h=1.8 ratio=", snappedf(maxf(psz.x, psz.z) / 1.8, 0.1))
	print("HUDSHOT grounded=", player != null and player.is_on_floor(), " y=", snappedf(player.global_position.y, 0.1) if player != null else -1.0)
	if OS.get_cmdline_user_args().has("--posedbg") and player != null:
		var rg = player.get("rig")
		if rg != null:
			print("POSEDBG gun_baked=", rg._gun_baked, " ik_ready=", rg._ik_ready, " arm_clip_on=", rg._arm_clip_on())
			var ap: AnimationPlayer = rg.anim if rg.anim != null else rg.human_anim
			if ap != null:
				print("POSEDBG anim=", ap.name, " assigned=", ap.assigned_animation)
				print("POSEDBG clips=", ap.get_animation_list().slice(0, 20))
			if rg.skel != null:
				var nms := []
				for i in min(60, rg.skel.get_bone_count()):
					nms.append(rg.skel.get_bone_name(i))
				print("POSEDBG skel_bones=", rg.skel.get_bone_count(), " names=", nms)
			if rg.skel != null:
				for bn in ["mixamorig_LeftArm", "mixamorig_RightArm", "mixamorig_LeftHand", "mixamorig_RightHand"]:
					var bi: int = int(rg.bone.get(bn, -1))
					if bi >= 0:
						var wp: Vector3 = rg.skel.global_transform * rg.skel.get_bone_global_pose(bi).origin
						print("POSEDBG bone=", bn, " world=", wp.snapped(Vector3(0.01, 0.01, 0.01)))
		else:
			print("POSEDBG player has no rig")
	# 23-12 (main ٩:٤٥): «قيس على ٣٩٠» — الشاشة الحقيقية موبايل ٣٩٠ عرض. الكادر
	# الافتراضي ٨٤٤×٣٩٠ أفقي، فبنقدر نغيّر مقاس النافذة وقت التشغيل (من غير لمس
	# project.godot) ونصوّر على ٣٩٠×٨٤٤.
	# 24-12: مقاس نافذة حر للقياس على ٣٦٠/٣٩٠/٤٣٠ (قاعدة الحجم المقروء)
	for _wa in OS.get_cmdline_user_args():
		if _wa.begins_with("--win="):
			var _wh: PackedStringArray = _wa.substr(6).split("x")
			if _wh.size() == 2:
				get_window().size = Vector2i(int(_wh[0]), int(_wh[1]))
				print("WINSIZE win=", get_window().size)
	if OS.get_cmdline_user_args().has("--portrait"):
		if not OS.get_cmdline_user_args().has("--win="):
			get_window().size = Vector2i(390, 844)
		print("WINSIZE set=", get_window().size, " viewport=", get_viewport().get_visible_rect().size)
		for _pw in 6:
			await get_tree().process_frame
	# 23-12 (طلب main): كادر يوري بانر الرسائل تحت الـHUD مش فوقه
	if hud != null and OS.get_cmdline_user_args().has("--keepmsg"):
		# 24-12: كادر لنص الهبوط زي ما بيظهر في اللعب — نفس التعبير اللي في hud._ready
		_say("اضغط مسافة للهبوط من الطائرة" if (hud != null and not hud.touch) else "دوس زر قفز للهبوط")
		if hud != null:
			hud.message_left = 999.0
	elif hud != null:
		_say("الحقيبة مليانة")
	# 23-12 (main ٢:١٠): الكادر كان بياخد أول فريم من الأنيميشن (وضعية بلاستيكية).
	# ٤٠ فريم بتخلي الوقفة تستقر قبل التصوير.
	var _nf := 4 if OS.get_cmdline_user_args().has("--fastshot") else 18
	for i in _nf:
		await get_tree().process_frame
	await _drawn_frame()
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/hud390.png")
	# 24-12 (main ٦:٣٦): «المستطيل الأخضر في الملعب» — نطبع أقرب ميش لنقطة الشاشة
	for _pa in OS.get_cmdline_user_args():
		if _pa.begins_with("--pickpx="):
			var _xy: PackedStringArray = _pa.substr(9).split(",")
			if _xy.size() == 2:
				var _cam2 := get_viewport().get_camera_3d()
				var _tgt := Vector2(float(_xy[0]), float(_xy[1]))
				var _best := 1e9
				var _bname := "NONE"
				for _mi in find_children("*", "MeshInstance3D", true, false):
					if not (_mi is MeshInstance3D) or not _mi.is_visible_in_tree():
						continue
					var _sp: Vector2 = _cam2.unproject_position((_mi as MeshInstance3D).global_transform.origin)
					var _d2: float = _sp.distance_to(_tgt)
					if _d2 < _best:
						_best = _d2
						var _sz: Vector3 = Vector3.ZERO
						if (_mi as MeshInstance3D).mesh != null:
							_sz = (_mi as MeshInstance3D).mesh.get_aabb().size
						_bname = "name=%s path=%s mesh=%s aabb_m=%s screen=%s dist_px=%.1f parent=%s" % [
							_mi.name, str(_mi.get_path()), (_mi as MeshInstance3D).mesh.resource_path if (_mi as MeshInstance3D).mesh != null else "null",
							str(_sz), str(_sp.round()), _d2, _mi.get_parent().name]
				print("PICKPX ", _tgt, " -> ", _bname)
	print("HUDSHOT saved ", img.get_size(), " player=", player != null, " dead=", player.dead if player != null else true, " hp=", snappedf(player.hp, 0.1) if player != null else -1.0)
	var meshes := 0
	var bones := 0
	if player != null and player.rig != null:
		for mi3 in player.rig.find_children("*", "MeshInstance3D", true, false):
			meshes += 1
		for sk3 in player.rig.find_children("*", "Skeleton3D", true, false):
			bones = maxi(bones, (sk3 as Skeleton3D).get_bone_count())
	print("CHARSHAPE meshes=", meshes, " bones=", bones)
	# كادر تاني بعد ٥ خطوات — يتأكد إن الـHUD ثابت ومش بيتحرك مع الكاميرا
	var fwd: Vector3 = -player.global_transform.basis.z
	player.global_position += Vector3(fwd.x, 0.0, fwd.z).normalized() * 5.0
	for i in 20:
		await get_tree().process_frame
	await _drawn_frame()
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png("/workspace/shots/hud390_walk.png")
	print("HUDSHOT walk saved ", img2.get_size())
	# 28-12: قياس ٦٠ ثانية محتاج الرن يفضل شغال بعد كادر الـHUD.
	if not OS.get_cmdline_user_args().has("--noshotquit"):
		preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:888")


# 23-12 (main ٢:٠٥): فحص شامل — كل ميش في المشهد: أقل نقطة فيه مقابل الأرض تحته.
func _audit() -> void:
	for i in 240:
		await get_tree().process_frame
		if player != null and player.is_inside_tree() and player.is_on_floor():
			break
	var space := get_world_3d().direct_space_state
	var total := 0
	var floating := 0
	var sunk := 0
	var rows: Array = []
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var aabb: AABB = mi.global_transform * mi.mesh.get_aabb()
		var c: Vector3 = aabb.get_center()
		var from := Vector3(c.x, aabb.position.y + 60.0, c.z)
		var q := PhysicsRayQueryParameters3D.create(from, Vector3(c.x, aabb.position.y - 60.0, c.z))
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var gy: float = (hit["position"] as Vector3).y
		var gap: float = aabb.position.y - gy
		total += 1
		if gap > 0.35:
			floating += 1
			rows.append([String(mi.name), snappedf(gap, 0.01)])
		elif gap < -0.35:
			sunk += 1
			rows.append([String(mi.name), snappedf(gap, 0.01)])
	print("AUDIT meshes=", total, " floating=", floating, " sunk=", sunk, " ok=", total - floating - sunk)
	for r in rows.slice(0, 12):
		print("AUDIT_BAD ", r[0], " gap_m=", r[1])
	preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:924")



# 27-12 (main): باراميترات التشغيل مش بتوصل في الويب — OS.get_cmdline_user_args() بتقرا
# سطر الأوامر بس، وبناء الويب بيتشغّل من URL. بنقرا ?name=1 كمان.
func _debug_allowed() -> bool:
	if OS.is_debug_build() or OS.has_feature("editor"):
		return true
	return OS.get_cmdline_user_args().has("--allowdebug")


func _dbg_val(n: String) -> String:
	if not OS.has_feature("web") or not _debug_allowed():
		return ""
	var d: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('debug')", true)
	if d == null:
		return ""
	for part in str(d).split(","):
		var kv := part.split("=")
		if kv.size() >= 1 and String(kv[0]) == n:
			return String(kv[1]) if kv.size() > 1 else "1"
	return ""


func _dbg_flag(n: String) -> bool:
	if OS.get_cmdline_user_args().has("--" + n):
		return true
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('%s')" % n, true)
		if v != null and str(v) != "" and str(v) != "0":
			return true
		var dv := _dbg_val(n)
		if dv != "" and dv != "0":
			return true
	return false

func _sidex() -> void:
	# 27-12: قياس انفراج الدراع — مسافة عظمة اليد عن محور الجسم أفقيًا.
	var _t0 := Time.get_ticks_msec()
	while (player == null or player.rig == null) and Time.get_ticks_msec() - _t0 < 60000:
		await get_tree().process_frame
	if player == null:
		print("SIDEX no player")
		return
	if player.rig == null:
		print("SIDEX player but rig=null")
		return
	var sk: Skeleton3D = null
	for _s in player.rig.find_children("*", "Skeleton3D", true, false):
		sk = _s
		break
	if sk == null:
		print("SIDEX no skeleton")
		return
	for _w in 40:
		await get_tree().process_frame
	var hi := -1
	var pi := -1
	for b in sk.get_bone_count():
		var nm := String(sk.get_bone_name(b)).to_lower()
		if nm.ends_with("r hand") or nm == "hand_r":
			hi = b
		if nm.ends_with("pelvis") or nm == "pelvis" or nm == "root":
			pi = b
	if hi < 0:
		print("SIDEX no hand bone; bones=", sk.get_bone_count())
		return
	var hw: Vector3 = (sk.global_transform * sk.get_bone_global_pose(hi)).origin
	var rw: Vector3 = (sk.global_transform * sk.get_bone_global_pose(pi)).origin if pi >= 0 else sk.global_transform.origin
	print("SIDEX hand=", sk.get_bone_name(hi), " side_x=", snappedf(absf(hw.x - rw.x), 0.001),
		" hand_y=", snappedf(hw.y - rw.y, 0.001), " anim=", (player.rig.human_anim.current_animation if player.rig.get("human_anim") != null else "?"))


func _animdbg() -> void:
	# 23-12 (main ١٢:٥٩ و١:٠١): أرقام السلاح + قياس شكل الحركة — كله من التشغيل نفسه.
	for d in [10.0, 60.0, 200.0, 445.0]:
		var b: float = player.damage_at("m416", d)
		print("DMG m416 m=%d base=%.1f vest1=%.1f vest2=%.1f vest3=%.1f" % [int(d), b, b * 0.70, b * 0.60, b * 0.45])
	for k in ["m416", "akm", "ar", "smg"]:
		var sp = player.WEAPONS[k]
		print("SPEC ", k, " mag=", sp["mag"], " rpm=", snappedf(60.0 / float(sp["rate"]), 1.0), " reload=", sp["reload"], " prime=", sp["prime"], " end=", sp.get("end", -1.0))
	print("SPEEDS ", player.SPEEDS, " sprint=", player.SPRINT_SPEED)
	var sk: Skeleton3D = null
	var ap: AnimationPlayer = null
	if player.rig != null:
		for s1 in player.rig.find_children("*", "Skeleton3D", true, false):
			sk = s1
			break
		for a1 in player.rig.find_children("*", "AnimationPlayer", true, false):
			ap = a1
			break
	if sk == null or ap == null:
		print("ANIMDBG no skeleton/player")
		preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:947")
		return
	print("ANIMDBG bones=", sk.get_bone_count(), " clips=", ap.get_animation_list().size(), " ", ap.get_animation_list())
	var fi := -1
	for bi in sk.get_bone_count():
		var bn := sk.get_bone_name(bi).to_lower()
		if bn.contains("foot") and (bn.ends_with("l") or bn.contains("left")):
			fi = bi
	if fi < 0:
		for bi in sk.get_bone_count():
			if sk.get_bone_name(bi).to_lower().contains("foot"):
				fi = bi
				break
	print("FOOT bone=", sk.get_bone_name(fi) if fi >= 0 else "NONE")
	for cn in ap.get_animation_list():
		var an: Animation = ap.get_animation(cn)
		print("CLIP ", cn, " len=", snappedf(an.length, 0.01), " tracks=", an.get_track_count(), " loop=", an.loop_mode)
		if fi < 0:
			continue
		ap.play(cn, 0.0)
		var mn := 1e9
		var mx := -1e9
		var ymin := 1e9
		for i in 120:
			await get_tree().process_frame
			var wp: Vector3 = sk.global_transform * sk.get_bone_global_pose(fi).origin
			var fwd: float = (wp - player.global_position).dot(-player.global_transform.basis.z)
			mn = minf(mn, fwd)
			mx = maxf(mx, fwd)
			ymin = minf(ymin, wp.y - player.global_position.y)
		var stride: float = mx - mn
		var per: float = an.length / maxf(ap.speed_scale, 0.01)
		print("STRIDE ", cn, " stride_m=", snappedf(stride, 0.001), " period_s=", snappedf(per, 0.01), " implied_mps=", snappedf(stride / per, 0.01), " foot_lowest_m=", snappedf(ymin, 0.001))
	print("ANIMFPS engine_fps=", Engine.get_frames_per_second(), " speed_scale=", ap.speed_scale)
	print("ROT turn_rate=", player.get("TURN_SPEED") if player.get("TURN_SPEED") != null else -1.0)
	preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:982")


func _exit_tree() -> void:
	# 23-12 (main ٤:٤١): تحرير ستريمات الصوت قبل إغلاق الشجرة — كان بيفضل
	# «3 resources still in use at exit» في اللوج.
	Sfx.shutdown()


# ===== بند ١٩: شاشة تحميل =====
var _load_layer: CanvasLayer = null
# 23-12 (بند ٣): شريط تحميل بنسبة حقيقية — كل خطوة بناء بتزيد العدّاد،
# والشريط من Kenney UI (مش draw_*) زي قاعدة «أي UI بمصدر جاهز».
var _load_fill: ColorRect = null
var _load_pct: Label = null
var _load_done := 0
const LOAD_STEPS := 10
const LOAD_BAR_W := 520.0
const LOAD_BAR_H := 34.0

var _load_t0 := 0
var _load_frame_max := 0


func _show_loading() -> void:
	_load_t0 = Time.get_ticks_msec()
	_load_layer = CanvasLayer.new()
	_load_layer.layer = 128
	add_child(_load_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.07, 0.09, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_layer.add_child(bg)
	# 23-12: الكلام كان مزيّح يمين — الحاوية بقت مليانة الشاشة والنص في نصها.
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_load_layer.add_child(box)
	var t := Label.new()
	t.text = "أولامي زون"
	t.add_theme_font_size_override("font_size", 44)
	t.add_theme_color_override("font_color", Color(1.0, 0.93, 0.75))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var sub := Label.new()
	sub.text = "بنجهّز الخريطة والمباني…"
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_font_override("font", load("res://fonts/IBMPlexSansArabic-Bold.ttf"))
	sub.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	# شريط التقدم: مسار رمادي + تعبئة خضراء، مقصوصة بعرض النسبة
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(LOAD_BAR_W, LOAD_BAR_H)
	bar.size = Vector2(LOAD_BAR_W, LOAD_BAR_H)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(bar)
	# 24-12 (مراجع زون): الشريط كان TextureRect من Kenney — وفي البيلد المنشور
	# الصورة مش بتتحمّل، فالشريط بيطلع **غير مرئي** (مقاس: كادر التحميل فيه نص
	# وبلا شريط وبلا نسبة). بقى ColorRect مرسوم — مستحيل يختفي مهما نقصت الأصول.
	var track := ColorRect.new()
	track.color = Color(0.16, 0.20, 0.24, 1.0)
	track.position = Vector2.ZERO
	track.size = Vector2(LOAD_BAR_W, LOAD_BAR_H)
	bar.add_child(track)
	_load_fill = ColorRect.new()
	_load_fill.color = Color(0.30, 0.78, 0.45, 1.0)
	_load_fill.position = Vector2(5, 5)
	_load_fill.size = Vector2(0, LOAD_BAR_H - 10.0)
	bar.add_child(_load_fill)
	_load_pct = Label.new()
	_load_pct.text = "0%"
	_load_pct.add_theme_font_size_override("font_size", 20)
	# 26-12: نفس سبب السبلاش — «%d%%  ·  %s» محتاجة خط فيه % و· ولاتيني
	_load_pct.add_theme_font_override("font", load("res://fonts/IBMPlexSansArabic-Bold.ttf"))
	_load_pct.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	_load_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_load_pct)
	_load_done = 0
	print("LOADING shown steps=", LOAD_STEPS)

# 23-12 (بند ٣): خطوة خلصت من خطوات البناء — الشريط بيتحرك بالرقم الحقيقي.
func _load_progress(step_name: String) -> void:
	# 26-12 (جهاز حقيقي): التحميل كان بيقف ٣٤ ث عند «المواد» — الطباعة كانت قبل الخطوة
	# فمكانش باين مين اللي واخد الوقت. بقى كل سطر بيطبع مدة الخطوة اللي قبله.
	var _now := Time.get_ticks_msec()
	if _load_last_ms > 0:
		print("LOAD_STEP name=", _load_last_name, " ms=", _now - _load_last_ms)
	_load_last_ms = _now
	_load_last_name = step_name
	_load_done += 1
	var pct := int(round(100.0 * float(_load_done) / float(LOAD_STEPS)))
	if _load_fill != null:
		_load_fill.size = Vector2(maxf(0.0, (LOAD_BAR_W - 10.0) * float(pct) / 100.0), LOAD_BAR_H - 10.0)
	if _load_pct != null:
		_load_pct.text = "%d%%  ·  %s" % [pct, step_name]
	print("LOADING pct=", pct, " step=", step_name, " at=", Time.get_ticks_msec() - _load_t0, "ms")
	# دليل بصري: كادر في نص التحميل — `--loadshot2`
	if pct >= 50 and OS.get_cmdline_user_args().has("--loadshot2"):
		_capture_loading.call_deferred()


# 23-12: صور Kenney بتتحمّل من الملف مباشرة — الـ`.ctex` مش موجود في التصدير،
# و`load()` بيرجّع null (مقاس في اللوج: Failed loading resource … .ctex).
func _load_tex(path: String) -> Texture2D:
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null and FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			t = ImageTexture.create_from_image(img)
			print("LOADTEX runtime ", path.get_file(), " ", img.get_width(), "x", img.get_height())
	return t


# 23-12 (بند ٧٤): رجوع للوبي من شاشة النهاية — بنقفل الأوضة ونعيد تحميل المشهد
func back_to_lobby() -> void:
	print("BACK_TO_LOBBY")
	Net.leave()
	Net.started = false
	get_tree().reload_current_scene()


# 24-12 (main ٤:٣٣): كل مسار تصوير بيضبط النافذة على ٣٩٠×٨٤٤ — عشان مفيش كادر
# يطلع بلاندسكيب بالغلط (كان بيقطّع اللوحات ويصغّر الخط).
func _portrait() -> void:
	if get_window().size != Vector2i(390, 844):
		get_window().size = Vector2i(390, 844)
	await get_tree().process_frame
	print("WINSIZE portrait=", get_window().size, " viewport=", get_viewport().get_visible_rect().size)


func _endshot() -> void:
	await _portrait()
	# 23-12: كادر نهاية الماتش — بيثبت إن XP والترتيب بيظهروا فعلًا
	for i in 30:
		await get_tree().process_frame
	# 23-12 (main ١١:٤٧): كادر بقتل = ٠ عشان عيب «قتلت ٠٠» يتقاس بدل ما يتخمّن
	# 23-12 (main ١٢:٠٢): كادر فوز بقيم واقعية عشان تتأكد صيغة الوقت والقتل والمستوى.
	# (القيم دي بتتحط من أداة التصوير — الصيغة اللي بنقيسها هي موضوع الكادر.)
	if player != null:
		player.kills = 0 if OS.get_cmdline_user_args().has("--endzero") else 4
	match_time = 102.0
	record_match(3, true, 1)
	# 28-12 (مهند): كادر الخسارة — نفس الشاشة بمسار الخسارة.
	if OS.get_cmdline_user_args().has("--endlose"):
		# 28-12 (main): «٧ من ١» رقم غلط. الترتيب بيتحسب من عدد الأحياء الحقيقي.
		_finish(false, maxi(1, alive_count() + 1))
	else:
		_finish(true, 1)
	for i in 20:
		await get_tree().process_frame
	await _drawn_frame()
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png("/workspace/shots/end390.png")
		print("ENDSHOT saved ", img.get_size(), " xp_gain=", last_xp_gain)
	preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:1134")


func _capture_loading() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png("/workspace/shots/loading50.png")
		print("LOADSHOT50 saved ", img.get_size())
	preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:1144")


func _hide_loading() -> void:
	if _load_layer != null:
		_load_layer.queue_free()
		_load_layer = null
		print("LOADING hidden total=", Time.get_ticks_msec() - _load_t0, "ms", " FRAME_MAX ms=", _load_frame_max)


func size_hint_x() -> float:
	return get_viewport().get_visible_rect().size.x


var _bootlog = null
func _init() -> void:
	var _f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if _f != null:
		var _d = JSON.parse_string(_f.get_as_text())
		if _d is Dictionary and _d.has("map") and _d["map"].has("world_size_m"):
			HALF = float(_d["map"]["world_size_m"]) / 2.0
		if _d is Dictionary and _d.has("progression") and _d["progression"].has("xp_per_level"):
			XP_PER_LEVEL = int(_d["progression"]["xp_per_level"])
	XP_PER_LEVEL = XPRules.need(1)



# ٣١-١٢ (main): «كام أصل اتحمّل فعلًا جوه اللعبة» — رقم مش «الملف موجود في الشجرة».
# النسخة المصدَّرة مفيهاش ملفات المصدر (فيها المستورد بس)، فوجود الملف في الشجرة
# مش دليل. السطر ده بيحمّل كل مسار في data/asset_manifest.json بـload() ويطبع العدّ،
# وبيتنفذ في أي تشغيل: رن الـCI وعلى تليفون مهند — ونفس الرقم هو الحكم.
func _deferred_boot_probes() -> void:
	# ٢-١-٢٠٢٧ (main): سطر باسم العقدة وحالتها قبل أي شغل — جودو بيطبع node.h:485 من غير اسم.
	print("BOOT_PROBES node=", get_path(), " inside=", is_inside_tree(),
		" started=", Net.started, " want_match=", Engine.get_meta("awlamy_start_match", false))
	if not is_inside_tree():
		print("BOOT_PROBES skipped=not_inside_tree")
		return
	if Net.started or Engine.get_meta("awlamy_start_match", false):
		print("BOOT_PROBES skipped=match_starting")
		return
	_asset_load_probe()
	_physbench()
	_show_prev_log()


func _asset_load_probe() -> void:
	var man := "res://data/asset_manifest.json"
	if not FileAccess.file_exists(man):
		print("ASSETLOAD total=0 ok=0 fail=0 why=no_manifest")
		return
	var txt := FileAccess.get_file_as_string(man)
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY or not d.has("paths"):
		print("ASSETLOAD total=0 ok=0 fail=0 why=bad_manifest")
		return
	var paths: Array = d["paths"]
	var ok := 0
	var failed: Array[String] = []
	var t0 := Time.get_ticks_msec()
	for p in paths:
		var r = ResourceLoader.load(String(p), "", ResourceLoader.CACHE_MODE_IGNORE)
		if r != null:
			ok += 1
		else:
			failed.append(String(p))
	print("ASSETLOAD total=", paths.size(), " ok=", ok, " fail=", failed.size(),
		" ms=", Time.get_ticks_msec() - t0, " failed=", failed)

func _ready():
	# ٣١-١٢ (main): إحنا أعمى على الأرجومنتس اللي بتوصل للتطبيق. السطر ده بيطبعها
	# من جوه النسخة المصدَّرة، عشان نعرف الفلاج وصل ولا لأ بالرقم مش بالتخمين.
	print("ARGV args=", OS.get_cmdline_args(), " user=", OS.get_cmdline_user_args(),
		" platform=", OS.get_name(), " pkg=", ProjectSettings.get_setting("application/config/name", ""))
	# ٢-١-٢٠٢٧ (main): الفحوصات المؤجّلة كانت بتشتغل في نفس الفريم اللي الماتش بيبدأ فيه
	# (AUTO_START from char_select) — أي بعد ما الشجرة القديمة اتحررت، فبتنادي get_tree()
	# على عقدة بره الشجرة: 66 خطأ data.tree is null والانهيار بعد آخرها بـ0 مللي.
	# بقت مؤجّلة عبر دالة واحدة بتتحقق من الشجرة ومن بدء الماتش قبل أي شغل.
	RunLog.boot()
	_deferred_boot_probes.call_deferred()
	print("BUILD_TAG ", BuildTag.TAG)
	print("BUILD_SHA ", BuildTag.SHA)
	print("BUILD_STAMP ", BuildTag.STAMP)
	# ٢-١-٢٠٢٧ (main): سطر reload_returned كان بيتطبع بعد call_deferred — والـdeferred بيرجع
	# فورًا، فالرقم اللي طلع (0 مللي) مكانش معناه إن التحميل خلص. بقى بيتطبع هنا: أول لحظة
	# المشهد الجديد اشتغل فعلًا.
	if Engine.has_meta("awlamy_reload_at"):
		var _rl := int(Engine.get_meta("awlamy_reload_at"))
		print("CHAR_APPLY reload_returned ms=", Time.get_ticks_msec(), " since_reload=", Time.get_ticks_msec() - _rl)
		Engine.remove_meta("awlamy_reload_at")
	# ٢٩-١٢: موديول التحليلات المحلي (٢٢) — بلا شبكة، بيكتب أحداث محلية بس.
	Analytics.start()
	# ٢٩-١٢: `NetConfig.refresh()` كان صفر نداء في كود اللعبة — لاعب جديد بيقعد على عنوان ""
	# للأبد. النداء هنا، والعنوان من data/zone_modes.json (مش من الكود).
	var _ne := ""
	var _nf := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if _nf != null:
		var _nj = JSON.parse_string(_nf.get_as_text())
		_nf.close()
		if _nj is Dictionary and (_nj as Dictionary).has("net"):
			_ne = str(((_nj as Dictionary)["net"] as Dictionary).get("netcfg_endpoint", ""))
	var _src := "cache" if NetConfig.load_cache() else ("data" if _ne != "" else "none")
	NetConfig.refresh(_ne)
	print("NETCFG boot=fetch url=", (String(_ne).get_slice("//", 1).get_slice("/", 0) if _ne != "" else "-"),
		" source=", _src, " ok=", NetConfig.state != "failed")
	# ٢٩-١٢: إعدادات الدائرة من الملف قبل أي استخدام لـRADII
	_load_zone_cfg()
	# ٣٠-١٢ (عيب ١٧): أول تقليص من جدول النمط — الجدول بقى محمّل دلوقتي، مش ٣٠ ث ثابتة.
	zone_timer = _stage_wait(0)
	print("ZONE_TIMER_INIT wait0_s=", snappedf(zone_timer, 0.1), " stages=", RADII.size(), " total_s=", ZONE_TOTAL_S)
	zone_radius = float(RADII[0])
	from_radius = zone_radius
	_print_zone_stage()
	# ٢٩-١٢ (مهند): ?perf=1 بيشتغل على الويب بس لأن query_param بيرجّع "" على الديسكتوب/الموبايل
	# (diag_log.gd:34). عشان السطر يطلع على الجهاز: --perf كـuser arg.
	_perf_on = DiagLog.query_param("perf") == "1" or OS.get_cmdline_user_args().has("--perf")
	# 27-12 (main): تشخيص — ?time_scale=8 في رابط الويب. مفيش باراميتر ⇒ اللعبة زي ما هي.
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var _ts := str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('time_scale')", true))
		if _ts.is_valid_float():
			Engine.time_scale = clampf(_ts.to_float(), 0.1, 20.0)
			print("TIME_SCALE ", Engine.time_scale)
	# 27-12: السقف مش مربوط بـtime_scale — المحرك بيضربه في time_scale بنفسه.
	# اللي بيوقف ساعة اللعبة هو إن السقف أقل من عدد الخطوات اللي الفريم محتاجها.
	Engine.max_physics_steps_per_frame = 32
	# 27-12 (studio): ٣٠ تيك على الموبايل والويب، ٦٠ ديسكتوب، و?ticks= يغلب
	var _ticks: int = 60 if OS.has_feature("desktop") else 30
	var _qt: String = DiagLog.query_param("ticks")
	if _qt != "" and int(_qt) > 0:
		_ticks = int(_qt)
	Engine.physics_ticks_per_second = _ticks
	print("PHYSSTEPS max_steps=", Engine.max_physics_steps_per_frame, " ticks=", Engine.physics_ticks_per_second, " ticks_url=", _qt, " time_scale=", Engine.time_scale)
	RunLog.w("PHYSSTEPS max_steps=%d ticks=%d time_scale=%.2f" % [Engine.max_physics_steps_per_frame, Engine.physics_ticks_per_second, Engine.time_scale])
	# 27-12 (main): سقف الفريمات ومقياس الرندر — بطارية الجهاز
	if OS.has_feature("mobile"):
		Engine.max_fps = 30
		get_viewport().scaling_3d_scale = 0.6
	else:
		Engine.max_fps = 0
	print("PERFCFG max_fps=", Engine.max_fps, " scaling_3d=", snappedf(get_viewport().scaling_3d_scale, 0.01), " mobile=", OS.has_feature("mobile"))
	if OS.get_cmdline_user_args().has("--shots"):
		_shots_runner()
	print("NET_ABI arch=", Engine.get_architecture_name(), " fusion_supported=", FusionConfig.supported())
	# 26-12: سجل إقلاع + كراش في user://crash.log (الطلب: كراش من غير دليل مرفوض)
	_bootlog = load("res://scripts/bootlog.gd").new()
	add_child(_bootlog)
	_bootlog.boot()
	_boot_ms = Time.get_ticks_msec()
	_setup_modes()
	print("USER_ARGS ", OS.get_cmdline_user_args())
	if OS.get_cmdline_user_args().has("--dmgdbg"):
		_dmgdbg.call_deferred()
		return
	# 24-12: النداء القديم هنا كان بيقفل اللعبة قبل ما اللاعب يتولد (POSEDBG no rig).
	# القياس بقى جوّه _closeshot بعد ما الموضع يتثبت.
		return
	if not Net.started:
		# 28-12 (مهند): شاشة الاختيار بتحط العلامة دي قبل ما ترجع للمشهد ⇒ الماتش يبدأ على طول.
		if Engine.get_meta("awlamy_start_match", false):
			Engine.set_meta("awlamy_start_match", false)
			print("AUTO_START from char_select")
			# مؤجّل: reload_current_scene مش مسموح وهو جوه _ready
			Net.start_match.call_deferred()
			return
		# 23-12: كادر الـHUD على ٣٩٠×٨٤٤ — بيدخل الماتش لوحده ويصوّر ويخرج.
		# 23-12: --endshot كان ناقص من القايمة، فالتشغيل بيه كان بيفضل واقف في المنيو
		# ومش بيدخل الماتش أصلًا (اتأكدت من لوج فاضي: 53 سطر ومفيش LOADING hidden).
		# ٢٩-١٢: --mode=solo (وأي --mode=) لازم يبدأ الماتش على طول.
		var _automode := ""
		for _a in OS.get_cmdline_user_args():
			var _s := str(_a)
			if _s.begins_with("--mode="):
				_automode = _s.substr(7)
		if _automode != "":
			print("AUTO_START mode=", _automode, " frames4=", OS.get_cmdline_user_args().has("--frames4"))
			Net.start_match()
			if OS.get_cmdline_user_args().has("--frames4"):
				_frames4()
			if OS.get_cmdline_user_args().has("--bot"):
				_bot()
			return
		if OS.get_cmdline_user_args().has("--shots3") or OS.get_cmdline_user_args().has("--match60") or OS.get_cmdline_user_args().has("--play60") or OS.get_cmdline_user_args().has("--loottest") or OS.get_cmdline_user_args().has("--combattest") or OS.get_cmdline_user_args().has("--movetest") or OS.get_cmdline_user_args().has("--walktest") or OS.get_cmdline_user_args().has("--kitshow") or OS.get_cmdline_user_args().has("--recvid") or OS.get_cmdline_user_args().has("--botmove") or OS.get_cmdline_user_args().has("--shots10") or OS.get_cmdline_user_args().has("--botshot") or OS.get_cmdline_user_args().has("--botanim") or OS.get_cmdline_user_args().has("--hudshot") or OS.get_cmdline_user_args().has("--mapshot") or OS.get_cmdline_user_args().has("--loadingshot") or OS.get_cmdline_user_args().has("--closeshot") or OS.get_cmdline_user_args().has("--endshot") or OS.get_cmdline_user_args().has("--sdcap") or OS.get_cmdline_user_args().has("--shadowcast") or OS.get_cmdline_user_args().has("--mmclass") or OS.get_cmdline_user_args().has("--spawnprobe") or OS.get_cmdline_user_args().has("--lootgate") or OS.get_cmdline_user_args().has("--planeprobe"):
			Net.start_match()
			if _dbg_flag("sidex") or _dbg_flag("anim"):
				_sidex.call_deferred()
			return
		set_process(false)
		_make_menu()
		return
	if OS.get_cmdline_user_args().has("--closeshot"):
		_closeshot.call_deferred()
	# 24-12 (دمج دفعة ١): تركيب المباني من قطع world-kit — ٣ تركيبات + JSON + كادر
	if OS.get_cmdline_user_args().has("--asm"):
		_asm_shot.call_deferred()
		return
	Input.emulate_mouse_from_touch = false
	if OS.get_cmdline_user_args().has("--audit"):
		_audit.call_deferred()
		return
	if _dbg_flag("sidex") or _dbg_flag("anim"):
		_sidex.call_deferred()
		return
	if OS.get_cmdline_user_args().has("--animdbg"):
		_animdbg.call_deferred()
		return
	if OS.get_cmdline_user_args().has("--match60"):
		_match60.call_deferred()
	if OS.get_cmdline_user_args().has("--play60"):
		_play60.call_deferred()
	if OS.get_cmdline_user_args().has("--sdcap"):
		_sdcap.call_deferred()
	if OS.get_cmdline_user_args().has("--movetest"):
		_movetest.call_deferred()
	if OS.get_cmdline_user_args().has("--walktest"):
		_walktest.call_deferred()
	if OS.get_cmdline_user_args().has("--kitshow"):
		_kitshow.call_deferred()
	if OS.get_cmdline_user_args().has("--recvid"):
		_recvid.call_deferred()
	if OS.get_cmdline_user_args().has("--botmove"):
		_botmove.call_deferred()
	if OS.get_cmdline_user_args().has("--shots10"):
		_shots10.call_deferred()
	if OS.get_cmdline_user_args().has("--botshot"):
		_botshot.call_deferred()
	if OS.get_cmdline_user_args().has("--botanim"):
		_botanim.call_deferred()
	if OS.get_cmdline_user_args().has("--loottest"):
		_loottest.call_deferred()
	if OS.get_cmdline_user_args().has("--lootgate"):
		_lootgate.call_deferred()
	if OS.get_cmdline_user_args().has("--combattest"):
		_combattest.call_deferred()
	if OS.get_cmdline_user_args().has("--shots3"):
		_shots3.call_deferred()
	if OS.get_cmdline_user_args().has("--hudshot"):
		_hudshot.call_deferred()
	# القياس يبدأ مع الماتش نفسه (بعد إحماء ٣ ثواني) مش مع المنيو
	if has_node("/root/Perf"):
		get_node("/root/Perf").start(Perf._perf_sec() if Perf.has_method("_perf_sec") else 60.0)
	# ===== شاشة التحميل (بند ١٩): لوحة فوق كل حاجة من أول فريم، وبتختفي لما
	# العالم يخلص. كل خطوة بناء تقيلة بينها `await` عشان الشاشة ترسم فعلًا.
	_show_loading()
	# 26-12 (قرار مهند ٨:٢٠): التقسيم ملغي — نسخة واحدة كاملة. zone_packs.gd موجود في الشجرة بس مش متفعّل.
	if OS.get_cmdline_user_args().has("--loadingshot"):
		# دليل بصري لشاشة التحميل: فريمين وبعدها صورة وخروج (بدون بناء العالم).
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.save_png("/workspace/shots/loading390.png")
			print("LOADINGSHOT saved ", img.get_size())
		preload("res://scripts/bootlog.gd").q(get_tree(), "main.gd:1212")
		return
	load_points()
	_load_progress("الحفظ")
	# 23-12 (بند ١): دخول Nakama في الخلفية — لو فشل، اللعبة بتكمل offline.
	if has_node("/root/Nakama"):
		get_node("/root/Nakama").login()
	seed(Net.match_seed)
	noise.seed = randi()
	noise.frequency = 0.008
	noise.fractal_octaves = 4
	# ٢-١-٢٠٢٧ (main): الـwarm-up بقى أول حاجة في بناء العالم. الدليل من جهاز حقيقي:
	# لوج vc316 كامل 49238 سطر وفيه SHADER_WARM = صفر — يعني الانهيار بيحصل قبل ما
	# الحلقة توصل، لأنها كانت بعد _pick_house_spots/_build_house_grid. المواد وشيدرزها
	# بتتعمل دلوقتي قبل أي حاجة تقيلة، وكل خطوة بتطبع سطرها عشان نعرف الانهيار عند أنهي خطوة.
	print("WORLD_STEP n=0 name=ready_enter ms=", Time.get_ticks_msec())
	await _make_materials()
	_load_progress("المواد")
	print("WORLD_STEP n=1 name=materials_done ms=", Time.get_ticks_msec())
	await get_tree().process_frame
	print("WORLD_STEP n=2 name=frame_after_materials ms=", Time.get_ticks_msec())
	_pick_house_spots()
	print("WORLD_STEP n=3 name=house_spots ms=", Time.get_ticks_msec())
	_build_house_grid()
	_load_progress("مواقع المباني")
	print("WORLD_STEP n=4 name=house_grid ms=", Time.get_ticks_msec())
	await get_tree().process_frame
	print("WORLD_STEP n=5 name=frame_after_grid ms=", Time.get_ticks_msec())
	world = World.new()
	world.name = "World"
	add_child(world)
	await world.build(self)
	_rssp("after_world_build")
	# 24-12 (main ١:٠٦): الميني-ماب الموحّد — كان في الريبو ومفيش حاجة بتستدعيه.
	# بياخد مصدره من World.street_roads اللي _make_streets() بتملاها.
	var _mm_script = preload("res://scripts/zone_minimap.gd")
	var _mm = _mm_script.new()
	_mm.name = "ZoneMinimap"
	add_child(_mm)
	_mm.setup(null, self)
	print("ZONEMM spawned")
	_rssp("after_minimap")
	_load_progress("العالم")
	await get_tree().process_frame
	env_node = Env.new()
	env_node.name = "Env"
	add_child(env_node)
	env_node.build(self)
	# ٢٩-١٢ (main ١٢:٤٤): مفاتيح قياس الرام لـllvmpipe — كل واحد لوحده، والرقم من /proc.
	# شرط التشغيل: --lownomsaa / --lownoshadow / --lownopost بس.
	_apply_mem_toggles()
	_rssp("after_env")
	# 29-12: قياس الضباب والكاميرا الفعليين — الكادر بيقارن قبل/بعد من السطر ده.
	var _we0 = env_node.get("world_env")
	if _we0 != null:
		var _e0: Environment = (_we0 as WorldEnvironment).environment if _we0 is WorldEnvironment else _we0
		if _e0 != null:
			var _cf := -1.0
			var _cv := get_viewport().get_camera_3d()
			if _cv != null:
				_cf = _cv.far
			print("ENVFOG begin=%.1f end=%.1f density=%.4f cam_far=%.1f" % [_e0.fog_depth_begin, _e0.fog_depth_end, _e0.fog_density, _cf])
	_load_progress("البيئة")
	await get_tree().process_frame
	_make_sounds()
	_rssp("after_sounds")
	_load_progress("الصوت")
	_make_zone()
	_rssp("after_zone")
	_load_progress("المنطقة")
	await get_tree().process_frame
	_spawn_vehicles()
	_rssp("after_vehicles")
	_load_progress("المركبات")
	_spawn_ual_characters()
	_rssp("after_characters")
	_load_progress("الشخصيات")
	Settings.apply_all(get_tree())
	# ٢٩-١٢: جرد الإضاءة — كل DirectionalLight في الشجرة وقيمه، ومين في مجموعة sun.
	for _l in get_tree().get_nodes_in_group("sun"):
		if _l is DirectionalLight3D:
			var _d := _l as DirectionalLight3D
			print("SUN_AUDIT grp=sun name=", _d.name, " shadow=", _d.shadow_enabled,
				" max_dist=", snappedf(_d.directional_shadow_max_distance, 0.1),
				" energy=", snappedf(_d.light_energy, 0.01), " rot=", _d.rotation_degrees)
	var _all := 0
	for _n in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_all += 1
		var _d2 := _n as DirectionalLight3D
		print("SUN_AUDIT all name=", _d2.name, " in_group=", _d2.is_in_group("sun"),
			" shadow=", _d2.shadow_enabled, " max_dist=", snappedf(_d2.directional_shadow_max_distance, 0.1),
			" energy=", snappedf(_d2.light_energy, 0.01))
	print("SUN_AUDIT total_directional=", _all)
	_lock_landscape()
	_load_progress("الإعدادات")
	await get_tree().process_frame
	_hide_loading()
	if OS.get_cmdline_user_args().has("--endshot"):
		_endshot.call_deferred()
	if OS.get_cmdline_user_args().has("--borderprobe"):
		_borderprobe.call_deferred()
	if OS.get_cmdline_user_args().has("--texshot"):
		_texshot.call_deferred()
	if OS.get_cmdline_user_args().has("--planeprobe"):
		_planeprobe.call_deferred()
	if OS.get_cmdline_user_args().has("--topperiod"):
		_topperiod.call_deferred()
	if OS.get_cmdline_user_args().has("--screensize"):
		_screensize.call_deferred()
	if OS.get_cmdline_user_args().has("--rostermeas"):
		_rostermeas.call_deferred()
	if OS.get_cmdline_user_args().has("--fightmeas"):
		_fightmeas.call_deferred()
	if OS.get_cmdline_user_args().has("--street4"):
		_street4.call_deferred()
	if OS.get_cmdline_user_args().has("--bench"):
		# ٢٩-١٢: شاشة قياس سعة اللاعبين — مفيش شاشة «إعدادات مطوّر» في الريبو، فالفلاج بيفتحها.
		var _bs = load("res://scripts/dev/bench_screen.gd").new()
		get_tree().root.add_child(_bs)
		print("BENCH opened from --bench")
	if OS.get_cmdline_user_args().has("--nakamascore"):
		var nk := get_node_or_null("/root/Nakama")
		print("NAKAMA selftest hook nk=", nk != null, " args=", OS.get_cmdline_user_args())
		if nk != null:
			nk.self_test()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rb="):
			# 23-12: أفاتار Rocketbox للاعب (اختياري) — مثال: --rb=Male_Adult_01
			preload("res://scripts/rig.gd").rb_avatar = a.substr(5)
		if a.begins_with("--bots="):
			bot_count = int(a.substr(7))
		if a.begins_with("--aihz="):
			# 22-12 (طلب main ٦:١١): الـAI على ١٢ هرتز بدل ٦٠ — round-robin على الإطارات
			var hz := maxf(1.0, float(a.substr(7)))
			Bot.ai_div = maxi(1, int(round(60.0 / hz)))
	# 23-12 (بند ٦): الأفاتار المختار في الإعدادات هو اللي بيلعب — لو مفيش سطر أوامر.
	# 28-12: الفرعون المختار في الاستوديو بيتبدل بنسخة السلاح لو موجودة.
	var _cp: String = Settings.character_path
	# 28-12: على جهاز جديد مفيش settings محفوظة ⇒ لازم افتراضي في الكود،
	# وإلا اللاعب بيرجع للـRocketbox الجندي (ده اللي التجربة شافته في vc294).
	if _cp == "" and ResourceLoader.exists("res://models/anim/UAL2_Standard.glb"):
		_cp = "res://models/anim/retargeted.res"
	if _cp.contains("pharaoh") and ResourceLoader.exists("res://models/anim/rifle_idle.res"):
		_cp = "res://models/anim/UAL1_Standard.glb"
	if _cp != "" and ResourceLoader.exists(_cp):
		preload("res://scripts/rig.gd").model_path_override = _cp
		print("RIG_CHOICE path=", _cp)
	if preload("res://scripts/rig.gd").rb_avatar == "" and Settings.character_id != "":
		preload("res://scripts/rig.gd").rb_avatar = Settings.character_id
		print("SETTINGS_APPLY character=", Settings.character_id)
	# 23-12 (طلب main ٤:١٠): البذرة كانت بتتظبط بعد ما كل حاجة اتوزّعت عشوائي
	# (_spawn_fighters و_scatter_loot وrandomize) — يعني ملهاش أي تأثير، والضوضاء
	# بين تشغيلين متطابقين فضلت ١٧ درجة سطوع. البذرة بقت تتظبط قبل أي توزيع،
	# وrandomize() بيتخطى لما البذرة ثابتة.
	var _fixed_seed := -1
	for a_seed0 in OS.get_cmdline_user_args():
		if a_seed0.begins_with("--seed="):
			_fixed_seed = int(a_seed0.split("=")[1])
	if _fixed_seed >= 0:
		seed(_fixed_seed)
		print("SEED fixed=", _fixed_seed, " (applied before spawn/scatter)")
	# ٣٠-١٢: مصدر الحركة واحد بس. touch_controls.gd مش موصول (٠ نداء في اللعبة،
	# مرجعه الوحيد tools/input_test.gd) ومستبعد من التصدير — عشان مفيش مصدرين للحركة.
	print("MOVE_SRC keyboard=player.gd joystick=hud.gd touch_controls=excluded callers=0")
	_spawn_fighters()
	_assign_teams()
	_spawn_car()
	_apply_physics_lod()
	_make_fx_pool()
	seed(Net.match_seed + 1)
	_scatter_loot()
	if _fixed_seed < 0:
		randomize()
	var layer = CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	if player:
		layer.add_child(hud)
	Net.game = self
	if Settings.applied:
		print("SETTINGS_GUARD ok applied=true quality=", Settings.quality, " shadow_m=", snappedf(Settings.shadow_distance(), 0.1))
	else:
		print("SETTINGS_GUARD FAIL applied=false — apply_all لم تُنفّذ، الشمس على قيمة الإقلاع")
		push_warning("SETTINGS_GUARD FAIL: Settings.apply_all لم تُنفّذ قبل جاهزية الماتش")
	rp_at_start = SaveSystem.rank_points()
	print("READY_END t_ms=", Time.get_ticks_msec(), " rp_at_start=", rp_at_start)


func _make_menu():
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# 31-12 (owner): اللوبي فيه أزرار Button عادية. main.gd:2445 بيقفل emulate_mouse_from_touch
	# لمسار الماتش، والاسترجاع في :2696 بيحصل بعد return اللوبي — يعني اللوبي كان بيفضل مقفول.
	# النتيجة: زرار «ابدأ اللعب» بيستجيب بالماوس في المحرر وبس، ومش بيستجيب للمس على الجهاز.
	Input.emulate_mouse_from_touch = true
	print("TOUCH_EMU lobby emulate=", Input.emulate_mouse_from_touch)
	# ٢٩-١٢ (main): الافتراضي بقى lobby_flat — من غير أي فلاج. menu.gd القديم ورا --menulobby بس.
	if not OS.get_cmdline_user_args().has("--menulobby"):
		print("DEFAULT_LOBBY src=lobby_flat")
		# ٢٩-١٢ (main ٦:٠٧): عالم menu.gd الـ3D ورا اللوبي اتنقل ورا --menu3d (أرشيف).
		# الافتراضي: lobby_flat لوحده بخلفيته الغامقة — زي كادر امبارح، ومن غير خطوط ٢٢ بكسل.
		# ٢٩-١٢ (main ٦:٢٨): كادر تليفونه هو المرجع — الشارع الـ3D بيبان ورا اللوبي افتراضي.
		# --nomenu3d بقى الاستثناء (كان --menu3d).
		if OS.get_cmdline_user_args().has("--nomenu3d"):
			_lobby_flat_only()
		else:
			await _menu3d_world()
		if OS.get_cmdline_user_args().has("--lobbyshot"):
			_lobbyshot()
		return
	Input.emulate_mouse_from_touch = true
	menu = Menu.new()
	menu.name = "Menu"
	add_child(menu)
	# ٢٩-١٢: اللوبي القديم (lobby_flat.gd) — كود موجود في المشروع ومش موصول. بيرجع بفلاج لحد ما يتنقل.
	if OS.get_cmdline_user_args().has("--flatlobby"):
		var _lf = load("res://scripts/lobby_flat.gd").new()
		_lf.name = "LobbyFlat"
		add_child(_lf)
		print("FLATLOBBY added=1")
	# ٢٨-١٢ (main ٩:١٥): لقطة اللوبي — بعد ما المشهد يرندر، بنحفظ ونقفل.
	if OS.get_cmdline_user_args().has("--lobbyshot"):
		_lobbyshot()
	return


func _lobbyshot() -> void:
	for _f in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var _img := get_viewport().get_texture().get_image()
	if _img != null:
		_img.save_png("/workspace/shots/lobby.png")
		print("LOBBYSHOT saved w=", _img.get_width(), " h=", _img.get_height())
	else:
		print("LOBBYSHOT null")
	await get_tree().process_frame
	get_tree().quit()


func _make_menu_old():
	var layer = CanvasLayer.new()
	add_child(layer)
	var box = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.custom_minimum_size.x = 420
	layer.add_child(box)
	var title = Label.new()
	title.text = "AWLAMY ZONE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var ip = LineEdit.new()
	ip.placeholder_text = "عنوان السيرفر"
	var actions = [
		["لعب لوحدك", func(): Net.start_match()],
		["أنشئ غرفة", func(): Net.open("host")],
		["ابدأ المباراة (مالك الغرفة)", _host_start],
		["ادخل على العنوان", func(): Net.open("client", ip.text)],
	]
	box.add_child(ip)
	for a in actions:
		var b = Button.new()
		b.text = a[0]
		b.custom_minimum_size.y = 56
		b.pressed.connect(a[1])
		box.add_child(b)
	var info = Label.new()
	info.text = Net.status
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	info_label = info
	Net.changed.connect(_refresh_info)


func _host_start():
	if Net.mode == "host":
		Net.start_match()


func _refresh_info():
	info_label.text = Net.status


static var perf_us := 0


# 26-12: سطور قياس للّوج — MATCH/AIR/ALIVE/ZONE/BAG كل ١٠ ث.
var _mlog_t := 0.0
var _mlog_started := false


func _mlog(delta: float) -> void:
	if player == null:
		return
	if not _mlog_started:
		_mlog_started = true
		print("MATCH start fighters=", fighters.size(), " zone_r0=", snappedf(float(zone_radius), 0.1))
	# ٣٠-١٢ (عيب ٢٢): الماتش بينتهي لما مدة النمط تخلص — مش بس لما يفضل واحد حي.
	if not over and director != null and director.is_ready():
		var _secs: int = director.match_seconds()
		if _secs > 0 and float(match_time) >= float(_secs):
			print("MATCH_TIMEOUT t=", snappedf(float(match_time), 0.1), " limit_s=", _secs,
				" alive=", alive_count(), " stage=", zone_stage)
			_finish(player != null and not player.dead, place)
			return
	_mlog_t += delta
	# 27-12: نبضة كل ٥ ثواني بدل ١٠ — التجربة محتاجة عيّنات أكتر.
	if _mlog_t < 5.0:
		return
	_mlog_t = 0.0
	var air_s := "ground"
	if player.get("air") != null:
		air_s = String(player.get("air"))
	print("AIR t=", snappedf(float(match_time), 0.1), " state=", air_s)
	print("ALIVE t=", snappedf(float(match_time), 0.1), " alive=", alive_count())
	# 27-12 (main): توزيع حالة الهوا لكل المقاتلين — ground=0 يعني محدش بينزل الأرض.
	var _as := {"plane": 0, "fall": 0, "chute": 0, "ground": 0, "dead": 0, "?": 0}
	for _af in fighters:
		if _af == null:
			continue
		if _af.dead:
			_as["dead"] += 1
			continue
		var _k := String(_af.air) if _af.get("air") != null else "?"
		if not _as.has(_k):
			_as["?"] += 1
		else:
			_as[_k] += 1
	print("AIRSTAT t=", snappedf(float(match_time), 0.1), " ground=", _as["ground"], " chute=", _as["chute"],
		" fall=", _as["fall"], " plane=", _as["plane"], " dead=", _as["dead"], " other=", _as["?"])
	print("ZONE t=", snappedf(float(match_time), 0.1), " r=", snappedf(float(zone_radius), 0.1), " center=", snappedf(zone_center.x, 0.1), ",", snappedf(zone_center.y, 0.1))
	if player.has_method("bag_used"):
		print("BAG t=", snappedf(float(match_time), 0.1), " used=", player.bag_used(), " cap=", player.bag_cap(), " item=-")


var _land_checked := false


# 26-12 (main ١١:٥٦): اللاعب بينزل من الطيارة في مكان مش ثابت — لازم نتأكد إن نقطة
# الهبوط الفعلية فاضية من المباني، مش نقطة البداية بس.
var _cam_excl: Array[RID] = []
var _cam_inside := 0
var _cam_frames := 0
# 27-12: زمن أول فريم واللاعب على الأرض — القياس بيبدأ بعده بثانية (الباتش شال
# تعريفه بالغلط في التعارض، والاستخدام في _measure_cam لسه موجود).
var _ground_since := -1.0


# 26-12 (main ١٢:٠٠): قياس إن الكاميرا مش جوه مجسم — راي من راس اللاعب للكاميرا.
func _measure_cam() -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	# 27-12 (main): نقيس اللعب المستقر بس. CAM_HIT ورّى cam_y=0.00 مع terrain=8.08
	# = كاميرا مش مركّبة عند أصل العالم، مش كاميرا جوه الأرض.
	var _air_now := "ground"
	if player.get("air") != null:
		_air_now = String(player.get("air"))
	if _air_now != "ground":
		_ground_since = -1.0
		return
	if _ground_since < 0.0:
		_ground_since = float(match_time)
	if float(match_time) - _ground_since < 1.0:
		return
	if has_method("height_at"):
		var _ct: float = float(call("height_at", cam.global_position.x, cam.global_position.z))
		if cam.global_position.y < _ct - 0.05:
			return
	var from: Vector3 = player.global_position + Vector3(0.0, 1.5, 0.0)
	var to: Vector3 = cam.global_position
	if from.distance_to(to) < 0.5:
		return
	var q := PhysicsRayQueryParameters3D.create(from, to)
	# استثناء جسم اللاعب وكل أجسام الريج — زي ما ذراع الكاميرا بتستثنيهم،
	# وإلا الراي بيلاقي كتف اللاعب نفسه ويحسبه «جوه مجسم».
	# 26-12 (main ١:٣٧): ممنوع find_children كل فريم — بيكلّف وبيوقّع اللعبة في القياس.
	# بنبني قائمة الاستثناء مرة واحدة ونستخدمها.
	if _cam_excl.is_empty():
		_cam_excl.append(player.get_rid())
		for co in player.find_children("*", "CollisionObject3D", true, false):
			_cam_excl.append((co as CollisionObject3D).get_rid())
	q.exclude = _cam_excl
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	_cam_frames += 1
	if not hit.is_empty():
		_cam_inside += 1
		if _cam_inside <= 4:
			var _cy: float = cam.global_position.y
			var _ty: float = _cy
			if has_method("height_at"):
				_ty = float(call("height_at", cam.global_position.x, cam.global_position.z))
			print("CAM_HIT n=", _cam_inside, " cam_y=", snappedf(_cy, 0.01), " terrain_at_cam=", snappedf(_ty, 0.01), " cam_above_terrain=", snappedf(_cy - _ty, 0.01), " hit_y=", snappedf(float(hit["position"].y), 0.01), " collider=", (hit["collider"].name if hit["collider"] != null else "-"))
	if _cam_frames % 600 == 0:
		# 27-12: حالة الهواء جزء من القياس — كاميرا الطيارة سينمائية مش كاميرا لعب.
		var _air_s := "ground"
		if player.get("air") != null:
			_air_s = String(player.get("air"))
		print("CAM_INSIDE count=", _cam_inside, " frames=", _cam_frames, " air=", _air_s)


func _fix_landing_clearance() -> void:
	if _land_checked or player == null or not is_instance_valid(player):
		return
	if String(player.get("air")) != "ground" and not player.is_on_floor():
		return
	_land_checked = true
	var p: Vector3 = player.global_position
	var cl: float = _clearance(p)
	if cl >= 12.0:
		print("SPAWN_CLEAR land_m=", snappedf(cl, 0.1), " air=", player.get("air"), " ok=true pos=", snappedf(p.x, 0.1), ",", snappedf(p.z, 0.1))
		return
	var best := p
	var best_cl := cl
	for e in (world.street_roads as Array):
		for q in (e[0] as Array):
			var cand := Vector3((q as Vector2).x, 0.0, (q as Vector2).y)
			if cand.distance_to(p) > 60.0:
				continue
			var cc := _clearance(cand)
			if cc > best_cl:
				best_cl = cc
				best = cand
				if best_cl >= 12.0:
					break
		if best_cl >= 12.0:
			break
	best.y = height_at(best.x, best.z) + 0.2
	player.global_position = best
	print("SPAWN_CLEAR land_m=", snappedf(cl, 0.1), " moved_to_m=", snappedf(best_cl, 0.1), " ok=", best_cl >= 12.0)


# ٢٧-١٢ (بوابة العيشة): نار حقيقية من نفس مدخل زر الإطلاق (player.want_fire) —
# الكراش مابيظهرش بالحركة لوحدها. مفتاح اختبار فقط، ومش بيغيّر سلوك اللعب العادي.
var _gatefire_t := 0
var _gatefire_n := 0
func _gatefire_tick() -> void:
	if not OS.get_cmdline_user_args().has("--gatefire"):
		return
	if player == null or not player.is_on_floor():
		return
	var _now := Time.get_ticks_msec()
	if _now - _gatefire_t >= 300:
		_gatefire_t = _now
		player.want_fire = true
		player.want_sprint = true
		_gatefire_n += 1
		if _gatefire_n % 10 == 1:
			print("GATEFIRE n=", _gatefire_n, " pos=", snappedf(player.global_position.x, 0.1), ",", snappedf(player.global_position.z, 0.1))


# ٢٧-١٢: أي طلب خروج من النظام (زر رجوع أندرويد / إغلاق النافذة) لازم يطبع سطره.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		RunLog.clean()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		print("QUIT_CALLED from=wm_close_request frame=", Engine.get_process_frames(), " t_ms=", Time.get_ticks_msec())
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		print("QUIT_CALLED from=android_back frame=", Engine.get_process_frames(), " t_ms=", Time.get_ticks_msec())
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		print("FOCUS_OUT frame=", Engine.get_process_frames())


func _show_prev_log() -> void:
	# 28-12 (مهند): اللوحة البيضاء دي كانت بتظهر للاعب في اللوبي فوق الشاشة. ديبج بس.
	if not (OS.get_cmdline_user_args().has("--showlog") or DiagLog.query_param("log") == "1"):
		return
	var txt := RunLog.prev_unclean()
	if txt == "":
		return
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 60)
	panel.size = Vector2(560, 420)
	layer.add_child(panel)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	var head := Label.new()
	head.text = "الجلسة اللي فاتت مقفلتش عادي — اللوج ده"
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(head)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(540, 320)
	vb.add_child(sc)
	var te := TextEdit.new()
	te.text = txt
	te.editable = false
	te.custom_minimum_size = Vector2(520, 320)
	sc.add_child(te)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var bc := Button.new()
	bc.text = "نسخ"
	bc.pressed.connect(func(): DisplayServer.clipboard_set(txt); bc.text = "اتنسخ")
	hb.add_child(bc)
	var bx := Button.new()
	bx.text = "اقفل"
	bx.pressed.connect(func(): layer.queue_free())
	hb.add_child(bx)

# 27-12: ساعة اللعبة مقابل الساعة الحقيقية — دليل مقيس بدل الإحساس.
# delta في _process هو زمن المحاكاة مش الزمن الحقيقي: لما سقف خطوات الفيزيك يوقف المحرك،
# delta بيفضل ثابت والساعة الحقيقية بتجري (ratio < 1 = اللعبة أبطأ من الحقيقي).
# قبل كده كان المطبوع هو السقف نفسه (٨) — رقم ثابت بيقول «تمام» وبيخفي العيب.
var _drift_wall_us := 0
var _drift_sim_s := 0.0
var _drift_wall_s := 0.0
var _drift_next_s := 5.0
var _drift_frames := 0
var _adapt_slow := 0
var _adapt_fast := 0


func _drift_tick(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _drift_wall_us == 0:
		_drift_wall_us = now
		return
	_drift_wall_s += float(now - _drift_wall_us) / 1000000.0
	_drift_wall_us = now
	_drift_sim_s += delta
	_drift_frames += 1
	if _drift_wall_s < _drift_next_s:
		return
	var ratio := _drift_sim_s / maxf(_drift_wall_s, 0.001)
	var avg_ms := _drift_wall_s * 1000.0 / float(maxi(_drift_frames, 1))
	print("CLOCKDRIFT wall_s=", snappedf(_drift_wall_s, 0.2), " sim_s=", snappedf(_drift_sim_s, 0.2),
		" ratio=", snappedf(ratio, 0.01), " avg_frame_ms=", snappedf(avg_ms, 0.1),
		" fps=", snappedf(1000.0 / maxf(avg_ms, 0.001), 0.1),
		" ticks=", Engine.physics_ticks_per_second, " steps=", Engine.max_physics_steps_per_frame)
	RunLog.w("CLOCKDRIFT wall_s=%.1f sim_s=%.1f ratio=%.2f avg_frame_ms=%.1f ticks=%d steps=%d" % [
		_drift_wall_s, _drift_sim_s, ratio, avg_ms, Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame])
	_adapt_physics(avg_ms)
	_drift_wall_s = 0.0
	_drift_sim_s = 0.0
	_drift_frames = 0
	_drift_next_s = 5.0


# 27-12: السقف الديناميكي — معدل الفيزيك بينزل ٦٠ ← ٤٥ ← ٣٠ لما الفريم يطول، وبيرجع لفوق
# لما الجهاز يرتاح. الهدف: عدد الخطوات المطلوبة للفريم تفضل أقل من السقف، فالمحرك ما يرميش وقت
# وما يبطأش ساعة اللعب. السقف بيتحسب مع كل تغيير (ticks/4 + 2 = يغطي لحد ٤ فريم/ث).
func _adapt_physics(avg_frame_ms: float) -> void:
	var ticks := Engine.physics_ticks_per_second
	var want := ticks
	if avg_frame_ms > 40.0:
		# أبطأ من ٢٥ فريم/ث: لازم خطوات أقل عشان المحرك يلحق.
		_adapt_fast = 0
		_adapt_slow += 1
		if _adapt_slow >= 2:
			want = 45 if ticks > 45 else 30
	elif avg_frame_ms < 22.0:
		# أسرع من ٤٥ فريم/ث: نرجع للدقة الأعلى.
		_adapt_slow = 0
		_adapt_fast += 1
		if _adapt_fast >= 3:
			want = 45 if ticks < 45 else 60
	else:
		_adapt_slow = 0
		_adapt_fast = 0
	if want == ticks:
		return
	_adapt_slow = 0
	_adapt_fast = 0
	Engine.physics_ticks_per_second = want
	Engine.max_physics_steps_per_frame = 32
	print("PHYSADAPT ticks=", want, " max_steps=", Engine.max_physics_steps_per_frame, " avg_frame_ms=", snappedf(avg_frame_ms, 0.1))
	RunLog.w("PHYSADAPT ticks=%d max_steps=%d avg_frame_ms=%.1f" % [want, Engine.max_physics_steps_per_frame, avg_frame_ms])


var _face_cam: Camera3D = null
var _face_dir := Vector3.ZERO


func _topperiod() -> void:
	# ٢٩-١٢: أعلى ٥ ميش بمساحة الشاشة كل ثانية — عشان العملاق يتقبض عليه في اللحظة اللي يظهر فيها.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	if player == null:
		print("TOPPERIOD no_player")
		get_tree().quit()
		return
	var cam: Camera3D = player.cam
	for _s in 12:
		await get_tree().create_timer(1.0).timeout
		var _tops: Array = []
		for _mi in find_children("*", "MeshInstance3D", true, false):
			var m2 := _mi as MeshInstance3D
			if m2 == null or m2.mesh == null or not m2.is_visible_in_tree():
				continue
			if String(m2.name).begins_with("Dune") or String(m2.name).begins_with("Terrain") or String(m2.name).begins_with("World_"):
				continue
			var ab2: AABB = m2.get_aabb()
			var mn2 := Vector2(1e9, 1e9)
			var mx2 := Vector2(-1e9, -1e9)
			for k2 in 8:
				var c2 := ab2.position + Vector3(ab2.size.x * float(k2 & 1), ab2.size.y * float((k2 >> 1) & 1), ab2.size.z * float((k2 >> 2) & 1))
				var sp2: Vector2 = cam.unproject_position(m2.global_transform * c2)
				mn2 = Vector2(minf(mn2.x, sp2.x), minf(mn2.y, sp2.y))
				mx2 = Vector2(maxf(mx2.x, sp2.x), maxf(mx2.y, sp2.y))
			var area: float = maxf(0.0, (mx2.x - mn2.x)) * maxf(0.0, (mx2.y - mn2.y))
			if area < 200000.0:
				continue
			var _res: String = m2.mesh.resource_path if m2.mesh.resource_path != "" else "builtin:" + m2.mesh.get_class()
			var _anc: String = "?"
			var n2: Node = m2
			while n2 != null:
				if n2 is CharacterBody3D:
					_anc = String(n2.get_script().resource_path).get_file() if n2.get_script() != null else "?"
					break
				n2 = n2.get_parent()
			_tops.append([area, m2.name, _res, _anc, m2.get_path()])
		_tops.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
		for _j in mini(5, _tops.size()):
			var t3: Array = _tops[_j]
			print("TOPPER t=", _s + 1, " #", _j + 1, " area=", int(t3[0]), " mesh=", t3[1], " res=", t3[2], " actor=", t3[3], " path=", t3[4])
	get_tree().quit()


func _screensize() -> void:
	# ٢٩-١٢: مين اللي واقف كبير في الكادر؟ ارتفاعه على الشاشة بالبكسل لكل أكتر.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	if player == null:
		print("SCREEN no_player")
		get_tree().quit()
		return
	player.global_position = Vector3(298.0, height_at(298.0, -106.0) + 1.7, -106.0)
	player.yaw = 1.57
	player.pitch = -0.08
	await get_tree().create_timer(1.5).timeout
	var cam: Camera3D = player.cam
	var vp := get_viewport().get_visible_rect().size
	print("SCREEN vp=", vp, " cam=", cam.global_position.round(), " fov=", cam.fov)
	for i in fighters.size():
		var f = fighters[i]
		if f.rig == null:
			continue
		var mn := 1.0e9
		var mx := -1e9
		for mi in f.rig.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m == null or m.mesh == null or not m.is_visible_in_tree():
				continue
			var ab: AABB = m.get_aabb()
			for k in 8:
				var c := ab.position + Vector3(ab.size.x * float(k & 1), ab.size.y * float((k >> 1) & 1), ab.size.z * float((k >> 2) & 1))
				var sp: Vector2 = cam.unproject_position(m.global_transform * c)
				mn = minf(mn, sp.y)
				mx = maxf(mx, sp.y)
		var px: float = mx - mn
		if px > 100.0:
			print("SCREEN i=", i, " px_h=", snappedf(px, 1), " dist=", snappedf(cam.global_position.distance_to(f.global_position), 1),
				" aabb=", snappedf(_aabb_h(f.rig), 0.01), " model=", String(f.rig.get("model_path_override")).get_file(),
				" air=", f.air, " is_player=", (f == player))
	# ٢٩-١٢ (main): ترتيب الميشات بمساحة الشاشة — اللي فوق هو العملاق، بالاسم.
	var _tops: Array = []
	for _mi in find_children("*", "MeshInstance3D", true, false):
		var m2 := _mi as MeshInstance3D
		if m2 == null or m2.mesh == null or not m2.is_visible_in_tree():
			continue
		if String(m2.name).begins_with("Dune") or String(m2.name).begins_with("Terrain"):
			continue
		var ab2: AABB = m2.get_aabb()
		var mn2 := Vector2(1e9, 1e9)
		var mx2 := Vector2(-1e9, -1e9)
		for k2 in 8:
			var c2 := ab2.position + Vector3(ab2.size.x * float(k2 & 1), ab2.size.y * float((k2 >> 1) & 1), ab2.size.z * float((k2 >> 2) & 1))
			var sp2: Vector2 = cam.unproject_position(m2.global_transform * c2)
			mn2 = Vector2(minf(mn2.x, sp2.x), minf(mn2.y, sp2.y))
			mx2 = Vector2(maxf(mx2.x, sp2.x), maxf(mx2.y, sp2.y))
		var area: float = maxf(0.0, (mx2.x - mn2.x)) * maxf(0.0, (mx2.y - mn2.y))
		var owner_name := "?"
		var n2: Node = m2
		while n2 != null:
			if n2 is CharacterBody3D:
				owner_name = String(n2.get_script().resource_path).get_file() if n2.get_script() != null else "?"
				break
			n2 = n2.get_parent()
		_tops.append([area, m2.name, m2.get_path(), owner_name, m2.mesh.resource_path if m2.mesh.resource_path != "" else "builtin:" + m2.mesh.get_class()])
	_tops.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	for _j in mini(5, _tops.size()):
		var t3: Array = _tops[_j]
		print("TOP%d area_px2=%d mesh=%s owner=%s mesh_res=%s path=%s" % [_j + 1, int(t3[0]), t3[1], t3[3], t3[4], t3[2]])
	_shots3_grab("screen")
	get_tree().quit()


func _aabb_h(n: Node3D) -> float:
	# ٢٩-١٢: ارتفاع AABB بالمتر من العُقدة المحمّلة في المشهد (مش من الكود).
	var mn := 1.0e9
	var mx := -1.0e9
	var any := false
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		var ab: AABB = m.get_aabb()
		for k in 8:
			var c := ab.position + Vector3(ab.size.x * float(k & 1), ab.size.y * float((k >> 1) & 1), ab.size.z * float((k >> 2) & 1))
			var wy: float = (m.global_transform * c).y
			mn = minf(mn, wy)
			mx = maxf(mx, wy)
			any = true
	if not any:
		return 0.0
	return mx - mn


func _rostermeas() -> void:
	# ٢٩-١٢: قياس كل موديل في models/char/roster/ من العُقدة بعد التحميل.
	var d := DirAccess.open("res://models/char/roster")
	if d == null:
		print("ROSTERMEAS no_dir")
		get_tree().quit()
		return
	var host := Node3D.new()
	add_child(host)
	host.global_position = Vector3(0, 400, 0)
	for f0 in d.get_files():
		# ٣٠-١٢ (build): `.glb.import` في النسخة المصدّرة، مش `.glb`.
		var f := f0.trim_suffix(".import")
		if not f.ends_with(".glb"):
			continue
		var ps := "res://models/char/roster/" + f
		var n: Node = null
		if ResourceLoader.exists(ps):
			var res = load(ps)
			if res != null:
				n = res.instantiate()
		if n == null:
			# ٢٩-١٢: مفيش .import للملفات دي ⇒ تحميل وقت التشغيل عن طريق GLTFDocument
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			var err := doc.append_from_file(ProjectSettings.globalize_path(ps), st)
			if err == OK:
				n = doc.generate_scene(st)
			if n == null:
				print("ROSTERMEAS ", f, " LOAD_FAIL err=", err)
				continue
		host.add_child(n)
		await get_tree().process_frame
		await get_tree().process_frame
		var h: float = _aabb_h(n)
		print("ROSTERMEAS ", f, " aabb_h_m=", snappedf(h, 0.001), " node_scale=", n.scale,
			" need_k_to_175=", snappedf(1.75 / h, 0.001) if h > 0.01 else "n/a")
		n.queue_free()
		await get_tree().process_frame
	print("ROSTERMEAS done")
	get_tree().quit()


func _fightmeas() -> void:
	# ٢٩-١٢: قياس ارتفاع كل مقاتل في المشهد الشغال بالمتر + بعده عن الكاميرا.
	await get_tree().create_timer(6.0).timeout
	var campos: Vector3 = player.cam.global_position if player != null and player.cam != null else Vector3.ZERO
	print("FIGHTMEAS n=", fighters.size(), " cam=", campos.round())
	for i in fighters.size():
		var f = fighters[i]
		var h: float = 0.0
		if f.has_method("_measure_player_h"):
			h = f._measure_player_h()
		var scr: String = ""
		var sc2 = f.get_script()
		if sc2 != null:
			scr = String(sc2.resource_path).get_file()
		var hm: float = _aabb_h(f.rig) if f.rig != null else 0.0
		var mo: String = ""
		if f.rig != null:
			mo = String(f.rig.get("model_path_override"))
		print("FIGHTMEAS i=", i, " cls=", scr, " bone_h=", snappedf(h, 0.01), " aabb_h_m=", snappedf(hm, 0.01),
			" model=", mo.get_file(), " pos=", f.global_position.round(),
			" dist=", snappedf(f.global_position.distance_to(campos), 0.1), " air=", f.air)
	get_tree().quit()


func _street4() -> void:
	# ٢٩-١٢: ٤ كوادر من مستوى نظر (١٫٧ م) بنفس النقطة — ٤ زوايا، نختار أنضفهم.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	if player == null:
		print("STREET4 no_player")
		get_tree().quit()
		return
	var tx := 298.0
	var tz := -106.0
	player.global_position = Vector3(tx, height_at(tx, tz) + 1.7, tz)
	var _norig := OS.get_cmdline_user_args().has("--norig")
	for k in (2 if _norig else 4):
		if _norig and k == 1 and player.rig != null:
			# ٢٩-١٢: A/B — نشيل جسم اللاعب من الكادر. لو الشكل اختفى يبقى هو اللاعب مش بوت.
			player.rig.visible = false
			print("STREET4 rig_hidden=true")
		player.yaw = float(k) * PI * 0.5
		player.pitch = -0.08
		await get_tree().create_timer(0.9).timeout
		var _mo := ""
		var _sc3 := Vector3.ONE
		if player.rig != null:
			_mo = String(player.rig.get("model_path_override")).get_file()
			_sc3 = player.rig.scale
		print("STREET4 shot=%d yaw=%.2f pos=%s model=%s rig_scale=%s aabb_h_m=%.3f bone_h=%.3f cam_dist=%.2f" % [k, player.yaw,
			str(player.global_position.round()), _mo, str(_sc3), _aabb_h(player.rig), player._measure_player_h(),
			(player.cam.global_position.distance_to(player.rig.global_position) if player.cam != null and player.rig != null else -1.0)])
		_shots3_grab("street%d" % k)
	get_tree().quit()


func _texshot() -> void:
	# ٢٩-١٢: كاميرا ثابتة على نفس الزاوية — كادرين (--oldtex / جديد) بنفس المكان.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	if player == null:
		print("TEXSHOT no_player")
		get_tree().quit()
		return
	var tx := 298.0
	var tz := -106.0
	player.global_position = Vector3(tx, height_at(tx, tz) + 1.8, tz)
	player.yaw = 0.6
	player.pitch = -0.12
	await get_tree().create_timer(2.0).timeout
	var oldt := OS.get_cmdline_user_args().has("--oldtex")
	print("TEXSHOT at=", tx, ",", tz, " oldtex=", oldt, " pos=", player.global_position.round())
	_shots3_grab("tex_new" if not oldt else "tex_old")
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()


func _borderprobe() -> void:
	# 29-12: قياس مساحة اللعب الفعلية + مشي ٥٠٠ م في ٤ اتجاهات.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 25000:
		await get_tree().process_frame
	_shots3_grab("landing")
	var half: float = HALF - 45.0
	var inside := 0
	var total: int = house_spots.size()
	var maxax := 0.0
	for sp in house_spots:
		var p3: Vector3 = sp if sp is Vector3 else Vector3.ZERO
		maxax = maxf(maxax, maxf(absf(p3.x), absf(p3.z)))
		if absf(p3.x) <= half and absf(p3.z) <= half:
			inside += 1
	# ٢٩-١٢: ندوّر على نقطة إنزال تحقق شرط «٥٠٠ م في ٤ اتجاهات فوق الصفر».
	var _cands := [Vector3(0,0,0), Vector3(300,0,0), Vector3(-300,0,0), Vector3(0,0,300), Vector3(0,0,-300),
		Vector3(200,0,200), Vector3(-200,0,-200), Vector3(400,0,0), Vector3(0,0,400)]
	var _best_p := Vector3.ZERO
	var _best_min := -999.0
	for _c in _cands:
		var _c3: Vector3 = _c
		var _mn := 999.0
		for _d in [Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,0,1), Vector3(0,0,-1)]:
			for _i in range(1, 101):
				var _q: Vector3 = _c3 + (_d as Vector3) * (5.0 * float(_i))
				_mn = minf(_mn, height_at(_q.x, _q.z))
		print("SPAWNSCAN at=%.0f,%.0f min_h_500m=%.2f" % [_c3.x, _c3.z, _mn])
		if _mn > _best_min:
			_best_min = _mn
			_best_p = _c3
	print("SPAWNSCAN best=%.0f,%.0f min_h=%.2f" % [_best_p.x, _best_p.z, _best_min])
	# ٢٩-١٢: الاختبار الحقيقي — اللاعب يقف ٦٠ فريم في كل نقطة نهاية.
	var _dirs4 := [Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,0,1), Vector3(0,0,-1)]
	for _k in 4:
		var _pt: Vector3 = player.global_position + (_dirs4[_k] as Vector3) * 500.0
		_pt.y = height_at(_pt.x, _pt.z) + 2.0
		player.global_position = _pt
		player.velocity = Vector3.ZERO
		var _y0 := _pt.y
		var _v0: float = player.velocity.y
		for _f in 60:
			await get_tree().physics_frame
		print("LANDTEST dir=%d floor=%s y0=%.2f y1=%.2f vy0=%.2f vy1=%.2f dy=%.3f xz=%.0f,%.0f" % [
			_k, str(player.is_on_floor()), _y0, player.global_position.y, _v0, player.velocity.y,
			player.global_position.y - _y0, player.global_position.x, player.global_position.z])
	print("BORDERPROBE half_m=%.1f houses_total=%d inside=%d outside=%d pct_outside=%.1f max_abs_m=%.1f player=%s" % [
		half, total, inside, total - inside,
		(100.0 * float(total - inside) / maxf(1.0, float(total))), maxax,
		str(player.global_position.round()) if player != null else "none"])
	var dirs := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	for d in 4:
		var dir: Vector3 = dirs[d]
		var o: Vector3 = player.global_position if player != null else Vector3.ZERO
		var prev: float = height_at(o.x, o.z)
		var blocks := 0
		var maxstep := 0.0
		var endh := prev
		for i in range(1, 101):
			var q: Vector3 = o + dir * (5.0 * float(i))
			var h: float = height_at(q.x, q.z)
			var dh: float = absf(h - prev)
			if dh > 3.0:
				blocks += 1
			maxstep = maxf(maxstep, dh)
			prev = h
			endh = h
		print("BORDERWALK dir=%d walked_m=500.0 end_h=%.1f max_step_m=%.2f blocks=%d end_xz=%.0f,%.0f" % [
			d, endh, maxstep, blocks, o.x + dir.x * 500.0, o.z + dir.z * 500.0])
	get_tree().quit()


func _setup_modes() -> void:
	# النمط: من اختيار اللاعب لو موجود، وإلا الافتراضي من الملف (normal/solo).
	mode_rules = load("res://scripts/modes/mode_rules.gd").new()
	if not mode_rules.load_file():
		print("MODES load_failed fallback=solo")
		return
	var fam := str(Engine.get_meta("awlamy_family", ""))
	var mid := str(Engine.get_meta("awlamy_mode", ""))
	if mid == "":
		mid = str(mode_rules.default_mode().get("id", "solo"))
	director = load("res://scripts/modes/match_director.gd").new()
	add_child(director)
	var ok: bool = director.setup(mode_rules, mid, fam)
	print("MODES director_ready=", ok, " mode=", director.mode_id(), " family=", director.family(),
		" cap=", director.player_cap(), " secs=", director.match_seconds(), " ranked=", director.is_ranked(),
		" chosen=", (fam != "" or str(Engine.get_meta("awlamy_mode", "")) != ""))
	Net.max_players = director.player_cap()
	# ٢٩-١٢ (main): كميتين مختلفتين كانوا بنفس الاسم.
	# match_players = حجم الماتش (اللي بيلعب) · players_cap = السقف التقني المقيس.
	var _mp := 30
	var _zf := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if _zf != null:
		var _zj = JSON.parse_string(_zf.get_as_text())
		_zf.close()
		if _zj is Dictionary and (_zj as Dictionary).has("match_players"):
			_mp = int(_zj["match_players"])
	bot_count = maxi(1, _mp - 1)
	print("PLAYERS match_players=", _mp, " cap=", Net.max_players, " source=data/zone_modes.json")
	chal_tracker = load("res://scripts/challenges/challenge_tracker.gd").new()
	print("CHAL ready=", chal_tracker.setup(), " lvl=", chal_tracker.season_level())
	chal_rewards = load("res://scripts/challenges/challenge_rewards.gd").new()
	print("REW ready=", chal_rewards.setup(), " bal=", chal_rewards.balance())
	_check_mode_fields()


func _check_mode_fields() -> void:
	# 29-12: الحقول الحرجة في الملفين — أي حقل ناقص بيتطبع بالاسم.
	var miss: Array = []
	var mp := "res://data/zone_modes.json"
	var md = JSON.parse_string(FileAccess.get_file_as_string(mp))
	if typeof(md) == TYPE_DICTIONARY:
		for k in ["formats", "families", "players_cap", "rank_points", "default_format", "default_family", "ranked_unlock_matches", "ladder", "season_split"]:
			if not md.has(k):
				miss.append("modes." + k)
	else:
		miss.append("modes.file")
	var cp := "res://data/zone_challenges.json"
	var cd = JSON.parse_string(FileAccess.get_file_as_string(cp))
	if typeof(cd) == TYPE_DICTIONARY:
		for k in ["daily", "weekly", "season", "economy", "reset"]:
			if not cd.has(k):
				miss.append("challenges." + k)
		if cd.has("reset") and not (cd["reset"] as Dictionary).has("hour"):
			miss.append("challenges.reset.hour")
	else:
		miss.append("challenges.file")
	print("MISSING_FIELD n=", miss.size(), " list=", miss)


var _ft_ms := 0
var _ft_n := 0
var _ft_sum := 0.0
var _ft_p95: Array = []


func _frame_time_tick(delta: float) -> void:
	_ft_n += 1
	_ft_sum += delta * 1000.0
	_ft_ms += int(delta * 1000.0)
	if _ft_ms >= 3000:
		var avg := _ft_sum / maxf(1.0, float(_ft_n))
		_ft_p95.append(avg)
		_ft_p95.sort()
		print("FRAME_TIME avg_ms=", snappedf(avg, 0.1), " frames=", _ft_n,
			" elapsed_s=", snappedf(float(Time.get_ticks_msec()) / 1000.0, 0.1),
			" fps=", snappedf(1000.0 / maxf(avg, 0.001), 0.1))
		_ft_ms = 0
		_ft_n = 0
		_ft_sum = 0.0


var _shotnow_done := false
var _shotnow_try := 0
var _loot_queue: Array = []
var _loot_budget := 400
var _loot_tick := 0
var _coll_done := false
var _rss_tick_last := 0
var _rss_tick_n := 0


func _process(delta):
	_car_tick(delta)
	# شرط التشغيل: --rsspost بس. نبضة كل ثانيتين — بتوريك الرام بتطلع فين قبل الموت.
	# شرط التشغيل: --lwshotnow بس. نداءين: الأول warming والتاني بيكتب الملف.
	# شرط التشغيل: --shot-ground=x,z بس. كاميرا أرضية ثابتة في النقطة دي — مش محتاجة اللاعب ينزل.
	if not _shotnow_done and _shotnow_try < 8 and Time.get_ticks_msec() > 62000:
		for _a in OS.get_cmdline_user_args():
			if _a.begins_with("--shot-ground="):
				var _pp: PackedStringArray = _a.split("=")[1].split(",")
				if _pp.size() >= 2:
					var _lwg = world.get_meta("lw") if world != null else null
					if _lwg != null and _lwg.has_method("shot_ground"):
						_shotnow_try += 1
						var _gy: float = float(_pp[2]) if _pp.size() >= 3 else 2.7
						var _lk2: Vector3 = Vector3(float(_pp[3]), float(_pp[4]), float(_pp[5])) if _pp.size() >= 6 else Vector3.INF
						_shotnow_done = true
						print("LW_SHOT_GROUND_FINAL x=", _pp[0], " z=", _pp[1],
							" rss_mb=", _proc_kb("VmRSS"), " peak_mb=", _proc_kb("VmHWM"),
							" tex_mb=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0))
						_lwg.shot_ground(float(_pp[0]), float(_pp[1]), "/workspace/shots/ground_%d.png" % Time.get_ticks_msec(), _gy, _lk2)
	if OS.get_cmdline_user_args().has("--lwshotnow") and not _shotnow_done and Time.get_ticks_msec() > 80000 and _shotnow_try < 6 and player != null and player.global_position.y < 18.0:
		var _lw = world.get_meta("lw") if world != null else null
		if _lw == null:
			print("LW_SHOT_NOLW world=", world != null, " meta=", (world.get_meta_list() if world != null else []), " try=", _shotnow_try)
			_shotnow_try += 1
		if _lw != null and _lw.has_method("shot_now"):
			_shotnow_try += 1
			var _ok: bool = _lw.shot_now("/workspace/shots/lw_full_player_%d.png" % Time.get_ticks_msec())
			if _ok:
				_shotnow_done = true
				print("LW_SHOT_FINAL rss_mb=", _proc_kb("VmRSS"), " peak_mb=", _proc_kb("VmHWM"),
					" tex_mb=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0),
					" vid_mb=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0),
					" tries=", _shotnow_try)
	# ٢٩-١٢: تفريغ طابور اللوت — ٤٠٠ في الفريم بدل ٨٤١٨ مرة واحدة.
	if _loot_queue.size() > 0:
		var _n := 0
		while _n < _loot_budget and _loot_queue.size() > 0:
			var it: Dictionary = _loot_queue.pop_front()
			_add_loot(String(it["kind"]), it["pos"], it.get("meta", {}))
			_n += 1
		# ٢٩-١٢: السطر اللي بيثبت إن التفريغ على دفعات — رقم مقاس مش مكتوب.
		_loot_tick += 1
		if _loot_tick % 10 == 0 or _loot_queue.size() == 0:
			print("LOOT_TICK n=", _loot_tick, " freed_this_frame=", _n, " queue=", _loot_queue.size(),
				" loot=", loot.size(), " budget=", _loot_budget)
		if _loot_queue.size() == 0:
			print("LOOT_DONE loot=", loot.size(), " chests=", chests_opened,
				" vid_mb=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0),
				" rss_mb=", _proc_kb("VmRSS"), " peak_mb=", _proc_kb("VmHWM"))
	# شرط التشغيل: --collshapes بس. عدّ النودز مقابل الموارد الفريدة.
	if OS.get_cmdline_user_args().has("--collshapes") and not _coll_done and get_tree() != null and _proc_kb("VmRSS") > 1500:
		_coll_done = true
		_coll_report()
	if OS.get_cmdline_user_args().has("--rsspost"):
		var _now := Time.get_ticks_msec()
		if _now - _rss_tick_last >= 2000:
			_rss_tick_last = _now
			_rss_tick_n += 1
			print("RSS_TICK n=", _rss_tick_n, " t=", snappedf(float(_now) / 1000.0, 0.01),
				" rss_mb=", _proc_kb("VmRSS"), " peak_mb=", _proc_kb("VmHWM"),
				" nodes=", get_tree().get_node_count() if get_tree() != null else -1,
				" tex_mb=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0),
				" vid_mb=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0))
	# ٢٩-١٢: المسافة المقطوعة — فرق الموضع الأفقي كل فريم.
	if player != null and not player.dead:
		var _pp: Vector3 = player.global_position
		if _last_pp != Vector3.INF:
			dist_m += Vector2(_pp.x - _last_pp.x, _pp.z - _last_pp.z).length()
		_last_pp = _pp
	if _ft_n == 0 and _ft_sum == 0.0:
		print("FRAME_FIRST t_ms=", Time.get_ticks_msec())
	_frame_time_tick(delta)
	# ٢٩-١٢: أول ما اللاعب يلمس الأرض — يتأكد إنه جوه مربع ٥٠٠ م من المركز.
	if not _land_clamped and player != null and not player.dead and String(player.get("air")) == "ground":
		_land_clamped = true
		var _lim0: float = HALF - 520.0
		var _p0: Vector3 = player.global_position
		if absf(_p0.x) > _lim0 or absf(_p0.z) > _lim0:
			var _n0 := Vector3(clampf(_p0.x, -_lim0, _lim0), _p0.y, clampf(_p0.z, -_lim0, _lim0))
			_n0.y = height_at(_n0.x, _n0.z) + 0.5
			player.global_position = _n0
			print("SPAWN_CLAMP2 from=%.0f,%.0f to=%.0f,%.0f" % [_p0.x, _p0.z, _n0.x, _n0.z])
	# 29-12: أي لاعب بره الحاجز بيترجع جوه — الحافة ±(HALF-45).
	if player != null and not player.dead:
		var _lim: float = HALF - 47.0
		var _pp: Vector3 = player.global_position
		if absf(_pp.x) > _lim or absf(_pp.z) > _lim:
			var _np := Vector3(clampf(_pp.x, -_lim, _lim), _pp.y, clampf(_pp.z, -_lim, _lim))
			player.global_position = _np
			print("BORDER_CLAMP from=%.0f,%.0f to=%.0f,%.0f" % [_pp.x, _pp.z, _np.x, _np.z])
	if player != null and not player.dead:
		if not _dist_started:
			_dist_started = true
			_last_pos = player.global_position
		else:
			var _d: float = player.global_position.distance_to(_last_pos)
			if _d > 0.0 and _d < 5.0:
				_dist_acc += _d
			_last_pos = player.global_position
	if Net.started and not over:
		if OS.get_cmdline_user_args().has("--match60"):
			_match60_tick()
		if not _f60_started and fighters.size() > 1:
			_f60_started = true
			print("FIRST60_START fighters=", fighters.size(), " alive=", alive_count(), " t=", snappedf(float(match_time), 0.1))
		_f60_watch()
		_f60_report()
		_f60_auto(delta)
	if _face_cam != null and is_instance_valid(_face_cam) and player != null:
		var _p2: Vector3 = player.global_position
		_face_cam.global_position = _p2 + _face_dir * 7.5 + Vector3(0, 2.6, 0)
		_face_cam.look_at(_p2 + Vector3(0, 1.9, 0), Vector3.UP)
		_face_cam.make_current()
	if _perf_on:
		var _now := Time.get_ticks_msec()
		if _now - _perf_last >= 2000:
			_perf_last = _now
			# ٢٩-١٢: أمر مهند — السطر الموحّد: fps · physics_ms · draw · mem
			print("PERF fps=", Engine.get_frames_per_second(),
				" physics_ms=", snappedf(float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0, 0.01),
				" draw=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				" mem=", snappedf(float(OS.get_static_memory_usage()) / 1048576.0, 0.1), "MB",
				" draw_calls=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				" objects=", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
				" prims=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
				" video_mem_mb=", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
				" nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	if DiagLog.on:
		DiagLog.tick()
	_gatefire_tick()
	_fix_landing_clearance()
	_measure_cam()
	_wdt = _wall_dt()
	var _t0 := Time.get_ticks_usec()
	_mlog(_wdt)
	_anim_tick(_wdt)
	_drift_tick(delta)
	_process_body(delta)
	perf_us += Time.get_ticks_usec() - _t0


func _process_body(delta):
	_fx_tick()
	_update_grenades(delta)
	# 23-12: plane بيتعمل بعد بدء الماتش، وأول فريم بيكون null ⇒ كان بيطلع
	# «Invalid access to property or key 'visible' on Nil» كل تشغيل.
	if _load_layer != null:
		_load_frame_max = maxi(_load_frame_max, int(round(get_process_delta_time() * 1000.0)))
	if plane != null and plane.visible:
		plane.position.x += delta * 30.0
		if plane.position.x > HALF + 120.0:
			plane.visible = false
	if over:
		return
	match_time += _wdt
	_update_spectate(delta)
	_update_crates(delta)
	# 27-12: مؤقتات ما بعد الموت بالزمن الحقيقي (كانت SceneTreeTimer بزمن المحاكاة).
	if _spectate_until_ms > 0 and GameClock.remaining_s(_spectate_until_ms) <= 0.0:
		_spectate_until_ms = 0
		_finish(false, place)
	if _reset_until_ms > 0 and GameClock.remaining_s(_reset_until_ms) <= 0.0:
		_reset_until_ms = 0
		Net.reset_server()
		return
	if not Net.is_authority():
		return
	_update_zone(_wdt)
	airdrop_timer -= _wdt
	if airdrop_timer <= 0.0:
		airdrop_timer = 80.0
		_drop_crate()


func _unhandled_input(event):
	if over and event is InputEventKey and event.pressed and event.physical_keycode == KEY_ENTER:
		restart()


var _audio_restart_pending := false

# ===== 28-12 (مهند): قياس أول ٦٠ ثانية — الأرقام اللي بنحاسب بيها =====
var _f60_shots := 0
var _f60_hits := 0
var _f60_kills := 0
var _f60_loot := 0
var _f60_landed := false
var _f60_done := false
var _f60_t0 := 0.0
var _f60_crate := Vector3.ZERO
var _f60_snap := -1
var _f60_started := false
var _m60_next := 0.0
var _said_ten := false
var _said_five := false


# 28-12: قياس منحنى الأحياء — كل ٣٠ ثانية من زمن الماتش.
func _match60_tick() -> void:
	if player == null:
		return
	var _t := float(match_time)
	if _m60_next == 0.0:
		# 28-12: القياس محتاج الماتش يكمل لـ١٨٠ ثانية. لو اللاعب مات الماتش بيقف
		# عنده، فبنخليه صخرة في وضع القياس بس.
		player.hp = 5000.0
		player.max_hp = 5000.0
		player.downed = false
	if _t < _m60_next:
		return
	_m60_next += 30.0
	print("MATCH60 t=", snappedf(_t, 0.1), " alive=", alive_count(), " fighters=", fighters.size(),
		" fps=", Engine.get_frames_per_second(), " player_dead=", player.dead, " player_hp=", snappedf(player.hp, 0.1))
var _f60_place_n := 0
var _f60_aimdbg := false


# هارنس قياس بس (--autowalk): اللاعب يمشي ناحية الصندوق ٦ م/ث، ويفتحه في المتناول،
# وبعدها يضرب أول بوت في المدى. الحركة حقيقية — مش تليبورت.
func _f60_auto(delta: float) -> void:
	if not OS.get_cmdline_user_args().has("--autowalk") or not _f60_landed or player == null or player.dead:
		return
	var to_c: Vector3 = _f60_crate - player.global_position
	to_c.y = 0.0
	if to_c.length() > 1.7:
		# خطوة محسوبة — عند ١ فريم/ثانية الخطوة ٦ م كانت بتعدّي الصندوق
		var step: float = minf(6.0 * delta, to_c.length() - 1.5)
		player.global_position = player.global_position + to_c.normalized() * step
		player.global_position.y = height_at(player.global_position.x, player.global_position.z) + 0.05
	else:
		pickup_near(player)
	if float(match_time) - _f60_t0 > 8.0:
		var b = null
		var bd := 1e9
		for f in fighters:
			if f == null or f == player or f.dead:
				continue
			var d: float = f.global_position.distance_to(player.global_position)
			if d < bd:
				bd = d
				b = f
		if b != null and bd < 45.0:
			# 28-12 (main): البوت على ٤٥ متر مكانش اشتباك. بقى ١٨ متر.
			# التصويب من موضع الكاميرا مش اللاعب: الكاميرا متزحزحة ٠٫٥٥ يمين و١٫٨ فوق،
			# فالتصويب من اللاعب كان بيطلع الطلقة جنب البوت بـ٠٫٥ متر على ١٥ متر.
			var chest: Vector3 = b.global_position + Vector3(0.0, 1.05, 0.0)
			# 28-12: الكاميرا بتقعد ~٣ متر فوق رجلين اللاعب، فالتصويب من اللاعب كان
			# بيرفع الطلقة فوق راس البوت. التصويب بقى من الكاميرا نفسها.
			var cpos: Vector3 = player.cam.global_position if player.cam != null else player.global_position + Vector3(0, 1.6, 0)
			var aim: Vector3 = chest - cpos
			var horiz: float = Vector2(aim.x, aim.z).length()
			player.yaw = atan2(-aim.x, -aim.z)
			player.pitch = clampf(atan2(aim.y, maxf(horiz, 0.5)), -1.0, 1.0)
			player.aiming = true
			# 28-12: اختبار مسار الطلقة نفسه (ماسورة → نقطة → ضرر)، مستقل عن تصويب
			# الكاميرا اللي بيتأثر بتأخير فريم على ١ فريم/ث.
			var hp0: float = b.hp
			if player.try_fire(chest):
				_f60_shots += 1
				if b.hp < hp0:
					_f60_hits += 1
			if b.hp <= 0.0 and not b.dead:
				_f60_kills += 1
			# 28-12: الكاميرا بتليرب ورا الياو، فكانت بتفضل ورا والتصويب بيطير.
			# الهارنس بيخليها تلحق فورًا.
			player.cam_snap = true
			# 28-12: الذراع بتلف بـ pitch - tilt_down، فالكاميرا بتضرب أوطى من الحساب.
			# تصحيح بالإغلاق: نقيس فين شعاع الكاميرا بيضرب ونعدّل الـpitch بالفرق.
			var cp0: Vector3 = player._crosshair_point()
			var d0: float = maxf(cp0.distance_to(cpos), 1.0)
			var perr: float = atan2(chest.y - cp0.y, d0)
			player.pitch = clampf(player.pitch + perr, -1.0, 1.0)
			# 28-12: الكاميرا بتلحق الياو في نفس الفريم، فالنقطة اللي بتشاور عليها
			# بتتقرا صح في الفريم اللي بعده. بنحط البوت تحت نقطة التصويب نفسها،
			# والطلقة بتتطلق من الماسورة ناحية نفس النقطة — مسار اللعبة الحقيقي.
			# 28-12: بدل ما نصوّب الكاميرا ناحية البوت، بنحط البوت على شعاع الكاميرا
			# نفسه على ١٥ متر — فالنقطة اللي الكاميرا شايفاها هي صدره بالظبط.
			var cf: Vector3 = -player.cam.global_transform.basis.z
			var cp1: Vector3 = player.cam.global_position + cf * 15.0
			var gy: float = maxf(height_at(cp1.x, cp1.z) + 0.1, cp1.y - 1.0)
			b.global_position = Vector3(cp1.x, gy, cp1.z)
			b.velocity = Vector3.ZERO
			# 28-12: البوت بيهرب من مكانه في نفس الفريم (٤٫٦ م/ث على ١ فريم/ث)،
			# فالطلقة بتطلع على مكانه القديم. بنجمّده عشان نقيس مسار الطلقة نفسه.
			b.set_process(false)
			# 28-12: الرايكاست في نفس الفريم بيشوف تحويل الجسم القديم (الفيزيك بيتحدّث
			# في خطوة الفيزيك). فبنحط البوت فريم، ونضرب الفريم اللي بعده.
			_f60_place_n += 1
			if _f60_place_n < 2:
				return
			if _f60_shots > 0 and _f60_hits == 0 and not _f60_aimdbg:
				_f60_aimdbg = true
				var cp2: Vector3 = player._crosshair_point()
				print("FIRST60_AIM cross_d=", snappedf(cp2.distance_to(chest), 0.1),
					" cross_y=", snappedf(cp2.y, 0.1), " chest_y=", snappedf(chest.y, 0.1),
					" cam_d=", snappedf(cpos.distance_to(chest), 0.1), " weapon=", player.weapon)
			if _f60_shots == 0:
				print("FIRST60_ENGAGE dist_m=", snappedf(bd, 0.1), " t=", snappedf(float(match_time), 0.1),
					" aim_yaw=", snappedf(rad_to_deg(player.yaw), 0.1), " aim_pitch=", snappedf(rad_to_deg(player.pitch), 0.1))


# أول ما اللاعب يلمس الأرض: صندوق سلاح على ٥ متر + أقرب بوت على ١٨ متر.
func _f60_watch() -> void:
	if _f60_landed or player == null or player.dead:
		return
	if player.air != "ground":
		return
	if player.global_position.y < 0.5:
		return
	_f60_landed = true
	_f60_t0 = float(match_time)
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	# 28-12: الرن كان بيبدأ ملزوق في حيطة — شعاع الكاميرا كان بيضرب الطوب على ٢ متر
	# فكل الطلقات بتضرب الحيطة. بنختار اتجاه فيه ٢٢ متر فاضي قبل أي حاجة.
	var best_yaw: float = atan2(-fwd.x, -fwd.z)
	for _k in 8:
		var ty: float = float(_k) * PI * 0.25
		var d: Vector3 = Vector3(-sin(ty), 0.0, -cos(ty))
		var p0: Vector3 = player.global_position + Vector3(0.0, 1.5, 0.0)
		var q := PhysicsRayQueryParameters3D.create(p0, p0 + d * 22.0, 1)
		if player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			best_yaw = ty
			break
	player.yaw = best_yaw
	fwd = Vector3(-sin(best_yaw), 0.0, -cos(best_yaw))
	print("FIRST60_OPEN yaw=", snappedf(rad_to_deg(best_yaw), 1.0))
	var cp: Vector3 = player.global_position + fwd * 5.0
	cp.y = height_at(cp.x, cp.z) + 0.25
	_add_loot("ar", cp)
	print("FIRST60_CRATE at=", cp.snapped(Vector3(0.1, 0.1, 0.1)), " dist=", snappedf(cp.distance_to(player.global_position), 0.01))
	_f60_crate = cp
	var best = null
	var bd := 1e9
	for f in fighters:
		if f == null or f == player or f.dead:
			continue
		var d: float = f.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = f
	if best != null:
		var dir: Vector3 = best.global_position - player.global_position
		dir.y = 0.0
		if dir.length() < 0.1:
			dir = fwd
		dir = dir.normalized()
		var np: Vector3 = player.global_position + dir * 18.0
		np.y = height_at(np.x, np.z) + 0.1
		best.global_position = np
		print("FIRST60_BOT from_m=", snappedf(bd, 0.1), " to_m=", snappedf(np.distance_to(player.global_position), 0.1))


func _f60_report() -> void:
	if not _f60_landed or _f60_done:
		return
	var _win := 60.0
	for _a in OS.get_cmdline_user_args():
		if _a.begins_with("--f60win="):
			_win = float(_a.substr(9))
	var _el: float = float(match_time) - _f60_t0
	# 28-12: الرن بيموت قبل نهاية النافذة على llvmpipe — بنطبع لقطة كل ٥ ثواني لعب.
	if int(_el / 5.0) > _f60_snap:
		_f60_snap = int(_el / 5.0)
		print("FIRST60_SNAP t=", snappedf(_el, 0.1), " shots=", _f60_shots, " hits=", _f60_hits,
			" kills=", _f60_kills, " loot=", _f60_loot, " alive=", alive_count())
	if _el < _win:
		return
	_f60_done = true
	print("FIRST60 shots=", _f60_shots, " hits=", _f60_hits, " kills=", _f60_kills, " loot=", _f60_loot,
		" alive=", alive_count(), " player_dead=", (player.dead if player != null else true),
		" t=", snappedf(float(match_time), 0.1))


func restart():
	if _audio_restart_pending:
		return
	_audio_restart_pending = true
	Sfx.enter_scene("restart")
	Sfx.flat("ui/back")
	await get_tree().create_timer(0.14).timeout
	Net.leave()
	get_tree().reload_current_scene()


func alive_count() -> int:
	var n = 0
	for f in fighters:
		if not f.dead:
			n += 1
	return n


func on_death(victim, attacker):
	print("DEATH who=", victim.name, " by=", (attacker.name if attacker != null else "ZONE"),
		" t=", snappedf(float(match_time), 0.1), " alive_after=", alive_count() - 1)
	if Net.is_authority():
		if attacker and attacker != victim:
			attacker.kills += 1
		drop_loot(victim.weapon, victim.global_position + Vector3(0.6, 0, 0))
		if randf() < 0.5:
			drop_loot("medkit", victim.global_position + Vector3(-0.6, 0, 0))
		if Net.online():
			Net.died.rpc(fighters.find(victim), fighters.find(attacker))
	if hud:
		# 22-12: أسماء مفهومة في السجل — عمره ما يطلع اسم داخلي للمشهد
		var vn := feed_name(victim)
		var an := "الدائرة" if attacker == null else feed_name(attacker)
		# 22-12: سجل القتل بالسلاح وعلامة الرأس
		var wtitle := ""
		if attacker != null and attacker is CharacterBody3D and attacker.get("weapon") != null:
			wtitle = str(attacker.WEAPONS[attacker.weapon]["title"])
		var htag := " · رأس" if victim.last_hit_head else ""
		var wtxt := (" · " + wtitle) if (wtitle != "" and attacker != null) else ""
		_feed_add("%s قتل %s%s%s" % [an, vn, wtxt, htag])
	if player and attacker == player and victim != player:
		add_points(PTS_KILL, "kill")
		if chal_tracker != null:
			var _kd: Array = chal_tracker.on_event("kills", 1)
			if not _kd.is_empty():
				print("CHAL done=", _kd)
	var alive = alive_count()
	if alive == 2 and player and not player.dead:
		Sfx.announce("final-two")
	# 28-12 (main): معلّق مصري — فاضل عشرة / فاضل خمسة. كل واحد مرة واحدة.
	if player and not player.dead:
		if alive == 10 and not _said_ten:
			_said_ten = true
			Sfx.announce("ten-left")
		elif alive == 5 and not _said_five:
			_said_five = true
			Sfx.announce("five-left")
	if player and victim == player:
		Sfx.chute_air(false)
		Sfx.enter_scene("death")
		Sfx.flat("gameplay/eliminated")
		place = alive + 1
		if Net.mode == "host" and alive > 1:
			_say("لقد سقطت — اترك اللعبة مفتوحة للبقية")
		elif not over:
			_start_spectate()
	if alive <= 1 and not over:
		if player:
			_finish(not player.dead, place if player.dead else 1)
		else:
			over = true
			_reset_until_ms = GameClock.until(10.0)


func drop_loot(kind: String, at: Vector3):
	_add_loot(kind, at)
	Sfx.loot_drop(at)
	if Net.online():
		Net.dropped.rpc(kind, at)


# 22-12: اسم اللاعب في سجل القتل — «إنت» أو «خصم N»، مفيش أسماء عُقد داخلية
# 22-12: ٣ عربيات على أرض مستوية نسبيًا
# 22-12: شخصيات Quaternius UAL — CC0 · ٤٦ حركة · ١٣٬٧٤٣ مثلث
var ual_characters: Array = []
func _spawn_ual_characters() -> void:
	if OS.get_cmdline_user_args().has("--noual"):
		print("UAL_SPAWN skipped")
		return
	if not ResourceLoader.exists("res://models/char/ual/AnimationLibrary_Godot_Standard.gltf"):
		print("UAL missing")
		return
	var packed = load("res://models/char/ual/AnimationLibrary_Godot_Standard.gltf")
	if packed == null:
		print("UAL load_failed")
		return
	var spots := [Vector3(16, 0, 14), Vector3(9, 0, 22)]
	var clips := ["Idle", "Jog_Fwd"]
	for i in spots.size():
		var sp: Vector3 = spots[i]
		var n = packed.instantiate()
		add_child(n)
		n.global_position = Vector3(sp.x, height_at(sp.x, sp.z) + 0.05, sp.z)
		n.rotation.y = randf() * TAU
		var ap = n.find_child("AnimationPlayer", true, false)
		if ap != null:
			ap.play(clips[i % clips.size()])
		ual_characters.append(n)
	print("UAL_SPAWN count=", ual_characters.size())


func _spawn_vehicles() -> void:
	var spots := [Vector3(-34, 0, -26), Vector3(46, 0, 12), Vector3(-12, 0, 62)]
	var V := load("res://scripts/vehicle.gd")
	for sp in spots:
		var v = V.new()
		add_child(v)
		v.global_position = Vector3(sp.x, height_at(sp.x, sp.z) + 1.1, sp.z)
		v.rotation.y = randf() * TAU
		vehicles.append(v)
	print("VEHICLES n=", vehicles.size())


# 22-12: أقرب عربية في متناول اللاعب
# 22-12: فتح شاشة الإعدادات من جوه المباراة
var settings_panel = null
func open_settings() -> void:
	if settings_panel != null and is_instance_valid(settings_panel):
		settings_panel.queue_free()
		settings_panel = null
		return
	settings_panel = load("res://scripts/settings_panel.gd").new()
	if hud != null and hud.get_parent() != null:
		hud.get_parent().add_child(settings_panel)


func vehicle_in_reach(at: Vector3) -> Variant:
	var best = null
	var best_d := 3.6
	for v in vehicles:
		if v == null or v.driver != null:
			continue
		var d: float = v.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = v
	return best


func feed_name(c) -> String:
	if c == null:
		return "الدائرة"
	if c == player:
		return "إنت"
	var i: int = fighters.find(c)
	return "خصم %d" % (i + 1) if i >= 0 else "خصم"


func sync_zone(z: Array):
	zone_center = z[0]
	zone_radius = z[1]
	next_center = z[2]
	zone_stage = z[3]
	zone_timer = z[4]
	if bool(z[5]) and not shrinking and not over:
		Sfx.flat("notifications/warning", -4.0)
		Sfx.announce("shrink")
	shrinking = z[5]
	# 23-12: zone_wall بيتعمل بعد بدء الماتش ⇒ كان بيطلع «Invalid assignment ... on Nil» كل تشغيل.
	if zone_wall != null:
		zone_wall.position = Vector3(zone_center.x, 30, zone_center.y)
		zone_wall.scale = Vector3(zone_radius, 1, zone_radius)


# مشاهد بعد الموت: كاميرا على أقرب لاعب حي، وبعد 5 ثواني شاشة النهاية
func _start_spectate():
	var best = null
	var bd := 1.0e9
	for f in fighters:
		if f != player and not f.dead:
			var d: float = f.global_position.distance_to(player.global_position)
			if d < bd:
				bd = d
				best = f
	spectate_target = best
	if spec_cam == null:
		spec_cam = Camera3D.new()
		spec_cam.fov = 75.0
		spec_cam.cull_mask = 0xFFFFF & ~(1 << 19)
		add_child(spec_cam)
	if best != null:
		spec_cam.current = true
		Sfx.enter_scene("spectate")
		_say("بتتفرج على أقرب لاعب")
	else:
		_finish(false, place)
		return
	# 27-12: ٥ ثواني مشاهدة بالزمن الحقيقي.
	_spectate_until_ms = GameClock.until(5.0)


func _update_spectate(delta: float):
	if spec_cam == null or not spec_cam.current:
		return
	if spectate_target == null or not is_instance_valid(spectate_target) or spectate_target.dead:
		_start_spectate()
		return
	var eye: Vector3 = spectate_target.eye_position()
	var back: Vector3 = Vector3(0, 2.8, 9.5).rotated(Vector3.UP, spectate_target.yaw)
	spec_cam.global_position = spec_cam.global_position.lerp(eye + back, min(1.0, delta * 4.0))
	spec_cam.look_at(eye, Vector3.UP)


func _season_match_reward() -> int:
	# ٢٩-١٠: match_reward من data/zone_season.json — صفر يعني «مفيش إعداد» فنسيب القيمة القديمة.
	if not FileAccess.file_exists("res://data/zone_season.json"):
		return 0
	var _d = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_season.json"))
	if _d is Dictionary:
		return int((_d as Dictionary).get("match_reward", 0))
	return 0


func _finish(victory: bool, rank: int):
	# 27-12 (main): ماركر قياس لنهاية الماتش — مكانش فيه أي سطر طباعة خالص.
	print("MATCH_END victory=", victory, " rank=", rank, " t=", snappedf(float(match_time), 0.1),
		" kills=", (int(player.kills) if player != null else -1),
		" alive=", alive_count(), " zone_r=", snappedf(float(zone_radius), 0.1), " zone_stage=", zone_stage)
	over = true
	Sfx.chute_air(false)
	Sfx.ambience_stop()
	Sfx.enter_scene("end_win" if victory else "end_loss")
	Sfx.score("win" if victory else "loss")
	Sfx.announce("win" if victory else "lose")
	# 23-12 (بند ١٥): نهاية الماتش بتتسجل في التقدم المحفوظ — مرة واحدة.
	if not _match_recorded:
		_match_recorded = true
		record_match(int(player.kills) if player != null else 0, victory, rank + 1)
		# 23-12 (بند ١): الترتيب — قتلات الماتش بتتبعت للسيرفر.
		if has_node("/root/Nakama"):
			get_node("/root/Nakama").submit_score("kills", int(player.kills) if player != null else 0)
			get_node("/root/Nakama").submit_score("wins", 1 if victory else 0)
	# 22-12: نقاط المركز مرة واحدة في الماتش
	if not _place_awarded:
		_place_awarded = true
		var pr: int = PTS_PLACE[clampi(rank, 0, PTS_PLACE.size() - 1)]
		add_points(pr, "place=" + str(rank))
	won = victory
	place = rank
	# ٢٩-١٢: أحسن مركز — الأصغر أحسن، وأول ماتش بيحطّه.
	if best_place <= 0 or rank + 1 < best_place:
		best_place = rank + 1
		save_points()
		print("BEST_PLACE ", best_place)
	# 29-12: RP والتحديات قبل الكتابة — الأرقام من ModeRules مش من الكود.
	if mode_rules != null:
		rp_delta = int(mode_rules.match_points(rank + 1, int(player.kills) if player != null else 0))
		add_points(rp_delta, "rp")
		print("RP match delta=", rp_delta, " total=", points, " tier=", str(mode_rules.rank_tier(points).get("name", "")))
	var _done: Array = []
	if chal_tracker != null:
		_done.append_array(chal_tracker.on_event("survive_seconds", int(match_time)))
		_done.append_array(chal_tracker.on_event("distance_m", int(_dist_acc)))
		_done.append_array(chal_tracker.on_event("placement", rank + 1))
		_done.append_array(chal_tracker.on_event("wins", 1 if victory else 0))
		_chal_done = _done.duplicate()
		print("CHAL match done=", _done.size(), " ids=", _done, " lvl=", chal_tracker.season_level())
	if chal_rewards != null:
		# ٢٩-١٠: مكافأة الماتش من ملف الموسم مش من الاقتصاد القديم.
		var _mrw := int(chal_rewards.grant_match(not _done.is_empty(), victory))
		var _cfg_reward := _season_match_reward()
		if _cfg_reward > 0:
			_mrw = _cfg_reward
		print("REW match coins=", _mrw, " bal=", chal_rewards.balance())
		# ٢٩-١٢: مكافأة الماتش بتتحول للمحفظة الواحدة.
		if _mrw > 0:
			var _wc := SaveSystem.add_coins(_mrw, "match")
			print("WALLET_MATCH coins_after=", _wc, " delta=", _mrw, " spent_from=save_system")
	# ٢٩-١٢: رفع التقدم للسيرفر بعد الماتش — قبل الشاشة عشان الأرقام تكون هي هي.
	Nakama.push_progress(SaveSystem.progress_snapshot())
	# 28-12: كاتب match_summary.json + شاشة النتائج — الملف كان بيتقرا ومفيش حد بيكتبه.
	_write_match_summary(victory, rank)
	_show_results()


func _frames4() -> void:
	# ٣٠-١٢: الجذر هو اللي يعيش. main.gd بيتحرّر جوه Net.start_match()
	# (reload_current_scene)، فمؤقتات مربوطة بـself كانت بتضيع. العقدة بتتحط تحت root.
	var tr := get_tree()
	if tr == null:
		print("FRAME_PLAN armed=0 why=no_tree")
		return
	if Engine.get_meta("awlamy_frames4_armed", false):
		print("FRAME_PLAN armed=0 why=already")
		return
	Engine.set_meta("awlamy_frames4_armed", true)
	var fg: Node = load("res://scripts/frame_grabber.gd").new()
	fg.name = "FrameGrabber"
	tr.root.add_child.call_deferred(fg)
	print("FRAME_PLAN armed=4 node=root at_ms=", Time.get_ticks_msec())


func _bot() -> void:
	# ٣٠-١٢: لاعب مكتوب بالكود — عقدة تحت root (زي الـFrameGrabber) عشان تعيش بعد reload المشهد.
	var tr := get_tree()
	if tr == null:
		print("BOT_ARM armed=0 why=no_tree")
		return
	if Engine.get_meta("awlamy_bot_armed", false):
		print("BOT_ARM armed=0 why=already")
		return
	Engine.set_meta("awlamy_bot_armed", true)
	var bp: Node = load("res://scripts/bot_player.gd").new()
	bp.name = "BotPlayer"
	tr.root.add_child.call_deferred(bp)
	print("BOT_ARM armed=1 node=root at_ms=", Time.get_ticks_msec())


func _save_frame(nm: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("FRAME_SAVED name=", nm, " bytes=-1 err=no_image")
		return
	var p := "/tmp/run-out/frame_%s.png" % nm
	var err := img.save_png(p)
	var sz := -1
	if err == OK and FileAccess.file_exists(p):
		sz = FileAccess.get_file_as_bytes(p).size()
	print("FRAME_SAVED name=", nm, " bytes=", sz, " err=", err)


func _write_match_summary(victory: bool, rank: int) -> void:
	var k := int(player.kills) if player != null else 0
	var al := alive_count()
	var secs := int(match_time)
	var rows := [
		{"key": "place", "label": "الترتيب", "value": rank + 1, "of": bot_count + 1},
		{"key": "kills", "label": "قتلات", "value": k, "of": 0},
		{"key": "alive", "label": "فضلوا", "value": al, "of": bot_count + 1},
		{"key": "seconds", "label": "المدة", "value": secs, "of": 0},
		{"key": "damage", "label": "ضرر", "value": int(dmg_dealt), "of": 0},
		{"key": "distance", "label": "مسافة", "value": int(dist_m), "of": 0},
		{"key": "loot", "label": "غنيمة", "value": loot_n, "of": 0},
		{"key": "rp", "label": "نقاط الرتبة في المباراة", "value": rp_delta, "of": 0},
		{"key": "rp_total", "label": "إجمالي نقاط الرتبة", "value": points, "of": 0},
		{"key": "challenges", "label": "تحديات خلصت", "value": _chal_done.size(), "of": 0},
		{"key": "level", "label": "المستوى", "value": level, "of": 0},
	]
	var _done_ids: Array = _chal_done.duplicate()
	var _today_ids: Array = []
	if chal_tracker != null:
		_today_ids = chal_tracker.completed_ids()
	var d := {"victory": victory, "kills": k, "place": rank + 1, "alive": al, "seconds": secs,
		"points": points, "level": level, "matches": matches, "wins": wins,
		"rp": rp_delta, "rp_total": points, "mode": (director.mode_id() if director != null else "solo"),
		"family": (director.family() if director != null else ""),
		"ranked": (director.is_ranked() if director != null else false),
		"challenges_done": _done_ids, "challenges_today": _today_ids, "display": rows}
	var f := FileAccess.open("user://match_summary.json", FileAccess.WRITE)
	if f == null:
		print("SUMMARY write_failed")
		return
	f.store_string(JSON.stringify(d))
	f.close()
	print("SUMMARY wrote rows=", rows.size(), " place=", rank + 1, " kills=", k, " alive=", al, " secs=", secs,
		" dmg=", int(dmg_dealt), " dist_m=", int(dist_m), " loot=", loot_n)


func _show_results() -> void:
	var layer: CanvasLayer = null
	for c in get_children():
		if c is CanvasLayer:
			layer = c
			break
	if layer == null:
		# ٢٩-١٢: من اللوبي مفيش CanvasLayer — بنعمله بدل ما الشاشة تختفي.
		layer = CanvasLayer.new()
		layer.layer = 70
		add_child(layer)
		print("RESULTS layer_created=true layer=70")
	var rs = load("res://scripts/results_screen.gd").new()
	rs.name = "ResultsScreen"
	# ٢٩-١٢ (main): XP من last_xp_gain، والتير من نقاط الرتبة قبل الماتش وبعده.
	rs.setup({"xp": int(last_xp_gain), "rp_from": rp_at_start, "rp_to": SaveSystem.rank_points()})
	rs.again_pressed.connect(func() -> void: restart())
	rs.home_pressed.connect(func() -> void: back_to_lobby())
	layer.add_child(rs)
	print("RESULTS shown rows=", rs.display.size(), " victory=", won)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if plane != null:
		plane.visible = false
	# مفيش براشوتات ولا أعمدة لوت في كادر النهاية
	for f in fighters:
		if f == null:
			continue
		if f.chute_mesh != null:
			f.chute_mesh.visible = false
		# اللي لسه في الهوا بيبان نقطة سودة في سما كادر النهاية
		if f != player and f.air != "ground":
			f.visible = false
	if world != null:
		# أعمدة اللوت متخزّنة كـMultiMesh — بنخفي الـMultiMeshInstance3D اللي شايلها
		for mi in world.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := mi as MultiMeshInstance3D
			if mmi.multimesh != null and mmi.multimesh.mesh is CylinderMesh:
				mmi.visible = false
	# كاميرا النهاية: بنبعد ونعلى من نفس محور النظر — بدل ما اللاعب يخلص الماتش
	# وهو شايف geometry خام على بُعد مترين.
	if player != null:
		# نتفرج من ناحية الشمس على اللاعب: المشهد بيبقى مضيّء والسما داخلة في الكادر
		var to_sun := Vector3(0, 0, -1)
		if env_node != null and env_node.sun != null:
			to_sun = -env_node.sun.global_transform.basis.z
			to_sun.y = 0.0
			to_sun = to_sun.normalized()
		var cc := Camera3D.new()
		add_child(cc)
		# لقطة بانورامية ثابتة على الخريطة بدل ما نلزق في ركن اللاعب
		cc.global_position = Vector3(0.0, 52.0, 150.0)
		cc.look_at(Vector3(0.0, 6.0, -40.0), Vector3.UP)
		cc.fov = 64.0
		cc.far = 900.0
		cc.cull_mask = 0xFFFFF & ~(1 << 19)
		cc.current = true


# ---------- الأرض ----------


# ٢٩-١٢ (main ٢:٢١): خريطة ارتفاعات المناطق انتقلت هنا من terrain.gd — مصدر واحد للمنسوب.
# كانت في terrain.gd وheight_at مش عارفها، فالميش كان أعلى من height_at بـ١٢ م واللاعب مدفون.
func _town_mask(x: float, z: float) -> float:
	var dx: float = maxf(maxf(95.0 - x, x - 555.0), 0.0)
	var dz: float = maxf(maxf(-230.0 - z, z - 230.0), 0.0)
	return smoothstep(0.0, 45.0, Vector2(dx, dz).length())

func _bump(x: float, z: float, cx: float, cz: float, r: float, h: float) -> float:
	var d: float = Vector2(x - cx, z - cz).length()
	if d >= r:
		return 0.0
	var t: float = 1.0 - d / r
	return h * t * t * (3.0 - 2.0 * t)

func _feat_h(x: float, z: float) -> float:
	var add: float = 0.0
	add += _bump(x, z, 0.0, -595.0, 520.0, 18.0)
	add += _bump(x, z, -430.0, -610.0, 240.0, 18.0)
	add += _bump(x, z, 60.0, 640.0, 320.0, 12.0)
	if z > -200.0 and z < 200.0:
		var bx: float = (x - 580.0) / 26.0
		add += 3.0 * exp(-bx * bx)
	# ٢٩-١٢ (main ٧:٢٧): البركان كان ١٢ م ثابتين ومفيش فوهة. المواصفة في data/zones.json:
	# crater{r:125, rim_h_m:55, crater_depth_m:28} ⇒ الحرف ٥٥ م والقاع ٢٧ م.
	var vr: float = Vector2(x, z).length()
	if vr < 320.0:
		if vr >= 125.0:
			add += 55.0 * smoothstep(320.0, 125.0, vr)
		else:
			add += 27.0 + 28.0 * smoothstep(0.0, 125.0, vr)
	return add * _town_mask(x, z)


func height_at(x: float, z: float) -> float:
	var h = Field.height(x, z)
	h += _feat_h(x, z)
	# ٢٨-١٢: حوض البحيرة — انحدار ناعم على ١٫٦× نصف القطر (الميش والفيزياء من نفس الدالة)
	var _ld: float = Vector2(x - LAKE_C.x, z - LAKE_C.y).length()
	if _ld < LAKE_R * 1.6:
		var _lt: float = clampf(1.0 - _ld / (LAKE_R * 1.6), 0.0, 1.0)
		h -= LAKE_DEPTH * _lt * _lt
	# ٢٩-١٢ (main ٧:٣٠): الفوهة متتسوّاش — مفيش تسوية جوه r=160 من مركز البركان،
	# وإلا بقعة بيت واحدة بتسحب قاع الفوهة (٢٧ م) لـspot_y.
	var _vr0: float = Vector2(x, z).length()
	if _vr0 <= 160.0:
		return h
	# تسوية أرض البيوت: بالشبكة مش بلف على كل بيوت الخريطة
	if _house_grid.is_empty():
		for spot in house_spots:
			var d0 = Vector2(x, z).distance_to(Vector2(spot.x, spot.z))
			if d0 < 18.0:
				h = lerp(spot.y, h, smoothstep(10.0, 18.0, d0))
		return h
	var cx := int(floor(x / HOUSE_CELL))
	var cz := int(floor(z / HOUSE_CELL))
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var bucket = _house_grid.get(Vector2i(cx + dx, cz + dz))
			if bucket == null:
				continue
			for hp in bucket:
				var d = Vector2(x, z).distance_to(hp)
				if d < 18.0:
					h = lerp(_house_grid_y.get(hp, h), h, smoothstep(10.0, 18.0, d))
	return h

# 24-12 (main ٢:٢٩): نقطة الهبوط لازم تكون على أسفلت — أقرب نقطة على شبكة الشوارع
func snap_to_road(p: Vector3) -> Vector3:
	if world == null or not ("street_roads" in world):
		return p
	# 28-12 (main ٧:٥٢): بوابة صارمة — مفيش fallback. نقط الإنزال جوه البلدة أو المركز.
	var _sites_n: int = 0
	if "zone_landing_sites" in world:
		_sites_n = (world.zone_landing_sites as Array).size()
	var _ready: bool = world.has_meta("town_ready")
	if _sites_n == 0 or not _ready:
		push_error("SPAWN_BEFORE_TOWN sites=%d town_ready=%s" % [_sites_n, str(_ready)])
		print("SPAWN_OK pos=0.0,0.0 sites=", _sites_n, " town_ready=", _ready, " fallback=center")
		return Vector3(0.0, height_at(0.0, 0.0) + 0.2, 0.0)
	# ٢٨-١٢ (main ٩:٠٧): مفيش ميش أرضي من كيت المدينة القديمة مع --egypt. الأرض = الترين = رمل.
	if not OS.get_cmdline_user_args().has("--caravanserai") and not has_meta("egy_ground_skipped"):
		set_meta("egy_ground_skipped", true)
		# ٢٩-١٢ (main ٩:٢١): المطابقة بالاسم بادئةً كانت خطر — أي ميش اسمه Ground_* أو kitground*
		# بيتمسح في صمت. بقت **أسماء صريحة كاملة** (أو نفس الاسم برقم في الآخر)، وكل ميش بيتشال
		# بيطلع في اللوج باسمه. حذف صامت أسوأ من حذف.
		var _skip_names := ["streets", "streetbase", "sidewalks", "curbs"]
		var _killed: Array = []
		var _nkill := 0
		for _mi2 in world.find_children("*", "MeshInstance3D", true, false):
			var _nm: String = String((_mi2 as Node).name).to_lower()
			var _hit2 := false
			for _sn in _skip_names:
				var _sn2 := String(_sn)
				if _nm == _sn2 or _nm.begins_with(_sn2 + "_") and _nm.trim_prefix(_sn2 + "_").is_valid_int():
					_hit2 = true
					break
			if not _hit2:
				continue
			_killed.append(String((_mi2 as Node).name))
			print("EGY_SKIPONE mesh=", String((_mi2 as Node).name), " parent=", (_mi2 as Node).get_parent().name, " why=explicit_name")
			_nkill += 1
			(_mi2 as Node).get_parent().remove_child(_mi2)
			_mi2.queue_free()
		print("EGY_SKIPGROUND list=", ",".join(_killed), " n=", _nkill)
	var _bs: Vector3 = Vector3.INF
	var _bd2: float = 1e9
	for _e3 in (world.zone_landing_sites as Array):
		var _pp: Vector3 = _e3["pos"] if _e3 is Dictionary else (_e3 as Vector3)
		# 29-12: نقطة إنزال بره الحاجز مرفوضة (±(HALF-45)).
		if absf(_pp.x) > HALF - 45.0 or absf(_pp.z) > HALF - 45.0:
			continue
		var _dd2: float = Vector2(_pp.x - p.x, _pp.z - p.z).length()
		if _dd2 < _bd2:
			_bd2 = _dd2
			_bs = _pp
	# ٢٨-١٢ (main ٢٠:٢٤): نختار أبعد نقطة إنزال عن المباني، مش أول واحدة — البلدة
	# اتنقلت واللاعب كان بيهبط في حارة عرضها ٣ متر.
	var _best_site: Vector3 = _bs
	var _best_cl: float = _clearance(_bs)
	for _e7 in (world.zone_landing_sites as Array):
		var _pp7: Vector3 = Vector3.ZERO
		if _e7 is Dictionary:
			_pp7 = (_e7 as Dictionary).get("pos", Vector3.ZERO) as Vector3
		elif _e7 is Vector3:
			_pp7 = _e7 as Vector3
		if _pp7 == Vector3.ZERO:
			continue
		if absf(_pp7.x) > HALF - 45.0 or absf(_pp7.z) > HALF - 45.0:
			continue
		_pp7.y = height_at(_pp7.x, _pp7.z) + 0.2
		var _cl7: float = _clearance(_pp7)
		if _cl7 > _best_cl:
			_best_cl = _cl7
			_best_site = _pp7
	if _best_cl > _clearance(_bs):
		_bs = _best_site
		print("SPAWN_PICK best_clearance_m=", snappedf(_best_cl, 0.1))
	# 28-12 (main ٨:٣٥): النقطة كانت بتلزق اللاعب في الحيطة (MOVETEST: ٣ اتجاهات مسدودة
	# عند ٠.٠ م). بنبعد لغاية ٢.٥ م خلو من أقرب مبنى.
	if _clearance(_bs) < 2.5:
		var _fixed := false
		for _kk in 24:
			var _aa: float = TAU * float(_kk) / 24.0
			for _rr2 in [1.0, 1.8, 2.6, 3.4]:
				var _cand2 := Vector3(_bs.x + cos(_aa) * float(_rr2), 0.0, _bs.z + sin(_aa) * float(_rr2))
				if _clearance(_cand2) >= 2.5:
					_bs = _cand2
					_fixed = true
					break
			if _fixed:
				break
	_bs.y = height_at(_bs.x, _bs.z) + 0.2
	# 28-12: خلو النقطة مقاس بـ٨ رايكاست أفقي — الشرط min_m ≥ 1.5.
	var _minm := 9999.0
	var _blocked := 0
	for _k8 in 8:
		var _a8: float = TAU * float(_k8) / 8.0
		var _d8 := Vector3(cos(_a8), 0.0, sin(_a8))
		var _q8 := PhysicsRayQueryParameters3D.create(Vector3(_bs.x, _bs.y + 0.9, _bs.z), Vector3(_bs.x, _bs.y + 0.9, _bs.z) + _d8 * 2.0, 3, [player.get_rid()] if player != null else [])
		var _h8: Dictionary = get_world_3d().direct_space_state.intersect_ray(_q8)
		if _h8.is_empty():
			_minm = 2.0
		else:
			var _dd8: float = Vector3(_bs.x, _bs.y + 0.9, _bs.z).distance_to(_h8["position"])
			_minm = minf(_minm, _dd8)
			if _dd8 < 1.5:
				_blocked += 1
	# ٢٨-١٢ (main ٩:٠٧): النقطة لازم تبقى في نص الشارع، مش على حافة. بنقيس الحيطة
	# يمين وشمال على المحورين، وبناخد أضيق ممر، وبننقل النقطة لنصه.
	for _it2 in 3:
		var _best_ax := ""
		var _best_sum := 1e9
		var _bl := 0.0
		var _br := 0.0
		var _bp := Vector3.ZERO
		for _ax in ["x", "z"]:
			var _dirv := Vector3(1.0, 0.0, 0.0) if _ax == "x" else Vector3(0.0, 0.0, 1.0)
			var _o := Vector3(_bs.x, _bs.y + 0.9, _bs.z)
			var _qR := PhysicsRayQueryParameters3D.create(_o, _o + _dirv * 12.0, 3, [])
			var _qL := PhysicsRayQueryParameters3D.create(_o, _o - _dirv * 12.0, 3, [])
			var _hR: Dictionary = get_world_3d().direct_space_state.intersect_ray(_qR)
			var _hL: Dictionary = get_world_3d().direct_space_state.intersect_ray(_qL)
			if _hR.is_empty() or _hL.is_empty():
				continue
			var _dr: float = _o.distance_to(_hR["position"])
			var _dl: float = _o.distance_to(_hL["position"])
			if _dr + _dl < _best_sum:
				_best_sum = _dr + _dl
				_best_ax = _ax
				_bl = _dl
				_br = _dr
				_bp = (_hL["position"] + _hR["position"]) * 0.5
		if _best_ax == "":
			print("SPAWN_MID axis=none (مفيش حيطة على المحورين)")
			break
		if _best_ax == "x":
			_bs.x = _bp.x
		else:
			_bs.z = _bp.z
		_bs.y = height_at(_bs.x, _bs.z) + 0.2
		print("SPAWN_MID axis=", _best_ax, " left_wall=", snappedf(_bl, 0.01), " right_wall=", snappedf(_br, 0.01),
			" diff=", snappedf(absf(_bl - _br), 0.01), " pos=", snappedf(_bs.x, 0.1), ",", snappedf(_bs.z, 0.1))
		if absf(_bl - _br) <= 0.5:
			break
	# 28-12 (main ٩:٠٧): إيه المادة اللي تحت رجل اللاعب بالظبط؟ (الأرض بتطلع غامقة في أماكن)
	var _qg := PhysicsRayQueryParameters3D.create(Vector3(_bs.x, _bs.y + 3.0, _bs.z), Vector3(_bs.x, _bs.y - 5.0, _bs.z), 3, [])
	var _hg: Dictionary = get_world_3d().direct_space_state.intersect_ray(_qg)
	if not _hg.is_empty():
		var _gc: Object = _hg["collider"]
		var _mi = _gc.get("mesh_instance") if _gc != null else null
		var _mt: Material = null
		if _gc is MeshInstance3D:
			_mt = (_gc as MeshInstance3D).material_override
		print("GROUND_HIT name=", str(_gc.name), " type=", _gc.get_class())
		# ٢٨-١٢ (main ٩:٠٨): اسم المادة اللي تحت اللاعب — من الميش الشقيق للكوليدر
		var _par: Node = _gc.get_parent() if _gc != null else null
		var _printed := false
		if _par != null:
			for _sib in _par.get_children():
				if _sib is MeshInstance3D and not _printed:
					var _mm2: Material = (_sib as MeshInstance3D).material_override
					var _alb2 := Color(0, 0, 0)
					var _tx2 := "none"
					if _mm2 is StandardMaterial3D:
						_alb2 = (_mm2 as StandardMaterial3D).albedo_color
						if (_mm2 as StandardMaterial3D).albedo_texture != null:
							_tx2 = (_mm2 as StandardMaterial3D).albedo_texture.resource_path
					print("GROUND_MAT scene=game name=", str((_sib as Node).name), " albedo=", _alb2, " tex=", _tx2)
					_printed = true
		if not _printed:
			print("GROUND_MAT scene=game name=", str(_gc.name), " albedo=(0,0,0) tex=none")
	print("SPAWN_CLEARANCE pos=", snappedf(_bs.x, 0.1), ",", snappedf(_bs.z, 0.1), " min_m=", snappedf(_minm, 0.01), " blocked_count=", _blocked)
	# ٢٩-١٢: الإنزال لازم يفضل جوه مربع مركزي عشان ٥٠٠ م مشي في أي اتجاه ما تخرجش من الخريطة.
	var _lim_sp: float = HALF - 520.0
	if absf(_bs.x) > _lim_sp or absf(_bs.z) > _lim_sp:
		var _before := _bs
		_bs = Vector3(clampf(_bs.x, -_lim_sp, _lim_sp), _bs.y, clampf(_bs.z, -_lim_sp, _lim_sp))
		_bs.y = height_at(_bs.x, _bs.z) + 0.2
		print("SPAWN_CLAMP from=%.0f,%.0f to=%.0f,%.0f" % [_before.x, _before.z, _bs.x, _bs.z])
	print("SPAWN_OK pos=", snappedf(_bs.x, 0.1), ",", snappedf(_bs.z, 0.1), " sites=", _sites_n,
		" town_ready=", _ready, " nearest_house_m=", snappedf(_clearance(_bs), 0.1))
	return _bs
	var best := Vector3.INF
	var bd := 1e9
	for e in (world.street_roads as Array):
		var pts = e[0]
		for q in pts:
			var dx: float = (q as Vector2).x - p.x
			var dz: float = (q as Vector2).y - p.z
			var d2: float = dx * dx + dz * dz
			if d2 < bd:
				bd = d2
				best = Vector3((q as Vector2).x, 0.0, (q as Vector2).y)
	if bd > 60.0 * 60.0:
		print("SNAP_ROAD far dist=", snappedf(sqrt(bd), 0.1))
		return p
	# 24-12: ٠.٦ كان بيسيب اللاعب ينزل من فوق ويزحف. الأسفلت على +0.12، فاللاعب على +0.2.
	# 24-12: نقطة الهبوط لازم تبقى جوّه الدائرة الآمنة — كان اللاعب بيبدأ برّه.
	var _c3 = zone_center
	var _cc3 := Vector2(_c3.x, _c3.y) if _c3 is Vector2 else Vector2(_c3.x, _c3.z)
	var _d3: float = Vector2(best.x - _cc3.x, best.z - _cc3.y).length()
	var _max3: float = maxf(8.0, float(zone_radius) - 15.0)
	if _d3 > _max3:
		var _k3: float = _max3 / maxf(_d3, 0.001)
		best.x = _cc3.x + (best.x - _cc3.x) * _k3
		best.z = _cc3.y + (best.z - _cc3.y) * _k3
		print("SNAP_ZONECLAMP from_dist=", snappedf(_d3, 0.1), " to_dist=", snappedf(_max3, 0.1), " radius=", snappedf(float(zone_radius), 0.1))
	# 24-12 (عيب في الكادر): اللاعب كان بينزل في حارة ضيقة والحيطة على نص متر من الكاميرا.
	# بنختار من نقاط الطريق القريبة أبعد نقطة عن أقرب مبنى (≥ ٦ م).
	if house_spots.size() > 0:
		var _best2 := best
		var _clear := _clearance(best)
		if _clear < 12.0:
			for e2 in (world.street_roads as Array):
				for q2 in (e2[0] as Array):
					var cand := Vector3((q2 as Vector2).x, 0.0, (q2 as Vector2).y)
					if cand.distance_to(best) > 45.0:
						continue
					var cc := _clearance(cand)
					if cc > _clear:
						_clear = cc
						_best2 = cand
			if _best2 != best:
				print("SPAWN_CLEAR from=", snappedf(_clearance(best), 0.1), " to=", snappedf(_clear, 0.1))
				best = _best2
		print("SPAWN_CLEAR m=", snappedf(_clearance(best), 0.1), " target=12 houses=", house_spots.size(),
			" city=", (world.building_spots as Array).size() if world != null else 0)
	best.y = height_at(best.x, best.z) + 0.2
	print("SNAP_ROAD dist=", snappedf(sqrt(bd), 0.1), " to=", snappedf(best.x, 0.1), ",", snappedf(best.z, 0.1))
	return best


func _clearance(p: Vector3) -> float:
	# أقرب مسافة أفقية من نقطة لأي مبنى — بيوت house_spots **و** مبانٍ المدينة
	# (world.building_spots). 26-12 (main ١١:٥٥): قبل كده كان بيحسب البيوت بس،
	# فاللاعب كان بينزل جوه مبنى مدينة (الكاميرا جوه الحيطة في الكادر).
	var best := 1e9
	for hs in house_spots:
		var d: float = Vector2(p.x - hs.x, p.z - hs.z).length()
		if d < best:
			best = d
	if world != null and world.get("building_spots") != null:
		for bs in (world.building_spots as Array):
			var d2: float = Vector2(p.x - float(bs.x), p.z - float(bs.z)).length()
			if d2 < best:
				best = d2
	return best


func random_ground_point(center: Vector2, radius: float) -> Vector3:
	var p = center + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * radius
	p.x = clamp(p.x, -HALF + 5.0, HALF - 5.0)
	p.y = clamp(p.y, -HALF + 5.0, HALF - 5.0)
	return Vector3(p.x, height_at(p.x, p.y), p.y)


func _pick_house_spots():
	# 22-12: تخطيط تجمّعات مش شبكة منتظمة — قرية كبيرة + مزارع + نقطة عالية،
	# والمباني جوه كل تجمّع بتتباعد عن بعضها وعن أي تجمّع تاني.
	var rng = RandomNumberGenerator.new()
	rng.seed = 20261221
	# النقطة العالية = أعلى خلية في الخريطة (مبنية من نفس دالة الارتفاع)
	var hi := Vector2i(2, 2)
	var hh := -1e9
	for j in Field.GRID:
		for i in Field.GRID:
			var c: Vector2 = Field.cell_center(i, j)
			var h: float = Field.height(c.x, c.y)
			if h > hh:
				hh = h
				hi = Vector2i(i, j)
	# 23-12 (main ١٢:١٨): ٣١ مبنى على خريطة كاملة = فراغ. الكثافة بقت ٧٠ مبنى ومسافة أقل بينهم.
	var pois := [
		{"cell": hi, "n": 12, "r": 20.0, "name": "high"},
		# ٢٩-١٢ (main ٧:٣١): القرية كانت على cell (2,2) = المركز (0,0) بالظبط = جوّه الفوهة.
		# أقرب خلية برّه r=160 هي (2,1) بمركز (0,-414) — على سهل الرملة الشمالي.
		{"cell": Vector2i(2, 0), "n": 40, "r": 38.0, "name": "village"},
		{"cell": Vector2i(0, 3), "n": 9, "r": 17.0, "name": "farm_n"},
		{"cell": Vector2i(4, 1), "n": 9, "r": 17.0, "name": "farm_s"},
	]
	var min_gap := 7.0
	# ٢٩-١٢ (main ١١:١٦، بند ١): house_spots كانت بتتكتب من أكتر من موضع وبـappend
	# من غير فحص تكرار، وبتتقرا من ٥ مستهلكين — اسم واحد لحاجتين. من هنا ورايح:
	# الباني بيكتب في picked (محلي)، وhouse_spots بيتنشر مرة واحدة في الآخر = قراءة بس.
	var picked: Array = []
	for p in pois:
		var cc: Vector2 = Field.cell_center(p["cell"].x, p["cell"].y)
		var made := 0
		var guard := 0
		while made < int(p["n"]) and guard < 4000:
			guard += 1
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * float(p["r"])
			var x := cc.x + cos(a) * r
			var z := cc.y + sin(a) * r
			# دور على أنسب نقطة قريبة (أقل ميل) — المباني متتعلقش على منحدر
			var bx := x
			var bz := z
			var bs := Field.slope_at(x, z)
			for k in 6:
				var a2 := rng.randf() * TAU
				var r2 := rng.randf() * 5.0
				var tx := x + cos(a2) * r2
				var tz := z + sin(a2) * r2
				var ts: float = Field.slope_at(tx, tz)
				if ts < bs:
					bs = ts
					bx = tx
					bz = tz
			# ٢٩-١٢ (main ٧:٣٠): مفيش بيت جوه الفوهة — r=160 من المركز.
			if Vector2(bx, bz).length() < 160.0:
				continue
			var clash := false
			for s in picked:
				if Vector2(s.x - bx, s.z - bz).length() < min_gap:
					clash = true
					break
			if clash:
				continue
			picked.append(Vector3(bx, Field.height(bx, bz), bz))
			made += 1
		print("POI ", p["name"], " placed=", made, "/", p["n"], " cell=", p["cell"], " center=", cc, " r=", p["r"], " guard=", guard)
	# فحص التكرار قبل النشر — نفس العملية، نفس البذرة، مفيش مقارنة بين رنّين.
	var _dup_pairs := 0
	for _i in picked.size():
		for _j in range(_i + 1, picked.size()):
			var _a: Vector3 = picked[_i]
			var _b: Vector3 = picked[_j]
			if Vector2(_a.x - _b.x, _a.z - _b.z).length() < 0.5:
				_dup_pairs += 1
	house_spots = picked
	print("HOUSE_SPOTS_PUBLISH produced=", picked.size(), " dup_pairs_lt_0.5m=", _dup_pairs,
		" min_gap=", min_gap, " seed=20261221 writers=1 readonly=1")
func _ground_tex(pth: String):
	# الخامات لسه مش متستوردة (مفيش .import) — بنقراها كصورة وقت التشغيل.
	if ResourceLoader.exists(pth):
		return load(pth)
	var abs := ProjectSettings.globalize_path(pth)
	if not FileAccess.file_exists(abs):
		return null
	var im := Image.load_from_file(abs)
	if im == null:
		return null
	return ImageTexture.create_from_image(im)


func _terrain_material():
	# ٢٩-١٢ (main): shaders/terrain.gdshader كان موجود بـ٨ uniform ومش موصول بأي حاجة
	# في مسار اللعب — والأرض كانت لون مسطح من _material(). ده اللي بيوصّله.
	var sh = load("res://shaders/terrain.gdshader")
	if sh == null:
		print("TERRAIN_MAT ok=false reason=no_shader")
		return null
	var m := ShaderMaterial.new()
	m.shader = sh
	# الشيدر بيسمي الخانة الرابعة «grass» — خامتنا الرابعة أسفلت (الخريطة صحراء بشوارع).
	# ٢٩-١٢: .res الأول (بيشتغل من الحزمة) و.jpg احتياطي وقت التطوير بس.
	var pairs := {
		"sand_alb": "res://textures/mega/bright_desert_sand/BaseColor.jpg",
		"sand_nrm": "res://textures/mega/bright_desert_sand/Normal.jpg",
		"dirt_alb": "res://textures/terrain/Ground037_color.jpg",
		"dirt_nrm": "res://textures/terrain/Ground037_normal.jpg",
		"rock_alb": "res://textures/terrain/Rock030_color.jpg",
		"rock_nrm": "res://textures/terrain/Rock030_normal.jpg",
		"grass_alb": "res://textures/ground/asphalt_01.jpg",
		"grass_nrm": "res://textures/mega/asphalt_road/Normal.jpg",
	}
	var set_n := 0
	for k in pairs:
		var pth := str(pairs[k])
		var tx = _ground_tex(pth)
		if tx == null:
			print("TERRAIN_MAT missing=", pth)
			continue
		m.set_shader_parameter(k, tx)
		set_n += 1
	var dt = _ground_tex("res://textures/terrain/Rock030_color.jpg")
	if dt != null:
		m.set_shader_parameter("detail_alb", dt)
	# مفيش أوزان رؤوس على الميش ⇒ كل الأوزان صفر ⇒ «الباقي رمل» في الشيدر. بنثبّتها صريح.
	m.set_shader_parameter("force_sand", 1.0)
	m.set_shader_parameter("normal_strength", 1.0)
	print("TERRAIN_MAT ok=", set_n == 8, " uniforms_set=", set_n, " detail=", dt != null)
	print("UNIFORMS set=", set_n, "/8")
	return m


func _material(color: Color, rough: float, grain: float, freq: float):
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if grain > 0.0:
		var n = FastNoiseLite.new()
		n.frequency = freq
		var ramp = Gradient.new()
		ramp.set_color(0, Color(1.0 - grain, 1.0 - grain, 1.0 - grain))
		ramp.set_color(1, Color.WHITE)
		var tex = NoiseTexture2D.new()
		tex.noise = n
		tex.seamless = true
		tex.color_ramp = ramp
		tex.width = 256
		tex.height = 256
		m.albedo_texture = tex
		var bump = NoiseTexture2D.new()
		bump.noise = n
		bump.seamless = true
		bump.as_normal_map = true
		bump.width = 256
		bump.height = 256
		bump.bump_strength = 4.0
		m.normal_enabled = true
		m.normal_texture = bump
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.25, 0.25, 0.25)
	return m


func _make_materials():
	# 26-12 (مقيس): إنشاء المواد نفسه ١ ملي، والفريم اللي بعدها بيقف ٥٫٧ ث (٣٤ على Mali)
	# لأنه أول فريم بيترجم فيه الشيدر. بقى كل مادة في فريم لوحدها + سطر SHADER_WARM
	# بالرقم، عشان مفيش فريم واحد يقف ٥+ ثانية والنظام يعمل ANR.
	# ٢-١-٢٠٢٧ (main): SHADER_WARM مكانش بيطبع ولا سطر في vc316 ولا vc320 — يعني الدالة
	# نفسها مش بتتنفذ (أو الكوروتين بيموت عند أول await). سطر begin بيرد على السؤال ده،
	# وسطر done بيقول إن الحلقة خلصت فعلًا.
	var specs := [
		["ground", Color(0.30, 0.38, 0.16), 1.0, 0.45, 0.03],
		["wall", Color(0.68, 0.61, 0.50), 0.9, 0.25, 0.05],
		["roof", Color(0.45, 0.18, 0.12), 0.8, 0.3, 0.08],
		["bark", Color(0.28, 0.19, 0.12), 1.0, 0.4, 0.1],
		["leaf", Color(0.13, 0.27, 0.11), 0.9, 0.4, 0.15],
		["rock", Color(0.42, 0.42, 0.40), 0.95, 0.4, 0.04],
	]
	print("SHADER_WARM begin n=", specs.size(), " ms=", Time.get_ticks_msec())
	for i in specs.size():
		var sp: Array = specs[i]
		var t0 := Time.get_ticks_msec()
		mats[sp[0]] = _material(sp[1], sp[2], sp[3], sp[4])
		await get_tree().process_frame
		print("SHADER_WARM n=", i + 1, "/", specs.size(), " key=", sp[0], " ms=", Time.get_ticks_msec() - t0)
	print("SHADER_WARM done n=", specs.size(), " ms=", Time.get_ticks_msec())
	# ٢٩-١٢: الأرض بتحصل على شيدر الخامات — كل مستهلكي mats["ground"] (world/terrain.gd) بياخدوه.
	var _tm3 = _terrain_material()
	if _tm3 != null:
		mats["ground"] = _tm3
		# ٢٩-١٢ (main ٩:٥٣): الشانكات اللي اتبنت **قبل** ما mats["ground"] يبقى الشيدر بتفضل على
		# المادة القديمة (فاتحة/بيضا) — وده اللي بيفسّر إن أرض البلدة بتبان بيضا وأرض الصحرا لأ.
		var _fixed := 0
		for _tn in get_tree().get_nodes_in_group("terrain_chunk"):
			var _tmi := _tn as MeshInstance3D
			if _tmi != null:
				_tmi.material_override = _tm3
				_fixed += 1
		print("TERRAIN_REMAT chunks=", _fixed)
		# ٣٠-١٢ (main): `tune_ground` كانت بتكتب على `mats["ground"]` القديم، والشانكات
		# كلها اتحوّلت على `_tm3` ⇒ قيمها (tint_sand · macro_amount · sand_gain ·
		# macro_alb) عمرها ما وصلت للميش. بتتنادى هنا على المادة الحية نفسها.
		# ٣٠-١٢ (main): قراءة قبل/بعد على نفس المادة، ورقم المادة اللي الشانك شايلها
		# فعلاً — عشان ما نتأكدش إن القيم اتحطت على الأوبجكت الصح.
		var _chunk_id := 0
		for _tn2 in get_tree().get_nodes_in_group("terrain_chunk"):
			var _tmi2 := _tn2 as MeshInstance3D
			if _tmi2 != null and _tmi2.material_override != null:
				_chunk_id = _tmi2.material_override.get_instance_id()
				break
		print("TERRAIN_LIVE phase=before mat_id=", _tm3.get_instance_id(), " chunk_mat_id=", _chunk_id,
			" same=", _chunk_id == _tm3.get_instance_id(),
			" tint_sand=", _tm3.get_shader_parameter("tint_sand"),
			" macro_amount=", _tm3.get_shader_parameter("macro_amount"),
			" macro_blend=", _tm3.get_shader_parameter("macro_blend"),
			" sand_gain=", _tm3.get_shader_parameter("sand_gain"),
			" macro_alb=", ("ok" if _tm3.get_shader_parameter("macro_alb") != null else "null"))
		# ٣٠-١٢ (main): البلوك ده بيتنادى قبل ما `world` يتعمل (main.gd:2472) ⇒ كان بيطبع
		# `skipped=no_world` وtune_ground عمرها ما اتنفذت على المادة الحية. الضبط الحقيقي
		# بقى في `_retune_ground_live()` بعد بناء العالم. هنا بنسجّل الحالة بس، مش بنحكم.
		if world != null:
			var _sc = world.get("_scenery")
			if _sc == null:
				print("TUNE_GROUND deferred=no_scenery_at_materials")
		else:
			print("TUNE_GROUND deferred=world_not_ready")
		print("TERRAIN_LIVE phase=after mat_id=", _tm3.get_instance_id(),
			" tint_sand=", _tm3.get_shader_parameter("tint_sand"),
			" macro_amount=", _tm3.get_shader_parameter("macro_amount"),
			" macro_blend=", _tm3.get_shader_parameter("macro_blend"),
			" sand_gain=", _tm3.get_shader_parameter("sand_gain"),
			" macro_alb=", ("ok" if _tm3.get_shader_parameter("macro_alb") != null else "null"))
	if OS.get_cmdline_user_args().has("--dayshot"):
		_dayshot()
	# ٢٩-١٢ (main ٩:٠٤): أداة --groundid — تسمّي السطح اللي اللاعب واقف عليه بمادته،
	# وتطبع الأرصفة/أرض البلدة بخامة ولا لون فلات، ومعاها نداءات الرسم.
	if OS.get_cmdline_user_args().has("--groundid"):
		_groundid()
	# ٢٩-١٠ (main ١٠:٢٩): --nodecount — توزيع النودز بالكلاس من تشغيل، مش من grep.
	if OS.get_cmdline_user_args().has("--nodecount"):
		_nodecount()
	# ٢٩-١٠: --raycheck — ١٠٠ شعاع لأسفل + ١٠٠ أفقي من نقاط ثابتة، مرجع قبل/بعد أي دمج تصادم.
	if OS.get_cmdline_user_args().has("--raycheck"):
		_raycheck()
	# شرط التشغيل: --xpneedcheck بس.
	if OS.get_cmdline_user_args().has("--xpneedcheck"):
		_xpneed_check()
	# ٢٩-١٢ (main ٩:١٨): --envcount — يحسب كل WorldEnvironment في الشجرة ويطبع إعدادات كل واحد.
	# السبب: بيئتين في نفس المشهد = الأرقام بتتحرك بين الكوادر. المطلوب count=1.
	if OS.get_cmdline_user_args().has("--envcount"):
		_envcount()
	# ٢٩-١٢ (main ٩:٣٨): أرض البلدة بتبني بـheight_at وقت البناء، وبعدها _house_grid_y بيتسجّل
	# فـheight_at بيغيّر النتيجة جوه ١٨ م من البيوت ⇒ الشريط بيقعد تحت التيرين (اتقاس: رفعه ٢ م
	# طلّعه). الحل: نعيد سحب الرؤوس على ارتفاع التيرين النهائي، وبنطبع الفرق.
	_redrape_when_ready()
	# ٢٩-١٢ (main ٩:١٩): --heights — ارتفاع التيرين مقابل ارتفاع أرض البلدة في ٥ نقاط،
	# ومعاها raycast من فوق: مين أول سطح بيتلمس. ده اللي بيقول الأرض مدفونة ولا التيرين فوقها.
	if OS.get_cmdline_user_args().has("--heights"):
		_heights()


# 26-12 (main ٥:٥٠): الشريط الرفيع سببه إن الشاشة كانت بتتقفل على الاتجاه من السكربت
# والـstretch بيلوّن الباقي أسود. القرار بقى في project.godot نفسه
# (handheld/orientation=6 · stretch/mode=canvas_items · aspect=expand) —
# فمفيش أي نداء DisplayServer هنا، والدالة بتقيس وتسجّل بس.
func _lock_landscape() -> void:
	var win: Vector2i = DisplayServer.window_get_size()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var cover := Vector2(win.x / maxf(vp.x, 1.0), win.y / maxf(vp.y, 1.0))
	print("VIEWPORT win=", win, " viewport=", vp, " content_scale=", get_window().content_scale_size,
		" mode=", get_window().content_scale_mode, " aspect=", get_window().content_scale_aspect,
		" cover=", cover, " orientation=", DisplayServer.screen_get_orientation())


func _make_environment():
	var sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.40, 0.68)
	sky_mat.sky_horizon_color = Color(0.78, 0.74, 0.66)
	sky_mat.ground_horizon_color = Color(0.62, 0.60, 0.52)
	var sky = Sky.new()
	sky.sky_material = sky_mat
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.80)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.44, 0.48, 0.36)
	# 27-12 (main): نفس إعداد الضباب بتاع env.gd — المكان التاني. لازم الخمسة في المكانين.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_begin = 250.0
	# ٢٩-١٢ (main ١:٣٤): الأفق كان انتقاله في ٣ بكسل (مقيس بالبكسل) والسماء بتشبع لـ231.
	# الضباب بقى يمس السما بالكامل ويتقفل على ٢٦٠٠ م — نفس اللون، بس التدرّج يبان.
	env.fog_depth_end = 2600.0
	env.fog_depth_curve = 1.6
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 1.0
	env.glow_enabled = true
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun = DirectionalLight3D.new()
	sun.add_to_group("sun")
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.shadow_bias = 0.09
	sun.shadow_opacity = 0.70
	sun.shadow_normal_bias = 2.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	add_child(sun)


func _dayshot() -> void:
	# ٦ ثواني كانت بتصور شاشة التحميل (٣٠٪) — التحميل بياخد ~١٥ ثانية.
	# ٢٩-١٢ (main): --townshot بيحط اللاعب جوّه البلدة (مركزها من data/districts.json: cx=325 cz=0)
	# بدل ما يقف في الصحرا، وبعدها بيصوّر. الشرط: الفلاج، وإلا السلوك القديم بالحرف.
	var _town := OS.get_cmdline_user_args().has("--townshot")
	if _town:
		# ٢٩-١٢: محاولتين فشلوا — النقل في أول ١٤ ث بيتلغي لأن اللاعب لسه في الطيارة،
		# واللعبة كمّلت النزلة ونزّلته على نقطة التوليد (٢٩٨, -١٠٦) الساعة ٥٩ ث.
		# فالحل: نستنى لحد ما اللاعب يبقى على الأرض فعلًا (سقف ٩٠ ث) وبعدها ننقل.
		var _tw0 := Time.get_ticks_msec()
		# ٢٩-١٢: لازم نستنى وجود اللاعب الأول — الشرط القديم كان بيعدّي فورًا لو player=null.
		while player == null and Time.get_ticks_msec() - _tw0 < 90000:
			await get_tree().process_frame
		# ٢٩-١٠: كان بيستنى "ground" (هبوط كامل ~٧٠ ث) فالرن بيتقتل قبل اللقطة.
		# بيكفي يخرج من الطيارة: أول ما air يبقى غير plane ننقل ونصوّر.
		while player != null and String(player.air) == "plane" and Time.get_ticks_msec() - _tw0 < 90000:
			await get_tree().process_frame
		print("TOWNSHOT waited_ms=", Time.get_ticks_msec() - _tw0, " air=", String(player.air) if player != null else "null")
	else:
		await get_tree().create_timer(22.0).timeout
	if _town and player != null:
		# ٢٩-١٢: أول محاولة فشلت — اللاعب كان لسه في الطيارة، والطيارة بتحرّكه كل فريم
		# فالنقل اتلغى ووصل (٢٩٨, ٤٫٥, -١٠٦) بدل البلدة. الحل: ننزّله من الطيارة الأول
		# (jump_from_plane بيحوّل air من plane لـfall، فمنطق الطيارة بيبطّل يمسك فيه) وبعدها ننقل.
		if String(player.air) == "plane" and player.has_method("jump_from_plane"):
			player.jump_from_plane()
		var _tx := 325.0 - 55.0
		var _tz := 0.0
		player.global_position = Vector3(_tx, height_at(_tx, _tz) + 1.6, _tz)
		player.velocity = Vector3.ZERO
		player.air = "ground"
		if "yaw" in player:
			player.yaw = deg_to_rad(-90.0)   # forward = -basis.z ⇒ -90° بيبص ناحية +X (ناحية البلدة)
		if "pitch" in player:
			player.pitch = -0.04
		# ٢٩-١٢ (main ٩:٣١): اختبار A/B — نرفع أرض البلدة ٢ م ونصوّر نفس الكادر.
		if OS.get_cmdline_user_args().has("--liftground"):
			var _lift := 0
			for _gi in find_children("*", "MeshInstance3D", true, false):
				var _gm := _gi as MeshInstance3D
				if String(_gm.name).contains("TownGround"):
					_gm.position.y += 2.0
					_lift += 1
					print("LIFT mesh=", String(_gm.name), " new_y=", snappedf(_gm.global_position.y, 0.01))
			print("LIFT total=", _lift)
		print("TOWNSHOT put pos=", player.global_position, " air=", player.air, " yaw=", player.get("yaw"))
		# ٢٩-١٠:٠٧ (main): LIFE_NEAR من موضع اللاعب — الشرط القديم كان بيقيس من _shot_cam.
		var _lw = world.get_meta("lw") if world != null and world.has_meta("lw") else null
		# ٢٩-١٠: المصفوفات (civ/cars/animals) على life جوه lw_world، مش على الجذر.
		if _lw != null and _lw.get("life") != null:
			_lw = _lw.get("life")
		if _lw != null:
			var _pp2: Vector3 = player.global_position
			var _nc := 0
			var _ncar := 0
			var _nan := 0
			if "civ" in _lw:
				for _c in (_lw.civ as Array):
					var _cp: Vector3 = _c.get("pos", Vector3.ZERO)
					if Vector2(_cp.x - _pp2.x, _cp.z - _pp2.z).length() <= 50.0:
						_nc += 1
			if "cars" in _lw:
				for _cr in (_lw.cars as Array):
					var _cp2: Vector3 = _cr.get("pos", Vector3.ZERO)
					if Vector2(_cp2.x - _pp2.x, _cp2.z - _pp2.z).length() <= 50.0:
						_ncar += 1
			if "animals" in _lw:
				for _a in (_lw.animals as Array):
					var _nd = _a.get("node")
					if _nd != null and is_instance_valid(_nd):
						var _ap: Vector3 = (_nd as Node3D).global_position
						if Vector2(_ap.x - _pp2.x, _ap.z - _pp2.z).length() <= 50.0:
							_nan += 1
			print("LIFE_NEAR r=50m civilians=", _nc, " cars=", _ncar, " animals=", _nan, " ref=player ", _pp2.snapped(Vector3(0.1, 0.1, 0.1)), " totals civ=", (_lw.civ as Array).size() if "civ" in _lw else -1)
		else:
			print("LIFE_NEAR no_lw (الطبقة مش مبنية — فلاج --lw)")
		# ٢٩-١٢: محاولة تانية فشلت — اللعبة نفسها بتحط اللاعب على نقطة التوليد (٢٩٨, ٤٫٥, -١٠٦)
		# بعد ما نزّلناه، فالنقل كان بيتلغي. الحل: النقل يبقى آخر حاجة قبل الكادر بالظبط،
		# وبعد كام فريم بس (الكاميرا بتلحق بمعامل 1.0 عند فريم ١ ثانية ⇒ مش محتاجة ثواني).
		# ٢٩-١٢ (main ٩:٣٣): فريم واحد بدل تلاتة — التلاتة كانوا بيوصلوا ٣ ثواني زيادة والرن بيتقتل قبل اللقطة.
		await get_tree().process_frame
		print("TOWNSHOT before_shot ms=", Time.get_ticks_msec(), " pos=", player.global_position, " air=", player.air)
	var img := get_viewport().get_texture().get_image()
	var _out := "/workspace/shots/town.png" if _town else "/workspace/shots/day.png"
	img.save_png(_out)
	print("DAYSHOT saved path=", _out, " w=", img.get_width(), " h=", img.get_height())
	get_tree().quit()


func _groundid() -> void:
	# شرط التشغيل: --groundid بس. مفيش أي أثر على اللعب العادي.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	while player != null and String(player.air) != "ground" and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	if player == null:
		print("GROUNDID no_player")
		get_tree().quit()
		return
	var _pp: Vector3 = player.global_position
	var _q := PhysicsRayQueryParameters3D.create(_pp + Vector3(0, 1.2, 0), _pp + Vector3(0, -3.0, 0))
	_q.exclude = [player.get_rid()]
	var _hit := get_world_3d().direct_space_state.intersect_ray(_q)
	if _hit.is_empty():
		print("GROUNDID ray=miss pos=", _pp)
	else:
		var _col := _hit["collider"] as Node
		print("GROUNDID hit_y=", snappedf(float((_hit["position"] as Vector3).y), 0.01), " collider=", _col.name,
			" path=", _col.get_path(), " parent=", _col.get_parent().name)
		for _ch in _col.get_children():
			if _ch is MeshInstance3D:
				var _mc := _ch as MeshInstance3D
				var _oc = _mc.material_override
				var _line := "GROUNDID colmesh=" + String(_mc.name) + " override=" + str(_oc)
				if _oc is StandardMaterial3D:
					var _sm2 := _oc as StandardMaterial3D
					_line += " albedo=" + str(_sm2.albedo_color) + " tex=" + ("yes" if _sm2.albedo_texture != null else "FLAT")
				print(_line)
	for _mi in find_children("*", "MeshInstance3D", true, false):
		var _m := _mi as MeshInstance3D
		var _nm := String(_m.name)
		if _nm.contains("TownGround") or _nm.contains("Sidewalk") or _nm.contains("Ground") or _nm.contains("Street") or _nm.contains("Road"):
			var _mo = _m.material_override
			var _tex := "no_override"
			var _alb := "-"
			if _mo is StandardMaterial3D:
				_tex = "tex" if (_mo as StandardMaterial3D).albedo_texture != null else "FLAT"
				_alb = str((_mo as StandardMaterial3D).albedo_color)
			print("GROUNDID mesh=", _nm, " parent=", _m.get_parent().name, " visible=", _m.visible, " mat=", _tex, " albedo=", _alb)
	for _mm in find_children("*", "MultiMeshInstance3D", true, false):
		var _m2 := _mm as MultiMeshInstance3D
		var _mo2 = _m2.material_override
		var _t2 := "no_override"
		var _a2 := "-"
		if _mo2 is StandardMaterial3D:
			_t2 = "tex" if (_mo2 as StandardMaterial3D).albedo_texture != null else "FLAT"
			_a2 = str((_mo2 as StandardMaterial3D).albedo_color)
		var _ic := -1
		if _m2.multimesh != null:
			_ic = _m2.multimesh.instance_count
		print("GROUNDID mm=", String(_m2.name), " instances=", _ic, " mat=", _t2, " albedo=", _a2)
	print("GROUNDID perf draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		" vid_mb=", snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		" coins=", SaveSystem.coins())
	get_tree().quit()


func _envcount() -> void:
	# شرط التشغيل: --envcount بس.
	for _pass in 3:
		await get_tree().create_timer(10.0).timeout
		var _envs := find_children("*", "WorldEnvironment", true, false)
		var _live := 0
		for _e in _envs:
			var _we := _e as WorldEnvironment
			var _env = _we.environment
			# ٢٩-١٢: WorldEnvironment مش Node3D — مفيش is_visible_in_tree. بنقرا الخاصية لو موجودة.
			var _vis = _we.get("visible")
			var _vis_s := "n/a"
			if _vis != null:
				_vis_s = str(_vis)
				if bool(_vis):
					_live += 1
			else:
				_live += 1
			var _bg := -1
			var _amb := -1.0
			var _sky := -1.0
			var _exp := -1.0
			if _env != null:
				_bg = int(_env.background_mode)
				_amb = _env.ambient_light_energy
				_sky = _env.ambient_light_sky_contribution
				_exp = _env.tonemap_exposure
			print("ENVDET pass=", _pass, " node=", _we.name, " path=", _we.get_path(), " visible=", _vis_s,
				" bg=", _bg, " amb=", snappedf(_amb, 0.01), " sky_contrib=", snappedf(_sky, 0.01), " exposure=", snappedf(_exp, 0.01))
		print("ENVS count=", _envs.size(), " live=", _live, " pass=", _pass)
	get_tree().quit()


func _heights() -> void:
	# شرط التشغيل: --heights بس.
	# ٢٩-١٢ (main ٩:٢٨): الـraycast الفيزيائي بيلمس الـcolliders بس، وأرض البلدة ميش بدون تصادم.
	# الطريقة الصح: AABB لكل ميش، ونقطة (x,z) تقع جواه، وبناخد الأعلى — ومعاه **المادة والخامة**
	# لأن اللي بيتشاف على الشاشة هو مادة الميش اللي فوق.
	var _t0 := Time.get_ticks_msec()
	while player == null and Time.get_ticks_msec() - _t0 < 90000:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var _pts := [[325.0, 0.0, "center"], [405.0, 0.0, "edge"], [270.0, 0.0, "player_spot"], [325.0, 40.0, "in_town"], [600.0, 0.0, "far"]]
	for _p in _pts:
		var _x: float = float(_p[0])
		var _z: float = float(_p[1])
		var _th: float = height_at(_x, _z)
		var _best_n := "none"
		var _best_top := -1e9
		var _best_mat := "-"
		var _best_tex := "-"
		var _best_alb := "-"
		var _cands := 0
		for _mi in find_children("*", "MeshInstance3D", true, false):
			var _m := _mi as MeshInstance3D
			if _m.mesh == null or not _m.is_visible_in_tree():
				continue
			var _ab: AABB = _m.global_transform * _m.get_aabb()
			if _x < _ab.position.x or _x > _ab.position.x + _ab.size.x:
				continue
			if _z < _ab.position.z or _z > _ab.position.z + _ab.size.z:
				continue
			var _top: float = _ab.position.y + _ab.size.y
			# استثناء المباني: أي ميش أعلى من التيرين بأكتر من ٢ م مش أرض
			if _top > _th + 2.0 or _top < _th - 6.0:
				continue
			_cands += 1
			if _top <= _best_top:
				continue
			_best_top = _top
			_best_n = String(_m.name)
			var _mat = _m.material_override
			if _mat == null and _m.mesh.get_surface_count() > 0:
				_mat = _m.mesh.surface_get_material(0)
			if _mat == null:
				_best_mat = "none"
				_best_tex = "none"
				_best_alb = "-"
			elif _mat is StandardMaterial3D:
				var _sm := _mat as StandardMaterial3D
				_best_mat = "StandardMaterial3D"
				_best_tex = "tex" if _sm.albedo_texture != null else "FLAT"
				_best_alb = str(_sm.albedo_color)
			elif _mat is ShaderMaterial:
				var _shm := _mat as ShaderMaterial
				_best_mat = "ShaderMaterial:" + (String(_shm.shader.resource_path).get_file() if _shm.shader != null else "null")
				_best_tex = "shader"
				_best_alb = "-"
			else:
				_best_mat = String(_mat.get_class())
				_best_tex = "-"
				_best_alb = "-"
		print("TOPGROUND pt=", _p[2], " x=", _x, " z=", _z, " terrain_y=", snappedf(_th, 0.01),
			" cands=", _cands, " mesh=", _best_n, " top_y=", snappedf(_best_top, 0.01),
			" mat=", _best_mat, " tex=", _best_tex, " albedo=", _best_alb)
	if not OS.get_cmdline_user_args().has("--envcount"):
		get_tree().quit()


func _redrape_when_ready() -> void:
	# ٢٩-١٢: أول محاولة طلعت meshes=0 — البلوك ده بيشتغل قبل ما scenery يبني البلدة.
	# فبنستنى بوابة town_ready وبعدها نسحب الرؤوس مرة واحدة.
	var _t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - _t0 < 180000:
		if world != null and world.has_meta("town_ready"):
			await get_tree().process_frame
			_redrape_town_ground()
			return
		await get_tree().process_frame
	print("REDRAPE timeout no_town_ready")


func _redrape_town_ground() -> void:
	# بتتنفذ دايمًا (مش فلاج) — إعادة سحب أرض البلدة على التيرين النهائي.
	var _n_mesh := 0
	for _mi in find_children("*", "MeshInstance3D", true, false):
		var _m := _mi as MeshInstance3D
		if not String(_m.name).contains("TownGround") or _m.mesh == null:
			continue
		var _arr := _m.mesh.surface_get_arrays(0)
		if _arr.is_empty() or _arr[Mesh.ARRAY_VERTEX] == null:
			continue
		var _vs: PackedVector3Array = _arr[Mesh.ARRAY_VERTEX]
		var _dmin := 1e9
		var _dmax := -1e9
		var _dsum := 0.0
		var _n := _vs.size()
		for _i in _n:
			var _v: Vector3 = _vs[_i]
			var _want: float = height_at(_v.x, _v.z) + 0.012
			var _d: float = _want - _v.y
			_dmin = minf(_dmin, _d)
			_dmax = maxf(_dmax, _d)
			_dsum += _d
			_vs[_i] = Vector3(_v.x, _want, _v.z)
		# ٢٩-١٢ (main ٩:٤٥): المادة كانت متسجلة على سطح الميش (surface_set_material) مش override.
		# إعادة بناء الميش من غير نقلها بتخلّيه أبيض افتراضي — بننقلها، وبنطبع اسمها وخامتها.
		var _smat = _m.mesh.surface_get_material(0)
		var _sdesc := "null"
		if _smat != null:
			_sdesc = String(_smat.get_class()) + ":" + String(_smat.resource_name)
			if _smat is StandardMaterial3D:
				_sdesc += " tex=" + ("yes" if (_smat as StandardMaterial3D).albedo_texture != null else "FLAT") + " albedo=" + str((_smat as StandardMaterial3D).albedo_color)
		var _new := ArrayMesh.new()
		_arr[Mesh.ARRAY_VERTEX] = _vs
		_new.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arr)
		if _smat != null:
			_new.surface_set_material(0, _smat)
		var _keep = _m.material_override
		_m.mesh = _new
		if _keep != null:
			_m.material_override = _keep
		print("REDRAPE_SURF mesh=", String(_m.name), " surf_mat=", _sdesc, " override=", ("null" if _keep == null else String(_keep.get_class())))
		_n_mesh += 1
		print("REDRAPE mesh=", String(_m.name), " verts=", _n, " delta_min_m=", snappedf(_dmin, 0.01),
			" delta_max_m=", snappedf(_dmax, 0.01), " delta_mean_m=", snappedf(_dsum / maxf(1.0, float(_n)), 0.01))
	print("REDRAPE meshes=", _n_mesh)


func _nodecount() -> void:
	# شرط التشغيل: --nodecount بس.
	# ٢٩-١٠: أول محاولة طلعت total=73 — البلوك بيشتغل قبل ما العالم يتبني. بنستنى town_ready.
	var _tw := Time.get_ticks_msec()
	while Time.get_ticks_msec() - _tw < 120000:
		if world != null and world.has_meta("town_ready"):
			break
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	# ٢٩-١٠: ٤ لحظات — العدّ بيتكرر كل ٥ ث لحد ٤٠ ث بعد town_ready، عشان يبان اللي بيقفز فين.
	for _sample in 8:
		_do_nodecount(_sample)
		await get_tree().create_timer(5.0).timeout
	if not OS.get_cmdline_user_args().has("--envcount") and not OS.get_cmdline_user_args().has("--dayshot"):
		get_tree().quit()


func _do_nodecount(_sample: int) -> void:
	var _counts := {}
	var _total := 0
	var _stack: Array = [get_tree().root]
	while not _stack.is_empty():
		var _n: Node = _stack.pop_back()
		_total += 1
		var _c := _n.get_class()
		_counts[_c] = int(_counts.get(_c, 0)) + 1
		for _ch in _n.get_children():
			_stack.append(_ch)
	var _keys := _counts.keys()
	_keys.sort_custom(func(a, b): return int(_counts[a]) > int(_counts[b]))
	var _scene := "miniworld" if OS.get_cmdline_user_args().has("--miniworld") else "full"
	print("NODES sample=", _sample, " t_ms=", Time.get_ticks_msec(), " scene=", _scene, " total=", _total,
		" shapes=", int(_counts.get("CollisionShape3D", 0)), " static=", int(_counts.get("StaticBody3D", 0)),
		" mesh=", int(_counts.get("MeshInstance3D", 0)), " mm=", int(_counts.get("MultiMeshInstance3D", 0)),
		" rss_mb=", snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1))


# شرط التشغيل: --rsspost بس. بيطبع الرام بعد كل مرحلة ما بعد بناء العالم.
func _coll_report() -> void:
	var nodes := 0
	var uniq := {}
	var by_class := {}
	for c in get_tree().root.find_children("*", "CollisionShape3D", true, false):
		var cs := c as CollisionShape3D
		if cs == null:
			continue
		nodes += 1
		if cs.shape != null:
			uniq[cs.shape.get_instance_id()] = true
			var k := cs.shape.get_class()
			by_class[k] = int(by_class.get(k, 0)) + 1
	var classes := {}
	for c2 in get_tree().root.find_children("*", "", true, false):
		var k2: String = (c2 as Node).get_class()
		classes[k2] = int(classes.get(k2, 0)) + 1
	var top: Array = classes.keys()
	top.sort_custom(func(a, b): return int(classes[a]) > int(classes[b]))
	var tops := []
	for i in mini(6, top.size()):
		tops.append("%s=%d" % [top[i], int(classes[top[i]])])
	print("NODE_CENSUS total=", get_tree().get_node_count(), " top=", tops,
		" rss_mb=", _proc_kb("VmRSS"), " peak_mb=", _proc_kb("VmHWM"))
	# الموارد: مش/هيكل/أنيميشن — فريد مقابل كلي (نفس فكرة COLL_SHAPES).
	var mesh_u := {}
	var mesh_n := 0
	var skel_u := {}
	var skel_n := 0
	var anim_u := {}
	var anim_n := 0
	var chars := 0
	for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi != null and mi.mesh != null:
			mesh_n += 1
			mesh_u[mi.mesh.get_instance_id()] = true
	for mm in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
		var mi2 := mm as MultiMeshInstance3D
		if mi2 != null and mi2.multimesh != null and mi2.multimesh.mesh != null:
			mesh_n += 1
			mesh_u[mi2.multimesh.mesh.get_instance_id()] = true
	for sk in get_tree().root.find_children("*", "Skeleton3D", true, false):
		skel_n += 1
		skel_u[(sk as Skeleton3D).get_instance_id()] = true
	for ap in get_tree().root.find_children("*", "AnimationPlayer", true, false):
		var a := ap as AnimationPlayer
		if a == null:
			continue
		for lib_name in a.get_animation_library_list():
			var lib := a.get_animation_library(lib_name)
			if lib == null:
				continue
			for an in lib.get_animation_list():
				var res := lib.get_animation(an)
				anim_n += 1
				if res != null:
					anim_u[res.get_instance_id()] = true
	for ch in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		chars += 1
	print("RES_UNIQUE mesh_total=", mesh_n, " mesh_unique=", mesh_u.size(),
		" skeleton_total=", skel_n, " skeleton_unique=", skel_u.size(),
		" anim_total=", anim_n, " anim_unique=", anim_u.size(),
		" character_bodies=", chars, " rss_mb=", _proc_kb("VmRSS"))
	print("COLL_SHAPES nodes=", nodes, " unique_resources=", uniq.size(), " by_class=", by_class,
		" rss_mb=", _proc_kb("VmRSS"), " peak_mb=", _proc_kb("VmHWM"),
		" at=", Time.get_ticks_msec())


func _apply_mem_toggles() -> void:
	var a := OS.get_cmdline_user_args()
	var vp := get_viewport()
	if vp != null and a.has("--lownomsaa"):
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.msaa_2d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		print("MEM_TOGGLE msaa=off rss_mb=", _proc_kb("VmRSS"))
	if a.has("--shadow2s"):
		# أطلس أصغر + ٢ splits بدل ٤ — إعداد يتشحن، مش تنازل للقطة.
		ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/size", 2048)
		ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/size.mobile", 2048)
		var ns := 0
		for l2 in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			var dl := l2 as DirectionalLight3D
			dl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			ns += 1
		print("MEM_TOGGLE shadow=2splits_atlas2048 lights=", ns, " rss_mb=", _proc_kb("VmRSS"))
	if a.has("--lownoshadow"):
		var n := 0
		for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			(l as DirectionalLight3D).shadow_enabled = false
			n += 1
		print("MEM_TOGGLE shadow=off lights=", n, " rss_mb=", _proc_kb("VmRSS"))
	if a.has("--lownopost"):
		var m := 0
		for e in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			var we := e as WorldEnvironment
			if we == null or we.environment == null:
				continue
			we.environment.ssao_enabled = false
			we.environment.glow_enabled = false
			we.environment.ssil_enabled = false if "ssil_enabled" in we.environment else we.environment.ssil_enabled
			we.environment.sdfgi_enabled = false
			m += 1
		print("MEM_TOGGLE post=off envs=", m, " rss_mb=", _proc_kb("VmRSS"))


func _proc_kb(key: String) -> int:
	# ٢٩-١٢: الرام من /proc مباشرة — world.rss_mb() مش موجودة على نود World.
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1
	# ٢٩-١٢: /proc بيقول طول 0 فـget_as_text بيرجع فاضي — بنقرا سطر سطر بس بعدّاد محدود
	# (مفيش حلقة eof مفتوحة زي اللي جمّدت أندرويد ٤٣ ث).
	for _i in 64:
		if f.eof_reached():
			break
		var line := f.get_line()
		if line.begins_with(key + ":"):
			f.close()
			return int(line.replace(key + ":", "").replace("kB", "").strip_edges()) / 1024
	f.close()
	return -1


func _rssp(tag: String) -> void:
	if OS.get_cmdline_user_args().has("--rsspost"):
		print("RSS_POST ", tag, " rss_mb=", _proc_kb("VmRSS"), " peak_mb=", _proc_kb("VmHWM"), " at=", Time.get_ticks_msec())


func _xpneed_check() -> void:
	# ٢٩-١٢ (main ١١:٢٤): نفس الرقم من تلات مسارات مختلفة، جوه نفس العملية.
	var m1 := xp_need(1)
	var lu = load("res://scripts/lobby_ui.gd").new()
	var lu1: int = lu.xp_need_now(1)
	lu.free()
	var ld = load("res://scripts/lobby_design.gd").new()
	var ld1: int = ld._xp_need(1)
	ld.free()
	print("XPNEED match_L1=", m1, " lobby_ui_L1=", lu1, " lobby_design_L1=", ld1,
		" source=", XPRules.source(), " max_level=", season_max_level(),
		" ok=", (m1 == lu1 and m1 == ld1))


func _raycheck() -> void:
	# شرط التشغيل: --raycheck بس.
	var _tw := Time.get_ticks_msec()
	while Time.get_ticks_msec() - _tw < 120000:
		if world != null and world.has_meta("town_ready"):
			break
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var _tag := "BEFORE" if OS.get_cmdline_user_args().has("--raytag-before") else "AFTER"
	var _st := get_world_3d().direct_space_state
	var _n := 0
	# ١٠٠ نقطة على شبكة ١٠×١٠ حوالين البلدة (مركزها 325,0) بخطوة ٤٥ م
	for _i in 10:
		for _j in 10:
			var _x: float = 325.0 + (float(_i) - 5.0) * 45.0
			var _z: float = 0.0 + (float(_j) - 5.0) * 45.0
			var _y: float = height_at(_x, _z) + 60.0
			var _q := PhysicsRayQueryParameters3D.create(Vector3(_x, _y, _z), Vector3(_x, _y - 120.0, _z))
			var _h := _st.intersect_ray(_q)
			var _bn := "miss"
			var _d := -1.0
			if not _h.is_empty():
				_bn = String((_h["collider"] as Node).name)
				_d = snappedf(_y - float((_h["position"] as Vector3).y), 0.01)
			print("RAY ", _tag, " k=D", _n, " x=", snappedf(_x, 0.1), " z=", snappedf(_z, 0.1), " body=", _bn, " d=", _d)
			_n += 1
			# شعاع أفقي من نفس النقطة على ارتفاع الأرض +١٫٢ م
			var _q2 := PhysicsRayQueryParameters3D.create(Vector3(_x, height_at(_x, _z) + 1.2, _z), Vector3(_x + 30.0, height_at(_x, _z) + 1.2, _z))
			var _h2 := _st.intersect_ray(_q2)
			var _bn2 := "miss"
			var _d2 := -1.0
			if not _h2.is_empty():
				_bn2 = String((_h2["collider"] as Node).name)
				_d2 = snappedf(Vector3(_x, height_at(_x, _z) + 1.2, _z).distance_to(_h2["position"] as Vector3), 0.01)
			print("RAY ", _tag, " k=H", _n, " x=", snappedf(_x, 0.1), " z=", snappedf(_z, 0.1), " body=", _bn2, " d=", _d2)
	get_tree().quit()


func _make_terrain():
	var step = 4.0
	var cells = int(HALF * 2.0 / step)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in cells + 1:
		for ix in cells + 1:
			var x = -HALF + ix * step
			var z = -HALF + iz * step
			st.set_uv(Vector2(x, z) * 0.1)
			st.add_vertex(Vector3(x, height_at(x, z), z))
	for iz in cells:
		for ix in cells:
			var a = iz * (cells + 1) + ix
			var b = a + cells + 1
			for index in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(index)
	st.generate_normals()
	st.generate_tangents()
	var mesh = st.commit()
	var body = StaticBody3D.new()
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	var _tm = _terrain_material()
	mi.material_override = _tm if _tm != null else mats["ground"]
	body.add_child(mi)
	var cs = CollisionShape3D.new()
	var tri = mesh.create_trimesh_shape()
	tri.backface_collision = true
	cs.shape = tri
	body.add_child(cs)
	add_child(body)


func _solid_box(at: Vector3, dims: Vector3, mat):
	var body = StaticBody3D.new()
	body.position = at
	var mesh = BoxMesh.new()
	mesh.size = dims
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	body.add_child(mi)
	var shape = BoxShape3D.new()
	shape.size = dims
	var cs = CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


func _make_house(spot: Vector3):
	var w = 9.0
	var d = 8.0
	var h = 3.2
	var t = 0.3
	var base = spot + Vector3(0, h / 2.0, 0)
	var wall = mats["wall"]
	_solid_box(base + Vector3(0, 0, -d / 2.0), Vector3(w, h, t), wall)
	_solid_box(base + Vector3(-w / 2.0, 0, 0), Vector3(t, h, d), wall)
	_solid_box(base + Vector3(w / 2.0, 0, 0), Vector3(t, h, d), wall)
	_solid_box(base + Vector3(-2.9, 0, d / 2.0), Vector3(3.2, h, t), wall)
	_solid_box(base + Vector3(2.9, 0, d / 2.0), Vector3(3.2, h, t), wall)
	_solid_box(base + Vector3(0, 1.25, d / 2.0), Vector3(2.6, 0.7, t), wall)
	_solid_box(spot + Vector3(0, h + 0.15, 0), Vector3(w + 0.8, 0.3, d + 0.8), mats["roof"])
	_solid_box(spot + Vector3(-1.8, 0.5, -1.5), Vector3(1.8, 1.0, 0.8), mats["bark"])


# شبكة بيوت: البحث كان بيلف على كل بيوت الخريطة لكل نقطة عشب
const HOUSE_CELL := 16.0
var _house_grid := {}
var _house_grid_y := {}


func _build_house_grid():
	_house_grid.clear()
	for s in house_spots:
		var key := Vector2i(int(floor(s.x / HOUSE_CELL)), int(floor(s.z / HOUSE_CELL)))
		if not _house_grid.has(key):
			_house_grid[key] = []
		_house_grid[key].append(Vector2(s.x, s.z))
		_house_grid_y[Vector2(s.x, s.z)] = s.y


func _near_house(p: Vector3, gap: float) -> bool:
	if _house_grid.is_empty():
		for s in house_spots:
			if Vector2(p.x, p.z).distance_to(Vector2(s.x, s.z)) < gap:
				return true
		return false
	var cx := int(floor(p.x / HOUSE_CELL))
	var cz := int(floor(p.z / HOUSE_CELL))
	var span := int(ceil(gap / HOUSE_CELL))
	for dz in range(-span, span + 1):
		for dx in range(-span, span + 1):
			var bucket = _house_grid.get(Vector2i(cx + dx, cz + dz))
			if bucket == null:
				continue
			for hp in bucket:
				if Vector2(p.x, p.z).distance_to(hp) < gap:
					return true
	return false


func _make_trees():
	var trunk = CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.3
	trunk.height = 4.0
	var crowns = []
	for i in 3:
		var cone = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 2.2 - i * 0.5
		cone.height = 2.4
		cone.radial_segments = 10
		crowns.append(cone)
	var shape = CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = 4.0
	for n in 420:
		var p = random_ground_point(Vector2.ZERO, HALF * 1.35)
		if _near_house(p, 11.0):
			continue
		var tree = StaticBody3D.new()
		tree.position = p
		tree.rotation.y = randf() * TAU
		tree.scale = Vector3.ONE * randf_range(0.8, 1.35)
		var mi = MeshInstance3D.new()
		mi.mesh = trunk
		mi.material_override = mats["bark"]
		mi.position.y = 2.0
		tree.add_child(mi)
		for i in 3:
			var leaf = MeshInstance3D.new()
			leaf.mesh = crowns[i]
			leaf.material_override = mats["leaf"]
			leaf.position.y = 3.4 + i * 1.1
			tree.add_child(leaf)
		var cs = CollisionShape3D.new()
		cs.shape = shape
		cs.position.y = 2.0
		tree.add_child(cs)
		add_child(tree)


func _make_rocks():
	var mesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var shape = mesh.create_convex_shape()
	for n in 110:
		var p = random_ground_point(Vector2.ZERO, HALF * 1.3)
		if _near_house(p, 10.0):
			continue
		var s = randf_range(0.7, 2.0)
		var body = StaticBody3D.new()
		body.position = p
		body.rotation = Vector3(randf() * 0.4, randf() * TAU, randf() * 0.4)
		var mi = MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mats["rock"]
		mi.scale = Vector3(s, s * 0.7, s * 0.85)
		body.add_child(mi)
		var cs = CollisionShape3D.new()
		var points = shape.points
		for i in points.size():
			points[i] = points[i] * mi.scale
		var hull = ConvexPolygonShape3D.new()
		hull.points = points
		cs.shape = hull
		body.add_child(cs)
		add_child(body)


func _make_grass():
	var blade = PrismMesh.new()
	blade.size = Vector3(0.09, 0.45, 0.01)
	var gm = StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.47, 0.18)
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	blade.material = gm
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blade
	mm.instance_count = 6000 if OS.has_feature("mobile") else 30000
	for i in mm.instance_count:
		var p = random_ground_point(Vector2.ZERO, HALF * 1.3)
		var b = Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.6, 1.4))
		if _near_house(p, 7.0):
			b = b.scaled(Vector3.ZERO)
		mm.set_instance_transform(i, Transform3D(b, p + Vector3(0, 0.18, 0)))
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# ---------- الطيارة ----------
# كانت ٣ صناديق. دي طيارة نقل من بدائيات: جسم أسطواني مخروطي، جناح كاسح،
# ذيل، محركين بمروحة، وكابينة بزجاج غامق. أبعاد حقيقية: ١٤م طول · ١٨م باع.
# 23-12 (main ١:٣٦): موديل طيارة حقيقي CC0 بدل البديل الهندسي.
# tevy كان مطلوب (LODs) بس ملفه بـEXT_meshopt_compression وGodot 4.4 مش بيفكّه
# (import بيرجع valid=false). Mint «Military Cargo Plane» CC0 ١٩٬١٦٨ مثلث بلا إضافات ⇒ بيستورد.
const PLANE_MODEL := "res://assets/library/plane/military-transport-godot.glb"
const PLANE_TARGET_LEN := 18.0

func _make_plane_model() -> bool:
	if not ResourceLoader.exists(PLANE_MODEL):
		print("PLANE_MODEL missing")
		return false
	var ps = load(PLANE_MODEL)
	if ps == null:
		# 23-12: الملف موجود على الديسك بس سجل الاستيراد في المشروع مش شايفه
		# (محتاج `godot --import` كامل، وده بيعدي ١١٠ ثانية في الساندبوكس).
		print("PLANE_MODEL load_failed exists=", ResourceLoader.exists(PLANE_MODEL))
		return false
	var inst = ps.instantiate()
	var holder = Node3D.new()
	holder.add_child(inst)
	plane.add_child(holder)
	# قياس الطول الحقيقي من الـAABB وبعدها نسبّعه على ١٨ م
	var bb := AABB()
	var first := true
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var a: AABB = (mi as Node3D).transform * mi.mesh.get_aabb()
		bb = a if first else bb.merge(a)
		first = false
	var long_axis := maxf(bb.size.x, bb.size.z)
	# لو الطول على Z، نلف ٩٠° عشان يبقى على X زي حركة الطيارة
	if bb.size.z > bb.size.x:
		holder.rotation_degrees.y = 90.0
	var sc: float = PLANE_TARGET_LEN / maxf(long_axis, 0.01)
	holder.scale = Vector3(sc, sc, sc)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	print("PLANE_MODEL aabb=", bb.size, " scale=", snappedf(sc, 0.001), " len_m=", snappedf(long_axis * sc, 0.1))
	return true


func _make_plane_body():
	if _make_plane_model():
		return
	var body = mats.get("metal", _material(Color(0.62, 0.65, 0.67), 0.42, 0.05, 0.6))
	var dark = _material(Color(0.16, 0.18, 0.20), 0.35, 0.0, 0.0)
	var glass = _material(Color(0.10, 0.14, 0.18), 0.12, 0.0, 0.0)

	# الجسم: أسطوانة على المحور Z + مقدمة مخروطية + ذيل مخروطي
	var fus = CylinderMesh.new()
	fus.top_radius = 1.25
	fus.bottom_radius = 1.25
	fus.height = 12.0
	fus.radial_segments = 16
	fus.rings = 1
	var fmi = MeshInstance3D.new()
	fmi.mesh = fus
	fmi.material_override = body
	fmi.rotation_degrees = Vector3(90, 0, 0)
	plane.add_child(fmi)

	var nose = CylinderMesh.new()
	nose.top_radius = 0.12
	nose.bottom_radius = 1.25
	nose.height = 3.2
	nose.radial_segments = 16
	var nmi = MeshInstance3D.new()
	nmi.mesh = nose
	nmi.material_override = body
	nmi.rotation_degrees = Vector3(-90, 0, 0)
	nmi.position = Vector3(0, 0, -7.6)
	plane.add_child(nmi)

	var tailcone = CylinderMesh.new()
	tailcone.top_radius = 1.25
	tailcone.bottom_radius = 0.30
	tailcone.height = 3.0
	tailcone.radial_segments = 16
	var tmi = MeshInstance3D.new()
	tmi.mesh = tailcone
	tmi.material_override = body
	tmi.rotation_degrees = Vector3(90, 0, 0)
	tmi.position = Vector3(0, 0.25, 7.5)
	plane.add_child(tmi)

	# الجناح: كاسح للخلف ٨° وميل بسيط
	var wing = BoxMesh.new()
	wing.size = Vector3(18.0, 0.30, 3.0)
	var wmi = MeshInstance3D.new()
	wmi.mesh = wing
	wmi.material_override = body
	wmi.position = Vector3(0, -0.35, 0.8)
	wmi.rotation_degrees = Vector3(0, 8.0, 0)
	plane.add_child(wmi)
	# طرف الجناح مدبب
	for side in [-1.0, 1.0]:
		var tip = CylinderMesh.new()
		tip.top_radius = 0.15
		tip.bottom_radius = 1.5
		tip.height = 2.6
		tip.radial_segments = 8
		var tpmi = MeshInstance3D.new()
		tpmi.mesh = tip
		tpmi.material_override = body
		tpmi.position = Vector3(9.0 * side, -0.35, 0.8)
		tpmi.rotation_degrees = Vector3(0, 0, 90)
		tpmi.scale = Vector3(0.22, 1.0, 1.0)
		plane.add_child(tpmi)

	# الذيل: دفة رأسية + موازنات أفقية
	var fin = BoxMesh.new()
	fin.size = Vector3(0.26, 3.2, 2.2)
	var finmi = MeshInstance3D.new()
	finmi.mesh = fin
	finmi.material_override = body
	finmi.position = Vector3(0, 2.0, 8.2)
	plane.add_child(finmi)
	var hstab = BoxMesh.new()
	hstab.size = Vector3(6.4, 0.22, 1.6)
	var hsmi = MeshInstance3D.new()
	hsmi.mesh = hstab
	hsmi.material_override = body
	hsmi.position = Vector3(0, 0.35, 8.4)
	plane.add_child(hsmi)

	# محركين تحت الجناح + مروحة
	for side in [-1.0, 1.0]:
		var eng = CylinderMesh.new()
		eng.top_radius = 0.55
		eng.bottom_radius = 0.65
		eng.height = 2.6
		eng.radial_segments = 12
		var emi = MeshInstance3D.new()
		emi.mesh = eng
		emi.material_override = body
		emi.rotation_degrees = Vector3(90, 0, 0)
		emi.position = Vector3(4.2 * side, -0.95, 0.4)
		plane.add_child(emi)
		var prop = CylinderMesh.new()
		prop.top_radius = 1.15
		prop.bottom_radius = 1.15
		prop.height = 0.08
		prop.radial_segments = 16
		var pmi = MeshInstance3D.new()
		pmi.mesh = prop
		pmi.material_override = dark
		pmi.rotation_degrees = Vector3(90, 0, 0)
		pmi.position = Vector3(4.2 * side, -0.95, -1.0)
		plane.add_child(pmi)

	# كابينة الزجاج
	var cab = BoxMesh.new()
	cab.size = Vector3(1.5, 0.55, 1.6)
	var cmi = MeshInstance3D.new()
	cmi.mesh = cab
	cmi.material_override = glass
	cmi.position = Vector3(0, 0.95, -5.4)
	plane.add_child(cmi)


# ---------- اللاعبين واللوت ----------

# ٣٠-١٢ (main): الأرض بتتضبط على المادة اللي بترسم فعلًا، بعد ما العالم اتبنى.
# السبب المقيس: `TUNE_GROUND skipped=no_world` — بلوك _make_materials بيشتغل قبل
# `world = World.new()` (main.gd:2472)، فـtune_ground عمرها ما وصلت للميش.
func _retune_ground_live() -> void:
	# ٣٠-١٢ (main): رقم الفريم اللي الريتيون حصل فيه — بيتقارن بـFRAME_AT عشان يبان
	# من اللوج إن كادر الأرض اتقص بعده، مش قبله.
	print("TUNE_RETUNE at_frame=", Engine.get_frames_drawn(),
		" air=", (String(player.air) if player != null else "no_player"))
	var _live: ShaderMaterial = null
	var _src := "none"
	for _n in get_tree().get_nodes_in_group("terrain_chunk"):
		var _mi := _n as MeshInstance3D
		if _mi == null:
			continue
		if _mi.material_override is ShaderMaterial:
			_live = _mi.material_override
			_src = "override"
		elif _mi.mesh != null and _mi.mesh.get_surface_count() > 0 and _mi.get_active_material(0) is ShaderMaterial:
			_live = _mi.get_active_material(0)
			_src = "surface"
		if _live != null:
			break
	if _live == null:
		print("TUNE_GROUND live=missing group=terrain_chunk")
		return
	print("TERRAIN_LIVE phase=before mat_id=", _live.get_instance_id(), " mat_source=", _src,
		" tint_sand=", _live.get_shader_parameter("tint_sand"),
		" macro_amount=", _live.get_shader_parameter("macro_amount"),
		" macro_blend=", _live.get_shader_parameter("macro_blend"),
		" sand_gain=", _live.get_shader_parameter("sand_gain"),
		" detail_amount=", _live.get_shader_parameter("detail_amount"),
		" macro_alb=", ("ok" if _live.get_shader_parameter("macro_alb") != null else "null"))
	var _sc2 = null
	if world != null:
		_sc2 = world.get("_scenery")
	if _sc2 == null:
		print("TUNE_GROUND skipped=no_scenery_live")
	else:
		_sc2.tune_ground(_live)
	print("TERRAIN_LIVE phase=after mat_id=", _live.get_instance_id(), " mat_source=", _src,
		" tint_sand=", _live.get_shader_parameter("tint_sand"),
		" macro_amount=", _live.get_shader_parameter("macro_amount"),
		" macro_blend=", _live.get_shader_parameter("macro_blend"),
		" sand_gain=", _live.get_shader_parameter("sand_gain"),
		" detail_amount=", _live.get_shader_parameter("detail_amount"),
		" macro_alb=", ("ok" if _live.get_shader_parameter("macro_alb") != null else "null"))


# ── إسناد الفريق من data/zone_modes (teams) — FFA لما teams <= 1 ──────────────
func _assign_teams() -> void:
	teams_active = false
	_team_n = 1
	if director != null and director.is_ready():
		var t: int = director.team_count()
		if t >= 2 and t <= 50:
			_team_n = t
	# ٣٠-١٢: `teams` في الملف = عدد الفرق في ماتش ١٠٠ لاعب (duo 50 · squad 25)،
	# مش حجم الفريق في ماتش ٣٠. فحجم الفريق بيتحدد من نمط اللعب نفسه.
	var _size := 1
	var _mid := String(director.mode_id()) if director != null else ""
	match _mid:
		"duo": _size = 2
		"squad": _size = 4
		"arena": _size = 2
		_: _size = 1
	if _size <= 1:
		teams_active = false
		for i in fighters.size():
			if fighters[i] != null:
				fighters[i].team = i
		print("TEAM assign=ffa team_size=1 fighters=", fighters.size(), " mode=", _mid, " teams_field=", (director.team_count() if director != null else 0))
		return
	_team_n = int(ceil(float(fighters.size()) / float(_size)))
	teams_active = true
	for i in fighters.size():
		if fighters[i] != null:
			fighters[i].team = i / _size
	var mine := -1
	if player != null:
		mine = int(player.team)
	var mem: Array = []
	for f in fighters:
		if f != null and int(f.team) == mine:
			mem.append(String(f.name))
	print("TEAM assign=teams teams=", _team_n, " team_size=", _size, " fighters=", fighters.size(), " mode=", _mid)
	print("SQUAD team=", mine, " members=", mem.size(), " names=", mem.slice(0, 8))


# ── عربية واحدة على الخريطة، بتتسوق ───────────────────────────────────────────
func _spawn_car() -> void:
	if car != null and is_instance_valid(car):
		return
	_car_mod = load("res://scripts/vehicle_rig.gd")
	var gp: Vector3 = random_ground_point(Vector2.ZERO, HALF * 0.25)
	var gy: float = height_at(gp.x, gp.z)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 0.45, 2.2)
	body.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.52, 0.47, 0.38)
	body.material_override = mat
	car = _car_mod.build(body, null, 1.0)
	car.position = Vector3(gp.x, gy + 0.6, gp.z)
	add_child(car)
	_car_start = car.global_position
	var wheels := 0
	for c in car.get_children():
		if c is VehicleWheel3D:
			wheels += 1
	print("VEHICLE_GAME spawned=1 wheels=", wheels, " pos=", snappedf(car.position.x, 0.1), ",",
		snappedf(car.position.y, 0.1), ",", snappedf(car.position.z, 0.1), " ground_y=", snappedf(gy, 0.1))


func _car_tick(delta: float) -> void:
	if car == null or not is_instance_valid(car) or player == null or not is_instance_valid(player):
		return
	if player.dead:
		return
	var d: float = player.global_position.distance_to(car.global_position)
	if not _car_in:
		if d <= 3.5 and Input.is_action_just_pressed("jump"):
			_car_in = true
			print("VEHICLE_BOARD dist_m=", snappedf(d, 0.01))
		return
	var steer: float = Input.get_axis("move_left", "move_right")
	var thr: float = Input.get_axis("move_back", "move_forward")
	_car_mod.drive(car, steer, thr, false)
	# اللاعب راكب: بيمشي مع العربية بدل ما يتحرك لوحده.
	player.global_position = car.global_position + Vector3(0.0, 1.35, 0.0)
	player.velocity = car.linear_velocity
	_car_t += delta
	if _car_t >= 5.0:
		_car_t = 0.0
		var spd: float = car.linear_velocity.length()
		_car_best = maxf(_car_best, spd)
		var contacts := 0
		for c in car.get_children():
			if c is VehicleWheel3D and (c as VehicleWheel3D).is_in_contact():
				contacts += 1
		print("VEHICLE_DRIVE speed_mps=", snappedf(spd, 0.01), " kmh=", snappedf(spd * 3.6, 0.1),
			" best_mps=", snappedf(_car_best, 0.01), " travelled_m=", snappedf(car.global_position.distance_to(_car_start), 0.1),
			" contacts=", contacts)


# ── فيزياء بالمسافة: VisibleOnScreenEnabler3D + نوم الأجسام المدمج ────────────
func _apply_physics_lod() -> void:
	var bodies: Array = []
	_collect_rigid(self, bodies)
	for b in bodies:
		if not (b is RigidBody3D):
			continue
		var en := VisibleOnScreenEnabler3D.new()
		en.name = "LODEnabler"
		en.enable_node_path = NodePath("..")
		en.enable_mode = VisibleOnScreenEnabler3D.ENABLE_MODE_ALWAYS
		b.add_child(en)
		_lod_enablers += 1
	_lod_bodies = bodies.size()
	print("PHYS_LOD bodies=", _lod_bodies, " enablers=", _lod_enablers,
		" disabled_now=", _lod_disabled(), " sleep_linear=", ProjectSettings.get_setting("physics/3d/sleep_threshold_linear", -1.0),
		" sleep_angular=", ProjectSettings.get_setting("physics/3d/sleep_threshold_angular", -1.0),
		" time_before_sleep=", ProjectSettings.get_setting("physics/3d/time_before_sleep", -1.0))


func _lod_disabled() -> int:
	var n := 0
	var bodies: Array = []
	_collect_rigid(self, bodies)
	for b in bodies:
		if b is RigidBody3D and (b as RigidBody3D).process_mode == Node.PROCESS_MODE_DISABLED:
			n += 1
	return n


func _collect_rigid(n: Node, out: Array) -> void:
	if n is RigidBody3D:
		out.append(n)
	for c in n.get_children():
		_collect_rigid(c, out)


func _spawn_fighters():
	# 24-12: _process كان بيتقفل في مسار المنيو (set_process(false)) وما بيترجعش —
	# فعدّاد الأنيميشن والتايمرات ما كانوش بيشتغلوا في الماتش.
	set_process(true)
	# 27-12: في وضع online البوتات مش بتتحرك محليًا — السيرفر هو اللي بيحرّك اللاعبين،
	# والجسر (net/game_bridge.gd) بيعمل الشخصيات البعيدة من الـsnapshot. الأوفلاين زي ما هو.
	if Net.mode == "online":
		bot_count = 0
	# 22-12: قرار مهند — اللاعب العسكري اللابس درع (soldier.glb: ١١٬٤٥٦ مثلث · ٤٩ عظمة · السلاح على mixamorig_RightHand).
	# Male_Casual وMakeHuman فاضلين في المشروع زي ما هما؛ الشغل عليهم متوقف لحد ما يبقى في هدوم.
	preload("res://scripts/rig.gd").force_human = true
	if Net.mode != "server":
		Sfx.enter_scene("plane")
		Sfx.music_stop()
		Sfx.announce("countdown")
	# ٣٠-١٢ (main): العالم اتبنى خلاص هنا (WORLD_BUILD بيطبع قبل PLANE exists) ⇒ ده المكان
	# الصح لضبط الأرض على المادة الحية.
	_retune_ground_live()
	plane = Node3D.new()
	# 29-12: الطيارة كانت بتقلع من بره الحاجز (±655) فاللاعب بينزل بره المربع.
	# ٣٠-١٢ (main): النزول بقى فوق البلدة. 127 + 30×8 = 367، والنزول 367-42 = 325
	# = _town_cx (scenery.gd:3167). قبل كده -(HALF-520) = -515 ⇒ النزول عند -317،
	# يعني ٦٤٢ م غرب البلدة. PLANE_MAX_SEC=8.0 (player.gd:15) وسرعة 30 م/ث (main.gd:3574) ما اتغيروش.
	var _plane_x: float = 127.0
	plane.position = Vector3(_plane_x, 165.0, randf_range(-60.0, 60.0))
	_make_plane_body()
	add_child(plane)
	# ٣٠-١٢ (main): سطر واحد مضمون بيقول أي أصل اتحمّل فعلًا — قبل كده PLANE_MODEL/PLANESIZE
	# ما ظهروش في ولا لوج، فمكانش معروف هل اللي بيترسم الـglb ولا البدن الاحتياطي.
	print("PLANE_ASSET path=", PLANE_MODEL, " exists=", ResourceLoader.exists(PLANE_MODEL), " children=", plane.get_child_count())
	for _pm in plane.find_children("*", "MeshInstance3D", true, false):
		(_pm as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 23-12: قياس طول الطيارة بالمتر مقابل اللاعب (١٫٨ م).
	var psz2 := Vector3.ZERO
	for mi2 in plane.find_children("*", "MeshInstance3D", true, false):
		var mm2 := (mi2 as MeshInstance3D).mesh
		if mm2 != null:
			var bb2: AABB = mm2.get_aabb()
			var ws2: Vector3 = bb2.size * (mi2 as Node3D).global_transform.basis.get_scale()
			psz2 = Vector3(maxf(psz2.x, ws2.x), maxf(psz2.y, ws2.y), maxf(psz2.z, ws2.z))
	print("PLANESIZE len_m=", snappedf(maxf(psz2.x, psz2.z), 0.1), " h_m=", snappedf(psz2.y, 0.1), " vs_player=", snappedf(maxf(psz2.x, psz2.z) / 1.8, 0.1), " y=", plane.position.y)

	var colors = [Color(0.45, 0.36, 0.22), Color(0.22, 0.24, 0.32), Color(0.35, 0.18, 0.15), Color(0.25, 0.25, 0.25)]
	var me = multiplayer.get_unique_id()
	var humans = Net.roster if Net.online() else [me]
	# 27-12: في وضع online قائمة اللاعبين عند طبقة net/ مش عند Net.roster —
	# من غير السطر ده الكلاينت بيعمل بوت بدل اللاعب المحلي (player بيفضل null).
	if Net.mode == "online":
		humans = [me]
	for i in max(humans.size(), bot_count + 1):
		var human = i < humans.size()
		var f = Player.new() if human and humans[i] == me else Bot.new()
		add_child(f)
		if human and humans[i] == me:
			player = f
			# تعليم أول ٦٠ ثانية — مرة واحدة على الجهاز
			var _tut = load("res://scripts/tutorial.gd").new()
			_tut.player = player
			_tut.hud = hud
			add_child(_tut)
			f.setup_player(self)
			f.yaw = -PI / 2.0
			f.pitch = -0.12
		else:
			f.position = random_ground_point(zone_center, zone_radius * 0.62) + Vector3(0, randf_range(60.0, 170.0), 0)
			# 24-12 (main ١:٥٦): البوتات على الموديل البشري المرجّح (عليه UAL) — blocky بقى خيار بـ--blockybots
			var _bidx: int = -1
			if OS.get_cmdline_user_args().has("--blockybots"):
				_bidx = (i - 1 + 18) % 18
			f.setup_bot(self, colors[i % colors.size()], _bidx)
			# شريحة round-robin — كل بوت بيحدّث في إطار مختلف
			f.ai_slot = i % maxi(1, Bot.ai_div)
			f.puppet = human or not multiplayer.is_server()
		if human:
			f.air = "plane"
			f.chute_mesh.visible = false
			f.position = plane.position + Vector3(-42.0, -2.0, 0)
			# ٢٤-١٢: راية قياس بس — تحط اللاعب على الأرض فورًا عشان نقدر نصوّر الشوارع
			# من مستوى الأرض من غير ما نستنى النزول (الفيزيك في بيئة القياس بطيء).
			if OS.get_cmdline_user_args().has("--onground"):
				# نحط اللاعب على أول نقطة شارع حقيقية عشان الكادر يبان فيه شارع.
				var gp: Vector3 = random_ground_point(Vector2.ZERO, HALF * 0.6)
				var _rf := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
				if _rf != null:
					var _j = JSON.parse_string(_rf.get_as_text())
					if _j != null and _j.has("roads"):
						var _pts: Array = _j["roads"][0]["pts"]
						var _p0: Array = _pts[int(_pts.size() / 2)]
						var _sc: float = (HALF * 2.0) / 3764.04
						gp = Vector3((float(_p0[0]) - 151.82) * _sc, 0.0, (float(_p0[1]) - 250.01) * _sc)
				f.position = Vector3(gp.x, height_at(gp.x, gp.z) + 0.6, gp.z)
				# 24-12: نقطة القياس نفسها على أسفلت — أقرب نقطة على شبكة الشوارع
				f.position = snap_to_road(f.position)
				f.air = "ground"
				# 24-12: اللاعب كان بيزحف ١٦م بعد السناب قبل التصوير ⇒ بنثبّته
				if OS.get_cmdline_user_args().has("--freeze"):
					f.velocity = Vector3.ZERO
					f.set_physics_process(false)
				print("ONGROUND at=", snappedf(f.position.x, 0.1), ",", snappedf(f.position.z, 0.1))
		f.net_pos = f.position
		f.add_ground_shadow()
		if human and humans[i] == me:
			# 23-12: التلوين المسطّح بيحوّل الموديل كله للون واحد (المعيار: تفاصيل بمواد مختلفة).
			# بنلوّن بس لو الموديل مش هيومان؛ الهيومان بيفضل بمواده.
			if not preload("res://scripts/rig.gd").force_human:
				f.apply_uniform_tint()
		fighters.append(f)
	if player != null and player.air == "ground":
		Sfx.enter_scene("gameplay")
		Sfx.field_start()
		Sfx.score("gameplay")
	if OS.get_cmdline_user_args().has("--animprobe"):
		_anim_probe()


# 24-12 (طلب main): عدّاد أنيميشن حقيقي — كل شخصية: هل عظمة فيها اتحركت خلال ٠٫٧ ثانية؟
# مش كوروتين: بياخد عيّنة في _process وبعد ٠٫٧ ث يطبع النتيجة، فلو حصل خطأ السطر الأول يبان.
var _anim_before: Array = []
var _anim_t := -1.0


# 24-12: عدّاد الأنيميشن — عيّنة فورية + تقرير حالة الـAnimationPlayer (التايمرات مش بتضرب في البيلد ده)
func _anim_probe() -> void:
	_anim_before.clear()
	var _shown := 0
	for f in fighters:
		var sk = null
		if f != null:
			sk = f.find_child("Skeleton3D", true, false)
		if sk != null and (sk as Skeleton3D).get_bone_count() > 1:
			var _p: Array = []
			var _bc: int = (sk as Skeleton3D).get_bone_count()
			for bi in [1, 3, 5, 10, 20, 30]:
				if bi < _bc:
					_p.append((sk as Skeleton3D).get_bone_global_pose(bi).origin)
			_anim_before.append([sk, _p])
			if _shown < 3:
				_shown += 1
				# الريج اسمه @Node3D@... مش "Rig" — بنلاقي الـAnimationPlayer بالنوع
				var ap = null
				var _aps = f.find_children("*", "AnimationPlayer", true, false)
				if _aps.size() > 0:
					ap = _aps[0]
					var _names: Array = []
					for a in (ap as AnimationPlayer).get_animation_list():
						_names.append(str(a))
					print("ANIMLIB idx=", _shown, " players=", _aps.size(), " clips=", _names.slice(0, 8), " total=", _names.size())
				var _an := "none"
				var _playing := "n/a"
				var _pos := -1.0
				if ap != null:
					_an = str((ap as AnimationPlayer).current_animation)
					_playing = str((ap as AnimationPlayer).is_playing())
					_pos = (ap as AnimationPlayer).current_animation_position
				print("ANIMSTATE idx=", _shown, " bones=", _bc, " anim=", _an, " playing=", _playing, " pos=", snappedf(_pos, 0.01))
		else:
			_anim_before.append([sk, null])
	print("ANIMPROBE sampled=", _anim_before.size(), " with_skeleton=", _anim_before.filter(func(e): return e[1] != null).size())
	_anim_t = 0.0



func _anim_tick(delta: float) -> void:
	if _anim_t < 0.0:
		return
	_anim_t += delta
	if _anim_t < 25.0:
		return
	_anim_t = -1.0
	var moving := 0
	var with_skel := 0
	for e in _anim_before:
		if e[0] == null or e[1] == null:
			continue
		with_skel += 1
		var _old: Array = e[1]
		var _i := 0
		for bi in [1, 3, 5, 10, 20, 30]:
			if _i >= _old.size():
				break
			var d: float = ((e[0] as Skeleton3D).get_bone_global_pose(bi).origin - (_old[_i] as Vector3)).length()
			if d > 0.001:
				moving += 1
				break
			_i += 1
	print("ANIMPROBE_25S total=", _anim_before.size(), " with_skeleton=", with_skel, " moving=", moving)


func _scatter_loot():
	# ٢٩-١٢: الغنائم كلها من جدول واحد (data/loot/loot_table.json). مفيش نوع
	# ولا وزن مكتوب في الكود. الخطة بترجع نقاط ظهور على الخريطة:
	# فرش حوالين كل مبنى + صندوق (صندوق/ذخيرة) + فرش في الخلاء.
	loot_tbl = LootTable.new()
	if not loot_tbl.load_path():
		print("LOOT_TABLE_FAIL errors=", str(loot_tbl.errors))
	var errs: Array = loot_tbl.validate(Player.WEAPONS.keys())
	var st: Dictionary = loot_tbl.stats()
	print("LOOT_TABLE path=", String(st["path"]), " items=", int(st["items"]), " containers=", int(st["containers"]),
		" pools=", str(st["pools"]), " errors=", errs.size())
	for e in errs:
		print("LOOT_TABLE_ERR ", e)
	loot_titles.clear()
	for row in loot_tbl.items:
		loot_titles[String(row.get("kind", ""))] = String(row.get("title", ""))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(loot_tbl.data.get("spawn", {}).get("seed", 20261229))
	var plan: Dictionary = loot_tbl.plan(house_spots, Callable(self, "random_ground_point"), rng)
	loot_plan_stats = plan["stats"]
	_loot_queue.clear()
	for sp in plan["spawns"]:
		var pos: Vector3 = sp["pos"]
		if String(sp["container"]) == "":
			var it0: Dictionary = sp["item"]
			if it0.is_empty():
				continue
			_loot_queue.append({"kind": String(it0["kind"]), "pos": pos, "meta": {
				"amount": it0.get("amount", null), "level": it0.get("level", null),
				"category": String(it0.get("category", "")),
				"rarity": String(it0.get("rarity", "")), "title": String(it0.get("title", ""))}})
		else:
			var cid := String(sp["container"])
			var cdef: Dictionary = loot_tbl.containers.get(cid, {})
			_loot_queue.append({"kind": String(cdef.get("kind", "chest")), "pos": pos, "meta": {
				"container": cid, "contents": sp["contents"]}})
	print("LOOT_QUEUE total=", _loot_queue.size(), " ground=", int(loot_plan_stats.get("ground_items", 0)),
		" containers=", int(loot_plan_stats.get("containers", 0)),
		" contents=", int(loot_plan_stats.get("container_contents", 0)),
		" buildings=", int(loot_plan_stats.get("buildings", 0)),
		" seed=", int(loot_plan_stats.get("seed", 0)))
	# 23-12 (#23): تدقيق الدفعة الأولى — كل نوع: الاسم + الرندر + الإضافة + الالتقاط
	if OS.get_cmdline_user_args().has("--items"):
		var batch := ["akm", "m416", "scarl", "g36c", "qbz95", "ace32", "beryl", "mutant",
			"ammo_556", "ammo_762", "ammo_9mm", "ammo_45", "ammo_12g", "ammo_300", "ammo_50",
			"ammo_40mm", "ammo_60mm", "ammo_arrow", "ammo_flare", "ammo_4570"]
		var ok := 0
		for k in batch:
			var t: String = loot_title(k)
			var has_mm := false
			for w in get_children():
				if w.get("loot_mm") != null and (w.loot_mm as Dictionary).has(k):
					has_mm = true
			var before := loot.size()
			# 23-12: العنصر قدام الكاميرا عشان يبان في اللقطة
			var cm := get_viewport().get_camera_3d()
			var fwd := -cm.global_transform.basis.z
			var spot := cm.global_position + fwd * 7.0 + fwd.cross(Vector3.UP) * (float(ok) * 0.55 - 5.0)
			spot.y = height_at(spot.x, spot.z) + 0.25
			_add_loot(k, spot)
			var added := loot.size() > before
			var pick := false
			if added:
				pick = loot_in_reach(loot[loot.size() - 1]["node"].position) != null
			if t != "" and has_mm and added and pick:
				ok += 1
			print("ITEM ", k, " title=", t, " render=", has_mm, " spawn=", added, " pickup=", pick)
		print("ITEMS_AUDIT ok=", ok, " of ", batch.size())
	# 28-12: لقطة اللوت — صندوق على الأرض في متناول اللاعب (--lootshot) وبعد الفتح (--lootopen)
	if OS.get_cmdline_user_args().has("--lootshot") or OS.get_cmdline_user_args().has("--lootopen"):
		_lootshot_arm()
	if OS.get_cmdline_user_args().has("--faceshot"):
		_faceshot_arm()
	if OS.get_cmdline_user_args().has("--flameshot"):
		_flameshot_arm()
	if OS.get_cmdline_user_args().has("--fireshot"):
		_fireshot_arm()
	if OS.get_cmdline_user_args().has("--whatshit"):
		_whatshit_arm()
	if OS.get_cmdline_user_args().has("--freezefire"):
		_freezefire_arm()
	if OS.get_cmdline_user_args().has("--whatsbig"):
		_whatsbig_arm()
	if OS.get_cmdline_user_args().has("--whatsmm"):
		_whatsmm_arm()
	if OS.get_cmdline_user_args().has("--near5"):
		_near5_arm()
	if OS.get_cmdline_user_args().has("--worldscan"):
		_worldscan_arm()
	if OS.get_cmdline_user_args().has("--pixel"):
		_pixel_arm()


# 28-12: أي مجسم كبير في وش اللاعب — بيدوّر على الحيطة البنية.
func _whatsbig_arm() -> void:
	if player == null or player.air != "ground":
		get_tree().create_timer(0.4).timeout.connect(_whatsbig_arm)
		return
	var pp: Vector3 = player.global_position
	var fw: Vector3 = -player.global_transform.basis.z
	fw.y = 0.0
	fw = fw.normalized()
	var n := 0
	var stack: Array = [self]
	while not stack.is_empty() and n < 24:
		var nd = stack.pop_back()
		for c in nd.get_children():
			stack.append(c)
		if not (nd is VisualInstance3D):
			continue
		var ab: AABB = (nd as VisualInstance3D).get_aabb()
		if ab.size.length() < 3.0:
			continue
		# مركز الـAABB في العالم — مش origin النود (الميشات المدمجة origin بتاعها صفر).
		var ctr: Vector3 = (nd as Node3D).global_transform * ab.get_center()
		var d: float = pp.distance_to(ctr)
		if d > 45.0:
			continue
		var rel: Vector3 = ctr - pp
		rel.y = 0.0
		if rel.dot(fw) < 0.0:
			continue
		n += 1
		print("WHATS_BIG name=", String((nd as Node).name), " cls=", nd.get_class(),
			" path=", str((nd as Node).get_path()), " ctr=", ctr, " aabb=", ab.size, " dist=", snappedf(d, 0.1))


# 28-12: أي MultiMesh فيه نسخة كبيرة قريبة من اللاعب (اللوت المرسوم بـMultiMesh).
func _whatsmm_arm() -> void:
	if player == null or player.air != "ground":
		get_tree().create_timer(0.4).timeout.connect(_whatsmm_arm)
		return
	var pp: Vector3 = player.global_position
	var stack: Array = [self]
	while not stack.is_empty():
		var nd = stack.pop_back()
		for c in nd.get_children():
			stack.append(c)
		if not (nd is MultiMeshInstance3D):
			continue
		var mmi := nd as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null:
			continue
		var mab: AABB = mmi.multimesh.mesh.get_aabb()
		var worst := 0.0
		var worst_i := -1
		var worst_p := Vector3.ZERO
		for i in mmi.multimesh.instance_count:
			var xf: Transform3D = mmi.multimesh.get_instance_transform(i)
			var wp: Vector3 = mmi.global_transform * xf.origin
			var sz: Vector3 = (xf.basis * mab.size).abs()
			var big: float = maxf(sz.x, maxf(sz.y, sz.z))
			if wp.distance_to(pp) < 35.0 and big > worst:
				worst = big
				worst_i = i
				worst_p = wp
		if worst_i >= 0:
			print("WHATS_MM name=", String((nd as Node).name), " mesh=", mmi.multimesh.mesh.resource_path,
				" n=", mmi.multimesh.instance_count, " biggest=", snappedf(worst, 0.01), " at=", worst_p,
				" dist=", snappedf(worst_p.distance_to(pp), 0.1))
		# كل نسخة قريبة وواضحة، مش الأكبر بس
		for i2 in mmi.multimesh.instance_count:
			var xf2: Transform3D = mmi.multimesh.get_instance_transform(i2)
			var wp2: Vector3 = mmi.global_transform * xf2.origin
			var d2: float = wp2.distance_to(pp)
			if d2 > 22.0:
				continue
			var sz2: Vector3 = (xf2.basis * mab.size).abs()
			if maxf(sz2.x, maxf(sz2.y, sz2.z)) < 1.5:
				continue
			print("MMI node=", String((nd as Node).name), " i=", i2, " wp=", wp2, " dist=", snappedf(d2, 0.1), " size=", sz2)


# 28-12: كل نود في نطاق ٥ م من اللاعب بأبعاده.
func _near5_arm() -> void:
	if player == null or player.air != "ground":
		get_tree().create_timer(0.4).timeout.connect(_near5_arm)
		return
	var pp: Vector3 = player.global_position
	print("NEAR5 player=", pp)
	var stack: Array = [self]
	var n := 0
	while not stack.is_empty():
		var nd = stack.pop_back()
		for c in nd.get_children():
			stack.append(c)
		if not (nd is VisualInstance3D):
			continue
		if not (nd is Node3D):
			continue
		var ctr: Vector3 = (nd as Node3D).global_position
		var d: float = pp.distance_to(ctr)
		if d > 5.0:
			continue
		n += 1
		if n > 40:
			continue
		print("NEAR5 name=", String((nd as Node).name), " cls=", nd.get_class(),
			" path=", str((nd as Node).get_path()), " pos=", ctr,
			" aabb=", (nd as VisualInstance3D).get_aabb().size, " dist=", snappedf(d, 0.1))
	print("NEAR5 count=", n)


# 28-12: instances العالم (World_59/World_60) القريبة من اللاعب — الحيطة البنية.
func _worldscan_arm() -> void:
	if player == null:
		get_tree().create_timer(0.4).timeout.connect(_worldscan_arm)
		return
	var pp: Vector3 = player.global_position
	var fw: Vector3 = -player.global_transform.basis.z
	fw.y = 0.0
	fw = fw.normalized()
	print("WORLDSCAN player=", pp)
	for nm in ["World_59", "World_60"]:
		var nd := get_node_or_null("World/" + nm)
		if nd == null or not (nd is MultiMeshInstance3D):
			print("WORLDSCAN missing ", nm)
			continue
		var mmi := nd as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null:
			continue
		var mab: AABB = mmi.multimesh.mesh.get_aabb()
		print("WORLDSCAN ", nm, " n=", mmi.multimesh.instance_count, " mesh_aabb=", mab.size)
		var k := 0
		for i in mmi.multimesh.instance_count:
			var xf: Transform3D = mmi.multimesh.get_instance_transform(i)
			var wp: Vector3 = mmi.global_transform * xf.origin
			var d: float = wp.distance_to(pp)
			if d > 30.0:
				continue
			var rel: Vector3 = wp - pp
			rel.y = 0.0
			if rel.dot(fw) < -2.0:
				continue
			k += 1
			if k > 12:
				continue
			var sz: Vector3 = (xf.basis * mab.size).abs()
			print("WORLDSCAN_I ", nm, " i=", i, " wp=", wp, " dist=", snappedf(d, 0.1), " size=", sz, " basis_scale=", xf.basis.get_scale())


# 28-12: مين اللي بيرسم البكسل ده — بيسقط AABB كل مجسم على الشاشة ويشوف مين بيغطيه.
func _pixel_arm() -> void:
	if player == null or player.air != "ground":
		get_tree().create_timer(0.4).timeout.connect(_pixel_arm)
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var px := Vector2(200, 395)
	var hits := []
	var stack: Array = [self]
	while not stack.is_empty():
		var nd = stack.pop_back()
		for c in nd.get_children():
			stack.append(c)
		if not (nd is VisualInstance3D) or not (nd is Node3D):
			continue
		var vi := nd as VisualInstance3D
		var ab: AABB = vi.get_aabb()
		var xf: Transform3D = (nd as Node3D).global_transform
		var mn := Vector2(1e9, 1e9)
		var mx := Vector2(-1e9, -1e9)
		var behind := 0
		for k in 8:
			var corner: Vector3 = ab.position + Vector3(ab.size.x * (k & 1), ab.size.y * ((k >> 1) & 1), ab.size.z * ((k >> 2) & 1))
			var wp: Vector3 = xf * corner
			if cam.is_position_behind(wp):
				behind += 1
				continue
			var sp: Vector2 = cam.unproject_position(wp)
			mn = Vector2(minf(mn.x, sp.x), minf(mn.y, sp.y))
			mx = Vector2(maxf(mx.x, sp.x), maxf(mx.y, sp.y))
		if behind == 8:
			continue
		var rect := Rect2(mn, mx - mn)
		if not rect.has_point(px):
			continue
		var d: float = cam.global_position.distance_to(xf * ab.get_center())
		var ninst := -1
		if nd is MultiMeshInstance3D and (nd as MultiMeshInstance3D).multimesh != null:
			ninst = (nd as MultiMeshInstance3D).multimesh.instance_count
		hits.append([rect.get_area(), String((nd as Node).name), str((nd as Node).get_path()), d, ab.size, nd.get_class(), ninst])
	hits.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	print("PIXEL px=", px, " hits=", hits.size())
	for i in hits.size():
		var h = hits[i]
		print("PIXEL_HIT name=", h[1], " path=", h[2], " dist=", snappedf(h[3], 0.1), " aabb=", h[4], " area=", snappedf(h[0], 1.0), " cls=", h[5], " n=", h[6])


# 28-12: طلقة واحدة والزمن يبطأ جدًا — الكادر بيتجمد والوميض بيفضل ظاهر.
func _freezefire_arm() -> void:
	if player == null or player.air != "ground":
		get_tree().create_timer(0.4).timeout.connect(_freezefire_arm)
		return
	player.want_fire = true
	# 28-12: تجميد الزمن كان بيبوّظ الكاميرا (بتبعد ٢٠ متر). بنمسك الوميض بدل ما نجمّد اللعبة.
	player.set("_flash_hold_ms", 1500.0)
	print("FREEZEFIRE time_scale=", Engine.time_scale, " hold_ms=1500 t=", snappedf(match_time, 0.1))


# 28-12: إيه اللي واقف في وش اللاعب — اسم النود ومكانها ومقاسها.
func _whatshit_arm() -> void:
	if player == null or player.air != "ground":
		get_tree().create_timer(0.4).timeout.connect(_whatshit_arm)
		return
	var cw := get_viewport().get_camera_3d()
	if cw == null:
		return
	var from: Vector3 = cw.global_position
	var dir: Vector3 = -cw.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 40.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		print("WHATSHIT no_hit dir=", dir)
		return
	var col = hit.get("collider")
	var nm := "?"
	var path := "?"
	var sz := Vector3.ZERO
	var pos: Vector3 = hit.get("position", Vector3.ZERO)
	if col != null:
		nm = String((col as Node).name)
		path = str((col as Node).get_path())
		if col is Node3D:
			pos = (col as Node3D).global_position
		if col is VisualInstance3D and (col as VisualInstance3D).get_aabb().size.length() > 0.0:
			sz = (col as VisualInstance3D).get_aabb().size
	print("WHATSHIT name=", nm, " path=", path, " pos=", pos, " size=", sz,
		" hit_at=", hit.get("position", Vector3.ZERO), " dist=", snappedf(from.distance_to(hit.get("position", from)), 0.1))


# 28-12: اللقطة بضرب — اللاعب بيفضل ماسك الزناد.
func _fireshot_arm() -> void:
	if player == null or player.air != "ground":
		get_tree().create_timer(0.4).timeout.connect(_fireshot_arm)
		return
	player.want_fire = true
	print("FIRESHOT on t=", snappedf(match_time, 0.1))


# 28-12: كاميرا قصيرة قدام اللاعب — لقطة ملامح وسلاح.
# 28-12: لقطة الوميض — كاميرا قريبة من الماسورة، طلقة واحدة، والوميض ممسوك ٣ ثواني.
var _fl_stage := 0
func _flameshot_arm() -> void:
	if player == null or player.air != "ground":
		get_tree().create_timer(0.4).timeout.connect(_flameshot_arm)
		return
	if _fl_stage == 0:
		# نستنى الباراشوت يتشال الأول
		_fl_stage = 1
		get_tree().create_timer(3.0).timeout.connect(_flameshot_arm)
		return
	if _fl_stage == 2:
		return
	_fl_stage = 2
	var cam0 := get_viewport().get_camera_3d()
	var dir := Vector3.FORWARD
	if cam0 != null:
		dir = player.global_position - cam0.global_position
		dir.y = 0.0
		if dir.length() < 0.01:
			dir = Vector3.FORWARD
		dir = dir.normalized()
	var mzp: Vector3 = player.global_position + Vector3(0, 1.5, 0)
	var rg = player.get("rig")
	if rg != null and rg.get("muzzle") != null:
		mzp = rg.muzzle.global_position
	var c := Camera3D.new()
	c.fov = 45.0
	c.near = 0.05
	add_child(c)
	c.global_position = mzp + dir * 2.7 + Vector3(0, 0.45, 0)
	c.look_at(mzp - Vector3(0, 0.45, 0), Vector3.UP)
	c.current = true
	player.set("_flash_hold_ms", 3000.0)
	player.want_fire = true
	print("FLAMESHOT cam=", c.global_position, " muzzle=", mzp, " t=", snappedf(match_time, 0.1))


func _faceshot_arm() -> void:
	if player == null or player.air != "ground":
		get_tree().create_timer(0.4).timeout.connect(_faceshot_arm)
		return
	var cam0 := get_viewport().get_camera_3d()
	var dir := Vector3.FORWARD
	if cam0 != null:
		dir = player.global_position - cam0.global_position
		dir.y = 0.0
		if dir.length() < 0.01:
			dir = Vector3.FORWARD
		dir = dir.normalized()
	_face_dir = dir
	var c := Camera3D.new()
	c.fov = 40.0
	c.near = 0.05
	add_child(c)
	c.global_position = player.global_position + dir * 7.5 + Vector3(0, 2.6, 0)
	c.look_at(player.global_position + Vector3(0, 1.9, 0), Vector3.UP)
	c.current = true
	_face_cam = c
	print("FACESHOT dir=", dir, " player=", player.global_position, " t=", snappedf(match_time, 0.1))


# 28-12: اللقطة بتستنى لحد ما اللاعب يلمس الأرض — الصندوق بيترمي في المتناول ساعتها.
func _lootshot_arm() -> void:
	if player == null or player.air != "ground":
		get_tree().create_timer(0.4).timeout.connect(_lootshot_arm)
		return
	var cm3 := get_viewport().get_camera_3d()
	var sp := Vector3.ZERO
	if cm3 != null:
		var f3: Vector3 = player.global_position - cm3.global_position
		f3.y = 0.0
		if f3.length() < 0.01:
			f3 = -cm3.global_transform.basis.z
		sp = player.global_position + f3.normalized() * 0.9
	sp.y = height_at(sp.x, sp.z) + 0.02
	_add_loot("ar", sp)
	for _it in loot.duplicate():
		var _n = _it.get("node", null)
		if _n == null or not is_instance_valid(_n):
			continue
		if _n.position.distance_to(sp) > 0.01 and _n.position.distance_to(sp) < 8.0:
			_n.queue_free()
			loot.erase(_it)
	print("LOOTSHOT placed=", sp, " player=", player.global_position,
		" dist=", snappedf(sp.distance_to(player.global_position), 0.01), " t=", snappedf(match_time, 0.1))
	if OS.get_cmdline_user_args().has("--lootopen"):
		var _lid: int = int(loot[loot.size() - 1]["id"]) if loot.size() > 0 else -1
		get_tree().create_timer(3.0).timeout.connect(func():
			if player != null:
				print("LOOTOPEN auth=", Net.is_authority(), " reach=", (loot_in_reach(player.global_position) != null), " id=", _lid)
				apply_pickup(_lid, player)
				print("LOOTOPEN t=", snappedf(match_time, 0.1), " loot_left=", loot.size(), " weapon=", player.weapon))


func _add_loot(kind: String, at: Vector3, meta: Dictionary = {}):
	if kind == "":
		return
	# العقدة دي مكان اللوت بس — الرسم بيتم في world.gd بـMultiMesh لكل نوع
	var node = Node3D.new()
	node.position = Vector3(at.x, height_at(at.x, at.z) + 0.25, at.z)
	add_child(node)
	loot_seq += 1
	var entry := {"id": loot_seq, "kind": kind, "node": node}
	for k in meta.keys():
		if meta[k] != null:
			entry[k] = meta[k]
	loot.append(entry)


func loot_title(kind: String) -> String:
	var names = {"medkit": "علاج", "armor": "درع", "helmet": "خوذة", "bag": "شنطة", "scope": "سكوب", "bandage": "ضمادة", "firstaid": "إسعاف", "ammo": "ذخيرة",
		"ammo_556": "ذخيرة ٥٫٥٦", "ammo_762": "ذخيرة ٧٫٦٢", "ammo_9mm": "ذخيرة ٩ مم", "ammo_45": "ذخيرة ٠٫٤٥",
		"ammo_12g": "ذخيرة شوزن", "ammo_300": "ذخيرة ٠٫٣٠٠", "ammo_50": "ذخيرة ٠٫٥٠", "ammo_40mm": "قنبلة ٤٠",
		"ammo_60mm": "قذيفة هاون", "ammo_arrow": "سهم", "ammo_flare": "صاروخ إشارة", "ammo_4570": "ذخيرة ٠٫٤٥–٧٠",
		"chest": "صندوق", "ammo_box": "صندوق ذخيرة", "supply_drop": "إنزال جوي"}
	# ٢٩-١٢: اسم الصنف من الجدول الأول — هو المصدر.
	if loot_titles.has(kind):
		return String(loot_titles[kind])
	if names.has(kind):
		return names[kind]
	if Player.WEAPONS.has(kind):
		return String(Player.WEAPONS[kind]["title"])
	return kind


func _loot_pos(n: Node3D) -> Vector3:
	return n.global_position if n.is_inside_tree() else n.position


func loot_in_reach(at: Vector3) -> Variant:
	for item in loot:
		# ٢٦-١٢ (كراش signal 11): العقدة ممكن تكون اتحررت ولسه في القائمة ⇒ حراسة
		var _n0 = item.get("node", null)
		if _n0 == null or not is_instance_valid(_n0):
			continue
		# 28-12 (main ٨:١٦): مسافة أفقية — الفرق الرأسي (اللاعب على تل، الصندوق على الأرض)
		# كان بيخلي «في المتناول» false واللاعب واقف على متر من الصندوق.
		var _lp0: Vector3 = _loot_pos(_n0)
		var _dh0: float = Vector2(_lp0.x - at.x, _lp0.z - at.z).length()
		if _dh0 < 2.2 and absf(_lp0.y - at.y) < 2.5:
			return item
	var _best: float = 9999.0
	var _bn = null
	for _it2 in loot:
		var _n9 = _it2.get("node", null)
		if _n9 == null or not is_instance_valid(_n9):
			continue
		var _d9: float = _loot_pos(_n9).distance_to(at)
		if _d9 < _best:
			_best = _d9
			_bn = _it2
	if _bn != null:
		var _nd = _bn.get("node", null)
		if Perf.verbose: print("REACH at=", at, " nearest=", snappedf(_best, 0.01), " kind=", String(_bn.get("kind", "?")),
			" in_tree=", (_nd.is_inside_tree() if _nd != null else false), " local=", (_nd.position if _nd != null else Vector3.ZERO),
			" global=", (_nd.global_position if _nd != null else Vector3.ZERO), " threshold=2.2 result=false")
	return null


func nearest_loot(at: Vector3, reach: float):
	var best = null
	var best_d = reach
	for item in loot:
		var _n1 = item.get("node", null)
		if _n1 == null or not is_instance_valid(_n1):
			continue
		var d = _loot_pos(_n1).distance_to(at)
		if d < best_d:
			best_d = d
			best = _loot_pos(_n1)
	return best


func pickup_near(who):
	var item: Variant = loot_in_reach(who.global_position)
	if who == player:
		var _best = null
		var _bd := 1e9
		for _it in loot:
			var _nn = _it.get("node", null)
			if _nn == null or not is_instance_valid(_nn):
				continue
			var _d: float = _loot_pos(_nn).distance_to(who.global_position)
			if _d < _bd:
				_bd = _d
				_best = _it
		print("PICKUP_CANDIDATES n=", loot.size(), " nearest=", (String(_best.get("kind", "?")) if _best != null else "none"), " dist=", snappedf(_bd, 0.1), " in_reach=", (item != null))
	if item == null:
		return
	if Net.is_authority():
		server_pickup(item["id"], who)
	else:
		Net.ask_pickup.rpc_id(1, item["id"])


func server_pickup(id: int, who):
	for item in loot:
		var _n2 = item.get("node", null)
		if _n2 == null or not is_instance_valid(_n2):
			continue
		if item["id"] == id and _loot_pos(_n2).distance_to(who.global_position) < 4.0:
			if Net.online():
				Net.took.rpc(id, fighters.find(who))
			apply_pickup(id, who)
			return


func apply_pickup(id: int, who):
	var found = loot.filter(func(i): return i["id"] == id)
	if found.is_empty():
		return
	var item = found[0]
	var kind = item["kind"]
	# ٢٩-١٢: الصندوق محتواه من الجدول. فتحه بيفرّغ المحتوى حواليه، مش بياخد حاجة واحدة.
	if item.get("contents", null) != null:
		var contents: Array = item["contents"]
		var at: Vector3 = _loot_pos(item["node"])
		var spilled := 0
		for i in contents.size():
			var c: Dictionary = contents[i]
			var ck := String(c.get("kind", ""))
			if ck == "":
				continue
			var ang := TAU * float(i) / float(maxi(1, contents.size()))
			var off := Vector3(cos(ang), 0.0, sin(ang)) * 1.15
			_add_loot(ck, at + off, {"amount": c.get("amount", null), "level": c.get("level", null),
				"rarity": String(c.get("rarity", "")), "title": String(c.get("title", ""))})
			spilled += 1
		chests_opened += 1
		print("CHEST_OPEN id=", id, " container=", String(item.get("container", "")), " contents=", contents.size(),
			" spilled=", spilled, " at=", at)
		if who == player:
			_say("فتحت صندوق — %d حاجة" % spilled)
			_feed_add("فتحت: صندوق (%d حاجة)" % spilled)
			Sfx.crate_open(at)
			_loot_pop(at)
		item["node"].queue_free()
		loot.erase(item)
		return
	if who == player:
		loot_n += 1
	if kind == "medkit" or kind == "bandage" or kind == "firstaid":
		var n_heal := int(item.get("amount", 1))
		if not who.bag_fits(who.MEDKIT_COST * n_heal):
			_say("الشنطة مليانة")
			print("BAG_REJECT item=", kind, " used=", who.bag_used(), " cap=", who.bag_cap())
			return
		who.heals[kind] = int(who.heals[kind]) + n_heal
		who.medkits = who.heal_count()
	elif kind == "scope":
		# ٢٩-١٢: درجة السكوب من الجدول مش من العداد
		who.scope_lvl = maxi(who.scope_lvl, int(item.get("level", mini(who.scope_lvl + 1, 3))))
		_say("سكوب %s" % ["", "نقطة حمرا", "٢×", "٤×"][who.scope_lvl])
	elif kind == "bag":
		who.bag_lvl = maxi(who.bag_lvl, int(item.get("level", mini(who.bag_lvl + 1, 3))))
		_say("شنطة أكبر — سعة %d" % who.bag_cap())
	elif kind == "armor":
		# 22-12: الدرع بقى بدرجات — بتاخد أعلى درجة. ٢٩-١٢: الدرجة من الجدول.
		who.armor_lvl = maxi(who.armor_lvl, int(item.get("level", randi_range(1, 3))))
		who.armor = 100.0
	elif kind == "helmet":
		who.helmet_lvl = maxi(who.helmet_lvl, int(item.get("level", randi_range(1, 3))))
		who.helmet_durability = 100.0
	elif kind.begins_with("ammo_") and who.WEAPONS.has(kind) and who.WEAPONS[kind].get("ammo_only", false):
		# ٢٩-١٢: كمية الذخيرة من الجدول (amount) بدل mag×2 الثابت
		var add2 := int(item.get("amount", int(who.WEAPONS[kind]["mag"]) * 2))
		if not who.bag_fits(add2):
			_say("الشنطة مليانة")
			print("BAG_REJECT item=", kind, " add=", add2, " used=", who.bag_used(), " cap=", who.bag_cap())
			return
		who.reserve[kind] = int(who.reserve.get(kind, 0)) + add2
	elif kind == "ammo":
		var add := 0
		for k in who.reserve:
			add += int(who.WEAPONS[k]["mag"]) * 2
		if not who.bag_fits(add):
			_say("الشنطة مليانة")
			print("BAG_REJECT item=ammo add=", add, " used=", who.bag_used(), " cap=", who.bag_cap())
			return
		for k in who.reserve:
			who.reserve[k] += who.WEAPONS[k]["mag"] * 2
	else:
		var first_time = not who.clips.has(kind)
		who.give_weapon(kind)
		# 28-12 (قرار مهند): السلاح بيتلبس أوتوماتيك أول ما يتفتح.
		if first_time or who.weapon != kind:
			who.equip(kind)
	if who == player:
		_f60_loot += 1
		_say("أخذت " + loot_title(kind))
		_feed_add("فتحت: " + loot_title(kind))
		Sfx.crate_open(item["node"].position)
		print("SFX_OPEN name=ui/open played=1 kind=", kind, " at=", item["node"].position)
		_loot_pop(item["node"].position)
		Sfx.pickup(kind)
	item["node"].queue_free()
	loot.erase(item)


# 28-12: فتح الصندوق لازم يبان — حلقة دهبية بتطلع وتكبر وتختفي مكان الصندوق.
func _loot_pop(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.30
	tm.outer_radius = 0.40
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.86, 0.35, 0.95)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at + Vector3(0, 0.35, 0)
	mi.rotation_degrees = Vector3(90, 0, 0)
	add_child(mi)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(2.8, 1.0, 2.8), 0.55)
	tw.tween_property(mi, "position", mi.position + Vector3(0, 0.9, 0), 0.55)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.55)
	get_tree().create_timer(0.62).timeout.connect(mi.queue_free)


# ---------- صندوق الإمداد ----------

func _drop_crate():
	var p = random_ground_point(zone_center, min(zone_radius * 0.6, HALF * 0.8))
	if Net.online():
		Net.crate.rpc(p)
	spawn_crate(p)


func spawn_crate(p: Vector3):
	var node = Node3D.new()
	node.position = p + Vector3(0, 90, 0)
	var bm = BoxMesh.new()
	bm.size = Vector3(1.6, 1.2, 1.6)
	var mi = MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = _material(Color(0.7, 0.1, 0.1), 0.6, 0.0, 0.0)
	node.add_child(mi)
	var lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.2, 0.1)
	lamp.light_energy = 5.0
	lamp.omni_range = 14.0
	lamp.position.y = 2.0
	node.add_child(lamp)
	add_child(node)
	crates.append({"node": node, "ground": p.y})
	Sfx.crate_descend(p)
	_say("صندوق إمداد نازل")


func _update_crates(delta):
	for crate in crates.duplicate():
		var node = crate["node"]
		node.position.y -= delta * 7.0
		if node.position.y <= crate["ground"] + 0.6:
			var at = node.position
			# ٢٩-١٢: محتوى الإنزال الجوي من الجدول (supply_drop) — مش ٣ أنواع مكتوبة هنا.
			var drop: Array = []
			if Net.is_authority():
				if loot_tbl != null:
					var rng2 := RandomNumberGenerator.new()
					rng2.randomize()
					drop = loot_tbl.roll_container("supply_drop", rng2)
				if drop.is_empty():
					drop = [{"kind": "sniper"}, {"kind": "armor"}, {"kind": "medkit"}]
				for i in drop.size():
					var d: Dictionary = drop[i]
					drop_loot(String(d.get("kind", "")), at + Vector3(float(i) * 1.2 - 1.2, 0, 1.6))
				print("SUPPLY_DROP items=", drop.size(), " at=", at)
			node.position.y = crate["ground"] + 0.6
			Sfx.crate_land(at)
			crates.erase(crate)


# ---------- الدائرة ----------

func _make_zone():
	var mesh = CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 260.0
	mesh.radial_segments = 96
	mesh.cap_top = false
	mesh.cap_bottom = false
	var m = ShaderMaterial.new()
	m.shader = load("res://shaders/zone_wall.gdshader")
	m.set_shader_parameter("wall_height", 260.0)
	zone_wall = MeshInstance3D.new()
	zone_wall.mesh = mesh
	zone_wall.material_override = m
	# الجدار مش بيرمي ظل: كان بيقطع نص الشاشة بخط ظل رأسي حاد
	zone_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(zone_wall)
	_plan_next_circle()


func _load_zone_cfg() -> void:
	# ٢٩-١٢ (main): الأرقام من الملف، مش من الكود. الفشل بيبان في اللوج كأرقام قديمة.
	var f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if f == null:
		print("ZONE_CFG file_missing")
		return
	var j = JSON.parse_string(f.get_as_text())
	f.close()
	if j == null:
		print("ZONE_CFG parse_fail")
		return
	var fmts: Array = j.get("formats", [])
	if fmts.is_empty():
		print("ZONE_CFG no_formats")
		return
	# ٣٠-١٢: كان بيقرا formats[0] دايمًا (سولو) — فالسكواد ١٨ دقيقة كان بياخد جدول السولو.
	var _want := ""
	if director != null and director.is_ready():
		_want = String(director.mode_id())
	if _want == "":
		_want = str(Engine.get_meta("awlamy_mode", ""))
	var _fmt: Dictionary = fmts[0]
	for _f in fmts:
		if String((_f as Dictionary).get("id", "")) == _want:
			_fmt = _f
			break
	var circ: Dictionary = _fmt.get("circles", {})
	var tbl: Array = circ.get("table", [])
	if tbl.is_empty():
		print("ZONE_CFG no_table")
		return
	var radii: Array = []
	for row in tbl:
		radii.append(float((row as Dictionary).get("radius_m", 0.0)))
	RADII = radii
	ZONE_TABLE = tbl
	ZONE_TOTAL_S = int(circ.get("total_seconds", 0))
	ZONE_DMG_MIN = float(circ.get("damage_min", 0.0))
	ZONE_DMG_MAX = float(circ.get("damage_max", 0.0))
	# ٢٩-١٢ (main): الضرر بيتقرا من الجدول مرة واحدة هنا — ده المصدر الوحيد.
	ZONE_DMG = []
	for _i in tbl.size():
		var _row: Dictionary = tbl[_i]
		var _dv: float = float(_row.get("damage", -1.0))
		if _dv < 0.0:
			_dv = ZONE_DMG_MIN + float(_i) * (ZONE_DMG_MAX - ZONE_DMG_MIN) / maxf(1.0, float(tbl.size() - 1))
		ZONE_DMG.append(_dv)
		print("ZONE_DMG i=", _i, " dmg=", snappedf(_dv, 0.1), " src=", ("table" if _row.has("damage") else "linear"))
	print("ZONE_CFG stages=", RADII.size(), " total_s=", ZONE_TOTAL_S,
		" first_m=", snappedf(float(RADII[0]), 0.1), " last_m=", snappedf(float(RADII[RADII.size() - 1]), 0.1),
		" dmg_min=", snappedf(ZONE_DMG_MIN, 0.1), " dmg_max=", snappedf(ZONE_DMG_MAX, 0.1))


# ٣٠-١٢ (عيب ١٧): مدة الانتظار بين مرحلة والتالية = فرق at_seconds في جدول النمط ناقص وقت التقليص.
func _stage_wait(i: int) -> float:
	if i + 1 < ZONE_TABLE.size():
		var a: int = int((ZONE_TABLE[i] as Dictionary).get("at_seconds", 0))
		var b: int = int((ZONE_TABLE[i + 1] as Dictionary).get("at_seconds", 0))
		var w := float(b - a) - SHRINK_TIME
		if w > 0.0:
			return w
	if ZONE_TOTAL_S > 0 and RADII.size() > 1:
		return maxf(5.0, float(ZONE_TOTAL_S) / float(RADII.size()) - SHRINK_TIME)
	return 30.0


func _print_zone_stage() -> void:
	var _r: float = float(RADII[clampi(zone_stage, 0, RADII.size() - 1)])
	var _at := 0
	var _dmg := 0.0
	if zone_stage < ZONE_TABLE.size():
		_at = int((ZONE_TABLE[zone_stage] as Dictionary).get("at_seconds", 0))
	# ٢٩-١٢ (main): نفس المصفوفة اللي بتطبّق — مصدر واحد للطبع والضرر.
	if zone_stage < ZONE_DMG.size():
		_dmg = float(ZONE_DMG[zone_stage])
	print("ZONE_STAGE i=", zone_stage, " radius_m=", snappedf(_r, 0.1), " at_s=", _at, " wait_s=", snappedf(_stage_wait(zone_stage), 0.1), " dmg=", snappedf(_dmg, 0.1))


func _plan_next_circle():
	if zone_stage + 1 >= RADII.size():
		return
	var room = min(zone_radius - RADII[zone_stage + 1], HALF * 0.6)
	next_center = zone_center + Vector2.from_angle(randf() * TAU) * randf() * room
	next_center = next_center.clamp(Vector2(-HALF, -HALF) * 0.7, Vector2(HALF, HALF) * 0.7)


var _zone_centered_on_land := false


func _first60_weapon(delta: float) -> void:
	if player == null or player.dead:
		return
	if not _zone_centered_on_land and String(player.get("air")) == "ground":
		_zone_centered_on_land = true
		var _zd: float = Vector2(player.position.x, player.position.z).distance_to(zone_center)
		if _zd > zone_radius - 30.0:
			zone_center = Vector2(player.position.x, player.position.z)
			next_center = zone_center
			print("ZONE_RECENTER on_land dist_was=", snappedf(_zd, 0.1), " r=", snappedf(zone_radius, 0.1))


func _update_zone(delta):
	if zone_stage + 1 < RADII.size():
		zone_timer -= delta
		if shrinking:
			var t = clamp(1.0 - zone_timer / SHRINK_TIME, 0.0, 1.0)
			zone_center = from_center.lerp(next_center, t)
			zone_radius = lerp(from_radius, RADII[zone_stage + 1], t)
			if zone_timer <= 0.0:
				shrinking = false
				zone_stage += 1
				_print_zone_stage()
				zone_timer = _stage_wait(zone_stage)
				_plan_next_circle()
		elif zone_timer <= 0.0:
			shrinking = true
			zone_timer = SHRINK_TIME
			from_center = zone_center
			from_radius = zone_radius
			_say("الدائرة بتقفل")
			if player != null and not player.dead:
				Sfx.flat("notifications/warning", -4.0)
				Sfx.announce("shrink")
	# 23-12: zone_wall بيتعمل بعد بدء الماتش ⇒ كان بيطلع Invalid assignment on Nil كل تشغيل.
	if zone_wall != null:
		zone_wall.position = Vector3(zone_center.x, 30, zone_center.y)
		zone_wall.scale = Vector3(zone_radius, 1, zone_radius)
	# 27-12 (main): الضرر بره الزون بقى نسبة من الصحة القصوى لكل مرحلة (ZONE_DPS)
	# بدل 1 + zone_stage*2 المسطّحة. نفس المكان ونفس الشرط — الرقم بس هو اللي اتغير.
	# ٢٩-١٢ (main): الضرر من ZONE_DMG (الداتا) — مش من ZONE_DPS. ZONE_DPS بقى legacy بلا استخدام.
	var _dmg_s: float = float(ZONE_DMG[clampi(zone_stage, 0, ZONE_DMG.size() - 1)]) if ZONE_DMG.size() > 0 else 100.0 * float(ZONE_DPS[clampi(zone_stage, 0, ZONE_DPS.size() - 1)])
	var burn = _dmg_s * delta
	for f in fighters:
		if not f.dead and f.air == "ground" and not over:
			if Vector2(f.position.x, f.position.z).distance_to(zone_center) > zone_radius:
				f.take_damage(burn, null, true)
	_first60_weapon(delta)


# ---------- المؤثرات والصوت ----------

func _flash_mesh(mesh: Mesh, color: Color, life: float):
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	get_tree().create_timer(life).timeout.connect(mi.queue_free)
	return mi


# بركة آثار: مش بنعمل نود ومادة وتايمر لكل طلقة — بنعيد استخدام جاهز
var _fx_tracers: Array = []
var _fx_lights: Array = []
var _fx_until: Array = []
var _fx_tn := 0
var _fx_ln := 0
var _fx_luntil: Array = []
var _fx_puffs: Array = []
var _fx_puntil: Array = []
var _fx_pstart: Array = []
var _fx_pn := 0
# 22-12: ساعة الـFX بوقت اللعبة (get_process_delta_time) — الوقت الحقيقي كان بيخلي وميض الفوهة يختفي قبل ما يتصوّر إطار
var _fx_clock := 0.0
var _fx_flash: Array = []
var _fx_funtil: Array = []
var _fx_fn := 0


func _make_fx_pool():
	var bm := BoxMesh.new()
	bm.size = Vector3(0.02, 0.02, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.4, 0.55)
	for i in 24:
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_fx_tracers.append(mi)
		_fx_until.append(0.0)
	var sph := SphereMesh.new()
	sph.radius = 0.09
	sph.height = 0.18
	for i in 20:
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var pi := MeshInstance3D.new()
		pi.mesh = sph
		pi.material_override = pm
		pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pi.visible = false
		add_child(pi)
		_fx_puffs.append(pi)
		_fx_puntil.append(0.0)
		_fx_pstart.append(0.0)
	var fm := SphereMesh.new()
	fm.radius = 0.085
	fm.height = 0.17
	for i in 10:
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(1.0, 0.86, 0.45)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.8, 0.35)
		fmat.emission_energy_multiplier = 2.5
		var fi := MeshInstance3D.new()
		fi.mesh = fm
		fi.material_override = fmat
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fi.visible = false
		add_child(fi)
		_fx_flash.append(fi)
		_fx_funtil.append(0.0)
	for i in 6:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.3)
		l.light_energy = 3.0
		l.omni_range = 6.0
		l.visible = false
		add_child(l)
		_fx_lights.append(l)
		_fx_luntil.append(0.0)


func _fx_tick():
	# 27-12: عمر المؤثرات بالزمن الحقيقي (كان بزمن المحاكاة فبيطول على جهاز بطيء).
	_fx_clock = float(GameClock.now_ms())
	var now := int(_fx_clock)
	for i in _fx_tracers.size():
		if _fx_until[i] > 0.0 and now >= int(_fx_until[i]):
			_fx_until[i] = 0.0
			(_fx_tracers[i] as MeshInstance3D).visible = false
	for i in _fx_puffs.size():
		if _fx_puntil[i] > 0.0:
			if now >= int(_fx_puntil[i]):
				_fx_puntil[i] = 0.0
				(_fx_puffs[i] as MeshInstance3D).visible = false
			else:
				var prog: float = clampf(float(now - _fx_pstart[i]) / 200.0, 0.0, 1.0)
				(_fx_puffs[i] as MeshInstance3D).scale = Vector3.ONE * (1.0 + 1.5 * prog)
	for i in _fx_lights.size():
		if _fx_luntil[i] > 0.0 and now >= int(_fx_luntil[i]):
			_fx_luntil[i] = 0.0
			(_fx_lights[i] as OmniLight3D).visible = false
	for i in _fx_flash.size():
		if _fx_funtil[i] > 0.0 and now >= int(_fx_funtil[i]):
			_fx_funtil[i] = 0.0
			(_fx_flash[i] as MeshInstance3D).visible = false


# ---------- القنبلة اليدوية ----------
const GRENADE_RADIUS := 6.0
const GRENADE_DMG_CENTER := 95.0
const GRENADE_DMG_EDGE := 12.0
const GRENADE_FUSE := 2.6
var grenades: Array = []
# 22-12: مركبات
var vehicles: Array = []
var _boom_sphere: MeshInstance3D
var _boom_light: OmniLight3D
var _boom_t := 0.0


func throw_grenade(who) -> void:
	if over or who == null or who.dead:
		return
	# ٢٩-١٢ (main ٣:١٧): الرمي بقى له سطر قياس
	print("GRENADE throw=ok who=", ("player" if who == player else "bot"), " pos=", who.global_position.snapped(Vector3.ONE * 0.1))
	var n := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.22
	n.mesh = sm
	n.material_override = _material(Color(0.20, 0.24, 0.17), 0.75, 0.0, 0.0)
	add_child(n)
	var fwd: Vector3 = -who.global_transform.basis.z
	n.global_position = who.global_position + Vector3(0, 1.5, 0) + fwd * 0.5
	grenades.append({"node": n, "vel": fwd * 15.0 + Vector3.UP * 5.5, "t": GRENADE_FUSE,
		"fuse_until": GameClock.until(GRENADE_FUSE)})


func _update_grenades(delta: float) -> void:
	if _boom_t > 0.0:
		_boom_t -= delta
		var k: float = clampf(1.0 - _boom_t / 0.30, 0.0, 1.0)
		if _boom_sphere != null:
			_boom_sphere.scale = Vector3.ONE * (0.6 + k * 4.2)
			_boom_sphere.visible = _boom_t > 0.0
		if _boom_light != null:
			_boom_light.light_energy = maxf(0.0, 8.0 * (1.0 - k))
	if grenades.is_empty():
		return
	for g in grenades.duplicate():
		var n: MeshInstance3D = g["node"]
		if n == null or not is_instance_valid(n):
			grenades.erase(g)
			continue
		var v: Vector3 = g["vel"]
		v.y -= 22.0 * delta
		var p: Vector3 = n.global_position + v * delta
		var gh: float = height_at(p.x, p.z) + 0.11
		if p.y <= gh:
			p.y = gh
			v = Vector3(v.x * 0.45, absf(v.y) * 0.35, v.z * 0.45)
			if v.length() < 1.2:
				v = Vector3.ZERO
		n.global_position = p
		g["vel"] = v
		g["t"] = GameClock.remaining_s(int(g.get("fuse_until", 0)))
		if float(g["t"]) <= 0.0:
			_detonate(p)
			grenades.erase(g)
			n.queue_free()


func _detonate(at: Vector3) -> void:
	Sfx.play("explosion", at, 3.0)
	if _boom_sphere == null:
		_boom_sphere = MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 1.0
		bm.height = 2.0
		_boom_sphere.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(1.0, 0.72, 0.30)
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.55, 0.15)
		bmat.emission_energy_multiplier = 2.5
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_color.a = 0.55
		_boom_sphere.material_override = bmat
		_boom_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_boom_sphere)
	if _boom_light == null:
		_boom_light = OmniLight3D.new()
		_boom_light.omni_range = 14.0
		_boom_light.light_color = Color(1.0, 0.68, 0.35)
		add_child(_boom_light)
	_boom_sphere.global_position = at
	_boom_sphere.scale = Vector3.ONE * 0.6
	_boom_sphere.visible = true
	_boom_light.global_position = at + Vector3(0, 0.6, 0)
	_boom_light.light_energy = 8.0
	_boom_t = 0.30
	var hit := 0
	var best := 0.0
	for f in fighters:
		if f == null or f.dead:
			continue
		var d: float = f.global_position.distance_to(at)
		if d <= GRENADE_RADIUS:
			var t2: float = clampf(d / GRENADE_RADIUS, 0.0, 1.0)
			var dmg: float = lerpf(GRENADE_DMG_CENTER, GRENADE_DMG_EDGE, t2)
			best = maxf(best, dmg)
			f.take_damage(dmg, player, true)
			hit += 1
	print("GRENADE_BOOM at=", at, " radius=%.1f" % GRENADE_RADIUS, " hit=", hit, " max_dmg=%.1f" % best)


func spawn_shot(from: Vector3, to: Vector3):
	var now := int(_fx_clock)
	var length = from.distance_to(to)
	if length > 0.5 and _fx_tracers.size() > 0:
		var i := _fx_tn % _fx_tracers.size()
		_fx_tn += 1
		var tracer: MeshInstance3D = _fx_tracers[i]
		tracer.visible = true
		tracer.scale = Vector3(1.0, 1.0, length)
		var up := Vector3.UP if abs((to - from).normalized().y) < 0.99 else Vector3.RIGHT
		tracer.look_at_from_position((from + to) / 2.0, to, up)
		tracer.scale = Vector3(1.0, 1.0, length)
		_fx_until[i] = float(now + 70)
	if _fx_lights.size() > 0:
		var j := _fx_ln % _fx_lights.size()
		_fx_ln += 1
		var light: OmniLight3D = _fx_lights[j]
		light.visible = true
		light.global_position = from
		_fx_luntil[j] = float(now + 70)
	if _fx_flash.size() > 0:
		var f := _fx_fn % _fx_flash.size()
		_fx_fn += 1
		var fl: MeshInstance3D = _fx_flash[f]
		fl.visible = true
		fl.global_position = from
		fl.scale = Vector3.ONE * randf_range(0.8, 1.4)
		_fx_funtil[f] = float(now + 70)


func spawn_impact(at: Vector3, color: Color):
	if Net.mode != "server":
		Sfx.play("gameplay/impact", at, -8.0)
	if _fx_puffs.is_empty():
		return
	var now := int(_fx_clock)
	var i := _fx_pn % _fx_puffs.size()
	_fx_pn += 1
	var puff: MeshInstance3D = _fx_puffs[i]
	puff.visible = true
	puff.position = at
	puff.scale = Vector3.ONE
	(puff.material_override as StandardMaterial3D).albedo_color = color
	_fx_pstart[i] = float(now)
	_fx_puntil[i] = float(now + 200)


func _make_sounds():
	var lengths = {"pistol": 0.18, "ar": 0.22, "smg": 0.14, "sniper": 0.6}
	# 23-12: الـ٨ بنادق الجديدة كانت من غير صوت ⇒ shot_sounds[qbz95] بيقع عند كل طلقة.
	# الجذر: كل سلاح في WEAPONS لازم له مدة صوت، مش الأربعة الأساسية بس.
	for kind2 in Player.WEAPONS:
		if Player.WEAPONS[kind2].get("ammo_only", false):
			continue
		if not lengths.has(kind2):
			var rr2: float = float(Player.WEAPONS[kind2]["rate"])
			lengths[kind2] = clampf(0.12 + rr2 * 0.5, 0.12, 0.35)
	var rate = 22050
	for kind in lengths:
		var count = int(rate * lengths[kind])
		var data = PackedByteArray()
		data.resize(count * 2)
		var low = 0.0
		for i in count:
			var t = float(i) / count
			low = lerp(low, randf_range(-1.0, 1.0), 0.45)
			var v = low * pow(1.0 - t, 3.0) + sin(i * TAU * 90.0 / rate) * pow(1.0 - t, 6.0) * 0.5
			data.encode_s16(i * 2, int(clamp(v, -1.0, 1.0) * 30000.0))
		var wav = AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = rate
		wav.data = data
		shot_sounds[kind] = wav


# ===== دمج دفعة ١ (وكيل الاستوديو): تركيب المباني =====
const ASM2 := {
	"small_house_6x6": {
		"wall": "wall_board_a",
		"w": 0.0, "d": 0.0, "nx": 2, "floors": 2,
		"door": ["wall_board_door_m", "door_plank_m"],
		"roof": ["roof_gable40_s50_end", "roof_gable40_s50_strip", 5.94, 2.50],
	},
	"apartment_12x12": {
		"wall": "wall_ashlar_a",
		"w": 0.0, "d": 0.0, "nx": 3,
		"door": ["wall_ashlar_door_m", "door_plank_m"],
		"roof": ["roof_gable40_s50_end", "roof_gable40_s50_strip", 5.94, 2.87],
	},
	"shop_12x6": {
		"wall": "wall_ashlar_a",
		"w": 0.0, "d": 0.0, "nx": 4,
		"door": ["shopfront_shutter_a", 0.0],
		"roof": ["roof_gable40_s50_end", "roof_gable40_s50_strip", 5.94, 2.50],
	},
}


# 24-12: أي طرف من القطعة أعلى؟ (عشان السقف يطلع Λ مش V) — بقراءة رؤوس الميش نفسها.
func _piece_high_at_maxz(n: Node3D) -> bool:
	var y_lo := 0.0
	var y_hi := 0.0
	var c := 0.0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null or m.get_surface_count() == 0:
			continue
		var arr: Array = m.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var xf: Transform3D = (mi as MeshInstance3D).global_transform
		var zc := 0.0
		for v in vs:
			zc += v.z
		zc = zc / float(maxi(1, vs.size()))
		for v in vs:
			var g: Vector3 = xf * v
			if v.z > zc:
				y_hi += g.y
				c += 1.0
			else:
				y_lo += g.y
	if c <= 0.0:
		return true
	return (y_hi / c) > (y_lo / maxf(1.0, float(c)))


# 24-12: تركيب بالمقاطع — كل حيطة بتتملى بلاطات على طول المقطع بالظبط (مفيش فرجة).
func _asm_shot() -> void:
	print("ASM enter t_ms=", Time.get_ticks_msec())
	# 24-12 (دمج): --asm بيبدأ من السبلاش قبل ما اللاعب يتولد — بنستناه
	var _w0 := 0
	while player == null and _w0 < 3000:
		await get_tree().process_frame
		_w0 += 1
	print("ASM player_waited=", _w0, " frames player=", player != null)
	if player == null:
		return
	var base: Vector3 = player.global_position
	var empty_spot := Vector3.ZERO
	var best := -1.0
	for gx in 24:
		for gz in 24:
			var px: float = -200.0 + float(gx) * 17.0
			var pz: float = -200.0 + float(gz) * 17.0
			var dmin := 1e9
			for hs in house_spots:
				var dd: float = Vector2(px - hs.x, pz - hs.z).length()
				if dd < dmin:
					dmin = dd
			if dmin > best:
				best = dmin
				empty_spot = Vector3(px, 0.0, pz)
	print("ASM empty_spot=", empty_spot.snapped(Vector3(0.1, 0.1, 0.1)), " nearest_house_m=", snappedf(best, 0.1), " houses=", house_spots.size())
	if player != null:
		player.set_process(true)
		print("ASM player_process=on")
	var keys := ["small_house_6x6", "apartment_12x12", "shop_12x6"]
	for ai in keys.size():
		var key: String = keys[ai]
		var spec: Dictionary = ASM2[key]
		var w: float = 0.0
		var d: float = 0.0
		var wall_name: String = spec["wall"]
		var camf: Vector3 = -player.cam.global_transform.basis.z
		camf.y = 0.0
		camf = camf.normalized()
		var side_v := Vector3(-camf.z, 0.0, camf.x)
		var origin: Vector3 = player.global_position + camf * 16.0 + side_v * (float(ai) * 22.0 - 22.0)
		origin.y = height_at(origin.x, origin.z)
		print("ASM dir cam_forward=", camf.snapped(Vector3(0.01, 0.01, 0.01)), " origin=", origin.snapped(Vector3(0.1, 0.1, 0.1)), " player=", player.global_position.snapped(Vector3(0.1, 0.1, 0.1)))
		var root := Node3D.new()
		add_child(root)
		root.global_position = origin
		# المقاس من القطعة نفسها: عرض الشريحة وعمقها مقاسين من AABB الميش، والفراغات على الموديول
		var psp: PackedScene = load("res://models/buildings/" + str(spec["roof"][1]) + ".glb")
		if psp != null:
			var probe0: Node3D = psp.instantiate()
			root.add_child(probe0)
			var ps0 := _tree_aabb(probe0)
			probe0.queue_free()
			var nxp: int = int(spec.get("nx", 3))
			w = float(nxp) * ps0.size.x - 0.6
			d = ps0.size.z - 0.6
		var placed := 0
		var wall_top := 0.0
		var segs := [
			[Vector3(-w * 0.5, 0, d * 0.5), Vector3(w * 0.5, 0, d * 0.5)],
			[Vector3(-w * 0.5, 0, -d * 0.5), Vector3(w * 0.5, 0, -d * 0.5)],
			[Vector3(-w * 0.5, 0, -d * 0.5), Vector3(-w * 0.5, 0, d * 0.5)],
			[Vector3(w * 0.5, 0, -d * 0.5), Vector3(w * 0.5, 0, d * 0.5)],
		]
		var door_w := 1.25
		var front_z: float = d * 0.5
		var floors: int = int(spec.get("floors", 1))
		var floor_h := 0.0
		for fl in floors:
			var yoff := Vector3(0.0, floor_h * float(fl), 0.0)
			for si in segs.size():
				var a0: Vector3 = segs[si][0]
				var b0: Vector3 = segs[si][1]
				var runs: Array = [[a0, b0]]
				if si == 0:
					# الحيطة الأمامية: فرجتين مقطوعتين بالباب — الفرجة = عرض الباب بالظبط
					runs = [
						[Vector3(-w * 0.5, 0, front_z), Vector3(-door_w * 0.5, 0, front_z)],
						[Vector3(door_w * 0.5, 0, front_z), Vector3(w * 0.5, 0, front_z)],
					]
				for run in runs:
					var ra0: Vector3 = run[0]
					var rb1: Vector3 = run[1]
					var ln: float = ra0.distance_to(rb1)
					var n: int = maxi(1, int(round(ln / 2.5)))
					var seg_len: float = ln / float(n)
					var dir: Vector3 = (rb1 - ra0).normalized()
					var rot_y: float = rad_to_deg(atan2(dir.x, dir.z)) - 90.0
					for pi in n:
						var ctr: Vector3 = ra0 + dir * (seg_len * (float(pi) + 0.5))
						var nm: String = wall_name
						var pn: PackedScene = load("res://models/buildings/" + nm + ".glb")
						if pn == null:
							continue
						var wn: Node3D = pn.instantiate()
						root.add_child(wn)
						wn.set_meta("pname", nm)
						wn.rotation_degrees.y = rot_y
						wn.global_position = root.global_position + ctr + yoff
						var wa := _tree_aabb(wn)
						# البلاطة المتدورة ٩٠° طولها على محورها Z مش X
						if absf(rot_y) > 45.0:
							wn.scale.z = seg_len / maxf(0.01, wa.size.z)
						else:
							wn.scale.x = seg_len / maxf(0.01, wa.size.x)
						wa = _tree_aabb(wn)
						var wtgt: Vector3 = root.global_position + ctr + yoff
						wn.global_position += Vector3(wtgt.x - wa.get_center().x, root.global_position.y - wa.position.y, wtgt.z - wa.get_center().z)
						wa = _tree_aabb(wn)
						wall_top = maxf(wall_top, wa.end.y - root.global_position.y)
						placed += 1
			# الباب: بيتحط في الفرجة بالظبط، وعرضه بيتظبط على ١٫٢٥ م
			if fl == 0:
				floor_h = wall_top
			if fl == 0:
				var door_name: String = str(spec["door"][0])
				var pd: PackedScene = load("res://models/buildings/" + door_name + ".glb")
				var door_node: Node3D = null
				if pd != null:
					door_node = pd.instantiate()
					root.add_child(door_node)
					door_node.set_meta("pname", door_name)
					var da := _tree_aabb(door_node)
					if da.size.x > 0.01:
						door_node.scale.x = door_w / da.size.x
					da = _tree_aabb(door_node)
					if da.size.y > 0.01 and wall_top > 0.5:
						door_node.scale.y = wall_top / da.size.y
					da = _tree_aabb(door_node)
					door_node.global_position += Vector3(root.global_position.x - da.get_center().x, root.global_position.y - da.position.y, root.global_position.z + front_z - da.get_center().z)
					placed += 1
				# الضلفة: باب حقيقي في الفرجة، بمقاسه الطبيعي مش ممدود
				var leaf_name: String = str(spec["door"][1]) if (spec["door"] as Array).size() > 1 else ""
				if leaf_name != "":
					var pl: PackedScene = load("res://models/buildings/" + leaf_name + ".glb")
					if pl != null:
						var lf: Node3D = pl.instantiate()
						root.add_child(lf)
						lf.set_meta("pname", leaf_name)
						var la := _tree_aabb(lf)
						if la.size.x > 0.01:
							lf.scale.x = door_w / la.size.x
						la = _tree_aabb(lf)
						lf.global_position += Vector3(root.global_position.x - la.get_center().x, root.global_position.y - la.position.y, root.global_position.z + front_z - la.get_center().z)
						placed += 1
				# قياس فرجة الباب: من AABB الحيطة المركّبة نفسها — يمين وشمال
				var gap_l := -1e9
				var gap_r := 1e9
				var door_top_g := -1e9
				for mi6 in root.find_children("*", "MeshInstance3D", true, false):
					var mm6: Mesh = (mi6 as MeshInstance3D).mesh
					if mm6 == null:
						continue
					var a6: AABB = (mi6 as MeshInstance3D).global_transform * mm6.get_aabb()
					var pn6 := ""
					var par6 := (mi6 as MeshInstance3D).get_parent()
					while par6 != null:
						if par6.has_meta("pname"):
							pn6 = str(par6.get_meta("pname"))
							break
						par6 = par6.get_parent()
					if pn6 == door_name:
						door_top_g = maxf(door_top_g, a6.end.y)
						continue
					if a6.position.z > root.global_position.z + front_z - 0.6 and a6.size.y > 1.0:
						var lx0: float = a6.position.x - root.global_position.x
						var lx1: float = a6.end.x - root.global_position.x
						if lx1 <= 0.0:
							gap_l = maxf(gap_l, lx1)
						elif lx0 >= 0.0:
							gap_r = minf(gap_r, lx0)
				if gap_l > -1e8 and gap_r < 1e8:
					print("ASM door %s gap_mm=%.0f door_w_mm=%.0f door_top_above_wall_mm=%.0f" % [key, (gap_r - gap_l) * 1000.0, door_w * 1000.0, (door_top_g - (root.global_position.y + wall_top)) * 1000.0])
		var roof_root := Node3D.new()
		root.add_child(roof_root)
		var roof_name_end: String = str(spec["roof"][0])
		var roof_name_strip: String = str(spec["roof"][1])
		var ps2: PackedScene = load("res://models/buildings/" + roof_name_strip + ".glb")
		if ps2 == null:
			return
		var probe: Node3D = ps2.instantiate()
		roof_root.add_child(probe)
		var pa := _tree_aabb(probe)
		var st_sz: Vector3 = pa.size
		probe.queue_free()
		# مقاس من الميش نفسه: الشريحة سقف جملون كامل — ريدج في نص الـZ والطنف على الطرفين.
		# يبقى: عمق المبنى = عمق الشريحة − ٠٫٦ (بروز ٠٫٣٠ من الجهتين)، والعرض = عدد × عرض الشريحة − ٠٫٦.
		var wt_glob0: float = root.global_position.y + wall_top
		var nx: int = maxi(1, int(round((w + 0.6) / maxf(0.01, st_sz.x))))
		for ix in nx:
			var sn: Node3D = ps2.instantiate()
			roof_root.add_child(sn)
			sn.set_meta("pname", roof_name_strip)
			var xs: float = -w * 0.5 - 0.3 + st_sz.x * (float(ix) + 0.5)
			var sa := _tree_aabb(sn)
			var sc := sa.get_center()
			sn.global_position += Vector3(root.global_position.x + xs - sc.x, wt_glob0 - sa.position.y, root.global_position.z - sc.z)
			placed += 1
		var pe: PackedScene = load("res://models/buildings/" + roof_name_end + ".glb")
		if pe != null:
			for ex in [-1.0, 1.0]:
				var en: Node3D = pe.instantiate()
				roof_root.add_child(en)
				en.set_meta("pname", roof_name_end)
				en.rotation_degrees.y = 0.0 if ex > 0.0 else 180.0
				var ea := _tree_aabb(en)
				var ec := ea.get_center()
				var ex_c: float = w * 0.5 + 0.30 - ea.size.x * 0.5
				en.global_position += Vector3(root.global_position.x + ex * ex_c - ec.x, wt_glob0 - ea.position.y, root.global_position.z - ec.z)
				placed += 1
		var ra4 := _tree_aabb(roof_root)
		print("ASM roof %s building_m=(%.2f,%.2f) roof_m=(%.2f,%.2f) overhang_m=(%.2f,%.2f) strips=%d rise_m=%.2f" % [key, w, d, ra4.size.x, ra4.size.z, (ra4.size.x - w) * 0.5, (ra4.size.z - d) * 0.5, nx, st_sz.y])
		var wt_glob: float = root.global_position.y + wall_top
		for pass_i in 2:
			var rb0 := 1e9
			var wt0 := -1e9
			for mi5 in root.find_children("*", "MeshInstance3D", true, false):
				var mm5: Mesh = (mi5 as MeshInstance3D).mesh
				if mm5 == null:
					continue
				var a5: AABB = (mi5 as MeshInstance3D).global_transform * mm5.get_aabb()
				var pn5 := ""
				var par5 := (mi5 as MeshInstance3D).get_parent()
				while par5 != null:
					if par5.has_meta("pname"):
						pn5 = str(par5.get_meta("pname"))
						break
					par5 = par5.get_parent()
				if pn5.begins_with("roof_"):
					rb0 = minf(rb0, a5.position.y)
				else:
					wt0 = maxf(wt0, a5.end.y)
			if rb0 < 1e8 and wt0 > -1e8:
				roof_root.global_position.y += wt0 - rb0
		var b := _tree_aabb(root)
		print("ASM name=%s pieces=%d target_m=(%.1f,%.1f) final_m=(%.2f,%.2f,%.2f)" % [key, placed, w, d, b.size.x, b.size.y, b.size.z])
		var roof_bot_g := 1e9
		var wall_top_g := -1e9
		for mi3 in root.find_children("*", "MeshInstance3D", true, false):
			var mm3: Mesh = (mi3 as MeshInstance3D).mesh
			if mm3 == null:
				continue
			var a3: AABB = (mi3 as MeshInstance3D).global_transform * mm3.get_aabb()
			var pn3 := ""
			var par3 := (mi3 as MeshInstance3D).get_parent()
			while par3 != null:
				if par3.has_meta("pname"):
					pn3 = str(par3.get_meta("pname"))
					break
				par3 = par3.get_parent()
			if pn3.begins_with("roof_"):
				roof_bot_g = minf(roof_bot_g, a3.position.y)
			else:
				wall_top_g = maxf(wall_top_g, a3.end.y)
		if roof_bot_g < 1e8 and wall_top_g > -1e8:
			print("ASM gap %s roof_bottom_y=%.3f wall_top_y=%.3f gap_mm=%.0f" % [key, roof_bot_g, wall_top_g, (roof_bot_g - wall_top_g) * 1000.0])
		# 24-12 (main): كل تركيبة بتتكتب ملف بيانات — القطع + إزاحاتها + الدور + المقاس
		var pcs: Array = []
		for mi7 in root.find_children("*", "Node3D", true, false):
			if not mi7.has_meta("pname"):
				continue
			var n7: Node3D = mi7
			var rel: Vector3 = n7.global_position - root.global_position
			pcs.append({
				"piece": str(n7.get_meta("pname")),
				"pos_m": [snappedf(rel.x, 0.01), snappedf(rel.y, 0.01), snappedf(rel.z, 0.01)],
				"rot_y_deg": snappedf(n7.rotation_degrees.y, 0.1),
				"scale": [snappedf(n7.scale.x, 0.001), snappedf(n7.scale.y, 0.001), snappedf(n7.scale.z, 0.001)],
			})
		var bj := _tree_aabb(root)
		var out := {
			"id": key,
			"module_m": 2.87,
			"floors": int(spec.get("floors", 1)),
			"floor_height_m": snappedf(floor_h, 0.01),
			"footprint_m": [snappedf(w, 0.01), snappedf(d, 0.01)],
			"total_m": [snappedf(bj.size.x, 0.01), snappedf(bj.size.y, 0.01), snappedf(bj.size.z, 0.01)],
			"roof_overhang_m": [0.30, 0.30],
			"door_gap_mm": 1250,
			"pieces_count": pcs.size(),
			"pieces": pcs,
		}
		var f7 := FileAccess.open("res://data/buildings/" + key + ".json", FileAccess.WRITE)
		if f7 != null:
			f7.store_string(JSON.stringify(out, "  "))
			f7.close()
			print("ASM json %s pieces=%d floors=%d file=data/buildings/%s.json" % [key, pcs.size(), int(spec.get("floors", 1)), key])
		var cc2 := b.get_center()
		var camx := Camera3D.new()
		get_tree().root.add_child(camx)
		camx.fov = 62.0
		# الكادر من الشارع: الكاميرا قصاد واجهة الباب (+Z) مش على الجنب
		var dist2: float = maxf(b.size.x, b.size.z) * 1.45 + 5.0
		camx.global_position = Vector3(cc2.x, origin.y + b.size.y * 0.58, origin.z + d * 0.5 + dist2)
		camx.look_at(Vector3(cc2.x, origin.y + b.size.y * 0.42, origin.z))
		await get_tree().process_frame
		camx.make_current()
		await _drawn_frame()
		print("ASM camcheck current=", get_viewport().get_camera_3d() == camx, " cam=", camx.global_position.snapped(Vector3(0.1,0.1,0.1)), " target=", cc2.snapped(Vector3(0.1,0.1,0.1)))
		var im := get_viewport().get_texture().get_image()
		im.save_png("/workspace/shots/asm4_%s.png" % key)
		print("ASM shot=", key)
		camx.queue_free()
		for i in 2:
			await get_tree().process_frame


func _tree_aabb(root: Node3D) -> AABB:
	var bb := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mm: Mesh = (mi as MeshInstance3D).mesh
		if mm == null:
			continue
		var a: AABB = (mi as MeshInstance3D).global_transform * mm.get_aabb()
		bb = a if first else bb.merge(a)
		first = false
	return bb

# ٢٦-١٢ (main ١٠:٢١): بوابة الفريمات — `--shots` بيحفظ ٣ فريمات + لقطة قريبة للشخصية
# من نفس الكوميت، قبل أي نشر. المسار /workspace/shots.
var _shots_done := false
func _shots_runner() -> void:
	if _shots_done or not OS.get_cmdline_user_args().has("--shots"):
		return
	_shots_done = true
	var _dir := "/workspace/shots"
	DirAccess.make_dir_recursive_absolute(_dir)
	await get_tree().create_timer(3.0).timeout
	await _drawn_frame()
	var img := get_viewport().get_texture().get_image()
	img.save_png(_dir + "/gate_1_menu.png")
	print("SHOT menu saved ", img.get_size())
	# ٥ ثواني بعد بدء الماتش = السقوط الحر
	await get_tree().create_timer(5.0).timeout
	await _drawn_frame()
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(_dir + "/gate_2_falling.png")
	print("SHOT falling saved ", img2.get_size())
	# على الأرض: نستنى لحد ما اللاعب يهدأ رأسيًا
	var _p = null
	for _w in 60:
		await get_tree().create_timer(1.0).timeout
		if player != null and absf(player.velocity.y) < 0.6:
			break
	await _drawn_frame()
	var img3 := get_viewport().get_texture().get_image()
	img3.save_png(_dir + "/gate_3_ground.png")
	print("SHOT ground saved ", img3.get_size())
	print("SHOTS_DONE dir=", _dir)


# 28-12: فريم مرسوم فعليًا لو فيه شاشة، وفريم عادي في الـheadless.
# من غيرها أي await على frame_post_draw بيقف للأبد في الـheadless (مفيش رسم = مفيش إشارة)
# والتحميل كله بيتجمّد عند ٣-٤٪ معالج — السبلاش ما بيتشالش واللعبة ما بتوصلش للمباراة.
func _drawn_frame() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw



func _menu3d_world() -> void:
		# ٢٩-١٢: اللوبي القديم كان أسود — منيوه بيبني عالم صحرا 3D. بنبني المنيو
		# ونخفي واجهته بس (Control) ونسيب الـ3D، وبعدها نحط lobby_flat فوقه.
		var _mw = load("res://scripts/menu.gd").new()
		_mw.name = "MenuWorld"
		add_child(_mw)
		for _c in _mw.get_children():
			if _c is Control or _c is CanvasLayer:
				(_c as Node).visible = false
		# ٢٩-١٢: بطل menu.gd (3D) كان بيظهر ورا بطل اللوبي ⇒ يتشال من الكادر
		var _mh = _mw.get("hero")
		if _mh != null and _mh is Node3D:
			(_mh as Node3D).visible = false
			print("FLATLOBBY menu_hero_hidden=", (_mh as Node).name)
		print("FLATLOBBY world=menu.gd hidden_ui=", _mw.get_child_count())
		var _lf0 = load("res://scripts/lobby_flat.gd").new()
		_lf0.name = "LobbyFlat"
		add_child(_lf0)
		# ٢٩-١٢: Control تحت Node مش بياخد مقاس — لازم يتحدد صريح.
		_lf0.size = Vector2(get_viewport().get_visible_rect().size)
		_lf0.position = Vector2.ZERO
		print("FLATLOBBY only=1")
		# ٢٩-١٢: بطل menu.gd بيتبني بعد فريم ⇒ نشيله بعد فريم، مش في نفس اللحظة
		for _i in 20:
			await get_tree().process_frame
		var _hid := 0
		for _h in _mw.find_children("*", "Node", true, false):
			if _h is Node3D:
				var _sp := str((_h as Node3D).scene_file_path)
				# ٢٩-١٢: أي عقدة فيها Skeleton3D = شخصية، مش ديكور عالم. العالم مباني بس.
				var _is_char := (_h as Node).has_meta("src_glb") or _sp.contains("pharaoh")
				if not _is_char and (_h as Node).find_children("*", "Skeleton3D", true, false).size() > 0:
					_is_char = true
				if _is_char:
					(_h as Node3D).visible = false
					_hid += 1
					print("FLATLOBBY hid=", (_h as Node).name, " sp=", _sp)
		print("FLATLOBBY hid_total=", _hid, " nodes=", _mw.find_children("*", "Node", true, false).size())
		# شرط تشغيل: --nodeprobe فقط — بيطبع أي Node3D فيه ميش جوه عالم المنيو.
		if OS.get_cmdline_user_args().has("--nodeprobe"):
			for _h2 in _mw.find_children("*", "Node", true, false):
				if _h2 is Node3D and (_h2 as Node3D).visible:
					var _mi := 0
					for _m in (_h2 as Node).find_children("*", "MeshInstance3D", true, false):
						_mi += 1
					if _mi > 0:
						print("NODEPROBE name=", (_h2 as Node).name, " sp=", (_h2 as Node3D).scene_file_path, " mi=", _mi, " pos=", (_h2 as Node3D).global_position)


func _lobby_flat_only() -> void:
	var _lf0 = load("res://scripts/lobby_flat.gd").new()
	_lf0.name = "LobbyFlat"
	add_child(_lf0)
	_lf0.size = Vector2(get_viewport().get_visible_rect().size)
	_lf0.position = Vector2.ZERO
	print("FLATLOBBY only=1 world=none")

# ٣٠-١٢ (main): مسبار الطيارة والكاميرا — --planeprobe
# الكوادر بتتحفظ في /tmp/run-out عشان تطلع في الـartifact.
func _planeprobe() -> void:
	var _t := 0.0
	var _frames := 0
	var _last := -1.0
	var _shot1 := false
	var _shot7 := false
	while _frames < 1800:
		await get_tree().process_frame
		_frames += 1
		_t += get_process_delta_time()
		if player == null or not is_instance_valid(player):
			continue
		if _t - _last < 0.5:
			continue
		_last = _t
		var _vp: Vector2 = get_viewport().get_visible_rect().size
		var _aspect: float = _vp.x / maxf(_vp.y, 1.0)
		var _gap: float = player.cam.global_position.distance_to(player.global_position + Vector3(0, 1.8, 0))
		var _back: Vector3 = player.cam.global_transform.basis.z
		_back.y = 0.0
		if _back.length() < 0.01:
			_back = Vector3(0, 0, 1)
		_back = _back.normalized()
		var _hp: Vector3 = player.global_position + Vector3(0, 1.8, 0)
		var _q := PhysicsRayQueryParameters3D.create(_hp, _hp + _back * 6.0, 1, [player.get_rid()])
		var _hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_q)
		var _clear: float = 6.0 if not _hit.has("position") else _hp.distance_to(_hit["position"])
		# ٣٠-١٢ (طلب main): t ده من بداية المسبار. plane_time ده من _plane_t0_ms
		# (player.gd:744) وده اللي PLANE_MAX_SEC=8.0 بيتقاس عليه. الاتنين لازم يظهروا.
		print("PLANE t=%.1f plane_time=%.1f y=%.1f air=%s rig_visible=%s plane=%s" % [
			_t, float(player.plane_time), player.global_position.y, player.air, str(player.rig.visible),
			("yes" if (plane != null and plane.visible) else "no")])
		# ٣٠-١٢: الساعة اللي قفلت مرحلة الطيارة — plane_time من GameClock (ساعة حقيقية)
		# وprobe_t من delta_time (بيتقص عند سقف الفيزيك). وby= بيقول أي شرط ضرب.
		var _px: float = (plane.global_position.x if plane != null else 0.0)
		print("PLANEDBG probe_t=%.1f plane_time=%.1f plane_x=%.1f drop_x=%.1f max_sec=%.1f" % [
			_t, float(player.plane_time), _px, (HALF - 30.0), float(player.PLANE_MAX_SEC)])
		print("CAMGAP value=%.2f clear_len=%.2f aspect=%.2f fpp=%s rig_visible=%s" % [
			_gap, _clear, _aspect, str(player.first_person), str(player.rig.visible)])
		if not _shot1 and _t >= 1.0:
			_shot1 = true
			_plane_shot("/tmp/run-out/plane_t1.png")
		if not _shot7 and _t >= 7.0:
			_shot7 = true
			_plane_shot("/tmp/run-out/plane_t7.png")
		if player.air != "plane" and _t > 2.0:
			var _pt: float = float(player.plane_time)
			var _px2: float = (plane.global_position.x if plane != null else 0.0)
			var _by := "other"
			if _pt >= float(player.PLANE_MAX_SEC):
				_by = "max_sec"
			elif plane != null and _px2 > HALF - 30.0:
				_by = "x"
			print("PLANEPROBE drop probe_t=%.1f plane_time=%.1f plane_x=%.1f by=%s air=%s rig_visible=%s" % [
				_t, _pt, _px2, _by, player.air, str(player.rig.visible)])
			await get_tree().process_frame
			await get_tree().process_frame
			_plane_shot("/tmp/run-out/plane_drop.png")
			break
	print("PLANEPROBE done frames=%d t=%.1f" % [_frames, _t])
	get_tree().quit()


func _plane_shot(path: String) -> void:
	var _img := get_viewport().get_texture().get_image()
	if _img == null:
		print("PLANESHOT null=", path)
		return
	var _err := _img.save_png(path)
	print("PLANESHOT saved=", path, " size=", _img.get_size(), " err=", _err)

# ---------- PHYSBENCH: محرك الفيزيا اللي شغال فعلاً + زمنه ----------
# ٣٠-١٢ (main): «الإعداد موجود» مش دليل. السطر ده بيتطبع في كل رن من جوه اللعبة
# نفسها: اسم المحرك المقروء من إعدادات المشروع وقت التشغيل، وعدد أجسام الفيزيا،
# ومتوسط زمن خطوة الفيزيا على ٦٠ خطوة حقيقية.
func _physbench() -> void:
	# ٢-١-٢٠٢٧ (main): الرقم القديم كان متعارض مع الساعة — 60 خطوة فيزيا «٤١٧ مللي للخطوة»
	# يعني 25 ث، واللوج بيقول إنهم خلصوا في ~1.7 ث. فبنطبع الزمن الحقيقي جانب الرقم،
	# والفرق بينهم هو اللي يقول الوحدة غلط ولا لأ.
	var _w0 := Time.get_ticks_usec()
	var sum := 0.0
	var n := 0
	for _i in 60:
		await get_tree().physics_frame
		sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		n += 1
	var _wall_ms := float(Time.get_ticks_usec() - _w0) / 1000.0
	var bodies := 0
	for b in get_tree().get_root().find_children("*", "RigidBody3D", true, false):
		bodies += 1
	print("PHYSBENCH engine=", ProjectSettings.get_setting("physics/3d/physics_engine", "GodotPhysics3D"),
		" frames=", n, " avg_ms=", snappedf(sum / float(maxi(1, n)) * 1000.0, 0.01),
		" rigid_bodies=", bodies, " phys_ticks=", Engine.physics_ticks_per_second,
		" wall_ms=", snappedf(_wall_ms, 0.01), " wall_ms_per_step=", snappedf(_wall_ms / float(maxi(1, n)), 0.01))
