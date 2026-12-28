extends SceneTree
# AWLAMY LIVING WORLD — AUTOMATED_QA (probe + كادر)
# بيبني بيئة زي اللعبة، بيركّب Sky3D، بيحط أرض ومكعبات عشان الشمس والظل يبانوا،
# وبيلقط ٣ كادرات (فجر ٥:٣٠ · ضهر ١٢:٠٠ · ليل ٢٢:٠٠) في /workspace/shots.
# التشغيل: xvfb-run -a godot --path . --rendering-driver opengl3 --script scripts/living_world/lw_probe_daynight.gd

const DayNight = preload("res://scripts/living_world/lw_daynight.gd")
const Weather = preload("res://scripts/living_world/lw_weather.gd")
const Life = preload("res://scripts/living_world/lw_npc_life.gd")
const WorldAudio = preload("res://scripts/living_world/lw_audio.gd")
const SHOT_DIR := "/workspace/shots"

func _dump_stars(tag: String) -> void:
	if _dn == null or _dn.sky3d == null or _dn.sky3d.sky == null or _dn.sky3d.sky.sky_material == null:
		print("LW_STARS ", tag, " no_material")
		return
	var sm := _dn.sky3d.sky.sky_material as ShaderMaterial
	print("LW_STARS ", tag,
		" starfield=", sm.get_shader_parameter("starfield_enabled"),
		" starmap=", sm.get_shader_parameter("starmap_enabled"),
		" star_color=", sm.get_shader_parameter("star_field_color"),
		" scint=", sm.get_shader_parameter("star_scintillation"),
		" moon_en=", sm.get_shader_parameter("moon_enabled"),
		" moon_size=", sm.get_shader_parameter("moon_size"))
const HOURS := [5.5, 12.0, 22.0]
const TAGS := ["dawn", "noon", "night"]

var _host: Node3D
var _dn
var _wx
var _life
var _au
var _cam: Camera3D
var _frames := 0
var _step := 0
var _wait := 0
var _rain_done := false
var _rain_shot := false
var _life_shot := false
var _hero_shot := false
var _dust_shot := false
var _dust_wait := -1
var _hero_cam_set := false
var _hero_wait := 0
var _animal_shot := false
var _animal_set := false
var _animal_wait := 0


func _initialize() -> void:
	_host = Node3D.new()
	_host.name = "LWProbeHost"
	root.add_child(_host)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.80)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.86, 0.78, 0.62)
	env.fog_depth_begin = 60.0
	env.fog_depth_end = 900.0
	we.environment = env
	_host.add_child(we)
	var old := DirectionalLight3D.new()
	old.add_to_group("sun")
	old.light_energy = 1.25
	_host.add_child(old)
	_make_ground()
	_cam = Camera3D.new()
	_cam.position = Vector3(6.0, 3.2, 12.0)
	_cam.look_at_from_position(Vector3(6.0, 3.2, 12.0), Vector3(0.0, 1.4, 0.0))
	_cam.fov = 62.0
	_host.add_child(_cam)
	_cam.current = true
	_dn = DayNight.new(_host)
	print("LWPROBE env_ready ambient=", env.ambient_light_energy)


