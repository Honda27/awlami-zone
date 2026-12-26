extends Node3D

func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.5).timeout
	Net.start_match()
	for i in 8:
		await get_tree().process_frame
	var world = get_tree().current_scene.get_node_or_null("World")
	if world == null:
		print("TRI no_world")
		get_tree().quit()
		return
	var groups := {}
	var cnt := {}
	for n in world.find_children("*", "", true, false):
		if n is MultiMeshInstance3D:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null:
				continue
			var g2: String = "MM_" + String(n.name) + "{" + (String(mm.mesh.resource_path) if mm.mesh.resource_path != "" else "built") + "}"
			groups[g2] = int(groups.get(g2, 0)) + int(mm.mesh.get_faces().size() / 3) * mm.instance_count
			cnt[g2] = int(cnt.get(g2, 0)) + mm.instance_count
		elif n is MeshInstance3D:
			var m: Mesh = (n as MeshInstance3D).mesh
			if m == null:
				continue
			var g1: String = String(n.get_parent().name)
			groups[g1] = int(groups.get(g1, 0)) + int(m.get_faces().size() / 3)
			cnt[g1] = int(cnt.get(g1, 0)) + 1
	var keys = groups.keys()
	keys.sort_custom(func(a, b): return int(groups[a]) > int(groups[b]))
	var tot := 0
	for k in keys:
		tot += int(groups[k])
	print("TRI total=", tot)
	for k in keys:
		print("TRI ", k, "=", int(groups[k]), " objs=", int(cnt.get(k, 0)))
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()
