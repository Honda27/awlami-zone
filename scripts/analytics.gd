extends Node
## تحليلات محلية. الأحداث وشروطها في data/analytics_events.json. مفيش أي شبكة: تسجيل في ملف بس.

const DATA_PATH := "res://data/analytics_events.json"

var data: Dictionary = {}
var enabled := true
var log_path := ""
var written := 0
var rejected := 0
var last_reject := ""
var _file: FileAccess = null

func load_data(path: String = DATA_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("ANALYTICS data missing: " + path)
		return
	data = JSON.parse_string(f.get_as_text())
	enabled = bool(data.get("enabled_default", true))
	log_path = String(data.get("log_file", "user://analytics/events.jsonl"))

func events() -> Array:
	if not data.has("events"):
		return []
	var k: Array = data["events"].keys()
	k.sort()
	return k

func start(path: String = "", fresh: bool = false) -> void:
	if path != "":
		log_path = path
	var dir := log_path.get_base_dir()
	if dir != "" and not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	if fresh:
		_file = FileAccess.open(log_path, FileAccess.WRITE)
	else:
		_rotate_if_needed()
		_file = FileAccess.open(log_path, FileAccess.READ_WRITE)
		if _file != null:
			_file.seek_end()

func _rotate_if_needed() -> void:
	if not FileAccess.file_exists(log_path):
		return
	var f := FileAccess.open(log_path, FileAccess.READ)
	if f == null:
		return
	var size := f.get_length()
	f.close()
	if size > int(data.get("max_bytes", 262144)):
		DirAccess.rename_absolute(log_path, log_path + ".1")
		print("ANALYTICS rotate size=%d" % size)

func log_event(name: String, props: Dictionary = {}) -> bool:
	if not enabled:
		print("ANALYTICS skip event=%s reason=disabled" % name)
		return false
	if not data.has("events") or not data["events"].has(name):
		rejected += 1
		last_reject = "not_allowed"
		print("ANALYTICS reject event=%s reason=not_allowed" % name)
		return false
	for field in data["events"][name]["required"]:
		if not props.has(field):
			rejected += 1
			last_reject = "missing_field:%s" % field
			print("ANALYTICS reject event=%s reason=missing_field:%s" % [name, field])
			return false
	var rec := {"ts": Time.get_unix_time_from_system(), "event": name, "props": props}
	if _file == null:
		start()
	if _file != null:
		_file.store_line(JSON.stringify(rec))
		_file.flush()
	written += 1
	print("ANALYTICS event=%s fields=%d" % [name, props.size()])
	return true

func close() -> void:
	if _file != null:
		_file.close()
		_file = null

func read_all(path: String = "") -> Array:
	var p := path if path != "" else log_path
	var out: Array = []
	if not FileAccess.file_exists(p):
		return out
	var f := FileAccess.open(p, FileAccess.READ)
	while not f.eof_reached():
		var line := f.get_line()
		if line.strip_edges() == "":
			continue
		var rec = JSON.parse_string(line)
		if rec != null:
			out.append(rec)
	return out
