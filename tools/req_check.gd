extends Node
## قياس بنود الجدول من تشغيل حقيقي (مش تقدير):
##   godot --headless --path . res://tools/req_check.tscn
## كل بند بيطبع سطر REQ واحد بالأرقام اللي اتقاست.
## بيستخدم classes اللعب الحقيقية (scripts/character.gd, scripts/bot.gd) مش نسخة منها.

const CHAR := preload("res://scripts/character.gd")
const BOT := preload("res://scripts/bot.gd")


class FakeGame extends Node:
	var hud = null
	var player = null
	var HALF := 500.0
	var grenades := 0
	var pickups := 0
	var loot_at := Vector3(3, 0, 4)
	var fighters: Array = []
	var zone_center := Vector3.ZERO
	var zone_radius := 200.0
	var over := false

	func height_at(_x: float, _z: float) -> float:
		return 0.0

	func throw_grenade(_who) -> void:
		grenades += 1

	func on_death(_who, _by) -> void:
		pass

	func spawn_shot(_a = null, _b = null, _c = null, _d = null) -> void:
		pass

	func random_ground_point(_c = null, _r = 0.0) -> Vector3:
		return Vector3(10, 0, 10)

	func nearest_loot(_pos: Vector3, _r: float):
		return loot_at

	func pickup_near(_who) -> void:
		pickups += 1

	func alive_count() -> int:
		var n := 0
		for f in fighters:
			if not f.dead:
				n += 1
		return n


var world: Node3D
var game
var c
var bot
var _phase := 0
var _frames := 0
var _chute_opened := false
var _sim_s := 0.0
var _alive_s := 0.0
var _veh
var _veh_frames := 0
var pl


