extends SceneTree
## قياس مسار الصرف الحقيقي — بينادي menu.gd:_claim_mission نفسه، مش الموديول.
##   godot --headless --path . --script res://test/coin_real_path.gd
func _initialize() -> void:
	var mid := "day_kill10"
	var rew := 40
	var before: int = SaveSystem.coins()
	print("COIN_REAL start mid=", mid, " rew=", rew, " before=", before)
	var ms = load("res://scripts/menu.gd")
	var m = ms.new()
	root.add_child(m)
	await process_frame
	await process_frame
	print("COIN_REAL menu_ready=true in_tree=", m.is_inside_tree())
	m._claim_mission(mid, rew)
	var a1: int = SaveSystem.coins()
	print("COIN_REAL after1=", a1, " delta1=", a1 - before)
	m._claim_mission(mid, rew)
	var a2: int = SaveSystem.coins()
	print("COIN_REAL after2=", a2, " delta2=", a2 - a1)
	print("COIN_REAL RESULT before=", before, " after1=", a1, " after2=", a2, " double_spent=", (a2 - a1) != 0)
	quit(0)
