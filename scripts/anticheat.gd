extends Node
## مكافحة الغش: تحقق من جهة السيرفر على الحركة والضرر ومعدل الإطلاق.
## كل الأرقام في data/anticheat_rules.json. كل رفض بيطبع سطر CHEAT_REJECT.

const DATA_PATH := "res://data/anticheat_rules.json"

var data: Dictionary = {}
var rejects := 0
var accepts := 0
var verbose := false
var reject_lines: Array = []
var last_fire: Dictionary = {}
var _log: FileAccess = null

func load_data(path: String = DATA_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("ANTICHEAT data missing: " + path)
		return
	data = JSON.parse_string(f.get_as_text())
	last_fire.clear()

func max_speed() -> float:
	return float(data["max_speed_mps"]) + float(data["speed_tolerance_mps"])

func _weapon(name: String) -> Dictionary:
	if not data.has("weapons") or not data["weapons"].has(name):
		return {}
	return data["weapons"][name]

func _reject(reason: String, player_id: String, detail: String) -> bool:
	rejects += 1
	var line := "CHEAT_REJECT reason=%s player=%s" % [reason, player_id]
	reject_lines.append(line)
	print(line)
	print("CHEAT_DETAIL reason=%s player=%s %s" % [reason, player_id, detail])
	if bool(data.get("log_rejects", false)):
		_log_line(line + " " + detail)
	return false

func _log_line(line: String) -> void:
	if _log == null:
		var p := String(data.get("reject_log", "user://anticheat/rejects.log"))
		var dir := p.get_base_dir()
		if dir != "" and not DirAccess.dir_exists_absolute(dir):
			DirAccess.make_dir_recursive_absolute(dir)
		_log = FileAccess.open(p, FileAccess.WRITE)
	if _log != null:
		_log.store_line(line)
		_log.flush()

func check_move(player_id: String, from: Vector3, to: Vector3, dt_s: float) -> bool:
	var dt := maxf(dt_s, float(data["dt_epsilon"]))
	var speed := from.distance_to(to) / dt
	if speed > max_speed():
		return _reject("speed", player_id, "speed=%.2f max=%.2f" % [speed, max_speed()])
	accepts += 1
	if verbose:
		print("CHEAT_OK check=move player=%s speed=%.2f" % [player_id, speed])
	return true

func check_damage(player_id: String, weapon: String, distance_m: float, damage: float) -> bool:
	var w := _weapon(weapon)
	if w.is_empty():
		return _reject("unknown_weapon", player_id, "weapon=%s" % weapon)
	if distance_m > float(w["range_m"]):
		return _reject("range", player_id, "weapon=%s distance=%.2f range=%.2f" % [weapon, distance_m, float(w["range_m"])])
	if damage > float(w["max_damage"]):
		return _reject("damage", player_id, "weapon=%s damage=%.2f max=%.2f" % [weapon, damage, float(w["max_damage"])])
	accepts += 1
	if verbose:
		print("CHEAT_OK check=damage player=%s weapon=%s" % [player_id, weapon])
	return true

func check_fire(player_id: String, weapon: String, now_ms: int) -> bool:
	var w := _weapon(weapon)
	if w.is_empty():
		return _reject("unknown_weapon", player_id, "weapon=%s" % weapon)
	var interval := float(w["fire_interval_ms"])
	# سماحية الشبكة بتقلل الفاصل، لكن مابتلغيهوش: الفاصل ماينزلش تحت نسبة من الأصل.
	var min_gap := maxf(interval - float(data["grace_ms"]), interval * float(data["min_gap_ratio"]))
	if last_fire.has(player_id) and last_fire[player_id].has(weapon):
		var gap := float(now_ms - int(last_fire[player_id][weapon]))
		if gap < min_gap:
			return _reject("fire_rate", player_id, "weapon=%s gap_ms=%.0f min_ms=%.0f" % [weapon, gap, min_gap])
	if not last_fire.has(player_id):
		last_fire[player_id] = {}
	last_fire[player_id][weapon] = now_ms
	accepts += 1
	if verbose:
		print("CHEAT_OK check=fire player=%s weapon=%s" % [player_id, weapon])
	return true

func close() -> void:
	if _log != null:
		_log.close()
		_log = null
