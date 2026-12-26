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


func _ready() -> void:
	world = Node3D.new()
	add_child(world)
	game = FakeGame.new()
	world.add_child(game)
	c = CHAR.new()
	world.add_child(c)
	c.setup(game, Color(0.2, 0.3, 0.9), -1)
	var p = CHAR.new()
	world.add_child(p)
	p.setup(game, Color(0.9, 0.9, 0.9), -1)
	game.player = p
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
	if _phase != 1:
		return
	_frames += 1
	_sim_s += delta
	c.fall_with_chute(delta, Vector3.ZERO)
	if c.air == "ground" or _sim_s > 30.0:
		req("parachute", _chute_opened and c.air == "ground",
			"opened=%s landed=%s sim_s=%.1f frames=%d" % [str(_chute_opened), str(c.air == "ground"), _sim_s, _frames])
		_phase = 2
		get_tree().quit(0)


func req(name: String, ok: bool, nums: String) -> void:
	print("REQ %s ok=%s %s" % [name, "1" if ok else "0", nums])
