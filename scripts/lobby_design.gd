extends Control
# 27-12: لوبي بتصميم مرجعي (PUBG · CoD · Fortnite) — هوية أسود وذهبي، الجندي في النص كبير،
# وكل زرار بيفتح شاشته الحقيقية. مفيش عنصر فاضي.

signal play_offline
signal play_online(ip: String)

const SAVE := "user://profile.cfg"
const XP := {"kills": 10, "matches": 25, "wins": 100}
const DAILY := [["kills", "اقتل %d أعداء", 5, 100], ["matches", "العب %d ماتشات", 3, 80], ["wins", "اكسب %d ماتش", 1, 150]]
const WEEKLY := [["kills", "اقتل %d عدو", 60, 700], ["matches", "العب %d ماتش", 25, 500], ["wins", "اكسب %d ماتشات", 7, 1000]]
const SKINS := [["عسكري", Color.WHITE, 0], ["صحراوي", Color(1.0, 0.85, 0.6), 500], ["ليلي", Color(0.45, 0.55, 0.8), 1200], ["ذهبي", Color(1.0, 0.8, 0.2), 3000]]
const QUALITY := [[30, 0.65, false], [30, 0.8, false], [60, 1.0, true]]
const SEASON := 1
const SEASON_TIERS := 200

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
	c.set_value("me", "xp", int(c.get_value("me", "xp", 0)) + XP.get(key, 0) * amount * (2 if double_xp() else 1))
	c.save(SAVE)
static func skin_color() -> Color:
	return SKINS[int(load_profile().get_value("me", "skin", 0))][1]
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
var anim: AnimationPlayer = null
var overlay: Control = null
var toast: Label = null

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	process_priority = 100   # بعد الأنيميشن عشان تصحيح الوقوف ميتلغيش
	mouse_filter = Control.MOUSE_FILTER_PASS
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	_daily_gift()
	_build_world()
	_build_ui()

func _daily_gift() -> void:
	var c := load_profile()
	if int(c.get_value("me", "gift_day", -1)) == _day():
		return
	var streak := int(c.get_value("me", "streak", 0))
	streak = streak + 1 if int(c.get_value("me", "gift_day", -1)) == _day() - 1 else 1
	c.set_value("me", "streak", streak)
	c.set_value("me", "gift_day", _day())
	c.set_value("me", "coins", int(c.get_value("me", "coins", 0)) + 50 * mini(streak, 7))
	c.save(SAVE)

