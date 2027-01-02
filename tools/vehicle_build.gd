# قياس العربية: أرض ثابتة + VehicleBody3D بعجل المحرك + إعدادات ديمو جودت، ١٨٠ فريم فيزيا.
extends SceneTree

var _car: VehicleBody3D
var _frames := 0
var _contacts := 0
var _max_speed := 0.0
var _t0 := 0

func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	cs.shape = box
	floor_body.add_child(cs)
	floor_body.position = Vector3(0, -0.5, 0)
	root.add_child(floor_body)

	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 0.45, 2.2)
	mesh.mesh = bm
	var mod = load("res://scripts/vehicle_rig.gd")
	_car = mod.build(mesh, null, 1.0)
	_car.position = Vector3(0, 0.45, 0)
	root.add_child(_car)
	print("VEHICLE_BUILD wheels=%d mass=%.2f radius=%.2f stiffness=%.1f damping=%.2f ms=%d" % [
		_count_wheels(), _car.mass, 0.25, 40.0, 0.88, Time.get_ticks_msec() - _t0])

func _count_wheels() -> int:
	var n := 0
	for c in _car.get_children():
		if c is VehicleWheel3D:
			n += 1
	return n

func _physics_process(delta: float) -> bool:
	_frames += 1
	var mod = load("res://scripts/vehicle_rig.gd")
	mod.drive(_car, 0.0, 1.0, false)
	var spd: float = _car.linear_velocity.length()
	if spd > _max_speed:
		_max_speed = spd
	var touching := 0
	for c in _car.get_children():
		if c is VehicleWheel3D and (c as VehicleWheel3D).is_in_contact():
			touching += 1
	if _frames == 30:
		_contacts = touching
	if _frames >= 180:
		print("VEHICLE_PROOF frames=%d max_speed_mps=%.3f kmh=%.1f contacts_at30=%d contacts_now=%d engine_force=%.1f" % [
			_frames, _max_speed, _max_speed * 3.6, _contacts, touching, _car.engine_force])
		quit(0 if (_max_speed > 0.5 and touching > 0) else 2)
	return false
