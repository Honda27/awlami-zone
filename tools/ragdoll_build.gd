# قياس الراجدول بعظام المحرك نفسها: PhysicalBoneSimulator3D + PhysicalBone3D.
# الافتراضي: سكلتون متبني في الكود (٦ عظام) عشان يتقاس بدون import.
# ولو اتبعت مسار glb كوسيط، بيحمّل الشخصية الحقيقية.
extends SceneTree

var _frames := 0
var _sim: PhysicalBoneSimulator3D
var _skel: Skeleton3D
var _watch: Array[PhysicalBone3D] = []
var _start: Array[Vector3] = []
var _maxd := 0.0
var _bodies := 0
var _t0 := 0
var _tag := ""

func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and String(args[0]).ends_with(".glb"):
		var packed: PackedScene = load(String(args[0]))
		if packed == null:
			print("RAGDOLL FAIL load=%s" % args[0])
			quit(1)
			return
		var inst: Node = packed.instantiate()
		root.add_child(inst)
		_skel = _find_skel(inst)
		_tag = String(args[0]).get_file().get_basename()
	else:
		_skel = _synthetic()
		_tag = "synthetic6"
	if _skel == null:
		print("RAGDOLL FAIL no_skeleton tag=%s" % _tag)
		quit(1)
		return
	var mod = load("res://scripts/ragdoll.gd")
	_sim = mod.attach(_skel)
	for c in _sim.get_children():
		if c is PhysicalBone3D:
			_bodies += 1
			if _watch.size() < 6:
				_watch.append(c)
	print("RAGDOLL_BUILD tag=%s bones=%d bodies=%d simulator=%s ms=%d" % [
		_tag, _skel.get_bone_count(), _bodies, str(_sim != null), Time.get_ticks_msec() - _t0])
	if _bodies == 0:
		quit(3)
		return
	_sim.physical_bones_start_simulation()
	for b in _watch:
		_start.append((b as Node3D).global_position)

func _synthetic() -> Skeleton3D:
	var s := Skeleton3D.new()
	s.name = "Skeleton3D"
	root.add_child(s)
	var names := ["root", "spine", "head", "arm_l", "arm_r", "leg_l"]
	var offs := [Vector3.ZERO, Vector3(0, 0.45, 0), Vector3(0, 0.30, 0), Vector3(0.18, 0.25, 0), Vector3(-0.18, 0.25, 0), Vector3(0, -0.45, 0)]
	for i in names.size():
		s.add_bone(names[i])
		if i > 0:
			s.set_bone_parent(i, 0 if i < 3 else (1 if i >= 3 and i < 5 else 0))
		s.set_bone_rest(i, Transform3D(Basis(), offs[i]))
	return s

func _physics_process(_delta: float) -> bool:
	_frames += 1
	for i in _watch.size():
		var d: float = _watch[i].global_position.distance_to(_start[i])
		if d > _maxd:
			_maxd = d
	if _frames >= 90:
		print("RAGDOLL_PROOF tag=%s frames=%d bodies=%d simulating=%s max_move_m=%.4f" % [
			_tag, _frames, _bodies, str(_sim.is_simulating_physics()), _maxd])
		quit(0 if _maxd > 0.001 else 2)
	return false

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skel(c)
		if s != null:
			return s
	return null