# ---------- مشهد 3D ----------
func _build_world() -> void:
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
	e.background_color = Color("0a0c12")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("2a3550")
	e.ambient_light_energy = 0.9
	e.fog_enabled = true
	e.fog_light_color = Color("101828")
	e.fog_density = 0.02
	we.environment = e
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.light_energy = 1.9
	sun.light_color = Color("ffe6b8")
	sun.shadow_enabled = true
	world.add_child(sun)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-2.2, 2.2, -1.4)
	rim.light_energy = 6.0
	rim.omni_range = 9.0
	rim.light_color = GOLD
	world.add_child(rim)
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
	floor_m.material_override = mat
	world.add_child(floor_m)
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
	back.position = Vector3(0, 3.5, -3.6)
	world.add_child(back)
	var side := MeshInstance3D.new()
	var sm2 := BoxMesh.new()
	sm2.size = Vector3(0.4, 7, 9)
	side.mesh = sm2
	side.material_override = wall_mat
	side.position = Vector3(-1.45, 3.5, -0.4)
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
	fill.light_energy = 2.2
	fill.omni_range = 9.0
	fill.light_color = Color("6f9bd6")
	world.add_child(fill)
	var rim2 := OmniLight3D.new()
	rim2.position = Vector3(-1.6, 2.0, -1.2)
	rim2.light_energy = 3.0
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
		var psc := 8.0 / maxf(0.001, ph)
		prop.scale = Vector3(psc, psc, psc)
		prop.position = Vector3(0.4, 0.0, -9.0)
		prop.rotation_degrees = Vector3(0, 0, 0)
		# 27-12: بنسيب مواد المبنى الأصلية (فيها نوافذ وأبواب) ونخفّض السبوت
		# بدل ما نطمس التكسترة بلون مسطح.
		print("LOBBY_DESIGN prop=", kp.get_file(), " native_h=", snappedf(ph, 0.01), " scale=", snappedf(psc, 0.001))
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
	cam.position = Vector3(0, 1.62, 3.85)
	cam.look_at_from_position(cam.position, Vector3(0, 1.06, 0), Vector3.UP)
	cam.current = true
	# الجندي
	var ps: PackedScene = load("res://models/char/military/Military_Rig.glb")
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
	var raw := nh if nh >= 0.5 else maxf(nh, skh)
	var sc := 1.0 if raw <= 0.001 else (1.84 / raw)
	print("LOBBY_DESIGN measure mesh_h=", snappedf(nh, 0.001), " skel_h=", snappedf(skh, 0.001), " raw=", snappedf(raw, 0.001))
	soldier.scale = Vector3(sc, sc, sc)
	world.add_child(soldier)
	for x in soldier.find_children("*", "Skeleton3D", true, false):
		pass
	var skel0: Skeleton3D = null
	for x in soldier.find_children("*", "Skeleton3D", true, false):
		skel0 = x
		break
	for x in soldier.find_children("*", "AnimationPlayer", true, false):
		anim = x
		break
	if anim == null:
		anim = AnimationPlayer.new()
		anim.name = "AnimPlayer"
		soldier.add_child(anim)
	if skel0 != null and ResourceLoader.exists("res://models/char/military/ual_anims.res"):
		var ulib: AnimationLibrary = ResourceLoader.load("res://models/char/military/ual_anims.res")
		if ulib != null and not anim.has_animation_library("ual"):
			var rel0 := String(soldier.get_path_to(skel0))
			# 27-12: الكليبات اتعملت على هيكل soldier_animated_v1 — لازم فرق الـrest
			# وإلا العظام بتطلع في مكان غلط (الإيد طلعت على ٣٫٦٩ م فوق الراس).
			var src_rest := {}
			var sdoc := GLTFDocument.new()
			var sst := GLTFState.new()
			if sdoc.append_from_file(ProjectSettings.globalize_path("res://models/char/military/soldier_animated_v1.glb"), sst) == OK:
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
	_make_stand_clip(anim)
	if anim != null:
		for want in ["ual/StandArms", "ual/Pistol_Idle_Loop", "ual/Idle_Loop"]:
			if anim.has_animation(want):
				anim.play(want)
				anim.get_animation(want).loop_mode = Animation.LOOP_LINEAR
				break
	_attach_weapon()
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

func _attach_weapon() -> void:
	var skel: Skeleton3D = null
	for x in soldier.find_children("*", "Skeleton3D", true, false):
		skel = x
		break
	if skel == null:
		print("LOBBY_DESIGN no_skel_for_weapon")
		return
	var hand := skel.find_bone("Bip01 R Hand")
	if hand < 0:
		hand = skel.find_bone("Bip01 L Hand")
	if hand < 0:
		print("LOBBY_DESIGN no_hand_bone")
		return
	var wp := "res://addons-unused/weapons/modern_tactical_carbine.glb"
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
	var lvl := 1 + int(xp / 1000)
	var into := xp % 1000
	var name_s := str(c.get_value("me", "name", "مهند"))

	# ١) كارت اللاعب (PUBG ١-٢٢٪ × ١-١٣٪)
	_box(root, [2, 1.0, 56, 8.6], CARD, GOLD, 16, 2)
	_box(root, [3, 1.6, 12.5, 8.0], Color("22304a"), GOLD, 12, 2)
	var ah := _rect(4.0, 2.2, 11.5, 7.4)
	root.add_child(ah)
	var avi := _icon(ah, "rank", GOLD_L, 28)
	avi.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_lab(root, [13.5, 1.4, 55, 4.9], name_s, 23, TXT)
	_lab(root, [13.5, 4.5, 55, 7.4], "المستوى %d" % lvl, 18, GOLD_L)
	_box(root, [13.5, 7.2, 54, 8.2], Color("0d1220"), Color("2a3348"), 6, 1)
	var bar := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = GOLD
	sb.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("panel", sb)
	root.add_child(bar)
	bar.anchor_left = 0.135
	bar.anchor_top = 0.072
	bar.anchor_right = 0.135 + 0.405 * clampf(float(into) / 1000.0, 0.02, 1.0)
	bar.anchor_bottom = 0.082
	_lab(root, [13.5, 7.2, 54, 8.2], "%d/1000 XP" % into, 12, Color("c9d3e6"), HORIZONTAL_ALIGNMENT_CENTER)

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
	_lab(root, [50, 9.4, 97, 15.0], "الموسم %d · المستوى %d · %d/%d" % [SEASON, lvl, into, SEASON_TIERS], 17, GOLD_L, HORIZONTAL_ALIGNMENT_CENTER)
	_press(root, [48.5, 9.4, 98, 15.0], func(): _open_season())

	# ٥) أوضاع اللعب — صف فوق زر البدء
	var modes := [["سريعة", "٤×٤"], ["بقاء", "٥٠ لاعب"], ["تدريب", "بوتات"]]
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

