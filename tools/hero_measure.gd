extends SceneTree
func _initialize() -> void:
	for p in ["res://models/char/new/rb-pharaoh-rifle.glb", "res://models/char/new/pharaoh_fixed.glb"]:
		if not FileAccess.file_exists(p):
			print("HERO_MEASURE missing=", p)
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(p), st) != OK:
			continue
		var scn: Node = doc.generate_scene(st)
		var box := AABB(); var first := true
		for mi in scn.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			if m == null: continue
			var a: AABB = (mi as MeshInstance3D).global_transform * m.get_aabb()
			box = a if first else box.merge(a)
			first = false
		print("HERO_MEASURE path=", p, " aabb_h=%.3f" % box.size.y, " aabb=", box.size)
	quit()
