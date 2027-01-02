extends Node
## إشعارات الدعوة للسكواد. كل الأرقام والنصوص في data/invites.json.
## الوقت بيتبعت من برّه (now_ms) عشان الانتهاء والكولداون يتقاسوا.

const DATA_PATH := "res://data/invites.json"

var data: Dictionary = {}
var invites: Dictionary = {}
var parties: Dictionary = {}
var reserves: Dictionary = {}  # party_id -> {player_id: {"slot": int, "expires_ms": int}}
var _next_id := 0

# ٣٠-١٢: مفيش أي ملف في الريبو كان بينده load_data() — فـdata كانت فاضية في اللعبة
# وكل نداء كان بيرجع "party_size" مش موجود. الأوتولود بقى بيحمّل بياناته بنفسه.
func _ready() -> void:
	if data.is_empty():
		load_data()
		print("INVITE_DATA loaded=%s party_size=%d ttl_ms=%d cooldown_ms=%d max_pending=%d" % [
			DATA_PATH, party_size(), ttl_ms(), int(data.get("cooldown_ms", 0)), int(data.get("max_pending_per_player", 0))])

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
	if _in_cooldown(from_id, to_id, now_ms):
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

# الكولداون على الزوج (مين بعت لمين) مش على الباعت كله:
# كان بيخلي دعوة صاحب تاني في نفس ال٥ ثواني تترفض — قِيس: ١ مقبول من ٢.
func _in_cooldown(from_id: String, to_id: String, now_ms: int) -> bool:
	var last := -1
	for iid in invites.keys():
		var inv: Dictionary = invites[iid]
		if inv["from"] == from_id and inv["to"] == to_id:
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


# ── الحجز: مكان محجوز باسم لاعب قبل ما يدخل الفريق ─────────────────────────────
func _holds(party_id: String) -> Dictionary:
	if not reserves.has(party_id):
		reserves[party_id] = {}
	return reserves[party_id]

func held_count(party_id: String, now_ms: int) -> int:
	prune_reserves(now_ms)
	return _holds(party_id).size()

func is_reserved(party_id: String, player_id: String) -> bool:
	return _holds(party_id).has(player_id)

func reserve_slot(party_id: String, player_id: String, now_ms: int) -> int:
	if not parties.has(party_id):
		print("RESERVE reject reason=no_party party=%s" % party_id)
		return -1
	if party_members(party_id).has(player_id):
		print("RESERVE reject reason=already_member party=%s player=%s" % [party_id, player_id])
		return -1
	if is_reserved(party_id, player_id):
		print("RESERVE reject reason=already_held party=%s player=%s" % [party_id, player_id])
		return -1
	prune_reserves(now_ms)
	var used := party_members(party_id).size() + _holds(party_id).size()
	if used >= party_size():
		print("RESERVE reject reason=party_full party=%s used=%d capacity=%d" % [party_id, used, party_size()])
		return -1
	var slot := used
	_holds(party_id)[player_id] = {"slot": slot, "expires_ms": now_ms + ttl_ms()}
	print("RESERVE ok party=%s player=%s slot=%d held=%d members=%d capacity=%d ttl_ms=%d" % [
		party_id, player_id, slot, _holds(party_id).size(), party_members(party_id).size(), party_size(), ttl_ms()])
	return slot

# الحجز بيتحول لعضوية لما اللاعب يدخل
func reserve_confirm(party_id: String, player_id: String, now_ms: int) -> bool:
	if not is_reserved(party_id, player_id):
		print("RESERVE reject reason=no_hold party=%s player=%s" % [party_id, player_id])
		return false
	var h: Dictionary = _holds(party_id)[player_id]
	if now_ms > int(h["expires_ms"]):
		_holds(party_id).erase(player_id)
		print("RESERVE expired party=%s player=%s" % [party_id, player_id])
		return false
	var members: Array = parties.get(party_id, [])
	if members.size() >= party_size():
		print("RESERVE reject reason=party_full party=%s" % party_id)
		return false
	members.append(player_id)
	parties[party_id] = members
	_holds(party_id).erase(player_id)
	print("RESERVE confirm party=%s player=%s members=%d held=%d" % [
		party_id, player_id, members.size(), _holds(party_id).size()])
	return true

func prune_reserves(now_ms: int) -> int:
	var n := 0
	for pid in reserves.keys():
		var h: Dictionary = reserves[pid]
		for player_id in h.keys():
			if now_ms > int((h[player_id] as Dictionary)["expires_ms"]):
				h.erase(player_id)
				n += 1
				print("RESERVE expired party=%s player=%s" % [pid, player_id])
	return n

# ── الطرد: صاحب الفريق بيطرد عضو أو بيفكّ حجز ─────────────────────────────────
func kick(party_id: String, by_id: String, target_id: String, now_ms: int) -> bool:
	if not parties.has(party_id):
		print("KICK reject reason=no_party party=%s" % party_id)
		return false
	var members: Array = parties.get(party_id, [])
	if members.is_empty() or String(members[0]) != by_id:
		print("KICK reject reason=not_owner party=%s by=%s owner=%s" % [party_id, by_id, String(members[0]) if not members.is_empty() else "none"])
		return false
	if by_id == target_id:
		print("KICK reject reason=self party=%s" % party_id)
		return false
	if members.has(target_id):
		members.erase(target_id)
		parties[party_id] = members
		for iid in invites.keys():
			var inv: Dictionary = invites[iid]
			if inv["party"] == party_id and inv["to"] == target_id and inv["state"] == "pending":
				inv["state"] = "kicked"
		print("KICK ok party=%s by=%s target=%s members=%d held=%d" % [
			party_id, by_id, target_id, members.size(), _holds(party_id).size()])
		return true
	if is_reserved(party_id, target_id):
		_holds(party_id).erase(target_id)
		print("KICK ok party=%s by=%s target=%s released_hold=1 members=%d held=%d" % [
			party_id, by_id, target_id, members.size(), _holds(party_id).size()])
		return true
	print("KICK reject reason=not_in_party party=%s target=%s" % [party_id, target_id])
	return false

func party_state(party_id: String, now_ms: int) -> Dictionary:
	prune_reserves(now_ms)
	var held: Dictionary = _holds(party_id)
	var slots: Array = []
	for player_id in held.keys():
		slots.append({"player": player_id, "slot": int((held[player_id] as Dictionary)["slot"])})
	return {"members": parties.get(party_id, []).duplicate(), "held": slots, "capacity": party_size()}
