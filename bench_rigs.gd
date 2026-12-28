extends Node

func _ready() -> void:
	var rig_script: GDScript = load("res://scripts/rig.gd")
	rig_script.model_path_override = "res://models/char/roster/Awlamy_Nour.glb"
	var t0 := Time.get_ticks_msec()
	var rigs: Array = []
	for i in 30:
		var r = rig_script.new()
		add_child(r)
		r.build(Color(0.4, 0.4, 0.4))
		rigs.append(r)
	var t1 := Time.get_ticks_msec()
	await get_tree().process_frame
	var t2 := Time.get_ticks_msec()
	print("BENCH rigs=30 build_ms=", t1 - t0, " frame_ms=", t2 - t1)
	print("BENCH mem_static_mb=", snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1))
	print("BENCH nodes=", get_tree().get_node_count(), " objects=", Performance.get_monitor(Performance.OBJECT_COUNT))
	get_tree().quit()
