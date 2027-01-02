extends CanvasLayer
class_name MapScreen
## شاشة خريطة كاملة مستقلة — ٦ أوامر + اسم المنطقة.
##
## ١) فتح/غلق (toggle)           toggle_map()
## ٢) زوم داخل/خارج (٣ مستويات)  zoom_in() / zoom_out()
## ٣) توسيط على اللاعب            center_on_player()
## ٤) تعليم الموضع الحالي         mark_current_position()
## ٥) إضافة علامة                 add_marker(world_pos)
## ٦) إزالة علامة                 remove_last_marker() / remove_marker_at(world_pos)
## + اسم المنطقة من data/zone_region_names.json — region_name_at(pos)
##
## الأفعال بتتسجل في InputMap لوحدها لو مش موجودة، فالمشروع مش محتاج تعديل يدوي.

signal opened
signal closed
signal marker_added(world_pos: Vector2)
signal marker_removed(world_pos: Vector2)
signal zoom_changed(level: int, world_scale: float)
signal region_changed(region_name: String)

## ٣ مستويات زوم = مضاعفات على مقياس الملاءمة (اللي بيخلي الأرض كلها في الشاشة)
const ZOOM_STEPS: Array[float] = [1.0, 2.0, 4.0]
const FIT_MARGIN := 0.92
const DEFAULT_ZOOM := 0
const WORLD_SIZE := Vector2(400, 400)
const REGION_FILE := "res://data/zone_region_names.json"

const COL_MARKER := Color(0.95, 0.25, 0.20)
const COL_HERE := Color(0.20, 0.85, 0.35)
const COL_PLAYER := Color(1.0, 1.0, 1.0)
const COL_LEADER_RING := Color(1.0, 1.0, 1.0)

var is_open := false
var zoom_index := DEFAULT_ZOOM
var zoom_scales: Array[float] = [1.0, 2.0, 4.0]
var player: Node2D = null
var follow_player := true
var region_file := REGION_FILE
var world_size := WORLD_SIZE

var _root: Control
var _view: Control
var _world: Node2D
var _canvas: MapCanvas
var _markers: Node2D
var _here: Node2D
var _player_dot: Node2D
var _region_label: Label
var _zoom_label: Label
var _hint: Label
var _marker_nodes: Array[Node2D] = []
var _squad_nodes: Array[Node2D] = []
var squad_units: Array = []
var _last_region := ""


func _enter_tree() -> void:
	_ensure_actions()


func _ready() -> void:
	_build_ui()
	_compute_scales()
	RegionNames.load_file(region_file, world_size)
	_canvas.setup(world_size, RegionNames.cells, RegionNames.biomes)
	_rebuild_markers()
	apply_zoom()
	center_on_player()
	_root.visible = false


func toggle_map() -> void:
	if is_open:
		close_map()
	else:
		open_map()


func open_map() -> void:
	if is_open:
		return
	is_open = true
	_root.visible = true
	center_on_player()
	_refresh_region_label()
	opened.emit()


func close_map() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	closed.emit()


func _screen_size() -> Vector2:
	# حجم الشاشة الحقيقي. في الهيدلس الشاشة بتبقى ٦٤×٦٤، فبنرجع لحجم المشروع
	# عشان القياس في الاختبار يبقى نفس قياس اللعب.
	var vp := _view.size if _view != null else Vector2.ZERO
	if vp.x < 320.0 or vp.y < 240.0:
		vp = Vector2(
			float(ProjectSettings.get_setting("display/window/size/viewport_width", 1152)),
			float(ProjectSettings.get_setting("display/window/size/viewport_height", 648)))
	return vp


func _compute_scales() -> void:
	# المقياس اللي بيخلي الأرض كلها جوه الشاشة، وبعده مستويين أقرب
	var vp := _screen_size()
	var fit: float = min(vp.x / world_size.x, vp.y / world_size.y) * FIT_MARGIN
	zoom_scales = []
	for k in ZOOM_STEPS:
		zoom_scales.append(fit * k)


func zoom_scale() -> float:
	if zoom_scales.size() != ZOOM_STEPS.size():
		_compute_scales()
	return zoom_scales[zoom_index]


func zoom_in() -> bool:
	if zoom_index >= ZOOM_STEPS.size() - 1:
		return false
	zoom_index += 1
	apply_zoom()
	return true


func zoom_out() -> bool:
	if zoom_index <= 0:
		return false
	zoom_index -= 1
	apply_zoom()
	return true


