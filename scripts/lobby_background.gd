extends Node3D
# ٢٩-١٢: خلفية اللوبي الحية — حركة كاميرا + شمس بتتحرك + ظل، بأقل تكلفة على الموبايل.
# الفكرة: كل حاجة تتحرك بـsteps مش كل فريم. الشمس بتتحدث ١٠ مرة/ثانية (الظل مش بيترسم
# ٦٠ مرة)، والكاميرا بتتحرك كل فريم (تحويل واحد، مفيش أي حساب تقيل).
# القياس الذاتي: كل ثانية بيطبع سطر LOBBY فيه تكلفة السكربت نفسه بالميكروثانية.

@export var camera_path: NodePath
@export var sun_path: NodePath
@export var center := Vector3.ZERO
@export var orbit_radius := 26.0
@export var orbit_height := 9.0
@export var orbit_speed_deg := 2.5      # درجة/ثانية — دورة كاملة كل ١٤٤ ثانية
@export var bob_amplitude := 0.35
@export var bob_speed := 0.7
@export var sun_speed_deg := 1.2        # درجة/ثانية — يوم كامل كل ٥ دقايق
@export var shadow_hz := 10.0           # تحديث الشمس/الظل ١٠ مرة/ثانية
@export var look_ahead := 3.0

var _t := 0.0
var _sun_acc := 0.0
var _us_sum := 0
var _frames := 0
var _last_report := 0
var _cam: Camera3D
var _sun: DirectionalLight3D
var _sun_base := Vector3.ZERO
var _orbit := 0.0


func _ready() -> void:
	_cam = get_node_or_null(camera_path) as Camera3D
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	if _cam == null:
		_cam = get_viewport().get_camera_3d()
	if _sun != null:
		_sun_base = _sun.rotation_degrees
	_last_report = Time.get_ticks_msec()
	print("LOBBY on cam=", (_cam != null), " sun=", (_sun != null), " shadow_hz=", shadow_hz,
		" orbit_speed=", orbit_speed_deg, " sun_speed=", sun_speed_deg)


func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_t += dt
	_orbit = fmod(_orbit + orbit_speed_deg * dt, 360.0)
	if _cam != null:
		var a := deg_to_rad(_orbit)
		var p := center + Vector3(cos(a) * orbit_radius, orbit_height + sin(_t * bob_speed) * bob_amplitude, sin(a) * orbit_radius)
		_cam.global_position = p
		var look := center + Vector3(cos(a) * look_ahead, 1.2, sin(a) * look_ahead)
		_cam.look_at(look, Vector3.UP)
	# الشمس بـsteps: مش بنلمسها إلا ١٠ مرة في الثانية
	_sun_acc += dt
	if _sun != null and _sun_acc >= 1.0 / maxf(shadow_hz, 1.0):
		_sun_acc = 0.0
		_sun.rotation_degrees = Vector3(_sun_base.x, fmod(_sun_base.y + _t * sun_speed_deg, 360.0), _sun_base.z)
	_us_sum += Time.get_ticks_usec() - t0
	_frames += 1
	var now := Time.get_ticks_msec()
	if now - _last_report >= 1000:
		var avg := float(_us_sum) / float(maxi(_frames, 1))
		print("LOBBY us_per_frame=%.1f frames=%d draw=%d fps=%d" % [
			avg, _frames, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			Engine.get_frames_per_second()])
		_us_sum = 0
		_frames = 0
		_last_report = now