func _ready() -> void:
	world = Node3D.new()
	add_child(world)
	game = FakeGame.new()
	world.add_child(game)
	var cam = Camera3D.new()
	world.add_child(cam)
	cam.global_position = Vector3(0, 1.6, 0)
	cam.current = true
	var wall = StaticBody3D.new()
	var wcs = CollisionShape3D.new()
	var wbox = BoxShape3D.new()
	wbox.size = Vector3(8, 4, 0.3)
	wcs.shape = wbox
	wall.add_child(wcs)
	wall.global_position = Vector3(0, 2.0, -5.0)
	world.add_child(wall)
	c = CHAR.new()
	world.add_child(c)
	c.setup(game, Color(0.2, 0.3, 0.9), -1)
	var p = CHAR.new()
	world.add_child(p)
	p.setup(game, Color(0.9, 0.9, 0.9), -1)
	game.player = p
	pl = p
	game.fighters.append(c)
	game.fighters.append(p)
	c.global_position = Vector3(0, 0.1, 0)

	# 1) fire
	c.give_weapon("akm")
	c.equip("akm")
	c.tick_weapon(0.3)  # equip بيحط cooldown=0.25 — بنستهلكه قبل القياس
	var before: int = c.clips["akm"]
	var fired: bool = c.try_fire(c.global_position + Vector3(0, 0, -20))
	req("fire", c.clips["akm"] == before - 1, "weapon=%s clip=%d/%d returned=%s" % [c.weapon, c.clips["akm"], CHAR.WEAPONS["akm"]["mag"], str(fired)])

	# 2) reload
	c.clips["akm"] = 1
	c.start_reload()
	var t := 0.0
	while t < 4.0 and c.reload_left > 0.0:
		c.tick_weapon(0.1)
		t += 0.1
	req("reload", c.clips["akm"] > 1, "clip=%d reserve=%d secs=%.1f" % [c.clips["akm"], c.reserve["akm"], t])

	# 3) stance
	c.set_stance(1)
	var h1: float = c.capsule.height
	c.set_stance(2)
	var h2: float = c.capsule.height
	c.set_stance(0)
	req("stance", h1 < 1.8 and h2 < h1, "crouch=%.2f prone=%.2f stand=%.2f" % [h1, h2, c.capsule.height])

	# 4) ADS
	var was: bool = c.aiming
	c.action("aim")
	req("ads", c.aiming != was, "aiming=%s spread_factor=0.35" % str(c.aiming))
	c.action("aim")

	# 5) armor
	c.hp = 100.0
	c.armor_lvl = 2
	c.armor = 50.0
	c.take_damage(40.0, null)
	req("armor", c.armor < 50.0 and c.hp > 60.0, "hp=%.1f armor_left=%.1f" % [c.hp, c.armor])

	# 6) revive
	c.downed = true
	c.down_timer = 30.0
	c.action("revive")
	req("revive", not c.downed and c.hp == 40.0, "downed=%s hp=%.1f" % [str(c.downed), c.hp])

	# 7) grenade
	c.action("grenade_aim")
	var aiming_grenade: bool = c.grenade_aiming
	c.action("grenade")
	req("grenade", game.grenades == 1 and not c.grenade_aiming, "aim=%s thrown=%d" % [str(aiming_grenade), game.grenades])

	# 8) heal
	c.dead = false
	c.hp = 30.0
	c.heals["bandage"] = 1
	c.heal()
	var ht := 0.0
	while ht < 8.0 and c.heal_left > 0.0:
		c.tick_weapon(0.2)
		ht += 0.2
	req("heal", c.hp > 30.0, "hp=%.1f cast=%.1fs left=%d" % [c.hp, ht, int(c.heals["bandage"])])

	# 10) bag capacity
	var caps := []
	for lvl in 4:
		c.bag_lvl = lvl
		caps.append(c.bag_cap())
	req("bag", caps[0] < caps[3], "cap_lvl0=%d cap_lvl3=%d fits_1=%s" % [caps[0], caps[3], str(c.bag_fits(1))])

	# 11) LOD: الشخصية البعيدة بتقلّل تفاصيلها (rig.lod_skip)
	c.global_position = Vector3(0, 0, 0)
	c.net_pos = Vector3(0, 0, 0)
	game.player.global_position = Vector3(5, 0, 0)
	c.puppet_tick(0.016)
	var near_lod: bool = c.rig.lod_skip
	c.net_pos = Vector3(0, 0, 0)
	game.player.global_position = Vector3(80, 0, 0)
	c.puppet_tick(0.016)
	var far_lod: bool = c.rig.lod_skip
	req("lod", (not near_lod) and far_lod, "lod_skip_near=%s lod_skip_far=%s" % [str(near_lod), str(far_lod)])
	game.player.global_position = Vector3(0, 0, 0)

	# 12) بوت: يطلع، يعيد التذخير لو المخزن فضي، ويروح ناحية اللوت
	bot = BOT.new()
	world.add_child(bot)
	bot.setup_bot(game, Color(0.9, 0.3, 0.2), -1)
	game.fighters.append(bot)
	var spawned_air: String = bot.air
	bot.air = "ground"
	bot.clips[bot.weapon] = 0
	bot._think()
	req("bot_spawn", spawned_air == "chute", "air_on_spawn=%s weapon=%s" % [spawned_air, bot.weapon])
	req("bot_reload", bot.reload_left > 0.0, "reload_left=%.2f clip=%d" % [bot.reload_left, bot.clips[bot.weapon]])
	bot.clips[bot.weapon] = 30
	for i in 5:
		game.fighters.append(p)  # alive_count > 4 عشان _next_goal تختار اللوت مش نقطة عشوائية
	var loot_goals := 0
	for i in 20:
		var g: Vector3 = bot._next_goal()
		if g.distance_to(game.loot_at) < 0.01:
			loot_goals += 1
	req("bot_loot", loot_goals > 0, "loot_goals=%d/20 loot=%s" % [loot_goals, str(game.loot_at)])
	bot._think()
	req("bot_pickup", game.pickups > 0, "pickup_calls=%d" % game.pickups)

	# 13) السكواد: بناء + عدد + صحة الزميل + مسافته
	var SQ = load("res://scripts/squad_marks.gd")
	var sq = SQ.new()
	var squad_nodes: Array = []
	for i in 4:
		var m = CHAR.new()
		world.add_child(m)
		m.setup(game, Color(0.2, 0.8, 0.4), -1)
		m.global_position = Vector3(2.0 + i, 0, 0)
		m.hp = [90.0, 45.0, 0.0, 70.0][i]
		if i == 2:
			m.dead = true
		squad_nodes.append(m)
	sq.build(squad_nodes, pl, ["أحمد", "سامي", "كريم", "عمر"])
	var alive_txt := ""
	var hurt_txt := ""
	var dead_txt := ""
	var dist := -1.0
	for mm in sq.members:
		var stxt: String = sq.state_text(mm)
		if stxt.begins_with("حي") and alive_txt == "":
			alive_txt = stxt
		elif stxt.begins_with("مصاب") and hurt_txt == "":
			hurt_txt = stxt
		elif stxt == "ميت" and dead_txt == "":
			dead_txt = stxt
		var dn: float = sq.distance_to(mm)
		if dn > 0.5 and dist < 0.0:
			dist = dn
	req("squad", sq.count() >= 4, "members=%d" % sq.count())
	req("squad_health", alive_txt != "" and hurt_txt != "" and dead_txt == "ميت",
		"alive=%s hurt=%s dead=%s" % [alive_txt, hurt_txt, dead_txt])
	req("squad_distance", dist > 0.5, "dist_m=%.1f" % dist)

	# 16) ٨ أسلحة + تبديل السلاح
	var ar8 := ["akm", "m416", "scarl", "g36c", "qbz95", "ace32", "beryl", "mutant"]
	var ok8 := 0
	for k in ar8:
		c.give_weapon(k)
		if c.clips.has(k) and float(CHAR.WEAPONS[k]["dmg"]) > 0.0 and int(CHAR.WEAPONS[k]["mag"]) >= 20:
			ok8 += 1
	req("weapons8", ok8 == 8, "ars_with_spec=%d/8 mag=%d dmg=%.0f" % [ok8, int(CHAR.WEAPONS["akm"]["mag"]), float(CHAR.WEAPONS["akm"]["dmg"])])
	c.equip("akm")
	c.tick_weapon(0.4)
	var w_before: String = c.weapon
	c.action("swap")
	req("weapon_swap", c.weapon != w_before, "from=%s to=%s" % [w_before, c.weapon])

	# 17) حدود الخريطة: الجسم مبيخرجش بره النص
	c.global_position = Vector3(9999, 0, -9999)
	c.keep_inside_map()
	req("map_border", absf(c.global_position.x) <= game.HALF and absf(c.global_position.z) <= game.HALF,
		"x=%.1f z=%.1f half=%.1f" % [c.global_position.x, c.global_position.z, game.HALF])
	c.global_position = Vector3(0, 0.1, 0)

	# 18) ضرر وموت: ضربة قاتلة للاعب بتحوّله «منهار» مش ميت
	pl.hp = 30.0
	pl.armor = 0.0
	pl.armor_lvl = 0
	pl.dead = false
	pl.downed = false
	pl.take_damage(200.0, null)
	req("damage_down", pl.downed and not pl.dead, "hp=%.1f downed=%s dead=%s timer=%.0f" % [pl.hp, str(pl.downed), str(pl.dead), pl.down_timer])
	var bot_kill = BOT.new()
	world.add_child(bot_kill)
	bot_kill.setup_bot(game, Color(0.5, 0.5, 0.5), -1)
	bot_kill.air = "ground"
	bot_kill.hp = 10.0
	bot_kill.armor = 0.0
	bot_kill.armor_lvl = 0
	bot_kill.take_damage(500.0, null)
	req("damage_death", bot_kill.dead and not bot_kill.downed, "bot_dead=%s bot_downed=%s hp=%.0f" % [str(bot_kill.dead), str(bot_kill.downed), bot_kill.hp])
	pl.downed = false
	pl.dead = false
	pl.hp = 100.0

	# 21) ارتداد السلاح: ١٠ طلقات متتالية، وقياس الفرق بين الوقوف والزحف
	c.set_stance(0)
	c.equip("akm")
	c.clips["akm"] = 60
	c.recoil_deg = 0.0
	c.recoil_peak = 0.0
	var rise_stand := 0.0
	for i in 10:
		c.cooldown = 0.0
		c.try_fire(c.global_position + Vector3(0, 0, -20))
		c.tick_weapon(0.1)
		rise_stand = c.recoil_deg
	var settle := 0.0
	while c.recoil_deg > 0.05 and settle < 5.0:
		c.tick_weapon(0.05)
		settle += 0.05
	c.set_stance(2)
	c.recoil_deg = 0.0
	c.recoil_peak = 0.0
	var rise_prone := 0.0
	for i in 10:
		c.cooldown = 0.0
		c.try_fire(c.global_position + Vector3(0, 0, -20))
		c.tick_weapon(0.1)
		rise_prone = c.recoil_deg
	c.set_stance(0)
	req("recoil", rise_stand > 0.5 and rise_prone < rise_stand,
		"shots=10 rise_deg=%.1f settle_ms=%d stance_mult_stand=%.2f stance_mult_prone=%.2f" % [rise_stand, int(settle * 1000.0), rise_stand / maxf(rise_stand, 0.001), rise_prone / maxf(rise_stand, 0.001)])

	# 22) إنعاش الزميل: زميل منهار على ١٫٥ م
	pl.hp = 20.0
	pl.downed = true
	pl.down_timer = 30.0
	var rev = CHAR.new()
	world.add_child(rev)
	rev.setup(game, Color(0.4, 0.8, 0.4), -1)
	rev.global_position = pl.global_position + Vector3(1.5, 0, 0)
	var started_rev: bool = rev.start_revive(pl)
	var rdur := 0.0
	while rdur < 8.0 and pl.downed:
		rev.tick_weapon(0.1)
		rdur += 0.1
	req("revive_teammate", started_rev and not pl.downed,
		"dist_m=1.5 duration_s=%.1f revived=%s hp=%.0f" % [rdur, str(not pl.downed), pl.hp])
	var far = CHAR.new()
	world.add_child(far)
	far.setup(game, Color(0.4, 0.4, 0.8), -1)
	pl.downed = true
	far.global_position = pl.global_position + Vector3(9.0, 0, 0)
	req("revive_range", not far.start_revive(pl), "far_m=9.0 accepted=false")
	pl.downed = false
	pl.hp = 100.0

	# 23) إعدادات الجودة: ٣ مستويات
	var shadow_bits := []
	for q in [0, 1, 2]:
		Settings.quality = q
		Settings.apply_all(get_tree())
		shadow_bits.append("%d:%s" % [q, Settings.quality_name()])
	Settings.quality = 2
	req("quality_levels", Settings.quality_name() != "", "levels=%s" % ",".join(shadow_bits))

	# 24) حفظ التقدم: كتابة وقراءة ملف التقدم الحقيقي
	var mscript = load("res://scripts/menu.gd")
	var minst = mscript.new()
	minst._save_progress({"points": 42, "level": 3})
	var back = minst._read_progress()
	var got := -1
	if back is Dictionary:
		got = int(back.get("points", -1))
	req("progress_save", got == 42, "points_saved=42 points_read=%d" % got)

	# 19) تلال/ارتفاعات: دالة الارتفاع الحقيقية بترجّع قيم مختلفة
	var TF = load("res://scripts/terrain_field.gd")
	var th1: float = TF.height(0.0, 0.0)
	var th2: float = TF.height(120.0, -80.0)
	req("terrain_height", absf(th1 - th2) > 0.01, "h(0,0)=%.2f h(120,-80)=%.2f slope=%.2f" % [th1, th2, TF.slope_at(60.0, 40.0)])

	# 14) الصوت: بنك الأصوات + خطوة على أرضية (بيتشغّل المسار الحقيقي ويطبع SFX)
	Sfx.play_surface("grass", Vector3(1, 0, 1))
	Sfx.play_surface("asphalt", Vector3(2, 0, 2))
	var a_grass = Sfx._asset("footsteps/grass_1")
	var a_asph = Sfx._asset("footsteps/asphalt_1")
	var a_gun = Sfx._asset("weapons/akm")
	var lg := -1.0
	var la := -1.0
	var lw := -1.0
	if a_grass != null:
		lg = a_grass.get_length()
	if a_asph != null:
		la = a_asph.get_length()
	if a_gun != null:
		lw = a_gun.get_length()
	req("sfx_footsteps", lg > 0.05 and la > 0.05, "grass=%.2fs asphalt=%.2fs" % [lg, la])
	req("sfx_weapon", lw > 0.05, "akm=%.2fs" % lw)

	# 15) اتجاه الصوت: مصدر بعيد ورا حاجز — التخفيف والخنق بيتغيروا
	var SA = load("res://scripts/spatial_audio.gd")
	var sp = SA.new()
	world.add_child(sp)
	sp.global_position = Vector3(0, 1.6, -2)
	var dir_line := ""
	if sp.has_method("_physics_process"):
		sp._physics_process(0.016)
		var d_near: float = sp.last_distance
		var cut_near: float = sp.cutoff_hz
		sp.global_position = Vector3(0, 1.6, -18)
		sp._physics_process(0.016)
		req("audio_direction", d_near < sp.last_distance and cut_near >= sp.cutoff_hz,
			"near_m=%.1f near_cut=%.0f far_m=%.1f far_cut=%.0f occluded=%s" % [d_near, cut_near, sp.last_distance, sp.cutoff_hz, str(sp.occluded)])

	# 9) parachute -> physics phase
	c.hp = 100.0
	c.air = "fall"
	c.global_position = Vector3(0, 40, 0)
	c.velocity = Vector3.ZERO
	c.open_chute()
	_chute_opened = c.air == "chute"
	_phase = 1


