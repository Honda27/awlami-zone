extends Node
# ٢٩-١٢: سطر القياس الموحّد — أمر مهند: «سطر PERF fps=… physics_ms=… draw=… mem=… يطبع في اللعب».
# كل رقم من مصدره المباشر، مفيش تقدير:
#   fps        ← Engine.get_frames_per_second()
#   physics_ms ← Performance.TIME_PHYSICS_PROCESS (ثواني) × 1000
#   draw       ← RenderingServer TOTAL_DRAW_CALLS_IN_FRAME
#   mem        ← OS.get_static_memory_usage() (بايت) — ذاكرة المحرك
#   bodies     ← عدد الأجسام اللي بتتحاكى (RigidBody3D النشطة)

@export var interval_s := 2.0
@export var enabled := true
var _t := 0.0
var _n := 0
var _sum_phys := 0.0
var _max_phys := 0.0
var _sum_draw := 0
var _max_draw := 0
var _sum_fps := 0.0
var _min_fps := 9999.0


func _ready() -> void:
	set_process(true)
	print("PERF_LINE on interval_s=", interval_s)


func _process(dt: float) -> void:
	if not enabled:
		return
	var phys := float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	var draw := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var fps := float(Engine.get_frames_per_second())
	_sum_phys += phys
	_max_phys = maxf(_max_phys, phys)
	_sum_draw += draw
	_max_draw = maxi(_max_draw, draw)
	_sum_fps += fps
	_min_fps = minf(_min_fps, fps)
	_n += 1
	_t += dt
	if _t >= interval_s:
		_emit()
		_t = 0.0


func _emit() -> void:
	var n: int = maxi(_n, 1)
	var mem_mb := float(OS.get_static_memory_usage()) / 1048576.0
	var bodies := _count_bodies()
	print("PERF fps=%.1f fps_min=%.1f physics_ms=%.2f physics_max=%.2f draw=%d draw_max=%d mem=%.1fMB bodies=%d" % [
		_sum_fps / float(n), _min_fps, _sum_phys / float(n), _max_phys,
		int(round(float(_sum_draw) / float(n))), _max_draw, mem_mb, bodies])
	_n = 0
	_sum_phys = 0.0
	_max_phys = 0.0
	_sum_draw = 0
	_max_draw = 0
	_sum_fps = 0.0
	_min_fps = 9999.0


func _count_bodies() -> int:
	var tree := get_tree()
	if tree == null:
		return 0
	var c := 0
	for n in tree.get_nodes_in_group("phys_active"):
		if is_instance_valid(n):
			c += 1
	return c


# نسخة للاختبار والقياس الآلي: طبع سطر واحد فورًا وإرجاعه
func sample_once() -> Dictionary:
	var d := {
		"fps": float(Engine.get_frames_per_second()),
		"physics_ms": float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0,
		"draw": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		"mem_mb": float(OS.get_static_memory_usage()) / 1048576.0,
		"bodies": _count_bodies(),
	}
	print("PERF fps=%.1f fps_min=%.1f physics_ms=%.2f physics_max=%.2f draw=%d draw_max=%d mem=%.1fMB bodies=%d" % [
		d["fps"], d["fps"], d["physics_ms"], d["physics_ms"], d["draw"], d["draw"], d["mem_mb"], d["bodies"]])
	return d
