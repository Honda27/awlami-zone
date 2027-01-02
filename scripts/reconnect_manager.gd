extends Node
## الانقطاع والرجوع. كل الأرقام في data/reconnect.json. الوقت من برّه (now_ms).

const DATA_PATH := "res://data/reconnect.json"

var data: Dictionary = {}
var state := "offline"
var attempts := 0
var lost_at := -1
var next_attempt_at := -1
var last_hb := -1
var last_hb_sent := -1

func load_data(path: String = DATA_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("NET data missing: " + path)
		return
	data = JSON.parse_string(f.get_as_text())

func grace_ms() -> int:
	return int(data["grace_period_ms"])

func max_attempts() -> int:
	return int(data["max_attempts"])

func backoff_ms(attempt: int) -> int:
	var arr: Array = data["backoff_ms"]
	var i := mini(attempt - 1, arr.size() - 1)
	return int(arr[maxi(i, 0)])

func begin_connect(now_ms: int) -> void:
	state = "connecting"
	attempts = 0
	lost_at = -1
	next_attempt_at = -1
	print("NET state=connecting at_ms=%d" % now_ms)

func on_connected(now_ms: int) -> void:
	var was_lost := lost_at >= 0
	var down_ms := now_ms - lost_at if was_lost else 0
	state = "online"
	attempts = 0
	lost_at = -1
	next_attempt_at = -1
	last_hb = now_ms
	last_hb_sent = now_ms
	print("NET state=online at_ms=%d" % now_ms)
	if was_lost:
		print("NET restored after_ms=%d" % down_ms)

func on_disconnect(now_ms: int, reason: String) -> void:
	if state == "lost" or state == "reconnecting" or state == "failed":
		return
	state = "lost"
	lost_at = now_ms
	last_hb = -1
	print("NET state=lost reason=%s at_ms=%d" % [reason, now_ms])

func heartbeat(now_ms: int) -> bool:
	if state != "online":
		print("NET heartbeat ignored state=%s" % state)
		return false
	if last_hb >= 0 and (now_ms - last_hb) > int(data["heartbeat_timeout_ms"]):
		on_disconnect(now_ms, "timeout")
		return false
	last_hb = now_ms
	print("NET heartbeat at_ms=%d" % now_ms)
	return true

func should_send_heartbeat(now_ms: int) -> bool:
	if state != "online":
		return false
	if last_hb_sent < 0:
		return true
	return (now_ms - last_hb_sent) >= int(data["heartbeat_interval_ms"])

func mark_heartbeat_sent(now_ms: int) -> void:
	last_hb_sent = now_ms

func tick(now_ms: int) -> void:
	if state == "lost":
		var waited := now_ms - lost_at
		if waited >= grace_ms():
			state = "reconnecting"
			next_attempt_at = now_ms
			print("NET grace_expired waited_ms=%d" % waited)

func due_retry(now_ms: int) -> bool:
	if state != "reconnecting":
		return false
	if now_ms < next_attempt_at:
		return false
	attempts += 1
	if attempts > max_attempts():
		state = "failed"
		print("NET give_up attempts=%d at_ms=%d" % [attempts - 1, now_ms])
		return false
	var delay := backoff_ms(attempts)
	next_attempt_at = now_ms + delay
	print("NET retry attempt=%d delay_ms=%d" % [attempts, delay])
	return true
