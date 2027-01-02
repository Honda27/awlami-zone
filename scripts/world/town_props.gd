extends RefCounted
# 28-12: قطع أرض في قلب البلدة المصرية — براميل · صناديق · حواريط · عربيات · حجر مكسّر.
# الهدف: اللاعب يلاقي حاجة يتخبى وراها في أول ١٠ ثواني. مفيش أرض فاضية.

var H: Node = null

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	m.metallic = 0.0
	return m

func _box(size: Vector3, pos: Vector3, c: Color, nm: String, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c)
	mi.name = nm
	mi.position = pos
	parent.add_child(mi)

func _cyl(r: float, h: float, pos: Vector3, c: Color, nm: String, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	mi.mesh = cm
	mi.material_override = _mat(c)
	mi.name = nm
	mi.position = pos
	parent.add_child(mi)

func make_town_props() -> void:
	# ٢٩-١٢ (main ١٠:٤٦): ٢٠١ عقدة لـ٢٠٠ بروب كانت بتوقف البناء (nodes=26336).
	# بقوا MultiMeshInstance3D واحد لكل (شكل + لون) — نفس العدد المرسوم، عقد بالعشرات.
	var t0 := Time.get_ticks_msec()
	var root := Node3D.new()
	root.name = "TownProps"
	H.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228
	var spots: Array = []
	if H.game != null:
		spots = H.game.house_spots
	var groups := {}
	var placed := 0
	var tries := 0
	var cols := [Color(0.36, 0.24, 0.13), Color(0.42, 0.31, 0.19), Color(0.30, 0.20, 0.11), Color(0.48, 0.38, 0.26)]
	while placed < 200 and tries < 6000:
		tries += 1
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf()) * 100.0
		var px: float = cos(a) * r
		var pz: float = sin(a) * r
		var near: float = 9999.0
		for h in spots:
			var hv: Vector3 = h
			near = minf(near, Vector2(hv.x - px, hv.z - pz).length())
		if near < 3.5:
			continue
		if H._roads.has_method("footprint_hits_road") and H._roads.footprint_hits_road(Vector2(px, pz), 1.2):
			continue
		var y: float = float(H.game.height_at(px, pz))
		if y < float(H.LAKE_WATER_Y) + 0.5:
			continue
		var kind: int = placed % 5
		var col: Color = cols[placed % cols.size()]
		if kind == 2:
			col = Color(0.50, 0.41, 0.30)
		var key: String = str(kind) + "|" + col.to_html(false)
		if not groups.has(key):
			groups[key] = {"kind": kind, "col": col, "xf": []}
		var xf := Transform3D(Basis.IDENTITY, Vector3(px, y, pz))
		match kind:
			0:
				xf = Transform3D(Basis.IDENTITY, Vector3(px, y + 0.48, pz))
			1:
				xf = Transform3D(Basis.IDENTITY, Vector3(px, y + 0.43, pz))
			2:
				xf = Transform3D(Basis.IDENTITY, Vector3(px, y + 0.53, pz))
			3:
				xf = Transform3D(Basis.IDENTITY, Vector3(px, y + 0.35, pz))
			4:
				xf = Transform3D(Basis.IDENTITY, Vector3(px, y + 0.22, pz))
		(groups[key]["xf"] as Array).append(xf)
		placed += 1
	var mm_nodes := 0
	var mm_instances := 0
	for key in groups.keys():
		var g: Dictionary = groups[key]
		var kind: int = g["kind"]
		var mesh: Mesh
		match kind:
			0:
				var cm := CylinderMesh.new()
				cm.top_radius = 0.32
				cm.bottom_radius = 0.32
				cm.height = 0.95
				mesh = cm
			1:
				var bm := BoxMesh.new()
				bm.size = Vector3(0.85, 0.85, 0.85)
				mesh = bm
			2:
				var bm2 := BoxMesh.new()
				bm2.size = Vector3(2.4, 1.05, 0.35)
				mesh = bm2
			3:
				var bm3 := BoxMesh.new()
				bm3.size = Vector3(1.9, 0.55, 1.1)
				mesh = bm3
			_:
				var bm4 := BoxMesh.new()
				bm4.size = Vector3(0.9, 0.45, 0.7)
				mesh = bm4
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		var xfs: Array = g["xf"]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Props_" + str(key).replace("|", "_")
		mmi.multimesh = mm
		mmi.material_override = _mat(g["col"])
		root.add_child(mmi)
		mm_nodes += 1
		mm_instances += xfs.size()
	print("TOWNPROPS placed=", placed, " multimesh_nodes=", mm_nodes, " instances=", mm_instances, " ms=", Time.get_ticks_msec() - t0)
