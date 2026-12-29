extends SceneTree
## فحص قبول لأنماط زون وتحدياتها — headless:
##   godot --headless --path . --script res://test/acceptance_modes.gd
## كل خطوة بتطبع STEP قبلها، والنتيجة بتتطبع في كل الحالات، والخروج من _process مش من _initialize.

const MODES_PATH := "res://data/zone_modes.json"
const ECON_TMP := "user://acceptance_economy.json"

var game_players := -1
var fails := 0
var steps := 0
var _frames := 0
var _exit_code := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--game-players="):
			game_players = int(String(a).substr(15))
	print("ACCEPTANCE start game_players_arg=", game_players)
	_step("zone", _check_zone)
	_step("families", _check_families)
	_step("season", _check_season)
	_step("metrics", _check_metrics)
	_step("double_grant", _check_double_grant)
	_exit_code = 1 if fails > 0 else 0
	print("ACCEPTANCE fails=%d steps=%d" % [fails, steps])


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames >= 3:
		quit(_exit_code)
		return true
	return false


func _step(name: String, fn: Callable) -> void:
	steps += 1
	print("STEP n=%d name=%s" % [steps, name])
	fn.call()


## تحميل بالمسار مش بالـclass_name — عشان مايتعلقش لو الكاش مش مبني.
func _rules():
	var script = load("res://scripts/modes/mode_rules.gd")
	if script == null:
		fails += 1
		print("  FAIL load mode_rules.gd")
		return null
	var r = script.new()
	if not r.load_file(MODES_PATH):
		fails += 1
		print("  FAIL load_file ", MODES_PATH)
		return null
	return r


func _ok(cond: bool, label: String, value: String) -> void:
	if cond:
		print("  OK   ", label, " = ", value)
	else:
		fails += 1
		print("  FAIL ", label, " = ", value)


func _check_zone() -> void:
	var rules = _rules()
	if rules == null:
		return
	var solo: Dictionary = rules.get_mode("solo", "normal")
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
	var rules = _rules()
	if rules == null:
		return
	var fams: Array = rules.list_families()
	print("MODES families=%d formats=%d default=%s/%s" % [
		fams.size(), rules.format_ids().size(),
		String(rules.data.get("default_family", "")), String(rules.data.get("default_format", ""))])
	_ok(fams.size() == 4, "families", str(fams.size()))
	_ok(rules.format_ids().size() == 7, "formats", str(rules.format_ids().size()))
	for fam in fams:
		var fid: String = String(fam.get("id", ""))
		var ids: Array = fam.get("formats", [])
		var first_id: String = String(ids[0]) if not ids.is_empty() else ""
		var m: Dictionary = rules.get_mode(first_id, fid)
		print("MODE_PICK family=%s format=%s minutes=%d ranked=%s kill_cap=%d max_players=%d" % [
			fid, String(m.get("id", "")), int(m.get("minutes", 0)),
			str(bool(m.get("ranked", false))), int(m.get("kill_cap", 0)),
			int(m.get("max_players", 0))])
		_ok(not m.is_empty(), "pick " + fid, String(m.get("id", "EMPTY")))
	var cap: int = int(rules.get_mode("solo", "normal").get("max_players", 0))
	var mp: int = int(rules.data.get("density_reference", {}).get("match_players", rules.data.get("match_players", -1)))
	print("MODES_FILE path=%s players=%d" % [rules.loaded_path, mp])
	print("MODES_SHOW players=%d cap=%d" % [mp, cap])
	var same := "unknown"
	if game_players > 0:
		same = "yes" if mp == game_players else "no"
	print("MATCH_PLAYERS module=%d game=%d same=%s" % [mp, game_players, same])
	_ok(mp > 0, "match_players in file", str(mp))
	if game_players > 0:
		_ok(mp == game_players, "module == game", same)
	_ok(cap == 100, "cap", str(cap))
	var locked: bool = rules.is_unlocked("solo", "ranked", {"matches_completed": 9})
	var open_: bool = rules.is_unlocked("solo", "ranked", {"matches_completed": 10})
	print("RANKED locked_at_9=%s open_at_10=%s" % [str(locked), str(open_)])
	_ok(locked == false and open_ == true, "ranked gate", "%s/%s" % [str(locked), str(open_)])


