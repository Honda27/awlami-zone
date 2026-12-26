extends Node

# هارنس قياس HUD فقط — بيعمل نسخة من hud.gd بحالة وهمية، من غير بناء عالم.
class FakeP extends Node3D:
	const WEAPONS = {"rifle": {"title": "AKM", "mag": 30}, "pistol": {"title": "مسدس", "mag": 15}}
	var hp := 87.0
	var armor := 40.0
	var armor_lvl := 1
	var helmet_lvl := 1
	var bag_cap_v := 60
	var bag_used_v := 23
	func bag_cap() -> int: return bag_cap_v
	func bag_used() -> int: return bag_used_v
	var weapon := "rifle"
	var clips := {"rifle": 17, "pistol": 9}
	var reserve := {"rifle": 60, "pistol": 18}
	var dead := false
	var downed := false
	var down_timer := 0.0
	var kills := 3
	var heals := 2
	var heals_n := 2
	func heal_count() -> int: return heals_n
	var heal_left := 0.0
	var medkits := 1
	var air := "ground"
	var aiming := false
	var want_fire := false
	var want_sprint := false
	var reload_left := 0.0
	var move_input := Vector2.ZERO
	var nade_aim := false
	var scope_lvl := 0
	var yaw := 0.0
	var look := Vector3.ZERO
	var action := ""

class FakeGame extends Node:
	var player
	var over := false
	var touch := false
	var hud
	const HALF = 220.0
	const RADII = [220.0, 140.0, 80.0, 40.0]
	var crates := []
	var fighters := []
	var house_spots := []
	var match_time := 420.0
	var next_center := Vector2.ZERO
	var shrinking := false
	var won := false
	var world = null
	var zone_center := Vector2.ZERO
	var zone_radius := 220.0
	var zone_stage := 1
	var zone_timer := 95.0
	var place := 1
	func loot_in_reach(_pos): return null
	func loot_title(): return "AKM"
	func restart() -> void: pass
	func back_to_lobby() -> void: pass
	func alive_count() -> int: return 42
	func get_world_(): return null
	func height_at(_x, _z) -> float: return 0.0

const Hud = preload("res://scripts/hud.gd")

func _ready() -> void:
	var wh := "844x390"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--win="):
			wh = a.substr(6)
	var parts := wh.split("x")
	if parts.size() == 2:
		get_window().size = Vector2i(int(parts[0]), int(parts[1]))
	print("HARNESS win=", get_window().size)
	if OS.get_cmdline_user_args().has("--overflow"):
		pass
	var g := FakeGame.new()
	var p := FakeP.new()
	if OS.get_cmdline_user_args().has("--overflow"):
		p.bag_used_v = 75
		p.bag_cap_v = 60
	g.player = p
	g.add_child(p)
	add_child(g)
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud = Hud.new()
	hud.game = g
	hud.name = "Hud"
	layer.add_child(hud)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	# 25-12: سطر hud.size = window.size اتشال نهائيًا — كان بيخلي Control size = ٦٠٤×١٢٨٠
	# والكانفس الحقيقي ٨٤٤×١٧٨٨، فالقياس يطلع مضغوط ×٠٫٧١٦ وكل هوامش الكادر غلط.
	hud.say("الحقيبة مليانة")
	hud.message_left = 999.0
	g.hud = hud
	for i in 12:
		await get_tree().process_frame
		hud.queue_redraw()
	await RenderingServer.frame_post_draw
	for m in hud._mtxt:
		print("MTXT ", m)
	var img := get_viewport().get_texture().get_image()
	var out := "/workspace/shots/hudharness_%s.png" % wh
	img.save_png(out)
	print("HARNESS_SHOT ", out, " size=", img.get_size(), " canvas=", hud.size)
	get_tree().quit()
