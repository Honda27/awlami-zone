extends SceneTree
var tc: Control
var frames := 0

func _initialize() -> void:
	root.size = Vector2i(844, 390)
	tc = (load("res://scripts/touch_controls.gd") as GDScript).new()
	root.add_child(tc)
	tc.size = Vector2(844, 390)
	print("INPUT_TEST size=", root.size)

func _process(_d: float) -> bool:
	frames += 1
	if frames == 2:
		var t := InputEventScreenTouch.new(); t.index = 0; t.pressed = true; t.position = Vector2(120, 280)
		root.push_input(t)
		var d := InputEventScreenDrag.new(); d.index = 0; d.position = Vector2(160, 220)
		root.push_input(d)
	if frames == 4:
		var t2 := InputEventScreenTouch.new(); t2.index = 1; t2.pressed = true; t2.position = Vector2(600, 200)
		root.push_input(t2)
		var d2 := InputEventScreenDrag.new(); d2.index = 1; d2.position = Vector2(640, 210)
		root.push_input(d2)
	if frames == 6:
		tc.press_button("fire")
	if frames == 10:
		var mv: bool = Input.is_action_pressed("move_forward")
		var lk: bool = Input.is_action_pressed("look_right")
		print("INPUT_ACTIONS move_forward=", mv, " look_right=", lk, " shots=", tc.get("shots"))
		return true
	return false
