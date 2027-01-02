extends Node3D
# 27-12 (main): مشهد معاينة للجندي — أرض + مشي + سطر الحركة الحالية. من غير ماتش.

const MODEL := "res://models/char/rocketbox/Female_Adult_02.glb"
const UAL := "res://models/char/rocketbox/Female_Adult_03.glb"

var model: Node3D = null
var skel: Skeleton3D = null
var ap: AnimationPlayer = null
var lbl: Label = null
var t := 0.0
var printed := 0
var dist := 0.0
var clip := "Walk_Loop"
var speed := 1.4

func _dbg(n: String) -> bool:
	if OS.get_cmdline_user_args().has("--" + n):
		return true
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('%s')" % n, true)
		if v != null and str(v) != "" and str(v) != "0":
			return true
	return false

func _ua_deg() -> float:
	if skel == null:
		return -999.0
	var ua := skel.find_bone("Bip01 L UpperArm")
	var fa := skel.find_bone("Bip01 L Forearm")
	if ua < 0 or fa < 0:
		return -999.0
	var a: Vector3 = skel.get_bone_global_pose(ua).origin
	var b: Vector3 = skel.get_bone_global_pose(fa).origin
	var d := (b - a).normalized()
	return snappedf(-rad_to_deg(asin(clampf(d.y, -1.0, 1.0))), 0.1)

func _ready() -> void:
	# أرض
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	g.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.36, 0.30)
	mat.roughness = 1.0
	g.material_override = mat
	add_child(g)
	# شبكة عشان الحركة تبان
	for i in range(-10, 11):
		var l := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 0.01, 60) if i % 5 != 0 else Vector3(0.06, 0.012, 60)
		l.mesh = bm
		l.position = Vector3(float(i) * 3.0, 0.006, 0.0)
		add_child(l)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52, -35, 0)
	light.light_energy = 1.6
	light.shadow_enabled = true
	add_child(light)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.42, 0.56, 0.72)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.6, 0.7)
	e.ambient_light_energy = 0.6
	we.environment = e
	add_child(we)
	var cam := Camera3D.new()
	cam.position = Vector3(2.6, 1.7, 3.6)
	cam.look_at_from_position(Vector3(2.6, 1.7, 3.6), Vector3(0, 1.0, 0), Vector3.UP)
	add_child(cam)
	cam.current = true
	# الجندي
	var ps: PackedScene = load(MODEL)
	if ps == null:
		print("PREVIEW no_model ", MODEL)
		return
	model = ps.instantiate()
	var nh := 0.0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).get_aabb()
		nh = maxf(nh, (mi as Node3D).position.y + ab.end.y)
	var sc := 1.0 if nh <= 0.001 else (1.84 / nh)
	model.scale = Vector3(sc, sc, sc)
	add_child(model)
	for x in model.find_children("*", "Skeleton3D", true, false):
		skel = x
		break
	for x in model.find_children("*", "AnimationPlayer", true, false):
		ap = x
		break
	if ap != null and ResourceLoader.exists(UAL):
		var ulib: AnimationLibrary = ResourceLoader.load(UAL)
		if ulib != null and not ap.has_animation_library("ual"):
			ap.add_animation_library("ual", ulib)
	if _dbg("clip"):
		var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('clip')", true) if OS.has_feature("web") else null
		if v != null and str(v) != "":
			clip = str(v)
	if ap != null:
		var want := "ual/" + clip
		if not ap.has_animation(want):
			want = clip
		if ap.has_animation(want):
			ap.play(want)
			ap.get_animation(want).loop_mode = Animation.LOOP_LINEAR
		else:
			print("PREVIEW clip_missing=", clip)
	print("PREVIEW start clip=", clip, " clips=", ap.get_animation_list().size() if ap != null else 0,
		" height_native=", snappedf(nh, 0.001), " scale=", snappedf(sc, 0.001))
	# سطر الحالة
	var cl := CanvasLayer.new()
	add_child(cl)
	lbl = Label.new()
	lbl.position = Vector2(16, 16)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl.add_theme_constant_override("outline_size", 6)
	cl.add_child(lbl)

func _process(delta: float) -> void:
	if model == null:
		return
	model.position.z -= speed * delta
	dist += speed * delta
	if model.position.z < -24.0:
		model.position.z = 12.0
	t += delta
	if t >= 1.0:
		t = 0.0
		var cur := ap.current_animation if ap != null else ""
		var line := "clip=%s speed=%.2f upperarm_below=%.1f dist=%.1f fps=%d" % [cur, speed, _ua_deg(), dist, Engine.get_frames_per_second()]
		if lbl != null:
			lbl.text = line
		print("PREVIEW ", line)
