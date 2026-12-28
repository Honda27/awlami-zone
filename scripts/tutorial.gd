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

const STEPS := [
	{"key": "move", "text": "اتحرك بالعصا أو WASD — ٣ أمتار تكفي"},
	{"key": "aim", "text": "اضغط التصويب مرة واحدة"},
	{"key": "run", "text": "اجري: حرّك للآخر + زرار الجري"},
]

func _ready() -> void:
	if _done_before():
		queue_free()
		return
	print("TUTORIAL_START steps=", STEPS.size())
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
	if _t > _timeout:
		print("TUTORIAL_TIMEOUT step=", _step)
		_mark_done()
		queue_free()
		return
	if _step == 0:
		var p: Vector3 = player.global_position
		if _last == Vector3.ZERO:
			_last = p
		_moved += Vector2(p.x - _last.x, p.z - _last.z).length()
		_last = p
		if _moved >= 3.0:
			_advance("moved_m=%.2f" % _moved)
	elif _step == 1:
		if bool(player.get("aiming")):
			_advance("aiming=1")
	elif _step == 2:
		var spd: float = 0.0
		if player.get("speed") != null:
			spd = float(player.get("speed"))
		if spd > 6.0:
			_advance("speed=%.1f" % spd)

func _advance(info: String) -> void:
	print("TUTORIAL step=", _step, " key=", STEPS[_step]["key"], " ok=1 ", info)
	_step += 1
	if _step >= STEPS.size():
		print("TUTORIAL_DONE")
		_mark_done()
		queue_free()
		return
	_show()
