extends Node
## حفظ التقدم. المخطط والحقول والترحيل في data/save_schema.json.
## الكتابة ذرّية (tmp ثم rename) وفيه مجموع تحقق (sha256) — ملف متلاعب فيه بيترفض.

const DATA_PATH := "res://data/save_schema.json"

var data: Dictionary = {}
var base_dir := "user://saves"
var last_save_ms := -1

func load_schema(path: String = DATA_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("SAVE schema missing: " + path)
		return
	data = JSON.parse_string(f.get_as_text())

func version() -> int:
	return int(data["schema_version"])

func autosave_interval_ms() -> int:
	return int(data["autosave_interval_ms"])

func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [base_dir, slot]

func _ensure_dir() -> void:
	if not DirAccess.dir_exists_absolute(base_dir):
		DirAccess.make_dir_recursive_absolute(base_dir)

func default_state() -> Dictionary:
	var out: Dictionary = {}
	var fields: Dictionary = data.get("fields", {})
	for k in fields.keys():
		out[k] = fields[k]["default"]
	return out

func _sum(payload: Dictionary) -> String:
	return JSON.stringify(payload).sha256_text()

func save(slot: int, state: Dictionary, now_ms: int = 0) -> bool:
	if slot < 0 or slot >= int(data["slot_count"]):
		print("SAVE reject reason=bad_slot slot=%d" % slot)
		return false
	_ensure_dir()
	var payload: Dictionary = {}
	for k in data["fields"].keys():
		payload[k] = state.get(k, data["fields"][k]["default"])
	var rec := {"ver": version(), "ts": now_ms, "data": payload, "sum": _sum(payload)}
	var body := JSON.stringify(rec)
	var path := slot_path(slot)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		print("SAVE reject reason=write_failed slot=%d" % slot)
		return false
	f.store_string(body)
	f.close()
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		print("SAVE reject reason=rename_failed slot=%d" % slot)
		return false
	last_save_ms = now_ms
	print("SAVE write slot=%d bytes=%d ver=%d" % [slot, body.length(), version()])
	return true

func _backup(slot: int) -> void:
	var path := slot_path(slot)
	var b := path + ".bak"
	if FileAccess.file_exists(b):
		DirAccess.remove_absolute(b)
	DirAccess.rename_absolute(path, b)
	print("SAVE backup slot=%d" % slot)

func load_slot(slot: int) -> Dictionary:
	if slot < 0 or slot >= int(data["slot_count"]):
		print("SAVE reject reason=bad_slot slot=%d" % slot)
		return {}
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		print("SAVE reject reason=no_file slot=%d" % slot)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var rec = JSON.parse_string(f.get_as_text())
	f.close()
	if rec == null or not rec.has("data") or not rec.has("sum"):
		_backup(slot)
		print("SAVE reject reason=corrupt slot=%d" % slot)
		return {}
	if String(rec["sum"]) != _sum(rec["data"]):
		_backup(slot)
		print("SAVE reject reason=checksum slot=%d" % slot)
		return {}
	var payload: Dictionary = rec["data"]
	var ver := int(rec.get("ver", 1))
	if ver < version():
		payload = migrate(payload, ver)
	elif ver > version():
		print("SAVE reject reason=future_version slot=%d ver=%d" % [slot, ver])
		return {}
	print("SAVE read slot=%d ver=%d keys=%d" % [slot, version(), payload.keys().size()])
	return payload

func migrate(payload: Dictionary, from_ver: int) -> Dictionary:
	var v := from_ver
	for m in data.get("migrations", []):
		if int(m["from"]) == v:
			for k in m["add"].keys():
				if not payload.has(k):
					payload[k] = m["add"][k]["default"]
			v = int(m["to"])
			print("SAVE migrate from=%d to=%d" % [m["from"], m["to"]])
	return payload

func should_autosave(now_ms: int) -> bool:
	if last_save_ms < 0:
		return true
	return (now_ms - last_save_ms) >= autosave_interval_ms()
