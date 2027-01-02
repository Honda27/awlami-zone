extends SceneTree
func _init() -> void: _run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://main.tscn")
	await create_timer(8.0).timeout
	var g: Node = current_scene
	var pl = g.get("player")
	if pl == null:
		print("BAG no_player scene=", g.name)
		quit(); return
	print("BAG used=", pl.bag_used(), " cap=", pl.bag_cap(), " fits30=", pl.bag_fits(30))
	quit()
