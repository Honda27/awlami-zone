extends Node
## عدّادات الماتش الحقيقية + قواعد الـXP — كل رقم من الملفات، مفيش رقم مطبوع هنا.
## مفيش class_name عشان مايتعلقش على كاش المحرر — تتحمّل بالمسار.

const SEASON_PATH := "res://data/zone_season.json"
const CHALLENGES_PATH := "res://data/zone_challenges.json"

var distance_m := 0.0
var survive_seconds := 0.0
var placement := 0
var kills := 0
var revives := 0
var loot_crates := 0
var second_chances := 0
var top5 := 0
var wins := 0
var ranked_matches := 0
var xp := 0

var active := false

var season: Dictionary = {}
var top5_at := 0

var _last_pos := Vector3.ZERO
var _has_last := false


## قواعد الموسم والـXP من ملف الموسم — البانى بيناديها مرة عند الإقلاع.
func load_season(path: String = SEASON_PATH) -> bool:
	if not FileAccess.file_exists(path):
		print("METRICS season_missing path=", path)
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		print("METRICS season_parse_fail path=", path)
		return false
	season = parsed
	print(metrics_line())
	return true


## حد «أول ٥» من ملف التحديات — بدل ما يكون رقم مطبوع.
func load_top5(path: String = CHALLENGES_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var t = parsed.get("top5_threshold", 0)
	top5_at = int(t)
	return top5_at > 0


func metrics_line() -> String:
	var rules: Dictionary = season.get("xp_rules", {})
	var first_xp := 0
	for row in rules.get("placement", []):
		if int(row.get("from", 0)) == 1:
			first_xp = int(row.get("xp", 0))
	return "METRICS season_max_level=%d xp_rule_1st=%d xp_kill=%d xp_cap=%d" % [
		int(season.get("max_level", 0)), first_xp,
		int(rules.get("per_kill", 0)), int(rules.get("max_per_match", 0))]


## XP الماتش = مكافأة المركز + القتلات، بسقف من الملف.
func xp_for_match(place: int, kill_count: int) -> int:
	var rules: Dictionary = season.get("xp_rules", {})
	var bonus := 0
	for row in rules.get("placement", []):
		if place >= int(row.get("from", 0)) and place <= int(row.get("to", 0)):
			bonus = int(row.get("xp", 0))
			break
	var total := bonus + kill_count * int(rules.get("per_kill", 0))
	var cap := int(rules.get("max_per_match", 0))
	if cap > 0 and total > cap:
		total = cap
	return total


## ١) عند ولادة اللاعب في الماتش
func begin(pos: Vector3) -> void:
	distance_m = 0.0
	survive_seconds = 0.0
	placement = 0
	kills = 0
	revives = 0
	loot_crates = 0
	second_chances = 0
	top5 = 0
	wins = 0
	ranked_matches = 0
	xp = 0
	_last_pos = pos
	_has_last = true
	active = true
	print("METRIC_BEGIN pos=%.1f,%.1f" % [pos.x, pos.z])


## ٢) كل فريم — المسافة الأفقية والوقت الحقيقي
func tick(delta: float, pos: Vector3) -> void:
	if not active:
		return
	survive_seconds += delta
	if _has_last:
		var dx := pos.x - _last_pos.x
		var dz := pos.z - _last_pos.z
		distance_m += sqrt(dx * dx + dz * dz)
	_last_pos = pos


## ٣) الأحداث اللحظية
func on_kill() -> void:
	kills += 1


func on_revive() -> void:
	revives += 1


func on_loot_crate() -> void:
	loot_crates += 1


func on_second_chance() -> void:
	second_chances += 1


## ٤) آخر الماتش — المركز والنتيجة والـXP
func finish(rank: int, victory: bool, ranked: bool) -> void:
	placement = rank
	if top5_at <= 0:
		load_top5()
	top5 = 1 if rank > 0 and top5_at > 0 and rank <= top5_at else 0
	wins = 1 if victory else 0
	ranked_matches = 1 if ranked else 0
	xp = xp_for_match(rank, kills)
	active = false
	print(log_line())


## الأرقام اللي بتتغذى للعداد — كلها بقت حقيقية بعد finish()
func values() -> Dictionary:
	return {
		"distance_m": int(distance_m),
		"survive_seconds": int(survive_seconds),
		"placement": placement,
		"kills": kills,
		"revives": revives,
		"loot_crates": loot_crates,
		"second_chances": second_chances,
		"top5": top5,
		"wins": wins,
		"ranked_matches": ranked_matches
	}


## بيتنادى بعد finish() — بيدفع كل عدّاد للـtracker مرة واحدة
func push_to(tracker) -> Array:
	var done: Array = []
	var v: Dictionary = values()
	for k in v.keys():
		if int(v[k]) <= 0 and String(k) != "placement":
			continue
		done.append_array(tracker.on_event(String(k), int(v[k])))
	return done


func log_line() -> String:
	return "METRIC distance_m=%d survive_seconds=%d placement=%d kills=%d revives=%d loot_crates=%d top5=%d wins=%d ranked_matches=%d second_chances=%d xp=%d" % [
		int(distance_m), int(survive_seconds), placement, kills, revives,
		loot_crates, top5, wins, ranked_matches, second_chances, xp]
