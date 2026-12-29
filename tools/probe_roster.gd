extends SceneTree
func _init() -> void:
	var prim := "res://models/characters/awlamy/"
	var fb := "res://models/char/roster/"
	var f := FileAccess.open("res://data/roster.json", FileAccess.READ)
	var txt := f.get_as_text()
	var j = JSON.parse_string(txt)
	var n := 0
	var to_primary := 0
	var to_fallback := 0
	for c in j["characters"]:
		var p: String = str(c.get("path", ""))
		var alt := p
		if p.begins_with(fb):
			alt = prim + p.substr(fb.length())
		var used := ""
		if FileAccess.file_exists(alt): used = alt
		elif FileAccess.file_exists(p): used = p
		n += 1
		if used == "": print("PROBE miss ", p)
		elif used.begins_with(prim): to_primary += 1
		else: to_fallback += 1
		print("PROBE ", c.get("name_ar",""), " -> ", used)
	print("PROBE total=", n, " primary=", to_primary, " fallback=", to_fallback)
	quit()
