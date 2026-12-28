extends Node3D
var t := 0
var idx := 0
var chars := []
var cam: Camera3D
const NAMES := ["Awlamy_Nour", "Awlamy_Hassan", "Awlamy_Aqab", "Awlamy_Durriya"]

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.10, 0.11, 0.13)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.74, 0.78)
	e.ambient_light_energy = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, 32, 0)
	sun.light_energy = 1.8
	sun.shadow_enabled = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 2.0
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 30.0
	add_child(cam)
	cam.current = true

var current: Node3D = null

func _spawn(nm: String) -> Node3D:
	if current != null and is_instance_valid(current):
		remove_child(current)
		current.free()
	current = null
	var path := "/tmp/az/models/char/roster/%s.glb" % nm
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		print("FAIL ", nm)
		return null
	var n: Node3D = doc.generate_scene(st)
	add_child(n)
	current = n
	var box := AABB()
	var first := true
	for mi in _meshes(n):
		var a: AABB = mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	if box.size.y > 0.001:
		var k := 1.75 / box.size.y
		n.scale = Vector3(k, k, k)
		n.position.y = -box.position.y * k
	for apx in n.find_children("*", "AnimationPlayer", true, false):
		var ap: AnimationPlayer = apx
		var pick := ""
		var lst: PackedStringArray = ap.get_animation_list()
		for a in lst:
			if a.to_lower().contains("idle_lobby"):
				pick = a
				break
		if pick != "":
			var an: Animation = ap.get_animation(pick)
			an.loop_mode = Animation.LOOP_LINEAR
			ap.root_node = ap.get_path_to(n)
			ap.play(pick)
			ap.seek(0.8, true)
		break
	# تشخيص: مسار كل ميش وعدد مثلثاته
	for mi in _meshes(n):
		var tris := 0
		var m: Mesh = mi.mesh
		for i in m.get_surface_count():
			var arr: Array = m.surface_get_arrays(i)
			var ix = arr[Mesh.ARRAY_INDEX]
			if ix != null and ix.size() > 0:
				tris += ix.size() / 3
			elif arr[Mesh.ARRAY_VERTEX] != null:
				tris += arr[Mesh.ARRAY_VERTEX].size() / 3
		print("MESH ", nm, " path=", n.get_path_to(mi), " tris=", tris)
	return n

func _meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)
	return out

func _process(_d: float) -> void:
	t += 1
	if t == 2:
		_spawn(NAMES[idx])
	if t > 2 and t % 40 == 0:
		var img := get_viewport().get_texture().get_image()
		img.save_png("/tmp/face_%d.png" % idx)
		print("SHOT ", NAMES[idx])
		idx += 1
		if idx >= NAMES.size():
			get_tree().quit()
			return
		_spawn(NAMES[idx])
	if cam != null:
		cam.global_position = Vector3(0.0, 1.35, 1.35)
		cam.look_at(Vector3(0.0, 1.32, 0.0), Vector3.UP)
