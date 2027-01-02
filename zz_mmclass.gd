extends Node
# تصنيف MultiMesh بالمادة/الاسم + حالة الظل — أداة مؤقتة.
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--mmclass"):
		return
	_run.call_deferred()

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await get_tree().process_frame
		if get_tree().get_nodes_in_group("sun").size() > 0:
			break
	await get_tree().create_timer(1.0).timeout
	var cls := {}
	for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := n as MultiMeshInstance3D
		if mm == null:
			continue
		var nm := String(mm.name)
		var key := "other"
		for p in ["egy-house", "egy-dome", "egy-minaret", "egy-mosque", "egy-wall", "egy-ruin", "egy-rural", "egy-bazaar", "egy-man", "wall", "house", "dome", "minaret", "prop_", "tree", "grass", "loot", "crate", "rock"]:
			if nm.to_lower().contains(p):
				key = p
				break
		if not cls.has(key):
			cls[key] = {"n": 0, "on": 0, "off": 0, "inst": 0}
		var b: Dictionary = cls[key]
		b["n"] += 1
		if mm.multimesh != null:
			b["inst"] += mm.multimesh.instance_count
		if mm.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			b["off"] += 1
		else:
			b["on"] += 1
	var keys := cls.keys()
	keys.sort()
	for k in keys:
		var b2: Dictionary = cls[k]
		print("MMCLASS class=", k, " nodes=", b2["n"], " instances=", b2["inst"], " on=", b2["on"], " off=", b2["off"])
	get_tree().quit()
