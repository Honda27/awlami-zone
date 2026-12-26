extends SceneTree
func _init() -> void: _run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://main.tscn")
	await create_timer(6.0).timeout
	var g: Node = current_scene
	var vs: Array = g.get("vehicles")
	print("VEH count=", vs.size())
	if vs.size() == 0:
		quit(); return
	var v = vs[0]
	var p0: Vector3 = v.global_position
	v.driver = g.get("player")
	v.debug_throttle = 1.0
	await create_timer(1.5).timeout
	var p1: Vector3 = v.global_position
	print("VEH speed=", snappedf(v.speed, 0.01), " moved=", snappedf(p0.distance_to(p1), 0.01), " dy=", snappedf(p1.y - p0.y, 0.01), " throttle=1")
	await create_timer(2.0).timeout
	print("VEH speed2=", snappedf(v.speed, 0.01), " moved_total=", snappedf(p0.distance_to(v.global_position), 0.01))
	quit()
