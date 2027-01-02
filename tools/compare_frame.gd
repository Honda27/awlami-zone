extends SceneTree
# tools/compare_frame.gd — كادر مقارنة: شخصية كارتون جانب شخصية Rocketbox، نفس الكادر والإضاءة.
# بيتشغل من tools/compare_frame.sh تحت xvfb (رندر فعلي، مش --headless).
# ملاحظة: assets/library فيه .gdignore فـ load() بيفشل — بنقرا الـGLB بـGLTFDocument مباشرة.

const LEFT_DEFAULT := "res://assets/library/quaternius-characters/models__char__quaternius__Swat.glb"
const RIGHT_DEFAULT := "res://models/char/rocketbox/Male_Adult_01.glb"
var LEFT_PATH := LEFT_DEFAULT
var RIGHT_PATH := RIGHT_DEFAULT
var OUT_PATH := "/tmp/run-out/compare.png"

var _frames := 0
var _done := false
var _holders: Array[Node3D] = []
var _models: Array[Node3D] = []
var _tags: Array[String] = []
var _framed := false

func _initialize() -> void:
	# args: --left=res://... --right=res://... --out=/tmp/run-out/x.png
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--left="):
			LEFT_PATH = a.substr(7)
		elif a.begins_with("--right="):
			RIGHT_PATH = a.substr(8)
		elif a.begins_with("--out="):
			OUT_PATH = a.substr(6)
	print("COMPARE start left=%s right=%s" % [LEFT_PATH, RIGHT_PATH])
	DirAccess.make_dir_recursive_absolute("/tmp/run-out")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.19)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.82)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.25
	root.add_child(sun)
	_place(LEFT_PATH, Vector3(-0.70, 0, 0), "cartoon")
	_place(RIGHT_PATH, Vector3(0.70, 0, 0), "rocketbox")
	# القياس والكاميرا في أول فريم — قبل كده النودز مش جوه الشجرة وglobal_transform بيرجّع identity.

func _load_glb(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		var ps: PackedScene = load(path)
		if ps != null:
			return ps.instantiate() as Node3D
	var abs_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path):
		print("COMPARE FAIL missing ", abs_path)
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(abs_path, st)
	if err != OK:
		print("COMPARE FAIL gltf err=%d %s" % [err, path])
		return null
	var n := doc.generate_scene(st)
	if n == null:
		print("COMPARE FAIL scene ", path)
		return null
	return n as Node3D

func _place(path: String, at: Vector3, tag: String) -> void:
	var n := _load_glb(path)
	if n == null:
		return
	var holder := Node3D.new()
	holder.name = "holder_" + tag
	holder.position = at
	holder.add_child(n)
	root.add_child(holder)
	_holders.append(holder)
	_models.append(n)
	_tags.append(tag)

func _normalize_and_frame() -> void:
	# بيتنادى في أول فريم بعد ما الشجرة تبقى حيّة.
	for i in range(_holders.size()):
		var holder: Node3D = _holders[i]
		var n: Node3D = _models[i]
		var box := _world_aabb(n)
		var h := box.size.y
		if h > 0.001:
			var s := 1.7 / h
			n.scale = n.scale * s
			print("COMPARE %s height=%.3f scale=%.3f" % [_tags[i], h, s])
		else:
			print("COMPARE %s height=0 (no mesh)" % _tags[i])
	_frame_camera()

func _world_aabb(n: Node) -> AABB:
	# مش بنستخدم get_aabb() — على الموديلات المسكّلة بيرجّع صندوق أصغر من الحقيقة.
	# بنقرا الفيرتكس نفسها ونحوّلها لـworld.
	var lo := Vector3(1e20, 1e20, 1e20)
	var hi := Vector3(-1e20, -1e20, -1e20)
	var found := false
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh == null:
			continue
		var xf := mi.global_transform
		for s in range(mi.mesh.get_surface_count()):
			var arr = mi.mesh.surface_get_arrays(s)
			if arr == null or arr.size() <= Mesh.ARRAY_VERTEX:
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if verts == null or verts.size() == 0:
				continue
			var step := maxi(1, verts.size() / 4000)
			var i := 0
			while i < verts.size():
				var p := xf * verts[i]
				lo = Vector3(minf(lo.x, p.x), minf(lo.y, p.y), minf(lo.z, p.z))
				hi = Vector3(maxf(hi.x, p.x), maxf(hi.y, p.y), maxf(hi.z, p.z))
				found = true
				i += step
	if not found:
		return AABB()
	return AABB(lo, hi - lo)

func _frame_camera() -> void:
	var box := AABB()
	var first := true
	for h in _holders:
		var b := _world_aabb(h)
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	var center := box.get_center()
	# 0.767 = 2*tan(fov/2) رأسياً · 1.36 = العرض المرئي عند نفس المسافة
	var dist := maxf(box.size.y * 1.30 / 0.767, box.size.x * 1.15 / 1.36)
	var cam := Camera3D.new()
	cam.fov = 42.0
	root.add_child(cam)
	cam.look_at_from_position(center + Vector3(0, 0.05, dist), center, Vector3.UP)
	cam.current = true
	print("COMPARE cam center=%s size=%s dist=%.2f" % [str(center), str(box.size), dist])

func _process(_d: float) -> bool:
	_frames += 1
	if not _framed:
		_framed = true
		_normalize_and_frame()
	if _frames < 30:
		return false
	if _done:
		return true
	_done = true
	var img := root.get_texture().get_image()
	if img == null:
		print("COMPARE FAIL no image")
		quit(1)
		return true
	var err := img.save_png(OUT_PATH)
	print("COMPARE saved=%s err=%d size=%dx%d" % [OUT_PATH, err, img.get_width(), img.get_height()])
	quit(0)
	return true
