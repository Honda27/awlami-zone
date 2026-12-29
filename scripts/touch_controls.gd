extends Control
# ٢٩-١٢ (main ١٠:٢٢): طبقة تحكم الموبايل — معيار الشوترات: عصا شمال، سحب يمين، أزرار.
# مخرج واحد: كل حاجة بتكتب في InputMap actions، والكود بيقرا منها. مفيش مسار تاني.

@export var stick_radius := 90.0
@export var look_sensitivity := 0.35
@export var fire_threshold := 0.0

var move_vec := Vector2.ZERO
var look_delta := Vector2.ZERO
var shots := 0
var _stick_id := -1
var _stick_center := Vector2.ZERO
var _look_id := -1
var _look_last := Vector2.ZERO
var _btn := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	# منطقة العصا: النص الشمال من الشاشة. الباقي للكاميرا.
	print("INPUT ready stick_radius=", stick_radius, " sens=", look_sensitivity)


func _act(name: String, on: bool) -> void:
	if InputMap.has_action(name):
		Input.action_press(name, 1.0) if on else Input.action_release(name)


func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		var half := size.x * 0.5
		if t.pressed:
			if t.position.x < half and _stick_id < 0:
				_stick_id = t.index
				_stick_center = t.position
			elif t.position.x >= half and _look_id < 0:
				_look_id = t.index
				_look_last = t.position
		else:
			if t.index == _stick_id:
				_stick_id = -1
				move_vec = Vector2.ZERO
				for a in ["move_forward", "move_back", "move_left", "move_right"]:
					_act(a, false)
			if t.index == _look_id:
				_look_id = -1
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		if d.index == _stick_id:
			var v: Vector2 = (d.position - _stick_center) / stick_radius
			if v.length() > 1.0:
				v = v.normalized()
			move_vec = v
			_act("move_forward", v.y < -0.15)
			_act("move_back", v.y > 0.15)
			_act("move_left", v.x < -0.15)
			_act("move_right", v.x > 0.15)
			print("INPUT move_vec=(", snappedf(v.x, 0.01), ",", snappedf(v.y, 0.01), ")")
		elif d.index == _look_id:
			look_delta = (d.position - _look_last) * look_sensitivity
			_look_last = d.position
			_act("look_left", look_delta.x < -1.0)
			_act("look_right", look_delta.x > 1.0)
			_act("look_up", look_delta.y < -1.0)
			_act("look_down", look_delta.y > 1.0)
			print("INPUT look_delta=(", snappedf(look_delta.x, 0.01), ",", snappedf(look_delta.y, 0.01), ")")


func press_button(name: String) -> void:
	_act(name, true)
	if name == "fire":
		shots += 1
		print("FIRE shots=", shots)
	await get_tree().create_timer(0.06).timeout
	_act(name, false)
