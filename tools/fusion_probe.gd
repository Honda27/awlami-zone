extends SceneTree
func _initialize():
	var names := []
	for m in Fusion.get_method_list():
		names.append(String(m.name))
	names.sort()
	print("FUSION_METHODS=", ", ".join(names))
	var sigs := []
	for s in Fusion.get_signal_list():
		sigs.append(String(s.name))
	sigs.sort()
	print("FUSION_SIGNALS=", ", ".join(sigs))
	var props := []
	for p in Fusion.get_property_list():
		props.append(String(p.name))
	print("FUSION_PROPS=", ", ".join(props.slice(0, 25)))
	quit()
