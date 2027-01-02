extends Node
const DiagLog = preload("res://scripts/diag_log.gd")
# مسبار أداء داخل اللعبة: يقيس ٦٠ ثانية من اللعب الفعلي على الجهاز نفسه،
# ويكتب النتيجة في user://perf_report.txt وفي اللوج (سطر PERF_REPORT).
# مش بيطبع أي حاجة على الشاشة، ومش بيبدأ لوحده — main بينده start() لما الماتش يبدأ.
# أول ٣ ثواني إحماء مش بتتحسب، عشان تحميل المشهد ميدخلش في الرقم.

signal finished(report: Dictionary)

# 2-1-2027 (main): mفتاح الطباعة الغزيرة. على أندرويد كل print بيتبعت لـlogcat وكتابته
# متزامنة — المقاس: 64065 سطر في 37 ث = ~1900 سطر للفريم عند 0.9 fps.
# السطور مش بتتشال: بتتطبع بس لما الفلاج يفتح (بناء debug أو --verbose).
var verbose := false
var duration := 60.0
var warmup := 3.0
var running := false
var report := {}

var _t := 0.0
var _warm := 0.0
var _warming := false
var _frames := 0
var _sum := 0.0
var _min := 9999.0
var _max := 0.0
var _slow := 0
var _peak_static := 0
var _peak_video := 0
var _worst_frame_ms := 0.0
var _temp_start := -1.0
var _sample_t := 0.0
var _overhead_sum := 0
var _overhead_n := 0
# ٢-١-٢٠٢٧ (main): نافذة قياس كل ثانيتين لمرحلة الماتش — الفريم بعد الماتش نزل لـ٠٫٩ fps
# (avg_ms≈1060 ثابت في vc321 وvc322)، ومحتاجين نعرف الحاجة الواحدة اللي بتتعاد كل فريم.
var _win_us := Time.get_ticks_usec()
var _printed_1s := false
var _cnt_shapes := 0
var _cnt_proc := 0
var _cnt_phys := 0
var _win_t := 0.0
var _win_frames := 0
var _win_ms := 0.0
var _win_max := 0.0


func start(seconds: float = 60.0, warm: float = 3.0) -> void:
	if running:
		return
	# 22-12: مسار اللقطات (--demo-shadow) كان بيحجز ٦٠ ثانية في كل تشغيل للمسبار،
	# فكل رندر بيعدي سقف الـ١٠٠ ثانية. المسبار يشتغل في تشغيل اللعب العادي بس.
	if OS.get_cmdline_user_args().has("--demo-shadow"):
		return
	duration = seconds
	warmup = warm
	running = true
	_warming = warm > 0.0
	_t = 0.0
	_warm = 0.0
	_frames = 0
	_sum = 0.0
	_min = 9999.0
	_max = 0.0
	_slow = 0
	_peak_static = 0
	_peak_video = 0
	_worst_frame_ms = 0.0
	_sample_t = 0.0
	_overhead_sum = 0
	_overhead_n = 0
	_temp_start = _read_temp_c()


func _ready() -> void:
	# 2-1-2027 (main): الملف على الجهاز بيفتح الطباعة بدون بناء تاني — نفس الـAPK بالحرف
	# بيخدم الرن اللي فيه طباعة والرن اللي مفيهوش، فمفيش فرق بناء يفسّر فرق الأداء.
	verbose = FileAccess.file_exists("/sdcard/awlami_verbose") or OS.get_cmdline_user_args().has("--verbose")
	# للتشغيل اليدوي على جهاز: godot -- --perf
	if "--perf" in OS.get_cmdline_user_args():
		start(_perf_sec())
		return
	# ١-١-٢٧ (main): بوابة الجهاز مش بتقدر تمرّر --perf للأندرويد، فمفيش رقم أداء
	# بيطلع منها خالص. بقى المسبار بيبدأ تلقائيًا ٢٠ ثانية بعد الإقلاع ويطبع
	# REAL_FPS وDRAWS total — قياس مش تسجيل، واللعب ما بيتأثرش.
	if not OS.has_feature("editor"):
		start(20.0, 3.0)


func _perf_sec() -> float:
	# 24-12: مدة القياس من سطر الأوامر (--perfsec=15) عشان القياس يدخل في جولة واحدة
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perfsec="):
			return float(a.substr(10))
	return 60.0


func _read_temp_c() -> float:
	var dir = DirAccess.open("/sys/class/thermal")
	if dir == null:
		return -1.0
	var best := -1.0
	for d in dir.get_directories():
		if not d.begins_with("thermal_zone"):
			continue
		var f = FileAccess.open("/sys/class/thermal/%s/temp" % d, FileAccess.READ)
		if f == null:
			continue
		# ٢٧-١٢: نفس صنف التجميد — لو الفتح نجح والقراءة مش متاحة، get_as_text بتلف للأبد.
		if f.get_length() <= 0:
			print("FILE_OPEN_FAIL path=/sys/class/thermal/%s/temp where=perf_probe" % d)
			f.close()
			continue
		var raw = f.get_as_text().strip_edges()
		f.close()
		var v = raw.to_float()
		if v > 1000.0:
			v = v / 1000.0
		if v > best:
			best = v
	return best


