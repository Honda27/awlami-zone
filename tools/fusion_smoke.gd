extends Node3D
# ٢٤-١٢: اختبار دخان لفوتون — اتصال + غرفة + لاعبين. مش لعبة، بس إثبات إن السكة شغالة.
const Cfg = preload("res://scripts/fusion_config.gd")

var _t0 := 0
var _joined := false

func _ready():
	_t0 = Time.get_ticks_msec()
	Fusion.set_app_id(Cfg.APP_ID)
	print("SMOKE app_id=", Fusion.get_configured_app_id(), " region=", Fusion.get_default_region())
	Fusion.connected_to_photon.connect(_on_connected)
	Fusion.connection_failed.connect(func(r):
		print("SMOKE connect_failed reason=", r)
		get_tree().quit(2))
	Fusion.room_joined.connect(_on_room_joined)
	Fusion.room_left.connect(func(): print("SMOKE room_left"))
	Fusion.player_joined.connect(func(a, b = null): print("SMOKE player_joined a=", a, " b=", b, " at_ms=", Time.get_ticks_msec() - _t0))
	Fusion.player_left.connect(func(a, b = null): print("SMOKE player_left a=", a, " b=", b))
	Fusion.connection_status_changed.connect(func(st): print("SMOKE status=", st, " at_ms=", Time.get_ticks_msec() - _t0))
	# ٢٤-١٢: connect_to_photon من جوّه _ready بيفشل في add_child (الشجرة مش جاهزة).
	await get_tree().process_frame
	await get_tree().process_frame
	var user := "smoke_%d" % randi_range(1000, 9999)
	print("SMOKE connecting as ", user)
	Fusion.connect_to_photon(user)
	# مهلة كاملة للاختبار
	await get_tree().create_timer(24.0).timeout
	print("SMOKE final in_room=", Fusion.is_in_room(), " room=", str(Fusion.get_room()), " local_player=", str(Fusion.get_local_player_id()), " status=", str(Fusion.get_connection_status()))
	get_tree().quit(0)

func _on_connected():
	print("SMOKE connected_to_photon at_ms=", Time.get_ticks_msec() - _t0)
	Fusion.join_or_create_room()

var spawner: Node
var _mine: Node3D
var _t := 0.0

func _process(d):
	if _mine != null:
		_t += d
		_mine.position.x = sin(_t) * 5.0

func _on_room_joined():
	_joined = true
	print("SMOKE room_joined at_ms=", Time.get_ticks_msec() - _t0, " room=", str(Fusion.get_room()), " is_master=", Fusion.is_master_client())
	# ٢٤-١٢: نضيف مشهد اللاعب للسبونر ونعمل سبون لنسخة اللاعب المحلية.
	spawner = ClassDB.instantiate("FusionSpawner")
	spawner.name = "Spawner"
	add_child(spawner)
	spawner.add_spawnable_scene(load("res://tools/fusion_player.tscn"))
	_mine = spawner.spawn()
	if _mine != null:
		_mine.position = Vector3(0, 1, 0)
		print("SMOKE spawned mine name=", _mine.name)
