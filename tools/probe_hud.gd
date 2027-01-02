extends SceneTree
# مشهد اختبار: قياس أزرار الـHUD + كادر — بجيم وهمي عشان الماتش مش بيقلع

class StubPlayer:
	extends Node
	var clips := {"ar": 30, "akm": 30, "pistol": 15, "smg": 30, "sniper": 5}
	var WEAPONS := {"ar": {"mag": 30, "reload": 2.2}, "akm": {"mag": 30, "reload": 2.2}, "pistol": {"mag": 15, "reload": 1.8}, "smg": {"mag": 30, "reload": 2.0}, "sniper": {"mag": 5, "reload": 3.0}}
	var weapon := "ar"
	var medkits := 2
	var downed := false
	var dead := false
	var air := "ground"
	var global_position := Vector3.ZERO
	var hp := 100.0
	var reserve := {"ar": 90, "akm": 90, "pistol": 45, "smg": 90, "sniper": 10}
	var kills := 0
	var nade_aim := false
	var want_fire := false
	var want_sprint := false
	var move_input := Vector2.ZERO
	var first_person := false
	var aiming := false
	var stance := 0
	var reload_left := 0.0
	var arc_pts: Array = []
	var alive := true
	var team := 0
	var bag_used := 0
	var bag_cap := 20

class StubGame:
	extends Node
	var player = null
	var me = null
	var loot := {}
	var over := false
	var HALF := 700.0
	var house_spots: Array = []
	var fighters: Array = []
	func height_at(_x: float, _z: float) -> float:
		return 0.0
	func loot_in_reach(_p: Vector3):
		return null
	func vehicle_in_reach(_p: Vector3):
		return null

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var g = StubGame.new()
	root.add_child(g)
	var pl = StubPlayer.new()
	g.add_child(pl)
	g.player = pl
	var hud = load("res://scripts/hud.gd").new()
	hud.game = g
	root.add_child(hud)
	await process_frame
	await process_frame
	hud.touch = true
	hud.queue_redraw()
	await process_frame
	await create_timer(0.4).timeout
	hud.hud_audit()
	var vp: Vector2 = root.get_visible_rect().size
	var img: Image = root.get_texture().get_image()
	img.save_png("/workspace/shots/hud_%dx%d.png" % [int(vp.x), int(vp.y)])
	print("HUD_SHOT view=", vp, " saved=/workspace/shots/hud_%dx%d.png" % [int(vp.x), int(vp.y)])
	quit(0)
