extends Node
# الشبكة: السيرفر هو الحكم في الدم واللوت والدايرة والبوتات

var PORT: int = 24545  # من data/zone_modes.json (net.enet_port)
const MAX_PLAYERS = 30
# ٢٩-١٢ (main): الـfallback كان ١٠٠ — رقم من عالم تاني. لو الداتا ما اتقرتش اللعبة
# كانت بتفتح ١٠٠ لاعب. بقى ٣٠ مطابق للشغال، وبيطبع نفسه في أول التشغيل.
var max_players := MAX_PLAYERS
var _cap_printed := false
# 27-12: كل أسماء الأسلحة اللي اللعبة بتستخدمها — find() مايرجعش -1 فيكسر البتات.
const WEAPON_IDS = ["pistol", "ar", "smg", "sniper", "shotgun", "lmg"]
const AIRS = ["ground", "plane", "fall", "chute"]

signal changed
# ٢٩-١٢: الانقطاع والرجوع — النظام كان موجود (reconnect_manager.gd) وصفر نداء.
# ٢٩-١٢: Reconnect مسجّل autoload في project.godot — بنستخدمه هو، مش نسخة تانية.
# ٢٩-١٢: مكافحة الغش — anticheat.gd + data/anticheat_rules.json كانوا صفر مرجع.
const AntiCheat = preload("res://scripts/anticheat.gd")
var _ac = null
var _rm_ip := ""
var _rm_restored := false
var mode = "offline" # offline / host / client / server
var started = false
var game
var roster = []
var match_seed = 0
var status = ""
var tick = 0.0
var countdown = 30.0
# 27-12: العد التنازلي ومعدل الإرسال بالزمن الحقيقي (كانوا بزمن المحاكاة).
var _countdown_until_ms := 0
var _last_send_ms := 0
var last_hit = {}
# 27-12: طبقة net/ (المراحل 0 و1). مفيش أي تحميل ولا تشغيل في وضع الأوفلاين.
var net_layer = null
# ---------- 27-12: الحالة اللي Combat بيقرا منها ----------
# كل جسم على الشبكة: id -> Node3D (لاعب أو بوت). Combat بيستخدمها كأهداف للطلقات.
var bodies := {}
# إدخال اللاعب المحلي (x يمين/شمال، y أمام/خلف). Player بيكتبه كل فريم،
# وCombat بيصفّره لما اللاعب يموت فالميت مايتحركش.
var local_input := Vector2.ZERO
# طابور إدخالات كل لاعب على السيرفر: id -> Array من [tick, Vector2].
var queues := {}
var _bots := {}
var _next_bot_id := 1000


func _load_rules() -> void:
	var f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary and d.has("net") and d["net"].has("enet_port"):
		PORT = int(d["net"]["enet_port"])


func _ready():
	if OS.get_cmdline_user_args().has("--acselftest"):
		_acselftest.call_deferred()
	_load_rules()
	multiplayer.peer_connected.connect(_joined)
	multiplayer.peer_disconnected.connect(_left)
	multiplayer.connected_to_server.connect(_audio_connected)
	multiplayer.connection_failed.connect(func(): _drop("الاتصال فشل"))
	multiplayer.server_disconnected.connect(func(): _drop("السيرفر قفل"))
	if "--server" in OS.get_cmdline_user_args():
		open("server")
	# 23-12 (main ١:٥٠): مدخل عميل صريح للاختبار متعدد الجلسات — من غير حساب ولا NetConfig.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--client="):
			open("client", a.substr(9))
	# 27-12: مدخل طبقة net/ للاختبار المتعدد — وضع online بس.
	if "--online-server" in OS.get_cmdline_user_args():
		open("online", "", "server")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--online-client="):
			open("online", a.substr(16), "client")


const GameClock = preload("res://scripts/game_clock.gd")


func is_authority() -> bool:
	if mode == "online":
		return net_layer != null and net_layer.is_server()
	return mode != "client"



