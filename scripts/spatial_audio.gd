extends AudioStreamPlayer3D
class_name SpatialAudio3D
## صوت مكاني بحجب — بديل Steam Audio من غير أي أدون.
##
## المسافة: AudioStreamPlayer3D بيتولى التخفيف، وإحنا بنحسب نفس الرقم وبنطبعه للقياس.
## الحجب: raycast من المستمع للمصدر. لو في حاجز، الباص بياخد LowPass بتردد بيتحسب من
## نسبة الحجب (كل ما الحاجز أقرب للمصدر، الصوت يتخنق أكتر).
## كل مصدر ليه باص خاص بيه (AudioEffectLowPassFilter واحد) عشان كل صوت يتخنق بقدره.
##
## الاستخدام:
##   var s := SpatialAudio3D.new()
##   s.stream = load("res://sfx/library/footsteps/grass_1.ogg")
##   s.max_distance = 40.0
##   add_child(s)
##   s.play()

const OCCLUDED_CUTOFF_HZ := 700.0
const OPEN_CUTOFF_HZ := 20000.0
const ATTENUATION_REF_M := 1.0  # قانون المسافة العكسية: ٦ ديسيبل كل ما المسافة تتباعد

const OCC = preload("res://scripts/audio_occlusion.gd")
const ECH = preload("res://scripts/audio_echo.gd")

@export var occlusion_mask: int = 1
@export var report := false

var occluded := false
var cutoff_hz := OPEN_CUTOFF_HZ
var atten_db := 0.0
var last_distance := 0.0

var _bus_index := -1
var _lowpass: AudioEffectLowPassFilter
var _occ = OCC.new()
var _echo = ECH.new()
var _echo_bus := -1
var _ray_us := 0.0
var _ray_n := 0
static var _echo_ready := false


func _ready() -> void:
	# التخفيف بالمسافة بيتحسب هنا وبيتحط في volume_db، فبنقفل تخفيف المحرك
	# عشان الرقم اللي بنقيسه هو الرقم اللي بيتشغل فعلًا.
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_occ.setup()
	_echo.setup()
	_make_bus()
	_make_echo_bus()


func _exit_tree() -> void:
	if _bus_index >= 0 and _bus_index < AudioServer.bus_count:
		AudioServer.remove_bus(_bus_index)
		_bus_index = -1


func _make_bus() -> void:
	var name := "occ_%d" % get_instance_id()
	AudioServer.add_bus()
	_bus_index = AudioServer.bus_count - 1
	AudioServer.set_bus_name(_bus_index, name)
	AudioServer.set_bus_send(_bus_index, "Master")
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = OPEN_CUTOFF_HZ
	AudioServer.add_bus_effect(_bus_index, _lowpass)
	bus = name


func _make_echo_bus() -> void:
	# باص صدى مشترك واحد — AudioEffectDelay، وكل مصدر بيبعت له لما المسافة تستوجب.
	if _echo_ready:
		for i in AudioServer.bus_count:
			if AudioServer.get_bus_name(i) == "Echo":
				_echo_bus = i
				break
		return
	AudioServer.add_bus()
	_echo_bus = AudioServer.bus_count - 1
	AudioServer.set_bus_name(_echo_bus, "Echo")
	AudioServer.set_bus_send(_echo_bus, "Master")
	var d := AudioEffectDelay.new()
	d.dry = 1.0
	d.tap1_active = true
	d.tap1_delay_ms = 0.0
	d.tap1_level_db = -18.0
	d.tap1_pan = 0.0
	d.feedback_active = true
	d.feedback_level_db = -9.1
	AudioServer.add_bus_effect(_echo_bus, d)
	_echo_ready = true


func _physics_process(_delta: float) -> void:
	var listener := get_viewport().get_camera_3d() if is_inside_tree() else null
	var ear := global_position
	if listener != null:
		ear = listener.global_position
	last_distance = ear.distance_to(global_position)
	atten_db = -20.0 * log(maxf(last_distance, ATTENUATION_REF_M)) / log(10.0)
	# الحجب والصدى من data/zone_audio.json — راي ورا راي لحد max_obstacles.
	var t0 := Time.get_ticks_usec()
	var p: Dictionary = _occ.apply(global_position, ear, get_world_3d().direct_space_state)
	_ray_us += float(Time.get_ticks_usec() - t0)
	_ray_n += 1
	occluded = int(p.get("obstacles", 0)) > 0
	cutoff_hz = float(p.get("lowpass_hz", OPEN_CUTOFF_HZ))
	var occ_db := float(p.get("volume_db", 0.0))
	volume_db = atten_db + occ_db
	if _lowpass != null and _bus_index >= 0:
		_lowpass.cutoff_hz = cutoff_hz
	var e: Dictionary = _echo.params_for(last_distance)
	if _echo_bus >= 0 and _bus_index >= 0:
		AudioServer.set_bus_send(_bus_index, "Echo" if bool(e.get("active", false)) else "Master")
		var fx := AudioServer.get_bus_effect(_echo_bus, 0)
		if fx is AudioEffectDelay:
			(fx as AudioEffectDelay).tap1_delay_ms = float(e.get("delay_ms", 0.0))
			(fx as AudioEffectDelay).tap1_level_db = float(e.get("wet_db", -80.0))
			(fx as AudioEffectDelay).feedback_level_db = linear_to_db(maxf(float(e.get("feedback", 0.0)), 0.0001))
	if report:
		print("AUDIO_OCC obstacles=%d lowpass_hz=%.0f occ_db=%.1f dist=%.1f" % [int(p.get("obstacles", 0)), cutoff_hz, occ_db, last_distance])
		print("AUDIO_ECHO active=%s delay_ms=%.1f wet_db=%.1f" % [str(e.get("active", false)), float(e.get("delay_ms", 0.0)), float(e.get("wet_db", 0.0))])
	if _ray_n >= 60:
		print("AUDIO_RAY calls=%d avg_us=%.1f" % [_ray_n, _ray_us / float(_ray_n)])
		_ray_us = 0.0
		_ray_n = 0


func _ray(ear: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	if space == null:
		return {}
	var from := ear
	var to := global_position
	if from.distance_to(to) < 0.05:
		return {}
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = occlusion_mask
	q.hit_from_inside = false
	return space.intersect_ray(q)
