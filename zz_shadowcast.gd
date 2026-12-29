extends Node
# قياس: مين بيرمي ظل ومين لأ في البلدة — أداة مؤقتة.
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--shadowcast"):
		return
	_run.call_deferred()

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await get_tree().process_frame
		if get_tree().get_nodes_in_group("sun").size() > 0:
			break
	await get_tree().create_timer(1.0).timeout
	var buckets := {}
	var total := 0
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var mi := n as GeometryInstance3D
		if mi == null or not mi.is_visible_in_tree():
			continue
		total += 1
		var nm := String(mi.name)
		var key := "other"
		var par := mi.get_parent()
		var pnm := String(par.name) if par != null else ""
		if mi is MultiMeshInstance3D:
			key = "multimesh"
		if pnm.begins_with("EgyCol") or nm.begins_with("egy-") or pnm.contains("egy-house") or nm.contains("egy-house"):
			key = "egy_building"
		elif nm.begins_with("prop_") or pnm.begins_with("prop_"):
			key = "prop"
		if not buckets.has(key):
			buckets[key] = {"n": 0, "on": 0, "off": 0, "shadow_only": 0}
		var b: Dictionary = buckets[key]
		b["n"] += 1
		match mi.cast_shadow:
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				b["on"] += 1
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				b["off"] += 1
			_:
				b["shadow_only"] += 1
	# أسماء اللي ظلهم مقفول في المباني + سلسلة الأب
	var _off_i := 0
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var mi3 := n as GeometryInstance3D
		if mi3 == null:
			continue
		var par3 := mi3.get_parent()
		var pnm3 := String(par3.name) if par3 != null else ""
		var is_b := (not (mi3 is MultiMeshInstance3D)) and (pnm3.begins_with("EgyCol") or String(mi3.name).begins_with("egy-") or pnm3.contains("egy-house"))
		if is_b and mi3.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_off_i += 1
			var chain := String(mi3.name)
			var pp := par3
			var _g := 0
			while pp != null and _g < 3:
				chain = String(pp.name) + "/" + chain
				pp = pp.get_parent()
				_g += 1
			print("SHADOWCAST offname n=", _off_i, " path=", chain, " class=", mi3.get_class())
	for k in buckets:
		var b2: Dictionary = buckets[k]
		print("SHADOWCAST group=", k, " mesh=", b2["n"], " on=", b2["on"], " off=", b2["off"], " other=", b2["shadow_only"])
	print("SHADOWCAST total_mesh=", total)
	# عيّنة أسماء المباني
	var i := 0
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi2 := n as MeshInstance3D
		if mi2 == null:
			continue
		var pnm2 := String(mi2.get_parent().name) if mi2.get_parent() != null else ""
		if pnm2.begins_with("EgyCol") and i < 8:
			i += 1
			print("SHADOWCAST sample mesh=", mi2.name, " parent=", pnm2, " cast=", mi2.cast_shadow, " vis=", mi2.is_visible_in_tree())
	get_tree().quit()
