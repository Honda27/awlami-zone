extends Control
# ============================================================================
# bench_screen.gd — شاشة قياس سعة اللاعبين داخل اللعبة (من إعدادات المطوّر).
#
# الفكرة: القياس بيحصل على الخريطة الحقيقية بالإضاءة الحقيقية وبكاميرا اللاعب،
# مش في مشهد منفصل. بتحط N مجسم في مدى الرؤية، تقيس، تشيلهم، وتكتب النتيجة.
#
# الاستخدام من أي مكان (مثلاً زر في إعدادات المطوّر):
#     var bs = preload("res://scripts/dev/bench_screen.gd").new()
#     get_tree().root.add_child(bs)
#
# أو من الكونسول:  BenchScreen.open(get_tree())
#
# المخرجات: user://bench_result.json
#   {device, gpu, os, godot, model, tris, rows:[{n,case,fps,frame_ms,draws,rss_mb}], best_n_30fps}
# ============================================================================

const MODEL := "res://models/soldier.glb"
const NS := [10, 20, 40, 80, 100]
const CASES := ["instancing", "same_mesh", "x3_tris"]
const OUT := "user://bench_result.json"

var _lbl: Label
var _btn: Button
var _holder: Node3D
var _mesh: Mesh = null
var _mat: Material = null
var _tris := 0
var _rows: Array = []
var _running := false


static func open(tree: SceneTree) -> Control:
	var s = load("res://scripts/dev/bench_screen.gd").new()
	tree.root.add_child(s)
	return s


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_lbl = Label.new()
	_lbl.position = Vector2(24, 24)
	_lbl.size = Vector2(900, 600)
	_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl.add_theme_font_size_override("font_size", 18)
	add_child(_lbl)

	_btn = Button.new()
	_btn.text = "ابدأ القياس"
	_btn.position = Vector2(24, 640)
	_btn.size = Vector2(220, 56)
	_btn.pressed.connect(_start)
	add_child(_btn)

	var close := Button.new()
	close.text = "إغلاق"
	close.position = Vector2(260, 640)
	close.size = Vector2(160, 56)
	close.pressed.connect(func(): queue_free())
	add_child(close)

	_holder = Node3D.new()
	get_tree().current_scene.add_child(_holder)

	_lbl.text = "قياس سعة اللاعبين\nالجهاز: %s\nالمعالج الرسومي: %s\nالموديل: %s" % [
		_device(), _gpu(), MODEL]
	_load_model()


func _device() -> String:
	var m := OS.get_model_name()
	var v := OS.get_version()
	return "%s %s · %s" % [OS.get_name(), m if m != "" else "-", v if v != "" else "-"]


func _gpu() -> String:
	return RenderingServer.get_video_adapter_name()


func _load_model() -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(MODEL), st) != OK:
		_lbl.text += "\n\nفشل تحميل الموديل: " + MODEL
		return
	var scene := doc.generate_scene(st)
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			_mesh = mi.mesh
			_mat = mi.get_active_material(0)
			break
	scene.queue_free()
	_tris = _count_tris(_mesh)
	_lbl.text += "\nالمثلثات: %d" % _tris


func _count_tris(m: Mesh) -> int:
	if m == null:
		return 0
	var t := 0
	for s in m.get_surface_count():
		var arr = m.surface_get_arrays(s)
		if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
			t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		else:
			t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t


func _rss_mb() -> float:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1.0
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("VmRSS:"):
			return float(l.split(" ", false)[1]) / 1024.0
	return -1.0


func _cam() -> Camera3D:
	var c := get_viewport().get_camera_3d()
	return c


func _positions(n: int, cam: Camera3D) -> Array:
	# شبكة قدام الكاميرا على مسافة ١٢–٤٠ م — كلها في مدى الرؤية
	var out: Array = []
	var cols := int(ceil(sqrt(float(n))))
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := cam.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var base: Vector3 = cam.global_position + fwd * 12.0
	for i in n:
		var cx := i % cols
		var cz := int(i / cols)
		var p: Vector3 = base + right * ((cx - cols * 0.5) * 2.2) + fwd * (cz * 2.2)
		out.append(p)
	return out


func _clear() -> void:
	for c in _holder.get_children():
		c.queue_free()
	await get_tree().process_frame


func _measure(n: int, tag: String, cam: Camera3D) -> void:
	for i in 4:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var frames := 0
	var dc := 0
	while Time.get_ticks_usec() - t0 < 1500000 and frames < 40:
		await get_tree().process_frame
		frames += 1
		dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var dt := float(Time.get_ticks_usec() - t0) / 1e6
	var fps := float(frames) / maxf(dt, 0.001)
	_rows.append({"n": n, "case": tag, "fps": snappedf(fps, 0.1),
		"frame_ms": snappedf(1000.0 / maxf(fps, 0.001), 0.1),
		"draws": dc, "rss_mb": snappedf(_rss_mb(), 1.0)})
	_lbl.text = _summary()


func _summary() -> String:
	var s := "قياس سعة اللاعبين\nالجهاز: %s\nالمعالج الرسومي: %s\nالمثلثات: %d\n\n" % [_device(), _gpu(), _tris]
	for r in _rows:
		s += "N=%-4d %-11s fps=%-6.1f ms=%-6.1f draws=%-4d rss=%.0f\n" % [
			r["n"], r["case"], r["fps"], r["frame_ms"], r["draws"], r["rss_mb"]]
	var best := _best()
	s += "\nأكبر N فوق ٣٠ فريم (same_mesh): %s" % ("—" if best < 0 else str(best))
	return s


func _best() -> int:
	var b := -1
	for r in _rows:
		if r["case"] == "same_mesh" and r["fps"] >= 30.0:
			b = maxi(b, int(r["n"]))
	return b


func _start() -> void:
	if _running or _mesh == null:
		return
	_running = true
	_btn.disabled = true
	_rows.clear()
	var cam := _cam()
	if cam == null:
		_lbl.text += "\n\nمفيش كاميرا في المشهد — القياس لازم يكون جوه اللعب."
		_running = false
		return
	for n in NS:
		var pos := _positions(n, cam)
		# أ) instancing
		await _clear()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh
		mm.instance_count = n
		for i in n:
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, 0.0), pos[i]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _mat
		_holder.add_child(mmi)
		await _measure(n, "instancing", cam)
		# ب) عقد منفصلة
		await _clear()
		for i in n:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh
			mi.material_override = _mat
			mi.position = pos[i]
			_holder.add_child(mi)
		await _measure(n, "same_mesh", cam)
		# ج) ٣× مثلثات
		await _clear()
		for i in n:
			for k in 3:
				var mi2 := MeshInstance3D.new()
				mi2.mesh = _mesh
				mi2.material_override = _mat
				mi2.position = pos[i] + Vector3(0, 0, k * 0.01)
				_holder.add_child(mi2)
		await _measure(n, "x3_tris", cam)
	await _clear()
	_write()
	_btn.disabled = false
	_running = false


func _write() -> void:
	var d := {
		"device": _device(),
		"gpu": _gpu(),
		"os": OS.get_version(),
		"godot": Engine.get_version_info().get("string", ""),
		"model": MODEL,
		"tris": _tris,
		"rows": _rows,
		"best_n_30fps": _best(),
		"at": Time.get_datetime_string_from_system(),
	}
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f == null:
		_lbl.text += "\n\nفشل كتابة الملف: " + OUT
		return
	f.store_string(JSON.stringify(d, "  "))
	f.close()
	print("BENCH_WROTE ", OUT, " best_n_30fps=", _best(), " device=", _device())
	_lbl.text += "\n\nالنتيجة اتكتبت في " + OUT
