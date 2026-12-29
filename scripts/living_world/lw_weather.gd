extends RefCounted
# AWLAMY LIVING WORLD — WEATHER_SYSTEM
# الطقس: صحو · غبار · مطر · عاصفة. كل حالة ليها مدة عشوائية وبتغيّر:
#   المطر (جزيئات) · الضباب (كثافة ولون) · قوة الضوء (الشمس/القمر) · الريح (رقم بيقراه أي نظام تاني).
# المطر من nimblux_fx (MIT) — شيدر بس، صفر تكستشر.
# مش بيملك تضاريس ولا مياه ولا نبات — بيبعت الريح والمطر كأرقام وبس.

const RAIN_SCRIPT := "res://addons/nimblux_fx/nodes_3d/nimblux_rain_3d.gd"

# مدة كل حالة بالثواني (أقل/أكثر) + الأرقام اللي بتتحكم في الجو
const ENVCFG = preload("res://scripts/env.gd")
const STATES := {
	"clear": {"min_s": 90.0, "max_s": 200.0, "drops": 0, "fog_begin_mul": 1.00, "fog_end_mul": 1.00,
		"fog_color": Color(0.86, 0.78, 0.62), "light_mul": 1.0, "wind": 0.15, "ambient_mul": 1.0},
	"dust": {"min_s": 40.0, "max_s": 90.0, "drops": 0, "fog_begin_mul": 0.45, "fog_end_mul": 0.90,
		"fog_color": Color(0.78, 0.62, 0.36), "light_mul": 0.75, "wind": 0.9, "ambient_mul": 0.85},
	"rain": {"min_s": 60.0, "max_s": 150.0, "drops": 9000, "fog_begin_mul": 0.80, "fog_end_mul": 1.40,
		"fog_color": Color(0.62, 0.66, 0.70), "light_mul": 0.55, "wind": 0.5, "ambient_mul": 0.7},
	"storm": {"min_s": 40.0, "max_s": 90.0, "drops": 22000, "fog_begin_mul": 0.35, "fog_end_mul": 0.80,
		"fog_color": Color(0.44, 0.47, 0.52), "light_mul": 0.32, "wind": 1.0, "ambient_mul": 0.55},
}
const ORDER := ["clear", "dust", "rain", "storm"]

var W = null
var env = null
var rain = null
var state := "clear"
var wind := 0.0
var time_left := 0.0
var _rng := RandomNumberGenerator.new()
var _last_report_ms := 0
var _transitions := 0
var auto_cycle := true


func _init(host) -> void:
	W = host


func build(world_env: Environment) -> void:
	env = world_env
	_rng.seed = 20261228
	var script: Script = load(RAIN_SCRIPT)
	if script != null:
		rain = script.new()
		rain.name = "LW_Rain"
		rain.max_drops = 22000
		rain.visible = false
		W.add_child(rain)
	else:
		print("LW_WEATHER FAIL rain_script_missing path=", RAIN_SCRIPT)
	# ٢٩-١٢ (main ٧:٢٥): طبقة جو من أدون weather (Weather3D) — تتعمل بس لو الأدون موجود.
	_make_addon_layer()
	_apply("clear", true)
	time_left = 25.0
	print("LW_WEATHER build rain=", rain != null, " states=", STATES.size(), " state=", state,
		" drops=", (rain.max_drops if rain != null else 0), " addon_layer=", _addon_layer != null)


var _addon_layer = null

# ٢٩-١٢: أدون weather (MIT) كطبقة جو مستقلة جنب نظام الحالة الموجود.
# مبياخدش قرار الطقس — بيترسم بس، والحالة بتتغذّى له من _apply.
func _make_addon_layer() -> void:
	var p := "res://addons/weather/weather_3d.gd"
	if not ResourceLoader.exists(p):
		print("LW_WEATHER_LAYER addon=weather3d present=false")
		return
	var sc: Script = load(p)
	if sc == null:
		print("LW_WEATHER_LAYER addon=weather3d load_failed")
		return
	_addon_layer = sc.new()
	_addon_layer.name = "LW_WeatherAddon"
	W.add_child(_addon_layer)
	print("LW_WEATHER_LAYER addon=weather3d present=true created=true class=", _addon_layer.get_class())


func tick(delta: float) -> void:
	if auto_cycle:
		time_left -= delta
		if time_left <= 0.0:
			_next_state()
	_follow_camera()
	var now := Time.get_ticks_msec()
	if now - _last_report_ms >= 5000:
		_last_report_ms = now
		_report("tick")


func _next_state() -> void:
	var idx := ORDER.find(state)
	idx = (idx + 1) % ORDER.size()
	_apply(ORDER[idx], false)


func _apply(new_state: String, silent: bool) -> void:
	state = new_state
	var s: Dictionary = STATES[state]
	time_left = _rng.randf_range(float(s["min_s"]), float(s["max_s"]))
	wind = float(s["wind"])
	_transitions += 1
	if rain != null:
		var drops := int(s["drops"])
		rain.max_drops = maxi(drops, 100)
		rain.visible = drops > 0
		rain.emission = 0.45 if state == "storm" else 0.25
		rain.fall_speed = 26.0 if state == "storm" else 13.0
	if env != null:
		env.fog_mode = Environment.FOG_MODE_DEPTH
		# ٢٩-١٢ (main): الطقس بيعدّل نسبة على أساس env.gd، مش بيستبدل الرقم.
		env.fog_depth_begin = ENVCFG.FOG_BEGIN * float(s["fog_begin_mul"])
		env.fog_depth_end = ENVCFG.FOG_END * float(s["fog_end_mul"])
		env.fog_light_color = s["fog_color"]
		env.ambient_light_energy = 0.55 * float(s["ambient_mul"])
	if not silent:
		_report("change")


func _follow_camera() -> void:
	if rain == null or not rain.visible:
		return
	var cam: Camera3D = null
	var vp: Viewport = W.get_viewport()
	if vp != null:
		cam = vp.get_camera_3d()
	if cam == null:
		return
	rain.global_position = cam.global_position + Vector3(0.0, 6.0, 0.0)
	if rain.has_method("set_ground_height"):
		rain.set_ground_height(cam.global_position.y - 3.0)


func _report(tag: String) -> void:
	var drops := 0
	if rain != null and rain.visible:
		drops = rain.max_drops
	var fb := -1.0
	var fe := -1.0
	var amb := -1.0
	if env != null:
		fb = env.fog_depth_begin
		fe = env.fog_depth_end
		amb = env.ambient_light_energy
	print("LW_WEATHER tag=", tag, " state=", state, " drops=", drops, " wind=", snappedf(wind, 0.01),
		" fog_begin=", fb, " fog_end=", fe, " ambient=", snappedf(amb, 0.01),
		" transitions=", _transitions, " time_left=", snappedf(time_left, 0.1))


func set_state(s: String) -> void:
	if STATES.has(s):
		_apply(s, false)


func status() -> Dictionary:
	return {"state": state, "wind": wind, "drops": (rain.max_drops if rain != null and rain.visible else 0)}


# ٢٩-١٢ (main): الطقس بيضاعف أمبيَنت النهار/الليل — مش بيكتب رقمه فوقه.
func ambient_mul_now() -> float:
	return float((STATES[state] as Dictionary).get("ambient_mul", 1.0))
