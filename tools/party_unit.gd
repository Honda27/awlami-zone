# قياس النداء والحجز والطرد على مدير الفريق الحقيقي — بدون شاشة، كل رقم من الرد.
extends SceneTree

func _initialize() -> void:
	var M = load("res://scripts/invite_manager.gd").new()
	root.add_child(M)
	M.load_data()
	var t := 1000
	var sent := 0
	var accepted := 0
	var reserves_ok := 0
	var confirms := 0
	var kicks_ok := 0
	var rejects := 0

	var pid: String = M.create_party("p1")
	var i1: String = M.send_invite("p1", "p2", pid, t)
	if i1 != "": sent += 1
	if M.accept(i1, t): accepted += 1
	var s3: int = M.reserve_slot(pid, "p3", t)
	if s3 >= 0: reserves_ok += 1
	if M.reserve_confirm(pid, "p3", t): confirms += 1
	# رفض: طرد من مش صاحب الفريق
	if not M.kick(pid, "p2", "p1", t): rejects += 1
	# طرد حقيقي
	if M.kick(pid, "p1", "p3", t): kicks_ok += 1
	# حجز واحد كمان وفكّه بالطرد
	var s4: int = M.reserve_slot(pid, "p4", t)
	if s4 >= 0: reserves_ok += 1
	if M.kick(pid, "p1", "p4", t): kicks_ok += 1
	# رفض: حجز زيادة عن السعة
	for extra in ["p5", "p6", "p7"]:
		if M.reserve_slot(pid, extra, t) >= 0: reserves_ok += 1
		else: rejects += 1
	var st: Dictionary = M.party_state(pid, t)
	print("PARTY_UNIT invites_sent=%d accepted=%d reserves_ok=%d confirms=%d kicks_ok=%d rejects=%d members_final=%d held=%d capacity=%d" % [
		sent, accepted, reserves_ok, confirms, kicks_ok, rejects, (st["members"] as Array).size(), (st["held"] as Array).size(), int(st["capacity"])])
	var ok: bool = (sent == 1 and accepted == 1 and reserves_ok == 4 and confirms == 1 and kicks_ok == 2 and rejects == 2)
	print("PARTY_UNIT_RESULT %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 2)