func progress() -> float:
	return clamp(_t / duration, 0.0, 1.0)


# 28-12 (main): توزيع الـdraw calls — أكبر ١٠ مساهمين. من غير التوزيع إحنا بنخمّن.
var _draws_armed := false
var _draws_done := false


func _audit_draws() -> void:
	_draws_done = true
	var by_key := {}
	var total := 0
	var mm_total := 0
	var mm_instances := 0
	for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := n as MultiMeshInstance3D
		if mm == null or not mm.is_visible_in_tree():
			continue
		mm_total += 1
		if mm.multimesh != null:
			mm_instances += mm.multimesh.instance_count
	for n2 in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n2 as MeshInstance3D
		if mi == null or not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		if mi.get_parent() is MultiMeshInstance3D:
			continue
		total += 1
		var key: String = mi.mesh.resource_path
		if key == "":
			# 28-12: الميشات المولّدة وقت التشغيل — المهم مين أبوها (اللوت؟ الأثر؟ الظل؟)
			var pn: String = mi.get_parent().name if mi.get_parent() != null else "?"
			pn = pn.rstrip("0123456789")
			key = "builtin:" + mi.mesh.get_class() + " parent=" + pn
		by_key[key] = int(by_key.get(key, 0)) + 1
	var pairs := []
	for k in by_key:
		pairs.append([k, int(by_key[k])])
	pairs.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	var shown := 0
	for pr in pairs:
		if shown >= 10:
			break
		shown += 1
		print("DRAWS group=", String(pr[0]), " n=", pr[1])
	print("DRAWS total=", total, " unique_meshes=", pairs.size(), " multimesh_nodes=", mm_total, " mm_instances=", mm_instances)


func _process(delta: float) -> void:
	if "--draws" in OS.get_cmdline_user_args() and not _draws_done:
		var sc := get_tree().current_scene
		if sc != null and sc.get("match_time") != null and float(sc.get("match_time")) > 15.0:
			_audit_draws()
	if not running:
		return
	var t0 := Time.get_ticks_usec()
	if _warming:
		_warm += delta
		if _warm >= warmup:
			_warming = false
			_t = 0.0
		_overhead_sum += Time.get_ticks_usec() - t0
		_overhead_n += 1
		return
	_t += delta
	_frames += 1
	var ms := delta * 1000.0
	if ms > _worst_frame_ms:
		_worst_frame_ms = ms
	if delta > 0.0:
		var fps := 1.0 / delta
		_sum += fps
		if fps < _min:
			_min = fps
		if fps > _max:
			_max = fps
		if fps < 30.0:
			_slow += 1
	# قراءة مؤشرات الذاكرة ٤ مرات في الثانية بس، مش كل إطار
	# ٢-١-٢٠٢٧ (main): سطر كل ثانيتين — متوسط الفريم، أطول فريم، الرسمات، الأجسام،
	# أزواج التصادم، وزمن الفيزيا. رقم واحد لكل حاجة، من غير تخمين.
	_win_t += delta
	_win_frames += 1
	_win_ms += ms
	if ms > _win_max:
		_win_max = ms
	var _wall_ms := float(Time.get_ticks_usec() - _win_us) / float(maxi(1, _win_frames)) / 1000.0
	if _win_t >= 1.0 and not _printed_1s:
		_printed_1s = true
		var _pm := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var _phm := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		print("TIMEBUDGET frame_ms=", snappedf(_wall_ms, 0.01), " proc_ms=", snappedf(_pm, 0.01), " phys_ms=", snappedf(_phm, 0.01), " rest_ms=", snappedf(maxf(_wall_ms - _pm - _phm, 0.0), 0.01))
		print("PHYSCOUNT bodies=", int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), " shapes=", _cnt_shapes, " pairs=", int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
		print("PROCCOUNT proc_nodes=", _cnt_proc, " phys_nodes=", _cnt_phys, " nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	if _win_t >= 2.0:
		var _avg := _win_ms / float(maxi(1, _win_frames))
		# ٢-١-٢٠٢٧ (main): تفصيل — سكربت · فيزيا · الباقي (محرك/رسم)، وعدد أشكال التصادم
		# والنود اللي شغالة process/physics_process. الرقم المسطح (1060 مللي) مش بيقول مين فيهم.
		var _proc_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var _phys_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		# ٢-١-٢٧ (main ٤:١٨): ساعة المحاكاة مقابل ساعة الحقيقية في نفس النافذة — نفس رقم
		# CLOCKDRIFT بس على سطر الرن اللي بيتقرأ على الجهاز. ratio أقل من ١ = المحاكاة
		# بتجري أبطأ من الحقيقي، وsteps هي سقف خطوات الفيزيك اللي بيسقّفها.
		var _wall_s := float(Time.get_ticks_usec() - _win_us) / 1000000.0
		var _clock := _win_t / maxf(_wall_s, 0.001)
		var _shapes := 0
		var _proc_nodes := 0
		var _phys_nodes := 0
		var _stack: Array = [get_tree().root]
		_cnt_shapes = 0
		_cnt_proc = 0
		_cnt_phys = 0
		while _stack.size() > 0:
			var _nd = _stack.pop_back()
			if _nd == null:
				continue
			if _nd is CollisionShape3D or _nd is CollisionPolygon3D:
				_shapes += 1
				_cnt_shapes += 1
			if _nd.is_processing():
				_proc_nodes += 1
				_cnt_proc += 1
			if _nd.is_physics_processing():
				_phys_nodes += 1
				_cnt_phys += 1
			for _c in _nd.get_children():
				_stack.append(_c)
		print("MATCH_PERF verbose=", verbose, " win_s=", snappedf(_win_t, 0.01), " frames=", _win_frames,
			" avg_ms=", snappedf(_avg, 0.01), " max_ms=", snappedf(_win_max, 0.01),
			" fps=", snappedf(1000.0 / maxf(_avg, 0.001), 0.1),
			" draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			" objects=", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			" bodies=", int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
			" pairs=", int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)),
			" phys_ms=", snappedf(_phys_ms, 0.01),
			" proc_ms=", snappedf(_proc_ms, 0.01),
			" rest_ms=", snappedf(maxf(_avg - _proc_ms - _phys_ms, 0.0), 0.01),
			" shapes=", _shapes, " proc_nodes=", _proc_nodes, " phys_nodes=", _phys_nodes,
			" nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			" wall_s=", snappedf(_wall_s, 0.01), " clock_ratio=", snappedf(_clock, 0.01),
			" steps=", Engine.max_physics_steps_per_frame, " ticks=", Engine.physics_ticks_per_second)
		_win_us = Time.get_ticks_usec()
		_printed_1s = false
		_win_t = 0.0
		_win_frames = 0
		_win_ms = 0.0
		_win_max = 0.0
	_sample_t += delta
	if _sample_t >= 0.25:
		_sample_t = 0.0
		var st := int(Performance.get_monitor(Performance.MEMORY_STATIC))
		if st > _peak_static:
			_peak_static = st
		var vid := int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		if vid > _peak_video:
			_peak_video = vid
	if _t >= duration:
		_finish()
	_overhead_sum += Time.get_ticks_usec() - t0
	_overhead_n += 1


