extends SceneTree
# tools/ragdoll_probe.gd — ٢٩-١٢ (main): دليل قياس للراجدول، مش الحل النهائي.
# المشكلة المقيسة: مساحة الـrest من الراس للقدم = ٠.٠٠٤ وحدة في Male_Casual.glb،
# والمقياس راكب على عقدة تانية، فالجسم بينهار في شريط ٢ سم.
# السكربت بيقيس: rest_height (من عظام الهيكل) · mesh_height (من AABB المش) · scale = mesh/rest،
# وبعدين يبني راجدول مؤقت (RigidBody3D + PinJoint3D) مرة على مساحة الـrest الخام ومرة على المطبَّعة،
# ويطبع لكل واحدة: fell · y_range · spread_xz · physics_ms.
# usage: godot --headless --path . --script tools/ragdoll_probe.gd [-- models/char/Male_Casual.glb]

const FRAMES := 150
const FALL_EPS := 0.02

var _target := "res://models/char/Male_Casual.glb"
var _root: Node3D
var _skel: Skeleton3D
var _mesh_h := 0.0
var _rest_h := 0.0
var _scale := 1.0
var _bones: Array = []

func _initialize() -> void:
	for a in OS.get_cmdline_args():
		if a.ends_with(".glb"):
			_target = a if a.begins_with("res://") else "res://" + a
	print("RAGDOLL_SRC ", _target)
	if not _load():
		quit(1)
		return
	_run()

func _load() -> bool:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var p := _target
	if p.begins_with("res://"):
		p = ProjectSettings.globalize_path(p)
	if doc.append_from_file(p, st) != OK:
		print("RAGDOLL FAIL append_from_file ", p)
		return false
	var scn := doc.generate_scene(st)
	if scn == null:
		print("RAGDOLL FAIL generate_scene")
		return false
	_root = Node3D.new()
	get_root().add_child(_root)
	_root.add_child(scn)
	_skel = _find_skeleton(scn)
	if _skel == null:
		print("RAGDOLL FAIL no Skeleton3D")
		return false
	var inv := _root.global_transform.affine_inverse()
	# mesh_height من AABB كل MeshInstance3D
	var box := AABB()
	var first := true
	for mi in _all_mesh_instances(scn):
		var xf: Transform3D = inv * mi.global_transform
		var b: AABB = xf * mi.get_aabb()
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	_mesh_h = box.size.y
	# rest_height من مساحة عظام الهيكل
	var sx: Transform3D = inv * _skel.global_transform
	var lo := INF
	var hi := -INF
	_bones.clear()
	for i in _skel.get_bone_count():
		var o: Vector3 = sx * _skel.get_bone_global_rest(i).origin
		_bones.append(o)
		lo = minf(lo, o.y)
		hi = maxf(hi, o.y)
	_rest_h = hi - lo
	_scale = (_mesh_h / _rest_h) if _rest_h > 0.000001 else 1.0
	print("RAGDOLL_SRC bones=", _skel.get_bone_count(), " mesh_height=", snappedf(_mesh_h, 0.001),
		" rest_height=", snappedf(_rest_h, 0.0001), " scale=", snappedf(_scale, 0.01))
	return true

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null

func _all_mesh_instances(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D and n.mesh != null:
		out.append(n)
	for c in n.get_children():
		out += _all_mesh_instances(c)
	return out

func _run() -> void:
	await _simulate(1.0, "raw")
	await _simulate(_scale, "normalized")
	print("RAGDOLL DONE")
	quit(0)

func _simulate(s: float, label: String) -> void:
	var holder := Node3D.new()
	_root.add_child(holder)
	var radius: float = maxf(0.02, _mesh_h * 0.015)
	var bodies: Array = []
	var y_start: Array = []
	for o in _bones:
		var rb := RigidBody3D.new()
		rb.position = o * s
		rb.mass = 1.0
		rb.gravity_scale = 1.0
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = radius
		cs.shape = sp
		rb.add_child(cs)
		holder.add_child(rb)
		bodies.append(rb)
		y_start.append(rb.position.y)
	# وصلات: كل عظمة بأقرب عظمة قبلها
	for i in range(1, bodies.size()):
		var j := PinJoint3D.new()
		j.position = (bodies[i].position + bodies[i - 1].position) * 0.5
		holder.add_child(j)
		j.set_node_a(j.get_path_to(bodies[i - 1]))
		j.set_node_b(j.get_path_to(bodies[i]))
	var t0 := Time.get_ticks_usec()
	var phys := 0.0
	var n := 0
	for f in FRAMES:
		await physics_frame
		phys += float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		n += 1
	var ms := Time.get_ticks_usec() - t0
	var fell := 0
	var lo := INF
	var hi := -INF
	var minx := INF
	var maxx := -INF
	var minz := INF
	var maxz := -INF
	for i in bodies.size():
		var p: Vector3 = bodies[i].global_position
		if absf(p.y - float(y_start[i])) > maxf(FALL_EPS, _mesh_h * 0.01):
			fell += 1
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
		minx = minf(minx, p.x)
		maxx = maxf(maxx, p.x)
		minz = minf(minz, p.z)
		maxz = maxf(maxz, p.z)
	print("RAGDOLL mode=", label, " scale=", snappedf(s, 0.01), " bodies=", bodies.size(),
		" fell=", fell, " y_range=", snappedf(hi - lo, 0.0001),
		" spread_xz=", snappedf(maxf(maxx - minx, maxz - minz), 0.0001),
		" physics_ms=", snappedf(phys / float(maxi(n, 1)), 0.001),
		" wall_ms=", ms / 1000)
	holder.queue_free()
	await process_frame
