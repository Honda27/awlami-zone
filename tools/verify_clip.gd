extends SceneTree
func _init():
	var p: PackedScene = load("res://models/anim/rifle_idle.res")
	var n = p.instantiate()
	for c in n.find_children("*","AnimationPlayer",true,false):
		print("CLIP names=", c.get_animation_list())
	quit()
