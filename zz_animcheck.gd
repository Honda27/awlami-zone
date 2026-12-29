extends SceneTree
# ٢٩-١٠ (main ١٠:٢٠): قياس ANIM — عظام وكليبات لكل شخصية. مشهد صغير، بدون رندر البلدة.
# شرط التشغيل: --animcheck
func _init() -> void:
	if not OS.get_cmdline_user_args().has("--animcheck"):
		quit()
		return
	var _dir := "res://models/characters/awlamy"
	var _names := ["Awlamy_Nour", "Awlamy_Hassan", "Awlamy_Aqab", "Awlamy_Durriya"]
	for _n in _names:
		var _p := _dir + "/" + String(_n) + ".glb"
		# ٢٩-١٠: load() بترجع null للـ.glb لأن مالوش .import — بنستورد وقت التشغيل بـGLTFDocument.
		var _doc := GLTFDocument.new()
		var _st := GLTFState.new()
		var _err := _doc.append_from_file(ProjectSettings.globalize_path(_p), _st)
		if _err != OK:
			print("ANIM name=", _n, " gltf_err=", _err, " path=", _p)
			continue
		var _inst = _doc.generate_scene(_st)
		get_root().add_child(_inst)
		var _sk := _inst.find_children("*", "Skeleton3D", true, false)
		var _ap := _inst.find_children("*", "AnimationPlayer", true, false)
		var _bones := -1
		if _sk.size() > 0:
			_bones = (_sk[0] as Skeleton3D).get_bone_count()
		var _clips := -1
		var _clist: Array = []
		if _ap.size() > 0:
			_clist = (_ap[0] as AnimationPlayer).get_animation_list()
			_clips = _clist.size()
		var _meshes := _inst.find_children("*", "MeshInstance3D", true, false).size()
		print("ANIM name=", _n, " bones=", _bones, " clips=", _clips, " meshes=", _meshes, " first_clips=", _clist.slice(0, 3))
		_inst.queue_free()
	quit()