func _finish() -> void:
	running = false
	var avg: float = _sum / max(1, _frames)
	report = {
		"seconds": round(_t),
		"frames": _frames,
		"fps_min": int(round(_min)),
		"fps_avg": int(round(avg)),
		"fps_max": int(round(_max)),
		"frames_below_30": _slow,
		"worst_frame_ms": int(round(_worst_frame_ms)),
		"ram_peak_mb": int(round(_peak_static / 1048576.0)),
		"vram_peak_mb": int(round(_peak_video / 1048576.0)),
		"temp_start_c": _temp_start,
		"temp_end_c": _read_temp_c(),
		"device": OS.get_model_name(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"warmup_s": warmup,
		"probe_overhead_us": float(_overhead_sum) / max(1, _overhead_n),
	}
	var line := JSON.stringify(report)
	# 28-12 (main): سطر واحد مقروء لرقم الأداء الحقيقي (برسم فعلي مش headless).
	print("REAL_FPS avg=", int(report["fps_avg"]), " min=", int(report["fps_min"]),
		" max=", int(report["fps_max"]), " frames=", report["frames"],
		" below30=", report["frames_below_30"], " of=", report["frames"],
		" worst_ms=", int(report["worst_frame_ms"]), " draws=", report["draw_calls"])
	if DiagLog.query_param("perf") == "1":
		print("PERF_REPORT " + line)
	var f := FileAccess.open("user://perf_report.txt", FileAccess.WRITE)
	if f:
		f.store_line(line)
		f.close()
	finished.emit(report)


func summary_text() -> String:
	if report.is_empty():
		return "لا يوجد قياس"
	return "أقل %d · متوسط %d · أقصى %d fps\nرام %d MB · فيديو %d MB\nإطارات تحت ٣٠: %d من %d\nأسوأ إطار %d ms · %d draw call" % [
		report["fps_min"], report["fps_avg"], report["fps_max"],
		report["ram_peak_mb"], report["vram_peak_mb"],
		report["frames_below_30"], report["frames"],
		report["worst_frame_ms"], report["draw_calls"]]
