extends Node
# ٢٩-١٢: فيزياء LOD — الأجسام البعيدة تتحول kinematics أو تتحاكى بمعدل أقل.
# القاعدة: الجسم البعيد مش محتاج محاكاة كاملة؛ القريب بس.
# القياس: عدد الأجسام النشطة + physics_ms قبل/بعد (سطر PERF).

@export var far_m := 40.0
@export var very_far_m := 90.0
@export var slow_hz := 10.0
var tracked: Array = []
var _acc := 0.0
var stat := {"full": 0, "slow": 0, "kinematic": 0}


func track(body: RigidBody3D) -> void:
	if body == null or body in tracked:
		return
	body.add_to_group("phys_active")
	body.add_to_group("phys_lod")
	tracked.append(body)


func _camera() -> Camera3D:
	var vp := get_viewport()
	return vp.get_camera_3d() if vp != null else null


func _process(dt: float) -> void:
	var cam := _camera()
	if cam == null:
		return
	_acc += dt
	var do_slow := _acc >= (1.0 / maxf(slow_hz, 1.0))
	if do_slow:
		_acc = 0.0
	stat["full"] = 0
	stat["slow"] = 0
	stat["kinematic"] = 0
	for b in tracked:
		if not is_instance_valid(b):
			continue
		var d := cam.global_position.distance_to((b as Node3D).global_position)
		if d <= far_m:
			(b as RigidBody3D).freeze = false
			(b as RigidBody3D).sleeping = false
			stat["full"] += 1
		elif d <= very_far_m:
			# تحاكى بمعدل أقل: نجمّدها بين النبضات
			(b as RigidBody3D).freeze = not do_slow
			stat["slow"] += 1
		else:
			(b as RigidBody3D).freeze = true
			stat["kinematic"] += 1


func report() -> String:
	return "PHYSLOD full=%d slow=%d frozen=%d far_m=%.0f very_far_m=%.0f hz=%.0f" % [
		stat["full"], stat["slow"], stat["kinematic"], far_m, very_far_m, slow_hz]
