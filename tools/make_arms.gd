extends SceneTree
# يستخرج الذراعين بس من موديل الشخصية (بالأوزان) ويحفظهم كـ mesh مربوط بنفس الهيكل
func _init():
	var inst = load("res://models/char/Male_LongSleeve.glb").instantiate()
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
	var arm_bones := {}
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		if n.begins_with("Shoulder") or n.begins_with("UpperArm") or n.begins_with("LowerArm") or n.begins_with("Palm") or n.begins_with("MiddleHand") or n.begins_with("Fingers") or n.begins_with("Thumb"):
			arm_bones[b] = true
	var out := ArrayMesh.new()
	var total_kept := 0
	for si in mi.mesh.get_surface_count():
		var arr = mi.mesh.surface_get_arrays(si)
		var vtx: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var uv = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var keep := PackedByteArray()
		keep.resize(vtx.size())
		for v in vtx.size():
			var w := 0.0
			for k in 4:
				var bi = bones[v * 4 + k]
				if arm_bones.has(bi):
					w += wts[v * 4 + k]
			keep[v] = 1 if w > 0.5 else 0
		var new_idx := PackedInt32Array()
		var used := {}
		for t in range(0, idx.size(), 3):
			var a = idx[t]
			var b2 = idx[t + 1]
			var c = idx[t + 2]
			if keep[a] == 1 and keep[b2] == 1 and keep[c] == 1:
				new_idx.append(a)
				new_idx.append(b2)
				new_idx.append(c)
				used[a] = true
				used[b2] = true
				used[c] = true
		if new_idx.size() == 0:
			continue
		var remap := {}
		var nv := PackedVector3Array()
		var nn := PackedVector3Array()
		var nb := PackedInt32Array()
		var nw := PackedFloat32Array()
		var nuv := PackedVector2Array()
		var has_uv: bool = uv != null and uv.size() > 0
		for v in vtx.size():
			if used.has(v):
				remap[v] = nv.size()
				nv.append(vtx[v])
				nn.append(nrm[v])
				for k in 4:
					nb.append(bones[v * 4 + k])
					nw.append(wts[v * 4 + k])
				if has_uv:
					nuv.append(uv[v])
		var ni := PackedInt32Array()
		for i in new_idx.size():
			ni.append(remap[new_idx[i]])
		var na := []
		na.resize(Mesh.ARRAY_MAX)
		na[Mesh.ARRAY_VERTEX] = nv
		na[Mesh.ARRAY_NORMAL] = nn
		na[Mesh.ARRAY_BONES] = nb
		na[Mesh.ARRAY_WEIGHTS] = nw
		na[Mesh.ARRAY_INDEX] = ni
		if has_uv:
			na[Mesh.ARRAY_TEX_UV] = nuv
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
		out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(si))
		total_kept += ni.size() / 3
		print("ARM_SURF ", si, " tris=", ni.size() / 3, " verts=", nv.size())
	var fabric = ShaderMaterial.new()
	fabric.shader = load("res://shaders/fabric.gdshader")
	for i in out.get_surface_count():
		out.surface_set_material(i, fabric)
	ResourceSaver.save(out, "res://models/char/arms.res")
	print("ARMS_SAVED tris=", total_kept, " surfaces=", out.get_surface_count())
	inst.free()
	quit()
