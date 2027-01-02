extends Node
var t := 0
var reported := false
func _ready():
	Settings.character_path = "res://models/char/roster/Awlamy_Nour.glb"
	Settings.character_id = "Awlamy_Nour"
	print("HERO set path=", Settings.character_path)
	await get_tree().process_frame
	await get_tree().process_frame
	Net.start_match()
func _process(_d: float) -> void:
	t += 1
	var g = Net.game
	if g != null and g.player != null and not reported:
		reported = true
		print("HERO_PLAYER path=", g.player.rig.human_override, " rig_children=", g.player.rig.get_child_count())
		var cam := Camera3D.new()
		cam.fov = 35.0
		get_tree().root.add_child(cam)
		cam.current = true
		var p: Vector3 = g.player.global_position
		cam.global_position = p + Vector3(1.2, 1.6, 3.2)
		cam.look_at(p + Vector3(0, 1.0, 0), Vector3.UP)
		get_viewport().get_texture().get_image().save_png("/tmp/hero_match.png")
		print("HERO_SHOT")
	if t > 2000:
		get_tree().quit()
