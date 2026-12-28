extends Node3D
# AWLAMY LIVING WORLD — WORLD_CORE
# منسّق طبقة الحياة: بيبني الأنظمة بالترتيب وبيحرّكها كل فريم.
# مش بيملك تضاريس ولا مياه ولا مباني — دي ملك وكيل الخريطة والاستوديو.
# التركيب: build.gd بينده build(host) في خطوة واحدة، وtick.gd بينده tick(delta).
# القفل: كل حاجة تحت العلم --lw. من غيره اللعبة زي ما هي بالحرف.

const DayNight = preload("res://scripts/living_world/lw_daynight.gd")
const Weather = preload("res://scripts/living_world/lw_weather.gd")
const Life = preload("res://scripts/living_world/lw_npc_life.gd")
const WorldAudio = preload("res://scripts/living_world/lw_audio.gd")

var H = null            # host = scripts/world.gd
var dn = null           # DAY_NIGHT_SYSTEM
var wx = null           # WEATHER_SYSTEM
var life = null         # NPC_LIFE + ANIMALS(طيور) + VEHICLE(مرور)
var au = null           # WORLD_AUDIO
var t := 0.0
var built := false
var frames := 0
var build_ms := 0


func build(host) -> void:
	var t0 := Time.get_ticks_msec()
	H = host
	name = "LivingWorld"
	# مهم: مفيش add_child هنا — العقدة نفسها بتتحط في الشجرة من build.gd،
	# وSky3D بيتضاف كابن للـhost عشان TimeOfDay يشتغل.
	dn = DayNight.new(self)
	dn.build()
	wx = Weather.new(self)
	wx.build(dn.env)
	var hf := Callable()
	if H != null and H.game != null and H.game.has_method("height_at"):
		hf = Callable(H.game, "height_at")
	var rf := Callable()
	if H != null and H._roads != null and H._roads.has_method("on_road"):
		rf = Callable(H._roads, "on_road")
	life = Life.new(self)
	if H != null and H.game != null and H.game.player != null:
		life.center = H.game.player.global_position
	var _lc := 48
	var _lcar := 10
	var _lb := 18
	if OS.get_cmdline_user_args().has("--lwlight"):
		_lc = 12
		_lcar = 4
		_lb = 6
	life.build(self, hf, rf, _lc, _lcar, _lb)
	au = WorldAudio.new(self)
	au.build(self)
	built = true
	build_ms = Time.get_ticks_msec() - t0
	print("LW_CORE built=", built, " build_ms=", build_ms, " systems=daynight,weather,life,audio")


# كادر من داخل الماتش — تحت العلم --lwshot. بيصوّر من كاميرا مؤقتة جنب أقرب شخصية
# حقيقية، لأن كاميرا اللاعب ساعتها بتكون في السما (براشوت) ومش بتبان الناس.
var _shot_at := 1.2
var _shot_stage := 0
var _shot_cam: Camera3D = null
var _prev_cam: Camera3D = null
var _hud_hidden: Array = []
var _shot_vp: SubViewport = null


