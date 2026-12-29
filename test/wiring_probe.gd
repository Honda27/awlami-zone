extends SceneTree
## سطور الربط: EVENT / ARENA / RP_GAIN — من كود اللعبة نفسه، مش من الملف.
##   godot --headless --path . --script res://test/wiring_probe.gd
var _frames := 0
var _code := 0

func _initialize() -> void:
	var r = load("res://scripts/modes/mode_rules.gd").new()
	if r == null or not r.load_file("res://data/zone_modes.json"):
		print("WIRING FAIL load_rules")
		_code = 1
		return
	# ١) أحداث الأسبوع — من الملف اللي الكود بيقراه
	var f := FileAccess.open("res://data/zone_challenges.json", FileAccess.READ)
	if f == null:
		print("EVENT FAIL file_missing")
	else:
		var j = JSON.parse_string(f.get_as_text())
		f.close()
		var pool: Array = (j as Dictionary).get("weekly", {}).get("pool", []) if j is Dictionary else []
		var n := 0
		for e in pool:
			n += 1
			print("EVENT week=", n, " format=", String((e as Dictionary).get("metric", "")), " name=", String((e as Dictionary).get("text", "")))
		print("EVENT total=", pool.size())
	# نفس السطور من دوال الكود (اللي بيستخدمها اللوبي) — عشان يتأكد إنها موصولة
	var ev: Dictionary = r.current_week_event()
	print("EVENT_CODE week=", r.season_week(), " format=", r.event_format_for_week(), " name=", String(ev.get("name", ev.get("text", ""))), " region=", String(ev.get("region", "")))
	# ٢) أرينا
	var am: Dictionary = {}
	for fam in r.list_families():
		if String((fam as Dictionary).get("id", "")) == "arena":
			var ids: Array = (fam as Dictionary).get("formats", [])
			if ids.size() > 0:
				am = r.get_mode(String(ids[0]), "arena")
			break
	if am.is_empty():
		print("ARENA FAIL no_mode")
	else:
		print("ARENA players=", int(am.get("max_players", am.get("players", 0))), " kill_target=", int(am.get("kill_target", 0)), " respawn_s=", int(am.get("respawn_seconds", 0)))
	# ٣) نقاط الرتبة بعد الماتش
	var dir = load("res://scripts/modes/match_director.gd").new()
	var ranked_id := ""
	for fam in r.list_families():
		if String((fam as Dictionary).get("id", "")) != "ranked":
			continue
		var ids2: Array = (fam as Dictionary).get("formats", [])
		if ids2.size() > 0:
			ranked_id = String(ids2[0])
	if ranked_id == "":
		print("RP_GAIN FAIL no_ranked_mode")
	elif dir.setup(r, ranked_id, "ranked"):
		var out: Dictionary = dir.finish(1, 5, float(dir.match_seconds()))
		print("RP_GAIN after_match=", int(out.get("rp_gain", -1)), " ranked=", dir.is_ranked())
	else:
		print("RP_GAIN FAIL setup id=", ranked_id)
	dir.free()


func _process(_d: float) -> bool:
	_frames += 1
	if _frames >= 3:
		quit(_code)
		return true
	return false
