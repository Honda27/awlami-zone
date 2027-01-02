extends Node
var t := 0
var cs: Node
var done := false
func _ready():
	await get_tree().process_frame
	cs = load("res://char_select.tscn").instantiate()
	add_child(cs)
func _process(_d: float) -> void:
	t += 1
	if not done and t > 60 and cs.thumbs_done >= 34:
		done = true
		DirAccess.make_dir_recursive_absolute("/tmp/thumbs")
		for i in cs.roster.size():
			var tex = cs.roster[i]["tex"]
			print("THUMB ", i, " | ", cs.roster[i]["name"], " | ", cs.roster[i]["path"], " | tex=", tex != null)
			if tex != null:
				tex.get_image().save_png("/tmp/thumbs/t%02d.png" % i)
		print("THUMBS_DONE n=", cs.roster.size(), " rendered=", cs.thumbs_done)
		get_tree().quit()
	if t > 700 and not done:
		print("THUMBS_TIMEOUT rendered=", cs.thumbs_done, " total=", cs.roster.size())
		get_tree().quit()
