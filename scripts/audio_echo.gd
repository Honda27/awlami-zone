extends RefCounted
class_name AudioEcho
## الصدى: التأخير من المسافة بسرعة الصوت، والتخميد من الملف.

const DATA_PATH := "res://data/zone_audio.json"

var cfg: Dictionary = {}


func setup(path := DATA_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d == null or not (d is Dictionary):
		return false
	cfg = d.get("echo", {})
	return not cfg.is_empty()


func delay_ms(distance_m: float) -> float:
	## التأخير = المسافة ÷ سرعة الصوت × ١٠٠٠
	var speed := maxf(float(cfg.get("speed_of_sound_mps", 343.0)), 1.0)
	return snappedf(distance_m / speed * 1000.0, 0.1)


func params_for(distance_m: float) -> Dictionary:
	var min_d := float(cfg.get("min_distance_m", 0.0))
	var d := delay_ms(distance_m)
	var max_d := float(cfg.get("max_delay_ms", 0.0))
	var active := distance_m >= min_d and d <= max_d
	return {
		"distance_m": snappedf(distance_m, 0.01),
		"delay_ms": d if active else 0.0,
		"feedback": float(cfg.get("feedback", 0.0)) if active else 0.0,
		"wet_db": float(cfg.get("wet_db", 0.0)) if active else -80.0,
		"dry_db": float(cfg.get("dry_db", 0.0)),
		"active": active,
	}
