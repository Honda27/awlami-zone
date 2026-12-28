extends Node
var t := 0
var cs: Node
func _ready():
	await get_tree().process_frame
	cs = load("res://char_select.tscn").instantiate()
	add_child(cs)
	await get_tree().process_frame
	await get_tree().process_frame
	var idx := -1
	for i in cs.roster.size():
		var nm := String(cs.roster[i]["name"]).to_lower()
		if nm.contains("nour") or nm.contains("نور"):
			idx = i
			break
	for i in cs.roster.size():
		print("ROSTER_ROW ", i, " | ", cs.roster[i]["name"], " | ", cs.roster[i]["path"], " | locked=", cs.roster[i]["locked"])
	print("PICK idx=", idx, " name=", cs.roster[idx]["name"] if idx >= 0 else "none")
	if idx >= 0:
		cs._select(idx)
func _process(_d: float) -> void:
	t += 1
	if t == 430:
		get_viewport().get_texture().get_image().save_png("/tmp/cs_nour.png")
		print("SHOT_NOUR thumbs=", cs.thumbs_done)
	if t == 470:
		get_viewport().get_texture().get_image().save_png("/tmp/cs_nour2.png")
		print("SHOT2")
		get_tree().quit()
