extends SceneTree
# ٢٩-١٢: قياس كل بروب شارع بالمتر — أبعاد + أدنى نقطة تحت الأرض + أعلى نقطة.

func _init() -> void:
	var names := ["street-crate", "street-barrel", "street-jar", "street-sack", "street-bench",
		"street-rug", "street-cart2", "street-hay", "prop_containers", "prop_crates_a"]
	var root := Node3D.new()
	get_root().add_child(root)
	for n in names:
		var p := "res://models/street/%s.glb" % n
		if not FileAccess.file_exists(p):
			print("MEASURE %s absent" % n)
			continue
		# مفيش .import للملفات دي — بنقراها بـGLTFDocument زي street_props.gd.
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var err: int = doc.append_from_file(ProjectSettings.globalize_path(p), st)
		if err != OK:
			print("MEASURE %s gltf_err=%d" % [n, err])
			continue
		var inst: Node3D = doc.generate_scene(st)
		root.add_child(inst)
		inst.force_update_transform()
		await process_frame
		await process_frame
		var box := AABB()
		var first := true
		var meshes := 0
		var tris := 0
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			meshes += 1
			var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
			box = ab if first else box.merge(ab)
			first = false
			var arr = mi.mesh.surface_get_arrays(0)
			if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
				tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		print("MEASURE %s w_m=%.2f h_m=%.2f d_m=%.2f min_y=%.2f max_y=%.2f meshes=%d tris=%d" % [
			n, box.size.x, box.size.y, box.size.z, box.position.y, box.position.y + box.size.y, meshes, tris])
		inst.queue_free()
	quit(0)
