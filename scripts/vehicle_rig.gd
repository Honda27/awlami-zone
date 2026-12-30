# عربية بعجلات المحرك نفسه: VehicleBody3D + VehicleWheel3D.
# كل رقم هنا منقول من ديمو جودت الرسمي 3d/truck_town/vehicles/car_base.tscn — مش مخترع:
# wheel_radius 0.25 · suspension_travel 2.0 · suspension_stiffness 40.0 · damping_compression 0.88
# wheel_friction_slip 1.0 · wheel_roll_influence 0.4 · center_of_mass_mode 1
# مواقع العجل: أمامي z=+1.10416 · خلفي z=-0.783403 · x=±0.573678 · y=0.115169
# الأربعة traction، والاتنين الأماميين steering.
extends RefCounted

const WHEEL_RADIUS := 0.25
const SUSPENSION_TRAVEL := 2.0
const SUSPENSION_STIFFNESS := 40.0
const DAMPING_COMPRESSION := 0.88
const WHEEL_FRICTION_SLIP := 1.0
const WHEEL_ROLL_INFLUENCE := 0.4
const WHEEL_Y := 0.115169
const WHEEL_X := 0.573678
const FRONT_Z := 1.10416
const REAR_Z := -0.783403
const STEER_LIMIT := 0.4
const BRAKE_STRENGTH := 2.0
const ENGINE_FORCE := 40.0

# scale بيسمح إن الموديل الجاهز أكبر/أصغر من الديمو — بيتقاس من حدود الموديل، مش بيتخمّن.
static func build(body_mesh: Node3D = null, wheel_mesh: PackedScene = null, scale := 1.0) -> VehicleBody3D:
	var car := VehicleBody3D.new()
	car.name = "Vehicle"
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0, -0.15 * scale, 0)
	if body_mesh != null:
		body_mesh.name = "BodyMesh"
		body_mesh.scale = Vector3.ONE * scale
		car.add_child(body_mesh)
	var spots := [
		[Vector3(WHEEL_X, WHEEL_Y, FRONT_Z), true, true],
		[Vector3(-WHEEL_X, WHEEL_Y, FRONT_Z), true, true],
		[Vector3(WHEEL_X, WHEEL_Y, REAR_Z), true, false],
		[Vector3(-WHEEL_X, WHEEL_Y, REAR_Z), true, false],
	]
	var i := 1
	for s in spots:
		var w := VehicleWheel3D.new()
		w.name = "Wheel%d" % i
		w.position = (s[0] as Vector3) * scale
		w.use_as_traction = bool(s[1])
		w.use_as_steering = bool(s[2])
		w.wheel_radius = WHEEL_RADIUS * scale
		w.wheel_rest_length = 0.15 * scale
		w.suspension_travel = SUSPENSION_TRAVEL * scale
		w.suspension_stiffness = SUSPENSION_STIFFNESS
		w.damping_compression = DAMPING_COMPRESSION
		w.wheel_friction_slip = WHEEL_FRICTION_SLIP
		w.wheel_roll_influence = WHEEL_ROLL_INFLUENCE
		if wheel_mesh != null:
			var wm: Node3D = wheel_mesh.instantiate()
			wm.name = "Mesh"
			wm.scale = Vector3.ONE * scale
			w.add_child(wm)
		else:
			# عجلة مرئية من غير أي ملف خارجي — أسطوانة المحرك نفسها.
			var cyl := CylinderMesh.new()
			cyl.top_radius = WHEEL_RADIUS * scale
			cyl.bottom_radius = WHEEL_RADIUS * scale
			cyl.height = 0.18 * scale
			var wmi := MeshInstance3D.new()
			wmi.name = "Mesh"
			wmi.mesh = cyl
			wmi.rotation_degrees = Vector3(0, 0, 90)
			var wmat := StandardMaterial3D.new()
			wmat.albedo_color = Color(0.12, 0.12, 0.13)
			wmi.material_override = wmat
			w.add_child(wmi)
		car.add_child(w)
		i += 1
	return car

# نفس سطر السواقة في الديمو: steer من -STEER_LIMIT لـ+STEER_LIMIT، وengine_force على الأربعة.
static func drive(car: VehicleBody3D, steer: float, throttle: float, brake := false) -> void:
	if car == null:
		return
	for c in car.get_children():
		if c is VehicleWheel3D:
			(c as VehicleWheel3D).brake = BRAKE_STRENGTH if brake else 0.0
	car.steering = clampf(steer, -STEER_LIMIT, STEER_LIMIT)
	car.engine_force = 0.0 if brake else ENGINE_FORCE * clampf(throttle, -1.0, 1.0)
