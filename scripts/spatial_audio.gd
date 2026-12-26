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

@export var occlusion_mask: int = 1
@export var report := false

var occluded := false
var cutoff_hz := OPEN_CUTOFF_HZ
var atten_db := 0.0
var last_distance := 0.0

var _bus_index := -1
var _lowpass: AudioEffectLowPassFilter


func _ready() -> void:
	# التخفيف بالمسافة بيتحسب هنا وبيتحط في volume_db، فبنقفل تخفيف المحرك
	# عشان الرقم اللي بنقيسه هو الرقم اللي بيتشغل فعلًا.
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_make_bus()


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


func _physics_process(_delta: float) -> void:
	var listener := get_viewport().get_camera_3d() if is_inside_tree() else null
	var ear := global_position
	if listener != null:
		ear = listener.global_position
	last_distance = ear.distance_to(global_position)
	atten_db = -20.0 * log(maxf(last_distance, ATTENUATION_REF_M)) / log(10.0)
	var hit := _ray(ear)
	occluded = not hit.is_empty()
	var want := OPEN_CUTOFF_HZ
	if occluded:
		# نسبة الحجب: الحاجز قريب من المصدر = خنق أقوى
		var hp: Vector3 = hit.get("position", ear)
		var block_at: float = clampf(hp.distance_to(global_position) / maxf(last_distance, 0.001), 0.0, 1.0)
		want = lerpf(OCCLUDED_CUTOFF_HZ, 4000.0, block_at)
	cutoff_hz = want
	if _lowpass != null and _bus_index >= 0:
		_lowpass.cutoff_hz = want
	volume_db = atten_db
	if report:
		print("AUDIO3D dist=%.1f att_db=%.1f occluded=%s cutoff_hz=%.0f" % [last_distance, atten_db, str(occluded), cutoff_hz])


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
