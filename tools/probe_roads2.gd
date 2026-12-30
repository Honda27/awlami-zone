extends Node
# ٣٠-١٢ (main): الـawait على إشارة الرندر القديمة كان بيعلّق للأبد لو مفيش رندر فعلي.
# عدّاد فريمات بسقف زمني، وبيرجع false بصوت عالي بدل تعليق صامت.
func _wait_frames(n: int, cap_ms: int = 4000) -> bool:
	var t0 := Time.get_ticks_msec()
	var f0 := Engine.get_frames_drawn()
	while Engine.get_frames_drawn() - f0 < n:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > cap_ms:
			print("FRAME_WAIT_TIMEOUT want=", n, " got=", Engine.get_frames_drawn() - f0, " ms=", Time.get_ticks_msec() - t0)
			return false
	return true


func _shot(p: String) -> void:
	await _wait_frames(1)
	get_viewport().get_texture().get_image().save_png(p)
func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 24:
		await get_tree().process_frame
	main = get_tree().current_scene
	var w = main.get_node_or_null("World")
	# جرد كل ميشات العالم بأسمائها ومثلثاتها
	var rows := []
	for n in w.find_children("*", "MeshInstance3D", true, false):
		var m := (n as MeshInstance3D).mesh
		if m == null:
			continue
		var tri := 0
		for s in m.get_surface_count():
			var arr = m.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			tri += (idx.size() / 3) if idx != null and idx.size() > 0 else ((arr[Mesh.ARRAY_VERTEX].size() / 3) if arr[Mesh.ARRAY_VERTEX] != null else 0)
		rows.append([tri, (n as Node).name, String((n as Node).get_parent().name)])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var total := 0
	for r in rows:
		total += int(r[0])
	print("RD total_tris=", total, " meshes=", rows.size())
	for i in mini(12, rows.size()):
		print("RD top", i, " tris=", rows[i][0], " name=", rows[i][1], " parent=", rows[i][2])
	# كادر عالي فوق نفس نقطة الطريق
	var p = main.get("player")
	var pos: Vector3 = (p as Node3D).global_position
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.global_position = pos + Vector3(0, 95.0, 75.0)
	cam.look_at(pos, Vector3.UP)
	cam.fov = 62.0
	cam.current = true
	var mm = main.find_child("ZoneMinimap", true, false)
	if mm != null:
		mm.visible = false
	for i in 6:
		await get_tree().process_frame
	await _shot("/workspace/shots/r_all.png")
	# إخفاء Streets
	for nm in ["Streets", "Sidewalks", "StreetBase"]:
		var node := _find_named(w, nm)
		if node != null:
			(node as Node3D).visible = false
			for i in 3:
				await get_tree().process_frame
			await _shot("/workspace/shots/r_no_" + nm + ".png")
			print("RD hidden ", nm, " found=true")
			(node as Node3D).visible = true
		else:
			print("RD hidden ", nm, " found=false")
	get_tree().quit()

func _find_named(root: Node, nm: String) -> Node:
	for n in root.find_children("*", "", true, false):
		if String(n.name).begins_with(nm):
			return n
	return null
