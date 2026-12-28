extends Node3D
# ٢٨-١٢: معاينة الشخصية والبراشوت قبل التركيب — كادر واقف وكادر هابط.

const CHAR := "res://models/char/new/parachutist.glb"
const CHUTE := "res://models/char/new/parachute_ramair.glb"

var _n := 0

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sk := Sky.new()
	sk.sky_material = ProceduralSkyMaterial.new()
	e.sky = sk
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.6
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80.0, 80.0)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.78, 0.72, 0.58)
	g.material_override = gm
	add_child(g)
	var ps: PackedScene = load(CHAR) as PackedScene
	var chs: PackedScene = load(CHUTE) as PackedScene
	print("PREVIEW char=", ps != null, " chute=", chs != null)
	if ps == null:
		get_tree().quit()
		return
	var c: Node3D = ps.instantiate()
	add_child(c)
	var ap: AnimationPlayer = null
	var st: Array = c.find_children("*", "AnimationPlayer", true, false)
	if not st.is_empty():
		ap = st[0] as AnimationPlayer
	if ap != null:
		var names: Array = ap.get_animation_list()
		print("PREVIEW anims=", names)
	# قف
	# دمج ١٨ كليب Mixamo خارجى + إثبات إنهم بيحركوا الهيكل
	if ap != null:
		var lib: AnimationLibrary = ap.get_animation_library("")
		if lib == null:
			lib = AnimationLibrary.new()
			ap.add_animation_library("", lib)
		var dn := ["aim_down_sights", "crawling", "crouch_idle", "crouch_walk", "getting_up",
			"grenade_throw", "hit_reaction", "prone_forward", "vault_over_box", "rifle_idle",
			"rifle_walk", "rifle_run", "rifle_aiming_idle", "rifle_jump_in_place",
			"falling_idle", "reloading", "rifle_death", "rifle_walk_to_stop"]
		var addn := 0
		for n in dn:
			var psx: PackedScene = load("res://models/char/anim/" + String(n) + ".glb") as PackedScene
			if psx == null:
				continue
			var ix: Node = psx.instantiate()
			var ax: Array = ix.find_children("*", "AnimationPlayer", true, false)
			if ax.is_empty():
				ix.queue_free()
				continue
			var sx := ax[0] as AnimationPlayer
			var lx: PackedStringArray = sx.get_animation_list()
			if lx.is_empty():
				ix.queue_free()
				continue
			var anx: Animation = sx.get_animation(lx[0])
			if anx != null and not ap.has_animation(String(n)):
				lib.add_animation(String(n), anx.duplicate(true))
				addn += 1
			ix.queue_free()
		print("PREVIEW merged=", addn, " total=", ap.get_animation_list().size())
		var skf: Array = c.find_children("*", "Skeleton3D", true, false)
		if not skf.is_empty():
			var sp: String = String(c.get_path_to(skf[0] as Skeleton3D))
			var an0: Animation = ap.get_animation("Idle")
			print("PREVIEW track0=", an0.track_get_path(0), " skel_path=", sp, " ap_root=", ap.root_node)
			for nm2 in ap.get_animation_list():
				var an2: Animation = ap.get_animation(nm2)
				for ti in an2.get_track_count():
					var tp: NodePath = an2.track_get_path(ti)
					var bone := ""
					for k in tp.get_subname_count():
						bone += (":" if k > 0 else "") + tp.get_subname(k)
					if bone == "":
						continue
					an2.track_set_path(ti, NodePath(sp + ":" + bone))
			print("PREVIEW retargeted to=", sp)
		var skx: Array = c.find_children("*", "Skeleton3D", true, false)
		if not skx.is_empty():
			var s3x := skx[0] as Skeleton3D
			var bi := s3x.find_bone("mixamorig:LeftArm")
			if bi < 0:
				bi = s3x.find_bone("mixamorig_LeftArm")
			ap.play("Idle")
			for _q in 25:
				await get_tree().process_frame
			var t1: Transform3D = s3x.get_bone_pose(bi)
			ap.play("crawling")
			for _q2 in 25:
				await get_tree().process_frame
			var t2: Transform3D = s3x.get_bone_pose(bi)
			var diff: float = (t1.origin - t2.origin).length() + absf(t1.basis.get_rotation_quaternion().angle_to(t2.basis.get_rotation_quaternion()))
			print("PREVIEW BINDCHECK bone=", bi, " idle_origin=", t1.origin, " crawl_origin=", t2.origin, " delta=", snappedf(diff, 0.0001))
		ap.play("Idle")
		var an: Animation = ap.get_animation("Idle")
		if an != null:
			an.loop_mode = Animation.LOOP_LINEAR
		print("PREVIEW playing=Idle len=", (an.length if an != null else -1.0), " cur=", ap.current_animation)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(2.6, 1.15, 3.2)
	cam.look_at(Vector3(0.0, 0.95, 0.0), Vector3.UP)
	cam.current = true
	for i in 40:
		await get_tree().process_frame
	var sk2: Array = c.find_children("*", "Skeleton3D", true, false)
	if not sk2.is_empty() and ap != null:
		var s3 := sk2[0] as Skeleton3D
		print("PREVIEW bones=", s3.get_bone_count(), " ap_pos=", ap.current_animation_position, " playing=", ap.is_playing())
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/workspace/shots/char_stand.png")
	print("PREVIEW saved stand")
	# اطفئ الشخصية، ركّب البراشوت فوقها، وضعية السقوط
	if chs != null:
		var ch: Node3D = chs.instantiate()
		ch.position = Vector3(0.0, 1.5, 0.0)
		add_child(ch)
		var _pal3: Array = [Color(0.30, 0.32, 0.24), Color(0.48, 0.44, 0.33), Color(0.22, 0.22, 0.21)]
		var _k3 := 0
		for _mi3 in ch.find_children("*", "MeshInstance3D", true, false):
			var _m3 := _mi3 as MeshInstance3D
			if _m3.mesh == null:
				continue
			var _pm3 := StandardMaterial3D.new()
			_pm3.albedo_color = _pal3[_k3 % _pal3.size()]
			_pm3.roughness = 0.9
			_pm3.cull_mode = BaseMaterial3D.CULL_DISABLED
			_m3.material_override = _pm3
			_k3 += 1
		print("PREVIEW chute_nodes=", _k3, " harness_y=1.5")
		if ap != null:
			for nm in ap.get_animation_list():
				if String(nm).findn("Falling") >= 0:
					ap.play(nm)
					print("PREVIEW playing=", nm)
					break
		cam.position = Vector3(6.5, 2.6, 9.5)
		cam.look_at(Vector3(0.0, 2.4, 0.0), Vector3.UP)
		for i in 30:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/workspace/shots/char_fall.png")
		print("PREVIEW saved fall")
	# تشخيص الحركة: عدد الهياكل · ميش متبند على مين · دوران العظمة عند ٥ نقط
	var alls: Array = c.find_children("*", "Skeleton3D", true, false)
	print("DIAG skeletons=", alls.size())
	for _sx in alls:
		print("DIAG skel=", String(c.get_path_to(_sx as Skeleton3D)), " bones=", (_sx as Skeleton3D).get_bone_count())
	var mxs: Array = c.find_children("*", "MeshInstance3D", true, false)
	for _mx in mxs:
		var mi2 := _mx as MeshInstance3D
		var arr: Array = mi2.mesh.surface_get_arrays(0) if mi2.mesh != null else []
		var has_bones: bool = arr.size() > 0 and arr[Mesh.ARRAY_BONES] != null
		print("DIAG mesh=", String(c.get_path_to(mi2)), " skeleton_path=", mi2.skeleton, " skin=", (mi2.skin != null), " skin_binds=", (mi2.skin.get_bind_count() if mi2.skin != null else -1), " mesh_has_bones=", has_bones, " surfaces=", (mi2.mesh.get_surface_count() if mi2.mesh != null else -1))
	if ap != null:
		var rn: Node = ap.get_node_or_null(ap.root_node)
		print("DIAG ap_root=", ap.root_node, " resolved=", (String(c.get_path_to(rn)) if rn != null else "NULL"), " ap_path=", String(c.get_path_to(ap)))
		var s5: Skeleton3D = alls[0] as Skeleton3D
		var b5: int = s5.find_bone("mixamorig_LeftArm")
		if b5 < 0:
			b5 = s5.find_bone("mixamorig:LeftArm")
		print("DIAG bone_index=", b5)
		var an9: Animation = ap.get_animation("Idle")
		print("DIAG tracks=", an9.get_track_count())
		for ti9 in mini(4, an9.get_track_count()):
			var tp9: NodePath = an9.track_get_path(ti9)
			var bn9 := ""
			for k9 in tp9.get_subname_count():
				bn9 = tp9.get_subname(k9)
			print("DIAG track=", ti9, " type=", an9.track_get_type(ti9), " path=", tp9, " bone=", bn9, " find_bone=", (alls[0] as Skeleton3D).find_bone(bn9), " keys=", an9.track_get_key_count(ti9))
		ap.playback_process_mode = AnimationPlayer.ANIMATION_PROCESS_MANUAL
		ap.speed_scale = 1.0
		print("DIAG len=", ap.current_animation_length, " speed=", ap.speed_scale, " mode=", ap.playback_process_mode, " cur=", ap.current_animation)
		print("DIAG tracks_idle=", ap.get_animation("Idle").get_track_count(), " tracks_crawl=", (ap.get_animation("crawling").get_track_count() if ap.has_animation("crawling") else -1))
		for clip5 in ["Idle", "crawling"]:
			ap.play(clip5, 0.0)
			print("DIAG started=", clip5, " playing=", ap.is_playing(), " pos=", ap.current_animation_position)
			var rots: Array = []
			for k5 in 5:
				ap.advance(0.25)
				rots.append(snappedf(rad_to_deg(s5.get_bone_pose_rotation(b5).get_angle()), 0.01))
			print("DIAG clip=", clip5, " pos_after=", snappedf(ap.current_animation_position, 0.001), " len=", ap.current_animation_length, " rot_deg_at_5_pts=", rots)
		ap.play("crawling", 0.0)
		ap.advance(0.6)
		s5.force_update_transform()
		await get_tree().process_frame
		var rc: Quaternion = s5.get_bone_pose_rotation(b5)
		ap.play("Idle", 0.0)
		ap.advance(0.6)
		s5.force_update_transform()
		await get_tree().process_frame
		var ri: Quaternion = s5.get_bone_pose_rotation(b5)
		print("DIAG FINAL crawl_rot=", rc, " idle_rot=", ri, " delta_deg=", snappedf(rad_to_deg(rc.angle_to(ri)), 0.01))
		# كادرين في وضعيتين مختلفتين — الحكم بالعين
		ap.playback_process_mode = AnimationPlayer.ANIMATION_PROCESS_IDLE
		cam.position = Vector3(2.8, 1.3, 3.6)
		cam.look_at(Vector3(0.0, 0.9, 0.0), Vector3.UP)
		for pair in [["crawling", "/workspace/shots/pose_crawl.png"], ["Idle", "/workspace/shots/pose_idle.png"]]:
			ap.play(String(pair[0]), 0.0)
			for _pf in 30:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(String(pair[1]))
			print("DIAG POSE saved=", pair[1], " clip=", pair[0], " pos=", snappedf(ap.current_animation_position, 0.01))
	get_tree().quit()