func apply_zoom() -> void:
	_compute_scales()
	var s := zoom_scale()
	_world.scale = Vector2(s, s)
	_zoom_label.text = "زوم %d/%d · %.2f×" % [zoom_index + 1, ZOOM_STEPS.size(), s]
	_counter_scale_pins(s)
	_rebuild_squad()
	center_on_player()
	zoom_changed.emit(zoom_index, s)


func visible_span() -> Vector2:
	return _screen_size() / zoom_scale()


func center_on_player() -> void:
	if player == null or _view == null:
		return
	var vp := _screen_size()
	var s := zoom_scale()
	_world.position = vp * 0.5 - player.global_position * s


func mark_current_position() -> Vector2:
	if player == null:
		return Vector2.INF
	var p := player.global_position
	_here.position = p
	_here.visible = true
	_counter_scale_pins(zoom_scale())
	_refresh_region_label()
	return p


func add_marker(world_pos: Vector2) -> bool:
	if not is_open:
		return false
	if MapState.markers.has(world_pos):
		return false
	MapState.add_marker(world_pos)
	_add_marker_node(world_pos)
	marker_added.emit(world_pos)
	return true


func remove_last_marker() -> Vector2:
	var p := MapState.remove_last()
	if p == Vector2.INF:
		return Vector2.INF
	_rebuild_markers()
	marker_removed.emit(p)
	return p


func remove_marker_at(world_pos: Vector2) -> bool:
	if not MapState.remove_marker(world_pos):
		return false
	_rebuild_markers()
	marker_removed.emit(world_pos)
	return true


func set_squad_units(units: Array) -> void:
	## وحدات الفريق من SquadManager.map_units(): {i, role, pos, color, px, is_leader}
	squad_units = units.duplicate()
	_rebuild_squad()


func squad_unit_count() -> int:
	return squad_units.size()


func marker_count() -> int:
	return MapState.count()


func region_name_at(pos: Vector2) -> String:
	return RegionNames.name_at(pos)


func region_name_here() -> String:
	return region_name_at(player.global_position) if player != null else ""


func _refresh_region_label() -> void:
	var nm := region_name_here()
	_last_region = nm
	_region_label.text = nm if nm != "" else "منطقة غير معروفة"
	region_changed.emit(_region_label.text)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map_toggle"):
		toggle_map()
		get_viewport().set_input_as_handled()
		return
	if not is_open:
		return
	if event.is_action_pressed("map_zoom_in"):
		zoom_in()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map_zoom_out"):
		zoom_out()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map_center"):
		center_on_player()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map_mark_add"):
		mark_current_position()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map_mark_remove"):
		remove_last_marker()
		get_viewport().set_input_as_handled()


static func _ensure_actions() -> void:
	_action("map_toggle", [KEY_M])
	_action("map_zoom_in", [KEY_EQUAL, KEY_KP_ADD])
	_action("map_zoom_out", [KEY_MINUS, KEY_KP_SUBTRACT])
	_action("map_center", [KEY_C])
	_action("map_mark_add", [KEY_SPACE])
	_action("map_mark_remove", [KEY_DELETE])


static func _action(nm: String, keys: Array) -> void:
	if not InputMap.has_action(nm):
		InputMap.add_action(nm)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(nm, ev)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.09, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	_view = Control.new()
	_view.name = "View"
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.clip_contents = true
	_root.add_child(_view)

	_world = Node2D.new()
	_world.name = "World"
	_view.add_child(_world)

	_canvas = MapCanvas.new()
	_canvas.name = "Canvas"
	_world.add_child(_canvas)

	_markers = Node2D.new()
	_markers.name = "Markers"
	_world.add_child(_markers)

	_here = _make_pin(COL_HERE, 1.6)
	_here.name = "Here"
	_here.visible = false
	_world.add_child(_here)

	_player_dot = _make_pin(COL_PLAYER, 1.0)
	_player_dot.name = "PlayerDot"
	_world.add_child(_player_dot)

	_region_label = Label.new()
	_region_label.name = "RegionLabel"
	_region_label.position = Vector2(24, 18)
	_region_label.add_theme_font_size_override("font_size", 30)
	_region_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_region_label.text_direction = Control.TEXT_DIRECTION_RTL
	_root.add_child(_region_label)

	_zoom_label = Label.new()
	_zoom_label.name = "ZoomLabel"
	_zoom_label.position = Vector2(24, 58)
	_zoom_label.add_theme_font_size_override("font_size", 18)
	_zoom_label.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
	_zoom_label.text_direction = Control.TEXT_DIRECTION_RTL
	_root.add_child(_zoom_label)

	var bar := ColorRect.new()
	bar.name = "HintBar"
	bar.color = Color(0.03, 0.03, 0.05, 0.85)
	bar.position = Vector2(0, 604)
	bar.size = Vector2(1152, 44)
	_root.add_child(bar)

	_hint = Label.new()
	_hint.name = "Hint"
	_hint.text = "فتح/غلق M · زوم + و- · توسيط C · علّم موضعك مسافة · إزالة علامة Del"
	_hint.position = Vector2(24, 612)
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
	_hint.text_direction = Control.TEXT_DIRECTION_RTL
	_root.add_child(_hint)


