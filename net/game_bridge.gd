extends Node
# الجسر بين طبقة net/ واللعبة — من بره.
# character.gd و player.gd و bot.gd مش بيتلمسوا: البوت عنده puppet و net_pos أصلًا،
# والجسر بيكتب فيهم بس. اللاعب المحلي بيفضل بيتحرك محليًا (مفيش توقع — المرحلة ١).

const Bot = preload("res://scripts/bot.gd")
const COLORS = [Color(0.45, 0.36, 0.22), Color(0.22, 0.24, 0.32), Color(0.35, 0.18, 0.15)]

var layer: Node
var game: Node = null
var remote := {}
var _missing_game_logged := false

func _process(_delta: float) -> void:
	if game == null or not is_instance_valid(game):
		game = get_tree().current_scene
		if game == null or not ("fighters" in game):
			game = null
			if not _missing_game_logged:
				_missing_game_logged = true
				print("NETBRIDGE waiting for game")
			return
		print("NETBRIDGE attached game=", game.name, " fighters=", game.fighters.size())
	if not ("player" in game) or game.player == null:
		return
	var c = layer.client
	if c == null:
		return
	# ١) مدخلات اللاعب المحلي -> السيرفر
	c.move_dir = game.player.move_input
	# ٢) موقع اللاعب المحلي = الموقع المتوقّع من الطبقة (x/z بس، الـy من اللعبة/التضاريس)
	if c.own_ready:
		var gp: Vector3 = game.player.global_position
		game.player.global_position = Vector3(c.own_pos.x, gp.y, c.own_pos.z)
	# ٢) مواقع اللاعبين البعيدين -> الشخصيات
	var slots: Array = c.targets.keys()
	slots.sort()
	var alive := {}
	for s in slots:
		if s == c.slot:
			continue
		alive[s] = true
		var f = remote.get(s, null)
		if f == null or not is_instance_valid(f):
			f = _make_remote(s, c.targets[s])
			if f == null:
				continue
		f.net_pos = c.targets[s]
		f.puppet = true
	for s in remote.keys():
		if not alive.has(s):
			var f2 = remote[s]
			if is_instance_valid(f2):
				f2.queue_free()
				if game.fighters.has(f2):
					game.fighters.erase(f2)
			remote.erase(s)
			print("NETBRIDGE drop slot=", s, " fighters=", game.fighters.size())

func _make_remote(s: int, at: Vector3) -> Node:
	var f = Bot.new()
	game.add_child(f)
	f.position = at
	f.setup_bot(game, COLORS[remote.size() % COLORS.size()], -1)
	f.puppet = true
	f.net_pos = at
	f.air = "ground"
	game.fighters.append(f)
	remote[s] = f
	print("NETBRIDGE spawn slot=", s, " fighters=", game.fighters.size(), " at=", snappedf(at.x, 0.1), ",", snappedf(at.y, 0.1), ",", snappedf(at.z, 0.1))
	return f