# 27-12 (main): أسماء طبقة المرحلة ١ اللي `combat.gd` بينادي عليها. إضافة، مش حذف.
# الحالتين دول بس بيقروا من موجود؛ bodies/queues/local_input/add_bot مش هتتعمل هنا.
func is_online() -> bool:
	return online()

var render_tick: int:
	get:
		return int(tick)

func online() -> bool:
	return mode != "offline"


func _audio_connected() -> void:
	Sfx.enter_scene("lobby")
	Sfx.flat("notifications/message")
	_say("اتصلت.. مستني البداية")


func _say(text: String):
	status = text
	print(text)
	changed.emit()


func open(as_mode: String, ip: String = "", role: String = ""):
	if as_mode == "online":
		_open_online(role, ip)
		return
	# 22-12: العنوان مش مكتوب في الكود — لو اللاعب مدخلش عنوان، بناخده من الملف اللي على النت
	if as_mode == "client" and ip.strip_edges() == "":
		ip = NetConfig.server_url()
		if ip.strip_edges() == "":
			_say("العنوان لسه بيجي من النت — جرّب تاني بعد شوية")
			return
	leave()
	var peer = ENetMultiplayerPeer.new()
	var err
	if as_mode == "client":
		err = peer.create_client(ip.strip_edges(), PORT)
	else:
		err = peer.create_server(PORT, max_players if as_mode == "server" else max_players - 1)
	if err != OK:
		Sfx.flat("notifications/error")
		_say("مش قادر أفتح الاتصال (%d)" % err)
		return
	multiplayer.multiplayer_peer = peer
	mode = as_mode
	if mode == "client":
		_arm_reconnect(ip.strip_edges())
	if mode == "server" or mode == "host":
		_arm_anticheat()
	roster = [1] if mode == "host" else []
	countdown = 30.0
	_countdown_until_ms = GameClock.until(30.0)
	_say("بيتصل..." if mode == "client" else "السيرفر شغال على بورت %d" % PORT)


# 27-12: طبقة net/ — مشروع المرحلة 0 كطبقة لوحده. مفيش لمس للـmultiplayer هنا:
# الطبقة هي اللي بتملك الاتصال في وضع online، و Net.leave() بيقفلها.
func _open_online(role: String, ip: String) -> void:
	leave()
	if role == "client" and ip.strip_edges() == "":
		ip = NetConfig.server_url()
		if ip.strip_edges() == "":
			_say("العنوان لسه بيجي من النت — جرّب تاني بعد شوية")
			return
	var script: GDScript = load("res://net/net_layer.gd")
	if script == null:
		_say("طبقة net/ مش موجودة")
		return
	net_layer = script.new()
	net_layer.name = "NetLayer"
	add_child(net_layer)
	mode = "online"
	net_layer.start(role, ip)
	_say("طبقة net/ شغالة — %s" % role)


func leave():
	if net_layer != null:
		net_layer.stop()
		net_layer.queue_free()
		net_layer = null
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = "offline"
	started = false
	game = null
	roster = []
	last_hit = {}
	bodies = {}
	queues = {}
	_bots = {}
	local_input = Vector2.ZERO
	countdown = 30.0
	_countdown_until_ms = 0
	_last_send_ms = 0


# ---------- ٢٩-١٢: وصلة الانقطاع والرجوع ----------
func _now_ms() -> int:
	return Time.get_ticks_msec()


func _arm_reconnect(ip: String) -> void:
	Reconnect.load_data()
	_rm_ip = ip
	_rm_restored = false
	Reconnect.begin_connect(_now_ms())
	if not multiplayer.connected_to_server.is_connected(_on_net_connected):
		multiplayer.connected_to_server.connect(_on_net_connected)
		multiplayer.connection_failed.connect(_on_net_failed)
		multiplayer.server_disconnected.connect(_on_net_dropped)
	print("RECONNECT wired=1 attempts=", Reconnect.attempts, " restored=", _rm_restored)


func _on_net_connected() -> void:
	var was: int = Reconnect.attempts
	Reconnect.on_connected(_now_ms())
	if was > 0:
		_rm_restored = true
	print("RECONNECT wired=1 attempts=", was, " restored=", _rm_restored)


