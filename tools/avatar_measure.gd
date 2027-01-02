extends SceneTree
# tools/avatar_measure.gd — عدد العظام والمثلثات لأفاتار من glb.
# usage: godot --headless --path . --script tools/avatar_measure.gd [-- path.glb]

func _initialize() -> void:
	var targets: Array = []
	for a in OS.get_cmdline_args():
		if a.ends_with(".glb"):
			targets.append(a if a.begins_with("res://") else "res://" + a)
	if targets.is_empty():
		targets = ["res://models/char/rocketbox/Military_Male_01.glb", "res://models/char/rocketbox/Female_Adult_01.glb"]
	for t in targets:
		_measure(t)
	quit(0)

func _measure(path: String) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var p := path
	if p.begins_with("res://"):
		p = ProjectSettings.globalize_path(p)
	if doc.append_from_file(p, st) != OK:
		print("AVATAR FAIL ", path)
		return
	var scn := doc.generate_scene(st)
	if scn == null:
		print("AVATAR FAIL scene ", path)
		return
	var bones := 0
	var sk := _find_skel(scn)
	if sk != null:
		bones = sk.get_bone_count()
	var tris := 0
	for mi in _meshes(scn):
		var mm = mi.mesh
		if mm == null:
			continue
		for s in mm.get_surface_count():
			var arr = mm.surface_get_arrays(s)
			if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
				tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			else:
				var v = arr[Mesh.ARRAY_VERTEX]
				if v != null:
					tris += v.size() / 3
	# قياسات التطبيع: mesh_height و rest_height لازم يكونوا في نفس الوحدة، وnode_scale قريب من ١.
	var node_scale := 1.0
	if scn is Node3D:
		var b: Basis = (scn as Node3D).transform.basis
		node_scale = b.get_scale().x
	var mesh_h := 0.0
	for mi in _meshes(scn):
		var aabb: AABB = (mi as MeshInstance3D).get_aabb()
		if aabb.size.y > mesh_h:
			mesh_h = aabb.size.y
	var rest_h := 0.0
	if sk != null:
		var lo := 1e20
		var hi := -1e20
		for i in sk.get_bone_count():
			var y := sk.get_bone_rest(i).origin.y
			lo = minf(lo, y)
			hi = maxf(hi, y)
		rest_h = hi - lo
	print("AVATAR name=", path.get_file().get_basename(), " bones=", bones, " tris=", tris,
		" mesh_height=", snappedf(mesh_h, 0.0001), " rest_height=", snappedf(rest_h, 0.0001),
		" node_scale=", snappedf(node_scale, 0.00001))
	scn.free()

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skel(c)
		if r != null:
			return r
	return null

func _meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D and n.mesh != null:
		out.append(n)
	for c in n.get_children():
		out += _meshes(c)
	return out
