extends Node3D
# ٢٩-١٢: مركبة بعجلات حقيقية (VehicleBody3D + VehicleWheel3D) — قياس مسافة وسرعة.
# الرقم: سرعة بعد ٢ ثانية + مسافة مقطوعة، مش إحساس.

var body: VehicleBody3D
var wheels: Array = []


func build(pos: Vector3 = Vector3.ZERO) -> void:
	body = VehicleBody3D.new()
	body.position = pos
	body.mass = 1200.0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 0.6, 4.0)
	col.shape = box
	body.add_child(col)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.8, 0.6, 4.0)
	mesh.mesh = bm
	body.add_child(mesh)
	for p in [Vector3(-0.8, -0.1, 1.3), Vector3(0.8, -0.1, 1.3), Vector3(-0.8, -0.1, -1.3), Vector3(0.8, -0.1, -1.3)]:
		var w := VehicleWheel3D.new()
		w.position = p
		w.wheel_radius = 0.35
		w.wheel_friction_slip = 3.0
		w.suspension_stiffness = 40.0
		w.suspension_travel = 0.25
		w.damping_compression = 2.0
		w.damping_relaxation = 2.5
		w.use_as_traction = p.z > 0.0
		w.use_as_steering = p.z > 0.0
		body.add_child(w)
		wheels.append(w)
	add_child(body)
	print("VEHICLE built wheels=", wheels.size(), " mass=", int(body.mass))


func drive(seconds: float) -> Dictionary:
	if body == null:
		return {}
	var start: Vector3 = body.global_position
	body.engine_force = 3000.0
	await get_tree().create_timer(seconds).timeout
	var dist: float = start.distance_to(body.global_position)
	var kmh: float = body.linear_velocity.length() * 3.6
	body.engine_force = 0.0
	print("VEHICLE drive_s=%.1f dist_m=%.2f speed_kmh=%.1f wheels_on_ground=%d" % [seconds, dist, kmh, _grounded()])
	return {"dist_m": dist, "speed_kmh": kmh, "grounded": _grounded()}


func _grounded() -> int:
	var c := 0
	for w in wheels:
		if (w as VehicleWheel3D).is_in_contact():
			c += 1
	return c