func _check_season() -> void:
	var rules = _rules()
	if rules == null:
		return
	var sp: String = String(rules.data.get("season", {}).get("season_file", ""))
	var exists: bool = FileAccess.file_exists(sp)
	print("SEASON_FILE path=%s exists=%s" % [sp, str(exists)])
	_ok(exists, "season file present", str(exists))
	var ev: Dictionary = rules.current_week_event()
	var wk: int = rules.season_week()
	var fmt: String = rules.event_format_for_week()
	print("EVENT_CODE week=%d format=%s name=%s region=%s" % [
		wk, fmt, String(ev.get("name", "")), String(ev.get("region", ""))])
	_ok(fmt != "", "event format", fmt)
	_ok(String(ev.get("name", "")) != "", "event name", String(ev.get("name", "")))


func _check_metrics() -> void:
	var mscript = load("res://scripts/challenges/match_metrics.gd")
	var tscript = load("res://scripts/challenges/challenge_tracker.gd")
	if mscript == null or tscript == null:
		fails += 1
		print("  FAIL load match_metrics/challenge_tracker")
		return
	var mm = mscript.new()
	mm.load_season()
	mm.load_top5()
	mm.begin(Vector3(0, 0, 0))
	for i in 60:
		mm.tick(0.1, Vector3(float(i) * 0.5, 0, 0))
	mm.on_kill()
	mm.on_kill()
	mm.on_kill()
	mm.on_revive()
	mm.on_loot_crate()
	mm.on_second_chance()
	mm.finish(3, false, true)
	var v: Dictionary = mm.values()
	var cap_rule: int = int(mm.season.get("xp_rules", {}).get("max_per_match", 0))
	print("METRIC_XP place=3 kills=3 xp=%d rule=%d cap_hit=%d" % [mm.xp, mm.xp_for_match(3, 3), mm.xp_for_match(1, 20)])
	_ok(mm.xp > 0, "xp from season rules", str(mm.xp))
	_ok(mm.xp == mm.xp_for_match(3, 3), "xp matches rule", str(mm.xp))
	_ok(cap_rule > 0 and mm.xp_for_match(1, 20) == cap_rule, "xp cap applied", str(mm.xp_for_match(1, 20)))
	_ok(mm.top5 == 1, "top5 from data", str(mm.top5))
	print("METRIC_CHECK distance=%d survive=%d placement=%d kills=%d revives=%d loot=%d top5=%d ranked=%d" % [
		int(v["distance_m"]), int(v["survive_seconds"]), int(v["placement"]), int(v["kills"]),
		int(v["revives"]), int(v["loot_crates"]), int(v["top5"]), int(v["ranked_matches"])])
	for k in ["distance_m", "survive_seconds", "placement", "kills", "revives", "loot_crates", "top5", "ranked_matches"]:
		_ok(int(v[k]) > 0, "metric " + String(k), str(int(v[k])))
	var chal_path := "user://acceptance_challenges.json"
	if FileAccess.file_exists(chal_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(chal_path))
	var tr = tscript.new()
	if not tr.setup(chal_path):
		fails += 1
		print("  FAIL tracker setup")
		return
	var done: Array = mm.push_to(tr)
	var fed := 0
	for id in tr.state.get("daily", {}).get("progress", {}).keys():
		if int(tr.state["daily"]["progress"][id]) > 0:
			fed += 1
	print("TRACKER fed_daily=%d done=%d" % [fed, done.size()])
	_ok(fed > 0, "tracker fed from match", str(fed))


func _check_double_grant() -> void:
	if FileAccess.file_exists(ECON_TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ECON_TMP))
	var script = load("res://scripts/challenges/challenge_rewards.gd")
	if script == null:
		fails += 1
		print("  FAIL load challenge_rewards.gd")
		return
	var rew = script.new()
	if not rew.setup(ECON_TMP):
		fails += 1
		print("  FAIL setup rewards")
		return
	var before: int = rew.balance()
	var first: int = rew.grant_daily("daily_kills")
	var mid: int = rew.balance()
	var second: int = rew.grant_daily("daily_kills")
	var after: int = rew.balance()
	print("COIN before=%d granted1=%s after1=%d granted2=%s after2=%d" % [
		before, str(first > 0), mid, str(second > 0), after])
	_ok(first > 0, "first grant", str(first))
	_ok(second == 0, "second grant", str(second))
	_ok(after == mid, "balance unchanged on repeat", "%d == %d" % [after, mid])