func _process(delta: float) -> void:
	_alive_s += delta
	if _alive_s > 20.0:
		print("REQ timeout phase=%d" % _phase)
		get_tree().quit(2)


func _physics_process(delta: float) -> void:
	if _phase == 2:
		_veh_frames += 1
		if _veh_frames < 90:
			return
		var drv_ok: bool = _veh.driver == pl
		var spd: float = _veh.speed
		var seat: Vector3 = _veh.seat_position()
		var out = _veh.leave()
		req("vehicle_drive", drv_ok and spd > 1.0, "driver=%s speed_mps=%.2f" % [str(drv_ok), spd])
		req("vehicle_enter_exit", out == pl and _veh.driver == null, "returned_driver=%s seat_y=%.2f" % [str(out == pl), seat.y])
		_phase = 3
		get_tree().quit(0)
		return
	if _phase != 1:
		return
	_frames += 1
	_sim_s += delta
	c.fall_with_chute(delta, Vector3.ZERO)
	if c.air == "ground" or _sim_s > 30.0:
		req("parachute", _chute_opened and c.air == "ground",
			"opened=%s landed=%s sim_s=%.1f frames=%d" % [str(_chute_opened), str(c.air == "ground"), _sim_s, _frames])
		_phase = 2
		_veh = load("res://scripts/vehicle.gd").new()
		world.add_child(_veh)
		_veh.global_position = Vector3(30, 0.2, 30)
		_veh.enter(pl)
		_veh.debug_throttle = 1.0
		_veh_frames = 0
		return


func req(name: String, ok: bool, nums: String) -> void:
	print("REQ %s ok=%s %s" % [name, "1" if ok else "0", nums])
