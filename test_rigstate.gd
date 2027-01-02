extends SceneTree

class FakeOwner extends Node3D:
	var aiming := false
	var stance := 0
	var reload_left := 0.0

func _init() -> void:
	var ow := FakeOwner.new()
	get_root().add_child(ow)
	var rig = load("res://scripts/rig.gd").new()
	ow.add_child(rig)
	var ap := AnimationPlayer.new()
	rig.add_child(ap)
	var lib := AnimationLibrary.new()
	for n in ["Rifle_Idle", "Rifle_Walk", "Rifle_Run", "Crouch_Idle",
			"Rifle_Aiming_Idle", "Reloading", "Rifle_Death"]:
		var a := Animation.new()
		a.length = 1.0
		lib.add_animation(n, a)
	ap.add_animation_library("", lib)
	rig.human_anim = ap
	rig.human = true
	rig._gun_baked = true
	var cases := [
		{"aim": false, "st": 0, "rl": 0.0, "sp": 0.0, "want": "Rifle_Idle"},
		{"aim": true, "st": 0, "rl": 0.0, "sp": 0.0, "want": "Rifle_Aiming_Idle"},
		{"aim": false, "st": 2, "rl": 0.0, "sp": 0.0, "want": "Crouch_Idle"},
		{"aim": false, "st": 0, "rl": 1.2, "sp": 0.0, "want": "Reloading"},
		{"aim": false, "st": 0, "rl": 0.0, "sp": 5.5, "want": "Rifle_Run"},
		{"aim": false, "st": 0, "rl": 0.0, "sp": 1.5, "want": "Rifle_Walk"},
	]
	var pass_n := 0
	for c in cases:
		ow.aiming = bool(c["aim"])
		ow.stance = int(c["st"])
		ow.reload_left = float(c["rl"])
		ap.stop()
		ap.play("Rifle_Idle")
		rig._human_animate(float(c["sp"]), int(c["st"]), false)
		var got: String = ap.current_animation
		var ok: bool = got == String(c["want"])
		if ok:
			pass_n += 1
		print("RIGSTATE aim=", c["aim"], " stance=", c["st"], " reload=", c["rl"],
			" speed=", c["sp"], " -> ", got, " want=", c["want"], " ", ("OK" if ok else "FAIL"))
	print("RIGSTATE_RESULT ", pass_n, "/", cases.size())
	quit(0)
