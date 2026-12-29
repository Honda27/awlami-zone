extends SceneTree
func _init() -> void:
	var zm = load("res://scripts/zone_minimap.gd").new()
	root.add_child(zm)
	zm._load_regions()
	print("MAP_PROBE zoom_levels=", zm.ZOOM_STEPS.size(), " values=", zm.ZOOM_STEPS)
	quit(0)
