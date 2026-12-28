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
var _shot_at := 6.0
var _shot_stage := 0
var _shot_cam: Camera3D = null
var _prev_cam: Camera3D = null
var _hud_hidden: Array = []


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
		# بنحط الشخصية قدام كاميرا اللاعب نفسها (الكاميرا الوحيدة المضمونة في الماتش)
		var hero: Node3D = null
		for h in life.hero_nodes:
			var n: Node3D = h["node"]
			if n != null and is_instance_valid(n):
				hero = n
				break
		if hero == null:
			print("LWSHOT FAIL no_valid_hero")
			_shot_stage = 3
			return
		var cam: Camera3D = null
		var vp0 := get_viewport()
		if vp0 != null:
			cam = vp0.get_camera_3d()
		if cam == null and H != null and H.game != null and H.game.player != null:
			var pc = H.game.player.get("cam")
			if pc is Camera3D:
				cam = pc
		if cam == null:
			print("LWSHOT FAIL no_player_cam")
			_shot_stage = 3
			return
		var fwd: Vector3 = -cam.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() < 0.01:
			fwd = Vector3.FORWARD
		fwd = fwd.normalized()
		var spot: Vector3 = cam.global_position + fwd * 3.4
		spot.y = float(H.game.height_at(spot.x, spot.z)) if H != null and H.game != null else spot.y
		hero.global_position = spot
		hero.rotation.y = atan2(-fwd.x, -fwd.z)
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
	var vp := get_viewport()
	var img: Image = vp.get_texture().get_image()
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
	if _shot_cam != null:
		_shot_cam.queue_free()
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
