extends Node
# الكلاينت: توقّع محلي + تصحيح من السيرفر (المرحلة ١).
#
# كل تِك: بيبعت المدخل برقم تسلسلي، وبيحرّك اللاعب المحلي بنفس معادلة السيرفر فورًا.
# السيرفر بيرد بـack(pos, seq) = "ده موقعك بعد ما نفّذت المدخل رقم seq".
# الكلاينت بيرجع لموقع السيرفر ويعيد تشغيل المدخلات اللي لسه ما اتأكدتش.
# النتيجة: اللي أنا شايفه من نفسي = اللي السيرفر شايفه مني = اللي التانيين شايفينه.

const Snapshot = preload("res://net/snapshot.gd")

var host: Node
var debug_view := false
var slot := -1
var players: Dictionary = {}
var targets: Dictionary = {}
var last_tick: Dictionary = {}
var pool: Array = []
var finger := -1
var touch_start := Vector2.ZERO
var touch_dir := Vector2.ZERO
var move_dir := Vector2.ZERO
var camera: Camera3D = null
var label: Label = null
var _mat_self: StandardMaterial3D
var _mat_other: StandardMaterial3D
var _cap: CapsuleMesh
var snapshots := 0
var bytes_in := 0
var _last_log_ms := 0

# --- التوقّع والتصحيح
var own_pos := Vector3.ZERO
var own_ready := false
var own_seq := 0
var acked_seq := 0
var pending: Array = []      # [[seq, dir, dt], ...] المدخلات اللي لسه ما اتأكدتش
var pred_samples := 0
var pred_err_sum := 0.0
var pred_err_max := 0.0
var pred_snap := 0           # مرات التصحيح القوي
var _last_pred_ms := 0

func begin() -> void:
	_mat_self = StandardMaterial3D.new()
	_mat_self.albedo_color = Color.ORANGE
	_mat_other = StandardMaterial3D.new()
	_mat_other.albedo_color = Color.STEEL_BLUE
	_cap = CapsuleMesh.new()
	multiplayer.connected_to_server.connect(func(): print("NET client connected id=", multiplayer.get_unique_id()))
	multiplayer.connection_failed.connect(func(): print("NET client connection_failed"))
	multiplayer.server_disconnected.connect(func(): print("NET client server_disconnected"))
	if debug_view:
		_make_world()
		_make_ui()
	_last_log_ms = Time.get_ticks_msec()
	_last_pred_ms = _last_log_ms

func _make_world() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.25, 0.45, 0.25)
	plane.material = green
	ground.mesh = plane
	add_child(ground)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)
	camera = Camera3D.new()
	camera.position = Vector3(0, 12, 12)
	camera.rotation_degrees.x = -45
	add_child(camera)

func _make_ui() -> void:
	label = Label.new()
	label.position = Vector2(40, 30)
	label.text = "بيتصل..."
	add_child(label)

func _unhandled_input(event: InputEvent) -> void:
	if not debug_view:
		return
	if event is InputEventScreenTouch:
		if event.pressed and finger == -1 and event.position.x < get_viewport().get_visible_rect().size.x / 2:
			finger = event.index
			touch_start = event.position
		elif not event.pressed and event.index == finger:
			finger = -1
			touch_dir = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == finger:
		touch_dir = ((event.position - touch_start) / 100.0).limit_length(1.0)

func _keyboard() -> Vector2:
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var y := int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	return Vector2(x, y).limit_length(1.0)

func _physics_process(delta: float) -> void:
	var peer := multiplayer.multiplayer_peer
	if not (peer is ENetMultiplayerPeer) or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var dir := move_dir
	if debug_view and dir == Vector2.ZERO:
		dir = touch_dir if finger != -1 else _keyboard()
	dir = dir.limit_length(1.0)
	# توقّع محلي بنفس معادلة السيرفر
	own_pos += Vector3(dir.x, 0.0, dir.y) * host.SPEED * delta
	own_ready = true
	own_seq += 1
	pending.append([own_seq, dir, delta])
	host.send_input.rpc_id(1, dir, own_seq)
	if debug_view and slot >= 0 and players.has(slot):
		players[slot].position = own_pos