func _on_net_failed() -> void:
	Reconnect.on_disconnect(_now_ms(), "failed")
	print("RECONNECT lost reason=failed attempts=", Reconnect.attempts)


func _on_net_dropped() -> void:
	Reconnect.on_disconnect(_now_ms(), "server_disconnected")
	print("RECONNECT lost reason=server_disconnected attempts=", Reconnect.attempts)


func _reconnect_tick() -> void:
	if _rm_ip == "":
		return
	var now := _now_ms()
	Reconnect.tick(now)
	if Reconnect.due_retry(now):
		var peer := ENetMultiplayerPeer.new()
		var err: int = peer.create_client(_rm_ip, PORT)
		if err == OK:
			multiplayer.multiplayer_peer = peer
		print("RECONNECT retry attempt=", Reconnect.attempts, " err=", err)


# ---------- ٢٩-١٢: مكافحة الغش على السيرفر ----------
func _arm_anticheat() -> void:
	if _ac == null:
		_ac = AntiCheat.new()
		_ac.name = "AntiCheat"
		add_child(_ac)
		_ac.load_data()
	var n: int = 0
	if _ac.data.get("weapons") is Dictionary:
		n = (_ac.data["weapons"] as Dictionary).size()
	print("ANTICHEAT rules=", n, " active=1 rejects=", _ac.rejects)


# ---------- ٢٩-١٢: اختبار سلبي حقيقي لمكافحة الغش ----------
# الفحص اللي مابيفشلش في اختبار سلبي هو فحص مش موجود.
func _acselftest() -> void:
	await get_tree().process_frame
	if _ac == null:
		print("ACSELFTEST FAIL reason=not_armed — الفحص مش موصول، فمفيش حكم يتقاس")
		return
	# ١) ٤٠ متر في تيك واحد — لازم يترفض.
	var dt: float = 1.0 / maxf(1.0, float(_ac.data.get("server_tick_hz", 30)))
	var move_ok: bool = not _ac.check_move("selftest", Vector3.ZERO, Vector3(40.0, 0.0, 0.0), dt)
	print("ANTICHEAT reject=move id=selftest" if move_ok else "ACSELFTEST move=accepted — الفحص مرّق حركة ٤٠ متر")
	# ٢) طلقتين في نفس الميلي — التانية لازم تترفض.
	var now := Time.get_ticks_msec()
	_ac.check_fire("selftest", "rifle", now)
	var fire_ok: bool = not _ac.check_fire("selftest", "rifle", now)
	print("ANTICHEAT reject=fire id=selftest weapon=rifle" if fire_ok else "ACSELFTEST fire=accepted — الفحص مرّق طلقتين في نفس الميلي")
	var verdict := "PASS" if (move_ok and fire_ok) else "FAIL"
	print("ACSELFTEST move=", ("rejected" if move_ok else "accepted"), " fire=", ("rejected" if fire_ok else "accepted"), " verdict=", verdict)


func _drop(why: String):
	leave()
	_say(why)
	get_tree().reload_current_scene()


func _joined(id: int):
	if multiplayer.is_server() and not started:
		roster.append(id)
		_say("اللاعبين: %d / %d" % [roster.size(), MAX_PLAYERS])


func _left(id: int):
	if not multiplayer.is_server():
		return
	if not started:
		roster.erase(id)
		_say("اللاعبين: %d / %d" % [roster.size(), MAX_PLAYERS])
	elif game and id in roster:
		game.fighters[roster.find(id)].take_damage(9999.0, null, true)


# 27-12: تسجيل بوت في حالة الشبكة — بيرجع id حقيقي والبوت بيدخل bodies فورًا.
func add_bot(body: CharacterBody3D) -> int:
	_next_bot_id += 1
	var id := _next_bot_id
	bodies[id] = body
	_bots[id] = body
	queues[id] = []
	return id


