
extends CharacterBody3D

# ٣٠-١٢: أي باقي تايمر أصغر من ملّي ثانية بيتعامل كإنه خلص.
const FIRE_EPS := 0.001
const DiagLog = preload("res://scripts/diag_log.gd")
const TexL = preload("res://scripts/tex_load.gd")

const Rig = preload("res://scripts/rig.gd")
const GameClock = preload("res://scripts/game_clock.gd")

const WEAPONS = {
	# prime = المدى اللي الضرر فيه كامل (المدى الرئيسي)، وبعده الضرر بيقل تدريجياً
	"pistol": {"title": "مسدس", "mag": 15, "dmg": 18.0, "rate": 0.28, "spread": 2.0, "reload": 1.4, "auto": false, "fov": 55.0, "kick": 0.02, "len": 0.5, "prime": 15.0},
	# 23-12 (#23 دفعة 1): 8 بنادق هجومية حقيقية من النوع — أسماء PUBG، أرقام على مقياس اللعبة (ar=23)
	"akm": {"title": "AKM", "mag": 30, "dmg": 47.0, "rate": 0.100, "spread": 1.8, "reload": 2.4, "auto": true, "fov": 48.0, "kick": 0.016, "len": 1.0, "prime": 60.0, "end": 445.0},
	"m416": {"title": "M416", "mag": 30, "dmg": 40.0, "rate": 0.086, "spread": 1.4, "reload": 2.1, "auto": true, "fov": 48.0, "kick": 0.011, "len": 1.0, "prime": 60.0, "end": 445.0},
	"scarl": {"title": "SCAR-L", "mag": 30, "dmg": 40.0, "rate": 0.096, "spread": 1.5, "reload": 2.2, "auto": true, "fov": 48.0, "kick": 0.012, "len": 1.0, "prime": 60.0, "end": 445.0},
	"g36c": {"title": "G36C", "mag": 30, "dmg": 40.0, "rate": 0.086, "spread": 1.5, "reload": 2.1, "auto": true, "fov": 48.0, "kick": 0.011, "len": 1.0, "prime": 60.0, "end": 445.0},
	"qbz95": {"title": "QBZ95", "mag": 30, "dmg": 40.0, "rate": 0.092, "spread": 1.5, "reload": 2.2, "auto": true, "fov": 48.0, "kick": 0.012, "len": 1.0, "prime": 60.0, "end": 445.0},
	"ace32": {"title": "بندقية ACE32", "mag": 30, "dmg": 42.0, "rate": 0.086, "spread": 1.5, "reload": 2.2, "auto": true, "fov": 48.0, "kick": 0.013, "len": 1.0, "prime": 60.0, "end": 445.0},
	"beryl": {"title": "بندقية Beryl M762", "mag": 30, "dmg": 45.0, "rate": 0.086, "spread": 1.7, "reload": 2.4, "auto": true, "fov": 48.0, "kick": 0.015, "len": 1.0, "prime": 60.0, "end": 445.0},
	"mutant": {"title": "بندقية Mk47 Mutant", "mag": 20, "dmg": 49.0, "rate": 0.100, "spread": 1.3, "reload": 2.3, "auto": false, "fov": 48.0, "kick": 0.018, "len": 1.0, "prime": 60.0, "end": 445.0},
	"ar": {"title": "بندقية هجومية", "mag": 30, "dmg": 40.0, "rate": 0.11, "spread": 1.6, "reload": 2.2, "auto": true, "fov": 48.0, "kick": 0.012, "len": 1.0, "prime": 60.0, "end": 445.0},
	"smg": {"title": "رشاش", "mag": 25, "dmg": 17.0, "rate": 0.075, "spread": 2.6, "reload": 1.8, "auto": true, "fov": 55.0, "kick": 0.008, "len": 0.7, "prime": 25.0},
	"sniper": {"title": "قناصة", "mag": 5, "dmg": 85.0, "rate": 1.3, "spread": 0.2, "reload": 3.0, "auto": false, "fov": 18.0, "kick": 0.07, "len": 1.45, "prime": 100.0},
	# 23-12 (main ١١:٠٧): الذخيرة كانت بتتولد في اللوت ومفيش لها مدخل في WEAPONS،
	# فـ give_weapon() كانت بتقع بـ "Invalid access to property or key 'ammo_40mm'".
	# الحل من الجذر: كل نوع ذخيرة بقى له spec كامل، و"ammo_only" بيمنعه يتحط كسلاح.
	"ammo_556": {"title": "ذخيرة ٥٫٥٦ مم", "mag": 30, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_762": {"title": "ذخيرة ٧٫٦٢ مم", "mag": 30, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_9mm": {"title": "ذخيرة ٩ مم", "mag": 30, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_45": {"title": "ذخيرة ٠٫٤٥ مم", "mag": 30, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_12g": {"title": "ذخيرة شوزن", "mag": 12, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_300": {"title": "ذخيرة ٠٫٣٠٠ مم", "mag": 10, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_50": {"title": "ذخيرة ٠٫٥٠ مم", "mag": 10, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_40mm": {"title": "قنبلة ٤٠ مم", "mag": 6, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_60mm": {"title": "قذيفة هاون", "mag": 4, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_arrow": {"title": "سهم", "mag": 12, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_flare": {"title": "صاروخ إشارة", "mag": 3, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
	"ammo_4570": {"title": "ذخيرة ٠٫٤٥–٧٠ مم", "mag": 10, "dmg": 0.0, "rate": 0.1, "spread": 0.0, "reload": 0.0, "auto": false, "fov": 55.0, "kick": 0.0, "len": 0.0, "prime": 1.0, "ammo_only": true},
}
const HEIGHTS = [1.8, 1.25, 0.65]


# الضرر الفعلي على مسافة معينة: كامل لحد المدى الرئيسي، وبعده بيقل تدريجياً
func damage_at(kind: String, meters: float) -> float:
	var spec = WEAPONS[kind]
	var prime: float = max(1.0, float(spec["prime"]))
	if meters <= prime:
		return float(spec["dmg"])
	# 23-12 (main ١١:٢٢): منحنى ببجي — ضرر كامل لحد prime، ونزول خطّي لحد "end".
	# M416 عند ببجي: ٤٠ ضرر، كامل لحد ٦٠ م، وأقل قيمة عند ٤٤٥ م (pubg.wiki.gg/wiki/M416).
	var end_m: float = float(spec.get("end", prime * 4.0))
	if end_m <= prime:
		end_m = prime * 4.0
	var t: float = clamp((meters - prime) / (end_m - prime), 0.0, 1.0)
	var f: float = lerpf(1.0, FALLOFF_FLOOR, t)
	return float(spec["dmg"]) * f
const SPEEDS = [5.6, 4.0, 1.3]        # ٢٦-١٢: وقوف/جري ٥٫٦ · مشي ٤٫٠ (المرجع) · انبطاح ١٫٣
const SPRINT_SPEED = 6.5              # ٢٦-١٢: السبرنت ٦٫٥ م/ث (المرجع)
# معامل الارتداد حسب الوضعية: وقوف ١ · انحناء ٠٫٥ · انبطاح ٠٫٣٣ (زي ببجي)
const RECOIL_STANCE = [1.0, 0.5, 0.33]  # تقديرنا — ببجي بتنشر نسب تغيير بس (باتش 43.1: RPD −١٠٪/−١٧٪/−٢٧٪)، مش أرقام مطلقة
# نسبة الضرر الباقية بعد كل "مدى رئيسي" زيادة، وأقل نسبة ممكنة
const FALLOFF_PER_PRIME = 0.22
const FALLOFF_FLOOR = 0.5
var GRAVITY: float = 22.0  # من data/zone_modes.json (physics.gravity)

func _init() -> void:
	var _f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if _f != null:
		var _d = JSON.parse_string(_f.get_as_text())
		if _d is Dictionary and _d.has("physics") and _d["physics"].has("gravity"):
			GRAVITY = float(_d["physics"]["gravity"])

var game
var rig
var shape_node
var capsule
var sound
# 28-12 (main): صحة البوت ١٣٠ — اللاعب لسه ١٠٠ (بيتحدد في setup_player).
var hp = 100.0
var max_hp = 100.0
var armor = 0.0
# 22-12: دروع وخوذ بثلاث درجات — كل درجة نسبة تقليل مختلفة
var armor_lvl := 0
var helmet_lvl := 0
var helmet_durability := 0.0
const ARMOR_REDUCE := [0.0, 0.30, 0.40, 0.55]  # ببجي: ٤٠/٢٨/٢٤/١٨ ⇒ ٠٫٧٠/٠٫٦٠/٠٫٤٥


func bag_cap() -> int:
	return BAG_CAP[clampi(bag_lvl, 0, 3)]


func bag_used() -> int:
	var u: int = int(medkits) * MEDKIT_COST
	for k in reserve:
		u += int(reserve[k])
	return u


func bag_fits(units: int) -> bool:
	return bag_used() + units <= bag_cap()
var medkits = 0
# 22-12: علاج متدرج — ضمادة · إسعاف · عدة طبية
var heals := {"bandage": 0, "firstaid": 0, "medkit": 0}
const HEAL_SPEC := {
	"bandage": {"hp": 15.0, "cast": 2.0, "cap": 75.0, "title": "ضمادة"},
	"firstaid": {"hp": 40.0, "cast": 4.0, "cap": 100.0, "title": "إسعاف"},
	"medkit": {"hp": 100.0, "cast": 6.0, "cap": 100.0, "title": "عدة طبية"},
}
var last_hit_head := false
var heal_left := 0.0
var heal_kind := ""
# 22-12: شنطة بثلاث سعات — وحدة السعة: رصاصة = 1، علاج = 20
var bag_lvl := 0
# 22-12: سكوبات — 1 نقطة حمرا · 2 سكوب 2x · 3 سكوب 4x (مضاعف الزوم)
var scope_lvl := 0

# ===== ارتداد السلاح (بند ٨٠): كل طلقة بترفع التصويب بمقدار من جدول السلاح،
# وبيرجع بالتدريج، والوضعية بتقلّله زي ببجي (وقوف ١ · قرفصاء ٠٫٥ · زحف ٠٫٣٣).
const RECOIL_DEG_PER_KICK := 40.0
const RECOIL_RISE_DPS := 900.0
const RECOIL_RECOVER_DPS := 22.0
var recoil_deg := 0.0
var recoil_peak := 0.0
var _recoil_idle := 0.0

# ===== إنعاش الزميل (بند ٢٣): الزميل المنهار يتنعش لو زميله قريب منه.
const REVIVE_RANGE_M := 2.5
const REVIVE_SECONDS := 5.0
var revive_left := 0.0
var team := -1          # ٣٠-١٢: إسناد الفريق من main (FFA لو team = رقم الفرد)
var revive_target = null
var _revive_tick_log := 0
# 27-12: كل المؤقتات بقت مواعيد على الساعة الحقيقية (game_clock.gd) بدل delta.
# المتغيرات القديمة (reload_left/cooldown/heal_left/down_timer/revive_left) فاضلة زي ما هي
# عشان الواجهة والشبكة بيقروا منها — بس قيمتها بقت محسوبة من الموعد.
var _down_until_ms := 0
var _heal_until_ms := 0
var _reload_until_ms := 0
var _cooldown_until_ms := 0
var _revive_until_ms := 0
var _recoil_mark_ms := 0
var _recoil_tick_ms := 0
const SCOPE_ZOOM := [1.0, 1.15, 1.8, 3.2]
const BAG_CAP := [120, 120, 200, 300]
const MEDKIT_COST := 20
var dead = false
var stance = 0
var yaw = 0.0
var pitch = 0.0
var aiming = false
var weapon = "pistol"
var clips = {"pistol": 15}
var reserve = {"pistol": 60}
var cooldown = 0.0
var reload_left = 0.0
var kills = 0
var air = "ground"
var chute_mesh
var puppet = false
var net_pos = Vector3.ZERO


func set_puppet_stance(s: int):
	if s != stance:
		stance = s
		capsule.height = HEIGHTS[s]
		shape_node.position.y = HEIGHTS[s] / 2.0


func puppet_tick(delta: float):
	if dead:
		rig.animate(delta, 0.0, stance, 0.0, true)
		return
	var old = global_position
	var far = old.distance_to(net_pos) > 12.0
	global_position = net_pos if far else old.lerp(net_pos, min(1.0, delta * 12.0))
	rotation.y = yaw
	rig.visible = air != "plane"
	chute_mesh.visible = air == "chute"
	var moved = global_position - old
	# 27-12: game.player بيبقى null عند العميل قبل ما اللاعب يتولد ⇒ كل بوت كان بيرمي خطأ كل فريم.
	if game != null and game.player != null and is_instance_valid(game.player):
		rig.lod_skip = global_position.distance_to(game.player.global_position) > 45.0
	else:
		rig.lod_skip = true
	rig.animate(delta, 0.0 if far else Vector2(moved.x, moved.z).length() / delta, stance, pitch, false)



# مظلة بـ12 فص بلونين متبادلين + خامة قماش
static func _chute_canopy(team: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gores := 12
	var rings := 7
	# 22-12: المظلة كانت أكبر من الشخصية بمرتين — بقت بنسبة واقعية
	var r_max := 1.30
	var drop := 0.92
	var c_a := Color(0.94, 0.94, 0.91)
	var c_b := team.lightened(0.10)
	for g in gores:
		var a0 := TAU * float(g) / float(gores)
		var a1 := TAU * float(g + 1) / float(gores)
		var col := c_a if g % 2 == 0 else c_b
		for j in rings - 1:
			var t0 := float(j) / float(rings - 1)
			var t1 := float(j + 1) / float(rings - 1)
			var r0 := r_max * sin(t0 * PI * 0.5)
			var r1 := r_max * sin(t1 * PI * 0.5)
			var y0 := -drop * t0 * t0
			var y1 := -drop * t1 * t1
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p01 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p10 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var u0 := float(g) / float(gores)
			var u1 := float(g + 1) / float(gores)
			for tri in 2:
				var vtx := [p00, p10, p11] if tri == 0 else [p00, p11, p01]
				var uvs := [Vector2(u0, t0), Vector2(u0, t1), Vector2(u1, t1)] if tri == 0 else [Vector2(u0, t0), Vector2(u1, t1), Vector2(u1, t0)]
				for k in 3:
					st.set_color(col)
					st.set_uv(uvs[k])
					st.add_vertex(vtx[k])
	st.generate_normals()
	return st.commit()

func setup(owner_game, uniform: Color, blocky_idx: int = -1):
	game = owner_game
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(55)
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = HEIGHTS[0]
	shape_node = CollisionShape3D.new()
	shape_node.shape = capsule
	shape_node.position.y = HEIGHTS[0] / 2.0
	add_child(shape_node)
	rig = Rig.new()
	rig.blocky = blocky_idx   # -١ = العسكري القديم، ٠..١٧ = شخصية Kenney
	add_child(rig)
	rig.build(uniform)
	# 23-12: كل ميش الشخصية على طبقة إضاءة خاصة (٤) عشان ضوء التعبئة يضربها هي بس
	for _m in rig.find_children("*", "MeshInstance3D", true, false):
		if _m.mesh != null:
			_m.layers = 1 | 8
	_tag_layers_later.call_deferred()
	# ٢٦-١٢ (طلب main: نداءات الرسم): ظل الشخصية البعيدة مش باين أصلًا فمش محتاج نداء رسم.
	# المسافة مقاسة من الكاميرا: طول الشخصية ١٫٨٤ م ⇒ على ٣٩٠ بكسل ارتفاع شاشة
	# px = ١٫٨٤ × ١٩٥ / (d × tan(fov/2)) — عند ٢٥ م ≈ ٢٠ بكسل، أقل من ظل باين.
	var _slt := Timer.new()
	_slt.wait_time = 0.3
	_slt.one_shot = false
	_slt.timeout.connect(_shadow_lod)
	add_child(_slt)
	_slt.start()
	rig.set_long_gun(WEAPONS[weapon]["len"])
	sound = AudioStreamPlayer3D.new()
	sound.max_distance = 160.0
	sound.unit_size = 12.0
	sound.max_polyphony = 4
	sound.position.y = 1.4
	add_child(sound)
	var canopy = _chute_canopy(uniform)
	var cm = StandardMaterial3D.new()
	cm.albedo_texture = TexL.tex("res://textures/chute_fabric.png")
	cm.vertex_color_use_as_albedo = true
	cm.albedo_color = Color(1, 1, 1)
	cm.roughness = 0.85
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.uv1_scale = Vector3(3.0, 3.0, 1.0)
	chute_mesh = MeshInstance3D.new()
	chute_mesh.mesh = canopy
	chute_mesh.material_override = cm
	chute_mesh.position.y = 4.0
	chute_mesh.visible = false
	add_child(chute_mesh)

	# 24-12: شلت ١٢ ضلع BoxMesh — كانت أطول من القبة (٢.٠٥م) فبتطلع فوق السطح
	# وبره الحرف. القبة أصلًا ١٢ فص بلونين متبادلين، فالضلوع تكرار + ١٢ draw call.
	# حبال التعليق: ٦ حبال من حرف المظلة لكتف اللاعب
	var line_mat = StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.85, 0.86, 0.88)
	var lines := 6
	for i in lines:
		var a: float = TAU * float(i) / float(lines)
		var from := Vector3(cos(a) * 1.30, -0.92, sin(a) * 1.30)
		var to := Vector3(cos(a) * 0.30, -2.95, sin(a) * 0.30)
		var mid := (from + to) * 0.5
		var d := to - from
		var ln = CylinderMesh.new()
		ln.top_radius = 0.025
		ln.bottom_radius = 0.025
		ln.height = d.length()
		ln.radial_segments = 5
		var lmi = MeshInstance3D.new()
		lmi.mesh = ln
		lmi.material_override = line_mat
		lmi.position = mid
		lmi.basis = Basis(Quaternion(Vector3.UP, d.normalized()))
		chute_mesh.add_child(lmi)
	chute_mesh.rotation_degrees = Vector3(7, 0, 4)


func set_stance(wanted: int):
	if wanted == stance or dead:
		return
	if wanted < stance:
		var rise = HEIGHTS[wanted] - HEIGHTS[stance]
		if test_move(global_transform, Vector3(0, rise, 0)):
			return
	stance = wanted
	capsule.radius = 0.3
	capsule.height = HEIGHTS[stance]
	shape_node.position.y = HEIGHTS[stance] / 2.0
	# بعد تغيير الوضعية: ممنوع الجسم يغرق في الأرض (كان بيحصل بعد هبوط من ارتفاع)
	if game and game.has_method("height_at"):
		var g: float = game.height_at(global_position.x, global_position.z)
		if global_position.y < g:
			global_position.y = g


func eye_position() -> Vector3:
	return global_position + Vector3(0, HEIGHTS[stance] - 0.18, 0)


func aim_direction() -> Vector3:
	return Basis.from_euler(Vector3(pitch + deg_to_rad(recoil_deg), yaw, 0)) * Vector3.FORWARD


func add_recoil(kind: String) -> void:
	var kick := float(WEAPONS[kind].get("kick", 0.0))
	var mult: float = RECOIL_STANCE[clampi(stance, 0, 2)]
	recoil_peak = minf(12.0, recoil_peak + kick * RECOIL_DEG_PER_KICK * mult)
	_recoil_idle = 0.0
	_recoil_mark_ms = GameClock.now_ms()


func tick_recoil(_delta: float) -> void:
	# 27-12: الزمن من الساعة الحقيقية — الارتداد مش بيتغير لو الجهاز بطيء.
	if _recoil_tick_ms == 0:
		_recoil_tick_ms = GameClock.now_ms()
	var wd := GameClock.elapsed_s(_recoil_tick_ms)
	_recoil_tick_ms = GameClock.now_ms()
	recoil_deg = move_toward(recoil_deg, recoil_peak, RECOIL_RISE_DPS * wd)
	# الرجوع بيبدأ بعد ١٢٠ مللي من آخر طلقة — أثناء الرشقة الارتداد بيتراكم زي ببجي.
	_recoil_idle = GameClock.elapsed_s(_recoil_mark_ms)
	if _recoil_idle > 0.12:
		recoil_peak = move_toward(recoil_peak, 0.0, RECOIL_RECOVER_DPS * wd)


# ٣٠-١٢ (عيب ١٩): زر الإنعاش كان بيضيع صامت لأن action("revive") مكانش موجود،
# وstart_revive كانت متعمولة بصفر نداء. دي أقرب زميل منهار في المتناول.
func revive_candidate() -> Node:
	if game == null or not game.get("fighters"):
		return null
	var best = null
	var bd := 1e9
	for f in game.fighters:
		if f == null or f == self or not is_instance_valid(f):
			continue
		if not bool(f.get("downed")):
			continue
		# ٣٠-١٢: الإنعاش للزميل بس — الفرق بقت موجودة، فالخصم المنهار مش هدف.
		if game != null and bool(game.get("teams_active")) and int(f.get("team")) != team:
			continue
		if bool(f.get("dead")):
			continue
		var d: float = global_position.distance_to((f as Node3D).global_position)
		if d <= REVIVE_RANGE_M and d < bd:
			bd = d
			best = f
	return best


func start_revive(who) -> bool:
	if who == null or not is_instance_valid(who):
		return false
	if not bool(who.get("downed")):
		return false
	if global_position.distance_to(who.global_position) > REVIVE_RANGE_M:
		return false
	revive_target = who
	revive_left = REVIVE_SECONDS
	_revive_until_ms = GameClock.until(REVIVE_SECONDS)
	print("REVIVE_START who=", who.name, " secs=", REVIVE_SECONDS, " dist=", snappedf(global_position.distance_to(who.global_position), 0.1))
	return true


func tick_revive(_delta: float) -> bool:
	if revive_target == null:
		return false
	if not is_instance_valid(revive_target) or not bool(revive_target.get("downed")):
		revive_target = null
		revive_left = 0.0
		_revive_until_ms = 0
		return false
	revive_left = GameClock.remaining_s(_revive_until_ms)
	if revive_left > 0.0:
		_revive_tick_log += 1
		if _revive_tick_log % 30 == 1:
			print("REVIVE_TICK who=", revive_target.name, " left_s=", snappedf(revive_left, 0.1))
		return false
	revive_target.downed = false
	revive_target.down_timer = 0.0
	revive_target.hp = 40.0
	print("TEAMMATE_REVIVED by=", name, " who=", revive_target.name, " hp=", revive_target.hp)
	print("REVIVE_DONE by=", name, " who=", revive_target.name, " downed=0 hp=", revive_target.hp)
	revive_target = null
	return true


func give_weapon(kind: String):
	var spec = WEAPONS[kind]
	# ٢٩-١٢: السلاح كان بياخد ذخيرته من غير ما يسأل الشنطة — عشان كده شفنا
	# used=532 على cap=120. السعة بقت تتحكم في كل زيادة، مش الالتقاط بس.
	if not clips.has(kind):
		clips[kind] = spec["mag"]
		reserve[kind] = mini(spec["mag"] * 3, _bag_room())
	else:
		reserve[kind] = int(reserve.get(kind, 0)) + mini(spec["mag"] * 2, _bag_room())


func _bag_room() -> int:
	return maxi(0, bag_cap() - bag_used())


func equip(kind: String):
	if WEAPONS.has(kind) and WEAPONS[kind].get("ammo_only", false):
		return
	if clips.has(kind) and kind != weapon:
		weapon = kind
		reload_left = 0.0
		_reload_until_ms = 0
		cooldown = 0.25
		_cooldown_until_ms = GameClock.until(0.25)
		rig.set_long_gun(WEAPONS[kind]["len"])


# ===== جسر أزرار الـHUD (قايمة هوندا): كانت الأزرار بتنادي `p.action(...)`
# والدالة مش موجودة أصلًا ⇒ أزرار ميتة وقت الضغط. هنا كل زر بيوصّل للفعل الحقيقي.
var grenade_aiming := false
var downed := false
var down_timer := 0.0

func action(what: String) -> void:
	match what:
		"grenade_aim":
			grenade_aiming = true
		"grenade":
			grenade_aiming = false
			if game != null and game.has_method("throw_grenade"):
				game.throw_grenade(self)
				_buzz(30, "grenade")
		"reload":
			start_reload()
		"heal":
			heal()
		"revive":
			revive()
		"bag":
			# 23-12 (بند ٤): شاشة الحقيبة — بندلّها على الـHUD.
			if game != null and game.hud != null:
				game.hud.bag_open = not game.hud.bag_open
		"jump":
			# اللاعب عنده want_jump في player.gd؛ الوحدة الأساسية مش محتاجة قفزة.
			if "want_jump" in self:
				set("want_jump", true)
			elif has_method("try_jump"):
				call("try_jump")
		"aim":
			aiming = not aiming
		"swap", "weapon", "more":
			cycle_weapon()
		_:
			print("ACTION_UNKNOWN ", what)


func revive() -> void:
	if not downed:
		return
	downed = false
	down_timer = 0.0
	_down_until_ms = 0
	hp = 40.0
	Sfx.revive_done(global_position)
	print("REVIVED hp=", hp)


func cycle_weapon() -> void:
	var keys: Array = WEAPONS.keys()
	var i: int = keys.find(weapon)
	if i < 0:
		i = 0
	weapon = str(keys[(i + 1) % keys.size()])
	if game != null and self == game.player:
		Sfx.weapon_swap()
	print("WEAPON_SWAP ", weapon, " clip=", clips[weapon], " reserve=", reserve[weapon])


func start_reload():
	var spec = WEAPONS[weapon]
	if reload_left <= 0.0 and clips[weapon] < spec["mag"] and reserve[weapon] > 0:
		reload_left = spec["reload"]
		_reload_until_ms = GameClock.until(spec["reload"])
		Sfx.play("weapons/mag_out", global_position, -2.0)
		print("HUD reload=ok key=R mag=", spec["mag"], " have=", clips[weapon], " secs=", spec["reload"])


func heal_count() -> int:
	return int(heals["bandage"]) + int(heals["firstaid"]) + int(heals["medkit"])


func pick_heal() -> String:
	if hp < float(HEAL_SPEC["bandage"]["cap"]) and int(heals["bandage"]) > 0:
		return "bandage"
	if hp < 100.0 and int(heals["firstaid"]) > 0:
		return "firstaid"
	if hp < 100.0 and int(heals["medkit"]) > 0:
		return "medkit"
	return ""


func heal():
	if dead or heal_left > 0.0:
		return
	var kind := pick_heal()
	if kind == "":
		return
	heal_kind = kind
	heal_left = float(HEAL_SPEC[kind]["cast"])
	_heal_until_ms = GameClock.until(float(HEAL_SPEC[kind]["cast"]))
	medkits = heal_count()
	Sfx.heal_start(kind, global_position)


func _tick_heal(_delta: float):
	if heal_left <= 0.0:
		return
	heal_left = GameClock.remaining_s(_heal_until_ms)
	if heal_left > 0.0:
		return
	var spec: Dictionary = HEAL_SPEC[heal_kind]
	if int(heals[heal_kind]) > 0:
		heals[heal_kind] = int(heals[heal_kind]) - 1
		if Net.is_authority():
			hp = minf(float(spec["cap"]), hp + float(spec["hp"]))
		else:
			Net.ask_heal.rpc_id(1)
	medkits = heal_count()
	heal_kind = ""
	Sfx.heal_done(global_position)


func tick_weapon(delta: float):
	# ===== الإنعاش: عدّاد ٣٠ ثانية، وبعدها موت فعلي =====
	if downed:
		down_timer = GameClock.remaining_s(_down_until_ms)
		if down_timer <= 0.0:
			downed = false
			_down_until_ms = 0
			dead = true
			collision_layer = 0
			chute_mesh.visible = false
			print("DOWNED_EXPIRED")
			if game != null:
				game.on_death(self, null)
			return
	_tick_heal(delta)
	tick_recoil(delta)
	tick_revive(delta)
	cooldown = GameClock.remaining_s(_cooldown_until_ms)
	# ٣٠-١٢ (main): باقي الميكروثانية بيتقرأ كـ0.0 في اللوج ويمنع الطلقة —
	# نفس اللي شفناه في FIRE_REJECT cd=0.0. أي باقي أصغر من ملّي ثانية = خلص.
	if cooldown < FIRE_EPS:
		cooldown = 0.0
		_cooldown_until_ms = 0
	if reload_left > 0.0:
		reload_left = GameClock.remaining_s(_reload_until_ms)
		if reload_left < FIRE_EPS:
			reload_left = 0.0
		if reload_left <= 0.0:
			_reload_until_ms = 0
			var take = min(WEAPONS[weapon]["mag"] - clips[weapon], reserve[weapon])
			clips[weapon] += take
			reserve[weapon] -= take
			if take > 0:
				Sfx.play("weapons/mag_in", global_position, -2.0)
				Sfx.play("weapons/reload_end", global_position, -5.0)


# target_point: النقطة اللي بنصوّب عليها
func try_fire(target_point: Vector3, extra_spread: float = 0.0) -> bool:
	# بند ٢١: نبضة قصيرة مع كل طلقة — أقوى مع القناصة.
	_buzz(18 if weapon != "sniper" else 40, "fire")
	if dead or air != "ground" or cooldown > FIRE_EPS or reload_left > FIRE_EPS:
		# ٢٤-١٢: قياس سبب رفض الطلقة — بدل التخمين.
		# ٣٠-١٢: بأربع خانات عشرية — عشان الباقي الصغير يبان مش يتقري 0.0.
		if Perf.verbose: print("FIRE_REJECT air=", air, " dead=", dead, " cd=%.4f" % cooldown, " reload=%.4f" % reload_left)
		return false
	if clips[weapon] <= 0:
		if self == game.player:
			Sfx.dry_fire()
		start_reload()
		return false
	var spec = WEAPONS[weapon]
	clips[weapon] -= 1
	if Perf.verbose: print("SHOT ", weapon, " clip=", clips[weapon], "/", spec["mag"])
	add_recoil(weapon)
	cooldown = spec["rate"]
	_cooldown_until_ms = GameClock.until(spec["rate"])
	var spread = spec["spread"] + extra_spread
	if aiming:
		spread *= 0.35
	if stance == 1:
		spread *= 0.7
	elif stance == 2:
		spread *= 0.5
	# 28-12 (main): الطلقة كانت بتطلع من العين والكاميرا شايفة نقطة أوطى/أعلى منها،
	# فالرصاص كان بيروح في الأرض. الطلقة بقت من الماسورة ناحية اللي الكاميرا شايفاه.
	var from = eye_position()
	var _mz: Node3D = null
	if rig != null and rig.get("muzzle") != null:
		_mz = rig.muzzle
	if _mz != null and is_instance_valid(_mz):
		var _mp: Vector3 = _mz.global_position
		var _qb := PhysicsRayQueryParameters3D.create(eye_position(), _mp, 1, [get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(_qb).is_empty():
			from = _mp
	var dir = (target_point - from).normalized()
	if recoil_deg > 0.0:
		var right_axis := dir.cross(Vector3.UP)
		if right_axis.length() > 0.001:
			dir = dir.rotated(right_axis.normalized(), deg_to_rad(recoil_deg))
	var side = dir.cross(Vector3.UP).normalized()
	var up = side.cross(dir).normalized()
	var r = deg_to_rad(spread)
	dir = (dir + side * randf_range(-r, r) + up * randf_range(-r, r)).normalized()
	var query = PhysicsRayQueryParameters3D.create(from, from + dir * 500.0, 3, [get_rid()])
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	# 28-12 (main ٨:٣٥): تشخيص كل طلقة — أول نود بيلمسه الشعاع، ومن أي نقطة طلعت.
	if self == game.player and OS.get_cmdline_user_args().has("--shotdiag"):
		print("SHOT_DIAG from=", from, " dir=", dir, " first=", (str(hit["collider"].name) if hit else "none"),
			" is_char=", (hit != null and hit["collider"].has_method("take_damage")),
			" end=", (hit["position"] if hit else from + dir * 500.0),
			" recoil_deg=", snappedf(recoil_deg, 0.01), " spread_deg=", snappedf(rad_to_deg(spread), 0.01),
			" aim_err_deg=", snappedf(rad_to_deg((target_point - from).angle_to(dir)), 0.01),
			" pitch_deg=", snappedf(rad_to_deg(atan2(dir.y, Vector2(dir.x, dir.z).length()) - atan2((target_point - from).y, Vector2((target_point - from).x, (target_point - from).z).length())), 0.01),
			" yaw_deg=", snappedf(rad_to_deg(Vector2(dir.x, dir.z).angle_to(Vector2((target_point - from).x, (target_point - from).z))), 0.01))
	var end = from + dir * 200.0
	if hit:
		end = hit["position"]
		var victim = hit["collider"]
		if victim.has_method("take_damage"):
			var head = victim.stance < 2 and end.y - victim.global_position.y > HEIGHTS[victim.stance] - 0.35
			if Net.is_authority():
				var dist = from.distance_to(end)
				var _dmg: float = damage_at(weapon, dist)
				# 28-12 (main): أول ٦٠ ثانية البوتات أضعف — ضرر ٤٠٪.
				if game != null and self != game.player and float(game.match_time) < 60.0:
					_dmg *= 0.4
				# 28-12 (main): البوت ضد البوت نص الضرر — البوتات تعيش دقيقة قبل ما تموت.
				if game != null and self != game.player and victim != game.player:
					_dmg *= 0.35
				victim.take_damage(_dmg * (2.0 if head else 1.0), self, false, head)
				# ٢٩-١٢: ضرر اللاعب بيتجمّع لشاشة النتيجة (ضرر ٢١٠٠ في الكادر القديم).
				if game != null and self == game.player:
					game.dmg_dealt += _dmg * (2.0 if head else 1.0)
			else:
				Net.hit.rpc_id(1, game.fighters.find(victim), head)
			game.spawn_impact(end, Color(0.7, 0.05, 0.05))
			if self == game.player:
				game.hud.mark_hit(head)
		else:
			game.spawn_impact(end, Color(0.75, 0.68, 0.55))
	rig.kick()
	# 24-12: البوتات بتضرب وسلاحها ملهوش muzzle (rig موجود وmuzzle=nil) — كان بيولّد
	# آلاف الأخطاء في الفريم وبيوقف التشغيل. بنستخدم فوهة الجسم كبديل.
	var muzzle: Node3D = null
	if rig != null and rig.get("muzzle") != null:
		muzzle = rig.muzzle
	if muzzle != null:
		game.spawn_shot(muzzle.global_position, end)
		if Net.mode == "client":
			Net.shot.rpc_id(1, muzzle.global_position, end)
		elif Net.online():
			Net.fx.rpc(muzzle.global_position, end, game.fighters.find(self))
	Sfx.weapon_fire(weapon, muzzle.global_position if muzzle != null else from, self == game.player)
	return true


# ===== بند ٢١ (قايمة هوندا): اهتزاز الهاتف =====
# بند ٢١ كان ناقص تمامًا: مفيش أي `vibrate_handheld` في المشروع.
# الاهتزاز بيتنادى محليًا بس على جهاز اللاعب (مش شبكة)، وبيتقفل من الإعدادات.
static var haptics_on := true
var _haptic_last_ms := 0

# 27-12 (main): حدّ اهتزاز عالمي مشترك — العداد القديم كان لكل نسخة،
# فـ٣٠ بوت = ٣٠ حد مستقل. ١٥٠ مللي = ٦ اهتزازات/ثانية كحد أقصى على الجهاز.
static var _buzz_last_global: int = 0

func _buzz(ms: int, what: String) -> void:
	if not haptics_on:
		return
	if not OS.has_feature("mobile"):
		return
	# 27-12 (main): البوتات كانت بتهزّ جهاز اللاعب من معركة هو مش شايفها.
	# الاهتزاز للاعب بس.
	if self != game.player:
		return
	var now := Time.get_ticks_msec()
	if now - _haptic_last_ms < 45:
		return
	if now - _buzz_last_global < 150:
		return
	_haptic_last_ms = now
	_buzz_last_global = now
	Input.vibrate_handheld(ms)
	if OS.get_cmdline_user_args().has("--hapticsdbg"):
		print("HAPTIC ", what, " ms=", ms)


func take_damage(amount: float, attacker, ignore_armor: bool = false, head: bool = false):
	# ٣٠-١٢ (عيب الفريق): لو الفرق شغالة والضارب من نفس الفريق — الضربة مبتتحسبش.
	if attacker != null and attacker != self and game != null and bool(game.get("teams_active")) \
			and int(attacker.get("team")) == team and team >= 0:
		print("FFACHECK blocked=1 shooter=", attacker.name, " target=", name, " team=", team, " dmg=", snappedf(amount, 0.1))
		return
	if dead or not Net.is_authority():
		return
	if not ignore_armor:
		var lvl: int = helmet_lvl if head else armor_lvl
		var pool: float = helmet_durability if head else armor
		if lvl > 0 and pool > 0.0:
			var red: float = ARMOR_REDUCE[clampi(lvl, 0, 3)]
			var absorbed: float = minf(pool, amount * red)
			if head:
				helmet_durability = maxf(0.0, helmet_durability - absorbed)
			else:
				armor = maxf(0.0, armor - absorbed)
			amount -= absorbed
	hp -= amount
	if self == game.player:
		_buzz(45 if amount < 20.0 else 80, "hurt")
		if amount > 0.0:
			Sfx.hurt(amount >= 20.0)
			# ٢٩-١٢: موديول الاهتزاز (٢١) — نداء واحد، الأرقام في data/haptics.json
			if amount > 0.0:
				Haptics.fire("hit_taken")
	last_hit_head = head
	# 22-12: أرقام الضرر وعلامة الإصابة — بتتنادى من مسار الطلق الحقيقي
	if attacker != null and attacker != self and game != null and game.hud != null and attacker == game.player:
		var killed_now: bool = hp <= 0.0
		game.hud.hit_number(amount, head, killed_now)
		if killed_now:
			Haptics.fire("kill")
	if rig:
		rig.flash()
	on_hurt(attacker)
	if hp <= 0.0:
		hp = 0.0
		# ===== الإنعاش (قايمة هوندا): الضربة القاتلة بتحوّل اللاعب لـ«منهار» أولًا
		# لمدة ٣٠ ثانية — بيقدر يزحف ويستنى إنعاش — وبعدها يموت. البوتات بتموت عادي.
		if self == game.player and not downed:
			downed = true
			down_timer = 30.0
			_down_until_ms = GameClock.until(30.0)
			print("DOWNED timer=", down_timer)
			Sfx.flat("gameplay/downed")
			game.hud.say("انهرت! عندك ٣٠ ثانية")
			return
		dead = true
		downed = false
		collision_layer = 0
		chute_mesh.visible = false
		var _dn := "none"
		if attacker != null:
			_dn = str(attacker.name)
		var _dm := -1.0
		if attacker != null and attacker is Node3D:
			_dm = (attacker as Node3D).global_position.distance_to(global_position)
		print("DEATH who=", name, " by=", _dn, " dist_m=", snappedf(_dm, 0.1), " t=", snappedf(float(Time.get_ticks_msec()) / 1000.0, 0.1))
		# ٣٠-١٢: راجدول بعقد المحرك نفسها (PhysicalBoneSimulator3D + PhysicalBone3D) لما الشخصية تموت.
		_ragdoll_die()
		game.on_death(self, attacker)


func on_hurt(_attacker):
	pass


# بيتنادى لو الشخصية لسه في الجو
var _fall_n := 0
var _fall_last_ms := 0


func fall_with_chute(_delta: float, move: Vector3):
	var ground = game.height_at(global_position.x, global_position.z)
	if (air == "fall" and global_position.y - ground < 45.0) or air == "chute":
		open_chute()
	var sink = 9.0 if air == "chute" else 38.0
	# ٢٤-١٢: قياس منحدر السقوط — كل ١٠ فريمات نطبع الارتفاع والزمن عشان نعرف ليه المقيس ٧٫٤ م/ث والمكتوب ٣٨.
	_fall_n += 1
	# 27-12 (main): كل نص ثانية — y و vy و is_on_floor و الأرض تحته. الـ5 ثواني
	# throttle كانت بتخفي معدل النداء الحقيقي.
	var _now_ms := Time.get_ticks_msec()
	if _now_ms - _fall_last_ms >= 500:
		_fall_last_ms = _now_ms
		print("FALLTRACE air=", air, " t_ms=", _now_ms, " y=", snappedf(global_position.y, 0.1),
			" vy=", snappedf(velocity.y, 0.2), " ground_y=", snappedf(ground, 0.1),
			" alt=", snappedf(global_position.y - ground, 0.1),
			" floor=", is_on_floor(), " calls=", _fall_n, " phys_fps=", Engine.physics_ticks_per_second,
			" delta=", snappedf(_delta, 0.0001))
	var glide = 13.0 if air == "chute" else 24.0
	velocity = Vector3(move.x * glide, -sink, move.z * glide)
	var _y0 := global_position.y
	move_and_slide()
	# 28-12 (تقرير التجربة): اللاعب واقف على y=26-28 م والـvy=-9 ⇒ move_and_slide مش بتحرك.
	# بنطبع كل فريم في وضع المظلة: dy والتصادمات اللي بتمنعه.
	if air == "chute":
		var _dy: float = global_position.y - _y0
		if absf(_dy) < 0.001:
			var _cc: int = get_slide_collision_count()
			var _names := ""
			for _i in _cc:
				var _sc := get_slide_collision(_i)
				if _sc != null:
					var _col = _sc.get_collider()
					_names += (String((_col as Node).name) if _col is Node else "?") + "/" + str(_sc.get_normal()) + " "
			print("FALLSTUCK y=", snappedf(global_position.y, 0.01), " dy=", snappedf(_dy, 0.0001),
				" vel=", velocity, " floor=", is_on_floor(), " coll=", _cc, " [", _names, "]",
				" motion=", motion_mode, " phys=", is_physics_processing())
	if air == "chute" and _fall_n % 40 == 0:
		print("FALLSTEP delta=", snappedf(_delta, 0.001), " dy=", snappedf(global_position.y - _y0, 0.001), " vel_y=", snappedf(velocity.y, 0.1), " fps=", Engine.get_physics_frames())
	# 27-12 (main): الهبوط كان مربوط بـheight_at، واللي مش دايماً مطابق للكوليدر
	# الحقيقي (اللاعب وقف على ٠٫٨ م وheight_at قال تحت الصفر ⇒ فضل chute).
	# بقى: الأرضية الحقيقية من رايكاست لتحت، مع is_on_floor وheight_at كاحتياط.
	var _real_gap := 99.0
	var _q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3(0, -3.0, 0))
	_q.exclude = [get_rid()]
	var _hit := get_world_3d().direct_space_state.intersect_ray(_q)
	if not _hit.is_empty():
		_real_gap = global_position.y - float(_hit["position"].y)
	if is_on_floor() or _real_gap <= 0.15 or global_position.y <= ground + 0.1:
		# ٢٤-١٢: قياس زمن الهبوط — بنطبع اللحظة والارتفاع عشان «٧٣ ثانية» تبقى رقم مقيس مش إحساس.
		print("LANDED at_ms=", Time.get_ticks_msec(), " y=", snappedf(global_position.y, 0.1), " was=", air, " who=", name,
			" height_at=", snappedf(ground, 0.1), " real_gap=", snappedf(_real_gap, 0.01), " floor=", is_on_floor())
		air = "ground"
		velocity = Vector3.ZERO
		chute_mesh.visible = false
		var local_landing: bool = game != null and self == game.player
		# 28-12 (main): أول ٦٠ ثانية مش هتعلق على صندوق. اللاعب بياخد البندقية
		# لحظة ما يلمس الأرض لو معاه مسدس بس. الصندوق بيفضل مكانه كحاجة زيادة.
		if local_landing and (weapon == "pistol" or weapon == null):
			give_weapon("ar")
			equip("ar")
			weapon = "ar"
			Sfx.flat("ui/click")
			print("FIRST60_GRANT weapon=ar clips=", clips.get("ar", -1), " reserve=", reserve.get("ar", -1), " at_ms=", Time.get_ticks_msec())
		if local_landing:
			Sfx.enter_scene("landing")
		Sfx.play("land", global_position, -4.0)
		if local_landing:
			Sfx.chute_air(false)
			Sfx.field_start()
			Sfx.announce("start")
			Sfx.enter_scene("gameplay")
			Sfx.score("gameplay")
		# النزول من الطيارة بيسيب الكاميرا مايلة ٢٠° لتحت، فالجسم بيبان نايم في العشب.
		# أول ما نوصل الأرض نرجّع النظر لمستوى الوقوف.
		pitch = -0.06


func open_chute():
	# 28-12 (main): البوتات بتتولد على air = "chute" مباشرةً (bot.gd) وبترجع من هنا
	# فالقبة كانت تفضل مخفية والنازل يبان نقطة سودا. الدالة بقت تقبل الحالتين،
	# والصوت والطبع بيحصلوا مرة واحدة بس (وقت الانتقال من "fall").
	if air != "fall" and air != "chute":
		return
	var _fresh: bool = air == "fall"
	air = "chute"
	if not chute_mesh.visible:
		chute_mesh.visible = true
		print("CHUTE_SHOW who=", name, " y=", snappedf(global_position.y, 0.1), " fresh=", _fresh)
	if not _fresh:
		return
	if game != null and self == game.player:
		Sfx.enter_scene("parachute")
	Sfx.play("gameplay/chute_open", global_position, -2.0)
	if game != null and self == game.player:
		Sfx.chute_air(true)
	print("CHUTE_OPEN at_ms=", Time.get_ticks_msec(), " y=", snappedf(global_position.y, 0.1))


func keep_inside_map():
	var lim = game.HALF - 2.0
	global_position.x = clamp(global_position.x, -lim, lim)
	global_position.z = clamp(global_position.z, -lim, lim)
	var ground = game.height_at(global_position.x, global_position.z)
	if global_position.y < ground - 3.0:
		global_position.y = ground + 1.0


# 22-12 (طلب main ٣ مرات): اللاعب بلون الأرض ومش بيتشاف في نص ثانية.
# ظل بيضاوي تحت القدم — قرص مسطح أسود شفاف، Unshaded، مش بيعمل ظل ولا كوليجن.
var _gshadow: MeshInstance3D = null
# 28-12 (main): ٢٩ ظل = ٢٩ draw call. بقوا MultiMesh واحد بترانسفورم لكل واحد.
static var _sh_mm: MultiMeshInstance3D = null
static var _sh_n := 0
var _sh_idx := -1
const SHADOW_SLOTS := 40


func _hide_shadow() -> void:
	if _sh_idx < 0 or _sh_mm == null or not is_instance_valid(_sh_mm):
		return
	_sh_mm.multimesh.set_instance_transform(_sh_idx, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -500, 0)))

func add_ground_shadow(rad: float = 0.60, alpha: float = 0.60) -> void:
	if _gshadow != null:
		return
	# 24-12 (main): ظل تلامس بتدرّج شعاعي (أسود في النص → شفاف عند الحافة). قرص بلون سادة بيبان ستيكر.
	var g := Gradient.new()
	g.set_color(0, Color(0.0, 0.0, 0.0, 1.0))
	g.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	g.add_point(0.45, Color(0.0, 0.0, 0.0, 0.90))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	# 24-12: QuadMesh مش بيترسم هنا (٠ بكسل في كادر التشخيص) — PlaneMesh بوش FACE_Y زي باقي المشروع
	var q := PlaneMesh.new()
	q.size = Vector2(rad * 2.6, rad * 2.6)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = gt
	m.albedo_color = Color(1, 1, 1, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if OS.get_cmdline_user_args().has("--discdebug"):
		m.albedo_texture = null
		m.albedo_color = Color(1, 0, 1, 1)
	# 28-12: رجعنا لـMeshInstance3D لكل شخصية — الـMultiMesh طلّع اللاعب بلا ظل في اللقطة.
	_gshadow = MeshInstance3D.new()
	_gshadow.mesh = q
	_gshadow.material_override = m
	_gshadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gshadow.basis = Basis.IDENTITY
	if OS.get_cmdline_user_args().has("--nodisc"):
		_gshadow.visible = false
	add_child(_gshadow)
	_sh_idx = -1
	return
	if _sh_mm == null or not is_instance_valid(_sh_mm):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q
		mm.instance_count = SHADOW_SLOTS
		_sh_mm = MultiMeshInstance3D.new()
		_sh_mm.name = "GroundShadows"
		_sh_mm.multimesh = mm
		_sh_mm.material_override = m
		_sh_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var host: Node = game if game != null else get_parent()
		if host == null:
			_sh_mm = null
			return
		host.add_child(_sh_mm)
		_sh_n = 0
		for i in SHADOW_SLOTS:
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -500, 0)))
	if _sh_n >= SHADOW_SLOTS:
		return
	_sh_idx = _sh_n
	_sh_n += 1


# 24-12 (main): ظل تلامس بيتبع القدمين مش أصل الجسم — يختفي في الهوا ويلزق على الأرض بريكاست.
func update_ground_shadow() -> void:
	if _gshadow == null:
		return
	if air != "ground" or dead:
		_gshadow.visible = false
		return
	# 24-12 (main): البيضاوي بيدور مع زاوية الكاميرا كل تريم — ثابت في اتجاهه = صح من زاوية وغلط من تانية
	var yaw := 0.0
	var off := Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var dd := global_position - cam.global_position
		dd.y = 0.0
		if dd.length() > 0.01:
			var dir := dd.normalized()
			yaw = atan2(dir.x, dir.z)
			off = Vector3.ZERO
	var from := global_position + off + Vector3(0, 0.9, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -2.0, 0), 1, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_gshadow.visible = false
		return
	var hp: Vector3 = hit["position"]
	# 24-12 (main): قرص ناعم أفقي (تدرّج شعاعي) — الحواف الحادة هي اللي كانت بتخليه ستيكر، مش اللون
	_gshadow.visible = true
	_gshadow.basis = Basis(Vector3.UP, yaw)
	# 24-12 (قياس): سطح العشب المرئي أعلى من سطح الفيزياء — القرص عند +٠٫٠١٢ كان مدفون (٠ بكسل)،
	# وبيظهر عند +٠٫٠٦. القيمة المقاسة: +٠٫٠٦.
	_gshadow.global_position = Vector3(hp.x, hp.y + 0.06, hp.z)
	if OS.get_cmdline_user_args().has("--discdebug"):
		_gshadow.global_position = Vector3(hp.x, hp.y + 0.06, hp.z)


# 22-12 (طلب main): لون الهدوم بنّي على أرض صفراء-خضراء = تباين ٢٫٤٪. اللاعب لازم يتشاف
# في نص ثانية، فالتلوين بقى جزء من اللعبة مش فلاج قياس. material_override هو اللي بيشتغل
# على أسطح GLB (set_surface_override_material مابيأثرش عليها).
func apply_uniform_tint(col: Color = Color(0.18, 0.30, 0.95)) -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var first = mi.get_active_material(0)
		if first is StandardMaterial3D:
			var ov: StandardMaterial3D = (first as StandardMaterial3D).duplicate()
			ov.albedo_color = col
			mi.material_override = ov
		elif first is ShaderMaterial:
			var sm: ShaderMaterial = (first as ShaderMaterial).duplicate()
			sm.set_shader_parameter("base_color", Color(col.r * 0.5, col.g * 0.5, col.b * 0.5))
			mi.material_override = sm


# ٢٦-١٢: ظل بعيد = نداء رسم على الفاضي. المسافة ٢٥ م مقاسة (٢٠ بكسل طول على ٣٩٠).
const SHADOW_LOD_M := 25.0
var _shadow_on := true

func _shadow_lod() -> void:
	if rig == null or not is_instance_valid(rig):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := global_position.distance_to(cam.global_position)
	var want := d <= SHADOW_LOD_M
	if want == _shadow_on:
		return
	_shadow_on = want
	var mode: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if want else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in rig.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = mode
	print("SHADOW_LOD d=", snappedf(d, 0.1), " cast_shadow_on=", want)


# 23-12: بعض ميش الشخصية بيتولد بعد build — نوسم الطبقة بعد ما الشجرة تخلص
func _tag_layers_later() -> void:
	if rig == null or not is_instance_valid(rig):
		return
	for _m2 in rig.find_children("*", "MeshInstance3D", true, false):
		if _m2.mesh != null:
			_m2.layers = 1 | 8


# ── الراجدول عند الموت ────────────────────────────────────────────────────────
var _ragdoll_sim = null

func _ragdoll_die() -> void:
	if _ragdoll_sim != null and is_instance_valid(_ragdoll_sim):
		return
	if rig == null or not is_instance_valid(rig):
		print("RAGDOLL_GAME char=", name, " bodies=0 reason=no_rig")
		return
	var sk: Skeleton3D = null
	if rig.get("skel") != null:
		sk = rig.skel
	if sk == null or not is_instance_valid(sk):
		print("RAGDOLL_GAME char=", name, " bodies=0 reason=no_skeleton")
		return
	# الأنيميشن بيوقف عشان مايجاذبش العظام الفيزيائية.
	if rig.get("anim") != null and rig.anim is AnimationPlayer:
		(rig.anim as AnimationPlayer).stop()
	_ragdoll_sim = load("res://scripts/ragdoll.gd").attach(sk)
	_ragdoll_sim.physical_bones_start_simulation()
	var bodies := 0
	for c in _ragdoll_sim.get_children():
		if c is PhysicalBone3D:
			bodies += 1
	print("RAGDOLL_GAME char=", name, " bones=", sk.get_bone_count(), " bodies=", bodies,
		" simulating=", _ragdoll_sim.is_simulating_physics(),
		" pos=", snappedf(global_position.x, 0.1), ",", snappedf(global_position.y, 0.1), ",", snappedf(global_position.z, 0.1))
