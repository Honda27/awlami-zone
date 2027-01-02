extends Node
# 26-12: الخمسة — إيه الموجود فعلاً في الريج وإيه الناقص، بالقياس مش بالاسم.
func _shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)

func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().create_timer(1.0).timeout
	Net.start_match()
	for i in 25:
		await get_tree().process_frame
	var pl = main.get("player")
	var rig = pl.get("rig") if pl != null else null
	print("ANIM5 rig=", rig != null)
	if rig == null:
		get_tree().quit(); return
	# ١) crouch
	var c0: float = float(rig.get("crouch_w"))
	if "stance" in pl: pl.set("stance", 1)
	for i in 12:
		await get_tree().process_frame
	var c1: float = float(rig.get("crouch_w"))
	print("ANIM5 crouch before=", snappedf(c0, 0.01), " after=", snappedf(c1, 0.01), " speed_run=", pl.get("SPRINT_SPEED") if "SPRINT_SPEED" in pl else "n/a")
	if "stance" in pl: pl.set("stance", 0)
	for i in 10:
		await get_tree().process_frame
	# ٢) reload
	if rig.has_method("gun_reload"):
		rig.call("gun_reload")
		var t0 := Time.get_ticks_msec()
		var peak := 0.0
		for i in 40:
			await get_tree().process_frame
			var rt: float = float(rig.get("_ga_reload_t"))
			peak = maxf(peak, rt)
			if rt < 0.0 and i > 3:
				break
		print("ANIM5 reload ran_ms=", Time.get_ticks_msec() - t0, " peak_t=", snappedf(peak, 0.01))
	else:
		print("ANIM5 reload method_missing")
	# ٣) shoot recoil
	if rig.has_method("kick"):
		rig.call("kick")
		await get_tree().process_frame
		print("ANIM5 shoot kick_ok=true")
	# ٤) aim / ADS
	var last: Dictionary = rig.get("_ga_last")
	print("ANIM5 ga_last=", last)
	# ٥) hit — هل موجود؟
	print("ANIM5 hit_method=", rig.has_method("hit") or rig.has_method("flinch"))
	await _shot("/workspace/shots/anim5.png")
	get_tree().quit()
