extends SceneTree
# معاينة تخطيط أزرار الـHUD من نفس أرقام hud.gd (مش كادر اللعبة)

class StubPlayer:
	extends Node
	var clips := {"ar": 12, "akm": 30, "pistol": 15, "smg": 30, "sniper": 5}
	var WEAPONS := {"ar": {"mag": 30, "reload": 2.2}, "akm": {"mag": 30, "reload": 2.2}, "pistol": {"mag": 15, "reload": 1.8}, "smg": {"mag": 30, "reload": 2.0}, "sniper": {"mag": 5, "reload": 3.0}}
	var weapon := "ar"
	var medkits := 2
	var downed := false
	var dead := false
	var air := "ground"
	var global_position := Vector3.ZERO
	var hp := 72.0
	var reserve := {"ar": 90}
	var nade_aim := false
	var want_sprint := false
	var want_fire := false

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

class Preview:
	extends Control
	var hud = null
	func _draw() -> void:
		var p = hud.game.player
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.07, 0.09))
		var mm: Rect2 = hud._map_rect()
		draw_rect(mm, Color(0.10, 0.16, 0.22, 0.9), true)
		draw_rect(mm, Color(0.5, 0.7, 0.9, 0.8), false, 2.0)
		var am: Rect2 = hud._ammo_rect()
		draw_rect(am, Color(0.07, 0.08, 0.10, 0.95), true)
		var af := ThemeDB.fallback_font
		draw_string(af, am.position + Vector2(am.size.x - 150.0, am.size.y * 0.5 + 14.0), "12", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1))
		var hp := Rect2(am.position.x + 22.0, hud._hp_bar_y(), size.x * 0.38, 18.0)
		draw_rect(hp, Color(0.05, 0.06, 0.07, 0.9), true)
		draw_rect(Rect2(hp.position, Vector2(hp.size.x * 0.72, hp.size.y)), Color(0.95, 0.18, 0.15), true)
		draw_string(af, hp.position + Vector2(hp.size.x + 10.0, hp.size.y - 4.0), "72", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1))
		var st: Vector2 = Vector2(size.x * hud.STICK_ANCHOR.x, size.y * hud.STICK_ANCHOR.y)
		draw_arc(st, 80.0, 0, TAU, 40, Color(0.8, 0.85, 1.0, 0.45), 3.0)
		draw_circle(st, 26.0, Color(0.8, 0.85, 1.0, 0.35))
		# عجلة الأسلحة — نفس هندسة hud._draw_wheel بالأصل الجاهز
		if hud.wheel_open and p != null:
			var owned: Array = p.clips.keys()
			var row_h := 56.0; var w := 300.0
			var wx := size.x - w - 24.0; var wy := 90.0
			var wt = hud._kt("Grey/Default/button_rectangle_depth_flat.png")
			var bg := Rect2(Vector2(wx - 12.0, wy - 12.0), Vector2(w + 24.0, (row_h + 8.0) * owned.size() + 24.0))
			if wt != null:
				draw_texture_rect(wt, bg, false, Color(0.06, 0.07, 0.09, 0.88))
			else:
				draw_rect(bg, Color(0, 0, 0, 0.72))
			for i in owned.size():
				var kind := String(owned[i])
				var rr := Rect2(Vector2(wx, wy + i * (row_h + 8.0)), Vector2(w, row_h))
				var sel: bool = kind == String(p.weapon)
				if wt != null:
					draw_texture_rect(wt, rr, false, Color(0.85, 0.65, 0.2, 0.90) if sel else Color(0.16, 0.19, 0.24, 0.92))
				else:
					draw_rect(rr, Color(0.85, 0.65, 0.2, 0.85) if sel else Color(0.16, 0.19, 0.24, 0.9))
				draw_string(af, rr.position + Vector2(16.0, rr.size.y * 0.5 + 10.0), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1))
		for b in hud.BUTTONS:
			if not hud._btn_live(String(b[0]), p):
				continue
			var c: Vector2 = hud.btn_pos(b)
			var r: float = hud.btn_r(b)
			var prim: bool = hud.PRIMARY_BTNS.has(String(b[0]))
			# نفس منطق hud.gd بالحرف — مع فلاج للمقارنة قبل/بعد
			var bt = hud._kt("Grey/Default/button_round_depth_flat.png")
			var _old := OS.get_cmdline_user_args().has("--oldbg")
			if _old:
				if bt != null:
					draw_texture_rect(bt, Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, Color(0.10, 0.11, 0.12, 0.80))
				else:
					draw_circle(c, r, Color(0, 0, 0, 0.46))
					draw_arc(c, r, 0, TAU, 32, Color(1, 1, 1, 0.78), 3.0)
			else:
				draw_circle(c, r, Color(0.46, 0.50, 0.56, 0.90))
				if bt != null:
					draw_texture_rect(bt, Rect2(c - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, Color(0.10, 0.11, 0.12, 0.35))
				draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.40), 2.0)
			draw_arc(c, r, 0, TAU, 32, Color(1, 1, 1, 0.5), 2.0)
			var lbl := String(b[3])
			var lw: float = hud._text_size(lbl, 24).x
			var lfs: float = clampf(24.0 * (r * 2.0 * 0.86) / maxf(lw, 1.0), 12.0, 24.0)
			var ts: Vector2 = af.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(lfs))
			draw_string(af, c - Vector2(ts.x * 0.5, -ts.y * 0.32), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, int(lfs), Color(1, 1, 1))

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
	hud.touch = true
	hud.visible = false
	await process_frame
	await process_frame
	hud.size = root.get_visible_rect().size
	await process_frame
	hud.hud_audit()
	var pv = Preview.new()
	pv.hud = hud
	pv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(pv)
	await process_frame
	await process_frame
	var vp: Vector2 = root.get_visible_rect().size
	var img: Image = root.get_texture().get_image()
	img.save_png("/workspace/shots/hudlayout_%dx%d.png" % [int(vp.x), int(vp.y)])
	print("HUDLAYOUT view=", vp, " saved=/workspace/shots/hudlayout_%dx%d.png" % [int(vp.x), int(vp.y)])
	hud.wheel_open = true
	hud.more_open = true
	await process_frame
	hud.hud_audit()
	pv.queue_redraw()
	await process_frame
	await create_timer(0.2).timeout
	var img2: Image = root.get_texture().get_image()
	img2.save_png("/workspace/shots/hudlayout_more_%dx%d.png" % [int(vp.x), int(vp.y)])
	print("HUDLAYOUT_MORE view=", vp)
	quit(0)
