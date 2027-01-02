extends Node
# 26-12: سجل إقلاع/كراش — كل إقلاع بيكتب سطره في user://crash.log، واللي بعده بيقول
# لو اللي قبله خرج نضيف ولا لأ. كراش = آخر سطر في الملف.

const LOG_PATH := "user://crash.log"

static func _now() -> String:
	return Time.get_datetime_string_from_system(true)

func boot() -> String:
	var line := "BOOT %s RENDERER=%s/%s API=%s GPU=%s VENDOR=%s OS=%s VER=%s ABI=%s SDK=%s GLES=%s VULKAN=%s" % [
		_now(),
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")),
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile", "?")),
		RenderingServer.get_video_adapter_api_version(),
		RenderingServer.get_video_adapter_name(),
		RenderingServer.get_video_adapter_vendor(),
		OS.get_name(),
		OS.get_version(),
		Engine.get_architecture_name(),
		str(Engine.get_version_info().get("major", 0)) + "." + str(Engine.get_version_info().get("minor", 0)),
		RenderingServer.get_rendering_device() == null,
		RenderingServer.get_rendering_device() != null,
	]
	var prev := ""
	if FileAccess.file_exists(LOG_PATH):
		prev = FileAccess.get_file_as_string(LOG_PATH)
		var prev_lines := prev.split("\n", false)
		if prev_lines.size() > 0:
			print("PREV_SESSION last=", prev_lines[prev_lines.size() - 1])
	var f := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(line + "\n")
	print(line)
	return line

func mark(what: String) -> void:
	var f := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_string("MARK %s %s\n" % [_now(), what])

func clean_exit() -> void:
	var f := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_string("CLEAN_EXIT %s\n" % _now())

# 26-12: أي خروج من اللعبة لازم يطبع سببه الأول — "Force quitting Godot instance" من غير سطر
# QUIT_REASON معناها إن حد نادى quit من غير ما نسجل ليه دليل.
# ٣٠-١٢ (main): الذاكرة المقيمة للعملية من /proc — نفس مصدر main.gd:_proc_kb.
# -1 معناها مش مقروء (مش صفر).
static func _rss_mb() -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmRSS:"):
			var parts := l.split(" ", false)
			if parts.size() >= 2:
				return int(float(parts[1]) / 1024.0)
	return -1


static func q(tree: SceneTree, reason: String) -> void:
	var _sc0 := ""
	if tree != null and tree.current_scene != null:
		_sc0 = tree.current_scene.scene_file_path
	var _qf := FileAccess.open("user://quit.log", FileAccess.WRITE)
	if _qf != null:
		_qf.store_string("QUIT_FILE %s reason=%s scene=%s frame=%d t_ms=%d\n" % [
			Time.get_datetime_string_from_system(true), reason, _sc0,
			Engine.get_process_frames(), Time.get_ticks_msec()])
		_qf.flush()
		_qf = null
	OS.delay_msec(150)
	var sc := ""
	if tree != null and tree.current_scene != null:
		sc = tree.current_scene.scene_file_path
	print("QUIT_CALLED from=", reason, " scene=", sc, " frame=", Engine.get_process_frames(),
		" t_ms=", Time.get_ticks_msec())
	# ٣٠-١٢ (main): rss_mb على نفس السطر — لو التطبيق اتقتل بنفاد ذاكرة، الرقم ده هو الدليل.
	print("QUIT_REASON code=", reason, " scene=", sc, " frame=", Engine.get_process_frames(),
		" t_ms=", Time.get_ticks_msec(), " rss_mb=", _rss_mb())
	if tree != null:
		tree.quit()
