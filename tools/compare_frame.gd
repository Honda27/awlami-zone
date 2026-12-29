extends SceneTree
# tools/compare_frame.gd — كادر مقارنة: شخصية كارتون جانب شخصية Rocketbox، نفس الكادر والإضاءة.
# بيتشغل من tools/compare_frame.sh تحت xvfb (رندر فعلي، مش --headless).

const LEFT := "res://assets/library/quaternius-characters/models__char__quaternius__Swat.glb"
const RIGHT := "res://models/char/rocketbox/Male_Adult_01.glb"
const OUT := "/tmp/run-out/compare.png"

var _frames := 0
var _done := false

func _initialize() -> void:
	print("COMPARE start")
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
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.05, 4.2)
	cam.rotation_degrees = Vector3(-4, 0, 0)
	cam.fov = 42.0
	root.add_child(cam)
	cam.current = true
	_place(LEFT, Vector3(-0.62, 0, 0), "cartoon")
	_place(RIGHT, Vector3(0.62, 0, 0), "rocketbox")

func _place(path: String, at: Vector3, tag: String) -> void:
	var ps: PackedScene = load(path)
	if ps == null:
		print("COMPARE FAIL load ", path)
		return
	var n := ps.instantiate()
	var holder := Node3D.new()
	holder.position = at
	holder.add_child(n)
	root.add_child(holder)
	# طبيعي الارتفاع لـ1.7 م عشان المقارنة تبقى عادلة
	var h := _height(n)
	if h > 0.001:
		var s := 1.7 / h
		n.scale = Vector3(s, s, s)
	print("COMPARE %s height=%.3f scale=%.3f" % [tag, h, (1.7 / h if h > 0.001 else 1.0)])

func _height(n: Node) -> float:
	var lo := 1e20
	var hi := -1e20
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh == null:
			continue
		var ab: AABB = mi.get_aabb()
		var p: Vector3 = mi.global_transform.origin + ab.position
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y + ab.size.y)
	return (hi - lo) if hi > lo else 0.0

func _process(_d: float) -> bool:
	_frames += 1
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
	var err := img.save_png(OUT)
	print("COMPARE saved=%s err=%d size=%dx%d" % [OUT, err, img.get_width(), img.get_height()])
	quit(0)
	return true