func _make_ground() -> void:
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120.0, 120.0)
	plane.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.62, 0.55, 0.40)
	gm.roughness = 0.95
	plane.material_override = gm
	_host.add_child(plane)
	# مكعبات بترمي ظل طويل — عشان اتجاه الشمس يبان في الكادر
	for i in 5:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.2, 1.6 + float(i) * 0.7, 1.2)
		b.mesh = bm
		b.position = Vector3(-4.0 + float(i) * 2.2, 0.8 + float(i) * 0.35, -1.0)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.78, 0.72, 0.62)
		m.roughness = 0.8
		b.material_override = m
		_host.add_child(b)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 1:
		_dn.build()
		_wx = Weather.new(_host)
		_wx.build(_dn.env)
		_life = Life.new(_host)
		_life.build(_host, Callable(), Callable(), 40, 8, 14)
		_au = WorldAudio.new(_host)
		_au.build(_host)
		return false
	# المرحلة ١: ثلاث ساعات (فجر/ضهر/ليل)
	if _step < HOURS.size():
		if _wait == 0:
			_dn.set_hour(HOURS[_step])
			_wait = 1
			return false
		_wait += 1
		if _wait >= 4:
			_shot(TAGS[_step], HOURS[_step])
			_step += 1
			_wait = 0
		return false
	# المرحلة ٢: مطر — كادر رابع
	if not _rain_done:
		_rain_done = true
		_dn.set_hour(14.0)
		_wx.set_state("rain")
		_wait = 1
		return false
	if _wait < 6:
		_wait += 1
		_life.tick(0.05, float(_wait) * 0.05)
		_au.tick(0.05, "rain", true)
		return false
	if not _rain_shot:
		_rain_shot = true
		_shot("rain", 14.0)
		return false
	if not _dust_shot:
		_dust_shot = true
		_dn.set_hour(12.0)
		_wx.set_state("dust")
		_dust_wait = 0
		return false
	if _dust_wait >= 0 and _dust_wait < 6:
		_dust_wait += 1
		if _dust_wait >= 6:
			_shot("dust", 12.0)
		return false
	if not _hero_shot:
		_hero_shot = true
		_hero_wait = 0
		_wx.set_state("clear")
		_dn.set_hour(10.0)
		for _i in 30:
			_life.tick(0.08, float(_i) * 0.08)
		var h = _life.hero_nodes[0]["node"] if _life.hero_nodes.size() > 0 else null
		if h != null:
			var cfwd: Vector3 = -_cam.global_transform.basis.z
			cfwd.y = 0.0
			cfwd = cfwd.normalized()
			var spot: Vector3 = _cam.global_position + cfwd * 5.0
			spot.y = 0.0
			h.global_position = spot
			h.rotation.y = atan2(-cfwd.x, -cfwd.z)
			h.scale = Vector3(1.0, 1.0, 1.0)
			var apx: AnimationPlayer = _life._find_anim(h)
			if apx != null:
				apx.stop()
				print("LWDBG anim_stopped clips=", apx.get_animation_list().size())
			var sks: Array = h.find_children("*", "Skeleton3D", true, false)
			if sks.size() > 0:
				var sk0 := sks[0] as Skeleton3D
				print("LWDBG skel bones=", sk0.get_bone_count(), " pose0=", sk0.get_bone_pose_position(0),
					" global_pose0=", sk0.global_transform * sk0.get_bone_global_pose(0))
			var root_scale: Vector3 = h.global_transform.basis.get_scale()
			print("LWDBG hero_moved_to=", h.global_position, " world_scale=", root_scale, " cam=", _cam.global_position)
		if h != null:
			var meshes: Array = h.find_children("*", "MeshInstance3D", true, false)
			var vis := 0
			for m in meshes:
				var mi := m as MeshInstance3D
				if mi.is_visible_in_tree():
					vis += 1
			var mi0 := meshes[0] as MeshInstance3D
			var ab: AABB = mi0.mesh.get_aabb() if mi0.mesh != null else AABB()
			print("LWDBG hero pos=", h.global_position, " meshes=", meshes.size(), " visible=", vis,
				" aabb_size=", ab.size, " skinned=", mi0.skin != null, " cam=", _cam.global_position)
		_shot("heroes", 10.0)
		return false
	if not _animal_shot:
		_animal_shot = true
		_wx.set_state("clear")
		_dn.set_hour(9.5)
		for _i in 20:
			_life.tick(0.08, float(_i) * 0.08)
		# صف واحد قدام الكاميرا: آدمي ١٫٧ م + بقرة + حمار + كلب — الحجم بالوحدات
		var cfwd2: Vector3 = -_cam.global_transform.basis.z
		cfwd2.y = 0.0
		cfwd2 = cfwd2.normalized()
		var side2 := Vector3(-cfwd2.z, 0.0, cfwd2.x)
		var base2: Vector3 = _cam.global_position + cfwd2 * 9.0
		base2.y = 0.0
		var lineup := [-6.0, -2.0, 2.0, 6.0]
		for i in mini(_life.animals.size(), 3):
			var an: Node3D = _life.animals[i]["node"]
			var sp2: Vector3 = base2 + side2 * float(lineup[i + 1])
			sp2.y = 0.0
			an.global_position = sp2
			var ap2: AnimationPlayer = _life._find_anim(an)
			if ap2 != null and ap2.has_animation("Walk"):
				ap2.play("Walk")
			print("LWDBG animal_i=", i, " at=", sp2, " scale=", an.scale)
		if _life.hero_nodes.size() > 0:
			var hn: Node3D = _life.hero_nodes[0]["node"]
			var hp3: Vector3 = base2 + side2 * float(lineup[0])
			hp3.y = 0.0
			hn.global_position = hp3
			print("LWDBG human_at=", hp3)
		_animal_set = true
		return false
	if _animal_set:
		_animal_wait += 1
		_life.tick(0.05, float(_animal_wait) * 0.05)
		if _animal_wait < 6:
			return false
		_shot("animals", 9.5)
		return false
	if not _life_shot:
		_life_shot = true
		_wx.set_state("clear")
		_dn.set_hour(16.5)
		for _i in 40:
			_life.tick(0.08, float(_i) * 0.08)
		_shot("life", 16.5)
		return false
	print("LWPROBE done frames=", _frames)
	return true


