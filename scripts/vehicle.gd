extends CharacterBody3D
# 22-12: مركبة — عربية ب٤ عجلات، تركبها وتسوقها وتنزل منها

const MAX_SPEED := 24.0      # ~86 كم/س
const REVERSE_SPEED := 7.0
const ACCEL := 9.0
const BRAKE := 20.0
const DRAG := 3.2
const TURN_RATE := 1.7
var GRAVITY: float = 22.0  # من data/zone_modes.json (physics.gravity)

var driver = null
# 22-12: خطاف قياس — الاختبار بيحط قيمة هنا بدل ما يدوس كيبورد
var debug_throttle := 0.0
var debug_steer := 0.0
var speed := 0.0
var wheels: Array = []
var body_root: Node3D


func _ready() -> void:
	var _f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if _f != null:
		var _d = JSON.parse_string(_f.get_as_text())
		if _d is Dictionary and _d.has("physics") and _d["physics"].has("gravity"):
			GRAVITY = float(_d["physics"]["gravity"])
	collision_layer = 4
	collision_mask = 1
	body_root = Node3D.new()
	add_child(body_root)
	_build()


func _mat(c: Color, metal := 0.35, rough := 0.55) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	body_root.add_child(mi)
	return mi


func _build() -> void:
	var paint := _mat(Color(0.20, 0.28, 0.20), 0.45, 0.42)
	var dark := _mat(Color(0.09, 0.10, 0.09), 0.30, 0.70)
	var glass := _mat(Color(0.30, 0.42, 0.48), 0.60, 0.15)
	# الهيكل
	_box(Vector3(1.95, 0.55, 4.0), Vector3(0, 0.72, 0), paint)
	# الكابينة
	_box(Vector3(1.72, 0.62, 1.7), Vector3(0, 1.28, 0.25), paint)
	# زجاج أمامي وخلفي
	_box(Vector3(1.58, 0.44, 0.10), Vector3(0, 1.30, 1.12), glass, Vector3(deg_to_rad(-12), 0, 0))
	_box(Vector3(1.58, 0.40, 0.10), Vector3(0, 1.30, -0.62), glass)
	# شنطة خلفية
	_box(Vector3(1.80, 0.42, 1.2), Vector3(0, 1.12, -1.42), dark)
	# صندوق أمامي ومصد
	_box(Vector3(1.90, 0.34, 0.35), Vector3(0, 0.62, 2.0), dark)
	# قضيب سقف
	_box(Vector3(0.10, 0.10, 2.2), Vector3(-0.80, 1.66, -0.1), dark)
	_box(Vector3(0.10, 0.10, 2.2), Vector3(0.80, 1.66, -0.1), dark)
	_box(Vector3(1.70, 0.10, 0.10), Vector3(0, 1.66, 1.0), dark)
	# فوانيس
	var lamp := _mat(Color(1.0, 0.95, 0.75), 0.0, 0.2)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.93, 0.7)
	lamp.emission_energy_multiplier = 1.6
	_box(Vector3(0.30, 0.22, 0.10), Vector3(-0.62, 0.86, 2.02), lamp)
	_box(Vector3(0.30, 0.22, 0.10), Vector3(0.62, 0.86, 2.02), lamp)
	# العجلات
	var rubber := _mat(Color(0.07, 0.07, 0.08), 0.1, 0.85)
	var rim := _mat(Color(0.55, 0.56, 0.58), 0.8, 0.35)
	for p in [Vector3(-0.98, 0.47, 1.35), Vector3(0.98, 0.47, 1.35), Vector3(-0.98, 0.47, -1.35), Vector3(0.98, 0.47, -1.35)]:
		var w := Node3D.new()
		w.position = p
		body_root.add_child(w)
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.47
		cyl.bottom_radius = 0.47
		cyl.height = 0.36
		var wm := MeshInstance3D.new()
		wm.mesh = cyl
		wm.material_override = rubber
		wm.rotation = Vector3(0, 0, deg_to_rad(90))
		w.add_child(wm)
		var disc := CylinderMesh.new()
		disc.top_radius = 0.22
		disc.bottom_radius = 0.22
		disc.height = 0.38
		var dm := MeshInstance3D.new()
		dm.mesh = disc
		dm.material_override = rim
		dm.rotation = Vector3(0, 0, deg_to_rad(90))
		w.add_child(dm)
		wheels.append(w)
	# 22-12: رفارف فوق العجلات + شبكة — الجسم كان صندوق سادة
	for fx in [-0.98, 0.98]:
		for fz in [1.35, -1.35]:
			_box(Vector3(0.30, 0.22, 1.10), Vector3(fx, 0.92, fz), dark)
	_box(Vector3(1.10, 0.26, 0.10), Vector3(0, 0.72, 2.03), dark)
	# كوليزر الهيكل
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.95, 1.3, 4.0)
	cs.shape = bs
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)


func seat_position() -> Vector3:
	return global_position + global_transform.basis * Vector3(0, 1.45, 0.35)


func enter(who) -> void:
	driver = who
	speed = 0.0
	Sfx.vehicle_enter(global_position)
	Sfx.vehicle_engine(true)
	print("VEHICLE event=enter speed=0.0 pos=", snappedf(global_position.x, 0.1), ",", snappedf(global_position.z, 0.1))


func leave():
	Sfx.vehicle_exit(global_position)
	Sfx.vehicle_engine(false)
	print("VEHICLE event=exit speed=", snappedf(speed, 0.1), " pos=", snappedf(global_position.x, 0.1), ",", snappedf(global_position.z, 0.1))
	var who = driver
	driver = null
	speed = 0.0
	if who != null:
		who.global_position = global_position + global_transform.basis * Vector3(2.2, 1.2, 0)
		who.velocity = Vector3.ZERO
	return who


func _physics_process(delta: float) -> void:
	if driver == null:
		velocity.y -= GRAVITY * delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	var fwd_in: float = debug_throttle if debug_throttle != 0.0 else float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	var steer: float = debug_steer if debug_steer != 0.0 else float(Input.is_physical_key_pressed(KEY_A)) - float(Input.is_physical_key_pressed(KEY_D))
	if fwd_in > 0.0:
		speed = minf(MAX_SPEED, speed + ACCEL * delta)
	elif fwd_in < 0.0:
		speed = maxf(-REVERSE_SPEED, speed - BRAKE * delta)
	else:
		speed = move_toward(speed, 0.0, DRAG * delta * 2.0)
	# الدركسيون بيلف أكتر لما تكون بطيء
	var grip: float = clampf(absf(speed) / 6.0, 0.15, 1.0)
	rotation.y += steer * TURN_RATE * delta * grip * signf(speed if absf(speed) > 0.1 else 1.0)
	velocity = -global_transform.basis.z * speed
	velocity.y -= GRAVITY * delta
	move_and_slide()
	for w in wheels:
		w.rotation.x -= speed * delta / 0.42
