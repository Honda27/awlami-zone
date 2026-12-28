extends SceneTree
# AWLAMY LIVING WORLD — AUTOMATED_QA (probe)
# اختبار وحدة النهار/الليل لوحدها: بيبني Environment زي اللعبة، بيركّب Sky3D،
# وبيمشي الوقت ويطبع أرقام (شمس/قمر/ساعة/خامة السما) وبعدها يقفل.
# التشغيل: godot --headless --path . --script scripts/living_world/lw_probe_daynight.gd

const DayNight = preload("res://scripts/living_world/lw_daynight.gd")
var _host: Node3D
var _dn
var _frames := 0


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
	we.environment = env
	_host.add_child(we)
	# شمس قديمة زي شمس اللعبة بالحرف (جروب "sun") عشان نتأكد إنها بتتقفل.
	var old := DirectionalLight3D.new()
	old.add_to_group("sun")
	old.light_energy = 1.25
	_host.add_child(old)
	_dn = DayNight.new(_host)
	print("LWPROBE env_ready ambient=", env.ambient_light_energy)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 1 and _dn != null:
		_dn.build()
	if _dn != null:
		_dn.tick(0.016)
	if _frames == 2:
		# ٣ ساعات من اليوم على ٣ لقطات: فجر، ضهر، ليل — أرقام مش كلام.
		_dn.set_hour(5.5)
	if _frames == 6:
		_dn.set_hour(12.0)
	if _frames == 10:
		_dn.set_hour(22.0)
	if _frames >= 14:
		print("LWPROBE done frames=", _frames)
		return true
	return false
