extends SceneTree

class FakePlayer extends Node3D:
	var aiming := false
	var speed := 0.0

func _init() -> void:
	DirAccess.remove_absolute("user://tutorial_done.txt")
	var p := FakePlayer.new()
	get_root().add_child(p)
	var tut = load("res://scripts/tutorial.gd").new()
	tut.player = p
	tut.hud = null
	get_root().add_child(tut)
	for i in 40:
		p.position += Vector3(0.1, 0, 0)
		tut._process(0.1)
	print("AFTER_MOVE step=", tut._step)
	p.aiming = true
	tut._process(0.1)
	print("AFTER_AIM step=", tut._step)
	p.speed = 7.5
	tut._process(0.1)
	print("AFTER_RUN step=", tut._step, " freed=", not is_instance_valid(tut))
	var f := FileAccess.open("user://tutorial_done.txt", FileAccess.READ)
	print("MARKER=", (f.get_as_text().strip_edges() if f != null else "none"))
	quit(0)