func _make_pin(col: Color, size_mul: float) -> Node2D:
	var n := Node2D.new()
	var poly := Polygon2D.new()
	var s := 7.0 * size_mul
	poly.polygon = PackedVector2Array([
		Vector2(0, -s * 1.6), Vector2(s, 0), Vector2(0, s * 1.6), Vector2(-s, 0)])
	poly.color = col
	n.add_child(poly)
	return n


func _add_marker_node(world_pos: Vector2) -> void:
	var n := _make_pin(COL_MARKER, 1.2)
	n.position = world_pos
	n.scale = Vector2.ONE / zoom_scale()
	_markers.add_child(n)
	_marker_nodes.append(n)


func _rebuild_markers() -> void:
	for n in _marker_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_marker_nodes.clear()
	for p in MapState.markers:
		_add_marker_node(p)


func _rebuild_squad() -> void:
	## وحدات الفريق. اللي أقرب من حجم العلامة على الشاشة بيتجمعوا في علامة واحدة
	## ومعاها العدد — عشان فريق على ٢ متر ميبقاش نقطة واحدة ملهاش معنى.
	for n in _squad_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_squad_nodes.clear()
	if _world == null:
		return
	var zs := maxf(zoom_scale(), 0.0001)
	var groups: Array = []
	for u in squad_units:
		var pos: Vector2 = u.get("pos", Vector2.ZERO)
		var px := float(u.get("px", 10))
		var merged := false
		for g in groups:
			if (pos - (g["pos"] as Vector2)).length() * zs < maxf(px, float(g["px"])):
				g["count"] = int(g["count"]) + 1
				g["is_leader"] = bool(g["is_leader"]) or bool(u.get("is_leader", false))
				merged = true
				break
		if not merged:
			groups.append({"pos": pos, "color": String(u.get("color", "#ffffff")),
				"px": px, "is_leader": bool(u.get("is_leader", false)), "count": 1})
	for g in groups:
		var n := Node2D.new()
		var px := float(g["px"])
		var half := px * 0.5 / zs
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array([Vector2(0, -half), Vector2(half, 0), Vector2(0, half), Vector2(-half, 0)])
		poly.color = Color(String(g["color"]))
		n.add_child(poly)
		if bool(g["is_leader"]):
			var ring := Line2D.new()
			ring.width = 2.0 / zs
			ring.default_color = COL_LEADER_RING
			ring.closed = true
			var pts := PackedVector2Array()
			for k in 16:
				var a := TAU * float(k) / 16.0
				pts.append(Vector2(cos(a), sin(a)) * half * 1.7)
			ring.points = pts
			n.add_child(ring)
		if int(g["count"]) > 1:
			var lb := Label.new()
			lb.text = str(int(g["count"]))
			lb.add_theme_font_size_override("font_size", 13)
			lb.add_theme_color_override("font_color", Color(1, 1, 1))
			lb.add_theme_color_override("font_outline_color", Color(0, 0, 0))
			lb.add_theme_constant_override("outline_size", 4)
			lb.scale = Vector2.ONE / zs
			lb.position = Vector2(half * 1.4, -half * 3.2)
			n.add_child(lb)
		n.position = g["pos"]
		_world.add_child(n)
		_squad_nodes.append(n)


func squad_cluster_count() -> int:
	return _squad_nodes.size()


func _counter_scale_pins(s: float) -> void:
	var inv := Vector2.ONE / s
	for n in _marker_nodes:
		if is_instance_valid(n):
			n.scale = inv
	_here.scale = inv
	_player_dot.scale = inv


func _process(_dt: float) -> void:
	if not is_open or player == null:
		return
	_player_dot.position = player.global_position
	if follow_player:
		center_on_player()
	# الاسم بيتابع اللاعب وهو ماشي، مش بس لحظة الفتح
	var nm := region_name_here()
	if nm != _last_region:
		_last_region = nm
		_refresh_region_label()
