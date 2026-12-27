extends RefCounted
# 27-12 (main): أدوات تشخيص — بتشتغل بس لما DiagLog.on يتحط true (بوابة ?autostart=1).
class_name DiagLog
static var on := false
static var _last := {}
static var _count := {}

static func throttle(key: String, msg: String, ms: int = 5000) -> void:
	var t := Time.get_ticks_msec()
	_count[key] = int(_count.get(key, 0)) + 1
	if t - int(_last.get(key, -1000000)) >= ms:
		_last[key] = t
		print(msg, " [x", _count[key], "]")
		_count[key] = 0

static func query_param(pname: String) -> String:
	if not OS.has_feature("web") or not Engine.has_singleton("JavaScriptBridge"):
		return ""
	var q := str(JavaScriptBridge.eval("location.search", true))
	for part in q.trim_prefix("?").split("&"):
		var kv := part.split("=")
		if kv.size() == 2 and kv[0] == pname:
			return kv[1]
	return ""
