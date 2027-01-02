extends RefCounted
class_name AudioOcclusion
## حجب الصوت: راي كاست من المستمع للمصدر، وكل حاجز بيقلل الترددات العالية والصوت.
## كل الأرقام من data/zone_audio.json.

const DATA_PATH := "res://data/zone_audio.json"

var cfg: Dictionary = {}
var distance_cfg: Dictionary = {}


func setup(path := DATA_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if d == null or not (d is Dictionary):
		return false
	cfg = d.get("occlusion", {})
	distance_cfg = d.get("distance", {})
	return not cfg.is_empty()


func ray_mask() -> int:
	return int(cfg.get("ray_mask", 1))


func max_obstacles() -> int:
	return int(cfg.get("max_obstacles", 0))


func count_obstacles(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array = []) -> int:
	## عدد الحيطان بين المستمع والمصدر — راي ورا راي.
	if space == null:
		return 0
	var hits := 0
	var start := from
	var gap := float(cfg.get("min_gap_m", 0.0))
	for i in max_obstacles():
		var q := PhysicsRayQueryParameters3D.create(start, to, ray_mask(), exclude)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		hits += 1
		var dir: Vector3 = (to - start).normalized()
		start = (hit["position"] as Vector3) + dir * gap
		if start.distance_to(to) <= gap:
			break
	return hits


func params_for_obstacles(count: int) -> Dictionary:
	var open_hz := float(cfg.get("open_lowpass_hz", 20000))
	if count <= 0:
		return {"obstacles": 0, "lowpass_hz": open_hz, "volume_db": 0.0}
	var hz := float(cfg.get("wall_lowpass_hz", open_hz))
	var db := float(cfg.get("wall_volume_db", 0.0))
	var div := float(cfg.get("per_extra_wall_lowpass_divisor", 1.0))
	for i in range(1, count):
		hz = hz / div
		db += float(cfg.get("per_extra_wall_volume_db", 0.0))
	return {"obstacles": count, "lowpass_hz": snappedf(maxf(hz, 80.0), 0.1), "volume_db": snappedf(db, 0.1)}


func apply(source_pos: Vector3, listener_pos: Vector3, space: PhysicsDirectSpaceState3D, exclude: Array = []) -> Dictionary:
	var n := count_obstacles(space, listener_pos, source_pos, exclude)
	var p := params_for_obstacles(n)
	p["distance_m"] = snappedf(listener_pos.distance_to(source_pos), 0.01)
	return p


func distance_params(distance_m: float) -> Dictionary:
	return {
		"min_distance_m": float(distance_cfg.get("min_distance_m", 0.0)),
		"max_distance_m": float(distance_cfg.get("max_distance_m", 0.0)),
		"unit_size": float(distance_cfg.get("unit_size", 0.0)),
		"rolloff": float(distance_cfg.get("rolloff", 1.0)),
		"distance_m": snappedf(distance_m, 0.01),
	}
