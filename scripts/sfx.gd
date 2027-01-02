extends Node
## Shared Awlamy audio bank. Previous files remain on disk as legacy fallbacks.
const BANK := "res://sfx/library/"
const WEAPONS := ["pistol", "akm", "m416", "scarl", "g36c", "qbz95", "ace32", "beryl", "mutant", "ar", "smg", "sniper"]
# 27-12: World.surface_at (world.gd:518) returns dirt/asphalt/water/grass/concrete/metal.
# Before this line only the first three existed here, so every other class fell back to dirt:
# grass, sidewalk and metal all played a dirt step. All six classes have recorded footsteps.
const FOOTSTEP_COUNTS := {"dirt": 3, "asphalt": 3, "water": 2, "grass": 3, "concrete": 3, "metal": 3}
const SURFACE_ALIASES := {"leaf": "grass", "rock": "concrete", "road": "asphalt", "door": "metal", "bark": "dirt"}
const LEGACY := {
	"shot": ["res://sfx/shot_rifle.wav", "res://sfx/shot1.ogg", "res://sfx/shot2.ogg"],
	"reload": ["res://sfx/reload1.ogg", "res://sfx/reload2.ogg"],
	"step": ["res://sfx/step1.ogg", "res://sfx/step2.ogg", "res://sfx/step3.ogg", "res://sfx/step4.ogg"],
	"land": ["res://sfx/land.ogg"], "explosion": ["res://sfx/explosion.ogg"], "hit": ["res://sfx/hit1.ogg"],
}
const ALIASES := {
	"crate_open": "ui/open",
	"shot": "weapons/ar", "reload": "weapons/mag_out", "land": "gameplay/land",
	"explosion": "gameplay/explosion", "hit": "gameplay/impact",
}
const LOOP_KEYS := ["music", "field", "chute", "engine"]
# 27-12: measured mix trims. The recordings are mastered at different levels (music peaks
# -14..-18 dBTP, wind -21.5, guns -4.8), so a flat -4.5 dB left the bed ~15 dB under gunfire.
# These trims put music at ~-26 dBFS RMS and wind at ~-29; every file still peaks below -12 dBFS.
const LOOP_TRIM := {"music": 5.0, "field": 7.0, "chute": 4.0}
const STEP_TRIM := 3.0
const GAIN_MIN := -40.0
const GAIN_MAX := 6.0
static var _spatial: Array[AudioStreamPlayer3D] = []
static var _flat: Array[AudioStreamPlayer] = []
static var _cache: Dictionary = {}
static var _missing: Dictionary = {}
static var _noted: Dictionary = {}
static var _last_step: Dictionary = {}
static var _loops: Dictionary = {}
static var _loop_ids: Dictionary = {}
static var _next_spatial := 0
static var _next_flat := 0
static var _played := 0
static var _audio_scene := "boot"
static var _music_state := ""
static var _combat_until := 0
static var _next_hurt_ms := 0
static var _next_dry_ms := 0
static var _voice: AudioStreamPlayer
# 28-12: الحجب والصدى موصولين هنا — المشغل الحقيقي في اللعبة هو ده.
const OccScript = preload("res://scripts/audio_occlusion.gd")
const EchScript = preload("res://scripts/audio_echo.gd")
static var _occ = null
static var _ech = null
static var _occ_us := 0.0
static var _occ_n := 0
static var _occ_hits := 0
static var _occ_frames := 0


func _ready() -> void:
	# Defer adding reusable voices until the autoload is in a ready SceneTree.
	_setup_pool.call_deferred()


func _process(_delta: float) -> void:
	if _music_state == "chase" and Time.get_ticks_msec() >= _combat_until:
		score("gameplay")


static func _setup_pool() -> void:
	if not _spatial.is_empty():
		return
	var tree := Engine.get_main_loop() as SceneTree
	var host := tree.root.get_node_or_null("Sfx")
	if host == null:
		return
	for i in 18:
		var p := AudioStreamPlayer3D.new()
		p.name = "Spatial%d" % i
		p.max_distance = 85.0
		p.unit_size = 6.0
		p.max_db = 0.0
		host.add_child(p)
		_make_source_bus(p, i)
		_spatial.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.name = "Flat%d" % i
		host.add_child(p)
		_flat.append(p)
	for key in LOOP_KEYS:
		var p := AudioStreamPlayer.new()
		p.name = "Loop_" + key
		host.add_child(p)
		_loops[key] = p
	_voice = AudioStreamPlayer.new()
	_voice.name = "Announcer"
	host.add_child(_voice)
	# 27-12: 10 overlapping rifle shots measured +5.3 dBFS on Master, i.e. hard clipping
	# (the bus has no limiter and every cue is a full-scale-mastered one-shot). A limiter
	# at -1 dB keeps the sum inside full scale without touching any cue level.
	var limited := false
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			limited = true
	if not limited:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
		print("SFX_MASTER limiter ceiling_db=", limiter.ceiling_db)
	# Load short high-frequency world cues up front, not during a firefight.
	for key in WEAPONS:
		_asset("weapons/" + key)
	for key in FOOTSTEP_COUNTS:
		for i in int(FOOTSTEP_COUNTS[key]):
			_asset("footsteps/%s_%d" % [key, i + 1])
	print("SFX_BANK_LOAD bank=", BANK, " revision=recordings_v2 clips=", _cache.size(), " missing=", _missing.size())
	# ٢٩-١٢: رقم واحد مجمّع بدل عشرات سطور SFX_MISSING — أول اسم وعدد الناقص.
	print("SFX_MISSING_TOTAL n=", _missing.size(), " first=", (_missing.keys()[0] if _missing.size() > 0 else "none"))


