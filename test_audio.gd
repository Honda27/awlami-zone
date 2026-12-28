extends SceneTree

func _init() -> void:
	var occ = load("res://scripts/audio_occlusion.gd").new()
	var ech = load("res://scripts/audio_echo.gd").new()
	print("SETUP occ=", occ.setup(), " echo=", ech.setup())
	for n in [0, 1, 2, 3]:
		var p: Dictionary = occ.params_for_obstacles(n)
		print("AUDIO_CHECK walls=%d lowpass_hz=%.1f vol_db=%.1f" % [n, p["lowpass_hz"], p["volume_db"]])
	print("AUDIO_ECHO_30m delay_ms=%.1f" % ech.delay_ms(30.0))
	var e: Dictionary = ech.params_for(30.0)
	print("AUDIO_ECHO_PARAMS active=%s delay_ms=%.1f wet_db=%.1f feedback=%.2f" % [str(e["active"]), e["delay_ms"], e["wet_db"], e["feedback"]])
	quit(0)
