extends Node
func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 16:
		await get_tree().process_frame
	for n in main.find_children("*", "", true, false):
		if n is Label or n is Label3D or n is RichTextLabel:
			var t := ""
			if "text" in n:
				t = String(n.get("text"))
			if t.strip_edges() != "" and n.is_visible_in_tree():
				print("LBL path=", main.get_path_to(n), " text=", t.substr(0, 60), " pos=", (n as Node2D).global_position if n is Node2D else (n as Control).global_position if n is Control else Vector3.ZERO)
	get_tree().quit()
