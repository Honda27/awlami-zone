extends Node
class_name MatchDirector
## بيطبّق قواعد النمط على الماتش. مفيش رقم هنا — كله من ModeRules (data/zone_modes.json).

var rules = null  # ٢٩-١٢: بدون نوع عالمي — كلون جديد مفيهوش global_script_class_cache كان بيفشل في الـparse
var mode: Dictionary = {}


func setup(p_rules, mode_id: String, family: String = "") -> bool:
	rules = p_rules
	mode = rules.get_mode(mode_id, family)
	return not mode.is_empty()


func is_ready() -> bool:
	return not mode.is_empty()


func mode_id() -> String:
	return String(mode.get("id", ""))


func family() -> String:
	return String(mode.get("family", ""))


func player_cap() -> int:
	# ٢٩-١٢: مفيش مفتاح players في الملف — السقف من max_players (شبكة)، والعدد الحقيقي من players_field.
	if mode.has("players"):
		return int(mode.get("players", 0))
	return int(mode.get("max_players", 0))


func team_count() -> int:
	return int(mode.get("teams", 0))


func match_seconds() -> int:
	return int(mode.get("minutes", 0)) * 60


func kill_cap() -> int:
	return int(mode.get("kill_cap", 0))


func kill_target() -> int:
	return int(mode.get("kill_target", 0))


func respawn_seconds() -> int:
	return int(mode.get("respawn_seconds", 0))


func bots_fill() -> bool:
	return bool(mode.get("bots_fill", false))


func is_ranked() -> bool:
	return bool(mode.get("ranked", false))


func loadout() -> String:
	return String(mode.get("loadout", "progressive"))


func revive_rule() -> Dictionary:
	return mode.get("revive", {})


func zone_state(elapsed: float) -> Dictionary:
	var tbl: Array = mode.get("circles", {}).get("table", [])
	if tbl.is_empty():
		return {"radius_m": 0.0, "damage_percent": 0.0, "stage": -1}
	var stage := 0
	for i in range(tbl.size()):
		if elapsed >= float(tbl[i].get("at_seconds", 0)):
			stage = i
	var out: Dictionary = tbl[stage].duplicate(true)
	out["stage"] = stage
	out["count"] = tbl.size()
	return out


func event_modifiers() -> Dictionary:
	return mode.get("modifiers", {})


## يستدعى بعد كل ماتش. بيرجّع أرقام شاشة النتائج + نقاط الرتبة لو مصنّف.
func finish(placement: int, kills: int, elapsed: float) -> Dictionary:
	var out := {
		"mode": mode_id(),
		"family": family(),
		"placement": placement,
		"kills": kills,
		"seconds": int(elapsed),
		"completed": elapsed >= float(match_seconds()) * 0.5
	}
	if is_ranked():
		out["rp_gain"] = rules.match_points(placement, kills)
		out["kill_cap"] = kill_cap()
	return out
