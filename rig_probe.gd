extends Node3D

func _count_tris(n: Node) -> int:
	var total := 0
	for mi in _meshes(n):
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(i)
			var idx = arr[Mesh.ARRAY_INDEX]
			if idx != null and idx.size() > 0:
				total += idx.size() / 3
			else:
				var v = arr[Mesh.ARRAY_VERTEX]
				if v != null:
					total += v.size() / 3
	return total

func _meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)
	return out

func _probe(label: String, path: String) -> void:
	Settings.character_path = path
	Settings.character_id = path.get_file().get_basename() if path != "" else "default"
	var rig_script: GDScript = load("res://scripts/rig.gd")
	rig_script.model_path_override = ""
	rig_script.rb_avatar = ""
	var rig = rig_script.new()
	add_child(rig)
	rig.build(Color(0.35, 0.4, 0.3))
	await get_tree().process_frame
	var tris := _count_tris(rig)
	var per := []
	for mi in _meshes(rig):
		var m: Mesh = mi.mesh
		var t := 0
		for i in m.get_surface_count():
			var a: Array = m.surface_get_arrays(i)
			var ix = a[Mesh.ARRAY_INDEX]
			if ix != null and ix.size() > 0:
				t += ix.size() / 3
			elif a[Mesh.ARRAY_VERTEX] != null:
				t += a[Mesh.ARRAY_VERTEX].size() / 3
		per.append("%s:%d:%s" % [mi.name, t, rig.get_path_to(mi)])
	print("PROBE_PER ", label, " ", per)
	var meshes := _meshes(rig).size()
	var skel := _find(rig, "Skeleton3D")
	var bones := 0
	if skel != null:
		bones = skel.get_bone_count()
	print("PROBE label=", label, " path=", path, " tris=", tris, " meshes=", meshes, " bones=", bones, " override=", rig.model_path_override)
	rig.queue_free()
	await get_tree().process_frame

func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var f = _find(c, cls)
		if f != null:
			return f
	return null

func _ready() -> void:
	await _probe("EMPTY", "")
	await _probe("NOUR", "res://models/char/roster/Awlamy_Nour.glb")
	await _probe("HASSAN", "res://models/char/roster/Awlamy_Hassan.glb")
	await _probe("AQAB", "res://models/char/roster/Awlamy_Aqab.glb")
	await _probe("DURRIYA", "res://models/char/roster/Awlamy_Durriya.glb")
	print("PROBE_DONE")
	get_tree().quit()
