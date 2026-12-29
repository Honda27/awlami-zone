extends SceneTree
func _initialize():
	var inv = load("res://addons/gloot/core/inventory.gd").new()
	root.add_child(inv)
	var it = load("res://addons/gloot/core/inventory_item.gd").new()
	var ok = inv.add_item(it)
	print("GLOOT_SELFTEST added=", ok, " items=", inv.get_item_count())
	quit()