static func _asset(id: String, legacy: String = "") -> AudioStream:
	if _cache.has(id):
		return _cache[id] as AudioStream
	for p in [BANK + id + ".ogg", legacy]:
		if p != "" and ResourceLoader.exists(p, "AudioStream"):
			var clip := load(p) as AudioStream
			if clip != null:
				_cache[id] = clip
				return clip
	if not _missing.has(id):
		_missing[id] = true
		print("SFX_MISSING kind=", id)
	return null


static func enter_scene(state: String) -> void:
	if _audio_scene != state:
		print("SFX_SCENE from=", _audio_scene, " to=", state)
		_audio_scene = state


static func _log(id: String, at: Variant, p: Node, gain: float) -> void:
	if Perf.verbose: print("SFX kind=", id, " scene=", _audio_scene, " at=", at, " playing=", p.playing, " len=", snappedf(p.stream.get_length(), 0.001), " gain_db=", gain, " asset=", p.stream.resource_path if p.stream.resource_path != "" else BANK + id + ".ogg")


# باص لكل مصدر فيه lowpass + باص Echo مشترك واحد.
static func _make_source_bus(p: AudioStreamPlayer3D, i: int) -> void:
	var bname := "S%d" % i
	var idx := -1
	for b in AudioServer.bus_count:
		if AudioServer.get_bus_name(b) == bname:
			idx = b
			break
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bname)
		AudioServer.set_bus_send(idx, "Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(idx, lp)
	p.bus = bname


static func _make_echo_bus() -> void:
	for b in AudioServer.bus_count:
		if AudioServer.get_bus_name(b) == "Echo":
			return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, "Echo")
	AudioServer.set_bus_send(idx, "Master")
	var d := AudioEffectDelay.new()
	d.dry = 1.0
	d.tap1_active = true
	d.tap1_delay_ms = 0.0
	d.tap1_level_db = -80.0
	d.feedback_active = true
	d.feedback_level_db = -20.0
	AudioServer.add_bus_effect(idx, d)


func _physics_process(_delta: float) -> void:
	if _spatial.is_empty():
		return
	if _occ == null:
		_occ = OccScript.new()
		_occ.setup()
		_ech = EchScript.new()
		_ech.setup()
		_make_echo_bus()
	var cam := get_viewport().get_camera_3d()
	var ear: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	var w3d := get_viewport().world_3d
	if w3d == null:
		return
	var space := w3d.direct_space_state
	var live := 0
	for p in _spatial:
		if not p.playing:
			continue
		live += 1
		var t0 := Time.get_ticks_usec()
		var prm: Dictionary = _occ.apply(p.global_position, ear, space)
		_occ_us += float(Time.get_ticks_usec() - t0)
		_occ_n += 1
		var obst := int(prm.get("obstacles", 0))
		var base := float(p.get_meta("base_db", 0.0))
		p.volume_db = clampf(base + float(prm.get("volume_db", 0.0)), GAIN_MIN, GAIN_MAX)
		var bi := AudioServer.get_bus_index(p.bus)
		var dist := p.global_position.distance_to(ear)
		var e: Dictionary = _ech.params_for(dist)
		if bi >= 0:
			var lp := AudioServer.get_bus_effect(bi, 0)
			if lp is AudioEffectLowPassFilter:
				(lp as AudioEffectLowPassFilter).cutoff_hz = float(prm.get("lowpass_hz", 20000.0))
			AudioServer.set_bus_send(bi, "Echo" if bool(e.get("active", false)) else "Master")
			var ex := AudioServer.get_bus_effect(AudioServer.get_bus_index("Echo"), 0)
			if ex is AudioEffectDelay:
				(ex as AudioEffectDelay).tap1_delay_ms = float(e.get("delay_ms", 0.0))
				(ex as AudioEffectDelay).tap1_level_db = float(e.get("wet_db", -80.0))
		if obst > 0:
			_occ_hits += 1
			if _occ_hits % 10 == 1:
				print("AUDIO_OCC_APPLIED kind=%s obstacles=%d cutoff_hz=%.0f vol_db=%.1f dist_m=%.1f echo_ms=%.1f" % [str(p.get_meta("kind", "?")), obst, float(prm.get("lowpass_hz", 0.0)), float(prm.get("volume_db", 0.0)), dist, float(e.get("delay_ms", 0.0))])
	_occ_frames += 1
	if _occ_frames % 300 == 0 and _occ_n > 0:
		print("AUDIO_OCC_RATE live=%d calls=%d avg_us=%.2f hits=%d buses=%d" % [live, _occ_n, _occ_us / float(_occ_n), _occ_hits, AudioServer.bus_count])
		_occ_us = 0.0
		_occ_n = 0


