extends Node
# قياس مسار الصرف الحقيقي — أداة مؤقتة. بينادي menu.gd:_claim_mission نفسه.
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--cointest"):
		return
	_run.call_deferred()

func _run() -> void:
	var mid := "day_kill10"
	var rew := 40
	var before: int = SaveSystem.coins()
	print("COIN_REAL start mid=", mid, " rew=", rew, " before=", before)
	var m = load("res://scripts/menu.gd").new()
	get_tree().root.add_child(m)
	await get_tree().process_frame
	await get_tree().process_frame
	print("COIN_REAL menu_in_tree=", m.is_inside_tree())
	m._claim_mission(mid, rew)
	var a1: int = SaveSystem.coins()
	print("COIN_REAL after1=", a1, " delta1=", a1 - before)
	m._claim_mission(mid, rew)
	var a2: int = SaveSystem.coins()
	print("COIN_REAL after2=", a2, " delta2=", a2 - a1)
	print("COIN_REAL RESULT before=", before, " after1=", a1, " after2=", a2, " double_spent=", (a2 - a1) != 0)
	get_tree().quit()
