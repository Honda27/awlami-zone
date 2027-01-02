extends Node
# قياس نقطة ظهور اللاعب — أداة مؤقتة (بدون لمس main).
func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--spawnprobe"):
		return
	_run.call_deferred()

func _run() -> void:
	var p = null
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000:
		await get_tree().process_frame
		p = get_tree().get_first_node_in_group("player")
		if p == null:
			for n in get_tree().root.find_children("*", "CharacterBody3D", true, false):
				if String(n.name).to_lower().contains("player"):
					p = n
					break
		if p != null:
			break
	if p == null:
		print("SPAWN no_player")
		get_tree().quit()
		return
	var pos: Vector3 = p.global_position
	print("SPAWN t_first pos=(", snappedf(pos.x,0.1), ", ", snappedf(pos.y,0.1), ", ", snappedf(pos.z,0.1), ") on_floor=", p.is_on_floor(), " vy=", snappedf(p.velocity.y,0.01))
	for _i in 60:
		await get_tree().process_frame
	pos = p.global_position
	print("SPAWN t_1s    pos=(", snappedf(pos.x,0.1), ", ", snappedf(pos.y,0.1), ", ", snappedf(pos.z,0.1), ") on_floor=", p.is_on_floor(), " vy=", snappedf(p.velocity.y,0.01))
	for _i in 120:
		await get_tree().process_frame
	pos = p.global_position
	print("SPAWN t_3s    pos=(", snappedf(pos.x,0.1), ", ", snappedf(pos.y,0.1), ", ", snappedf(pos.z,0.1), ") on_floor=", p.is_on_floor(), " vy=", snappedf(p.velocity.y,0.01))
	get_tree().quit()
