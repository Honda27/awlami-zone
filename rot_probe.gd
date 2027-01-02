extends Node
var t := 0
var cs: Node
var step := 0
var angles := [0.0, 90.0, 180.0, 270.0]
var wait := 0
func _ready():
	await get_tree().process_frame
	cs = load("res://char_select.tscn").instantiate()
	add_child(cs)
func _process(_d: float) -> void:
	t += 1
	if t == 60:
		var idx := 0
		for i in cs.roster.size():
			if String(cs.roster[i]["name"]).contains("نور"):
				idx = i
		cs._select(idx)
		print("PROBE pick=", cs.roster[idx]["name"])
	if t > 120 and step < 4:
		wait += 1
		if wait == 8:
			cs.hero.rotation_degrees = Vector3(0, angles[step], 0)
		if wait == 24:
			get_viewport().get_texture().get_image().save_png("/tmp/rot_%d.png" % int(angles[step]))
			print("ROT ", angles[step])
			step += 1
			wait = 0
	if step >= 4:
		get_tree().quit()