func _maybe_shot() -> void:
	if _shot_stage >= 3 or not OS.get_cmdline_user_args().has("--lwshot"):
		return
	if _shot_stage == 0:
		if t < _shot_at:
			return
		if life == null or life.hero_nodes.size() == 0:
			print("LWSHOT FAIL no_heroes")
			_shot_stage = 3
			return
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		# ندوّر على ميدان/شارع واسع حوالين البلدة: نأخذ عينة نقاط ونقيس أقل مسافة حرة
		# في ٨ اتجاهات — المكان اللي مساحته أكبر هو اللي نصوّر فيه.
		var centre := Vector3.ZERO
		if H != null and H.game != null and H.game.player != null:
			centre = H.game.player.global_position
		elif life != null and life.center != Vector3.ZERO:
			centre = life.center
		var spot := centre
		var best_dir := Vector3(1, 0, 1).normalized()
		var best_free := -1.0
		var rng := RandomNumberGenerator.new()
		rng.seed = 777
		for k in 80:
			var a := rng.randf() * TAU
			var r := rng.randf_range(6.0, 55.0)
			var cand := centre + Vector3(cos(a) * r, 0.0, sin(a) * r)
			if H != null and H.game != null and H.game.has_method("height_at"):
				cand.y = float(H.game.height_at(cand.x, cand.z))
			var worst := 99.0
			var wdir := Vector3.FORWARD
			for i in 8:
				var ang := TAU * float(i) / 8.0
				var d := Vector3(cos(ang), 0.0, sin(ang))
				var q := PhysicsRayQueryParameters3D.create(cand + Vector3(0.0, 1.2, 0.0), cand + d * 9.0 + Vector3(0.0, 1.2, 0.0))
				var hit: Dictionary = space.intersect_ray(q)
				var free := 9.0 if hit.is_empty() else (cand + Vector3(0.0, 1.2, 0.0)).distance_to(hit["position"])
				if free < worst:
					worst = free
					wdir = d
			if worst > best_free:
				best_free = worst
				spot = cand
				best_dir = -wdir
		print("LWSHOT_INFO open_spot=", spot.snapped(Vector3(0.1, 0.1, 0.1)), " free_m=", snappedf(best_free, 0.1))
		var target_node: Node3D = null
		if life != null and life.animals.size() > 0:
			for a2 in life.animals:
				var n2: Node3D = a2["node"]
				if n2 != null and is_instance_valid(n2):
					target_node = n2
					break
		if target_node == null and life != null and life.hero_nodes.size() > 0:
			target_node = life.hero_nodes[0]["node"]
		if target_node == null:
			print("LWSHOT FAIL no_target")
			_shot_stage = 3
			return
		# الجمل + الآدمي + قطة في الميدان، والكاميرا على ٦ م
		var side := Vector3(-best_dir.z, 0.0, best_dir.x)
		target_node.global_position = spot
		target_node.rotation.y = atan2(best_dir.x, best_dir.z)
		if life != null and life.hero_nodes.size() > 0:
			var hn2: Node3D = life.hero_nodes[0]["node"]
			if is_instance_valid(hn2):
				hn2.global_position = spot + side * 2.2
				hn2.rotation.y = atan2(-best_dir.x, -best_dir.z)
		if life != null and life.animals.size() > 1:
			var cn: Node3D = life.animals[1]["node"]
			if cn != null and is_instance_valid(cn):
				cn.global_position = spot + side * -1.4
		var tp: Vector3 = spot
		_shot_vp = SubViewport.new()
		_shot_vp.size = Vector2i(800, 450)
		_shot_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_shot_vp.world_3d = get_viewport().world_3d
		add_child(_shot_vp)
		_shot_cam = Camera3D.new()
		_shot_cam.name = "LW_ShotCam"
		_shot_vp.add_child(_shot_cam)
		_shot_cam.global_position = tp + best_dir * 6.0 + Vector3(0.0, 2.0, 0.0)
		_shot_cam.look_at(tp + Vector3(0.0, 1.0, 0.0))
		_shot_cam.fov = 55.0
		_shot_cam.current = true
		print("LWSHOT_INFO target=", target_node.name, " free_m=", snappedf(best_free, 0.1), " dir=", best_dir)
		if life != null and life.hero_nodes.size() > 0:
			var hn2: Node3D = life.hero_nodes[0]["node"]
			if is_instance_valid(hn2):
				hn2.global_position = tp + Vector3(-best_dir.z, 0.0, best_dir.x) * 1.6
				hn2.rotation.y = atan2(-best_dir.x, -best_dir.z)
		_hud_hidden = []
		for nd in get_tree().root.find_children("*", "CanvasLayer", true, false):
			var cl := nd as CanvasLayer
			if cl != null and cl.visible:
				cl.visible = false
				_hud_hidden.append(cl)
		_shot_stage = 1
		return
	if _shot_stage == 1:
		_shot_stage = 2
		return
	# المرحلة ٢: الفريم اللي الكاميرا فيه اترسم — نلقط ونرجّع كاميرا اللاعب
	var img: Image = null
	if _shot_vp != null:
		img = _shot_vp.get_texture().get_image()
	else:
		img = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/workspace/shots")
	var path := "/workspace/shots/lw_heroes.png"
	var err := img.save_png(path)
	var hour := -1.0
	if dn != null and dn.sky3d != null and dn.sky3d.tod != null:
		hour = dn.sky3d.tod.current_time
	print("LWSHOT path=", path, " err=", err, " px=", img.get_width(), "x", img.get_height(),
		" hour=", snappedf(hour, 0.01), " weather=", (wx.state if wx != null else "clear"),
		" heroes=", (life.hero_count if life != null else 0),
		" civ=", (life.civ_count if life != null else 0))
	for cl2 in _hud_hidden:
		if is_instance_valid(cl2):
			(cl2 as CanvasLayer).visible = true
	_hud_hidden.clear()
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	if _shot_vp != null:
		_shot_vp.queue_free()
		_shot_vp = null
	_shot_cam = null
	_shot_stage = 3


func tick(delta: float) -> void:
	if not built:
		return
	frames += 1
	if dn != null:
		dn.tick(delta)
	if wx != null:
		wx.tick(delta)
	t += delta
	_maybe_shot()
	if life != null:
		life.tick(delta, t)
	if au != null:
		var _ws: String = (wx.state if wx != null else "clear")
		var _day := true
		if dn != null and dn.sky3d != null:
			_day = dn.sky3d.is_day()
		au.tick(delta, _ws, _day)


func status() -> Dictionary:
	return {
		"built": built,
		"frames": frames,
		"build_ms": build_ms,
		"hour": (dn.sky3d.tod.current_time if dn != null and dn.sky3d != null and dn.sky3d.tod != null else -1.0),
	}