func on_ack(payload: PackedByteArray) -> void:
	var ackd := Snapshot.decode_ack(payload)
	var pos: Vector3 = ackd[0]
	var seq: int = ackd[1]
	if seq <= acked_seq:
		return
	acked_seq = seq
	var keep: Array = []
	for e in pending:
		if int(e[0]) > seq:
			keep.append(e)
	pending = keep
	var before := own_pos
	own_pos = pos
	for e in pending:
		var d: Vector2 = e[1]
		own_pos += Vector3(d.x, 0.0, d.y) * host.SPEED * float(e[2])
	var err := before.distance_to(own_pos)
	pred_samples += 1
	pred_err_sum += err
	pred_err_max = maxf(pred_err_max, err)
	if err > 0.5:
		pred_snap += 1
	own_ready = true
	_log_pred()

func _log_pred() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_pred_ms < 2000:
		return
	_last_pred_ms = now
	var mean_cm := 100.0 * pred_err_sum / maxf(1.0, float(pred_samples))
	print("PREDICT slot=%d acked=%d pending=%d samples=%d mean_err_cm=%.2f max_err_cm=%.2f snaps=%d own=(%.2f,%.2f,%.2f)" % [
		slot, acked_seq, pending.size(), pred_samples, mean_cm, pred_err_max * 100.0, pred_snap,
		own_pos.x, own_pos.y, own_pos.z])

func apply_snapshot(payload: PackedByteArray, tick: int, keyframe: bool) -> void:
	snapshots += 1
	bytes_in += payload.size()
	var entries := Snapshot.decode(payload)
	for e in entries:
		var s: int = e[0]
		var p: Vector3 = e[1]
		targets[s] = p
		last_tick[s] = tick
		if debug_view and not players.has(s):
			var m := _acquire()
			m.material_override = _mat_self if s == slot else _mat_other
			m.position = p
			players[s] = m
	if keyframe:
		var stale: Array = []
		for s in targets:
			if last_tick.get(s, -1) != tick:
				stale.append(s)
		for s in stale:
			remove_slot(s)
	_log()

func _acquire() -> MeshInstance3D:
	if pool.size() > 0:
		var m: MeshInstance3D = pool.pop_back()
		m.visible = true
		return m
	var mesh := MeshInstance3D.new()
	mesh.mesh = _cap
	add_child(mesh)
	return mesh

func remove_slot(s: int) -> void:
	targets.erase(s)
	last_tick.erase(s)
	if players.has(s):
		var m: MeshInstance3D = players[s]
		m.visible = false
		pool.append(m)
		players.erase(s)

func _process(delta: float) -> void:
	var weight := 1.0 - exp(-15.0 * delta)
	for s: int in players:
		var mesh: MeshInstance3D = players[s]
		if s == slot and own_ready:
			mesh.position = own_pos
		elif targets.has(s):
			mesh.position = mesh.position.lerp(targets[s], weight)
	if debug_view and camera != null and slot >= 0:
		camera.position = own_pos + Vector3(0, 12, 12)

func _log() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_log_ms < 1000:
		return
	_last_log_ms = now
	var parts: Array = []
	var ids: Array = targets.keys()
	ids.sort()
	for s in ids:
		var p: Vector3 = targets[s]
		parts.append("%d=(%.2f,%.2f)" % [s, p.x, p.z])
	if label != null:
		label.text = "slot=%d players=%d" % [slot, ids.size()]
	print("NETCLIENT slot=", slot, " tick=", last_tick.get(slot, -1), " seen=", ids.size(), " snapshots=", snapshots, " bytes_in=", bytes_in, " own=(%.2f,%.2f)" % [own_pos.x, own_pos.z], " ", " ".join(parts))
