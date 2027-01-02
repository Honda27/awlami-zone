extends Node
# طبقة الشبكة — المرحلة 0 (حزمة br_phase0 اللي مهند بعتها، ٢٧ ديسمبر).
# كل الـRPC هنا عشان مسار النود يبقى واحد عند السيرفر والعميل: /root/Net/NetLayer
#
# مفيش أي حاجة في المجلد ده بتشتغل في وضع الأوفلاين: الملف بيتحمّل بـload()
# جوّه Net._open_online() بس، و Net.mode الافتراضي "offline".

const Snapshot = preload("res://net/snapshot.gd")
var PORT: int = 7777  # من data/zone_modes.json (net.layer_port)
var MAX_PLAYERS: int = 100  # من data/zone_modes.json (players_cap)
const SPEED := 6.0
const KEYFRAME_TICKS := 60     # snapshot كامل كل ثانيتين
const INTEREST_RADIUS := 0.0   # 0 = مقفول: كل اللاعبين لكل لاعب

var role := ""
var server: Node = null
var client: Node = null
var debug_view := false
var bridge: Node = null
var _stat_ms := 0
var _start_ms := 0
var _bytes_sent := 0
var _snapshots := 0
var _acks := 0

func _load_rules() -> void:
	var f := FileAccess.open("res://data/zone_modes.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		if d.has("players_cap"):
			MAX_PLAYERS = int(d["players_cap"])
		if d.has("net") and d["net"].has("layer_port"):
			PORT = int(d["net"]["layer_port"])


func start(as_role: String, ip: String = "") -> void:
	_load_rules()
	role = as_role
	var peer := ENetMultiplayerPeer.new()
	var err: int
	if role == "server":
		err = peer.create_server(PORT, MAX_PLAYERS)
	else:
		err = peer.create_client(ip.strip_edges(), PORT)
	if err != OK:
		push_error("NET layer: مش قادر أفتح الاتصال (%d) %s" % [err, error_string(err)])
		print("NET layer fail role=", role, " err=", err, " ip=", ip)
		return
	multiplayer.multiplayer_peer = peer
	if role == "server":
		server = load("res://net/server.gd").new()
		server.host = self
		add_child(server)
	else:
		client = load("res://net/client.gd").new()
		client.host = self
		client.debug_view = debug_view
		add_child(client)
		client.begin()
		var bs = load("res://net/game_bridge.gd")
		if bs != null:
			bridge = bs.new()
			bridge.layer = self
			add_child(bridge)
	_start_ms = Time.get_ticks_msec()
	_stat_ms = _start_ms
	print("NET layer role=", role, " port=", PORT, " max=", MAX_PLAYERS, " debug_view=", debug_view)

func stop() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	server = null
	client = null

func is_server() -> bool:
	return role == "server"

# ---- RPC: لاعب -> سيرفر
@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func send_input(dir: Vector2, seq: int = 0) -> void:
	if server:
		server.set_input(multiplayer.get_remote_sender_id(), dir, seq)

# 27-12 (المرحلة ١): تصحيح من السيرفر — "ده موقعك بعد ما نفّذت المدخل رقم seq".
@rpc("authority", "call_remote", "unreliable_ordered", 2)
func ack(payload: PackedByteArray) -> void:
	if client:
		client.on_ack(payload)

# ---- RPC: سيرفر -> لاعب
@rpc("authority", "call_remote", "unreliable_ordered", 2)
func snapshot(payload: PackedByteArray, tick: int, keyframe: bool) -> void:
	if client:
		client.apply_snapshot(payload, tick, keyframe)

@rpc("authority", "call_remote", "reliable")
func welcome(slot: int) -> void:
	if client:
		client.slot = slot
		print("NET client slot=", slot)

@rpc("authority", "call_remote", "reliable")
func slot_left(slot: int) -> void:
	if client:
		client.remove_slot(slot)

# ---- الواجهة اللي server.gd/client.gd بيستخدموها (الاختبار بيستبدلها)
func send_welcome(peer: int, slot: int) -> void:
	welcome.rpc_id(peer, slot)

func send_left(slot: int) -> void:
	slot_left.rpc(slot)

func send_ack(peer: int, pos: Vector3, seq: int) -> void:
	var payload: PackedByteArray = Snapshot.encode_ack(pos, seq)
	_bytes_sent += payload.size()
	_acks += 1
	ack.rpc_id(peer, payload)

func send_snapshot(peer: int, payload: PackedByteArray, tick: int, keyframe: bool) -> void:
	_bytes_sent += payload.size()
	_snapshots += 1
	snapshot.rpc_id(peer, payload, tick, keyframe)

func _process(_d: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _stat_ms < 5000:
		return
	_stat_ms = now
	var players := 0
	if server:
		players = server.bodies.size()
	elif client:
		players = client.players.size()
	var secs := maxf(0.001, float(now - _start_ms) / 1000.0)
	print("NETSTAT role=%s players=%d snapshots=%d acks=%d payload_bytes=%d payload_bps=%d" % [role, players, _snapshots, _acks, _bytes_sent, int(float(_bytes_sent) / secs)])
