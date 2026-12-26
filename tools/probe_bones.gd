extends Node
# 26-12: أسماء عظام اللاعب + الأنيميشن الموجود عليه.
func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 20:
		await get_tree().process_frame
	var pl = main.get("player")
	print("BONES player=", pl)
	if pl == null:
		get_tree().quit(); return
	var sk = (pl as Node).find_child("*", true, false) as Skeleton3D
	if sk == null:
		var all = (pl as Node).find_children("*", "Skeleton3D", true, false)
		sk = all[0] if all.size() > 0 else null
	if sk != null:
		var names := []
		for i in sk.get_bone_count():
			names.append(sk.get_bone_name(i))
		print("BONES count=", names.size())
		print("BONES names=", names)
	var aps = (pl as Node).find_children("*", "AnimationPlayer", true, false)
	print("BONES anim_players=", aps.size())
	for a in aps:
		print("BONES anims=", (a as AnimationPlayer).get_animation_list())
	var mi_count := 0
	for mi in (pl as Node).find_children("*", "MeshInstance3D", true, false):
		mi_count += 1
	print("BONES player_meshes=", mi_count)
	get_tree().quit()
