extends Node
# 26-12: مين الـ٣٩٧ ميش اللي بلون سادة — بالاسم والعدد.
func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 20:
		await get_tree().process_frame
	var groups := {}
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var mat = m.material_override
		if mat == null and m.mesh.get_surface_count() > 0:
			mat = m.mesh.surface_get_material(0)
		var textured: bool = (mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null)
		if textured: continue
		var nm := String(m.name)
		var key := nm.substr(0, 18)
		# اسم الأب كمان
		var par := m.get_parent()
		if par != null:
			key = String(par.name).substr(0, 14) + "/" + key
		groups[key] = int(groups.get(key, 0)) + 1
	var ks: Array = groups.keys()
	ks.sort_custom(func(a, b): return int(groups[a]) > int(groups[b]))
	var out := ""
	for i in mini(14, ks.size()):
		out += "%s=%d  " % [ks[i], int(groups[ks[i]])]
	print("PLAIN total=", groups.values().reduce(func(a,b): return a+b, 0), " groups=", ks.size())
	print("PLAIN_TOP ", out)
	get_tree().quit()
