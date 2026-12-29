extends SceneTree
func _initialize() -> void:
	for n in ["wall_arcade_a.glb", "window_grid_a.glb", "barn_doors_open_a.glb"]:
		var p := ProjectSettings.globalize_path("res://addons-unused/models-buildings/" + n)
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(p, st) != OK: continue
		var scn: Node = doc.generate_scene(st)
		for mi in scn.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			for s in m.get_surface_count():
				var mat: Material = (mi as MeshInstance3D).get_active_material(s)
				var tex := ""
				if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
					tex = (mat as BaseMaterial3D).albedo_texture.resource_path.get_file()
				print("SURF piece=", n, " surf=", s, " mat=", (mat.get_class() if mat != null else "none"), " tex=", tex)
		scn.free()
	quit()
