extends SceneTree
## Run after import: godot --display-driver headless --audio-driver PulseAudio --path . --script res://tests/audio_bank_probe.gd -- --sfxtrace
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
	var rows: Array = catalog.files
	_assert(rows.size() == 79, "manifest count")
	var replayed := 0
	for row in rows:
		var id: String = row.id
		var before := SoundBank.played_total()
		SoundBank.flat(id, -8.0)
		_assert(SoundBank.played_total() == before + 1, "play start: " + id)
		replayed += 1
		await create_timer(0.032).timeout
		var unread := capture.get_frames_available()
		if unread > 0:
			capture.get_buffer(unread)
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
	SoundBank.surface_step(null, Vector3(1, 0, -1))
	var test_world := SurfaceFixture.new()
	SoundBank.surface_step(test_world, Vector3(1, 0, -1))
	test_world.free()
	for state in ["menu", "gameplay", "chase", "win", "loss", "lobby"]:
		# Chase timeout is normally armed by cue_combat(), not score().
		if state == "chase":
			SoundBank.cue_combat()
		else:
			SoundBank.score(state)
		await _verify_wrap("music", state)
	SoundBank.field_start()
	await _verify_wrap("field", "ambience/field")
	SoundBank.chute_air(true)
	await _verify_wrap("chute", "ambience/chute_air")
	SoundBank.shutdown()
	AudioServer.remove_bus_effect(bus_id, AudioServer.get_bus_effect_count(bus_id) - 1)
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


class SurfaceFixture extends Node:
	func surface_at(_at: Vector3) -> String:
		return "asphalt"
