extends "res://scripts/character.gd"

# 22-12: مسافة الكاميرا للقياس (--camdist=N). -1 = الافتراضي ٦ م.
static var cam_len_override := -1.0
# 23-12 (طلب main ٤:١٠): وضع القياس — الكاميرا تتثبت على الترانسفورم النهائي
# بدون lerp. سبب الضوضاء: cam_follow.position وarm.position وspring_length كلهم
# بيتبعوا بتدريج، فكل لقطة بتتصوّر والكاميرا في نقطة مختلفة من مسارها (فرق وسط
# سطوع ٨-٩ درجات بين تشغيلين متطابقين). في وضع القياس مفيش تدريج خالص.
static var cam_snap := false

# 23-12 (main ١:١١): مرحلة الطيارة ٢٠ ث كانت بتطرد اللاعب — بقت ٥ ث.
# 23-12 (main ٤:٤١): أول كادر من اللعب كان سما فاضية — اللاعب بيفضل ٥ ثواني على ارتفاع
# ١٦٣ متر. بقى ٠٫٨ ثانية عشان العالم يبان من أول لحظة.
const PLANE_MAX_SEC := 8.0  # ٢٤-١٢: كان ٠٫٨ ثانية فمحدش يشوف الطيارة أصلاً
var plane_time := 0.0
var _move_n := 0

var arm
var char_fill_spot: SpotLight3D
var loot_fill_spot
var cam
var _step_t := 0.0
var first_person = false
# 22-12: المركبة اللي بيسوقها
var vehicle = null
# 22-12: قوس رمي القنبلة — نفس فيزياء القنبلة بالظبط
var arc_pts: Array = []
# 22-12: الكور الصفرا كانت قوس القنبلة شغال دايمًا. القوس بقى بيظهر بس وقت تصويب القنبلة
var nade_aim := false
# 22-12: الارتداد المتراكم — بيرجع لوحده بدل ما يفضل التصويب عالي
var recoil_off := 0.0
const RECOIL_RECOVER := 1.1
var want_fire = false
var fire_latched = false
var move_input = Vector2.ZERO
var mouse_sense = 0.0025
const BASE_SENSE := 0.0025
var want_sprint := false
var cam_follow
var view_gun
var sway_yaw := 0.0
var sway_pitch := 0.0
var bob_phase := 0.0
var bob_amount := 0.0
var _grass_t := 0.0


func setup_player(owner_game):
	setup(owner_game, Color(0.20, 0.30, 0.20))
	# كاميرا بتتبع بسلاسة: عقدة وسيطة بتلحق اللاعب بتدريج بدل ما تلزق فيه
	cam_follow = Node3D.new()
	cam_follow.top_level = true
	add_child(cam_follow)
	cam_follow.global_position = global_position
	arm = SpringArm3D.new()
	arm.collision_mask = 1
	arm.margin = 0.2
	arm.spring_length = 4.6
	cam_follow.add_child(arm)
	mouse_sense = BASE_SENSE * float(Settings.sense)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 900.0
	# طبقة ٢٠ محجوزة لمجسمات الظل (الشمس شايفاها، الكاميرا لأ)
	cam.cull_mask = 0xFFFFF & ~(1 << 19)
	arm.add_child(cam)
	cam.current = true
	# 23-12 (قرار main 08:18): ضوء تعبئة على طبقة اللوت بس — سبوت مربوط بالكاميرا.
	# الضوء الاتجاهي مش بيحترم light_cull_mask، فالسبوت هو اللي بيقدر يعزل الطبقة.
	loot_fill_spot = SpotLight3D.new()
	loot_fill_spot.name = "LootFill"
	loot_fill_spot.light_cull_mask = 4
	loot_fill_spot.spot_range = 45.0
	loot_fill_spot.spot_angle = 42.0
	loot_fill_spot.spot_attenuation = 1.0
	loot_fill_spot.light_color = Color(0.92, 0.94, 1.0)
	loot_fill_spot.shadow_enabled = false
	var _loot_off: bool = OS.get_cmdline_user_args().has("--nofill") or OS.get_cmdline_user_args().has("--emis")
	loot_fill_spot.light_energy = 0.0 if _loot_off else 15.0
	cam.add_child(loot_fill_spot)
	# 23-12: تعبئة على طبقة اللاعب (٨) — الشخصية كانت كتلة سودا في وسط الكادر
	char_fill_spot = SpotLight3D.new()
	char_fill_spot.name = "CharFill"
	char_fill_spot.light_cull_mask = 8
	char_fill_spot.spot_range = 12.0
	char_fill_spot.spot_angle = 45.0
	char_fill_spot.spot_attenuation = 1.0
	char_fill_spot.light_color = Color(0.95, 0.96, 1.0)
	char_fill_spot.shadow_enabled = false
	# 23-12 (main ١١:٢٠، حكم مهند على النسخة اللي على تليفونه): «الشخصية سيلويت غامق».
	# السبب مقاس هنا: الضوء ده كان مربوط بالكاميرا وطاقته صفر — يعني مطفّي حرفيًا.
	# الطبقة ٨ (اللاعب) بس، فمش بيلمس العالم ومش بيلمس الظل العام.
	char_fill_spot.light_energy = 0.0 if OS.get_cmdline_user_args().has("--nocharfill") else 5.0
	cam.add_child(char_fill_spot)
	char_fill_spot.position = Vector3(0.0, 0.0, -0.2)
	loot_fill_spot.position = Vector3(0.0, 0.0, -0.2)
	# السلاح اللي بيبان في منظور الأول
	_make_contact_shadow()
	view_gun = Node3D.new()
	cam.add_child(view_gun)
	_build_view_gun("ar")
	if SHOW_VIEW_ARMS:
		_build_view_arms()


