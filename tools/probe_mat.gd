extends Node
# 26-12: جرد الجرافيك — كام ميش بتكستشر حقيقية وكام بلون سادة.
func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 20:
		await get_tree().process_frame
	var tex := 0; var plain := 0; var nomat := 0
	var uniq := {}
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var mat = m.material_override
		if mat == null and m.mesh.get_surface_count() > 0:
			mat = m.mesh.surface_get_material(0)
		if mat == null:
			nomat += 1; continue
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
			tex += 1
			uniq[(mat as BaseMaterial3D).albedo_texture] = true
		else:
			plain += 1
	var chunks := 0
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mm := (mi as MeshInstance3D)
		if mm.mesh != null and mm.mesh.get_surface_count() > 0:
			var m3 = mm.material_override
			if m3 is ShaderMaterial:
				chunks += 1
	print("MATS textured=", tex, " plain_color=", plain, " no_material=", nomat, " unique_textures=", uniq.size(), " shader_meshes=", chunks)
	get_tree().quit()
