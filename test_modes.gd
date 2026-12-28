extends SceneTree

func _init() -> void:
	var r = load("res://scripts/modes/mode_rules.gd").new()
	print("MODES loaded=", r.load_file(), " formats=", r.format_ids().size())
	var dm: Dictionary = r.default_mode()
	print("MODES default=", dm.get("id", "?"), " players=", dm.get("players", 0), " minutes=", dm.get("minutes", 0))
	var D = load("res://scripts/modes/match_director.gd").new()
	print("DIRECTOR empty_family setup=", D.setup(r, "solo", ""), " cap=", D.player_cap(), " secs=", D.match_seconds(), " ranked=", D.is_ranked())
	var D2 = load("res://scripts/modes/match_director.gd").new()
	print("DIRECTOR family=ranked setup=", D2.setup(r, "solo", "ranked"), " cap=", D2.player_cap(), " ranked=", D2.is_ranked())
	var T = load("res://scripts/challenges/challenge_tracker.gd").new()
	print("CHAL setup=", T.setup("user://challenges_probe.json"), " lvl=", T.season_level())
	print("CHAL kills_done=", (T.on_event("kills", 1) as Array).size())
	var R = load("res://scripts/challenges/challenge_rewards.gd").new()
	print("REW setup=", R.setup("user://economy_probe.json"), " bal=", R.balance(), " match_grant=", R.grant_match(true, true))
	quit(0)