const SHOW_VIEW_ARMS := false
var contact_shadow: MeshInstance3D


# ظل تلامس ناعم تحت اللاعب
func _make_contact_shadow():
	var q := PlaneMesh.new()
	q.size = Vector2(1.7, 1.7)
	contact_shadow = MeshInstance3D.new()
	contact_shadow.mesh = q
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength : hint_range(0.0, 1.0) = 0.55;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d) * 2.0;
	float a = smoothstep(1.0, 0.15, r) * strength;
	ALBEDO = vec3(0.0);
	ALPHA = a;
}
"""
	mat.shader = sh
	contact_shadow.material_override = mat
	contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 24-12 (D-00، قرار main): ظلّين لنفس اللاعب غلط دايمًا. الـblob بيتشال خالص لما ظل
	# الشمس شغال (env.gd بيقفل ظل الشمس بـ--noshadow، فالحالتين متطابقتين بالتعريف).
	contact_shadow.visible = OS.get_cmdline_user_args().has("--noshadow") or OS.get_cmdline_user_args().has("--blobforce")
	print("CONTACT_SHADOW visible=", contact_shadow.visible, " (sun_shadow_on=", not OS.get_cmdline_user_args().has("--noshadow"), ")")
	add_child(contact_shadow)


const VIEW_GUN_FILES = {"ar": "AR_m4", "smg": "P90", "pistol": "Pistol", "sniper": "SniperRifle"}
# 22-12: أسلحة Polyy (CC0) — ٢٥ سلاح حديث في models/guns_polyy/full/
const VIEW_GUN_POLYY = {"ar": "modern_tactical_carbine", "smg": "compact_submachine_gun", "pistol": "compact_polymer_pistol", "sniper": "bolt_action_sniper_rifle", "shotgun": "pump_action_shotgun", "lmg": "belt_fed_light_machine_gun"}
# 22-12: أسلحة Polyy هي الافتراضي (أحسن من القديمة). --oldguns يرجّع القديمة.
static var polyy_guns := not OS.get_cmdline_user_args().has("--oldguns")


# إيدين ودراعات في المنظور الأول — مأخوذة من ريج الشخصية نفسه (مش مقطوعة من موديل تاني)
func _build_view_arms():
	var arms_mesh = load("res://models/char/arms.res")
	if arms_mesh == null:
		return
	var ch = load("res://models/char/Male_LongSleeve.glb").instantiate()
	for mi in ch.find_children("*", "MeshInstance3D", true, false):
		mi.mesh = arms_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new()
	cam.add_child(holder)
	holder.add_child(ch)
	holder.position = Vector3(0.0, -0.62, -0.08)
	holder.rotation_degrees = Vector3(0, 180, 0)
	var sk: Skeleton3D = ch.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = null
	for a in ch.find_children("*", "AnimationPlayer", true, false):
		ap = a
		break
	if ap != null:
		var clips: PackedStringArray = ap.get_animation_list()
		if clips.size() > 0:
			ap.play(clips[0])
			ap.speed_scale = 0.0
			ap.seek(0.0, true)
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		if n == "UpperArm.R":
			var qr := Quaternion(Vector3.UP, deg_to_rad(-14.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-58.0))
			sk.set_bone_pose_rotation(b, qr)
		elif n == "LowerArm.R":
			sk.set_bone_pose_rotation(b, Quaternion(Vector3.RIGHT, deg_to_rad(-38.0)))
		elif n == "UpperArm.L":
			sk.set_bone_pose_rotation(b, Quaternion(Vector3.RIGHT, deg_to_rad(-60.0)))
		elif n == "LowerArm.L":
			sk.set_bone_pose_rotation(b, Quaternion(Vector3.RIGHT, deg_to_rad(-70.0)))
	_fit_view_arms.call_deferred(holder, sk)


func _fit_view_arms(holder: Node3D, sk: Skeleton3D):
	await get_tree().process_frame
	if holder == null or not is_instance_valid(holder) or not holder.is_inside_tree():
		return
	var box := AABB()
	var first := true
	var rel: Transform3D = holder.global_transform.affine_inverse() * sk.global_transform
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		if not (n.begins_with("Shoulder") or n.begins_with("UpperArm") or n.begins_with("LowerArm") or n.begins_with("Palm") or n.begins_with("MiddleHand")):
			continue
		var bp: Vector3 = rel * sk.get_bone_global_pose(b).origin
		if first:
			box = AABB(bp, Vector3.ZERO)
			first = false
		else:
			box = box.expand(bp)
	var span: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
	if span <= 0.001:
		return
	# الدراع الحقيقي (من الكتف للمعصم) حوالي 0.60 م
	var sc := 1.0
	holder.scale = Vector3.ONE * sc
	holder.position = Vector3(-0.43, -0.50, -2.26) - box.get_center() * sc
	for b in sk.get_bone_count():
		var n2 := sk.get_bone_name(b)
		if n2 == "Palm.R" or n2 == "Palm.L" or n2 == "Shoulder.R":
			var wp: Vector3 = sk.global_transform * sk.get_bone_global_pose(b).origin
			var cl: Vector3 = cam.global_transform.affine_inverse() * wp
			print("ARMBONE ", n2, " cam_local=", cl)
	print("VIEW_ARMS span=", snappedf(span, 0.01), " scale=", snappedf(sc, 0.001), " box=", box.size)


func equip(kind: String):
	super.equip(kind)
	_build_view_gun(kind)


# يحمّل موديل السلاح المناسب (CC0 من Quaternius) ويظبط مقاسه واتجاهه على محور النظر
func _build_view_gun(kind: String):
	if view_gun == null:
		return
	for c in view_gun.get_children():
		c.queue_free()
	var fname: String = VIEW_GUN_FILES.get(kind, "Rifle")
	var path := "res://models/guns/%s.glb" % fname
	var is_polyy := false
	if polyy_guns and VIEW_GUN_POLYY.has(kind):
		var pp := "res://models/guns_polyy/full/%s.glb" % String(VIEW_GUN_POLYY[kind])
		if ResourceLoader.exists(pp):
			path = pp
			fname = String(VIEW_GUN_POLYY[kind])
			is_polyy = true
	if not ResourceLoader.exists(path):
		return
	# الموديل مربوط بعظام (أجزاء السلاح موزعة على عظام) — نركبه ثم نظبط مقاسه بعد فريم
	var gm = load(path).instantiate()
	var holder := Node3D.new()
	holder.add_child(gm)
	view_gun.add_child(holder)
	if is_polyy:
		for mi in gm.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		print("VIEW_GUN polyy kind=", kind, " file=", fname)
		_fit_view_gun.call_deferred(holder, kind, fname)
		return
	var alb_tex = load("res://textures/guns/gun_detail_alb.png")
	var nor_tex = load("res://textures/guns/gun_detail_nor.png")
	var rgh_tex = load("res://textures/guns/gun_detail_rough.png")
	for mi in gm.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and mi.mesh.get_surface_count() == 1:
			var src = mi.mesh.surface_get_material(0)
			var base_col := Color(0.10, 0.10, 0.11)
			var metal := 0.75
			var rough := 0.45
			if src is BaseMaterial3D:
				base_col = src.albedo_color
				metal = src.metallic
				rough = src.roughness
			var m := StandardMaterial3D.new()
			base_col = base_col.srgb_to_linear()
			var lum := base_col.get_luminance()
			if lum > 0.30:
				base_col = base_col * (0.30 / lum)
			base_col = base_col * 1.6
			m.albedo_color = base_col
			m.albedo_texture = alb_tex
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(3.2, 3.2, 3.2)
			m.metallic = minf(metal, 0.25)
			m.metallic_specular = 0.5
			m.roughness = rough
			m.roughness_texture = rgh_tex
			m.normal_enabled = true
			m.normal_texture = nor_tex
			m.normal_scale = 0.55
			mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fit_view_gun.call_deferred(holder, kind, fname)


func _fit_view_gun(holder: Node3D, kind: String, fname: String):
	await get_tree().process_frame
	if holder == null or not is_instance_valid(holder) or not holder.is_inside_tree():
		return
	var gm: Node3D = holder.get_child(0)
	# وضعية السلاح الحقيقية جوه أنيميشن الاستناد — نوقفها على أول فريم قبل ما نقيس
	for ap in gm.find_children("*", "AnimationPlayer", true, false):
		var clips: PackedStringArray = ap.get_animation_list()
		if clips.size() > 0:
			ap.play(clips[0])
			ap.seek(0.0, true)
			ap.speed_scale = 0.0
		break
	await get_tree().process_frame
	var sk: Skeleton3D = null
	for s2 in gm.find_children("*", "Skeleton3D", true, false):
		sk = s2
		break
	if sk == null:
		_fit_static_gun(holder, gm, kind, fname)
		return
	var box := AABB()
	var first := true
	var rel: Transform3D = holder.global_transform.affine_inverse() * sk.global_transform
	for b in sk.get_bone_count():
		var bp: Vector3 = rel * sk.get_bone_global_pose(b).origin
		if first:
			box = AABB(bp, Vector3.ZERO)
			first = false
		else:
			box = box.expand(bp)
	var longest: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
	if longest <= 0.001:
		return
	var target_len := 0.55
	if kind == "sniper":
		target_len = 0.80
	elif kind == "pistol":
		target_len = 0.30
	var sc := target_len / longest
	gm.scale = Vector3.ONE * sc
	gm.position = -box.get_center() * sc
	# نلف السلاح بمحاذاة الاتجاه الفعلي بين طرفي الهيكل (بيتجنب أي غموض في المحاور)
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var plo := Vector3.ZERO
	var phi := Vector3.ZERO
	var axis_i := 2
	if box.size.x >= box.size.y and box.size.x >= box.size.z:
		axis_i = 0
	elif box.size.y >= box.size.x and box.size.y >= box.size.z:
		axis_i = 1
	for b in sk.get_bone_count():
		var bp: Vector3 = rel * sk.get_bone_global_pose(b).origin
		if bp[axis_i] < lo[axis_i]:
			lo = bp
			plo = bp
		if bp[axis_i] > hi[axis_i]:
			hi = bp
			phi = bp
	var dir: Vector3 = (phi - plo).normalized()
	if dir.length() < 0.5:
		dir = Vector3.BACK
	var q := Quaternion(dir, Vector3(0, 0, -1))
	holder.basis = Basis(q)
	var tilt := Node3D.new()
	var par := holder.get_parent()
	par.remove_child(holder)
	tilt.add_child(holder)
	par.add_child(tilt)
	tilt.position = Vector3(0.175, -0.165, -0.36)
	tilt.rotation_degrees = Vector3(-3.0, -30.0, 4.0)
	print("VIEW_GUN ", kind, " file=", fname, " raw=", snappedf(longest, 0.01), " scale=", snappedf(sc, 0.001), " target=", target_len)


func _fit_static_gun(holder: Node3D, gm: Node3D, kind: String, fname: String):
	# سلاح من غير هيكل عظمي: نقيس صندوق الرسم ونظبط الطول والمحور بنفسه.
	var box := AABB()
	var first := true
	for mi in gm.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mi.transform * mi.get_aabb()
		if first:
			box = a
			first = false
		else:
			box = box.merge(a)
	if first:
		return
	var longest: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
	if longest <= 0.001:
		return
	var target_len := 0.55
	if kind == "sniper":
		target_len = 0.80
	elif kind == "pistol":
		target_len = 0.30
	var sc := target_len / longest
	gm.scale = Vector3.ONE * sc
	gm.position = -box.get_center() * sc
	var axis := 2
	if box.size.x >= box.size.y and box.size.x >= box.size.z:
		axis = 0
	elif box.size.y >= box.size.x and box.size.y >= box.size.z:
		axis = 1
	var rot := Vector3(0, 180, 0)
	if axis == 0:
		rot = Vector3(0, 90, 0)
	elif axis == 1:
		rot = Vector3(90, 0, 0)
	holder.rotation_degrees = rot
	var tilt := Node3D.new()
	var par := holder.get_parent()
	par.remove_child(holder)
	tilt.add_child(holder)
	par.add_child(tilt)
	tilt.position = Vector3(0.24, -0.25, -0.55)
	tilt.rotation_degrees = Vector3(8.0, 18.0, -3.0)
	print("VIEW_GUN ", kind, " file=", fname, " static raw=", snappedf(longest, 0.01), " scale=", snappedf(sc, 0.001), " target=", target_len, " axis=", axis)


func look(rel: Vector2):
	var scale_by_zoom = cam.fov / 75.0
	yaw -= rel.x * mouse_sense * scale_by_zoom
	pitch = clamp(pitch - rel.y * mouse_sense * scale_by_zoom, -1.3, 1.3)
	sway_yaw = clampf(sway_yaw - rel.x * 0.0016, -0.06, 0.06)
	sway_pitch = clampf(sway_pitch - rel.y * 0.0016, -0.05, 0.05)


func _unhandled_input(event):
	if dead or game.over:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			aiming = not aiming
	elif event is InputEventKey and not event.pressed and event.physical_keycode == KEY_G:
		# 22-12: سيب زرار القنبلة = ارمي (زي PUBG: دوس تصوّب، سيب ترمي)
		action("grenade")
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE:
				action("jump")
			KEY_C:
				action("crouch")
			KEY_Z:
				action("prone")
			KEY_R:
				action("reload")
			KEY_G:
				action("grenade_aim")
			KEY_V:
				action("view")
			KEY_F:
				action("pickup")
			KEY_H:
				action("heal")
			KEY_ESCAPE:
				action("settings")
			KEY_1:
				equip("pistol")
			KEY_2:
				equip("ar")
			KEY_3:
				equip("smg")
			KEY_4:
				equip("sniper")
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func action(what: String):
	if dead or game.over:
		return
	match what:
		"jump":
			if air == "plane":
				jump_from_plane()
			elif air == "fall":
				open_chute()
			elif stance > 0:
				set_stance(0)
			elif is_on_floor():
				velocity.y = 7.0
				Sfx.flat("gameplay/jump")
		"crouch":
			set_stance(0 if stance == 1 else 1)
		"prone":
			set_stance(0 if stance == 2 else 2)
		"aim":
			aiming = not aiming
		"reload":
			start_reload()
		"grenade_aim":
			# 22-12: دوس = امسك القنبلة واعرض قوس الرمي
			if air == "ground" and game != null:
				nade_aim = true
		"grenade":
			if air == "ground" and game != null:
				nade_aim = false
				game.throw_grenade(self)
		"view":
			first_person = not first_person
		"settings":
			if game != null:
				game.open_settings()
		"pickup":
			# 22-12: الركوب أولوية على الالتقاط
			if vehicle != null:
				var v = vehicle
				vehicle = null
				rig.visible = true
				global_position = v.global_position + v.global_transform.basis * Vector3(2.2, 1.0, 0)
				velocity = Vector3.ZERO
				v.leave()
			elif game != null and game.vehicle_in_reach(global_position) != null:
				vehicle = game.vehicle_in_reach(global_position)
				vehicle.enter(self)
				rig.visible = false
				air = "ground"
			else:
				game.pickup_near(self)
		"heal":
			heal()
		"switch":
			var owned = clips.keys()
			equip(owned[(owned.find(weapon) + 1) % owned.size()])


# 22-12: قوس الرمي — بيحاكي نفس سرعة الرمي والجذب اللي القنبلة بتستخدمهم
func _update_arc():
	# 22-12: قوس الرمي بنقط صغيرة بدل خط — الخط كان بيطلع في الكود ومش بيترسم على الشاشة
	if game == null:
		return
	if arc_pts.is_empty():
		var sm := SphereMesh.new()
		# 22-12: النقط بقت صغيرة وبرتقالية — كانت كور فاتحة كبيرة باينة زي بقع على الأرض
		sm.radius = 0.055
		sm.height = 0.11
		var am := StandardMaterial3D.new()
		am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		am.albedo_color = Color(1.0, 0.45, 0.10)
		for _i in 26:
			var mi := MeshInstance3D.new()
			mi.mesh = sm
			mi.material_override = am
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			game.add_child(mi)
			arc_pts.append(mi)
	var shown := 0
	if nade_aim and not dead and air == "ground":
		var fwd: Vector3 = -global_transform.basis.z
		var p: Vector3 = global_position + Vector3(0, 1.5, 0) + fwd * 0.5
		var v: Vector3 = fwd * 15.0 + Vector3.UP * 5.5
		var dt := 0.06
		for i in 70:
			v.y -= 22.0 * dt
			p += v * dt
			var gh: float = game.height_at(p.x, p.z) + 0.11
			var hit_ground: bool = p.y <= gh
			if hit_ground:
				p.y = gh
			if i % 2 == 0 and shown < arc_pts.size():
				var mi: MeshInstance3D = arc_pts[shown]
				mi.global_position = p
				mi.visible = true
				shown += 1
			if hit_ground:
				break
	for i in range(shown, arc_pts.size()):
		arc_pts[i].visible = false


func jump_from_plane():
	if air == "plane":
		air = "fall"
		Sfx.enter_scene("free_fall")
		Sfx.chute_air(true)
		velocity = Vector3.ZERO
		print("PLANE drop_at_s=", snappedf(plane_time, 0.1))


static var perf_us := 0
static var perf_calls := 0
static var perf_cam_us := 0
static var perf_move_us := 0
static var perf_grass_us := 0


func _physics_process(delta):
	var _pt0 := Time.get_ticks_usec()
	_update_arc()
	_phys_body(delta)
	perf_us += Time.get_ticks_usec() - _pt0
	perf_calls += 1


var _land_snapped := false


func _phys_body(delta):
	var _c0 := Time.get_ticks_usec()
	_update_camera(delta)
	perf_cam_us += Time.get_ticks_usec() - _c0
	if dead:
		rig.animate(delta, 0.0, stance, 0.0, true)
		return
	if game.over:
		return
	# 24-12 (main ٢:٢٩): أول ما ينزل على الأرض — يتزق لأقرب نقطة أسفلت (مرة واحدة)
	if air == "ground" and not _land_snapped and is_on_floor() and game != null:
		_land_snapped = true
		var _np: Vector3 = game.snap_to_road(global_position)
		if _np != Vector3.INF:
			global_position = _np
	var keys = Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var wish = (keys + move_input).limit_length(1.0)
	var move = Basis(Vector3.UP, yaw) * Vector3(wish.x, 0, wish.y)
	rotation.y = yaw
	update_ground_shadow()
	if air == "plane":
		# 23-12 (main ١:١١): مرحلة الطيارة كانت ~٢٠ ثانية قبل ما اللاعب يلمس حاجة.
		# بقت ٥ ثواني أوتوماتيك، وزر «نزّلني» بينزّل فورًا (action("jump")).
		plane_time += get_physics_process_delta_time()
		global_position = game.plane.global_position + Vector3(-42.0, -2.0, 0)
		rig.visible = false
		if plane_time >= PLANE_MAX_SEC or game.plane.global_position.x > game.HALF - 30.0:
			jump_from_plane()
		return
	if vehicle != null:
		global_position = vehicle.seat_position()
		velocity = Vector3.ZERO
		rig.visible = false
		keep_inside_map()
		return
	if air != "ground":
		fall_with_chute(delta, move)
		rig.animate(delta, 0.0, 0, 0.0, false)
		# 24-12 (main 5:14): وضعية الهبوط — الجسم يتعلّق مايل تحت القبة بدل ما يقف عمودي.
		# mil_anims مفيهوش كليب Jump، فالميل على مستوى الريج (قابل للعكس لو اتجاه الريج معاكس).
		var hang := 0.0 if air == "plane" else -0.55
		rig.rotation.x = lerp(rig.rotation.x, hang, minf(1.0, delta * 5.0))
		keep_inside_map()
		return
	rig.rotation.x = lerp(rig.rotation.x, 0.0, minf(1.0, delta * 6.0))

	var sprinting = stance == 0 and not aiming and (want_sprint or Input.is_physical_key_pressed(KEY_SHIFT))
	var speed = SPRINT_SPEED if sprinting else SPEEDS[stance]
	if aiming:
		speed *= 0.55
	velocity.x = move.x * speed
	velocity.z = move.z * speed
	velocity.y -= GRAVITY * delta
	var _m0 := Time.get_ticks_usec()
	var _p0 := global_position
	var was_on_floor := is_on_floor()
	var fall_speed: float = velocity.y
	move_and_slide()
	if not was_on_floor and is_on_floor() and fall_speed < -3.0:
		Sfx.flat("gameplay/land", -4.0)
	_move_n += 1
	if _move_n % 30 == 0:
		print("MOVETRACE pos=", snappedf(global_position.x, 0.1), ",", snappedf(global_position.z, 0.1), " moved=", snappedf(global_position.distance_to(_p0), 0.001), " speed=", snappedf(Vector2(velocity.x, velocity.z).length(), 0.01), " wish=", snappedf(wish.length(), 0.01))
	keep_inside_map()
	perf_move_us += Time.get_ticks_usec() - _m0

	# خطوات: كل 0.42 ثانية وهو ماشي على الأرض (أسرع وهو بيجري)
	_step_t -= delta
	if _step_t <= 0.0 and is_on_floor() and Vector2(velocity.x, velocity.z).length() > 2.0:
		Sfx.surface_step(game.world, global_position)
		_step_t = 0.32 if sprinting else 0.46

	tick_weapon(delta)
	var mouse_fire = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var firing = want_fire or mouse_fire
	if firing and (WEAPONS[weapon]["auto"] or not fire_latched):
		if try_fire(_crosshair_point()):
			var kick = WEAPONS[weapon]["kick"] * RECOIL_STANCE[stance]
			pitch = clamp(pitch + kick, -1.3, 1.3)
			recoil_off = minf(recoil_off + kick, 0.10)
			yaw += randf_range(-0.4, 0.4) * kick
	fire_latched = firing
	rig.animate(delta, Vector2(velocity.x, velocity.z).length(), stance, pitch, false)


func _crosshair_point() -> Vector3:
	var from = cam.global_position
	var dir = -cam.global_transform.basis.z
	# نبدأ قدام اللاعب علشان ما نصيبش حاجة وراه
	var start = from + dir * max(0.0, (eye_position() - from).dot(dir))
	var query = PhysicsRayQueryParameters3D.create(start, start + dir * 500.0, 3, [get_rid()])
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		return hit["position"]
	return start + dir * 500.0


var _arm_excluded := false
var _cam_blocked_frames := 0


func _update_camera(delta):
	# 22-12: ذراع الكاميرا كانت بتصطدم بجسم اللاعب نفسه (KitBody) فبتقرب من ٤.٦ م لـ٢.٢٦ م
	# وده اللي كان بيخلي جسم اللاعب يملأ ركن الشاشة. بنستثني أجسام الريج من التصادم.
	if not _arm_excluded and rig != null:
		var bodies: Array = rig.find_children("*", "CollisionObject3D", true, false)
		for co in bodies:
			arm.add_excluded_object(co.get_rid())
		_arm_excluded = true
		print("CAMEXCL rig_bodies=", bodies.size())
	var k = min(1.0, delta * 12.0)
	if cam_follow:
		var target = global_position + Vector3(0, 0.15, 0)
		if cam_snap:
			cam_follow.global_position = target
			cam_follow.rotation.y = yaw
		else:
			cam_follow.global_position = cam_follow.global_position.lerp(target, min(1.0, delta * 16.0))
			cam_follow.rotation.y = lerp_angle(cam_follow.rotation.y, yaw, min(1.0, delta * 18.0))
	# 22-12 (ملاحظة main): اللاعب كان صغير في الكادر — المسافة قربت من 4.6 لـ3.8.
	# 22-12 (ملاحظة main ٥:٤٤): الكاميرا ٤ م كانت بتحط جسم اللاعب تحت الشريط السفلي
	# (الظاهر ٨٠px راس وكتف بس من ٣٤٦px جسم). المسافة بقت ٦ م.
	# 22-12 (طلب main ٦:٥٠): نسبة اللاعب من ارتفاع الشاشة لازم تتقاس — الفلاج بيحدد المسافة.
	# 22-12 (طلب main ٦:٥٠): القياس بالسيلويت — ٦٫٥ م بتدي ٦٦px = ١٦٫٩٪ من ٣٩٠ (الهدف ١٥–١٨٪).
	var length = (8.2 if cam_len_override < 0.0 else cam_len_override)  # 23-12: 6.5 → 8.2
	var shoulder = 0.55
	var fov = 70.0
	var height = HEIGHTS[stance] - 0.1
	if air != "ground":
		length = 13.0
		shoulder = 0.0
		height = 3.0
	elif aiming:
		# 22-12: السكوب بيزوّد الزوم — نفس مسار التصويب
		fov = WEAPONS[weapon]["fov"] / float(SCOPE_ZOOM[clampi(scope_lvl, 0, 3)])
		length = 2.2   # مسافة الكتف ثابتة وقت التصويب — الزوم من الـfov بس
		shoulder = 0.55
	var fpp = air == "ground" and not dead and (first_person or (aiming and weapon == "sniper"))
	if fpp:
		length = 0.0
		shoulder = 0.0
		height = HEIGHTS[stance] - 0.18
	# 22-12: لما الكاميرا تقرب من اللاعب (سبرينج بيصطدم بالأرض وقت الميل لفوق)
	# جسم اللاعب كان بيملا ركن الشاشة — بنخفيه لما المسافة تقل عن ١.١ م
	var cam_gap: float = cam.global_position.distance_to(global_position + Vector3(0, height, 0))
	if air != "plane":
		# 22-12: الإخفاء بقى للحالة القصوى بس (أقل من ٠.٦ م) — الكتف/الراس يفضلوا باينين
		rig.visible = (not fpp) and cam_gap > 0.9
	view_gun.visible = fpp and not (aiming and weapon == "sniper")
	view_gun.position = view_gun.position.lerp(Vector3(0.0 if aiming else 0.02, 0.0 if aiming else -0.01, 0.0), k)
	# 22-12: الكاميرا كانت بتدخل جوه المباني. بنجرّب ارتفاعات: لو المسافة ورا اللاعب مسدودة
	# بنرفع الكاميرا لفوق لحد ما نلاقي مساحة، بدل ما نحشرها جوه الحيطة.
	var head_pt: Vector3 = global_position + Vector3(0, height, 0)
	var back_dir: Vector3 = cam.global_position - head_pt
	if back_dir.length() < 0.01:
		back_dir = Vector3(0, 0, 1)
	back_dir = back_dir.normalized()
	var cam_h := 0.0
	var clear_len := 6.0
	# 22-12 (قياس): الرفع القديم كان قفزة (0 أو 0.75 م) حسب أول شعاع يلمس، فالكاميرا كانت
	# بتنطّط بين 1.70 و2.45 م (ثلاث رندرات متطابقة: arm_y = 2.03 / 2.45 / 2.12).
	# القاعدة الجديدة: الرفع مستمر — نسبة الانسداد × 0.75، مش حالة ثنائية.
	var hp0: Vector3 = global_position + Vector3(0, height, 0)
	var q0 = PhysicsRayQueryParameters3D.create(hp0, hp0 + back_dir * 6.0, 1, [get_rid()])
	var hit0: Dictionary = get_world_3d().direct_space_state.intersect_ray(q0)
	clear_len = 6.0
	if hit0.has("position"):
		clear_len = hp0.distance_to(hit0["position"])
	if clear_len < 3.0:
		cam_h = clampf((3.0 - clear_len) / 3.0, 0.0, 1.0) * 0.75
		var hp1: Vector3 = global_position + Vector3(0, height + cam_h, 0)
		var q1 = PhysicsRayQueryParameters3D.create(hp1, hp1 + back_dir * 6.0, 1, [get_rid()])
		var hit1: Dictionary = get_world_3d().direct_space_state.intersect_ray(q1)
		if hit1.has("position"):
			clear_len = maxf(clear_len, hp1.distance_to(hit1["position"]))
	if clear_len - 0.35 < length:
		# 22-12: الحد الأدنى ١.٦ م كان بيحشر الكاميرا جوه الحيطة في الأماكن الضيقة.
		# القاعدة الجديدة: الكاميرا عمرها ما تدخل جيومتري — بتقرب لأقصى حد مسموح،
		# والجسم بيتخفى لو المسافة قلت (بدل ما الحيطة تبقى في العدسة).
		length = clampf(clear_len - 0.35, 0.35, length)
		_cam_blocked_frames += 1
	if cam_snap:
		arm.position = Vector3(shoulder, height + cam_h, 0)
		arm.spring_length = length
	else:
		arm.position = arm.position.lerp(Vector3(shoulder, height + cam_h, 0), k)
		arm.spring_length = lerp(arm.spring_length, length, k)
	# 22-12: الكاميرا لما تقرب أو ترفع، اللاعب كان بيقع بره الكادر من تحت.
	# ميل لتحت محسوب من المسافة والارتفاع — مش رقم ثابت.
	# 22-12 (القياس): الميل مشكلته أعمق من رقم — التجربة اللي رفعت اللاعب لـ449/720
	# (عامل 3.4) قطعت جسمه من تحت ومالت الكادر على الأرض. رجعنا للعامل الأصلي 1.7
	# مع الشرط الأصلي لحد ما نصلّح مصدر المشكلة: ارتفاع محور الكاميرا بيتنطّط
	# بين 1.70 و2.45 م حسب نتيجة الـray (cam_h=0 أو 0.75)، والهيئة بتقيس أثناء الانتقال.
	var tilt_down := 0.0
	if cam_h > 0.0 or length < 3.0:
		# 22-12: الميل مربوط بالارتفاع مش بالمسافة — لما الكاميرا تقرب (حيطة) ما يزيدش
		# ويقلب الكادر أرض (كان بيوصل ٨٦٪ أرض).
		tilt_down = clampf(atan2(maxf(height + cam_h - 1.1, 0.05), 3.8) * 3.7, 0.0, 0.85)
	# 22-12 (القياس): الإشارة كانت معكوسة — الميل بالسالب كان بينزّل اللاعب مش بيرفعه.
	arm.rotation.x = pitch - tilt_down
	cam.fov = lerp(cam.fov, fov, k)
	# 22-12: الفوهة بترجع لتحت بعد الطلقة (كان الارتداد بيتراكم للأبد والتصويب بيفضل فوق الهدف)
	if recoil_off > 0.0:
		var back: float = minf(recoil_off, RECOIL_RECOVER * delta)
		pitch -= back
		recoil_off -= back
	sway_yaw = lerpf(sway_yaw, 0.0, min(1.0, delta * 9.0))
	sway_pitch = lerpf(sway_pitch, 0.0, min(1.0, delta * 9.0))
	if view_gun and view_gun.visible:
		view_gun.rotation_degrees = Vector3(rad_to_deg(sway_pitch), rad_to_deg(sway_yaw), 0.0)
	var spd := Vector2(velocity.x, velocity.z).length()
	if air == "ground" and spd > 0.4 and not aiming:
		bob_phase += delta * (5.5 + spd * 0.9)
		bob_amount = lerpf(bob_amount, clampf(spd / 6.0, 0.0, 1.0), min(1.0, delta * 6.0))
	else:
		bob_amount = lerpf(bob_amount, 0.0, min(1.0, delta * 6.0))
	if bob_amount > 0.001:
		var bob_y := sin(bob_phase * 2.0) * 0.022 * bob_amount
		var bob_x := sin(bob_phase) * 0.016 * bob_amount
		cam.position = cam.position.lerp(Vector3(bob_x, bob_y, 0.0), min(1.0, delta * 14.0))
	else:
		cam.position = cam.position.lerp(Vector3.ZERO, min(1.0, delta * 8.0))
	if contact_shadow:
		var gp := global_position
		contact_shadow.global_position = Vector3(gp.x, game.height_at(gp.x, gp.z) + 0.03, gp.z)
	_grass_t += delta
	if _grass_t > 0.35:
		_grass_t = 0.0
		if game and game.world and game.world.has_method("update_grass_near"):
			var _g0 := Time.get_ticks_usec()
			game.world.update_grass_near(global_position)
			perf_grass_us += Time.get_ticks_usec() - _g0


func on_hurt(_attacker):
	game.hud.flash_hurt()
