extends SceneTree
# ٢٩-١٢: بيولّد models/char/military/ual_anims.res من soldier_animated_v1.glb (٦١ كليب).
# الملف كان ناقص والكود بيطلبه في rig.gd:121 · menu.gd:819 · lobby_design · anim_preview.
func _init() -> void:
	var src := "res://models/char/rocketbox/Female_Adult_02.glb"
	var out := "res://models/char/rocketbox/Female_Adult_03.glb"
	if not FileAccess.file_exists(src):
		print("UAL_FAIL src_missing ", src); quit(1); return
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(src), st) != OK:
		print("UAL_FAIL append"); quit(1); return
	var scene: Node = doc.generate_scene(st)
	if scene == null:
		print("UAL_FAIL scene"); quit(1); return
	var ap: AnimationPlayer = null
	for n in scene.find_children("*", "AnimationPlayer", true, false):
		ap = n as AnimationPlayer
		if ap != null and ap.get_animation_library_list().size() > 0: break
	if ap == null:
		print("UAL_FAIL no_animation_player"); quit(1); return
	var lib := AnimationLibrary.new()
	var names: Array = []
	for lname in ap.get_animation_library_list():
		var l: AnimationLibrary = ap.get_animation_library(lname)
		for a in l.get_animation_list():
			var anim: Animation = l.get_animation(a)
			var key: String = str(a)
			if lib.has_animation(key): key = str(lname) + "/" + str(a)
			lib.add_animation(key, anim)
			names.append(key)
	var err := ResourceSaver.save(lib, out)
	print("UAL_SAVED path=", out, " clips=", lib.get_animation_list().size(), " err=", err)
	print("UAL_FIRST ", names.slice(0, 5))
	quit(0)
