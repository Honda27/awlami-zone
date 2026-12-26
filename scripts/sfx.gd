extends Node
# مكتبة أصوات اللعبة — pool ثابت، صفر تخصيص وقت التشغيل.
# الأصوات CC0 من OpenGameArt، مسجلة في ASSETS-LICENSES.md.

const FILES := {
	"shot": ["res://sfx/shot_rifle.wav", "res://sfx/shot1.ogg", "res://sfx/shot2.ogg"],
	"reload": ["res://sfx/reload1.ogg", "res://sfx/reload2.ogg"],
	"step": ["res://sfx/step1.ogg", "res://sfx/step2.ogg", "res://sfx/step3.ogg", "res://sfx/step4.ogg"],
	"land": ["res://sfx/land.ogg"],
	"explosion": ["res://sfx/explosion.ogg"],
	"hit": ["res://sfx/hit1.ogg"],
}

const POOL := 16
static var _players: Array = []
static var _next := 0
static var _streams := {}
static var _rng := RandomNumberGenerator.new()
static var _played := 0


static func _ensure() -> void:
	if not _players.is_empty():
		return
	var root: Node = Engine.get_main_loop().root
	for k in FILES.keys():
		var arr: Array = []
		for p in FILES[k]:
			var s: Resource = load(p)
			if s != null:
				arr.append(s)
		_streams[k] = arr
	var summary := {}
	for k2 in _streams.keys():
		summary[k2] = _streams[k2].size()
	print("SFX_LOAD ", summary)
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = 90.0
		p.unit_size = 14.0
		p.bus = "Master"
		root.add_child(p)
		_players.append(p)
	_rng.seed = 12345


static func play(kind: String, at: Vector3, db: float = 0.0) -> void:
	_ensure()
	var arr: Array = _streams.get(kind, [])
	if arr == null or arr.is_empty():
		return
	var pl: AudioStreamPlayer3D = _players[_next]
	_next = (_next + 1) % POOL
	if pl.playing:
		pl.stop()
	pl.stream = arr[_rng.randi() % arr.size()]
	pl.global_position = at
	pl.volume_db = db
	if kind == "shot" or kind == "step":
		pl.pitch_scale = 0.95 + _rng.randf() * 0.10
	else:
		pl.pitch_scale = 1.0
	pl.play()
	_played += 1


# ---------- الموسيقى والأجواء: مشغلين مخصصين بحلقة ----------
static var _music: AudioStreamPlayer
static var _amb: AudioStreamPlayer


static func _mk_loop(path: String, db: float) -> AudioStreamPlayer:
	var pl := AudioStreamPlayer.new()
	var st: AudioStream = load(path)
	if st == null:
		return null
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamWAV:
		(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	pl.stream = st
	pl.volume_db = db
	pl.bus = "Master"
	Engine.get_main_loop().root.add_child(pl)
	return pl


static func music_start(path: String, db: float = -14.0) -> void:
	if _music == null:
		_music = _mk_loop(path, db)
	if _music == null:
		return
	if not _music.playing:
		_music.play()
		print("SFX_MUSIC_START ", path, " playing=", _music.playing, " len=", _music.stream.get_length() if _music.stream != null else -1.0)


static func music_stop() -> void:
	if _music != null and _music.playing:
		_music.stop()


# 23-12 (main ٤:٤١): «3 resources still in use at exit» = الموسيقى والجو وقت الإغلاق.
# بنفصل الستريم ونحرّر المرجع قبل ما الشجرة تتقفل.
static func shutdown() -> void:
	for n in [_music, _amb]:
		if n != null:
			n.stop()
			n.stream = null
	_music = null
	_amb = null


static func ambience_start(path: String, db: float = -18.0) -> void:
	if _amb == null:
		_amb = _mk_loop(path, db)
	if _amb == null:
		return
	if not _amb.playing:
		_amb.play()
		print("SFX_AMB_START ", path, " playing=", _amb.playing, " len=", _amb.stream.get_length() if _amb.stream != null else -1.0)


static func ambience_stop() -> void:
	if _amb != null and _amb.playing:
		_amb.stop()


static func loops_state() -> String:
	var m := "off"
	var a := "off"
	if _music != null:
		m = "playing" if _music.playing else "idle"
	if _amb != null:
		a = "playing" if _amb.playing else "idle"
	return "music=%s ambience=%s" % [m, a]


static func played_total() -> int:
	return _played


static func count(kind: String) -> int:
	_ensure()
	var arr = _streams.get(kind, [])
	return arr.size() if arr != null else 0
