extends Control
class_name MinimapHook
## يتعلّق على الخريطة المصغرة في الـHUD. ضغطة واحدة بتفتح شاشة الخريطة الكاملة.
## الاستخدام: عيّن map_screen في المفتش، أو خلّيه فاضي وهو بيلاقي الشاشة لوحدها.

var map_screen: MapScreen = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_open()
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		_open()
		accept_event()


func _open() -> void:
	var ms := map_screen
	if ms == null:
		ms = _find_screen()
	if ms != null:
		ms.open_map()


func _find_screen() -> MapScreen:
	var root := get_tree().current_scene
	if root == null:
		return null
	return _walk(root)


func _walk(n: Node) -> MapScreen:
	if n is MapScreen:
		return n
	for c in n.get_children():
		var r := _walk(c)
		if r != null:
			return r
	return null