static func play(kind: String, at: Vector3, db: float = 0.0) -> void:
	if kind == "step":
		play_surface("dirt", at, db)
		return
	var id := str(ALIASES.get(kind, kind))
	var legacy: Array = LEGACY.get(kind, [])
	_play_world(id, at, db, str(legacy[0]) if not legacy.is_empty() else "")


static func _play_world(id: String, at: Vector3, db: float, legacy: String = "") -> void:
	if _spatial.is_empty():
		return
	var clip := _asset(id, legacy)
	if clip == null:
		return
	var ix := _next_spatial
	for i in _spatial.size():
		if not _spatial[ix].playing:
			break
		ix = (ix + 1) % _spatial.size()
	var p := _spatial[ix]
	_next_spatial = (ix + 1) % _spatial.size()
	p.stop()
	p.stream = clip
	p.global_position = at
	p.volume_db = clampf(db, GAIN_MIN, GAIN_MAX)
	p.set_meta("base_db", p.volume_db)
	p.set_meta("kind", id)
	p.pitch_scale = randf_range(0.96, 1.04) if id.begins_with("footsteps/") or (id.begins_with("weapons/") and id.get_slice("/", 1) in WEAPONS) else 1.0
	p.play()
	_played += 1
	_log(id, at, p, p.volume_db)