func _shot(tag: String, hour: float) -> void:
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	RenderingServer.force_draw()
	var vp := root
	var img: Image = vp.get_texture().get_image()
	var path := SHOT_DIR + "/lw_daynight_" + tag + ".png"
	var err := img.save_png(path)
	if tag == "night":
		_dump_stars(tag)
		var sd2 = _dn.sky3d.sun
		var md2 = _dn.sky3d.moon
		print("LW_ATM tint=", _dn.sky3d.sky.atm_night_tint, " exposure=", _dn.sky3d.sky.exposure, " tonemap=", _dn.sky3d.sky.tonemap_level,
			" turbidity=", _dn.sky3d.sky.atm_turbidity, " shader=", _dn.sky3d.sky.sky_material.shader.resource_path)
		print("LW_LIGHTS sun_vis=", sd2.visible, " sun_e=", sd2.light_energy, " sun_dir_y=", snappedf(-sd2.global_transform.basis.z.y, 0.01),
			" moon_vis=", md2.visible, " moon_e=", md2.light_energy, " moon_dir_y=", snappedf(-md2.global_transform.basis.z.y, 0.01))
	var sun_e := -1.0
	var moon_e := -1.0
	if _dn.sky3d != null:
		sun_e = (_dn.sky3d.sun as DirectionalLight3D).light_energy
		moon_e = (_dn.sky3d.moon as DirectionalLight3D).light_energy
	if tag == "night":
		var w := img.get_width()
		var hh := img.get_height()
		var bright := 0
		var mx := 0
		for yy in range(0, int(hh * 0.45), 2):
			for xx in range(0, w, 2):
				var c := img.get_pixel(xx, yy)
				var lum := int(c.r * 255.0 * 0.299 + c.g * 255.0 * 0.587 + c.b * 255.0 * 0.114)
				if lum > mx:
					mx = lum
				if lum > 120:
					bright += 1
		print("LW_NIGHT_SKY pixels_sampled=", int(w / 2) * int(hh * 0.45 / 2), " bright=", bright, " max_lum=", mx)
	print("LWSHOT tag=", tag, " hour=", hour, " sun_e=", snappedf(sun_e, 0.01), " moon_e=", snappedf(moon_e, 0.01),
		" is_day=", _dn.sky3d.is_day(), " px=", img.get_width(), "x", img.get_height(),
		" err=", err, " path=", path)
