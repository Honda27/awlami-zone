extends SceneTree
# ٢٦-١٢ (main ١٠:٢٣): استيراد الـgltf بيفشل headless (progress-dialog deadlock)،
# فالـ.scn مش بيتولد أبدًا. بنبنيه هنا بGLTFDocument وقت البناء — نفس المسار اللي
# اللعبة بتستخدمه وقت التشغيل، بس بيتحفظ في الحزمة كـPackedScene.

func _init() -> void:
	var src := "res://models/rock/moon_rock_01_1k.gltf"
	var dst := "res://models/rock/moon_rock_01.scn"
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(src), st)
	if err != OK:
		print("MOONROCK imported=false err=", err)
		quit(1); return
	var node := doc.generate_scene(st)
	if node == null:
		print("MOONROCK imported=false reason=no_scene")
		quit(1); return
	var ps := PackedScene.new()
	if ps.pack(node) != OK:
		print("MOONROCK imported=false reason=pack_failed")
		quit(1); return
	var e2 := ResourceSaver.save(ps, dst)
	if e2 != OK:
		print("MOONROCK imported=false reason=save_failed err=", e2)
		quit(1); return
	var ok := ResourceLoader.exists(dst)
	print("MOONROCK imported=", ok, " path=", dst, " bytes=", FileAccess.get_file_as_bytes(dst).size())
	quit(0 if ok else 1)
