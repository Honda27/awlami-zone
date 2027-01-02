extends Node
var t := 0
var cs: Node
func _ready():
	await get_tree().process_frame
	cs = load("res://char_select.tscn").instantiate()
	add_child(cs)
func _process(_d: float) -> void:
	t += 1
	if t == 420:
		print("THUMBS_DONE=", cs.thumbs_done)
		for i in cs.roster.size():
			var tex = cs.roster[i].get("tex")
			if tex != null and i < 6:
				var img: Image = tex.get_image()
				print("THUMB ", i, " ", cs.roster[i]["name"], " size=", img.get_size(), " empty=", img.is_empty())
				if i == 2:
					img.save_png("/tmp/thumb_nour.png")
		get_tree().quit()