# 27-12: bodies بتتبني من الواقع كل فريم — roster[i] -> game.fighters[i] + البوتات.
func _sync_bodies() -> void:
	var live := {}
	if game != null:
		for i in game.fighters.size():
			if i < roster.size() and int(roster[i]) > 0:
				live[int(roster[i])] = game.fighters[i]
	for id: int in _bots:
		if is_instance_valid(_bots[id]):
			live[id] = _bots[id]
	bodies = live


func start_match():
	# 27-12: في وضع online المباراة بتبدأ محليًا (طبقة net/ هي اللي بتحمل اللاعبين).
	if mode == "online":
		begin(randi(), [multiplayer.get_unique_id()])
		return
	if not multiplayer.is_server() or started:
		# 27-12: الرفض كان صامت — القائمة بتفيد لأسود وتقفل، والمستخدم مش عارف ليه.
		print("MATCH_START rejected is_server=", multiplayer.is_server(), " started=", started, " mode=", mode)
		return
	var new_seed = randi()
	if online():
		multiplayer.multiplayer_peer.refuse_new_connections = true
		begin.rpc(new_seed, roster)
	begin(new_seed, roster)


@rpc("authority", "reliable")
func begin(new_seed: int, ids: Array):
	match_seed = new_seed
	roster = ids
	started = true
	get_tree().reload_current_scene()


func _physics_process(delta):
	_reconnect_tick()
	_sync_bodies()
	if mode == "server" and not started and roster.size() >= 2:
		countdown = GameClock.remaining_s(_countdown_until_ms)
		if countdown <= 0.0 or roster.size() >= max_players:
			start_match()
	if not online() or not started or game == null:
		return
	# 27-12: ٦٠ تحديث/ثانية بالزمن الحقيقي (كان بزمن المحاكاة فبينزل مع بطء الجهاز).
	var _now_ms := GameClock.now_ms()
	if _now_ms - _last_send_ms < 16:
		return
	_last_send_ms = _now_ms
	tick += delta
	if mode == "client":
		var p = game.player
		if p and not p.dead:
			var q = p.global_position
			state.rpc_id(1, PackedFloat32Array([q.x, q.y, q.z, p.yaw, p.pitch, _flags(p), local_input.x, local_input.y]))
		return
	# 27-12: السيرفر بيسجّل إدخال اللاعب المحلي في الطابور زي أي لاعب تاني.
	var me := multiplayer.get_unique_id()
	if not queues.has(me):
		queues[me] = []
	queues[me].append([tick, local_input])
	if queues[me].size() > 32:
		queues[me].pop_front()
	var data = PackedFloat32Array()
	for f in game.fighters:
		var q = f.global_position
		data.append_array([q.x, q.y, q.z, f.yaw, f.pitch, _flags(f), f.hp, f.armor, f.kills])
	var z = [game.zone_center, game.zone_radius, game.next_center, game.zone_stage, game.zone_timer, game.shrinking]
	snapshot.rpc(data, z)


func _flags(f) -> int:
	return f.stance + maxi(0, AIRS.find(f.air)) * 4 + maxi(0, WEAPON_IDS.find(f.weapon)) * 16


func _apply_flags(f, flags: int):
	f.set_puppet_stance(clampi(flags % 4, 0, 2))
	f.air = AIRS[(flags / 4) % 4]
	var w = WEAPON_IDS[(flags / 16) % WEAPON_IDS.size()]
	if f.weapon != w:
		f.weapon = w
		f.rig.set_long_gun(f.WEAPONS[w]["len"])


func _sender():
	var i = roster.find(multiplayer.get_remote_sender_id())
	if game == null or i < 0 or game.fighters[i].dead:
		return null
	return game.fighters[i]


