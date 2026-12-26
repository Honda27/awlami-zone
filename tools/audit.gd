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
	# ---- HUD ----
	var hud: Control = null
	for n in get_tree().current_scene.find_children("*", "Control", true, false):
		if n.get_script() != null and String(n.get_script().resource_path).ends_with("hud.gd"):
			hud = n
			break
	if hud == null:
		print("AUDIT no_hud")
	else:
		var vp: Rect2 = hud.get_viewport_rect()
		print("AUDIT viewport=", vp)
		print("AUDIT hud_rect=", hud.get_global_rect())
		for p in hud.hud_panels():
			var r: Rect2 = p[1]
			var gr := Rect2(hud.get_global_position() + r.position, r.size)
			print("AUDIT panel=", p[0], " rect=", r, " global=", gr, " inside=", vp.encloses(gr), " left_ok=", gr.position.x >= 0.0, " right_ok=", gr.position.x + gr.size.x <= vp.size.x)
	# ---- خامات ----
	var world = get_tree().current_scene.get_node_or_null("World")
	if world != null:
		var no_tex := {}
		var with_tex := 0
		for n2 in world.find_children("*", "", true, false):
			if not (n2 is MeshInstance3D):
				continue
			var m: MeshInstance3D = n2
			if m.mesh == null or m.mesh.get_surface_count() == 0:
				continue
			var mat: Material = m.mesh.surface_get_material(0)
			if mat == null:
				mat = m.material_override
			var has := false
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
				has = true
			if has:
				with_tex += 1
			else:
				var nm: String = String(m.name)
				no_tex[nm] = int(no_tex.get(nm, 0)) + 1
		print("AUDIT meshes_with_texture=", with_tex, " meshes_without=", no_tex.size())
		var ks = no_tex.keys()
		ks.sort_custom(func(a, b): return int(no_tex[a]) > int(no_tex[b]))
		for k in ks:
			print("AUDIT notex ", k, " count=", int(no_tex[k]))
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()