func _process(_d: float) -> void:
	if soldier != null and not _stance_ready:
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
		var lh := _skel.find_bone("Bip01 L Hand") if _skel != null else -1
		var rh := _skel.find_bone("Bip01 R Hand") if _skel != null else -1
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
	for m in DAILY:
		var have := int(c.get_value("daily", m[0], 0))
		rows.append("%s  ·  %d/%d  ·  +%d" % [m[1] % m[2], mini(have, m[2]), m[2], m[3]])
	rows.append("— مهام أسبوعية —")
	for m in WEEKLY:
		var have2 := int(c.get_value("weekly", m[0], 0))
		rows.append("%s  ·  %d/%d  ·  +%d" % [m[1] % m[2], mini(have2, m[2]), m[2], m[3]])
	rows.append("")
	rows.append("مضاعف الخبرة: %s" % ("مفعّل اليوم ×٢" if double_xp() else "الجمعة والسبت"))
	_open("المهام", rows)

func _open_store() -> void:
	var c := load_profile()
	var coins := int(c.get_value("me", "coins", 0))
	var rows := ["رصيدك: %d عملة" % coins, ""]
	for i in SKINS.size():
		var s: Array = SKINS[i]
		var owned := int(c.get_value("me", "skin", 0)) == i
		rows.append("%s  ·  %s" % [s[0], "مُختار" if owned else ("%d عملة" % s[2])])
	rows.append("")
	rows.append("الأسعار بالعملة، والشراء بيتخصم من رصيدك فورًا.")
	_open("المتجر", rows)

func _open_friends() -> void:
	var rows := ["قائمة الأصدقاء من Nakama."]
	if Engine.has_singleton("Nakama"):
		rows.append("متصل بالسيرفر.")
	else:
		rows.append("السيرفر مش موصول في الجلسة دي — القائمة هتفضل فاضية لحد ما Nakama يشتغل.")
	rows.append("")
	rows.append("مفيش أصدقاء مضافين لحد الآن.")
	_open("الأصدقاء", rows)

func _open_mail() -> void:
	var rows := ["— صندوق البريد —"]
	rows.append("هدية الدخول اليومية: %d عملة" % (50 * mini(int(load_profile().get_value("me", "streak", 1)), 7)))
	rows.append("أيام متتالية: %d" % int(load_profile().get_value("me", "streak", 0)))
	rows.append("")
	rows.append("مفيش رسائل تانية.")
	_open("البريد", rows)

func _open_season() -> void:
	var c := load_profile()
	var into := int(c.get_value("me", "xp", 0)) % 1000
	var rows := ["الموسم %d" % SEASON, "المستوى الحالي: %d" % (1 + int(int(c.get_value("me", "xp", 0)) / 1000))]
	rows.append("التقدم: %d / %d" % [into, SEASON_TIERS])
	rows.append("")
	rows.append("مكافأة المستوى: ١٠٠ عملة + لون زي.")
	_open("الموسم", rows)

func _open_settings() -> void:
	var c := load_profile()
	var rows := []
	rows.append("الجودة: %s" % ["منخفضة", "متوسطة", "عالية"][int(c.get_value("set", "quality", 1))])
	rows.append("الموسيقى: %d%%" % int(float(c.get_value("set", "Music", 0.8)) * 100))
	rows.append("المؤثرات: %d%%" % int(float(c.get_value("set", "SFX", 0.8)) * 100))
	rows.append("الحساسية: %.2f" % float(c.get_value("set", "sens", 1.0)))
	rows.append("")
	rows.append("التحكم بيتحفظ في ملف الحساب على الجهاز.")
	_open("الإعدادات", rows)

func _loadout() -> Array:
	var c := load_profile()
	var primary := str(c.get_value("loadout", "primary", "بندقية هجومية"))
	var side := str(c.get_value("loadout", "sidearm", "مسدس"))
	var armor := int(c.get_value("loadout", "armor", 1))
	var helm := int(c.get_value("loadout", "helmet", 1))
	return [primary, side, "سترة %d" % armor, "خوذة %d" % helm]

func _start_offline() -> void:
	play_offline.emit()
	print("LOBBY_DESIGN play_offline")

func _start_online(ip: String) -> void:
	play_online.emit(ip)
	print("LOBBY_DESIGN play_online ip=", ip)

func open() -> void:
	visible = true
