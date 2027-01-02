extends SceneTree
func _init() -> void:
	var c = load("res://scripts/character.gd").new()
	print("BAGU used=", c.bag_used(), " cap=", c.bag_cap(), " free=", c.bag_cap() - c.bag_used(), " fits30=", c.bag_fits(30), " fits60=", c.bag_fits(60))
	c.free()
	quit()
