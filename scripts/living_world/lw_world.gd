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
	life.build(self, hf, rf, 48, 10, 18)
	au = WorldAudio.new(self)
	au.build(self)
	built = true
	build_ms = Time.get_ticks_msec() - t0
	print("LW_CORE built=", built, " build_ms=", build_ms, " systems=daynight,weather,life,audio")


func tick(delta: float) -> void:
	if not built:
		return
	frames += 1
	if dn != null:
		dn.tick(delta)
	if wx != null:
		wx.tick(delta)
	t += delta
	if life != null:
		life.tick(delta, t)
	if au != null:
		var _ws := (wx.state if wx != null else "clear")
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
