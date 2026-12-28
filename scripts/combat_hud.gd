extends CanvasLayer
# واجهة القتال. بعد ما تعملها: setup(جسم لاعبك)

var body: Node3D
var weapon := "rifle"
var alive := true
var holding := false
var wait := 0.0
var info := Label.new()
var cross := Label.new()
var feed := VBoxContainer.new()
var touch := DisplayServer.is_touchscreen_available()
var actions := {}        # زرار -> وظيفة، للمس بأكتر من صباع
var fire_button: Button
var fire_finger := -1

func setup(player: Node3D) -> void:
	body = player

func _ready() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place(root, cross, Control.PRESET_CENTER, Vector2(-10, -22))
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 36)
	_place(root, info, Control.PRESET_CENTER_BOTTOM, Vector2(-220, -70))
	info.add_theme_font_size_override("font_size", 30)
	_place(root, feed, Control.PRESET_TOP_LEFT, Vector2(20, 100))

	info.text = "دم ١٠٠ | بندقية ٣٠/١٢٠"

	fire_button = _button(root, "اضرب", Vector2(-200, -220), Vector2(160, 160))
	_bind(fire_button, _start_fire)
	_bind(_button(root, "تعمير", Vector2(-360, -130), Vector2(130, 90)), Combat.reload)
	_bind(_button(root, "بدّل", Vector2(-360, -240), Vector2(130, 90)), _next_weapon)
	if not touch:
		fire_button.button_up.connect(func(): holding = false)

	Combat.my_state.connect(_on_state)
	Combat.hit_confirmed.connect(_on_hit)
	Combat.killed.connect(_on_killed)
	Combat.shot.connect(_on_shot)

func _bind(button: Button, action: Callable) -> void:
	if touch:
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		actions[button] = action
	else:
		button.button_down.connect(action)

func _start_fire() -> void:
	holding = true
	_try_fire()

# أزرار Godot العادية مابتستقبلش تاني صباع وأنت ماسك الجوي ستيك
func _input(event: InputEvent) -> void:
	if not touch or not event is InputEventScreenTouch:
		return
	if event.pressed:
		for button: Button in actions:
			if button.get_global_rect().has_point(event.position):
				if button == fire_button:
					fire_finger = event.index
				actions[button].call()
	elif event.index == fire_finger:
		fire_finger = -1
		holding = false

func _place(root: Control, node: Control, preset: Control.LayoutPreset, offset: Vector2) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(node)
	node.set_anchors_and_offsets_preset(preset)
	node.position += offset

func _button(root: Control, text: String, offset: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	root.add_child(b)
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = offset.x
	b.offset_top = offset.y
	b.offset_right = offset.x + size.x
	b.offset_bottom = offset.y + size.y
	return b

func _process(delta: float) -> void:
	wait -= delta
	var automatic: bool = Combat.WEAPONS[weapon].auto
	if holding and automatic:
		_try_fire()
	if not touch:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null:
			if automatic or not holding:
				_try_fire()
			holding = true
		elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			holding = false

# يصوّب على اللي في نص الشاشة
func _try_fire() -> void:
	if wait > 0.0 or not alive or not is_instance_valid(body):
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	wait = Combat.WEAPONS[weapon].rate
	var center := get_viewport().get_visible_rect().size / 2.0
	var start := camera.project_ray_origin(center)
	var target := start + camera.project_ray_normal(center) * 500.0
	var query := PhysicsRayQueryParameters3D.create(start, target)
	if body is CollisionObject3D:
		query.exclude = [body.get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		target = hit.position
	var from := body.global_position + Vector3.UP * (Combat.feet_offset + Combat.eye_height)
	Combat.fire(from, (target - from).normalized())

func _next_weapon() -> void:
	var names := Combat.WEAPONS.keys()
	Combat.switch_weapon(names[(names.find(weapon) + 1) % names.size()])

func _on_state(hp: int, armor: int, ammo: int, reserve: int, new_weapon: String, reloading: bool) -> void:
	weapon = new_weapon
	alive = hp > 0
	var extra := "  (بيعمّر...)" if reloading else ""
	info.text = "دم %d | درع %d | %s %d/%d%s" % [hp, armor, weapon, ammo, reserve, extra]
	if ammo == 0 and reserve > 0 and not reloading:
		Combat.reload.call_deferred()

func _on_hit(damage: int, head: bool) -> void:
	cross.text = "✕ %d" % damage
	cross.modulate = Color.RED if head else Color.ORANGE
	await get_tree().create_timer(0.15).timeout
	cross.text = "+"
	cross.modulate = Color.WHITE

func _on_killed(victim: int, killer: int, gun: String, head: bool) -> void:
	var line := Label.new()
	line.text = "%d قتل %d بـ %s%s" % [killer, victim, gun, " (راس)" if head else ""]
	feed.add_child(line)
	get_tree().create_timer(4.0).timeout.connect(line.queue_free)

# خط الطلقة
func _on_shot(_id: int, _gun: String, from: Vector3, ends: PackedVector3Array) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for end in ends:
		mesh.surface_add_vertex(from + Vector3.DOWN * 0.2)
		mesh.surface_add_vertex(end)
	mesh.surface_end()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.85, 0.4)
	var tracer := MeshInstance3D.new()
	tracer.mesh = mesh
	tracer.material_override = material
	get_tree().current_scene.add_child(tracer)
	get_tree().create_timer(0.06).timeout.connect(tracer.queue_free)
