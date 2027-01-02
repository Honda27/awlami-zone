# قياس أزرار اللوبي نفسها (نداء/حجز/طرد/إخفاء) — بينده نفس الدوال اللي الأزرار بتناديها.
# مفيش رسم هنا: الدوال بتتنفذ مباشرة عشان الأرقام تطلع من غير شاشة.
extends SceneTree

var _lobby: Node
var _step := 0

func _initialize() -> void:
	if root.get_node_or_null("Invites") == null:
		var im = load("res://scripts/invite_manager.gd").new()
		im.name = "Invites"
		root.add_child(im)
		im.load_data()
	var sc = load("res://scripts/lobby_flat.gd")
	if sc == null:
		print("LOBBY_PROBE FAIL no_script")
		quit(1)
		return
	_lobby = sc.new()
	root.add_child(_lobby)

func _process(_d: float) -> bool:
	_step += 1
	if _step < 3:
		return false
	print("LOBBY_PROBE start party=", _lobby._party_id)
	_lobby._on_friend(0)      # نداء
	_lobby._on_friend(1)      # نداء تاني
	_lobby._on_reserve(2)     # حجز
	_lobby._on_kick(1)        # طرد عضو
	_lobby._on_kick(2)        # طرد/فكّ حجز
	_lobby._toggle_hide_friend(0)
	_lobby._toggle_hide_self()
	var inv = root.get_node("Invites")
	var st: Dictionary = inv.party_state(_lobby._party_id, Time.get_ticks_msec())
	print("LOBBY_PROBE end members=%d held=%d capacity=%d hidden_self=%s hidden_friends=%d roster=%d" % [
		(st["members"] as Array).size(), (st["held"] as Array).size(), int(st["capacity"]),
		str(_lobby._hidden_self), _lobby._hidden_count(), (root.get_node("Net").roster as Array).size() if root.get_node_or_null("Net") != null else -1])
	quit(0)
	return false
