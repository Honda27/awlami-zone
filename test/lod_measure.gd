extends SceneTree
## قياس LOD بمسار التحميل الحقيقي (GLTFDocument، زي main.gd:_rostermeas — مفيش .import للملفات دي).
##   godot --headless --path . --script res://test/lod_measure.gd
func _initialize() -> void:
	var names := ["Nour", "Hassan", "Aqab", "Durriya"]
	for nm in names:
		for lv in ["", "_LOD1", "_LOD2"]:
			var ps := "res://models/char/roster/Awlamy_%s%s.glb" % [nm, lv]
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			var err: int = doc.append_from_file(ProjectSettings.globalize_path(ps), st)
			if err != OK:
				print("LODM FAIL name=%s%s err=%d" % [nm, lv, err])
				continue
			var n: Node = doc.generate_scene(st)
			if n == null:
				print("LODM NULL name=%s%s" % [nm, lv])
				continue
			var mis: Array = n.find_children("*", "MeshInstance3D", true, false)
			var surfs := 0
			var verts := 0
			var tris := 0
			for mi in mis:
				var m: Mesh = (mi as MeshInstance3D).mesh
				if m == null:
					continue
				surfs += m.get_surface_count()
				for s in m.get_surface_count():
					var arr: Array = m.surface_get_arrays(s)
					var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					verts += v.size()
					var idx = arr[Mesh.ARRAY_INDEX]
					tris += (idx.size() / 3) if idx != null and idx.size() > 0 else (v.size() / 3)
			var skels: Array = n.find_children("*", "Skeleton3D", true, false)
			var bones := 0
			if skels.size() > 0:
				bones = (skels[0] as Skeleton3D).get_bone_count()
			print("LODM name=%s%s meshinst=%d surfaces=%d verts=%d tris=%d bones=%d" % [nm, lv, mis.size(), surfs, verts, tris, bones])
			n.free()
	quit(0)
