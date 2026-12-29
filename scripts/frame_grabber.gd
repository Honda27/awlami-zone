extends Node
# ٣٠-١٢: الكوادر من جوه اللعبة بعد إعادة تحميل المشهد.
# Net.start_match() بينده reload_current_scene، فـmain.gd بيتحرّر — وأي مؤقت مربوط
# بيه بيروح على instance ميت (ده سبب صفر FRAME_SAVED في رنّين متتاليين).
# العقدة دي بتتحط تحت root فبتفضل عايشة بعد الـreload، وبتصوّر من الـviewport الحقيقي.
# الكادر بيتاخد من حالة اللاعب الفعلية (air/on_floor) ومش من وقت أعمى،
# وفي وقت احتياطي لو الحالة ما جاتش.

const OUT := "/tmp/run-out"

var _t := 0.0
var _done := {}
var _player: Node = null
var _last_tick := 0.0

func _process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		var cs := get_tree().current_scene
		if cs != null:
			var p = cs.get("player")
			if p != null and is_instance_valid(p):
				_player = p
	var air := ""
	var on_floor := false
	if _player != null and is_instance_valid(_player):
		air = String(_player.get("air"))
		on_floor = bool(_player.is_on_floor())
	if not _done.has("lobby") and _t >= 3.0:
		_grab("lobby", air)
	if not _done.has("plane") and (air == "plane" or _t >= 12.0):
		_grab("plane", air)
	if not _done.has("chute") and (air == "chute" or _t >= 30.0):
		_grab("chute", air)
	if not _done.has("ground") and ((air == "ground" and on_floor) or _t >= 600.0):
		_grab("ground", air)
	if _t - _last_tick >= 60.0:
		_last_tick = _t
		print("FRAME_TICK t=", snappedf(_t, 0.1), " air=", air, " floor=", on_floor, " done=", _done.size())
	if _done.size() >= 4:
		set_process(false)
		print("FRAME_DONE n=", _done.size(), " t=", snappedf(_t, 0.1))

func _grab(nm: String, air: String) -> void:
	_done[nm] = true
	var vp := get_viewport()
	var img: Image = vp.get_texture().get_image() if vp != null else null
	if img == null:
		print("FRAME_SAVED name=", nm, " bytes=-1 err=no_image")
		return
	var p := "%s/frame_%s.png" % [OUT, nm]
	var err := img.save_png(p)
	var sz := -1
	if err == OK and FileAccess.file_exists(p):
		sz = FileAccess.get_file_as_bytes(p).size()
	print("FRAME_SAVED name=", nm, " bytes=", sz, " err=", err,
		" px=", img.get_width(), "x", img.get_height(),
		" air=", air, " t=", snappedf(_t, 0.1))
