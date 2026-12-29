extends Node
# قياس: الرقم اللي اللوبي بيعرضه مقابل الرقم اللي في الداتا — أداة مؤقتة.
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--lobbyplayers"):
		return
	_run.call_deferred()

func _run() -> void:
	var data_mp := -1
	var f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if f != null:
		var j = JSON.parse_string(f.get_as_text())
		f.close()
		if j is Dictionary and (j as Dictionary).has("match_players"):
			data_mp = int((j as Dictionary)["match_players"])
	var m = load("res://scripts/menu.gd").new()
	get_tree().root.add_child(m)
	for _i in 20:
		await get_tree().process_frame
	var shown := "NONE"
	for n in m.find_children("*", "Label", true, false):
		var t: String = (n as Label).text
		if t.contains("لاعب"):
			shown = t
			break
	print("LOBBY_PLAYERS shown=\"", shown, "\" data_match_players=", data_mp, " same=", shown.contains(str(data_mp)))
	get_tree().quit()
