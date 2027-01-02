extends SceneTree
## Walks the 37 game events in match order through the real Sfx API.
## Each event must produce at least one play (played_total delta or a live loop),
## and every event prints one SCENARIO line that can be counted from the log.

const SB = preload("res://scripts/sfx.gd")

var failures := 0
var events := 0

func _initialize() -> void:
	call_deferred("_run")

func _event(name: String, before: int, loop_player: String = "") -> void:
	events += 1
	var played: int = SB.played_total() - before
	var ok := played > 0
	if loop_player != "":
		var p := root.get_node_or_null("Sfx/" + loop_player) as AudioStreamPlayer
		ok = p != null and p.playing
	if not ok:
		failures += 1
		push_error("SCENARIO_SILENT " + name)
	print("SCENARIO event=", name, " calls=", played, " ok=", ok)

func _run() -> void:
	await process_frame
	await process_frame
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var at := Vector3(2, 0, -3)

	SB.enter_scene("menu")
	var b := SB.played_total()
	SB.score("menu")
	await create_timer(0.20).timeout
	_event("21_music_menu", b, "Loop_music")

	b = SB.played_total(); SB.flat("stingers/menu", -2.0); await create_timer(0.10).timeout
	_event("menu_stinger", b)

	b = SB.played_total(); SB.flat("ui/tap"); await create_timer(0.08).timeout
	_event("23_ui_tap", b)

	b = SB.played_total()
	SB.enter_scene("lobby"); SB.score("lobby"); SB.flat("notifications/message"); await create_timer(0.20).timeout
	_event("26_net_message", b, "Loop_music")

	b = SB.played_total(); SB.flat("notifications/error"); await create_timer(0.08).timeout
	_event("27_net_error", b)

	b = SB.played_total()
	SB.enter_scene("plane"); SB.music_stop(); SB.announce("countdown"); await create_timer(0.15).timeout
	_event("15_plane", b)

	b = SB.played_total(); SB.enter_scene("free_fall"); SB.chute_air(true); await create_timer(0.20).timeout
	_event("14_chute_air", b, "Loop_chute")

	b = SB.played_total(); SB.enter_scene("parachute"); SB.play("gameplay/chute_open", at, -2.0); await create_timer(0.12).timeout
	_event("13_chute_open", b)

	b = SB.played_total(); SB.enter_scene("landing"); SB.play("land", at, -4.0); SB.announce("start"); await create_timer(0.12).timeout
	_event("12_land", b)

	b = SB.played_total()
	SB.chute_air(false); SB.enter_scene("gameplay"); SB.field_start(); SB.score("gameplay")
	await create_timer(0.20).timeout
	_event("22_ambience_field", b, "Loop_field")

	# footsteps: all six surface classes the map reader returns
	var fixture := Fixture.new()
	for surface in ["dirt", "asphalt", "water", "grass", "concrete", "metal"]:
		fixture.surface = surface
		for i in 10:
			b = SB.played_total()
			SB.surface_step(fixture, at)
			await create_timer(0.09).timeout
			_event("10_footsteps_" + surface, b)
	fixture.free()

	# weapons: every weapon id, local then remote
	for w in SB.WEAPONS:
		b = SB.played_total(); SB.weapon_fire(w, at, true); await create_timer(0.07).timeout
		_event("1_fire_local_" + w, b)
	b = SB.played_total(); SB.weapon_fire("m416", at, false); await create_timer(0.10).timeout
	_event("2_fire_remote", b)

	b = SB.played_total(); SB.play("weapons/mag_out", at, -2.0); await create_timer(0.08).timeout
	_event("3_reload_out", b)
	b = SB.played_total()
	SB.play("weapons/mag_in", at, -2.0); SB.play("weapons/reload_end", at, -5.0)
	await create_timer(0.10).timeout
	_event("4_reload_in", b)

	b = SB.played_total(); SB.dry_fire(); await create_timer(0.08).timeout
	_event("5_dry_fire", b)

	b = SB.played_total()
	SB.flat("gameplay/hit_marker"); SB.flat("gameplay/hit_head")
	await create_timer(0.10).timeout
	_event("6_hit_marker", b)

	b = SB.played_total(); SB.hurt(false); await create_timer(0.08).timeout
	_event("7_hurt", b)
	await create_timer(0.40).timeout
	b = SB.played_total(); SB.hurt(true); await create_timer(0.10).timeout
	_event("7_hurt_heavy", b)

	b = SB.played_total(); SB.flat("gameplay/downed"); await create_timer(0.08).timeout
	_event("8_downed", b)

	b = SB.played_total(); SB.kill_confirm(); await create_timer(0.08).timeout
	_event("37_kill_confirm", b)

	b = SB.played_total()
	SB.pickup("m416"); SB.pickup("ammo"); SB.pickup("armor"); SB.pickup("medkit")
	await create_timer(0.14).timeout
	_event("28_pickup", b)

	b = SB.played_total(); SB.loot_drop(at); await create_timer(0.08).timeout
	_event("36_drop_loot", b)

	b = SB.played_total(); SB.heal_start("bandage", at); await create_timer(0.10).timeout
	_event("29_heal_bandage", b)
	b = SB.played_total(); SB.heal_start("medkit", at); await create_timer(0.10).timeout
	_event("29_heal_med", b)
	b = SB.played_total(); SB.heal_done(at); await create_timer(0.10).timeout
	_event("30_heal_done", b)

	b = SB.played_total(); SB.revive_done(at); await create_timer(0.10).timeout
	_event("31_revive", b)

	b = SB.played_total(); SB.crate_descend(at); await create_timer(0.10).timeout
	_event("32_crate_descend", b)
	b = SB.played_total(); SB.crate_land(at); await create_timer(0.10).timeout
	_event("33_crate_land", b)

	b = SB.played_total(); SB.weapon_swap(); await create_timer(0.08).timeout
	_event("34_weapon_swap", b)

	b = SB.played_total(); SB.vehicle_enter(at); await create_timer(0.10).timeout
	_event("35_vehicle_door", b)
	b = SB.played_total(); SB.vehicle_engine(true); await create_timer(0.20).timeout
	_event("35_vehicle_engine", b, "Loop_engine")
	SB.vehicle_engine(false)
	await create_timer(0.08).timeout
	events += 1
	var eng := root.get_node_or_null("Sfx/Loop_engine") as AudioStreamPlayer
	var stopped := eng == null or not eng.playing
	if not stopped:
		failures += 1
		push_error("SCENARIO_SILENT 35_vehicle_engine_off")
	print("SCENARIO event=35_vehicle_engine_off calls=0 ok=", stopped)
	b = SB.played_total(); SB.vehicle_exit(at); await create_timer(0.08).timeout
	_event("35_vehicle_exit", b)

	b = SB.played_total()
	SB.flat("notifications/warning", -4.0); SB.announce("shrink")
	await create_timer(0.12).timeout
	_event("18_zone_warning", b)

	b = SB.played_total(); SB.play("explosion", at, 3.0); await create_timer(0.12).timeout
	_event("16_explosion", b)
	b = SB.played_total(); SB.play("gameplay/impact", at, -8.0); await create_timer(0.08).timeout
	_event("17_bullet_impact", b)
	b = SB.played_total(); SB.flat("gameplay/jump"); await create_timer(0.08).timeout
	_event("11_jump", b)

	b = SB.played_total(); SB.announce("final-two"); await create_timer(0.12).timeout
	_event("announcer_final_two", b)
	b = SB.played_total(); SB.enter_scene("death"); SB.flat("gameplay/eliminated"); await create_timer(0.10).timeout
	_event("9_death", b)

	b = SB.played_total(); SB.enter_scene("end_win"); SB.score("win"); SB.announce("win"); await create_timer(0.20).timeout
	_event("19_win", b, "Loop_music")
	b = SB.played_total(); SB.enter_scene("end_loss"); SB.score("loss"); SB.announce("lose"); await create_timer(0.20).timeout
	_event("20_loss", b, "Loop_music")

	b = SB.played_total(); SB.score("chase"); await create_timer(0.20).timeout
	_event("21_music_chase", b, "Loop_music")

	b = SB.played_total()
	SB.flat("ui/open"); SB.flat("ui/close"); SB.flat("ui/back")
	await create_timer(0.10).timeout
	_event("24_ui_panels", b)
	b = SB.played_total(); SB.flat("ui/tab_switch"); await create_timer(0.08).timeout
	_event("25_ui_tab", b)
	b = SB.played_total(); SB.flat("ui/select"); SB.flat("ui/toggle"); await create_timer(0.10).timeout
	_event("26_ui_select", b)

	SB.shutdown()
	print("SCENARIO_RESULT events=", events, " silent=", failures)
	quit(failures)


class Fixture extends Node:
	var surface := "dirt"
	func surface_at(_at: Vector3) -> String:
		return surface
