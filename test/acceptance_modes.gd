extends SceneTree
## فحص قبول لأنماط زون وتحدياتها — يشتغل headless:
##   godot --headless --path . res://test/acceptance_modes.gd
## بيطبع الأرقام اللي بتقفل البنود: صرف مزدوج · الأنماط الأربعة · سلم الزون.

const MODES_PATH := "res://data/zone_modes.json"
const CHAL_PATH := "res://data/zone_challenges.json"
const ECON_TMP := "user://acceptance_economy.json"

var fails := 0


func _initialize() -> void:
	_check_zone()
	_check_families()
	_check_double_grant()
	print("ACCEPTANCE fails=", fails)
	quit(1 if fails > 0 else 0)


func _ok(cond: bool, label: String, value: String) -> void:
	if cond:
		print("  OK   ", label, " = ", value)
	else:
		fails += 1
		print("  FAIL ", label, " = ", value)


func _check_zone() -> void:
	var rules := ModeRules.new()
	if not rules.load_file(MODES_PATH):
		fails += 1
		print("  FAIL load ", MODES_PATH)
		return
	var solo := rules.get_mode("solo", "normal")
	var c: Dictionary = solo.get("circles", {})
	print("ZONE_CFG stages=%d total_s=%d first_m=%.1f last_m=%.1f dmg_min=%.1f dmg_max=%.1f" % [
		int(c.get("count", 0)), int(c.get("total_seconds", 0)),
		float(c.get("first_radius_m", 0.0)), float(c.get("final_radius_m", 0.0)),
		float(c.get("damage_min", 0.0)), float(c.get("damage_max", 0.0))])
	var tbl: Array = c.get("table", [])
	for row in tbl:
		print("ZONE_STAGE i=%d radius_m=%.1f at_s=%d dmg=%.1f" % [
			int(row.get("i", -1)), float(row.get("radius_m", 0.0)),
			int(row.get("at_seconds", 0)), float(row.get("damage", 0.0))])
	_ok(tbl.size() == 8, "stages", str(tbl.size()))
	_ok(int(c.get("total_seconds", 0)) == 960, "total_s", str(int(c.get("total_seconds", 0))))


func _check_families() -> void:
	var rules := ModeRules.new()
	rules.load_file(MODES_PATH)
	var fams := rules.list_families()
	print("MODES families=%d formats=%d default=%s/%s" % [
		fams.size(), rules.format_ids().size(),
		String(rules.data.get("default_family", "")), String(rules.data.get("default_format", ""))])
	_ok(fams.size() == 4, "families", str(fams.size()))
	_ok(rules.format_ids().size() == 7, "formats", str(rules.format_ids().size()))
	for fam in fams:
		var fid := String(fam.get("id", ""))
		var ids: Array = fam.get("formats", [])
		var first_id := String(ids[0]) if not ids.is_empty() else ""
		var m := rules.get_mode(first_id, fid)
		print("MODE_PICK family=%s format=%s minutes=%d ranked=%s kill_cap=%d max_players=%d" % [
			fid, String(m.get("id", "")), int(m.get("minutes", 0)),
			str(bool(m.get("ranked", false))), int(m.get("kill_cap", 0)),
			int(m.get("max_players", 0))])
		_ok(not m.is_empty(), "pick " + fid, String(m.get("id", "EMPTY")))
	# المصنّف مقفول قبل ١٠ ماتشات ومفتوح بعدها
	var locked := rules.is_unlocked("solo", "ranked", {"matches_completed": 9})
	var open_ := rules.is_unlocked("solo", "ranked", {"matches_completed": 10})
	print("RANKED locked_at_9=%s open_at_10=%s" % [str(locked), str(open_)])
	_ok(locked == false and open_ == true, "ranked gate", "%s/%s" % [str(locked), str(open_)])


func _check_double_grant() -> void:
	if FileAccess.file_exists(ECON_TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ECON_TMP))
	var rew := ChallengeRewards.new()
	if not rew.setup(ECON_TMP):
		fails += 1
		print("  FAIL setup rewards")
		return
	var before := rew.balance()
	var first := rew.grant_daily("daily_kills")
	var mid := rew.balance()
	var second := rew.grant_daily("daily_kills")
	var after := rew.balance()
	print("COIN before=%d granted1=%s after1=%d granted2=%s after2=%d" % [
		before, str(first > 0), mid, str(second > 0), after])
	_ok(first > 0, "first grant", str(first))
	_ok(second == 0, "second grant", str(second))
	_ok(after == mid, "balance unchanged on repeat", "%d == %d" % [after, mid])
