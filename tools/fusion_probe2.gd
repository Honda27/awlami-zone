extends SceneTree
func _initialize():
	for cls in ["FusionSharedReplicator", "FusionSpawner"]:
		if not ClassDB.class_exists(cls):
			print("MISSING ", cls); continue
		var n = ClassDB.instantiate(cls)
		var props := []
		for p in n.get_property_list():
			if p.usage & PROPERTY_USAGE_EDITOR:
				props.append("%s(%s)" % [p.name, type_string(p.type)])
		print("PROPS ", cls, " = ", ", ".join(props))
		var ms := []
		for m in n.get_method_list():
			if not String(m.name).begins_with("_"):
				ms.append(String(m.name))
		ms.sort()
		print("METHODS ", cls, " = ", ", ".join(ms.slice(0, 30)))
		n.free()
	quit()
