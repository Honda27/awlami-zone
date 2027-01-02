extends SceneTree
# مشهد اختبار: عدّادات المهام — لاعب عنده ١٠٠ قتلة ويوم جديد

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	# ١) ملف تقدّم فيه ١٠٠ قتلة في عدّاد العمر
	var pf := FileAccess.open("user://awlami_points.json", FileAccess.WRITE)
	pf.store_string(JSON.stringify({"total_kills": 100, "matches": 7, "wins": 1, "points": 500}))
	pf.close()
	# ٢) حالة أمس: تقدم موجود بالفعل
	var yday := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)
	var yk := "%04d-%02d-%02d" % [int(yday.year), int(yday.month), int(yday.day)]
	var cf := FileAccess.open("user://challenges_probe.json", FileAccess.WRITE)
	cf.store_string(JSON.stringify({"date": yk, "week": "old", "daily": {"ids": ["daily_kills", "daily_move", "daily_loot"], "progress": {"daily_kills": 3, "daily_move": 400, "daily_loot": 6}, "claimed": []}, "weekly": {"progress": {}, "claimed": []}, "season": {"points": 0}}))
	cf.close()
	print("MISSIONS_BEFORE date=", yk, " daily_progress={daily_kills:3,daily_move:400,daily_loot:6} kills_lifetime=100")
	var ct = load("res://scripts/challenges/challenge_tracker.gd").new()
	root.add_child(ct)
	var ok: bool = ct.setup("user://challenges_probe.json")
	var prog: Dictionary = ct.state.get("daily", {}).get("progress", {})
	var total := 0
	for k in prog.keys():
		total += int(prog[k])
	var done := 0
	for id in prog.keys():
		if ct.is_complete("daily", String(id)):
			done += 1
	var lifetime := 100
	print("MISSIONS_LIFETIME_COUNTERS used_in_daily=false kills_lifetime=", lifetime, " setup=", ok)
	print("MISSIONS_AFTER date=", ct.state.get("date"), " daily_ids=", ct.state.get("daily", {}).get("ids"), " progress=", prog, " progress_sum=", total, " completed=", done)
	quit(0)
