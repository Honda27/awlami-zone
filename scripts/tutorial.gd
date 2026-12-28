extends Node
# تعليم أول ٦٠ ثانية — ٣ خطوات مقيسة من حالة اللاعب نفسها، مش من مؤقت.
# كل خطوة بتتقفل بحدث حقيقي: مشي فعلي · تصويب فعلي · جري فعلي.
# بتشتغل مرة واحدة على الجهاز (user://tutorial_done.txt).

var player: Node3D = null
var hud = null
var _step := 0
var _moved := 0.0
var _last := Vector3.ZERO
var _t := 0.0
var _timeout := 90.0
var _speed_now := 0.0
var _harness := false
var _hz_t := 0.0

const STEPS := [
	{"key": "move", "text": "اتحرك بالعصا أو WASD — ٣ أمتار تكفي"},
	{"key": "aim", "text": "اضغط التصويب مرة واحدة"},
	{"key": "run", "text": "اجري: حرّك للآخر + زرار الجري"},
]

func _ready() -> void:
	if _done_before():
		queue_free()
		return
	_harness = OS.get_cmdline_user_args().has("--tuttest")
	print("TUTORIAL_START steps=", STEPS.size(), " harness=", _harness)
	_show()

func _done_before() -> bool:
	var f := FileAccess.open("user://tutorial_done.txt", FileAccess.READ)
	if f == null:
		return false
	return f.get_as_text().strip_edges() == "1"

func _mark_done() -> void:
	var f := FileAccess.open("user://tutorial_done.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("1")

func _say(text: String) -> void:
	if hud != null and hud.has_method("say"):
		hud.say(text)

func _show() -> void:
	if _step < STEPS.size():
		_say(String(STEPS[_step]["text"]))
		print("TUTORIAL step=", _step, " key=", STEPS[_step]["key"], " shown=1")

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_t += delta
	_harness_tick(delta)
	if _t > _timeout:
		print("TUTORIAL_TIMEOUT step=", _step)
		_mark_done()
		queue_free()
		return
	if _step == 0:
		var p: Vector3 = player.global_position
		if _last == Vector3.ZERO:
			_last = p
		var _d := Vector2(p.x - _last.x, p.z - _last.z).length()
		_moved += _d
		_speed_now = lerp(_speed_now, _d / maxf(delta, 0.0001), 0.2)
		_last = p
		if _moved >= 3.0:
			_advance("moved_m=%.2f" % _moved)
	elif _step == 1:
		if bool(player.get("aiming")):
			_advance("aiming=1")
	elif _step == 2:
		# 28-12: السرعة من فرق الموضع — `speed` في player.gd متغيّر محلي مش عضو.
		if _speed_now > 6.0:
			_advance("speed=%.1f m/s" % _speed_now)

func _harness_tick(delta: float) -> void:
	# تشغيل آلي للاختبار بس (--tuttest): بيضغط تصويب ثم يقفل التصويب ويجري.
	if not _harness or player == null:
		return
	_hz_t += delta
	if _step == 1 and _hz_t > 1.0:
		player.set("aiming", true)
		print("TUTORIAL_HARNESS press=aim step=", _step)
		_hz_t = 0.0
	elif _step == 2 and _hz_t > 1.0:
		player.set("aiming", false)
		var w := InputEventKey.new()
		w.physical_keycode = KEY_W
		w.pressed = true
		Input.parse_input_event(w)
		var sh := InputEventKey.new()
		sh.physical_keycode = KEY_SHIFT
		sh.pressed = true
		Input.parse_input_event(sh)
		print("TUTORIAL_HARNESS press=run step=", _step)
		_hz_t = 0.0

func _advance(info: String) -> void:
	print("TUTORIAL step=", _step, " key=", STEPS[_step]["key"], " ok=1 ", info)
	_step += 1
	if _step >= STEPS.size():
		print("TUTORIAL_DONE")
		_mark_done()
		queue_free()
		return
	_show()
