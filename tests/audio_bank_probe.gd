extends SceneTree
## Run after import: godot --display-driver headless --audio-driver PulseAudio --path . --script res://tests/audio_bank_probe.gd
const SoundBank = preload("res://scripts/sfx.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _assert(test: bool, label: String) -> void:
	if not test:
		failures += 1
		push_error("SFX_PROBE_FAIL " + label)

func _run() -> void:
	await process_frame
	await process_frame
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var bus_id := AudioServer.get_bus_index("Master")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 0.75
	AudioServer.add_bus_effect(bus_id, capture)
	var catalog := JSON.parse_string(FileAccess.get_file_as_string("res://sfx/library/index.json")) as Dictionary
	var all_rows: Array = catalog.files
	var rows: Array = []
	for row in all_rows:
		if bool(row.get("game_active", false)):
			rows.append(row)
	var shared_count := all_rows.size() - rows.size()
	_assert(all_rows.size() == 79 and rows.size() == 69 and shared_count == 10, "catalog partition")
	print("SFX_PROBE_CATALOG all=", all_rows.size(), " active=", rows.size(), " shared_only=", shared_count)
	SoundBank.enter_scene("audio_probe")
	# Allow the system audio sink to wake before independently testing each file.
	SoundBank.flat("ambience/field", -20.0)
	await create_timer(2.0).timeout
	SoundBank.shutdown()
	await create_timer(0.18).timeout
	var replayed := 0
	for row in rows:
		var id: String = row.id
		for child in root.get_node("Sfx").get_children():
			if child is AudioStreamPlayer and child.name.begins_with("Flat"):
				child.stop()
		await create_timer(0.035).timeout
		capture.clear_buffer()
		var before := SoundBank.played_total()
		SoundBank.flat(id, -8.0)
		_assert(SoundBank.played_total() == before + 1, "play start: " + id)
		replayed += 1
		await create_timer(0.21).timeout
		var audible_peak := _capture_peak(capture)
		if audible_peak < 0.00008:
			await create_timer(0.22).timeout
			audible_peak = maxf(audible_peak, _capture_peak(capture))
		_assert(audible_peak >= 0.00008, "decoded signal captured: " + id)
		var link: String = row.sources[0].url
		print("SFX_PROBE_CUE id=", id, " type=", row.recording_type, " file_peak_dbtp=", row.true_peak_dbtp, " captured_dbfs=", snappedf(linear_to_db(maxf(audible_peak, 0.00000001)), 0.01), " source=", link)

	print("SFX_PROBE_MANIFEST played=", replayed)
	SoundBank.shutdown()
	await create_timer(0.14).timeout
	capture.clear_buffer()
	SoundBank.weapon_fire("pistol", Vector3(1, 0, -1), false)
	await create_timer(0.27).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	var mixed_peak := 0.0
	for frame in frames:
		mixed_peak = maxf(mixed_peak, maxf(absf(frame.x), absf(frame.y)))
	_assert(frames.size() > 1200, "mixer produced PCM")
	_assert(mixed_peak > 0.01, "spatial shot produced non-zero PCM")
	print("SFX_PROBE_SPATIAL pcm_frames=", frames.size(), " peak_dbfs=", snappedf(linear_to_db(mixed_peak), 0.01))
	# Every class World.surface_at returns must reach its own recorded footsteps.
	var test_world := SurfaceFixture.new()
	for surface in ["dirt", "asphalt", "water", "grass", "concrete", "metal"]:
		test_world.surface = surface
		_stop_spatial()
		capture.clear_buffer()
		SoundBank.surface_step(test_world, Vector3(1, 0, -1))
		await create_timer(0.09).timeout
		var path := _last_spatial_path()
		_assert(path.contains("footsteps/%s_" % surface), "surface cue mismatch: %s -> %s" % [surface, path])
		print("SFX_PROBE_SURFACE kind=", surface, " asset=", path, " captured_dbfs=", snappedf(linear_to_db(maxf(_capture_peak(capture), 0.00000001)), 0.01))
	test_world.free()
	_stop_spatial()
	SoundBank.surface_step(null, Vector3(1, 0, -1))
	await create_timer(0.06).timeout
	_assert(_last_spatial_path().contains("footsteps/dirt_"), "no world falls back to dirt")
	print("SFX_PROBE_SURFACE kind=none asset=", _last_spatial_path())
	for state in ["menu", "gameplay", "chase", "win", "loss", "lobby"]:
		# Chase timeout is normally armed by cue_combat(), not score().
		if state == "chase":
			SoundBank.cue_combat()
		else:
			SoundBank.score(state)
		await _verify_wrap("music", state)
		var music_player := root.get_node("Sfx/Loop_music") as AudioStreamPlayer
		_assert(absf(music_player.volume_db - 0.5) < 0.01, "music trim: " + state)
		print("SFX_PROBE_TRIM channel=music state=", state, " volume_db=", snappedf(music_player.volume_db, 0.01))
	SoundBank.field_start()
	await _verify_wrap("field", "ambience/field")
	SoundBank.chute_air(true)
	await _verify_wrap("chute", "ambience/chute_air")
	SoundBank.shutdown()
	AudioServer.remove_bus_effect(bus_id, AudioServer.get_bus_effect_count(bus_id) - 1)
	for i in AudioServer.get_bus_effect_count(bus_id):
		if AudioServer.get_bus_effect(bus_id, i) is AudioEffectHardLimiter:
			AudioServer.remove_bus_effect(bus_id, i)
			break
	print("SFX_PROBE_RESULT failures=", failures)
	quit(failures)


func _verify_wrap(player_id: String, label: String) -> void:
	var player := root.get_node("Sfx/Loop_" + player_id) as AudioStreamPlayer
	_assert(player.playing and player.stream != null, "loop did not start: " + label)
	if not player.playing or player.stream == null:
		return
	var length := player.stream.get_length()
	player.seek(length - 0.12)
	await create_timer(0.39).timeout
	var p := player.get_playback_position()
	_assert(player.playing and p >= 0.10 and p < 0.48, "loop did not wrap: " + label)
	print("SFX_PROBE_LOOP kind=", label, " wrapped_pos=", snappedf(p, 0.001), " loop_len=", length)


func _stop_spatial() -> void:
	for child in root.get_node("Sfx").get_children():
		if child is AudioStreamPlayer3D:
			child.stop()


func _last_spatial_path() -> String:
	for child in root.get_node("Sfx").get_children():
		if child is AudioStreamPlayer3D and child.playing and child.stream != null:
			return child.stream.resource_path
	return ""


class SurfaceFixture extends Node:
	var surface := "asphalt"
	func surface_at(_at: Vector3) -> String:
		return surface


func _capture_peak(cap: AudioEffectCapture) -> float:
	var best := 0.0
	var n := cap.get_frames_available()
	if n > 0:
		for frame in cap.get_buffer(n):
			best = maxf(best, maxf(absf(frame.x), absf(frame.y)))
	return best
