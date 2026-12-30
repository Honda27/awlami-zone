# perf_cycle.gd — كان بينده عليه lobby_design.gd في المسار --perf ومش موجود.
# بيطبع FPS والرام كل ثانيتين عشان القياس يبقى رقم مش انطباع.
extends Node

var _t := 0.0
var _frames := 0
var _peak_mb := 0.0
var _n := 0

func _process(delta: float) -> void:
	_t += delta
	_frames += 1
	if _t < 2.0:
		return
	var fps: float = float(_frames) / _t
	var mb: float = float(OS.get_static_memory_usage()) / 1048576.0
	_peak_mb = maxf(_peak_mb, mb)
	_n += 1
	print("PERFCYCLE n=", _n, " fps=%.1f" % fps, " mem_mb=%.1f" % mb, " peak_mb=%.1f" % _peak_mb)
	_t = 0.0
	_frames = 0
