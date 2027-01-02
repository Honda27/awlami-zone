extends SceneTree
# مشهد اختبار: صوت الصندوق — Sfx.played_total قبل وبعد فتح صندوق حقيقي من menu.gd

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var SFX = load("res://scripts/sfx.gd")
	var sfx_node = SFX.new()
	root.add_child(sfx_node)
	await process_frame
	await create_timer(0.8).timeout
	print("CHEST sfx_pool=", SFX._spatial.size(), " flat_pool=", SFX._flat.size())
	var c0: int = SFX.played_total()
	SFX.play("ui/tap", Vector3.ZERO)
	await create_timer(0.12).timeout
	print("CHEST control ui/tap delta=", SFX.played_total() - c0)
	var cpath := "user://awlami_chest.json"
	if FileAccess.file_exists(cpath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cpath))
	var m = load("res://scripts/menu.gd").new()
	root.add_child(m)
	var waited := 0
	while not m.is_node_ready() and waited < 90:
		await create_timer(0.5).timeout
		waited += 1
	print("CHEST boot_wait_s=", waited * 0.5, " ready=", m.is_node_ready())
	var before: int = SFX.played_total()
	print("CHEST played_before=", before)
	var th := Thread.new()
	th.start(func() -> void:
		OS.delay_msec(400)
		print("CHEST played_t400=", SFX.played_total())
		OS.delay_msec(1200)
		print("CHEST played_t1600=", SFX.played_total(), " delta=", SFX.played_total() - before)
	)
	m._open_chest()
	print("CHEST open_returned played_now=", SFX.played_total())
	th.wait_to_finish()
	quit(0)
