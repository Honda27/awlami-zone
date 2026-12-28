extends SceneTree

var rig
var t := 0.0
var done1 := false
var done5 := false
var model := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--m="):
			model = a.substr(4)
	rig = load("res://scripts/rig.gd").new()
	rig.model_path_override = model
	var own := Node3D.new()
	get_root().add_child(own)
	own.add_child(rig)
	rig.build(Color(1, 1, 1))
	var cam := Camera3D.new()
	get_root().add_child(cam)
	cam.global_position = Vector3(1.6, 1.45, 2.6)
	cam.look_at(Vector3(0, 0.95, 0))
	cam.cull_mask = 0xFFFFFFFF
	var l := DirectionalLight3D.new()
	get_root().add_child(l)
	l.rotation_degrees = Vector3(-45, 30, 0)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.55, 0.65)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.8)
	env.ambient_light_energy = 1.0
	we.environment = env
	get_root().add_child(we)
	print("SHOT_SETUP model=", model, " rig_ready=", rig.is_inside_tree())

func _hand_dist() -> float:
	var sk: Skeleton3D = rig.skel
	if sk == null:
		return -1.0
	var a: int = sk.find_bone("mixamorig_LeftHand")
	var b: int = sk.find_bone("mixamorig_RightHand")
	if a < 0:
		a = sk.find_bone("Bip01 L Hand")
	if b < 0:
		b = sk.find_bone("Bip01 R Hand")
	if a < 0 or b < 0:
		return -1.0
	return sk.get_bone_global_pose(a).origin.distance_to(sk.get_bone_global_pose(b).origin)

func _grab(tag: String) -> void:
	var img: Image = get_root().get_texture().get_image()
	img.save_png("/workspace/shots/hand_%s.png" % tag)
	var ap: AnimationPlayer = rig.anim
	print("SHOT tag=", tag, " t=%.2f" % t, " hand_m=%.3f" % _hand_dist(), " clip=", (ap.current_animation if ap != null else "none"), " playing=", (ap.is_playing() if ap != null else false))

func _process(delta: float) -> bool:
	t += delta
	if rig != null:
		rig.animate(delta, 0.0, 0, 0.0, false)
	if not done1 and t >= 1.0:
		done1 = true
		_grab("t1")
	if not done5 and t >= 5.0:
		done5 = true
		_grab("t5")
		return true
	return false
