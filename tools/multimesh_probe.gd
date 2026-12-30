# قياس Multimesh في زون: ٥٠٠٠ نسخة في مشهد فيه كاميرا — عدد نداءات الرسم والفريمات.
# لازم يشتغل بالرسم (Xvfb + opengl3)، مش headless: headless مابيرسمش فالأرقام تبقى صفر.
extends SceneTree

var _n := 5000
var _frames := 0
var _t0 := 0
var _inst: MultiMeshInstance3D = null
var _sep: Node3D = null
var _dc_mm := -1
var _dc_sep := -1
var _dc_none := -1

func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	var cam := Camera3D.new()
	cam.position = Vector3(0, 40, 90)
	root.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, -30, 0)
	root.add_child(light)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.5, 0.6, 0.7)
	env.environment = e
	root.add_child(env)
	# ميش حقيقي من الشجرة لو موجود، وإلا صندوق المحرك.
	var mesh: Mesh = null
	for p in ["res://models/street/prop_cart_lod.glb", "res://models/sal/palm.glb"]:
		if ResourceLoader.exists(p):
			var ps: PackedScene = load(p)
			if ps != null:
				var nd: Node = ps.instantiate()
				for mi in nd.find_children("*", "MeshInstance3D", true, false):
					mesh = (mi as MeshInstance3D).mesh
					if mesh != null:
						break
			if mesh != null:
				print("MM_SRC path=", p)
				break
	if mesh == null:
		var bm := BoxMesh.new()
		bm.size = Vector3(1, 1, 1)
		mesh = bm
		print("MM_SRC path=BoxMesh")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = _n
	for i in _n:
		var x := float(i % 100) * 2.0 - 100.0
		var z := float(i / 100) * 2.0 - 50.0
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(x, 0.5, z)))
	_inst = MultiMeshInstance3D.new()
	_inst.multimesh = mm
	root.add_child(_inst)
	# المقارنة: نفس العدد كعقد مستقلة (نداء لكل واحدة).
	_sep = Node3D.new()
	root.add_child(_sep)
	for i in 500:
		var mi2 := MeshInstance3D.new()
		mi2.mesh = mesh
		mi2.position = Vector3(float(i) * 2.0 - 60.0, 0.5, 40.0)
		_sep.add_child(mi2)
	print("MM_BUILD instances=", _n, " separate_nodes=", _sep.get_child_count(), " ms=", Time.get_ticks_msec() - _t0)

func _process(_d: float) -> bool:
	_frames += 1
	# كل مرحلة: نظبط الحالة، نستنى ١٢ فريم، وبعدها نقرا عدد النداءات (القراءة بعد الرسم).
	var phase := int(_frames / 12)
	if _frames % 12 == 11:
		var dc: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		match phase:
			0:
				_inst.visible = true
				_sep.visible = false
				print("MM_STATE phase=multimesh5000 draw_calls=", dc)
				_dc_mm = dc
			1:
				_inst.visible = false
				_sep.visible = true
				print("MM_STATE phase=separate500 draw_calls=", dc)
				_dc_sep = dc
			2:
				_inst.visible = false
				_sep.visible = false
				print("MM_STATE phase=none draw_calls=", dc)
				_dc_none = dc
				var ms: int = Time.get_ticks_msec() - _t0
				print("MM_PROOF instances=%d multimesh_draw_calls=%d separate500_draw_calls=%d none_draw_calls=%d wall_ms=%d fps=%.1f" % [
					_n, _dc_mm, _dc_sep, _dc_none, ms, 36.0 / maxf(0.001, float(ms) / 1000.0)])
				quit(0)
	return false
