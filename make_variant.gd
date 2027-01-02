extends Node3D

func _tint_materials(root: Node, skin_tint: Color, cloth_tint: Color) -> int:
	var n := 0
	for mi in _meshes(root):
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var mat = mesh.surface_get_material(i)
			if mat == null:
				continue
			var m2 = mat.duplicate()
			if m2 is BaseMaterial3D:
				var nm: String = m2.resource_name.to_lower()
				if nm.contains("skin") or nm.contains("body") or nm.contains("head"):
					m2.albedo_color = skin_tint
				else:
					m2.albedo_color = cloth_tint
			mi.set_surface_override_material(i, m2)
			n += 1
	return n

func _meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)
	return out

func _ready() -> void:
	var src := "res://models/char/roster/Awlamy_Nour.glb"
	var dst := "res://models/char/roster/Awlamy_Nour_V1.glb"
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(src), st)
	print("VARIANT read err=", err)
	var scene: Node = doc.generate_scene(st)
	add_child(scene)
	var n := _tint_materials(scene, Color(0.78, 0.60, 0.46), Color(0.25, 0.32, 0.55))
	print("VARIANT surfaces tinted=", n)
	# طول مختلف: 1.64م بدل 1.71م
	scene.scale = scene.scale * 0.96
	var out_state := GLTFState.new()
	var out_doc := GLTFDocument.new()
	var e2 := out_doc.append_from_scene(scene, out_state)
	print("VARIANT append err=", e2)
	var e3 := out_doc.write_to_filesystem(out_state, ProjectSettings.globalize_path(dst))
	print("VARIANT write err=", e3, " path=", dst)
	get_tree().quit()
