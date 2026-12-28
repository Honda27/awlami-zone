extends Node3D

var shots := 0
var t := 0
var chars := []
var cam: Camera3D
var target: Node3D
var ap: AnimationPlayer

func _ready():
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.09, 0.11, 0.13)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.65, 0.68, 0.72)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-42.0), deg_to_rad(38.0), 0.0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	floor_mesh.mesh = plane
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.18, 0.19, 0.2)
	fm.roughness = 0.9
	floor_mesh.material_override = fm
	add_child(floor_mesh)
	cam = Camera3D.new()
	cam.fov = 32.0
	add_child(cam)
	cam.current = true
	_build()

func _build():
	var names := ["Awlamy_Nour", "Awlamy_Hassan", "Awlamy_Aqab", "Awlamy_Durriya"]
	var x := -1.35
	for n in names:
		var path := "/tmp/az/models/char/roster/%s.glb" % n
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(path, state)
		if err != OK:
			print("MISSING ", path, " err=", err)
			continue
		var inst: Node3D = doc.generate_scene(state)
		add_child(inst)
		var aabb := _aabb(inst)
		if aabb.size.y > 0.0001:
			var s := 1.8 / aabb.size.y
			inst.scale = Vector3(s, s, s)
			inst.position = Vector3(x, -aabb.position.y * s, 0)
		inst.rotation.y = 0.0
		var sk := _find(inst, "Skeleton3D")
		var player := _find(inst, "AnimationPlayer")
		if player != null:
			var list: PackedStringArray = player.get_animation_list()
			var pick := ""
			for a in list:
				if a.to_lower().contains("idle_lobby"):
					pick = a
			if pick == "" and list.size() > 0:
				pick = list[0]
			if pick != "":
				player.root_node = player.get_path_to(inst)
				var an: Animation = player.get_animation(pick)
				an.loop_mode = Animation.LOOP_LINEAR
				player.play(pick)
				player.seek(randf() * 2.0, true)
				print("PLAYER ", n, " playing=", player.is_playing(), " anim=", player.current_animation, " root=", player.root_node, " autoplay=", player.autoplay, " active=", player.active)
		print("CHAR ", n, " tris_ok scale=", inst.scale.y, " skel=", sk != null, " clips=", player.get_animation_list().size() if player != null else 0)
		chars.append(inst)
		x += 0.9
	target = chars[0] if chars.size() > 0 else null

func _aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in _meshes(n):
		var a: AABB = mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	return box

func _meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)
	return out

func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var f := _find(c, cls)
		if f != null:
			return f
	return null

func _process(_d: float) -> void:
	t += 1
	if cam != null:
		cam.global_position = Vector3(0.0, 1.15, 4.4)
		cam.look_at(Vector3(0.0, 0.95, 0.0), Vector3.UP)
	if t == 31 or t == 96:
		for c in chars:
			var pl := _find(c, "AnimationPlayer")
			if pl != null:
				print("POS ", c.name, " playing=", pl.is_playing(), " pos=", pl.current_animation_position, " speed=", pl.speed_scale)
	if t == 20 or t == 40:
		for c in chars:
			var sk := _find(c, "Skeleton3D")
			if sk != null and sk.get_bone_count() > 20:
				var i := 12
				var p1: Vector3 = sk.get_bone_global_pose(i).origin
				print("BONE ", c.name, " bone=", sk.get_bone_name(i), " pos=", p1, " t=", t)
	if t == 60:
		var img := get_viewport().get_texture().get_image()
		img.save_png("/tmp/roster1.png")
		print("SHOT1")
	if t == 80:
		var img2 := get_viewport().get_texture().get_image()
		img2.save_png("/tmp/roster2.png")
		print("SHOT2")
		get_tree().quit()