@rpc("any_peer", "unreliable_ordered")
func state(d: PackedFloat32Array):
	var f = _sender()
	if f == null or (d.size() != 6 and d.size() != 8):
		return
	if d.size() == 8:
		var sid := multiplayer.get_remote_sender_id()
		if not queues.has(sid):
			queues[sid] = []
		queues[sid].append([tick, Vector2(d[6], d[7])])
		if queues[sid].size() > 32:
			queues[sid].pop_front()
	# ٢٩-١٢: فحص السرعة على مسار الحركة قبل تطبيق الموضع (السيرفر هو الحكم).
	if _ac != null:
		var _to := Vector3(d[0], d[1], d[2])
		var _dt: float = 1.0 / maxf(1.0, float(_ac.data.get("server_tick_hz", 30)))
		if not _ac.check_move(str(multiplayer.get_remote_sender_id()), f.net_pos, _to, _dt):
			print("ANTICHEAT reject=move id=", multiplayer.get_remote_sender_id(), " rejects=", _ac.rejects)
			return
	f.net_pos = Vector3(d[0], d[1], d[2])
	f.yaw = d[3]
	f.pitch = d[4]
	_apply_flags(f, int(d[5]))


@rpc("authority", "unreliable_ordered")
func snapshot(d: PackedFloat32Array, z: Array):
	if game == null or d.size() != game.fighters.size() * 9:
		return
	for i in game.fighters.size():
		var f = game.fighters[i]
		var o = i * 9
		if f == game.player:
			if d[o + 6] < f.hp:
				Sfx.hurt(f.hp - d[o + 6] >= 20.0)
				f.on_hurt(null)
		else:
			f.net_pos = Vector3(d[o], d[o + 1], d[o + 2])
			f.yaw = d[o + 3]
			f.pitch = d[o + 4]
			_apply_flags(f, int(d[o + 5]))
		f.hp = d[o + 6]
		f.armor = d[o + 7]
		f.kills = int(d[o + 8])
	game.sync_zone(z)


@rpc("any_peer", "reliable")
func hit(victim: int, head: bool):
	var f = _sender()
	if f == null or victim < 0 or victim >= game.fighters.size():
		return
	var v = game.fighters[victim]
	var spec = f.WEAPONS[f.weapon]
	var now = Time.get_ticks_msec()
	if v == f or v.dead or now - last_hit.get(f, 0) < spec["rate"] * 700.0:
		return
	# لازم يكون فيه خط رؤية (مفيش ضرب من ورا حيطة)
	var ray = PhysicsRayQueryParameters3D.create(f.eye_position(), v.eye_position(), 1)
	if f.get_world_3d().direct_space_state.intersect_ray(ray):
		return
	last_hit[f] = now
	var dist = f.eye_position().distance_to(v.eye_position())
	v.take_damage(f.damage_at(f.weapon, dist) * (2.0 if head else 1.0), f, false, head)


@rpc("any_peer", "reliable")
func ask_pickup(id: int):
	var f = _sender()
	if f:
		game.server_pickup(id, f)


@rpc("any_peer", "reliable")
func ask_heal():
	var f = _sender()
	if f:
		f.heal()


@rpc("any_peer", "unreliable")
func shot(from: Vector3, to: Vector3):
	var f = _sender()
	if f:
		if mode != "server":
			Sfx.weapon_fire(f.weapon, from, false)
		game.spawn_shot(from, to)
		fx.rpc(from, to, roster.find(multiplayer.get_remote_sender_id()))


@rpc("authority", "unreliable")
func fx(from: Vector3, to: Vector3, who: int):
	if game and who >= 0 and who < game.fighters.size() and game.fighters[who] != game.player:
		Sfx.weapon_fire(game.fighters[who].weapon, from, false)
		game.spawn_shot(from, to)


@rpc("authority", "reliable")
func took(id: int, who: int):
	if game:
		game.apply_pickup(id, game.fighters[who])


@rpc("authority", "reliable")
func dropped(kind: String, at: Vector3):
	if game:
		game._add_loot(kind, at)


@rpc("authority", "reliable")
func crate(at: Vector3):
	if game:
		game.spawn_crate(at)


@rpc("authority", "reliable")
func died(victim: int, attacker: int):
	if game == null:
		return
	var v = game.fighters[victim]
	v.dead = true
	v.hp = 0.0
	v.collision_layer = 0
	v.chute_mesh.visible = false
	game.on_death(v, game.fighters[attacker] if attacker >= 0 else null)


func reset_server():
	_drop("")
	open("server")
