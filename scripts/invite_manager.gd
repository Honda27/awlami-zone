extends Node
## إشعارات الدعوة للسكواد. كل الأرقام والنصوص في data/invites.json.
## الوقت بيتبعت من برّه (now_ms) عشان الانتهاء والكولداون يتقاسوا.

const DATA_PATH := "res://data/invites.json"

var data: Dictionary = {}
var invites: Dictionary = {}
var parties: Dictionary = {}
var _next_id := 0

func load_data(path: String = DATA_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("INVITE data missing: " + path)
		return
	data = JSON.parse_string(f.get_as_text())

func party_size() -> int:
	return int(data["party_size"])

func ttl_ms() -> int:
	return int(data["invite_ttl_ms"])

func _text(key: String, vars: Dictionary) -> String:
	var s := String(data.get("templates", {}).get(key, ""))
	for k in vars.keys():
		s = s.replace("{%s}" % k, String(vars[k]))
	return s

func create_party(owner_id: String) -> String:
	_next_id += 1
	var pid := "pt%d" % _next_id
	parties[pid] = [owner_id]
	print("INVITE party id=%s owner=%s size=1" % [pid, owner_id])
	return pid

func party_members(pid: String) -> Array:
	return parties.get(pid, [])

func send_invite(from_id: String, to_id: String, party_id: String, now_ms: int) -> String:
	if from_id == to_id:
		print("INVITE reject reason=self from=%s to=%s" % [from_id, to_id])
		return ""
	if not parties.has(party_id):
		print("INVITE reject reason=no_party party=%s" % party_id)
		return ""
	if party_members(party_id).size() >= party_size():
		print("INVITE reject reason=party_full party=%s" % party_id)
		return ""
	for iid in invites.keys():
		var inv: Dictionary = invites[iid]
		if inv["from"] == from_id and inv["to"] == to_id and inv["party"] == party_id and inv["state"] == "pending":
			print("INVITE reject reason=duplicate from=%s to=%s" % [from_id, to_id])
			return ""
	if _pending_count(to_id) >= int(data["max_pending_per_player"]):
		print("INVITE reject reason=inbox_full to=%s" % to_id)
		return ""
	if _in_cooldown(from_id, now_ms):
		print("INVITE reject reason=cooldown from=%s" % from_id)
		return ""
	_next_id += 1
	var id := "inv%d" % _next_id
	invites[id] = {"id": id, "from": from_id, "to": to_id, "party": party_id, "created_ms": now_ms, "state": "pending"}
	print("INVITE sent id=%s from=%s to=%s party=%s ttl_ms=%d" % [id, from_id, to_id, party_id, ttl_ms()])
	print("INVITE notify to=%s text=%s" % [to_id, _text("invite", {"from": from_id})])
	return id

func _pending_count(player_id: String) -> int:
	var n := 0
	for iid in invites.keys():
		var inv: Dictionary = invites[iid]
		if inv["to"] == player_id and inv["state"] == "pending":
			n += 1
	return n

func _in_cooldown(from_id: String, now_ms: int) -> bool:
	var last := -1
	for iid in invites.keys():
		var inv: Dictionary = invites[iid]
		if inv["from"] == from_id:
			last = maxi(last, int(inv["created_ms"]))
	if last < 0:
		return false
	return (now_ms - last) < int(data["cooldown_ms"])

func is_expired(inv: Dictionary, now_ms: int) -> bool:
	return (now_ms - int(inv["created_ms"])) > ttl_ms()

func pending_for(player_id: String, now_ms: int) -> Array:
	prune(now_ms)
	var out: Array = []
	for iid in invites.keys():
		var inv: Dictionary = invites[iid]
		if inv["to"] == player_id and inv["state"] == "pending":
			out.append(inv)
	return out

func accept(invite_id: String, now_ms: int) -> bool:
	if not invites.has(invite_id):
		print("INVITE reject reason=unknown_invite id=%s" % invite_id)
		return false
	var inv: Dictionary = invites[invite_id]
	if inv["state"] != "pending":
		print("INVITE reject reason=already_%s id=%s" % [inv["state"], invite_id])
		return false
	if is_expired(inv, now_ms):
		inv["state"] = "expired"
		print("INVITE expired id=%s" % invite_id)
		return false
	var members: Array = parties.get(inv["party"], [])
	if members.size() >= party_size():
		print("INVITE reject reason=party_full party=%s" % inv["party"])
		return false
	members.append(inv["to"])
	parties[inv["party"]] = members
	inv["state"] = "accepted"
	print("INVITE accept id=%s to=%s party=%s members=%d" % [invite_id, inv["to"], inv["party"], members.size()])
	print("INVITE notify to=%s text=%s" % [inv["from"], _text("accepted", {"to": inv["to"]})])
	return true

func decline(invite_id: String, now_ms: int) -> bool:
	if not invites.has(invite_id):
		print("INVITE reject reason=unknown_invite id=%s" % invite_id)
		return false
	var inv: Dictionary = invites[invite_id]
	if inv["state"] != "pending":
		print("INVITE reject reason=already_%s id=%s" % [inv["state"], invite_id])
		return false
	inv["state"] = "declined"
	print("INVITE decline id=%s to=%s" % [invite_id, inv["to"]])
	print("INVITE notify to=%s text=%s" % [inv["from"], _text("declined", {"to": inv["to"]})])
	return true

func prune(now_ms: int) -> int:
	var n := 0
	for iid in invites.keys():
		var inv: Dictionary = invites[iid]
		if inv["state"] == "pending" and is_expired(inv, now_ms):
			inv["state"] = "expired"
			n += 1
			print("INVITE expired id=%s" % iid)
			print("INVITE notify to=%s text=%s" % [inv["to"], _text("expired", {})])
	return n