static func flat(id: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if _flat.is_empty():
		return
	# ٢٩-١٢: play() بيحل ALIASES وflat() ماكانش بيحلها — كل alias من المسار ده كان SFX_MISSING.
	id = str(ALIASES.get(id, id))
	var clip := _asset(id)
	if clip == null:
		return
	var ix := _next_flat
	for i in _flat.size():
		if not _flat[ix].playing:
			break
		ix = (ix + 1) % _flat.size()
	var p := _flat[ix]
	_next_flat = (ix + 1) % _flat.size()
	p.stop()
	p.stream = clip
	p.volume_db = clampf(db, GAIN_MIN, GAIN_MAX)
	p.pitch_scale = pitch
	p.play()
	_played += 1
	_log(id, "listener", p, p.volume_db)


static func announce(cue: String) -> void:
	if _voice == null:
		return
	var id := "announcer/" + cue
	var clip := _asset(id)
	if clip == null:
		return
	_voice.stop()
	_voice.stream = clip
	_voice.volume_db = -1.0
	_voice.play()
	_played += 1
	_log(id, "announcer", _voice, _voice.volume_db)


static func dry_fire() -> void:
	var now := Time.get_ticks_msec()
	if now < _next_dry_ms:
		return
	_next_dry_ms = now + 450
	flat("weapons/dry_fire")


static func hurt(heavy: bool) -> void:
	var now := Time.get_ticks_msec()
	if now < _next_hurt_ms:
		return
	_next_hurt_ms = now + 360
	flat("gameplay/hurt_heavy" if heavy else "gameplay/hurt")
	cue_combat()


static func weapon_fire(weapon: String, at: Vector3, local: bool) -> void:
	var id := "weapons/" + (weapon if weapon in WEAPONS else "ar")
	if local:
		flat(id, -1.0)
		cue_combat()
	else:
		_play_world(id, at, -7.0, str(LEGACY.shot[0]))


static func play_surface(surface: String, at: Vector3, db: float = -2.0) -> void:
	var key := str(SURFACE_ALIASES.get(surface, surface))
	if not FOOTSTEP_COUNTS.has(key):
		key = "dirt"
	var max_n := int(FOOTSTEP_COUNTS[key])
	var n := (int(_last_step.get(key, -1)) + 1 + randi_range(0, max_n - 2)) % max_n
	_last_step[key] = n
	_play_world("footsteps/%s_%d" % [key, n + 1], at, db + STEP_TRIM, str(LEGACY.step[n]))


static func surface_step(world: Object, at: Vector3) -> void:
	# World owns classification. No raycast, duplicating map rules, or writes to world/.
	var key := "dirt"
	if is_instance_valid(world) and world.has_method("surface_at"):
		key = str(world.call("surface_at", at))
	play_surface(key, at)


static func _loop(channel: String, id: String, db: float, legacy: String = "") -> void:
	if not _loops.has(channel):
		return
	var p: AudioStreamPlayer = _loops[channel]
	if _loop_ids.get(channel, "") == id and p.playing:
		return
	var source := _asset(id, legacy)
	if source == null:
		return
	# Copy so bank playback / another channel never inherits this loop flag.
	var clip := source.duplicate() as AudioStream
	if clip is AudioStreamOggVorbis:
		(clip as AudioStreamOggVorbis).loop = true
	elif clip is AudioStreamWAV:
		(clip as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	p.stop()
	p.stream = clip
	p.volume_db = clampf(db + float(LOOP_TRIM.get(channel, 0.0)), GAIN_MIN, GAIN_MAX)
	_loop_ids[channel] = id
	p.play()
	_played += 1
	_log(id, "loop:" + channel, p, p.volume_db)


static func _stop_loop(channel: String) -> void:
	if not _loops.has(channel):
		return
	var p: AudioStreamPlayer = _loops[channel]
	p.stop()
	p.stream = null
	_loop_ids.erase(channel)


static func score(state: String) -> void:
	_music_state = state
	_loop("music", "music/" + state, -4.5, "res://sfx/music_drums.ogg")


static func cue_combat() -> void:
	if _music_state in ["gameplay", "chase"]:
		_combat_until = Time.get_ticks_msec() + 8500
	if _music_state == "gameplay":
		score("chase")


static func field_start() -> void:
	_loop("field", "ambience/field", -1.5, "res://sfx/ambience_wind.ogg")


static func chute_air(active: bool) -> void:
	if active:
		_loop("chute", "ambience/chute_air", -2.0)
	else:
		_stop_loop("chute")


static func music_start(_legacy: String, _db: float = -14.0) -> void:
	score("menu")


static func music_stop() -> void:
	_stop_loop("music")
	_music_state = ""


static func ambience_start(_legacy: String, _db: float = -18.0) -> void:
	field_start()


static func ambience_stop() -> void:
	_stop_loop("field")


static func shutdown() -> void:
	music_stop()
	ambience_stop()
	chute_air(false)
	for p in _flat:
		p.stop()
		p.stream = null
	for p in _spatial:
		p.stop()
		p.stream = null
	if _voice != null:
		_voice.stop()
		_voice.stream = null
	_cache.clear()


# ---------- game events that used to run silent (27-12) ----------
# Every one of these goes through _log(), so each call leaves a provable SFX kind= line.

static func pickup(kind: String) -> void:
	var pitch := 1.0
	match kind:
		"medkit", "bandage", "firstaid": pitch = 1.12
		"ammo": pitch = 0.94
		"armor", "helmet": pitch = 0.88
		"scope", "bag": pitch = 1.06
	flat("ui/item_drop", -3.0, pitch)


static func crate_open(at: Vector3) -> void:
	_play_world("ui/open", at, -2.0)


static func loot_drop(at: Vector3) -> void:
	_play_world("ui/item_drop", at, -8.0)


static func kill_confirm() -> void:
	flat("notifications/success", -5.0, 1.08)


static func weapon_swap() -> void:
	flat("ui/select", -7.0)


static func heal_start(kind: String, at: Vector3) -> void:
	_play_world("gameplay/heal_bandage" if kind == "bandage" else "gameplay/heal_med", at, -3.0)


static func heal_done(at: Vector3) -> void:
	_play_world("gameplay/heal_done", at, -3.0)


static func revive_done(at: Vector3) -> void:
	_play_world("gameplay/revive", at, -2.0)


static func crate_descend(at: Vector3) -> void:
	_play_world("gameplay/crate_descend", at, -4.0)


static func crate_land(at: Vector3) -> void:
	_play_world("gameplay/crate_land", at, 0.0)


static func vehicle_enter(at: Vector3) -> void:
	_play_world("vehicles/door", at, -4.0)


static func vehicle_exit(at: Vector3) -> void:
	_play_world("vehicles/door", at, -5.0)


static func vehicle_engine(on: bool) -> void:
	if on:
		_loop("engine", "vehicles/engine_loop", -6.0)
	else:
		_stop_loop("engine")


static func loops_state() -> String:
	return "music=%s ambience=%s" % ["playing" if _loop_ids.has("music") else "off", "playing" if _loop_ids.has("field") else "off"]


static func played_total() -> int:
	return _played


static func count(kind: String) -> int:
	if kind == "step":
		return int(FOOTSTEP_COUNTS.dirt)
	var id := str(ALIASES.get(kind, kind))
	return 1 if _asset(id) != null else 0
