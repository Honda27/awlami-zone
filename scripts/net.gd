extends Node
# الشبكة: السيرفر هو الحكم في الدم واللوت والدايرة والبوتات

var PORT: int = 24545  # من data/zone_modes.json (net.enet_port)
# 31-12 (owner): رقم واحد في مكان واحد — data/zone_modes.json → players_cap.
# مفيش رقم لاعبين مكتوب في الكود. الـfallback ٣٠ هو نفس قيمة الملف وبيطبع تحذير لو اختلف.
const CAP_FALLBACK := 30
const MODES_PATH := "res://data/zone_modes.json"

static func _read_cap() -> int:
	var f := FileAccess.open(MODES_PATH, FileAccess.READ)
	if f == null:
		push_warning("PLAYERS_CAP source=fallback reason=no_file")
		return CAP_FALLBACK
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or not d.has("players_cap"):
		push_warning("PLAYERS_CAP source=fallback reason=no_key")
		return CAP_FALLBACK
	return int(d.get("players_cap", CAP_FALLBACK))

var max_players := _read_cap()
var _cap_printed := false
# 27-12: كل أسماء الأسلحة اللي اللعبة بتستخدمها — find() مايرجعش -1 فيكسر البتات.
const WEAPON_IDS = ["pistol", "ar", "smg", "sniper", "shotgun", "lmg"]
const AIRS = ["ground", "plane", "fall", "chute"]

signal changed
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
			_say("اللعب الجماعي محتاج عنوان أوضة — اكتبه في الحقل، واللعب الفردي شغال")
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
		_say("تعذّر فتح الاتصال (%d)" % err)
		return
	multiplayer.multiplayer_peer = peer
	mode = as_mode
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
			_say("اللعب الجماعي محتاج عنوان أوضة — اكتبه في الحقل، واللعب الفردي شغال")
			return
	var script: GDScript = load("res://net/net_layer.gd")
	if script == null:
		_say("طبقة net/ غير موجودة")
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


func _drop(why: String):
	leave()
	_say(why)
	get_tree().reload_current_scene()


func _joined(id: int):
	if multiplayer.is_server() and not started:
		roster.append(id)
		_say("اللاعبين: %d / %d" % [roster.size(), max_players])


func _left(id: int):
	if not multiplayer.is_server():
		return
	if not started:
		roster.erase(id)
		_say("اللاعبين: %d / %d" % [roster.size(), max_players])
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
	# ٢-١-٢٠٢٧ (main): begin() بتتنادى من جوه إشارة زرار «تأكيد» (char_select → menu → start_match).
	# reload_current_scene جوه الإشارة كانت بتحرر الشجرة والنود لسه جوه الـemit: ٦٠ خطأ
	# "Parameter data.tree is null" في get_tree، وبعدها SIGSEGV في VkThread.
	# التأجيل لفريم: الشجرة تتحرر بعد ما الإشارة والتنظيف يخلصوا.
	print("CHAR_APPLY reload_called seed=", new_seed, " ms=", Time.get_ticks_msec())
	# ٢-١-٢٠٢٧ (main): التأجيل لوحده ما كفاش — الشجرة القديمة عاشت فريم كامل بعد الإشارة،
	# و٦٠ عقدة منها طبعت "data.tree is null" في نفس المللي وبعدها SIGSEGV بـ٤ مللي.
	# بنعدّ العقد بالسكربت (عشان نعرف مين ليه ٦٠ نسخة) وبنوقف المعالجة على الشجرة القديمة
	# كلها قبل التحميل. الـautoloads مستثناة: هي بتعيش بعد التحميل، ولو اتقفلت مش بترجع.
	count_tree_scripts()
	freeze_tree(get_tree().root)
	Engine.set_meta("awlamy_reload_at", Time.get_ticks_msec())
	# ٢-١-٢٠٢٧ (main): فريم كامل بين التجميد والتحميل. اللوج المقاس (vc320) بيقول إن
	# السطور الستين بتحصل في تفكيك المشهد القديم (31.510 بعد reload_called بـ4 مللي)،
	# فالتجميد لازم ياخد فريمه قبل ما الشجرة تتحرر. الـawait على SceneTree نفسه، مش على
	# عقدة متجمّدة، فالكوروتين بيكمل عادي.
	await get_tree().process_frame
	get_tree().reload_current_scene()


## ٢-١-٢٠٢٧ (main): كل عقدة في الشجرة القديمة بتوقف process/physics/input قبل التحميل.
## العقد اللي بتفضل شغالة بعد تحرير الشجرة هي مصدر سطور data.tree is null والـSIGSEGV.
func freeze_tree(root: Node) -> void:
	var autos := _autoload_names()
	_freeze_rec(root, autos)


func _freeze_rec(n: Node, autos: Array) -> void:
	if n == null:
		return
	var is_auto := n.get_parent() == get_tree().root and autos.has(String(n.name))
	if not is_auto:
		n.set_process(false)
		n.set_physics_process(false)
		n.set_process_input(false)
		n.set_process_unhandled_input(false)
		for c in n.get_children():
			_freeze_rec(c, autos)


func _autoload_names() -> Array:
	var out := []
	for p in ProjectSettings.get_property_list():
		var nm := String(p.get("name", ""))
		if nm.begins_with("autoload/"):
			out.append(nm.substr(9))
	return out


## عدّ العقد القديمة بالسكربت — الرقم اللي بيقول أنهي سكربت ليه ٦٠ نسخة.
func count_tree_scripts() -> void:
	var acc := {}
	var total := [0]
	_count_rec(get_tree().root, acc, total)
	print("TREE_STOP nodes=", total[0], " scripts=", acc.size())
	var rows := []
	for k in acc.keys():
		rows.append([int(acc[k]), String(k)])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for i in min(10, rows.size()):
		print("TREE_STOP script=", rows[i][1], " count=", rows[i][0])


func _count_rec(n: Node, acc: Dictionary, total: Array) -> void:
	if n == null:
		return
	total[0] += 1
	var key := "<no-script>"
	var sc = n.get_script()
	if sc != null and String(sc.resource_path) != "":
		key = String(sc.resource_path)
	acc[key] = int(acc.get(key, 0)) + 1
	for c in n.get_children():
		_count_rec(c, acc, total)


func _physics_process(delta):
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
